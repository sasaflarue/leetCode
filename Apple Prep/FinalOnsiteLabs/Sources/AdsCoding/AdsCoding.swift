import Foundation

// Lab B: three short ads-flavored coding problems. Implement each TODO, then ⌘U.
// Talk out loud as you go: clarify → approach + complexity → code → test → edge cases.

// MARK: - B1. Frequency cap (≈10 min)

/// Show a campaign to this user at most `limit` times in any rolling `window` (seconds).
///
/// `shouldServe(campaignId:at:)` answers whether the ad may be shown now and, if yes,
/// records the impression. Denied requests are not recorded.
/// Timestamps arrive in non-decreasing order.
///
/// Example (limit 2, window 60): serve at t=0 ✓, t=10 ✓, t=20 ✗, t=61 ✓ (t=0 aged out).
public final class FrequencyCapper {
    public let limit: Int
    public let window: TimeInterval

    public init(limit: Int, window: TimeInterval) {
        self.limit = limit
        self.window = window
    }

    public func shouldServe(campaignId: String, at time: TimeInterval) -> Bool {
        // TODO
        return true
    }
}

// MARK: - B2. Ad candidate cache: LRU with a TTL (≈20 min)

public struct AdCandidate: Equatable {
    public let id: String
    public let bid: Double
    public init(id: String, bid: Double) { self.id = id; self.bid = bid }
}

/// Holds at most `capacity` candidates. `get` and `put` must be O(1).
/// - `get` returns nil for a missing or expired entry (an entry expires `ttl` seconds after its `put`),
///   and counts as a "use" for LRU purposes when it hits.
/// - `put` inserts or replaces (replacing resets the TTL and counts as a use).
///   When full, evict the least recently used entry.
/// - Expired entries don't have to be removed eagerly, but they must never be returned.
public final class AdCandidateCache {
    public let capacity: Int
    public let ttl: TimeInterval

    public init(capacity: Int, ttl: TimeInterval) {
        self.capacity = capacity
        self.ttl = ttl
    }

    public func get(_ id: String, now: TimeInterval) -> AdCandidate? {
        // TODO
        return nil
    }

    public func put(_ candidate: AdCandidate, now: TimeInterval) {
        // TODO
    }

    /// Number of entries currently stored (expired ones may still be counted).
    public var count: Int {
        // TODO
        return 0
    }
}

// MARK: - B3. Top campaigns by clicks (≈10 min)

public struct ClickEvent {
    public let campaignId: String
    public init(campaignId: String) { self.campaignId = campaignId }
}

/// The `k` campaigns with the most clicks, most clicks first.
/// Ties: alphabetical by campaign id. If there are fewer than `k` campaigns, return them all.
/// Say the complexity out loud. Bonus: do it in O(n log k).
public func topCampaigns(_ clicks: [ClickEvent], k: Int) -> [String] {
    // TODO
    return []
}
