import SwiftUI
import Foundation
import CoreGraphics
import CoreImage
import ImageIO
import Accelerate
#if os(iOS)
import UIKit
#endif

struct TableLamp {
    var lit: Bool
    var level = 5
    var temperature = 1

    private static let lumaCurve: [Double] = [0.18, 0.34, 0.54, 0.77, 1.0]

    var luma: Double {
        guard lit else { return 0.0 }
        let idx = min(4, max(0, level - 1))
        return Self.lumaCurve[idx]
    }
    var output: Double { luma }
    var tubeHex: UInt32 { temperature == 0 ? 0xFFE4B5 : (temperature == 2 ? 0xDCEBFF : 0xFAF8F3) }
    var tube: Color { Color(hex: tubeHex) }
    var name: String { temperature == 0 ? "暖白" : (temperature == 2 ? "冷白" : "中性") }
    var kelvinLabel: String { temperature == 0 ? "3200K" : (temperature == 2 ? "6500K" : "5000K") }
    var percentLabel: String { lit ? "\(Int((luma * 100).rounded()))%" : "关灯" }
    var glow: Color { lit ? BrandColor.amber : Color(hex: 0x62656A) }
    var surround: Color {
        let tint = temperature == 0 ? (255.0, 228.0, 181.0) : (temperature == 2 ? (220.0, 235.0, 255.0) : (250.0, 248.0, 243.0))
        func mix(_ off: Double, _ on: Double) -> Double { (off + (on - off) * luma) / 255.0 }
        return Color(red: mix(54, tint.0), green: mix(56, tint.1), blue: mix(61, tint.2))
    }
}

/// Cached 16-bit half-float extended linear Display P3 opal diffuser textures.
/// Lets the light table glass and punched 135 sprocket holes physically glow in XDR HDR (> 1.0 linear).
private enum HDRLightBoxTexture {
    private static let lock = NSLock()
    private static var cache: [String: UIImage] = [:]
    private static let colorSpace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
    private static let ciContext: CIContext = {
        if let cs = colorSpace {
            return CIContext(options: [.workingColorSpace: cs, .useSoftwareRenderer: false])
        }
        return CIContext()
    }()

    static func uiImage(level: Int, temperature: Int) -> UIImage? {
        let clampedLevel = min(5, max(1, level))
        let key = "\(clampedLevel)-\(temperature)"
        lock.lock()
        if let hit = cache[key] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        guard let cs = colorSpace else { return nil }
        let lumaCurve: [Float] = [0.22, 0.38, 0.56, 0.78, 1.0]
        let luma = lumaCurve[clampedLevel - 1]
        let tint: (Float, Float, Float) = temperature == 0
            ? (1.06, 0.96, 0.80)
            : (temperature == 2 ? (0.88, 0.97, 1.08) : (1.0, 0.99, 0.97))

        let size = 96
        let centerGain: Float = 0.26 + luma * 0.42
        let edgeGain: Float = 0.18 + luma * 0.30
        var floats = [Float](repeating: 1.0, count: size * size * 4)
        let denom = Float(size - 1)
        for y in 0..<size {
            let ny = (Float(y) / denom) * 2.0 - 1.0
            // Subtle dual-tube vertical opal radiance undulation
            let tubeWave: Float = 1.0 + 0.04 * luma * cos(ny * .pi * 2.0)
            for x in 0..<size {
                let nx = (Float(x) / denom) * 2.0 - 1.0
                let r2 = min(1.0, (nx * nx * 0.75 + ny * ny * 0.95) * 0.62)
                let gain = (centerGain + (edgeGain - centerGain) * r2) * tubeWave
                let idx = (y * size + x) * 4
                floats[idx] = gain * tint.0
                floats[idx + 1] = gain * tint.1
                floats[idx + 2] = gain * tint.2
                floats[idx + 3] = 1.0
            }
        }

        let data = floats.withUnsafeBufferPointer { Data(buffer: $0) }
        let ci = CIImage(
            bitmapData: data,
            bytesPerRow: size * 4 * MemoryLayout<Float>.size,
            size: CGSize(width: size, height: size),
            format: .RGBAf,
            colorSpace: cs
        )
        guard let cg = ciContext.createCGImage(ci, from: ci.extent, format: .RGBAh, colorSpace: cs) else { return nil }
        let img = UIImage(cgImage: cg)
        lock.lock()
        cache[key] = img
        lock.unlock()
        return img
    }
}

/// Sleek anodized charcoal-graphite light table with frosted opal LED panel (automatic XDR HDR when lit).
struct LightTableBackdrop: View {
    var lit = true
    var level = 5
    var temperature = 1
    var millimetre: CGFloat = 0
    var ruler = false
    var bezel: CGFloat = 8

    static func surround(lit: Bool) -> Color { TableLamp(lit: lit).surround }

