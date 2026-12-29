import Foundation

struct PrintPaperOption: Identifiable, Equatable {
    let id: String
    let code: String
    let title: String
    let subtitle: String
    let isCinemaFilm: Bool

    static let all: [PrintPaperOption] = [
        .init(id: "kodak_portra_endura", code: "K·PE", title: "Portra Endura", subtitle: "柔和暖调人像相纸", isCinemaFilm: false),
        .init(id: "kodak_endura_premier", code: "K·EP", title: "Endura Premier", subtitle: "现代高宽容度相纸", isCinemaFilm: false),
        .init(id: "kodak_supra_endura", code: "K·SE", title: "Supra Endura", subtitle: "适中反差 · 街拍风光", isCinemaFilm: false),
        .init(id: "kodak_ultra_endura", code: "K·UE", title: "Ultra Endura", subtitle: "高饱和浓郁色彩", isCinemaFilm: false),
        .init(id: "kodak_ektacolor_edge", code: "K·EE", title: "Ektacolor Edge", subtitle: "自然中性日常相纸", isCinemaFilm: false),
        .init(id: "fujifilm_crystal_archive_typeii", code: "F·CA II", title: "Crystal Archive II", subtitle: "清透中性偏冷 · 富士相纸", isCinemaFilm: false),
        .init(id: "kodak_2383", code: "K·2383", title: "Vision 2383 拷贝", subtitle: "经典电影院线青橙反差", isCinemaFilm: true),
        .init(id: "kodak_2393", code: "K·2393", title: "Vision Premier 2393", subtitle: "深邃暗部高反差拷贝", isCinemaFilm: true)
    ]

    static func find(_ id: String) -> PrintPaperOption {
        all.first { $0.id == id } ?? all[0]
    }
}

enum DiffusionFilterOption: String, CaseIterable, Codable, Identifiable {
    case blackProMist = "black_pro_mist"
    case glimmerglass = "glimmerglass"
    case proMist = "pro_mist"
    case cinebloom = "cinebloom"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .blackProMist: return "黑柔"
        case .glimmerglass: return "星光镜"
        case .proMist: return "白柔"
        case .cinebloom: return "CineBloom"
        }
    }
}

/// Optional outer archival gallery print sheet (drawn cleanly with matching corner paper tone).
enum GalleryPrintBorder: String, CaseIterable, Codable, Identifiable {
    case none
    case white
    case whiteEXIF

    var id: String { rawValue }

    var shortName: String {
        switch self {
        case .none: return "无"
        case .white: return "白边"
        case .whiteEXIF: return "铭文"
        }
    }

    var title: String {
        switch self {
        case .none: return "无外框"
        case .white: return "画廊相纸白边"
        case .whiteEXIF: return "白边 + EXIF 铭文"
        }
    }
}

/// Legacy border enum retained strictly for migrating saved recipes created before GPU film edges.
private enum LegacyFilmBorderStyle: String, Codable {
    case none
    case sprocket135
    case rebate120
    case printWhite
    case printWhiteEXIF
}

extension FilmEdgeType {
    var zhTitle: String {
        switch self {
        case .negativePrint: return "放大黑边"
        case .invertedScan: return "扫片白边"
        case .reversalScan: return "正片直扫"
        case .cinemaPrint: return "拷贝片边"
        case .negativeScan: return "底片直扫"
        }
    }
}

extension FilmEdgeLayout.FrameChoice {
    var zhShortTitle: String {
        switch self {
        case .film35Full: return "135 全幅"
        case .film35Half: return "135 半格"
        case .film35Panorama: return "XPan 全景"
        case .roll645: return "6×4.5"
        case .roll66: return "6×6"
        case .roll67: return "6×7"
        case .roll69: return "6×9"
        }
    }
}

extension FilmEdgeLayout.RollGate {
    var zhTitle: String {
        switch self {
        case .plain: return "标准方框"
        case .hasselblad: return "哈苏 V 缺口"
        case .toy: return "Holga 柔角"
        }
    }
}

extension FilmEdgeLayout.SourcePerforations {
    var zhTitle: String {
        switch self {
        case .auto: return "自动齿孔"
        case .stillKS: return "KS-1870"
        case .cineBH: return "BH-1866"
        }
    }
}

