import Foundation
import CoreGraphics
import CoreImage
import ImageIO
#if os(iOS)
import UIKit
import Photos
import UniformTypeIdentifiers
#endif

enum SpektraFilmCategory: String, CaseIterable, Identifiable {
    case colorNegative = "彩色负片"
    case cinema = "电影卷"
    case slide = "反转片"

    var id: String { rawValue }
}

struct SpektraFilmOption: Identifiable, Equatable {
    let stockID: String
    let code: String
    let title: String
    let subtitle: String
    let category: SpektraFilmCategory
    let isPositive: Bool
    let latitudeProfile: FilmLatitudeProfile

    var id: String { stockID }

    var processBadge: String {
        if stockID == "kodak_kodachrome_64" { return "K-14 经典正片" }
        switch category {
        case .slide: return "E-6 反转片"
        case .cinema: return "ECN-2 电影卷"
        case .colorNegative: return "C-41 彩负"
        }
    }

    var reciprocityProfile: FilmReciprocityProfile {
        FilmReciprocityProfile.recommended(forStockID: stockID)
    }

    var meteringTip: String {
        if isPositive {
            return "严格保护高光，建议按亮部测光"
        }
        if category == .cinema && latitudeProfile.nativeKelvin <= 3500 {
            return "3200K 灯光平衡，日光拍摄可加 85B"
        }
        return "宽容度充裕，暗部宁过勿欠 +0.3~0.7 EV"
    }

    static let all: [SpektraFilmOption] = [
        // 彩色负片
        .init(stockID: "kodak_portra_400", code: "K·P400", title: "Portra 400", subtitle: "细腻肤色 · 柔和宽容度", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 400, nativeKelvin: 5500, shadowZoneMin: 1.0, highlightZoneMax: 9.8, recommendedBiasEV: 0.5)),
        .init(stockID: "kodak_portra_160", code: "K·P160", title: "Portra 160", subtitle: "低颗粒 · 人像静物", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 160, nativeKelvin: 5500, shadowZoneMin: 1.3, highlightZoneMax: 9.5, recommendedBiasEV: 0.3)),
        .init(stockID: "kodak_portra_800", code: "K·P800", title: "Portra 800", subtitle: "弱光利器 · 暖润暗部", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 800, nativeKelvin: 5500, shadowZoneMin: 1.0, highlightZoneMax: 9.6, recommendedBiasEV: 0.3)),
        .init(stockID: "kodak_portra_800_push1", code: "K·P800+1", title: "Portra 800 +1", subtitle: "迫冲 1 档 · 浓郁反差", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 1600, nativeKelvin: 5500, shadowZoneMin: 1.5, highlightZoneMax: 9.2, recommendedBiasEV: 0.0)),
        .init(stockID: "kodak_gold_200", code: "K·G200", title: "Gold 200", subtitle: "暖金怀旧 · 日光经典", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 200, nativeKelvin: 5500, shadowZoneMin: 1.6, highlightZoneMax: 9.2, recommendedBiasEV: 0.3)),
        .init(stockID: "kodak_ultramax_400", code: "K·U400", title: "Ultramax 400", subtitle: "明快通透 · 日常街拍", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 400, nativeKelvin: 5500, shadowZoneMin: 1.8, highlightZoneMax: 9.2, recommendedBiasEV: 0.3)),
        .init(stockID: "kodak_ektar_100", code: "K·EK100", title: "Ektar 100", subtitle: "极细颗粒 · 高饱和风光", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 1.8, highlightZoneMax: 9.0, recommendedBiasEV: 0.0)),
        .init(stockID: "fujifilm_pro_400h", code: "F·400H", title: "Pro 400H", subtitle: "清透青绿 · 日系柔光", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 400, nativeKelvin: 5500, shadowZoneMin: 1.0, highlightZoneMax: 9.7, recommendedBiasEV: 0.7)),
        .init(stockID: "fujifilm_c200", code: "F·C200", title: "Fujicolor C200", subtitle: "自然偏冷 · 清新纪实", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 200, nativeKelvin: 5500, shadowZoneMin: 1.6, highlightZoneMax: 9.1, recommendedBiasEV: 0.3)),
        .init(stockID: "fujifilm_xtra_400", code: "F·X400", title: "Superia X-TRA 400", subtitle: "微品红暗部 · 街头胶片感", category: .colorNegative, isPositive: false,
              latitudeProfile: .init(nativeISO: 400, nativeKelvin: 5500, shadowZoneMin: 1.5, highlightZoneMax: 9.3, recommendedBiasEV: 0.3)),
        // 电影卷
        .init(stockID: "kodak_vision3_50d", code: "K·5203", title: "Vision3 50D", subtitle: "日光电影卷 · 极细腻层次", category: .cinema, isPositive: false,
              latitudeProfile: .init(nativeISO: 50, nativeKelvin: 5500, shadowZoneMin: 0.7, highlightZoneMax: 10.0, recommendedBiasEV: 0.0)),
        .init(stockID: "kodak_vision3_250d", code: "K·5207", title: "Vision3 250D", subtitle: "通用日光 · 电影宽容度", category: .cinema, isPositive: false,
              latitudeProfile: .init(nativeISO: 250, nativeKelvin: 5500, shadowZoneMin: 0.6, highlightZoneMax: 10.0, recommendedBiasEV: 0.0)),
        .init(stockID: "kodak_vision3_200t", code: "K·5213", title: "Vision3 200T", subtitle: "灯光平衡 · 冷静青蓝调", category: .cinema, isPositive: false,
              latitudeProfile: .init(nativeISO: 200, nativeKelvin: 3200, shadowZoneMin: 0.6, highlightZoneMax: 10.0, recommendedBiasEV: 0.0)),
        .init(stockID: "kodak_vision3_500t", code: "K·5219", title: "Vision3 500T", subtitle: "夜景灯光 · 标志性红光晕", category: .cinema, isPositive: false,
              latitudeProfile: .init(nativeISO: 500, nativeKelvin: 3200, shadowZoneMin: 0.5, highlightZoneMax: 10.0, recommendedBiasEV: 0.0)),
        // 反转片
        .init(stockID: "fujifilm_provia_100f", code: "F·RDPIII", title: "Provia 100F", subtitle: "中性忠实 · 专业正片", category: .slide, isPositive: true,
              latitudeProfile: .init(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 2.2, highlightZoneMax: 8.2, recommendedBiasEV: 0.0)),
        .init(stockID: "fujifilm_velvia_100", code: "F·RVP100", title: "Velvia 100", subtitle: "浓艳高反差 · 风光传奇", category: .slide, isPositive: true,
              latitudeProfile: .init(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 2.5, highlightZoneMax: 7.7, recommendedBiasEV: -0.3)),
        .init(stockID: "kodak_ektachrome_100", code: "K·E100", title: "Ektachrome E100", subtitle: "清冽通透 · 现代正片", category: .slide, isPositive: true,
              latitudeProfile: .init(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 2.3, highlightZoneMax: 8.0, recommendedBiasEV: 0.0)),
        .init(stockID: "kodak_kodachrome_64", code: "K·K64", title: "Kodachrome 64", subtitle: "传奇正片 · 浓郁琥珀影调", category: .slide, isPositive: true,
              latitudeProfile: .init(nativeISO: 64, nativeKelvin: 5500, shadowZoneMin: 2.4, highlightZoneMax: 7.8, recommendedBiasEV: -0.3))
    ]

    static let quickPicks: [SpektraFilmOption] = [
        find("kodak_portra_400"),
        find("kodak_gold_200"),
        find("fujifilm_pro_400h"),
        find("kodak_ektar_100"),
        find("kodak_vision3_500t"),
        find("fujifilm_velvia_100"),
        find("kodak_kodachrome_64")
    ]

    static func find(_ id: String) -> SpektraFilmOption {
        all.first { $0.stockID == id } ?? all[0]
    }
}

