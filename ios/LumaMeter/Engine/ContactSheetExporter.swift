import Foundation
import CoreGraphics
import ImageIO
#if os(iOS)
import UIKit
#endif

enum ContactSheetStyle: String, CaseIterable, Identifiable {
    case darkroomBlack
    case galleryWhite

    var id: String { rawValue }

    var title: String {
        switch self {
        case .darkroomBlack: return "暗房黑底"
        case .galleryWhite: return "画廊暖白"
        }
    }
}

/// Off-main-thread 8×10 archival contact sheet exporter supporting authentic film strips
/// (with sprockets, edge prints, V-notches) and clean gallery proof sheets.
enum ContactSheetExporter {
    static func gridDimensions(count: Int) -> (columns: Int, rows: Int) {
        let n = max(1, count)
        let cols: Int
        if n <= 1 { cols = 1 }
        else if n <= 4 { cols = 2 }
        else if n <= 9 { cols = 3 }
        else { cols = 4 }
        let rows = Int((Double(n) / Double(cols)).rounded(.up))
        return (cols, max(1, rows))
    }

    #if os(iOS)
    @MainActor
    static func render(
        items: [DarkroomPhotoItem],
        store: DarkroomLibraryStore,
        style: ContactSheetStyle,
        tableMode: TableMode,
        showChinagraphMarks: Bool = true,
        photographerName: String? = nil
    ) async -> UIImage? {
        guard !items.isEmpty else { return nil }
        let entries: [(item: DarkroomPhotoItem, url: URL)] = items.prefix(16).map {
            ($0, store.developedFile(for: $0))
        }
        return await Task.detached(priority: .userInitiated) {
            Self.renderSync(
                entries: entries,
                style: style,
                tableMode: tableMode,
                showChinagraphMarks: showChinagraphMarks,
                photographerName: photographerName
            )
        }.value
    }