extension FilmEdgeGate.Kind {
    var zhTitle: String {
        switch self {
        case .precise: return "精准"
        case .natural: return "自然"
        case .rough: return "粗犷"
        }
    }
}

extension FilmEdgeDistress.LeakShape {
    var zhTitle: String {
        switch self {
        case .glow: return "柔晕"
        case .streak: return "条纹"
        case .flare: return "眩光"
        case .burn: return "卷首烧片"
        }
    }
}

struct DarkroomRecipe: Codable, Equatable {
    // 1) Develop (显影)
    var filmStockID: String = "kodak_portra_400"
    var printPaperID: String = "kodak_portra_endura"
    var scanFilm: Bool = false
    var exposureEV: Double = 0.0
    var filmGamma: Double = 1.0
    var monochrome: Bool = false
    var pushPullStops: Int = 0
    var spectralFilter: SpectralFilterCorrection = .none

    // 2) Enlarger (放大机)
    var printExposureEV: Double = 0.0
    var yFilterShift: Double = 0.0
    var mFilterShift: Double = 0.0
    var printContrastEnabled: Bool = false
    var printGamma: Double = 1.0
    var preflashExposure: Double = 0.0
    var whiteCorrection: Bool = false
    var blackCorrection: Bool = false

    // 3) Optics (颗粒 / 光晕 / 柔光 / 耦合剂)
    var enableGrain: Bool = true
    var grainAreaUm2: Double = 0.45
    var grainBlur: Double = 0.48
    var enableHalation: Bool = true
    var halationAmount: Double = 1.0
    var halationScale: Double = 1.0
    var scatterAmount: Double = 1.0
    var enableDiffusion: Bool = false
    var diffusionFamily: DiffusionFilterOption = .blackProMist
    var diffusionStrength: Double = 0.5
    var diffusionWarmth: Double = 0.0
    var enableDIRCouplers: Bool = true
    var dirCouplersAmount: Double = 1.0

    // 4) Tone & Crop (影调 / 画幅 / 旋转)
    var filmFormat: FilmFormat? = .f6x7
    var isFormatPortrait: Bool = false
    var quarterTurns: Int = 0
    var contrast: Double = 1.0
    var highlights: Double = 0.0
    var shadows: Double = 0.0
    var warmth: Double = 0.0
    var tint: Double = 0.0
    var saturation: Double = 1.0

    // 5) Finish (真实 SpektraLab GPU 物理片边 / 画廊外框 / 石英日期背)
    var filmEdgeEnabled: Bool = false
    var edgePrintEnabled = true
    var filmEdgeLayout: FilmEdgeLayout = FilmEdgeLayout.newDefault(seed: 101)
    var filmEdgeSelection: FilmEdgeSelection = FilmEdgeSelection()
    var galleryBorder: GalleryPrintBorder = .none
    var galleryBorderWidth: Double = 0.055
    var galleryPaperTone: GalleryPaperTone = .autoMatch
    var dateBackEnabled: Bool = false
    var dateBackStyleRaw: String = "classic_7seg"
    var dateBackFormatRaw: String = "yy_mm_dd"
    var dateBackToneRaw: String = "amber_592"
    var dateBackCornerRaw: String = "bottom_right"
    var dateBackIntensity: Double = 0.85
    var flashShot: Bool = false

    var effectiveFormatLabel: String {
        if filmEdgeEnabled {
            return filmEdgeLayout.frameChoice.zhShortTitle
        }
        return filmFormat?.rawValue ?? "原图"
    }

    var effectiveFilmMM: Double {
        if filmEdgeEnabled {
            return max(filmEdgeLayout.nominalGateAlong, filmEdgeLayout.nominalGateAcross)
        }
        return filmFormat?.filmFormatMM ?? 36.0
    }

    mutating func selectFilmStock(_ stockID: String) {
        filmStockID = stockID
        if let stock = FilmStock.all.first(where: { $0.id == stockID }) {
            if let target = stock.targetPrint {
                printPaperID = target
            }
            scanFilm = stock.isPositive
            if stock.isPositive && filmEdgeSelection.mode == .manual {
                filmEdgeSelection.mode = .automatic
                filmEdgeSelection.manualType = .reversalScan
            }
        }
    }

