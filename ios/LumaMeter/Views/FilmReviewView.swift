import SwiftUI
import ImageIO

struct FilmReviewView: View {
    @ObservedObject var store: DarkroomLibraryStore
    let palette: ThemePalette
    let onEdit: (DarkroomPhotoItem) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.verticalSizeClass) private var verticalSize
    @State private var currentID: UUID?
    @State private var pickFlash: UUID?
    @State private var saveFailed = false
    private var sideways: Bool { verticalSize == .compact }
    private var selection: DarkroomPhotoItem? {
        store.items.first { $0.id == currentID } ?? store.items.first
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if let photo = selection {
                if sideways {
                    HStack(spacing: 14) {
                        pages(photo)
                        VStack(spacing: 12) {
                            details(photo)
                            filmstrip(photo)
                            actions(photo)
                        }
                        .frame(width: 244)
                    }
                    .padding(.bottom, 6)
                } else {
                    pages(photo)
                    VStack(spacing: 15) {
                        details(photo)
                        filmstrip(photo)
                        actions(photo)
                    }
                    .padding(.top, 16).padding(.bottom, 8)
                }
            } else {
                ContentUnavailableView("暂无可回看的底片", systemImage: "film")
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(palette.textPrimary)
        .background(palette.background.ignoresSafeArea())
        .onAppear { if currentID == nil { currentID = store.items.first?.id } }
        .onChange(of: currentID) { _, _ in pickFlash = nil }
        .alert("无法保存精选标记", isPresented: $saveFailed) {
            Button("知道了", role: .cancel) {}
        } message: { Text("请检查手机剩余空间后再试。") }
    }

    private var header: some View {
        HStack {
            Button { dismiss() } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.down")
                    Text("拍摄")
                }
                .font(.subheadline.weight(.semibold)).frame(minHeight: 44)
            }
            .accessibilityLabel("返回拍摄")
            Spacer()
            if let item = selection {
                Button { togglePick(item) } label: {
                    Image(systemName: item.isPick ? "star.fill" : "star")
                        .font(.system(size: 21, weight: .medium))
                        .foregroundStyle(item.isPick ? BrandColor.amber : palette.textPrimary)
                        .symbolEffect(.bounce, value: !reduceMotion && item.isPick)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .accessibilityLabel(item.isPick ? "取消精选" : "标为精选")
            }
        }
        .overlay {
            let position = store.items.firstIndex { $0.id == currentID } ?? 0
            Text("\(store.items.isEmpty ? 0 : position + 1) / \(store.items.count)")
                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : .smooth(duration: 0.22), value: position)
                .foregroundStyle(palette.textMuted)
        }
        .padding(.leading, 18).padding(.trailing, 8)
        .frame(height: sideways ? 44 : 54)
    }

    private func pages(_ selected: DarkroomPhotoItem) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(store.items) { item in
                    ReviewFrame(url: store.developedFile(for: item), thumbnail: store.thumbnailImage(for: item),
                                focused: item.id == selected.id,
                                onDoubleTap: { togglePick(item) })
                        .containerRelativeFrame(.horizontal)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .accessibilityLabel("第 \(item.frameNumber ?? 0) 格")
                        .accessibilityAction(named: item.isPick ? "取消精选" : "标为精选") {
                            togglePick(item)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $currentID)
        .overlay {
            if pickFlash == selected.id && !reduceMotion {
                PickFlash()
                    .allowsHitTesting(false)
                    .task {
                        do { try await Task.sleep(for: .milliseconds(580)) } catch { return }
                        withAnimation(.easeOut(duration: 0.18)) { pickFlash = nil }
                    }
            }
        }
    }

    private func togglePick(_ item: DarkroomPhotoItem) {
        guard item.id == selection?.id else { return }
        guard store.togglePick(id: item.id) else { saveFailed = true; return }
        pickFlash = item.isPick ? nil : item.id
        HapticsEngine.shared.latch(locked: !item.isPick)
    }

    private func details(_ item: DarkroomPhotoItem) -> some View {
        VStack(spacing: 6) {
            Text(SpektraFilmOption.find(item.recipe.filmStockID).title + "  ·  " + item.recipe.effectiveFormatLabel)
                .font(.headline)
            if let t = item.telemetry {
                Text("\(t.apertureLabel)   \(t.shutterLabel)   ISO \(String(t.iso))   \(String(t.kelvin))K")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
            }
            HStack(spacing: 6) {
                if let n = item.frameNumber { Text(String(format: "#%03d", n)) }
                Text(item.createdAt, format: .dateTime.year().month().day().hour().minute())
            }
            .font(.caption.monospacedDigit()).foregroundStyle(palette.textMuted)
        }
        .lineLimit(1).minimumScaleFactor(0.72)
        .padding(.horizontal, 10)
        .animation(reduceMotion ? nil : .smooth(duration: 0.18), value: item.id)
    }

    private func filmstrip(_ selected: DarkroomPhotoItem) -> some View {
        ScrollViewReader { reader in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 8) {
                    ForEach(store.items) { item in
                        let active = item.id == selected.id
                        Button {
                            HapticsEngine.shared.dialTick()
                            withAnimation(reduceMotion ? nil : .smooth(duration: 0.26)) { currentID = item.id }
                        } label: {
                            ZStack {
                                (palette.preferredColorScheme == .dark ? Color(hex: 0x131416) : palette.surfaceSecondary)
                                if let img = store.thumbnailImage(for: item) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .padding(3)
                                }
                            }
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            .opacity(active ? 1 : 0.68)
                            .overlay(alignment: .bottomTrailing) {
                                if item.isPick {
                                    Image(systemName: "star.fill").font(.system(size: 10))
                                        .foregroundStyle(BrandColor.amber)
                                        .shadow(color: .black, radius: 1).padding(4)
                                }
                            }
                            .overlay {
                                RoundedRectangle(cornerRadius: 7, style: .continuous)
                                    .strokeBorder(active ? BrandColor.amber : palette.hairline, lineWidth: active ? 2 : 0.7)
                            }
                        }
                        .id(item.id)
                        .accessibilityLabel("第 \(item.frameNumber ?? 0) 格" + (item.isPick ? "，精选" : ""))
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 14)
            }
            .frame(height: 66)
            .scrollIndicators(.hidden)
            .onChange(of: selected.id, initial: true) { old, id in
                withAnimation(reduceMotion || old == id ? nil : .smooth(duration: 0.28)) {
                    reader.scrollTo(id, anchor: .center)
                }
            }
        }
    }

    private func actions(_ item: DarkroomPhotoItem) -> some View {
        HStack(spacing: 8) {
            if !sideways {
                Text(item.isPick ? "双指缩放查看 · 双击取消精选" : "双指缩放查看 · 双击精选")
                    .font(.caption).foregroundStyle(palette.textMuted)
                    .lineLimit(1).minimumScaleFactor(0.78)
                Spacer(minLength: 0)
            }
            Button { onEdit(item) } label: {
                Label("暗房精修", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.background)
                    .padding(.horizontal, 21).frame(height: 44)
                    .background(palette.textPrimary, in: Capsule())
            }
        }
        .padding(.horizontal, 20)
    }
}