    private static let frost: CGImage? = {
        var seed: UInt32 = 263
        let bytes = (0..<(192 * 192)).map { _ -> UInt8 in
            seed = 1664525 &* seed &+ 1013904223
            return UInt8(seed >> 24)
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(
            width: 192, height: 192, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 192,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: provider, decode: nil,
            shouldInterpolate: false, intent: .defaultIntent
        )
    }()

    var body: some View {
        let lamp = TableLamp(lit: lit, level: level, temperature: temperature)
        let well = RoundedRectangle(cornerRadius: 10, style: .continuous)
        ZStack {
            // Machined anodized brushed graphite-aluminum enclosure
            LinearGradient(
                colors: [Color(hex: 0x26282E), Color(hex: 0x181A1E), Color(hex: 0x111215)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            // Subtle directional brushed aluminum sheen
            LinearGradient(
                stops: [
                    .init(color: .white.opacity(0.06), location: 0),
                    .init(color: .clear, location: 0.35),
                    .init(color: .white.opacity(0.03), location: 0.68),
                    .init(color: .black.opacity(0.18), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
            if let frost = Self.frost {
                Image(decorative: frost, scale: 1.5).resizable(resizingMode: .tile)
                    .interpolation(.none).opacity(0.075).blendMode(.overlay)
            }
            // Precision corner anodized chassis fasteners
            GeometryReader { geo in
                let inset = max(4.0, bezel * 0.45)
                let pts: [CGPoint] = [
                    CGPoint(x: inset, y: inset),
                    CGPoint(x: geo.size.width - inset, y: inset),
                    CGPoint(x: inset, y: geo.size.height - inset),
                    CGPoint(x: geo.size.width - inset, y: geo.size.height - inset)
                ]
                ForEach(0..<4, id: \.self) { i in
                    ZStack {
                        Circle().fill(Color(hex: 0x2F3238)).frame(width: 4.5, height: 4.5)
                            .overlay(Circle().stroke(.black.opacity(0.65), lineWidth: 0.5))
                        Rectangle().fill(.black.opacity(0.55)).frame(width: 2.6, height: 0.6)
                            .rotationEffect(.degrees(Double(i) * 35 + 22))
                    }
                    .position(pts[i])
                }
            }
            ZStack {
                // Unlit frosted milky-slate acrylic with subtle overhead room ambient gradient
                LinearGradient(
                    colors: [Color(hex: 0x3C3E44), Color(hex: 0x36383E), Color(hex: 0x32343A)],
                    startPoint: .topLeading, endPoint: .bottomTrailing
                )
                // Perceptual XDR HDR opal diffuser glass (automatic whenever lamp is ON)
                if lit, let hdrGlass = HDRLightBoxTexture.uiImage(level: level, temperature: temperature) {
                    Image(uiImage: hdrGlass)
                        .resizable()
                        .interpolation(.high)
                        .allowedDynamicRange(.high)
                } else {
                    lamp.tube.opacity(lamp.luma)
                }
                if let frost = Self.frost {
                    Image(decorative: frost, scale: 2).resizable(resizingMode: .tile)
                        .interpolation(.none).opacity(lit ? (0.045 - 0.016 * lamp.luma) : 0.08)
                        .allowsHitTesting(false)
                }
                // Subtle warm/neutral/cool inner bezel light spill
                well.strokeBorder(lamp.tube.opacity(0.32 * lamp.luma), lineWidth: 2.2).blur(radius: 3)
                // Double-stepped recessed glass well bevel shadow for physical depth
                well.strokeBorder(.black.opacity(lit ? 0.30 : 0.48), lineWidth: 4.5).blur(radius: 3.5)
                well.strokeBorder(.black.opacity(lit ? 0.22 : 0.36), lineWidth: 1.1)
                if ruler && millimetre > 0 {
                    Canvas { ctx, size in
                        let ink = Color.black.opacity(lit ? 0.36 : 0.44)
                        var ticks = Path()
                        let step = millimetre < 1.8 ? 5 : 1
                        // Top horizontal mm/cm calibration scale
                        for i in stride(from: 0, through: Int(max(0, size.width - 20) / millimetre), by: step) {
                            let x = CGFloat(i) * millimetre + 10
                            ticks.move(to: CGPoint(x: x, y: 0))
                            ticks.addLine(to: CGPoint(x: x, y: i % 10 == 0 ? 7.5 : (i % 5 == 0 ? 5 : 3)))
                            if i % 20 == 0 {
                                let text = Text(verbatim: String(i))
                                    .font(.system(size: 8, design: .monospaced))
                                    .foregroundColor(ink)
                                ctx.draw(text, at: CGPoint(x: x, y: 15))
                            }
                        }
                        // Left vertical cm reference ticks
                        for i in stride(from: 10, through: Int(max(0, size.height - 20) / millimetre), by: 5) {
                            let y = CGFloat(i) * millimetre + 10
                            ticks.move(to: CGPoint(x: 0, y: y))
                            ticks.addLine(to: CGPoint(x: i % 10 == 0 ? 6 : 3.5, y: y))
                        }
                        ctx.stroke(ticks, with: .color(ink), lineWidth: 0.55)
                    }
                }
            }
            .clipShape(well)
            .overlay(well.strokeBorder(.white.opacity(lit ? 0.19 : 0.10), lineWidth: 0.75))
            .padding(bezel)
            .overlay(alignment: .bottomTrailing) {
                ColorFilmBrandBadge(size: 11, lightOnDark: true)
                .padding(.trailing, bezel + 8)
                .padding(.bottom, max(2, (bezel - 13) * 0.5))
            }
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

/// Minimal circular anodized power button for the light box.
struct LightTableSwitch: View {
    @Binding var lit: Bool
    var body: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.22)) { lit.toggle() }
            HapticsEngine.shared.modeClick()
        } label: {
            ZStack {
                Circle()
                    .fill(lit ? Color(hex: 0x2A2D32) : Color(hex: 0x1A1B1E))
                    .overlay(Circle().strokeBorder(lit ? BrandColor.coral.opacity(0.75) : .white.opacity(0.14), lineWidth: 1))
                Image(systemName: "power")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(lit ? BrandColor.coral : Color(white: 0.55))
            }
            .frame(width: 32, height: 32)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("观片台灯箱开关")
        .accessibilityValue(lit ? "已开启" : "已关闭")
    }
}

/// Compact modern lamp strip (power + 5-step tactile dimmer + color temperature pill).
enum TableHighlights: String, CaseIterable, Hashable, Sendable {
    case standard, natural, vivid
    var title: String {
        switch self {
        case .standard: "标准 SDR"
        case .natural: "自然 HDR"
        case .vivid: "明亮 HDR"
        }
    }
    var badge: String {
        switch self {
        case .standard: "SDR"
        case .natural: "HDR"
        case .vivid: "HDR ↑"
        }
    }
}

struct SlimLampControls: View {
    @Binding var highlights: TableHighlights
    var positive: Bool
    @Binding var lit: Bool
    @Binding var brightness: Int
    @Binding var temperature: Int

    private var lamp: TableLamp { TableLamp(lit: lit, level: brightness, temperature: temperature) }

    var body: some View {
        HStack(spacing: 10) {
            LightTableSwitch(lit: $lit)

            // 5-segment sleek tactile brightness bar + readout
            VStack(spacing: 1) {
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { step in
                        let active = lit && step <= brightness
                        Capsule()
                            .fill(active ? BrandColor.amber : Color.white.opacity(0.14))
                            .frame(maxWidth: .infinity)
                            .frame(height: 5)
                            .scaleEffect(y: active ? 1.18 : 0.90)
                            .animation(.interpolatingSpring(stiffness: 420, damping: 22), value: active)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                withAnimation(.easeInOut(duration: 0.20)) {
                                    brightness = step
                                    lit = true
                                }
                                HapticsEngine.shared.dialTick()
                            }
                    }
                }
                Text("\(lamp.kelvinLabel) · \(lamp.percentLabel)")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(lit ? .white.opacity(0.62) : .white.opacity(0.38))
            }
            .frame(maxWidth: .infinity)

            if positive {
                Menu {
                    Picker("照片高光", selection: $highlights) {
                        ForEach(TableHighlights.allCases, id: \.self) { option in
                            Text(option.title).tag(option)
                        }
                    }
                } label: {
                    Text(highlights.badge)
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(highlights == .standard ? Color.white : BrandColor.amber)
                        .frame(minWidth: 51, minHeight: 30)
                        .overlay(Capsule().strokeBorder(.white.opacity(0.25)))
                        .opacity(lit ? 1 : 0.45)
                        .frame(minHeight: 42).contentShape(Rectangle())
                }
                .accessibilityLabel("照片高光")
                .accessibilityValue(highlights.title)
                .onChange(of: highlights) { _, _ in lit = true; HapticsEngine.shared.dialTick() }
            }
            // Minimal color temperature pill
            Button {
                withAnimation(.easeInOut(duration: 0.28)) {
                    temperature = (temperature + 1) % 3
                    lit = true
                }
                HapticsEngine.shared.modeClick()
            } label: {
                HStack(spacing: 5) {
                    Circle()
                        .fill(lamp.tube)
                        .frame(width: 9, height: 9)
                        .overlay(Circle().stroke(.black.opacity(0.25), lineWidth: 0.6))
                    Text(lamp.name)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.white.opacity(lit ? 0.92 : 0.60))
                }
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(Color.white.opacity(0.08), in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("灯光色温，" + lamp.name)
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
        .background(Color(hex: 0x16171A))
        .overlay(alignment: .top) { Rectangle().fill(Color.white.opacity(0.08)).frame(height: 0.5) }
    }
}

struct TableSurface: ViewModifier {
    let lit: Bool
    var luma: Double = 1.0
    let lifted: Bool
    var paper = false
    /// When true, `BenchRenderer` already baked lamp luminance, temperature & EDR highlight gain
    /// in 16-bit half-float `extendedLinearDisplayP3`. Skip `.brightness/.contrast/.saturation/.compositingGroup()`
    /// so SwiftUI never clamps XDR HDR values back down to 8-bit SDR!
    var hdrBacked = false

    private var effectiveLuma: Double { lit ? max(0.0, min(1.0, luma)) : 0.0 }

    @ViewBuilder
    func body(content: Content) -> some View {
        let shadowStyled = content
            .shadow(color: lit && effectiveLuma >= 0.72 ? Color.white.opacity(0.16 * effectiveLuma) : .clear,
                    radius: lifted ? 7 : 4, x: 0, y: 0)
            .shadow(color: .black.opacity(lifted ? 0.24 : (lit ? 0.34 + 0.18 * (1 - effectiveLuma) : 0.56)),
                    radius: lifted ? 2.5 : (lit ? 0.9 : 0.6),
                    x: lifted ? 1.4 : 0.4, y: lifted ? 3.2 : 1.1)
            .shadow(color: Color(hex: 0x1C1610).opacity(lifted ? 0.38 : (lit ? 0.24 : 0.36)),
                    radius: lifted ? 9.5 : 3.6, x: lifted ? 3.0 : 1.2, y: lifted ? 9 : 3.2)
            .overlay(alignment: .top) {
                LinearGradient(
                    colors: [.white.opacity(lit ? 0.24 : 0.34), .white.opacity(0.08), .clear],
                    startPoint: .leading, endPoint: .trailing
                )
                .frame(height: 0.65).allowsHitTesting(false)
            }

        if hdrBacked && lit {
            shadowStyled
        } else if !lit {
            shadowStyled
                .brightness(-0.24)
                .contrast(0.82)
                .saturation(0.70)
                .blendMode(.multiply)
        } else {
            shadowStyled
                .brightness(paper ? (effectiveLuma - 0.85) * 0.10 : (effectiveLuma - 0.82) * 0.16)
                .contrast(paper ? 1.0 : (0.86 + 0.18 * effectiveLuma))
                .saturation(paper ? 1.0 : (0.90 + 0.12 * effectiveLuma))
                .compositingGroup()
                .blendMode(paper ? .normal : .multiply)
        }
    }
}

/// Photorealistic darkroom optical loupe inspired by Peak / Schneider 8× inspection magnifiers:
/// translucent frosted acrylic skirt, machined knurled anodized barrel with parallax lighting,
/// multi-coated glass reflections, etched crosshair reticle, and 4× / 8× / 12× optical stops.
struct OpticalLoupeView: View {
    let image: UIImage?
    let imageFrame: CGRect
    let bounds: CGSize
    var surround: Color
    var lit = true
    var luma: Double = 1.0
    var paper = false
    var tubeColor: Color = Color(hex: 0xFAF8F3)
    @Binding var anchor: CGPoint
    @State private var magIndex: Int = 1
    @GestureState private var translation: CGSize = .zero
    @Environment(\.displayScale) private var displayScale

    private static let magStops: [(label: String, factor: CGFloat)] = [
        ("4×", 1.0),
        ("8×", 1.75),
        ("12×", 2.75)
    ]

    private var activeMag: (label: String, factor: CGFloat) {
        Self.magStops[min(Self.magStops.count - 1, max(0, magIndex))]
    }

    private func cycleMagnification() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
            magIndex = (magIndex + 1) % Self.magStops.count
        }
        HapticsEngine.shared.dialTick()
    }

    private func constrained(_ translation: CGSize) -> CGPoint {
        let x = bounds.width * anchor.x + translation.width
        let y = bounds.height * anchor.y + translation.height
        return CGPoint(x: min(max(x, imageFrame.minX), imageFrame.maxX),
                       y: min(max(y, imageFrame.minY), imageFrame.maxY))
    }

    var body: some View {
        let point = constrained(translation)
        let isDragging = translation != .zero
        let glassDia = min(174, max(112, min(bounds.width, bounds.height) * 0.48))
        let skirtDia = glassDia + 22
        let lensDia = glassDia - 24
        let pixelWidth = (image?.size.width ?? 1) * (image?.scale ?? 1)
        let baseScale = max(1, pixelWidth / max(1, imageFrame.width * displayScale))
        let zoom = baseScale * activeMag.factor
        let dx = lensDia / 2 - (point.x - imageFrame.minX) * zoom
        let dy = lensDia / 2 - (point.y - imageFrame.minY) * zoom
        let half = skirtDia / 2 + 6
        let cx = min(max(point.x, half), max(half, bounds.width - half))
        let cy = min(max(point.y, half), max(half, bounds.height - half))
        let normX = (cx / max(bounds.width, 1)) - 0.5
        let effectiveLuma = lit ? max(0.0, min(1.0, luma)) : 0.0

        ZStack {
            // 1) Translucent frosted acrylic skirt base (catches lightbox glow)
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            tubeColor.opacity(lit ? 0.30 * effectiveLuma : 0.05),
                            tubeColor.opacity(lit ? 0.16 * effectiveLuma : 0.04),
                            Color.white.opacity(lit ? 0.24 * effectiveLuma : 0.08)
                        ],
                        center: .center,
                        startRadius: glassDia * 0.38,
                        endRadius: skirtDia * 0.52
                    )
                )
                .frame(width: skirtDia, height: skirtDia)
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(lit ? 0.55 : 0.22), .black.opacity(0.28), .white.opacity(lit ? 0.36 : 0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.15
                    )
                )
                .overlay(
                    // Soft caustic halo where glass meets acrylic collar
                    Circle()
                        .strokeBorder(tubeColor.opacity(lit ? 0.32 * effectiveLuma : 0.0), lineWidth: 2.5)
                        .blur(radius: 2.2)
                        .padding(6)
                )

            // 2) Optical lens aperture with magnified film image
            surround.overlay(alignment: .topLeading) {
                if let image {
                    let magnified = Image(uiImage: image).resizable()
                        .interpolation(magIndex >= 2 ? .none : .high)
                        .frame(width: imageFrame.width * zoom, height: imageFrame.height * zoom)
                        .offset(x: dx, y: dy)
                    if lit {
                        magnified.allowedDynamicRange(.high)
                    } else {
                        magnified.brightness(-0.22).contrast(0.82).blendMode(.multiply)
                    }
                }
            }
            .frame(width: lensDia, height: lensDia)
            .clipShape(Circle())

            // 3) Etched darkroom focus reticle
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let ink = Color.white.opacity(lit ? 0.22 : 0.16)
                let dark = Color.black.opacity(lit ? 0.22 : 0.14)
                var ticks = Path()
                let arm = lensDia * 0.18
                ticks.move(to: CGPoint(x: c.x - arm, y: c.y))
                ticks.addLine(to: CGPoint(x: c.x - 4, y: c.y))
                ticks.move(to: CGPoint(x: c.x + 4, y: c.y))
                ticks.addLine(to: CGPoint(x: c.x + arm, y: c.y))
                ticks.move(to: CGPoint(x: c.x, y: c.y - arm))
                ticks.addLine(to: CGPoint(x: c.x, y: c.y - 4))
                ticks.move(to: CGPoint(x: c.x, y: c.y + 4))
                ticks.addLine(to: CGPoint(x: c.x, y: c.y + arm))
                for step in [-2, -1, 1, 2] {
                    let off = CGFloat(step) * (lensDia * 0.065)
                    ticks.move(to: CGPoint(x: c.x + off, y: c.y - 2.2))
                    ticks.addLine(to: CGPoint(x: c.x + off, y: c.y + 2.2))
                    ticks.move(to: CGPoint(x: c.x - 2.2, y: c.y + off))
                    ticks.addLine(to: CGPoint(x: c.x + 2.2, y: c.y + off))
                }
                ctx.stroke(ticks, with: .color(dark), lineWidth: 1.0)
                ctx.stroke(ticks, with: .color(ink), lineWidth: 0.45)
            }
            .frame(width: lensDia, height: lensDia)
            .allowsHitTesting(false)

            // 4) Multi-coated anti-reflective glass optics + barrel vignette
            Circle()
                .fill(
                    RadialGradient(
                        colors: [.clear, .black.opacity(0.05), .black.opacity(0.56)],
                        center: .center,
                        startRadius: lensDia * 0.30,
                        endRadius: lensDia * 0.52
                    )
                )
                .frame(width: lensDia, height: lensDia)
                .allowsHitTesting(false)

            Circle()
                .trim(from: 0.54, to: 0.72)
                .stroke(
                    LinearGradient(
                        colors: [.clear, Color(hex: 0x62E2B8).opacity(0.22), Color(hex: 0xB388FF).opacity(0.16), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                )
                .frame(width: lensDia - 14, height: lensDia - 14)
                .blur(radius: 1.8)
                .allowsHitTesting(false)

            Circle()
                .trim(from: 0.08, to: 0.20)
                .stroke(Color.white.opacity(0.24), style: StrokeStyle(lineWidth: 2.0, lineCap: .round))
                .frame(width: lensDia - 12, height: lensDia - 12)
                .blur(radius: 0.8)
                .allowsHitTesting(false)

            // 5) Machined anodized aluminum barrel with parallax specular sheen
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            Color(white: 0.36), Color(white: 0.11), Color(white: 0.25),
                            Color(white: 0.07), Color(white: 0.40), Color(white: 0.10),
                            Color(white: 0.29), Color(white: 0.08), Color(white: 0.36)
                        ],
                        center: .center,
                        angle: .degrees(Double(normX) * 42.0)
                    ),
                    lineWidth: 13
                )
                .frame(width: glassDia, height: glassDia)