    mutating func syncFilmEdgeToFormat() {
        guard let fmt = filmFormat else { return }
        switch fmt {
        case .f135: filmEdgeLayout.setFrameChoice(.film35Full)
        case .xpan: filmEdgeLayout.setFrameChoice(.film35Panorama)
        case .f645: filmEdgeLayout.setFrameChoice(.roll645)
        case .f6x6: filmEdgeLayout.setFrameChoice(.roll66)
        case .f6x7: filmEdgeLayout.setFrameChoice(.roll67)
        case .f4x5:
            // Sheet film cannot show the markings of a 120 roll.
            filmEdgeEnabled = false
        }
        if fmt != .f6x6 && filmEdgeLayout.rollGate == .hasselblad {
            filmEdgeLayout.rollGate = .plain
        }
    }

    init() {}

    enum CodingKeys: String, CodingKey {
        case filmStockID, printPaperID, scanFilm, exposureEV, filmGamma, monochrome
        case pushPullStops, spectralFilter
        case printExposureEV, yFilterShift, mFilterShift, printContrastEnabled, printGamma
        case preflashExposure, whiteCorrection, blackCorrection
        case enableGrain, grainAreaUm2, grainBlur
        case enableHalation, halationAmount, halationScale, scatterAmount
        case enableDiffusion, diffusionFamily, diffusionStrength, diffusionWarmth
        case enableDIRCouplers, dirCouplersAmount
        case filmFormat, isFormatPortrait, quarterTurns
        case contrast, highlights, shadows, warmth, tint, saturation
        case edgePrintEnabled, filmEdgeEnabled, filmEdgeLayout, filmEdgeSelection, galleryBorder
        case galleryBorderWidth, galleryPaperTone
        case borderStyle // legacy migration
        case dateBackEnabled, dateBackStyleRaw, dateBackFormatRaw, dateBackToneRaw, dateBackCornerRaw, dateBackIntensity
        case flashShot
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        filmStockID = try c.decodeIfPresent(String.self, forKey: .filmStockID) ?? "kodak_portra_400"
        printPaperID = try c.decodeIfPresent(String.self, forKey: .printPaperID) ?? "kodak_portra_endura"
        scanFilm = try c.decodeIfPresent(Bool.self, forKey: .scanFilm) ?? false
        exposureEV = try c.decodeIfPresent(Double.self, forKey: .exposureEV) ?? 0.0
        filmGamma = try c.decodeIfPresent(Double.self, forKey: .filmGamma) ?? 1.0
        monochrome = try c.decodeIfPresent(Bool.self, forKey: .monochrome) ?? false
        pushPullStops = try c.decodeIfPresent(Int.self, forKey: .pushPullStops) ?? 0
        spectralFilter = try c.decodeIfPresent(SpectralFilterCorrection.self, forKey: .spectralFilter) ?? .none

        printExposureEV = try c.decodeIfPresent(Double.self, forKey: .printExposureEV) ?? 0.0
        yFilterShift = try c.decodeIfPresent(Double.self, forKey: .yFilterShift) ?? 0.0
        mFilterShift = try c.decodeIfPresent(Double.self, forKey: .mFilterShift) ?? 0.0
        printContrastEnabled = try c.decodeIfPresent(Bool.self, forKey: .printContrastEnabled) ?? false
        printGamma = try c.decodeIfPresent(Double.self, forKey: .printGamma) ?? 1.0
        preflashExposure = try c.decodeIfPresent(Double.self, forKey: .preflashExposure) ?? 0.0
        whiteCorrection = try c.decodeIfPresent(Bool.self, forKey: .whiteCorrection) ?? false
        blackCorrection = try c.decodeIfPresent(Bool.self, forKey: .blackCorrection) ?? false

