import Foundation
import Observation

/// Owns the log and the state derived from it. Every user action becomes an
/// appended event; state is only ever updated by applying that same event.
@MainActor
@Observable
public final class FocusStore {
    public private(set) var state: Priorities
    /// Set if the last append failed (e.g. disk full). State is not changed in that case.
    public private(set) var lastError: String?

    @ObservationIgnored private let log: EventLog
    @ObservationIgnored private let now: @Sendable () -> Date

    public var logURL: URL { log.url }

    public init(log: EventLog, now: @escaping @Sendable () -> Date = { Date() }) {
        self.log = log
        self.now = now
        self.state = Priorities(replaying: log.readAll())
    }

    public var focuses: [Focus] { state.focuses }
    public var active: Focus? { state.active }

    // MARK: Actions

    @discardableResult
    public func add(title: String) -> UUID? {
        let title = Self.clean(title)
        guard !title.isEmpty else { return nil }
        let id = UUID()
        return record(.added(id: id, title: title)) ? id : nil
    }

    public func rename(_ id: UUID, to title: String) {
        let title = Self.clean(title)
        guard !title.isEmpty else { return }
        record(.renamed(id: id, title: title))
    }

    public func remove(_ id: UUID) { record(.removed(id: id)) }

    public func move(fromOffsets: IndexSet, toOffset: Int) {
        var ids = state.focuses.map(\.id)
        ids.move(fromOffsets: fromOffsets, toOffset: toOffset)
        record(.reordered(ids: ids))
    }

    public func activate(_ id: UUID) { record(.activated(id: id)) }

    /// Selecting the already-active focus unlocks it; selecting any other makes it active.
    public func toggle(_ id: UUID) {
        record(state.activeID == id ? .deactivated(id: id) : .activated(id: id))
    }

    public func completeActive() {
        guard let id = state.activeID else { return }
        record(.completed(id: id))
    }

    public func cancelActive() {
        guard let id = state.activeID else { return }
        record(.canceled(id: id))
    }

    // MARK: Internals

    @discardableResult
    private func record(_ event: Event) -> Bool {
        guard state.accepts(event) else { return false }
        do {
            try log.append(LogEntry(timestamp: now(), event: event))
            state.apply(event)
            lastError = nil
            return true
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    static func clean(_ title: String) -> String {
        title.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}

extension Array {
    mutating func move(fromOffsets source: IndexSet, toOffset destination: Int) {
        let moving = source.map { self[$0] }
        let before = source.filter { $0 < destination }.count
        for i in source.reversed() { remove(at: i) }
        insert(contentsOf: moving, at: destination - before)
    }
}
