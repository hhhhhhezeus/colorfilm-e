import SwiftUI

enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case instrument
    case cinemaHUD
    case silverRangefinder

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .instrument: return "仪表"
        case .cinemaHUD: return "HUD"
        case .silverRangefinder: return "银灰"
        }
    }

    var displayName: String {
        switch self {
        case .instrument: return "精密相机仪表风"
        case .cinemaHUD: return "现代专业取景器 HUD"
        case .silverRangefinder: return "复古银灰机械风"
        }
    }

    var palette: ThemePalette {
        switch self {
        case .instrument:
            return ThemePalette(
                background: Color(hex: 0x141517),
                surface: Color(hex: 0x1C1E22),
                surfaceSecondary: Color(hex: 0x24272C),
                hairline: Color.white.opacity(0.09),
                hairlineStrong: Color.white.opacity(0.18),
                textPrimary: Color(hex: 0xF3F3F0),
                textMuted: Color(hex: 0x9A9EA8),
                textDim: Color(hex: 0x666B75),
                accent: Color(hex: 0xE03C28),
                accentSecondary: Color(hex: 0xE5A93B),
                onAccent: .white,
                ok: Color(hex: 0x46B978),
                danger: Color(hex: 0xF04838),
                dialTop: Color(hex: 0x1B1D21),
                dialMid: Color(hex: 0x2A2D34),
                dialBottom: Color(hex: 0x121316),
                dialTick: Color(hex: 0xF3F3F0).opacity(0.36),
                dialTickMajor: Color(hex: 0xF3F3F0),
                shutterRing: Color(hex: 0x3D4149),
                preferredColorScheme: .dark
            )
        case .cinemaHUD:
            return ThemePalette(
                background: Color(hex: 0x050608),
                surface: Color(hex: 0x0B0E14),
                surfaceSecondary: Color(hex: 0x121822),
                hairline: Color(hex: 0x38D9F5).opacity(0.14),
                hairlineStrong: Color(hex: 0x38D9F5).opacity(0.32),
                textPrimary: Color(hex: 0xEEF9FC),
                textMuted: Color(hex: 0x7FA2B0),
                textDim: Color(hex: 0x4C6470),
                accent: Color(hex: 0x38D9F5),
                accentSecondary: Color(hex: 0xA3F046),
                onAccent: Color(hex: 0x041014),
                ok: Color(hex: 0xA3F046),
                danger: Color(hex: 0xFF4E6A),
                dialTop: Color(hex: 0x06080C),
                dialMid: Color(hex: 0x0E141E),
                dialBottom: Color(hex: 0x06080C),
                dialTick: Color(hex: 0x38D9F5).opacity(0.38),
                dialTickMajor: Color(hex: 0xEAFAFF),
                shutterRing: Color(hex: 0x38D9F5).opacity(0.5),
                preferredColorScheme: .dark
            )
        case .silverRangefinder:
            return ThemePalette(
                background: Color(hex: 0xE5E2DC),
                surface: Color(hex: 0xF5F3EE),
                surfaceSecondary: Color(hex: 0xD8D4CC),
                hairline: Color(hex: 0x1A1B1E).opacity(0.12),
                hairlineStrong: Color(hex: 0x1A1B1E).opacity(0.24),
                textPrimary: Color(hex: 0x18191C),
                textMuted: Color(hex: 0x585B63),
                textDim: Color(hex: 0x81848C),
                accent: Color(hex: 0xD9411E),
                accentSecondary: Color(hex: 0x1E8254),
                onAccent: .white,
                ok: Color(hex: 0x1E8254),
                danger: Color(hex: 0xC62F18),
                dialTop: Color(hex: 0xCCC7BE),
                dialMid: Color(hex: 0xF3F1EC),
                dialBottom: Color(hex: 0xC2BDB4),
                dialTick: Color(hex: 0x18191C).opacity(0.38),
                dialTickMajor: Color(hex: 0x18191C),
                shutterRing: Color(hex: 0x9D988F),
                preferredColorScheme: .light
            )
        }
    }
}

struct ThemePalette {
    let background: Color
    let surface: Color
    let surfaceSecondary: Color
    let hairline: Color
    let hairlineStrong: Color
    let textPrimary: Color
    let textMuted: Color
    let textDim: Color
    let accent: Color
    let accentSecondary: Color
    let onAccent: Color
    let ok: Color
    let danger: Color
    let dialTop: Color
    let dialMid: Color
    let dialBottom: Color
    let dialTick: Color
    let dialTickMajor: Color
    let shutterRing: Color
    let preferredColorScheme: ColorScheme

    var accentSoft: Color { accent.opacity(0.15) }
    var accentSecondarySoft: Color { accentSecondary.opacity(0.15) }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
