#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation

public enum ShootingMode: String, CaseIterable, Codable, Identifiable {
    case program = "P"
    case aperturePriority = "A"
    case shutterPriority = "S"
    case manual = "M"

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .program: return "程序"
        case .aperturePriority: return "光圈"
        case .shutterPriority: return "快门"
        case .manual: return "手动"
        }
    }

    public var detailDescription: String {
        switch self {
        case .program: return "程序自动 · 可拨盘偏移"
        case .aperturePriority: return "光圈优先 · 自动匹配快门"
        case .shutterPriority: return "快门优先 · 自动匹配光圈"
        case .manual: return "全手动 · 独立控制与归零"
        }
    }
}

public enum MeteringMode: String, CaseIterable, Codable, Identifiable {
    case matrix
    case centerWeighted
    case spot
    case highlightWeighted

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .matrix: return "评价"
        case .centerWeighted: return "中央重点"
        case .spot: return "点测光"
        case .highlightWeighted: return "高光重点"
        }
    }

    public var fullName: String {
        switch self {
        case .matrix: return "评价测光"
        case .centerWeighted: return "中央重点测光"
        case .spot: return "点测光"
        case .highlightWeighted: return "高光重点测光"
        }
    }
}

public enum FilmFormat: String, CaseIterable, Codable, Identifiable {
    case f135 = "135"
    case f645 = "645"
    case f6x6 = "6×6"
    case f6x7 = "6×7"
    case f4x5 = "4×5"
    case xpan = "XPan"

    public var id: String { rawValue }

    public var ratioLabel: String {
        switch self {
        case .f135: return "3:2"
        case .f645: return "4:3"
        case .f6x6: return "1:1"
        case .f6x7: return "7:6"
        case .f4x5: return "5:4"
        case .xpan: return "65:24"
        }
    }

    public var caption: String {
        switch self {
        case .f135: return "35mm 全画幅"
        case .f645: return "中画幅 6×4.5"
        case .f6x6: return "哈苏/禄来方画幅"
        case .f6x7: return "玛米亚/宾得 6×7"
        case .f4x5: return "大画幅 4×5"
        case .xpan: return "哈苏宽幅全景"
        }
    }

    /// Physical negative long edge in mm (passed to SpektraCam `camera.film_format_mm` for grain scale).
    public var filmFormatMM: Double {
        switch self {
        case .f135: return 36.0
        case .f645: return 56.0
        case .f6x6: return 56.0
        case .f6x7: return 70.0
        case .f4x5: return 120.0
        case .xpan: return 65.0
        }
    }

    /// Standard optical circle of confusion in mm for depth-of-field & hyperfocal calculations.
    public var circleOfConfusionMM: Double {
        switch self {
        case .f135, .xpan: return 0.030
        case .f645: return 0.045
        case .f6x6: return 0.050
        case .f6x7: return 0.055
        case .f4x5: return 0.100
        }
    }

    /// Classic standard normal/street focal length in mm for each film format.
    public var defaultLensMM: Double {
        switch self {
        case .f135: return 35
        case .xpan: return 45
        case .f645: return 75
        case .f6x6: return 80
        case .f6x7: return 90
        case .f4x5: return 150
        }
    }

    public var isSquare: Bool { self == .f6x6 }

    /// Width / height aspect ratio for the given orientation.
    public func aspectRatio(isPortrait: Bool) -> Double {
        let landscapeRatio: Double
        switch self {
        case .f135: landscapeRatio = 3.0 / 2.0
        case .f645: landscapeRatio = 4.0 / 3.0
        case .f6x6: return 1.0
        case .f6x7: landscapeRatio = 7.0 / 6.0
        case .f4x5: landscapeRatio = 5.0 / 4.0
        case .xpan: landscapeRatio = 65.0 / 24.0
        }
        return isPortrait ? (1.0 / landscapeRatio) : landscapeRatio
    }

    /// Returns whether portrait orientation (`1/R`) covers strictly more area of a sensor with aspect `width / height`.
    public func optimalIsPortrait(forSensorAspect sensorAspect: Double) -> Bool {
        guard !isSquare, sensorAspect > 0, sensorAspect.isFinite else { return false }
        let landscapeRatio = aspectRatio(isPortrait: false)
        let portraitRatio = aspectRatio(isPortrait: true)
        let landscapeCoverage = min(landscapeRatio / sensorAspect, sensorAspect / landscapeRatio)
        let portraitCoverage = min(portraitRatio / sensorAspect, sensorAspect / portraitRatio)
        return portraitCoverage > landscapeCoverage
    }

    /// Pure geometry helper returning centered (x, y, width, height) inside a container.
    public func fittedRect(inWidth containerW: Double, height containerH: Double, isPortrait: Bool) -> (x: Double, y: Double, width: Double, height: Double) {
        let target = aspectRatio(isPortrait: isPortrait)
        let safeW = max(1.0, containerW)
        let safeH = max(1.0, containerH)
        let containerRatio = safeW / safeH
        let w: Double
        let h: Double
        if target > containerRatio {
            w = safeW
            h = safeW / target
        } else {
            h = safeH
            w = safeH * target
        }
        return (x: (safeW - w) * 0.5, y: (safeH - h) * 0.5, width: w, height: h)
    }
}

