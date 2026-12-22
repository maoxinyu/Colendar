import Foundation
import EventKit
import Darwin

enum Bridge {
    typealias Object = [String: Any]
    static let guidance = "For a requested Mac reminder use create_reminder only, never also create a calendar event. For other concrete actionable tasks for this user, call create_task so it is added to their default calendar. Use the user's date when specified. An unscheduled task becomes an all-day event today. Reuse the same task_id on retries. Do not turn implementation steps or suggestions into calendar events."
    static func schema(_ name: String, _ description: String, _ properties: [String: String], required: [String]) -> Object {
        ["name": name, "description": description, "inputSchema": ["type": "object", "properties": properties.mapValues { ["type": "string", "description": $0] }, "required": required, "additionalProperties": false] as Object]
    }
    static let definitions = [
        schema("list_reminders", "Read all incomplete system reminders across every list, including overdue and undated reminders.", [:], required:[]),
        schema("create_reminder", "Create a reminder in the default macOS Reminders list. A due timestamp sets an alarm. No calendar event is created.", ["title":"Reminder title","task_id":"Stable unique identifier, reuse on retries only","due":"Optional ISO 8601 timestamp with timezone for the due date and alarm. Omit for undated.","notes":"Optional notes"], required:["title","task_id"]),
        schema("list_agenda", "Read events from all system calendars in a date range and open reminders including undated ones. Returns authorization coverage.", ["start":"Inclusive ISO 8601 timestamp with offset", "end":"Exclusive ISO 8601 timestamp with offset (up to 366 days)"], required:["start","end"]),
        schema("create_task", guidance, ["title":"Task title", "task_id":"Stable unique source task identifier", "start":"Optional ISO 8601 timestamp including offset", "end":"Optional ISO 8601 end including offset"], required:["title","task_id"])
    ]
    static func json(_ object: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
    }
    static func date(_ value: Any?) throws -> Date {
        guard let text = value as? String, let date = iso.date(from: text) ?? (try? Date(text, strategy: .iso8601.time(includingFractionalSeconds: true))) else {
            throw CalendarFailure("Expected ISO 8601 date-time with timezone")
        }
        return date
    }
    static func reminderRow(_ item: EKReminder) -> Object {
        let entry = Entry(item)
        var row: Object = ["id":entry.id, "title":entry.title, "list":entry.source,
                           "completed":item.isCompleted, "has_time":!entry.allDay]
        row["due"] = entry.date.map(iso.string)
        row["alarm"] = item.alarms?.first?.absoluteDate.map(iso.string)
        row["notes"] = item.notes
        return row
    }

    static func call(_ name: String, args: Object, data: CalendarData) async throws -> String {
        switch name {
        case "list_reminders":
            guard hasAccess(.reminder) else { throw CalendarFailure("请授权 Colendar 访问提醒事项") }
            return try json(["items":await data.openReminders().map(reminderRow)])
        case "create_reminder":
            guard let title = (args["title"] as? String)?.trimmingCharacters(in:.whitespacesAndNewlines), !title.isEmpty,
                  let key = (args["task_id"] as? String)?.trimmingCharacters(in:.whitespacesAndNewlines), !key.isEmpty,
                  args["notes"] == nil || args["notes"] is String,
                  args.keys.allSatisfy({ ["title","task_id","due","notes"].contains($0) })
            else { throw CalendarFailure("请检查提醒标题、task_id 和参数") }
            let item = try data.createReminder(title:title, key:key, due:args["due"].map(date), notes:args["notes"] as? String)
            return try json(reminderRow(item))
        case "list_agenda":
            let start = try date(args["start"]), end = try date(args["end"])
            guard end > start, end.timeIntervalSince(start) <= 366*86400 else { throw CalendarFailure("Invalid date range") }
            guard hasAccess(.event) || hasAccess(.reminder) else { throw CalendarFailure("请授权 Colendar 访问日历和提醒事项，再重试") }
            let rows: [Object] = await data.agenda(from: start, to: end).map { entry in
                var row: Object = ["id":entry.id, "title":entry.title, "calendar":entry.source, "all_day":entry.allDay, "type":entry.reminder ? "reminder":"event"]
                row["start"] = entry.date.map(iso.string)
                row["end"] = entry.end.map(iso.string)
                return row
            }
            return try json(["events_access": hasAccess(.event), "reminders_access": hasAccess(.reminder), "items":rows] as Object)
        case "create_task":
            guard let title = args["title"] as? String, let key = args["task_id"] as? String, !key.isEmpty else { throw CalendarFailure("Missing title or task_id") }
            let allDay = args["start"] == nil
            guard !allDay || args["end"] == nil else { throw CalendarFailure("end requires start") }
            let start = try args["start"].map(date) ?? localCalendar.startOfDay(for: Date())
            let end = try args["end"].map(date) ?? (allDay ? localCalendar.date(byAdding: .day, value: 1, to: start)! : start.addingTimeInterval(3600))
            return try json(["id":data.save(title:title,start:start,end:end,allDay:allDay,reminder:false,key:key)])
        default: throw CalendarFailure("Unknown tool")
        }
    }

    static func run() async {
        while let line = readLine() {
            guard let request = (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? Object, let id = request["id"] else { continue }
            var response: Object = ["jsonrpc":"2.0","id":id]
            switch request["method"] as? String {
            case "initialize":
                response["result"] = ["protocolVersion":"2025-06-18","capabilities":["tools":[:] as Object],"serverInfo":["name":"Colendar","version":"0.1"],"instructions":guidance] as Object
            case "ping": response["result"] = Object()
            case "tools/list": response["result"] = ["tools":definitions]
            case "tools/call":
                do {
                    let params = request["params"] as? Object ?? [:]
                    let result = try LocalService.request(params["name"] as? String ?? "", arguments:params["arguments"] as? Object ?? [:])
                    response["result"] = ["content":[["type":"text","text":result]]]
                } catch {
                    response["result"] = ["isError":true,"content":[["type":"text","text":error.localizedDescription]]] as Object
                }
            default: response["error"] = ["code":-32601,"message":"Method not found"] as Object
            }
            if let output = try? json(response) { print(output); fflush(stdout) }
        }
    }
}