            // Precision 72-tooth radial knurling ring on outer collar
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = glassDia / 2 - 0.8
                let innerR = glassDia / 2 - 5.2
                var ridges = Path()
                var highlights = Path()
                let teeth = 72
                for i in 0..<teeth {
                    let a = (Double(i) / Double(teeth)) * 2.0 * .pi
                    let p0 = CGPoint(x: center.x + CGFloat(cos(a)) * innerR, y: center.y + CGFloat(sin(a)) * innerR)
                    let p1 = CGPoint(x: center.x + CGFloat(cos(a)) * outerR, y: center.y + CGFloat(sin(a)) * outerR)
                    if i % 2 == 0 {
                        ridges.move(to: p0)
                        ridges.addLine(to: p1)
                    } else {
                        highlights.move(to: p0)
                        highlights.addLine(to: p1)
                    }
                }
                ctx.stroke(ridges, with: .color(.black.opacity(0.62)), lineWidth: 1.0)
                ctx.stroke(highlights, with: .color(.white.opacity(0.14)), lineWidth: 0.6)
            }
            .frame(width: glassDia, height: glassDia)
            .allowsHitTesting(false)

            // Inner chamfer & brass retention rim
            Circle()
                .inset(by: 11.5)
                .strokeBorder(.black.opacity(0.82), lineWidth: 2.0)
                .frame(width: glassDia, height: glassDia)
                .allowsHitTesting(false)
            Circle()
                .inset(by: 13.0)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.6)
                .frame(width: glassDia, height: glassDia)
                .allowsHitTesting(false)

            // Warm amber brass index dot at 12 o'clock
            Circle()
                .fill(BrandColor.amber)
                .frame(width: 4.5, height: 4.5)
                .shadow(color: .black.opacity(0.55), radius: 1, y: 0.5)
                .offset(y: -(glassDia / 2 - 8.5))
                .allowsHitTesting(false)

            // Tappable magnification pill at 6 o'clock (cycles 4× → 8× → 12×)
            Button(action: cycleMagnification) {
                Text(activeMag.label)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(BrandColor.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.76), in: Capsule())
                    .overlay(Capsule().stroke(BrandColor.amber.opacity(0.48), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .offset(y: glassDia / 2 - 20)
            .accessibilityLabel("放大倍率 " + activeMag.label)
        }
        .frame(width: skirtDia, height: skirtDia)
        .compositingGroup()
        .scaleEffect(isDragging ? 1.035 : 1.0)
        .shadow(color: .black.opacity(isDragging ? 0.42 : 0.52), radius: isDragging ? 7 : 3, x: isDragging ? 3 : 1, y: isDragging ? 9 : 3)
        .shadow(color: .black.opacity(isDragging ? 0.30 : 0.34), radius: isDragging ? 18 : 10, x: isDragging ? 6 : 4, y: isDragging ? 16 : 8)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isDragging)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($translation) { value, state, _ in state = value.translation }
            .onEnded { value in
                let pos = constrained(value.translation)
                anchor = CGPoint(x: pos.x / max(bounds.width, 1), y: pos.y / max(bounds.height, 1))
            })
        .onTapGesture(count: 2) {
            cycleMagnification()
        }
        .accessibilityHint("拖动检查细节，双击切换倍率")
        .accessibilityLabel("拟真放大镜").accessibilityValue(activeMag.label)
        .position(x: cx, y: cy)
    }

    static func fittedImageRect(imageSize: CGSize, in container: CGSize, padding: CGFloat = 14) -> CGRect {
        let factor = min(max(1, container.width - 2 * padding) / max(1, imageSize.width),
                         max(1, container.height - 2 * padding) / max(1, imageSize.height))
        let w = imageSize.width * factor, h = imageSize.height * factor
        return CGRect(x: (container.width - w) / 2, y: (container.height - h) / 2, width: w, height: h)
    }
}