public enum CaptureMode: String, CaseIterable, Codable, Identifiable {
    case meterLog = "meter"
    case filmShoot = "shoot"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .meterLog: return "测光记录"
        case .filmShoot: return "胶片实拍"
        }
    }
}

public enum CompositionGridStyle: String, CaseIterable, Codable, Identifiable {
    case none
    case ruleOfThirds
    case goldenRatio
    case diagonals
    case crosshair
    case squareCenter

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .none: return "无参考线"
        case .ruleOfThirds: return "九宫格"
        case .goldenRatio: return "黄金分割"
        case .diagonals: return "对角线"
        case .crosshair: return "中心十字"
        case .squareCenter: return "中画幅框"
        }
    }

    public var iconName: String {
        switch self {
        case .none: return "rectangle"
        case .ruleOfThirds: return "grid"
        case .goldenRatio: return "rectangle.split.3x3"
        case .diagonals: return "xmark.rectangle"
        case .crosshair: return "plus.viewfinder"
        case .squareCenter: return "square.dashed"
        }
    }
}

public enum FocalFrameline: String, CaseIterable, Codable, Identifiable {
    case mm24 = "24mm"
    case mm28 = "28mm"
    case mm35 = "35mm"
    case mm50 = "50mm"
    case mm85 = "85mm"

    public var id: String { rawValue }

    /// Crop scale relative to iPhone primary wide-angle lens (~24mm eq).
    public var cropRatio: Double {
        switch self {
        case .mm24: return 1.0
        case .mm28: return 24.0 / 28.0
        case .mm35: return 24.0 / 35.0
        case .mm50: return 24.0 / 50.0
        case .mm85: return 24.0 / 85.0
        }
    }

    public var caption: String {
        switch self {
        case .mm24: return "全画幅基准"
        case .mm28: return "人文经典广角"
        case .mm35: return "旁轴黄金视角"
        case .mm50: return "标准人眼透视"
        case .mm85: return "经典人像中长焦"
        }
    }

    public var focalLengthMM: Double {
        switch self {
        case .mm24: return 24
        case .mm28: return 28
        case .mm35: return 35
        case .mm50: return 50
        case .mm85: return 85
        }
    }
}

public enum VisualOverlayMode: String, CaseIterable, Identifiable {
    case none
    case monochrome
    case zebra
    case falseColor

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .none: return "关闭"
        case .monochrome: return "黑白"
        case .zebra: return "斑马纹"
        case .falseColor: return "伪色"
        }
    }
}

public enum CameraProfile: String, CaseIterable, Identifiable, Codable {
    case full
    case leicaM
    case nikonFM2
    case hasselblad

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .full: return "全范围"
        case .leicaM: return "Leica M"
        case .nikonFM2: return "FM2"
        case .hasselblad: return "500C/M"
        }
    }

    public var specLabel: String {
        switch self {
        case .full: return "f/1.0–f/32 · 30\"–1/8000"
        case .leicaM: return "f/1.4–f/16 · 1\"–1/1000"
        case .nikonFM2: return "f/1.4–f/22 · 1\"–1/4000"
        case .hasselblad: return "f/2.8–f/22 · 1\"–1/500"
        }
    }

    public var minApertureIndex: Int {
        switch self {
        case .full: return 0
        case .leicaM, .nikonFM2: return 3
        case .hasselblad: return 9
        }
    }

    public var maxApertureIndex: Int {
        switch self {
        case .full: return 30
        case .leicaM: return 24
        case .nikonFM2, .hasselblad: return 27
        }
    }

    public var minShutterIndex: Int {
        switch self {
        case .full: return 0
        case .leicaM, .nikonFM2, .hasselblad: return 15
        }
    }

    public var maxShutterIndex: Int {
        switch self {
        case .full: return 54
        case .leicaM: return 45
        case .nikonFM2: return 51
        case .hasselblad: return 42
        }
    }
}

public enum FilterPreset: String, CaseIterable, Identifiable, Codable {
    case none, y2, o2, r25, nd8, nd64, nd1000

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .none: return "无"
        case .y2: return "Y2"
        case .o2: return "O2"
        case .r25: return "R25"
        case .nd8: return "ND8"
        case .nd64: return "ND64"
        case .nd1000: return "ND1K"
        }
    }

    public var stops: Double {
        switch self {
        case .none: return 0
        case .y2: return 1.0
        case .o2: return 2.0
        case .r25, .nd8: return 3.0
        case .nd64: return 6.0
        case .nd1000: return 10.0
        }
    }
}

