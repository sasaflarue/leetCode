import Foundation

/// SOLUTION
/// Bugs fixed (symptom → cause → fix):
/// 1. Events lost when the app is killed → `track` only appended in memory
///    → save to the store inside `track` (write intent before any network call: an outbox).
/// 2. Events lost on a failed flush → `flush` cleared `pending` before sending
///    → remove an event only after a 2xx (or a non-retryable 4xx).
/// 3. Double counting → each retry built a new `AdEvent`, which got a new UUID
///    → resend the original event; the id is the idempotency key.
/// 4. Retry policy → retried 4xx, fixed delay, slept after the last attempt
///    → classify results, exponential backoff with a cap, no sleep after the final attempt.
///    (In production, add jitter so devices don't retry in lock-step.)
/// 5. Data race on `pending` from many threads → `class` with a mutable array
///    → make it an `actor`.
public actor EventQueue {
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
        store.save(pending)
    }

    public func flush() async {
        // Snapshot; events tracked while we're sending stay in `pending` untouched.
        for event in pending {
            switch await deliver(event) {
            case .delivered, .rejected:
                pending.removeAll { $0.id == event.id }
                store.save(pending)
            case .keepForLater:
                break
            }
        }
    }

    private enum Outcome { case delivered, rejected, keepForLater }

    private func deliver(_ event: AdEvent) async -> Outcome {
        for attempt in 1...maxAttempts {
            switch await transport.put(event) {          // same event, same id, every attempt
            case .success:
                return .delivered
            case .httpError(let code) where code != 429 && (400..<500).contains(code):
                return .rejected                          // bad event: retrying won't help
            case .httpError, .networkError:
                if attempt < maxAttempts {
                    await sleep(min(maxDelay, baseDelay * pow(2, Double(attempt - 1))))
                }
            }
        }
        return .keepForLater
    }
}