        enableGrain = try c.decodeIfPresent(Bool.self, forKey: .enableGrain) ?? true
        grainAreaUm2 = try c.decodeIfPresent(Double.self, forKey: .grainAreaUm2) ?? 0.28
        grainBlur = try c.decodeIfPresent(Double.self, forKey: .grainBlur) ?? 0.62
        enableHalation = try c.decodeIfPresent(Bool.self, forKey: .enableHalation) ?? true
        halationAmount = try c.decodeIfPresent(Double.self, forKey: .halationAmount) ?? 1.0
        halationScale = try c.decodeIfPresent(Double.self, forKey: .halationScale) ?? 1.0
        scatterAmount = try c.decodeIfPresent(Double.self, forKey: .scatterAmount) ?? 1.0
        enableDiffusion = try c.decodeIfPresent(Bool.self, forKey: .enableDiffusion) ?? false
        diffusionFamily = try c.decodeIfPresent(DiffusionFilterOption.self, forKey: .diffusionFamily) ?? .blackProMist
        diffusionStrength = try c.decodeIfPresent(Double.self, forKey: .diffusionStrength) ?? 0.5
        diffusionWarmth = try c.decodeIfPresent(Double.self, forKey: .diffusionWarmth) ?? 0.0
        enableDIRCouplers = try c.decodeIfPresent(Bool.self, forKey: .enableDIRCouplers) ?? true
        dirCouplersAmount = try c.decodeIfPresent(Double.self, forKey: .dirCouplersAmount) ?? 1.0

        filmFormat = try c.decodeIfPresent(FilmFormat.self, forKey: .filmFormat)
        isFormatPortrait = try c.decodeIfPresent(Bool.self, forKey: .isFormatPortrait) ?? false
        quarterTurns = try c.decodeIfPresent(Int.self, forKey: .quarterTurns) ?? 0
        contrast = try c.decodeIfPresent(Double.self, forKey: .contrast) ?? 1.0
        highlights = try c.decodeIfPresent(Double.self, forKey: .highlights) ?? 0.0
        shadows = try c.decodeIfPresent(Double.self, forKey: .shadows) ?? 0.0
        warmth = try c.decodeIfPresent(Double.self, forKey: .warmth) ?? 0.0
        tint = try c.decodeIfPresent(Double.self, forKey: .tint) ?? 0.0
        saturation = try c.decodeIfPresent(Double.self, forKey: .saturation) ?? 1.0

        edgePrintEnabled = try c.decodeIfPresent(Bool.self, forKey: .edgePrintEnabled) ?? true
        filmEdgeEnabled = try c.decodeIfPresent(Bool.self, forKey: .filmEdgeEnabled) ?? false
        filmEdgeLayout = try c.decodeIfPresent(FilmEdgeLayout.self, forKey: .filmEdgeLayout) ?? FilmEdgeLayout.newDefault(seed: 101)
        filmEdgeSelection = try c.decodeIfPresent(FilmEdgeSelection.self, forKey: .filmEdgeSelection) ?? FilmEdgeSelection()
        galleryBorder = try c.decodeIfPresent(GalleryPrintBorder.self, forKey: .galleryBorder) ?? .none
        galleryBorderWidth = try c.decodeIfPresent(Double.self, forKey: .galleryBorderWidth) ?? 0.055
        galleryPaperTone = try c.decodeIfPresent(GalleryPaperTone.self, forKey: .galleryPaperTone) ?? .autoMatch

        // Migrate legacy CoreGraphics borderStyle seamlessly
        if !c.contains(.filmEdgeEnabled), let legacy = try c.decodeIfPresent(LegacyFilmBorderStyle.self, forKey: .borderStyle) {
            switch legacy {
            case .none:
                break
            case .sprocket135:
                filmEdgeEnabled = true
                filmEdgeLayout.setFrameChoice(.film35Full)
                filmEdgeSelection.mode = .manual
                filmEdgeSelection.manualType = .invertedScan
            case .rebate120:
                filmEdgeEnabled = true
                filmEdgeLayout.setFrameChoice(.roll66)
                filmEdgeLayout.rollGate = .hasselblad
                filmEdgeSelection.mode = .manual
                filmEdgeSelection.manualType = .negativePrint
            case .printWhite:
                galleryBorder = .white
            case .printWhiteEXIF:
                galleryBorder = .whiteEXIF
            }
        }

