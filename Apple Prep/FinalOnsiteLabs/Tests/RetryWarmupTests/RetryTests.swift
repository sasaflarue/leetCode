import Testing
@testable import RetryWarmup

enum FakeError: Error, Equatable { case timeout, badRequest }

let policy = RetryPolicy(maxAttempts: 4, baseDelay: 1, maxDelay: 3,
                         isRetryable: { ($0 as? FakeError) == .timeout })

/// Fails with the scripted errors in order, then returns `value`.
final class Flaky {
    var errors: [Error]
    var calls = 0
    init(_ errors: [Error]) { self.errors = errors }
    func run() async throws -> String {
        calls += 1
        if !errors.isEmpty { throw errors.removeFirst() }
        return "ok"
    }
}

@Suite("C. withRetry")
struct RetryTests {
    @Test func succeedsAfterRetryableFailures() async throws {
        let flaky = Flaky([FakeError.timeout, FakeError.timeout])
        var delays: [Double] = []
        let result = try await withRetry(policy: policy, jitter: { 1 }, sleep: { delays.append($0) }) {
            try await flaky.run()
        }
        #expect(result == "ok")
        #expect(flaky.calls == 3)
        #expect(delays == [1, 2])
    }

    @Test func nonRetryableErrorIsThrownImmediately() async {
        let flaky = Flaky([FakeError.badRequest])
        var delays: [Double] = []
        await #expect(throws: FakeError.badRequest) {
            try await withRetry(policy: policy, jitter: { 1 }, sleep: { delays.append($0) }) { try await flaky.run() }
        }
        #expect(flaky.calls == 1)
        #expect(delays.isEmpty)
    }

    @Test func givesUpAfterMaxAttemptsWithCappedBackoff() async {
        let flaky = Flaky(Array(repeating: FakeError.timeout, count: 10))
        var delays: [Double] = []
        await #expect(throws: FakeError.timeout) {
            try await withRetry(policy: policy, jitter: { 1 }, sleep: { delays.append($0) }) { try await flaky.run() }
        }
        #expect(flaky.calls == 4)
        #expect(delays == [1, 2, 3], "1, 2, then capped at 3; no wait after the last attempt")
    }

    @Test func jitterScalesTheDelay() async throws {
        let flaky = Flaky([FakeError.timeout, FakeError.timeout])
        var delays: [Double] = []
        _ = try await withRetry(policy: policy, jitter: { 0.5 }, sleep: { delays.append($0) }) { try await flaky.run() }
        #expect(delays == [0.5, 1])
    }

    @Test func stopsWhenCancelled() async {
        let task = Task {
            try await withRetry(policy: policy, jitter: { 1 }, sleep: { _ in }) { () async throws -> String in
                withUnsafeCurrentTask { $0?.cancel() }   // cancelled during the first attempt
                throw FakeError.timeout
            }
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