private struct ReviewFrame: View {
    let url: URL
    let thumbnail: UIImage?
    let focused: Bool
    var onDoubleTap: () -> Void
    @State private var preview: UIImage?
    @State private var failed = false
    @State private var currentZoom: CGFloat = 1.0
    @State private var resetTrigger: Int = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            if let photo = preview ?? thumbnail {
                ZoomableReviewPhotoView(
                    image: photo,
                    focused: focused,
                    reduceMotion: reduceMotion,
                    resetTrigger: resetTrigger,
                    onZoomChange: { scale in
                        if abs(currentZoom - scale) > 0.04 || (scale <= 1.02 && currentZoom > 1.02) {
                            currentZoom = scale
                        }
                    },
                    onDoubleTap: onDoubleTap
                )
                .overlay(alignment: .topTrailing) {
                    if currentZoom > 1.06 {
                        Button {
                            resetTrigger &+= 1
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text(String(format: "%.1f× · 复位", currentZoom))
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.72), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.20), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .padding(14)
                        .transition(.opacity)
                    }
                }
            } else if failed {
                ContentUnavailableView("无法读取底片", systemImage: "photo")
            } else {
                ColorFilmLoadingView(size: .regular, lightOnDark: colorScheme == .dark)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: focused) {
            guard focused else { preview = nil; currentZoom = 1.0; return }
            // Wait for a swipe to settle. Keep only one detailed preview in memory.
            do { try await Task.sleep(for: .milliseconds(120)) } catch { return }
            let photo = await ReviewDecoder.shared.load(url)
            guard !Task.isCancelled else { return }
            failed = photo == nil
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) { preview = photo }
        }
        .onDisappear { preview = nil; currentZoom = 1.0 }
    }
}

