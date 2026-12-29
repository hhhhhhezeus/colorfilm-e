import SwiftUI

enum DarkroomTab: String, CaseIterable, Identifiable {
    case develop = "显影"
    case enlarger = "放大机"
    case optics = "质感"
    case tone = "影调"
    case finish = "边饰"

    var id: String { rawValue }
}

struct DarkroomEditorView: View {
    let palette: ThemePalette
    let item: DarkroomPhotoItem
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @Environment(\.dismiss) private var dismiss

    @AppStorage("colorfilm_pro_mode") private var isProMode: Bool = false
    @State private var recipe: DarkroomRecipe
    @State private var activeTab: DarkroomTab = .develop
    #if os(iOS)
    @State private var originalImage: UIImage? = nil
    @State private var matchedOriginalImage: UIImage? = nil
    @State private var previewImage: UIImage? = nil
    #endif
    @State private var lightTableLit: Bool = true
    @State private var showLoupe: Bool = false
    @State private var loupeAnchor: CGPoint = CGPoint(x: 0.72, y: 0.30)
    @State private var lastSavedRecipe: DarkroomRecipe?
    @State private var isRendering: Bool = false
    @State private var isExporting: Bool = false
    @State private var isComparingOriginal: Bool = false
    @State private var isSplitComparing: Bool = false
    @State private var splitRatio: CGFloat = 0.5
    @State private var histogramData: EditorHistogramData? = nil
    @State private var histogramTask: Task<Void, Never>? = nil
    @State private var toastTask: Task<Void, Never>? = nil
    @State private var renderTask: Task<Void, Never>? = nil
    @State private var showFormulaSheet: Bool = false
    @State private var showJournalOverlay: Bool = false
    @State private var showDeleteConfirm: Bool = false
    @State private var toastMessage: String? = nil
    @Namespace private var editorTabNS

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var visibleTabs: [DarkroomTab] {
        isProMode ? DarkroomTab.allCases : [.develop, .tone, .finish]
    }

    init(palette: ThemePalette, item: DarkroomPhotoItem, spektra: SpektraFilmEngine, darkroomStore: DarkroomLibraryStore) {
        self.palette = palette
        self.item = item
        self.spektra = spektra
        self.darkroomStore = darkroomStore
        _recipe = State(initialValue: item.recipe)
    }

    var body: some View {
        NavigationStack {
            let sideways = verticalSizeClass == .compact
            let axis = sideways ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            axis {
                GeometryReader { geo in
                    let frameRef = previewImage ?? matchedOriginalImage ?? originalImage
                    let activeImg = isComparingOriginal ? (matchedOriginalImage ?? originalImage) : frameRef
                    let rect = OpticalLoupeView.fittedImageRect(
                        imageSize: frameRef?.size ?? CGSize(width: 1, height: 1), in: geo.size, padding: 18)
                    ZStack {
                        LightTableBackdrop(lit: lightTableLit)
                        if let image = activeImg {
                            if isSplitComparing, !showLoupe, let orig = matchedOriginalImage ?? originalImage, let processed = previewImage ?? frameRef {
                                ZStack {
                                    Image(uiImage: processed).resizable().scaledToFill()
                                        .frame(width: rect.width, height: rect.height)
                                        .clipped()
                                    Image(uiImage: orig).resizable().scaledToFill()
                                        .frame(width: rect.width, height: rect.height)
                                        .clipped()
                                        .mask(alignment: .leading) {
                                            Rectangle().frame(width: max(1, rect.width * splitRatio))
                                        }
                                    // Crisp draggable vertical split divider
                                    let divX = max(1, min(rect.width - 1, rect.width * splitRatio))
                                    ZStack {
                                        Rectangle()
                                            .fill(Color.white.opacity(0.92))
                                            .frame(width: 1.5, height: rect.height)
                                            .shadow(color: .black.opacity(0.55), radius: 2)
                                        Circle()
                                            .fill(Color.black.opacity(0.78))
                                            .frame(width: 26, height: 26)
                                            .overlay(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.2))
                                            .overlay(
                                                Image(systemName: "arrow.left.and.right")
                                                    .font(.system(size: 10, weight: .bold))
                                                    .foregroundStyle(.white)
                                            )
                                    }
                                    .position(x: divX, y: rect.height * 0.5)
                                    // Subtle corner labels
                                    VStack {
                                        HStack {
                                            Text("原片")
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.white)
                                                .padding(.horizontal, 6).padding(.vertical, 2.5)
                                                .background(Color.black.opacity(0.62), in: Capsule())
                                            Spacer()
                                            Text("成片")
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(BrandColor.obsidian)
                                                .padding(.horizontal, 6).padding(.vertical, 2.5)
                                                .background(BrandColor.amber.opacity(0.92), in: Capsule())
                                        }
                                        .padding(8)
                                        Spacer()
                                    }
                                }
                                .frame(width: rect.width, height: rect.height)
                                .contentShape(Rectangle())
                                .gesture(
                                    DragGesture(minimumDistance: 0)
                                        .onChanged { val in
                                            splitRatio = max(0.06, min(0.94, val.location.x / max(1, rect.width)))
                                        }
                                )
                                .modifier(TableSurface(lit: lightTableLit, lifted: false, paper: lightTableLit))
                                .position(x: rect.midX, y: rect.midY)
                            } else {
                                Image(uiImage: image).resizable().scaledToFill()
                                    .frame(width: rect.width, height: rect.height)
                                    .clipped()
                                    .modifier(TableSurface(lit: lightTableLit, lifted: false, paper: isComparingOriginal || lightTableLit))
                                    .position(x: rect.midX, y: rect.midY)
                                    .animation(.spring(response: 0.28, dampingFraction: 0.86), value: isComparingOriginal)
                                    .gesture(
                                        DragGesture(minimumDistance: 20)
                                            .onEnded { value in
                                                guard !showLoupe else { return }
                                                if value.translation.width > 36 && !isComparingOriginal {
                                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                                        isComparingOriginal = true
                                                    }
                                                    HapticsEngine.shared.modeClick()
                                                } else if value.translation.width < -36 && isComparingOriginal {
                                                    withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                                        isComparingOriginal = false
                                                    }
                                                    HapticsEngine.shared.modeClick()
                                                } else if value.translation.width < -36 && !isComparingOriginal {
                                                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                                        showJournalOverlay = true
                                                    }
                                                    HapticsEngine.shared.modeClick()
                                                }
                                            }
                                    )
                            }
                            if showLoupe {
                                OpticalLoupeView(image: image, imageFrame: rect, bounds: geo.size,
                                                 surround: LightTableBackdrop.surround(lit: lightTableLit),
                                                 lit: lightTableLit, anchor: $loupeAnchor)
                            }
                        } else { ColorFilmLoadingView(size: .regular, label: "正在显影预览", lightOnDark: !lightTableLit) }

