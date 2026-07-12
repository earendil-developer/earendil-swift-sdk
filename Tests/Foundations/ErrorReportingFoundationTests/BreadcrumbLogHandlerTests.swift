import Foundation
import Testing
import LoggingKernel
@testable import ErrorReportingFoundation

@Suite("Breadcrumb log handler")
struct BreadcrumbLogHandlerTests {

    /// The handler emits breadcrumbs from a detached `Task`, so tests poll
    /// the actor until the expected count lands (or a deadline trips)
    /// rather than sleeping a fixed, flaky interval.
    private func waitForBreadcrumbs(
        _ reporter: RecordingErrorReporter,
        count: Int
    ) async -> [Breadcrumb] {
        for _ in 0..<100 {
            let trail = await reporter.breadcrumbs
            if trail.count >= count { return trail }
            try? await Task.sleep(for: .milliseconds(5))
        }
        return await reporter.breadcrumbs
    }

    @Test("warning+ entries become breadcrumbs; message, category & metadata carry over")
    func forwardsWarningAndAbove() async {
        let reporter = RecordingErrorReporter()
        let log = Logger(
            label: "NetworkFoundation",
            handler: BreadcrumbLogHandler(reporter: reporter),
            logLevel: .trace
        )

        log.warning("request retried", metadata: ["attempt": "2"])

        let trail = await waitForBreadcrumbs(reporter, count: 1)
        #expect(trail.count == 1)
        #expect(trail.first?.category == "NetworkFoundation")
        #expect(trail.first?.message == "request retried")
        #expect(trail.first?.data["attempt"] == "2")
    }

    @Test("entries below the threshold are dropped")
    func dropsBelowThreshold() async {
        let reporter = RecordingErrorReporter()
        let log = Logger(
            label: "test",
            handler: BreadcrumbLogHandler(reporter: reporter),
            logLevel: .trace
        )

        log.debug("noisy")
        log.info("also noisy")
        log.notice("still noisy")
        log.warning("this one counts")

        let trail = await waitForBreadcrumbs(reporter, count: 1)
        #expect(trail.map(\.message) == ["this one counts"])
    }

    @Test("log levels map onto the reporter's severity scale")
    func mapsSeverity() async {
        let reporter = RecordingErrorReporter()
        let log = Logger(
            label: "test",
            handler: BreadcrumbLogHandler(reporter: reporter),
            logLevel: .trace
        )

        log.warning("w")
        log.error("e")
        log.critical("c")

        let trail = await waitForBreadcrumbs(reporter, count: 3)
        let bySeverity = Dictionary(
            uniqueKeysWithValues: trail.map { ($0.message, $0.severity) }
        )
        #expect(bySeverity["w"] == .warning)
        #expect(bySeverity["e"] == .error)
        #expect(bySeverity["c"] == .fatal)
    }

    @Test("a custom minimum level lowers the bar")
    func honoursCustomMinimum() async {
        let reporter = RecordingErrorReporter()
        let log = Logger(
            label: "test",
            handler: BreadcrumbLogHandler(reporter: reporter, minimumLevel: .info),
            logLevel: .trace
        )

        log.debug("dropped")
        log.info("kept")

        let trail = await waitForBreadcrumbs(reporter, count: 1)
        #expect(trail.map(\.message) == ["kept"])
        #expect(trail.first?.severity == .info)
    }
}
