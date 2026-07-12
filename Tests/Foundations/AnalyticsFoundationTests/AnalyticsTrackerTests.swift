import Foundation
import Testing
@testable import AnalyticsFoundation

@Suite("Analytics trackers")
struct AnalyticsTrackerTests {

    // MARK: - Recording

    @Test("RecordingTracker captures every event with its properties")
    func recordingCapturesEvents() async throws {
        let tracker = RecordingAnalyticsTracker()

        await tracker.track(AnalyticsEvent(name: "signup", properties: ["source": "email"]))
        await tracker.track("purchase", properties: ["revenue": 12.5, "premium": true])

        let events = await tracker.events
        #expect(events.count == 2)
        #expect(events[0].name == "signup")
        #expect(events[0].properties["source"] == .string("email"))
        #expect(events[1].properties["revenue"] == .double(12.5))
        #expect(events[1].properties["premium"] == .bool(true))
    }

    @Test("RecordingTracker snapshots identify and consent calls")
    func recordingIdentifyAndConsent() async throws {
        let tracker = RecordingAnalyticsTracker()

        await tracker.identify(userID: "u1", traits: ["plan": "pro"])
        await tracker.setConsent(.granted)
        await tracker.reset()

        let identifies = await tracker.identifies
        let consent = await tracker.consent
        let resetCount = await tracker.resetCount

        #expect(identifies.count == 1)
        #expect(identifies.first?.userID == "u1")
        #expect(identifies.first?.traits["plan"] == .string("pro"))
        #expect(consent == .granted)
        #expect(resetCount == 1)
    }

    @Test("clear() drops every recorded call")
    func recordingClear() async throws {
        let tracker = RecordingAnalyticsTracker()
        await tracker.track("a")
        await tracker.screen("b")
        await tracker.clear()

        let events = await tracker.events
        let screens = await tracker.screens
        #expect(events.isEmpty)
        #expect(screens.isEmpty)
    }

    // MARK: - Composite

    @Test("Composite fans an event out to every child tracker")
    func compositeFanOut() async throws {
        let a = RecordingAnalyticsTracker()
        let b = RecordingAnalyticsTracker()
        let composite = CompositeAnalyticsTracker([a, b])

        await composite.track("click")
        await composite.screen("Home", properties: ["variant": "A"])
        await composite.identify(userID: "u42", traits: [:])
        await composite.setConsent(.denied)
        await composite.reset()

        for recorder in [a, b] {
            let events = await recorder.events
            let screens = await recorder.screens
            let identifies = await recorder.identifies
            let consent = await recorder.consent
            let resets = await recorder.resetCount

            #expect(events.map(\.name) == ["click"])
            #expect(screens.map(\.name) == ["Home"])
            #expect(identifies.map(\.userID) == ["u42"])
            #expect(consent == .denied)
            #expect(resets == 1)
        }
    }

    // MARK: - NoOp

    @Test("NoOp discards without side effects")
    func noOpIsInert() async throws {
        let tracker = NoOpAnalyticsTracker()
        await tracker.track("ignored")
        await tracker.screen("also-ignored")
        // The test simply asserts that the calls complete without error.
    }

    // MARK: - Values & properties

    @Test("AnalyticsProperties merges with new keys taking precedence")
    func propertiesMerge() {
        let base: AnalyticsProperties = ["source": "email", "count": 1]
        let override: AnalyticsProperties = ["count": 2, "plan": "pro"]

        let merged = base.merging(override)

        #expect(merged["source"] == .string("email"))
        #expect(merged["count"] == .int(2))
        #expect(merged["plan"] == .string("pro"))
    }
}
