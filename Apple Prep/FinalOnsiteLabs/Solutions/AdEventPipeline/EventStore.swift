import Foundation

/// SOLUTION
/// Bugs fixed:
/// - First launch crashed: `try! Data(contentsOf:)` on a file that doesn't exist yet.
/// - A corrupt file crashed every launch: `try!` decode. Now we move it aside and start empty.
/// - `data.write(to:)` without `.atomic` can leave a half-written file if the app dies mid-write.
public final class EventStore: @unchecked Sendable {
    let fileURL: URL

    public init(directory: URL) {
        self.fileURL = directory.appendingPathComponent("pending-events.json")
    }

    public func load() -> [AdEvent] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }   // first launch
        do {
            return try JSONDecoder().decode([AdEvent].self, from: data)
        } catch {
            // Keep the bad file for debugging, but never crash-loop on it.
            let aside = fileURL.appendingPathExtension("corrupt-\(Int(Date().timeIntervalSince1970))")
            try? FileManager.default.moveItem(at: fileURL, to: aside)
            return []
        }
    }

    public func save(_ events: [AdEvent]) {
        do {
            let data = try JSONEncoder().encode(events)
            try data.write(to: fileURL, options: .atomic)   // temp file + rename
        } catch {
            // In a real app: log it. Events are still in memory and will be saved on the next change.
        }
    }
}