public enum FilmReciprocityProfile: String, CaseIterable, Identifiable, Codable {
    case none, portra400, gold200, vision3_500t, trix400, hp5, fp4, acros, provia100f, ektachrome100, velvia50

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .none: return "数码"
        case .portra400: return "Portra 400"
        case .gold200: return "Gold / Ektar"
        case .vision3_500t: return "Vision3 / 800T"
        case .trix400: return "Tri-X"
        case .hp5: return "HP5+"
        case .fp4: return "FP4+"
        case .acros: return "Acros II"
        case .provia100f: return "Provia 100F"
        case .ektachrome100: return "Ektachrome"
        case .velvia50: return "Velvia 50"
        }
    }

    public var note: String {
        switch self {
        case .none: return "无长曝修正"
        case .portra400: return ">1\" 按 t^1.35"
        case .gold200: return ">1\" 按 t^1.32"
        case .vision3_500t: return ">1\" 按 t^1.38"
        case .trix400: return ">1\" 按 t^1.54"
        case .hp5: return ">1\" 按 t^1.31"
        case .fp4: return ">1\" 按 t^1.26"
        case .acros: return "≤120\" 免补偿"
        case .provia100f: return "≤128\" 免补偿"
        case .ektachrome100: return "≤10\" 免补偿"
        case .velvia50: return "2–4\"×1.26 · ≥4\" t^1.42"
        }
    }

    public static func recommended(forStockID stockID: String) -> FilmReciprocityProfile {
        if stockID.hasPrefix("kodak_vision3_") { return .vision3_500t }
        switch stockID {
        case "kodak_gold_200", "kodak_ultramax_400", "kodak_ektar_100":
            return .gold200
        case "kodak_portra_160", "kodak_portra_400", "kodak_portra_800", "kodak_portra_800_push1",
             "fujifilm_pro_400h", "fujifilm_c200", "fujifilm_xtra_400":
            return .portra400
        case "fujifilm_provia_100f":
            return .provia100f
        case "fujifilm_velvia_100":
            return .velvia50
        case "kodak_ektachrome_100", "kodak_kodachrome_64":
            return .ektachrome100
        default:
            return .portra400
        }
    }
}

public struct DepthOfFieldResult: Equatable {
    public let focalLengthMM: Double
    public let aperture: Double
    public let circleOfConfusionMM: Double
    public let subjectMeters: Double
    public let hyperfocalMeters: Double
    public let nearMeters: Double
    public let farMeters: Double?
    public let totalMeters: Double?
    public let isInfinitySharp: Bool
}

public struct EquivalentPair: Equatable, Identifiable {
    public var id: Int { stopOffset }
    public let stopOffset: Int
    public let shiftSteps: Int
    public let apertureIndex: Int
    public let shutterIndex: Int
    public let apertureLabel: String
    public let shutterLabel: String
    public let isCurrent: Bool
    public let isSlowHandhold: Bool
    public let isReciprocityAdjusted: Bool
}

public enum DialTarget: String, CaseIterable, Identifiable {
    case aperture
    case shutter
    case iso
    case evComp
    case programShift

    public var id: String { rawValue }
}

public struct ApertureStop: Equatable, Hashable, Codable {
    public let value: Double
    public let label: String

    public init(value: Double, label: String) {
        self.value = value
        self.label = label
    }
}

public struct ShutterStop: Equatable, Hashable, Codable {
    public let seconds: Double
    public let label: String

    public init(seconds: Double, label: String) {
        self.seconds = seconds
        self.label = label
    }
}

public enum ExposureWarning: Equatable {
    case over(stops: Double)
    case under(stops: Double)

    public var badgeText: String {
        switch self {
        case .over(let stops):
            return String(format: "过曝 +%.1f", stops)
        case .under(let stops):
            return String(format: "欠曝 -%.1f", stops)
        }
    }
}

public struct ExposureResult: Equatable {
    public let mode: ShootingMode
    public let isProgramShifted: Bool
    public let appliedShift: Int
    public let rawEV100: Double
    public let ev100: Double
    public let calibrationEV: Double
    public let filterStops: Double
    public let cameraProfile: CameraProfile
    public let filmProfile: FilmReciprocityProfile
    public let isLowLightWarning: Bool
    public let isoIndex: Int
    public let iso: Int
    public let evCompIndex: Int
    public let evComp: Double
    public let sceneEVAtISO: Double
    public let targetEV: Double
    public let setEV: Double
    public let exposureEV100: Double
    public let deltaEV: Double
    public let apertureIndex: Int
    public let aperture: ApertureStop
    public let shutterIndex: Int
    public let shutter: ShutterStop
    public let idealShutterSeconds: Double
    public let compensatedShutterSeconds: Double
    public let compensatedShutterLabel: String
    public let isReciprocityActive: Bool
    public let equivalentPairs: [EquivalentPair]
    public let warning: ExposureWarning?

    public var displayModeBadge: String {
        if mode == .program && isProgramShifted { return "P*" }
        return mode.rawValue
    }

    public var needleEV: Double {
        mode == .manual ? deltaEV : evComp
    }
}

public struct ZoneInfo: Equatable {
    public let zone: Double
    public let index: Int
    public let roman: String
    public let description: String
}

