import SwiftUI
import EventKit
private typealias Stored<T> = SwiftUI.State<T>

private let ink = Color(white:0.13)
private let paper = Color(white:0.969)
private let secondaryInk = Color(white:0.69)

struct AgendaView: View {
    @Stored private var data = CalendarData()
    @Stored private var day = MiniDate.start(Date())
    // Only explicit navigation changes the seven-day query and scroll identity.
    @Stored private var readingDay: Date?
    @Stored private var completedIDs: [String] = []
    @Stored private var resetScroll = false
    @Stored private var agendaBounds = CGRect.zero
    @Stored private var entries: [Entry] = []
    @Stored private var marks: [Date:[Entry]] = [:]
    @Stored private var revision = 0
    @Stored private var selected: String?
    @Stored private var searching = false
    @Stored private var composing = false
    @Stored private var message = ""
    @Stored private var composingReminder = false

    @AppStorage("weatherCity") private var city = "北京"
    @Stored private var forecast: [String:Forecast] = [:]
    @Stored private var now = Date()

    private var days: [Date] { (0..<7).map { MiniDate.plus(.day,$0,day) } }
    private func items(on date:Date?) -> [Entry] {
        entries.filter { entry in
            guard let date, let start = entry.date else { return entry.date == nil && date == nil }
            if entry.reminder && MiniDate.calendar.isDateInToday(date) && start < day {
                return true
            }
            if MiniDate.calendar.isDate(start,inSameDayAs:date) { return true }
            if entry.reminder { return false }
            return start < date && (entry.end ?? start) > date
        }.sorted { left,right in
            let lhs = left.allDay && !left.reminder
            let rhs = right.allDay && !right.reminder
            return lhs && !rhs
        }
    }

    var body: some View {
        VStack(spacing:0) {
            header
            agendaList
            if !message.isEmpty { Text(message).font(.miSans(10)).padding(5).foregroundStyle(.white).background(ink) }
        }.font(.miSans()).preferredColorScheme(.light)
        .task(id:city) {
            forecast = [:]
            while !Task.isCancelled && !city.isEmpty {
                if let values = try? await Forecast.load(city:city), !Task.isCancelled { forecast = values }
                try? await Task.sleep(for:.seconds(forecast.isEmpty ? 300 : 3600))
            }
        }
        .onReceive(Timer.publish(every:60,on:.main,in:.common).autoconnect()) { tick in
            if !MiniDate.calendar.isDate(tick,inSameDayAs:now) {
                if day == MiniDate.start(now) { day = MiniDate.start(tick) }
                revision += 1
            }
            now = tick
        }
        .sheet(isPresented:$composing) {
            AgendaSheet(title: composingReminder ? "新增提醒" : "新增日历事件") {
                Composer(day:readingDay ?? day,reminder:$composingReminder) { title,start,end,allDay,reminder in
                    do {
                        _ = try data.save(title:title,start:start,end:end,allDay:allDay,reminder:reminder)
                        day = MiniDate.start(start); composing = false; message = ""; revision += 1
                    } catch { message = error.localizedDescription }
                }
                if !message.isEmpty { Text(message).foregroundStyle(.red) }
            }
        }
        .sheet(isPresented: $searching) {
            AgendaSheet(title: "搜索") {
                AgendaSearch(days: days, items: items) { entry in
                    try data.delete(entry)
                    revision += 1
                }
            }
        }
        .task(id:"\(day.timeIntervalSince1970)/\(revision)") {
            let first = MiniDate.firstCell(day)
            let end = MiniDate.plus(.day, 42, MiniDate.firstCell(MiniDate.plus(.day, 6, day)))
            let rows = await data.agenda(from:first,to:end,includeOverdue:true)
            guard !Task.isCancelled else { return }
            entries = rows
            var index: [Date:[Entry]] = [:]
            for entry in rows {
                guard let start = entry.date, !entry.reminder || start >= first else { continue }
                var cursor = max(first,MiniDate.start(start))
                repeat {
                    if cursor < end { index[cursor,default:[]].append(entry) }
                    cursor = MiniDate.plus(.day,1,cursor)
                } while cursor < end && cursor < (entry.end ?? start)
            }
            marks = index
        }
        .onChange(of:day) { _,_ in selected = nil; readingDay = nil }
        .onReceive(NotificationCenter.default.publisher(for: AgendaWindow.undoCompletion)) { _ in
            undoCompletion()
        }
        .onReceive(NotificationCenter.default.publisher(for:.EKEventStoreChanged)) { _ in revision += 1 }
        .onReceive(NotificationCenter.default.publisher(for:NSApplication.didBecomeActiveNotification)) { _ in revision += 1 }
    }
    private func goToToday() {
        selected = nil
        navigate(to: MiniDate.start(Date()))
    }