        dateBackEnabled = try c.decodeIfPresent(Bool.self, forKey: .dateBackEnabled) ?? false
        dateBackStyleRaw = try c.decodeIfPresent(String.self, forKey: .dateBackStyleRaw) ?? "classic_7seg"
        dateBackFormatRaw = try c.decodeIfPresent(String.self, forKey: .dateBackFormatRaw) ?? "yy_mm_dd"
        dateBackToneRaw = try c.decodeIfPresent(String.self, forKey: .dateBackToneRaw) ?? "amber_592"
        dateBackCornerRaw = try c.decodeIfPresent(String.self, forKey: .dateBackCornerRaw) ?? "bottom_right"
        dateBackIntensity = try c.decodeIfPresent(Double.self, forKey: .dateBackIntensity) ?? 0.85
        flashShot = try c.decodeIfPresent(Bool.self, forKey: .flashShot) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(filmStockID, forKey: .filmStockID)
        try c.encode(printPaperID, forKey: .printPaperID)
        try c.encode(scanFilm, forKey: .scanFilm)
        try c.encode(exposureEV, forKey: .exposureEV)
        try c.encode(filmGamma, forKey: .filmGamma)
        try c.encode(monochrome, forKey: .monochrome)
        try c.encode(pushPullStops, forKey: .pushPullStops)
        try c.encode(spectralFilter, forKey: .spectralFilter)

        try c.encode(printExposureEV, forKey: .printExposureEV)
        try c.encode(yFilterShift, forKey: .yFilterShift)
        try c.encode(mFilterShift, forKey: .mFilterShift)
        try c.encode(printContrastEnabled, forKey: .printContrastEnabled)
        try c.encode(printGamma, forKey: .printGamma)
        try c.encode(preflashExposure, forKey: .preflashExposure)
        try c.encode(whiteCorrection, forKey: .whiteCorrection)
        try c.encode(blackCorrection, forKey: .blackCorrection)

        try c.encode(enableGrain, forKey: .enableGrain)
        try c.encode(grainAreaUm2, forKey: .grainAreaUm2)
        try c.encode(grainBlur, forKey: .grainBlur)
        try c.encode(enableHalation, forKey: .enableHalation)
        try c.encode(halationAmount, forKey: .halationAmount)
        try c.encode(halationScale, forKey: .halationScale)
        try c.encode(scatterAmount, forKey: .scatterAmount)
        try c.encode(enableDiffusion, forKey: .enableDiffusion)
        try c.encode(diffusionFamily, forKey: .diffusionFamily)
        try c.encode(diffusionStrength, forKey: .diffusionStrength)
        try c.encode(diffusionWarmth, forKey: .diffusionWarmth)
        try c.encode(enableDIRCouplers, forKey: .enableDIRCouplers)
        try c.encode(dirCouplersAmount, forKey: .dirCouplersAmount)

        try c.encodeIfPresent(filmFormat, forKey: .filmFormat)
        try c.encode(isFormatPortrait, forKey: .isFormatPortrait)
        try c.encode(quarterTurns, forKey: .quarterTurns)
        try c.encode(contrast, forKey: .contrast)
        try c.encode(highlights, forKey: .highlights)
        try c.encode(shadows, forKey: .shadows)
        try c.encode(warmth, forKey: .warmth)
        try c.encode(tint, forKey: .tint)
        try c.encode(saturation, forKey: .saturation)

        try c.encode(edgePrintEnabled, forKey: .edgePrintEnabled)
        try c.encode(filmEdgeEnabled, forKey: .filmEdgeEnabled)
        try c.encode(filmEdgeLayout, forKey: .filmEdgeLayout)
        try c.encode(filmEdgeSelection, forKey: .filmEdgeSelection)
        try c.encode(galleryBorder, forKey: .galleryBorder)
        try c.encode(galleryBorderWidth, forKey: .galleryBorderWidth)
        try c.encode(galleryPaperTone, forKey: .galleryPaperTone)

        try c.encode(dateBackEnabled, forKey: .dateBackEnabled)
        try c.encode(dateBackStyleRaw, forKey: .dateBackStyleRaw)
        try c.encode(dateBackFormatRaw, forKey: .dateBackFormatRaw)
        try c.encode(dateBackToneRaw, forKey: .dateBackToneRaw)
        try c.encode(dateBackCornerRaw, forKey: .dateBackCornerRaw)
        try c.encode(dateBackIntensity, forKey: .dateBackIntensity)
        try c.encode(flashShot, forKey: .flashShot)
    }
}

struct DarkroomFormula: Identifiable, Codable, Equatable {
    var id: UUID
    var name: String
    var subtitle: String
    var isBuiltIn: Bool
    var recipe: DarkroomRecipe

