import EventKit
import AppKit
import CryptoKit

struct CalendarFailure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

let iso = ISO8601DateFormatter()
let localCalendar = Calendar.autoupdatingCurrent

func hasAccess(_ kind: EKEntityType) -> Bool {
    EKEventStore.authorizationStatus(for: kind) == .fullAccess
}

struct Entry: Identifiable {
    let id: String
    let title: String
    let source: String
    let date: Date?
    let end: Date?
    let allDay: Bool
    let reminder: Bool
    let location: String
    let url: URL?
    let repeats: Bool
    let priority: Int
    let alarm: String?
    let availability: String?
    let canDelete: Bool
    let birthday: Bool
    let color: NSColor

    init(_ item: EKCalendarItem) {
        let event = item as? EKEvent
        let due = (item as? EKReminder)?.dueDateComponents
        date = event?.startDate ?? due.flatMap { ($0.calendar ?? localCalendar).date(from: $0) }
        end = event?.endDate
        reminder = event == nil
        allDay = event?.isAllDay ?? (due?.hour == nil)
        id = item.calendarItemIdentifier + (event.map { String($0.startDate.timeIntervalSince1970) } ?? "")
        title = item.title ?? ""
        source = item.calendar.title
        location = item.location ?? ""
        url = item.url
        birthday = item.calendar.type == .birthday
        canDelete = item.calendar.allowsContentModifications && !birthday
        repeats = item.hasRecurrenceRules
        priority = (item as? EKReminder)?.priority ?? 0
        alarm = item.alarms?.first.map { alarm in
            if let date = alarm.absoluteDate { return date.formatted() }
            let minutes = Int(abs(alarm.relativeOffset) / 60)
            if minutes == 0 { return "At time of event" }
            let amount = minutes % 60 == 0 ? "\(minutes / 60) hr" : "\(minutes) min"
            return amount + (alarm.relativeOffset < 0 ? " before" : " after")
        }
        switch event?.availability {
        case .busy: availability = "Busy"
        case .free: availability = "Free"
        case .tentative: availability = "Tentative"
        case .unavailable: availability = "Unavailable"
        default: availability = nil
        }
        color = NSColor(cgColor: item.calendar.cgColor) ?? .systemBlue
    }
}

final class CalendarData {
    let store = EKEventStore()

    func agenda(from start: Date, to end: Date, includeOverdue: Bool = false) async -> [Entry] {
        var rows: [Entry] = []
        if hasAccess(.event) {
            let query = store.predicateForEvents(withStart: start, end: end, calendars: nil)
            rows = store.events(matching: query).map(Entry.init)
        }
        if hasAccess(.reminder) {
            let reminders = await openReminders()
            rows += reminders.map(Entry.init).filter { row in row.date.map { (includeOverdue || $0 >= start) && $0 < end } ?? true }
        }
        return rows.sorted { ($0.date ?? .distantFuture, $0.title) < ($1.date ?? .distantFuture, $1.title) }
    }

