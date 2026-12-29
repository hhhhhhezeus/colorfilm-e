import Foundation
import CoreGraphics
import Accelerate

/// A factory imprint is exposed on the stock, before the negative is developed.
/// The two rails have independent numbering, unrelated to date back or EXIF.
/// See Kodak Professional catalog L-9, Edgeprint Data. Pitch, type and exposure
/// are simulations. Do not invent emulsion lots or machine-readable barcodes.
nonisolated struct FilmEdgePrint: Sendable {
    static let names: [String: String] = [
        "kodak_portra_160": "KODAK PORTRA 160", "kodak_portra_400": "KODAK PORTRA 400",
        "kodak_portra_800": "KODAK PORTRA 800", "kodak_portra_800_push1": "KODAK PORTRA 800",
        "kodak_ektar_100": "KODAK EKTAR 100", "kodak_gold_200": "KODAK GOLD 200",
        "kodak_ultramax_400": "KODAK 400", "fujifilm_pro_400h": "FUJI PRO 400H",
        "fujifilm_c200": "FUJI C200", "fujifilm_xtra_400": "FUJI SUPERIA 400",
        "kodak_vision3_50d": "EASTMAN 5203", "kodak_vision3_250d": "EASTMAN 5207",
        "kodak_vision3_200t": "EASTMAN 5213", "kodak_vision3_500t": "EASTMAN 5219",
        "fujifilm_provia_100f": "FUJI RDP III", "fujifilm_velvia_100": "FUJI RVP 100",
        "kodak_ektachrome_100": "KODAK E100", "kodak_kodachrome_64": "KODACHROME 64"
    ]

    // Header: continuous exposure kind and 120/135 flag. Two 48 px/mm rails.
    let bytes: [UInt8]

    init?(stock: String, frame: Int, layout: FilmEdgeLayout, positive: Bool) {
        guard let name = Self.names[stock] else { return nil }
        let roll = layout.format == .roll120
        if let rails = FactoryTape.shared?.exposure(stock: stock, frame: frame, choice: layout.frameChoice) {
            let kind: UInt8 = positive ? 3 : (stock.hasPrefix("fujifilm") ? 2 : 1)
            bytes = [0x80 | kind, roll ? 1 : 0] + rails
            return
        }
        // Keep the procedural print for stocks without a matching reference tape.
        let pitch = roll ? 0.143 : 0.123
        var mask = [UInt8](repeating: 0, count: 2 + 768 * 2)
        mask[0] = positive ? 3 : (stock.hasPrefix("fujifilm") ? 2 : 1)
        mask[1] = roll ? 1 : 0

        func imprint(_ label: String, at mm: Double, lower: Bool = false) {
            var columns = [UInt8]()
            for c in label {
                if c == "▸" {
                    columns += [127, 127, 62, 62, 28, 28, 8, 8, 0, 0]
                } else {
                    let glyph = DateBackGlyphs.glyph(for: c, variant: .gen3Dot)
                    for x in 0..<glyph.width {
                        var bits: UInt8 = 0
                        for y in 0..<7 where glyph.isOn(col: x, row: y) { bits |= 1 << y }
                        columns.append(bits)
                    }
                    columns += [0, 0]
                }
            }
            let first = 384 + Int((mm / pitch).rounded()) - columns.count / 2
            for (i, bits) in columns.enumerated() where (0..<768).contains(first + i) {
                mask[2 + (lower ? 768 : 0) + first + i] = bits
            }
        }

        let serial = max(frame, 1) - 1
        if roll {
            // 120 carries both 16- and 12-exposure scales. A change of gate
            // changes the advance, not the spacing of the pre-exposed marks.
            let counts: [FilmEdgeLayout.RollFrame: Int] = [.six45: 16, .six6: 12, .six7: 10, .six9: 8]
            let count = counts[layout.rollFrame] ?? 12
            let centre = (Double(serial % count) + 0.5) * 732 / Double(count)
            for i in 0..<16 {
                let x = (Double(i) + 0.5) * 45.75 - centre
                if abs(x) < 76 {
                    imprint(name, at: x - 2)
                    imprint(String(41 + i), at: x + 15)
                }
            }
            for i in 0..<12 {
                let x = (Double(i) + 0.5) * 61 - centre
                if abs(x) < 65 { imprint("▸ " + String(i + 1), at: x, lower: true) }
            }
        } else if layout.frame35 == .panorama {
            // XPan 65 × 24 mm spans ~1.75 standard 135 frames (14 KS-1870 sprocket holes, 66.5 mm pitch).
            let base = (serial * 2) % 36 + 1
            let next = (base % 36) + 1
            for (offset, n) in [(-19.0, base), (19.0, next)] {
                imprint(name, at: offset - 2)
                imprint(String(n), at: offset + 12)
                imprint("▸ " + String(n), at: offset - 9.5, lower: true)
                imprint(String(n) + "A", at: offset + 9.5, lower: true)
            }
        } else {
            let half = layout.frame35 == .half
            let n = (half ? serial / 2 : serial) % 36 + 1
            let offset = half ? (serial % 2 == 0 ? 9.5 : -9.5) : 0
            imprint(name, at: offset - 2)
            imprint(String(n), at: offset + 12)
            imprint("▸ " + String(n), at: offset - 9.5, lower: true)
            imprint(String(n) + "A", at: offset + 9.5, lower: true)
        }
        bytes = [0x80 | mask[0], mask[1]] + FactoryTape.rasterize { ctx in
            // The seven-row source drives a moving exposure head. Slightly
            // overlapping spots leave narrow bridges instead of square pixels.
            let d = Double(FactoryTape.density)
            let mid = Double(FactoryTape.width) / 2
            let spacing = roll ? 0.161 : 0.141
            let radius = pitch * 0.655 * d
            for lower in 0...1 {
                let y = (lower == 0 ? (roll ? 1.25 : 1.04) : (roll ? 3.75 : 3.96)) * d
                for i in 0..<768 {
                    let bits = mask[2 + lower * 768 + i]
                    if bits == 0 { continue }
                    let x = Double(i - 384) * pitch
                    let drift = 0.024 * sin(x * 0.93) + 0.026 * sin(x * 0.38)
                    for j in 0..<7 where bits & (1 << j) != 0 {
                        let cy = y + (Double(j - 3) * spacing + drift) * d
                        ctx.setAlpha(0.86 + 0.09 * sin(Double(i * 31 + j * 17)))
                        ctx.fillEllipse(in: CGRect(x: mid + x * d - radius, y: cy - radius,
                                                   width: radius * 2, height: radius * 2))
                    }
                }
            }
        }
    }
}