    static let builtIns: [DarkroomFormula] = {
        var f1 = DarkroomRecipe()
        f1.selectFilmStock("kodak_portra_400")
        f1.exposureEV = 0.35
        f1.yFilterShift = -1.0
        f1.filmEdgeEnabled = true
        f1.filmFormat = .f6x7
        f1.filmEdgeLayout.setFrameChoice(.roll67)
        f1.filmEdgeLayout.rollGate = .plain
        f1.filmEdgeSelection.mode = .manual
        f1.filmEdgeSelection.manualType = .negativePrint
        f1.galleryBorder = .whiteEXIF

        var f2 = DarkroomRecipe()
        f2.selectFilmStock("fujifilm_pro_400h")
        f2.exposureEV = 0.5
        f2.yFilterShift = 1.5
        f2.mFilterShift = 1.0
        f2.filmFormat = .f645
        f2.filmEdgeEnabled = true
        f2.filmEdgeLayout.setFrameChoice(.roll645)
        f2.filmEdgeLayout.rollGate = .plain
        f2.filmEdgeSelection.mode = .manual
        f2.filmEdgeSelection.manualType = .invertedScan

        var f3 = DarkroomRecipe()
        f3.selectFilmStock("kodak_vision3_500t")
        f3.halationAmount = 1.9
        f3.halationScale = 1.4
        f3.enableDiffusion = true
        f3.diffusionFamily = .blackProMist
        f3.diffusionStrength = 0.75
        f3.diffusionWarmth = 0.25
        f3.filmFormat = .xpan
        f3.filmEdgeEnabled = true
        f3.filmEdgeLayout.setFrameChoice(.film35Panorama)
        f3.filmEdgeLayout.sourcePerforations = .cineBH
        f3.filmEdgeLayout.scanZoom = 0.85
        f3.filmEdgeSelection.mode = .manual
        f3.filmEdgeSelection.manualType = .cinemaPrint

        var f4 = DarkroomRecipe()
        f4.selectFilmStock("kodak_portra_400")
        f4.monochrome = true
        f4.contrast = 1.22
        f4.grainAreaUm2 = 0.38
        f4.filmFormat = .f6x6
        f4.filmEdgeEnabled = true
        f4.filmEdgeLayout.setFrameChoice(.roll66)
        f4.filmEdgeLayout.rollGate = .hasselblad
        f4.filmEdgeLayout.printZoom = 0.91
        f4.filmEdgeSelection.mode = .manual
        f4.filmEdgeSelection.manualType = .negativePrint

        var f5 = DarkroomRecipe()
        f5.selectFilmStock("fujifilm_velvia_100")
        f5.scanFilm = true
        f5.saturation = 1.12
        f5.contrast = 1.08
        f5.filmFormat = .f4x5
        f5.filmEdgeEnabled = true
        f5.filmEdgeLayout.setFrameChoice(.roll69)
        f5.filmEdgeSelection.mode = .manual
        f5.filmEdgeSelection.manualType = .reversalScan
        f5.galleryBorder = .white

        var f6 = DarkroomRecipe()
        f6.selectFilmStock("kodak_gold_200")
        f6.exposureEV = 0.2
        f6.enableDiffusion = true
        f6.diffusionFamily = .cinebloom
        f6.diffusionStrength = 0.45
        f6.dateBackEnabled = true
        f6.dateBackStyleRaw = "autoboy_square"
        f6.dateBackToneRaw = "yellow_586"
        f6.filmFormat = .f135
        f6.filmEdgeEnabled = true
        f6.filmEdgeLayout.setFrameChoice(.film35Full)
        f6.filmEdgeLayout.scanZoom = 0.82
        f6.filmEdgeSelection.mode = .manual
        f6.filmEdgeSelection.manualType = .invertedScan

        return [
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "温暖人像 Portra 400", subtitle: "柔和肤色 · 6×7 放大黑边 · 铭文", isBuiltIn: true, recipe: f1),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "日系清透 Pro 400H", subtitle: "青绿高光 · 645 扫片夹白边", isBuiltIn: true, recipe: f2),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000003")!, name: "霓虹夜景 500T + 光晕", subtitle: "BH-1866 电影齿孔 · XPan", isBuiltIn: true, recipe: f3),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000004")!, name: "哈苏 6×6 银盐黑白", subtitle: "原版 V 缺口片门 · 放大黑边", isBuiltIn: true, recipe: f4),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000005")!, name: "风光正片 Velvia 100", subtitle: "反转片直扫 · 6×9 宽画幅", isBuiltIn: true, recipe: f5),
            .init(id: UUID(uuidString: "00000000-0000-0000-0000-000000000006")!, name: "街拍柔光 Gold 200", subtitle: "日期背 · 135 KS-1870 齿孔", isBuiltIn: true, recipe: f6)
        ]
    }()
}