enum TableMode: String, CaseIterable {
    case film = "底片"
    case developed = "去色罩"
    case neutral = "中性去罩"
    case inverted = "反相"
    case print = "成片"

    /// Only 2 modes shown on the Light Table: negative strip (底片) & positive de-masked strip (去色罩).
    static let visibleCases: [TableMode] = [.film, .developed]
}

/// Authentic contact-strip preview adapter (film negative, mask-neutralized negative,
/// clean optically inverted positive, and final print) with tactile triacetate texture &
/// punched sprocket rims. Never mutates saved originals or exports.
nonisolated struct TableFilm {
    let item: DarkroomPhotoItem
    let mode: TableMode
    let number: Int
    let layout: FilmEdgeLayout
    let slide: Bool
    let native: Bool
    let printed: Bool

    init(_ item: DarkroomPhotoItem, mode: TableMode) {
        self.item = item
        self.mode = mode
        self.number = max(1, item.edgeFrame ?? 1)
        var recipe = item.recipe
        if !recipe.filmEdgeEnabled { recipe.syncFilmEdgeToFormat() }
        self.layout = recipe.filmEdgeLayout
        let positive = SpektraFilmOption.find(recipe.filmStockID).isPositive
        let manual = recipe.filmEdgeEnabled && recipe.filmEdgeSelection.mode == .manual
        slide = manual ? recipe.filmEdgeSelection.manualType == .reversalScan : positive
        native = manual ? recipe.filmEdgeSelection.manualType == .negativeScan : !positive && recipe.scanFilm
        printed = manual ? recipe.filmEdgeSelection.manualType == .negativePrint :
            !recipe.scanFilm && !FilmStock.prints.contains { $0.id == recipe.printPaperID && $0.support == "film" }
    }

    var sheet: Bool { item.recipe.filmFormat == .f4x5 || (!item.recipe.filmEdgeEnabled && item.recipe.filmFormat == nil) }
    var roll: Bool { layout.format == .roll120 }
    var vertical: Bool { layout.gateAlong != layout.gateAcross && item.recipe.isFormatPortrait == (layout.gateAlong > layout.gateAcross) }
    var pitch: Double { FactoryTape.transport(layout.frameChoice).pitch }
    var across: Double { roll ? 61 : 35 }
    var dimensions: CGSize {
        if sheet { return CGSize(width: 60, height: 52) }
        return vertical ? CGSize(width: across, height: pitch) : CGSize(width: pitch, height: across)
    }

    var base: UInt32 {
        if mode == .developed { return 0x18181B }
        if mode == .inverted { return 0x191718 }
        if mode == .neutral || item.recipe.monochrome { return 0xECEBE7 }
        switch item.recipe.filmStockID {
        case "kodak_portra_160": return 0xE8A674
        case "kodak_portra_800", "kodak_portra_800_push1": return 0xDC8F54
        case "kodak_gold_200": return 0xDC8E46
        case "kodak_ektar_100": return 0xD9864C
        case "fujifilm_c200": return 0xDF9E68
        case "fujifilm_pro_400h": return 0xE6A778
        case "fujifilm_xtra_400": return 0xE29B65
        case "kodak_vision3_250d", "kodak_vision3_50d": return 0xDD9156
        case "kodak_vision3_500t", "kodak_vision3_200t": return 0xD6894F
        default: return 0xE4A06B
        }
    }

    static func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(red: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }

    private func geometry(_ imprint: FilmEdgePrint?) -> FilmEdgeGeometry? {
        var preset = layout
        preset.distress.enlargerPrint = printed
        let size = item.recipe.isFormatPortrait
            ? CGSize(width: layout.gateSize.height, height: layout.gateSize.width) : layout.gateSize
        return FilmEdgeGeometry(imageSize: size, layout: preset, longEdge: 2400, imprint: imprint)
    }

    private func printView(_ image: CGImage) -> CGImage {
        guard printed, item.trimmedPrint != true, item.recipe.galleryBorder == .none,
              item.recipe.filmEdgeEnabled, !sheet else { return image }
        let mark = item.recipe.edgePrintEnabled ? FilmEdgePrint(stock: item.recipe.filmStockID,
            frame: number, layout: layout, positive: slide) : nil
        guard let g = geometry(mark) else { return image }
        let sx = CGFloat(image.width) / CGFloat(g.width), sy = CGFloat(image.height) / CGFloat(g.height)
        guard abs(sx / sy - 1) < 0.025 else { return image }
        let box = g.trimmedCanvas.applying(CGAffineTransform(scaleX: sx, y: sy))
        return image.cropping(to: box.insetBy(dx: 0.7, dy: 0.7).integral) ?? image
    }

    private func picture(_ image: CGImage, imprint: FilmEdgePrint?) -> CGImage {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        var frame = CGRect(x: 0, y: 0, width: w, height: h)
        if item.recipe.galleryBorder != .none {
            let wf = CGFloat(max(0.02, min(0.14, item.recipe.galleryBorderWidth)))
            let extra: CGFloat = item.recipe.galleryBorder == .whiteEXIF ? 0.072 : 0
            let side = min(w / (1 + 2 * wf), h / (1 + 2 * wf + extra))
            frame = CGRect(x: side * wf, y: side * wf, width: w - side * 2 * wf, height: h - side * (2 * wf + extra))
        }
        guard item.recipe.filmEdgeEnabled, !sheet, let g = geometry(imprint) else {
            return item.recipe.galleryBorder == .none ? image : (image.cropping(to: frame.integral) ?? image)
        }
        let canvas = item.trimmedPrint == true ? g.trimmedCanvas : CGRect(x: 0, y: 0, width: g.width, height: g.height)
        let sx = frame.width / canvas.width, sy = frame.height / canvas.height
        guard abs(sx / sy - 1) < 0.07 else { return image.cropping(to: frame.integral) ?? image }
        let gate = CGRect(x: frame.minX + (g.gate.minX - canvas.minX) * sx, y: frame.minY + (g.gate.minY - canvas.minY) * sy,
                          width: g.gate.width * sx, height: g.gate.height * sy)
        return image.cropping(to: frame.intersection(gate).insetBy(dx: 1, dy: 1).integral) ?? image
    }

    private func transmitted(_ image: CGImage) -> CGImage {
        if mode == .developed || slide || (native && mode == .film) { return image }
        let w = image.width, h = image.height
        guard let ctx = Self.context(w, h), let raw = ctx.data else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var src = vImage_Buffer(data: raw, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 4)
        var dst = src
        let pigment = TableFilm(item, mode: .film).base
        func channel(_ c: Int) -> [UInt8] {
            let level = mode == .neutral ? 255.0 : Double((base >> ((2 - c) * 8)) & 255)
            let clear = Double((pigment >> ((2 - c) * 8)) & 255)
            return (0...255).map { value in
                let t = native ? min(1, Double(value) / max(1, clear)) : 0.03 + 0.97 * pow(1 - Double(value) / 255.0, 1.15)
                if mode == .inverted {
                    // Clean, full-range optical inversion back to positive (crisp shadows & highlights)
                    let pos = pow(max(0, min(1, 1.0 - t)), 0.94)
                    return UInt8(clamping: Int((pos * 255.0).rounded()))
                }
                return UInt8(clamping: Int((level * t).rounded()))
            }
        }
        let identity = (0...255).map { UInt8($0) }
        let status = vImageTableLookUp_ARGB8888(&src, &dst, channel(0), channel(1), channel(2), identity,
                                                vImage_Flags(kvImageNoFlags))
        guard status == kvImageNoError else { return image }
        return ctx.makeImage() ?? image
    }

    static func context(_ width: Int, _ height: Int) -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 4 * width,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }

    /// Image-space aperture in Core Image coordinates. Keep the bearer, type
    /// and perforations out of the highlight pass, including portrait strips.
    func imageArea(in size: CGSize) -> CGRect {
        let canvas = CGRect(origin: .zero, size: size)
        if sheet || mode == .print { return canvas }
        let fw = min(1, layout.nominalGateAlong / pitch)
        let fh = min(1, layout.nominalGateAcross / across)
        return canvas.insetBy(dx: size.width * (1 - (vertical ? fh : fw)) / 2,
                              dy: size.height * (1 - (vertical ? fw : fh)) / 2)
    }

    func render(_ image: CGImage) -> CGImage {
        if mode == .print { return printView(image) }
        if sheet { return transmitted(picture(image, imprint: nil)) }
        let imprint = item.recipe.edgePrintEnabled ? FilmEdgePrint(stock: item.recipe.filmStockID, frame: number,
                                                                  layout: layout, positive: slide) : nil
        let source = transmitted(picture(image, imprint: imprint))
        let factor = min(96, max(8, Double(max(source.width, source.height)) / max(layout.gateAlong, layout.gateAcross)))
        let w = Int((dimensions.width * factor).rounded()), h = Int((dimensions.height * factor).rounded())
        guard let ctx = Self.context(w, h) else { return image }
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: CGFloat(w) / dimensions.width, y: -CGFloat(h) / dimensions.height)
        if vertical {
            ctx.translateBy(x: across, y: 0)
            ctx.rotate(by: .pi / 2)
        }
        let stockRect = CGRect(x: 0, y: 0, width: pitch, height: across)
        ctx.setFillColor(Self.color(slide ? 0x1E1A1F : base))
        ctx.fill(stockRect)

        // Organic silver-halide emulsion micro-texture under the frame & edge print
        if let grain = Self.coating {
            ctx.saveGState()
            ctx.setBlendMode(.softLight)
            ctx.setAlpha(slide || mode == .inverted || mode == .developed ? 0.105 : 0.085)
            let phase = CGFloat(number % 17) * 0.59
            ctx.draw(grain, in: CGRect(x: -phase, y: 0, width: 9, height: 9), byTiling: true)
            ctx.restoreGState()
        }

        // Slit-edge dark thickness bevel along top & bottom edges of film strip
        ctx.saveGState()
        ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: mode == .inverted || mode == .developed || slide ? 0.40 : 0.18))
        ctx.fill(CGRect(x: 0, y: 0, width: pitch, height: 0.28))
        ctx.fill(CGRect(x: 0, y: across - 0.28, width: pitch, height: 0.28))
        ctx.restoreGState()

        if let imprint { drawRails(ctx, imprint.bytes) }

        // Physically punched 135 sprocket holes: 100% transparent cutout letting white LED lightbox shine through
        if !roll {
            let perf = layout.resolvedPerforation(filmID: item.recipe.filmStockID)
            let count = layout.frame35 == .half ? 4 : (layout.frame35 == .panorama ? 14 : 8)
            for n in 0..<count {
                let center = pitch / 2 + (Double(n) - (Double(count) - 1) / 2) * perf.pitch
                for y in [3.407, across - 3.407] {
                    let hole = CGRect(x: center - perf.halfAlong, y: y - perf.halfAcross,
                                      width: 2 * perf.halfAlong, height: 2 * perf.halfAcross)
                    let holePath: CGPath
                    if perf == .bh1866 {
                        let m = CGMutablePath()
                        m.addRoundedRect(in: hole, cornerWidth: 0.42, cornerHeight: 0.42)
                        holePath = m
                    } else {
                        holePath = CGPath(roundedRect: hole, cornerWidth: 0.51, cornerHeight: 0.51, transform: nil)
                    }

                    // Clear transparent hole opening (shows pure glowing lightbox underneath)
                    ctx.saveGState()
                    ctx.setBlendMode(.clear)
                    ctx.addPath(holePath)
                    ctx.fillPath()
                    ctx.restoreGState()

                    // Delicate frosted-white translucent edge (never heavy black)
                    ctx.saveGState()
                    ctx.addPath(holePath)
                    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.22))
                    ctx.setLineWidth(0.12)
                    ctx.strokePath()
                    ctx.restoreGState()
                }
            }
        }

        let gate = CGRect(x: (pitch - layout.nominalGateAlong) / 2, y: (across - layout.nominalGateAcross) / 2,
                          width: layout.nominalGateAlong, height: layout.nominalGateAcross)
        let radius: CGFloat = layout.frameChoice == .roll645 ? 0.8 : 0.15
        let gatePath = CGMutablePath()
        gatePath.addRoundedRect(in: gate, cornerWidth: radius, cornerHeight: radius)
        let notched = roll && layout.rollFrame == .six6 && layout.rollGate == .hasselblad
        if notched {
            for dy in [FilmEdgeGeometry.notchCentres.0, FilmEdgeGeometry.notchCentres.1] {
                gatePath.move(to: CGPoint(x: gate.minX, y: gate.midY + dy - FilmEdgeGeometry.notchHalfWidth))
                gatePath.addLine(to: CGPoint(x: gate.minX - FilmEdgeGeometry.notchDepth, y: gate.midY + dy))
                gatePath.addLine(to: CGPoint(x: gate.minX, y: gate.midY + dy + FilmEdgeGeometry.notchHalfWidth))
                gatePath.closeSubpath()
            }
        }
        ctx.saveGState()
        ctx.addPath(gatePath)
        ctx.clip()
        ctx.translateBy(x: gate.midX, y: gate.midY)
        if vertical { ctx.rotate(by: -.pi / 2) }
        let target = vertical ? CGSize(width: gate.height, height: gate.width) : gate.size
        ctx.scaleBy(x: 1, y: -1)
        ctx.interpolationQuality = .high
        let bleed: CGFloat = notched ? 0.5 : 0
        ctx.draw(source, in: CGRect(x: -target.width / 2 - bleed, y: -target.height / 2,
                                    width: target.width + bleed * 2, height: target.height))
        ctx.restoreGState()

        // Delicate soft gate shadow hairline for physical depth
        ctx.saveGState()
        ctx.addPath(gatePath)
        ctx.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: mode == .inverted || slide ? 0.35 : 0.16))
        ctx.setLineWidth(0.14)
        ctx.strokePath()
        ctx.restoreGState()

        // Faint triacetate base satin sheen across the strip
        ctx.saveGState()
        if let sheen = CGGradient(
            colorsSpace: CGColorSpaceCreateDeviceRGB(),
            colors: [
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.0),
                CGColor(red: 1, green: 1, blue: 1, alpha: mode == .inverted || slide ? 0.045 : 0.065),
                CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
            ] as CFArray,
            locations: [0.15, 0.45, 0.80]
        ) {
            ctx.drawLinearGradient(sheen, start: CGPoint(x: 0, y: 0), end: CGPoint(x: pitch, y: across), options: [])
        }
        ctx.restoreGState()

        return ctx.makeImage() ?? image
    }

    private static let coating: CGImage? = {
        var seed: UInt32 = 71
        let values = (0..<(256 * 256)).map { _ -> UInt8 in
            seed = seed &* 1664525 &+ 1013904223
            return UInt8(seed >> 24)
        }
        guard let data = CGDataProvider(data: Data(values) as CFData) else { return nil }
        return CGImage(width: 256, height: 256, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 256,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: data, decode: nil,
                       shouldInterpolate: true, intent: .defaultIntent)
    }()

    private func drawRails(_ ctx: CGContext, _ bytes: [UInt8]) {
        let positive = slide || mode == .inverted || mode == .developed
        let fuji = item.recipe.filmStockID.hasPrefix("fujifilm")
        let ink: UInt32 = item.recipe.monochrome ? (positive ? 0xEBE6DB : 0x121211)
            : (positive ? (slide ? 0xF4E6C4 : (fuji ? 0xE2D078 : 0xF09B42)) : (fuji ? 0x282112 : 0x26110A))
        let strength = (positive ? 0.92 : 0.94) + 0.03 * sin(Double(number) * 1.74)
        ctx.setFillColor(Self.color(ink, strength))
        let w = FactoryTape.width, h = FactoryTape.band
        guard let provider = CGDataProvider(data: Data(bytes.dropFirst(2)) as CFData),
              let mask = CGImage(maskWidth: w, height: h * 2, bitsPerComponent: 8, bitsPerPixel: 8,
                                 bytesPerRow: w, provider: provider, decode: [1, 0], shouldInterpolate: true) else { return }
        for lower in 0...1 {
            guard let band = mask.cropping(to: CGRect(x: 0, y: lower * h, width: w, height: h)) else { continue }
            ctx.saveGState()
            ctx.translateBy(x: (pitch - 96) / 2, y: lower == 0 ? 2.5 : across)
            ctx.scaleBy(x: 1, y: -1)
            let box = CGRect(x: 0, y: 0, width: 96, height: 2.5)
            ctx.clip(to: box, mask: band)
            ctx.fill(box)
            ctx.restoreGState()
        }
    }
}