/// Native 120Hz hardware-accelerated UIScrollView pinch-to-zoom host.
/// Stays smoothly zoomed right where you lift your fingers (zero bounce-back!) with 1-finger panning.
/// Double-tap resets to 1.0× when zoomed in, or triggers pick/unpick when at 1.0×.
private struct ZoomableReviewPhotoView: UIViewRepresentable {
    let image: UIImage
    let focused: Bool
    let reduceMotion: Bool
    let resetTrigger: Int
    let onZoomChange: (CGFloat) -> Void
    let onDoubleTap: () -> Void

    final class ZoomScrollView: UIScrollView {
        let imageView = UIImageView()

        override init(frame: CGRect) {
            super.init(frame: frame)
            imageView.contentMode = .scaleAspectFit
            imageView.isUserInteractionEnabled = false
            imageView.clipsToBounds = true
            addSubview(imageView)
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func layoutSubviews() {
            super.layoutSubviews()
            guard bounds.width > 1, bounds.height > 1 else { return }
            if zoomScale <= 1.01 {
                let targetFrame = fittedFrame(for: imageView.image?.size ?? .zero, in: bounds.size)
                if imageView.frame != targetFrame {
                    imageView.frame = targetFrame
                    contentSize = bounds.size
                }
            }
            centerImageView()
        }

        func fittedFrame(for imageSize: CGSize, in boundsSize: CGSize) -> CGRect {
            guard imageSize.width > 0, imageSize.height > 0 else {
                return CGRect(origin: .zero, size: boundsSize)
            }
            let scale = min(boundsSize.width / imageSize.width, boundsSize.height / imageSize.height)
            let w = imageSize.width * scale
            let h = imageSize.height * scale
            return CGRect(x: (boundsSize.width - w) * 0.5, y: (boundsSize.height - h) * 0.5, width: w, height: h)
        }

        func centerImageView() {
            let offsetX = max((bounds.width - contentSize.width) * 0.5, 0)
            let offsetY = max((bounds.height - contentSize.height) * 0.5, 0)
            imageView.center = CGPoint(x: contentSize.width * 0.5 + offsetX, y: contentSize.height * 0.5 + offsetY)
        }
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        var onDoubleTap: () -> Void
        var onZoomChange: (CGFloat) -> Void
        var reduceMotion: Bool
        var lastImageRef: UIImage?
        var lastResetTrigger: Int = 0
        weak var scrollView: ZoomScrollView?

        init(onDoubleTap: @escaping () -> Void, onZoomChange: @escaping (CGFloat) -> Void, reduceMotion: Bool) {
            self.onDoubleTap = onDoubleTap
            self.onZoomChange = onZoomChange
            self.reduceMotion = reduceMotion
        }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            (scrollView as? ZoomScrollView)?.imageView
        }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            scrollView.isScrollEnabled = scrollView.zoomScale > 1.02
            (scrollView as? ZoomScrollView)?.centerImageView()
            onZoomChange(scrollView.zoomScale)
        }

