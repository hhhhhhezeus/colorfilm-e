import SwiftUI

extension Notification.Name {
    static let lumaVolumeUp = Notification.Name("com.lumameter.volumeUp")
    static let lumaVolumeDown = Notification.Name("com.lumameter.volumeDown")
}

enum AppTab: String, CaseIterable, Identifiable {
    case meter
    case camera
    case lightTable
    case darkroom
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .meter: return "测光表"
        case .camera: return "胶片相机"
        case .lightTable: return "观片台"
        case .darkroom: return "暗房"
        case .profile: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .meter: return "gauge.with.dots.needle.33percent"
        case .camera: return "camera.aperture"
        case .lightTable: return "sun.max"
        case .darkroom: return "slider.horizontal.3"
        case .profile: return "person.crop.circle"
        }
    }
}

struct RootTabView: View {
    @Binding var selectedTheme: AppTheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    @StateObject private var camera = CameraMeteringEngine()
    @StateObject private var logStore = ExposureLogStore()
    @StateObject private var spektra = SpektraFilmEngine()
    @StateObject private var darkroomStore = DarkroomLibraryStore()
    @StateObject private var studioStore = StudioProfileStore()

    @State private var meterControls = MeterControls()
    @State private var activeTab: AppTab = .meter
    @State private var immersiveCamera = false
    @State private var reviewing = false
    @State private var filmFormat: FilmFormat = .f135
    @State private var isFormatPortrait: Bool = true
    @State private var editingPhoto: DarkroomPhotoItem? = nil
    @State private var delayedStopTask: Task<Void, Never>? = nil
    @State private var showLaunchSplash: Bool = true
    @State private var launchFestival = ColorFilmFestival.detect()
    @State private var regions = WorkspaceRegions()
    @State private var arrival: WorkspaceArrival?
    @AppStorage("colorfilm_recompose") private var recompose = true
    @State private var landscapeOrientation: UIInterfaceOrientation = .portrait
    @AppStorage("colorfilm_welcome_reminder") private var showWelcomeReminder: Bool = true
    @State private var activeWelcome: WarmWelcomeContent? = nil
    @State private var hasShownColdWelcome: Bool = false

    private var palette: ThemePalette { selectedTheme.palette }

