import SwiftUI
import AVFoundation

struct FinderFrame: Equatable {
    let tab: AppTab
    let rect: CGRect
}

struct ViewfinderFrameKey: PreferenceKey {
    static var defaultValue: FinderFrame? { nil }
    static func reduce(value: inout FinderFrame?, nextValue: () -> FinderFrame?) {
        if let next = nextValue(), next.rect.width > 10 && next.rect.height > 10 {
            value = next
        }
    }
}

struct CameraPreviewLayer: UIViewRepresentable {
    let session: AVCaptureSession
    let isRunning: Bool
    var onRotationAngleChange: ((CGFloat) -> Void)? = nil

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
        var onRotationAngleChange: ((CGFloat) -> Void)? = nil
        private var lastAngle: CGFloat = -1
        private var observingOrientation = false
        private var geometryObservation: NSKeyValueObservation?

        deinit {
            if observingOrientation {
                NotificationCenter.default.removeObserver(self, name: UIDevice.orientationDidChangeNotification, object: nil)
            }
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            configureConnection()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            geometryObservation = window?.windowScene?.observe(\.effectiveGeometry, options: [.new]) { [weak self] _, _ in
                DispatchQueue.main.async { self?.configureConnection() }
            }
            if window != nil && !observingOrientation {
                NotificationCenter.default.addObserver(
                    self,
                    selector: #selector(handleOrientationChange),
                    name: UIDevice.orientationDidChangeNotification,
                    object: nil
                )
                observingOrientation = true
            } else if window == nil && observingOrientation {
                NotificationCenter.default.removeObserver(self, name: UIDevice.orientationDidChangeNotification, object: nil)
                observingOrientation = false
            }
            configureConnection()
        }

        @objc private func handleOrientationChange() {
            configureConnection()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { [weak self] in
                self?.configureConnection()
            }
        }

        private func desiredRotationAngle() -> CGFloat {
            if let orientation = window?.windowScene?.effectiveGeometry.interfaceOrientation, orientation != .unknown {
                switch orientation {
                case .landscapeRight: return 0
                case .portrait: return 90
                case .landscapeLeft: return 180
                case .portraitUpsideDown: return 270
                default: break
                }
            }
            switch UIDevice.current.orientation {
            case .landscapeLeft: return 0
            case .portrait: return 90
            case .landscapeRight: return 180
            case .portraitUpsideDown: return 270
            default: return lastAngle >= 0 ? lastAngle : 90
            }
        }

        func configureConnection() {
            let targetAngle = desiredRotationAngle()
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            if previewLayer.videoGravity != .resizeAspectFill {
                previewLayer.videoGravity = .resizeAspectFill
            }
            if let conn = previewLayer.connection,
               conn.isVideoRotationAngleSupported(targetAngle),
               conn.videoRotationAngle != targetAngle {
                conn.videoRotationAngle = targetAngle
            }
            CATransaction.commit()
            if targetAngle != lastAngle {
                lastAngle = targetAngle
                onRotationAngleChange?(targetAngle)
            }
        }
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.onRotationAngleChange = onRotationAngleChange
        view.previewLayer.session = session
        view.configureConnection()
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.onRotationAngleChange = onRotationAngleChange
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
        uiView.configureConnection()
    }
}

struct ViewfinderView: View {
    @ObservedObject var camera: CameraMeteringEngine
    let metering: MeteringMode
    let frameline: FocalFrameline
    let format: FilmFormat
    let portrait: Bool
    let overlay: VisualOverlayMode
    let referenceEV: Double
    let isContinuousMetering: Bool
    let isReadingHeld: Bool
    let gridStyle: CompositionGridStyle
    var previewExposureShiftEV: Double = 0.0
    var placedZoneBanner: String? = nil
    let histogram: Bool
    let expanded: Bool
    @Binding var point: NormalizedSpot
    @Binding var spotA: NormalizedSpot?
    @Binding var spotB: NormalizedSpot?
    @Binding var placing: String?
    let onMeter: (MeteringMode) -> Void
    let onToggleContinuous: () -> Void
    let onExpand: () -> Void