public struct ZoneComparison: Equatable {
    public let deltaEV: Double
    public let midpointEV: Double
    public let slideOk: Bool
    public let negativeOk: Bool
    public let digitalOk: Bool
    public let verdict: String
}

public struct FilmLatitudeProfile: Codable, Equatable, Sendable {
    public var nativeISO: Int
    public var nativeKelvin: Int
    public var shadowZoneMin: Double
    public var highlightZoneMax: Double
    public var recommendedBiasEV: Double

    public var usableStops: Double {
        max(1.0, highlightZoneMax - shadowZoneMin)
    }

    public init(
        nativeISO: Int,
        nativeKelvin: Int,
        shadowZoneMin: Double,
        highlightZoneMax: Double,
        recommendedBiasEV: Double = 0.0
    ) {
        self.nativeISO = nativeISO
        self.nativeKelvin = nativeKelvin
        self.shadowZoneMin = shadowZoneMin
        self.highlightZoneMax = highlightZoneMax
        self.recommendedBiasEV = recommendedBiasEV
    }
}

public enum SpectralFilterCorrection: String, CaseIterable, Codable, Identifiable, Sendable {
    case none
    case warming85B
    case cooling80A

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .none: return "自然"
        case .warming85B: return "85B 暖校"
        case .cooling80A: return "80A 冷校"
        }
    }

    public var warmthDelta: Double {
        switch self {
        case .none: return 0.0
        case .warming85B: return 0.38
        case .cooling80A: return -0.34
        }
    }

    public var stopsCompensation: Double {
        switch self {
        case .none: return 0.0
        case .warming85B: return 0.67
        case .cooling80A: return 2.0
        }
    }
}

public struct MeteringTelemetry: Codable, Equatable, Sendable {
    public var measuredEV100: Double
    public var exposureEV100: Double
    public var evCompEV: Double
    public var kelvin: Int
    public var tintLabel: String
    public var apertureLabel: String
    public var shutterLabel: String
    public var iso: Int
    public var meteringModeName: String
    public var spotDeltaEV: Double?
    public var pushPullStops: Int
    public var spectralFilter: SpectralFilterCorrection
    public var shutterSeconds: Double?

    public init(
        measuredEV100: Double,
        exposureEV100: Double,
        evCompEV: Double = 0.0,
        kelvin: Int,
        tintLabel: String,
        apertureLabel: String,
        shutterLabel: String,
        iso: Int,
        meteringModeName: String,
        spotDeltaEV: Double? = nil,
        pushPullStops: Int = 0,
        spectralFilter: SpectralFilterCorrection = .none,
        shutterSeconds: Double? = nil
    ) {
        self.measuredEV100 = measuredEV100
        self.exposureEV100 = exposureEV100
        self.evCompEV = evCompEV
        self.kelvin = kelvin
        self.tintLabel = tintLabel
        self.apertureLabel = apertureLabel
        self.shutterLabel = shutterLabel
        self.iso = iso
        self.meteringModeName = meteringModeName
        self.spotDeltaEV = spotDeltaEV
        self.pushPullStops = pushPullStops
        self.spectralFilter = spectralFilter
        self.shutterSeconds = shutterSeconds
    }
}

public struct StockZoneAssessment: Equatable, Sendable {
    public let zoneA: Double
    public let zoneB: Double
    public let deltaEV: Double
    public let shadowsClipped: Bool
    public let highlightsClipped: Bool
    public let fitsLatitude: Bool
    public let recommendedShiftEV: Double
    public let advice: String
}

/// Fit the actual negative first. Only extend the preview into pixels that exist
/// on the sensor, so the aspect-fill layer never zooms the recorded composition.
struct FilmFinderLayout {
    let gate: CGSize
    let preview: CGSize

    init(in bounds: CGSize, aspect: CGFloat, sensor: CGFloat, showSurround: Bool) {
        let ratio = max(0.01, aspect)
        let width = min(max(1, bounds.width), max(1, bounds.height) * ratio)
        let height = width / ratio
        gate = CGSize(width: width, height: height)
        guard showSurround, sensor > 0, sensor.isFinite else {
            preview = gate
            return
        }
        preview = CGSize(width: max(width, min(bounds.width, height * sensor)),
                         height: max(height, min(bounds.height, width / sensor)))
    }
}

/// Phone portrait layout. Leave the lens rail below the live image when it fits.
/// A tall negative uses the space behind the rail, without moving when EV or PRO opens.
struct PortraitCameraLayout {
    let header: CGFloat
    let dock: CGFloat
    let lensRail: CGFloat
    let imageHeight: CGFloat

    init(size: CGSize, aspect: CGFloat, sensor: CGFloat, immersive: Bool) {
        let desired = size.width / max(0.01, min(aspect, sensor))
        let spare = size.height - desired
        header = immersive ? 0 : min(50, max(44, spare - 86))
        dock = immersive ? 80 : min(88, max(76, spare - header))
        let available = size.height - header - dock
        lensRail = immersive ? 0 : min(48, max(0, available - desired))
        imageHeight = max(1, available - lensRail)
    }
}

