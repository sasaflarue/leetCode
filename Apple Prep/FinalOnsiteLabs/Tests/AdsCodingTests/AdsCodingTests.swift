import Testing
@testable import AdsCoding

@Suite("B1. Frequency cap")
struct FrequencyCapTests {
    @Test func example() {
        let cap = FrequencyCapper(limit: 2, window: 60)
        #expect(cap.shouldServe(campaignId: "a", at: 0))
        #expect(cap.shouldServe(campaignId: "a", at: 10))
        #expect(!cap.shouldServe(campaignId: "a", at: 20))
        #expect(cap.shouldServe(campaignId: "a", at: 61))
    }

    @Test func campaignsAreIndependent() {
        let cap = FrequencyCapper(limit: 1, window: 60)
        #expect(cap.shouldServe(campaignId: "a", at: 0))
        #expect(cap.shouldServe(campaignId: "b", at: 0))
        #expect(!cap.shouldServe(campaignId: "a", at: 1))
    }

    @Test func deniedRequestsAreNotRecorded() {
        let cap = FrequencyCapper(limit: 1, window: 10)
        #expect(cap.shouldServe(campaignId: "a", at: 0))
        #expect(!cap.shouldServe(campaignId: "a", at: 5))   // denied: must not extend the window
        #expect(cap.shouldServe(campaignId: "a", at: 10.5))
    }

    @Test func exactlyAtWindowEdgeHasAgedOut() {
        let cap = FrequencyCapper(limit: 1, window: 10)
        #expect(cap.shouldServe(campaignId: "a", at: 0))
        #expect(cap.shouldServe(campaignId: "a", at: 10))
    }
}

@Suite("B2. LRU + TTL cache")
struct AdCandidateCacheTests {
    let a = AdCandidate(id: "a", bid: 1.0)
    let b = AdCandidate(id: "b", bid: 2.0)
    let c = AdCandidate(id: "c", bid: 3.0)

    @Test func getAfterPut() {
        let cache = AdCandidateCache(capacity: 2, ttl: 100)
        cache.put(a, now: 0)
        #expect(cache.get("a", now: 1) == a)
        #expect(cache.get("zzz", now: 1) == nil)
    }

    @Test func evictsLeastRecentlyUsed() {
        let cache = AdCandidateCache(capacity: 2, ttl: 100)
        cache.put(a, now: 0)
        cache.put(b, now: 1)
        _ = cache.get("a", now: 2)        // a is now more recent than b
        cache.put(c, now: 3)              // evicts b
        #expect(cache.get("b", now: 4) == nil)
        #expect(cache.get("a", now: 4) == a)
        #expect(cache.get("c", now: 4) == c)
        #expect(cache.count == 2)
    }

    @Test func replacingUpdatesValueAndRecency() {
        let cache = AdCandidateCache(capacity: 2, ttl: 100)
        cache.put(a, now: 0)
        cache.put(b, now: 1)
        let a2 = AdCandidate(id: "a", bid: 9.0)
        cache.put(a2, now: 2)             // a is now most recent
        cache.put(c, now: 3)              // evicts b
        #expect(cache.get("a", now: 4) == a2)
        #expect(cache.get("b", now: 4) == nil)
        #expect(cache.count == 2)
    }

    @Test func expiredEntriesAreNeverReturned() {
        let cache = AdCandidateCache(capacity: 2, ttl: 10)
        cache.put(a, now: 0)
        #expect(cache.get("a", now: 9.9) == a)
        #expect(cache.get("a", now: 10) == nil)
    }

    @Test func replacingResetsTTL() {
        let cache = AdCandidateCache(capacity: 2, ttl: 10)
        cache.put(a, now: 0)
        cache.put(a, now: 8)
        #expect(cache.get("a", now: 15) == a)
    }

    @Test func capacityOne() {
        let cache = AdCandidateCache(capacity: 1, ttl: 100)
        cache.put(a, now: 0)
        cache.put(b, now: 1)
        #expect(cache.get("a", now: 2) == nil)
        #expect(cache.get("b", now: 2) == b)
        #expect(cache.count == 1)
    }
}

@Suite("B3. Top campaigns")
struct TopCampaignsTests {
    func clicks(_ ids: String...) -> [ClickEvent] { ids.map(ClickEvent.init(campaignId:)) }

    @Test func basic() {
        #expect(topCampaigns(clicks("a", "b", "a", "c", "b", "a"), k: 2) == ["a", "b"])
    }

    @Test func tiesAreAlphabetical() {
        #expect(topCampaigns(clicks("z", "y", "x", "y", "z", "x"), k: 2) == ["x", "y"])
    }

    @Test func fewerCampaignsThanK() {
        #expect(topCampaigns(clicks("a", "b", "b"), k: 5) == ["b", "a"])
    }

    @Test func emptyAndZero() {
        #expect(topCampaigns([], k: 3) == [])
        #expect(topCampaigns(clicks("a"), k: 0) == [])
    }
}