    private func navigate(to date: Date) {
        readingDay = nil
        day = date
        resetScroll.toggle()
    }

    private func compose(reminder: Bool) {
        message = ""
        composingReminder = reminder
        composing = true
    }

    private func toolbarButton(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 17))
                .frame(width: 24, height: 28)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .help(label)
    }

    @ViewBuilder private var header: some View {
        HStack(spacing:7) {
            Spacer(minLength: 0)
            toolbarButton("calendar.badge.plus", "新增日历事件") { compose(reminder: false) }
            toolbarButton("plus.circle", "新增提醒") { compose(reminder: true) }
            toolbarButton("magnifyingglass", "搜索") { searching = true }
        }.padding(.trailing,14).foregroundStyle(.gray).buttonStyle(.plain).frame(height:50).background(paper)
        .contextMenu {
            Button("Today", action: goToToday)
            Button("New event or reminder") { compose(reminder: false) }
            Picker("天气城市",selection:$city) {
                ForEach(Forecast.cities.keys.sorted(),id:\.self) { Text($0) }
                Text("关闭天气").tag("")
            }
            Link("Weather by Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)
            Link("界面字体 · MiSans", destination: URL(string: "https://hyperos.mi.com/font/download")!)
            Divider()
            Button("Quit Colendar") { NSApp.terminate(nil) }
        }
        MiniCalendar(day: Binding(get: { readingDay ?? day }, set: navigate),
                     marks: marks, goToToday: goToToday).background(paper)
    }

    @ViewBuilder private var agendaList: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:0) {
                ForEach([EKEntityType.event,.reminder],id:\.rawValue) { kind in
                    if !hasAccess(kind) {
                        Button(kind == .event ? "允许访问系统日历":"允许访问提醒事项") { Task { await authorize(kind) } }.buttonStyle(.borderedProminent).tint(.blue).environment(\.colorScheme,.dark).padding(8)
                    }
                }
                ForEach(days,id:\.self) { date in
                    let rows = items(on:date)
                    dayHeader(date).padding(.top, date == day ? 3 : 8)
                        .background {
                            GeometryReader { header in
                                Color.clear.preference(key: DayOffsets.self, value: [
                                    date: header.frame(in: .named("agendaViewport")).minY
                                ])
                            }
                        }
                    ForEach(rows) { entry in row(entry,section:date) }
                }
                let undated = items(on:nil)
                if !undated.isEmpty {
                    Text("NO DUE DATE").font(.miSans(13, .bold)).foregroundStyle(secondaryInk).padding(.horizontal,15).padding(.top,18)
                    ForEach(undated) { entry in row(entry,section:nil) }
                }
            }.padding(.bottom,8)
                .onPreferenceChange(DayOffsets.self) { offsets in
                    let visible = offsets.filter { $0.value <= 1 }.keys.max() ?? offsets.keys.min()
                    readingDay = visible == day ? nil : visible
                }
                .onGeometryChange(for: CGRect.self) { content in
                    content.frame(in: .named("agendaViewport"))
                } action: { bounds in
                    agendaBounds = bounds
                }
        }
        .coordinateSpace(name: "agendaViewport")
        .overlay { AgendaThumb(content: agendaBounds).allowsHitTesting(false) }
        .id(day).id(resetScroll).frame(maxWidth:.infinity,maxHeight:.infinity).background(ink)
    }

    private func dayHeader(_ date:Date) -> some View {
        let today = MiniDate.calendar.isDateInToday(date)
        let name = today ? "TODAY" : MiniDate.calendar.isDateInTomorrow(date) ? "TOMORROW" : MiniDate.english(date,"EEEE").uppercased()
        return HStack(alignment: .firstTextBaseline, spacing: 4) {
            Text(name).font(.miSans(13, .regular))
            Text(MiniDate.text(date, "date")).font(.miSans(13, .light))
            Spacer(minLength: 2)
            if let weather = forecast[MiniDate.text(date, "date")] {
                Text("\(weather.high)°/\(weather.low)°").foregroundStyle(secondaryInk)
                let night = today && !(6..<18).contains(MiniDate.calendar.component(.hour,from:now))
                Image(systemName: weather.symbol(night: night))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(weather.code < 2 ? .orange : .white, .yellow, .cyan)
                    .font(.system(size: 13))
                    .frame(width: 19)
                    .help(city + " · Open-Meteo")
            }
        }
        .font(.miSans(13, .regular))
        .foregroundStyle(today ? Color(red:0,green:0.6,blue:1) : secondaryInk)
            .padding(.horizontal,15).frame(height:32)
            .overlay(alignment:.bottom) { if today { Color.white.opacity(0.08).frame(height:0.5) } }
    }
    private func row(_ entry:Entry,section:Date?) -> some View {
        let key = entry.id + String(section?.timeIntervalSince1970 ?? 0)
        return MiniRow(entry:entry,selected:selected == key,openDetails:{ selected = key },complete:{ complete(entry) })
            .popover(isPresented:Binding(get:{ selected == key },set:{ if !$0 && selected == key { selected = nil } }),attachmentAnchor:.rect(.bounds),arrowEdge:.leading) {
                EntryDetails(entry: entry) {
                    try data.delete(entry)
                    selected = nil
                    message = ""
                    revision += 1
                }.preferredColorScheme(.light)
            }
    }
    private func authorize(_ kind:EKEntityType) async {
        do {
            let allowed = try await (kind == .event ? data.store.requestFullAccessToEvents() : data.store.requestFullAccessToReminders())
            message = allowed ? "" : "请在系统设置中允许 Colendar 访问"
        } catch { message = error.localizedDescription }
        revision += 1
    }
    private func complete(_ entry:Entry) {
        do {
            if try data.setCompleted(true, id: entry.id) {
                completedIDs.append(entry.id)
            }
            message = ""
            revision += 1
        } catch { message = error.localizedDescription }
    }

    private func undoCompletion() {
        guard let id = completedIDs.last else { return }
        do {
            _ = try data.setCompleted(false, id: id)
            completedIDs.removeLast()
            message = ""
            revision += 1
        } catch { message = error.localizedDescription }
    }
}

