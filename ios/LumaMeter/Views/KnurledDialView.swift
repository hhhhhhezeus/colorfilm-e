import SwiftUI

/// A fixed index over a moving, physically labelled 1/3-stop scale.
struct KnurledDialView: View {
    let palette: ThemePalette
    let scale: MeterScale
    let onSelect: (Int) -> Void
    @GestureState private var dragging = false
    @State private var origin: Int?
    @State private var remainder: CGFloat = 0

    var body: some View {
        HStack(spacing: 0) {
            stepButton(-1)
            GeometryReader { geo in
                let width = geo.size.width
                let pitch = min(25, max(17, width / 15.5))
                let center = width / 2
                ZStack {
                    Canvas { context, size in
                        let lower = max(scale.range.lowerBound, scale.index - 12)
                        let upper = min(scale.range.upperBound, scale.index + 12)
                        for step in lower...upper {
                            let dx = CGFloat(step - scale.index) * pitch + (dragging ? remainder : 0)
                            let x = center + dx
                            let major = step % 3 == 0
                            let height: CGFloat = major ? 16 : 8
                            let color = major ? palette.textPrimary : palette.textDim
                            context.fill(Path(CGRect(x: x - 0.75, y: 9, width: 1.5, height: height)), with: .color(color))
                            if major && x >= 23 && x <= size.width - 23 {
                                let label = Text(verbatim: scale.label(step))
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundColor(step == scale.index ? palette.accentSecondary : palette.textMuted)
                                context.draw(label, at: CGPoint(x: x, y: 37))
                            }
                        }
                    }
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0),
                                                 .init(color: .black, location: 0.12),
                                                 .init(color: .black, location: 0.88),
                                                 .init(color: .clear, location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(dragging ? BrandColor.coral : palette.accentSecondary)
                        .frame(width: 3, height: 23)
                        .scaleEffect(dragging ? 1.14 : 1.0)
                        .shadow(color: (dragging ? BrandColor.coral : palette.accentSecondary).opacity(dragging ? 0.55 : 0.0), radius: 4)
                        .animation(.interpolatingSpring(stiffness: 420, damping: 24), value: dragging)
                        .position(x: center, y: 14)
                }
                .clipped()
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .updating($dragging) { _, active, _ in active = true }
                    .onChanged { drag in
                        let start = origin ?? scale.index
                        if origin == nil { origin = start }
                        let raw = CGFloat(start) - drag.translation.width / pitch
                        let bounded = min(CGFloat(scale.range.upperBound), max(CGFloat(scale.range.lowerBound), raw))
                        let index = Int(bounded.rounded())
                        remainder = (CGFloat(index) - bounded) * pitch
                        select(index)
                    }
                    .onEnded { drag in
                        if abs(drag.translation.width) < 5, abs(drag.translation.height) < 8 {
                            select((origin ?? scale.index) + Int(((drag.location.x - center) / pitch).rounded()))
                        } else {
                            // Subtle 120fps weighted brass momentum flick (up to ±3 stops)
                            let extraW = drag.predictedEndTranslation.width - drag.translation.width
                            let extraSteps = max(-3, min(3, Int((-extraW / (pitch * 2.4)).rounded())))
                            if extraSteps != 0 {
                                select(scale.index + extraSteps)
                            }
                        }
                        origin = nil
                        withAnimation(.interpolatingSpring(stiffness: 360, damping: 28)) {
                            remainder = 0
                        }
                    })
                .onChange(of: dragging) { _, active in if !active { origin = nil } }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(scale.title)
                .accessibilityValue(scale.label(scale.index))
                .accessibilityAdjustableAction { direction in
                    select(scale.index + (direction == .increment ? 1 : -1))
                }
            }
            stepButton(1)
        }
        .frame(height: 48)
        .padding(.horizontal, 4)
    }

    private func select(_ step: Int) {
        let bounded = scale.bounded(step)
        if bounded != scale.index { onSelect(bounded) }
    }

    private func stepButton(_ direction: Int) -> some View {
        Button { select(scale.index + direction) } label: {
            Image(systemName: direction < 0 ? "minus" : "plus")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(palette.textPrimary)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .disabled(!scale.range.contains(scale.index + direction))
        .opacity(scale.range.contains(scale.index + direction) ? 1 : 0.3)
        .accessibilityLabel(scale.title + (direction < 0 ? "减一格" : "加一格"))
    }
}