    private let gold = Color(hex: 0xFFD184)
    private var ready: Bool {
        camera.isUsingSimulatorFallback || (camera.isSessionRunning && camera.hasFirstVideoFrame)
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let fit = format.fittedRect(inWidth: size.width, height: size.height, isPortrait: portrait)
            let frame = CGSize(width: fit.width, height: fit.height)
            let gate = CGSize(width: frame.width / max(1, size.width), height: frame.height / max(1, size.height))
            ZStack {
                // Keep the preview layer mounted in RootTabView during mode and lens changes.
                Color.clear.preference(key: ViewfinderFrameKey.self, value: FinderFrame(tab: .meter, rect: proxy.frame(in: .named("rootCameraSpace"))))
                if ready {
                    if camera.isUsingSimulatorFallback {
                        LinearGradient(colors: [.gray, .black], startPoint: .top, endPoint: .bottom)
                    }
                    if overlay != .none, let image = camera.overlayImage {
                        Image(decorative: image, scale: 1).resizable().interpolation(.none)
                            .scaledToFill().frame(width: size.width, height: size.height).clipped()
                    }
                    // Visual Zone V benchmark exposure feedback veil (complements hardware applyExposureBias)
                    if abs(previewExposureShiftEV) > 0.08 {
                        let norm = min(1.0, abs(previewExposureShiftEV) / 4.0)
                        Rectangle()
                            .fill(previewExposureShiftEV > 0 ? Color.white.opacity(norm * 0.24) : Color.black.opacity(norm * 0.42))
                            .allowsHitTesting(false)
                            .animation(.easeInOut(duration: 0.2), value: previewExposureShiftEV)
                    }
                    guides(size, frame)
                    LinearGradient(stops: [.init(color: .black.opacity(0.57), location: 0),
                                           .init(color: .clear, location: 0.23),
                                           .init(color: .clear, location: 0.76),
                                           .init(color: .black.opacity(0.68), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                    touchSurface(size, frame)
                    points(size)
                        .animation(.smooth(duration: 0.22), value: spotA != nil)
                        .animation(.smooth(duration: 0.22), value: spotB != nil)
                    tools(size: size)
                } else {
                    unavailable
                }
            }
            .frame(width: size.width, height: size.height).clipped()
            .onChange(of: gate, initial: true) { _, fraction in
                if fraction.width > 0 && fraction.height > 0 { camera.setMeterGate(fraction) }
            }
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
    }

    @ViewBuilder private func guides(_ size: CGSize, _ frame: CGSize) -> some View {
        if abs(frame.width - size.width) > 1 || abs(frame.height - size.height) > 1 {
            Path { path in
                path.addRect(CGRect(origin: .zero, size: size))
                path.addRect(CGRect(x: (size.width - frame.width) / 2, y: (size.height - frame.height) / 2,
                                    width: frame.width, height: frame.height))
            }.fill(.black.opacity(0.64), style: FillStyle(eoFill: true))
            Rectangle().strokeBorder(.white.opacity(0.42), lineWidth: 0.7)
                .frame(width: frame.width, height: frame.height)
        }
        if gridStyle != .none {
            CompositionGridOverlay(style: gridStyle)
                .frame(width: frame.width, height: frame.height)
                .allowsHitTesting(false)
        }
        if frameline != .mm24 && camera.activeLens == .wide {
            let ratio = min(1, camera.optics.wide / frameline.focalLengthMM)
            FramelineBracketShape(len: 16).stroke(gold, lineWidth: 1.5)
                .frame(width: frame.width * ratio, height: frame.height * ratio)
        }
        if metering != .spot {
            ZStack {
                if metering == .centerWeighted {
                    let side = min(frame.width, frame.height) * 0.52
                    Circle().stroke(.white.opacity(0.75), lineWidth: 1).frame(width: side, height: side)
                }
                FramelineBracketShape(len: 10).stroke(.white.opacity(0.85), lineWidth: 1.3)
                    .frame(width: 56, height: 42)
                Image(systemName: "plus").font(.system(size: 14, weight: .regular))
            }
            .shadow(color: .black.opacity(0.7), radius: 1)
        }
    }

    private func touchSurface(_ size: CGSize, _ frame: CGSize) -> some View {
        Color.clear.contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { value in
                    let insetX = (size.width - frame.width) / 2
                    let insetY = (size.height - frame.height) / 2
                    let x = min(size.width - insetX, max(insetX, value.location.x))
                    let y = min(size.height - insetY, max(insetY, value.location.y))
                    let spot = NormalizedSpot(x: x / max(1, size.width), y: y / max(1, size.height))
                    if placing == "A" {
                        spotA = spot
                        camera.spotA = spot
                    } else if placing == "B" {
                        spotB = spot
                        camera.spotB = spot
                    } else {
                        if metering != .spot { onMeter(.spot) }
                        point = spot
                        camera.spotPos = spot
                        camera.updateSpotMeteringPOI(spot)
                    }
                }
                .onEnded { _ in
                    // Keep the pin armed for the entire drag, including the last move.
                    if let pin = placing {
                        placing = pin == "A" && spotB == nil ? "B" : nil
                        HapticsEngine.shared.latch(locked: true)
                    }
                })
    }

    @ViewBuilder private func points(_ size: CGSize) -> some View {
        if metering == .spot {
            let zone = ExposureCalculator.evToZone(spotEV100: camera.spotEV100, exposureEV100: referenceEV)
            let x = point.x * size.width
            let y = point.y * size.height
            Circle().stroke(.white, lineWidth: 1.5).frame(width: 32, height: 32)
                .overlay(Circle().fill(gold).frame(width: 5, height: 5))
                .position(x: x, y: y)
                .allowsHitTesting(false)
            Text(verbatim: "Z " + zone.roman + "  " + ExposureCalculator.formatEV(camera.spotEV100))
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.vertical, 3).padding(.horizontal, 6)
                .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
                .position(x: min(size.width - 48, max(48, x)), y: y < 78 ? y + 31 : y - 31)
                .allowsHitTesting(false)
        }
        if let a = spotA { pin("A", a, size, gold).transition(.scale.combined(with: .opacity)) }
        if let b = spotB { pin("B", b, size, .white).transition(.scale.combined(with: .opacity)) }
    }

    private func pin(_ title: String, _ spot: NormalizedSpot, _ size: CGSize, _ color: Color) -> some View {
        Text(title).font(.system(size: 13, weight: .bold, design: .monospaced))
            .foregroundStyle(.black).frame(width: 26, height: 26)
            .background(color, in: Circle()).overlay(Circle().strokeBorder(.black.opacity(0.6), lineWidth: 1))
            .position(x: spot.x * size.width, y: spot.y * size.height).allowsHitTesting(false)
    }

    private func tools(size: CGSize) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Button {
                    let all = MeteringMode.allCases
                    let idx = all.firstIndex(of: metering) ?? 0
                    let next = all[(idx + 1) % all.count]
                    onMeter(next)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: icon(metering))
                        Text(metering.displayName)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(.black.opacity(0.42), in: Capsule())
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .contextMenu {
                    ForEach(MeteringMode.allCases) { mode in
                        Button { onMeter(mode) } label: {
                            Label(mode.fullName, systemImage: mode == metering ? "checkmark" : icon(mode))
                        }
                    }
                }
                .accessibilityLabel("测光方式，" + metering.fullName + "，单击切换")
                Spacer()
                Button(action: onToggleContinuous) {
                    HStack(spacing: 4) {
                        Image(systemName: isContinuousMetering ? "dot.radiowaves.left.and.right" : "scope")
                            .font(.system(size: 11.5, weight: .semibold))
                        Text(isContinuousMetering ? "连续" : "单次")
                            .font(.system(size: 12, weight: .bold))
                        if !isContinuousMetering && isReadingHeld {
                            Circle().fill(gold).frame(width: 5, height: 5)
                        }
                    }
                    .foregroundStyle(isContinuousMetering ? BrandColor.obsidian : BrandColor.cream)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(isContinuousMetering ? BrandColor.teal : Color.black.opacity(0.45), in: Capsule())
                    .overlay(Capsule().stroke(isContinuousMetering ? BrandColor.teal : BrandColor.cream.opacity(0.24), lineWidth: 0.7))
                    .frame(height: 44)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(isContinuousMetering ? "连续测光已开启，点击切换为单次测光" : "单次测光模式，点击开启连续测光")
                Button(action: onExpand) {
                    Image(systemName: expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(expanded ? "显示测光面板" : "放大取景")
            }
            .font(.system(size: 14, weight: .medium))
            .shadow(color: .black.opacity(0.8), radius: 2)
            if camera.isLensSmudgeSuspected || camera.lensJustCleaned {
                LensCleanPromptBanner(
                    isSmudged: camera.isLensSmudgeSuspected,
                    justCleaned: camera.lensJustCleaned,
                    onDismiss: { camera.dismissLensSmudgeAlert() }
                )
                .padding(.top, 4)
            }
            Spacer(minLength: 0)
            if let banner = placedZoneBanner {
                Text(banner)
                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(gold, in: Capsule())
                    .padding(.bottom, 6)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
            if let placing {
                Text(placing == "A" ? "点选要保留细节的暗部 A" : "点选最亮的细节 B")
                    .font(.system(size: 13, weight: .medium)).padding(.horizontal, 10).padding(.vertical, 5)
                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 5)).allowsHitTesting(false)
            }
            if overlay == .falseColor {
                HStack(spacing: 0) {
                    ForEach(["死黑", "暗部", "中灰", "肤色", "高光", "溢出"].indices, id: \.self) { i in
                        Text(["死黑", "暗部", "中灰", "肤色", "高光", "溢出"][i])
                            .font(.system(size: 10, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(Color(hex: [0x8725C1,0x1565C0,0x43A047,0xEC407A,0xFBC02D,0xE53935][i]))
                                    .frame(height: 3).offset(y: 6)
                            }
                    }
                }
                .padding(.bottom, 7).allowsHitTesting(false)
            }
            HStack(spacing: 0) {
                ForEach(camera.availableLenses) { lens in
                    let active = camera.activeLens == lens
                    Button {
                        camera.selectLens(lens)
                        HapticsEngine.shared.modeClick()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: 1) {
                            Text("\(Int(camera.optics.equivalent(lens).rounded()))")
                                .font(.system(size: 15, weight: active ? .bold : .semibold, design: .rounded))
                                .monospacedDigit()
                            Text("mm").font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(active ? Color.black : .white)
                        .lineLimit(1).minimumScaleFactor(0.78)
                        .frame(width: 46, height: 29)
                        .background(active ? gold : Color.black.opacity(0.38), in: Capsule())
                        .frame(width: 49, height: 44).contentShape(Rectangle())
                    }
                    .accessibilityLabel(lens.description + " 等效 " + camera.focalLabel(for: lens))
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
                Spacer(minLength: 6)
                let space = size.width - 36 - CGFloat(camera.availableLenses.count) * 49
                if histogram && space >= 54 {
                    HistogramCanvas(values: camera.histogram, accent: gold)
                        .frame(width: min(94, space), height: 29)
                        .padding(.trailing, 10).allowsHitTesting(false).accessibilityLabel("亮度直方图")
                }
            }
            .disabled(camera.isChangingLens || camera.isCapturingPhoto)
            .shadow(color: .black.opacity(0.6), radius: 1)
        }
        .padding(.horizontal, 9).padding(.vertical, 3)
        .foregroundStyle(.white)
    }

    private func icon(_ mode: MeteringMode) -> String {
        switch mode {
        case .matrix: "square.grid.3x3"
        case .centerWeighted: "viewfinder.circle"
        case .spot: "scope"
        case .highlightWeighted: "sun.max"
        }
    }

    private var unavailable: some View {
        ZStack {
            Color(hex: 0x080909)
            VStack(spacing: 9) {
                if camera.authorizationDenied {
                    Text("允许相机访问后即可实时测光")
                    #if os(iOS)
                    Button("前往系统设置") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }.foregroundStyle(gold).frame(height: 44)
                    #endif
                } else if let message = camera.cameraErrorMessage {
                    Text(message).multilineTextAlignment(.center)
                    Button("重试") { camera.start() }.foregroundStyle(gold).frame(height: 44)
                } else {
                    ColorFilmLoadingView(size: .stage, label: "正在启动光学传感", lightOnDark: true)
                }
            }
            .padding(.horizontal, 24).font(.subheadline)
        }
    }
}

private struct HistogramCanvas: View {
    let values: [Float]
    let accent: Color

