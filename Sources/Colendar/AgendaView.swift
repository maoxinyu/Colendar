import SwiftUI
import EventKit
private typealias ViewState<Value> = SwiftUI.State<Value>

struct Composer: View {
    let day: Date
    @Binding var reminder: Bool
    let save: (String,Date,Date,Bool,Bool) -> Void
    @ViewState private var title = ""
    @ViewState private var start = Date()
    @ViewState private var end = Date()
    @ViewState private var allDay = false
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            Picker("类型",selection:$reminder) { Text("日历事件").tag(false); Text("提醒事项").tag(true) }.pickerStyle(.segmented)
            TextField("输入标题或带时间的句子",text:$title)
            Button("识别句中日期和时间") {
                guard let detector = try? NSDataDetector(types:NSTextCheckingResult.CheckingType.date.rawValue),
                      let match = detector.firstMatch(in:title,range:NSRange(title.startIndex...,in:title)),
                      let date = match.date, let range = Range(match.range,in:title) else { return }
                start = date
                end = date.addingTimeInterval(match.duration > 0 ? match.duration : 3600)
                title.removeSubrange(range)
            }
            Toggle("全天",isOn:$allDay)
            DatePicker("开始",selection:$start,displayedComponents:allDay ? [.date] : [.date,.hourAndMinute])
            if !allDay && !reminder { DatePicker("结束",selection:$end,displayedComponents:[.date,.hourAndMinute]) }
            Button("保存到系统") {
                let begin = allDay ? localCalendar.startOfDay(for:start) : start
                let finish = allDay ? localCalendar.date(byAdding:.day,value:1,to:begin)! : reminder ? begin.addingTimeInterval(1) : end
                save(title,begin,finish,allDay,reminder)
            }.keyboardShortcut(.defaultAction).disabled(title.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
        }.padding().onAppear {
            start = localCalendar.date(bySettingHour:localCalendar.component(.hour,from:Date()),minute:0,second:0,of:day) ?? day
            end = start.addingTimeInterval(3600)
        }
    }
}