public struct NormalizedSpot: Equatable, Codable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = max(0.04, min(0.96, x))
        self.y = max(0.04, min(0.96, y))
    }

    /// Map a metering point through the preview layer's centred aspect-fill crop.
    func inSensor(previewAspect: Double, sensorAspect: Double) -> Self {
        guard previewAspect > 0, sensorAspect > 0 else { return self }
        return Self(x: 0.5 + (x - 0.5) * min(1, previewAspect / sensorAspect),
                    y: 0.5 + (y - 0.5) * min(1, sensorAspect / previewAspect))
    }

    /// Undo preview aspect-fill, then undo sensor rotation for the rear camera.
    public func devicePointOfInterest(previewAspect: Double, sensorAspect: Double, rotationAngle: Int = 90) -> (x: Double, y: Double) {
        let pixel = inSensor(previewAspect: previewAspect, sensorAspect: sensorAspect)
        let x = min(1, max(0, pixel.x))
        let y = min(1, max(0, pixel.y))
        switch rotationAngle {
        case 0: return (x, y)
        case 180: return (1 - x, 1 - y)
        case 270: return (1 - y, x)
        default: return (y, 1 - x)
        }
    }
}

public enum GalleryPaperTone: String, CaseIterable, Codable, Identifiable, Sendable {
    case autoMatch
    case warmCotton
    case pureWhite
    case darkroomBlack

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .autoMatch: return "跟随纸基"
        case .warmCotton: return "暖棉白"
        case .pureWhite: return "纯白"
        case .darkroomBlack: return "暗房黑"
        }
    }
}

public struct FilmLogEntry: Identifiable, Codable, Equatable {
    public var id: UUID
    public var frame: Int
    public var createdAt: Date
    public var mode: String
    public var metering: String
    public var aperture: String
    public var shutter: String
    public var iso: Int
    public var ev100: Double
    public var evComp: String
    public var kelvin: Int
    public var tintLabel: String
    public var focal: String
    public var zoneDelta: Double?
    public var latitude: Double?
    public var longitude: Double?
    public var note: String
    public var thumbnailFilename: String?
    public var filmFormat: String?
    public var filmStock: String?

    public init(
        id: UUID = UUID(),
        frame: Int,
        createdAt: Date = Date(),
        mode: String,
        metering: String,
        aperture: String,
        shutter: String,
        iso: Int,
        ev100: Double,
        evComp: String,
        kelvin: Int,
        tintLabel: String,
        focal: String,
        zoneDelta: Double? = nil,
        latitude: Double? = nil,
        longitude: Double? = nil,
        note: String = "",
        thumbnailFilename: String? = nil,
        filmFormat: String? = nil,
        filmStock: String? = nil
    ) {
        self.id = id
        self.frame = frame
        self.createdAt = createdAt
        self.mode = mode
        self.metering = metering
        self.aperture = aperture
        self.shutter = shutter
        self.iso = iso
        self.ev100 = ev100
        self.evComp = evComp
        self.kelvin = kelvin
        self.tintLabel = tintLabel
        self.focal = focal
        self.zoneDelta = zoneDelta
        self.latitude = latitude
        self.longitude = longitude
        self.note = note
        self.thumbnailFilename = thumbnailFilename
        self.filmFormat = filmFormat
        self.filmStock = filmStock
    }
}

public struct FilmRoll: Identifiable, Codable, Equatable {
    public var id: UUID
    public var name: String
    public var entries: [FilmLogEntry]

    public init(id: UUID = UUID(), name: String = "Roll #01 · Kodak Portra 400", entries: [FilmLogEntry] = []) {
        self.id = id
        self.name = name
        self.entries = entries
    }
}

/// Physical inputs run at native zoom. Only explicit crops zoom the main sensor.
enum RearLens: CaseIterable, Identifiable {
    case ultraWide, wide, crop2, crop3, telephoto
    var id: Self { self }
    var description: String {
        switch self {
        case .ultraWide: "超广角"
        case .wide: "主摄"
        case .telephoto: "长焦"
        case .crop2, .crop3: "主摄裁切"
        }
    }
    var deviceZoom: Double {
        switch self {
        case .crop2: 2
        case .crop3: 3
        default: 1
        }
    }
}

struct LensFocalLengths: Equatable {
    var wide = 26.0
    var ultraWide: Double?
    var telephoto: Double?

    // Match the diagonal of 35 mm film, converting the format's horizontal FOV first.
    static func calibrated(nominal: Double, horizontalFOV: Double, aspect: Double) -> Double? {
        if (3...600).contains(nominal) { return nominal }
        guard aspect.isFinite, aspect > 0, horizontalFOV > 1, horizontalFOV < 179 else { return nil }
        let mm = hypot(36.0, 24.0) * 0.5 * aspect / hypot(aspect, 1) / tan(horizontalFOV * .pi / 360)
        return (3...600).contains(mm) ? mm : nil
    }

