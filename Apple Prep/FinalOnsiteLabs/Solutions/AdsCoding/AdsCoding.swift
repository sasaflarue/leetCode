import Foundation

// SOLUTIONS for Lab B.

// MARK: - B1. Frequency cap
// Per campaign, a queue of served timestamps. Drop the ones that aged out, then compare with the limit.
// Time: amortized O(1) per call (each timestamp is added and removed once). Space: O(limit) per campaign.
// Talking point: on device this history lives in one place (a daemon), so the server never sees per-user counts.
public final class FrequencyCapper {
    public let limit: Int
    public let window: TimeInterval
    private var served: [String: [TimeInterval]] = [:]   // oldest first
    private var heads: [String: Int] = [:]               // index of the oldest live timestamp

    public init(limit: Int, window: TimeInterval) {
        self.limit = limit
        self.window = window
    }

    public func shouldServe(campaignId: String, at time: TimeInterval) -> Bool {
        var times = served[campaignId, default: []]
        var head = heads[campaignId, default: 0]
        while head < times.count && times[head] <= time - window { head += 1 }   // aged out
        if head > 64 && head * 2 > times.count {                                  // compact now and then
            times.removeFirst(head)
            head = 0
        }
        defer { served[campaignId] = times; heads[campaignId] = head }
        guard times.count - head < limit else { return false }
        times.append(time)
        return true
    }
}

// MARK: - B2. LRU + TTL cache
// Dictionary for O(1) lookup + doubly linked list for O(1) recency updates.
// Head = most recently used, tail = least. Each node stores its expiry time.
public struct AdCandidate: Equatable {
    public let id: String
    public let bid: Double
    public init(id: String, bid: Double) { self.id = id; self.bid = bid }
}

public final class AdCandidateCache {
    private final class Node {
        let id: String
        var value: AdCandidate
        var expiresAt: TimeInterval
        var prev: Node?
        var next: Node?
        init(_ value: AdCandidate, expiresAt: TimeInterval) {
            self.id = value.id; self.value = value; self.expiresAt = expiresAt
        }
    }

    public let capacity: Int
    public let ttl: TimeInterval
    private var nodes: [String: Node] = [:]
    private var head: Node?
    private var tail: Node?

    public init(capacity: Int, ttl: TimeInterval) {
        self.capacity = capacity
        self.ttl = ttl
    }

    public func get(_ id: String, now: TimeInterval) -> AdCandidate? {
        guard let node = nodes[id] else { return nil }
        guard now < node.expiresAt else {          // expired: drop it
            unlink(node)
            nodes[id] = nil
            return nil
        }
        moveToFront(node)
        return node.value
    }

    public func put(_ candidate: AdCandidate, now: TimeInterval) {
        guard capacity > 0 else { return }
        if let node = nodes[candidate.id] {
            node.value = candidate
            node.expiresAt = now + ttl
            moveToFront(node)
            return
        }
        if nodes.count == capacity, let lru = tail {
            unlink(lru)
            nodes[lru.id] = nil
        }
        let node = Node(candidate, expiresAt: now + ttl)
        nodes[candidate.id] = node
        insertAtFront(node)
    }

    public var count: Int { nodes.count }

    private func moveToFront(_ node: Node) {
        guard head !== node else { return }
        unlink(node)
        insertAtFront(node)
    }

    private func insertAtFront(_ node: Node) {
        node.prev = nil
        node.next = head
        head?.prev = node
        head = node
        if tail == nil { tail = node }
    }

    private func unlink(_ node: Node) {
        node.prev?.next = node.next
        node.next?.prev = node.prev
        if head === node { head = node.next }
        if tail === node { tail = node.prev }
        node.prev = nil
        node.next = nil
    }
}
// Follow-ups to expect: thread safety (actor or a lock), evicting expired entries before LRU ones,
// memory pressure (NSCache), and why a weak `prev` isn't needed here (we unlink explicitly).

// MARK: - B3. Top campaigns by clicks
// Count with a dictionary: O(n). Then either sort all m campaigns, O(m log m),
// or keep a min-heap of size k, O(m log k). Sorting is fine to write first; mention the heap.
public struct ClickEvent {
    public let campaignId: String
    public init(campaignId: String) { self.campaignId = campaignId }
}

public func topCampaigns(_ clicks: [ClickEvent], k: Int) -> [String] {
    guard k > 0 else { return [] }
    var counts: [String: Int] = [:]
    for click in clicks { counts[click.campaignId, default: 0] += 1 }
    return counts
        .sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }
        .prefix(k)
        .map(\.key)
}