    func openReminders() async -> [EKReminder] {
        let query = store.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: nil)
        let reminders: [EKReminder] = await withCheckedContinuation { continuation in
            store.fetchReminders(matching: query) { continuation.resume(returning: $0 ?? []) }
        }
        return reminders
    }

    func createReminder(title: String, key: String, due: Date?, notes: String?) throws -> EKReminder {
        guard hasAccess(.reminder) else { throw CalendarFailure("请授权 Colendar 访问提醒事项") }
        let lookup = "reminder." + SHA256.hash(data: Data(key.utf8)).map { String(format:"%02x",$0) }.joined()
        if let id = UserDefaults.standard.string(forKey: lookup),
           let existing = store.calendarItem(withIdentifier: id) as? EKReminder {
            return existing
        }
        guard let list = store.defaultCalendarForNewReminders(), list.allowsContentModifications else {
            throw CalendarFailure("未找到可写的默认提醒列表")
        }
        let item = EKReminder(eventStore: store)
        item.calendar = list
        item.title = title
        item.notes = notes
        if let due {
            item.dueDateComponents = localCalendar.dateComponents([.calendar,.timeZone,.year,.month,.day,.hour,.minute,.second], from: due)
            item.addAlarm(EKAlarm(absoluteDate: due))
        }
        try store.save(item, commit: true)
        UserDefaults.standard.set(item.calendarItemIdentifier, forKey: lookup)
        return item
    }

    func delete(_ entry: Entry) throws {
        guard entry.canDelete else { throw CalendarFailure("此日历或提醒列表为只读") }
        if entry.reminder {
            guard let reminder = store.calendarItem(withIdentifier: entry.id) as? EKReminder,
                  reminder.calendar.allowsContentModifications else {
                throw CalendarFailure("提醒已移除或无法修改")
            }
            try store.remove(reminder, commit: true)
        } else {
            // Resolve the exact occurrence, including exceptions moved within a series.
            guard let start = entry.date else { throw CalendarFailure("找不到事件日期") }
            let query = store.predicateForEvents(withStart: start.addingTimeInterval(-1),
                                                 end: start.addingTimeInterval(1), calendars: nil)
            guard let event = store.events(matching: query).first(where: { Entry($0).id == entry.id }),
                  event.calendar.allowsContentModifications else {
                throw CalendarFailure("事件已变更或无法修改，请刷新后重试")
            }
            try store.remove(event, span: .thisEvent, commit: true)
        }
    }

    func setCompleted(_ completed: Bool, id: String) throws -> Bool {
        guard let reminder = store.calendarItem(withIdentifier:id) as? EKReminder else {
            throw CalendarFailure("找不到这条提醒事项")
        }
        guard reminder.isCompleted != completed else { return false }
        let previousDate = reminder.completionDate
        reminder.isCompleted = completed
        do {
            try store.save(reminder, commit: true)
            return true
        } catch {
            reminder.isCompleted = !completed
            reminder.completionDate = previousDate
            throw error
        }
    }

    func save(title: String, start: Date, end: Date, allDay: Bool, reminder: Bool, key: String? = nil) throws -> String {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, end > start else { throw CalendarFailure("请检查标题和起止时间") }
        guard hasAccess(reminder ? .reminder : .event) else { throw CalendarFailure("请在 Colendar 中授权系统访问") }
        if reminder {
            guard let list = store.defaultCalendarForNewReminders() else { throw CalendarFailure("未找到默认提醒列表") }
            let item = EKReminder(eventStore: store)
            item.calendar = list
            item.title = title
            item.dueDateComponents = localCalendar.dateComponents(allDay ? [.year,.month,.day] : [.year,.month,.day,.hour,.minute], from: start)
            try store.save(item, commit: true)
            return item.calendarItemIdentifier
        }
        guard let calendar = store.defaultCalendarForNewEvents else { throw CalendarFailure("未找到默认日历") }
        let event = EKEvent(eventStore: store)
        let lookup = key.map { "task." + SHA256.hash(data:Data($0.utf8)).map { String(format:"%02x",$0) }.joined() }
        if let lookup, let id = UserDefaults.standard.string(forKey:lookup), let existing = store.calendarItem(withIdentifier:id) as? EKEvent {
            return existing.calendarItemIdentifier
        }
        if let key {
            let marker = URL(string: "colendar://task/" + Data(key.utf8).base64EncodedString().replacingOccurrences(of: "/", with: "_"))
            let query = store.predicateForEvents(withStart: start, end: end, calendars: [calendar])
            if let existing = store.events(matching: query).first(where: { $0.url == marker }) { return existing.calendarItemIdentifier }
            event.url = marker
        }
        event.title = title
        event.calendar = calendar
        event.startDate = start
        event.endDate = end
        event.isAllDay = allDay
        try store.save(event, span: .thisEvent)
        if let lookup { UserDefaults.standard.set(event.calendarItemIdentifier,forKey:lookup) }
        return event.calendarItemIdentifier
    }
}
