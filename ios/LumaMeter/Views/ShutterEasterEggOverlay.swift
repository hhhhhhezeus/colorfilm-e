import SwiftUI
import UIKit

/// Normalized against the supplied icon. The holes are cut through the spine.
struct ColorFilmMiniIconMark: View, Animatable {
    var size: CGFloat = 22
    var progress: CGFloat = 1
    var lightOnDark: Bool = true
    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        ZStack {
            if !lightOnDark {
                RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0x1D1D20), Color(hex: 0x121213)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
                            .strokeBorder(BrandColor.cream.opacity(0.14), lineWidth: max(0.5, size * 0.025))
                    )
                    .shadow(color: .black.opacity(0.16), radius: size * 0.10, y: max(1, size * 0.04))
            }
            Canvas { context, bounds in
                let pad: CGFloat = lightOnDark ? 0 : bounds.width * 0.175
                let inner = bounds.width - pad * 2
                context.translateBy(x: pad, y: pad)
                let s = inner / 176
                context.scaleBy(x: s, y: s)
                let t = max(0,min(1,progress))
                func eased(_ x: CGFloat) -> CGFloat {
                    let u = min(1,max(0,x))
                    return u*u*(3-2*u)
                }
                let reveal = eased(t / 0.46)
                var film = Path()
                film.move(to:CGPoint(x:6,y:1))
                film.addLine(to:CGPoint(x:40,y:1))
                film.addLine(to:CGPoint(x:40,y:175))
                film.addLine(to:CGPoint(x:6,y:175))
                film.addQuadCurve(to:CGPoint(x:0,y:169),control:CGPoint(x:0,y:175))
                film.addLine(to:CGPoint(x:0,y:7))
                film.addQuadCurve(to:CGPoint(x:6,y:1),control:CGPoint(x:0,y:1))
                film.closeSubpath()
                for j in 0..<3 {
                    film.addRoundedRect(in: CGRect(x:11,y:11+CGFloat(j)*64.5,width:19,height:25), cornerSize:CGSize(width:3.6,height:3.6))
                }
                context.drawLayer { c in
                    c.clip(to: Path(CGRect(x:0,y:0,width:40,height:176*reveal)))
                    c.fill(film,with:.linearGradient(Gradient(colors:[Color(hex:0xFFFAED),Color(hex:0xEAE0CA)]),
                        startPoint:.zero,endPoint:CGPoint(x:18,y:176)), style:FillStyle(eoFill:true))
                }
                let ribbons: [(CGFloat, Color, Color)] = [
                    (175, Color(hex:0xFF7A4B), Color(hex:0xFF5135)),
                    (152, Color(hex:0xFFD068), Color(hex:0xFFAC30)),
                    (175, Color(hex:0x6ACDC0), Color(hex:0x2EAA9F))
                ]
                for (j,band) in ribbons.enumerated() {
                    let v = eased((t - 0.12 - CGFloat(j)*0.14)/0.60)
                    guard v>0 else { continue }
                    let y = 1+CGFloat(j)*64.5, x = band.0
                    var p = Path()
                    p.move(to:CGPoint(x:39.6,y:y))
                    p.addLine(to:CGPoint(x:x-3,y:y))
                    p.addQuadCurve(to:CGPoint(x:x,y:y+5),control:CGPoint(x:x+1.8,y:y))
                    p.addLine(to:CGPoint(x:x-15,y:y+41))
                    p.addQuadCurve(to:CGPoint(x:x-21,y:y+45),control:CGPoint(x:x-16,y:y+45))
                    p.addLine(to:CGPoint(x:39.6,y:y+45))
                    p.closeSubpath()
                    context.drawLayer { c in
                        c.translateBy(x:40*(1-v),y:0)
                        c.scaleBy(x:v,y:1)
                        c.fill(p,with:.linearGradient(Gradient(colors:[band.1,band.2]),
                               startPoint:CGPoint(x:40,y:y),endPoint:CGPoint(x:x,y:y+45)))
                    }
                }
            }
        }
        .frame(width:size,height:size).accessibilityHidden(true)
    }
}

struct ColorFilmBrandBadge: View {
    var size: CGFloat = 17
    var lightOnDark: Bool = true
    var textColor: Color? = nil
    var onSecretTrigger: (() -> Void)? = nil
    var onLongPressTrigger: (() -> Void)? = nil
    @State private var flash = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        HStack(spacing: size * 0.24) {
            Text("ColorFilm")
                .font(.system(size: size, weight: .heavy))
                .tracking(-size * 0.035)
                .foregroundStyle(textColor ?? (lightOnDark ? BrandColor.cream : Color(hex: 0x171719)))
            ColorFilmMiniIconMark(size: lightOnDark ? size * 0.96 : size * 1.14, lightOnDark: lightOnDark)
                .scaleEffect(flash && !reduce ? (lightOnDark ? 1.14 : 1.12) : 1)
        }
        .fixedSize().contentShape(Rectangle())
        .gesture(LongPressGesture(minimumDuration:0.62).onEnded { _ in
            guard let callback = onLongPressTrigger else { return }
            HapticsEngine.shared.latch(locked:true)
            callback()
        }.exclusively(before:TapGesture(count:3).onEnded {
            guard let callback = onSecretTrigger else { return }
            flash = true
            callback()
            DispatchQueue.main.asyncAfter(deadline:.now()+0.22) { flash = false }
        }))
        .animation(.snappy(duration:0.26),value:flash)
        .accessibilityElement(children:.ignore).accessibilityLabel("ColorFilm E")
        .accessibilityAction(named:"给未来的自己") { onLongPressTrigger?() }
    }
}

// MARK: - Festival / Holiday Launch Easter Eggs (Gregorian + Chinese Lunar)

extension ColorFilmFestival {
    enum Motif {
        case lanterns, fireworks, moon, snow, petals, starlight, aperture, rain
    }

    var badgeTitle: String {
        switch self {
        case .newYear: return "元旦快乐"
        case .springFestival: return "新春大吉"
        case .lanternFestival: return "元宵喜乐"
        case .valentines: return "情人节快乐"
        case .qingming: return "清明时节"
        case .laborDay: return "假日愉快"
        case .dragonBoat: return "端午安康"
        case .qixi: return "七夕今宵"
        case .worldPhotoDay: return "世界摄影日"
        case .midAutumn: return "中秋团圆"
        case .nationalDay: return "山河锦绣"
        case .halloween: return "万圣奇妙夜"
        case .winterSolstice: return "冬至阳生"
        case .christmas: return "圣诞快乐"
        case .yearEnd: return "岁末迎新"
        }
    }