        func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
            // Stay smoothly zoomed at the exact scale >= 1.08 (ZERO bounce-back!).
            if scale >= 1.08 {
                scrollView.isScrollEnabled = true
                (scrollView as? ZoomScrollView)?.centerImageView()
                onZoomChange(scale)
                return
            }
            if reduceMotion {
                scrollView.setZoomScale(1.0, animated: false)
                scrollView.isScrollEnabled = false
                (scrollView as? ZoomScrollView)?.centerImageView()
                onZoomChange(1.0)
                return
            }
            UIView.animate(
                withDuration: 0.22,
                delay: 0,
                options: [.curveEaseOut, .allowUserInteraction, .beginFromCurrentState]
            ) {
                scrollView.zoomScale = 1.0
                (scrollView as? ZoomScrollView)?.centerImageView()
            } completion: { _ in
                scrollView.isScrollEnabled = false
                (scrollView as? ZoomScrollView)?.centerImageView()
                self.onZoomChange(1.0)
            }
        }

        @objc func handleDoubleTap() {
            if let sv = scrollView, sv.zoomScale > 1.05 {
                sv.setZoomScale(1.0, animated: !reduceMotion)
                sv.isScrollEnabled = false
                sv.centerImageView()
                onZoomChange(1.0)
            } else {
                onDoubleTap()
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onDoubleTap: onDoubleTap, onZoomChange: onZoomChange, reduceMotion: reduceMotion)
    }

    func makeUIView(context: Context) -> ZoomScrollView {
        let sv = ZoomScrollView()
        sv.delegate = context.coordinator
        sv.backgroundColor = .clear
        sv.minimumZoomScale = 1.0
        sv.maximumZoomScale = 4.0
        sv.bouncesZoom = false
        sv.isScrollEnabled = false
        sv.showsHorizontalScrollIndicator = false
        sv.showsVerticalScrollIndicator = false
        sv.contentInsetAdjustmentBehavior = .never
        sv.imageView.image = image
        context.coordinator.lastImageRef = image
        context.coordinator.lastResetTrigger = resetTrigger
        context.coordinator.scrollView = sv

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap))
        doubleTap.numberOfTapsRequired = 2
        sv.addGestureRecognizer(doubleTap)
        return sv
    }

    func updateUIView(_ uiView: ZoomScrollView, context: Context) {
        context.coordinator.onDoubleTap = onDoubleTap
        context.coordinator.onZoomChange = onZoomChange
        context.coordinator.reduceMotion = reduceMotion
        if context.coordinator.lastResetTrigger != resetTrigger {
            context.coordinator.lastResetTrigger = resetTrigger
            uiView.setZoomScale(1.0, animated: !reduceMotion)
            uiView.isScrollEnabled = false
            uiView.centerImageView()
            onZoomChange(1.0)
        }
        if context.coordinator.lastImageRef !== image {
            let oldSize = context.coordinator.lastImageRef?.size
            context.coordinator.lastImageRef = image
            uiView.imageView.image = image
            if oldSize != image.size && uiView.zoomScale <= 1.01 && uiView.bounds.width > 1 {
                uiView.imageView.frame = uiView.fittedFrame(for: image.size, in: uiView.bounds.size)
                uiView.contentSize = uiView.bounds.size
                uiView.centerImageView()
            }
        }
        if !focused && uiView.zoomScale > 1.01 {
            uiView.setZoomScale(1.0, animated: false)
            uiView.isScrollEnabled = false
            uiView.centerImageView()
            onZoomChange(1.0)
        }
    }
}

/// Decode at display resolution off the main actor, even for large original scans.
private actor ReviewDecoder {
    static let shared = ReviewDecoder()

    func load(_ url: URL) -> UIImage? {
        guard !Task.isCancelled,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: 2048
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

private struct PickFlash: View {
    @State private var expanded = false

    var body: some View {
        ZStack {
            ForEach(0..<8) { index in
                Capsule().fill(BrandColor.cream)
                    .frame(width: 2.5, height: expanded ? 3 : 11)
                    .offset(y: expanded ? -53 : -24)
                    .rotationEffect(.degrees(Double(index) * 45))
                    .opacity(expanded ? 0 : 1)
                    .animation(.easeOut(duration: 0.46), value: expanded)
            }
            Image(systemName: "star.fill")
                .font(.system(size: 48, weight: .semibold))
                .foregroundStyle(BrandColor.amber)
                .scaleEffect(expanded ? 1.0 : 0.35)
                .rotationEffect(.degrees(expanded ? 0 : -23))
                .animation(.spring(duration: 0.35, bounce: 0.36), value: expanded)
        }
        .shadow(color: .black.opacity(0.4), radius: 5, y: 2)
        .onAppear { expanded = true }
        .accessibilityHidden(true)
    }
}
