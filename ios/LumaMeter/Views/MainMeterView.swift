import SwiftUI

struct MainMeterView: View {
    @Binding var selectedTheme: AppTheme

    @StateObject private var camera = CameraMeteringEngine()
    @StateObject private var logStore = ExposureLogStore()

    @State private var shootingMode: ShootingMode = .aperturePriority
    @State private var meteringMode: MeteringMode = .matrix
    @State private var dialTarget: DialTarget = .aperture
    @State private var overlayMode: VisualOverlayMode = .none
    @State private var frameline: FocalFrameline = .mm24
    @State private var showHistogram: Bool = true
    @State private var opticalZoom: CGFloat = 1.0
    @State private var isZenMode: Bool = false

    @State private var cameraProfile: CameraProfile = .full
    @State private var filmProfile: FilmReciprocityProfile = .none
    @State private var filterPreset: FilterPreset = .none
    @State private var calibrationEV: Double = 0.0

    @State private var apertureIndex: Int = 9  // f/2.8
    @State private var shutterIndex: Int = 39  // 1/250
    @State private var isoIndex: Int = 6       // ISO 100
    @State private var evCompIndex: Int = 9    // 0.0 EV
    @State private var programShiftSteps: Int = 0

    @State private var aelLocked: Bool = false
    @State private var lockedEV100: Double? = nil

    @State private var spotPos = NormalizedSpot(x: 0.5, y: 0.5)
    @State private var spotA: NormalizedSpot? = nil
    @State private var spotB: NormalizedSpot? = nil
    @State private var pinPlacement: String? = nil

    @State private var showLogSheet: Bool = false
    @State private var showGearSheet: Bool = false
    @State private var showBulbSheet: Bool = false
    @State private var shutterFlash: Bool = false

    private var palette: ThemePalette { selectedTheme.palette }
    private var rawEV100: Double { (aelLocked ? lockedEV100 : nil) ?? camera.measuredEV100 }
    private var hasGearActive: Bool {
        cameraProfile != .full || filmProfile != .none || filterPreset != .none || abs(calibrationEV) >= 0.05
    }

