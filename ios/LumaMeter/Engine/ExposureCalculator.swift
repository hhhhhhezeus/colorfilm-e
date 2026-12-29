import Foundation

public enum ExposureCalculator {
    public static let apertures: [ApertureStop] = [
        .init(value: 1.0, label: "1.0"), .init(value: 1.1, label: "1.1"), .init(value: 1.2, label: "1.2"),
        .init(value: 1.4, label: "1.4"), .init(value: 1.6, label: "1.6"), .init(value: 1.8, label: "1.8"),
        .init(value: 2.0, label: "2.0"), .init(value: 2.2, label: "2.2"), .init(value: 2.5, label: "2.5"),
        .init(value: 2.8, label: "2.8"), .init(value: 3.2, label: "3.2"), .init(value: 3.5, label: "3.5"),
        .init(value: 4.0, label: "4.0"), .init(value: 4.5, label: "4.5"), .init(value: 5.0, label: "5.0"),
        .init(value: 5.6, label: "5.6"), .init(value: 6.3, label: "6.3"), .init(value: 7.1, label: "7.1"),
        .init(value: 8.0, label: "8.0"), .init(value: 9.0, label: "9.0"), .init(value: 10, label: "10"),
        .init(value: 11, label: "11"), .init(value: 13, label: "13"), .init(value: 14, label: "14"),
        .init(value: 16, label: "16"), .init(value: 18, label: "18"), .init(value: 20, label: "20"),
        .init(value: 22, label: "22"), .init(value: 25, label: "25"), .init(value: 29, label: "29"),
        .init(value: 32, label: "32")
    ]

    public static let shutters: [ShutterStop] = [
        .init(seconds: 30, label: "30\""), .init(seconds: 25, label: "25\""), .init(seconds: 20, label: "20\""),
        .init(seconds: 15, label: "15\""), .init(seconds: 13, label: "13\""), .init(seconds: 10, label: "10\""),
        .init(seconds: 8, label: "8\""), .init(seconds: 6, label: "6\""), .init(seconds: 5, label: "5\""),
        .init(seconds: 4, label: "4\""), .init(seconds: 3.2, label: "3.2\""), .init(seconds: 2.5, label: "2.5\""),
        .init(seconds: 2, label: "2\""), .init(seconds: 1.6, label: "1.6\""), .init(seconds: 1.3, label: "1.3\""),
        .init(seconds: 1, label: "1\""), .init(seconds: 0.8, label: "0.8\""), .init(seconds: 0.6, label: "0.6\""),
        .init(seconds: 0.5, label: "0.5\""), .init(seconds: 0.4, label: "0.4\""),
        .init(seconds: 1.0/3, label: "1/3"), .init(seconds: 1.0/4, label: "1/4"), .init(seconds: 1.0/5, label: "1/5"),
        .init(seconds: 1.0/6, label: "1/6"), .init(seconds: 1.0/8, label: "1/8"), .init(seconds: 1.0/10, label: "1/10"),
        .init(seconds: 1.0/13, label: "1/13"), .init(seconds: 1.0/15, label: "1/15"), .init(seconds: 1.0/20, label: "1/20"),
        .init(seconds: 1.0/25, label: "1/25"), .init(seconds: 1.0/30, label: "1/30"), .init(seconds: 1.0/40, label: "1/40"),
        .init(seconds: 1.0/50, label: "1/50"), .init(seconds: 1.0/60, label: "1/60"), .init(seconds: 1.0/80, label: "1/80"),
        .init(seconds: 1.0/100, label: "1/100"), .init(seconds: 1.0/125, label: "1/125"), .init(seconds: 1.0/160, label: "1/160"),
        .init(seconds: 1.0/200, label: "1/200"), .init(seconds: 1.0/250, label: "1/250"), .init(seconds: 1.0/320, label: "1/320"),
        .init(seconds: 1.0/400, label: "1/400"), .init(seconds: 1.0/500, label: "1/500"), .init(seconds: 1.0/640, label: "1/640"),
        .init(seconds: 1.0/800, label: "1/800"), .init(seconds: 1.0/1000, label: "1/1000"), .init(seconds: 1.0/1250, label: "1/1250"),
        .init(seconds: 1.0/1600, label: "1/1600"), .init(seconds: 1.0/2000, label: "1/2000"), .init(seconds: 1.0/2500, label: "1/2500"),
        .init(seconds: 1.0/3200, label: "1/3200"), .init(seconds: 1.0/4000, label: "1/4000"), .init(seconds: 1.0/5000, label: "1/5000"),
        .init(seconds: 1.0/6400, label: "1/6400"), .init(seconds: 1.0/8000, label: "1/8000")
    ]

