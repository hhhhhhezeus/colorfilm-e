import SwiftUI

struct MainMeterView: View {
    @Binding var controls: MeterControls
    @Binding var selectedTheme: AppTheme
    @ObservedObject var camera: CameraMeteringEngine
    @ObservedObject var logStore: ExposureLogStore
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @ObservedObject var studioStore: StudioProfileStore
    @Binding var filmFormat: FilmFormat
    @Binding var isFormatPortrait: Bool
    var onTransferToCamera: () -> Void
    @ObservedObject private var sound = CameraSoundEngine.shared

    private enum Panel: String, Identifiable {
        case log, gear, timer, format, film, settings
        var id: String { rawValue }
    }
    @AppStorage("colorfilm_pro_mode") private var isProMode: Bool = false
    @AppStorage("colorfilm_continuous_metering") private var isContinuousMetering: Bool = false
    @AppStorage("colorfilm_meter_grid_style") private var gridStyleRaw: String = CompositionGridStyle.none.rawValue
    @State private var panel: Panel?
    @State private var expanded = false
    @State private var analyzing = false
    @Namespace private var analysisSelection
    private enum AnalysisTab: String, CaseIterable {
        case contrast = "两点反差"
        case pairs = "等效曝光"
        case dof = "景深标尺"
    }
    @State private var analysisTab: AnalysisTab = .contrast
    @State private var dofSubjectMeters: Double = 2.0
    @State private var dofLensMM: Double? = nil
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var overlay: VisualOverlayMode = .none
    @State private var frameline: FocalFrameline = .mm24
    @AppStorage("colorfilm_meter_histogram") private var histogram = true
    @State private var heldEV: Double?
    @State private var heldKelvin: Int?
    @State private var heldTint: String?
    @State private var zoneBannerText: String? = nil
    @State private var zoneBannerTask: Task<Void, Never>?
    @State private var point = NormalizedSpot(x: 0.5, y: 0.5)
    @State private var spotA: NormalizedSpot?
    @State private var spotB: NormalizedSpot?
    @State private var placing: String?
    @AppStorage("colorfilm_camera_emoji") private var buddyEnabled = true
    @State private var meterResponse: RollBuddy.Pose?
    @State private var responseToken = 0
    @State private var toast: String?
    @State private var toastTask: Task<Void, Never>?

    private var gridStyle: CompositionGridStyle {
        CompositionGridStyle(rawValue: gridStyleRaw) ?? .none
    }
    private var palette: ThemePalette { selectedTheme.palette }
    private var activeFilm: SpektraFilmOption { SpektraFilmOption.find(spektra.activeCameraRecipe.filmStockID) }
    private var measured: Double {
        isContinuousMetering ? camera.measuredEV100 : (heldEV ?? camera.measuredEV100)
    }
    private var displayKelvin: Int {
        isContinuousMetering ? camera.kelvin : (heldKelvin ?? camera.kelvin)
    }
    private var displayTint: String {
        isContinuousMetering ? camera.tintLabel : (heldTint ?? camera.tintLabel)
    }
    private var live: Bool {
        camera.isUsingSimulatorFallback || (camera.isSessionRunning && camera.hasFirstVideoFrame && !camera.isChangingLens)
    }
    private var gearActive: Bool {
        controls.body != .full || controls.reciprocity != .none || controls.filter != .none || abs(controls.calibration) >= 0.05
    }

