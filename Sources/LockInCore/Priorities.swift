import Foundation

public struct Focus: Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
}

/// Current state, derived purely by replaying events.
public struct Priorities: Equatable, Sendable {
    /// Open (not completed / canceled / removed) focuses, in user order.
    public private(set) var focuses: [Focus] = []
    public private(set) var activeID: UUID?

    public init() {}

    public init(replaying entries: [LogEntry]) {
        for entry in entries { apply(entry.event) }
    }

    public var active: Focus? {
        activeID.flatMap { id in focuses.first { $0.id == id } }
    }

    /// Whether the event would change anything. Used to avoid logging no-ops.
    public func accepts(_ event: Event) -> Bool {
        var copy = self
        copy.apply(event)
        return copy != self
    }

    public mutating func apply(_ event: Event) {
        switch event {
        case let .added(id, title):
            guard !focuses.contains(where: { $0.id == id }) else { return }
            focuses.append(Focus(id: id, title: title))
        case let .renamed(id, title):
            guard let i = focuses.firstIndex(where: { $0.id == id }) else { return }
            focuses[i].title = title
        case let .removed(id), let .completed(id), let .canceled(id):
            guard focuses.contains(where: { $0.id == id }) else { return }
            focuses.removeAll { $0.id == id }
            if activeID == id { activeID = nil }
        case let .reordered(ids):
            let byID = Dictionary(uniqueKeysWithValues: focuses.map { ($0.id, $0) })
            var seen = Set<UUID>()
            var result = ids.compactMap { id -> Focus? in
                guard seen.insert(id).inserted else { return nil }
                return byID[id]
            }
            // Anything not mentioned keeps its relative position at the end.
            result += focuses.filter { !seen.contains($0.id) }
            focuses = result
        case let .deactivated(id):
            if activeID == id { activeID = nil }
        case let .activated(id):
            guard focuses.contains(where: { $0.id == id }) else { return }
            activeID = id
        }
    }
}
