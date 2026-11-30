import Foundation
import Testing
@testable import LockInCore

private func tempLog() -> EventLog {
    EventLog(url: FileManager.default.temporaryDirectory
        .appendingPathComponent(UUID().uuidString).appendingPathComponent("events.jsonl"))
}

@MainActor
@Suite struct StoreTests {
    @Test func completeUnsetsActiveAndRemovesFromList() {
        let store = FocusStore(log: tempLog())
        let a = store.add(title: "Ship v1")!
        store.add(title: "Write docs")
        store.activate(a)
        #expect(store.active?.title == "Ship v1")

        store.completeActive()
        #expect(store.active == nil)
        #expect(store.focuses.map(\.title) == ["Write docs"])
    }

    @Test func selectingActiveFocusUnlocksItAndIsLogged() {
        let log = tempLog()
        let store = FocusStore(log: log)
        let a = store.add(title: "A")!
        let b = store.add(title: "B")!
        store.toggle(a)
        #expect(store.active?.id == a)
        store.toggle(b)
        #expect(store.active?.id == b)
        store.toggle(b)
        #expect(store.active == nil)
        #expect(store.focuses.count == 2) // still open, just unlocked
        #expect(log.readAll().last?.event == .deactivated(id: b))
        #expect(FocusStore(log: log).active == nil) // survives replay
    }

    @Test func cancelUnsetsActive() {
        let store = FocusStore(log: tempLog())
        store.activate(store.add(title: "A")!)
        store.cancelActive()
        #expect(store.active == nil)
        #expect(store.focuses.isEmpty)
    }

    @Test func completeWithoutActiveIsNoOpAndNotLogged() {
        let log = tempLog()
        let store = FocusStore(log: log)
        store.add(title: "A")
        store.completeActive()
        #expect(log.readAll().count == 1)
    }

    @Test func removingActiveClearsIt() {
        let store = FocusStore(log: tempLog())
        let a = store.add(title: "A")!
        store.activate(a)
        store.remove(a)
        #expect(store.active == nil)
    }

    @Test func renameAndReorder() {
        let store = FocusStore(log: tempLog())
        let a = store.add(title: "A")!
        store.add(title: "B")
        store.add(title: "C")
        store.rename(a, to: "  Alpha   one ")
        store.move(fromOffsets: IndexSet(integer: 0), toOffset: 3)
        #expect(store.focuses.map(\.title) == ["B", "C", "Alpha one"])
    }

    @Test func blankTitlesRejected() {
        let store = FocusStore(log: tempLog())
        #expect(store.add(title: "   ") == nil)
        #expect(store.focuses.isEmpty)
    }

    @Test func stateSurvivesRestartByReplayingLog() {
        let log = tempLog()
        let first = FocusStore(log: log)
        let a = first.add(title: "A")!
        first.add(title: "B")
        first.activate(a)

        let second = FocusStore(log: log)
        #expect(second.focuses.map(\.title) == ["A", "B"])
        #expect(second.active?.id == a)
    }

    @Test func historyIsAppendOnlyAndTimestamped() {
        let log = tempLog()
        let store = FocusStore(log: log)
        let a = store.add(title: "A")!
        store.activate(a)
        store.completeActive()

        let before = try! Data(contentsOf: log.url)
        store.add(title: "B")
        let after = try! Data(contentsOf: log.url)
        #expect(after.starts(with: before)) // earlier bytes never change

        let entries = log.readAll()
        #expect(entries.map(\.event) == [
            .added(id: a, title: "A"), .activated(id: a), .completed(id: a),
            .added(id: entries[3].event.id!, title: "B"),
        ])
        #expect(entries.map(\.timestamp) == entries.map(\.timestamp).sorted())
    }
}

@Suite struct LogTests {
    @Test func appendRecoversFromTruncatedLastLine() throws {
        let log = tempLog()
        let id = UUID()
        try log.append(LogEntry(timestamp: Date(), event: .added(id: id, title: "A")))
        let handle = try FileHandle(forWritingTo: log.url)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data("{\"ts\":\"2026-".utf8)) // crash mid-write
        try handle.close()

        try log.append(LogEntry(timestamp: Date(), event: .activated(id: id)))
        #expect(log.readAll().map(\.event) == [.added(id: id, title: "A"), .activated(id: id)])
    }

    @Test func lineFormatIsFlatJSON() throws {
        let log = tempLog()
        let id = UUID()
        try log.append(LogEntry(timestamp: Date(timeIntervalSince1970: 0), event: .activated(id: id)))
        let text = try String(contentsOf: log.url, encoding: .utf8)
        #expect(text.contains("\"ts\":\"1970-01-01T00:00:00.000Z\""))
        #expect(text.contains("\"type\":\"activated\""))
        #expect(text.hasSuffix("\n"))
    }
}

private extension Event {
    var id: UUID? {
        switch self {
        case let .added(id, _), let .renamed(id, _), .removed(let id),
             .activated(let id), .deactivated(let id), .completed(let id), .canceled(let id): id
        case .reordered: nil
        }
    }
}