    func equivalent(_ lens: RearLens) -> Double {
        switch lens {
        case .ultraWide: ultraWide ?? wide * 0.5
        case .telephoto: telephoto ?? wide
        default: wide * lens.deviceZoom
        }
    }

    func focalLabel(_ lens: RearLens) -> String { "\(Int(equivalent(lens).rounded()))mm" }

    func zoom(_ lens: RearLens) -> Double {
        let raw = equivalent(lens) / wide
        // Group near-identical nominal stops (e.g. 77 mm vs 3 × 26 mm).
        let stop = (raw * 2).rounded() / 2
        return stop > 0 && abs(raw - stop) <= 0.08 ? stop : (raw * 10).rounded() / 10
    }

    func zoomLabel(_ lens: RearLens) -> String {
        let factor = zoom(lens)
        return factor == factor.rounded() ? "\(Int(factor))×" : String(format: "%.1f×", factor)
    }

    func available(wideLimit: Double) -> [RearLens] {
        var lenses: [RearLens] = [.wide]
        if ultraWide != nil { lenses.append(.ultraWide) }
        if telephoto != nil { lenses.append(.telephoto) }
        for crop in [RearLens.crop2, .crop3] where crop.deviceZoom <= wideLimit {
            if telephoto == nil || abs(equivalent(.telephoto) / wide - crop.deviceZoom) > 0.25 {
                lenses.append(crop)
            }
        }
        return lenses.sorted { equivalent($0) < equivalent($1) }
    }
}

/// Use the active format's limits, including endpoints between standard stops.
enum ProExposureStops {
    static func iso(minimum: Double, maximum: Double) -> [Int] {
        guard minimum.isFinite, maximum.isFinite, minimum > 0, maximum <= 10_000_000,
              minimum.rounded(.up) <= maximum.rounded(.down) else { return [] }
        let low = Int(ceil(minimum)), high = Int(floor(maximum))
        let values = [16,20,25,32,40,50,64,80,100,125,160,200,250,320,400,500,640,800,1000,
                      1250,1600,2000,2500,3200,4000,5000,6400,8000,10000,12800,16000,20000,25600]
        return Set(values.filter { (low...high).contains($0) } + [low,high]).sorted()
    }

    static func shutter(minimum: Double, maximum: Double) -> [Double] {
        guard minimum.isFinite, maximum.isFinite, minimum > 0, minimum <= maximum else { return [] }
        let reciprocals: [Double] = [32000,16000,12800,10000,8000,6400,5000,4000,3200,2500,2000,
            1600,1250,1000,800,640,500,400,320,250,200,160,125,100,80,60,50,40,30,25,20,15,13,10,8,6,5,4,3,2]
        let values = reciprocals.map { 1 / $0 } + [1,2,4,8,15,30]
        var result = values.filter { (minimum...maximum).contains($0) }
        for endpoint in [minimum,maximum] where !result.contains(where: { abs(log2($0 / endpoint)) < 0.03 }) {
            result.append(endpoint)
        }
        return result.sorted()
    }
}

enum HardwareAperture {
    static func stops(minimum: Float, maximum: Float, recommended: [Float]) -> [Float] {
        guard minimum.isFinite, maximum.isFinite, minimum > 0, maximum > minimum else { return [] }
        let values = recommended.isEmpty ? [minimum, maximum] : recommended
        return Set(values.filter { $0 >= minimum && $0 <= maximum }).sorted()
    }
}

/// User choices are kept by the tab host. A live reading is always derived from
/// these settings, so revisiting the meter does not reset a manual ISO override.
struct MeterControls {
    var mode: ShootingMode = .aperturePriority
    var metering: MeteringMode = .matrix
    var target: DialTarget = .aperture
    var body: CameraProfile = .full
    var reciprocity: FilmReciprocityProfile = .none
    var filter: FilterPreset = .none
    var calibration = 0.0
    var aperture = 9
    var shutter = 39
    var iso = 6
    var bias = 9
    var shift = 0
    private var loadedStock: String?
    private var loadedPush = 0
    private var filmISOIndex = 6
    private(set) var isoUnlocked = false

    mutating func toggleISOLock() {
        if isoUnlocked {
            restoreFilmSpeed()
        } else {
            isoUnlocked = true
            target = .iso
        }
    }

    private mutating func restoreFilmSpeed() {
        iso = filmISOIndex
        isoUnlocked = false
        if target == .iso {
            switch mode {
            case .aperturePriority: target = .aperture
            case .program: target = .programShift
            case .shutterPriority, .manual: target = .shutter
            }
        }
    }

    mutating func syncStock(id: String, nativeISO: Int, push: Int) {
        guard id != loadedStock || push != loadedPush else { return }
        loadedStock = id
        loadedPush = push
        let rated = max(1, Double(nativeISO) * pow(2.0, Double(push)))
        let speeds = ExposureCalculator.isos
        filmISOIndex = speeds.indices.min { abs(log2(Double(speeds[$0]) / rated)) < abs(log2(Double(speeds[$1]) / rated)) } ?? 6
        restoreFilmSpeed()
    }