                        if isProMode && !showLoupe, let hist = histogramData {
                            VStack {
                                HStack {
                                    EditorRGBHistogramView(data: hist)
                                        .padding(10)
                                    Spacer()
                                }
                                Spacer()
                            }
                            .allowsHitTesting(false)
                            .transition(.opacity)
                        }

                        if !showLoupe {
                            VStack {
                                Spacer()
                                HStack(spacing: 8) {
                                    Button {
                                        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                                            isSplitComparing = false
                                            isComparingOriginal.toggle()
                                        }
                                        HapticsEngine.shared.modeClick()
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: isComparingOriginal ? "arrow.left" : "arrow.right")
                                                .font(.system(size: 9.5, weight: .bold))
                                            Text(isComparingOriginal ? "原片 · 左滑回成片" : "右滑对比原片")
                                                .font(.system(size: 10, weight: .semibold))
                                        }
                                        .foregroundStyle(isComparingOriginal ? .black : .white.opacity(0.92))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(isComparingOriginal ? BrandColor.amber : Color.black.opacity(0.58), in: Capsule())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
                                            isComparingOriginal = false
                                            isSplitComparing.toggle()
                                        }
                                        HapticsEngine.shared.modeClick()
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "rectangle.split.2x1")
                                                .font(.system(size: 9.5, weight: .bold))
                                            Text("分屏")
                                                .font(.system(size: 10, weight: .semibold))
                                        }
                                        .foregroundStyle(isSplitComparing ? BrandColor.obsidian : .white.opacity(0.92))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(isSplitComparing ? BrandColor.teal : Color.black.opacity(0.58), in: Capsule())
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                                            showJournalOverlay = true
                                        }
                                        HapticsEngine.shared.modeClick()
                                    } label: {
                                        HStack(spacing: 4) {
                                            Image(systemName: "book.pages")
                                                .font(.system(size: 9.5, weight: .bold))
                                            Text("手记")
                                                .font(.system(size: 10, weight: .semibold))
                                        }
                                        .foregroundStyle(.white.opacity(0.92))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(Color.black.opacity(0.58), in: Capsule())
                                        .overlay(Capsule().strokeBorder(BrandColor.amber.opacity(0.45), lineWidth: 0.7))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.bottom, 10)
                            }
                        }
                        if let toastMessage {
                            Text(toastMessage).font(.caption).foregroundStyle(.white)
                                .padding(10).background(.black.opacity(0.8),in:RoundedRectangle(cornerRadius: 6))
                                .allowsHitTesting(false)
                        }
                    }
                    .frame(width:geo.size.width,height:geo.size.height).clipped()
                }
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        LightTableSwitch(lit: $lightTableLit)
                        if isRendering { ColorFilmLoadingView(size: .mini, lightOnDark: palette.preferredColorScheme == .dark) }
                        Text(isComparingOriginal ? "原片" : SpektraFilmOption.find(recipe.filmStockID).title + "  ·  " + recipe.effectiveFormatLabel)
                            .font(.caption.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
                        Spacer(minLength: 0)
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                isProMode.toggle()
                                if !isProMode && !visibleTabs.contains(activeTab) { activeTab = .develop }
                            }
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text("PRO")
                                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                                .foregroundStyle(isProMode ? .black : palette.textMuted)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(isProMode ? BrandColor.teal : palette.surfaceSecondary, in: Capsule())
                        }
                        Button {
                            loupeAnchor = CGPoint(x: 0.5, y: 0.5)
                            showLoupe.toggle()
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Image(systemName: showLoupe ? "minus.magnifyingglass" : "plus.magnifyingglass")
                                .foregroundStyle(showLoupe ? palette.accentSecondary : palette.textPrimary)
                                .frame(width: 44, height: 44)
                        }.accessibilityLabel("检查颗粒")
                    }
                    .padding(.horizontal, 12).foregroundStyle(palette.textPrimary).background(palette.background)

                    // Control Deck Tabs (clean 3-tab Standard / full 5-tab PRO) with sliding matchedGeometry pill
                    HStack(spacing: 4) {
                        ForEach(visibleTabs) { tab in
                            let active = tab == activeTab
                            Button {
                                withAnimation(.interpolatingSpring(stiffness: 380, damping: 28)) {
                                    activeTab = tab
                                }
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Text(tab.rawValue)
                                    .font(.system(size: 11.5, weight: active ? .bold : .medium))
                                    .foregroundColor(active ? palette.onAccent : palette.textMuted)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 30)
                                    .background {
                                        if active {
                                            RoundedRectangle(cornerRadius: 7)
                                                .fill(palette.accent)
                                                .matchedGeometryEffect(id: "editorTab", in: editorTabNS)
                                        }
                                    }
                            }
                            .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.96))
                        }
                    }
                    .padding(4)
                    .background(palette.surface)
                    .overlay(Divider().background(palette.hairline), alignment: .top)
                    .overlay(Divider().background(palette.hairline), alignment: .bottom)

                    // Active Parameter Panel
                    ScrollView {
                        VStack(spacing: 10) {
                            switch activeTab {
                            case .develop: developPanel
                            case .enlarger: enlargerPanel
                            case .optics: opticsPanel
                            case .tone: tonePanel
                            case .finish: finishPanel
                            }
                        }
                        .id(activeTab)
                        .transition(.opacity.combined(with: .offset(y: 6)))
                        .padding(12)
                    }
                    .animation(.smooth(duration: 0.22), value: activeTab)
                    .frame(minHeight: sideways ? 60 : 175, idealHeight: sideways ? nil : 235, maxHeight: sideways ? .infinity : 260)
                    .background(palette.background)
                }
                .frame(width: sideways ? 312 : nil)
            }
            .navigationTitle("暗房显影台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("保存返回") {
                        if recipe == (lastSavedRecipe ?? item.recipe) {
                            dismiss()
                        } else {
                            exportHighRes(toPhotos: false)
                        }
                    }.disabled(isExporting)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showFormulaSheet = true
                    } label: {
                        Image(systemName: "bookmark")
                    }
                    Button(role: .destructive) {
                        showDeleteConfirm = true
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(palette.danger)
                    }
                    .accessibilityLabel("删除底片")
                    Button {
                        recipe = DarkroomRecipe()
                        recipe.filmFormat = item.recipe.filmFormat
                        recipe.isFormatPortrait = item.recipe.isFormatPortrait
                        recipe.syncFilmEdgeToFormat()
                        HapticsEngine.shared.modeClick()
                        showToast("已重置显影参数")
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    Button { exportHighRes(toPhotos: true) } label: {
                        if isExporting {
                            ColorFilmLoadingView(size: .mini, lightOnDark: palette.preferredColorScheme == .dark)
                        } else {
                            Text("导出").fontWeight(.bold)
                        }
                    }
                    .disabled(isExporting)
                }
            }
        }
        .disabled(isExporting)
        .sheet(isPresented: $showFormulaSheet) {
            FormulaLibrarySheet(
                palette: palette,
                darkroomStore: darkroomStore,
                currentRecipe: recipe,
                onApply: { applied in
                    recipe = applied
                    showFormulaSheet = false
                    showToast("已应用配方")
                }
            )
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .overlay {
            if showJournalOverlay {
                let fresh = darkroomStore.items.first(where: { $0.id == item.id }) ?? item
                FilmJournalOverlayView(
                    palette: palette,
                    item: fresh,
                    thumbnail: previewImage ?? darkroomStore.thumbnailImage(for: fresh),
                    fromLeft: false,
                    onSave: { note, mood, weather, location, stamps, emoji in
                        darkroomStore.updateJournal(
                            id: fresh.id,
                            note: note,
                            mood: mood,
                            weather: weather,
                            locationName: location,
                            stamps: stamps,
                            customEmoji: emoji
                        )
                    },
                    onDismiss: {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                            showJournalOverlay = false
                        }
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .trailing).combined(with: .opacity),
                    removal: .move(edge: .trailing).combined(with: .opacity)
                ))
                .zIndex(50)
            }
        }
        .alert("删除这张底片？", isPresented: $showDeleteConfirm) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                renderTask?.cancel()
                darkroomStore.deletePhoto(id: item.id)
                HapticsEngine.shared.modeClick()
                dismiss()
            }
        } message: {
            Text("原图与已显影成片将从暗房移除，此操作不可撤销。")
        }
        .onAppear {
            #if os(iOS)
            originalImage = darkroomStore.loadOriginalImage(for: item)
            previewImage = darkroomStore.loadDevelopedImage(for: item)
            refreshMatchedOriginal()
            refreshHistogram()
            #endif
            if previewImage == nil { scheduleRender() }
        }
        .onChange(of: isProMode) { _, enabled in
            if enabled { refreshHistogram() }
        }
        .onChange(of: recipe) { _, _ in
            scheduleRender()
        }
        .onChange(of: recipe.quarterTurns) { _, _ in refreshMatchedOriginal() }
        .onChange(of: recipe.filmFormat) { _, _ in refreshMatchedOriginal() }
        .onChange(of: recipe.isFormatPortrait) { _, _ in refreshMatchedOriginal() }
        .onChange(of: recipe.filmEdgeEnabled) { _, _ in refreshMatchedOriginal() }
        .onDisappear {
            renderTask?.cancel()
            histogramTask?.cancel()
            toastTask?.cancel()
        }
    }

    // MARK: - Tab 1: Develop
    private var developPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                toggleChip("相纸放大", active: !recipe.scanFilm) { recipe.scanFilm = false }
                toggleChip("底片直扫", active: recipe.scanFilm) { recipe.scanFilm = true }
                toggleChip("黑白银盐", active: recipe.monochrome) { recipe.monochrome.toggle() }
                if recipe.flashShot || isProMode {
                    toggleChip("直闪 ⚡", active: recipe.flashShot) { recipe.flashShot.toggle() }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("胶片卷（18 款 81λ 光谱模型）").font(.system(size: 10.5, weight: .semibold)).foregroundColor(palette.textMuted)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(SpektraFilmOption.all) { film in
                            let active = recipe.filmStockID == film.stockID
                            Button {
                                recipe.selectFilmStock(film.stockID)
                                HapticsEngine.shared.modeClick()
                            } label: {
                                VStack(spacing: 1) {
                                    Text(film.code).font(.system(size: 10, weight: .bold, design: .monospaced))
                                    Text(film.title).font(.system(size: 8.5)).lineLimit(1)
                                }
                                .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                .padding(.horizontal, 9)
                                .frame(height: 36)
                                .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
                            }
                        }
                    }
                }
            }

            if !recipe.scanFilm {
                VStack(alignment: .leading, spacing: 6) {
                    Text("放大相纸 / 电影拷贝").font(.system(size: 10.5, weight: .semibold)).foregroundColor(palette.textMuted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(PrintPaperOption.all) { paper in
                                let active = recipe.printPaperID == paper.id
                                Button {
                                    recipe.printPaperID = paper.id
                                    HapticsEngine.shared.modeClick()
                                } label: {
                                    VStack(spacing: 1) {
                                        Text(paper.code).font(.system(size: 10, weight: .bold, design: .monospaced))
                                        Text(paper.title).font(.system(size: 8.5)).lineLimit(1)
                                    }
                                    .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                    .padding(.horizontal, 9)
                                    .frame(height: 34)
                                    .background(active ? palette.accentSecondary : palette.surface, in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? palette.accentSecondary : palette.hairline, lineWidth: 1))
                                }
                            }
                        }
                    }
                }
            }

            if isProMode {
                // EI Push/Pull + Spectral Filter Correction (PRO)
                HStack(spacing: 6) {
                    Text("迫冲")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(palette.textMuted)
                    ForEach([-1, 0, 1, 2], id: \.self) { stop in
                        let active = recipe.pushPullStops == stop
                        let label = stop == 0 ? "0" : String(format: "%+d", stop)
                        Button {
                            recipe.pushPullStops = stop
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text(label)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }

                HStack(spacing: 6) {
                    ForEach(SpectralFilterCorrection.allCases) { flt in
                        toggleChip(flt.shortName, active: recipe.spectralFilter == flt) {
                            recipe.spectralFilter = flt
                        }
                    }
                }
            }

            sliderRow("曝光补偿 EV", value: $recipe.exposureEV, range: -3.0...3.0, format: "%+.2f EV")
            if isProMode {
                sliderRow("胶片反差 Gamma", value: $recipe.filmGamma, range: 0.6...1.6, format: "%.2f")
            }
        }
    }

    // MARK: - Tab 2: Enlarger
    private var enlargerPanel: some View {
        VStack(spacing: 10) {
            if let tel = item.telemetry {
                let profile = SpektraFilmOption.find(recipe.filmStockID).latitudeProfile
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("拍摄硬件测光遥测")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(palette.accentSecondary)
                            Text(String(
                                format: "EV%.1f · %dK %@ · f/%@ · %@ · ISO %d",
                                tel.measuredEV100, tel.kelvin, tel.tintLabel, tel.apertureLabel, tel.shutterLabel, tel.iso
                            ))
                            .font(.system(size: 9.5, design: .monospaced))
                            .foregroundColor(palette.textPrimary)
                        }
                        Spacer()
                        Button {
                            let cal = ExposureCalculator.autoCalibrateEnlarger(telemetry: tel, profile: profile)
                            recipe.printExposureEV = cal.printExposureEV
                            recipe.yFilterShift = cal.yFilterShift
                            recipe.mFilterShift = cal.mFilterShift
                            recipe.preflashExposure = cal.preflashExposure
                            HapticsEngine.shared.latch(locked: true)
                            showToast("已校准：\(cal.summary)")
                        } label: {
                            Text("自动校准")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(palette.onAccent)
                                .padding(.horizontal, 10)
                                .frame(height: 28)
                                .background(palette.accent, in: Capsule())
                        }
                    }
                    if let d = tel.spotDeltaEV {
                        Text(String(format: "A/B 点测反差 Δ%.1f EV · 迫冲 %+d", d, tel.pushPullStops))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                    }
                }
                .padding(10)
                .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.accentSecondary.opacity(0.45), lineWidth: 1))
            }

            sliderRow("放大曝光 EV", value: $recipe.printExposureEV, range: -2.5...2.5, format: "%+.2f EV")
            sliderRow("黄/蓝滤色 (Y)", value: $recipe.yFilterShift, range: -15...15, format: "%+.1f")
            sliderRow("品/绿滤色 (M)", value: $recipe.mFilterShift, range: -15...15, format: "%+.1f")
            sliderRow("暗部预闪 Preflash", value: $recipe.preflashExposure, range: 0...0.15, format: "%.3f")
            HStack(spacing: 6) {
                toggleChip("相纸反差曲线", active: recipe.printContrastEnabled) { recipe.printContrastEnabled.toggle() }
                toggleChip("白场自动校正", active: recipe.whiteCorrection) { recipe.whiteCorrection.toggle() }
                toggleChip("黑场自动校正", active: recipe.blackCorrection) { recipe.blackCorrection.toggle() }
            }
            if recipe.printContrastEnabled {
                sliderRow("相纸 Gamma", value: $recipe.printGamma, range: 0.5...1.8, format: "%.2f")
            }
        }
    }

    // MARK: - Tab 3: Optics
    private var opticsPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                toggleChip("物理颗粒", active: recipe.enableGrain) { recipe.enableGrain.toggle() }
                toggleChip("红光光晕", active: recipe.enableHalation) { recipe.enableHalation.toggle() }
                toggleChip("柔光镜", active: recipe.enableDiffusion) { recipe.enableDiffusion.toggle() }
                toggleChip("DIR 耦合剂", active: recipe.enableDIRCouplers) { recipe.enableDIRCouplers.toggle() }
            }
            if recipe.enableGrain {
                sliderRow("颗粒面积 (µm²)", value: $recipe.grainAreaUm2, range: 0.05...1.6, format: "%.2f")
                sliderRow("颗粒柔化", value: $recipe.grainBlur, range: 0...2.0, format: "%.2f")
            }
            if recipe.enableHalation {
                sliderRow("光晕强度", value: $recipe.halationAmount, range: 0...4.0, format: "%.2f")
                sliderRow("光晕扩散半径", value: $recipe.halationScale, range: 0.3...2.5, format: "%.2f")
                sliderRow("乳剂散射", value: $recipe.scatterAmount, range: 0...2.5, format: "%.2f")
            }
            if recipe.enableDiffusion {
                HStack(spacing: 5) {
                    ForEach(DiffusionFilterOption.allCases) { opt in
                        let active = recipe.diffusionFamily == opt
                        Button {
                            recipe.diffusionFamily = opt
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text(opt.title)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(active ? palette.onAccent : palette.textMuted)
                                .frame(maxWidth: .infinity)
                                .frame(height: 28)
                                .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                        }
                    }
                }
                sliderRow("柔光强度", value: $recipe.diffusionStrength, range: 0...2.0, format: "%.2f")
                sliderRow("高光暖度", value: $recipe.diffusionWarmth, range: -1.0...1.0, format: "%+.2f")
            }
            if recipe.enableDIRCouplers {
                sliderRow("耦合剂纯度", value: $recipe.dirCouplersAmount, range: 0...2.0, format: "%.2f")
            }
        }
    }

    // MARK: - Tab 4: Tone & Crop
    private var tonePanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 5) {
                Button {
                    recipe.filmFormat = nil
                    recipe.filmEdgeEnabled = false
                    HapticsEngine.shared.modeClick()
                } label: {
                    Text("原图")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(recipe.filmFormat == nil ? palette.onAccent : palette.textMuted)
                        .padding(.horizontal, 8)
                        .frame(height: 28)
                        .background(recipe.filmFormat == nil ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                }
                ForEach(FilmFormat.allCases) { fmt in
                    let active = recipe.filmFormat == fmt
                    Button {
                        recipe.filmFormat = fmt
                        if recipe.filmEdgeEnabled { recipe.syncFilmEdgeToFormat() }
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Text(fmt.rawValue)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundColor(active ? palette.onAccent : palette.textMuted)
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                    }
                }
            }
            HStack(spacing: 6) {
                toggleChip("竖构图", active: recipe.isFormatPortrait) { recipe.isFormatPortrait.toggle() }
                    .disabled(recipe.filmFormat?.isSquare == true || recipe.filmFormat == nil)
                Button {
                    recipe.quarterTurns = (recipe.quarterTurns + 1) % 4
                    HapticsEngine.shared.modeClick()
                } label: {
                    Label("旋转 90°", systemImage: "rotate.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(palette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairline, lineWidth: 1))
                }
            }
            sliderRow("对比度", value: $recipe.contrast, range: 0.6...1.5, format: "%.2f")
            sliderRow("高光", value: $recipe.highlights, range: -1.0...1.0, format: "%+.2f")
            sliderRow("阴影", value: $recipe.shadows, range: -1.0...1.0, format: "%+.2f")
            sliderRow("冷暖色温", value: $recipe.warmth, range: -1.0...1.0, format: "%+.2f")
            sliderRow("品绿色调", value: $recipe.tint, range: -1.0...1.0, format: "%+.2f")
            sliderRow("饱和度", value: $recipe.saturation, range: 0.0...1.8, format: "%.2f")
        }
    }

    // MARK: - Tab 5: Finish (Authentic SpektraLab GPU Film Edge, Archival Mat, Date Back)
    private var finishPanel: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                toggleChip("片边", active: recipe.filmEdgeEnabled) {
                    recipe.filmEdgeEnabled.toggle()
                    if recipe.filmEdgeEnabled {
                        if recipe.filmFormat == nil || recipe.filmFormat == .f4x5 { recipe.filmFormat = .f6x6 }
                        recipe.syncFilmEdgeToFormat()
                    }
                }
                if recipe.filmEdgeEnabled {
                    toggleChip("全片边字", active: recipe.edgePrintEnabled) {
                        recipe.edgePrintEnabled.toggle()
                    }
                    Button {
                        recipe.filmEdgeLayout.distress.seed = UInt32.random(in: 1...UInt32.max)
                        HapticsEngine.shared.modeClick()
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: "dice").font(.system(size: 10.5))
                            Text("随机纹理").font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(palette.textPrimary)
                        .padding(.horizontal, 10)
                        .frame(height: 30)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 8))
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(palette.hairlineStrong, lineWidth: 1))
                    }
                }
            }

            if recipe.filmEdgeEnabled {
                // 1) Physical Gate Format (135 & 120)
                VStack(alignment: .leading, spacing: 5) {
                    Text("画幅").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            ForEach(FilmEdgeLayout.FrameChoice.allCases) { choice in
                                let active = recipe.filmEdgeLayout.frameChoice == choice
                                Button {
                                    recipe.filmEdgeLayout.setFrameChoice(choice)
                                    if choice != .roll66, recipe.filmEdgeLayout.rollGate == .hasselblad {
                                        recipe.filmEdgeLayout.rollGate = .plain
                                    }
                                    switch choice {
                                    case .film35Full, .film35Half: recipe.filmFormat = .f135
                                    case .film35Panorama: recipe.filmFormat = .xpan
                                    case .roll645: recipe.filmFormat = .f645
                                    case .roll66: recipe.filmFormat = .f6x6
                                    case .roll67: recipe.filmFormat = .f6x7
                                    case .roll69: recipe.filmFormat = nil
                                    }
                                    HapticsEngine.shared.modeClick()
                                } label: {
                                    Text(choice.zhShortTitle)
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                        .padding(.horizontal, 9)
                                        .frame(height: 28)
                                        .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
                                }
                            }
                        }
                    }
                }

                // 2) Optical Edge Route (Auto + 5 FilmEdgeTypes)
                VStack(alignment: .leading, spacing: 5) {
                    Text("片边呈现工艺").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 5) {
                            Button {
                                recipe.filmEdgeSelection.mode = .automatic
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Text("自动")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(recipe.filmEdgeSelection.mode == .automatic ? palette.onAccent : palette.textPrimary)
                                    .padding(.horizontal, 9)
                                    .frame(height: 28)
                                    .background(recipe.filmEdgeSelection.mode == .automatic ? palette.accentSecondary : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                            }
                            ForEach(FilmEdgeType.allCases, id: \.self) { edgeType in
                                let active = recipe.filmEdgeSelection.mode == .manual && recipe.filmEdgeSelection.manualType == edgeType
                                Button {
                                    recipe.filmEdgeSelection.mode = .manual
                                    recipe.filmEdgeSelection.manualType = edgeType
                                    HapticsEngine.shared.modeClick()
                                } label: {
                                    Text(edgeType.zhTitle)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                        .padding(.horizontal, 9)
                                        .frame(height: 28)
                                        .background(active ? palette.accentSecondary : palette.surface, in: RoundedRectangle(cornerRadius: 7))
                                        .overlay(RoundedRectangle(cornerRadius: 7).stroke(active ? palette.accentSecondary : palette.hairline, lineWidth: 1))
                                }
                            }
                        }
                    }
                }

                // 3) Roll Gate or 135 Perforation Standard (KS-1870 / BH-1866)
                if recipe.filmEdgeLayout.format == .roll120 {
                    HStack(spacing: 5) {
                        ForEach(FilmEdgeLayout.RollGate.allCases.filter { $0 != .hasselblad }, id: \.self) { g in
                            toggleChip(g.zhTitle, active: recipe.filmEdgeLayout.rollGate == g) {
                                recipe.filmEdgeLayout.rollGate = g
                            }
                        }
                    }
                } else {
                    HStack(spacing: 5) {
                        ForEach(FilmEdgeLayout.SourcePerforations.allCases, id: \.self) { p in
                            toggleChip(p.zhTitle, active: recipe.filmEdgeLayout.sourcePerforations == p) {
                                recipe.filmEdgeLayout.sourcePerforations = p
                            }
                        }
                    }
                }

                // 4) Gate Wear Preset
                HStack(spacing: 5) {
                    Text("片门磨损").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                    ForEach(FilmEdgeGate.Kind.allCases, id: \.self) { kind in
                        let active = recipe.filmEdgeLayout.gate.kind == kind
                        toggleChip(kind.zhTitle, active: active) {
                            recipe.filmEdgeLayout.gate = FilmEdgeGate(kind)
                        }
                    }
                }

                // 5) Zoom (Print Easel vs Scanner Crop)
                let isEnlarger = (recipe.filmEdgeSelection.mode == .manual && recipe.filmEdgeSelection.manualType == .negativePrint)
                    || (recipe.filmEdgeSelection.mode == .automatic && !recipe.scanFilm)
                if recipe.edgePrintEnabled {
                    Text("完整片基  ·  " + (FilmEdgePrint.names[recipe.filmStockID] ?? ""))
                        .font(.caption.monospaced()).foregroundStyle(palette.textMuted)
                } else if isEnlarger {
                    sliderRow("放大机遮幅缩放", value: $recipe.filmEdgeLayout.printZoom, range: 0.90...1.08, format: "%.2f")
                } else {
                    sliderRow("扫描仪取景缩放", value: $recipe.filmEdgeLayout.scanZoom, range: 0.76...1.02, format: "%.2f")
                }

                if isProMode {
                    // 6) Distress (Fog, Light Leak, Dust, Scratches) — PRO
                    sliderRow("片边光雾", value: $recipe.filmEdgeLayout.distress.edgeFog, range: 0...1.0, format: "%.2f")
                    sliderRow("漏光强度", value: $recipe.filmEdgeLayout.distress.leak, range: 0...1.0, format: "%.2f")
                    if recipe.filmEdgeLayout.distress.leak > 0.02 {
                        HStack(spacing: 5) {
                            ForEach(FilmEdgeDistress.LeakShape.allCases, id: \.self) { shape in
                                toggleChip(shape.zhTitle, active: recipe.filmEdgeLayout.distress.leakShape == shape) {
                                    recipe.filmEdgeLayout.distress.leakShape = shape
                                }
                            }
                        }
                    }
                    sliderRow("灰尘毛发", value: $recipe.filmEdgeLayout.distress.dust, range: 0...1.0, format: "%.2f")
                    sliderRow("片基划痕", value: $recipe.filmEdgeLayout.distress.scratches, range: 0...1.0, format: "%.2f")
                }
            }

            // Optional Archival Gallery Print Mat
            VStack(alignment: .leading, spacing: 6) {
                Text("可选画廊相纸外框").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                HStack(spacing: 5) {
                    ForEach(GalleryPrintBorder.allCases) { b in
                        toggleChip(b.shortName, active: recipe.galleryBorder == b) {
                            recipe.galleryBorder = b
                        }
                    }
                }
                if isProMode && recipe.galleryBorder != .none {
                    HStack(spacing: 5) {
                        Text("框宽").font(.system(size: 10, weight: .semibold)).foregroundColor(palette.textMuted)
                        toggleChip("窄", active: recipe.galleryBorderWidth < 0.045) {
                            recipe.galleryBorderWidth = 0.035
                        }
                        toggleChip("标准", active: recipe.galleryBorderWidth >= 0.045 && recipe.galleryBorderWidth <= 0.075) {
                            recipe.galleryBorderWidth = 0.055
                        }
                        toggleChip("宽", active: recipe.galleryBorderWidth > 0.075) {
                            recipe.galleryBorderWidth = 0.095
                        }
                    }
                    HStack(spacing: 5) {
                        ForEach(GalleryPaperTone.allCases) { tone in
                            toggleChip(tone.title, active: recipe.galleryPaperTone == tone) {
                                recipe.galleryPaperTone = tone
                            }
                        }
                    }
                }
            }

            // Quartz LED Date Back
            HStack(spacing: 6) {
                toggleChip("石英 LED 日期背", active: recipe.dateBackEnabled) {
                    recipe.dateBackEnabled.toggle()
                }
                toggleChip("左下角", active: recipe.dateBackCornerRaw == "bottom_left") {
                    recipe.dateBackCornerRaw = "bottom_left"
                }
                toggleChip("右下角", active: recipe.dateBackCornerRaw == "bottom_right") {
                    recipe.dateBackCornerRaw = "bottom_right"
                }
            }

            if recipe.dateBackEnabled {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 5) {
                        ForEach(DateBackConfig.Style.allCases) { st in
                            let active = recipe.dateBackStyleRaw == st.rawValue
                            Button {
                                recipe.dateBackStyleRaw = st.rawValue
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Text(st.title)
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                                    .padding(.horizontal, 9)
                                    .frame(height: 28)
                                    .background(active ? palette.accentSecondary : palette.surface, in: Capsule())
                            }
                        }
                    }
                }
                HStack(spacing: 5) {
                    ForEach(DateBackConfig.LEDTone.allCases) { tone in
                        let active = recipe.dateBackToneRaw == tone.rawValue
                        Button {
                            recipe.dateBackToneRaw = tone.rawValue
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text(tone.rawValue.replacingOccurrences(of: "_", with: " "))
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(active ? palette.onAccent : palette.textMuted)
                                .frame(maxWidth: .infinity)
                                .frame(height: 26)
                                .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
                sliderRow("LED 烧录强度", value: $recipe.dateBackIntensity, range: 0.2...1.0, format: "%.2f")
            }
        }
    }

    // MARK: - Helpers
    private func sliderRow(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, format: String) -> some View {
        VStack(spacing: 2) {
            HStack {
                Text(title).font(.system(size: 10.5)).foregroundColor(palette.textMuted)
                Spacer()
                Text(String(format: format, value.wrappedValue))
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(palette.textPrimary)
            }
            Slider(value: value, in: range)
                .tint(palette.accent)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(palette.hairline, lineWidth: 1))
    }

    private func toggleChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            HapticsEngine.shared.modeClick()
        } label: {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(active ? palette.onAccent : palette.textMuted)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(active ? palette.accent : palette.surface, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
        }
    }

    private func scheduleRender() {
        #if os(iOS)
        guard let source = originalImage else { return }
        renderTask?.cancel()
        let current = recipe
        renderTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 200_000_000)
            guard !Task.isCancelled else { return }
            isRendering = true
            do {
                let out = try await spektra.develop(
                    sourceImage: source,
                    recipe: current,
                    captureDate: item.createdAt,
                    exifLine: item.exifSummary,
                    frameNumber: item.frameNumber ?? 1, edgeFrame: item.edgeFrame,
                    maxLongEdge: 1024,
                    trackDevelopingState: false
                )
                guard !Task.isCancelled else { return }
                previewImage = out.image
                refreshMatchedOriginal()
                refreshHistogram()
            } catch {
                if !Task.isCancelled { showToast("渲染失败：\(error.localizedDescription)") }
            }
            isRendering = false
        }
        #endif
    }

    private func refreshMatchedOriginal() {
        #if os(iOS)
        guard let orig = originalImage else { matchedOriginalImage = nil; return }
        let targetAspect: Double?
        if let p = previewImage, p.size.height > 0 {
            targetAspect = Double(p.size.width / p.size.height)
        } else {
            targetAspect = recipe.filmFormat?.aspectRatio(isPortrait: recipe.isFormatPortrait)
        }
        if let cg = SpektraFilmEngine.normalizeCropAndResize(
            orig,
            aspectRatio: targetAspect,
            quarterTurns: recipe.quarterTurns,
            maxLongEdge: 1600
        ) {
            matchedOriginalImage = UIImage(cgImage: cg)
        } else {
            matchedOriginalImage = orig
        }
        #endif
    }

    private func exportHighRes(toPhotos: Bool) {
        #if os(iOS)
        guard let source = originalImage else { return }
        renderTask?.cancel()
        isRendering = false
        let current = recipe
        isExporting = true
        Task { @MainActor in
            defer { isExporting = false }
            do {
                let out = try await spektra.develop(
                    sourceImage: source,
                    recipe: current,
                    captureDate: item.createdAt,
                    exifLine: item.exifSummary,
                    frameNumber: item.frameNumber ?? 1, edgeFrame: item.edgeFrame,
                    maxLongEdge: 2400,
                    trackDevelopingState: false
                )
                darkroomStore.updatePhoto(id: item.id, developedImage: out.image, recipe: current)
                lastSavedRecipe = current
                if !toPhotos { dismiss(); return }
                previewImage = out.image
                let film = SpektraFilmOption.find(recipe.filmStockID)
                let saved = await spektra.saveToPhotoLibrary(
                    image: out.image,
                    filmName: film.title,
                    formatLabel: recipe.effectiveFormatLabel
                )
                HapticsEngine.shared.latch(locked: true)
                showToast(saved.saved ? "高清成片已存入系统相册" : (saved.message ?? "导出失败"))
            } catch {
                showToast("导出失败：\(error.localizedDescription)")
            }
        }
        #endif
    }

    private func refreshHistogram() {
        #if os(iOS)
        guard isProMode, let img = previewImage else { return }
        histogramTask?.cancel()
        histogramTask = Task { @MainActor in
            let computed = await Task.detached(priority: .utility) {
                EditorHistogramData.compute(from: img)
            }.value
            guard !Task.isCancelled, let computed else { return }
            withAnimation(.easeInOut(duration: 0.16)) {
                histogramData = computed
            }
        }
        #endif
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        toastMessage = text
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2200))
            guard !Task.isCancelled else { return }
            if toastMessage == text { toastMessage = nil }
        }
    }
}