    private var result: ExposureResult {
        ExposureCalculator.calculate(
            mode: shootingMode,
            ev100: rawEV100,
            isoIndex: isoIndex,
            apertureIndex: apertureIndex,
            shutterIndex: shutterIndex,
            evCompIndex: evCompIndex,
            programShiftSteps: programShiftSteps,
            calibrationEV: calibrationEV,
            filterStops: filterPreset.stops,
            cameraProfile: cameraProfile,
            filmProfile: filmProfile
        )
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 8) {
                // Top Telemetry Bar
                HStack(spacing: 5) {
                    telePill(icon: "sun.max", text: "\(camera.kelvin)K", accent: false)
                    telePill(icon: nil, text: "\(aelLocked ? "LOCK " : "")EV \(String(format: "%.1f", result.ev100))", accent: aelLocked)
                    Spacer()

                    Button {
                        isZenMode.toggle()
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Text(isZenMode ? "专业" : "极简")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(isZenMode ? palette.onAccent : palette.textMuted)
                            .padding(.horizontal, 8)
                            .frame(height: 27)
                            .background(isZenMode ? palette.accent : palette.surface, in: Capsule())
                            .overlay(Capsule().stroke(isZenMode ? palette.accent : palette.hairline, lineWidth: 1))
                    }

                    Button { showGearSheet = true } label: {
                        HStack(spacing: 2) {
                            Image(systemName: "gearshape").font(.system(size: 11))
                            if hasGearActive {
                                Circle().fill(palette.accentSecondary).frame(width: 5, height: 5)
                            }
                        }
                        .foregroundColor(palette.textMuted)
                        .padding(.horizontal, 7)
                        .frame(height: 27)
                        .background(palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(palette.hairline, lineWidth: 1))
                    }

                    Button { toggleAEL() } label: {
                        HStack(spacing: 3) {
                            Image(systemName: aelLocked ? "lock.fill" : "lock.open")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("AEL").font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        .foregroundColor(aelLocked ? palette.onAccent : palette.textMuted)
                        .padding(.horizontal, 9)
                        .frame(height: 28)
                        .background(aelLocked ? palette.accent : palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(aelLocked ? palette.accent : palette.hairline, lineWidth: 1))
                    }

                    Button { showLogSheet = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "book.closed")
                                .font(.system(size: 11.5))
                            Text("\(logStore.roll.entries.count)")
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(palette.onAccent)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(palette.accent, in: Capsule())
                        }
                        .foregroundColor(palette.textMuted)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .background(palette.surface, in: Capsule())
                        .overlay(Capsule().stroke(palette.hairline, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 12)

                // Optical Viewfinder
                ZStack {
                    ViewfinderView(
                        camera: camera,
                        palette: palette,
                        meteringMode: meteringMode,
                        frameline: frameline,
                        overlayMode: overlayMode,
                        exposureEV100: result.exposureEV100,
                        opticalZoom: opticalZoom,
                        filterBadge: filterPreset.stops > 0 ? "\(filterPreset.shortName) -\(Int(filterPreset.stops))" : nil,
                        showLowLightFix: result.isLowLightWarning && evCompIndex == 9,
                        isZenMode: isZenMode,
                        spotPos: $spotPos,
                        spotA: $spotA,
                        spotB: $spotB,
                        pinPlacement: $pinPlacement,
                        showHistogram: $showHistogram,
                        onCycleZoom: {
                            let next: CGFloat = opticalZoom == 1 ? 2 : (opticalZoom == 2 ? 3 : 1)
                            opticalZoom = next
                            camera.setOpticalZoom(factor: next)
                            HapticsEngine.shared.modeClick()
                        },
                        onApplyLowLightFix: {
                            evCompIndex = 11 // +0.7 EV
                            HapticsEngine.shared.latch(locked: true)
                        },
                        onAutoSwitchToSpot: {
                            meteringMode = .spot
                            camera.meteringMode = .spot
                            HapticsEngine.shared.modeClick()
                        }
                    )
                    if shutterFlash {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.75))
                            .allowsHitTesting(false)
                    }
                }
                .padding(.horizontal, 12)

                // Ansel Adams Zone 0 - X Bar (Pro mode)
                if !isZenMode {
                    let activeMeterEV = meteringMode == .spot ? camera.spotEV100 : result.ev100
                    ZoneSystemBar(
                        palette: palette,
                        activeZone: ExposureCalculator.evToZone(spotEV100: activeMeterEV, exposureEV100: result.exposureEV100),
                        exposureEV100: result.exposureEV100,
                        spotAEV100: camera.spotAEV100,
                        spotBEV100: camera.spotBEV100
                    )
                    .padding(.horizontal, 12)
                }

                // Primary Exposure Readout Deck
                VStack(spacing: 5) {
                    HStack {
                        Text(result.displayModeBadge)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(palette.onAccent)
                            .padding(.horizontal, 7)
                            .frame(height: 20)
                            .background(palette.accent, in: RoundedRectangle(cornerRadius: 4))
                        Text(result.isProgramShifted ? "程序偏移 · 等效组合切换" : shootingMode.detailDescription)
                            .font(.system(size: 11))
                            .foregroundColor(palette.textMuted)
                        Spacer()
                        if result.isReciprocityActive || result.compensatedShutterSeconds >= 1.0 {
                            Button { showBulbSheet = true } label: {
                                Text(result.isReciprocityActive ? "倒易律 \(result.compensatedShutterLabel) · 计时" : "B门计时 \(ExposureCalculator.formatSeconds(result.compensatedShutterSeconds))")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(palette.accentSecondary)
                                    .padding(.horizontal, 7)
                                    .frame(height: 20)
                                    .background(palette.accentSecondarySoft, in: RoundedRectangle(cornerRadius: 4))
                                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(palette.accentSecondary, lineWidth: 1))
                            }
                        }
                        if let warn = result.warning {
                            Text(warn.badgeText)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(palette.danger)
                                .padding(.horizontal, 7)
                                .frame(height: 20)
                                .background(palette.danger.opacity(0.16), in: RoundedRectangle(cornerRadius: 4))
                        } else if shootingMode == .manual && abs(result.deltaEV) >= 0.2 {
                            Button {
                                shutterIndex = ExposureCalculator.matchManualShutter(ev100: result.ev100, iso: result.iso, apertureIndex: apertureIndex)
                                HapticsEngine.shared.latch(locked: true)
                            } label: {
                                Label("归零", systemImage: "scope")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(palette.accentSecondary)
                                    .padding(.horizontal, 8)
                                    .frame(height: 20)
                                    .background(palette.accentSecondarySoft, in: RoundedRectangle(cornerRadius: 4))
                                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(palette.accentSecondary, lineWidth: 1))
                            }
                        }
                    }

