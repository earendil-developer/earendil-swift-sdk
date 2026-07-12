import Foundation
import LoggingKernel

/// The default ``NetworkClient`` implementation, backed by `URLSession`.
///
/// - Handles the interceptor chain (adapt requests, retry on interceptor
///   directive)
/// - Applies transient-error retries for idempotent verbs when
///   ``NetworkConfiguration/maxTransientRetries`` is non-zero
/// - Delegates every emission to a ``NetworkLogger``
///
/// The type is an `actor` so mutable state (interceptors) can be updated at
/// runtime — for example to install or remove an auth interceptor after
/// login/logout — without external synchronization.
public actor URLSessionNetworkClient: NetworkClient, StreamingNetworkClient, UploadingNetworkClient {

    private let session: URLSession
    private let configuration: NetworkConfiguration
    private let logger: NetworkLogger
    private let log: Logger
    private var interceptors: [any NetworkInterceptor]

    public init(
        configuration: NetworkConfiguration,
        session: URLSession = .shared,
        interceptors: [any NetworkInterceptor] = [],
        logger: NetworkLogger = OSNetworkLogger(),
        log: Logger = Logger(label: "NetworkFoundation")
    ) {
        self.configuration = configuration
        self.session = session
        self.interceptors = interceptors
        self.logger = logger
        self.log = log
    }

    /// Append an interceptor to the chain. Interceptors run in insertion
    /// order for request adaptation and in **reverse** insertion order for
    /// response inspection — mirroring middleware conventions.
    public func addInterceptor(_ interceptor: any NetworkInterceptor) {
        interceptors.append(interceptor)
    }

    /// Remove every interceptor of the given concrete type.
    public func removeInterceptors<T: NetworkInterceptor>(ofType type: T.Type) {
        interceptors.removeAll { $0 is T }
    }

    /// The currently installed interceptor chain, in insertion order.
    public var installedInterceptors: [any NetworkInterceptor] {
        interceptors
    }

    // MARK: - NetworkClient

    public func send(_ request: URLRequest) async throws -> NetworkResponse {
        try await send(request, interceptorRetryCount: 0, transientRetryCount: 0)
    }

    // MARK: - Private

    private func send(
        _ originalRequest: URLRequest,
        interceptorRetryCount: Int,
        transientRetryCount: Int
    ) async throws -> NetworkResponse {

        let adapted = try await adapt(originalRequest)

        logger.logRequest(adapted)
        let start = ContinuousClock.now

        let response: NetworkResponse
        do {
            let (data, urlResponse) = try await session.data(for: adapted)
            response = try NetworkResponse(data: data, response: urlResponse)
        } catch is CancellationError {
            logger.log(.info, message: "Request cancelled: \(adapted.url?.absoluteString ?? "?")", metadata: [:])
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            logger.log(.info, message: "Request cancelled: \(adapted.url?.absoluteString ?? "?")", metadata: [:])
            throw NetworkFoundationError.cancelled
        } catch let error as NetworkFoundationError {
            logger.logError(error, for: adapted)
            throw error
        } catch {
            logger.logError(error, for: adapted)
            if shouldRetryTransient(request: adapted, error: error, currentAttempt: transientRetryCount) {
                logger.log(.info, message: "Retrying transient failure (attempt \(transientRetryCount + 1))", metadata: [:])
                return try await send(
                    originalRequest,
                    interceptorRetryCount: interceptorRetryCount,
                    transientRetryCount: transientRetryCount + 1
                )
            }
            log.warning("Transport request failed, wrapping as .transport", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.transport(underlying: error)
        }

        let elapsed = start.duration(to: ContinuousClock.now).components
        let duration = TimeInterval(elapsed.seconds) + TimeInterval(elapsed.attoseconds) / 1e18
        logger.logResponse(response, for: adapted, duration: duration)

        let directive = try await inspect(response: response, for: adapted)
        switch directive {
        case .proceed:
            return response

        case .retry:
            guard interceptorRetryCount == 0 else {
                logger.log(.warning, message: "Interceptor asked to retry again — refusing to loop.", metadata: [:])
                return response
            }
            return try await send(
                originalRequest,
                interceptorRetryCount: interceptorRetryCount + 1,
                transientRetryCount: transientRetryCount
            )
        }
    }

    private func adapt(_ request: URLRequest) async throws -> URLRequest {
        var current = request
        for interceptor in interceptors {
            current = try await interceptor.intercept(request: current)
        }
        return current
    }

    private func inspect(response: NetworkResponse, for request: URLRequest) async throws -> InterceptorAction {
        for interceptor in interceptors.reversed() {
            let action = try await interceptor.intercept(response: response, for: request)
            if action == .retry { return .retry }
        }
        return .proceed
    }

    private func shouldRetryTransient(request: URLRequest, error: Error, currentAttempt: Int) -> Bool {
        guard configuration.maxTransientRetries > 0,
              currentAttempt < configuration.maxTransientRetries else { return false }
        let method = HTTPMethod(rawValue: request.httpMethod ?? "GET")
        guard method.isIdempotent else { return false }

        guard let urlError = error as? URLError else { return false }
        switch urlError.code {
        case .timedOut, .networkConnectionLost, .notConnectedToInternet,
             .dnsLookupFailed, .cannotFindHost, .cannotConnectToHost,
             .resourceUnavailable:
            return true
        default:
            return false
        }
    }

    // MARK: - StreamingNetworkClient

    /// Stream the response body into memory, invoking ``onProgress`` as bytes
    /// arrive. Adapters (request interceptors) still run so auth headers are
    /// applied; response interceptors and transient retries are **skipped**
    /// — replaying a large download on failure is rarely what a caller wants.
    public func download(
        _ request: URLRequest,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws -> NetworkResponse {

        let adapted = try await adapt(request)
        logger.logRequest(adapted)
        let start = ContinuousClock.now

        let asyncBytes: URLSession.AsyncBytes
        let urlResponse: URLResponse
        do {
            (asyncBytes, urlResponse) = try await session.bytes(for: adapted)
        } catch is CancellationError {
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkFoundationError.cancelled
        } catch {
            logger.logError(error, for: adapted)
            log.warning("Download failed to start, wrapping as .transport", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.transport(underlying: error)
        }

        guard let http = urlResponse as? HTTPURLResponse else {
            throw NetworkFoundationError.invalidResponse(reason: "Response is not an HTTPURLResponse.")
        }
        let expected: Int64? = http.expectedContentLength > 0 ? http.expectedContentLength : nil

        var buffer = Data()
        if let expected { buffer.reserveCapacity(Int(expected)) }
        var received: Int64 = 0
        var lastFraction: Double = -1
        var lastReport = ContinuousClock.now

        onProgress(DownloadProgress(bytesReceived: 0, expectedBytes: expected))

        do {
            for try await byte in asyncBytes {
                buffer.append(byte)
                received += 1
                if shouldEmit(received: received, expected: expected, lastFraction: &lastFraction, lastReport: &lastReport) {
                    onProgress(DownloadProgress(bytesReceived: received, expectedBytes: expected))
                }
            }
        } catch is CancellationError {
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkFoundationError.cancelled
        } catch {
            logger.logError(error, for: adapted)
            log.warning("Download stream failed mid-body, wrapping as .transport", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.transport(underlying: error)
        }

        // Final tick — always emit the terminal value.
        onProgress(DownloadProgress(bytesReceived: received, expectedBytes: expected))

        let response = try NetworkResponse(data: buffer, response: urlResponse)
        let elapsed = start.duration(to: ContinuousClock.now).components
        let duration = TimeInterval(elapsed.seconds) + TimeInterval(elapsed.attoseconds) / 1e18
        logger.logResponse(response, for: adapted, duration: duration)
        return response
    }

    /// Stream the response body directly into a file on disk, invoking
    /// ``onProgress`` as bytes are written. Uses a `URLSessionDownloadTask`
    /// under the hood so callbacks arrive in chunks (efficient for large
    /// payloads).
    ///
    /// The returned ``NetworkResponse`` carries an empty ``NetworkResponse/data``
    /// payload — the body lives on disk at `destination`.
    public func downloadToFile(
        _ request: URLRequest,
        destination: URL,
        onProgress: @Sendable @escaping (DownloadProgress) -> Void
    ) async throws -> NetworkResponse {

        let adapted = try await adapt(request)
        logger.logRequest(adapted)
        let start = ContinuousClock.now

        let delegate = URLSessionDownloadProgressDelegate(onProgress: onProgress)

        let temporaryURL: URL
        let urlResponse: URLResponse
        do {
            (temporaryURL, urlResponse) = try await session.download(for: adapted, delegate: delegate)
        } catch is CancellationError {
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkFoundationError.cancelled
        } catch {
            logger.logError(error, for: adapted)
            log.warning("Download-to-file failed, wrapping as .transport", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.transport(underlying: error)
        }

        do {
            let fileManager = FileManager.default
            try fileManager.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.moveItem(at: temporaryURL, to: destination)
        } catch {
            log.warning("Failed to move downloaded file to destination, wrapping as .invalidResponse", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.invalidResponse(
                reason: "Failed to move downloaded file to \(destination.path): \(error.localizedDescription)"
            )
        }

        guard let http = urlResponse as? HTTPURLResponse else {
            throw NetworkFoundationError.invalidResponse(reason: "Response is not an HTTPURLResponse.")
        }
        let headers = http.allHeaderFields.reduce(into: [String: String]()) { partial, entry in
            if let key = entry.key as? String, let value = entry.value as? String {
                partial[key] = value
            }
        }
        let response = NetworkResponse(
            data: Data(),
            statusCode: http.statusCode,
            headers: headers,
            url: http.url
        )
        let elapsed = start.duration(to: ContinuousClock.now).components
        let duration = TimeInterval(elapsed.seconds) + TimeInterval(elapsed.attoseconds) / 1e18
        logger.logResponse(response, for: adapted, duration: duration)
        return response
    }

    /// Throttles progress callbacks: emit only when the fraction has moved by
    /// at least 1%, OR when 50 ms have elapsed since the last emission.
    private func shouldEmit(
        received: Int64,
        expected: Int64?,
        lastFraction: inout Double,
        lastReport: inout ContinuousClock.Instant
    ) -> Bool {
        let now = ContinuousClock.now
        let elapsedComponents = lastReport.duration(to: now).components
        let elapsed = TimeInterval(elapsedComponents.seconds)
            + TimeInterval(elapsedComponents.attoseconds) / 1e18

        if let expected {
            let fraction = Double(received) / Double(expected)
            if fraction - lastFraction >= 0.01 || elapsed >= 0.05 {
                lastFraction = fraction
                lastReport = now
                return true
            }
            return false
        } else {
            if elapsed >= 0.05 {
                lastReport = now
                return true
            }
            return false
        }
    }

    // MARK: - UploadingNetworkClient

    /// Send a request whose body is provided as in-memory `Data`, invoking
    /// ``onProgress`` as bytes leave the device. Request adapters (auth
    /// interceptors) run before the upload starts; response interceptors and
    /// transient retries are **skipped** to avoid re-uploading large bodies.
    public func upload(
        _ request: URLRequest,
        from data: Data,
        onProgress: @Sendable @escaping (UploadProgress) -> Void
    ) async throws -> NetworkResponse {
        let adapted = try await adapt(request)
        logger.logRequest(adapted)
        let start = ContinuousClock.now

        let delegate = URLSessionUploadProgressDelegate(onProgress: onProgress)

        let responseData: Data
        let urlResponse: URLResponse
        do {
            (responseData, urlResponse) = try await session.upload(for: adapted, from: data, delegate: delegate)
        } catch is CancellationError {
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkFoundationError.cancelled
        } catch {
            logger.logError(error, for: adapted)
            log.warning("Upload from data failed, wrapping as .transport", metadata: ["error": String(describing: error)])
            throw NetworkFoundationError.transport(underlying: error)
        }

        let response = try NetworkResponse(data: responseData, response: urlResponse)
        let elapsed = start.duration(to: ContinuousClock.now).components
        let duration = TimeInterval(elapsed.seconds) + TimeInterval(elapsed.attoseconds) / 1e18
        logger.logResponse(response, for: adapted, duration: duration)
        return response
    }

    /// Send a request whose body streams from a file on disk. Uses
    /// `URLSession.upload(for:fromFile:delegate:)` so the body is not
    /// buffered in memory — safe for arbitrarily large payloads.
    public func upload(
        _ request: URLRequest,
        fromFile fileURL: URL,
        onProgress: @Sendable @escaping (UploadProgress) -> Void
    ) async throws -> NetworkResponse {
        let adapted = try await adapt(request)
        logger.logRequest(adapted)
        let start = ContinuousClock.now

        let delegate = URLSessionUploadProgressDelegate(onProgress: onProgress)

        let responseData: Data
        let urlResponse: URLResponse
        do {
            (responseData, urlResponse) = try await session.upload(for: adapted, fromFile: fileURL, delegate: delegate)
        } catch is CancellationError {
            throw NetworkFoundationError.cancelled
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw NetworkFoundationError.cancelled
        } catch {
            logger.logError(error, for: adapted)
            throw NetworkFoundationError.transport(underlying: error)
        }

        let response = try NetworkResponse(data: responseData, response: urlResponse)
        let elapsed = start.duration(to: ContinuousClock.now).components
        let duration = TimeInterval(elapsed.seconds) + TimeInterval(elapsed.attoseconds) / 1e18
        logger.logResponse(response, for: adapted, duration: duration)
        return response
    }
}

