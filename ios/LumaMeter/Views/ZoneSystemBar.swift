import SwiftUI

struct ZoneSystemBar: View {
    let palette: ThemePalette
    let activeZone: ZoneInfo
    let exposureEV100: Double
    let spotAEV100: Double?
    let spotBEV100: Double?

    private static let swatches: [Color] = [
        Color(hex: 0x070708), Color(hex: 0x161618), Color(hex: 0x29292C),
        Color(hex: 0x404044), Color(hex: 0x5A5A5F), Color(hex: 0x76767A),
        Color(hex: 0x949498), Color(hex: 0xB2B2B6), Color(hex: 0xCFCFD2),
        Color(hex: 0xE8E8EA), Color(hex: 0xFBFBFC)
    ]

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Text("ZONE \(activeZone.roman)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundColor(palette.accentSecondary)
                Text(activeZone.description)
                    .font(.system(size: 10.5))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(1)
                Spacer()
                Text(deltaSummary)
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 4))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(palette.hairline, lineWidth: 1))
            }

            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    HStack(spacing: 0) {
                        ForEach(0..<11, id: \.self) { i in
                            Text(ExposureCalculator.zoneRomans[i])
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(i <= 5 ? .white.opacity(0.92) : .black.opacity(0.85))
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(Self.swatches[i])
                                .overlay(
                                    i == 5 ? Rectangle().stroke(Color.white.opacity(0.6), lineWidth: 1.5) : nil
                                )
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(palette.hairlineStrong, lineWidth: 1))

                    // Live Zone Marker
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.accentSecondary)
                        .frame(width: 3, height: 28)
                        .position(x: w * CGFloat(activeZone.zone / 10.0), y: 11)

                    if let a = spotAEV100 {
                        let za = ExposureCalculator.evToZone(spotEV100: a, exposureEV100: exposureEV100)
                        abPin("A", color: Color(hex: 0x4BC5FF))
                            .position(x: w * CGFloat(za.zone / 10.0), y: 0)
                    }
                    if let b = spotBEV100 {
                        let zb = ExposureCalculator.evToZone(spotEV100: b, exposureEV100: exposureEV100)
                        abPin("B", color: Color(hex: 0xFFD152))
                            .position(x: w * CGFloat(zb.zone / 10.0), y: 0)
                    }
                }
            }
            .frame(height: 22)
        }
    }

    private var deltaSummary: String {
        if let a = spotAEV100, let b = spotBEV100 {
            let cmp = ExposureCalculator.compareZones(spotA: a, spotB: b)
            let fit = cmp.slideOk ? "反转片可载" : (cmp.negativeOk ? "负片可载" : (cmp.digitalOk ? "RAW可载" : "超高反差"))
            return String(format: "Δ %.1fEV · %@", cmp.deltaEV, fit)
        }
        return "点A/B测反差"
    }

    private func abPin(_ letter: String, color: Color) -> some View {
        Text(letter)
            .font(.system(size: 8, weight: .heavy, design: .monospaced))
            .foregroundColor(.black)
            .frame(width: 13, height: 13)
            .background(color, in: Circle())
            .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
    }
}