private struct EditorHistogramData: Equatable {
    let r: [CGFloat]
    let g: [CGFloat]
    let b: [CGFloat]
    let luma: [CGFloat]
    let shadowClip: Bool
    let highlightClip: Bool

    #if os(iOS)
    nonisolated static func compute(from image: UIImage) -> EditorHistogramData? {
        guard let cg = image.cgImage else { return nil }
        let side = 64
        var buffer = [UInt8](repeating: 0, count: side * side * 4)
        guard let cs = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(
                data: &buffer, width: side, height: side,
                bitsPerComponent: 8, bytesPerRow: side * 4, space: cs,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        ctx.interpolationQuality = .low
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        let bins = 48
        var hr = [Int](repeating: 0, count: bins)
        var hg = [Int](repeating: 0, count: bins)
        var hb = [Int](repeating: 0, count: bins)
        var hl = [Int](repeating: 0, count: bins)
        var shadowCount = 0
        var hiCount = 0
        let total = side * side

        for i in stride(from: 0, to: buffer.count, by: 4) {
            let r = Int(buffer[i])
            let g = Int(buffer[i + 1])
            let b = Int(buffer[i + 2])
            let y = Int(0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b))
            hr[min(bins - 1, r * bins / 256)] += 1
            hg[min(bins - 1, g * bins / 256)] += 1
            hb[min(bins - 1, b * bins / 256)] += 1
            hl[min(bins - 1, y * bins / 256)] += 1
            if y <= 2 { shadowCount += 1 }
            if y >= 253 { hiCount += 1 }
        }

        let all = (hr + hg + hb + hl).sorted()
        let peak = max(1, all[Int(Double(all.count - 1) * 0.98)])
        func norm(_ arr: [Int]) -> [CGFloat] {
            arr.map { min(1.0, CGFloat($0) / CGFloat(peak)) }
        }
        return EditorHistogramData(
            r: norm(hr), g: norm(hg), b: norm(hb), luma: norm(hl),
            shadowClip: Double(shadowCount) / Double(total) > 0.03,
            highlightClip: Double(hiCount) / Double(total) > 0.03
        )
    }
    #endif
}

