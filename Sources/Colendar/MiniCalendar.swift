import SwiftUI

enum MiniDate {
    static var calendar: Calendar {
        var c = Calendar(identifier:.gregorian)
        c.timeZone = .autoupdatingCurrent
        c.firstWeekday = 2
        c.minimumDaysInFirstWeek = 4
        return c
    }
    static func plus(_ component: Calendar.Component, _ amount: Int, _ date: Date) -> Date {
        calendar.date(byAdding:component,value:amount,to:date)!
    }
    static func start(_ date: Date) -> Date { calendar.startOfDay(for:date) }
    static func firstCell(_ day: Date) -> Date {
        let first = calendar.dateInterval(of:.month,for:day)!.start
        return calendar.dateInterval(of:.weekOfYear,for:first)!.start
    }
    static func text(_ date:Date, _ format:String) -> String {
        date.formatted(Date.VerbatimFormatStyle(format:format == "time" ? "\(hour:.twoDigits(clock:.twentyFourHour, hourCycle:.zeroBased)):\(minute:.twoDigits)" : "\(year:.defaultDigits)-\(month:.twoDigits)-\(day:.twoDigits)",locale:Locale(identifier:"en_US_POSIX"),timeZone:.autoupdatingCurrent,calendar:calendar))
    }
    static func english(_ date:Date, _ pattern:String) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter.string(from:date)
    }
}
struct MiniCalendar: View {
    @Binding var day: Date
    let marks: [Date:[Entry]]
    let goToToday: () -> Void
    private func indicators(_ date:Date) -> [Entry] {
        let items = marks[date] ?? []
        let reminder = items.first(where: { $0.reminder })
        var events = Array(items.filter { !$0.reminder }.prefix(reminder == nil ? 4 : 3))
        if let reminder { events.append(reminder) }
        return events
    }
    private func cell(_ date:Date,selected:Bool,col:CGFloat) -> some View {
        Button { day = date } label:{
            ZStack {
                if selected {
                    RoundedRectangle(cornerRadius:6,style:.continuous)
                        .fill(Color(red:0,green:0.58,blue:1))
                        .frame(width:min(33,col-2),height:26)
                }
                VStack(spacing:0) {
                    Text(String(MiniDate.calendar.component(.day,from:date))).font(.miSans(selected ? 14 : 12, .regular))
                    HStack(spacing:1.4) {
                        ForEach(indicators(date)) { entry in
                            if entry.reminder { Image(systemName:"checkmark").font(.system(size:5,weight:.bold)).foregroundStyle(selected ? .white : .gray) }
                            else { Circle().fill(selected ? .white : Color(nsColor:entry.color)).frame(width:4,height:4) }
                        }
                    }.frame(height:4)
                }.offset(y:selected ? 0 : 1.5)
            }.frame(width:col,height:26).offset(x:1).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(selected ? Color.white : MiniDate.calendar.isDate(date,equalTo:day,toGranularity:.month) ? Color(white:0.10) : Color(white:0.59))
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:5) {
                Button(action: goToToday) {
                    HStack(spacing: 5) {
                        Text(MiniDate.english(day, "MMM")).font(.miSans(28, .semibold))
                        Text(MiniDate.english(day, "yyyy")).font(.miSans(28))
                            .foregroundStyle(Color(red: 0.93, green: 0.12, blue: 0.12))
                    }
                    .frame(height: 39)
                    .contentShape(Rectangle())
                }
                .help("回到今天")
                .accessibilityLabel("回到今天")
                Spacer(minLength:0)
                ForEach([-1,1],id:\.self) { delta in
                    Button { day = MiniDate.plus(.month,delta,day) } label:{
                        Image(systemName:delta == -1 ? "chevron.left":"chevron.right").font(.system(size:14,weight:.bold)).frame(width:24,height:25)
                    }.foregroundStyle(.gray).accessibilityLabel(delta == -1 ? "Previous month":"Next month")
                }
            }.buttonStyle(.plain).padding(.leading,13).padding(.trailing,13).frame(height:39)
            GeometryReader { geo in
                let weekWidth: CGFloat = 25
                let col = (geo.size.width-weekWidth-6)/7
                let first = MiniDate.firstCell(day)
                VStack(spacing:0) {
                    HStack(spacing:0) {
                        Text("CW").frame(width:weekWidth)
                        ForEach(0..<7) { index in
                            Text(["MON","TUE","WED","THU","FRI","SAT","SUN"][index])
                                .foregroundStyle(MiniDate.calendar.component(.weekday,from:day) == (index+1)%7+1 ? Color(red:0,green:0.58,blue:1) : Color.gray)
                                .frame(width:col)
                        }
                    }.font(.miSans(10, .semibold)).foregroundStyle(Color(white:0.59)).frame(height:25)
                    ForEach(0..<6) { week in
                        let monday = MiniDate.plus(.day,week*7,first)
                        let selectedWeek = MiniDate.calendar.isDate(monday,equalTo:day,toGranularity:.weekOfYear)
                        HStack(spacing:0) {
                            Text(String(MiniDate.calendar.component(.weekOfYear,from:monday))).font(.miSans(10))
                                .foregroundStyle(selectedWeek ? Color(red:0,green:0.58,blue:1) : .gray).frame(width:weekWidth)
                            ForEach(0..<7) { index in
                                let date = MiniDate.plus(.day,index,monday)
                                let selected = MiniDate.calendar.isDate(date,inSameDayAs:day)
                                cell(date,selected:selected,col:col)
                            }
                        }.frame(height:26).background {
                            if selectedWeek { RoundedRectangle(cornerRadius:5).fill(Color.black.opacity(0.05)).frame(width:geo.size.width,height:22).offset(x:3) }
                        }
                    }
                }.overlay(alignment:.leading) { Rectangle().fill(Color.gray.opacity(0.25)).frame(width:1,height:153).offset(x:weekWidth,y:11).allowsHitTesting(false) }
            }.padding(.horizontal,10).frame(height:181)
        }.foregroundStyle(Color(white:0.10)).padding(.bottom,9)
    }
}