/// Native decoder for the supplied SpektraLab edgeTapes.bin. Marks are expressed
/// in micrometres along a whole roll. The same exposure is used for the table
/// and the Metal developer. See ModelData/LightTableNotices for provenance.
nonisolated final class FactoryTape: @unchecked Sendable {
    private struct Header: Decodable {
        struct Roll: Decodable { let offset, length: Int }
        let rolls: [String: Roll]
        let paths: [String]
    }
    static let shared: FactoryTape? = {
        guard let url = Bundle.main.url(forResource: "edgeTapes", withExtension: "bin", subdirectory: "ModelData"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        return FactoryTape(data: data)
    }()
    static let stockKeys = [
        "kodak_portra_400": "portra400", "kodak_portra_160": "portra160",
        "kodak_portra_800": "portra800", "kodak_portra_800_push1": "portra800",
        "kodak_gold_200": "gold200", "kodak_ektar_100": "ektar100",
        "fujifilm_pro_400h": "pro400h", "fujifilm_c200": "c200", "fujifilm_xtra_400": "xtra400",
        "kodak_vision3_250d": "vision3_250d", "kodak_vision3_500t": "vision3_500t",
        "fujifilm_provia_100f": "provia100f", "kodak_ektachrome_100": "e100",
        "kodak_kodachrome_64": "kodachrome64"
    ]
    static let density = 48
    static let width = 96 * density
    static let band = 5 * density / 2
    private let paths: [CGPath]
    private let rolls: [String: Header.Roll]
    private let data: Data
    private let start: Int

    init?(data: Data) {
        guard data.count >= 4 else { return nil }
        let n = data.withUnsafeBytes { Int(UInt32(littleEndian: $0.loadUnaligned(as: UInt32.self))) }
        let base = (n + 7) & ~3
        guard base <= data.count, let header = try? JSONDecoder().decode(Header.self, from: data.subdata(in: 4..<(4+n))) else { return nil }
        let total = (data.count - base) / 4
        for roll in header.rolls.values {
            guard roll.offset >= 0, roll.offset <= total, roll.length >= 0,
                  roll.length % 4 == 0, roll.length <= total - roll.offset else { return nil }
        }
        self.data = data
        start = base
        rolls = header.rolls
        paths = header.paths.map(Self.vector)
    }

    // This archive uses absolute integer M / L / Z outlines only.
    private static func vector(_ text: String) -> CGPath {
        var x = 0, number = 0, sign = 1
        var command: UInt8 = 0
        let path = CGMutablePath()
        for byte in text.utf8 {
            if byte >= 48 && byte <= 57 {
                number = min(1_000_000, number * 10 + Int(byte - 48))
            } else if byte == 45 { sign = -1 }
            else {
                if byte == 44 { x = number * sign }
                else {
                    let p = CGPoint(x: x, y: sign * number)
                    if command == 77 { path.move(to: p) }
                    if command == 76 { path.addLine(to: p) }
                    if byte == 90 { path.closeSubpath() }
                    command = byte
                }
                sign = 1
                number = 0
            }
        }
        return path.copy() ?? path
    }

    static func transport(_ choice: FilmEdgeLayout.FrameChoice) -> (pitch: Double, count: Int, roll: Bool) {
        switch choice {
        case .film35Half: (19,72,false)
        case .film35Full: (38,36,false)
        case .film35Panorama: (66.5,20,false)
        case .roll645: (44.9,16,true)
        case .roll66: (59.4,12,true)
        case .roll67: (72.9,10,true)
        case .roll69: (87.4,8,true)
        }
    }

    func exposure(stock: String, frame: Int, choice: FilmEdgeLayout.FrameChoice) -> [UInt8]? {
        let spec = Self.transport(choice)
        guard let key = Self.stockKeys[stock], let roll = rolls[key + (spec.roll ? ":120" : ":135")] else { return nil }
        let pitch = spec.pitch
        let serial = (max(frame, 1) - 1) % spec.count
        let leader = spec.roll ? 1.7 : (choice == .film35Half ? 0.5 : 0.875)
        let center = (Double(serial) + 0.5) * pitch - leader
        let unit = Double(Self.density) / 1000
        return Self.rasterize { ctx in
            data.withUnsafeBytes { raw in
                let offset = start + roll.offset * 4
                func value(_ index: Int) -> Int {
                    Int(Int32(littleEndian: raw.loadUnaligned(fromByteOffset: offset + index * 4, as: Int32.self)))
                }
                for i in stride(from: 0, to: roll.length, by: 4) {
                    let x = Double(value(i)) - center*1000
                    guard x > -80000 && x < 64000 else { continue }
                    let y = Double(value(i+1))
                    let height: Double = spec.roll ? 61000 : 35000
                    let bandY = y > height/2 ? y - height + 5000 : y
                    let mark = value(i+3)
                    ctx.saveGState()
                    // Slow weave and exposure fluctuation are registered in
                    // absolute transport coordinates, independent of the crop.
                    let mm = Double(value(i)) / 1000
                    let weave = 34 * sin(mm * 0.17) + 14 * sin(mm * 0.74)
                    let type = mark > 0 && y < height / 2
                    let scale = type ? (spec.roll ? 0.88 : 0.84) : 1.0
                    let xScale = type ? (spec.roll ? 0.80 : 0.84) : 1.0
                    ctx.translateBy(x: Double(Self.width)/2 + x * unit, y: (bandY + weave) * unit)
                    ctx.concatenate(CGAffineTransform(a: unit * xScale, b: unit * 0.003 * cos(mm * 0.17),
                                                       c: 0, d: unit * scale, tx: 0, ty: 0))
                    let energy = 0.90 + 0.085 * cos(mm * 0.32) + 0.045 * sin(mm * 1.38)
                    ctx.setAlpha(min(1, max(0, Double(value(i+2))/255 * energy)))
                    if mark < 0 {
                        let r = CGFloat(-mark)
                        ctx.fillEllipse(in: CGRect(x: -r, y: -r, width: 2*r, height: 2*r))
                    } else if mark > 0 && mark <= paths.count {
                        let glyph = paths[mark - 1]
                        let box = glyph.boundingBoxOfPath
                        if type {
                            // Preserve the join between adjacent word outlines.
                            // An independent centre scale opens a conspicuous gap.
                            var anchor = box.midX
                            if spec.roll && box.width > 2400 {
                                let joinsNext = i + 4 < roll.length && value(i + 5) == value(i + 1)
                                    && abs(value(i + 4) - value(i)) < 12000
                                anchor = joinsNext ? box.maxX + 3200 : box.minX - 2600
                            }
                            ctx.translateBy(x: anchor * (1 / xScale - 1), y: box.midY * (1 / scale - 1))
                        }
                        ctx.addPath(glyph)
                        ctx.fillPath()
                        // The largest outline marks on the original tape are
                        // exceptionally heavy. Simulate a narrow penumbra.
                        if type && box.width > 2400 {
                            ctx.addPath(glyph)
                            ctx.setLineWidth(spec.roll ? 33 : 43)
                            ctx.setStrokeColor(gray: 0, alpha: 0.5)
                            ctx.strokePath()
                        }
                    }
                    ctx.restoreGState()
                }
            }
        }
    }

    private static let emulsion: CGImage? = {
        var state: UInt32 = 0x634B
        let bytes = (0..<(256 * 64)).map { _ -> UInt8 in
            state = state &* 1664525 &+ 1013904223
            return 141 + UInt8((state >> 24) % 115)
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: 256, height: 64, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 256,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: provider,
                       decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()

    /// Bake a soft latent image once in physical units. Both the light table
    /// and the full-resolution film processor sample this same density field.
    fileprivate static func rasterize(_ draw: (CGContext) -> Void) -> [UInt8] {
        let w = width, h = band * 2
        var pixels = [UInt8](repeating: 0, count: w * h)
        pixels.withUnsafeMutableBytes { destination in
            guard let ctx = CGContext(data: destination.baseAddress, width: w, height: h, bitsPerComponent: 8,
                                      bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.translateBy(x: 0, y: CGFloat(h))
            ctx.scaleBy(x: 1, y: -1)
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.saveGState()
            draw(ctx)
            ctx.restoreGState()
            if let grain = emulsion {
                ctx.setBlendMode(.multiply)
                ctx.interpolationQuality = .medium
                ctx.draw(grain, in: CGRect(x: 0, y: 0, width: 813, height: 199), byTiling: true)
            }
            ctx.flush()
        }
        // Keep the two cut edges independent. Do not scatter frame numbers
        // into the opposite rail at the seam of the packed texture.
        var soft = [UInt8](repeating: 0, count: w * h)
        let ok = pixels.withUnsafeMutableBytes { src in
            soft.withUnsafeMutableBytes { dst in
                for lower in 0...1 {
                    let offset = lower * w * band
                    var input = vImage_Buffer(data: src.baseAddress?.advanced(by: offset),
                        height: vImagePixelCount(band), width: vImagePixelCount(w), rowBytes: w)
                    var output = vImage_Buffer(data: dst.baseAddress?.advanced(by: offset),
                        height: input.height, width: input.width, rowBytes: w)
                    if vImageTentConvolve_Planar8(&input, &output, nil, 0, 0, 7, 7, 0, vImage_Flags(kvImageEdgeExtend)) != kvImageNoError {
                        return false
                    }
                }
                return true
            }
        }
        return ok ? soft : pixels
    }
}

extension FilmEdgeGeometry {
    /// The easel needs a working margin for optical scatter. It is not a
    /// second sheet of paper. Make the final cut just inside the blades,
    /// in carrier coordinates, so the frame, edge print and V marks survive.
    var trimmedCanvas: CGRect {
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        guard distress.enlargerPrint, millimetersPerPixel > 0 else { return full }
        let safety = min(0.19, max(0.08, distress.carrierBlur + 0.5 * distress.carrierRoughness))
        let hx = (portrait ? carrierHalf.across : carrierHalf.along) - safety
        let hy = (portrait ? carrierHalf.along : carrierHalf.across) - safety
        let x = ceil(full.midX + (easelOffset.x - hx) / millimetersPerPixel)
        let y = ceil(full.midY + (easelOffset.y - hy) / millimetersPerPixel)
        let right = floor(full.midX + (easelOffset.x + hx) / millimetersPerPixel)
        let bottom = floor(full.midY + (easelOffset.y + hy) / millimetersPerPixel)
        let cut = full.intersection(CGRect(x: x, y: y, width: right-x, height: bottom-y))
        return cut.width > 1 && cut.height > 1 ? cut : full
    }
}
