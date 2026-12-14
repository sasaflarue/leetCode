import Foundation
import Testing
@testable import AdEventPipeline

// MARK: - Helpers

func makeTempDirectory() -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("FinalOnsiteLabs-\(UUID().uuidString)")
    try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Plays back scripted results per campaign id, then answers `.success`. Records every call.
actor FakeTransport: EventTransport {
    private var scripts: [String: [SendResult]]
    private(set) var sent: [AdEvent] = []

    init(_ scripts: [String: [SendResult]] = [:]) { self.scripts = scripts }

    func put(_ event: AdEvent) async -> SendResult {
        sent.append(event)
        guard var script = scripts[event.campaignId], !script.isEmpty else { return .success }
        let next = script.removeFirst()
        scripts[event.campaignId] = script
        return next
    }

    func attempts(for campaignId: String) -> [AdEvent] { sent.filter { $0.campaignId == campaignId } }
}

/// Records requested delays instead of sleeping.
final class SleepRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _delays: [Double] = []
    var delays: [Double] { lock.withLock { _delays } }
    var sleep: @Sendable (Double) async -> Void {
        { [self] seconds in lock.withLock { _delays.append(seconds) } }
    }
}

// MARK: - 1. Launch and persistence

@Suite("1. Store: launch and persistence")
struct StoreTests {
    @Test func firstLaunchStartsEmpty() {
        let store = EventStore(directory: makeTempDirectory())
        #expect(store.load().isEmpty)
    }

    @Test func corruptFileStartsEmpty() throws {
        let dir = makeTempDirectory()
        try Data("{ not json".utf8).write(to: dir.appendingPathComponent("pending-events.json"))
        #expect(EventStore(directory: dir).load().isEmpty)
    }

    @Test func trackedEventsSurviveAppBeingKilled() async {
        let dir = makeTempDirectory()
        let queue = EventQueue(store: EventStore(directory: dir), transport: FakeTransport())
        await queue.track(campaignId: "a", kind: .impression)
        await queue.track(campaignId: "b", kind: .click)
        await queue.track(campaignId: "c", kind: .impression)

        // App is killed here, before any flush. Relaunch with the same directory.
        let relaunched = EventQueue(store: EventStore(directory: dir), transport: FakeTransport())
        #expect(await relaunched.pendingCount == 3)
    }
}

// MARK: - 2. Delivery

@Suite("2. Delivery: no lost events, no double counting")
struct DeliveryTests {
    @Test func failedEventStaysQueued() async {
        let dir = makeTempDirectory()
        let transport = FakeTransport(["b": Array(repeating: .networkError, count: 10)])
        let queue = EventQueue(store: EventStore(directory: dir), transport: transport, sleep: { _ in })
        await queue.track(campaignId: "a", kind: .impression)
        await queue.track(campaignId: "b", kind: .click)
        await queue.track(campaignId: "c", kind: .impression)
        let bId = await queue.pendingEvents[1].id

        await queue.flush()

        #expect(await queue.pendingEvents.map(\.id) == [bId])
        // …and it's still there after a relaunch.
        let relaunched = EventQueue(store: EventStore(directory: dir), transport: FakeTransport())
        #expect(await relaunched.pendingEvents.map(\.id) == [bId])
    }

    @Test func retriesSendTheSameId() async {
        let transport = FakeTransport(["b": [.networkError, .httpError(503)]])
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: transport, sleep: { _ in })
        await queue.track(campaignId: "b", kind: .click)
        let originalId = await queue.pendingEvents[0].id

        await queue.flush()

        let attempts = await transport.attempts(for: "b")
        #expect(attempts.count == 3)
        #expect(attempts.allSatisfy { $0.id == originalId })
        #expect(await queue.pendingCount == 0)
    }

    @Test func successfulEventsAreRemoved() async {
        let dir = makeTempDirectory()
        let queue = EventQueue(store: EventStore(directory: dir), transport: FakeTransport(), sleep: { _ in })
        await queue.track(campaignId: "a", kind: .impression)
        await queue.flush()
        #expect(await queue.pendingCount == 0)
        #expect(EventStore(directory: dir).load().isEmpty)
    }
}

// MARK: - 3. Retry policy

@Suite("3. Retry policy")
struct RetryPolicyTests {
    @Test func doesNotRetryClientErrors() async {
        let transport = FakeTransport(["bad": [.httpError(400)]])
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: transport, sleep: { _ in })
        await queue.track(campaignId: "bad", kind: .click)

        await queue.flush()

        #expect(await transport.attempts(for: "bad").count == 1)
        #expect(await queue.pendingCount == 0, "A 400 means the event is bad: drop it")
    }

    @Test(arguments: [429, 500, 503])
    func retriesThrottlingAndServerErrors(status: Int) async {
        let transport = FakeTransport(["x": [.httpError(status)]])
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: transport, sleep: { _ in })
        await queue.track(campaignId: "x", kind: .click)

        await queue.flush()

        #expect(await transport.attempts(for: "x").count == 2)
        #expect(await queue.pendingCount == 0)
    }

    @Test func backoffDoublesBetweenAttempts() async {
        let recorder = SleepRecorder()
        let transport = FakeTransport(["x": Array(repeating: .networkError, count: 10)])
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: transport,
                               maxAttempts: 4, baseDelay: 0.5, sleep: recorder.sleep)
        await queue.track(campaignId: "x", kind: .click)

        await queue.flush()

        #expect(await transport.attempts(for: "x").count == 4)
        #expect(recorder.delays == [0.5, 1, 2], "No wait after the last attempt")
    }

    @Test func backoffIsCapped() async {
        let recorder = SleepRecorder()
        let transport = FakeTransport(["x": Array(repeating: .networkError, count: 10)])
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: transport,
                               maxAttempts: 4, baseDelay: 10, maxDelay: 15, sleep: recorder.sleep)
        await queue.track(campaignId: "x", kind: .click)

        await queue.flush()

        #expect(recorder.delays == [10, 15, 15])
    }
}

// MARK: - 4. Concurrency (run last: before the fix this can crash the test process)

@Suite("4. Concurrency")
struct ConcurrencyTests {
    @Test func trackFromManyTasksAtOnce() async {
        let queue = EventQueue(store: EventStore(directory: makeTempDirectory()), transport: FakeTransport())
        await withTaskGroup(of: Void.self) { group in
            for i in 0..<1_000 {
                group.addTask { await queue.track(campaignId: "c\(i % 7)", kind: .impression) }
            }
        }
        #expect(await queue.pendingCount == 1_000)
    }
}
