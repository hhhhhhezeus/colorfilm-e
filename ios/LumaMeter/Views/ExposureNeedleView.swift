import SwiftUI

struct ExposureNeedleView: View {
    let palette: ThemePalette
    let isManual: Bool
    let needleEV: Double

    private var isCentered: Bool { abs(needleEV) < 0.22 }

    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text(isManual ? "实时测光偏移 (负暗 / 正亮)" : "曝光补偿 EV")
                    .font(.system(size: 10))
                    .foregroundColor(palette.textMuted)
                Spacer()
                Text("\(ExposureCalculator.formatEV(needleEV, showPlus: true)) EV")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(isManual && isCentered ? palette.ok : (isManual && abs(needleEV) >= 1.5 ? palette.danger : palette.textPrimary))
            }

            GeometryReader { geo in
                let w = geo.size.width
                let clamped = ExposureCalculator.clamp(needleEV, -3.0, 3.0)
                let xPos = CGFloat((clamped + 3.0) / 6.0) * (w - 24) + 12

                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(palette.surface)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline, lineWidth: 1))

                    HStack(spacing: 0) {
                        ForEach(0..<19, id: \.self) { i in
                            let isZero = i == 9
                            let isMajor = i % 3 == 0
                            VStack(spacing: 1) {
                                if isMajor {
                                    Text(i == 9 ? "0" : "\(i > 9 ? "+" : "")\((i - 9) / 3)")
                                        .font(.system(size: 8, design: .monospaced))
                                        .foregroundColor(palette.textDim)
                                } else {
                                    Spacer().frame(height: 9)
                                }
                                Rectangle()
                                    .fill(isZero ? palette.textPrimary : (isMajor ? palette.textMuted : palette.textDim))
                                    .frame(width: isZero ? 2 : (isMajor ? 1.5 : 1), height: isZero ? 9 : (isMajor ? 7 : 4))
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.horizontal, 6)

                    RoundedRectangle(cornerRadius: 2)
                        .fill(isCentered ? palette.ok : palette.accent)
                        .frame(width: 4, height: 18)
                        .position(x: xPos, y: geo.size.height / 2)
                }
            }
            .frame(height: 24)
        }
    }
}
