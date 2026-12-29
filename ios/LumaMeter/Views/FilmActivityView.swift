import SwiftUI

struct FilmMonth {
    let start: Date
    let days: [Date]
    let leading: Int
    let byDay: [Date:[DarkroomPhotoItem]]
    let count: Int
    let mostActive: Int

    init(date:Date, items:[DarkroomPhotoItem], calendar:Calendar = Calendar(identifier:.gregorian)) {
        let month = calendar.dateInterval(of:.month,for:date) ?? DateInterval(start:date,duration:86400)
        start = month.start
        leading = (calendar.component(.weekday,from:month.start)+5)%7
        days = (calendar.range(of:.day,in:.month,for:date) ?? 1..<2).compactMap {
            calendar.date(byAdding:.day,value:$0-1,to:month.start)
        }
        let frames = items.filter { $0.source == "camera" && $0.createdAt >= month.start && $0.createdAt < month.end }
        count = frames.count
        let groups = Dictionary(grouping:frames) { calendar.startOfDay(for:$0.createdAt) }
        byDay = groups
        mostActive = groups.values.map(\.count).max() ?? 0
    }
}

struct FilmActivityView: View {
    let month: FilmMonth
    let palette: ThemePalette
    @Binding var selection: Date
    let onMonth: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Namespace private var focus
    @State private var monthDirection: CGFloat = 1
    private let calendar = Calendar(identifier:.gregorian)
    private var isCurrent: Bool { calendar.isDate(month.start,equalTo:Date(),toGranularity:.month) }
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:5) {
                VStack(alignment:.leading,spacing:3) {
                    Text(month.start,format:.dateTime.year().month(.wide))
                        .font(.system(size:20,weight:.bold)).contentTransition(.numericText())
                    Text("\(month.byDay.count) 天拍摄  ·  \(month.count) 张留存")
                        .font(.caption.monospacedDigit()).foregroundStyle(palette.textMuted)
                }
                Spacer(minLength:0)
                if !isCurrent {
                    Button("今天") { onMonth(0) }.font(.subheadline.weight(.medium)).foregroundStyle(palette.accentTertiary)
                }
                ForEach([-1,1],id:\.self) { step in
                    Button {
                        monthDirection = step < 0 ? -1 : 1
                        onMonth(step)
                    } label: {
                        Image(systemName:step < 0 ? "chevron.left" : "chevron.right")
                            .font(.system(size:14,weight:.semibold)).frame(width:40,height:44).contentShape(Rectangle())
                    }.disabled(step == 1 && isCurrent).opacity(step==1 && isCurrent ? 0.25 : 1)
                    .accessibilityLabel(step < 0 ? "上个月" : "下个月")
                }
            }
            let cols = Array(repeating: GridItem(.flexible(minimum:0),spacing:5),count:7)
            LazyVGrid(columns:cols,spacing:5) {
                ForEach(["一","二","三","四","五","六","日"],id:\.self) { day in
                    Text(day).font(.caption2.weight(.medium)).foregroundStyle(palette.textMuted).padding(.bottom,3)
                }
                ForEach(0..<month.leading,id:\.self) { _ in Color.clear.frame(height:1) }
                ForEach(month.days,id:\.self) { day in cell(day) }
            }
            .id(month.start)
            .transition(reduce ? .opacity : .asymmetric(
                insertion: .offset(x: monthDirection * 24).combined(with: .opacity),
                removal: .offset(x: -monthDirection * 24).combined(with: .opacity)
            ))
            HStack(spacing:6) {
                Text("仅统计暗房留存的实拍").lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength:2)
                Text("少")
                ForEach(1...4,id:\.self) { index in
                    RoundedRectangle(cornerRadius:2).fill(BrandColor.teal.opacity(0.24+Double(index)*0.18))
                        .frame(width:12,height:9)
                }
                Text("多")
            }.font(.caption2).foregroundStyle(palette.textMuted)
        }
        .buttonStyle(.plain)
        .padding(16).background(palette.surface,in:RoundedRectangle(cornerRadius:18))
    }

    private func cell(_ date:Date) -> some View {
        let count = month.byDay[date]?.count ?? 0
        let selected = calendar.isDate(selection,inSameDayAs:date)
        let level = sqrt(Double(count)/Double(max(1,month.mostActive)))
        let future = date > Date()
        return Button {
            withAnimation(reduce ? nil : .smooth(duration:0.26)) { selection = date }
            HapticsEngine.shared.dialTick()
        } label: {
            ZStack {
                RoundedRectangle(cornerRadius:6).fill(palette.surfaceSecondary.opacity(0.66))
                if count > 0 {
                    RoundedRectangle(cornerRadius:6).fill(BrandColor.teal.opacity(0.24+level*0.72))
                }
                Text(verbatim:String(calendar.component(.day,from:date)))
                    .font(.system(size:13,weight:count > 0 ? .bold : .medium,design:.rounded))
                    .foregroundStyle(count > 0 && (level > 0.46 || palette.preferredColorScheme == .light) ? BrandColor.obsidian : palette.textPrimary)
                if calendar.isDateInToday(date) {
                    Circle().fill(palette.accent).frame(width:4,height:4).offset(y:12)
                }
                if selected {
                    RoundedRectangle(cornerRadius:7).strokeBorder(palette.accentSecondary,lineWidth:2)
                        .matchedGeometryEffect(id:"day",in:focus)
                }
            }.frame(height:37).contentShape(Rectangle())
        }
        .opacity(future ? 0.28 : 1).disabled(future)
        .accessibilityLabel(date.formatted(.dateTime.month().day()) + "，\(count) 张")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