enum FilmVisualStamp: String, CaseIterable, Codable, Identifiable {
    case pick
    case goldenHour
    case blueHour
    case neonNight
    case portrait
    case street
    case travel
    case rainy
    case filmKeep
    case moody

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pick: return "精选"
        case .goldenHour: return "黄金光"
        case .blueHour: return "蓝调"
        case .neonNight: return "霓虹"
        case .portrait: return "人像"
        case .street: return "扫街"
        case .travel: return "旅途"
        case .rainy: return "雨雾"
        case .filmKeep: return "必印"
        case .moody: return "氛围"
        }
    }

    var shortTag: String {
        switch self {
        case .pick: return "★"
        case .goldenHour: return "☀"
        case .blueHour: return "◐"
        case .neonNight: return "◈"
        case .portrait: return "◉"
        case .street: return "⊞"
        case .travel: return "✈"
        case .rainy: return "☂"
        case .filmKeep: return "✦"
        case .moody: return "☽"
        }
    }

    var symbolName: String {
        switch self {
        case .pick: return "star.fill"
        case .goldenHour: return "sun.horizon.fill"
        case .blueHour: return "moon.haze.fill"
        case .neonNight: return "sparkles"
        case .portrait: return "person.crop.circle.fill"
        case .street: return "figure.walk"
        case .travel: return "airplane"
        case .rainy: return "cloud.rain.fill"
        case .filmKeep: return "bookmark.fill"
        case .moody: return "moon.stars.fill"
        }
    }

    var hexColor: UInt32 {
        switch self {
        case .pick: return 0xFFB86C
        case .goldenHour: return 0xF6AD55
        case .blueHour: return 0x7AA2F7
        case .neonNight: return 0xF472B6
        case .portrait: return 0xE89D7A
        case .street: return 0x94A3B8
        case .travel: return 0x56D4B8
        case .rainy: return 0x67B7DC
        case .filmKeep: return 0xFF6B57
        case .moody: return 0xB794F4
        }
    }
}

enum LightTableArrangementStyle: String, CaseIterable, Identifiable {
    case neatStrips = "整齐连片"
    case naturalScatter = "自然散放"
    case groupByStock = "按胶卷分组"
    var id: String { rawValue }
}

enum LightTableSortOrder: String, CaseIterable, Identifiable {
    case newest = "最新拍摄"
    case rollOrder = "卷序正排"
    case byStock = "按胶卷归类"
    var id: String { rawValue }
}

enum FilmMoodOption: String, CaseIterable, Codable, Identifiable {
    case calm
    case joy
    case nostalgic
    case inspired
    case melancholy
    case free
    case warm
    case solitude

    var id: String { rawValue }

    var title: String {
        switch self {
        case .calm: return "宁静"
        case .joy: return "愉悦"
        case .nostalgic: return "怀旧"
        case .inspired: return "灵感"
        case .melancholy: return "微郁"
        case .free: return "自由"
        case .warm: return "心动"
        case .solitude: return "独处"
        }
    }

    var emoji: String {
        switch self {
        case .calm: return "🍃"
        case .joy: return "☀️"
        case .nostalgic: return "🎞️"
        case .inspired: return "✨"
        case .melancholy: return "🌧️"
        case .free: return "🕊️"
        case .warm: return "🧡"
        case .solitude: return "🌙"
        }
    }

    var symbolName: String {
        switch self {
        case .calm: return "leaf.fill"
        case .joy: return "sun.max.fill"
        case .nostalgic: return "film"
        case .inspired: return "sparkles"
        case .melancholy: return "cloud.rain.fill"
        case .free: return "wind"
        case .warm: return "heart.fill"
        case .solitude: return "moon.fill"
        }
    }

    var hexColor: UInt32 {
        switch self {
        case .calm: return 0x4CBEB1
        case .joy: return 0xFFBE4F
        case .nostalgic: return 0xD89B62
        case .inspired: return 0xFFDA6B
        case .melancholy: return 0x7BA2D6
        case .free: return 0x6FD4C8
        case .warm: return 0xFD643F
        case .solitude: return 0xA895E6
        }
    }
}