/// Thread-safe synchronous image cache so BenchImage & multi-board loupe mirror strips with zero flicker.
final class SyncBenchImageCache: @unchecked Sendable {
    static let shared = SyncBenchImageCache()
    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.totalCostLimit = 64 * 1024 * 1024
        c.countLimit = 48
        return c
    }()

    func image(for key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func set(_ image: UIImage, for key: String, cost: Int) {
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

/// Limit concurrent decodes and release decompressed thumbnails under memory pressure.
actor BenchRenderer {
    static let shared = BenchRenderer()
    private let hdrColorSpace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
    private lazy var hdrContext: CIContext = {
        if let cs = hdrColorSpace {
            return CIContext(options: [.workingColorSpace: cs, .useSoftwareRenderer: false])
        }
        return CIContext()
    }()
    private let cache: NSCache<NSString, CGImage> = {
        let cache = NSCache<NSString, CGImage>()
        cache.totalCostLimit = 56 * 1024 * 1024
        cache.countLimit = 28
        return cache
    }()

    func clearCache() {
        cache.removeAllObjects()
    }

    static func cacheKey(itemID: UUID, mode: TableMode, revision: Int, large: Bool, hdrLevel: Int = 0, lampTemperature: Int = 1, highlights: TableHighlights = .vivid) -> String {
        "\(itemID)-\(revision)-\(mode.rawValue)-\(large)-h\(hdrLevel)-t\(lampTemperature)-\(highlights.rawValue)"
    }

    func render(_ frame: TableFilm, file: URL, revision: Int, large: Bool, hdrLevel: Int = 0, lampTemperature: Int = 1, highlights: TableHighlights = .vivid) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        let rawKey = Self.cacheKey(itemID: frame.item.id, mode: frame.mode, revision: revision, large: large, hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights)
        let key = rawKey as NSString
        if let hit = cache.object(forKey: key) {
            if !large {
                SyncBenchImageCache.shared.set(UIImage(cgImage: hit), for: rawKey, cost: hit.bytesPerRow * hit.height)
            }
            return hit
        }
        return autoreleasepool {
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                          kCGImageSourceCreateThumbnailWithTransform: true,
                                          kCGImageSourceThumbnailMaxPixelSize: large ? 4096 : 900,
                                          kCGImageSourceShouldCacheImmediately: true]
            guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
                  let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  !Task.isCancelled else { return nil }
            let base = frame.render(image)
            guard !Task.isCancelled else { return nil }
            let result = hdrLevel > 0 ? applyHDRBacklight(base, frame: frame, file: file,
                level: hdrLevel, temperature: lampTemperature, highlights: highlights) : base
            if !large {
                let cost = result.bytesPerRow * result.height
                cache.setObject(result, forKey: key, cost: cost)
                SyncBenchImageCache.shared.set(UIImage(cgImage: result), for: rawKey, cost: cost)
            }
            return result
        }
    }

    /// Store only luminance above diffuse white from the oriented source.
    /// Keep the uncropped map so a later change of film gate or rotation aligns.
    func highlightMap(from encoded: Data?) -> Data? {
        guard let encoded, hdrColorSpace != nil,
              let source = CIImage(data: encoded, options: [.expandToHDR: true, .applyOrientationProperty: true]),
              source.extent.width > 1, source.extent.height > 1 else { return nil }
        let hasHDR: Bool
        if #available(iOS 18.0, *) {
            hasHDR = source.contentHeadroom > 1.01 || CIImage(data: encoded, options: [.auxiliaryHDRGainMap: true]) != nil
        } else {
            hasHDR = CIImage(data: encoded, options: [.auxiliaryHDRGainMap: true]) != nil
        }
        guard hasHDR else { return nil }
        let scale = min(1, 1280 / max(source.extent.width, source.extent.height))
        let small = source.applyingFilter("CILanczosScaleTransform", parameters: [kCIInputScaleKey: scale, kCIInputAspectRatioKey: 1])
        let map = luminanceMask(small, start: 1, range: 3)
        guard let srgb = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return hdrContext.pngRepresentation(of: map, format: .RGBA8, colorSpace: srgb)
    }

    private func luminanceMask(_ source: CIImage, start: CGFloat, range: CGFloat) -> CIImage {
        let y = CIVector(x: 0.229 / range, y: 0.692 / range, z: 0.079 / range, w: 0)
        let bias = -start / range
        return source.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": y, "inputGVector": y, "inputBVector": y,
            "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 0)
        ]).applyingFilter("CIColorClamp", parameters: [
            "inputMinComponents": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputMaxComponents": CIVector(x: 1, y: 1, z: 1, w: 1)
        ])
    }

    private func alignedMap(_ file: URL, turns: Int, gate: CGRect) -> CIImage? {
        let url = DarkroomLibraryStore.highlightURL(for: file)
        guard FileManager.default.fileExists(atPath: url.path), let map = CIImage(contentsOf: url) else { return nil }
        let orientations: [CGImagePropertyOrientation] = [.up, .right, .down, .left]
        let upright = map.oriented(orientations[((turns % 4) + 4) % 4])
        let s = max(gate.width / upright.extent.width, gate.height / upright.extent.height)
        let scaled = upright.transformed(by: .init(scaleX: s, y: s))
        return scaled.transformed(by: .init(translationX: gate.midX - scaled.extent.midX, y: gate.midY - scaled.extent.midY))
    }

    // Luminance controls a common linear RGB gain, avoiding hue shifts and
    // retaining premultiplied alpha. Only a lit, positive image receives EDR.
    private func applyHDRBacklight(_ sdr: CGImage, frame: TableFilm, file: URL, level: Int, temperature: Int, highlights: TableHighlights) -> CGImage {
        guard let cs = hdrColorSpace else { return sdr }
        let luma: CGFloat = [0.22, 0.38, 0.56, 0.78, 1][min(4, max(0, level - 1))]
        let tint: (CGFloat, CGFloat, CGFloat) = temperature == 0 ? (1.04, 0.99, 0.91)
            : (temperature == 2 ? (0.94, 0.99, 1.05) : (1, 1, 1))
        let src = CIImage(cgImage: sdr)
        let gate = frame.imageArea(in: src.extent.size)
        let strength = 0.70 + luma * 0.30
        func scaled(_ gain: CGFloat) -> CIImage {
            src.applyingFilter("CIColorMatrix", parameters: [
                "inputRVector": CIVector(x: gain * tint.0, y: 0, z: 0, w: 0),
                "inputGVector": CIVector(x: 0, y: gain * tint.1, z: 0, w: 0),
                "inputBVector": CIVector(x: 0, y: 0, z: gain * tint.2, w: 0)
            ])
        }
        let base = scaled(strength)
        var result = base
        var ceiling: CGFloat = 1
        let positive = frame.mode == .developed || frame.mode == .print || frame.mode == .inverted || frame.slide
        if positive && highlights != .standard && gate.width > 4 && gate.height > 4 {
            // Work in scene-linear P3. Open the shoulder earlier for film scans
            // whose whites have already been rolled off by the print curve.
            let vivid = highlights == .vivid
            let inset = gate.insetBy(dx: 1.25, dy: 1.25)
            let black = CIImage(color: .black).cropped(to: src.extent)
            let map = alignedMap(file, turns: frame.item.recipe.quarterTurns, gate: gate)
            let shoulder = luminanceMask(src, start: vivid ? 0.185 : 0.32, range: vivid ? 0.79 : 0.68)
                .applyingFilter("CIGammaAdjust", parameters: ["inputPower": vivid ? 1.12 : 1.65])
            var mask = shoulder
            if let map {
                // A source highlight augments the print shoulder. A zero in the
                // map must not suppress an otherwise bright region of the print.
                let bounds = luminanceMask(src, start: 0.14, range: 0.38)
                let detail = map.clampedToExtent().cropped(to: gate)
                    .applyingFilter("CIMultiplyBlendMode", parameters: [kCIInputBackgroundImageKey: bounds])
                mask = detail.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: shoulder])
            }
            let gateMask = mask.cropped(to: inset).composited(over: black)
            let boost: CGFloat = vivid ? (map == nil ? 2.55 : 3.05) : (map == nil ? 0.94 : 1.45)
            let peak = strength + luma * boost
            ceiling = max(1, peak * max(tint.0, tint.1, tint.2))
            result = scaled(peak).applyingFilter("CIBlendWithMask", parameters: [
                kCIInputBackgroundImageKey: base, kCIInputMaskImageKey: gateMask])
        }
        guard let pixels = hdrContext.createCGImage(result, from: src.extent, format: .RGBAh, colorSpace: cs,
                                                    deferred: false) else { return sdr }
        // Extended-linear pixels need a headroom tag for Core Animation's HDR tone mapper.
        if #available(iOS 18, *), ceiling > 1 {
            return CGImageCreateCopyWithContentHeadroom(Float(ceiling), pixels) ?? pixels
        }
        return pixels
    }
}

