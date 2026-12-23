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
    let goToToday: () -> Void
    private let rowHeight: CGFloat = 35
    private let rowSpacing: CGFloat = 3
    private var gridHeight: CGFloat { 6 * (rowHeight + rowSpacing) }

    private func cell(_ date:Date,selected:Bool,col:CGFloat) -> some View {
        let cal = MiniDate.calendar
        let current = cal.isDate(date,equalTo:day,toGranularity:.month)
        let lunar = LunarDay(date, calendar:cal)
        let tint = lunar.style == .festival ? Color.red :
            lunar.style == .seasonal ? Color(red:0,green:0.57,blue:0.71) : Color(white:0.38)
        return Button { day = date } label: {
            VStack(spacing:0) {
                Text(String(cal.component(.day,from:date)))
                    .font(.miSans(selected ? 14 : 12))
                    .foregroundStyle(selected ? .white : Color(white:0.10))
                    .frame(height:17)
                Text(lunar.text).font(.miSans(9))
                    .lineLimit(1).minimumScaleFactor(0.8)
                    .foregroundStyle(selected ? .white : tint)
                    .frame(width:col-3,height:12)
            }
            .frame(width:col-2,height:rowHeight-2)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius:6,style:.continuous)
                        .fill(Color(red:0,green:0.58,blue:1))
                }
            }
            .overlay(alignment:.topTrailing) {
                if let badge = lunar.badge {
                    Text(badge).font(.miSans(8,.medium)).foregroundStyle(.white)
                        .frame(width:11,height:11)
                        .background(badge == "休" ? Color(red:0,green:0.61,blue:0.23) : Color.red,in:Circle())
                        .offset(x:1)
                }
            }
            .opacity(current ? 1 : 0.48)
            .frame(width:col,height:rowHeight).contentShape(Rectangle())
        }.buttonStyle(.plain)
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
                VStack(spacing:rowSpacing) {
                    HStack(spacing:0) {
                        Text("CW").frame(width:weekWidth)
                        ForEach(0..<7) { index in
                            Text(["MON","TUE","WED","THU","FRI","SAT","SUN"][index])
                                .foregroundStyle(MiniDate.calendar.component(.weekday,from:day) == (index+1)%7+1 ? Color(red:0,green:0.58,blue:1) : Color.gray)
                                .frame(width:col)
                        }
                    }.font(.miSans(10, .semibold)).foregroundStyle(Color(white:0.59)).frame(height:25)
                        .overlay(alignment:.bottomLeading) {
                            Rectangle().fill(Color.gray.opacity(0.28))
                                .frame(width:geo.size.width,height:0.5)
                        }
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
                        }.frame(height:rowHeight).background {
                            if selectedWeek { RoundedRectangle(cornerRadius:5).fill(Color.black.opacity(0.05)).frame(width:geo.size.width,height:rowHeight-4).offset(x:3) }
                        }
                    }
                }.overlay(alignment:.leading) { Rectangle().fill(Color.gray.opacity(0.25)).frame(width:1,height:gridHeight-3).offset(x:weekWidth,y:11).allowsHitTesting(false) }
            }.padding(.horizontal,10).frame(height:25+gridHeight)
        }.foregroundStyle(Color(white:0.10)).padding(.bottom,9)
    }
}
