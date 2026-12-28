import SwiftUI

struct KnurledDialView: View {
    let palette: ThemePalette
    let targetTitle: String
    var onStep: (Int) -> Void

    @State private var visualOffset: CGFloat = 0
    @State private var dragAccum: CGFloat = 0
    @State private var lastDragX: CGFloat? = nil

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                HStack(spacing: 4) {
                    Text("调节目标：").foregroundColor(palette.textMuted)
                    Text(targetTitle).fontWeight(.semibold).foregroundColor(palette.textPrimary)
                }
                .font(.system(size: 10.5))
                Spacer()
                Text("滑动滚花微调 1/3 档")
                    .font(.system(size: 10))
                    .foregroundColor(palette.textMuted)
            }

            HStack(spacing: 6) {
                Button { onStep(-1) } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 34, height: 44)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(colors: [palette.dialTop, palette.dialMid, palette.dialBottom], startPoint: .top, endPoint: .bottom))

                    Canvas { ctx, size in
                        let spacing: CGFloat = 8
                        let phase = visualOffset.truncatingRemainder(dividingBy: spacing * 4)
                        var x = -spacing * 4 + phase
                        var idx = 0
                        while x < size.width + spacing * 4 {
                            let isMajor = idx % 4 == 0
                            let tickH = isMajor ? size.height * 0.68 : size.height * 0.44
                            let rect = CGRect(x: x, y: (size.height - tickH) / 2, width: isMajor ? 2 : 1.2, height: tickH)
                            ctx.fill(Path(rect), with: .color(isMajor ? palette.dialTickMajor : palette.dialTick))
                            x += spacing
                            idx += 1
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .mask(
                        LinearGradient(
                            stops: [
                                .init(color: .clear, location: 0),
                                .init(color: .black, location: 0.18),
                                .init(color: .black, location: 0.82),
                                .init(color: .clear, location: 1)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                    Rectangle()
                        .fill(palette.accent)
                        .frame(width: 2.5, height: 44)
                }
                .frame(height: 44)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairlineStrong, lineWidth: 1))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if let prev = lastDragX {
                                let dx = value.location.x - prev
                                visualOffset += dx
                                dragAccum += dx
                                let stepPx: CGFloat = 18
                                while abs(dragAccum) >= stepPx {
                                    onStep(dragAccum > 0 ? -1 : 1)
                                    dragAccum -= (dragAccum > 0 ? stepPx : -stepPx)
                                }
                            }
                            lastDragX = value.location.x
                        }
                        .onEnded { _ in
                            lastDragX = nil
                            dragAccum = 0
                        }
                )

                Button { onStep(1) } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(width: 34, height: 44)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairline, lineWidth: 1))
                }
            }
        }
    }
}
