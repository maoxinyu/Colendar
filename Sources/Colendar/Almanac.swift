import SwiftUI
import JavaScriptCore

@MainActor
struct Almanac {
    let yi: [String]
    let ji: [String]

    private static let context: JSContext? = {
        guard let url = Bundle.main.url(forResource:"lunar", withExtension:"js", subdirectory:"lunar-javascript"),
              let script = try? String(contentsOf:url, encoding:.utf8),
              let context = JSContext() else { return nil }
        context.evaluateScript(script, withSourceURL:url)
        return context.exception == nil ? context : nil
    }()

    init?(_ date: Date) {
        let parts = MiniDate.calendar.dateComponents([.year,.month,.day], from:date)
        guard let y = parts.year, let m = parts.month, let d = parts.day,
              let context = Self.context,
              let solar = context.objectForKeyedSubscript("Solar")?.invokeMethod("fromYmd", withArguments:[y,m,d]),
              let lunar = solar.invokeMethod("getLunar", withArguments:[]),
              let yi = lunar.invokeMethod("getDayYi", withArguments:[])?.toArray() as? [String],
              let ji = lunar.invokeMethod("getDayJi", withArguments:[])?.toArray() as? [String],
              context.exception == nil else { return nil }
        self.yi = yi
        self.ji = ji
    }
}

struct AlmanacButton: View {
    let date: Date
    private typealias Flag = SwiftUI.State<Bool>
    @Flag private var shown = false

    var body: some View {
        Button { shown.toggle() } label: {
            HStack(spacing:3) {
                Text("黄历").font(.miSans(11))
                Image(systemName:"chevron.right").font(.system(size:9,weight:.medium))
            }
            .padding(.horizontal,8).frame(height:21)
            .background(.white.opacity(shown ? 0.18 : 0.08), in:Capsule())
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("查看\(MiniDate.text(date, "date"))黄历")
        .popover(isPresented:$shown,attachmentAnchor:.rect(.bounds),arrowEdge:.trailing) {
            VStack(alignment:.leading,spacing:12) {
                HStack {
                    Text("黄历").font(.miSans(15,.semibold))
                    Spacer()
                    Text(LunarDay(date, calendar: MiniDate.calendar).fullDate).font(.miSans(12)).foregroundStyle(.secondary)
                }
                Divider()
                if let info = Almanac(date) {
                    section("宜",color:Color(red:0.04,green:0.55,blue:0.34),items:info.yi)
                    section("忌",color:Color(red:0.85,green:0.22,blue:0.19),items:info.ji)
                } else {
                    Text("暂时无法读取当天宜忌").font(.miSans(12))
                }
                Divider()
                HStack {
                    Text("民俗参考").foregroundStyle(.secondary)
                    Spacer()
                    Link("来源 · 6tail ↗", destination:URL(string:"https://github.com/6tail/lunar-javascript")!)
                }.font(.miSans(10))
            }
            .padding(16).frame(width:280).fixedSize(horizontal:false,vertical:true)
            .foregroundStyle(Color(white:0.12)).preferredColorScheme(.light)
        }
    }

    private func section(_ title:String, color:Color, items:[String]) -> some View {
        HStack(alignment:.top,spacing:12) {
            Text(title).font(.miSans(13,.semibold)).foregroundStyle(.white)
                .frame(width:24,height:24).background(color,in:RoundedRectangle(cornerRadius:7))
            let words = items.isEmpty ? ["无"] : items
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4,alignment:.leading), count:4),
                      alignment:.leading, spacing:6) {
                ForEach(words.indices,id:\.self) { index in
                    Text(words[index]).font(.miSans(12)).lineLimit(1).minimumScaleFactor(0.75)
                }
            }.padding(.vertical,3)
        }
    }
}
