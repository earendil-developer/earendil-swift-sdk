import Foundation
import Testing
@testable import ErrorReportingFoundation

@Suite("Error reporter")
struct ErrorReporterTests {

    private struct DomainError: Error, LocalizedError, Equatable {
        let code: Int
        var errorDescription: String? { "domain error \(code)" }
    }

    @Test("RecordingReporter captures reports with severity and context")
    func recordingCaptures() async throws {
        let reporter = RecordingErrorReporter()
        let context = ErrorContext(tags: ["feature": "checkout"], userID: "u1")

        await reporter.report(DomainError(code: 42), severity: .error, context: context)

        let reports = await reporter.reports
        #expect(reports.count == 1)
        #expect(reports.first?.message == "domain error 42")
        #expect(reports.first?.severity == .error)
        #expect(reports.first?.context.tags["feature"] == "checkout")
    }

    @Test("breadcrumbs accumulate in insertion order")
    func breadcrumbOrdering() async throws {
        let reporter = RecordingErrorReporter()
        await reporter.addBreadcrumb(Breadcrumb(category: "nav", message: "opened_home"))
        await reporter.addBreadcrumb(Breadcrumb(category: "nav", message: "opened_settings"))

        let trail = await reporter.breadcrumbs
        #expect(trail.map(\.message) == ["opened_home", "opened_settings"])
    }

    @Test("clearContext bumps the counter and drops breadcrumbs & tags")
    func clearContextResets() async throws {
        let reporter = RecordingErrorReporter()
        await reporter.setTag("build", value: "42")
        await reporter.addBreadcrumb(Breadcrumb(category: "app", message: "boot"))
        await reporter.clearContext()

        #expect(await reporter.tags.isEmpty)
        #expect(await reporter.breadcrumbs.isEmpty)
        #expect(await reporter.clearCount == 1)
    }

    @Test("Composite fans reports out to every sink")
    func compositeFansOut() async throws {
        let a = RecordingErrorReporter()
        let b = RecordingErrorReporter()
        let composite = CompositeErrorReporter([a, b])

        await composite.report(DomainError(code: 7))
        await composite.setUser("u9", traits: ["plan": "pro"])

        #expect(await a.reports.count == 1)
        #expect(await b.reports.count == 1)
        #expect(await a.userChanges.first?.userID == "u9")
        #expect(await b.userChanges.first?.userID == "u9")
    }

    @Test("NoOp discards without side effects")
    func noOp() async throws {
        let reporter = NoOpErrorReporter()
        await reporter.report(DomainError(code: 1))
        await reporter.addBreadcrumb(Breadcrumb(category: "x", message: "y"))
        // Passes as long as none of the calls throw or crash.
    }

    @Test("severity is comparable in the expected order")
    func severityOrdering() {
        #expect(ErrorSeverity.debug < .info)
        #expect(ErrorSeverity.info < .warning)
        #expect(ErrorSeverity.warning < .error)
        #expect(ErrorSeverity.error < .fatal)
    }

    @Test("ErrorContext.merging lets the right-hand side override tags")
    func contextMerge() {
        let base = ErrorContext(tags: ["a": "1"], extras: ["k": "v"], userID: "user_base")
        let override = ErrorContext(tags: ["a": "2", "b": "3"], userID: "user_override")

        let merged = base.merging(override)
        #expect(merged.tags["a"] == "2")
        #expect(merged.tags["b"] == "3")
        #expect(merged.extras["k"] == "v")
        #expect(merged.userID == "user_override")
    }
}