                    HStack(spacing: 7) {
                        readoutTile(
                            title: "光圈",
                            tag: shootingMode == .shutterPriority ? "自动" : (shootingMode == .program ? (result.isProgramShifted ? "P*偏移" : "程序") : (dialTarget == .aperture ? "拨盘" : "锁定")),
                            prefix: "f/",
                            value: result.aperture.label,
                            selected: dialTarget == .aperture || (shootingMode == .program && dialTarget == .programShift)
                        ) {
                            dialTarget = shootingMode == .program ? .programShift : (shootingMode == .shutterPriority ? .evComp : .aperture)
                            HapticsEngine.shared.modeClick()
                        }

                        readoutTile(
                            title: "快门",
                            tag: shootingMode == .aperturePriority ? "自动" : (shootingMode == .program ? (result.isProgramShifted ? "P*偏移" : "程序") : (dialTarget == .shutter ? "拨盘" : "锁定")),
                            prefix: nil,
                            value: result.isReciprocityActive ? result.compensatedShutterLabel : result.shutter.label,
                            selected: dialTarget == .shutter
                        ) {
                            dialTarget = shootingMode == .program ? .programShift : (shootingMode == .aperturePriority ? .evComp : .shutter)
                            HapticsEngine.shared.modeClick()
                        }

                        readoutTile(
                            title: "ISO",
                            tag: dialTarget == .iso ? "拨盘" : "感光",
                            prefix: nil,
                            value: "\(result.iso)",
                            selected: dialTarget == .iso
                        ) {
                            dialTarget = .iso
                            HapticsEngine.shared.modeClick()
                        }
                    }

