import Foundation

// Lab C: interview-morning warm-up (≈20 min). Write a generic async retry helper, then ⌘U.
// This is story R · Event retries in code: say each rule out loud as you write it.

public struct RetryPolicy: Sendable {
    public var maxAttempts: Int
    public var baseDelay: Double
    public var maxDelay: Double
    /// Return true for errors worth retrying (timeouts, 429, 5xx). Others are thrown immediately.
    public var isRetryable: @Sendable (Error) -> Bool

    public init(maxAttempts: Int, baseDelay: Double, maxDelay: Double,
                isRetryable: @escaping @Sendable (Error) -> Bool) {
        self.maxAttempts = maxAttempts
        self.baseDelay = baseDelay
        self.maxDelay = maxDelay
        self.isRetryable = isRetryable
    }
}

/// Runs `operation` until it succeeds, following `policy`.
///
/// RULES
/// - Return the first success.
/// - A non-retryable error is thrown right away, with no more attempts.
/// - After `maxAttempts` failed attempts, throw the last error.
/// - Before retry n (n = 1, 2, …) wait `min(maxDelay, baseDelay × 2^(n−1)) × jitter()`,
///   where `jitter()` returns a factor (in production, random in 0.5...1.0).
///   Never wait after the final attempt.
/// - If the task is cancelled, stop: throw `CancellationError` instead of retrying.
public func withRetry<T>(
    policy: RetryPolicy,
    jitter: () -> Double = { Double.random(in: 0.5...1.0) },
    sleep: (Double) async throws -> Void = { try await Task.sleep(nanoseconds: UInt64($0 * 1_000_000_000)) },
    operation: () async throws -> T
) async throws -> T {
    // TODO
    return try await operation()
}