#if os(iOS)
struct DevelopingShot: Identifiable, Equatable {
    let id: UUID
    let frameNumber: Int
    let stockTitle: String
    var isDeveloped: Bool
    var negativePreview: UIImage?
    var positivePreview: UIImage?

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.isDeveloped == rhs.isDeveloped &&
        lhs.negativePreview === rhs.negativePreview && lhs.positivePreview === rhs.positivePreview
    }
}
#endif

@MainActor
final class SpektraFilmEngine: ObservableObject {
    @Published var activeCameraRecipe: DarkroomRecipe = {
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f135
        recipe.isFormatPortrait = true
        recipe.filmEdgeEnabled = true
        recipe.syncFilmEdgeToFormat()
        recipe.filmEdgeLayout.rollGate = .plain
        return recipe
    }()
    @Published var activeMeterHandoff: MeteringTelemetry? = nil
    @Published var isEngineReady: Bool = false
    @Published var isDeveloping: Bool = false
    @Published private(set) var pendingDevelopCount: Int = 0
    @Published var lastQueueNotice: String? = nil
    #if os(iOS)
    @Published var activeDevelopingShot: DevelopingShot? = nil
    #endif
    @Published var lastDevelopDuration: Double? = nil
    @Published var lastError: String? = nil

    private var resources: FilmRenderResources?
    private var prewarmTask: Task<Void, Never>?
    private var developQueueTail: Task<Void, Never>?
    private var clearDevelopingTask: Task<Void, Never>?
    private var memoryWarningObserver: NSObjectProtocol?

