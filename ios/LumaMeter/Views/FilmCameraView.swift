import SwiftUI
import UIKit

struct FilmCameraView: View {
    @Binding var immersive: Bool
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("colorfilm_camera_surround") private var showSurround = true
    @AppStorage("colorfilm_camera_emoji") private var animateEmoji = true
    @AppStorage("colorfilm_camera_level") private var showLevel = true
    @Binding var reviewing: Bool
    @State private var pendingEdit: DarkroomPhotoItem?
    @State private var delaySeconds = 0
    @State private var countdown: Int?
    @State private var timerTask: Task<Void, Never>?
    @State private var showManualStrip = true
    @Binding var selectedTheme: AppTheme
    @ObservedObject var camera: CameraMeteringEngine
    @ObservedObject var logStore: ExposureLogStore
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @ObservedObject var studioStore: StudioProfileStore
    @ObservedObject private var sound = CameraSoundEngine.shared
    var onOpenInLightTable: () -> Void
    var onOpenInDarkroom: (DarkroomPhotoItem) -> Void

    private enum ProManualParam: String, CaseIterable, Identifiable {
        case wb = "WB"
        case shutter = "S"
        case iso = "ISO"
        case aperture = "ƒ"
        var id: String { rawValue }
    }

    @AppStorage("colorfilm_quiet_surprises") private var showSurprises = true
    @AppStorage("colorfilm_pro_mode") private var isProMode = false
    @AppStorage("colorfilm_camera_grid_style") private var gridStyleRaw = CompositionGridStyle.ruleOfThirds.rawValue
    @AppStorage("lumameter_advance_sound") private var advanceSound = true

    private var gridStyle: CompositionGridStyle {
        CompositionGridStyle(rawValue: gridStyleRaw) ?? .ruleOfThirds
    }

    private func cycleGridStyle() {
        let all = CompositionGridStyle.allCases
        let idx = all.firstIndex(of: gridStyle) ?? 0
        let next = all[(idx + 1) % all.count]
        gridStyleRaw = next.rawValue
        HapticsEngine.shared.modeClick()
        showToast("参考线：\(next.title)")
    }
    @State private var aelLocked = false
    @State private var showEVDial = false
    @State private var activeManualControl: ProManualParam? = nil
    @State private var showShootParams = false
    @State private var showFilmSheet = false
    @State private var showFormatSheet = false
    @State private var shutterFlash = false
    @State private var xenonPulse = false
    @State private var shutterRippleToken = 0
    @State private var buddyResponse: RollBuddy.Pose?
    private let rollComplete = "这一卷拍完了，下一张自动换卷"
    @State private var toastMessage: String?
    @State private var exchangingUntil: ContinuousClock.Instant?
    @Namespace private var lensNS

    private var palette: ThemePalette { immersive ? AppTheme.instrument.palette : selectedTheme.palette }
    private var recipe: DarkroomRecipe { spektra.activeCameraRecipe }
    private var activeFormat: FilmFormat { recipe.filmFormat ?? .f6x6 }
    private var activeFilm: SpektraFilmOption { SpektraFilmOption.find(recipe.filmStockID) }
    private var ratedISO: Int {
        Int((Double(activeFilm.latitudeProfile.nativeISO) * pow(2, Double(recipe.pushPullStops))).rounded())
    }
    private var loadedBack: FilmBack {
        studioStore.filmBack(recipe.filmStockID, activeFormat)
    }