private struct DayOffsets: PreferenceKey {
    static let defaultValue: [Date: CGFloat] = [:]
    static func reduce(value: inout [Date: CGFloat], nextValue: () -> [Date: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, latest in latest })
    }
}

private struct AgendaThumb: View {
    let content: CGRect

    // Leave wheel and thumb tracking to the native scroller underneath.
    var body: some View {
        GeometryReader { viewport in
            let height = viewport.size.height
            let overflow = content.height - height
            if overflow > 0 {
                let track = max(0, height - 6)
                let length = max(22, track * height / content.height)
                let progress = min(1, max(0, -content.minY / overflow))
                ink.frame(width: 15, height: height)
                    .overlay(alignment: .top) {
                        Capsule().fill(Color(white: 0.095))
                            .frame(width: 3, height: length)
                            .offset(y: 3 + (track - length) * progress)
                    }
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }
}

private struct BirthdayGift: View {
    var body: some View {
        ZStack {
            Image(systemName: "gift.fill").font(.system(size: 12)).foregroundStyle(.red)
            ZStack {
                RoundedRectangle(cornerRadius: 1).fill(.white).frame(width: 10, height: 8)
                Rectangle().fill(.red).frame(width: 1.5, height: 8)
                Rectangle().fill(.red).frame(width: 11, height: 1.5).offset(y: -0.5)
            }.offset(y: 2)
        }.fixedSize()
    }
}

private struct MiniRow:View {
    let entry:Entry
    let selected:Bool
    let openDetails:()->Void
    let complete:()->Void
    @Stored private var hovered = false
    private var overdue:Bool {
        entry.reminder && (entry.date ?? .distantFuture) < MiniDate.start(Date())
    }
    private var time:String? {
        guard let start = entry.date else { return nil }
        if overdue { return MiniDate.english(start,entry.allDay ? "MMM d" : "MMM d 'at' HH:mm") }
        guard !entry.allDay else { return nil }
        let first = MiniDate.text(start,"time")
        guard !entry.reminder,let end = entry.end else { return first }
        let last = MiniDate.calendar.isDate(start,inSameDayAs:end) ? "" : MiniDate.english(end,"MMM d") + " "
        return first + " – " + last + MiniDate.text(end,"time")
    }
    var body:some View {
        ZStack(alignment:.topLeading) {
            Button(action:openDetails) {
                if entry.allDay && !entry.reminder && !entry.birthday {
                    Text(entry.title).font(.miSans(13, .medium)).foregroundStyle(.white)
                        .padding(.horizontal,6).frame(minHeight:18).background(Color(nsColor:entry.color),in:RoundedRectangle(cornerRadius:5))
                        .padding(.leading,5).padding(.vertical,2).frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                } else {
                    HStack(alignment: .top, spacing: 8) {
                        Group {
                            if entry.reminder {
                                Color.clear
                            } else if entry.birthday {
                                BirthdayGift()
                            } else {
                                Circle().fill(selected ? .white : Color(nsColor: entry.color))
                                    .frame(width: 9, height: 9)
                            }
                        }.frame(width: 11, height: firstLineHeight)
                        labels
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 6).padding(.vertical, 3.5)
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
            }.buttonStyle(.plain)
            if entry.reminder {
                Button(action:complete) {
                    RoundedRectangle(cornerRadius: 2.5).strokeBorder(lineWidth: 1)
                        .frame(width: 9, height: 9)
                        .frame(width: 11, height: firstLineHeight)
                        .padding(.leading, 6).padding(.top, 3.5)
                        .frame(width:24,height:26,alignment:.topLeading).contentShape(Rectangle())
                }.buttonStyle(.plain).foregroundStyle(selected ? .white : Color(nsColor:entry.color))
                    .accessibilityLabel("完成提醒：" + entry.title).help("标记为已完成")
            }
        }.background(selected ? Color(nsColor:entry.color) : hovered ? Color(white:0.175) : .clear,in:RoundedRectangle(cornerRadius:7))
            .onHover { hovered = $0 }.padding(.horizontal,10).padding(.vertical,0.5)
    }

    private var firstLineHeight: CGFloat { time == nil ? 16 : 14 }

    private var labels:some View {
        VStack(alignment:.leading,spacing:3) {
                if let time {
                    HStack(spacing:5) {
                        Text(time)
                        if entry.repeats { Image(systemName:"arrow.triangle.2.circlepath").font(.system(size:9)) }
                    }.frame(height: firstLineHeight).font(.miSans(11.5, .regular)).foregroundStyle(selected ? .white : overdue ? Color(red:0.95,green:0.12,blue:0.12) : secondaryInk)
                }
                Text(entry.title).font(.miSans(12.5, .medium)).foregroundStyle(.white).fixedSize(horizontal:false,vertical:true)
                if !entry.location.isEmpty { Text(entry.location).font(.miSans(11, .light)).foregroundStyle(selected ? .white : secondaryInk) }
            }

    }
}

private struct EntryDetails:View {
    let entry: Entry
    let delete: () throws -> Void
    @Stored private var confirming = false
    @Stored private var deletionError: String?

    private var deleteLabel: String { entry.reminder ? "删除提醒" : "删除日历事件" }

    private var confirmation: String {
        if entry.reminder && entry.repeats { return "删除这条重复提醒及后续重复？" }
        if entry.repeats { return "只删除这一次日历事件？" }
        return entry.reminder ? "从系统提醒事项中删除？" : "从系统日历中删除？"
    }

    private func field(_ label:String,_ value:String) -> some View {
        GridRow { Text(label).foregroundStyle(.secondary);Text(value).textSelection(.enabled) }
    }
    var body:some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(alignment: .top, spacing: 8) {
                if entry.reminder {
                    RoundedRectangle(cornerRadius: 3).stroke(Color(nsColor: entry.color))
                        .frame(width: 12, height: 12).padding(.top, 5)
                }
                Text(entry.title).font(.miSans(16, .semibold))
                    .fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                Spacer(minLength: 0)
                Button {
                    deletionError = nil
                    confirming = true
                } label: {
                    Image(systemName: "trash.fill").font(.system(size: 13))
                        .foregroundStyle(entry.canDelete ? Color.red : .gray)
                        .frame(width: 26, height: 26)
                        .background((entry.canDelete ? Color.red : .gray).opacity(0.1), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!entry.canDelete || confirming)
                .accessibilityLabel(deleteLabel)
                .help(entry.canDelete ? deleteLabel : "只读，无法删除")
            }
            if confirming {
                VStack(alignment: .leading, spacing: 8) {
                    Text(confirmation).font(.miSans(12))
                    HStack {
                        Spacer()
                        Button("取消") { confirming = false }
                        Button("删除", role: .destructive) {
                            do { try delete() }
                            catch {
                                deletionError = error.localizedDescription
                                confirming = false
                            }
                        }.buttonStyle(.borderedProminent).tint(.red)
                    }
                }
            }
            if let deletionError { Text(deletionError).font(.miSans(10)).foregroundStyle(.red) }
            if !entry.reminder { Text(entry.location.isEmpty ? "No location" : entry.location).foregroundStyle(.secondary) }
            Divider()
            Grid(alignment:.leading,horizontalSpacing:12,verticalSpacing:7) {
                if entry.reminder {
                    if let start = entry.date { field("remind me",MiniDate.english(start,entry.allDay ? "yyyy/M/d":"yyyy/M/d     HH:mm")) }
                } else {
                    field("all-day",entry.allDay ? "Yes":"No")
                    if let start = entry.date { field("starts",MiniDate.english(start,entry.allDay ? "yyyy/M/d":"yyyy/M/d     HH:mm")) }
                    if let end = entry.end { field("ends",MiniDate.english(entry.allDay ? MiniDate.plus(.day,-1,end):end,entry.allDay ? "yyyy/M/d":"yyyy/M/d     HH:mm")) }
                }
                GridRow {
                    Text(entry.reminder ? "list":"calendar").foregroundStyle(.secondary)
                    HStack(spacing:5) { Circle().fill(Color(nsColor:entry.color)).frame(width:10,height:10);Text(entry.source) }
                }
                if entry.reminder { field("repeat",entry.repeats ? "Recurring":"None");field("priority",entry.priority == 0 ? "None":String(entry.priority)) }
                if let alarm = entry.alarm { field("alert",alarm) }
                if let availability = entry.availability { field("show as",availability) }
            }.font(.miSans(13))
            if let url = entry.url { Divider(); Text(url.absoluteString).font(.miSans(13, .light)).foregroundStyle(.blue).textSelection(.enabled).fixedSize(horizontal:false,vertical:true) }
        }.font(.miSans()).padding(15).frame(width:288,alignment:.leading).background(.white)
    }
}

private struct AgendaSheet<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(title).font(.miSans(13, .bold))
                Spacer()
                Button("Close") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            content()
        }
        .font(.miSans())
        .padding()
        .frame(width: 350)
    }
}