    private func refreshInterfaceOrientation() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive })
            ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        if scene.effectiveGeometry.interfaceOrientation != landscapeOrientation {
            landscapeOrientation = scene.effectiveGeometry.interfaceOrientation
        }
    }

    var body: some View {
        let sideways = verticalSizeClass == .compact
        GeometryReader { rootGeo in
            let safeLeading = rootGeo.safeAreaInsets.leading
            let safeTrailing = rootGeo.safeAreaInsets.trailing
            // In landscapeRight the Dynamic Island sits on the LEFT, so the right edge has zero hardware cutout.
            // In landscapeLeft the Dynamic Island sits on the RIGHT, so WorkspaceBar absorbs that cutout with its surface color.
            let islandOnRight = sideways && landscapeOrientation == .landscapeLeft
            let leftInset: CGFloat = sideways ? (islandOnRight ? 8 : max(10, safeLeading - 10)) : 0
            let rightBarExtra: CGFloat = sideways ? (islandOnRight ? max(22, safeTrailing - 6) : 6) : 0

            ZStack(alignment: .topLeading) {
                let axis = sideways ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
                axis {
                    Group {
                        switch activeTab {
                        case .meter:
                            MainMeterView(
                                controls: $meterControls,
                                selectedTheme: $selectedTheme,
                                camera: camera,
                                logStore: logStore,
                                spektra: spektra,
                                darkroomStore: darkroomStore,
                                studioStore: studioStore,
                                filmFormat: $filmFormat,
                                isFormatPortrait: $isFormatPortrait,
                                onTransferToCamera: {
                                    activeTab = .camera
                                    HapticsEngine.shared.latch(locked: true)
                                }
                            )
                        case .camera:
                            FilmCameraView(
                                immersive: $immersiveCamera, reviewing: $reviewing,
                                selectedTheme: $selectedTheme,
                                camera: camera,
                                logStore: logStore,
                                spektra: spektra,
                                darkroomStore: darkroomStore,
                                studioStore: studioStore,
                                onOpenInLightTable: {
                                    activeTab = .lightTable
                                },
                                onOpenInDarkroom: { item in
                                    editingPhoto = item
                                    activeTab = .darkroom
                                }
                            )
                        case .lightTable:
                            LightTableWorkspaceView(
                                selectedTheme: $selectedTheme,
                                spektra: spektra,
                                darkroomStore: darkroomStore,
                                onOpenInDarkroom: { item in
                                    editingPhoto = item
                                    activeTab = .darkroom
                                },
                                onGoToCamera: { activeTab = .camera }
                            )
                        case .darkroom:
                            DarkroomLabView(
                                selectedTheme: $selectedTheme,
                                spektra: spektra,
                                darkroomStore: darkroomStore,
                                editingPhoto: $editingPhoto,
                                onGoToCamera: { activeTab = .camera }
                            )
                        case .profile:
                            StudioProfileView(
                                selectedTheme: $selectedTheme,
                                studioStore: studioStore,
                                darkroomStore: darkroomStore,
                                logStore: logStore,
                                spektra: spektra,
                                onGoToCamera: { activeTab = .camera }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .environment(\.workspaceMotion, WorkspaceMotion(
                        tab: activeTab, regions: regions,
                        arrival: recompose && !reduceMotion ? arrival : nil))
                    .padding(.leading, leftInset)

                    if activeTab != .camera || !immersiveCamera || sideways {
                        WorkspaceBar(
                            activeTab: Binding(get: { activeTab }, set: selectTab),
                            count: darkroomStore.items.count,
                            pendingCount: spektra.pendingDevelopCount,
                            compact: sideways,
                            trailingSafePadding: rightBarExtra,
                            palette: palette
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }

                if let welcome = activeWelcome {
                    VStack {
                        WarmWelcomeBanner(content: welcome) {
                            activeWelcome = nil
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, sideways ? 4 : 6)
                    .zIndex(970)
                }

                if let egg = studioStore.activeEasterEgg {
                    ShutterEasterEggOverlay(event: egg) {
                        studioStore.dismissEasterEgg()
                    }
                    .id(egg.id)
                    .zIndex(999)
                }

                if showLaunchSplash {
                    ColorFilmLaunchOverlay(festival: launchFestival) {
                        camera.setWarmingUp(false)
                        showLaunchSplash = false
                        if !hasShownColdWelcome && showWelcomeReminder && launchFestival == nil {
                            hasShownColdWelcome = true
                            presentWarmWelcome()
                        }
                    }
                    .zIndex(1200)
                }
            }
            #if !targetEnvironment(simulator)
            // Consume the active finder's preference in the same layout pass. The layer
            // stays mounted when switching tools and never measures animated controls.
            .backgroundPreferenceValue(ViewfinderFrameKey.self) { finder in
                let rect = finder?.tab == activeTab ? (finder?.rect ?? .zero) : .zero
                CameraPreviewLayer(session: camera.session, isRunning: camera.isSessionRunning,
                                   onRotationAngleChange: { angle in
                                       camera.setVideoRotationAngle(angle)
                                       DispatchQueue.main.async { refreshInterfaceOrientation() }
                                   })
                    .frame(width: max(1, rect.width), height: max(1, rect.height))
                    .clipShape(RoundedRectangle(cornerRadius: activeTab == .camera ? 6 : 0, style: .continuous))
                    .position(x: rect.midX, y: rect.midY)
                    .opacity(rect.width > 10 && rect.height > 10 ? 1 : 0)
                    .transaction { $0.animation = nil }
                    .allowsHitTesting(false)
            }
            #endif
            .background {
                (activeTab == .camera && immersiveCamera ? Color.black : palette.background).ignoresSafeArea()
            }
            .coordinateSpace(name: "rootCameraSpace")
            .ignoresSafeArea(.container, edges: sideways ? ((activeTab == .camera || activeTab == .meter) ? [.horizontal, .bottom] : .horizontal) : [])
            .onAppear {
                studioStore.restoreFilmBacksIfNeeded(from: darkroomStore.items)
                refreshInterfaceOrientation()
                syncOptimalFormatOrientation(sideways: verticalSizeClass == .compact)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                refreshInterfaceOrientation()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
                    refreshInterfaceOrientation()
                }
            }
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.32), value: selectedTheme)
        .transaction { if reduceMotion { $0.disablesAnimations = true; $0.animation = nil } }
        .onPreferenceChange(ViewfinderFrameKey.self) { frame in
            guard let frame, frame.tab == activeTab, frame.rect.width > 10, frame.rect.height > 10 else { return }
            camera.setPreviewSize(frame.rect.size)
        }
        .alert("镜头设置", isPresented: Binding(
            get: { camera.lensError != nil },
            set: { if !$0 { camera.lensError = nil } }
        )) { Button("知道了") { camera.lensError = nil } } message: {
            Text(camera.lensError ?? "")
        }
        .onHardwareVolumeButtons(
            up: { if !showLaunchSplash { NotificationCenter.default.post(name: .lumaVolumeUp, object: nil) } },
            down: { if !showLaunchSplash { NotificationCenter.default.post(name: .lumaVolumeDown, object: nil) } }
        )
        .onChange(of: verticalSizeClass) { _, sizeClass in
            arrival = nil
            refreshInterfaceOrientation()
            if sizeClass == .compact { immersiveCamera = false }
            syncOptimalFormatOrientation(sideways: sizeClass == .compact)
        }
        .onChange(of: reviewing) { _, _ in
            if scenePhase == .active { syncHardwareState() }
        }
        .onChange(of: activeTab) { _, tab in
            if tab != .camera { immersiveCamera = false }
            if arrival?.destination != tab { arrival = nil }
            activeWelcome = nil
            syncHardwareState()
        }
        .onChange(of: filmFormat) { _, newFmt in
            if spektra.activeCameraRecipe.filmFormat != newFmt {
                spektra.activeCameraRecipe.filmFormat = newFmt
                if spektra.activeCameraRecipe.filmEdgeEnabled {
                    spektra.activeCameraRecipe.syncFilmEdgeToFormat()
                }
            }
        }
        .onChange(of: isFormatPortrait) { _, newPortrait in
            if spektra.activeCameraRecipe.isFormatPortrait != newPortrait {
                spektra.activeCameraRecipe.isFormatPortrait = newPortrait
            }
        }
        .onChange(of: spektra.activeCameraRecipe.filmFormat) { _, newFmt in
            if let f = newFmt, filmFormat != f {
                filmFormat = f
            }
        }
        .onChange(of: spektra.activeCameraRecipe.isFormatPortrait) { _, newPortrait in
            if isFormatPortrait != newPortrait {
                isFormatPortrait = newPortrait
            }
        }
        .onChange(of: scenePhase, initial: true) { _, newPhase in
            if newPhase == .active {
                camera.setWarmingUp(showLaunchSplash)
                CameraSoundEngine.shared.prepare()
                syncHardwareState()
            } else {
                CameraSoundEngine.shared.stop()
                HapticsEngine.shared.cancelPendingFeedback()
            }
            if newPhase == .background {
                delayedStopTask?.cancel()
                delayedStopTask = nil
                camera.stop()
            }
        }
    }

    private func selectTab(_ tab: AppTab) {
        guard tab != activeTab else { return }
        let source = activeTab
        let forward = (AppTab.allCases.firstIndex(of: tab) ?? 0) > (AppTab.allCases.firstIndex(of: source) ?? 0)
        arrival = !showLaunchSplash && !reduceMotion && recompose
            ? WorkspaceArrival(destination: tab, frames: regions.frames[source] ?? [:],
                               direction: forward ? 1 : -1, sideways: verticalSizeClass == .compact)
            : nil
        // The destination is the sole owner of camera preferences and hardware events.
        // Only the individual controls animate, never this switch or the preview host.
        withTransaction(Transaction(animation: nil)) { activeTab = tab }
    }

    private func syncOptimalFormatOrientation(sideways: Bool) {
        let sensorAspect = sideways ? (1.0 / max(0.01, Double(camera.portraitVideoAspect))) : Double(camera.portraitVideoAspect)
        let optimal = filmFormat.optimalIsPortrait(forSensorAspect: sensorAspect)
        if isFormatPortrait != optimal {
            isFormatPortrait = optimal
        }
        if spektra.activeCameraRecipe.isFormatPortrait != optimal {
            spektra.activeCameraRecipe.isFormatPortrait = optimal
        }
    }

    private func presentWarmWelcome() {
        let film = SpektraFilmOption.find(spektra.activeCameraRecipe.filmStockID)
        let ratedISO = Int((Double(film.latitudeProfile.nativeISO) * pow(2, Double(spektra.activeCameraRecipe.pushPullStops))).rounded())
        let content = WarmWelcomeContent.make(filmTitle: film.title, ratedISO: ratedISO, festival: nil)
        activeWelcome = content
    }

    private func syncHardwareState() {
        switch activeTab {
        case .meter:
            delayedStopTask?.cancel()
            delayedStopTask = nil
            camera.isPixelAnalysisEnabled = true
            camera.start()
        case .camera where !reviewing:
            delayedStopTask?.cancel()
            delayedStopTask = nil
            camera.isPixelAnalysisEnabled = false
            camera.start()
        case .lightTable, .darkroom, .profile, .camera:
            camera.isPixelAnalysisEnabled = false
            // Keep camera warm for 15s so quick trips to the light table avoid cold-start blackout.
            delayedStopTask?.cancel()
            delayedStopTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard !Task.isCancelled, (reviewing || activeTab == .darkroom || activeTab == .lightTable || activeTab == .profile) else { return }
                camera.stop()
            }
        }
    }
}

struct WorkspaceBar: View {
    @Binding var activeTab: AppTab
    let count: Int
    var pendingCount: Int = 0
    var compact: Bool = false
    var trailingSafePadding: CGFloat = 0
    let palette: ThemePalette

    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        let tabs: [AppTab] = compact ? Array(AppTab.allCases.reversed()) : AppTab.allCases
        let axis = compact ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
        axis {
            ForEach(tabs) { tab in
                let active = activeTab == tab
                Button {
                    guard !active else { return }
                    activeTab = tab
                    HapticsEngine.shared.modeClick()
                } label: {
                    VStack(spacing: compact ? 3 : 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: compact ? 16 : 18, weight: active ? .semibold : .medium))
                            .symbolEffect(.bounce, value: active && !reduce)
                            .frame(width: 24, height: 20)
                            .overlay(alignment: .topTrailing) {
                                if tab == .darkroom && pendingCount > 0 {
                                    Text("\(pendingCount)").font(.system(size: 8.5, weight: .bold))
                                        .padding(.horizontal, 4).padding(.vertical, 1)
                                        .foregroundStyle(.white).background(BrandColor.coral, in: Capsule()).offset(x: 9, y: -5)
                                }
                            }
                        Text(tab.title).font(.system(size: compact ? 9.5 : 11, weight: active ? .semibold : .regular))
                            .lineLimit(1).minimumScaleFactor(0.76)
                    }
                    .foregroundStyle(active ? palette.accentSecondary : palette.textMuted)
                    .animation(reduce ? nil : .easeOut(duration: 0.16), value: active)
                    .frame(maxWidth: .infinity, minHeight: 44, maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: reduce ? 1 : 0.95))
                .accessibilityAddTraits(active ? .isSelected : [])
                .accessibilityValue(tab == .lightTable ? "\(count) 张" : "")
            }
        }
        .background {
            GeometryReader { proxy in
                let index = CGFloat(tabs.firstIndex(of: activeTab) ?? 0)
                let width = proxy.size.width / CGFloat(compact ? 1 : tabs.count)
                let height = proxy.size.height / CGFloat(compact ? tabs.count : 1)
                ZStack(alignment: compact ? .leading : .top) {
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .fill(palette.accentSecondary.opacity(0.10)).padding(4)
                    Capsule()
                        .fill(LinearGradient(colors: [BrandColor.coral, BrandColor.amber, BrandColor.teal],
                                             startPoint: compact ? .bottom : .leading, endPoint: compact ? .top : .trailing))
                        .frame(width: compact ? 3 : 30, height: compact ? 26 : 3)
                }
                .frame(width: width, height: height)
                .offset(x: compact ? 0 : index * width, y: compact ? index * height : 0)
                .animation(reduce ? nil : .smooth(duration: 0.27), value: activeTab)
            }
            .allowsHitTesting(false)
        }
        .padding(.trailing, compact ? trailingSafePadding : 0)
        .frame(width: compact ? 50 + trailingSafePadding : nil, height: compact ? nil : 56)
        .background(palette.surface.ignoresSafeArea(edges: compact ? [.trailing, .vertical] : .bottom))
        .overlay(alignment: compact ? .leading : .top) {
            Rectangle().fill(palette.hairline).frame(width: compact ? 0.5 : nil, height: compact ? nil : 0.5)
        }
    }
}