    private var frameCounter: some View {
        Text(loadedBack.counter(activeFormat))
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .smooth(duration: 0.26), value: loadedBack.frame)
            .accessibilityLabel(activeFormat == .f4x5 ? "页片" : "当前胶卷")
            .accessibilityValue(loadedBack.counter(activeFormat))
    }

    // Non-blocking shutter: background 81λ developing queue never freezes the next exposure.
    private var busy: Bool { camera.isCapturingPhoto || camera.isChangingLens }
    private var canRelease: Bool {
        !busy && spektra.pendingDevelopCount < 6 &&
        (camera.isUsingSimulatorFallback || (camera.isSessionRunning && camera.hasFirstVideoFrame))
    }

    private var hasAnyManualOverride: Bool {
        camera.selectedAperture != nil || camera.isManualWhiteBalance || camera.isManualShutter || camera.isManualISO || camera.isManualHardwareExposure
    }

    var body: some View {
        GeometryReader { rootGeo in
            let isLandscape = rootGeo.size.width > rootGeo.size.height
            Group {
                if isLandscape {
                    landscapeBody
                } else {
                    portraitBody(rootGeo.size)
                }
            }
            .frame(width: rootGeo.size.width, height: rootGeo.size.height)
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.textPrimary)
        .overlay(alignment: .top) {
            if let toastMessage, countdown == nil {
                HStack(spacing: 7) {
                    Text(toastMessage).font(.subheadline.weight(.medium)).foregroundStyle(.white)
                        .lineLimit(2).minimumScaleFactor(0.82)
                }
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .background(.black.opacity(0.88), in: Capsule())
                    .padding(.top, 14).allowsHitTesting(false)
            }
        }
        .fullScreenCover(isPresented: $reviewing, onDismiss: {
            if let photo = pendingEdit {
                pendingEdit = nil
                onOpenInDarkroom(photo)
            }
        }) {
            FilmReviewView(store: darkroomStore, palette: palette) { photo in
                pendingEdit = photo
                reviewing = false
            }
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(isPresented: $showShootParams) { settings.preferredColorScheme(palette.preferredColorScheme) }
        .sheet(isPresented: $showFilmSheet) {
            FilmStockSheet(palette: palette, spektra: spektra, studioStore: studioStore, activeFormat: activeFormat)
                .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(isPresented: $showFormatSheet) {
            let liveSensorAspect = verticalSizeClass == .compact
                ? (1.0 / max(0.01, Double(camera.portraitVideoAspect)))
                : Double(camera.portraitVideoAspect)
            FormatPickerSheet(palette: palette, selectedFormat: Binding(
                get: { activeFormat }, set: { format in
                    spektra.activeCameraRecipe.filmFormat = format
                    if recipe.filmEdgeEnabled { spektra.activeCameraRecipe.syncFilmEdgeToFormat() }
                }), isPortrait: $spektra.activeCameraRecipe.isFormatPortrait, sensorAspect: liveSensorAspect)
                .preferredColorScheme(palette.preferredColorScheme)
        }
        .onAppear {
            HapticsEngine.shared.prepareShutter()
            syncCameraExposureBias()
        }
        .onChange(of: recipe.exposureEV) { _, _ in syncCameraExposureBias() }
        .onChange(of: camera.activeLens) { _, _ in syncCameraExposureBias() }
        .onChange(of: camera.isManualHardwareExposure) { _, _ in syncCameraExposureBias() }
        .onChange(of: aelLocked) { _, _ in syncCameraExposureBias() }
        .onChange(of: camera.selectedAperture) { _, _ in syncCameraExposureBias() }
        // Both iPhone Camera Control shoulder button (primary) and physical volume buttons trigger shutter.
        .onReceive(NotificationCenter.default.publisher(for: .lumaVolumeUp)) { _ in pressShutter() }
        .onReceive(NotificationCenter.default.publisher(for: .lumaVolumeDown)) { _ in pressShutter() }
        .onChange(of: studioStore.filmBacks) { previous, current in
            let key = FilmBack.key(recipe.filmStockID, activeFormat)
            guard let total = activeFormat.rollCapacity else { return }
            if previous?[key]?.frame == total, current?[key]?.frame == 1 {
                exchangingUntil = .now + .milliseconds(1570)
                if toastMessage == rollComplete || toastMessage?.hasPrefix("#") == true { toastMessage = nil }
                return
            }
            guard previous?[key]?.frame == total - 1, current?[key]?.frame == total else { return }
            if animateEmoji && showSurprises { buddyResponse = .heart }
            showToast(rollComplete)
        }
        .task(id: shutterRippleToken) {
            guard shutterRippleToken > 0, animateEmoji else { return }
            if buddyResponse != .heart { buddyResponse = .snap }
            try? await Task.sleep(for: .milliseconds(950))
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { buddyResponse = nil }
        }
        .onChange(of: recipe.filmStockID) { _, _ in clearHandoff() }
        .onChange(of: recipe.pushPullStops) { _, _ in clearHandoff() }
        .onChange(of: spektra.lastQueueNotice) { _, notice in
            guard let notice else { return }
            if notice.hasPrefix("#") {
                guard toastMessage != rollComplete else { return }
                if let until = exchangingUntil, until > .now {
                    Task { @MainActor in
                        try? await Task.sleep(until: until, clock: .continuous)
                        if toastMessage == nil && spektra.lastQueueNotice == notice { showToast(notice) }
                    }
                    return
                }
            }
            showToast(notice)
        }
        .onChange(of: isProMode) { _, enabled in
            if enabled {
                showManualStrip = true
                showEVDial = false
            } else {
                activeManualControl = nil
                showManualStrip = false
                camera.clearAllManualControls()
            }
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { cancelTimer() } }
        .onChange(of: delaySeconds) { _, _ in cancelTimer() }
        .onChange(of: showShootParams || showFilmSheet || showFormatSheet) { _, showing in
            if showing { cancelTimer() }
        }
        .onChange(of: gateAspect) { _, _ in
            cancelTimer()
            if camera.focusPoint != nil || camera.exposurePoint != nil { camera.resetFocusAndExposure() }
        }
        .onChange(of: camera.isChangingLens) { _, changing in
            if changing {
                cancelTimer()
                if activeManualControl == .aperture { activeManualControl = nil }
            }
        }
        .onChange(of: camera.apertureStops) { _, stops in
            if stops.isEmpty && activeManualControl == .aperture { activeManualControl = nil }
        }
        .onDisappear {
            cancelTimer()
            camera.applyExposureBias(0)
            if aelLocked && !reviewing { camera.setHardwareExposureLocked(false) }
        }
    }

    private var usesHardwareExposureBias: Bool {
        !camera.isManualHardwareExposure && !aelLocked && !camera.isUsingSimulatorFallback && camera.selectedAperture == nil
    }

    private func syncCameraExposureBias() {
        guard usesHardwareExposureBias else { return }
        camera.applyExposureBias(recipe.exposureEV)
    }

    private func clearHandoff() {
        guard spektra.activeMeterHandoff != nil else { return }
        spektra.activeMeterHandoff = nil
        if camera.isManualHardwareExposure { camera.clearHardwareManualExposure() }
    }

    // Keep all framing dimensions independent of transient controls, including PRO and EV.
    private var gateAspect: CGFloat {
        let gate = recipe.filmEdgeLayout.gateSize
        let ratio = recipe.filmEdgeEnabled ? gate.width / max(0.01, gate.height)
                                          : activeFormat.aspectRatio(isPortrait: false)
        return recipe.isFormatPortrait ? 1 / ratio : ratio
    }

    private func portraitBody(_ size: CGSize) -> some View {
        let layout = PortraitCameraLayout(size: size, aspect: gateAspect,
                                          sensor: camera.portraitVideoAspect, immersive: immersive)
        let floating = layout.lensRail < 44
        return VStack(spacing: 0) {
            if !immersive {
                header.frame(height: layout.header).workspacePart(.heading)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            ZStack(alignment: .bottom) {
                finder(portrait: true, reservedBottom: !immersive && floating ? 52 : 0)
                    .frame(height: layout.imageHeight)
                    .padding(.bottom, layout.lensRail)
                    .overlay(alignment: .topTrailing) {
                        if immersive {
                            immersionButton
                                .foregroundStyle(.white)
                                .background(.black.opacity(0.54), in: Circle())
                                .padding(.horizontal, 10).padding(.top, 2)
                        }
                    }
                if !immersive {
                    VStack(spacing: 0) {
                        if isProMode && showManualStrip {
                            if let active = activeManualControl {
                                proManualDrawer(for: active)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                            proManualStrip
                        }
                        if showEVDial {
                            evWheel.transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        portraitOptics(floating: floating).workspacePart(.instruments)
                    }
                    .clipped()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .frame(width: size.width, height: layout.imageHeight + layout.lensRail)
            shutterDock.frame(height: layout.dock).workspacePart(.actions)
        }
        .frame(width: size.width, height: size.height)
    }

    private var immersionButton: some View {
        Button {
            activeManualControl = nil
            showEVDial = false
            showManualStrip = false
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.29)) { immersive.toggle() }
            HapticsEngine.shared.modeClick()
        } label: {
            Image(systemName: immersive ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 16, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(immersive ? "退出沉浸取景" : "沉浸取景")
    }

    private var orientationButton: some View {
        Button {
            spektra.activeCameraRecipe.isFormatPortrait.toggle()
            HapticsEngine.shared.modeClick()
        } label: {
            Image(systemName: "rectangle")
                .font(.system(size: 17, weight: .medium))
                .rotationEffect(.degrees(recipe.isFormatPortrait ? 90 : 0))
                .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: recipe.isFormatPortrait)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.system(size: 9, weight: .bold))
                        .padding(1.5).background(palette.background, in: Circle()).offset(x: 5, y: 5)
                }
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(recipe.isFormatPortrait ? "切换到横构图" : "切换到竖构图")
    }

    private var cameraTelemetry: some View {
        HStack(spacing: 8) {
            Text(String(format: "EV %.1f", camera.measuredEV100))
            Circle().fill(.white.opacity(0.55)).frame(width: 3, height: 3)
            Text(verbatim: "\(camera.kelvin)K")
            if camera.selectedAperture != nil {
                Text(String(format: "ƒ/%.2g", camera.liveAperture)).foregroundStyle(BrandColor.amber)
            }
            if camera.isManualHardwareExposure {
                Text(camera.appliedHardwareShutterLabel ?? ExposureCalculator.formatSeconds(camera.liveShutterSeconds))
                Text("ISO \(camera.appliedHardwareISO ?? camera.liveISO)").foregroundStyle(BrandColor.amber)
            }
        }
        .font(.system(size: 11, weight: .medium, design: .monospaced))
        .lineLimit(1).minimumScaleFactor(0.72)
        .contentTransition(.numericText())
        .animation(reduceMotion ? nil : .smooth(duration: 0.19), value: camera.kelvin)
        .padding(.horizontal, 9).frame(height: 26)
        .foregroundStyle(.white)
        .background(.black.opacity(0.45), in: Capsule())
        .allowsHitTesting(false)
    }

    private func portraitOptics(floating: Bool) -> some View {
        let ink: Color = floating ? .white : palette.textPrimary
        let accent: Color = floating ? BrandColor.amber : palette.accentSecondary
        return HStack(spacing: 2) {
            Button(action: toggleLock) {
                HStack(spacing: 3) {
                    Image(systemName: aelLocked ? "lock.fill" : "lock.open")
                        .contentTransition(.symbolEffect(.replace))
                    Text("AE").font(.system(size: 11, weight: .semibold))
                }
                .frame(minWidth: 52, minHeight: 44).contentShape(Rectangle())
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(aelLocked ? accent : ink)
            .accessibilityLabel(aelLocked ? "解锁曝光" : "锁定曝光")
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(camera.availableLenses) { lens in
                    let active = lens == camera.activeLens
                    Button {
                        camera.selectLens(lens)
                        HapticsEngine.shared.modeClick()
                    } label: {
                        lensLabel(lens, active: active)
                            .foregroundStyle(active ? (floating ? BrandColor.obsidian : palette.background) : ink)
                            .frame(minWidth: 37, maxWidth: 53, minHeight: 38)
                            .background {
                                if active {
                                    Capsule().fill(floating ? BrandColor.cream : palette.textPrimary)
                                        .matchedGeometryEffect(id: "selectedLens", in: lensNS)
                                }
                            }
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel(lens.description + " " + camera.optics.zoomLabel(lens) + " 等效 " + camera.focalLabel(for: lens))
                    .accessibilityAddTraits(active ? .isSelected : [])
                    .disabled(busy)
                }
            }
            .background(Capsule().fill(floating ? .white.opacity(0.12) : palette.surfaceSecondary).frame(height: 38))
            .animation(reduceMotion ? nil : .smooth(duration: 0.24), value: camera.activeLens)
            Spacer(minLength: 0)
            Button {
                withAnimation(.smooth(duration: 0.24)) {
                    showManualStrip = false
                    activeManualControl = nil
                    showEVDial.toggle()
                }
                HapticsEngine.shared.modeClick()
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "plusminus").font(.system(size: 11, weight: .semibold))
                    Text(String(format: "%+.1f", recipe.exposureEV))
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .contentTransition(.numericText())
                }
                .frame(minWidth: 52, minHeight: 44).contentShape(Rectangle())
            }
            .foregroundStyle(showEVDial || recipe.exposureEV != 0 ? accent : ink)
            .accessibilityLabel("曝光补偿 \(recipe.exposureEV) EV")
        }
        .padding(.horizontal, 9)
        .frame(height: 46)
        .background(floating ? Color.black.opacity(0.63) : palette.background)
    }

    private var proToggle: some View {
        Button {
            withAnimation(reduceMotion ? nil : .smooth(duration: 0.24)) {
                showEVDial = false
                activeManualControl = nil
                showManualStrip.toggle()
            }
            HapticsEngine.shared.modeClick()
        } label: {
            HStack(spacing: 4) {
                Text("PRO").font(.system(size: 11, weight: .bold, design: .monospaced))
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .rotationEffect(.degrees(showManualStrip ? 180 : 0))
            }
            .foregroundStyle(showManualStrip || hasAnyManualOverride ? BrandColor.obsidian : Color.white)
            .padding(.horizontal, 10).frame(height: 26)
            .background(showManualStrip || hasAnyManualOverride ? BrandColor.amber : Color.black.opacity(0.52), in: Capsule())
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .accessibilityLabel(showManualStrip ? "收起专业控制" : "展开专业控制")
    }

    private var landscapeBody: some View {
        HStack(spacing: 0) {
            // Left ergonomic rail: Stock / Format / 模拟 / Grid / Sound / Settings
            VStack(spacing: 6) {
                Button { showFilmSheet = true } label: {
                    VStack(spacing: 3) {
                        Rectangle().fill(stockColor).frame(width: 28, height: 3)
                        Text(activeFilm.code)
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .lineLimit(1)
                        Text("EI \(ratedISO)")
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(palette.textMuted)
                        frameCounter
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(BrandColor.amber)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8))
                }
                .modifier(AutoRollIndicator(format: activeFormat, film: activeFilm, back: loadedBack))
                HStack(spacing: 4) {
                    Button { showFormatSheet = true } label: {
                        Text(activeFormat.rawValue)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 0.7))
                    }
                    if !activeFormat.isSquare {
                        Button {
                            spektra.activeCameraRecipe.isFormatPortrait.toggle()
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Image(systemName: recipe.isFormatPortrait ? "rectangle.portrait" : "rectangle")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .frame(width: 34, height: 42)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 0.7))
                        }
                        .accessibilityLabel(recipe.isFormatPortrait ? "切换到横构图" : "切换到竖构图")
                    }
                }
                HStack(spacing: 4) {
                    Button { cycleGridStyle() } label: {
                        Image(systemName: gridStyle.iconName)
                            .font(.system(size: 13))
                            .foregroundStyle(gridStyle != .none ? palette.accentSecondary : palette.textMuted)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 7))
                    }
                    .contextMenu {
                        ForEach(CompositionGridStyle.allCases) { style in
                            Button {
                                gridStyleRaw = style.rawValue
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Label(style.title, systemImage: style == gridStyle ? "checkmark" : style.iconName)
                            }
                        }
                    }
                    Button { sound.toggleSound() } label: {
                        Image(systemName: sound.isSoundEnabled ? "speaker.wave.2" : "speaker.slash")
                            .font(.system(size: 13))
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 7))
                    }
                }
                Button {
                    camera.cycleFlashMode()
                    HapticsEngine.shared.modeClick()
                    showToast(camera.flashMode == .on ? "闪光灯：开启（胶片直闪）" : "闪光灯：\(camera.flashMode.title)")
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: camera.flashMode.iconName)
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(camera.flashMode == .off ? "闪光" : camera.flashMode.title)
                            .font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(camera.flashMode == .off ? palette.textMuted : BrandColor.amber)
                    .frame(maxWidth: .infinity, minHeight: 36)
                    .background(camera.flashMode == .off ? palette.surface : BrandColor.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 7))
                }
                .accessibilityLabel("闪光灯，\(camera.flashMode.title)")
                Spacer(minLength: 0)
                Button { showShootParams = true } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "slider.horizontal.3").font(.system(size: 15))
                        Text("参数").font(.system(size: 9.5))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .padding(.horizontal, 5)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(width: 84)
            .workspacePart(.heading)
            .background(palette.surface)
            .overlay(alignment: .trailing) { Rectangle().fill(palette.hairline).frame(width: 0.5) }

            // Center viewfinder spanning full vertical height (dead-center on physical screen)
            // with floating bottom lens/PRO/EV controls cleared above the Home Indicator.
            ZStack(alignment: .bottom) {
                finder(portrait: false)
                    .overlay(alignment: .topTrailing) {
                        if spektra.activeMeterHandoff == nil && !isProMode {
                            Text(String(format: "EV %.1f   %dK", camera.measuredEV100, camera.kelvin))
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white).padding(.horizontal, 9).padding(.vertical, 5)
                                .background(.black.opacity(0.6), in: Capsule())
                                .padding(8).allowsHitTesting(false)
                        }
                    }

                VStack(spacing: 6) {
                    landscapeOptics.workspacePart(.instruments)
                    if isProMode {
                        if let active = activeManualControl {
                            proManualDrawer(for: active)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .transition(.move(edge: .bottom).combined(with: .opacity))
                        }
                        proManualStrip
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    if showEVDial {
                        evWheel
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 16)
            }

            // Right thumb rail: AE/EV + Centered Shutter + Latest Thumbnail
            VStack {
                VStack(spacing: 6) {
                    Button(action: toggleLock) {
                        HStack(spacing: 3) {
                            Image(systemName: aelLocked ? "lock.fill" : "lock.open").font(.system(size: 11))
                            Text("AE").font(.system(size: 11, weight: .bold, design: .monospaced))
                        }
                        .foregroundStyle(aelLocked ? .white : palette.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .background(aelLocked ? BrandColor.coral : palette.surfaceSecondary, in: Capsule())
                    }
                    Button {
                        withAnimation(.smooth(duration: 0.23)) { activeManualControl = nil; showEVDial.toggle() }
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Text(String(format: "%+.1f EV", recipe.exposureEV))
                            .font(.system(size: 11, weight: .semibold, design: .monospaced))
                            .foregroundStyle(recipe.exposureEV == 0 && !showEVDial ? palette.textMuted : palette.accentSecondary)
                            .frame(maxWidth: .infinity, minHeight: 42)
                            .background(showEVDial ? palette.accentSecondarySoft : palette.surfaceSecondary, in: Capsule())
                    }
                }

                Spacer(minLength: 4)

                releaseButton.scaleEffect(0.90)

                Spacer(minLength: 4)

                thumbnailButton
            }
            .padding(.horizontal, 6)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(width: 84)
            .workspacePart(.actions)
            .background(palette.surface)
            .overlay(alignment: .leading) { Rectangle().fill(palette.hairline).frame(width: 0.5) }
        }
    }

    private func toggleLock() {
        aelLocked.toggle()
        camera.setHardwareExposureLocked(aelLocked)
        HapticsEngine.shared.latch(locked: aelLocked)
    }

    private var header: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                ColorFilmBrandBadge(size: 16, lightOnDark: palette.preferredColorScheme == .dark, textColor: palette.textPrimary,
                                    onSecretTrigger: { studioStore.triggerSecretSpectrum() },
                                    onLongPressTrigger: { studioStore.triggerStarTrail() })
                Button { showFilmSheet = true } label: {
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 1.5).fill(stockColor).frame(width: 4, height: 13)
                        Text(activeFilm.title).font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                        Text("EI \(ratedISO)")
                            .font(.system(size: 10.5, design: .monospaced)).foregroundStyle(palette.textDim)
                        frameCounter
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(BrandColor.amber)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(BrandColor.obsidian.opacity(palette.preferredColorScheme == .dark ? 0.6 : 0.85), in: Capsule())
                        Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold)).foregroundStyle(palette.textDim)
                    }
                    .lineLimit(1).minimumScaleFactor(0.68)
                    .contentShape(Rectangle())
                }
                .accessibilityHint("选择胶片")
            }
            .modifier(AutoRollIndicator(format: activeFormat, film: activeFilm, back: loadedBack))
            Spacer(minLength: 1)
            Button { showFormatSheet = true } label: {
                Text(activeFormat.rawValue).font(.system(size: 15, weight: .semibold, design: .monospaced))
                    .padding(.horizontal, 6).frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("画幅 " + activeFormat.rawValue)
            if !activeFormat.isSquare { orientationButton }
            Button {
                camera.cycleFlashMode()
                HapticsEngine.shared.modeClick()
                showToast(camera.flashMode == .on ? "闪光灯：开启（胶片直闪）" : "闪光灯：\(camera.flashMode.title)")
            } label: {
                Image(systemName: camera.flashMode.iconName)
                    .foregroundStyle(camera.flashMode == .off ? palette.textPrimary : BrandColor.amber)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("闪光灯，\(camera.flashMode.title)")
            Button { sound.toggleSound() } label: {
                Image(systemName: sound.isSoundEnabled ? "speaker.wave.2" : "speaker.slash")
                    .frame(width: 44, height: 44)
            }.accessibilityLabel(sound.isSoundEnabled ? "关闭机械音效" : "打开机械音效")
            immersionButton
        }
        .padding(.leading, 14).padding(.trailing, 4)
    }

    private var gridButton: some View {
        Button { cycleGridStyle() } label: {
            Image(systemName: gridStyle.iconName).foregroundStyle(gridStyle != .none ? palette.accentSecondary : palette.textMuted)
                .frame(width: 46, height: 46)
        }
        .font(.system(size: 19, weight: .medium))
        .contextMenu {
            ForEach(CompositionGridStyle.allCases) { style in
                Button {
                    gridStyleRaw = style.rawValue
                    HapticsEngine.shared.modeClick()
                } label: {
                    Label(style.title, systemImage: style == gridStyle ? "checkmark" : style.iconName)
                }
            }
        }
        .accessibilityLabel("构图参考线，" + gridStyle.title)
    }

    private var stockColor: Color {
        if recipe.monochrome { return .gray }
        if activeFilm.stockID.hasPrefix("fuji") { return Color(hex: 0x4F9970) }
        return activeFilm.category == .cinema ? Color(hex: 0xCF6649) : Color(hex: 0xE9B143)
    }

    private func finder(portrait: Bool, reservedBottom: CGFloat = 0) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let aspect = gateAspect
            let layout = FilmFinderLayout(in: size, aspect: aspect, sensor: camera.portraitVideoAspect,
                                          showSurround: portrait && showSurround)
            let w = layout.gate.width
            let h = layout.gate.height
            ZStack {
                Path { p in
                    p.addRect(CGRect(origin: .zero, size: size))
                    p.addRect(CGRect(x: (size.width - layout.preview.width) / 2, y: (size.height - layout.preview.height) / 2,
                                     width: layout.preview.width, height: layout.preview.height))
                }
                .fill(Color.black, style: FillStyle(eoFill: true)).allowsHitTesting(false)
                FilmCameraPreviewHost(camera: camera, palette: palette)
                    .frame(width: layout.preview.width, height: layout.preview.height)
                // Clear over the gate. The live surround is visible only outside the recorded crop.
                Path { p in
                    p.addRect(CGRect(origin: .zero, size: size))
                    p.addRect(CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h))
                }
                .fill(Color.black.opacity(portrait && showSurround ? 0.52 : 1), style: FillStyle(eoFill: true))
                .allowsHitTesting(false)
                ZStack {
                    if gridStyle != .none && (camera.hasFirstVideoFrame || camera.isUsingSimulatorFallback) {
                        CompositionGridOverlay(style: gridStyle)
                        if !showLevel || immersive || w < 148 {
                            Circle().stroke(.white.opacity(0.65), lineWidth: 0.8)
                                .frame(width: min(w,h)*0.16).shadow(color: .black.opacity(0.4), radius: 1)
                        }
                    }
                    if portrait && showSurround && (layout.preview.width - w > 1 || layout.preview.height - h > 1) {
                        FinderCorners().stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                            .padding(2).shadow(color: .black.opacity(0.55), radius: 1)
                            .allowsHitTesting(false)
                    } else if !portrait {
                        Rectangle().strokeBorder(BrandColor.cream.opacity(0.22), lineWidth: 0.7)
                            .allowsHitTesting(false)
                        FinderCorners().stroke(BrandColor.amber.opacity(0.55), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
                            .padding(2)
                            .allowsHitTesting(false)
                    }

                    // Tap to focus/meter; Long-press to split AF & AE independently; Double-tap to reset.
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) {
                            camera.resetFocusAndExposure()
                            HapticsEngine.shared.modeClick()
                        }
                        .gesture(
                            SpatialTapGesture()
                                .onEnded { val in
                                    let nx = Double(val.location.x / max(1, w))
                                    let ny = Double(val.location.y / max(1, h))
                                    camera.setFocusAndExposure(at: NormalizedSpot(x: nx, y: ny), gateAspect: aspect)
                                    HapticsEngine.shared.dialTick()
                                }
                        )
                        .simultaneousGesture(
                            LongPressGesture(minimumDuration: 0.45)
                                .sequenced(before: DragGesture(minimumDistance: 0))
                                .onEnded { value in
                                    guard isProMode else { return }
                                    if case .second(true, let drag?) = value {
                                        let nx = Double(drag.location.x / max(1, w))
                                        let ny = Double(drag.location.y / max(1, h))
                                        camera.setFocusOnly(at: NormalizedSpot(x: nx, y: ny), gateAspect: aspect)
                                        HapticsEngine.shared.latch(locked: true)
                                    }
                                }
                        )

                    if showLevel && !immersive && !reviewing && countdown == nil && camera.hasFirstVideoFrame
                        && !showShootParams && !showFilmSheet && !showFormatSheet && !busy && w >= 148 {
                        CameraLevelView(camera: camera)
                            .offset(y: camera.focusPoint == nil ? 0 : min(h * 0.24, 58))
                    }

                    // Split / Combined AF & AE draggable reticles
                    if let fp = camera.focusPoint {
                        ReticleView(
                            kind: camera.isFocusExposureSplit ? .focus : .combined,
                            position: CGPoint(x: CGFloat(fp.x) * w, y: CGFloat(fp.y) * h),
                            bounds: CGSize(width: w, height: h)
                        ) { newSpot in
                            if camera.isFocusExposureSplit {
                                camera.setFocusOnly(at: newSpot, gateAspect: aspect)
                            } else {
                                camera.setFocusAndExposure(at: newSpot, gateAspect: aspect)
                            }
                        }
                    }
                    if camera.isFocusExposureSplit, let ep = camera.exposurePoint {
                        ReticleView(
                            kind: .exposure,
                            position: CGPoint(x: CGFloat(ep.x) * w, y: CGFloat(ep.y) * h),
                            bounds: CGSize(width: w, height: h)
                        ) { newSpot in
                            camera.setExposureOnly(at: newSpot, gateAspect: aspect)
                        }
                    }

                    if !usesHardwareExposureBias && abs(recipe.exposureEV) > 0.08 {
                        let norm = min(1.0, abs(recipe.exposureEV) / 3.0)
                        Rectangle()
                            .fill(recipe.exposureEV > 0 ? Color.white.opacity(norm * 0.28) : Color.black.opacity(norm * 0.46))
                            .allowsHitTesting(false)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.16), value: recipe.exposureEV)
                    }

                    MechanicalIrisShutterView(closed: shutterFlash)
                    if xenonPulse {
                        Color.white.opacity(0.88)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                }
                .frame(width: w, height: h).clipped()
                VStack(spacing: 4) {
                    if portrait && !immersive && camera.hasFirstVideoFrame {
                        HStack(spacing: 6) {
                            cameraTelemetry
                            Spacer(minLength: 2)
                            if isProMode { proToggle }
                        }
                    }
                    if camera.isLensSmudgeSuspected || camera.lensJustCleaned {
                        LensCleanPromptBanner(
                            isSmudged: camera.isLensSmudgeSuspected,
                            justCleaned: camera.lensJustCleaned,
                            onDismiss: { camera.dismissLensSmudgeAlert() }
                        )
                    }
                    if !immersive && camera.hasFirstVideoFrame && camera.measuredEV100 >= 13.5 {
                        let protected = recipe.exposureEV <= -0.5
                        Button {
                            let targetEV: Double = protected ? 0.0 : -0.7
                            spektra.activeCameraRecipe.exposureEV = targetEV
                            camera.applyExposureBias(targetEV)
                            HapticsEngine.shared.latch(locked: !protected)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: protected ? "checkmark.shield.fill" : "sun.max.trianglebadge.exclamationmark")
                                    .font(.system(size: 10.5, weight: .bold))
                                Text(protected
                                     ? String(format: "已保高光 %+.1f EV", recipe.exposureEV)
                                     : "强光 · 保高光 -0.7 EV")
                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                            }
                            .foregroundStyle(protected ? BrandColor.obsidian : BrandColor.amber)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(protected ? BrandColor.teal : Color.black.opacity(0.68), in: Capsule())
                            .overlay(Capsule().strokeBorder((protected ? BrandColor.teal : BrandColor.amber).opacity(0.55), lineWidth: 0.7))
                        }
                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if !immersive, let handoff = spektra.activeMeterHandoff {
                        HStack(spacing: 6) {
                            Button {
                                clearHandoff()
                            } label: {
                                HStack(spacing: 5) {
                                    Text(String(format:"测光 EV%.1f  %+.1f  %@  ISO%d",
                                                handoff.measuredEV100, handoff.evCompEV, handoff.shutterLabel, handoff.iso))
                                    Image(systemName: "xmark")
                                }
                            }
                            if isProMode, let sec = handoff.shutterSeconds {
                                Button {
                                    if camera.isManualHardwareExposure {
                                        camera.clearHardwareManualExposure()
                                    } else {
                                        camera.applyHardwareManualExposure(shutterSeconds: sec, iso: handoff.iso)
                                    }
                                    HapticsEngine.shared.latch(locked: camera.isManualHardwareExposure)
                                } label: {
                                    Text(camera.isManualHardwareExposure ? "已锁快门" : "锁快门")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundStyle(camera.isManualHardwareExposure ? .black : Color(hex: 0xFFD184))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(camera.isManualHardwareExposure ? Color(hex: 0xFFD184) : .white.opacity(0.16), in: RoundedRectangle(cornerRadius: 3))
                                }
                            }
                        }
                        .finderLabel()
                    }
                    if !immersive && isProMode && camera.isFocusExposureSplit {
                        Button("AF/AE 已分离 · 点击复位") {
                            camera.resetFocusAndExposure()
                            HapticsEngine.shared.modeClick()
                        }.finderLabel()
                    }
                    if !immersive && isProMode, let advice = ExposureCalculator.spectralFilterAdvice(
                        ambientKelvin: camera.kelvin, stockNativeKelvin: activeFilm.latitudeProfile.nativeKelvin,
                        stockCode: activeFilm.code) {
                        let applied = recipe.spectralFilter == advice.needed
                        Button(applied ? "✓ " + advice.needed.shortName : advice.summary) {
                            spektra.activeCameraRecipe.spectralFilter = applied ? .none : advice.needed
                        }.finderLabel()
                    }
                    Spacer(minLength: 0)
                    if !portrait && spektra.pendingDevelopCount > 0 {
                        Text("后台显影中  ·  \(spektra.pendingDevelopCount) 张").finderLabel()
                    } else if !immersive && recipe.dateBackEnabled {
                        Text("'" + dateBackPreviewString).finderLabel()
                    }
                }
                .padding(8).padding(.bottom, reservedBottom)
                .opacity(countdown == nil ? 1 : 0)
                .allowsHitTesting(countdown == nil)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: countdown == nil)
            }
            .frame(width: size.width, height: size.height).clipped()
        }
    }

    private var proManualStrip: some View {
        HStack(spacing: 6) {
            proChip(
                .wb,
                value: camera.isManualWhiteBalance ? "\(camera.manualKelvin)K" : "AUTO",
                isActive: activeManualControl == .wb,
                isLocked: camera.isManualWhiteBalance
            )
            proChip(
                .shutter,
                value: camera.appliedHardwareShutterLabel ?? "AUTO",
                isActive: activeManualControl == .shutter,
                isLocked: camera.appliedHardwareShutterLabel != nil
            ).disabled(busy || !camera.supportsManualExposure).accessibilityLabel("快门速度")
            proChip(
                .iso,
                value: camera.appliedHardwareISO.map(String.init) ?? "AUTO",
                isActive: activeManualControl == .iso,
                isLocked: camera.appliedHardwareISO != nil
            ).disabled(busy || !camera.supportsManualExposure).accessibilityLabel("感光度 ISO")
            if camera.apertureStops.isEmpty {
                Button {
                    let kind = camera.supportsVariableAperture ? "当前曝光模式不支持调节光圈" : "此镜头为固定光圈"
                    showToast(kind + String(format: "  ƒ/%.2f", camera.liveAperture))
                } label: {
                    HStack(spacing: 3) {
                        Text(String(format: "ƒ/%.3g", camera.liveAperture))
                            .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        Text(camera.supportsVariableAperture ? "自动" : "固定").font(.system(size: 8.5, weight: .medium))
                    }
                    .lineLimit(1).minimumScaleFactor(0.72).foregroundStyle(palette.textMuted)
                    .frame(maxWidth: .infinity).frame(height: 28)
                    .background(palette.surfaceSecondary.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(palette.hairline, lineWidth: 0.7))
                }
            } else {
                proChip(.aperture, value: String(format: "/%.3g", camera.liveAperture),
                        isActive: activeManualControl == .aperture, isLocked: camera.selectedAperture != nil)
                    .disabled(busy)
                    .accessibilityLabel("调节镜头光圈")
                    .accessibilityValue(String(format: "ƒ/%.3g", camera.liveAperture))
            }
            if hasAnyManualOverride {
                Button {
                    camera.clearAllManualControls()
                    activeManualControl = nil
                    HapticsEngine.shared.modeClick()
                    showToast("已复位全部手动参数")
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.accentSecondary)
                        .frame(width: 28, height: 28)
                        .background(palette.accentSecondarySoft, in: RoundedRectangle(cornerRadius: 6))
                }
                .accessibilityLabel("复位全部手动")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
        .background(palette.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
    }

    private func proChip(_ param: ProManualParam, value: String, isActive: Bool, isLocked: Bool) -> some View {
        let chipColor: Color = {
            switch param {
            case .wb: return BrandColor.teal
            case .shutter: return BrandColor.coral
            case .iso: return BrandColor.amber
            case .aperture: return BrandColor.cream
            }
        }()
        return Button {
            withAnimation(.spring(response: 0.24, dampingFraction: 0.86)) {
                showEVDial = false
                activeManualControl = (activeManualControl == param) ? nil : param
            }
            HapticsEngine.shared.modeClick()
        } label: {
            HStack(spacing: 3) {
                Text(param.rawValue)
                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                    .foregroundStyle(isActive ? (param == .shutter ? .white : BrandColor.obsidian) : (isLocked ? palette.textPrimary : palette.textMuted))
                Text(value)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isActive ? (param == .shutter ? .white : BrandColor.obsidian) : (isLocked ? palette.textPrimary : palette.textMuted))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 28)
            .background(
                isActive ? chipColor : (isLocked ? chipColor.opacity(0.18) : palette.surfaceSecondary),
                in: RoundedRectangle(cornerRadius: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isActive || isLocked ? chipColor.opacity(0.72) : palette.hairline, lineWidth: 0.7)
            )
        }
    }

    @ViewBuilder
    private func proManualDrawer(for param: ProManualParam) -> some View {
        VStack(spacing: 6) {
            switch param {
            case .wb:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        manualOptionChip("AUTO", active: !camera.isManualWhiteBalance) {
                            camera.setManualWhiteBalance(kelvin: nil)
                        }
                        ForEach([3200, 4500, 5500, 6500, 7500], id: \.self) { k in
                            manualOptionChip("\(k)K", active: camera.isManualWhiteBalance && abs(camera.manualKelvin - k) < 30) {
                                camera.setManualWhiteBalance(kelvin: k)
                            }
                        }
                    }
                }
                HStack(spacing: 8) {
                    Text("2500K").font(.system(size: 9, design: .monospaced)).foregroundStyle(palette.textDim)
                    Slider(
                        value: Binding(
                            get: { Double(camera.isManualWhiteBalance ? camera.manualKelvin : camera.kelvin) },
                            set: { camera.setManualWhiteBalance(kelvin: Int($0)) }
                        ),
                        in: 2500...8500,
                        step: 50
                    )
                    .tint(BrandColor.teal)
                    Text("8500K").font(.system(size: 9, design: .monospaced)).foregroundStyle(palette.textDim)
                }
            case .shutter:
                exposureStops(shutter: true)
            case .iso:
                exposureStops(shutter: false)
            case .aperture:
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        manualOptionChip("AUTO", active: camera.selectedAperture == nil) {
                            camera.setAperture(nil)
                        }
                        ForEach(camera.apertureStops, id: \.self) { stop in
                            manualOptionChip(String(format: "ƒ/%.3g", stop), active: camera.selectedAperture == stop) {
                                camera.setAperture(stop)
                            }
                        }
                    }
                }
                .disabled(busy)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(palette.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
    }

    private func exposureStops(shutter: Bool) -> some View {
        let times = ProExposureStops.shutter(minimum: camera.minHardwareShutter, maximum: camera.maxHardwareShutter)
        let speeds = ProExposureStops.iso(minimum: camera.minHardwareISO, maximum: camera.maxHardwareISO)
        let options = shutter ? times : speeds.map(Double.init)
        let applied = shutter ? camera.appliedHardwareShutterLabel : camera.appliedHardwareISO.map(String.init)
        let current = shutter ? ExposureCalculator.formatSeconds(camera.liveShutterSeconds) : String(camera.liveISO)
        return HStack(spacing: 6) {
            manualOptionChip("AUTO", active: applied == nil) {
                if shutter { camera.setManualShutter(nil) }
                else { camera.setManualISO(nil) }
            }.accessibilityLabel(shutter ? "自动快门" : "自动感光度")
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(options, id: \.self) { value in
                            let name = shutter ? ExposureCalculator.formatSeconds(value) : String(Int(value))
                            manualOptionChip(name, active: name == applied) {
                                aelLocked = false
                                if shutter { camera.setManualShutter(value) }
                                else { camera.setManualISO(Int(value)) }
                            }
                        }
                    }
                }
                .task(id: applied) {
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    let reference = applied ?? current
                    let value = options.first { (shutter ? ExposureCalculator.formatSeconds($0) : String(Int($0))) == reference }
                    let hardware = shutter ? camera.liveShutterSeconds : Double(camera.liveISO)
                    let nearest = options.min { abs($0 - hardware) < abs($1 - hardware) }
                    if let target = value ?? nearest { proxy.scrollTo(target, anchor: .center) }
                }
            }
        }
        .id(shutter)
        .disabled(busy || !camera.supportsManualExposure)
    }

    private func manualOptionChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            HapticsEngine.shared.dialTick()
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: active ? .bold : .medium, design: .monospaced))
                .foregroundStyle(active ? .black : palette.textPrimary)
                .padding(.horizontal, 9)
                .frame(height: 32)
                .background(active ? BrandColor.amber : palette.surfaceSecondary, in: Capsule())
                .overlay(Capsule().stroke(active ? BrandColor.amber : palette.hairline, lineWidth: 0.7))
        }
    }

    private var evWheel: some View {
        let activeStep = max(-6, min(6, Int((recipe.exposureEV * 3.0).rounded())))
        let hasBias = abs(recipe.exposureEV) >= 0.05
        return HStack(spacing: 10) {
            Text(hasBias ? String(format: "%+.1f", recipe.exposureEV) : "EV")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(hasBias ? BrandColor.amber : palette.textMuted)
                .frame(width: 34, alignment: .leading)

            GeometryReader { geo in
                let trackW = max(1, geo.size.width)
                let pad: CGFloat = 6
                let usableW = max(1, trackW - pad * 2)
                let norm = CGFloat(activeStep + 6) / 12.0
                let activeX = pad + usableW * norm
                let centerX = pad + usableW * 0.5

                ZStack(alignment: .leading) {
                    // Subtle baseline track
                    Capsule()
                        .fill(palette.hairlineStrong.opacity(0.6))
                        .frame(width: usableW, height: 2)
                        .position(x: centerX, y: geo.size.height * 0.5)

                    // Amber active range bar from 0 EV to active step
                    if activeStep != 0 {
                        let minX = min(centerX, activeX)
                        let barW = abs(activeX - centerX)
                        Capsule()
                            .fill(BrandColor.amber)
                            .frame(width: max(2, barW), height: 3)
                            .position(x: minX + barW * 0.5, y: geo.size.height * 0.5)
                    }

                    // 13 stop tick marks (-2.0 ... +2.0 EV in 1/3 EV increments)
                    ForEach(-6...6, id: \.self) { step in
                        let tx = pad + usableW * CGFloat(step + 6) / 12.0
                        let isMajor = step % 3 == 0
                        let isZero = step == 0
                        let isCurrent = step == activeStep
                        Capsule()
                            .fill(
                                isCurrent ? BrandColor.amber
                                : (isZero ? palette.textPrimary.opacity(0.92)
                                   : (isMajor ? palette.textPrimary.opacity(0.62) : palette.textDim.opacity(0.48)))
                            )
                            .frame(width: isCurrent ? 3 : (isMajor ? 1.8 : 1.2), height: isCurrent ? 22 : (isMajor ? 15 : 9))
                            .position(x: tx, y: geo.size.height * 0.5)
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let raw = (value.location.x - pad) / usableW
                            let clamped = min(1.0, max(0.0, raw))
                            let step = Int((clamped * 12.0).rounded()) - 6
                            let newEV = Double(step) / 3.0
                            if step != activeStep || abs(recipe.exposureEV - newEV) > 0.05 {
                                spektra.activeCameraRecipe.exposureEV = newEV
                                HapticsEngine.shared.dialTick()
                            }
                        }
                )
            }
            .frame(height: 34)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("曝光补偿")
            .accessibilityValue(String(format: "%+.1f EV", recipe.exposureEV))

            Button("0") {
                spektra.activeCameraRecipe.exposureEV = 0
                HapticsEngine.shared.modeClick()
            }
            .font(.system(size: 11, weight: .bold, design: .monospaced))
            .foregroundStyle(hasBias ? BrandColor.amber : palette.textMuted)
            .frame(width: 26, height: 30)
            .background(palette.surfaceSecondary, in: Capsule())
            .accessibilityLabel("曝光补偿归零")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 3)
        .background(palette.surface)
        .overlay(alignment: .bottom) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
    }

    private func lensLabel(_ lens: RearLens, active: Bool) -> some View {
        VStack(spacing: 0) {
            Text(camera.optics.zoomLabel(lens))
                .font(.system(size: 13.5, weight: active ? .bold : .semibold, design: .rounded))
            Text(camera.focalLabel(for: lens))
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .opacity(active ? 0.95 : 0.84)
        }
        .monospacedDigit().lineLimit(1).minimumScaleFactor(0.76)
    }

    private var landscapeOptics: some View {
        HStack(spacing: 4) {
            ForEach(camera.availableLenses) { lens in
                let active = lens == camera.activeLens
                Button {
                    withAnimation(.interpolatingSpring(stiffness: 380, damping: 28)) {
                        camera.selectLens(lens)
                    }
                    HapticsEngine.shared.modeClick()
                } label: {
                    lensLabel(lens, active: active)
                        .foregroundStyle(active ? BrandColor.amber : BrandColor.cream.opacity(0.86))
                        .frame(minWidth: 38, minHeight: 38)
                        .padding(.horizontal, 5)
                        .background {
                            if active {
                                Capsule()
                                    .fill(Color.white.opacity(0.18))
                                    .matchedGeometryEffect(id: "landscapeLensPill", in: lensNS)
                            }
                        }
                        .frame(height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(lens.description + " " + camera.optics.zoomLabel(lens) + " 等效 " + camera.focalLabel(for: lens))
                .accessibilityAddTraits(active ? .isSelected : [])
                .disabled(busy)
            }
        }
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(Color.black.opacity(0.62), in: Capsule())
        .overlay(Capsule().strokeBorder(BrandColor.cream.opacity(0.18), lineWidth: 0.7))
    }

    private var releaseButton: some View {
        Button(action: pressShutter) {
            ZStack {
                ShutterRippleOverlay(trigger: shutterRippleToken)
                    .frame(width: 76, height: 76)
                Circle().fill(BrandColor.obsidian).overlay(Circle().strokeBorder(BrandColor.coral, lineWidth: 2.2))
                Circle().fill(LinearGradient(colors: [BrandColor.cream, Color(hex: 0x9C9488)], startPoint: .top, endPoint: .bottom)).padding(6)
                Circle().fill(BrandColor.cream).padding(10)
                    .shadow(color: .black.opacity(0.32), radius: 2, y: 1)
                if let countdown {
                    Circle().trim(from: 0, to: CGFloat(countdown) / CGFloat(max(1, delaySeconds)))
                        .stroke(BrandColor.teal, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(reduceMotion ? nil : .linear(duration: 0.28), value: countdown)
                    CountdownCue(seconds: countdown, showEmoji: animateEmoji)
                } else if animateEmoji, let buddyResponse {
                    RollBuddySticker(pose: buddyResponse, duration: 0.84)
                        .frame(width: 48, height: 48)
                        .id("\(buddyResponse.rawValue)-\(shutterRippleToken)")
                        .transition(.opacity)
                } else if busy { ProgressView().tint(BrandColor.obsidian) }
            }.frame(width: 76, height: 76)
        }
        .buttonStyle(ReleaseStyle()).accessibilityLabel(countdown != nil ? "取消倒计时" : delaySeconds > 0 ? "\(delaySeconds) 秒自拍" : "快门")
        .accessibilityValue(countdown.map { "还剩 \($0) 秒" } ?? "")
        .disabled(!canRelease && countdown == nil)
    }

    private var shutterDock: some View {
        HStack(spacing: 0) {
            thumbnailButton.frame(maxWidth: .infinity)
            timerButton.frame(maxWidth: .infinity)
            releaseButton.scaleEffect(0.90).frame(width: 84)
            gridButton.frame(maxWidth: .infinity)
            Button { showShootParams = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 20, weight: .medium))
                    .frame(width: 46, height: 46).contentShape(Rectangle())
            }
            .accessibilityLabel("拍摄参数")
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 6)
    }

    private var thumbnailButton: some View {
        let shot = spektra.activeDevelopingShot
        let thumbnail = darkroomStore.items.first.flatMap { darkroomStore.thumbnailImage(for: $0) }
        let side: CGFloat = shot == nil || reduceMotion ? 46 : 58
        let canReview = shot?.isDeveloped != false && !darkroomStore.items.isEmpty
        return Button {
            cancelTimer()
            if canReview {
                HapticsEngine.shared.dialTick()
                reviewing = true
            } else {
                onOpenInLightTable()
            }
        } label: {
            ZStack {
                (palette.preferredColorScheme == .dark ? Color(hex: 0x111214) : palette.surfaceSecondary)
                if let shot {
                    EmulsionMiniature(shot: shot).id(shot.id)
                        .transition(.opacity)
                } else if let thumbnail {
                    Image(uiImage: thumbnail).resizable().scaledToFit()
                        .padding(2).transition(.opacity)
                } else {
                    Image(systemName: "photo.on.rectangle").font(.title3).foregroundStyle(palette.textMuted)
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(palette.hairlineStrong))
            .overlay(alignment: .topTrailing) {
                if spektra.pendingDevelopCount > 1 {
                    Text("\(spektra.pendingDevelopCount)").font(.caption2.bold()).monospacedDigit()
                        .foregroundStyle(BrandColor.obsidian).frame(width: 18, height: 18)
                        .background(BrandColor.amber, in: Circle()).offset(x: 6, y: -6)
                }

            }
            .frame(width: 46, height: 46)
            .animation(reduceMotion ? nil : .smooth(duration: 0.36), value: side)
        }
        .contextMenu {
            if let latest = darkroomStore.items.first {
                Button {
                    cancelTimer()
                    onOpenInDarkroom(latest)
                } label: { Label("精修最近一张", systemImage: "slider.horizontal.3") }
            }
            Button {
                cancelTimer()
                onOpenInLightTable()
            } label: { Label("打开观片台", systemImage: "rectangle.on.rectangle") }
        }
        .accessibilityLabel(canReview ? "快速回看" : "打开观片台")
        .accessibilityValue(spektra.pendingDevelopCount > 0 ? "\(spektra.pendingDevelopCount) 张显影中" : "")
    }

    private var timerButton: some View {
        Menu {
            Picker("自拍倒计时", selection: $delaySeconds) {
                Text("关闭").tag(0)
                Text("3 秒").tag(3)
                Text("10 秒").tag(10)
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Image(systemName: "timer").font(.system(size: 21, weight: .medium))
                if delaySeconds > 0 {
                    Text("\(delaySeconds)").font(.system(size: 10, weight: .bold, design: .rounded))
                        .padding(2).foregroundStyle(BrandColor.obsidian)
                        .background(BrandColor.amber, in: Capsule()).offset(x: 7, y: 4)
                }
            }
            .foregroundStyle(delaySeconds == 0 ? palette.textPrimary : palette.accentSecondary)
            .frame(width: 46, height: 46).contentShape(Rectangle())
        }
        .accessibilityLabel("自拍倒计时")
        .accessibilityValue(delaySeconds == 0 ? "关闭" : "\(delaySeconds) 秒")
    }

    private var canStartShot: Bool {
        // A delayed closure can retain an earlier SwiftUI scene phase. Check the app at release.
        canRelease && UIApplication.shared.applicationState == .active &&
        !reviewing && pendingEdit == nil && !showShootParams && !showFilmSheet && !showFormatSheet
    }

    private func pressShutter() {
        if countdown != nil {
            cancelTimer()
            HapticsEngine.shared.modeClick()
            return
        }
        guard canStartShot else { return }
        guard delaySeconds > 0 else {
            captureFilmPhoto()
            return
        }
        let seconds = delaySeconds
        let start = ContinuousClock.now
        countdown = seconds
        HapticsEngine.shared.modeClick()
        timerTask = Task { @MainActor in
            for step in 1...seconds {
                let deadline = start.advanced(by: .seconds(step))
                do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
                guard !Task.isCancelled else { return }
                guard canStartShot, ContinuousClock.now < deadline.advanced(by: .milliseconds(750)) else {
                    cancelTimer()
                    return
                }
                if step < seconds {
                    countdown = seconds - step
                    if seconds - step <= 3 { HapticsEngine.shared.dialTick() }
                }
            }
            countdown = nil
            timerTask = nil
            captureFilmPhoto()
        }
    }

    private func cancelTimer() {
        timerTask?.cancel()
        timerTask = nil
        countdown = nil
    }

    private enum Border: String, CaseIterable {
        case none = "无", black = "底片黑边", scan = "扫片白边"
    }
    private var border: Binding<Border> {
        Binding(get: {
            if !recipe.filmEdgeEnabled { return .none }
            return recipe.filmEdgeSelection.manualType == .invertedScan ? .scan : .black
        }, set: { style in
            var next = recipe
            next.filmEdgeEnabled = style != .none
            if style != .none && next.filmFormat == .f4x5 { next.filmFormat = .f135 }
            next.syncFilmEdgeToFormat()
            next.filmEdgeLayout.rollGate = .plain
            next.filmEdgeSelection.mode = .manual
            next.filmEdgeSelection.manualType = style == .scan ? .invertedScan : .negativePrint
            if activeFilm.isPositive && style != .scan { next.filmEdgeSelection.mode = .automatic }
            spektra.activeCameraRecipe = next
        })
    }

    private var settings: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("PRO 专业模式", isOn: $isProMode)
                } footer: {
                    Text("轻点 S 和 ISO 选择快门与感光度。支持可变光圈的镜头还可调节 ƒ。若镜头要求同时锁定快门和 ISO，点复位可恢复全自动。")
                }
                Section {
                    Toggle("取景水平仪", isOn: $showLevel)
                    Toggle("竖屏显示框外画面", isOn: $showSurround)
                    Toggle("小格互动 · 测光、自拍与快门", isOn: $animateEmoji)
                    Picker("自拍倒计时", selection: $delaySeconds) {
                        Text("关闭").tag(0)
                        Text("3 秒").tag(3)
                        Text("10 秒").tag(10)
                    }
                } header: {
                    Text("取景与自拍")
                } footer: {
                    Text("白色角标内为成片范围。倒数时再按一次快门或音量键即可取消。")
                }
                Section("曝光与冲洗") {
                    HStack {
                        Text(String(format: "%+.1f EV", recipe.exposureEV)).monospacedDigit()
                        Slider(value: $spektra.activeCameraRecipe.exposureEV, in: -2...2, step: 0.1)
                        Button("归零") { spektra.activeCameraRecipe.exposureEV = 0 }
                    }
                    if isProMode {
                        Picker("冲洗", selection: $spektra.activeCameraRecipe.pushPullStops) {
                            ForEach([-1,0,1,2], id: \.self) { stop in
                                Text(stop == 0 ? "标准" : String(format: "%+d", stop)).tag(stop)
                            }
                        }.pickerStyle(.segmented)
                    }
                    Toggle("黑白", isOn: $spektra.activeCameraRecipe.monochrome)
                }
                Section("原版片边与石英日期背") {
                    Picker("片边", selection: border) {
                        ForEach(Border.allCases, id: \.self) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }.pickerStyle(.segmented)
                    if activeFormat == .f4x5 && recipe.filmEdgeEnabled {
                        Text("4×5 页片无卷片齿孔边字，已自动保持纯画面或切换至 135/120。").font(.caption)
                    }
                    if recipe.filmEdgeEnabled {
                        Toggle("显示完整片基与原厂边字", isOn: $spektra.activeCameraRecipe.edgePrintEnabled)
                    }
                    Toggle("石英 LED 日期背", isOn: $spektra.activeCameraRecipe.dateBackEnabled)
                    if recipe.dateBackEnabled {
                        Picker("日期格式", selection: $spektra.activeCameraRecipe.dateBackFormatRaw) {
                            ForEach(DateBackConfig.ContentMode.dateFormats) { fmt in
                                Text(fmt.title).tag(fmt.rawValue)
                            }
                        }
                        Picker("字体样式", selection: $spektra.activeCameraRecipe.dateBackStyleRaw) {
                            ForEach(DateBackConfig.Style.allCases) { st in
                                Text(st.title).tag(st.rawValue)
                            }
                        }
                        Picker("LED 灯色", selection: $spektra.activeCameraRecipe.dateBackToneRaw) {
                            ForEach(DateBackConfig.LEDTone.allCases) { tone in
                                Text(tone.rawValue.replacingOccurrences(of: "_", with: " ")).tag(tone.rawValue)
                            }
                        }
                        Picker("位置", selection: $spektra.activeCameraRecipe.dateBackCornerRaw) {
                            Text("右下角").tag("bottom_right")
                            Text("左下角").tag("bottom_left")
                        }.pickerStyle(.segmented)
                    }
                }
                Section("机械快门与音效") {
                    Toggle("快门音效", isOn: $sound.isSoundEnabled)
                    Picker("快门声音", selection: $sound.selectedProfile) {
                        ForEach(ShutterSoundProfile.allCases) { profile in
                            Text(profile.title).tag(profile)
                        }
                    }
                    .disabled(!sound.isSoundEnabled)
                    Toggle("拍摄后播放过片声", isOn: $advanceSound)
                        .disabled(!sound.isSoundEnabled)
                        .onChange(of: advanceSound) { _, enabled in
                            if !enabled { sound.stop() }
                        }
                    Button(advanceSound ? "试听快门与过片" : "试听快门") { sound.playHasselbladShutter(withFilmWind: advanceSound) }
                        .disabled(!sound.isSoundEnabled)
                    if let url = sound.selectedProfile.creditURL {
                        Link(sound.selectedProfile.creditText, destination: url)
                            .font(.caption)
                    } else {
                        Text(sound.selectedProfile.creditText).font(.caption).foregroundStyle(.secondary)
                    }
                }.font(.subheadline)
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
            .navigationTitle("拍摄参数").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("完成") { showShootParams = false } }
        }.presentationDetents([.medium, .large])
    }

    private var dateBackPreviewString: String {
        let df = DateFormatter()
        df.dateFormat = "yy MM dd"
        return df.string(from: Date())
    }

    private func captureFilmPhoto() {
        guard canStartShot else { return }
        logStore.requestLocationIfNeeded()
        let lens = camera.activeLens
        let lensInfo = camera.optics.zoomLabel(lens) + " · " + camera.focalLabel(for: lens) + " " + lens.description
        let shotTime = Date()
        let recipe = spektra.activeCameraRecipe
        let film = SpektraFilmOption.find(recipe.filmStockID)
        let ev100 = camera.measuredEV100
        let kelvin = camera.isManualWhiteBalance ? camera.manualKelvin : camera.kelvin
        let tint = camera.tintLabel
        let ratedISO = spektra.activeMeterHandoff?.iso ?? Int((Double(film.latitudeProfile.nativeISO) * pow(2.0, Double(recipe.pushPullStops))).rounded())
        let meterRes = ExposureCalculator.calculate(
            mode: .program,
            ev100: ev100,
            isoIndex: ExposureCalculator.isos.enumerated().min(by: { abs(log2(Double($0.element)) - log2(Double(max(25, ratedISO)))) < abs(log2(Double($1.element)) - log2(Double(max(25, ratedISO)))) })?.offset ?? 6,
            apertureIndex: 9,
            shutterIndex: 39,
            evCompIndex: ExposureCalculator.clamp(Int((recipe.exposureEV * 3.0).rounded()) + 9, 0, ExposureCalculator.evComps.count - 1)
        )
        let exifSummary: String
        let telemetry: MeteringTelemetry
        if let handoff = spektra.activeMeterHandoff, camera.selectedAperture == nil, !camera.isManualHardwareExposure {
            exifSummary = "EV\(String(format: "%.1f", ev100)) · \(kelvin)K"
            telemetry = MeteringTelemetry(
                measuredEV100: handoff.measuredEV100,
                exposureEV100: handoff.exposureEV100,
                evCompEV: recipe.exposureEV,
                kelvin: kelvin,
                tintLabel: tint,
                apertureLabel: handoff.apertureLabel,
                shutterLabel: handoff.shutterLabel,
                iso: handoff.iso,
                meteringModeName: handoff.meteringModeName,
                spotDeltaEV: handoff.spotDeltaEV,
                pushPullStops: recipe.pushPullStops,
                spectralFilter: recipe.spectralFilter,
                shutterSeconds: handoff.shutterSeconds
            )
        } else if camera.isManualHardwareExposure || camera.selectedAperture != nil {
            let actualAperture = String(format: "%.3g", camera.liveAperture)
            let actualShutter = camera.appliedHardwareShutterLabel ?? ExposureCalculator.formatSeconds(camera.liveShutterSeconds)
            let actualISO = camera.appliedHardwareISO ?? camera.liveISO
            exifSummary = "EV\(String(format: "%.1f", ev100)) · \(kelvin)K · ƒ/\(actualAperture) · \(actualShutter) · ISO \(actualISO) · PRO"
            telemetry = MeteringTelemetry(
                measuredEV100: ev100,
                exposureEV100: meterRes.exposureEV100,
                evCompEV: recipe.exposureEV,
                kelvin: kelvin,
                tintLabel: tint,
                apertureLabel: actualAperture,
                shutterLabel: actualShutter,
                iso: actualISO,
                meteringModeName: camera.selectedAperture != nil && !camera.isManualHardwareExposure ? "PRO 光圈优先" : "PRO 手动",
                spotDeltaEV: nil,
                pushPullStops: recipe.pushPullStops,
                spectralFilter: recipe.spectralFilter,
                shutterSeconds: camera.liveShutterSeconds
            )
        } else {
            exifSummary = "EV\(String(format: "%.1f", ev100)) · \(kelvin)K"
            telemetry = MeteringTelemetry(
                measuredEV100: ev100,
                exposureEV100: meterRes.exposureEV100,
                evCompEV: recipe.exposureEV,
                kelvin: kelvin,
                tintLabel: tint,
                apertureLabel: meterRes.aperture.label,
                shutterLabel: meterRes.shutter.label,
                iso: ratedISO,
                meteringModeName: "评价",
                spotDeltaEV: nil,
                pushPullStops: recipe.pushPullStops,
                spectralFilter: recipe.spectralFilter
            )
        }

        #if os(iOS)
        let hardwareBiasApplied = usesHardwareExposureBias
        HapticsEngine.shared.prepareShutter()
        camera.captureHighResPhoto(onRelease: { flashFired in
            if flashFired {
                xenonPulse = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                    withAnimation(.easeOut(duration: 0.14)) { xenonPulse = false }
                }
            }
            shutterFlash = true
            shutterRippleToken &+= 1
            HapticsEngine.shared.shutter()
            sound.playHasselbladShutter(withFilmWind: advanceSound)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.17) {
                withAnimation(.easeOut(duration: 0.12)) { shutterFlash = false }
            }
        }) { result in
            switch result {
            case .failure(let err):
                showToast("拍摄失败：\(err.localizedDescription)")
            case .success(let capture):
                var shotRecipe = recipe
                // Prevent double EV shifting when the hardware sensor already applied exposure target bias.
                if hardwareBiasApplied {
                    shotRecipe.exposureEV = 0.0
                }
                shotRecipe.flashShot = capture.flashFired
                var finalExif = exifSummary
                if abs(recipe.exposureEV) >= 0.05 {
                    finalExif += String(format: " · %+.1fEV", recipe.exposureEV)
                }
                if capture.flashFired {
                    finalExif += " · ⚡"
                }
                let format = shotRecipe.filmFormat ?? activeFormat
                let back = studioStore.filmBack(shotRecipe.filmStockID, format)
                let queued = spektra.enqueueCameraCapture(
                    rawImage: capture.image, encodedSource: capture.encoded,
                    exposedBack: back.nextExposure(format),
                    recipe: shotRecipe,
                    captureDate: shotTime,
                    exifSummary: finalExif,
                    telemetry: telemetry,
                    meterResult: meterRes,
                    focalLabel: lensInfo,
                    darkroomStore: darkroomStore,
                    logStore: logStore,
                    maxLongEdge: 2048
                )
                if queued {
                    studioStore.recordShutter(stockID: shotRecipe.filmStockID, format: format)
                }
            }
        }
        #endif
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.18)) { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if toastMessage == text {
                withAnimation(.easeInOut(duration: 0.25)) { toastMessage = nil }
            }
        }
    }
}