    func reading(ev100: Double) -> ExposureResult {
        ExposureCalculator.calculate(
            mode: mode, ev100: ev100, isoIndex: iso, apertureIndex: aperture, shutterIndex: shutter,
            evCompIndex: mode == .manual ? 9 : bias, programShiftSteps: shift,
            calibrationEV: calibration, filterStops: filter.stops, cameraProfile: body, filmProfile: reciprocity
        )
    }

    mutating func setMode(_ next: ShootingMode, from reading: ExposureResult) {
        aperture = reading.apertureIndex
        shutter = reading.shutterIndex
        shift = 0
        mode = next
        switch next {
        case .aperturePriority: target = .aperture
        case .shutterPriority, .manual: target = .shutter
        case .program: target = .programShift
        }
    }

    mutating func select(_ field: DialTarget, from reading: ExposureResult) {
        guard field != .iso || isoUnlocked else { return }
        switch (mode, field) {
        case (.aperturePriority, .shutter): setMode(.shutterPriority, from: reading)
        case (.shutterPriority, .aperture): setMode(.aperturePriority, from: reading)
        case (.program, .shutter), (.program, .aperture): target = .programShift
        case (.manual, .evComp):
            let matched = ExposureCalculator.matchManualShutter(ev100: reading.ev100, iso: reading.iso,
                                                                 apertureIndex: reading.apertureIndex)
            shutter = ExposureCalculator.clamp(matched, body.minShutterIndex, body.maxShutterIndex)
            target = .shutter
        default: target = field
        }
    }

    func scale(for reading: ExposureResult) -> MeterScale {
        switch target {
        case .aperture: return MeterScale(target, reading.apertureIndex, body.minApertureIndex...body.maxApertureIndex)
        case .shutter: return MeterScale(target, reading.shutterIndex, body.minShutterIndex...body.maxShutterIndex)
        case .iso: return MeterScale(target, reading.isoIndex, 0...(ExposureCalculator.isos.count - 1))
        case .evComp: return MeterScale(target, reading.evCompIndex, 0...(ExposureCalculator.evComps.count - 1))
        case .programShift:
            let baseA = reading.apertureIndex - reading.appliedShift
            let baseS = reading.shutterIndex + reading.appliedShift
            let lower = max(-18, body.minApertureIndex - baseA, baseS - body.maxShutterIndex)
            let upper = min(18, body.maxApertureIndex - baseA, baseS - body.minShutterIndex)
            return MeterScale(target, reading.appliedShift, lower...upper)
        }
    }

    mutating func tune(to value: Int, on scale: MeterScale) {
        guard scale.target == target, target != .iso || isoUnlocked else { return }
        let step = scale.bounded(value)
        switch target {
        case .aperture: aperture = step
        case .shutter: shutter = step
        case .iso: iso = step
        case .evComp: bias = step
        case .programShift: shift = step
        }
    }

    mutating func apply(_ pair: EquivalentPair, to reading: ExposureResult) {
        if mode == .program {
            shift = ExposureCalculator.clamp(reading.appliedShift + pair.shiftSteps, -18, 18)
        } else {
            aperture = pair.apertureIndex
            shutter = pair.shutterIndex
        }
    }
}

struct MeterScale {
    let target: DialTarget
    let index: Int
    let range: ClosedRange<Int>

    init(_ target: DialTarget, _ index: Int, _ range: ClosedRange<Int>) {
        self.target = target
        self.range = range
        self.index = ExposureCalculator.clamp(index, range.lowerBound, range.upperBound)
    }

    func bounded(_ step: Int) -> Int {
        ExposureCalculator.clamp(step, range.lowerBound, range.upperBound)
    }

    var title: String {
        switch target {
        case .aperture: "光圈"
        case .shutter: "快门"
        case .iso: "感光度"
        case .evComp: "曝光补偿"
        case .programShift: "程序偏移"
        }
    }

    func label(_ step: Int) -> String {
        let value = bounded(step)
        switch target {
        case .aperture: return "ƒ/" + ExposureCalculator.apertures[value].label
        case .shutter: return ExposureCalculator.shutters[value].label
        case .iso: return String(ExposureCalculator.isos[value])
        case .evComp: return ExposureCalculator.formatEV(ExposureCalculator.evComps[value], showPlus: true)
        case .programShift: return ExposureCalculator.formatEV(Double(value) / 3, showPlus: true)
        }
    }
}

/// Gravity in preview coordinates, with +y down. A nearly vertical optical
/// axis has no stable horizon, so use two-axis alignment in that range.
struct FinderLevel: Equatable {
    let x: Double
    let y: Double
    let flat: Bool
    let roll: Double
    let aligned: Bool