    public static let isos: [Int] = [
        25, 32, 40, 50, 64, 80, 100, 125, 160, 200,
        250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000,
        2500, 3200, 4000, 5000, 6400, 8000, 10000, 12800, 16000, 20000, 25600
    ]

    public static let evComps: [Double] = (0..<19).map { Double($0 - 9) / 3.0 }

    public static let zoneRomans = ["0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
    public static let zoneDescriptions = [
        "纯黑无细节（死黑）",
        "极暗微弱影调，无纹理",
        "深阴影，隐约可见轮廓",
        "暗部纹理基准（深色衣物/树干）",
        "暗调皮肤、树荫与浅阴影",
        "18% 标准中灰（测光表基准）",
        "亮部肤色质感、浅灰墙面",
        "浅色衣物、亮灰建筑立面",
        "高光质感极限（雪面纹理/白墙）",
        "近乎纯白，仅余极微弱层次",
        "纯白高光溢出（死白）"
    ]

    public static func clamp<T: Comparable>(_ v: T, _ minV: T, _ maxV: T) -> T {
        Swift.max(minV, Swift.min(maxV, v))
    }

    public static func formatEV(_ value: Double, showPlus: Bool = false) -> String {
        let rounded = abs(value) < 0.05 ? 0.0 : value
        if rounded == 0.0 { return "0.0" }
        return rounded > 0 && showPlus ? String(format: "+%.1f", rounded) : String(format: "%.1f", rounded)
    }

    public static func formatSeconds(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds > 0 else { return "--" }
        if seconds < 0.75 {
            return "1/\(max(1, Int((1.0 / seconds).rounded())))"
        }
        if seconds < 10.0 {
            let s = String(format: "%.1f", seconds)
            return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + "\""
        }
        if seconds < 60.0 { return "\(Int(seconds.rounded()))\"" }
        let total = Int(seconds.rounded())
        let m = total / 60
        let s = total % 60
        if m < 60 { return s == 0 ? "\(m)m" : "\(m)m\(s)s" }
        let h = m / 60
        let rm = m % 60
        return rm == 0 ? "\(h)h" : "\(h)h\(rm)m"
    }

    public static func computeReciprocity(meteredSeconds: Double, film: FilmReciprocityProfile) -> (seconds: Double, isAdjusted: Bool, label: String) {
        let safeT = max(0.0001, meteredSeconds)
        var comp = safeT
        switch film {
        case .portra400: if safeT > 1.0 { comp = pow(safeT, 1.35) }
        case .gold200: if safeT > 1.0 { comp = pow(safeT, 1.32) }
        case .vision3_500t: if safeT > 1.0 { comp = pow(safeT, 1.38) }
        case .trix400: if safeT > 1.0 { comp = pow(safeT, 1.54) }
        case .hp5: if safeT > 1.0 { comp = pow(safeT, 1.31) }
        case .fp4: if safeT > 1.0 { comp = pow(safeT, 1.26) }
        case .acros: if safeT > 120.0 { comp = safeT * 1.41 }
        case .provia100f: if safeT > 128.0 { comp = safeT * 1.12 }
        case .ektachrome100: if safeT > 10.0 { comp = pow(safeT / 10.0, 1.25) * 10.0 }
        case .velvia50:
            if safeT >= 4.0 { comp = pow(safeT, 1.42) }
            else if safeT >= 2.0 { comp = safeT * 1.26 }
        case .none: break
        }
        let adjusted = comp > safeT * 1.03
        return (comp, adjusted, formatSeconds(comp))
    }

    public static func computeDepthOfField(
        focalLengthMM: Double,
        aperture: Double,
        subjectMeters: Double,
        format: FilmFormat
    ) -> DepthOfFieldResult {
        let f = max(8.0, focalLengthMM)
        let n = max(0.7, aperture)
        let c = format.circleOfConfusionMM
        let s = max(0.3, subjectMeters) * 1000.0
        let hMM = (f * f) / (n * c) + f
        let nearMM = (s * max(1.0, hMM - f)) / max(1.0, hMM + s - 2.0 * f)
        let farMM: Double? = s >= hMM ? nil : (s * max(1.0, hMM - f)) / max(1.0, hMM - s)
        let nearM = nearMM / 1000.0
        let farM = farMM.map { $0 / 1000.0 }
        let totalM = farM.map { max(0.0, $0 - nearM) }
        return DepthOfFieldResult(
            focalLengthMM: f,
            aperture: n,
            circleOfConfusionMM: c,
            subjectMeters: s / 1000.0,
            hyperfocalMeters: hMM / 1000.0,
            nearMeters: nearM,
            farMeters: farM,
            totalMeters: totalM,
            isInfinitySharp: farM == nil
        )
    }

    public static func formatDistance(_ meters: Double?) -> String {
        guard let m = meters, m.isFinite, m > 0 else { return "∞" }
        if m < 1.0 { return String(format: "%.2fm", m) }
        if m < 10.0 { return String(format: "%.1fm", m) }
        return "\(Int(m.rounded()))m"
    }

    public static func generateEquivalentPairs(
        centerApertureIndex: Int,
        centerShutterIndex: Int,
        cameraProfile: CameraProfile = .full,
        filmProfile: FilmReciprocityProfile = .none,
        count: Int = 5
    ) -> [EquivalentPair] {
        let half = count / 2
        var pairs: [EquivalentPair] = []
        for k in (-half)...half {
            let steps = k * 3
            let aIdx = centerApertureIndex + steps
            let sIdx = centerShutterIndex - steps
            guard aIdx >= cameraProfile.minApertureIndex && aIdx <= cameraProfile.maxApertureIndex,
                  sIdx >= cameraProfile.minShutterIndex && sIdx <= cameraProfile.maxShutterIndex else { continue }
            let sh = shutters[sIdx]
            let rec = computeReciprocity(meteredSeconds: sh.seconds, film: filmProfile)
            pairs.append(EquivalentPair(
                stopOffset: k,
                shiftSteps: steps,
                apertureIndex: aIdx,
                shutterIndex: sIdx,
                apertureLabel: apertures[aIdx].label,
                shutterLabel: rec.isAdjusted ? rec.label : sh.label,
                isCurrent: k == 0,
                isSlowHandhold: rec.seconds > 1.0 / 59.0,
                isReciprocityAdjusted: rec.isAdjusted
            ))
        }
        return pairs
    }

    public static func nearestApertureIndex(targetF: Double, minIdx: Int = 0, maxIdx: Int = apertures.count - 1) -> Int {
        let targetLog = log2(max(targetF, 0.5))
        let lo = clamp(minIdx, 0, apertures.count - 1)
        let hi = clamp(maxIdx, lo, apertures.count - 1)
        var bestIdx = lo
        var bestDiff = Double.infinity
        for i in lo...hi {
            let diff = abs(log2(apertures[i].value) - targetLog)
            if diff < bestDiff {
                bestDiff = diff
                bestIdx = i
            }
        }
        return bestIdx
    }

    public static func nearestShutterIndex(targetSeconds: Double, minIdx: Int = 0, maxIdx: Int = shutters.count - 1) -> Int {
        let targetLog = log2(max(targetSeconds, 1e-6))
        let lo = clamp(minIdx, 0, shutters.count - 1)
        let hi = clamp(maxIdx, lo, shutters.count - 1)
        var bestIdx = lo
        var bestDiff = Double.infinity
        for i in lo...hi {
            let diff = abs(log2(shutters[i].seconds) - targetLog)
            if diff < bestDiff {
                bestDiff = diff
                bestIdx = i
            }
        }
        return bestIdx
    }

    public static func computeSetEV(apertureIndex: Int, shutterIndex: Int) -> Double {
        let n = apertures[clamp(apertureIndex, 0, apertures.count - 1)].value
        let t = shutters[clamp(shutterIndex, 0, shutters.count - 1)].seconds
        return log2((n * n) / t)
    }

    private static func solveProgramBase(targetEV: Double) -> (apertureIndex: Int, shutterIndex: Int) {
        let wideOpenIdx = 3 // f/1.4
        if targetEV <= 7.0 {
            let n = apertures[wideOpenIdx].value
            let t = (n * n) / pow(2.0, targetEV)
            return (wideOpenIdx, nearestShutterIndex(targetSeconds: t))
        }
        let evAbove = targetEV - 7.0
        let baseAv = log2(1.4 * 1.4)
        let targetAv = clamp(baseAv + evAbove * 0.5, baseAv, log2(16.0 * 16.0))
        let idealF = sqrt(pow(2.0, targetAv))
        let aIdx = nearestApertureIndex(targetF: idealF)
        let actualN = apertures[aIdx].value
        let t = (actualN * actualN) / pow(2.0, targetEV)
        return (aIdx, nearestShutterIndex(targetSeconds: t))
    }

    public static func calculate(
        mode: ShootingMode,
        ev100: Double,
        isoIndex: Int,
        apertureIndex: Int,
        shutterIndex: Int,
        evCompIndex: Int,
        programShiftSteps: Int = 0,
        calibrationEV: Double = 0.0,
        filterStops: Double = 0.0,
        cameraProfile: CameraProfile = .full,
        filmProfile: FilmReciprocityProfile = .none
    ) -> ExposureResult {
        let safeIsoIdx = clamp(isoIndex, 0, isos.count - 1)
        let safeCompIdx = clamp(evCompIndex, 0, evComps.count - 1)
        let iso = isos[safeIsoIdx]
        let evComp = evComps[safeCompIdx]

        let rawEV100 = ev100
        // Filter/ND blocks light -> film sees rawEV + calibration - filterStops
        let effectiveEV100 = rawEV100 + calibrationEV - filterStops
        let sceneEVAtISO = effectiveEV100 + log2(Double(iso) / 100.0)
        // Positive evComp = brighter image = more exposure = LOWER targetEV.
        let targetEV = sceneEVAtISO - evComp

        var outA = clamp(apertureIndex, cameraProfile.minApertureIndex, cameraProfile.maxApertureIndex)
        var outS = clamp(shutterIndex, cameraProfile.minShutterIndex, cameraProfile.maxShutterIndex)
        var idealT = shutters[outS].seconds
        var warning: ExposureWarning? = nil
        var appliedShift = 0
        var isShifted = false

        switch mode {
        case .program:
            let base = solveProgramBase(targetEV: targetEV)
            var aIdx = clamp(base.apertureIndex, cameraProfile.minApertureIndex, cameraProfile.maxApertureIndex)
            let clampedN = apertures[aIdx].value
            idealT = (clampedN * clampedN) / pow(2.0, targetEV)
            var sIdx = nearestShutterIndex(targetSeconds: idealT, minIdx: cameraProfile.minShutterIndex, maxIdx: cameraProfile.maxShutterIndex)
            if programShiftSteps != 0 {
                let maxPos = min(cameraProfile.maxApertureIndex - aIdx, sIdx - cameraProfile.minShutterIndex)
                let maxNeg = -min(aIdx - cameraProfile.minApertureIndex, cameraProfile.maxShutterIndex - sIdx)
                appliedShift = clamp(programShiftSteps, maxNeg, maxPos)
                aIdx += appliedShift
                sIdx -= appliedShift
                isShifted = appliedShift != 0
                idealT = shutters[sIdx].seconds
            }
            outA = aIdx
            outS = sIdx
            let diff = targetEV - computeSetEV(apertureIndex: outA, shutterIndex: outS)
            if abs(diff) > 0.35 {
                warning = diff > 0 ? .over(stops: diff) : .under(stops: abs(diff))
            }

        case .aperturePriority:
            let n = apertures[outA].value
            idealT = (n * n) / pow(2.0, targetEV)
            outS = nearestShutterIndex(targetSeconds: idealT, minIdx: cameraProfile.minShutterIndex, maxIdx: cameraProfile.maxShutterIndex)
            let minT = shutters[cameraProfile.maxShutterIndex].seconds
            let maxT = shutters[cameraProfile.minShutterIndex].seconds
            if idealT < minT {
                warning = .over(stops: log2(minT / idealT))
            } else if idealT > maxT {
                warning = .under(stops: log2(idealT / maxT))
            }

        case .shutterPriority:
            let t = shutters[outS].seconds
            idealT = t
            let idealN = sqrt(max(t * pow(2.0, targetEV), 1e-6))
            outA = nearestApertureIndex(targetF: idealN, minIdx: cameraProfile.minApertureIndex, maxIdx: cameraProfile.maxApertureIndex)
            let minN = apertures[cameraProfile.minApertureIndex].value
            let maxN = apertures[cameraProfile.maxApertureIndex].value
            if idealN > maxN {
                warning = .over(stops: 2.0 * log2(idealN / maxN))
            } else if idealN < minN {
                warning = .under(stops: 2.0 * log2(minN / idealN))
            }

        case .manual:
            break
        }

        let setEV = computeSetEV(apertureIndex: outA, shutterIndex: outS)
        let exposureEV100 = setEV - log2(Double(iso) / 100.0)
        // Negative deltaEV = underexposed/dark, positive deltaEV = overexposed/bright.
        let deltaEV = sceneEVAtISO - setEV
        let baseForRec = (mode != .manual && idealT > shutters[outS].seconds * 1.15) ? idealT : shutters[outS].seconds
        let rec = computeReciprocity(meteredSeconds: baseForRec, film: filmProfile)
        let pairs = generateEquivalentPairs(
            centerApertureIndex: outA,
            centerShutterIndex: outS,
            cameraProfile: cameraProfile,
            filmProfile: filmProfile,
            count: 5
        )

        return ExposureResult(
            mode: mode,
            isProgramShifted: isShifted,
            appliedShift: appliedShift,
            rawEV100: rawEV100,
            ev100: effectiveEV100,
            calibrationEV: calibrationEV,
            filterStops: filterStops,
            cameraProfile: cameraProfile,
            filmProfile: filmProfile,
            isLowLightWarning: rawEV100 < 5.0,
            isoIndex: safeIsoIdx,
            iso: iso,
            evCompIndex: safeCompIdx,
            evComp: evComp,
            sceneEVAtISO: sceneEVAtISO,
            targetEV: targetEV,
            setEV: setEV,
            exposureEV100: exposureEV100,
            deltaEV: deltaEV,
            apertureIndex: outA,
            aperture: apertures[outA],
            shutterIndex: outS,
            shutter: shutters[outS],
            idealShutterSeconds: idealT,
            compensatedShutterSeconds: rec.seconds,
            compensatedShutterLabel: rec.label,
            isReciprocityActive: rec.isAdjusted,
            equivalentPairs: pairs,
            warning: warning
        )
    }

    public static func matchManualShutter(ev100: Double, iso: Int, apertureIndex: Int, evComp: Double = 0.0) -> Int {
        let n = apertures[clamp(apertureIndex, 0, apertures.count - 1)].value
        let targetEV = ev100 + log2(Double(iso) / 100.0) - evComp
        let idealT = (n * n) / pow(2.0, targetEV)
        return nearestShutterIndex(targetSeconds: idealT)
    }

    public static func evToZone(spotEV100: Double, exposureEV100: Double) -> ZoneInfo {
        let raw = 5.0 + (spotEV100 - exposureEV100)
        let zone = clamp(raw, 0.0, 10.0)
        let idx = clamp(Int(zone.rounded()), 0, 10)
        return ZoneInfo(zone: zone, index: idx, roman: zoneRomans[idx], description: zoneDescriptions[idx])
    }

    public static func compareZones(spotA: Double, spotB: Double) -> ZoneComparison {
        let delta = abs(spotB - spotA)
        let mid = (spotA + spotB) / 2.0
        let slideOk = delta <= 5.0
        let negOk = delta <= 8.5
        let digOk = delta <= 11.0
        let verdict: String
        if slideOk { verdict = "适合反转片 / 负片 / 数码" }
        else if negOk { verdict = "适合彩色负片 / 数码 RAW" }
        else if digOk { verdict = "建议数码 RAW / HDR 包围" }
        else { verdict = "超出常规宽容度" }
        return ZoneComparison(deltaEV: delta, midpointEV: mid, slideOk: slideOk, negativeOk: negOk, digitalOk: digOk, verdict: verdict)
    }

    public static func assessStockFit(
        spotA: Double,
        spotB: Double,
        exposureEV100: Double,
        profile: FilmLatitudeProfile,
        stockTitle: String
    ) -> StockZoneAssessment {
        let lowEV = min(spotA, spotB)
        let highEV = max(spotA, spotB)
        // Evaluate unbounded zones. Clipping to the display scale here would hide blown highlights.
        let zLow = 5 + lowEV - exposureEV100
        let zHigh = 5 + highEV - exposureEV100
        let delta = highEV - lowEV
        let shadowsClipped = zLow < profile.shadowZoneMin - 1e-8
        let highlightsClipped = zHigh > profile.highlightZoneMax + 1e-8
        let fits = !shadowsClipped && !highlightsClipped
        // Smallest third-stop move that keeps BOTH samples within the stock window.
        let lower = ceil((profile.shadowZoneMin - zLow) * 3 - 1e-8)
        let upper = floor((profile.highlightZoneMax - zHigh) * 3 + 1e-8)
        let roundedShift = lower <= upper ? clamp(0.0, lower, upper) / 3 : 0
        let advice: String
        if fits {
            advice = "\(stockTitle) 可保留两端层次"
        } else if lower > upper {
            advice = "单次补偿难以兼顾，建议补光或包围曝光"
        } else {
            advice = highlightsClipped ? "高光有溢出风险，建议减曝" : "暗部可能丢失层次，建议加曝"
        }
        return StockZoneAssessment(
            zoneA: clamp(5 + spotA - exposureEV100, 0, 10),
            zoneB: clamp(5 + spotB - exposureEV100, 0, 10),
            deltaEV: delta,
            shadowsClipped: shadowsClipped,
            highlightsClipped: highlightsClipped,
            fitsLatitude: fits,
            recommendedShiftEV: roundedShift,
            advice: advice
        )
    }

    public static func spectralFilterAdvice(
        ambientKelvin: Int,
        stockNativeKelvin: Int,
        stockCode: String
    ) -> (needed: SpectralFilterCorrection, deltaK: Int, summary: String)? {
        let delta = ambientKelvin - stockNativeKelvin
        if stockNativeKelvin <= 3500 && ambientKelvin >= 4600 {
            return (.warming85B, delta, "\(stockCode) 日光偏冷 Δ\(delta)K · 建议 85B")
        }
        if stockNativeKelvin >= 5000 && ambientKelvin <= 3800 {
            return (.cooling80A, abs(delta), "\(stockCode) 暖灯偏黄 Δ\(abs(delta))K · 建议 80A")
        }
        return nil
    }

    public static func autoCalibrateEnlarger(
        telemetry: MeteringTelemetry,
        profile: FilmLatitudeProfile
    ) -> (printExposureEV: Double, yFilterShift: Double, mFilterShift: Double, preflashExposure: Double, summary: String) {
        let effectiveBias = telemetry.evCompEV + Double(telemetry.pushPullStops) * 0.35
        let printExposureEV = clamp(-effectiveBias * 0.45, -1.8, 1.8)

        let kelvinDiff = Double(telemetry.kelvin - profile.nativeKelvin)
        // Warm ambient (> native K) shifts Y slightly negative to cool down; cool ambient shifts Y positive to warm up.
        let yFilterShift = clamp(-(kelvinDiff / 900.0) * 1.6 + telemetry.spectralFilter.warmthDelta * 3.5, -12.0, 12.0)

        let lowerTint = telemetry.tintLabel.lowercased()
        let mFilterShift: Double
        if lowerTint.contains("绿") || lowerTint.contains("g") {
            mFilterShift = 1.8
        } else if lowerTint.contains("品") || lowerTint.contains("m") {
            mFilterShift = -1.8
        } else {
            mFilterShift = 0.0
        }

        let preflash: Double
        if let delta = telemetry.spotDeltaEV, delta > 7.5 {
            preflash = clamp((delta - 7.0) * 0.014, 0.01, 0.08)
        } else {
            preflash = 0.0
        }

        let summary = String(
            format: "放大 %+.2fEV · Y%+.1f M%+.1f%@",
            printExposureEV,
            yFilterShift,
            mFilterShift,
            preflash > 0.005 ? String(format: " · 预闪 %.3f", preflash) : ""
        )
        return (printExposureEV, yFilterShift, mFilterShift, preflash, summary)
    }

    /// Clamps desired shutter duration and ISO to iPhone hardware limits, trading ISO when shutter
    /// hits a bound to preserve the requested exposure value (EV) whenever possible.
    public static func clampHardwareExposure(
        targetShutter: Double,
        targetISO: Int,
        minDuration: Double,
        maxDuration: Double,
        minISO: Double,
        maxISO: Double
    ) -> (duration: Double, iso: Double, wasClamped: Bool) {
        let safeMinD = max(1e-6, minDuration)
        let safeMaxD = max(safeMinD, maxDuration)
        let safeMinI = max(1.0, minISO)
        let safeMaxI = max(safeMinI, maxISO)

        let rawD = max(1e-6, targetShutter)
        let rawI = max(1.0, Double(targetISO))

        var d = clamp(rawD, safeMinD, safeMaxD)
        var i = rawI
        var clamped = (abs(d - rawD) > 1e-6)

        // Compensate ISO if shutter duration was clamped
        if abs(d - rawD) > 1e-6 {
            let neededISO = rawI * (rawD / d)
            i = clamp(neededISO, safeMinI, safeMaxI)
            if abs(i - neededISO) > 0.5 { clamped = true }
        } else {
            let clampedI = clamp(rawI, safeMinI, safeMaxI)
            if abs(clampedI - rawI) > 0.5 {
                clamped = true
                // Compensate shutter if ISO was clamped
                let neededD = rawD * (rawI / clampedI)
                d = clamp(neededD, safeMinD, safeMaxD)
            }
            i = clampedI
        }

        return (duration: d, iso: i, wasClamped: clamped)
    }
}

/// Bounds in the *rotated* video buffer, after aspect fill and the film gate.
struct MeterWindow: Equatable {
    let x: Range<Int>
    let y: Range<Int>

    init(width: Int, height: Int, aspect: Double, gate: CGSize) {
        let sensor = Double(width) / Double(max(1, height))
        let ratio = aspect > 0 && aspect.isFinite ? aspect / sensor : 1
        func bounds(_ length: Int, _ fraction: Double) -> Range<Int> {
            let span = min(length, max(1, Int((Double(length) * min(1, max(0, fraction))).rounded())))
            let start = (length - span) / 2
            return start..<(start + span)
        }
        x = bounds(width, min(1, ratio) * gate.width)
        y = bounds(height, min(1, 1 / ratio) * gate.height)
    }
}

extension ExposureCalculator {
    // Protect highlights only when their separation from the scene exceeds the headroom.
    static func highlightEV(scene: Double, percentile97: Double, reference: Double) -> Double {
        let separation = log2(max(0.0005, percentile97) / max(0.0005, reference))
        return scene + max(0, separation - 2.3)
    }

    static func filteredEV(_ raw: Double, previous: Double?, interval: Double) -> Double {
        guard let previous, previous.isFinite, abs(raw - previous) < 1,
              interval > 0, interval < 0.6 else { return raw }
        let weight = 1 - exp(-interval / 0.23)
        return previous + (raw - previous) * weight
    }
}