private struct FilmCameraPreviewHost: View {
    @ObservedObject var camera: CameraMeteringEngine
    let palette: ThemePalette

    var body: some View {
        ZStack {
            Color.clear
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(
                            key: ViewfinderFrameKey.self,
                            value: FinderFrame(tab: .camera, rect: proxy.frame(in: .named("rootCameraSpace")))
                        )
                    }
                )

            if !camera.isSessionRunning || (!camera.isUsingSimulatorFallback && !camera.hasFirstVideoFrame) {
                BrandColor.obsidian
                if camera.authorizationDenied {
                    VStack(spacing: 10) {
                        Text("需要相机权限以拍摄胶片")
                            .font(.caption.weight(.medium))
                            .foregroundColor(.white)
                        #if os(iOS)
                        Button {
                            if let url = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(url)
                            }
                        } label: {
                            Text("前往系统设置")
                                .font(.caption.weight(.bold))
                                .foregroundColor(palette.onAccent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(palette.accent, in: Capsule())
                        }
                        #endif
                    }
                    .padding(14)
                    .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 12))
                } else if camera.isUsingSimulatorFallback {
                    Text("模拟取景")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundColor(.white.opacity(0.75))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.5), in: Capsule())
                } else if let error = camera.cameraErrorMessage {
                    Text(error).font(.caption).foregroundStyle(.white)
                } else {
                    ColorFilmLoadingView(size: .stage, label: "正在开启取景器", lightOnDark: true)
                }
            }
        }
    }
}

