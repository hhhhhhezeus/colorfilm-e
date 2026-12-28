import SwiftUI
import AVFoundation

struct CameraPreviewLayer: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        if uiView.previewLayer.session !== session {
            uiView.previewLayer.session = session
        }
    }
}

struct ViewfinderView: View {
    @ObservedObject var camera: CameraMeteringEngine
    let palette: ThemePalette
    let meteringMode: MeteringMode
    let frameline: FocalFrameline
    let overlayMode: VisualOverlayMode
    let exposureEV100: Double
    let opticalZoom: CGFloat
    let filterBadge: String?
    let showLowLightFix: Bool
    let isZenMode: Bool
    @Binding var spotPos: NormalizedSpot
    @Binding var spotA: NormalizedSpot?
    @Binding var spotB: NormalizedSpot?
    @Binding var pinPlacement: String?
    @Binding var showHistogram: Bool
    var onCycleZoom: () -> Void
    var onApplyLowLightFix: () -> Void
    var onAutoSwitchToSpot: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height

                ZStack {
                    if camera.isSessionRunning {
                        CameraPreviewLayer(session: camera.session)
                    } else {
                        // Clean simulator / permission-pending optical canvas
                        LinearGradient(
                            colors: [Color(hex: 0x222633), Color(hex: 0x5B4A42), Color(hex: 0x1A1819)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        if camera.authorizationDenied {
                            Text("请在系统设置中允许相机权限以实时测光")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.88))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                        } else if camera.isUsingSimulatorFallback {
                            Text("模拟器演示测光流")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.white.opacity(0.72))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.45), in: Capsule())
                                .position(x: w / 2, y: 22)
                        }
                    }

                    // Zebra / False Color overlay layer
                    if overlayMode != .none, let overlay = camera.overlayImage {
                        Image(decorative: overlay, scale: 1.0)
                            .resizable()
                            .interpolation(.none)
                            .scaledToFill()
                            .frame(width: w, height: h)
                            .clipped()
                            .allowsHitTesting(false)
                    }

                    // Rangefinder Frameline crop indicator
                    if frameline != .mm24 {
                        let fw = w * frameline.cropRatio
                        let fh = h * frameline.cropRatio
                        ZStack {
                            Color.black.opacity(0.42)
                                .mask(
                                    Rectangle()
                                        .overlay(
                                            Rectangle()
                                                .frame(width: fw, height: fh)
                                                .blendMode(.destinationOut)
                                        )
                                )
                                .compositingGroup()
                            FramelineBracketShape()
                                .stroke(Color.white.opacity(0.9), lineWidth: 2)
                                .frame(width: fw, height: fh)
                        }
                        .allowsHitTesting(false)
                    }

                    Text(frameline.rawValue)
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(.white.opacity(0.9))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 4))
                        .position(x: w - 28, y: 16)
                        .allowsHitTesting(false)

                    // Metering visual overlays
                    if meteringMode == .matrix {
                        MatrixGridShape()
                            .stroke(Color.white.opacity(0.22), lineWidth: 0.7)
                            .padding(10)
                            .allowsHitTesting(false)
                    } else if meteringMode == .centerWeighted {
                        Circle()
                            .stroke(Color.white.opacity(0.8), lineWidth: 1.5)
                            .frame(width: min(w, h) * 0.52, height: min(w, h) * 0.52)
                            .allowsHitTesting(false)
                    } else if meteringMode == .highlightWeighted {
                        Text("高光保护 P97")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundColor(Color(hex: 0xFFE08A))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color(hex: 0xFFD25A).opacity(0.65), lineWidth: 1))
                            .position(x: 52, y: 44)
                            .allowsHitTesting(false)
                    } else if meteringMode == .spot {
                        let zSpot = ExposureCalculator.evToZone(spotEV100: camera.spotEV100, exposureEV100: exposureEV100)
                        VStack(spacing: 2) {
                            Text("Z \(zSpot.roman) · \(String(format: "%.1f", camera.spotEV100))")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(.white)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 3))
                            Circle()
                                .stroke(Color.white, lineWidth: 2)
                                .frame(width: 32, height: 32)
                                .overlay(Circle().fill(palette.accent).frame(width: 5, height: 5))
                        }
                        .position(x: spotPos.x * w, y: spotPos.y * h - 10)
                        .allowsHitTesting(false)
                    }

                    // Zone A / B Dual-Point Pins
                    if let a = spotA {
                        let lbl = camera.spotAEV100.map { "Z \(ExposureCalculator.evToZone(spotEV100: $0, exposureEV100: exposureEV100).roman)" } ?? "A"
                        pinBadge(letter: "A", label: lbl, color: Color(hex: 0x4BC5FF))
                            .position(x: a.x * w, y: a.y * h)
                            .allowsHitTesting(false)
                    }
                    if let b = spotB {
                        let lbl = camera.spotBEV100.map { "Z \(ExposureCalculator.evToZone(spotEV100: $0, exposureEV100: exposureEV100).roman)" } ?? "B"
                        pinBadge(letter: "B", label: lbl, color: Color(hex: 0xFFD152))
                            .position(x: b.x * w, y: b.y * h)
                            .allowsHitTesting(false)
                    }

                    // Dedicated spot/pin touch layer sits above camera/overlays and BELOW interactive buttons
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    let nx = value.location.x / max(w, 1)
                                    let ny = value.location.y / max(h, 1)
                                    let spot = NormalizedSpot(x: nx, y: ny)
                                    if let pin = pinPlacement {
                                        if pin == "A" { spotA = spot; camera.spotA = spot }
                                        else { spotB = spot; camera.spotB = spot }
                                        pinPlacement = nil
                                        HapticsEngine.shared.latch(locked: true)
                                    } else {
                                        if meteringMode != .spot { onAutoSwitchToSpot() }
                                        spotPos = spot
                                        camera.spotPos = spot
                                    }
                                }
                        )

                    // Top-left Optical Zoom & Filter / Low-Light Badges
                    VStack {
                        HStack(spacing: 5) {
                            Button(action: onCycleZoom) {
                                Text("\(Int(opticalZoom))x")
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 7)
                                    .frame(height: 22)
                                    .background(Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
                                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.24), lineWidth: 1))
                            }
                            if let fb = filterBadge {
                                Text(fb)
                                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 7)
                                    .frame(height: 22)
                                    .background(Color(hex: 0xE5A93B), in: RoundedRectangle(cornerRadius: 5))
                            }
                            if showLowLightFix {
                                Button(action: onApplyLowLightFix) {
                                    Text("暗光 · +0.7")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 7)
                                        .frame(height: 22)
                                        .background(Color(hex: 0xE03C28).opacity(0.9), in: RoundedRectangle(cornerRadius: 5))
                                }
                            }
                            Spacer()
                        }
                        .padding(8)
                        Spacer()
                    }

                    // Live 64-bin Histogram (bottom-left)
                    if !isZenMode {
                        VStack {
                            Spacer()
                            HStack {
                            Button {
                                showHistogram.toggle()
                                HapticsEngine.shared.modeClick()
                            } label: {
                                if showHistogram {
                                    HistogramCanvas(values: camera.histogram, accent: palette.accent)
                                        .frame(width: 108, height: 36)
                                        .padding(4)
                                        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
                                } else {
                                    Text("直方图")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundColor(.white.opacity(0.9))
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 4)
                                        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 5))
                                }
                            }
                            Spacer()
                            // A/B Pinning Toolbar
                            HStack(spacing: 4) {
                                pinChip("点A", active: pinPlacement == "A", activeColor: Color(hex: 0x4BC5FF)) {
                                    pinPlacement = pinPlacement == "A" ? nil : "A"
                                    HapticsEngine.shared.modeClick()
                                }
                                pinChip("点B", active: pinPlacement == "B", activeColor: Color(hex: 0xFFD152)) {
                                    pinPlacement = pinPlacement == "B" ? nil : "B"
                                    HapticsEngine.shared.modeClick()
                                }
                                if spotA != nil || spotB != nil {
                                    pinChip("清除", active: false, activeColor: palette.accent) {
                                        spotA = nil; spotB = nil; pinPlacement = nil
                                        camera.spotA = nil; camera.spotB = nil
                                        HapticsEngine.shared.modeClick()
                                    }
                                }
                            }
                        }
                        .padding(8)
                    }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(palette.hairlineStrong, lineWidth: 1))
            }
            .frame(height: isZenMode ? 344 : 244)

            // False Color Legend Bar
            if overlayMode == .falseColor {
                HStack {
                    legendDot("死黑", Color(hex: 0x6A1B9A))
                    Spacer()
                    legendDot("暗部", Color(hex: 0x1565C0))
                    Spacer()
                    legendDot("中灰", Color(hex: 0x43A047))
                    Spacer()
                    legendDot("肤色", Color(hex: 0xEC407A))
                    Spacer()
                    legendDot("高光", Color(hex: 0xFBC02D))
                    Spacer()
                    legendDot("溢出", Color(hex: 0xE53935))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
            }
        }
    }

    private func pinBadge(letter: String, label: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(letter)
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundColor(.black)
                .frame(width: 22, height: 22)
                .background(color, in: Circle())
                .overlay(Circle().stroke(Color.white, lineWidth: 2))
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Color.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 3))
        }
    }

    private func pinChip(_ title: String, active: Bool, activeColor: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundColor(active ? .black : .white.opacity(0.92))
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(active ? activeColor : Color.black.opacity(0.62), in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(active ? 1 : 0.25), lineWidth: 1))
        }
    }

    private func legendDot(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 2).fill(color).frame(width: 8, height: 8)
            Text(title).font(.system(size: 9, design: .monospaced)).foregroundColor(palette.textMuted)
        }
    }
}

