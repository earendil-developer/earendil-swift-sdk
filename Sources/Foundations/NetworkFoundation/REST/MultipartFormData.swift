import Foundation

/// A `multipart/form-data` payload builder (RFC 7578).
///
/// Compose a form as an array of ``Part`` values; the builder assembles the
/// on-wire body and the matching `Content-Type` boundary. Use
/// ``RequestBody/multipart(_:)`` to attach it to an ``Endpoint``.
///
/// ```swift
/// let form = MultipartFormData(parts: [
///     .field(name: "title", value: "Vacances 2026"),
///     .file(name: "photo",
///           filename: "beach.jpg",
///           contentType: "image/jpeg",
///           data: imageData)
/// ])
///
/// let endpoint = Endpoint(
///     path: "/uploads",
///     method: .post,
///     body: .multipart(form)
/// )
/// ```
public struct MultipartFormData: Sendable, Equatable {

    /// A single form-data part — either a plain field or a file.
    public enum Part: Sendable, Equatable {
        /// A short textual field: `Content-Disposition: form-data; name="<name>"`.
        case field(name: String, value: String)

        /// A binary file part with its own `Content-Type`.
        case file(name: String, filename: String, contentType: String, data: Data)
    }

    /// The parts that make up the form, in insertion order.
    public private(set) var parts: [Part]

    /// The boundary token separating parts. Randomized at initialization
    /// unless you supply one explicitly.
    public let boundary: String

    public init(parts: [Part] = [], boundary: String? = nil) {
        self.parts = parts
        self.boundary = boundary ?? "NetworkFoundation-\(UUID().uuidString)"
    }

    // MARK: - Mutating builders

    public mutating func addField(name: String, value: String) {
        parts.append(.field(name: name, value: value))
    }

    public mutating func addFile(
        name: String,
        filename: String,
        contentType: String,
        data: Data
    ) {
        parts.append(.file(name: name, filename: filename, contentType: contentType, data: data))
    }

    // MARK: - Encoding

    /// The value that must appear on the `Content-Type` header, including the
    /// randomized boundary.
    public var contentType: String {
        "multipart/form-data; boundary=\(boundary)"
    }

    /// Encode the parts into a single `Data` blob suitable for shipping as
    /// the request body.
    public func encoded() -> Data {
        var data = Data()
        for part in parts {
            data.append(Data("--\(boundary)\r\n".utf8))
            switch part {
            case .field(let name, let value):
                data.append(Data("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".utf8))
                data.append(Data(value.utf8))
                data.append(Data("\r\n".utf8))

            case .file(let name, let filename, let contentType, let fileData):
                data.append(Data("Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(filename)\"\r\n".utf8))
                data.append(Data("Content-Type: \(contentType)\r\n\r\n".utf8))
                data.append(fileData)
                data.append(Data("\r\n".utf8))
            }
        }
        data.append(Data("--\(boundary)--\r\n".utf8))
        return data
    }
}

public extension RequestBody {

    /// Encode a ``MultipartFormData`` value as the request body. The
    /// resulting body advertises `multipart/form-data; boundary=<randomized>`.
    static func multipart(_ form: MultipartFormData) -> RequestBody {
        RequestBody(data: form.encoded(), contentType: form.contentType)
    }
}
