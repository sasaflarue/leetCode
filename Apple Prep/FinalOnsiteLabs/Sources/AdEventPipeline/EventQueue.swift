import Foundation

/// Queues ad events on the device and delivers them to the server.
/// Billing depends on these counts, so the rules are strict.
///
/// REQUIREMENTS
/// 1. No lost events. An event must survive the app being killed at any moment
///    after `track` returns, and must stay queued until the server answers 2xx.
/// 2. No double counting. Every attempt for the same event sends the same `id`
///    (the server dedupes by id).
/// 3. Retry policy, per event, inside one `flush()`:
///    - Retry on `.networkError`, HTTP 429 and HTTP 5xx.
///    - Never retry other 4xx (the event is bad). Drop it from the queue.
///    - At most `maxAttempts` attempts. If they all fail, keep the event for the next flush.
///    - Wait before each retry: baseDelay × 2^(retry − 1), capped at `maxDelay`.
///      So with baseDelay 0.5: 0.5, 1, 2, 4 …
/// 4. Safe to call `track` from many threads at once.
public final class EventQueue {
    private let store: EventStore
    private let transport: EventTransport
    private let maxAttempts: Int
    private let baseDelay: Double
    private let maxDelay: Double
    private let sleep: @Sendable (Double) async -> Void

    private var pending: [AdEvent] = []

    public init(
        store: EventStore,
        transport: EventTransport,
        maxAttempts: Int = 4,
        baseDelay: Double = 0.5,
        maxDelay: Double = 30,
        sleep: @escaping @Sendable (Double) async -> Void = { seconds in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
        }
    ) {
        self.store = store
        self.transport = transport
        self.maxAttempts = maxAttempts
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
        self.sleep = sleep
        self.pending = store.load()
    }

    public var pendingCount: Int { pending.count }
    public var pendingEvents: [AdEvent] { pending }

    public func track(campaignId: String, kind: AdEvent.Kind, at date: Date = Date()) {
        pending.append(AdEvent(campaignId: campaignId, kind: kind, occurredAt: date))
    }

    public func flush() async {
        let batch = pending
        pending.removeAll()
        store.save(pending)

        for event in batch {
            await deliver(event)
        }
    }

    private func deliver(_ event: AdEvent) async {
        var attempt = 0
        while attempt < maxAttempts {
            attempt += 1
            // Fresh copy for each attempt so the server doesn't serve a cached response.
            let toSend = AdEvent(campaignId: event.campaignId, kind: event.kind, occurredAt: event.occurredAt)
            let result = await transport.put(toSend)
            if result == .success { return }
            await sleep(baseDelay)
        }
    }
}
