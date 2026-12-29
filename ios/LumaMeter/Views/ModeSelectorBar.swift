import SwiftUI

struct ModeSelectorBar: View {
    let palette: ThemePalette
    let reading: ExposureResult
    let kelvin: Int
    let live: Bool
    let locked: Bool
    var compact: Bool = false
    let onMode: (ShootingMode) -> Void
    @Namespace private var priorityNS

    private var isAperturePriority: Bool {
        reading.mode != .shutterPriority
    }

    var body: some View {
        HStack(spacing: compact ? 4 : 8) {
            HStack(spacing: 3) {
                priorityPill(title: "光圈优先", icon: "camera.aperture", selected: isAperturePriority,
                             activeFill: palette.accent, activeInk: palette.preferredColorScheme == .dark ? BrandColor.obsidian : .white) {
                    withAnimation(.interpolatingSpring(stiffness: 380, damping: 28)) {
                        onMode(.aperturePriority)
                    }
                }
                priorityPill(title: "快门优先", icon: "timer", selected: !isAperturePriority,
                             activeFill: palette.accentTertiary, activeInk: palette.preferredColorScheme == .dark ? BrandColor.obsidian : .white) {
                    withAnimation(.interpolatingSpring(stiffness: 380, damping: 28)) {
                        onMode(.shutterPriority)
                    }
                }
            }
            .padding(3)
            .background(palette.surfaceSecondary, in: Capsule())
            .overlay(Capsule().stroke(palette.hairlineStrong, lineWidth: 0.6))

            Spacer(minLength: 4)

            HStack(spacing: compact ? 4 : 8) {
                Text(live ? String(format: "EV %.1f", reading.ev100) : "EV —")
                    .foregroundStyle(locked ? palette.accentSecondary : palette.textPrimary)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.20), value: reading.ev100)
                    .accessibilityLabel(live ? String(format: "EV 100，%.1f", reading.ev100) : "等待测光")
                Rectangle().fill(palette.hairlineStrong).frame(width: 1, height: 12)
                Text(verbatim: live ? "\(kelvin)K" : "— K")
                    .foregroundStyle(palette.textMuted)
                    .contentTransition(.numericText())
                    .animation(.snappy(duration: 0.20), value: kelvin)
            }
            .font(.system(size: compact ? 12 : 13.5, weight: .semibold, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.74)
            .layoutPriority(1)
        }
        .padding(.horizontal, compact ? 10 : 14)
        .frame(height: compact ? 38 : 46)
    }

    private func priorityPill(title: String, icon: String, selected: Bool,
                              activeFill: Color, activeInk: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: compact ? 10 : 11, weight: .bold))
                Text(title).lineLimit(1).minimumScaleFactor(0.8)
                    .font(.system(size: compact ? 11.5 : 12.5, weight: selected ? .bold : .medium))
            }
            .foregroundStyle(selected ? activeInk : palette.textMuted)
            .padding(.horizontal, compact ? 5 : 11)
            .frame(height: compact ? 26 : 30)
            .background {
                if selected {
                    Capsule()
                        .fill(activeFill)
                        .matchedGeometryEffect(id: "priorityPill", in: priorityNS)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.95))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