// The registry is deliberately not observable. Only a tap on the bar needs
// the previous settled geometry. Camera frames never drive the tab animation.
private final class WorkspaceRegions {
    var frames: [AppTab: [WorkspacePart: CGRect]] = [:]
}

private struct WorkspaceArrival {
    let destination: AppTab
    let frames: [WorkspacePart: CGRect]
    let direction: CGFloat
    let sideways: Bool
    let started = ContinuousClock.now
}

private struct WorkspaceMotion: EnvironmentKey {
    static let defaultValue: WorkspaceMotion? = nil
    let tab: AppTab
    let regions: WorkspaceRegions
    let arrival: WorkspaceArrival?
}

private extension EnvironmentValues {
    var workspaceMotion: WorkspaceMotion? {
        get { self[WorkspaceMotion.self] }
        set { self[WorkspaceMotion.self] = newValue }
    }
}

enum WorkspacePart: Int {
    case heading, surface, instruments, actions
}

private struct WorkspaceAssembly: ViewModifier {
    let part: WorkspacePart
    @Environment(\.workspaceMotion) private var context
    @State private var settled = false

    func body(content: Content) -> some View {
        let flight = context?.arrival
        let moving = !settled && flight != nil && flight?.destination == context?.tab
            && (flight?.started.duration(to: .now) ?? .seconds(1)) < .milliseconds(350)
        let source = flight?.frames[part]
        let direction = flight?.direction ?? 1
        let side = flight?.sideways == true
        let slot = CGFloat(part.rawValue)
        content
            .visualEffect { view, geometry in
                let frame = geometry.frame(in: .named("rootCameraSpace"))
                let shift = WorkspaceShift(from: source, to: frame, direction: direction, slot: slot, sideways: side)
                return view
                    .scaleEffect(moving ? shift.scale : 1)
                    .offset(x: moving ? shift.dx : 0, y: moving ? shift.dy : 0)
                    .opacity(moving ? 0.38 : 1)
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("rootCameraSpace")) } action: { rect in
                guard let context, rect.width > 1, rect.height > 1 else { return }
                context.regions.frames[context.tab, default: [:]][part] = rect
            }
            .onAppear {
                guard moving else { settled = true; return }
                withAnimation(.smooth(duration: 0.265).delay(0.023 * Double(part.rawValue))) { settled = true }
            }
    }
}

extension View {
    func workspacePart(_ part: WorkspacePart) -> some View {
        modifier(WorkspaceAssembly(part: part))
    }
}
