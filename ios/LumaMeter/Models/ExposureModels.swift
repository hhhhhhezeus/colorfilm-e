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
    case none, portra400, trix400, hp5, fp4, acros, velvia50

    public var id: String { rawValue }

    public var shortName: String {
        switch self {
        case .none: return "数码"
        case .portra400: return "Portra 400"
        case .trix400: return "Tri-X"
        case .hp5: return "HP5+"
        case .fp4: return "FP4+"
        case .acros: return "Acros II"
        case .velvia50: return "Velvia 50"
        }
    }

    public var note: String {
        switch self {
        case .none: return "无长曝修正"
        case .portra400: return ">1\" 按 t^1.35"
        case .trix400: return ">1\" 按 t^1.54"
        case .hp5: return ">1\" 按 t^1.31"
        case .fp4: return ">1\" 按 t^1.26"
        case .acros: return "≤120\" 免补偿"
        case .velvia50: return "2–4\"×1.26 · ≥4\" t^1.42"
        }
    }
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

public struct NormalizedSpot: Equatable, Codable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = max(0.04, min(0.96, x))
        self.y = max(0.04, min(0.96, y))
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
        thumbnailFilename: String? = nil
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
