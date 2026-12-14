import Foundation

// SOLUTION for Lab C.
// Talking points: only retry idempotent operations (or send an idempotency key);
// jitter stops a fleet of devices retrying in lock-step after an outage;
// respect cancellation so a dismissed screen doesn't keep hammering the server.

public struct RetryPolicy: Sendable {
    public var maxAttempts: Int
    public var baseDelay: Double
    public var maxDelay: Double
    public var isRetryable: @Sendable (Error) -> Bool

    public init(maxAttempts: Int, baseDelay: Double, maxDelay: Double,
                isRetryable: @escaping @Sendable (Error) -> Bool) {
        self.maxAttempts = maxAttempts
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
        self.isRetryable = isRetryable
    }
}

public func withRetry<T>(
    policy: RetryPolicy,
    jitter: () -> Double = { Double.random(in: 0.5...1.0) },
    sleep: (Double) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
    operation: () async throws -> T
) async throws -> T {
    precondition(policy.maxAttempts >= 1)
    var attempt = 1
    while true {
        try Task.checkCancellation()
        do {
            return try await operation()
        } catch {
            try Task.checkCancellation()                       // cancelled mid-attempt: stop
            guard policy.isRetryable(error), attempt < policy.maxAttempts else { throw error }
            let backoff = min(policy.maxDelay, policy.baseDelay * pow(2, Double(attempt - 1)))
            try await sleep(backoff * jitter())
            attempt += 1
        }
    }
}