                    // Simultaneous 5-pair Equivalent Exposure Strip (Pro mode)
                    if !isZenMode {
                        HStack(spacing: 4) {
                            ForEach(result.equivalentPairs) { pair in
                                Button {
                                    if shootingMode == .program {
                                        programShiftSteps = ExposureCalculator.clamp(programShiftSteps + pair.shiftSteps, -18, 18)
                                    } else if shootingMode == .aperturePriority {
                                        apertureIndex = pair.apertureIndex
                                    } else if shootingMode == .shutterPriority {
                                        shutterIndex = pair.shutterIndex
                                    } else {
                                        apertureIndex = pair.apertureIndex
                                        shutterIndex = pair.shutterIndex
                                    }
                                    HapticsEngine.shared.dialTick()
                                } label: {
                                    VStack(spacing: 1) {
                                        Text("f/\(pair.apertureLabel)")
                                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                            .foregroundColor(pair.isCurrent ? palette.accent : palette.textPrimary)
                                        Text(pair.shutterLabel)
                                            .font(.system(size: 8.5, design: .monospaced))
                                            .foregroundColor(pair.isCurrent ? palette.accent : (pair.isSlowHandhold ? palette.accentSecondary : palette.textMuted))
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 28)
                                    .background(pair.isCurrent ? palette.accentSoft : palette.surface, in: RoundedRectangle(cornerRadius: 6))
                                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(pair.isCurrent ? palette.accent : palette.hairline, lineWidth: 1))
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 12)

                // EV Balance Needle
                ExposureNeedleView(palette: palette, isManual: shootingMode == .manual, needleEV: result.needleEV)
                    .padding(.horizontal, 12)

                // Knurled Mechanical Dial
                KnurledDialView(palette: palette, targetTitle: dialTargetTitle, onStep: stepDial)
                    .padding(.horizontal, 12)

                // P / A / S / M & Metering Selectors
                ModeSelectorBar(
                    palette: palette,
                    shootingMode: $shootingMode,
                    meteringMode: $meteringMode,
                    onModeChange: { mode in
                        shootingMode = mode
                        if mode != .program { programShiftSteps = 0 }
                        dialTarget = mode == .program ? .programShift : (mode == .aperturePriority ? .aperture : .shutter)
                        HapticsEngine.shared.modeClick()
                    },
                    onMeterChange: { meter in
                        meteringMode = meter
                        camera.meteringMode = meter
                        HapticsEngine.shared.modeClick()
                    }
                )
                .padding(.horizontal, 12)

                Spacer(minLength: 2)

                // Bottom Action & Shutter Bar
                HStack(spacing: 6) {
                    toolButton(title: "补偿", value: ExposureCalculator.formatEV(result.evComp, showPlus: true), active: dialTarget == .evComp) {
                        dialTarget = .evComp
                        HapticsEngine.shared.modeClick()
                    }
                    toolButton(title: "视觉", value: overlayMode.displayName, active: overlayMode != .none) {
                        let all = VisualOverlayMode.allCases
                        let next = all[(all.firstIndex(of: overlayMode)! + 1) % all.count]
                        overlayMode = next
                        camera.overlayMode = next
                        HapticsEngine.shared.modeClick()
                    }

                    // Shutter Log Button
                    Button(action: logShot) {
                        ZStack {
                            Circle().stroke(palette.shutterRing, lineWidth: 3).frame(width: 62, height: 62)
                            Circle().fill(palette.accent).frame(width: 50, height: 50)
                            Text("记录")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(palette.onAccent)
                        }
                    }
                    .padding(.horizontal, 4)

                    toolButton(title: "框线", value: frameline.rawValue, active: frameline != .mm24) {
                        let all = FocalFrameline.allCases
                        frameline = all[(all.firstIndex(of: frameline)! + 1) % all.count]
                        HapticsEngine.shared.modeClick()
                    }
                    toolButton(title: "风格", value: selectedTheme.shortName, active: false) {
                        let all = AppTheme.allCases
                        selectedTheme = all[(all.firstIndex(of: selectedTheme)! + 1) % all.count]
                        HapticsEngine.shared.modeClick()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
            }
        }
        .sheet(isPresented: $showLogSheet) {
            ExposureLogSheet(store: logStore, palette: palette)
        }
        .sheet(isPresented: $showGearSheet) {
            GearCalibrationSheet(
                palette: palette,
                currentMeasuredEV: rawEV100,
                cameraProfile: $cameraProfile,
                filmProfile: $filmProfile,
                filterPreset: $filterPreset,
                calibrationEV: $calibrationEV
            )
        }
        .sheet(isPresented: $showBulbSheet) {
            BulbTimerSheet(
                palette: palette,
                filmName: filmProfile == .none ? "长曝倒计时" : filmProfile.shortName,
                targetSeconds: max(1.0, result.compensatedShutterSeconds),
                meteredSeconds: max(0.5, result.idealShutterSeconds)
            )
        }
        .onHardwareVolumeButtons(up: { toggleAEL() }, down: { logShot() })
        .onAppear {
            camera.meteringMode = meteringMode
            camera.overlayMode = overlayMode
            camera.start()
            logStore.requestLocationIfNeeded()
        }
        .onDisappear {
            camera.stop()
        }
    }

    private func toggleAEL() {
        aelLocked.toggle()
        lockedEV100 = aelLocked ? camera.measuredEV100 : nil
        camera.setHardwareExposureLocked(aelLocked)
        HapticsEngine.shared.latch(locked: aelLocked)
    }

    private var dialTargetTitle: String {
        switch dialTarget {
        case .aperture: return "光圈 f/\(result.aperture.label)"
        case .shutter: return "快门 \(result.shutter.label)"
        case .iso: return "ISO \(result.iso)"
        case .evComp: return "曝光补偿 \(ExposureCalculator.formatEV(result.evComp, showPlus: true)) EV"
        case .programShift:
            return result.isProgramShifted
                ? String(format: "程序偏移 P* (%+.1f档)", Double(result.appliedShift) / 3.0)
                : "程序偏移 P*"
        }
    }

    private func stepDial(_ delta: Int) {
        let d = delta > 0 ? 1 : -1
        switch dialTarget {
        case .aperture: apertureIndex = ExposureCalculator.clamp(apertureIndex + d, 0, ExposureCalculator.apertures.count - 1)
        case .shutter: shutterIndex = ExposureCalculator.clamp(shutterIndex + d, 0, ExposureCalculator.shutters.count - 1)
        case .iso: isoIndex = ExposureCalculator.clamp(isoIndex + d, 0, ExposureCalculator.isos.count - 1)
        case .evComp: evCompIndex = ExposureCalculator.clamp(evCompIndex + d, 0, ExposureCalculator.evComps.count - 1)
        case .programShift: programShiftSteps = ExposureCalculator.clamp(programShiftSteps + d, -18, 18)
        }
        HapticsEngine.shared.dialTick()
    }

    private func logShot() {
        shutterFlash = true
        HapticsEngine.shared.shutter()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) { shutterFlash = false }

        let zoneDelta: Double?
        if let a = camera.spotAEV100, let b = camera.spotBEV100 {
            zoneDelta = (abs(b - a) * 10).rounded() / 10
        } else {
            zoneDelta = nil
        }

        logStore.addEntry(
            result: result,
            metering: meteringMode,
            kelvin: camera.kelvin,
            tintLabel: camera.tintLabel,
            focal: frameline,
            zoneDelta: zoneDelta,
            thumbnailJPEG: camera.captureSnapshotJPEG()
        )
    }

