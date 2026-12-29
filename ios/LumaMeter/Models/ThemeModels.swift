import SwiftUI

/// Exact brand colors sampled from the ColorFilm E app icon (ColorfilmE.png).
enum BrandColor {
    /// Matte obsidian camera body background (#121213)
    static let obsidian = Color(hex: 0x121213)
    /// Elevated dark card surface (#1B1B1D)
    static let surface = Color(hex: 0x1B1B1D)
    /// Secondary dark chip/control surface (#262628)
    static let surfaceElevated = Color(hex: 0x262628)
    /// Warm perforated film-strip cream spine (#F6EFE0)
    static let cream = Color(hex: 0xF6EFE0)
    /// Top ribbon: Coral vermilion red (#FD643F)
    static let coral = Color(hex: 0xFD643F)
    /// Middle ribbon: Golden amber (#FFBE4F)
    static let amber = Color(hex: 0xFFBE4F)
    /// Bottom ribbon: Cine mint teal (#4CBEB1)
    static let teal = Color(hex: 0x4CBEB1)

    /// Signature tri-color horizontal icon gradient (Coral → Amber → Mint Teal)
    static let triGradient = LinearGradient(
        colors: [coral, amber, teal],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Warm hero button gradient (Coral → Amber)
    static let warmGradient = LinearGradient(
        colors: [coral, amber],
        startPoint: .leading,
        endPoint: .trailing
    )
}

enum AppTheme: String, CaseIterable, Identifiable, Codable {
    case instrument
    case silverRangefinder
    case daylight

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .instrument: return "黑机"
        case .silverRangefinder: return "奶油银"
        case .daylight: return "日光白"
        }
    }

    var displayName: String {
        switch self {
        case .instrument: return "ColorFilm 黑机曜石风"
        case .silverRangefinder: return "ColorFilm 奶油胶片风"
        case .daylight: return "日光白"
        }
    }

    var palette: ThemePalette {
        switch self {
        case .instrument:
            return ThemePalette(
                background: BrandColor.obsidian,
                surface: BrandColor.surface,
                surfaceSecondary: BrandColor.surfaceElevated,
                hairline: BrandColor.cream.opacity(0.09),
                hairlineStrong: BrandColor.cream.opacity(0.18),
                textPrimary: BrandColor.cream,
                textMuted: Color(hex: 0xB5AFA3),
                textDim: Color(hex: 0x858077),
                accent: BrandColor.coral,
                accentSecondary: BrandColor.amber,
                accentTertiary: BrandColor.teal,
                onAccent: .white,
                ok: BrandColor.teal,
                danger: BrandColor.coral,
                dialTop: Color(hex: 0x1C1C1E),
                dialMid: Color(hex: 0x2A2A2D),
                dialBottom: Color(hex: 0x131315),
                dialTick: BrandColor.cream.opacity(0.36),
                dialTickMajor: BrandColor.cream,
                shutterRing: BrandColor.coral.opacity(0.75),
                preferredColorScheme: .dark
            )
        case .silverRangefinder:
            return ThemePalette(
                background: Color(hex: 0xEFE9DC),
                surface: Color(hex: 0xFAF6EC),
                surfaceSecondary: Color(hex: 0xE2DAC8),
                hairline: Color(hex: 0x18181A).opacity(0.12),
                hairlineStrong: Color(hex: 0x18181A).opacity(0.24),
                textPrimary: Color(hex: 0x18181A),
                textMuted: Color(hex: 0x5A564E),
                textDim: Color(hex: 0x6D675B),
                accent: Color(hex: 0xB43F21),
                accentSecondary: Color(hex: 0x8A500C),
                accentTertiary: Color(hex: 0x086F65),
                onAccent: .white,
                ok: Color(hex: 0x086F65),
                danger: Color(hex: 0xDC3E22),
                dialTop: Color(hex: 0xD8D1C2),
                dialMid: Color(hex: 0xFAF5E8),
                dialBottom: Color(hex: 0xCEC6B5),
                dialTick: Color(hex: 0x18181A).opacity(0.38),
                dialTickMajor: Color(hex: 0x18181A),
                shutterRing: Color(hex: 0xB43F21).opacity(0.68),
                preferredColorScheme: .light
            )
        case .daylight:
            return ThemePalette(
                background: Color(hex: 0xF1F3F6),
                surface: Color(hex: 0xFFFFFF),
                surfaceSecondary: Color(hex: 0xE3E8EE),
                hairline: Color(hex: 0x16202B).opacity(0.12),
                hairlineStrong: Color(hex: 0x16202B).opacity(0.24),
                textPrimary: Color(hex: 0x16202B),
                textMuted: Color(hex: 0x455364),
                textDim: Color(hex: 0x576577),
                accent: Color(hex: 0xB43F21),
                accentSecondary: Color(hex: 0x8A500C),
                accentTertiary: Color(hex: 0x086F65),
                onAccent: .white,
                ok: Color(hex: 0x086F65),
                danger: Color(hex: 0xDC3E22),
                dialTop: Color(hex: 0xDCE3EA),
                dialMid: Color(hex: 0xFFFFFF),
                dialBottom: Color(hex: 0xD5DDE7),
                dialTick: Color(hex: 0x16202B).opacity(0.38),
                dialTickMajor: Color(hex: 0x16202B),
                shutterRing: Color(hex: 0xB43F21).opacity(0.68),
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
    let accentTertiary: Color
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

    var accentSoft: Color { accent.opacity(0.16) }
    var accentSecondarySoft: Color { accentSecondary.opacity(0.16) }
    var accentTertiarySoft: Color { accentTertiary.opacity(0.16) }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