    nonisolated private static func renderSync(
        entries: [(item: DarkroomPhotoItem, url: URL)],
        style: ContactSheetStyle,
        tableMode: TableMode,
        showChinagraphMarks: Bool,
        photographerName: String?
    ) -> UIImage? {
        let canvasW: CGFloat = 2400
        let canvasH: CGFloat = 3000
        let marginX: CGFloat = 110
        let headerH: CGFloat = 170
        let footerH: CGFloat = 110
        let gapX: CGFloat = 44
        let gapY: CGFloat = 58
        let (cols, rows) = gridDimensions(count: entries.count)

        let gridW = canvasW - marginX * 2
        let gridH = canvasH - headerH - footerH
        let cellW = (gridW - gapX * CGFloat(max(0, cols - 1))) / CGFloat(cols)
        let cellH = (gridH - gapY * CGFloat(max(0, rows - 1))) / CGFloat(rows)

        let isDark = style == .darkroomBlack
        let bg = isDark
            ? UIColor(red: 0.045, green: 0.045, blue: 0.048, alpha: 1.0)
            : UIColor(red: 0.972, green: 0.964, blue: 0.946, alpha: 1.0)
        let primaryInk = isDark ? UIColor(white: 0.92, alpha: 0.95) : UIColor(white: 0.14, alpha: 0.95)
        let secondaryInk = isDark ? UIColor(white: 0.62, alpha: 0.88) : UIColor(white: 0.42, alpha: 0.90)
        let ruleColor = isDark ? UIColor.white.withAlphaComponent(0.14) : UIColor.black.withAlphaComponent(0.12)

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: canvasW, height: canvasH), format: fmt)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            bg.setFill()
            cg.fill(CGRect(x: 0, y: 0, width: canvasW, height: canvasH))

            // Header metadata
            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            let dateText = df.string(from: entries.first?.item.createdAt ?? Date())
            let headerAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 34, weight: .bold),
                .foregroundColor: primaryInk
            ]
            let subAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 22, weight: .medium),
                .foregroundColor: secondaryInk
            ]
            let cleanName = photographerName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let headerTitle = cleanName.isEmpty
                ? "ColorFilm E  ·  CONTACT SHEET"
                : "ColorFilm E  ·  CONTACT SHEET  ·  \(cleanName)"
            headerTitle.draw(at: CGPoint(x: marginX, y: 54), withAttributes: headerAttrs)
            let rightSummary = "\(entries.count) FRAMES  ·  \(dateText)"
            let rsSize = rightSummary.size(withAttributes: subAttrs)
            rightSummary.draw(at: CGPoint(x: canvasW - marginX - rsSize.width, y: 64), withAttributes: subAttrs)

            let stockName = SpektraFilmOption.find(entries.first?.item.recipe.filmStockID ?? "kodak_portra_400").title
            "PROOF: \(tableMode.rawValue)   ·   \(stockName)".draw(at: CGPoint(x: marginX, y: 106), withAttributes: subAttrs)

            ruleColor.setFill()
            cg.fill(CGRect(x: marginX, y: 148, width: gridW, height: 2))

            let captionAttrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 18, weight: .medium),
                .foregroundColor: secondaryInk
            ]
            let thumbOpts: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 960,
                kCGImageSourceShouldCacheImmediately: true
            ]

            for (idx, entry) in entries.enumerated() {
                autoreleasepool {
                    let c = idx % cols
                    let r = idx / cols
                    let cellX = marginX + CGFloat(c) * (cellW + gapX)
                    let cellY = headerH + CGFloat(r) * (cellH + gapY)
                    let labelH: CGFloat = 34
                    let imgArea = CGRect(x: cellX, y: cellY, width: cellW, height: max(40, cellH - labelH))

                    if let src = CGImageSourceCreateWithURL(entry.url as CFURL, nil),
                       let rawCG = CGImageSourceCreateThumbnailAtIndex(src, 0, thumbOpts as CFDictionary) {
                        let outCG: CGImage
                        if style == .darkroomBlack && tableMode != .print {
                            outCG = TableFilm(entry.item, mode: tableMode).render(rawCG)
                        } else {
                            outCG = rawCG
                        }
                        let uiImg = UIImage(cgImage: outCG)
                        let ir = CGFloat(outCG.width) / max(1, CGFloat(outCG.height))
                        let ar = imgArea.width / imgArea.height
                        let drawRect: CGRect
                        if ir > ar {
                            let h = imgArea.width / ir
                            drawRect = CGRect(x: imgArea.minX, y: imgArea.midY - h * 0.5, width: imgArea.width, height: h)
                        } else {
                            let w = imgArea.height * ir
                            drawRect = CGRect(x: imgArea.midX - w * 0.5, y: imgArea.minY, width: w, height: imgArea.height)
                        }
                        uiImg.draw(in: drawRect)
                        if !isDark {
                            UIColor.black.withAlphaComponent(0.08).setStroke()
                            cg.setLineWidth(1.5)
                            cg.stroke(drawRect)
                        }
                        if showChinagraphMarks && entry.item.isPick {
                            drawChinagraphPickLoop(in: cg, around: drawRect)
                        }
                    }

                    let num = entry.item.frameNumber ?? (entries.count - idx)
                    let filmCode = SpektraFilmOption.find(entry.item.recipe.filmStockID).code
                    let caption: String
                    if let tel = entry.item.telemetry {
                        caption = String(format: "#%02d  %@  EV%.1f  %dK", num, filmCode, tel.measuredEV100, tel.kelvin)
                    } else {
                        caption = String(format: "#%02d  %@  %@", num, filmCode, entry.item.recipe.effectiveFormatLabel)
                    }
                    let capSize = caption.size(withAttributes: captionAttrs)
                    let capX = cellX + (cellW - capSize.width) * 0.5
                    let capY = imgArea.maxY + 8
                    caption.draw(at: CGPoint(x: capX, y: capY), withAttributes: captionAttrs)
                    if showChinagraphMarks && entry.item.isPick {
                        cg.saveGState()
                        let wax = UIColor(red: 1.0, green: 0.329, blue: 0.243, alpha: 0.94)
                        wax.setStroke()
                        cg.setLineWidth(3.2)
                        cg.setLineCap(.round)
                        cg.move(to: CGPoint(x: capX - 4, y: capY + capSize.height + 3))
                        cg.addQuadCurve(
                            to: CGPoint(x: capX + capSize.width + 6, y: capY + capSize.height + 2),
                            control: CGPoint(x: capX + capSize.width * 0.5, y: capY + capSize.height + 6)
                        )
                        cg.strokePath()
                        cg.restoreGState()
                    }
                }
            }

            // Footer
            ruleColor.setFill()
            cg.fill(CGRect(x: marginX, y: canvasH - footerH + 16, width: gridW, height: 2))
            "SPEKTRA 81λ SPECTRAL ENGINE  ·  LUMAMETER HARDWARE TELEMETRY".draw(
                at: CGPoint(x: marginX, y: canvasH - footerH + 38),
                withAttributes: subAttrs
            )
        }
    }

    nonisolated private static func drawChinagraphPickLoop(in cg: CGContext, around rect: CGRect) {
        let waxColor = UIColor(red: 1.0, green: 0.329, blue: 0.243, alpha: 0.92)
        let pad: CGFloat = 10
        let outer = rect.insetBy(dx: -pad, dy: -pad)

        cg.saveGState()
        cg.setLineCap(.round)
        cg.setLineJoin(.round)

        // Slight organic double-stroke grease-pencil loop
        let primary = UIBezierPath(roundedRect: outer, cornerRadius: 16)
        cg.setStrokeColor(waxColor.cgColor)
        cg.setLineWidth(5.2)
        cg.addPath(primary.cgPath)
        cg.strokePath()

        let echoRect = outer.offsetBy(dx: 2.5, dy: -2.0).insetBy(dx: -2.0, dy: -1.5)
        let echo = UIBezierPath(roundedRect: echoRect, cornerRadius: 18)
        cg.setStrokeColor(waxColor.withAlphaComponent(0.55).cgColor)
        cg.setLineWidth(2.6)
        cg.addPath(echo.cgPath)
        cg.strokePath()

        // Corner wax star badge
        let starAttrs: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 30, weight: .black),
            .foregroundColor: waxColor
        ]
        "★".draw(at: CGPoint(x: outer.maxX - 18, y: outer.minY - 22), withAttributes: starAttrs)
        cg.restoreGState()
    }
    #endif
}