    var body: some View {
        Canvas { context, size in
            guard !values.isEmpty else { return }
            let width = size.width / CGFloat(values.count)
            for (i, value) in values.enumerated() {
                let height = CGFloat(value) * size.height
                let rect = CGRect(x: CGFloat(i) * width, y: size.height - height, width: width, height: height)
                context.fill(Path(rect), with: .color(i >= 61 ? accent : .white.opacity(0.86)))
            }
        }
    }
}

struct CompositionGridOverlay: View {
    let style: CompositionGridStyle

    var body: some View {
        Canvas { ctx, size in
            let w = size.width
            let h = size.height
            let stroke = GraphicsContext.Shading.color(.white.opacity(0.36))
            let subtle = GraphicsContext.Shading.color(.white.opacity(0.20))
            var main = Path()
            var secondary = Path()

            switch style {
            case .none:
                break
            case .ruleOfThirds:
                for i in 1...2 {
                    let x = w * CGFloat(i) / 3.0
                    main.move(to: CGPoint(x: x, y: 0))
                    main.addLine(to: CGPoint(x: x, y: h))
                    let y = h * CGFloat(i) / 3.0
                    main.move(to: CGPoint(x: 0, y: y))
                    main.addLine(to: CGPoint(x: w, y: y))
                }
            case .goldenRatio:
                let phi: CGFloat = 0.381966
                for t in [phi, 1.0 - phi] {
                    main.move(to: CGPoint(x: w * t, y: 0))
                    main.addLine(to: CGPoint(x: w * t, y: h))
                    main.move(to: CGPoint(x: 0, y: h * t))
                    main.addLine(to: CGPoint(x: w, y: h * t))
                }
            case .diagonals:
                main.move(to: .zero)
                main.addLine(to: CGPoint(x: w, y: h))
                main.move(to: CGPoint(x: w, y: 0))
                main.addLine(to: CGPoint(x: 0, y: h))
                // Harmonic baroque diagonals
                secondary.move(to: CGPoint(x: 0, y: h * 0.5))
                secondary.addLine(to: CGPoint(x: w * 0.5, y: 0))
                secondary.move(to: CGPoint(x: w * 0.5, y: h))
                secondary.addLine(to: CGPoint(x: w, y: h * 0.5))
            case .crosshair:
                let cx = w * 0.5
                let cy = h * 0.5
                main.move(to: CGPoint(x: cx, y: 0))
                main.addLine(to: CGPoint(x: cx, y: h))
                main.move(to: CGPoint(x: 0, y: cy))
                main.addLine(to: CGPoint(x: w, y: cy))
                for k in 1...4 {
                    let dx = w * CGFloat(k) * 0.1
                    secondary.move(to: CGPoint(x: cx - dx, y: cy - 4))
                    secondary.addLine(to: CGPoint(x: cx - dx, y: cy + 4))
                    secondary.move(to: CGPoint(x: cx + dx, y: cy - 4))
                    secondary.addLine(to: CGPoint(x: cx + dx, y: cy + 4))
                }
            case .squareCenter:
                let side = min(w, h)
                let rect = CGRect(x: (w - side) * 0.5, y: (h - side) * 0.5, width: side, height: side)
                main.addRect(rect)
                for i in 1...2 {
                    let x = rect.minX + side * CGFloat(i) / 3.0
                    secondary.move(to: CGPoint(x: x, y: rect.minY))
                    secondary.addLine(to: CGPoint(x: x, y: rect.maxY))
                    let y = rect.minY + side * CGFloat(i) / 3.0
                    secondary.move(to: CGPoint(x: rect.minX, y: y))
                    secondary.addLine(to: CGPoint(x: rect.maxX, y: y))
                }
            }

            if !secondary.isEmpty {
                ctx.stroke(secondary, with: subtle, lineWidth: 0.6)
            }
            if !main.isEmpty {
                ctx.stroke(main, with: stroke, lineWidth: 0.85)
            }
        }
        .allowsHitTesting(false)
    }
}

struct FramelineBracketShape: Shape {
    var len: CGFloat = 14

    func path(in rect: CGRect) -> Path {
        var p = Path()
        // Top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.minY))
        // Top-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + len))
        // Bottom-left
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY - len))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX + len, y: rect.maxY))
        // Bottom-right
        p.move(to: CGPoint(x: rect.maxX - len, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - len))
        return p
    }
}