private struct AgendaSearch: View {
    let days: [Date]
    let items: (Date?) -> [Entry]
    let delete: (Entry) throws -> Void
    @Stored private var query = ""
    @Stored private var selection: String?
    @FocusState private var focused: Bool

    private var matches: [Entry] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return [] }
        var seen = Set<String>()
        return (days.flatMap { items($0) } + items(nil)).filter { entry in
            seen.insert(entry.id).inserted && (entry.title.localizedCaseInsensitiveContains(term)
                || entry.location.localizedCaseInsensitiveContains(term))
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("搜索标题或地点", text: $query)
                .focused($focused)
                .onAppear { focused = true }
            let results = matches
            if results.isEmpty {
                Text(query.isEmpty ? "搜索当前七天的日程和无截止日期的提醒" : "未找到匹配的事项")
                    .font(.miSans(12)).foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(results) { entry in
                            Button { selection = entry.id } label: {
                                HStack(alignment: .top, spacing: 8) {
                                    Image(systemName: entry.reminder ? "checklist" : "calendar")
                                        .foregroundStyle(Color(nsColor: entry.color))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(entry.title).font(.miSans(13, .medium))
                                        Text(entry.date.map { MiniDate.english($0, entry.allDay ? "yyyy-MM-dd" : "yyyy-MM-dd HH:mm") } ?? "无截止日期")
                                            .font(.miSans(10)).foregroundStyle(.secondary)
                                        if !entry.location.isEmpty {
                                            Text(entry.location).font(.miSans(10)).foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                .padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .popover(isPresented: Binding(get: { selection == entry.id }, set: { if !$0 { selection = nil } }), arrowEdge: .leading) {
                                EntryDetails(entry: entry) {
                                    try delete(entry)
                                    selection = nil
                                }.preferredColorScheme(.light)
                            }
                            Divider()
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding()
        .frame(height: 260)
    }
}