    init() {
        #if os(iOS)
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            PhotoColorBridge.clearCaches()
            Task { @MainActor in
                if let res = self?.resources {
                    await res.releaseWorkingCachesIfLoaded()
                }
            }
        }
        #endif
    }

    deinit {
        if let obs = memoryWarningObserver {
            NotificationCenter.default.removeObserver(obs)
        }
    }

    var selectedOption: SpektraFilmOption {
        SpektraFilmOption.find(activeCameraRecipe.filmStockID)
    }

    func prewarm() {
        guard !isEngineReady, prewarmTask == nil else { return }
        prewarmTask = Task.detached(priority: .background) { [weak self] in
            // Delay slightly so tab transition & live viewfinder settle with zero contention.
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self = self, !Task.isCancelled else { return }
            do {
                let res = try await self.ensureResources()
                _ = try await res.load()
                await MainActor.run {
                    self.isEngineReady = true
                    self.lastError = nil
                    self.prewarmTask = nil
                }
            } catch {
                await MainActor.run {
                    self.lastError = "光谱引擎初始化失败：\(error.localizedDescription)"
                    self.prewarmTask = nil
                }
            }
        }
    }

    private func ensureResources() throws -> FilmRenderResources {
        if let existing = resources { return existing }
        guard let url = Bundle.main.url(forResource: "ModelData", withExtension: nil) else {
            throw NSError(
                domain: "SpektraFilmEngine",
                code: -1,
                userInfo: [NSLocalizedDescriptionKey: "未在 App 资源包中找到 ModelData 光谱数据目录"]
            )
        }
        let created = FilmRenderResources(directory: url)
        resources = created
        return created
    }

    #if os(iOS)
    func develop(
        sourceImage: UIImage,
        recipe: DarkroomRecipe,
        captureDate: Date = Date(),
        exifLine: String = "",
        frameNumber: Int = 1,
        edgeFrame: Int? = nil,
        maxLongEdge: CGFloat = 2200,
        trackDevelopingState: Bool = true
    ) async throws -> (image: UIImage, duration: Double) {
        if trackDevelopingState {
            isDeveloping = true
            lastError = nil
        }
        let started = ProcessInfo.processInfo.systemUptime
        defer {
            if trackDevelopingState { isDeveloping = false }
        }

        // 1) Normalize orientation, apply quarter turns, format crop (exact gate ratio when GPU edge is enabled)
        let edgeLayoutForCrop: FilmEdgeLayout? = recipe.filmEdgeEnabled ? recipe.filmEdgeLayout : nil
        let targetAspect: Double?
        let innerMaxLongEdge: CGFloat
        if let edgeLayout = edgeLayoutForCrop {
            let gateRatio = Double(edgeLayout.gateSize.width / max(edgeLayout.gateSize.height, 0.001))
            let portrait = !edgeLayout.isSquare && recipe.isFormatPortrait
            targetAspect = portrait ? (1.0 / gateRatio) : gateRatio
            innerMaxLongEdge = min(maxLongEdge, maxLongEdge * 0.86)
        } else {
            targetAspect = recipe.filmFormat?.aspectRatio(isPortrait: recipe.isFormatPortrait)
            innerMaxLongEdge = maxLongEdge
        }
        guard let croppedCG = Self.normalizeCropAndResize(
            sourceImage,
            aspectRatio: targetAspect,
            quarterTurns: recipe.quarterTurns,
            maxLongEdge: innerMaxLongEdge
        ) else {
            throw NSError(
                domain: "SpektraFilmEngine",
                code: -2,
                userInfo: [NSLocalizedDescriptionKey: "无法处理图像数据"]
            )
        }

        // 2) Optional 35mm direct Xenon flash optical falloff + source warmth/tint/saturation pre-grade
        let flashGradedCG = recipe.flashShot
            ? (Self.applyDirectFilmFlashOpticalPreGrade(cgImage: croppedCG) ?? croppedCG)
            : croppedCG
        let effectiveWarmth = max(-1.5, min(1.5, recipe.warmth + recipe.spectralFilter.warmthDelta))
        let pregradedCG = Self.applySourcePreGrade(
            cgImage: flashGradedCG,
            warmth: effectiveWarmth,
            tint: recipe.tint,
            saturation: recipe.saturation
        ) ?? flashGradedCG

        let res = try ensureResources()
        let (model, gpu) = try await res.load()
        isEngineReady = true

        // 3) Build full physical EditRecipe mapping every SpektraLab darkroom control
        var edit = EditRecipe()
        if let stock = FilmStock.all.first(where: { $0.id == recipe.filmStockID }) {
            edit.selectFilm(stock)
        }
        edit.printID = recipe.printPaperID
        edit.scanFilm = recipe.scanFilm

        // Push / Pull physical emulsion response
        let pp = max(-1, min(2, recipe.pushPullStops))
        let gammaPushDelta: Double = pp > 0 ? (0.08 * Double(pp)) : (pp < 0 ? -0.06 : 0.0)
        let grainPushScale: Double = pp > 0 ? (1.0 + 0.16 * Double(pp)) : (pp < 0 ? 0.88 : 1.0)

        edit.numbers["camera.film_format_mm"] = recipe.effectiveFilmMM
        edit.numbers["camera.exposure_compensation_ev"] = recipe.exposureEV
        edit.flags["camera.auto_exposure"] = false
        edit.flags["enlarger.print_exposure_compensation"] = false
        let flashGammaDelta: Double = recipe.flashShot ? 0.02 : 0.0
        edit.numbers["film_render.density_curve_gamma"] = max(0.2, min(2.5, recipe.filmGamma + gammaPushDelta + flashGammaDelta))

        // Enlarger
        edit.numbers["enlarger.print_exposure"] = pow(2.0, recipe.printExposureEV)
        edit.numbers["enlarger.y_filter_shift"] = recipe.yFilterShift
        edit.numbers["enlarger.m_filter_shift"] = recipe.mFilterShift
        edit.numbers["enlarger.preflash_exposure"] = max(0.0, min(0.3, recipe.preflashExposure))
        edit.flags["print_render.density_curves_morph.active"] = recipe.printContrastEnabled
        edit.numbers["print_render.density_curves_morph.gamma_factor"] = max(0.3, min(2.5, recipe.printGamma))
        edit.flags["scanner.white_correction"] = recipe.whiteCorrection
        edit.flags["scanner.black_correction"] = recipe.blackCorrection

        // Grain (scales naturally by stock native ISO & format when near default)
        let isDefaultGrain = abs(recipe.grainAreaUm2 - 0.45) < 0.015
            || abs(recipe.grainAreaUm2 - 0.28) < 0.015
            || abs(recipe.grainAreaUm2 - 0.22) < 0.015
        let is135 = recipe.effectiveFilmMM <= 40.0
        let baseGrain: Double
        if isDefaultGrain {
            let nativeISO = SpektraFilmOption.find(recipe.filmStockID).latitudeProfile.nativeISO
            if is135 {
                if nativeISO <= 100 { baseGrain = 0.32 }
                else if nativeISO <= 200 { baseGrain = 0.46 }
                else if nativeISO <= 400 { baseGrain = 0.62 }
                else { baseGrain = 0.88 }
            } else {
                if nativeISO <= 100 { baseGrain = 0.20 }
                else if nativeISO <= 200 { baseGrain = 0.28 }
                else if nativeISO <= 400 { baseGrain = 0.38 }
                else { baseGrain = 0.56 }
            }
        } else {
            baseGrain = recipe.grainAreaUm2
        }
        let isDefaultBlur = abs(recipe.grainBlur - 0.48) < 0.015 || abs(recipe.grainBlur - 0.62) < 0.015
        let effectiveGrainBlur = isDefaultBlur ? (is135 ? 0.54 : 0.61) : recipe.grainBlur
        edit.flags["film_render.grain.active"] = recipe.enableGrain
        edit.numbers["film_render.grain.particle_area_um2"] = max(0.02, min(2.0, baseGrain * grainPushScale))
        edit.numbers["film_render.grain.blur"] = max(0.0, min(3.0, effectiveGrainBlur))
        if recipe.enableGrain {
            edit.numbers["film_render.grain.blur_dye_clouds_um"] = is135 ? 1.48 : 1.30
        }

        // Halation & scatter (multi-octave exponential optical PSF with chromatic dispersion & format scaling)
        edit.flags["film_render.halation.active"] = recipe.enableHalation
        edit.numbers["film_render.halation.halation_amount"] = max(0.0, min(4.0, recipe.halationAmount))
        edit.numbers["film_render.halation.halation_spatial_scale"] = max(0.1, min(3.5, recipe.halationScale))
        edit.numbers["film_render.halation.scatter_amount"] = max(0.0, min(3.0, recipe.scatterAmount))
        if recipe.enableHalation {
            let formatScale = max(1.0, recipe.effectiveFilmMM / 36.0)
            switch recipe.filmStockID {
            case "kodak_vision3_500t":
                // Authentic remjet-removed Vision3 500T (CineStill 800T style) multi-octave red halation
                edit.numbers["film_render.halation.scatter_amount"] = max(0.35, min(3.0, recipe.scatterAmount))
                edit.numbers["film_render.halation.halation_strength[0]"] = 0.58
                edit.numbers["film_render.halation.halation_strength[1]"] = 0.13
                edit.numbers["film_render.halation.halation_strength[2]"] = 0.015
                edit.numbers["film_render.halation.halation_first_sigma_um[0]"] = 130.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[1]"] = 72.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[2]"] = 38.0 * formatScale
                edit.numbers["film_render.halation.halation_n_bounces"] = 4.0
                edit.numbers["film_render.halation.halation_bounce_decay"] = 0.60
                edit.numbers["film_render.halation.boost_ev"] = 2.1
                edit.numbers["film_render.halation.boost_range"] = 0.62
                edit.numbers["film_render.halation.protect_ev"] = 0.85
            case "kodak_vision3_200t":
                edit.numbers["film_render.halation.halation_strength[0]"] = 0.28
                edit.numbers["film_render.halation.halation_strength[1]"] = 0.06
                edit.numbers["film_render.halation.halation_strength[2]"] = 0.008
                edit.numbers["film_render.halation.halation_first_sigma_um[0]"] = 110.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[1]"] = 65.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[2]"] = 36.0 * formatScale
                edit.numbers["film_render.halation.halation_n_bounces"] = 4.0
                edit.numbers["film_render.halation.halation_bounce_decay"] = 0.56
                edit.numbers["film_render.halation.boost_ev"] = 1.45
                edit.numbers["film_render.halation.boost_range"] = 0.58
                edit.numbers["film_render.halation.protect_ev"] = 1.1
            case "kodak_gold_200", "kodak_ultramax_400", "fujifilm_c200", "fujifilm_xtra_400",
                 "kodak_portra_800", "kodak_portra_800_push1":
                edit.numbers["film_render.halation.halation_strength[0]"] = 0.14
                edit.numbers["film_render.halation.halation_strength[1]"] = 0.035
                edit.numbers["film_render.halation.halation_strength[2]"] = 0.0
                edit.numbers["film_render.halation.halation_first_sigma_um[0]"] = 95.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[1]"] = 58.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[2]"] = 34.0 * formatScale
                edit.numbers["film_render.halation.halation_n_bounces"] = 3.0
                edit.numbers["film_render.halation.halation_bounce_decay"] = 0.52
                edit.numbers["film_render.halation.boost_ev"] = 0.95
                edit.numbers["film_render.halation.boost_range"] = 0.55
                edit.numbers["film_render.halation.protect_ev"] = 1.35
            default:
                edit.numbers["film_render.halation.halation_first_sigma_um[0]"] = 75.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[1]"] = 52.0 * formatScale
                edit.numbers["film_render.halation.halation_first_sigma_um[2]"] = 32.0 * formatScale
                edit.numbers["film_render.halation.halation_n_bounces"] = 3.0
                edit.numbers["film_render.halation.halation_bounce_decay"] = 0.48
                edit.numbers["film_render.halation.boost_ev"] = 0.65
                edit.numbers["film_render.halation.boost_range"] = 0.55
                edit.numbers["film_render.halation.protect_ev"] = 1.45
            }
            if recipe.flashShot {
                let currentAmt = edit.numbers["film_render.halation.halation_amount"] ?? recipe.halationAmount
                edit.numbers["film_render.halation.halation_amount"] = min(4.0, currentAmt * 1.15)
                let currentProtect = edit.numbers["film_render.halation.protect_ev"] ?? 1.45
                edit.numbers["film_render.halation.protect_ev"] = currentProtect + 0.15
            }
        }

        // Diffusion filter
        edit.flags["camera.diffusion_filter.active"] = recipe.enableDiffusion
        edit.choices["camera.diffusion_filter.filter_family"] = recipe.diffusionFamily.rawValue
        edit.numbers["camera.diffusion_filter.strength"] = max(0.0, min(2.0, recipe.diffusionStrength))
        edit.numbers["camera.diffusion_filter.halo_warmth"] = max(-1.0, min(1.0, recipe.diffusionWarmth))

        // DIR couplers
        edit.flags["film_render.dir_couplers.active"] = recipe.enableDIRCouplers
        edit.numbers["film_render.dir_couplers.amount"] = max(0.0, min(3.0, recipe.dirCouplersAmount))

        // Tone
        let flashContrastScale = recipe.flashShot ? 1.02 : 1.0
        edit.tone.contrast = max(0.4, min(2.0, recipe.contrast * flashContrastScale))
        edit.tone.highlights = max(-1.0, min(1.0, recipe.highlights))
        edit.tone.shadows = max(-1.0, min(1.0, recipe.shadows))
        edit.tone.monochrome = recipe.monochrome
        edit.monochromeGrain = recipe.monochrome

        // 4) Authentic SpektraLab GPU photochemical film edge configuration
        var edgeGeometry: FilmEdgeGeometry? = nil
        if recipe.filmEdgeEnabled {
            edit.filmEdgeLayout = recipe.filmEdgeLayout
            edit.filmEdgeSelection = recipe.filmEdgeSelection
            let edgeType = edit.resolvedFilmEdgeType
            // Enforce optical route compatibility (mirrors upstream FilmEdgeRenderer.materialRecipe)
            switch edgeType {
            case .negativePrint, .invertedScan:
                edit.scanFilm = false
                if FilmStock.prints.first(where: { $0.id == edit.printID })?.support == "film" {
                    edit.printID = "fujifilm_crystal_archive_typeii"
                }
            case .cinemaPrint:
                edit.scanFilm = false
                if FilmStock.prints.first(where: { $0.id == edit.printID })?.support != "film" {
                    edit.printID = "kodak_2383"
                }
            case .reversalScan, .negativeScan:
                edit.scanFilm = true
            }

            if let resolvedLayout = edit.renderedFilmEdgeLayout {
                let srcSize = CGSize(width: pregradedCG.width, height: pregradedCG.height)
                let perf = resolvedLayout.resolvedPerforation(filmID: recipe.filmStockID)
                let targetEdgeLong = max(Int(maxLongEdge.rounded()), max(pregradedCG.width, pregradedCG.height))
                if let geo = FilmEdgeGeometry(
                    imageSize: srcSize,
                    layout: resolvedLayout,
                    longEdge: targetEdgeLong,
                    perforation: perf,
                    easel: nil,
                    imprint: recipe.edgePrintEnabled ? FilmEdgePrint(
                        stock: recipe.filmStockID, frame: edgeFrame ?? frameNumber, layout: resolvedLayout,
                        positive: SpektraFilmOption.find(recipe.filmStockID).isPositive
                    ) : nil
                ) {
                    edgeGeometry = geo
                }
            }
        }

        let pipeline = try await res.pipeline(edit)
        let width = pregradedCG.width
        let height = pregradedCG.height

        // 5) Real LED Date Back spectral imprint on GPU (strip-aware when edge is active)
        var datePlan: DateBackPlan? = nil
        if recipe.dateBackEnabled {
            var db = DateBackConfig()
            db.enabled = true
            db.style = DateBackConfig.Style(rawValue: recipe.dateBackStyleRaw) ?? .classic7Seg
            db.content = DateBackConfig.ContentMode(rawValue: recipe.dateBackFormatRaw) ?? .yyMMDD
            db.ledTone = DateBackConfig.LEDTone(rawValue: recipe.dateBackToneRaw) ?? .amber592nm
            db.corner = DateBackConfig.Corner(rawValue: recipe.dateBackCornerRaw) ?? .bottomRight
            db.intensity = max(0.15, min(1.0, recipe.dateBackIntensity))
            if let geo = edgeGeometry {
                datePlan = DateBackPlan.filmStrip(
                    config: db,
                    recipe: edit,
                    geometry: geo,
                    captureDate: captureDate,
                    metadata: nil,
                    library: model,
                    filmID: recipe.filmStockID
                )
            } else {
                datePlan = DateBackPlan.imageSpace(
                    config: db,
                    recipe: edit,
                    sourceSize: CGSize(width: width, height: height),
                    captureDate: captureDate,
                    metadata: nil,
                    library: model,
                    filmID: recipe.filmStockID,
                    alreadyOriented: true
                )
            }
        }

        let activeGeo = edgeGeometry
        let outCG: CGImage = try await Task.detached(priority: .userInitiated) {
            try await RenderPrecision.withContext(sourcePrefersDeep: false, use: .output) {
                let linearPixels = try PhotoColorBridge.decode(pregradedCG)
                let seed = UInt64(frameNumber * 7919 + 42)
                if let geo = activeGeo {
                    let padded = Self.padLinearPixels(linearPixels, srcWidth: width, srcHeight: height, geometry: geo)
                    let frame = try await gpu.process(
                        padded,
                        width: geo.width,
                        height: geo.height,
                        pipeline: pipeline,
                        stochastic: true,
                        seed: seed,
                        autoExposureEV: 0.0,
                        edge: geo,
                        dateBack: datePlan
                    )
                    let encoded = try PhotoColorBridge.encode(frame.pixels, width: geo.width, height: geo.height)
                    if geo.distress.enlargerPrint {
                        return encoded.cropping(to: geo.trimmedCanvas) ?? encoded
                    }
                    return encoded
                } else {
                    let frame = try await gpu.process(
                        linearPixels,
                        width: width,
                        height: height,
                        pipeline: pipeline,
                        stochastic: true,
                        seed: seed,
                        autoExposureEV: 0.0,
                        dateBack: datePlan
                    )
                    return try PhotoColorBridge.encode(frame.pixels, width: width, height: height)
                }
            }
        }.value

        var finalImage = UIImage(cgImage: outCG)
        if recipe.monochrome {
            finalImage = Self.applyMonochrome(finalImage) ?? finalImage
        }

        // The explicit gallery option is the only source of a paper margin.
        if recipe.galleryBorder != .none {
            let opt = SpektraFilmOption.find(recipe.filmStockID)
            finalImage = FilmBorderCompositor.applyGalleryPrint(
                style: recipe.galleryBorder,
                to: finalImage,
                filmCode: opt.code,
                filmTitle: opt.title,
                formatLabel: recipe.effectiveFormatLabel,
                frameNumber: frameNumber,
                exifSummary: exifLine,
                matchCornerPaperTone: false,
                borderWidth: recipe.galleryBorderWidth,
                paperTone: recipe.galleryPaperTone
            )
        }

        let elapsed = ProcessInfo.processInfo.systemUptime - started
        lastDevelopDuration = elapsed
        await res.releaseWorkingCachesIfLoaded()
        return (finalImage, elapsed)
    }

    // MARK: - Non-Blocking Serial Background Developing Queue

    @discardableResult
    func enqueueCameraCapture(
        rawImage: UIImage,
        encodedSource: Data? = nil,
        exposedBack: FilmBack? = nil,
        recipe: DarkroomRecipe,
        captureDate: Date,
        exifSummary: String,
        telemetry: MeteringTelemetry,
        meterResult: ExposureResult,
        focalLabel: String,
        darkroomStore: DarkroomLibraryStore,
        logStore: ExposureLogStore,
        maxLongEdge: CGFloat = 2048
    ) -> Bool {
        guard pendingDevelopCount < 6 else {
            lastQueueNotice = "后台显影队列已满（6 张），请稍候"
            return false
        }
        let nextFrame = darkroomStore.reserveFrame()
        let film = SpektraFilmOption.find(recipe.filmStockID)
        let formatLabel = recipe.effectiveFormatLabel
        let shotID = UUID()
        let negThumb = Self.makeNegativePreview(from: rawImage, recipe: recipe)
        clearDevelopingTask?.cancel()
        activeDevelopingShot = DevelopingShot(
            id: shotID,
            frameNumber: nextFrame,
            stockTitle: film.title,
            isDeveloped: false,
            negativePreview: negThumb,
            positivePreview: nil
        )
        pendingDevelopCount += 1
        let previous = developQueueTail
        developQueueTail = Task { @MainActor [weak self] in
            if let previous { await previous.value }
            guard let self else { return }
            defer {
                self.pendingDevelopCount = max(0, self.pendingDevelopCount - 1)
            }
            do {
                let out = try await self.develop(
                    sourceImage: rawImage,
                    recipe: recipe,
                    captureDate: captureDate,
                    exifLine: exifSummary,
                    frameNumber: nextFrame,
                    edgeFrame: exposedBack?.frame,
                    maxLongEdge: maxLongEdge,
                    trackDevelopingState: true
                )
                let highlights = await BenchRenderer.shared.highlightMap(from: encodedSource)
                darkroomStore.addPhoto(
                    originalImage: rawImage, highlights: highlights,
                    developedImage: out.image,
                    recipe: recipe,
                    exifSummary: exifSummary,
                    source: "camera",
                    frameNumber: nextFrame,
                    exposedBack: exposedBack,
                    telemetry: telemetry
                )
                let posThumb = Self.makeMiniThumb(from: out.image, maxEdge: 260)
                if self.activeDevelopingShot?.id == shotID {
                    self.activeDevelopingShot?.positivePreview = posThumb
                    self.activeDevelopingShot?.isDeveloped = true
                    self.clearDevelopingTask?.cancel()
                    self.clearDevelopingTask = Task { @MainActor [weak self] in
                        try? await Task.sleep(for: .milliseconds(2800))
                        guard !Task.isCancelled else { return }
                        if self?.activeDevelopingShot?.id == shotID {
                            self?.activeDevelopingShot = nil
                        }
                    }
                }
                let save = await self.saveToPhotoLibrary(
                    image: out.image,
                    filmName: film.title,
                    formatLabel: formatLabel
                )
                logStore.addEntry(
                    result: meterResult,
                    metering: .matrix,
                    kelvin: telemetry.kelvin,
                    tintLabel: telemetry.tintLabel,
                    focal: focalLabel,
                    zoneDelta: telemetry.spotDeltaEV,
                    thumbnailJPEG: out.image.jpegData(compressionQuality: 0.72),
                    filmFormat: formatLabel,
                    filmStock: film.code
                )
                self.lastQueueNotice = save.saved
                    ? "#\(nextFrame) 已存相册与暗房"
                    : "#\(nextFrame) 已存入暗房"
            } catch {
                if self.activeDevelopingShot?.id == shotID {
                    self.activeDevelopingShot = nil
                }
                self.lastError = "显影失败：\(error.localizedDescription)"
                self.lastQueueNotice = "显影失败：\(error.localizedDescription)"
            }
        }
        return true
    }

    nonisolated private static func makeMiniThumb(from image: UIImage, maxEdge: CGFloat) -> UIImage {
        let size = image.size
        let long = max(size.width, size.height)
        guard long > maxEdge, long > 0 else { return image }
        let scale = maxEdge / long
        let target = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: target, format: fmt).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Generates an instant orange-masked negative preview for the developing emergence tray.
    nonisolated static func makeNegativePreview(from rawImage: UIImage, recipe: DarkroomRecipe) -> UIImage? {
        let stockID = recipe.filmStockID
        let aspect: Double?
        if recipe.filmEdgeEnabled {
            let layout = recipe.filmEdgeLayout
            let ratio = Double(layout.gateSize.width / max(1, layout.gateSize.height))
            aspect = !layout.isSquare && recipe.isFormatPortrait ? 1 / ratio : ratio
        } else {
            aspect = recipe.filmFormat?.aspectRatio(isPortrait: recipe.isFormatPortrait)
        }
        guard let cg = normalizeCropAndResize(rawImage, aspectRatio: aspect,
            quarterTurns: recipe.quarterTurns, maxLongEdge: 260) else { return nil }
        var ci = CIImage(cgImage: cg)
        if let invert = CIFilter(name: "CIColorInvert") {
            invert.setValue(ci, forKey: kCIInputImageKey)
            if let out = invert.outputImage { ci = out }
        }
        let isPositive = SpektraFilmOption.find(stockID).isPositive
        if recipe.monochrome {
            ci = ci.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0])
        } else if !isPositive, let matrix = CIFilter(name: "CIColorMatrix") {
            matrix.setValue(ci, forKey: kCIInputImageKey)
            matrix.setValue(CIVector(x: 0.92, y: 0, z: 0, w: 0), forKey: "inputRVector")
            matrix.setValue(CIVector(x: 0, y: 0.68, z: 0, w: 0), forKey: "inputGVector")
            matrix.setValue(CIVector(x: 0, y: 0, z: 0.44, w: 0), forKey: "inputBVector")
            matrix.setValue(CIVector(x: 0.08, y: 0.03, z: 0.01, w: 0), forKey: "inputBiasVector")
            if let out = matrix.outputImage { ci = out }
        }
        guard let outCG = pregradeContext.createCGImage(ci, from: ci.extent) else { return UIImage(cgImage: cg) }
        return UIImage(cgImage: outCG)
    }

    /// Bilinearly maps the cropped source photograph into the physical film-strip coordinate canvas
    /// (mirrors upstream `SpektraCam/Rendering/FilmEdgeRenderer.padded`).
    nonisolated static func padLinearPixels(
        _ src: [SIMD4<Float>],
        srcWidth: Int,
        srcHeight: Int,
        geometry: FilmEdgeGeometry
    ) -> [SIMD4<Float>] {
        let outW = geometry.width
        let outH = geometry.height
        let supX = geometry.supportHalf.x
        let supY = geometry.supportHalf.y
        let fullW = Double(srcWidth)
        let fullH = Double(srcHeight)
        let maxX = max(0, srcWidth - 1)
        let maxY = max(0, srcHeight - 1)
        let bands = max(1, min(outH / 32, ProcessInfo.processInfo.activeProcessorCount * 4))

        var out = [SIMD4<Float>](repeating: .zero, count: outW * outH)
        src.withUnsafeBufferPointer { srcBuf in
            guard let rawSrc = srcBuf.baseAddress else { return }
            nonisolated(unsafe) let srcPtr = rawSrc
            out.withUnsafeMutableBufferPointer { dstBuf in
                guard let rawDst = dstBuf.baseAddress else { return }
                nonisolated(unsafe) let dstPtr = rawDst
                DispatchQueue.concurrentPerform(iterations: bands) { band in
                    let yStart = band * outH / bands
                    let yEnd = (band + 1) * outH / bands
                    for y in yStart..<yEnd {
                        let rowOffset = y * outW
                        for x in 0..<outW {
                            let (fx, fy) = geometry.film(Double(x) + 0.5, Double(y) + 0.5)
                            let sx = min(max((fx + supX) / (2.0 * supX) * fullW - 0.5, 0.0), Double(maxX))
                            let sy = min(max((fy + supY) / (2.0 * supY) * fullH - 0.5, 0.0), Double(maxY))
                            let x0 = Int(sx)
                            let x1 = min(x0 + 1, maxX)
                            let y0 = Int(sy)
                            let y1 = min(y0 + 1, maxY)
                            let fx0 = Float(sx - Double(x0))
                            let fy0 = Float(sy - Double(y0))
                            let a = srcPtr[y0 * srcWidth + x0] * (1 - fx0) + srcPtr[y0 * srcWidth + x1] * fx0
                            let b = srcPtr[y1 * srcWidth + x0] * (1 - fx0) + srcPtr[y1 * srcWidth + x1] * fx0
                            dstPtr[rowOffset + x] = a * (1 - fy0) + b * fy0
                        }
                    }
                }
            }
        }
        return out
    }

    func saveToPhotoLibrary(
        image: UIImage,
        aperture: Double? = nil,
        shutterSeconds: Double? = nil,
        iso: Int? = nil,
        filmName: String,
        formatLabel: String
    ) async -> (saved: Bool, message: String?) {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            return (false, "未授予相册写入权限，请在系统设置中开启")
        }
        guard let cgImage = image.cgImage,
              let jpegData = Self.encodeJPEGWithEXIF(
                cgImage: cgImage,
                aperture: aperture,
                shutterSeconds: shutterSeconds,
                iso: iso,
                filmName: filmName,
                formatLabel: formatLabel
              ) ?? image.jpegData(compressionQuality: 0.94) else {
            return (false, "成片编码失败")
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                let request = PHAssetCreationRequest.forAsset()
                request.addResource(with: .photo, data: jpegData, options: nil)
            }
            return (true, nil)
        } catch {
            return (false, "保存到相册失败：\(error.localizedDescription)")
        }
    }

    nonisolated static func normalizeCropAndResize(
        _ image: UIImage,
        aspectRatio: Double?,
        quarterTurns: Int = 0,
        maxLongEdge: CGFloat
    ) -> CGImage? {
        guard image.size.width > 1, image.size.height > 1 else { return nil }

        // Step 1: normalize upright + optional 90-deg turns
        let turns = ((quarterTurns % 4) + 4) % 4
        let baseW = image.size.width
        let baseH = image.size.height
        let rotSize = (turns % 2 == 0) ? CGSize(width: baseW, height: baseH) : CGSize(width: baseH, height: baseW)

        // Step 2: compute target crop rect inside rotated upright image
        let cropRect: CGRect
        if let ratio = aspectRatio {
            let targetRatio = max(0.2, min(5.0, ratio))
            let srcRatio = Double(rotSize.width / rotSize.height)
            if targetRatio > srcRatio {
                let ch = rotSize.width / targetRatio
                cropRect = CGRect(x: 0, y: (rotSize.height - ch) * 0.5, width: rotSize.width, height: ch)
            } else {
                let cw = rotSize.height * targetRatio
                cropRect = CGRect(x: (rotSize.width - cw) * 0.5, y: 0, width: cw, height: rotSize.height)
            }
        } else {
            cropRect = CGRect(origin: .zero, size: rotSize)
        }

        let longEdge = max(cropRect.width, cropRect.height)
        let scale = longEdge > maxLongEdge ? (maxLongEdge / longEdge) : 1.0
        let outW = max(16, Int((cropRect.width * scale).rounded()))
        let outH = max(16, Int((cropRect.height * scale).rounded()))

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: outW, height: outH), format: fmt)
        let rendered = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.translateBy(x: -cropRect.origin.x * scale, y: -cropRect.origin.y * scale)
            cg.translateBy(x: rotSize.width * scale * 0.5, y: rotSize.height * scale * 0.5)
            cg.rotate(by: CGFloat(turns) * .pi * 0.5)
            image.draw(in: CGRect(
                x: -baseW * scale * 0.5,
                y: -baseH * scale * 0.5,
                width: baseW * scale,
                height: baseH * scale
            ))
        }
        return rendered.cgImage
    }

    nonisolated private static let pregradeContext = CIContext(options: [.useSoftwareRenderer: false])

    /// Simulates authentic 35mm compact on-axis Xenon direct flash (~5600K) optics prior to 81λ film rendering:
    /// neutral-cool Xenon clarity, shadow-preserving perceptual S-curve with soft highlight shoulder, and gentle reflector edge falloff.
    private static func applyDirectFilmFlashOpticalPreGrade(cgImage: CGImage) -> CGImage? {
        var ci = CIImage(cgImage: cgImage)
        // 1) Crisp Xenon 5600K daylight balance (neutralizes warm iPhone TrueTone LED cast without clipping)
        if let wb = CIFilter(name: "CITemperatureAndTint") {
            wb.setValue(ci, forKey: kCIInputImageKey)
            wb.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
            wb.setValue(CIVector(x: 6850, y: -2), forKey: "inputTargetNeutral")
            if let out = wb.outputImage { ci = out }
        }
        // 2) Perceptual sRGB tone curve (preserves deep shadow gradation; never crushes shadows like linear contrast)
        if let tc = CIFilter(name: "CIToneCurve") {
            tc.setValue(ci, forKey: kCIInputImageKey)
            tc.setValue(CIVector(x: 0.0, y: 0.0), forKey: "inputPoint0")
            tc.setValue(CIVector(x: 0.22, y: 0.185), forKey: "inputPoint1")
            tc.setValue(CIVector(x: 0.50, y: 0.505), forKey: "inputPoint2")
            tc.setValue(CIVector(x: 0.78, y: 0.805), forKey: "inputPoint3")
            tc.setValue(CIVector(x: 1.0, y: 0.985), forKey: "inputPoint4")
            if let out = tc.outputImage { ci = out }
        }
        // 3) Subtle compact Xenon reflector edge falloff (keeps center & skin untouched)
        if let vig = CIFilter(name: "CIVignetteEffect") {
            let ext = ci.extent
            vig.setValue(ci, forKey: kCIInputImageKey)
            vig.setValue(CIVector(x: ext.midX, y: ext.midY), forKey: kCIInputCenterKey)
            vig.setValue(Double(max(ext.width, ext.height)) * 0.68, forKey: kCIInputRadiusKey)
            vig.setValue(0.24, forKey: kCIInputIntensityKey)
            vig.setValue(0.55, forKey: "inputFalloff")
            if let out = vig.outputImage { ci = out }
        }
        return pregradeContext.createCGImage(ci, from: ci.extent)
    }

    private static func applySourcePreGrade(
        cgImage: CGImage,
        warmth: Double,
        tint: Double,
        saturation: Double
    ) -> CGImage? {
        guard abs(warmth) > 0.01 || abs(tint) > 0.01 || abs(saturation - 1.0) > 0.01 else {
            return cgImage
        }
        var ci = CIImage(cgImage: cgImage)
        if abs(warmth) > 0.01 || abs(tint) > 0.01,
           let wb = CIFilter(name: "CITemperatureAndTint") {
            wb.setValue(ci, forKey: kCIInputImageKey)
            wb.setValue(CIVector(x: 6500, y: 0), forKey: "inputNeutral")
            wb.setValue(CIVector(x: 6500 + warmth * 2200, y: tint * 45), forKey: "inputTargetNeutral")
            if let out = wb.outputImage { ci = out }
        }
        if abs(saturation - 1.0) > 0.01,
           let cc = CIFilter(name: "CIColorControls") {
            cc.setValue(ci, forKey: kCIInputImageKey)
            cc.setValue(saturation, forKey: kCIInputSaturationKey)
            if let out = cc.outputImage { ci = out }
        }
        return pregradeContext.createCGImage(ci, from: ci.extent)
    }

    private static func applyMonochrome(_ image: UIImage) -> UIImage? {
        guard let cg = image.cgImage,
              let filter = CIFilter(name: "CIPhotoEffectMono") else { return nil }
        filter.setValue(CIImage(cgImage: cg), forKey: kCIInputImageKey)
        guard let out = filter.outputImage,
              let outCG = pregradeContext.createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: outCG)
    }

    private static func encodeJPEGWithEXIF(
        cgImage: CGImage,
        aperture: Double?,
        shutterSeconds: Double?,
        iso: Int?,
        filmName: String,
        formatLabel: String
    ) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        var exif: [CFString: Any] = [
            kCGImagePropertyExifUserComment: "ColorFilm E × SpektraLab 81λ | \(filmName) | \(formatLabel)"
        ]
        if let a = aperture { exif[kCGImagePropertyExifFNumber] = a }
        if let s = shutterSeconds { exif[kCGImagePropertyExifExposureTime] = max(0.0001, s) }
        if let i = iso { exif[kCGImagePropertyExifISOSpeedRatings] = [i] }

        let tiff: [CFString: Any] = [
            kCGImagePropertyTIFFMake: "ColorFilm E",
            kCGImagePropertyTIFFModel: "\(filmName) (\(formatLabel))",
            kCGImagePropertyTIFFSoftware: "ColorFilm E × SpektraCam 81λ"
        ]
        let props: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: 0.94,
            kCGImagePropertyExifDictionary: exif,
            kCGImagePropertyTIFFDictionary: tiff
        ]
        CGImageDestinationAddImage(dest, cgImage, props as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }
    #endif
}
