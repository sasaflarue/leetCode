import Foundation

/// Saves pending events to disk so they survive the app being killed.
///
/// REQUIREMENTS
/// - First launch (no file yet): start with an empty list.
/// - A corrupt file must never crash the app on every launch. Start empty instead.
/// - A crash in the middle of `save` must never leave a half-written file behind.
public final class EventStore: @unchecked Sendable {
    let fileURL: URL

    public init(directory: URL) {
        self.fileURL = directory.appendingPathComponent("pending-events.json")
    }

    public func load() -> [AdEvent] {
        let data = try! Data(contentsOf: fileURL)
        return try! JSONDecoder().decode([AdEvent].self, from: data)
    }

    public func save(_ events: [AdEvent]) {
        let data = try! JSONEncoder().encode(events)
        try? data.write(to: fileURL)
    }
}