    init?(gravityX: Double, gravityY: Double, rotation: Int, previous: FinderLevel? = nil) {
        guard gravityX.isFinite, gravityY.isFinite else { return nil }
        switch rotation {
        case 0:   (x, y) = (-gravityY, -gravityX)
        case 90:  (x, y) = (gravityX, -gravityY)
        case 180: (x, y) = (gravityY, gravityX)
        case 270: (x, y) = (-gravityX, gravityY)
        default: return nil
        }
        let span = hypot(x, y)
        // Separate entry / exit thresholds to avoid flicker at the transition.
        flat = span < (previous?.flat == true ? 0.32 : 0.25)
        let angle = flat ? 0 : -atan2(x, y) * 180 / .pi
        roll = angle > 90 ? angle - 180 : (angle < -90 ? angle + 180 : angle)
        let wasAligned = previous?.flat == flat && previous?.aligned == true
        aligned = flat ? span < (wasAligned ? 0.021 : 0.014)
                       : abs(roll) < (wasAligned ? 1.05 : 0.65)
    }
}

/// Small, bounded moves keep every control within reach even when the previous
/// workspace used a completely different arrangement or was scrolled.
struct WorkspaceShift {
    let dx: CGFloat
    let dy: CGFloat
    let scale: CGFloat

    init(from source: CGRect?, to target: CGRect, direction: CGFloat, slot: CGFloat, sideways: Bool) {
        let valid = source.flatMap { !$0.isEmpty && !$0.isInfinite ? $0 : nil }
        let x = ((valid?.midX ?? target.midX) - target.midX) * 0.22
        let y = ((valid?.midY ?? target.midY) - target.midY) * 0.22
        let travel = direction * (10 + slot * 4)
        dx = min(40, max(-40, x + (sideways ? 0 : travel)))
        dy = min(36, max(-36, y + (sideways ? -travel : (slot == 3 ? -6 : (slot - 1) * 4))))
        let ratio = (valid?.width ?? target.width) / max(1, target.width)
        scale = min(1.035, max(0.94, 0.975 + (ratio - 1) * 0.08))
    }
}

enum ColorFilmFestival: String, CaseIterable, Identifiable {
    case newYear, springFestival, lanternFestival, valentines, qingming
    case laborDay, dragonBoat, qixi, worldPhotoDay, midAutumn
    case nationalDay, halloween, winterSolstice, christmas, yearEnd

    var id: String { rawValue }

    static func detect(for date: Date = Date(), timeZone: TimeZone = .current) -> ColorFilmFestival? {
        var greg = Calendar(identifier: .gregorian)
        greg.timeZone = timeZone
        let gm = greg.component(.month, from: date)
        let gd = greg.component(.day, from: date)

        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = timeZone
        let lm = lunar.component(.month, from: date)
        let ld = lunar.component(.day, from: date)
        let isLeap = lunar.dateComponents([.month], from: date).isLeapMonth == true

        // The last lunar month can have either 29 or 30 days.
        if lm == 12, let next = greg.date(byAdding: .day, value: 1, to: date),
           lunar.component(.month, from: next) == 1, lunar.component(.day, from: next) == 1 {
            return .springFestival
        }
        if !isLeap {
            if lm == 1 && (1...7).contains(ld) { return .springFestival }
            if lm == 1 && ld == 15 { return .lanternFestival }
            if lm == 5 && ld == 5 { return .dragonBoat }
            if lm == 7 && ld == 7 { return .qixi }
            if lm == 8 && ld == 15 { return .midAutumn }
        }

        switch (gm, gd) {
        case (1, 1...3): return .newYear
        case (2, 14): return .valentines
        case (4, 4...5): return .qingming
        case (5, 1...3): return .laborDay
        case (8, 19): return .worldPhotoDay
        case (10, 1...3): return .nationalDay
        case (10, 31): return .halloween
        case (12, 21...22): return .winterSolstice
        case (12, 24...25): return .christmas
        case (12, 29...31): return .yearEnd
        default: return nil
        }
    }
}

extension FilmFormat {
    /// Virtual rolls use the capacity of the camera's counter. Sheet film is counted individually.
    var rollCapacity: Int? {
        switch self {
        case .f135: 36
        case .xpan: 20
        case .f645: 16
        case .f6x6: 12
        case .f6x7: 10
        case .f4x5: nil
        }
    }
}

struct FilmBack: Codable, Equatable {
    private(set) var roll = 1
    private(set) var frame = 0

    static func key(_ stock: String, _ format: FilmFormat) -> String { stock + "/" + format.rawValue }

    func nextExposure(_ format: FilmFormat) -> FilmBack? {
        guard format.rollCapacity != nil else { return nil }
        var next = self
        next.expose(format)
        return next
    }

    mutating func expose(_ format: FilmFormat) {
        if let capacity = format.rollCapacity, frame >= capacity { reload() }
        frame += 1
    }

    mutating func reload() {
        guard frame > 0 else { return }
        roll += 1
        frame = 0
    }

    func counter(_ format: FilmFormat) -> String {
        if let capacity = format.rollCapacity {
            return String(format: "%02d/%d", frame, capacity)
        }
        return "\(frame) 张"
    }
}