    var body: some View {
        let reading = controls.reading(ev100: measured)
        GeometryReader { proxy in
            let compact = proxy.size.height < 620 || proxy.size.width < 360
            let sideways = proxy.size.width > proxy.size.height && !expanded
            let axis = sideways ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            axis {
                if !sideways { header.frame(height: compact ? 46 : 54).workspacePart(.heading) }
                finder(reading)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                VStack(spacing: 0) {
                    if sideways { header.frame(height: 44).workspacePart(.heading); Spacer(minLength: 0) }
                    VStack(spacing: 0) { deck(reading, compact: compact) }
                        .workspacePart(.instruments)
                        .animation(.interpolatingSpring(stiffness: 340, damping: 28), value: analyzing)
                    if sideways { Spacer(minLength: 0) }
                    actions(reading).frame(height: compact ? 46 : 58).workspacePart(.actions)
                }
                .frame(width: sideways ? min(374, max(294, proxy.size.width * 0.48)) : nil)
                .padding(.top, sideways ? 4 : 0)
                .padding(.bottom, sideways ? 14 : 0)
                .layoutPriority(1)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.textPrimary)
        .sheet(item: $panel) { sheet in
            Group {
                switch sheet {
                case .log:
                    ExposureLogSheet(store: logStore, palette: palette)
                case .gear:
                    GearCalibrationSheet(palette: palette, currentMeasuredEV: measured, cameraProfile: $controls.body,
                                         filmProfile: $controls.reciprocity, filterPreset: $controls.filter,
                                         calibrationEV: $controls.calibration,
                                         activeStockID: activeFilm.stockID,
                                         activeStockTitle: activeFilm.title)
                case .timer:
                    BulbTimerSheet(palette: palette,
                                   filmName: controls.reciprocity == .none ? activeFilm.title : controls.reciprocity.shortName,
                                   targetSeconds: max(1, reading.compensatedShutterSeconds),
                                   meteredSeconds: max(0.5, reading.idealShutterSeconds),
                                   initialProfile: controls.reciprocity == .none ? FilmReciprocityProfile.recommended(forStockID: activeFilm.stockID) : controls.reciprocity,
                                   onSelectProfile: { controls.reciprocity = $0 })
                case .format:
                    let liveSensorAspect = verticalSizeClass == .compact
                        ? (1.0 / max(0.01, Double(camera.portraitVideoAspect)))
                        : Double(camera.portraitVideoAspect)
                    FormatPickerSheet(palette: palette, selectedFormat: $filmFormat, isPortrait: $isFormatPortrait, sensorAspect: liveSensorAspect)
                case .film:
                    FilmStockSheet(palette: palette, spektra: spektra, studioStore: studioStore, activeFormat: filmFormat)
                case .settings:
                    MeterSettingsSheet(
                        palette: palette,
                        isProMode: $isProMode,
                        selectedTheme: $selectedTheme,
                        overlay: $overlay,
                        frameline: $frameline,
                        gridStyle: Binding(
                            get: { gridStyle },
                            set: { gridStyleRaw = $0.rawValue }
                        ),
                        histogram: $histogram,
                        soundEnabled: $sound.isSoundEnabled,
                        canChangeFrameline: camera.activeLens == .wide,
                        ev100: measured,
                        kelvin: displayKelvin,
                        tintLabel: displayTint,
                        live: live,
                        canResetBias: controls.mode != .manual && controls.bias != 9,
                        onResetBias: {
                            controls.bias = 9
                            camera.applyExposureBias(0)
                        },
                        onOpenGear: { panel = .gear },
                        onOpenTimer: { panel = .timer },
                        onHandoff: { handoff(controls.reading(ev100: measured)) },
                        onQuickShoot: { quickShoot(controls.reading(ev100: measured)) }
                    )
                }
            }
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .onChange(of: spektra.activeCameraRecipe.filmStockID, initial: true) { _, _ in syncFilm() }
        .onChange(of: spektra.activeCameraRecipe.pushPullStops) { _, _ in syncFilm() }
        .onChange(of: overlay) { _, mode in camera.overlayMode = mode }
        .onChange(of: controls.bias) { _, newBias in
            if controls.mode != .manual {
                let ev = Double(newBias - 9) / 3.0
                camera.applyExposureBias(ev)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lumaVolumeUp)) { _ in
            if panel == nil { logShot(reading) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lumaVolumeDown)) { _ in
            if panel == nil { toggleContinuousMetering() }
        }
        .onAppear {
            if controls.mode == .program || controls.mode == .manual {
                let current = controls.reading(ev100: measured)
                controls.setMode(.aperturePriority, from: current)
            }
            HapticsEngine.shared.prepareMeter()
            camera.meteringMode = controls.metering
            camera.overlayMode = overlay
            point = camera.spotPos
            camera.applyExposureBias(Double(controls.bias - 9) / 3)
        }
        .onChange(of: camera.activeLens) { _, _ in
            heldEV = nil
            heldKelvin = nil
            heldTint = nil
            camera.applyExposureBias(Double(controls.bias - 9) / 3)
        }
        .onDisappear {
            meterResponse = nil
            toastTask?.cancel()
            zoneBannerTask?.cancel()
            toast = nil
            zoneBannerText = nil
            camera.applyExposureBias(0)
            camera.overlayMode = .none
            clearPins()
        }
    }

    @ViewBuilder
    private func deck(_ reading: ExposureResult, compact: Bool) -> some View {
        if expanded {
            compactReadout(reading)
        } else {
            if !analyzing {
                ModeSelectorBar(palette: palette, reading: reading, kelvin: displayKelvin,
                            live: live, locked: !isContinuousMetering && heldEV != nil, compact: compact) { mode in
                    let nextMode: ShootingMode = mode == .shutterPriority ? .shutterPriority : .aperturePriority
                    controls.setMode(nextMode, from: reading)
                    camera.applyExposureBias(Double(controls.bias - 9) / 3.0)
                    analyzing = false
                    placing = nil
                    notify(nextMode == .aperturePriority ? "光圈优先 · 拨轮调光圈" : "快门优先 · 拨轮调快门")
                    HapticsEngine.shared.modeClick()
                }
            }
            if analyzing {
                analysis(reading, compact: compact)
                    .frame(height: compact ? 188 : 218)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                MeterReadout(
                    reading: reading,
                    target: controls.target,
                    daylight: selectedTheme == .daylight,
                    live: live,
                    compact: compact,
                    onSelect: { field in
                        guard live || field == controls.target else { return }
                        let previous = controls.mode
                        controls.select(field, from: reading)
                        if previous != controls.mode { notify(controls.mode.shortTitle + "优先") }
                        HapticsEngine.shared.modeClick()
                    },
                    isoUnlocked: controls.isoUnlocked,
                    onTapISO: {
                        if controls.isoUnlocked { controls.select(.iso, from: reading) }
                        else { panel = .film }
                        HapticsEngine.shared.modeClick()
                    },
                    onToggleISO: {
                        withAnimation(.smooth(duration: 0.24)) { controls.toggleISOLock() }
                        HapticsEngine.shared.latch(locked: !controls.isoUnlocked)
                        notify(controls.isoUnlocked ? "拨轮调节 ISO · 长按恢复胶片设定" : "已恢复胶片感光度")
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.98)))
                let scale = controls.scale(for: reading)
                KnurledDialView(palette: palette, scale: scale) { step in
                    controls.tune(to: step, on: scale)
                    HapticsEngine.shared.dialTick()
                }
                .id(scale.target)
                .padding(.top, compact ? 2 : 8)
            }
        }
    }

    private var header: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 1) {
                ColorFilmBrandBadge(size: 16.5, lightOnDark: palette.preferredColorScheme == .dark, textColor: palette.textPrimary,
                                    onSecretTrigger: { studioStore.triggerSecretSpectrum() },
                                    onLongPressTrigger: { studioStore.triggerStarTrail() })
                Button { panel = .film } label: {
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 1.5).fill(stockColor).frame(width: 4, height: 12)
                        Text(activeFilm.title)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(palette.textDim)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("选择胶片")
            }
            .modifier(AutoRollIndicator(format: filmFormat, film: activeFilm, back: studioStore.filmBack(activeFilm.stockID, filmFormat)))
            Spacer(minLength: 6)
            Button { panel = .format } label: {
                Text(filmFormat.rawValue).font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 4).frame(minWidth: 46, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("画幅 " + filmFormat.rawValue)
            Button { panel = .log } label: {
                Image(systemName: "book.closed").frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("测光记录")
            settings
        }
        .font(.system(size: 18, weight: .medium))
        .padding(.leading, 18).padding(.trailing, 6)
    }