    var greeting: String {
        switch self {
        case .newYear: return "新年的第一张，拍给明年今天的自己。"
        case .springFestival: return "年夜饭开席前，给忙了一天的那双手拍张照。"
        case .lanternFestival: return "月满花灯明，放慢快门收进满城柔光"
        case .valentines: return "与喜欢的人，共享同一束温柔余晖"
        case .qingming: return "春雨润青苔，低饱和微光最宜拍绿"
        case .laborDay: return "去往山海远方，多带两卷感光胶片"
        case .dragonBoat: return "夏风起碧波，试试温暖明亮的日光卷"
        case .qixi: return "星河长明夜，B 门接住每一颗流星"
        case .worldPhotoDay: return "翻出第一张照片，今天去拍一次同样的构图。"
        case .midAutumn: return "月亮每年都在，今晚也拍一张看月亮的人。"
        case .nationalDay: return "金秋正好时，举起相机走过壮丽山河"
        case .halloween: return "暗夜霓虹闪烁，500T 绽放绯红光晕"
        case .winterSolstice: return "最长之夜里，静候第一道晨光破晓"
        case .christmas: return "冬夜暖灯微醺，雪花与散景同样动人"
        case .yearEnd: return "今年最后几格，留一格给总在镜头后面的人。"
        }
    }

    var accentColor: Color {
        switch self {
        case .springFestival, .lanternFestival, .nationalDay: return Color(hex: 0xFF5A3C)
        case .midAutumn, .winterSolstice, .yearEnd: return BrandColor.amber
        case .christmas, .worldPhotoDay: return BrandColor.teal
        case .valentines, .qixi: return Color(hex: 0xFF7B9C)
        case .halloween: return Color(hex: 0xFF8A2B)
        case .qingming, .dragonBoat: return Color(hex: 0x5CC4A8)
        case .newYear, .laborDay: return BrandColor.coral
        }
    }

    var secondaryColor: Color {
        switch self {
        case .springFestival, .lanternFestival, .nationalDay: return BrandColor.amber
        case .christmas: return BrandColor.coral
        case .halloween: return Color(hex: 0xB87AFF)
        case .valentines, .qixi: return BrandColor.cream
        case .midAutumn, .yearEnd: return BrandColor.coral
        default: return BrandColor.teal
        }
    }

    var motif: Motif {
        switch self {
        case .springFestival, .lanternFestival: return .lanterns
        case .newYear, .nationalDay, .yearEnd: return .fireworks
        case .midAutumn: return .moon
        case .christmas, .winterSolstice: return .snow
        case .valentines, .laborDay: return .petals
        case .qixi, .halloween: return .starlight
        case .worldPhotoDay: return .aperture
        case .qingming, .dragonBoat: return .rain
        }
    }

}

// A display-synchronized clock exists only for the short vector reveal.
// The OS chooses the sustainable rate under thermal and power constraints.
struct FilmPlayback: UIViewRepresentable {
    var duration: Double = 1.85
    let tick: (CGFloat) -> Void
    final class Player: UIView {
        var duration: Double = 1.85
        var tick: ((CGFloat) -> Void)?
        private var link: CADisplayLink?
        private var start: CFTimeInterval?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            stop()
            start = nil
            guard let window else { return }
            let clock = CADisplayLink(target:self,selector:#selector(frame(_:)))
            let limit = ProcessInfo.processInfo.isLowPowerModeEnabled ? 60 : 120
            let cap = Float(min(limit, window.windowScene?.screen.maximumFramesPerSecond ?? 60))
            clock.preferredFrameRateRange = CAFrameRateRange(minimum:cap, maximum:cap, preferred:cap)
            clock.add(to:.main,forMode:.common)
            link = clock
        }
        @objc private func frame(_ link: CADisplayLink) {
            let time = link.targetTimestamp
            guard let startTime = start else {
                start = time
                tick?(0)
                return
            }
            let p = min(1, max(0, (time - startTime) / max(0.28, duration)))
            tick?(CGFloat(p))
            if p >= 1 { stop() }
        }
        func stop() { link?.invalidate(); link = nil }
    }
    func makeUIView(context:Context) -> Player { let view = Player(); view.duration = duration; view.tick = tick; return view }
    func updateUIView(_ view:Player, context:Context) { view.duration = duration; view.tick = tick }
    static func dismantleUIView(_ view:Player, coordinator:()) { view.stop(); view.tick = nil }
}