    private func telePill(icon: String?, text: String, accent: Bool) -> some View {
        HStack(spacing: 4) {
            if let icon = icon {
                Image(systemName: icon).font(.system(size: 10))
            }
            Text(text).font(.system(size: 11, weight: .semibold, design: .monospaced))
        }
        .foregroundColor(accent ? palette.accent : palette.textPrimary)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(accent ? palette.accentSoft : palette.surface, in: Capsule())
        .overlay(Capsule().stroke(accent ? palette.accent : palette.hairline, lineWidth: 1))
    }

    private func readoutTile(title: String, tag: String, prefix: String?, value: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title).font(.system(size: 10)).foregroundColor(palette.textMuted)
                    Spacer()
                    Text(tag)
                        .font(.system(size: 9, weight: selected ? .bold : .regular, design: .monospaced))
                        .foregroundColor(selected ? palette.accent : palette.textDim)
                }
                HStack(alignment: .firstTextBaseline, spacing: 1) {
                    if let prefix = prefix {
                        Text(prefix).font(.system(size: 13, weight: .medium, design: .monospaced)).foregroundColor(palette.textMuted)
                    }
                    Text(value)
                        .font(.system(size: 22, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? palette.accentSoft : palette.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? palette.accent : palette.hairline, lineWidth: 1))
        }
    }

    private func toolButton(title: String, value: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(value)
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(active ? palette.accentSecondary : palette.textPrimary)
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundColor(active ? palette.accentSecondary : palette.textMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 46)
            .background(active ? palette.accentSecondarySoft : palette.surface, in: RoundedRectangle(cornerRadius: 11))
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(active ? palette.accentSecondary : palette.hairline, lineWidth: 1))
        }
    }
}
