import Foundation

/// A single fact about how the user's priorities changed.
///
/// Events are the source of truth. Current state is always derived by
/// replaying them (see `Priorities`), never stored separately.
public enum Event: Equatable, Sendable {
    case added(id: UUID, title: String)
    case renamed(id: UUID, title: String)
    case removed(id: UUID)
    /// The full open-focus order after the user reordered the list.
    case reordered(ids: [UUID])
    case activated(id: UUID)
    /// The user unlocked the active focus without completing or canceling it.
    case deactivated(id: UUID)
    case completed(id: UUID)
    case canceled(id: UUID)
}

/// An event plus the moment it happened.
public struct LogEntry: Equatable, Sendable {
    public var timestamp: Date
    public var event: Event

    public init(timestamp: Date, event: Event) {
        self.timestamp = timestamp
        self.event = event
    }
}

// MARK: - JSON line encoding
//
// One flat JSON object per line, e.g.
// {"ts":"2026-11-30T14:50:12.123Z","type":"activated","id":"…"}
// Kept flat and human-readable so the log is greppable and diffable.

extension LogEntry: Codable {
    private enum Key: String, CodingKey {
        case ts, type, id, title, ids
    }

    private enum Kind: String {
        case added, renamed, removed, reordered, activated, deactivated, completed, canceled
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        let raw = try c.decode(String.self, forKey: .ts)
        guard let date = Self.parseDate(raw) else {
            throw DecodingError.dataCorruptedError(forKey: .ts, in: c, debugDescription: "Bad timestamp \(raw)")
        }
        timestamp = date

        let typeString = try c.decode(String.self, forKey: .type)
        guard let kind = Kind(rawValue: typeString) else {
            throw DecodingError.dataCorruptedError(forKey: .type, in: c, debugDescription: "Unknown type \(typeString)")
        }
        switch kind {
        case .added:
            event = .added(id: try c.decode(UUID.self, forKey: .id), title: try c.decode(String.self, forKey: .title))
        case .renamed:
            event = .renamed(id: try c.decode(UUID.self, forKey: .id), title: try c.decode(String.self, forKey: .title))
        case .removed:
            event = .removed(id: try c.decode(UUID.self, forKey: .id))
        case .reordered:
            event = .reordered(ids: try c.decode([UUID].self, forKey: .ids))
        case .activated:
            event = .activated(id: try c.decode(UUID.self, forKey: .id))
        case .deactivated:
            event = .deactivated(id: try c.decode(UUID.self, forKey: .id))
        case .completed:
            event = .completed(id: try c.decode(UUID.self, forKey: .id))
        case .canceled:
            event = .canceled(id: try c.decode(UUID.self, forKey: .id))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        try c.encode(Self.formatDate(timestamp), forKey: .ts)
        switch event {
        case let .added(id, title):
            try c.encode(Kind.added.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(title, forKey: .title)
        case let .renamed(id, title):
            try c.encode(Kind.renamed.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
            try c.encode(title, forKey: .title)
        case let .removed(id):
            try c.encode(Kind.removed.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
        case let .reordered(ids):
            try c.encode(Kind.reordered.rawValue, forKey: .type)
            try c.encode(ids, forKey: .ids)
        case let .activated(id):
            try c.encode(Kind.activated.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
        case let .deactivated(id):
            try c.encode(Kind.deactivated.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
        case let .completed(id):
            try c.encode(Kind.completed.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
        case let .canceled(id):
            try c.encode(Kind.canceled.rawValue, forKey: .type)
            try c.encode(id, forKey: .id)
        }
    }

    // ISO8601DateFormatter isn't Sendable-annotated; create per call (cheap enough here).
    static func formatDate(_ date: Date) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f.string(from: date)
    }

    static func parseDate(_ string: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: string) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: string)
    }
}
