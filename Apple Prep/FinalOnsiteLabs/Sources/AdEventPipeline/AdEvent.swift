import Foundation

/// One ad event (an impression or a click) recorded on the device.
public struct AdEvent: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable { case impression, click }

    public let id: UUID
    public let campaignId: String
    public let kind: Kind
    public let occurredAt: Date

    public init(id: UUID = UUID(), campaignId: String, kind: Kind, occurredAt: Date) {
        self.id = id
        self.campaignId = campaignId
        self.kind = kind
        self.occurredAt = occurredAt
    }
}

/// What the server answered for one `PUT /events/{id}`.
public enum SendResult: Equatable, Sendable {
    case success                 // 2xx
    case httpError(Int)          // non-2xx status code
    case networkError            // timeout, offline, connection reset
}

/// Sends one event as `PUT /events/{event.id}`. The server upserts by id,
/// so sending the same id twice is safe and counts once.
public protocol EventTransport: Sendable {
    func put(_ event: AdEvent) async -> SendResult
}