/// Multi-board photorealistic darkroom loupe that glides directly over ALL strips laid out on the light table.
struct BoardOpticalLoupeView<Content: View>: View {
    let bounds: CGSize
    let lit: Bool
    let luma: Double
    let tubeColor: Color
    let surround: Color
    @Binding var anchor: CGPoint
    @ViewBuilder let content: () -> Content

    @State private var magIndex: Int = 0
    @GestureState private var translation: CGSize = .zero

    private var magStops: [(label: String, zoom: CGFloat)] {
        [("4×", 2.2), ("8×", 3.6), ("12×", 5.4)]
    }

    private var activeMag: (label: String, zoom: CGFloat) {
        magStops[min(magStops.count - 1, max(0, magIndex))]
    }

    private func cycleMagnification() {
        withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
            magIndex = (magIndex + 1) % magStops.count
        }
        HapticsEngine.shared.dialTick()
    }

    private func constrained(_ translation: CGSize) -> CGPoint {
        let x = bounds.width * anchor.x + translation.width
        let y = bounds.height * anchor.y + translation.height
        return CGPoint(x: min(max(x, 24), max(24, bounds.width - 24)),
                       y: min(max(y, 24), max(24, bounds.height - 24)))
    }

    var body: some View {
        let point = constrained(translation)
        let isDragging = translation != .zero
        let glassDia = min(176, max(116, min(bounds.width, bounds.height) * 0.48))
        let skirtDia = glassDia + 22
        let lensDia = glassDia - 24
        let zoom = activeMag.zoom
        let half = skirtDia / 2 + 4
        let cx = min(max(point.x, half), max(half, bounds.width - half))
        let cy = min(max(point.y, half), max(half, bounds.height - half))
        let normX = (cx / max(bounds.width, 1)) - 0.5
        let effectiveLuma = lit ? max(0.0, min(1.0, luma)) : 0.0

        ZStack {
            // Translucent frosted acrylic skirt
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            tubeColor.opacity(lit ? 0.30 * effectiveLuma : 0.05),
                            tubeColor.opacity(lit ? 0.16 * effectiveLuma : 0.04),
                            Color.white.opacity(lit ? 0.24 * effectiveLuma : 0.08)
                        ],
                        center: .center,
                        startRadius: glassDia * 0.38,
                        endRadius: skirtDia * 0.52
                    )
                )
                .frame(width: skirtDia, height: skirtDia)
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(lit ? 0.55 : 0.22), .black.opacity(0.28), .white.opacity(lit ? 0.36 : 0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.15
                    )
                )
                .overlay(
                    Circle()
                        .strokeBorder(tubeColor.opacity(lit ? 0.32 * effectiveLuma : 0.0), lineWidth: 2.5)
                        .blur(radius: 2.2)
                        .padding(6)
                )

            // Magnified live board aperture
            ZStack(alignment: .topLeading) {
                surround
                content()
                    .frame(width: bounds.width, height: bounds.height)
                    .scaleEffect(zoom, anchor: .topLeading)
                    .offset(x: lensDia / 2 - point.x * zoom, y: lensDia / 2 - point.y * zoom)
                    .allowsHitTesting(false)
            }
            .frame(width: lensDia, height: lensDia, alignment: .topLeading)
            .clipped()
            .clipShape(Circle())

            // Etched darkroom focus reticle
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                var ticks = Path()
                let arm = lensDia * 0.18
                ticks.move(to: CGPoint(x: c.x - arm, y: c.y))
                ticks.addLine(to: CGPoint(x: c.x - 4, y: c.y))
                ticks.move(to: CGPoint(x: c.x + 4, y: c.y))
                ticks.addLine(to: CGPoint(x: c.x + arm, y: c.y))
                ticks.move(to: CGPoint(x: c.x, y: c.y - arm))
                ticks.addLine(to: CGPoint(x: c.x, y: c.y - 4))
                ticks.move(to: CGPoint(x: c.x, y: c.y + 4))
                ticks.addLine(to: CGPoint(x: c.x, y: c.y + arm))
                ctx.stroke(ticks, with: .color(.black.opacity(0.22)), lineWidth: 1.0)
                ctx.stroke(ticks, with: .color(.white.opacity(0.22)), lineWidth: 0.45)
            }
            .frame(width: lensDia, height: lensDia)
            .allowsHitTesting(false)

            // Multi-coated glass reflections & barrel vignette
            Circle()
                .fill(RadialGradient(colors: [.clear, .black.opacity(0.05), .black.opacity(0.55)],
                                     center: .center, startRadius: lensDia * 0.30, endRadius: lensDia * 0.52))
                .frame(width: lensDia, height: lensDia)
                .allowsHitTesting(false)

            Circle()
                .trim(from: 0.54, to: 0.72)
                .stroke(
                    LinearGradient(
                        colors: [.clear, Color(hex: 0x62E2B8).opacity(0.22), Color(hex: 0xB388FF).opacity(0.16), .clear],
                        startPoint: .leading, endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: 5.5, lineCap: .round)
                )
                .frame(width: lensDia - 14, height: lensDia - 14)
                .blur(radius: 1.8)
                .allowsHitTesting(false)

            // Machined anodized barrel with parallax sheen
            Circle()
                .strokeBorder(
                    AngularGradient(
                        colors: [
                            Color(white: 0.36), Color(white: 0.11), Color(white: 0.25),
                            Color(white: 0.07), Color(white: 0.40), Color(white: 0.10),
                            Color(white: 0.29), Color(white: 0.08), Color(white: 0.36)
                        ],
                        center: .center,
                        angle: .degrees(Double(normX) * 42.0)
                    ),
                    lineWidth: 13
                )
                .frame(width: glassDia, height: glassDia)

            // 72-tooth radial knurling
            Canvas { ctx, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let outerR = glassDia / 2 - 0.8
                let innerR = glassDia / 2 - 5.2
                var ridges = Path()
                var highlights = Path()
                for i in 0..<72 {
                    let a = (Double(i) / 72.0) * 2.0 * .pi
                    let p0 = CGPoint(x: center.x + CGFloat(cos(a)) * innerR, y: center.y + CGFloat(sin(a)) * innerR)
                    let p1 = CGPoint(x: center.x + CGFloat(cos(a)) * outerR, y: center.y + CGFloat(sin(a)) * outerR)
                    if i % 2 == 0 { ridges.move(to: p0); ridges.addLine(to: p1) }
                    else { highlights.move(to: p0); highlights.addLine(to: p1) }
                }
                ctx.stroke(ridges, with: .color(.black.opacity(0.62)), lineWidth: 1.0)
                ctx.stroke(highlights, with: .color(.white.opacity(0.14)), lineWidth: 0.6)
            }
            .frame(width: glassDia, height: glassDia)
            .allowsHitTesting(false)

            // Warm amber brass index dot at 12 o'clock
            Circle()
                .fill(BrandColor.amber)
                .frame(width: 4.5, height: 4.5)
                .shadow(color: .black.opacity(0.55), radius: 1, y: 0.5)
                .offset(y: -(glassDia / 2 - 8.5))
                .allowsHitTesting(false)

            // Tappable magnification pill
            Button(action: cycleMagnification) {
                Text(activeMag.label)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(BrandColor.amber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.76), in: Capsule())
                    .overlay(Capsule().stroke(BrandColor.amber.opacity(0.48), lineWidth: 0.7))
            }
            .buttonStyle(.plain)
            .offset(y: glassDia / 2 - 20)
        }
        .frame(width: skirtDia, height: skirtDia)
        .compositingGroup()
        .scaleEffect(isDragging ? 1.035 : 1.0)
        .shadow(color: .black.opacity(isDragging ? 0.42 : 0.52), radius: isDragging ? 7 : 3, x: isDragging ? 3 : 1, y: isDragging ? 9 : 3)
        .shadow(color: .black.opacity(isDragging ? 0.30 : 0.34), radius: isDragging ? 18 : 10, x: isDragging ? 6 : 4, y: isDragging ? 16 : 8)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isDragging)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .updating($translation) { value, state, _ in state = value.translation }
            .onEnded { value in
                let pos = constrained(value.translation)
                anchor = CGPoint(x: pos.x / max(bounds.width, 1), y: pos.y / max(bounds.height, 1))
            })
        .onTapGesture(count: 2) { cycleMagnification() }
        .position(x: cx, y: cy)
    }
}

