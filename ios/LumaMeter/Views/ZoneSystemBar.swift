import SwiftUI

/// Each stop occupies one cell. The range line and samples share the cell-centre scale.
struct ZoneSystemBar: View {
    let palette: ThemePalette
    let activeZone: ZoneInfo
    let exposureEV100: Double
    let spotAEV100: Double?
    let spotBEV100: Double?
    let latitudeProfile: FilmLatitudeProfile
    let onPlaceZone: (Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        GeometryReader { geo in
            let step = geo.size.width / 11
            let low = max(0, min(10, latitudeProfile.shadowZoneMin))
            let high = max(low, min(10, latitudeProfile.highlightZoneMax))
            ZStack(alignment: .topLeading) {
                HStack(spacing: 0) {
                    ForEach(0..<11, id: \.self) { index in
                        Button { onPlaceZone(index) } label: {
                            Text(ExposureCalculator.zoneRomans[index])
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(index < 5 ? Color.white : Color.black)
                                .frame(width: step, height: 27)
                                .background(Color(white: 0.045 + Double(index) * 0.093))
                                .padding(.vertical, 8)
                                .contentShape(Rectangle())
                        }
                        .accessibilityLabel("区域 " + ExposureCalculator.zoneRomans[index])
                        .accessibilityAddTraits(activeZone.index == index ? .isSelected : [])
                    }
                }
                .mask(RoundedRectangle(cornerRadius: 6).frame(height: 27))
                Capsule().fill(palette.accentTertiary)
                    .frame(width: (high - low) * step, height: 3)
                    .offset(x: (low + 0.5) * step, y: 39)
                RoundedRectangle(cornerRadius: 4).strokeBorder(palette.accent, lineWidth: 2)
                    .frame(width: step, height: 27).offset(x: CGFloat(activeZone.index) * step, y: 8)
                    .animation(reduce ? nil : .smooth(duration: 0.24), value: activeZone.index)
                    .allowsHitTesting(false)
                if let a = spotAEV100 { pin(a, step: step, top: true) }
                if let b = spotBEV100 { pin(b, step: step, top: false) }
            }
        }
        .frame(height: 50)
        .buttonStyle(.plain)
    }

    private func pin(_ ev: Double, step: CGFloat, top: Bool) -> some View {
        let value = min(10, max(0, 5 + ev - exposureEV100))
        return Circle().fill(top ? BrandColor.amber : Color.white)
            .overlay(Circle().stroke(BrandColor.obsidian, lineWidth: 1.5))
            .frame(width: 10, height: 10)
            .position(x: (value + 0.5) * step, y: top ? 8 : 35)
            .animation(reduce ? nil : .smooth(duration: 0.18), value: value)
            .transition(.opacity).allowsHitTesting(false).accessibilityHidden(true)
    }
}
