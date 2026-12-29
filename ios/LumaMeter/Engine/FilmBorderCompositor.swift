import Foundation
import CoreGraphics
#if os(iOS)
import UIKit
#endif

/// Archival gallery print sheet compositor.
/// All physical film edges (135 KS-1870/BH-1866 sprockets, 120 Hasselblad V-notches, rebate,
/// enlarger easel penumbra, scanner holder, light leaks, dust, scratches) are rendered on the GPU
/// inside `SpektraFilmEngine` via `FilmEdgeGeometry` + `MetalFilmPipeline`.
enum FilmBorderCompositor {
    #if os(iOS)
    static func applyGalleryPrint(
        style: GalleryPrintBorder,
        to image: UIImage,
        filmCode: String,
        filmTitle: String,
        formatLabel: String,
        frameNumber: Int,
        exifSummary: String,
        matchCornerPaperTone: Bool = false,
        borderWidth: Double = 0.055,
        paperTone: GalleryPaperTone = .autoMatch
    ) -> UIImage {
        guard style != .none else { return image }
        let srcSize = image.size
        guard srcSize.width > 16, srcSize.height > 16 else { return image }

        let caption: String?
        switch style {
        case .none:
            return image
        case .white:
            caption = nil
        case .whiteEXIF:
            caption = exifSummary.isEmpty
                ? "ColorFilm E  ·  \(filmTitle)  ·  \(formatLabel)"
                : "ColorFilm E  ·  \(filmTitle)  ·  \(formatLabel)  ·  \(exifSummary)"
        }

        let w = srcSize.width
        let h = srcSize.height
        let widthFactor = max(0.02, min(0.14, borderWidth))
        let pad = max(20, min(w, h) * widthFactor)
        let botExtra = caption == nil ? 0 : max(44, min(w, h) * 0.072)
        let canvasSize = CGSize(width: w + pad * 2, height: h + pad * 2 + botExtra)

        let sheetColor: UIColor
        let isDarkSheet: Bool
        switch paperTone {
        case .autoMatch:
            if matchCornerPaperTone, let cg = image.cgImage {
                sheetColor = Self.cornerPaperTone(of: cg)
            } else {
                sheetColor = UIColor(red: 0.975, green: 0.968, blue: 0.952, alpha: 1.0)
            }
            isDarkSheet = false
        case .warmCotton:
            sheetColor = UIColor(red: 0.972, green: 0.958, blue: 0.930, alpha: 1.0)
            isDarkSheet = false
        case .pureWhite:
            sheetColor = UIColor.white
            isDarkSheet = false
        case .darkroomBlack:
            sheetColor = UIColor(red: 0.055, green: 0.055, blue: 0.060, alpha: 1.0)
            isDarkSheet = true
        }

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: canvasSize, format: fmt).image { ctx in
            let cg = ctx.cgContext
            sheetColor.setFill()
            cg.fill(CGRect(origin: .zero, size: canvasSize))

            let frameRect = CGRect(x: pad, y: pad, width: w, height: h)
            image.draw(in: frameRect)

            if !matchCornerPaperTone {
                (isDarkSheet ? UIColor.white.withAlphaComponent(0.14) : UIColor.black.withAlphaComponent(0.08)).setStroke()
                cg.setLineWidth(1.0)
                cg.stroke(frameRect)
            }

            if let caption = caption, !caption.isEmpty {
                let fontSize = max(12, botExtra * 0.28)
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: UIFont.monospacedSystemFont(ofSize: fontSize, weight: .medium),
                    .foregroundColor: isDarkSheet ? UIColor(white: 0.78, alpha: 0.92) : UIColor(white: 0.28, alpha: 0.92)
                ]
                let size = caption.size(withAttributes: attrs)
                caption.draw(
                    at: CGPoint(
                        x: (canvasSize.width - size.width) * 0.5,
                        y: frameRect.maxY + (pad + botExtra - size.height) * 0.42
                    ),
                    withAttributes: attrs
                )
            }
        }
    }

    /// Reads the unexposed corner paper colour (mirrors upstream `PrintCompositor.paperTone(of:)`)
    /// so an enlarger print sits seamlessly inside a matching gallery sheet.
    private static func cornerPaperTone(of image: CGImage) -> UIColor {
        var pixel = [UInt8](repeating: 255, count: 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        if let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ),
           let corner = image.cropping(to: CGRect(x: 0, y: 0, width: min(2, image.width), height: min(2, image.height))) {
            context.draw(corner, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        }
        return UIColor(
            red: CGFloat(pixel[0]) / 255.0,
            green: CGFloat(pixel[1]) / 255.0,
            blue: CGFloat(pixel[2]) / 255.0,
            alpha: 1.0
        )
    }
    #endif
}