private struct HistogramCanvas: View {
    let values: [Float]
    let accent: Color

    var body: some View {
        Canvas { ctx, size in
            guard !values.isEmpty else { return }
            let barW = size.width / CGFloat(values.count)
            for (i, val) in values.enumerated() {
                let bh = CGFloat(val) * (size.height - 2)
                let rect = CGRect(x: CGFloat(i) * barW, y: size.height - bh, width: max(1, barW - 0.3), height: bh)
                let fill = (i >= 61 && val > 0.08) ? accent : Color.white.opacity(0.8)
                ctx.fill(Path(rect), with: .color(fill))
            }
        }
    }
}

private struct MatrixGridShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addRect(rect)
        for i in 1..<5 {
            let x = rect.minX + rect.width * CGFloat(i) / 5
            p.move(to: CGPoint(x: x, y: rect.minY))
            p.addLine(to: CGPoint(x: x, y: rect.maxY))
            let y = rect.minY + rect.height * CGFloat(i) / 5
            p.move(to: CGPoint(x: rect.minX, y: y))
            p.addLine(to: CGPoint(x: rect.maxX, y: y))
        }
        return p
    }
}

private struct FramelineBracketShape: Shape {
    func path(in rect: CGRect) -> Path {
        let len: CGFloat = 14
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
