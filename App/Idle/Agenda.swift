import EventKit
import SwiftUI

/* The agenda is Apple's Reminders: added from the phone, the Mac, Siri or
   the iPad, and kept in step by iCloud, which an app signed with a free
   Apple ID can't do with lists of its own. The idle screen shows what is
   left to do, soonest due first, and ticks things off. Which list it shows
   is picked in Settings; all of them until then. */
@MainActor @Observable
final class Agenda {
    static let shared = Agenda()

    struct Item: Identifiable, Equatable {
        let id: String
        let title: String
        let due: Date?
        var done = false
    }

    enum Access { case unasked, allowed, refused }

    private(set) var items: [Item] = []
    private(set) var access = Agenda.currentAccess()
    private(set) var lists: [(id: String, title: String)] = []

    static let listKey = "idleRemindersList"
    private let store = EKEventStore()
    private var listening = false

    private static func currentAccess() -> Access {
        switch EKEventStore.authorizationStatus(for: .reminder) {
        case .fullAccess: .allowed
        case .notDetermined: .unasked
        default: .refused
        }
    }

    func start() {
        access = Self.currentAccess()
        guard access == .allowed else { return }
        if !listening {
            listening = true
            NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { _ in
                MainActor.assumeIsolated { _ = Task { await Agenda.shared.fetch() } }
            }
        }
        Task { await fetch() }
    }

    func ask() async {
        _ = try? await store.requestFullAccessToReminders()
        start()
    }

    func fetch() async {
        guard access == .allowed else { return }
        let all = store.calendars(for: .reminder)
        lists = all.map { ($0.calendarIdentifier, $0.title) }.sorted { $0.1 < $1.1 }
        let chosen = UserDefaults.standard.string(forKey: Self.listKey) ?? ""
        let calendars = chosen.isEmpty ? all : all.filter { $0.calendarIdentifier == chosen }
        let predicate = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil,
                                                              calendars: calendars.isEmpty ? all : calendars)
        let found: [Item] = await withCheckedContinuation { done in
            store.fetchReminders(matching: predicate) { reminders in
                let items = (reminders ?? []).map { r in
                    Item(id: r.calendarItemIdentifier, title: r.title ?? "",
                         due: r.dueDateComponents.flatMap { Calendar.current.date(from: $0) })
                }
                done.resume(returning: items)
            }
        }
        items = found.sorted { a, b in
            switch (a.due, b.due) {
            case let (x?, y?): x < y
            case (_?, nil): true
            case (nil, _?): false
            default: a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
        }
    }

    /// Ticked off: shown ticked for a moment, then gone.
    func complete(_ item: Item) {
        guard let reminder = store.calendarItem(withIdentifier: item.id) as? EKReminder else { return }
        reminder.isCompleted = true
        do {
            try store.save(reminder, commit: true)
        } catch {
            return
        }
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i].done = true }
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.snappy) { items.removeAll { $0.id == item.id } }
        }
    }
}