/// 小格 carries a short, three-colour film leader. All motion is local to
/// the sticker; a stopped or reduced-motion sticker has no display link.
struct RollBuddy: View {
    enum Pose: Int, CaseIterable {
        case hello, joy, heart, focus, snap, stars, sleep, rain, writing
        var title: String {
            switch self {
            case .hello: "挥手"
            case .joy: "开心"
            case .heart: "比心"
            case .focus: "找光"
            case .snap: "咔嚓"
            case .stars: "惊喜"
            case .sleep: "晚安"
            case .rain: "听雨"
            case .writing: "写手记"
            }
        }
        static func timer(_ seconds: Int) -> Self {
            switch seconds {
            case 1: .snap
            case 2: .stars
            case 3: .focus
            default: seconds.isMultiple(of: 2) ? .hello : .joy
            }
        }
    }
    let pose: Pose
    var phase: CGFloat = 1

    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height) / 128
            context.translateBy(x: size.width / 2, y: size.height / 2)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -64, y: -64)
            paint(in: &context)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func paint(in c: inout GraphicsContext) {
        let ink = Color(hex: 0x231D22)
        let paper = BrandColor.cream
        let t = max(0, min(1, phase))
        let pulse = pow(sin(.pi * t), 2)
        let beat = sin(.pi * t * 4) * pulse
        let lift = pose == .joy ? pow(abs(sin(2 * .pi * t)), 1.7) : pulse * 0.35
        let tilt = -5 + (pose == .heart ? 12 * pulse : beat * 8)
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ radius: CGFloat) -> Path {
            Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: radius)
        }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
        }
        func arc(_ x: CGFloat, _ y: CGFloat, _ bend: CGFloat, _ w: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: x - w, y: y))
            p.addQuadCurve(to: CGPoint(x: x + w, y: y), control: CGPoint(x: x, y: y + bend))
            return p
        }
        func line(_ p: Path, _ color: Color, _ width: CGFloat) {
            c.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func sticker(_ p: Path, _ color: Color) {
            line(p, paper, 8)
            c.fill(p, with: .color(color))
            line(p, ink, 3.2)
        }
        c.translateBy(x: 55, y: 71 - 13 * lift)
        c.rotate(by: .degrees(Double(tilt)))
        c.scaleBy(x: 1 - 0.025 * beat, y: 1 + 0.038 * beat)
        c.translateBy(x: -55, y: -71)

        let tip = 114 + 4 * beat
        let flutter = 4 * sin(6 * .pi * t) * pulse
        // Perforated black leader, echoing the widths and sloping cuts of the E.
        var tail = Path()
        tail.move(to: CGPoint(x: 74, y: 43))
        tail.addQuadCurve(to: CGPoint(x: tip, y: 32 + flutter), control: CGPoint(x: 100, y: 44))
        tail.addLine(to: CGPoint(x: tip - 3, y: 85 + flutter))
        tail.addQuadCurve(to: CGPoint(x: 74, y: 95), control: CGPoint(x: 96, y: 95))
        tail.closeSubpath()
        sticker(tail, ink)
        c.drawLayer { strip in
            strip.clip(to: tail)
            for row in 0..<3 {
                let y = 48 + CGFloat(row) * 14
                let end = tip - (row == 1 ? 9 : 4)
                var band = Path()
                band.move(to: CGPoint(x: 79, y: y))
                band.addQuadCurve(to: CGPoint(x: end, y: y - 8 + flutter), control: CGPoint(x: 98, y: y))
                band.addLine(to: CGPoint(x: end - 3, y: y + 2 + flutter))
                band.addQuadCurve(to: CGPoint(x: 79, y: y + 10), control: CGPoint(x: 96, y: y + 10))
                band.closeSubpath()
                strip.fill(band, with: .color([BrandColor.coral, BrandColor.amber, BrandColor.teal][row]))
            }
            for i in 0..<3 {
                let y = 44 - CGFloat(i * i)
                for row in [0, 1] {
                    strip.fill(box(88 + CGFloat(i) * 8, y + CGFloat(row * 45), 4, 3, 0.8), with: .color(paper))
                }
            }
        }
        for sign: CGFloat in [-1, 1] {
            let x = 54 + sign * (14 + 5 * lift)
            sticker(box(x - 4, 94, 8, 18, 4), ink)
            sticker(oval(x + sign * 3, 111 - sign * beat * 3, 21, 11), BrandColor.coral)
        }
        sticker(box(42, 19, 24, 14, 4), ink)
        c.fill(box(46, 20, 6, 9, 2), with: .color(Color.white.opacity(0.40)))
        sticker(box(22, 29, 65, 72, 10), ink)
        c.fill(box(23, 38, 63, 54, 4), with: .color(BrandColor.amber))
        c.fill(box(24, 39, 8, 52, 3), with: .color(Color(hex: 0xFFDC80)))
        c.fill(box(78, 39, 7, 52, 3), with: .color(Color(hex: 0xF59435)))
        c.fill(box(29, 31, 27, 3, 1.5), with: .color(paper.opacity(0.56)))
        for x: CGFloat in [36, 72] {
            c.fill(oval(x, 70, 11, 6), with: .color(BrandColor.coral))
        }
        func spark(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
            var star = Path()
            for i in 0..<8 {
                let a = CGFloat(i) * .pi / 4
                let length = i.isMultiple(of: 2) ? r : r * 0.38
                let p = CGPoint(x: x + length * cos(a), y: y + length * sin(a))
                if i == 0 { star.move(to: p) } else { star.addLine(to: p) }
            }
            star.closeSubpath()
            c.fill(star, with: .color(color))
        }
        let blink = max(0, 1 - abs(t - 0.42) * 18)
        for x: CGFloat in [41, 67] {
            if pose == .stars {
                spark(x, 59, 11 + 2.0 * beat, ink)
                spark(x, 59, 5 + pulse, paper)
            } else if pose == .sleep || pose == .rain {
                line(arc(x, 60, 6, 6), ink, 3.6)
            } else if pose == .joy || (pose == .focus && x < 50) || (pose == .hello && x > 50 && pulse > 0.58) {
                line(arc(x, 61, -9, 5), ink, 3.8)
            } else {
                let eye = x + 1.6 * beat
                c.fill(oval(eye, 59, 8, 14 - 12 * blink), with: .color(ink))
                if blink < 0.5 { c.fill(oval(eye + 1, 56, 2.6, 3), with: .color(.white)) }
            }
        }
        if pose == .joy {
            c.fill(oval(54, 73, 15, 13), with: .color(ink))
            c.fill(oval(54, 76, 9, 5), with: .color(BrandColor.coral))
        } else if pose == .sleep || pose == .stars {
            c.fill(oval(54, 74, 8 + pulse * 2, 8 + pulse * 4), with: .color(ink))
        } else { line(arc(54, 69, 9, 6), ink, 3.6) }

        for sign: CGFloat in [-1, 1] {
            if pose == .writing { continue }
            let reach = pose == .heart || pose == .snap || (pose == .focus && sign > 0)
            let wave = sign < 0 && pose == .hello
            let x = reach ? 54 + sign * (pose == .heart ? 15 : 23) : 54 + sign * 41 + (wave ? beat * 3 : 0)
            let handY: CGFloat = pose == .snap ? 87 - 18 * pulse : (pose == .focus ? 76 : 88)
            let y: CGFloat = reach ? handY : (wave ? 56 + beat * 8 : (pose == .joy ? 54 - 8 * lift : 89))
            var arm = Path()
            arm.move(to: CGPoint(x: 54 + sign * 30, y: 79))
            arm.addQuadCurve(to: CGPoint(x: x, y: y),
                control: CGPoint(x: reach ? 54 + sign * 29 : 54 + sign * 45, y: reach ? 97 : 78))
            if !reach {
                c.drawLayer { outline in
                    let mask = Path(CGRect(x: sign < 0 ? -10 : 86, y: 27, width: 33, height: 87))
                    outline.clip(to: mask)
                    outline.stroke(arm, with: .color(paper), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    outline.fill(oval(x, y, 21, 22), with: .color(paper))
                }
            }
            line(arm, ink, 6.5)
            c.fill(oval(x, y, 14, 15), with: .color(paper))
            line(oval(x, y, 14, 15), ink, 3)
        }
        if pose == .writing {
            let pen = min(1, max(0, (t - 0.09) / 0.78))
            let tipX = 55 + 17 * pen
            let tipY = 93 - 2.6 * sin(6 * .pi * pen)
            sticker(box(28, 79, 52, 24, 3), BrandColor.teal)
            c.fill(box(31, 79, 46, 20, 2), with: .color(paper))
            line(arc(54, 79, 4, 20), ink, 2)
            c.fill(box(51, 81, 2, 18, 1), with: .color(ink.opacity(0.36)))
            for y: CGFloat in [85, 90, 95] { c.fill(box(34, y, 14, 1.8, 1), with: .color(BrandColor.coral)) }
            let hand = oval(26, 89, 14, 15)
            c.fill(hand, with: .color(paper))
            line(hand, ink, 3)
            var script = Path()
            script.move(to: .init(x: 55, y: 93))
            for step in 1...18 {
                let f = pen * CGFloat(step) / 18
                script.addLine(to: .init(x: 55 + 17 * f, y: 93 - 2.6 * sin(6 * .pi * f)))
            }
            line(script, ink, 1.7)
            var pencil = Path()
            pencil.move(to: .init(x: tipX, y: tipY))
            pencil.addLine(to: .init(x: tipX + 25, y: tipY - 26 + 3 * beat))
            line(pencil, ink, 9)
            line(pencil, BrandColor.coral, 4.5)
            let grip = oval(tipX + 12, tipY - 10, 14, 15)
            c.fill(grip, with: .color(paper))
            line(grip, ink, 3)
        }
        if pose == .focus {
            let x = 66 + 4 * beat
            var handle = Path()
            handle.move(to: CGPoint(x: x + 5, y: 66))
            handle.addLine(to: CGPoint(x: 78, y: 78))
            line(handle, ink, 5)
            sticker(oval(x, 58, 27, 27), BrandColor.teal)
            c.fill(oval(x, 58, 18, 18), with: .color(ink))
            spark(x - 3, 55, 5 + 2 * pulse, .white)
        }
        if pose == .snap {
            let y = 86 - 18 * pulse
            sticker(box(36, y - 12, 36, 24, 4), ink)
            c.fill(box(41, y - 14, 8, 3, 1), with: .color(BrandColor.coral))
            c.fill(oval(54, y, 20, 20), with: .color(BrandColor.teal))
            c.fill(oval(54, y, 15, 15), with: .color(ink))
            c.fill(oval(51, y - 3, 5, 5), with: .color(.white))
            let flash = max(0, 1 - abs(t - 0.51) * 8)
            spark(73, y - 16, 6 + 9 * flash, .white)
        }
        if pose == .stars {
            spark(94, 24 - 5 * pulse, 9 + 3 * beat, BrandColor.amber)
            spark(107, 14 - 3 * beat, 6, paper)
        }
        if pose == .sleep {
            for i in 0...1 {
                let x = 79 + CGFloat(i * 17), y = 26 - CGFloat(i * 11) - 5 * pulse
                var z = Path()
                z.move(to: .init(x: x - 4, y: y - 5))
                z.addLine(to: .init(x: x + 5, y: y - 5))
                z.addLine(to: .init(x: x - 4, y: y + 5))
                z.addLine(to: .init(x: x + 5, y: y + 5))
                line(z, ink, 6)
                line(z, paper, 3)
            }
        }
        if pose == .rain {
            for i in 0...2 {
                let v = (t * 2 + CGFloat(i) * 0.32).truncatingRemainder(dividingBy: 1)
                let x = CGFloat(72 + i * 13) - v * 4
                let y = 19 + v * 21
                c.fill(oval(x,y,4,9), with: .color(BrandColor.teal.opacity(Double(sin(v * .pi)))))
            }
            c.fill(box(65, 13, 42, 10, 5), with: .color(paper))
            c.fill(oval(84, 14, 23, 20), with: .color(paper))
            c.fill(oval(97, 16, 17, 13), with: .color(paper))
        }
        if pose == .heart {
            c.translateBy(x: 54, y: 88)
            c.scaleBy(x: 1 + 0.16 * pulse + 0.10 * beat, y: 1 + 0.16 * pulse + 0.10 * beat)
            var heart = Path()
            heart.move(to: CGPoint(x: 0, y: 13))
            heart.addCurve(to: .init(x: 0, y: -6), control1: .init(x: -27, y: -4), control2: .init(x: -9, y: -19))
            heart.addCurve(to: .init(x: 0, y: 13), control1: .init(x: 9, y: -19), control2: .init(x: 27, y: -4))
            heart.closeSubpath()
            c.fill(heart, with: .color(BrandColor.coral))
            line(heart, ink, 2.8)
            c.fill(oval(-7, -5, 4, 4), with: .color(paper))
        }
    }
}