/// Bespoke Colorfilm E grease-pencil / darkroom contact-sheet stamp badge.
struct FilmStampBadgeView: View {
    let stamp: FilmVisualStamp
    var compact: Bool = false

    var body: some View {
        let tint = Color(hex: stamp.hexColor)
        HStack(spacing: compact ? 2 : 4) {
            Image(systemName: stamp.symbolName)
                .font(.system(size: compact ? 7.5 : 10, weight: .bold))
            if !compact {
                Text(stamp.title)
                    .font(.system(size: 10.5, weight: .semibold))
            }
        }
        .foregroundStyle(tint)
        .padding(.horizontal, compact ? 4.5 : 8)
        .padding(.vertical, compact ? 2.5 : 4)
        .background(Color.black.opacity(0.72), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.55), lineWidth: 0.8))
    }
}

enum DevelopingTrayStatusPhase: Equatable {
    case developing(toPositive: Bool)
    case completed(toPositive: Bool)
}

/// Darkroom tray status pill matching the camera's post-capture `DevelopingTrayCard`.
struct DevelopingTrayStatusPill: View {
    let phase: DevelopingTrayStatusPhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var dotColor: Color {
        switch phase {
        case .developing: return BrandColor.amber
        case .completed(let toPositive): return toPositive ? BrandColor.teal : BrandColor.amber
        }
    }

    private var label: String {
        switch phase {
        case .developing(true): return "显影中 · 去色罩"
        case .completed(true): return "显影完成 · 正片"
        case .developing(false): return "还原中 · 负片"
        case .completed(false): return "底片视图 · 负片"
        }
    }

    private var showSpark: Bool {
        if case .completed(true) = phase, !reduceMotion { return true }
        return false
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)
                .shadow(color: dotColor.opacity(0.65), radius: 3)
            Text(label)
                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.94))
                .contentTransition(.opacity)
            if showSpark {
                Text("✨")
                    .font(.system(size: 10))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.82), in: Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.8))
        .shadow(color: .black.opacity(0.45), radius: 10, y: 5)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: phase)
        .allowsHitTesting(false)
    }
}