private struct ReleaseStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

private extension View {
    func finderLabel() -> some View {
        font(.system(size: 12, weight: .medium, design: .monospaced))
            .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 7)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 4))
    }
}

private struct ReticleView: View {
    enum Kind { case combined, focus, exposure }
    let kind: Kind
    let position: CGPoint
    let bounds: CGSize
    let onDragEnd: (NormalizedSpot) -> Void
    @GestureState private var offset: CGSize = .zero

    var body: some View {
        let color: Color = kind == .focus ? Color(hex: 0x62E28D) : Color(hex: 0xFFD184)
        let cx = min(max(position.x + offset.width, 20), max(20, bounds.width - 20))
        let cy = min(max(position.y + offset.height, 20), max(20, bounds.height - 20))
        ZStack {
            if kind == .exposure {
                Circle().stroke(color, lineWidth: 1.5).frame(width: 44, height: 44)
                Image(systemName: "sun.max.fill").font(.system(size: 11)).foregroundStyle(color)
            } else {
                RoundedRectangle(cornerRadius: 3).stroke(color, lineWidth: 1.5).frame(width: 54, height: 54)
                Text(kind == .focus ? "AF" : "AF/AE")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(color)
                    .offset(y: -35)
            }
        }
        .shadow(color: .black.opacity(0.6), radius: 2)
        .position(x: cx, y: cy)
        .gesture(
            DragGesture(minimumDistance: 3)
                .updating($offset) { val, state, _ in state = val.translation }
                .onEnded { val in
                    let nx = Double(min(max(position.x + val.translation.width, 20), max(20, bounds.width - 20)) / max(1, bounds.width))
                    let ny = Double(min(max(position.y + val.translation.height, 20), max(20, bounds.height - 20)) / max(1, bounds.height))
                    onDragEnd(NormalizedSpot(x: nx, y: ny))
                }
        )
    }
}

