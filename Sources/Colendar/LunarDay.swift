import Foundation

struct LunarDay {
    enum Style { case ordinary, festival, seasonal }
    private let components: DateComponents
    var fullDate: String {
        let year = components.year! - 1
        let stem = Array("甲乙丙丁戊己庚辛壬癸")[year % 10]
        let branch = Array("子丑寅卯辰巳午未申酉戌亥")[year % 12]
        let month = (components.isLeapMonth == true ? "闰" : "") + Self.months[components.month! - 1]
        return "农历 \(stem)\(branch)年\(month)月\(Self.days[components.day! - 1])"
    }

    let text: String
    let style: Style
    let badge: String?

    // 国办发明电〔2025〕7号、〔2026〕10号。未公布的年份不推测调休。
    private static let holidays = [
        2026: [101...103,215...223,404...406,501...505,619...621,925...927,1001...1007],
        2027: [101...103,205...213,403...405,501...505,609...609,915...915,1001...1007]
    ]
    private static let workdays = [2026: [104,214,228,509,920,1010], 2027: [131,214,508,926,1009]]
    // 香港天文台公历与农历日期对照表，每月按顺序记录两个节气。
    private static let termDays = [
        2026: [5,20,4,18,5,20,5,20,5,21,5,21,7,23,7,23,7,23,8,23,7,22,7,22],
        2027: [5,20,4,19,6,21,5,20,6,21,6,21,7,23,8,23,8,23,8,23,7,22,7,22]
    ]
    private static let terms = ["小寒","大寒","立春","雨水","惊蛰","春分","清明","谷雨","立夏","小满","芒种","夏至","小暑","大暑","立秋","处暑","白露","秋分","寒露","霜降","立冬","小雪","大雪","冬至"]
    private static let months = ["正","二","三","四","五","六","七","八","九","十","冬","腊"]
    private static let days = ["初一","初二","初三","初四","初五","初六","初七","初八","初九","初十",
                               "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十",
                               "廿一","廿二","廿三","廿四","廿五","廿六","廿七","廿八","廿九","三十"]
    private static let festivals = [101:"春节",115:"元宵节",505:"端午节",707:"七夕",815:"中秋节",909:"重阳节",1208:"腊八节",1223:"北方小年",1224:"南方小年"]
    private static let solar = [101:"元旦",501:"劳动节",1001:"国庆节"]
    private static let beijing: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier:"Asia/Shanghai")!
        return c
    }()
    private static let chinese: Calendar = {
        var c = Calendar(identifier: .chinese)
        c.timeZone = beijing.timeZone
        return c
    }()

    private static func winterNine(_ noon: Date, year: Int, month: Int) -> String? {
        guard month == 12 || month <= 3 else { return nil }
        let winter = month == 12 ? year : year - 1
        guard let solstice = termDays[winter]?.last,
              let start = beijing.date(from: DateComponents(year:winter,month:12,day:solstice,hour:12)),
              let offset = beijing.dateComponents([.day],from:start,to:noon).day,
              (9...72).contains(offset), offset % 9 == 0 else { return nil }
        return "冬" + months[offset / 9] + "九"
    }

    init(_ date: Date, calendar: Calendar) {
        let parts = calendar.dateComponents([.year,.month,.day], from:date)
        let year = parts.year!, month = parts.month!, day = parts.day!
        let code = month * 100 + day
        badge = Self.workdays[year]?.contains(code) == true ? "班" :
            Self.holidays[year]?.contains(where: { $0.contains(code) }) == true ? "休" : nil
        // Interpret the displayed civil date in China, even on a Mac abroad.
        let noon = Self.beijing.date(from:DateComponents(year:year,month:month,day:day,hour:12))!
        let lunar = Self.chinese.dateComponents([.year,.month,.day,.isLeapMonth], from:noon)
        components = lunar
        let m = lunar.month!, d = lunar.day!, leap = lunar.isLeapMonth == true
        let eve = m == 12 && d >= 29 && Self.chinese.component(.month,from:noon.addingTimeInterval(86400)) == 1
        if eve {
            text = "除夕"; style = .festival
        } else if let festival = (leap ? nil : Self.festivals[m*100+d]) ?? Self.solar[code] {
            text = festival; style = .festival
        } else if let dates = Self.termDays[year],
                  let i = (0...1).first(where: { dates[2*(month-1)+$0] == day }) {
            text = Self.terms[2*(month-1)+i]; style = .seasonal
        } else if d == 1 {
            text = (leap ? "闰" : "") + Self.months[m-1] + "月"; style = .seasonal
        } else {
            if let nine = Self.winterNine(noon, year:year, month:month) {
                text = nine; style = .seasonal
            } else {
                text = Self.days[d-1]; style = .ordinary
            }
        }
    }
}