struct RollBuddySticker: View {
    let pose: RollBuddy.Pose
    var duration: Double = 1.36
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var progress: CGFloat = 0
    var body: some View {
        RollBuddy(pose: pose, phase: reduced ? 1 : progress)
            .background {
                if !reduced && progress < 1 {
                    FilmPlayback(duration: duration) { progress = $0 }.allowsHitTesting(false)
                }
            }
            .accessibilityHidden(true)
    }
}

struct ColorFilmLaunchOverlay: View {
    var festival: ColorFilmFestival? = nil
    var replay = false
    let onFinish: () -> Void
    @State private var phase: CGFloat = 0
    @State private var finished = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private func finish() {
        guard !finished else { return }
        finished = true
        withAnimation(.easeOut(duration: reduce ? 0.1 : 0.20)) { onFinish() }
    }
    var body: some View {
        let p: CGFloat = reduce ? 1 : phase
        let settle = min(1, max(0, (p - 0.54) / 0.29))
        ZStack {
            BrandColor.obsidian.ignoresSafeArea()
            GeometryReader { geo in
                let size = max(1, min(106, geo.size.height * 0.24))
                let space = geo.size.width
                let mid = geo.size.height / 2
                Canvas { c, _ in
                    let pitch = size * 0.37
                    let flow = (1 - p) * (1 - p) * pitch * 6
                    for edge in [-1, 1] {
                        let y = mid + CGFloat(edge) * size * 0.94
                        for i in -1...Int(space / pitch) + 1 {
                            let x = CGFloat(i) * pitch - flow.truncatingRemainder(dividingBy: pitch)
                            let r = CGRect(x: x, y: y - size * 0.058, width: size * 0.15, height: size * 0.116)
                            c.fill(Path(roundedRect: r, cornerRadius: size * 0.021), with: .color(BrandColor.cream.opacity(0.24)))
                        }
                    }
                }
                .opacity(festival == nil ? Double(1 - settle) : Double(max(0, min(1, (0.46 - p) / 0.20))))
                if let festival {
                    FestivalFrame(festival: festival, progress: p, size: size)
                    let peek = min(1, max(0, (p - 0.29) / 0.30))
                    let rise = peek * peek * (3 - 2 * peek)
                    let buddySize = min(size * 0.64, max(0, mid - size * 0.50 - 24))
                    RollBuddy(pose: .hello, phase: min(1, max(0, (p - 0.4) / 0.6)))
                        .frame(width: buddySize, height: buddySize)
                        .scaleEffect(rise, anchor: .bottom)
                        .position(x: space / 2, y: mid - 21 * settle - size * 0.50 - buddySize * 0.46)
                }
                ColorFilmMiniIconMark(size: size, progress: min(1, p / 0.74))
                    .scaleEffect(1.0 + (1 - p) * 0.08)
                    .position(x: space / 2, y: mid - 21 * settle)
                Text("ColorFilm").font(.system(size: 25, weight: .heavy)).tracking(-1)
                    .foregroundStyle(BrandColor.cream).position(x: space / 2, y: mid + size * 0.5 + 18 - 8 * settle)
                    .opacity(Double(settle))
                if let festival {
                    VStack(spacing: 5) {
                        HStack(spacing: 8) {
                            Capsule().frame(width: 22, height: 1)
                            Text(festival.badgeTitle).font(.subheadline.bold()).tracking(2)
                            Capsule().frame(width: 22, height: 1)
                        }
                        .foregroundStyle(festival.accentColor)
                        Text(festival.greeting)
                            .font(.system(size: 13, weight: .medium))
                            .lineLimit(2).minimumScaleFactor(0.8)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(BrandColor.cream.opacity(0.86))
                    }
                    .frame(width: max(1, min(390, space - 48)))
                    .position(x: space / 2, y: mid + size * 0.5 + 63 + (1 - settle) * 5)
                    .opacity(Double(min(1, max(0, (p - 0.46) / 0.20))))
                }
            }
            if !reduce {
                FilmPlayback(duration: replay ? 3.2 : (festival == nil ? 1.55 : 2.25)) { p in
                    phase = p
                    if p >= 1 { finish() }
                }.frame(width: 1, height: 1).allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("ColorFilm E " + (festival?.badgeTitle ?? "") + (festival?.greeting ?? ""))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("轻点跳过")
        .contentShape(Rectangle()).onTapGesture { finish() }
        .task {
            let fallback: Int = replay ? 3400 : (reduce ? (festival == nil ? 180 : 1050) : 2600)
            do { try await Task.sleep(for: .milliseconds(fallback)) } catch { return }
            finish()
        }
    }
}

/// Shared by the cold launch and the reel in the profile. All movement follows
/// the logo's existing playback clock and stops when playback finishes.
struct FestivalFrame: View {
    let festival: ColorFilmFestival
    let progress: CGFloat
    let size: CGFloat

    var body: some View {
        Canvas { context, bounds in
            let scale = max(0.01, min(size / 100, bounds.width / 360, bounds.height / 284))
            let t = max(0, min(1, (progress - 0.12) / 0.88))
            let accent = festival.accentColor
            let gold = BrandColor.amber
            context.translateBy(x: bounds.width / 2, y: bounds.height / 2 - 16 * scale)
            context.scaleBy(x: scale, y: scale)
            context.opacity = Double(min(1, t * 3.4))
            func disk(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
            }
            for side in [-1.0, 1.0] as [CGFloat] {
                var c = context
                c.scaleBy(x: side, y: 1)
                let right = side > 0
                let x: CGFloat = right ? 112 : 119
                let y: CGFloat = right ? -61 : -33
                let phase = t * .pi * 1.3 + side
                let hue = right ? accent : festival.secondaryColor
                let center = CGPoint(x: x, y: y)
                c.fill(disk(x, y, 62), with: .radialGradient(
                    Gradient(colors: [hue.opacity(0.18), .clear]), center: center, startRadius: 0, endRadius: 62))
                switch festival.motif {
                case .fireworks, .aperture:
                    let iris = festival.motif == .aperture
                    for k in 0..<(iris ? 8 : 18) {
                        var ray = c
                        ray.translateBy(x: x, y: y)
                        ray.rotate(by: .radians(Double(k) * .pi / (iris ? 4 : 9) + Double(t) * (iris ? 1.2 : 0.22)))
                        let burst = min(1, max(0, (t - (right ? 0.04 : 0.25)) * 1.65))
                        let d: CGFloat = 3 + (1 - pow(1 - burst, 3)) * (k % 2 == 0 ? 29 : 19)
                        if iris {
                            var blade = Path()
                            blade.move(to: CGPoint(x: 0, y: -25))
                            blade.addLine(to: CGPoint(x: 17, y: -17))
                            blade.addLine(to: CGPoint(x: -6 + 10 * t, y: -9))
                            blade.closeSubpath()
                            ray.fill(blade, with: .color(hue.opacity(0.88)))
                        } else {
                            ray.opacity *= Double(burst)
                            ray.fill(Path(roundedRect: CGRect(x: -0.9, y: -d, width: 1.8, height: 3 + 8 * sin(CGFloat.pi * burst)), cornerRadius: 0.9),
                                     with: .color(k % 3 == 0 ? BrandColor.cream : hue))
                            ray.fill(disk(0, -d - 6, 1.2), with: .color(gold))
                        }
                    }
                case .lanterns:
                    c.translateBy(x: x, y: y - 9 + 6 * sin(phase))
                    c.rotate(by: .degrees(7 * sin(phase)))
                    c.fill(Path(CGRect(x: -0.6, y: -54, width: 1.2, height: 54)), with: .color(gold.opacity(0.65)))
                    c.fill(Path(ellipseIn: CGRect(x: -18, y: -15, width: 36, height: 30)),
                           with: .radialGradient(Gradient(colors: [gold, accent]), center: .zero, startRadius: 0, endRadius: 18))
                    c.stroke(Path(ellipseIn: CGRect(x: -10, y: -15, width: 20, height: 30)), with: .color(gold), lineWidth: 1)
                    for dy in [-16, 14] { c.fill(Path(CGRect(x: -7, y: dy, width: 14, height: 3)), with: .color(gold)) }
                    c.fill(Path(CGRect(x: -1.5, y: 17, width: 3, height: 12)), with: .color(accent))
                case .moon:
                    if right {
                        c.fill(disk(x, y + 21 * (1 - t), 21), with: .linearGradient(
                            Gradient(colors: [BrandColor.cream, gold]), startPoint: CGPoint(x:x,y:y-18), endPoint: CGPoint(x:x,y:y+22)))
                    }
                    for i in 0..<3 {
                        let px = x - 16 + CGFloat(i * 8) + 10 * sin(phase)
                        let py = y + 18 + CGFloat(i * 5)
                        c.fill(Path(roundedRect: CGRect(x:px,y:py,width:i == 1 ? 45 : 26,height:2),cornerRadius:1),
                               with: .color(BrandColor.cream.opacity(0.78)))
                    }
                case .rain, .snow, .petals, .starlight:
                    for i in 0..<14 {
                        let seed = CGFloat(i) * 7.4 + side
                        var particle = c
                        let travel: CGFloat = festival.motif == .starlight ? 4 : 58
                        let py = CGFloat((i * 51) % 148) - 124 + travel * t
                        particle.translateBy(x: 112 + 36 * sin(seed) + 5 * sin(phase + seed), y: py)
                        particle.opacity *= 0.58 + 0.37 * sin(Double(phase + seed))
                        particle.rotate(by: .degrees(festival.motif == .rain ? 18 : Double(seed * 16 + 70 * t)))
                        switch festival.motif {
                        case .petals:
                            particle.fill(Path(ellipseIn: CGRect(x:-2.4,y:-5,width:4.8,height:10)), with: .color(hue))
                        case .rain:
                            particle.fill(Path(roundedRect: CGRect(x:-0.7,y:-7,width:1.4,height:14),cornerRadius:0.7),with:.color(hue))
                        default:
                            let spokes = festival.motif == .snow ? 3 : 2
                            for _ in 0..<spokes {
                                particle.fill(Path(roundedRect: CGRect(x:-0.8,y:-4,width:1.6,height:8),cornerRadius:0.8),
                                              with: .color(i % 3 == 0 ? hue : BrandColor.cream))
                                particle.rotate(by: .degrees(180 / Double(spokes)))
                            }
                        }
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct ColorFilmLoadingView: View {
    enum Size { case mini, regular, stage }
    var size: Size = .regular
    var label: String? = nil
    var lightOnDark = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var progress: CGFloat = 0.22
    var body: some View {
        VStack(spacing:8) {
            ColorFilmMiniIconMark(
                size: size == .mini ? 18 : size == .regular ? 30 : 52,
                progress: reduce ? 1 : progress,
                lightOnDark: lightOnDark
            )
            if let label {
                Text(label)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(lightOnDark ? BrandColor.cream.opacity(0.86) : BrandColor.obsidian.opacity(0.82))
            }
        }.onAppear {
            if !reduce { withAnimation(.easeInOut(duration:0.95).repeatForever(autoreverses:true)) { progress=1 } }
        }
    }
}

struct ShutterEasterEggOverlay: View {
    let event: ShutterMilestoneEvent
    let onDismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var presented = false
    @State private var iconProgress: CGFloat = 0
    @State private var sheenX: CGFloat = -1.2
    @State private var dragY: CGFloat = 0
    @State private var isDismissing = false
    @State private var dismissTask: Task<Void, Never>? = nil

    private func dismissGracefully() {
        guard !isDismissing else { return }
        isDismissing = true
        dismissTask?.cancel()
        withAnimation(reduce ? .easeOut(duration: 0.12) : .timingCurve(0.32, 0.0, 0.2, 1.0, duration: 0.30)) {
            presented = false
            dragY = -12
        }
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduce ? 130 : 310))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }

    var body: some View {
        VStack {
            HStack(spacing: 14) {
                ColorFilmMiniIconMark(size: 35, progress: reduce ? 1 : iconProgress)
                VStack(alignment: .leading, spacing: 3) {
                    Text(event.title)
                        .font(.system(size: 14.5, weight: .bold))
                        .foregroundStyle(BrandColor.amber)
                    Text(event.message)
                        .font(.system(size: 13))
                        .foregroundStyle(BrandColor.cream.opacity(0.92))
                        .lineLimit(3)
                        .minimumScaleFactor(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 2)
                Button(action: dismissGracefully) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10.5, weight: .bold))
                        .foregroundStyle(BrandColor.cream.opacity(0.75))
                        .frame(width: 28, height: 28)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
                .accessibilityLabel("收起")
            }
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .padding(.vertical, 13)
            .background {
                ZStack {
                    Color(hex: 0x16171B).opacity(0.95)
                    if !reduce {
                        GeometryReader { geo in
                            LinearGradient(
                                colors: [.clear, BrandColor.cream.opacity(0.14), .clear],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                            .frame(width: geo.size.width * 0.42)
                            .rotationEffect(.degrees(16))
                            .offset(x: sheenX * geo.size.width)
                        }
                        .allowsHitTesting(false)
                    }
                }
            }
            .overlay(alignment: .top) {
                HStack(spacing: 0) {
                    BrandColor.coral
                    BrandColor.amber
                    BrandColor.teal
                }
                .frame(height: 2)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(BrandColor.cream.opacity(0.14), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.42), radius: 18, y: 10)
            .frame(maxWidth: 440)
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .scaleEffect(presented || reduce ? 1.0 : 0.88, anchor: .top)
            .rotation3DEffect(.degrees(presented || reduce ? 0 : -12), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
            .offset(y: (presented || reduce ? 0 : -34) + min(0, dragY))
            .opacity(presented ? 1.0 : 0.0)
            .gesture(
                DragGesture(minimumDistance: 8)
                    .onChanged { val in
                        if val.translation.height < 0 { dragY = val.translation.height }
                    }
                    .onEnded { val in
                        if val.translation.height < -20 {
                            dismissGracefully()
                        } else {
                            withAnimation(.interpolatingSpring(stiffness: 320, damping: 26)) { dragY = 0 }
                        }
                    }
            )
            Spacer()
        }
        .onAppear {
            withAnimation(reduce ? .easeOut(duration: 0.12) : .interpolatingSpring(stiffness: 265, damping: 24)) {
                presented = true
            }
            withAnimation(.easeOut(duration: reduce ? 0.05 : 0.62)) {
                iconProgress = 1
            }
            if !reduce {
                withAnimation(.easeInOut(duration: 0.85)) {
                    sheenX = 1.4
                }
            }
        }
        .task(id: event.id) {
            do { try await Task.sleep(for: .seconds(5.0)) } catch { return }
            dismissGracefully()
        }
        .onDisappear { dismissTask?.cancel() }
    }
}

struct TactileSpringButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.94

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .brightness(configuration.isPressed ? 0.04 : 0.0)
            .animation(.interpolatingSpring(stiffness: 420, damping: 24), value: configuration.isPressed)
    }
}

/// Concentric rings emanate from the shutter on release.
struct ShutterRippleOverlay: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var ringProgress: CGFloat = 1.0
    @State private var ringOpacity: Double = 0.0

    var body: some View {
        ZStack {
            Circle()
                .stroke(BrandColor.coral.opacity(ringOpacity), lineWidth: 3.0 * (1.0 - ringProgress * 0.55))
                .scaleEffect(0.75 + ringProgress * 0.95)
            Circle()
                .stroke(BrandColor.amber.opacity(ringOpacity * 0.85), lineWidth: 2.2 * (1.0 - ringProgress * 0.55))
                .scaleEffect(0.68 + ringProgress * 0.72)
            Circle()
                .stroke(BrandColor.teal.opacity(ringOpacity * 0.7), lineWidth: 1.6 * (1.0 - ringProgress * 0.55))
                .scaleEffect(0.62 + ringProgress * 0.50)
        }
        .allowsHitTesting(false)
        .onChange(of: trigger) { _, _ in
            guard !reduceMotion else { return }
            ringProgress = 0.0
            ringOpacity = 0.95
            withAnimation(.timingCurve(0.16, 1.0, 0.3, 1.0, duration: 0.56)) {
                ringProgress = 1.0
            }
            withAnimation(.easeOut(duration: 0.52)) {
                ringOpacity = 0.0
            }
        }
    }
}

// MARK: - Six-blade shutter

struct MechanicalIrisShutterView: View {
    let closed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        IrisBlades(closure: closed ? 1 : 0)
            .animation(reduceMotion ? nil : .timingCurve(0.22, 0.9, 0.28, 1, duration: closed ? 0.085 : 0.18), value: closed)
    }
}

private struct IrisBlades: View, Animatable {
    var closure: CGFloat
    var animatableData: CGFloat {
        get { closure }
        set { closure = newValue }
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let diag = hypot(w, h)
            let center = CGPoint(x: w / 2, y: h / 2)
            let openRadius = diag * 0.68
            let innerRadius = openRadius * (1 - closure)

            ZStack {
                Canvas { ctx, size in
                    let count = 6
                    for i in 0..<count {
                        let baseAngle = (Double(i) / Double(count)) * 2.0 * .pi + (1 - Double(closure)) * 0.42
                        let nextAngle = (Double(i + 1) / Double(count)) * 2.0 * .pi + (1 - Double(closure)) * 0.42
                        let mid = (baseAngle + nextAngle) * 0.5

                        let pIn0 = CGPoint(
                            x: center.x + CGFloat(cos(baseAngle)) * innerRadius,
                            y: center.y + CGFloat(sin(baseAngle)) * innerRadius
                        )
                        let pIn1 = CGPoint(
                            x: center.x + CGFloat(cos(nextAngle)) * innerRadius,
                            y: center.y + CGFloat(sin(nextAngle)) * innerRadius
                        )
                        let pOut0 = CGPoint(
                            x: center.x + CGFloat(cos(baseAngle - 0.35)) * diag,
                            y: center.y + CGFloat(sin(baseAngle - 0.35)) * diag
                        )
                        let pOut1 = CGPoint(
                            x: center.x + CGFloat(cos(nextAngle + 0.35)) * diag,
                            y: center.y + CGFloat(sin(nextAngle + 0.35)) * diag
                        )

                        var blade = Path()
                        blade.move(to: pIn0)
                        blade.addLine(to: pOut0)
                        blade.addLine(to: pOut1)
                        blade.addLine(to: pIn1)
                        blade.closeSubpath()

                        let shade = 0.055 + Double(i % 2) * 0.025 + abs(sin(mid)) * 0.015
                        ctx.fill(blade, with: .color(Color(white: shade)))
                        ctx.stroke(blade, with: .color(Color.white.opacity(0.08 + 0.06 * Double(closure))), lineWidth: 0.9)
                    }
                }

                if closure > 0.9 {
                    Circle()
                        .fill(Color.white.opacity(1.8 * Double(closure - 0.9)))
                        .frame(width: 24, height: 24)
                        .blur(radius: 10)
                }
            }
            .frame(width: w, height: h)
        }
        .clipped()
        .allowsHitTesting(false)
    }
}

// MARK: - Apple-Style Dirty Lens Clean Prompt Banner

struct LensCleanPromptBanner: View {
    let isSmudged: Bool
    let justCleaned: Bool
    let onDismiss: () -> Void

    var body: some View {
        if isSmudged || justCleaned {
            HStack(spacing: 8) {
                Image(systemName: justCleaned ? "checkmark.circle.fill" : "sparkles")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(justCleaned ? BrandColor.teal : BrandColor.amber)

                VStack(alignment: .leading, spacing: 1) {
                    Text(justCleaned ? "镜头已洁净" : "建议擦拭后置镜头")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(BrandColor.cream)
                    if !justCleaned {
                        Text("检测到轻微雾化眩光，轻拭镜片画面更通透")
                            .font(.system(size: 10))
                            .foregroundStyle(BrandColor.cream.opacity(0.72))
                            .lineLimit(1)
                    }
                }

                if !justCleaned {
                    Button(action: onDismiss) {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(BrandColor.cream.opacity(0.7))
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.10), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("忽略镜头提醒")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(hex: 0x161719).opacity(0.88), in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder((justCleaned ? BrandColor.teal : BrandColor.amber).opacity(0.45), lineWidth: 0.9)
            )
            .shadow(color: .black.opacity(0.38), radius: 10, y: 4)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}

// MARK: - Warm Launch Welcome Reminder Banner

struct WarmWelcomeContent: Equatable {
    let icon: String
    let title: String
    let subtitle: String
    let accent: Color

    static func make(filmTitle: String, ratedISO: Int, festival: ColorFilmFestival?, date: Date = Date()) -> WarmWelcomeContent {
        if let fest = festival {
            return WarmWelcomeContent(
                icon: "sparkles",
                title: fest.badgeTitle + " · " + filmTitle,
                subtitle: "已装卷 EI \(ratedISO) · " + fest.greeting,
                accent: fest.accentColor
            )
        }
        let hour = Calendar.current.component(.hour, from: date)
        if hour >= 6 && hour < 10 {
            return WarmWelcomeContent(
                icon: "sunrise.fill",
                title: "早安，记得核对感光度 EI \(ratedISO)",
                subtitle: "当前胶卷「\(filmTitle)」，晨光柔和很适合顺光拍肤色",
                accent: BrandColor.amber
            )
        } else if hour >= 16 && hour < 19 {
            return WarmWelcomeContent(
                icon: "sun.horizon.fill",
                title: "黄金时刻快到了 · EI \(ratedISO)",
                subtitle: "「\(filmTitle)」在暖斜光下高光过渡格外动人",
                accent: BrandColor.coral
            )
        } else if hour >= 20 || hour < 5 {
            return WarmWelcomeContent(
                icon: "moon.stars.fill",
                title: "夜色渐浓，注意手持安全快门",
                subtitle: "当前「\(filmTitle)」EI \(ratedISO)，拍霓虹推荐试试 500T 绽放绯红光晕",
                accent: BrandColor.teal
            )
        } else {
            return WarmWelcomeContent(
                icon: "film",
                title: "欢迎回来 · 记得调整胶片 ISO",
                subtitle: "当前装卷「\(filmTitle)」EI \(ratedISO)，出发前确认一下光圈与参考线",
                accent: BrandColor.amber
            )
        }
    }
}

struct WarmWelcomeBanner: View {
    let content: WarmWelcomeContent
    let onDismiss: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var presented = false
    @State private var sheenX: CGFloat = -1.2
    @State private var dragY: CGFloat = 0
    @State private var isDismissing = false
    @State private var dismissTask: Task<Void, Never>? = nil

    private func dismissGracefully() {
        guard !isDismissing else { return }
        isDismissing = true
        dismissTask?.cancel()
        withAnimation(reduce ? .easeOut(duration: 0.12) : .timingCurve(0.32, 0.0, 0.2, 1.0, duration: 0.30)) {
            presented = false
            dragY = -12
        }
        dismissTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(reduce ? 130 : 310))
            guard !Task.isCancelled else { return }
            onDismiss()
        }
    }

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(content.accent.opacity(0.18))
                    .frame(width: 34, height: 34)
                Image(systemName: content.icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(content.accent)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(content.title)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(BrandColor.cream)
                    .lineLimit(1)
                Text(content.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(BrandColor.cream.opacity(0.76))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 4)

            Button(action: dismissGracefully) {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(BrandColor.cream.opacity(0.68))
                    .frame(width: 28, height: 28)
                    .background(Color.white.opacity(0.08), in: Circle())
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.88))
            .accessibilityLabel("收起提醒")
        }
        .padding(.leading, 12)
        .padding(.trailing, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: 420)
        .background {
            ZStack {
                Color(hex: 0x16171B).opacity(0.95)
                if !reduce {
                    GeometryReader { geo in
                        LinearGradient(
                            colors: [.clear, BrandColor.cream.opacity(0.12), .clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: geo.size.width * 0.42)
                        .rotationEffect(.degrees(16))
                        .offset(x: sheenX * geo.size.width)
                    }
                    .allowsHitTesting(false)
                }
            }
        }
        .overlay(alignment: .top) {
            content.accent.opacity(0.75).frame(height: 1.5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(content.accent.opacity(0.32), lineWidth: 0.85)
        )
        .shadow(color: .black.opacity(0.42), radius: 16, y: 8)
        .scaleEffect(presented || reduce ? 1.0 : 0.88, anchor: .top)
        .rotation3DEffect(.degrees(presented || reduce ? 0 : -12), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
        .offset(y: (presented || reduce ? 0 : -34) + min(0, dragY))
        .opacity(presented ? 1.0 : 0.0)
        .gesture(
            DragGesture(minimumDistance: 8)
                .onChanged { val in
                    if val.translation.height < 0 { dragY = val.translation.height }
                }
                .onEnded { val in
                    if val.translation.height < -20 {
                        dismissGracefully()
                    } else {
                        withAnimation(.interpolatingSpring(stiffness: 320, damping: 26)) { dragY = 0 }
                    }
                }
        )
        .onTapGesture(perform: dismissGracefully)
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .onAppear {
            withAnimation(reduce ? .easeOut(duration: 0.12) : .interpolatingSpring(stiffness: 265, damping: 24)) {
                presented = true
            }
            if !reduce {
                withAnimation(.easeInOut(duration: 0.85)) {
                    sheenX = 1.4
                }
            }
        }
        .task(id: content) {
            do { try await Task.sleep(for: .seconds(4.8)) } catch { return }
            dismissGracefully()
        }
        .onDisappear { dismissTask?.cancel() }
    }
}