private struct EditorRGBHistogramView: View {
    let data: EditorHistogramData

    private func channelPath(_ values: [CGFloat], in size: CGSize) -> Path {
        var path = Path()
        guard values.count > 1 else { return path }
        let stepX = size.width / CGFloat(values.count - 1)
        path.move(to: CGPoint(x: 0, y: size.height))
        for (i, v) in values.enumerated() {
            path.addLine(to: CGPoint(x: CGFloat(i) * stepX, y: size.height * (1.0 - v)))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        path.closeSubpath()
        return path
    }

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { ctx, size in
                ctx.fill(channelPath(data.luma, in: size), with: .color(.white.opacity(0.28)))
                ctx.stroke(channelPath(data.r, in: size), with: .color(BrandColor.coral.opacity(0.88)), lineWidth: 1.1)
                ctx.stroke(channelPath(data.g, in: size), with: .color(BrandColor.teal.opacity(0.88)), lineWidth: 1.1)
                ctx.stroke(channelPath(data.b, in: size), with: .color(Color(hex: 0x6AA8FF).opacity(0.88)), lineWidth: 1.1)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 6)

            HStack {
                if data.shadowClip {
                    Circle().fill(Color(hex: 0x6AA8FF)).frame(width: 4.5, height: 4.5)
                }
                Spacer()
                if data.highlightClip {
                    Circle().fill(BrandColor.coral).frame(width: 4.5, height: 4.5)
                }
            }
            .padding(4)
        }
        .frame(width: 112, height: 44)
        .background(Color.black.opacity(0.68), in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).stroke(Color.white.opacity(0.18), lineWidth: 0.7))
    }
}

struct FormulaLibrarySheet: View {
    let palette: ThemePalette
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    let currentRecipe: DarkroomRecipe
    var onApply: (DarkroomRecipe) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var newName: String = ""

    var body: some View {
        NavigationStack {
            List {
                Section("保存当前参数为新配方") {
                    HStack {
                        TextField("输入配方名称…", text: $newName)
                        Button("保存") {
                            darkroomStore.saveCustomFormula(name: newName, recipe: currentRecipe)
                            newName = ""
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .listRowBackground(palette.surface)
                Section("全部配方（点击立即套用）") {
                    ForEach(darkroomStore.allFormulas) { formula in
                        Button {
                            onApply(formula.recipe)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(formula.name)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundColor(palette.textPrimary)
                                Text(formula.subtitle)
                                    .font(.caption2)
                                    .foregroundColor(palette.textMuted)
                            }
                        }
                        .listRowBackground(palette.surface)
                        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                            if !formula.isBuiltIn {
                                Button(role: .destructive) {
                                    darkroomStore.deleteCustomFormula(id: formula.id)
                                } label: {
                                    Text("删除")
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle("暗房配方库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