/// Fluid boundary in normalized coordinates. Only a small thumbnail is
/// masked. Full-resolution pixels and review navigation remain untouched.
private struct BathFront: Shape {
    var level: CGFloat
    var animatableData: CGFloat {
        get { level }
        set { level = newValue }
    }
    func path(in rect: CGRect) -> Path {
        var wave = Path()
        let y = rect.height * (1.22 - 1.44 * level)
        let tilt = rect.height * 0.074 * cos(2 * .pi * level)
        let crest = rect.height * 0.12 * sin(3 * .pi * level)
        wave.move(to: CGPoint(x: 0, y: rect.height * 1.5))
        wave.addLine(to: CGPoint(x: 0, y: y - tilt))
        wave.addCurve(to: CGPoint(x: rect.width, y: y + tilt),
                      control1: CGPoint(x: rect.width * 0.28, y: y + crest),
                      control2: CGPoint(x: rect.width * 0.74, y: y - crest))
        wave.addLine(to: CGPoint(x: rect.width, y: rect.height * 1.5))
        wave.closeSubpath()
        return wave
    }
}

struct EmulsionMiniature: View {
    let shot: DevelopingShot
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var emerge: CGFloat = 0
    @State private var rock = false
    @State private var ready = false

    var body: some View {
        ZStack {
            BrandColor.obsidian
            if let negative = shot.negativePreview, emerge < 1 {
                Image(uiImage: negative).resizable().scaledToFit()
                    .saturation(0.82).opacity(0.88)
            }
            if let positive = shot.positivePreview, shot.isDeveloped {
                if reduce || emerge >= 1 {
                    Image(uiImage: positive).resizable().scaledToFit()
                        .transition(.opacity)
                } else {
                    ZStack {
                        BrandColor.obsidian
                        Image(uiImage: positive).resizable().scaledToFit()
                            .saturation(min(1, 0.38 + emerge)).contrast(0.9 + 0.1 * emerge)
                    }
                    .mask { BathFront(level: emerge).blur(radius: 3.2) }
                    BathFront(level: emerge)
                        .stroke(BrandColor.cream.opacity(0.48), lineWidth: 0.85)
                        .blur(radius: 0.55)
                }
            }
            if !shot.isDeveloped && !reduce {
                BathFront(level: rock ? 0.76 : 0.18)
                    .fill(LinearGradient(colors: [BrandColor.cream.opacity(0.27), BrandColor.amber.opacity(0.055)],
                                         startPoint: .top, endPoint: .bottom))
                BathFront(level: rock ? 0.76 : 0.18)
                    .stroke(BrandColor.cream.opacity(0.6), lineWidth: 0.8)
                .onAppear {
                    withAnimation(.easeInOut(duration: 1.18).repeatForever(autoreverses: true)) { rock = true }
                }
            }
        }
        .clipped()
        .overlay {
            RoundedRectangle(cornerRadius: 9)
                .strokeBorder(emerge >= 1 || (reduce && shot.isDeveloped) ? BrandColor.teal : BrandColor.amber, lineWidth: 1.8)
        }
        .overlay(alignment: .bottom) {
            if !shot.isDeveloped {
                Text("显影").font(.system(size: 9, weight: .medium))
                    .foregroundStyle(BrandColor.cream).padding(.vertical, 2).padding(.horizontal, 6)
                    .background(.black.opacity(0.68), in: Capsule()).padding(.bottom, 4)
            }
        }
        .task(id: shot.isDeveloped) {
            guard shot.isDeveloped else { return }
            if reduce { emerge = 1; return }
            try? await Task.sleep(for: .milliseconds(100))
            guard !Task.isCancelled else { return }
            ready = true
        }
        .background {
            if ready && !reduce && emerge < 1 {
                FilmPlayback(duration: 1.10) { t in emerge = t * t * (3 - 2 * t) }
                    .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct FinderCorners: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let length = min(17, min(rect.width, rect.height) * 0.10)
        for x in [rect.minX, rect.maxX] {
            for y in [rect.minY, rect.maxY] {
                path.move(to: CGPoint(x: x + (x == rect.minX ? length : -length), y: y))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y + (y == rect.minY ? length : -length)))
            }
        }
        return path
    }
}

/// Only animates during a user-initiated self-timer. The photo pipeline never sees this layer.
private struct CountdownCue: View {
    let seconds: Int
    let showEmoji: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        VStack(spacing: -2) {
            if showEmoji {
                RollBuddySticker(pose: .timer(seconds), duration: 0.88)
                    .frame(width: 30, height: 30)
                    .id(seconds)
            }
            Text("\(seconds)")
                .font(.system(size: showEmoji ? 22 : 34, weight: .heavy, design: .rounded))
                .monospacedDigit().contentTransition(.numericText(countsDown: true))
        }
        .foregroundStyle(BrandColor.obsidian)
        .animation(reduced ? nil : .smooth(duration: 0.18), value: seconds)
        .allowsHitTesting(false)
    }
}