enum FilmWeatherOption: String, CaseIterable, Codable, Identifiable {
    case sunny
    case cloudy
    case overcast
    case rainy
    case golden
    case night
    case foggy
    case snowy

    var id: String { rawValue }

    var title: String {
        switch self {
        case .sunny: return "晴朗"
        case .cloudy: return "多云"
        case .overcast: return "阴天"
        case .rainy: return "微雨"
        case .golden: return "落日"
        case .night: return "夜色"
        case .foggy: return "薄雾"
        case .snowy: return "雪落"
        }
    }

    var symbolName: String {
        switch self {
        case .sunny: return "sun.max.fill"
        case .cloudy: return "cloud.sun.fill"
        case .overcast: return "cloud.fill"
        case .rainy: return "cloud.rain.fill"
        case .golden: return "sun.horizon.fill"
        case .night: return "moon.stars.fill"
        case .foggy: return "cloud.fog.fill"
        case .snowy: return "snowflake"
        }
    }

    var hexColor: UInt32 {
        switch self {
        case .sunny: return 0xFFBE4F
        case .cloudy: return 0xC8D2DC
        case .overcast: return 0x94A3B8
        case .rainy: return 0x67B7DC
        case .golden: return 0xFD643F
        case .night: return 0x8E9AF0
        case .foggy: return 0xB8C5CE
        case .snowy: return 0xDCEBFF
        }
    }
}

struct DarkroomPhotoItem: Identifiable, Codable, Equatable {
    var id: UUID
    var createdAt: Date
    var source: String // "camera" | "import"
    var originalFilename: String
    var developedFilename: String
    var recipe: DarkroomRecipe
    var exifSummary: String
    var tableX: Double
    var tableY: Double
    var tableRotation: Double
    var placedByHand: Bool?
    // Absent on files developed before the automatic easel margin was trimmed.
    var trimmedPrint: Bool?
    var frameNumber: Int?
    // Archive numbering survives roll changes. Film markings follow the back
    // at release, even if the user changes stocks before development finishes.
    var exposedBack: FilmBack?
    var edgeFrame: Int? { exposedBack?.frame ?? frameNumber }
    var telemetry: MeteringTelemetry?
    var note: String?
    var stamps: [String]?
    var customEmoji: String?
    var mood: String?
    var weather: String?
    var locationName: String?

    var isPick: Bool { stamps?.contains(FilmVisualStamp.pick.rawValue) == true }

    var hasJournalEntry: Bool {
        (note?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ||
        (mood?.isEmpty == false) ||
        (weather?.isEmpty == false) ||
        (locationName?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false) ||
        (customEmoji?.isEmpty == false) ||
        (stamps?.isEmpty == false)
    }

    var resolvedMood: FilmMoodOption? {
        mood.flatMap { FilmMoodOption(rawValue: $0) }
    }

    var resolvedWeather: FilmWeatherOption? {
        weather.flatMap { FilmWeatherOption(rawValue: $0) }
    }

    mutating func togglePick() {
        var values = stamps ?? []
        let pick = FilmVisualStamp.pick.rawValue
        if isPick { values.removeAll { $0 == pick } }
        else { values.append(pick) }
        stamps = values.isEmpty ? nil : values
    }

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        source: String,
        originalFilename: String,
        developedFilename: String,
        recipe: DarkroomRecipe,
        exifSummary: String,
        tableX: Double = 0.5,
        tableY: Double = 0.5,
        tableRotation: Double = 0.0,
        telemetry: MeteringTelemetry? = nil,
        note: String? = nil,
        stamps: [String]? = nil,
        customEmoji: String? = nil,
        mood: String? = nil,
        weather: String? = nil,
        locationName: String? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.source = source
        self.originalFilename = originalFilename
        self.developedFilename = developedFilename
        self.recipe = recipe
        self.exifSummary = exifSummary
        self.tableX = tableX
        self.tableY = tableY
        self.tableRotation = tableRotation
        self.telemetry = telemetry
        self.note = note
        self.stamps = stamps
        self.customEmoji = customEmoji
        self.mood = mood
        self.weather = weather
        self.locationName = locationName
    }
}
