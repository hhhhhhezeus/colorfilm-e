import SwiftUI

struct ModeSelectorBar: View {
    let palette: ThemePalette
    @Binding var shootingMode: ShootingMode
    @Binding var meteringMode: MeteringMode
    var onModeChange: (ShootingMode) -> Void
    var onMeterChange: (MeteringMode) -> Void

    var body: some View {
        VStack(spacing: 7) {
            // P / A / S / M Mode Selector
            HStack(spacing: 4) {
                ForEach(ShootingMode.allCases) { mode in
                    let active = mode == shootingMode
                    Button {
                        onModeChange(mode)
                    } label: {
                        HStack(spacing: 3) {
                            Text(mode.rawValue)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                            Text(mode.shortTitle)
                                .font(.system(size: 9.5, weight: .medium))
                                .opacity(0.86)
                        }
                        .foregroundColor(active ? palette.onAccent : palette.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 31)
                        .background(active ? palette.accent : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
            .padding(3)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(palette.hairline, lineWidth: 1))

            // 4 Metering Modes
            HStack(spacing: 5) {
                ForEach(MeteringMode.allCases) { meter in
                    let active = meter == meteringMode
                    Button {
                        onMeterChange(meter)
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: iconName(for: meter))
                                .font(.system(size: 14, weight: .medium))
                            Text(meter.displayName)
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(active ? palette.accent : palette.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(active ? palette.accentSoft : palette.surface, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
                    }
                }
            }
        }
    }

    private func iconName(for mode: MeteringMode) -> String {
        switch mode {
        case .matrix: return "square.grid.3x3"
        case .centerWeighted: return "viewfinder.circle"
        case .spot: return "scope"
        case .highlightWeighted: return "sparkle"
        }
    }
}