    private var stockColor: Color {
        if spektra.activeCameraRecipe.monochrome { return .gray }
        if activeFilm.stockID.hasPrefix("fuji") { return Color(hex: 0x4F9970) }
        return activeFilm.category == .cinema ? Color(hex: 0xCF6649) : Color(hex: 0xE9B143)
    }

    private var settings: some View {
        Button {
            panel = .settings
            HapticsEngine.shared.modeClick()
        } label: {
            Image(systemName: "slider.horizontal.3")
                .foregroundStyle(gearActive || overlay != .none || isProMode ? palette.accentSecondary : palette.textPrimary)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("测光设置")
    }

    private func finder(_ reading: ExposureResult) -> some View {
        ViewfinderView(camera: camera, metering: controls.metering, frameline: frameline,
                       format: filmFormat, portrait: isFormatPortrait, overlay: overlay,
                       referenceEV: reference(for: reading),
                       isContinuousMetering: isContinuousMetering,
                       isReadingHeld: heldEV != nil,
                       gridStyle: gridStyle,
                       previewExposureShiftEV: controls.mode == .manual ? 0 : reading.evComp,
                       placedZoneBanner: zoneBannerText,
                       histogram: histogram, expanded: expanded, point: $point,
                       spotA: $spotA, spotB: $spotB, placing: $placing,
                       onMeter: { meter in
                           if controls.metering == .spot && meter != .spot {
                               camera.updateSpotMeteringPOI(NormalizedSpot(x: 0.5, y: 0.5))
                           }
                           controls.metering = meter
                           camera.meteringMode = meter
                           HapticsEngine.shared.modeClick()
                       }, onToggleContinuous: { toggleContinuousMetering() }, onExpand: {
                           expanded.toggle()
                           placing = !expanded && analyzing && analysisTab == .contrast ? nextPin : nil
                           HapticsEngine.shared.modeClick()
                       })
            .overlay(alignment: .top) {
                if let toast {
                    Text(toast).font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white).padding(.horizontal, 12).padding(.vertical, 7)
                        .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 6))
                        .padding(.top, 50).allowsHitTesting(false)
                } else if live {
                    notices(reading).padding(.top, 48)
                }
            }
    }

    private func notices(_ reading: ExposureResult) -> some View {
        let correction = spektra.activeCameraRecipe.spectralFilter
        let suggestion = ExposureCalculator.spectralFilterAdvice(
            ambientKelvin: displayKelvin, stockNativeKelvin: activeFilm.latitudeProfile.nativeKelvin,
            stockCode: activeFilm.code)?.needed
        return HStack(spacing: 6) {
            if let warning = reading.warning {
                Text(warning.badgeText).foregroundStyle(.white)
                    .padding(6).background(palette.accent, in: RoundedRectangle(cornerRadius: 4))
            }
            if controls.filter != .none {
                notice(controls.filter.shortName + " −" + String(Int(controls.filter.stops))) { panel = .gear }
            }
            if reading.compensatedShutterSeconds >= 1 {
                notice("B 门 " + reading.compensatedShutterLabel) { panel = .timer }
            } else if reading.isLowLightWarning && controls.bias == 9 && controls.mode != .manual {
                notice("暗光 +0.7") { controls.bias = 11 }
            }
            if correction != .none || suggestion != nil {
                let enabled = correction != .none
                let filter = enabled ? correction : (suggestion ?? .none)
                notice((enabled ? "✓ " : "建议 ") + filter.shortName) {
                    spektra.activeCameraRecipe.spectralFilter = enabled ? .none : filter
                    HapticsEngine.shared.modeClick()
                }
            }
        }
        .font(.system(size: 12, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
        .padding(.horizontal, 10)
    }

    private func notice(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).foregroundStyle(Color(hex: 0xFFDC99)).padding(7)
                .background(.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 4))
        }
    }

    private func compactReadout(_ r: ExposureResult) -> some View {
        Button { expanded = false } label: {
            HStack(spacing: 11) {
                Text(r.displayModeBadge).foregroundStyle(palette.accentSecondary)
                if live {
                    Text(verbatim: "ƒ/" + r.aperture.label)
                    Text(verbatim: shutterText(r))
                    Text(verbatim: "ISO " + String(r.iso))
                    Spacer(minLength: 0)
                    Text(String(format: "EV %.1f", r.ev100)).foregroundStyle(palette.textMuted)
                } else {
                    Text("等待测光")
                    Spacer()
                }
                Image(systemName: "chevron.up").font(.caption)
            }
            .font(.system(size: 16, weight: .semibold, design: .monospaced))
            .lineLimit(1).minimumScaleFactor(0.7)
            .padding(.horizontal, 18).frame(height: 46).contentShape(Rectangle())
        }
    }

    private func actions(_ r: ExposureResult) -> some View {
        HStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? nil : .smooth(duration: 0.32)) {
                    analyzing = expanded || !analyzing
                    expanded = false
                    analysisTab = .contrast
                    placing = analyzing ? nextPin : nil
                    if !analyzing { clearPins() }
                }
                HapticsEngine.shared.modeClick()
            } label: {
                actionLabel(analyzing && !expanded ? "曝光" : "分析",
                            image: analyzing && !expanded ? "dial.medium" : "chart.bar.xaxis",
                            tint: palette.accentSecondary)
            }.accessibilityHint("切换曝光读数和双点反差分析")
                .disabled(!live && !analyzing).opacity(live || analyzing ? 1 : 0.5)
            Button { logShot(r) } label: {
                HStack(spacing: 7) {
                    ZStack {
                        if buddyEnabled, let meterResponse {
                            RollBuddySticker(pose: meterResponse, duration: 0.94)
                                .id(responseToken)
                        } else {
                            Image(systemName: "scope").fontWeight(.bold).foregroundStyle(BrandColor.coral)
                        }
                    }
                    .frame(width: 31, height: 31)
                    Text(meterResponse == nil ? "测光" : (isContinuousMetering ? "已记录" : "已锁定"))
                        .lineLimit(1).minimumScaleFactor(0.72)
                        .foregroundStyle(palette.background)
                }
                .font(.system(size: 15, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(palette.textPrimary, in: Capsule())
                .shadow(color: BrandColor.cream.opacity(0.14), radius: 6, y: 2)
                .frame(height: 44)
            }
            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
            .accessibilityLabel("测光")
            .task(id: responseToken) {
                guard responseToken > 0 else { return }
                try? await Task.sleep(for: .milliseconds(1120))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.18)) { meterResponse = nil }
            }
            .disabled(!live).opacity(live ? 1 : 0.5)
            Button { handoff(r) } label: {
                actionLabel("带入拍摄", image: "camera", tint: palette.accentTertiary)
            }.disabled(!live).opacity(live ? 1 : 0.5)
        }
        .padding(.horizontal, 6)
    }

    private func actionLabel(_ label: String, image: String, tint: Color? = nil) -> some View {
        HStack(spacing: 6) {
            Image(systemName: image)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(tint ?? palette.textPrimary)
            Text(label).font(.system(size: 13, weight: .medium)).lineLimit(1).minimumScaleFactor(0.86)
        }
        .frame(maxWidth: .infinity, minHeight: 44).contentShape(Rectangle())
    }

    // Spot samples are measured before the filter and calibration correction.
    private func reference(for r: ExposureResult) -> Double {
        r.exposureEV100 - r.calibrationEV + r.filterStops
    }

    private func analysis(_ r: ExposureResult, compact: Bool) -> some View {
        let ref = reference(for: r)
        let a = spotA == nil ? nil : camera.spotAEV100
        let b = spotB == nil ? nil : camera.spotBEV100
        let profile = activeFilm.latitudeProfile
        let current = ExposureCalculator.evToZone(spotEV100: measured, exposureEV100: ref)
        return VStack(spacing: compact ? 1 : 6) {
            HStack(spacing: 8) {
                HStack(spacing: 0) {
                    ForEach(AnalysisTab.allCases, id: \.rawValue) { tab in
                        Button {
                            guard analysisTab != tab else { return }
                            withAnimation(reduceMotion ? nil : .smooth(duration: 0.26)) {
                                analysisTab = tab
                                placing = (tab == .contrast) ? nextPin : nil
                            }
                            HapticsEngine.shared.dialTick()
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(analysisTab == tab ? palette.textPrimary : palette.textMuted)
                                .frame(maxWidth: .infinity, minHeight: 30)
                                .background {
                                    if analysisTab == tab {
                                        Capsule().fill(palette.surface)
                                            .matchedGeometryEffect(id: "panel", in: analysisSelection)
                                    }
                                }
                                .frame(height: 40).contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(analysisTab == tab ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 3)
                .background(Capsule().fill(palette.surfaceSecondary).frame(height: 36))
                .frame(maxWidth: 238)
                Spacer(minLength: 0)
                let trailingText: String = {
                    switch analysisTab {
                    case .contrast: return spotDifference.map { String(format: "Δ %.1f EV", $0) } ?? "Δ — EV"
                    case .pairs: return "ISO \(r.iso)"
                    case .dof: return "ƒ/\(r.aperture.label)"
                    }
                }()
                Text(verbatim: trailingText)
                    .font(.system(size: 14, weight: .bold, design: .monospaced))
                    .contentTransition(.numericText())
                    .animation(.smooth(duration: 0.18), value: spotDifference)
                    .foregroundStyle(palette.textPrimary)
            }.frame(height: 39)
            switch analysisTab {
            case .pairs:
                equivalents(r)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .dof:
                dofScale(r)
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            case .contrast:
                VStack(spacing: 1) {
                    HStack(spacing: 4) {
                        pinButton("A", ev: a)
                        pinButton("B", ev: b)
                        Button { clearPins(); placing = "A" } label: {
                            Image(systemName: "arrow.counterclockwise").frame(width: 42, height: 44)
                        }.accessibilityLabel("重新选择暗部与亮部")
                    }
                    ZoneSystemBar(palette: palette, activeZone: current, exposureEV100: ref,
                                  spotAEV100: a, spotBEV100: b, latitudeProfile: profile) { index in
                        guard (2...8).contains(index) else {
                            notify("补偿范围为 ±3 EV，请选 II 到 VIII 区")
                            return
                        }
                        controls.bias = 9 + (index - 5) * 3
                        HapticsEngine.shared.meterTick()
                        showZoneBanner("中灰移至 Zone " + ExposureCalculator.zoneRomans[index])
                    }
                    analysisAdvice(a: a, b: b, reference: ref, reading: r)
                        .frame(height: 42)
                }
                .transition(.opacity.combined(with: .move(edge: .leading)))
            }
        }
        .font(.system(size: 12)).foregroundStyle(palette.textMuted)
        .padding(.horizontal, compact ? 12 : 17)
        .lineLimit(1).minimumScaleFactor(0.72)
        .animation(reduceMotion ? nil : .smooth(duration: 0.28), value: analysisTab)
        .clipped()
    }

    @ViewBuilder
    private func analysisAdvice(a: Double?, b: Double?, reference ref: Double, reading: ExposureResult) -> some View {
        if let a, let b {
            let fit = ExposureCalculator.assessStockFit(spotA: a, spotB: b, exposureEV100: ref,
                                                       profile: activeFilm.latitudeProfile, stockTitle: activeFilm.title)
            HStack(spacing: 6) {
                Text(fit.advice).lineLimit(2).foregroundStyle(fit.fitsLatitude ? palette.ok : palette.textPrimary)
                Spacer(minLength: 0)
                if let bias = fittingBias(fit: fit, a: a, b: b, ev: reading.rawEV100) {
                    Button {
                        withAnimation(.smooth(duration: 0.26)) { controls.bias = bias }
                        HapticsEngine.shared.latch(locked: true)
                    } label: {
                        Text(String(format: "调整 %+.1f EV", Double(bias - controls.bias) / 3))
                            .fontWeight(.semibold).foregroundStyle(palette.accentSecondary)
                            .padding(.horizontal, 9).frame(height: 32)
                            .background(palette.accentSecondarySoft, in: Capsule())
                    }
                }
            }
        } else {
            HStack(spacing: 5) {
                Capsule().fill(palette.accentTertiary).frame(width: 14, height: 3)
                Text(String(format: "胶片宽容度 %.1f 档", activeFilm.latitudeProfile.usableStops))
                Spacer(minLength: 2)
                Text("点灰阶调整中灰位置")
            }
        }
    }

    // Re-evaluate using real aperture/shutter steps and the selected body's limits.
    private func fittingBias(fit: StockZoneAssessment, a: Double, b: Double, ev: Double) -> Int? {
        guard controls.mode != .manual, abs(fit.recommendedShiftEV) > 0.01 else { return nil }
        let first = controls.bias + Int((fit.recommendedShiftEV * 3).rounded())
        let sign = first > controls.bias ? 1 : -1
        for index in [first, first + sign] where ExposureCalculator.evComps.indices.contains(index) {
            var candidate = controls
            candidate.bias = index
            let newReference = reference(for: candidate.reading(ev100: ev))
            let profile = activeFilm.latitudeProfile
            if 5 + min(a, b) - newReference >= profile.shadowZoneMin - 1e-8 &&
                5 + max(a, b) - newReference <= profile.highlightZoneMax + 1e-8 { return index }
        }
        return nil
    }

    private func equivalents(_ r: ExposureResult) -> some View {
        VStack(spacing: 10) {
            HStack {
                Text("大光圈").foregroundStyle(palette.accentSecondary)
                Spacer()
                Text("等效组合").fontWeight(.medium).foregroundStyle(palette.textPrimary)
                Spacer()
                Text("小光圈").foregroundStyle(palette.accentSecondary)
            }
            HStack(spacing: 0) {
                ForEach(r.equivalentPairs) { pair in
                    Button {
                        controls.apply(pair, to: r)
                        HapticsEngine.shared.dialTick()
                    } label: {
                        VStack(spacing: 2) {
                            Text(verbatim: "ƒ/" + pair.apertureLabel)
                            Text(verbatim: pair.shutterLabel)
                        }
                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(pair.isCurrent ? palette.accentSecondary : palette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(pair.isCurrent ? palette.accentSecondarySoft : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .accessibilityLabel("等效曝光，光圈 " + pair.apertureLabel + "，快门 " + pair.shutterLabel)
                }
            }
            Text("轻点选用组合，快门越快，越容易凝固动作。").lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var usesGuide: Bool { camera.activeLens == .wide && frameline != .mm24 }

    private var activeDOFLensMM: Double {
        let lensMM = usesGuide ? frameline.focalLengthMM : camera.optics.equivalent(camera.activeLens)
        return dofLensMM ?? (filmFormat == .f135 ? lensMM : filmFormat.defaultLensMM)
    }

    private var dofLensChoices: [Double] {
        switch filmFormat {
        case .f135: return [28, 35, 50, 85]
        case .xpan: return [30, 45, 90]
        case .f645, .f6x6, .f6x7: return [50, 80, 90, 110]
        case .f4x5: return [90, 150, 210]
        }
    }

    private func dofScale(_ r: ExposureResult) -> some View {
        let focal = activeDOFLensMM
        let dof = ExposureCalculator.computeDepthOfField(
            focalLengthMM: focal,
            aperture: r.aperture.value,
            subjectMeters: dofSubjectMeters,
            format: filmFormat
        )
        let maxScaleM = max(12.0, dof.hyperfocalMeters * 1.4)
        func norm(_ meters: Double?) -> CGFloat {
            guard let m = meters, m.isFinite else { return 1.0 }
            let clamped = max(0.3, min(maxScaleM, m))
            return CGFloat((log(clamped) - log(0.3)) / (log(maxScaleM) - log(0.3)))
        }
        let nearFrac = norm(dof.nearMeters)
        let focusFrac = norm(dof.subjectMeters)
        let farFrac = norm(dof.farMeters)
        let distances: [Double] = [0.8, 1.5, 2.0, 3.0, 5.0]

        return VStack(spacing: 8) {
            // Top row: lens focal chips + 1-tap hyperfocal button
            HStack(spacing: 5) {
                ForEach(dofLensChoices, id: \.self) { mm in
                    let active = abs(focal - mm) < 0.5
                    Button {
                        dofLensMM = mm
                        HapticsEngine.shared.dialTick()
                    } label: {
                        Text("\(Int(mm))")
                            .font(.system(size: 11, weight: active ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(active ? palette.onAccent : palette.textPrimary)
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(active ? palette.accent : palette.surfaceSecondary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 4)
                Button {
                    withAnimation(.smooth(duration: 0.22)) {
                        dofSubjectMeters = dof.hyperfocalMeters
                    }
                    HapticsEngine.shared.latch(locked: true)
                } label: {
                    Text("H = \(ExposureCalculator.formatDistance(dof.hyperfocalMeters))")
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(dof.isInfinitySharp ? BrandColor.obsidian : BrandColor.teal)
                        .padding(.horizontal, 9)
                        .frame(height: 26)
                        .background(dof.isInfinitySharp ? BrandColor.teal : palette.surfaceSecondary, in: Capsule())
                        .overlay(Capsule().stroke(BrandColor.teal.opacity(0.55), lineWidth: 0.8))
                }
                .buttonStyle(.plain)
            }

            // Engraved vintage lens-barrel DOF bar
            VStack(spacing: 4) {
                GeometryReader { geo in
                    let w = geo.size.width
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(palette.surfaceSecondary)
                            .frame(height: 10)
                        Capsule()
                            .fill(BrandColor.teal.opacity(0.72))
                            .frame(width: max(6, (farFrac - nearFrac) * w), height: 10)
                            .offset(x: nearFrac * w)
                        Circle()
                            .fill(BrandColor.amber)
                            .frame(width: 12, height: 12)
                            .shadow(color: .black.opacity(0.3), radius: 2)
                            .offset(x: focusFrac * w - 6)
                    }
                }
                .frame(height: 14)

                HStack {
                    Text("近 \(ExposureCalculator.formatDistance(dof.nearMeters))")
                    Spacer()
                    Text("清晰 \(ExposureCalculator.formatDistance(dof.nearMeters)) — \(ExposureCalculator.formatDistance(dof.farMeters))")
                        .fontWeight(.semibold)
                        .foregroundStyle(palette.textPrimary)
                    Spacer()
                    Text("远 \(ExposureCalculator.formatDistance(dof.farMeters))")
                }
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(palette.textMuted)
            }

            // Quick subject distance chips
            HStack(spacing: 5) {
                ForEach(distances, id: \.self) { dist in
                    let active = abs(dofSubjectMeters - dist) < 0.08
                    Button {
                        withAnimation(.smooth(duration: 0.2)) { dofSubjectMeters = dist }
                        HapticsEngine.shared.dialTick()
                    } label: {
                        Text(ExposureCalculator.formatDistance(dist))
                            .font(.system(size: 10.5, weight: active ? .bold : .medium, design: .monospaced))
                            .foregroundStyle(active ? palette.onAccent : palette.textPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 26)
                            .background(active ? palette.accentSecondary : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    withAnimation(.smooth(duration: 0.2)) { dofSubjectMeters = dof.hyperfocalMeters }
                    HapticsEngine.shared.latch(locked: true)
                } label: {
                    Text("超焦距")
                        .font(.system(size: 10.5, weight: dof.isInfinitySharp ? .bold : .medium))
                        .foregroundStyle(dof.isInfinitySharp ? BrandColor.obsidian : BrandColor.teal)
                        .frame(maxWidth: .infinity)
                        .frame(height: 26)
                        .background(dof.isInfinitySharp ? BrandColor.teal : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }

            Text(String(format: "%@ · %dmm · CoC %.3fmm · 轻点超焦距直达 ∞", filmFormat.rawValue, Int(focal), dof.circleOfConfusionMM))
                .font(.system(size: 9.5, design: .monospaced))
                .foregroundStyle(palette.textDim)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func pinButton(_ pin: String, ev: Double?) -> some View {
        Button {
            withAnimation(.smooth(duration: 0.2)) { placing = pin }
            HapticsEngine.shared.modeClick()
        } label: {
            HStack(spacing: 7) {
                Text(pin).font(.system(size: 14, weight: .bold, design: .monospaced))
                    .foregroundStyle(Color.black).frame(width: 24, height: 24)
                    .background(pin == "A" ? Color(hex: 0xFFD184) : .white, in: Circle())
                Text(ev.map { String(format: "%.1f EV", $0) } ?? (pin == "A" ? "选暗部" : "选亮部"))
                    .font(.system(size: 13, weight: .medium)).monospacedDigit()
            }
            .foregroundStyle(placing == pin ? palette.accentSecondary : palette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(placing == pin ? palette.accentSecondarySoft : .clear, in: RoundedRectangle(cornerRadius: 7))
        }
    }

    private var nextPin: String? { spotA == nil ? "A" : (spotB == nil ? "B" : nil) }

    private func clearPins() {
        placing = nil
        spotA = nil
        spotB = nil
        camera.spotA = nil
        camera.spotB = nil
    }

    private func syncFilm() {
        controls.syncStock(id: activeFilm.stockID, nativeISO: activeFilm.latitudeProfile.nativeISO,
                           push: spektra.activeCameraRecipe.pushPullStops)
    }

    private func toggleContinuousMetering() {
        isContinuousMetering.toggle()
        if isContinuousMetering {
            heldEV = nil
            heldKelvin = nil
            heldTint = nil
            notify("已开启连续测光")
        } else {
            heldEV = camera.measuredEV100
            heldKelvin = camera.kelvin
            heldTint = camera.tintLabel
            notify("已切换为单次测光 · 点击「测光」更新")
        }
        HapticsEngine.shared.modeClick()
    }

    private func showZoneBanner(_ text: String) {
        zoneBannerTask?.cancel()
        withAnimation(.easeInOut(duration: 0.16)) { zoneBannerText = text }
        zoneBannerTask = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(2.0)) } catch { return }
            withAnimation(.easeInOut(duration: 0.25)) { zoneBannerText = nil }
        }
    }

    private var spotDifference: Double? {
        guard spotA != nil, spotB != nil, let a = camera.spotAEV100, let b = camera.spotBEV100 else { return nil }
        return abs(b - a)
    }

    private func shutterText(_ r: ExposureResult) -> String {
        r.isReciprocityActive ? r.compensatedShutterLabel : r.shutter.label
    }

    private func handoff(_ r: ExposureResult) {
        guard live else { return }
        spektra.activeMeterHandoff = MeteringTelemetry(
            measuredEV100: r.ev100, exposureEV100: r.exposureEV100, evCompEV: r.evComp,
            kelvin: displayKelvin, tintLabel: displayTint, apertureLabel: r.aperture.label,
            shutterLabel: shutterText(r), iso: r.iso, meteringModeName: controls.metering.displayName,
            spotDeltaEV: spotDifference, pushPullStops: spektra.activeCameraRecipe.pushPullStops,
            spectralFilter: spektra.activeCameraRecipe.spectralFilter,
            shutterSeconds: r.compensatedShutterSeconds
        )
        spektra.activeCameraRecipe.exposureEV = ExposureCalculator.clamp(r.evComp, -2, 2)
        spektra.activeCameraRecipe.filmFormat = filmFormat
        spektra.activeCameraRecipe.isFormatPortrait = isFormatPortrait
        if spektra.activeCameraRecipe.filmEdgeEnabled { spektra.activeCameraRecipe.syncFilmEdgeToFormat() }
        if controls.mode == .manual || (!isContinuousMetering && heldEV != nil) {
            camera.applyHardwareManualExposure(shutterSeconds: r.compensatedShutterSeconds, iso: r.iso)
        }
        onTransferToCamera()
    }

    private func quickShoot(_ r: ExposureResult) {
        guard live, !camera.isCapturingPhoto, !camera.isChangingLens else { return }
        logStore.requestLocationIfNeeded()
        var recipe = spektra.activeCameraRecipe
        recipe.exposureEV = ExposureCalculator.clamp(r.evComp, -2, 2)
        recipe.filmFormat = filmFormat
        recipe.isFormatPortrait = isFormatPortrait
        if recipe.filmEdgeEnabled { recipe.syncFilmEdgeToFormat() }
        let kelvin = displayKelvin
        let tint = displayTint
        let focalLabel = camera.focalLabel(for: camera.activeLens)
        let exifSummary = "EV\(String(format: "%.1f", r.ev100)) · \(kelvin)K"
        let telemetry = MeteringTelemetry(
            measuredEV100: r.ev100, exposureEV100: r.exposureEV100, evCompEV: r.evComp,
            kelvin: kelvin, tintLabel: tint, apertureLabel: r.aperture.label,
            shutterLabel: shutterText(r), iso: r.iso, meteringModeName: controls.metering.displayName,
            spotDeltaEV: spotDifference, pushPullStops: recipe.pushPullStops,
            spectralFilter: recipe.spectralFilter, shutterSeconds: r.compensatedShutterSeconds
        )
        #if os(iOS)
        HapticsEngine.shared.prepareShutter()
        camera.captureHighResPhoto(onRelease: { _ in
            HapticsEngine.shared.shutter()
            sound.playHasselbladShutter(withFilmWind: true)
        }) { result in
            switch result {
            case .failure(let err):
                notify("直拍失败：\(err.localizedDescription)")
            case .success(let capture):
                var shotRecipe = recipe
                shotRecipe.flashShot = capture.flashFired
                let finalExif = capture.flashFired ? (exifSummary + " · ⚡") : exifSummary
                let format = shotRecipe.filmFormat ?? filmFormat
                let back = studioStore.filmBack(shotRecipe.filmStockID, format)
                let queued = spektra.enqueueCameraCapture(
                    rawImage: capture.image, encodedSource: capture.encoded,
                    exposedBack: back.nextExposure(format),
                    recipe: shotRecipe,
                    captureDate: Date(),
                    exifSummary: finalExif,
                    telemetry: telemetry,
                    meterResult: r,
                    focalLabel: focalLabel,
                    darkroomStore: darkroomStore,
                    logStore: logStore,
                    maxLongEdge: 2048
                )
                if queued {
                    studioStore.recordShutter(stockID: shotRecipe.filmStockID, format: format)
                    notify("已按测光直拍，后台显影中")
                }
            }
        }
        #endif
    }

    private func logShot(_ r: ExposureResult) {
        guard live else { return }
        logStore.requestLocationIfNeeded()
        // Sample fresh sensor EV, lock immediately in single-shot mode (no white flash!)
        let freshEV = camera.measuredEV100
        let freshKelvin = camera.kelvin
        let freshTint = camera.tintLabel
        if !isContinuousMetering {
            heldEV = freshEV
            heldKelvin = freshKelvin
            heldTint = freshTint
        }
        let freshReading = controls.reading(ev100: freshEV)
        studioStore.recordMeterReading()
        HapticsEngine.shared.meterConfirmation()
        logStore.addEntry(result: freshReading, metering: controls.metering, kelvin: freshKelvin, tintLabel: freshTint,
                          focal: usesGuide ? frameline.rawValue : camera.focalLabel(for: camera.activeLens),
                          zoneDelta: spotDifference.map { ($0 * 10).rounded() / 10 },
                          thumbnailJPEG: camera.captureSnapshotJPEG(aspectRatio: filmFormat.aspectRatio(isPortrait: isFormatPortrait)),
                          filmFormat: filmFormat.rawValue, filmStock: activeFilm.title)
        responseToken &+= 1
        meterResponse = freshEV < 3 ? .sleep : (freshEV > 13 ? .stars : .focus)
    }

    private func notify(_ text: String) {
        toastTask?.cancel()
        toast = text
        toastTask = Task { @MainActor in
            do { try await Task.sleep(for: .seconds(1.6)) } catch { return }
            toast = nil
        }
    }
}

private struct MeterSettingsSheet: View {
    let palette: ThemePalette
    @Binding var isProMode: Bool
    @Binding var selectedTheme: AppTheme
    @Binding var overlay: VisualOverlayMode
    @Binding var frameline: FocalFrameline
    @Binding var gridStyle: CompositionGridStyle
    @Binding var histogram: Bool
    @Binding var soundEnabled: Bool
    @AppStorage("colorfilm_feedback") private var feedback = true
    let canChangeFrameline: Bool
    let ev100: Double
    let kelvin: Int
    let tintLabel: String
    let live: Bool
    let canResetBias: Bool
    let onResetBias: () -> Void
    let onOpenGear: () -> Void
    let onOpenTimer: () -> Void
    let onHandoff: () -> Void
    let onQuickShoot: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle(isOn: $isProMode) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("PRO 专业模式").font(.subheadline.weight(.bold))
                            Text("解锁暗房放大机/质感精调、AF/AE 分离、锁快门、迫冲与高阶辅助工具")
                                .font(.caption2).foregroundStyle(.secondary)
                        }
                    }
                    .tint(palette.accent)
                }

                if live {
                    Section("当前传感器读数") {
                        HStack {
                            Text(String(format: "EV₁₀₀ %.1f", ev100))
                            Spacer()
                            Text("\(kelvin) K · \(tintLabel)").foregroundStyle(.secondary)
                        }
                        .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    }
                }

                Section("取景显示") {
                    Picker("构图参考线", selection: $gridStyle) {
                        ForEach(CompositionGridStyle.allCases) { style in
                            Label(style.title, systemImage: style.iconName).tag(style)
                        }
                    }
                    Toggle("亮度直方图", isOn: $histogram)
                    Picker("界面外观", selection: $selectedTheme) {
                        ForEach(AppTheme.allCases) { Text($0.shortName).tag($0) }
                    }
                    Toggle("相机快门与过片音效", isOn: $soundEnabled)
                    Toggle("操作触感", isOn: $feedback)
                    Text("长按测光表上的 ISO 解锁，拨轮调节。再次长按或换卷可恢复胶片设定。")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                Section("测光与快捷拍摄") {
                    Button { dismiss(); onHandoff() } label: {
                        Label("带入胶片相机（锁定曝光）", systemImage: "camera.aperture")
                    }.disabled(!live)
                    Button { dismiss(); onQuickShoot() } label: {
                        Label("按当前测光直拍胶片", systemImage: "camera.shutter.button")
                    }.disabled(!live)
                    if canResetBias {
                        Button("曝光补偿归零") { onResetBias(); dismiss() }
                    }
                }

                if isProMode {
                    Section("PRO 专业工具") {
                        Picker("辅助显示", selection: $overlay) {
                            ForEach(VisualOverlayMode.allCases) { Text($0.displayName).tag($0) }
                        }
                        Picker("主摄取景框线", selection: $frameline) {
                            ForEach(FocalFrameline.allCases) { Text($0 == .mm24 ? "原生" : $0.rawValue).tag($0) }
                        }.disabled(!canChangeFrameline)
                        Button { dismiss(); onOpenGear() } label: {
                            Label("机身、滤镜与校准", systemImage: "slider.horizontal.3")
                        }
                        Button { dismiss(); onOpenTimer() } label: {
                            Label("B 门长曝倒计时", systemImage: "timer")
                        }
                    }
                }
                Section {
                    HStack {
                        Spacer()
                        ColorFilmBrandBadge(size: 14, lightOnDark: palette.preferredColorScheme == .dark)
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                }
            }
            .tint(palette.accent)
            .navigationTitle("测光设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
