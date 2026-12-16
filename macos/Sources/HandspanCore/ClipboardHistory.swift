import Foundation

/// Recent clipboard texts, newest first. Re-adding a text moves it to the top. At most
/// `limit` unpinned entries are kept; pinned entries are never evicted or cleared.
public struct ClipboardHistory: Sendable {
    public struct Entry: Identifiable, Equatable, Sendable {
        public let id: UUID
        public let text: String
        /// Where the text came from: `nil` for this device, else the paired device's name.
        public var source: String?
        public var date: Date
        public var pinned: Bool
    }

    public static let defaultLimit = 50

    public private(set) var entries: [Entry] = []
    public let limit: Int

    public init(limit: Int = Self.defaultLimit) {
        self.limit = limit
    }

    public mutating func add(_ text: String, source: String?, date: Date = Date()) {
        guard !text.isEmpty else { return }
        var pinned = false
        var id = UUID()
        if let index = entries.firstIndex(where: { $0.text == text }) {
            pinned = entries[index].pinned
            id = entries[index].id
            entries.remove(at: index)
        }
        entries.insert(Entry(id: id, text: text, source: source, date: date, pinned: pinned), at: 0)
        trim()
    }

    public mutating func togglePin(_ id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[index].pinned.toggle()
        trim()
    }

    public mutating func remove(_ id: UUID) {
        entries.removeAll { $0.id == id }
    }

    /// Removes every unpinned entry.
    public mutating func clear() {
        entries.removeAll { !$0.pinned }
    }

    /// Pinned entries first, then the rest, matching `query` case-insensitively.
    public func visible(matching query: String = "") -> [Entry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let matches = q.isEmpty ? entries : entries.filter { $0.text.localizedCaseInsensitiveContains(q) }
        return matches.filter(\.pinned) + matches.filter { !$0.pinned }
    }

    private mutating func trim() {
        var unpinned = 0
        entries.removeAll { entry in
            guard !entry.pinned else { return false }
            unpinned += 1
            return unpinned > limit
        }
    }
}
