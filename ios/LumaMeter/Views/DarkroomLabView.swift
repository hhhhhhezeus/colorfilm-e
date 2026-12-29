import SwiftUI
import PhotosUI

/// Dedicated standalone Light Table workspace (Tab 3: 观片台) with sleek graphite LED box,
/// 4 film inspection modes (底片 / 去色罩 / 反相 / 成片), continuous strips, Loupe & contact sheets.
struct LightTableWorkspaceView: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var sideways: Bool { verticalSizeClass == .compact }
    @Binding var selectedTheme: AppTheme
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    var onOpenInDarkroom: (DarkroomPhotoItem) -> Void
    var onGoToCamera: () -> Void

    @State private var lightTableLit: Bool = true
    @State private var showTableLoupe: Bool = false
    @State private var loupeAnchor: CGPoint = CGPoint(x: 0.5, y: 0.5)
    @State private var selectedPhotoID: UUID? = nil
    @State private var inspectingPhotoID: UUID? = nil
    @State private var tableZoom: CGFloat = 1.0
    @State private var tablePan: CGSize = .zero
    @State private var itemPendingDelete: DarkroomPhotoItem? = nil
    @State private var contactSheetItems: [DarkroomPhotoItem]? = nil
    @State private var toastMessage: String? = nil
    @Namespace private var tableModeNS

    // Developing tray transition (底片 ↔ 去色罩)
    @State private var developingStatusPhase: DevelopingTrayStatusPhase? = nil
    @State private var waveTask: Task<Void, Never>? = nil

    // Organizer & Filter state
    @State private var showOrganizeSheet: Bool = false
    @State private var filterStockID: String? = nil
    @State private var filterAnnotatedOnly: Bool = false
    @State private var filterStamp: FilmVisualStamp? = nil
    @State private var sortOrder: LightTableSortOrder = .newest
    @State private var currentPage: Int = 0

    // Photo Dossier / Notes / Visual Stamps sheet
    @State private var dossierItem: DarkroomPhotoItem? = nil

    @AppStorage("colorfilm_table_mode") private var displayMode = TableMode.film.rawValue
    @AppStorage("colorfilm_table_tube") private var temperature = 1
    @AppStorage("colorfilm_table_level") private var brightness = 5
    @AppStorage("colorfilm_table_join") private var linked = true
    @AppStorage("colorfilm_table_ruler") private var ruler = true

    @AppStorage("colorfilm_table_highlights") private var highlights = TableHighlights.vivid
    private var positiveDisplay: Bool {
        mode == .developed || selectedItem.map { TableFilm($0, mode: mode).slide } == true
    }
    private var activeHDRLevel: Int { lightTableLit ? max(1, min(5, brightness)) : 0 }

    private var palette: ThemePalette { selectedTheme.palette }
    private var mode: TableMode {
        switch TableMode(rawValue: displayMode) {
        case .developed, .neutral, .print: return .developed
        default: return .film
        }
    }
    private var lamp: TableLamp { TableLamp(lit: lightTableLit, level: brightness, temperature: temperature) }

    private var isDetailActive: Bool {
        inspectingPhotoID != nil
    }

    private var hasActiveFilter: Bool {
        filterStockID != nil || filterAnnotatedOnly || filterStamp != nil
    }

    private var filteredItems: [DarkroomPhotoItem] {
        var list = darkroomStore.items
        if let stock = filterStockID {
            list = list.filter { $0.recipe.filmStockID == stock }
        }
        if let stamp = filterStamp {
            list = list.filter { $0.stamps?.contains(stamp.rawValue) == true }
        }
        if filterAnnotatedOnly {
            list = list.filter(\.hasJournalEntry)
        }
        switch sortOrder {
        case .newest:
            return list
        case .rollOrder:
            return list.sorted { ($0.frameNumber ?? 0) < ($1.frameNumber ?? 0) }
        case .byStock:
            return list.sorted {
                if $0.recipe.filmStockID != $1.recipe.filmStockID {
                    return $0.recipe.filmStockID < $1.recipe.filmStockID
                }
                return $0.createdAt > $1.createdAt
            }
        }
    }

    private var pageCount: Int {
        max(1, (filteredItems.count + 5) / 6)
    }

    private var activeDetailItem: DarkroomPhotoItem? {
        if let id = inspectingPhotoID, let hit = darkroomStore.items.first(where: { $0.id == id }) {
            return hit
        }
        return selectedItem
    }

    private var selectedItem: DarkroomPhotoItem? {
        if let id = inspectingPhotoID, let hit = darkroomStore.items.first(where: { $0.id == id }) {
            return hit
        }
        if let id = selectedPhotoID, let hit = filteredItems.first(where: { $0.id == id }) {
            return hit
        }
        return filteredItems.first ?? darkroomStore.items.first
    }

    private func resetZoom() {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
            tableZoom = 1.0
            tablePan = .zero
        }
    }

    private func clampedPan(_ pan: CGSize, zoom: CGFloat, in size: CGSize) -> CGSize {
        let maxX = max(0, size.width * (zoom - 1.0) * 0.5)
        let maxY = max(0, size.height * (zoom - 1.0) * 0.5)
        return CGSize(
            width: min(max(pan.width, -maxX), maxX),
            height: min(max(pan.height, -maxY), maxY)
        )
    }

    private var currentIndex: Int {
        filteredItems.firstIndex { $0.id == selectedItem?.id } ?? 0
    }

    private var visibleSheet: [DarkroomPhotoItem] {
        let safePage = min(max(0, currentPage), pageCount - 1)
        return Array(filteredItems.dropFirst(safePage * 6).prefix(6))
    }

    private func triggerModeSwitch(to target: TableMode) {
        guard target != mode else { return }
        waveTask?.cancel()
        let toPositive = (target == .developed)
        developingStatusPhase = .developing(toPositive: toPositive)
        HapticsEngine.shared.modeClick()
        withAnimation(.spring(response: 0.26, dampingFraction: 0.86)) {
            displayMode = target.rawValue
            loupeAnchor = CGPoint(x: 0.5, y: 0.5)
            tableZoom = 1.0
            tablePan = .zero
        }
        waveTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(720))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.24)) {
                developingStatusPhase = .completed(toPositive: toPositive)
            }
            HapticsEngine.shared.dialTick()
            try? await Task.sleep(for: .milliseconds(720))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.26)) {
                developingStatusPhase = nil
            }
        }
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                // Header Toolbar
                HStack(spacing: 0) {
                    if isDetailActive, let detail = activeDetailItem {
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                inspectingPhotoID = nil
                                showTableLoupe = false
                                tableZoom = 1.0
                                tablePan = .zero
                            }
                            HapticsEngine.shared.modeClick()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left").font(.system(size: 13, weight: .semibold))
                                Text("观片台").font(.system(size: 14, weight: .semibold))
                            }
                            .foregroundStyle(BrandColor.amber)
                            .frame(height: 44)
                            .contentShape(Rectangle())
                        }
                        Spacer(minLength: 8)
                        Text("#\(currentIndex + 1) · \(SpektraFilmOption.find(detail.recipe.filmStockID).title)")
                            .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                            .lineLimit(1)
                        Spacer(minLength: 8)
                    } else {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("观片台").font(.system(size: 19, weight: .semibold))
                            Text("\(darkroomStore.items.count) 张底片 · 双击看详情")
                                .font(.caption.monospacedDigit()).foregroundStyle(palette.textMuted)
                        }
                        Spacer()
                    }
                    if !darkroomStore.items.isEmpty {
                        if !isDetailActive {
                            Button {
                                showOrganizeSheet = true
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Image(systemName: "rectangle.3.group")
                                    .foregroundStyle(hasActiveFilter ? palette.accentSecondary : palette.textPrimary)
                                    .frame(width: 40, height: 44)
                            }
                            .accessibilityLabel("整理胶片")
                        }
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                                showTableLoupe.toggle()
                                if showTableLoupe {
                                    tableZoom = 1.0
                                    tablePan = .zero
                                    loupeAnchor = CGPoint(x: 0.5, y: 0.5)
                                }
                            }
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Image(systemName: showTableLoupe ? "minus.magnifyingglass" : "plus.magnifyingglass")
                                .foregroundStyle(showTableLoupe ? palette.accentSecondary : palette.textPrimary)
                                .frame(width: 40, height: 44)
                        }
                        .accessibilityLabel(showTableLoupe ? "收起拟真放大镜" : "开启拟真放大镜")
                        arrangementMenu
                    }
                }
                .foregroundStyle(palette.textPrimary)
                .buttonStyle(.plain)
                .padding(.leading, 18).padding(.trailing, 6).frame(height: sideways ? 44 : 58)
                .workspacePart(.heading)

                if darkroomStore.items.isEmpty {
                    emptyTable.workspacePart(.surface)
                } else {
                    if sideways {
                        HStack(spacing: 0) {
                            tableCanvas.workspacePart(.surface)
                            VStack(spacing: 8) {
                                modeTools.workspacePart(.instruments)
                                Spacer(minLength: 0)
                                tableControls.workspacePart(.actions)
                            }
                            .padding(.top, 6)
                            .frame(width: 244)
                        }
                    } else {
                        modeTools.workspacePart(.instruments)
                        tableCanvas.workspacePart(.surface)
                        tableControls.workspacePart(.actions)
                    }
                }
            }

            if let toast = toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.84), in: Capsule())
                        .padding(.top, 56)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .onAppear {
            if displayMode == TableMode.neutral.rawValue || displayMode == TableMode.print.rawValue {
                displayMode = TableMode.developed.rawValue
            } else if displayMode == TableMode.inverted.rawValue {
                displayMode = TableMode.film.rawValue
            }
        }
        .onDisappear {
            waveTask?.cancel()
            waveTask = nil
        }
        .onChange(of: filteredItems.count) { _, _ in
            let maxPage = max(0, pageCount - 1)
            if currentPage > maxPage {
                currentPage = maxPage
            }
        }
        .sheet(isPresented: $showOrganizeSheet) {
            LightTableOrganizeSheet(
                palette: palette,
                items: darkroomStore.items,
                filterStockID: $filterStockID,
                filterStamp: $filterStamp,
                filterAnnotatedOnly: $filterAnnotatedOnly,
                sortOrder: $sortOrder,
                onArrange: { style in
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                        darkroomStore.arrangeLightTable(style: style)
                        currentPage = 0
                    }
                    HapticsEngine.shared.modeClick()
                    showToast("已按「\(style.rawValue)」整理观片台")
                },
                onResetFilters: {
                    filterStockID = nil
                    filterStamp = nil
                    filterAnnotatedOnly = false
                    currentPage = 0
                }
            )
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(item: $dossierItem) { target in
            let fresh = darkroomStore.items.first(where: { $0.id == target.id }) ?? target
            FilmJournalOverlayView(
                palette: palette, item: fresh, thumbnail: darkroomStore.thumbnailImage(for: fresh),
                onSave: { note, mood, weather, location, stamps, emoji in
                    darkroomStore.updateJournal(id: fresh.id, note: note, mood: mood, weather: weather,
                                                locationName: location, stamps: stamps, customEmoji: emoji)
                },
                onDismiss: { dossierItem = nil }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: Binding(
            get: { contactSheetItems != nil },
            set: { if !$0 { contactSheetItems = nil } }
        )) {
            if let sheetItems = contactSheetItems {
                ContactSheetPreviewSheet(
                    palette: palette, items: sheetItems, tableMode: mode,
                    darkroomStore: darkroomStore, spektra: spektra
                )
                .preferredColorScheme(palette.preferredColorScheme)
            }
        }
        .alert("删除这张底片？", isPresented: Binding(
            get: { itemPendingDelete != nil },
            set: { if !$0 { itemPendingDelete = nil } }
        )) {
            Button("取消", role: .cancel) { itemPendingDelete = nil }
            Button("删除", role: .destructive) {
                if let target = itemPendingDelete {
                    darkroomStore.deletePhoto(id: target.id)
                    if selectedPhotoID == target.id { selectedPhotoID = darkroomStore.items.first?.id }
                    if inspectingPhotoID == target.id {
                        inspectingPhotoID = darkroomStore.items.first?.id
                        if inspectingPhotoID == nil { showTableLoupe = false }
                    }
                    itemPendingDelete = nil
                    HapticsEngine.shared.modeClick()
                    showToast("已删除底片")
                }
            }
        } message: {
            Text("原图与已显影成片将从暗房移除，此操作不可撤销。")
        }
    }

    @ViewBuilder
    private var modeTools: some View {
        // Clean 2-mode strip: 底片 ↔ 去色罩 (developed positive strip with chemical sweep)
        HStack(spacing: 4) {
            ForEach(TableMode.visibleCases, id: \.rawValue) { option in
                let active = option == mode
                Button {
                    withAnimation(.interpolatingSpring(stiffness: 380, damping: 28)) {
                        triggerModeSwitch(to: option)
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 12.5, weight: active ? .semibold : .regular))
                        .foregroundStyle(active ? .white : palette.textMuted)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background {
                            if active {
                                RoundedRectangle(cornerRadius: 7)
                                    .fill(Color(hex: 0x26282E))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7)
                                            .stroke(BrandColor.amber.opacity(0.65), lineWidth: 0.9)
                                    )
                                    .matchedGeometryEffect(id: "tableModePill", in: tableModeNS)
                            }
                        }
                }
                .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.96))
            }
        }
        .padding(.horizontal, 12)
        .padding(.bottom, (pageCount > 1 || hasActiveFilter) && !isDetailActive ? 4 : 8)

        if (pageCount > 1 || hasActiveFilter) && !isDetailActive {
            HStack(spacing: 8) {
                if hasActiveFilter {
                    Button {
                        filterStockID = nil
                        filterStamp = nil
                        filterAnnotatedOnly = false
                        currentPage = 0
                        HapticsEngine.shared.modeClick()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "line.3.horizontal.decrease.circle.fill")
                                .font(.system(size: 10))
                            Text("\(filteredItems.count) 张 · 清除筛选")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(BrandColor.coral, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                if pageCount > 1 {
                    HStack(spacing: 6) {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                                currentPage = max(0, currentPage - 1)
                            }
                            HapticsEngine.shared.dialTick()
                        } label: {
                            Image(systemName: "chevron.left").font(.system(size: 10, weight: .bold))
                                .frame(width: 36, height: 34)
                        }
                        .disabled(currentPage == 0)
                        Text("第 \(min(currentPage, pageCount - 1) + 1) / \(pageCount) 页")
                            .font(.system(size: 10, weight: .medium, design: .monospaced))
                            .foregroundStyle(palette.textMuted)
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                                currentPage = min(pageCount - 1, currentPage + 1)
                            }
                            HapticsEngine.shared.dialTick()
                        } label: {
                            Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold))
                                .frame(width: 36, height: 34)
                        }
                        .disabled(currentPage >= pageCount - 1)
                    }
                    .foregroundStyle(palette.textPrimary)
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }

    private var tableCanvas: some View {
        // Sleek Charcoal LED Light Box Canvas
        GeometryReader { proxy in
            let glass = CGSize(width: max(1, proxy.size.width - 20), height: max(1, proxy.size.height - 20))
            let board = BenchLayout(items: visibleSheet, mode: mode, linked: linked, size: glass)
            let maxZoom: CGFloat = isDetailActive ? 5.0 : 4.0

            ZStack {
                LightTableBackdrop(
                    lit: lightTableLit, level: brightness, temperature: temperature,
                    millimetre: board.scale, ruler: ruler && !isDetailActive, bezel: 10
                )
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    if !isDetailActive && tableZoom > 1.05 {
                        resetZoom()
                        HapticsEngine.shared.modeClick()
                    }
                }

                LightTableZoomLayer(
                    bounds: glass,
                    maxZoom: maxZoom,
                    enabled: !showTableLoupe,
                    zoom: $tableZoom,
                    pan: $tablePan,
                    onReset: resetZoom
                ) {
                    if isDetailActive, let focus = activeDetailItem {
                        BenchImage(
                            item: focus, mode: mode, revision: darkroomStore.contentRevision,
                            hdrLevel: activeHDRLevel, lampTemperature: temperature, highlights: highlights,
                            store: darkroomStore, large: true
                        ) { frame in
                            let rect = OpticalLoupeView.fittedImageRect(imageSize: frame.current.size, in: glass, padding: 12)
                            ZStack {
                                DevelopingFilmFrameView(frame: frame, hdr: activeHDRLevel > 0)
                                    .frame(width: rect.width, height: rect.height)
                                    .modifier(TableSurface(lit: lightTableLit, luma: lamp.luma, lifted: false, paper: mode == .developed, hdrBacked: activeHDRLevel > 0))
                                    .position(x: rect.midX, y: rect.midY)
                                    .contentShape(Rectangle())
                                    .onTapGesture(count: 2) {
                                        guard !showTableLoupe else { return }
                                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                            if tableZoom > 1.05 {
                                                tableZoom = 1.0
                                                tablePan = .zero
                                            } else {
                                                tableZoom = 2.5
                                            }
                                        }
                                        HapticsEngine.shared.modeClick()
                                    }
                                    .simultaneousGesture(
                                        DragGesture(minimumDistance: 24)
                                            .onEnded { val in
                                                guard !showTableLoupe && tableZoom <= 1.05 else { return }
                                                let dx = val.translation.width
                                                let dy = val.translation.height
                                                if abs(dx) > abs(dy) && abs(dx) > 44 {
                                                    step(dx < 0 ? 1 : -1)
                                                } else if dy < -44 && abs(dy) > abs(dx) {
                                                    dossierItem = focus
                                                    HapticsEngine.shared.modeClick()
                                                }
                                            }
                                    )
                                if showTableLoupe {
                                    OpticalLoupeView(
                                        image: frame.current, imageFrame: rect, bounds: glass,
                                        surround: lamp.surround,
                                        lit: lightTableLit,
                                        luma: lamp.luma,
                                        paper: mode == .developed,
                                        tubeColor: lamp.tube,
                                        anchor: $loupeAnchor
                                    )
                                }
                            }
                        }
                        .frame(width: glass.width, height: glass.height)
                        .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    } else {
                        let boardStrips = ZStack {
                            ForEach(board.runs) { run in
                                BenchStrip(
                                    run: run, scale: board.scale, glass: glass, lamp: lamp, mode: mode,
                                    selected: selectedItem?.id, revision: darkroomStore.contentRevision,
                                    hdrLevel: activeHDRLevel, lampTemperature: temperature, highlights: highlights,
                                    store: darkroomStore,
                                    allowStripDrag: !showTableLoupe && tableZoom <= 1.05,
                                    onSelect: { item in
                                        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
                                            selectedPhotoID = item.id
                                        }
                                        HapticsEngine.shared.modeClick()
                                    },
                                    onInspect: { item in
                                        withAnimation(.spring(response: 0.30, dampingFraction: 0.86)) {
                                            selectedPhotoID = item.id
                                            inspectingPhotoID = item.id
                                            tableZoom = 1.0
                                            tablePan = .zero
                                        }
                                        HapticsEngine.shared.modeClick()
                                    }
                                )
                                .zIndex(run.contains(selectedItem?.id) ? 2 : 1)
                            }
                        }
                        .frame(width: glass.width, height: glass.height)

                        ZStack {
                            boardStrips

                            if showTableLoupe {
                                BoardOpticalLoupeView(
                                    bounds: glass,
                                    lit: lightTableLit,
                                    luma: lamp.luma,
                                    tubeColor: lamp.tube,
                                    surround: lamp.surround,
                                    anchor: $loupeAnchor
                                ) {
                                    boardStrips
                                }
                                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                            }
                        }
                        .frame(width: glass.width, height: glass.height)
                    }
                }

                VStack {
                    if let phase = developingStatusPhase {
                        DevelopingTrayStatusPill(phase: phase)
                            .padding(.top, 14)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    Spacer()
                }
                .animation(.spring(response: 0.28, dampingFraction: 0.86), value: developingStatusPhase)
                .allowsHitTesting(false)

                // Subtle bottom hint + loupe button
                VStack {
                    Spacer()
                    HStack {
                        if isDetailActive && !showTableLoupe, let focus = activeDetailItem {
                            Button {
                                dossierItem = focus
                                HapticsEngine.shared.modeClick()
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.up")
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text("上滑档案手记")
                                        .font(.system(size: 10.5, weight: .semibold))
                                }
                                .foregroundStyle(.white.opacity(0.92))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.68), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.7))
                            }
                            .buttonStyle(.plain)
                        }
                        Spacer()
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                showTableLoupe.toggle()
                                if showTableLoupe {
                                    tableZoom = 1.0
                                    tablePan = .zero
                                    loupeAnchor = CGPoint(x: 0.5, y: 0.5)
                                }
                            }
                            HapticsEngine.shared.modeClick()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: showTableLoupe ? "minus.magnifyingglass" : "plus.magnifyingglass")
                                    .font(.system(size: 11.5, weight: .bold))
                                Text(showTableLoupe ? "收起放大镜" : "拟真放大镜")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(showTableLoupe ? .black : .white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(showTableLoupe ? BrandColor.amber : Color.black.opacity(0.72), in: Capsule())
                            .overlay(Capsule().stroke(showTableLoupe ? BrandColor.amber : Color.white.opacity(0.22), lineWidth: 0.8))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(14)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
    }

    @ViewBuilder
    private var tableControls: some View {
        SlimLampControls(highlights: $highlights, positive: positiveDisplay, lit: $lightTableLit, brightness: $brightness, temperature: $temperature)
        if let current = selectedItem { sleekActionRail(current) }
    }

    private var emptyTable: some View {
        VStack(spacing: 0) {
            ZStack {
                LightTableBackdrop(lit: lightTableLit, level: brightness, temperature: temperature, bezel: 12)
                VStack(spacing: 12) {
                    Image(systemName: "film")
                        .font(.system(size: 32, weight: .light))
                    Text("观片台为空").font(.headline)
                    Button(action: onGoToCamera) {
                        Label("去胶片相机拍摄", systemImage: "camera.aperture")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(height: 36)
                            .background(BrandColor.coral, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(lightTableLit ? Color.black.opacity(0.75) : Color.white.opacity(0.85))
            }
            SlimLampControls(highlights: $highlights, positive: positiveDisplay, lit: $lightTableLit, brightness: $brightness, temperature: $temperature)
        }
    }

    private var arrangementMenu: some View {
        Menu {
            Toggle("相邻画格连片", isOn: $linked).disabled(mode == .print)
            Toggle("毫米标尺", isOn: $ruler).disabled(showTableLoupe || mode == .print)
            Button {
                withAnimation(.easeOut(duration: 0.28)) { darkroomStore.resetLightTableLayout() }
            } label: { Label("重新排齐", systemImage: "rectangle.3.group") }
            Button {
                contactSheetItems = visibleSheet
            } label: { Label("导出当前接触印相页", systemImage: "rectangle.grid.2x2") }
                .disabled(visibleSheet.isEmpty)
            if let current = selectedItem {
                Button(role: .destructive) {
                    itemPendingDelete = current
                } label: { Label("删除当前底片", systemImage: "trash") }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("排列与导出")
    }

    private func sleekActionRail(_ item: DarkroomPhotoItem) -> some View {
        let film = SpektraFilmOption.find(item.recipe.filmStockID)
        return VStack(spacing: 7) {
            if isDetailActive {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        detailMetaChip(item.createdAt.formatted(.dateTime.month().day().hour().minute()))
                        detailMetaChip(film.code)
                        detailMetaChip(item.recipe.effectiveFormatLabel)
                        if let t = item.telemetry {
                            detailMetaChip(String(format: "EV%.1f", t.measuredEV100))
                            detailMetaChip("\(t.kelvin)K")
                            detailMetaChip("ƒ/\(t.apertureLabel) · \(t.shutterLabel) · ISO \(t.iso)")
                        } else if !item.exifSummary.isEmpty {
                            detailMetaChip(item.exifSummary)
                        }
                    }
                }
            }
            let axis = sideways ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
            axis {
                HStack(spacing: 8) {
                    Button { step(-1) } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(palette.surfaceSecondary, in: Circle())
                    }
                    .disabled(darkroomStore.items.count < 2)
                    .opacity(darkroomStore.items.count < 2 ? 0.35 : 1)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(film.title)
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .lineLimit(1)
                            Text(item.recipe.effectiveFormatLabel)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(palette.accentSecondary)
                        }
                        if let t = item.telemetry {
                            Text(String(format: "#%d · EV%.1f · %dK · ƒ/%@ %@", currentIndex + 1, t.measuredEV100, t.kelvin, t.apertureLabel, t.shutterLabel))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(palette.textMuted)
                                .lineLimit(1)
                        } else {
                            Text("第 \(currentIndex + 1) / \(darkroomStore.items.count) 张")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(palette.textMuted)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Button { step(1) } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(palette.surfaceSecondary, in: Circle())
                    }
                    .disabled(darkroomStore.items.count < 2)
                    .opacity(darkroomStore.items.count < 2 ? 0.35 : 1)
                }
                HStack(spacing: sideways ? 22 : 8) {
                    Button {
                        dossierItem = item
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Image(systemName: item.hasJournalEntry ? "doc.text.fill" : "doc.text")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(item.hasJournalEntry ? palette.accentSecondary : palette.textPrimary)
                            .frame(width: 34, height: 34)
                            .background(palette.surfaceSecondary, in: Circle())
                    }
                    .accessibilityLabel("档案与手记")

                    Button {
                        itemPendingDelete = item
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(palette.danger)
                            .frame(width: 34, height: 34)
                            .background(palette.danger.opacity(0.12), in: Circle())
                    }
                    .accessibilityLabel("删除底片")

                    Button {
                        onOpenInDarkroom(item)
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Text("暗房")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 14)
                            .frame(height: 34)
                            .background(BrandColor.coral, in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(palette.surface)
        .overlay(alignment: .top) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
        .buttonStyle(.plain)
    }

    private func detailMetaChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .medium, design: .monospaced))
            .foregroundStyle(palette.textMuted)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(palette.surfaceSecondary, in: Capsule())
    }

    private func step(_ delta: Int) {
        let n = filteredItems.count
        guard n > 0 else { return }
        let nextIdx = (currentIndex + delta + n) % n
        let nextID = filteredItems[nextIdx].id
        withAnimation(.spring(response: 0.25, dampingFraction: 0.86)) {
            selectedPhotoID = nextID
            currentPage = nextIdx / 6
            if inspectingPhotoID != nil { inspectingPhotoID = nextID }
            tableZoom = 1.0
            tablePan = .zero
            loupeAnchor = CGPoint(x: 0.5, y: 0.5)
        }
        HapticsEngine.shared.dialTick()
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.18)) { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if toastMessage == text {
                withAnimation(.easeInOut(duration: 0.25)) { toastMessage = nil }
            }
        }
    }
}

/// Dedicated Professional Darkroom Library & Editor Host (Tab 4: 暗房).
struct DarkroomLabView: View {
    @Binding var selectedTheme: AppTheme
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @Binding var editingPhoto: DarkroomPhotoItem?
    var onGoToCamera: () -> Void

    @AppStorage("colorfilm_pro_mode") private var isProMode: Bool = false
    @State private var revision = 0
    @State private var pickerItem: PhotosPickerItem? = nil
    @State private var isImporting: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var picksOnly = false
    @State private var isSelecting: Bool = false
    @State private var selectedIDs: Set<UUID> = []
    @State private var showDeleteAlert: Bool = false
    @State private var showBatchFormulaSheet: Bool = false
    @State private var isBatchRunning: Bool = false
    @State private var contactSheetItems: [DarkroomPhotoItem]? = nil
    @State private var journalPhoto: DarkroomPhotoItem? = nil
    @State private var toastMessage: String? = nil

    private var palette: ThemePalette { selectedTheme.palette }

    private var gridItems: [DarkroomPhotoItem] {
        picksOnly ? darkroomStore.items.filter(\.isPick) : darkroomStore.items
    }

    private var selection: [DarkroomPhotoItem] {
        gridItems.filter { selectedIDs.contains($0.id) }
    }

    private var isAllSelected: Bool {
        !gridItems.isEmpty && selection.count == gridItems.count
    }

    private func toggleSelectAll() {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.2)) {
            if isAllSelected {
                selectedIDs.removeAll()
            } else {
                selectedIDs = Set(gridItems.map(\.id))
            }
        }
        HapticsEngine.shared.modeClick()
    }

    private func togglePickFilter() {
        guard !isSelecting && !isBatchRunning else { return }
        HapticsEngine.shared.dialTick()
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.26)) { picksOnly.toggle() }
    }

    private func togglePick(_ item: DarkroomPhotoItem) {
        guard !isSelecting && !isBatchRunning else { return }
        let saved = withAnimation(reduceMotion ? nil : .smooth(duration: 0.23)) {
            darkroomStore.togglePick(id: item.id)
        }
        if saved {
            HapticsEngine.shared.latch(locked: !item.isPick)
        } else {
            showToast("精选标记保存失败，请检查剩余空间")
        }
    }

    var body: some View {
        ZStack {
            palette.background.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text("暗房").font(.system(size: 19, weight: .semibold))
                            Button {
                                withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                    isProMode.toggle()
                                }
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Text("PRO")
                                    .font(.system(size: 9.5, weight: .heavy, design: .monospaced))
                                    .foregroundStyle(isProMode ? .black : palette.textMuted)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(isProMode ? BrandColor.teal : palette.surfaceSecondary, in: Capsule())
                            }
                        }
                        if isSelecting {
                            Text("已选 \(selection.count) / \(gridItems.count) 张")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(selection.count > 0 ? BrandColor.amber : palette.textMuted)
                        } else {
                            Text(picksOnly ? "精选 · \(gridItems.count) 张" : "\(darkroomStore.items.count) 张可精修底片")
                                .font(.caption.monospacedDigit()).foregroundStyle(palette.textMuted)
                        }
                    }
                    Spacer()

                    if isSelecting {
                        Button(action: toggleSelectAll) {
                            HStack(spacing: 4) {
                                Image(systemName: isAllSelected ? "checkmark.circle.fill" : "checkmark.circle")
                                    .font(.system(size: 13, weight: .semibold))
                                Text(isAllSelected ? "取消全选" : "全选")
                                    .font(.system(size: 12.5, weight: .semibold))
                            }
                            .foregroundStyle(isAllSelected ? BrandColor.obsidian : palette.textPrimary)
                            .padding(.horizontal, 11)
                            .frame(height: 32)
                            .background(isAllSelected ? BrandColor.amber : palette.surfaceSecondary, in: Capsule())
                            .overlay(Capsule().stroke(isAllSelected ? BrandColor.amber : palette.hairlineStrong, lineWidth: 0.8))
                        }
                        .disabled(isBatchRunning)
                        .accessibilityLabel(isAllSelected ? "取消全选" : "全选全部底片")

                        Button {
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                                isSelecting = false
                                selectedIDs.removeAll()
                            }
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text("完成")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(palette.accentSecondary)
                                .padding(.horizontal, 8)
                                .frame(height: 44)
                        }
                        .disabled(isBatchRunning)
                    } else {
                        if !darkroomStore.items.isEmpty || picksOnly {
                            Button(action: togglePickFilter) {
                                Image(systemName: picksOnly ? "star.fill" : "star")
                                    .font(.system(size: 19, weight: .medium))
                                    .foregroundStyle(picksOnly ? BrandColor.amber : palette.textPrimary)
                                    .symbolEffect(.bounce, value: picksOnly && !reduceMotion)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .accessibilityLabel(picksOnly ? "显示全部底片" : "只看精选")
                            .disabled(isBatchRunning)
                        }
                        if !gridItems.isEmpty {
                            Button {
                                withAnimation(.spring(response: 0.24, dampingFraction: 0.85)) {
                                    isSelecting = true
                                }
                                HapticsEngine.shared.modeClick()
                            } label: {
                                Text("多选")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 8)
                                    .frame(height: 44)
                            }
                            .disabled(isBatchRunning)
                        }

                        PhotosPicker(selection: $pickerItem, matching: .images) {
                            Group {
                                if isImporting { ColorFilmLoadingView(size: .mini, lightOnDark: palette.preferredColorScheme == .dark) }
                                else { Image(systemName: "plus").font(.title3.weight(.medium)) }
                            }.frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("导入照片").disabled(isImporting || isBatchRunning)
                    }
                }
                .foregroundStyle(palette.textPrimary)
                .buttonStyle(.plain)
                .padding(.leading, 18).padding(.trailing, 6).frame(height: 58)
                .overlay(alignment: .bottom) { Rectangle().fill(palette.hairline).frame(height: 0.5) }
                .workspacePart(.heading)

                if picksOnly && gridItems.isEmpty {
                    ContentUnavailableView {
                        Label("还没有精选", systemImage: "star")
                    } description: {
                        Text("点亮底片左上角的星星，或在相机回看时双击照片。")
                    } actions: {
                        Button("查看全部底片", action: togglePickFilter)
                            .foregroundStyle(palette.accentSecondary).frame(minHeight: 44)
                    }
                } else if darkroomStore.items.isEmpty {
                    VStack(spacing: 14) {
                        Spacer()
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 38, weight: .light))
                            .foregroundStyle(palette.textDim)
                        Text("暗房暂无底片").font(.headline).foregroundStyle(palette.textPrimary)
                        Text("导入相册照片或使用胶片相机拍摄，在此进行 81λ 专业冲印精修。")
                            .font(.caption).foregroundStyle(palette.textMuted)
                            .multilineTextAlignment(.center).padding(.horizontal, 40)
                        HStack(spacing: 14) {
                            PhotosPicker(selection: $pickerItem, matching: .images) {
                                Label("导入相册", systemImage: "photo.badge.plus")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 16).frame(height: 38)
                                    .background(BrandColor.coral, in: Capsule())
                            }
                            Button(action: onGoToCamera) {
                                Label("去拍摄", systemImage: "camera")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 16).frame(height: 38)
                                    .background(palette.surface, in: Capsule())
                                    .overlay(Capsule().stroke(palette.hairlineStrong, lineWidth: 1))
                            }
                        }
                        Spacer()
                    }
                    .workspacePart(.surface)
                } else {
                    gridView.workspacePart(.surface)
                }
            }

            if let toast = toastMessage {
                VStack {
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.84), in: Capsule())
                        .padding(.top, 56)
                    Spacer()
                }
                .allowsHitTesting(false)
                .transition(.opacity)
            }
        }
        .onChange(of: gridItems.map(\.id)) { _, visible in
            selectedIDs.formIntersection(visible)
            if visible.isEmpty { isSelecting = false }
        }
        .onChange(of: pickerItem) { _, newItem in
            guard let item = newItem else { return }
            importPhoto(item)
        }
        .fullScreenCover(item: $editingPhoto, onDismiss: { revision &+= 1 }) { item in
            DarkroomEditorView(
                palette: palette, item: item, spektra: spektra, darkroomStore: darkroomStore
            )
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(isPresented: Binding(
            get: { contactSheetItems != nil },
            set: { if !$0 { contactSheetItems = nil } }
        )) {
            if let sheetItems = contactSheetItems {
                ContactSheetPreviewSheet(
                    palette: palette, items: sheetItems, tableMode: .film,
                    darkroomStore: darkroomStore, spektra: spektra
                )
                .preferredColorScheme(palette.preferredColorScheme)
            }
        }
        .sheet(isPresented: $showBatchFormulaSheet) {
            let sampleRecipe = selection.first?.recipe ?? spektra.activeCameraRecipe
            FormulaLibrarySheet(
                palette: palette, darkroomStore: darkroomStore, currentRecipe: sampleRecipe,
                onApply: { applied in
                    showBatchFormulaSheet = false
                    batchApplyFormula(applied)
                }
            )
            .preferredColorScheme(palette.preferredColorScheme)
        }
        .overlay {
            if let target = journalPhoto {
                let fresh = darkroomStore.items.first(where: { $0.id == target.id }) ?? target
                FilmJournalOverlayView(
                    palette: palette,
                    item: fresh,
                    thumbnail: darkroomStore.thumbnailImage(for: fresh),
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
                            journalPhoto = nil
                        }
                    }
                )
                .transition(.asymmetric(
                    insertion: .move(edge: .leading).combined(with: .opacity),
                    removal: .move(edge: .leading).combined(with: .opacity)
                ))
                .zIndex(50)
            }
        }
        .alert("确认删除选中的 \(selectedIDs.count) 张底片？", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                let ids = selection.map(\.id)
                for id in ids { darkroomStore.deletePhoto(id: id) }
                selectedIDs.removeAll()
                isSelecting = false
                showToast("已删除 \(ids.count) 张底片")
            }
        } message: {
            Text("原图与已显影成片将从暗房移除，此操作不可撤销。")
        }
    }

    private var gridView: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 148, maximum: 226), spacing: 8)], spacing: 10) {
                    ForEach(gridItems) { item in
                        let isChecked = selectedIDs.contains(item.id)
                        SwipeableDarkroomCard(
                            enabled: !isSelecting && !isBatchRunning,
                            onTap: {
                                if isSelecting {
                                    if isChecked { selectedIDs.remove(item.id) }
                                    else { selectedIDs.insert(item.id) }
                                    HapticsEngine.shared.modeClick()
                                } else {
                                    editingPhoto = item
                                    HapticsEngine.shared.modeClick()
                                }
                            },
                            onSwipeRight: {
                                HapticsEngine.shared.latch(locked: true)
                                withAnimation(.interpolatingSpring(stiffness: 300, damping: 28)) {
                                    journalPhoto = item
                                }
                            }
                        ) {
                            gridCard(item)
                        }
                        .transition(reduceMotion ? .identity : .scale(scale: 0.95).combined(with: .opacity))
                    }
                }
                .padding(12)
                .padding(.bottom, isSelecting ? 78 : 14)
            }

            if isSelecting {
                batchActionBar
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    private var batchActionBar: some View {
        let count = selection.count
        return HStack(spacing: 4) {
            Button(action: toggleSelectAll) {
                batchBtn(
                    isAllSelected ? "取消全选" : "全选",
                    icon: isAllSelected ? "checkmark.circle.fill" : "checkmark.circle",
                    highlighted: isAllSelected
                )
            }
            Button { batchExportSelected() } label: {
                batchBtn("导出", icon: "square.and.arrow.down")
            }.disabled(count == 0 || isBatchRunning)
            Button {
                contactSheetItems = selection
            } label: {
                batchBtn("印相页", icon: "rectangle.grid.2x2")
            }.disabled(count == 0 || isBatchRunning)
            Button { showBatchFormulaSheet = true } label: {
                batchBtn("配方", icon: "wand.and.stars")
            }.disabled(count == 0 || isBatchRunning)
            Button { showDeleteAlert = true } label: {
                batchBtn("删除", icon: "trash", danger: true)
            }.disabled(count == 0 || isBatchRunning)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.hairlineStrong, lineWidth: 1))
        .disabled(isBatchRunning)
        .opacity(isBatchRunning ? 0.65 : 1)
    }

    private func batchBtn(_ title: String, icon: String, danger: Bool = false, highlighted: Bool = false) -> some View {
        VStack(spacing: 2) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold))
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(danger ? palette.danger : (highlighted ? BrandColor.amber : palette.textPrimary))
        .frame(maxWidth: .infinity, minHeight: 40)
        .contentShape(Rectangle())
    }

    private func gridCard(_ item: DarkroomPhotoItem) -> some View {
        let film = SpektraFilmOption.find(item.recipe.filmStockID)
        let isChecked = selectedIDs.contains(item.id)
        return VStack(alignment: .leading, spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    palette.surfaceSecondary.frame(height: 168)
                        .overlay {
                            if let img = darkroomStore.thumbnailImage(for: item) {
                                Image(uiImage: img).resizable().scaledToFill()
                            }
                        }
                        .clipped()
                    if isSelecting {
                        Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(isChecked ? BrandColor.amber : .white.opacity(0.9))
                            .shadow(color: .black.opacity(0.5), radius: 2)
                            .padding(8)
                    } else {
                        Text(item.recipe.effectiveFormatLabel)
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 4))
                            .padding(6)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 10))

                HStack {
                    Text(film.code)
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.accentSecondary)
                    if let mood = item.resolvedMood {
                        Text(mood.emoji)
                            .font(.system(size: 10))
                    }
                    if let weather = item.resolvedWeather {
                        Image(systemName: weather.symbolName)
                            .font(.system(size: 9))
                            .foregroundStyle(Color(hex: weather.hexColor))
                    }
                    Spacer()
                    if item.recipe.filmEdgeEnabled {
                        Text("片边")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                    } else {
                        Text(item.recipe.monochrome ? "B&W" : (item.source == "camera" ? "实拍" : "导入"))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(palette.textMuted)
                    }
                }
                .padding(.horizontal, 2)
            }
            .padding(6)
            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(isChecked && isSelecting ? BrandColor.amber : palette.hairline, lineWidth: isChecked && isSelecting ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 12))
        .contextMenu {
            if !isSelecting && !isBatchRunning {
                Button { editingPhoto = item } label: { Label("进入暗房精修", systemImage: "slider.horizontal.3") }
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                        journalPhoto = item
                    }
                } label: { Label("底片手记 · 心情天气", systemImage: "book.pages") }
                Button { togglePick(item) } label: { Label(item.isPick ? "取消精选" : "标为精选", systemImage: item.isPick ? "star.slash" : "star") }
                Button(role: .destructive) { darkroomStore.deletePhoto(id: item.id) } label: { Label("删除底片", systemImage: "trash") }
            }
        }
        .overlay(alignment: .topLeading) {
            if !isSelecting {
                Button { togglePick(item) } label: {
                    Image(systemName: item.isPick ? "star.fill" : "star")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(item.isPick ? BrandColor.amber : .white)
                        .symbolEffect(.bounce, value: item.isPick && !reduceMotion)
                        .frame(width: 28, height: 28)
                        .background(.black.opacity(0.5), in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .padding(4).buttonStyle(.plain)
                .accessibilityLabel(item.isPick ? "取消精选" : "标为精选")
            }
        }
        .disabled(isBatchRunning)
    }

    private func importPhoto(_ pickerItem: PhotosPickerItem) {
        isImporting = true
        Task { @MainActor in
            defer {
                isImporting = false
                self.pickerItem = nil
            }
            do {
                guard let data = try await pickerItem.loadTransferable(type: Data.self) else {
                    showToast("无法读取相册图片"); return
                }
                #if os(iOS)
                guard let raw = UIImage(data: data) else {
                    showToast("图片格式不支持"); return
                }
                var recipe = spektra.activeCameraRecipe
                recipe.filmEdgeEnabled = false
                recipe.filmFormat = nil
                let number = darkroomStore.reserveFrame()
                let developed = try await spektra.develop(
                    sourceImage: raw, recipe: recipe, captureDate: Date(),
                    exifLine: "IMPORTED", frameNumber: number, maxLongEdge: 1600,
                    trackDevelopingState: false
                )
                let highlights = await BenchRenderer.shared.highlightMap(from: data)
                let added = darkroomStore.addPhoto(
                    originalImage: raw, highlights: highlights, developedImage: developed.image, recipe: recipe,
                    exifSummary: "相册导入", source: "import", frameNumber: number
                )
                picksOnly = false
                editingPhoto = added
                #endif
            } catch {
                showToast("导入失败：\(error.localizedDescription)")
            }
        }
    }

    private func batchExportSelected() {
        #if os(iOS)
        let targets = selection
        guard !targets.isEmpty else { return }
        isBatchRunning = true
        Task { @MainActor in
            defer { isBatchRunning = false }
            var savedCount = 0
            for (idx, item) in targets.enumerated() {
                showToast("正在导出 \(idx + 1)/\(targets.count)…")
                if let img = darkroomStore.loadDevelopedImage(for: item) {
                    let film = SpektraFilmOption.find(item.recipe.filmStockID)
                    let res = await spektra.saveToPhotoLibrary(image: img, filmName: film.title, formatLabel: item.recipe.effectiveFormatLabel)
                    if res.saved { savedCount += 1 }
                }
            }
            HapticsEngine.shared.latch(locked: true)
            showToast("已导出 \(savedCount)/\(targets.count) 张到相册")
            isSelecting = false
            selectedIDs.removeAll()
        }
        #endif
    }

    private func batchApplyFormula(_ formula: DarkroomRecipe) {
        #if os(iOS)
        let targets = selection
        guard !targets.isEmpty else { return }
        isBatchRunning = true
        Task { @MainActor in
            defer { isBatchRunning = false; revision &+= 1 }
            var done = 0
            for (idx, item) in targets.enumerated() {
                showToast("套用配方 \(idx + 1)/\(targets.count)…")
                guard let orig = darkroomStore.loadOriginalImage(for: item) else { continue }
                if let out = try? await spektra.develop(
                    sourceImage: orig, recipe: formula, captureDate: item.createdAt,
                    exifLine: item.exifSummary, frameNumber: item.frameNumber ?? 1, edgeFrame: item.edgeFrame,
                    maxLongEdge: 2048, trackDevelopingState: false
                ) {
                    darkroomStore.updatePhoto(id: item.id, developedImage: out.image, recipe: formula)
                    done += 1
                }
            }
            HapticsEngine.shared.latch(locked: true)
            showToast("已批量更新 \(done)/\(targets.count) 张底片")
            isSelecting = false
            selectedIDs.removeAll()
        }
        #endif
    }

    private func showToast(_ text: String) {
        withAnimation(.easeInOut(duration: 0.18)) { toastMessage = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if toastMessage == text {
                withAnimation(.easeInOut(duration: 0.25)) { toastMessage = nil }
            }
        }
    }
}

private struct PreviewKey: Hashable {
    let id: UUID
    let mode: TableMode
    let revision: Int
    let hdrLevel: Int
    let lampTemperature: Int
    let highlights: TableHighlights
    init(item: DarkroomPhotoItem, mode: TableMode, revision: Int, hdrLevel: Int = 0, lampTemperature: Int = 1, highlights: TableHighlights = .vivid) {
        id = item.id
        self.mode = mode
        self.revision = revision
        self.hdrLevel = hdrLevel
        self.lampTemperature = lampTemperature
        self.highlights = highlights
    }
}

private struct BenchRenderedFrame {
    let current: UIImage
    let outgoing: UIImage?
    let progress: CGFloat
    let isPendingTarget: Bool
    let toPositive: Bool
}

/// The photograph has its own display layer so shadows, SwiftUI masks and
/// transition snapshots do not flatten the extended-linear buffer into SDR.
private struct IlluminatedFrame: UIViewRepresentable {
    let image: UIImage
    let fit: Bool

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isOpaque = false
        view.isUserInteractionEnabled = false
        view.layer.minificationFilter = .trilinear
        if #available(iOS 26.0, *) {
            view.layer.preferredDynamicRange = .high
        } else {
            view.layer.wantsExtendedDynamicRangeContent = true
        }
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        let layer = view.layer
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.contentsGravity = fit ? .resizeAspect : .resize
        if let cg = image.cgImage, (layer.contents as AnyObject?) !== cg {
            layer.contents = cg
        }
        CATransaction.commit()
    }
}

/// Frame-level developing cross-dissolve matching the camera's post-capture `DevelopingTrayCard`.
/// Keeps resting HDR rendering completely clean with zero extra overlay layers.
private struct DevelopingFilmFrameView: View {
    let frame: BenchRenderedFrame
    let hdr: Bool
    var scaledToFit: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @ViewBuilder
    private func styledImage(_ img: UIImage) -> some View {
        if hdr, img.cgImage?.bitsPerComponent == 16 {
            IlluminatedFrame(image: img, fit: scaledToFit)
        } else if scaledToFit {
            Image(uiImage: img)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .allowedDynamicRange(hdr ? .high : .standard)
        } else {
            Image(uiImage: img)
                .resizable()
                .interpolation(.high)
                .allowedDynamicRange(hdr ? .high : .standard)
        }
    }

    var body: some View {
        if frame.outgoing == nil && !frame.isPendingTarget {
            styledImage(frame.current)
        } else {
            let sheenColors: [Color] = frame.toPositive
                ? [.clear, BrandColor.teal.opacity(0.28), BrandColor.cream.opacity(0.42), .clear]
                : [.clear, BrandColor.amber.opacity(0.24), BrandColor.coral.opacity(0.26), .clear]
            ZStack {
                styledImage(frame.outgoing ?? frame.current)
                    .opacity(frame.isPendingTarget ? 1.0 : Double(1.0 - frame.progress))
                if !frame.isPendingTarget {
                    styledImage(frame.current)
                        .opacity(Double(frame.progress))
                        .scaleEffect(reduceMotion ? 1.0 : 1.0 + (1.0 - frame.progress) * 0.05)
                }
            }
            .overlay {
                if !reduceMotion {
                    GeometryReader { geo in
                        if frame.isPendingTarget {
                            TimelineView(.animation) { timeline in
                                let t = timeline.date.timeIntervalSinceReferenceDate
                                let phase = (t * 0.95).truncatingRemainder(dividingBy: 1.0)
                                LinearGradient(colors: sheenColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                    .offset(x: (phase * 2.4 - 1.2) * geo.size.width)
                            }
                        } else {
                            LinearGradient(colors: sheenColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                                .offset(x: (frame.progress * 2.4 - 1.2) * geo.size.width)
                                .opacity(Double(sin(frame.progress * .pi)))
                        }
                    }
                    .allowsHitTesting(false)
                }
            }
            .clipped()
        }
    }
}

private struct BenchImage<Content: View>: View {
    let item: DarkroomPhotoItem
    let mode: TableMode
    let revision: Int
    var hdrLevel: Int = 0
    var lampTemperature: Int = 1
    var highlights: TableHighlights = .vivid
    let store: DarkroomLibraryStore
    let large: Bool
    @ViewBuilder let display: (BenchRenderedFrame) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var loadedItemID: UUID?
    @State private var loadedMode: TableMode?
    @State private var outgoingImage: UIImage?
    @State private var developProgress: CGFloat = 1.0
    @State private var isPendingTarget: Bool = false
    @State private var transitionToPositive: Bool = true
    @State private var clearOutgoingTask: Task<Void, Never>?
    @State private var failed = false

    private var syncCachedImage: UIImage? {
        guard !large else { return nil }
        let key = BenchRenderer.cacheKey(
            itemID: item.id, mode: mode, revision: revision, large: false,
            hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights
        )
        return SyncBenchImageCache.shared.image(for: key)
    }

    var body: some View {
        let activeFrame: BenchRenderedFrame? = {
            if loadedItemID == item.id, let img = image {
                return BenchRenderedFrame(
                    current: img,
                    outgoing: outgoingImage,
                    progress: developProgress,
                    isPendingTarget: isPendingTarget,
                    toPositive: transitionToPositive
                )
            }
            if let hit = syncCachedImage {
                return BenchRenderedFrame(
                    current: hit,
                    outgoing: nil,
                    progress: 1.0,
                    isPendingTarget: false,
                    toPositive: mode == .developed
                )
            }
            return nil
        }()
        Group {
            if let frame = activeFrame { display(frame) }
            else if failed { Image(systemName: "photo.badge.exclamationmark").foregroundStyle(.gray) }
            else { ColorFilmLoadingView(size: .mini, lightOnDark: true) }
        }
        .task(id: PreviewKey(item: item, mode: mode, revision: revision, hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights)) {
            failed = false
            let url = store.developedFile(for: item)
            let isModeSwitch = (loadedItemID == item.id && loadedMode != nil && loadedMode != mode && image != nil)
            if loadedItemID != item.id {
                clearOutgoingTask?.cancel()
                outgoingImage = nil
                isPendingTarget = false
                developProgress = 1.0
                image = nil
            } else if isModeSwitch {
                clearOutgoingTask?.cancel()
                outgoingImage = isPendingTarget ? (outgoingImage ?? image) : image
                transitionToPositive = (mode == .developed)
                isPendingTarget = true
                developProgress = 0.0
            }

            var resolved: UIImage? = nil
            var wasCacheHit = false
            if !large {
                let key = BenchRenderer.cacheKey(
                    itemID: item.id, mode: mode, revision: revision, large: false,
                    hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights
                )
                if let hit = SyncBenchImageCache.shared.image(for: key) {
                    resolved = hit
                    wasCacheHit = true
                }
            }
            if resolved == nil {
                let input = TableFilm(item, mode: mode)
                if let rendered = await BenchRenderer.shared.render(
                    input, file: url, revision: revision, large: large,
                    hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights
                ) {
                    resolved = UIImage(cgImage: rendered)
                }
            }
            guard !Task.isCancelled else { return }
            guard let resolved else {
                isPendingTarget = false
                outgoingImage = nil
                developProgress = 1.0
                failed = true
                return
            }

            if isModeSwitch {
                if wasCacheHit {
                    try? await Task.sleep(for: .milliseconds(35))
                    guard !Task.isCancelled else { return }
                }
                let duration: Double = reduceMotion ? 0.22 : 0.72
                image = resolved
                loadedItemID = item.id
                loadedMode = mode
                isPendingTarget = false
                withAnimation(.easeInOut(duration: duration)) {
                    developProgress = 1.0
                }
                clearOutgoingTask?.cancel()
                clearOutgoingTask = Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(reduceMotion ? 260 : 780))
                    guard !Task.isCancelled else { return }
                    outgoingImage = nil
                }
            } else {
                let hadImage = (image != nil && loadedItemID == item.id)
                let update = {
                    image = resolved
                    loadedItemID = item.id
                    loadedMode = mode
                    isPendingTarget = false
                    developProgress = 1.0
                    outgoingImage = nil
                }
                if hadImage {
                    withAnimation(.easeInOut(duration: 0.18), update)
                } else {
                    update()
                }
            }
        }
        .onDisappear {
            clearOutgoingTask?.cancel()
        }
    }
}

struct BenchRun: Identifiable {
    var frames: [DarkroomPhotoItem]
    let unit: CGSize
    let upright: Bool
    var center: CGPoint = .zero
    var id: UUID { frames[0].id }
    func contains(_ id: UUID?) -> Bool { frames.contains { $0.id == id } }
    var size: CGSize {
        CGSize(width: unit.width * (upright ? 1 : CGFloat(frames.count)),
               height: unit.height * (upright ? CGFloat(frames.count) : 1))
    }
}

struct BenchLayout {
    let runs: [BenchRun]
    let scale: CGFloat

    init(items: [DarkroomPhotoItem], mode: TableMode, linked: Bool, size: CGSize) {
        var groups: [BenchRun] = []
        for item in items {
            let film = TableFilm(item, mode: mode)
            let spec = FactoryTape.transport(film.layout.frameChoice)
            let maxCount = (film.roll || film.layout.frame35 == .panorama) ? 2 : 3
            if linked, mode != .print, !film.sheet,
               let last = groups.last, let previous = last.frames.first,
               last.frames.count < maxCount, let a = item.edgeFrame, let b = previous.edgeFrame,
               item.exposedBack?.roll == previous.exposedBack?.roll,
               a > 0, b > 0, a == b - 1, a % spec.count != 0,
               previous.recipe.filmStockID == item.recipe.filmStockID,
               previous.recipe.monochrome == item.recipe.monochrome,
               previous.recipe.filmFormat == item.recipe.filmFormat,
               previous.recipe.isFormatPortrait == item.recipe.isFormatPortrait,
               last.upright == film.vertical, !TableFilm(previous, mode: mode).sheet,
               TableFilm(previous, mode: mode).layout.frameChoice == film.layout.frameChoice {
                groups[groups.count - 1].frames.insert(item, at: 0)
            } else {
                groups.append(BenchRun(frames: [item], unit: mode == .print ? CGSize(width: 61, height: 61) : film.dimensions,
                                       upright: film.vertical))
            }
        }
        let w = max(1, size.width - 30), h = max(1, size.height - 52)
        var best: CGFloat = 0
        var rows: [[Int]] = []
        for columns in 1...max(1, min(groups.count, 3)) {
            let trial = stride(from: 0, to: groups.count, by: columns).map { start in
                Array(start..<min(start + columns, groups.count))
            }
            let widest = trial.map { row in row.reduce(CGFloat(0)) { $0 + groups[$1].size.width + 6 } }.max() ?? 1
            let high = trial.reduce(CGFloat(0)) { total, row in total + (row.map { groups[$0].size.height }.max() ?? 0) + 7 }
            let candidate = min(w / widest, h / max(1, high))
            if candidate > best { best = candidate; rows = trial }
        }
        let heights = rows.map { row in (row.map { groups[$0].size.height }.max() ?? 0) + 7 }
        var y = (size.height - heights.reduce(0, +) * best) / 2 + 6
        for (j, row) in rows.enumerated() {
            let width = row.reduce(CGFloat(0)) { $0 + groups[$1].size.width + 6 }
            var x = (size.width - width * best) / 2
            for n in row {
                let stride = (groups[n].size.width + 6) * best
                groups[n].center = CGPoint(x: x + stride / 2, y: y + heights[j] * best / 2)
                x += stride
            }
            y += heights[j] * best
        }
        runs = groups
        scale = best
    }
}

private struct BenchStrip: View {
    let run: BenchRun
    let scale: CGFloat
    let glass: CGSize
    let lamp: TableLamp
    let mode: TableMode
    let selected: UUID?
    let revision: Int
    var hdrLevel: Int = 0
    var lampTemperature: Int = 1
    var highlights: TableHighlights = .vivid
    @ObservedObject var store: DarkroomLibraryStore
    let allowStripDrag: Bool
    let onSelect: (DarkroomPhotoItem) -> Void
    let onInspect: (DarkroomPhotoItem) -> Void
    @GestureState private var offset: CGSize = .zero
    @GestureState private var turning: Angle = .zero

    private var leader: DarkroomPhotoItem { run.frames[0] }
    private var home: CGPoint {
        leader.placedByHand == true
            ? CGPoint(x: leader.tableX * glass.width, y: leader.tableY * glass.height) : run.center
    }

    private func placement(_ angle: Double, _ offset: CGSize) -> (center: CGPoint, factor: CGFloat) {
        let a = angle * .pi / 180
        let width = scale * (run.size.width * abs(cos(a)) + run.size.height * abs(sin(a)))
        let height = scale * (run.size.height * abs(cos(a)) + run.size.width * abs(sin(a)))
        let factor = max(0.001, min(1, (glass.width - 8) / max(1, width), (glass.height - 8) / max(1, height)))
        let x = width * factor / 2 + 3
        let y = height * factor / 2 + 3
        return (CGPoint(x: max(x, min(glass.width - x, home.x + offset.width)),
                        y: max(y, min(glass.height - y, home.y + offset.height))), factor)
    }

    private func commit(_ angle: Double, _ shift: CGSize) {
        let center = placement(angle, shift).center
        store.updateLightTablePosition(id: leader.id, x: center.x / glass.width, y: center.y / glass.height,
                                       rotation: angle.truncatingRemainder(dividingBy: 360))
    }

    var body: some View {
        let angle = leader.tableRotation + turning.degrees
        let pose = placement(angle, offset)
        let moving = offset != .zero || turning != .zero
        let unit = CGSize(width: run.unit.width * scale, height: run.unit.height * scale)
        let axis = run.upright ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        axis {
            ForEach(run.frames) { item in
                BenchImage(
                    item: item, mode: mode, revision: revision,
                    hdrLevel: hdrLevel, lampTemperature: lampTemperature, highlights: highlights,
                    store: store, large: false
                ) { frame in
                    if run.frames.count > 1 {
                        DevelopingFilmFrameView(frame: frame, hdr: hdrLevel > 0)
                    } else {
                        DevelopingFilmFrameView(frame: frame, hdr: hdrLevel > 0, scaledToFit: true)
                            .modifier(TableSurface(lit: lamp.lit, luma: lamp.luma, lifted: moving, paper: mode == .developed || mode == .print, hdrBacked: hdrLevel > 0))
                    }
                }
                .frame(width: unit.width, height: unit.height)
                .overlay(alignment: .topTrailing) {
                    if let emoji = item.customEmoji, !emoji.isEmpty {
                        Text(emoji)
                            .font(.system(size: 11))
                            .padding(2)
                            .background(Color.black.opacity(0.48), in: Circle())
                            .padding(3)
                    } else if let firstRaw = item.stamps?.first, let stamp = FilmVisualStamp(rawValue: firstRaw) {
                        FilmStampBadgeView(stamp: stamp, compact: true)
                            .padding(3)
                    }
                }
                .overlay(alignment: .bottom) {
                    if selected == item.id {
                        let side = run.upright && run.frames.count > 1
                        Capsule().fill(BrandColor.amber)
                            .frame(width: side ? 2 : unit.width * 0.24, height: side ? unit.height * 0.24 : 2)
                            .shadow(color: BrandColor.amber.opacity(0.45), radius: 2)
                            .offset(x: side ? unit.width / 2 + 5 : 0, y: side ? -unit.height * 0.38 : 5)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) {
                    onSelect(item)
                    onInspect(item)
                }
                .onTapGesture(count: 1) {
                    onSelect(item)
                }
                .accessibilityLabel(SpektraFilmOption.find(item.recipe.filmStockID).title + " " + item.recipe.effectiveFormatLabel)
                .accessibilityAddTraits(selected == item.id ? [.isSelected, .isButton] : .isButton)
            }
        }
        .modifier(StripShadow(joined: run.frames.count > 1, lit: lamp.lit, luma: lamp.luma, lifted: moving, hdrBacked: hdrLevel > 0))
        .gesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .global)
                .updating($offset) { drag, state, _ in if allowStripDrag { state = drag.translation } }
                .onChanged { _ in if allowStripDrag && !run.contains(selected) { onSelect(leader) } }
                .onEnded { drag in if allowStripDrag { commit(angle, drag.translation) } },
            including: allowStripDrag ? .all : .subviews
        )
        .simultaneousGesture(
            RotationGesture()
                .updating($turning) { rotation, state, _ in if allowStripDrag { state = rotation } }
                .onEnded { rotation in if allowStripDrag { commit(leader.tableRotation + rotation.degrees, offset) } },
            including: allowStripDrag ? .all : .subviews
        )
        .onLongPressGesture(minimumDuration: 0.48) {
            guard allowStripDrag else { return }
            commit(leader.tableRotation + 15, .zero)
            HapticsEngine.shared.modeClick()
        }
        .scaleEffect(pose.factor * (moving ? 1.018 : 1))
        .rotationEffect(.degrees(angle))
        .position(pose.center)
        .animation(.spring(response: 0.26, dampingFraction: 0.86), value: moving)
    }
}

private struct StripShadow: ViewModifier {
    let joined: Bool
    let lit: Bool
    let luma: Double
    let lifted: Bool
    var hdrBacked: Bool = false
    @ViewBuilder func body(content: Content) -> some View {
        if joined { content.modifier(TableSurface(lit: lit, luma: luma, lifted: lifted, hdrBacked: hdrBacked)) }
        else { content }
    }
}

private struct ContactSheetPreviewSheet: View {
    let palette: ThemePalette
    let items: [DarkroomPhotoItem]
    let tableMode: TableMode
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @ObservedObject var spektra: SpektraFilmEngine
    @Environment(\.dismiss) private var dismiss

    @State private var style: ContactSheetStyle = .darkroomBlack
    @State private var showChinagraphMarks: Bool = true
    @State private var isRendering = false
    @State private var isSaving = false
    @State private var statusMessage: String?
    #if os(iOS)
    @State private var renderedImage: UIImage?
    #endif

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack(spacing: 8) {
                    Picker("印相样式", selection: $style) {
                        ForEach(ContactSheetStyle.allCases) { opt in
                            Text(opt.title).tag(opt)
                        }
                    }
                    .pickerStyle(.segmented)

                    if items.contains(where: \.isPick) {
                        Button {
                            withAnimation(.snappy(duration: 0.2)) {
                                showChinagraphMarks.toggle()
                            }
                            HapticsEngine.shared.dialTick()
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: showChinagraphMarks ? "pencil.circle.fill" : "pencil.circle")
                                    .font(.system(size: 13, weight: .bold))
                                Text("红蜡笔")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(showChinagraphMarks ? .white : palette.textMuted)
                            .padding(.horizontal, 10)
                            .frame(height: 31)
                            .background(showChinagraphMarks ? Color(hex: 0xFF543E) : palette.surfaceSecondary, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)

                ZStack {
                    Color(hex: 0x161719)
                    #if os(iOS)
                    if let img = renderedImage {
                        Image(uiImage: img)
                            .resizable().scaledToFit().padding(14)
                            .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                    } else if isRendering {
                        ColorFilmLoadingView(size: .stage, label: "正在排版 8×10 接触印相页…", lightOnDark: true)
                    }
                    #endif
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 14)

                if let msg = statusMessage {
                    Text(msg).font(.caption.weight(.semibold)).foregroundStyle(palette.accentSecondary)
                }

                #if os(iOS)
                HStack(spacing: 10) {
                    if let img = renderedImage {
                        ShareLink(
                            item: Image(uiImage: img),
                            preview: SharePreview("ColorFilm E 接触印相页", image: Image(uiImage: img))
                        ) {
                            Label("分享", systemImage: "square.and.arrow.up")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(palette.surface, in: RoundedRectangle(cornerRadius: 10))
                                .overlay(RoundedRectangle(cornerRadius: 10).stroke(palette.hairlineStrong, lineWidth: 1))
                        }
                    }
                    Button(action: saveSheet) {
                        HStack {
                            if isSaving { ColorFilmLoadingView(size: .mini, lightOnDark: false) }
                            Text(isSaving ? "保存中…" : "存入相册").font(.subheadline.weight(.bold))
                        }
                        .foregroundStyle(palette.onAccent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(palette.accent, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .disabled(renderedImage == nil || isSaving)
                }
                .padding(.horizontal, 16).padding(.bottom, 12)
                #endif
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("接触印相页（\(items.count) 张）")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("关闭") { dismiss() } } }
        }
        .task(id: "\(style.rawValue)-\(showChinagraphMarks)") { await rebuild() }
    }

    private func rebuild() async {
        #if os(iOS)
        isRendering = true; statusMessage = nil
        renderedImage = await ContactSheetExporter.render(
            items: items,
            store: darkroomStore,
            style: style,
            tableMode: tableMode,
            showChinagraphMarks: showChinagraphMarks,
            photographerName: StudioProfileStore.savedPhotographerName()
        )
        isRendering = false
        #endif
    }

    private func saveSheet() {
        #if os(iOS)
        guard let img = renderedImage else { return }
        isSaving = true
        Task { @MainActor in
            defer { isSaving = false }
            let res = await spektra.saveToPhotoLibrary(image: img, filmName: "Contact Sheet", formatLabel: "\(items.count)F")
            HapticsEngine.shared.latch(locked: res.saved)
            statusMessage = res.saved ? "接触印相页已存入系统相册" : (res.message ?? "保存失败")
        }
        #endif
    }
}

/// Film organizer sheet for sorting, arranging on the lightbox, and filtering by stock / visual stamp / notes.
private struct LightTableOrganizeSheet: View {
    let palette: ThemePalette
    let items: [DarkroomPhotoItem]
    @Binding var filterStockID: String?
    @Binding var filterStamp: FilmVisualStamp?
    @Binding var filterAnnotatedOnly: Bool
    @Binding var sortOrder: LightTableSortOrder
    let onArrange: (LightTableArrangementStyle) -> Void
    let onResetFilters: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var availableStocks: [SpektraFilmOption] {
        let ids = Set(items.map { $0.recipe.filmStockID })
        return SpektraFilmOption.all.filter { ids.contains($0.stockID) }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(LightTableArrangementStyle.allCases) { style in
                        Button {
                            onArrange(style)
                            dismiss()
                        } label: {
                            HStack {
                                Image(systemName: icon(for: style))
                                    .foregroundStyle(BrandColor.amber)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.rawValue).font(.subheadline.weight(.semibold))
                                        .foregroundStyle(palette.textPrimary)
                                    Text(desc(for: style)).font(.caption2).foregroundStyle(palette.textMuted)
                                }
                            }
                        }
                    }
                } header: {
                    Text("一键排版观片台").foregroundStyle(palette.textMuted)
                }
                .listRowBackground(palette.surface)

                Section {
                    Picker("排序", selection: $sortOrder) {
                        ForEach(LightTableSortOrder.allCases) { order in
                            Text(order.rawValue).tag(order)
                        }
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("卷序排列方式").foregroundStyle(palette.textMuted)
                }
                .listRowBackground(palette.surface)

                Section {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            filterChip("全部", active: filterStockID == nil) { filterStockID = nil }
                            ForEach(availableStocks) { film in
                                filterChip(film.code, active: filterStockID == film.stockID) {
                                    filterStockID = (filterStockID == film.stockID) ? nil : film.stockID
                                }
                            }
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("按胶片卷筛选").foregroundStyle(palette.textMuted)
                }
                .listRowBackground(palette.surface)

                Section {
                    Toggle("仅显示写过手记或做过标记的底片", isOn: $filterAnnotatedOnly)
                        .foregroundStyle(palette.textPrimary)
                        .tint(BrandColor.amber)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            filterChip("全部印章", active: filterStamp == nil) { filterStamp = nil }
                            ForEach(FilmVisualStamp.allCases) { stamp in
                                Button {
                                    filterStamp = (filterStamp == stamp) ? nil : stamp
                                    HapticsEngine.shared.dialTick()
                                } label: {
                                    FilmStampBadgeView(stamp: stamp, compact: false)
                                        .opacity(filterStamp == nil || filterStamp == stamp ? 1.0 : 0.42)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                } header: {
                    Text("按手记与视觉印章筛选").foregroundStyle(palette.textMuted)
                }
                .listRowBackground(palette.surface)

                if filterStockID != nil || filterStamp != nil || filterAnnotatedOnly {
                    Section {
                        Button("重置全部筛选条件", role: .destructive) {
                            onResetFilters()
                        }
                    }
                    .listRowBackground(palette.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .tint(BrandColor.amber)
            .navigationTitle("整理胶片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("完成") { dismiss() }.fontWeight(.bold) } }
        }
        .preferredColorScheme(palette.preferredColorScheme)
        .presentationDetents([.medium, .large])
    }

    private func icon(for style: LightTableArrangementStyle) -> String {
        switch style {
        case .neatStrips: return "rectangle.grid.2x2"
        case .naturalScatter: return "square.stack.3d.down.right"
        case .groupByStock: return "tray.2"
        }
    }

    private func desc(for style: LightTableArrangementStyle) -> String {
        switch style {
        case .neatStrips: return "清除手摆偏移，按连片整齐排开"
        case .naturalScatter: return "模拟暗房桌面自然散落摆放与微倾角"
        case .groupByStock: return "同款胶片聚合归类，方便整卷挑片"
        }
    }

    private func filterChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            action()
            HapticsEngine.shared.dialTick()
        } label: {
            Text(title)
                .font(.system(size: 11.5, weight: active ? .bold : .medium, design: .monospaced))
                .foregroundStyle(active ? .black : palette.textPrimary)
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(active ? BrandColor.amber : palette.surfaceSecondary, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// Isolated GPU-composited pinch-to-zoom & pan wrapper for the Light Table.
/// Uses direct `@State` tracking instead of `@GestureState` so lifting fingers
/// stays rock-solid at the exact pinched zoom with ZERO snap-back / bounce.
private struct LightTableZoomLayer<Content: View>: View {
    let bounds: CGSize
    let maxZoom: CGFloat
    let enabled: Bool
    @Binding var zoom: CGFloat
    @Binding var pan: CGSize
    let onReset: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var currentZoom: CGFloat = 1.0
    @State private var currentPan: CGSize = .zero
    @State private var startZoom: CGFloat? = nil
    @State private var startPan: CGSize? = nil
    @State private var focalAnchor: UnitPoint = .center

    private func clamped(_ offset: CGSize, scale: CGFloat) -> CGSize {
        let maxX = max(0, bounds.width * (scale - 1.0) * 0.5)
        let maxY = max(0, bounds.height * (scale - 1.0) * 0.5)
        return CGSize(
            width: min(max(offset.width, -maxX), maxX),
            height: min(max(offset.height, -maxY), maxY)
        )
    }

    var body: some View {
        let effectiveZoom = enabled ? currentZoom : 1.0
        let effectivePan = enabled ? clamped(currentPan, scale: max(1.0, effectiveZoom)) : .zero

        ZStack {
            content()
                .scaleEffect(effectiveZoom, anchor: focalAnchor)
                .offset(effectivePan)

            if enabled && effectiveZoom > 1.05 {
                VStack {
                    HStack {
                        Spacer()
                        Button {
                            focalAnchor = .center
                            onReset()
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text(String(format: "%.1f× · 复位", effectiveZoom))
                                .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.72), in: Capsule())
                                .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 0.7))
                        }
                        .buttonStyle(.plain)
                        .padding(16)
                    }
                    Spacer()
                }
                .transition(.opacity)
            }
        }
        .frame(width: bounds.width, height: bounds.height)
        .onAppear {
            currentZoom = zoom
            currentPan = pan
        }
        .onChange(of: zoom) { _, newZoom in
            guard startZoom == nil else { return }
            if abs(newZoom - currentZoom) > 0.005 {
                currentZoom = newZoom
                if newZoom <= 1.01 { focalAnchor = .center }
            }
        }
        .onChange(of: pan) { _, newPan in
            guard startPan == nil else { return }
            if newPan != currentPan {
                currentPan = newPan
            }
        }
        .gesture(
            MagnifyGesture()
                .onChanged { val in
                    guard enabled else { return }
                    if startZoom == nil {
                        startZoom = currentZoom
                        if currentZoom <= 1.02 {
                            focalAnchor = val.startAnchor
                        }
                    }
                    let base = startZoom ?? 1.0
                    let next = min(max(base * val.magnification, 0.90), maxZoom * 1.10)
                    currentZoom = next
                    currentPan = clamped(currentPan, scale: max(1.0, next))
                }
                .onEnded { val in
                    guard enabled else { return }
                    let base = startZoom ?? currentZoom
                    startZoom = nil
                    let raw = base * val.magnification
                    if raw >= 1.06 && raw <= maxZoom {
                        // ZERO animation on valid pinch commit — stays exactly where your fingers stopped!
                        currentZoom = raw
                        currentPan = clamped(currentPan, scale: raw)
                        zoom = raw
                        pan = currentPan
                    } else if raw < 1.06 {
                        withAnimation(.easeOut(duration: 0.20)) {
                            currentZoom = 1.0
                            currentPan = .zero
                            zoom = 1.0
                            pan = .zero
                            focalAnchor = .center
                        }
                    } else {
                        withAnimation(.easeOut(duration: 0.20)) {
                            currentZoom = maxZoom
                            currentPan = clamped(currentPan, scale: maxZoom)
                            zoom = maxZoom
                            pan = currentPan
                        }
                    }
                }
        )
        .simultaneousGesture(
            DragGesture(minimumDistance: 6)
                .onChanged { val in
                    guard enabled && currentZoom > 1.05 else { return }
                    if startPan == nil { startPan = currentPan }
                    let base = startPan ?? .zero
                    currentPan = clamped(
                        CGSize(width: base.width + val.translation.width, height: base.height + val.translation.height),
                        scale: currentZoom
                    )
                }
                .onEnded { _ in
                    guard enabled && currentZoom > 1.05 else { return }
                    startPan = nil
                    pan = currentPan
                }
        )
    }
}

// MARK: - 3D Fiber-Print Right-Swipe Peel Card Wrapper (Zero Accidental Editor Tap!)

private struct SwipeableDarkroomCard<Content: View>: View {
    let enabled: Bool
    let onTap: () -> Void
    let onSwipeRight: () -> Void
    @ViewBuilder let content: () -> Content

    @State private var dragX: CGFloat = 0
    @State private var pullProgress: CGFloat = 0
    @State private var armed = false
    @State private var didRecentlySwipe = false
    @State private var isPressing = false
    @State private var resetTapTask: Task<Void, Never>? = nil

    var body: some View {
        ZStack(alignment: .leading) {
            if pullProgress > 0.02 {
                // Warm archival cream back-card with circular fill ring revealed beneath the tilted print
                VStack(spacing: 6) {
                    ZStack {
                        Circle()
                            .stroke((armed ? BrandColor.obsidian : BrandColor.amber).opacity(0.24), lineWidth: 2.2)
                            .frame(width: 30, height: 30)
                        Circle()
                            .trim(from: 0, to: pullProgress)
                            .stroke(armed ? BrandColor.obsidian : BrandColor.amber,
                                    style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 30, height: 30)
                        Image(systemName: armed ? "book.pages.fill" : "pencil.line")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(armed ? BrandColor.obsidian : BrandColor.amber)
                            .scaleEffect(armed ? 1.15 : 0.92)
                    }
                    Text(armed ? "松手\n写手记" : "右滑\n手记")
                        .font(.system(size: 9.5, weight: .bold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(armed ? BrandColor.obsidian : BrandColor.cream)
                }
                .frame(width: 54)
                .frame(maxHeight: .infinity)
                .background(
                    armed ? BrandColor.amber : Color(hex: 0x202124),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder((armed ? BrandColor.amber : BrandColor.cream).opacity(0.24), lineWidth: 0.7)
                )
                .opacity(Double(min(1.0, pullProgress * 1.4)))
                .animation(.interpolatingSpring(stiffness: 420, damping: 26), value: armed)
            }

            content()
                .scaleEffect(isPressing && pullProgress < 0.02 ? 0.97 : (1.0 + pullProgress * 0.022))
                .rotation3DEffect(
                    .degrees(Double(pullProgress) * 14.0),
                    axis: (x: 0, y: 1, z: 0),
                    anchor: .leading,
                    perspective: 0.45
                )
                .offset(x: dragX)
                .shadow(
                    color: .black.opacity(Double(pullProgress) * 0.38),
                    radius: 8 * pullProgress,
                    x: -3 * pullProgress,
                    y: 4 * pullProgress
                )
                .contentShape(RoundedRectangle(cornerRadius: 12))
                .onTapGesture {
                    guard !didRecentlySwipe && dragX < 2 else { return }
                    onTap()
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 10)
                        .onChanged { val in
                            guard enabled else { return }
                            let dx = val.translation.width
                            let dy = val.translation.height
                            guard dx > 8 && dx > abs(dy) * 1.25 else {
                                if dragX > 0 {
                                    withAnimation(.interpolatingSpring(stiffness: 360, damping: 28)) {
                                        dragX = 0
                                        pullProgress = 0
                                        armed = false
                                    }
                                }
                                return
                            }
                            let effDX = dx - 8
                            let damped: CGFloat = effDX <= 62 ? effDX * 0.80 : 49.6 + (effDX - 62) * 0.22
                            dragX = damped
                            let prog = min(1.0, max(0, effDX / 54.0))
                            pullProgress = prog
                            let nowArmed = effDX >= 52
                            if nowArmed != armed {
                                armed = nowArmed
                                HapticsEngine.shared.dialTick()
                            }
                        }
                        .onEnded { val in
                            let dx = val.translation.width
                            let dy = val.translation.height
                            let movedHorizontally = dx > 12 && dx > abs(dy) * 1.15
                            let trigger = enabled && dx >= 60 && dx > abs(dy) * 1.20
                            if movedHorizontally || trigger {
                                didRecentlySwipe = true
                                resetTapTask?.cancel()
                                resetTapTask = Task { @MainActor in
                                    try? await Task.sleep(for: .milliseconds(360))
                                    guard !Task.isCancelled else { return }
                                    didRecentlySwipe = false
                                }
                            }
                            withAnimation(.interpolatingSpring(stiffness: 340, damping: 24)) {
                                dragX = 0
                                pullProgress = 0
                                armed = false
                            }
                            if trigger {
                                onSwipeRight()
                            }
                        }
                )
        }
        .onDisappear {
            resetTapTask?.cancel()
            resetTapTask = nil
        }
    }
}

// MARK: - Rich Animated Film Journal Overlay (Mood / Weather / Location / Notes / Stamps / Emoji)

struct FilmJournalOverlayView: View {
    let palette: ThemePalette
    let item: DarkroomPhotoItem
    let thumbnail: UIImage?
    var fromLeft: Bool = true
    let onSave: (String?, String?, String?, String?, [String], String?) -> Void
    let onDismiss: () -> Void

    @State private var noteText: String
    @State private var selectedMood: String?
    @State private var selectedWeather: String?
    @State private var locationText: String
    @State private var selectedStamps: Set<String>
    @State private var emojiText: String
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.scenePhase) private var scenePhase
    private enum Field: Hashable { case note, location, sticker }
    @FocusState private var focusedField: Field?
    @State private var showStamps = false
    @State private var showInfo = false
    @State private var promptIndex = 0
    @State private var savedDraft: Draft?
    @State private var writing = false
    @State private var swipeBackX: CGFloat = 0

    private struct Draft: Equatable {
        let text: String
        let mood: String?
        let weather: String?
        let location: String
        let stamps: Set<String>
        let emoji: String
    }

    private var draft: Draft {
        Draft(text: noteText, mood: selectedMood, weather: selectedWeather,
              location: locationText, stamps: selectedStamps, emoji: emojiText)
    }

    private let quickEmojis = ["🎞️", "✨", "🌙", "☀️", "☕️", "🌊", "🏙️", "❤️", "🌧️", "🌸", "🐱", "🚗"]

    init(
        palette: ThemePalette,
        item: DarkroomPhotoItem,
        thumbnail: UIImage?,
        fromLeft: Bool = true,
        onSave: @escaping (String?, String?, String?, String?, [String], String?) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.palette = palette
        self.item = item
        self.thumbnail = thumbnail
        self.fromLeft = fromLeft
        self.onSave = onSave
        self.onDismiss = onDismiss
        _noteText = State(initialValue: item.note ?? "")
        _selectedMood = State(initialValue: item.mood)
        _selectedWeather = State(initialValue: item.weather)
        _locationText = State(initialValue: item.locationName ?? "")
        _selectedStamps = State(initialValue: Set(item.stamps ?? []))
        _emojiText = State(initialValue: item.customEmoji ?? "")
    }

    private var film: SpektraFilmOption { SpektraFilmOption.find(item.recipe.filmStockID) }

    private func commit() {
        let value = draft
        guard value != savedDraft else { return }
        let known = FilmVisualStamp.allCases.map(\.rawValue)
        let ordered = known.filter(selectedStamps.contains) + selectedStamps.subtracting(known).sorted()
        onSave(noteText, selectedMood, selectedWeather, locationText, ordered, emojiText)
        savedDraft = value
    }

    private var moodPose: RollBuddy.Pose {
        switch selectedMood.flatMap(FilmMoodOption.init(rawValue:)) {
        case .calm: .focus
        case .joy: .joy
        case .nostalgic: .snap
        case .inspired: .stars
        case .melancholy: .rain
        case .free: .hello
        case .warm: .heart
        case .solitude: .sleep
        case nil:
            switch selectedWeather.flatMap(FilmWeatherOption.init(rawValue:)) {
            case .rainy: .rain
            case .night: .sleep
            case .golden: .snap
            case .sunny: .joy
            case .snowy: .stars
            case .foggy: .focus
            default: .hello
            }
        }
    }
    private var prompt: String {
        let calendar = Calendar.current
        let age = calendar.dateComponents([.day], from: calendar.startOfDay(for: item.createdAt),
                                           to: calendar.startOfDay(for: Date())).day ?? 0
        let first = age >= 30 ? "过去 \(age) 天了，还记得那天的风吗？" : "按下快门前的那一秒，发生了什么？"
        let questions = [first, "照片外面，还有谁在场？", "那时的光，落在了哪里？",
                         "如果把这张照片寄出去，你想写给谁？", "还记得当时听到的声音吗？"]
        return questions[promptIndex % questions.count]
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { close() } label: {
                    Image(systemName: "chevron.left").frame(width: 40, height: 44)
                }.accessibilityLabel("返回并保存")
                ColorFilmMiniIconMark(size: 20, lightOnDark: palette.preferredColorScheme == .dark)
                Text("底片手记").font(.headline)
                Spacer()
                if focusedField != nil {
                    Button("收键盘") { focusedField = nil }.font(.caption).foregroundStyle(palette.textMuted)
                }
                Button {
                    HapticsEngine.shared.latch(locked: true)
                    close()
                } label: {
                    Text("完成").font(.subheadline.bold()).foregroundStyle(BrandColor.obsidian)
                        .padding(.horizontal, 15).frame(height: 33)
                        .background(BrandColor.amber, in: Capsule())
                }
                .frame(minHeight: 44)
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(palette.background)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    contactCard
                    notebook
                    feelings
                    conditions
                    DisclosureGroup(isExpanded: $showStamps) {
                        stampsAndEmoji.padding(.top, 10)
                    } label: {
                        Label(selectedStamps.isEmpty ? "印章与贴纸" : "印章与贴纸 · \(selectedStamps.count)", systemImage: "seal")
                            .font(.subheadline.weight(.semibold))
                    }.padding(14).background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
                    DisclosureGroup(isExpanded: $showInfo) {
                        exposureDetails.padding(.top, 10)
                    } label: {
                        Label("拍摄档案", systemImage: "camera.aperture").font(.subheadline.weight(.semibold))
                    }.padding(14).background(palette.surface, in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 16).padding(.top, 4).padding(.bottom, 28)
                .frame(maxWidth: 650).frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .tint(palette.accentSecondary)
        .foregroundStyle(palette.textPrimary)
        .background(palette.background.ignoresSafeArea())
        .buttonStyle(.plain)
        .offset(x: reduced ? 0 : swipeBackX)
        .simultaneousGesture(edgeGesture)
        .transaction { if reduced { $0.animation = nil; $0.disablesAnimations = true } }
        .onAppear { if savedDraft == nil { savedDraft = draft } }
        // The keyboard can deliver its first edit before FocusState settles.
        // Initial content is seeded in init; only subsequent edits start the pen.
        .onChange(of: noteText) { _, _ in writing = true }
        .task(id: noteText) {
            try? await Task.sleep(for: .milliseconds(1550))
            guard !Task.isCancelled else { return }
            writing = false
        }
        .task(id: draft) {
            try? await Task.sleep(for: .milliseconds(480))
            guard !Task.isCancelled else { return }
            commit()
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { commit() } }
        .onDisappear { commit() }
        .preferredColorScheme(palette.preferredColorScheme)
    }

    private func close() {
        focusedField = nil
        commit()
        onDismiss()
    }

    private var edgeGesture: some Gesture {
        DragGesture(minimumDistance: 18, coordinateSpace: .global)
            .onChanged { value in
                let dx = value.translation.width
                guard value.startLocation.x < 24, dx > 0, dx > abs(value.translation.height) * 1.6 else { return }
                swipeBackX = min(100, dx * 0.75)
            }
            .onEnded { _ in
                if swipeBackX > 64 { close() }
                else { withAnimation(reduced ? nil : .smooth(duration: 0.24)) { swipeBackX = 0 } }
            }
    }

    private var contactCard: some View {
        VStack(spacing: 8) {
            perforations
            HStack(spacing: 13) {
                if let thumbnail {
                    Image(uiImage: thumbnail).resizable().scaledToFill()
                        .frame(width: 87, height: 87).clipShape(RoundedRectangle(cornerRadius: 3))
                        .accessibilityLabel("手记照片")
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 5) {
                        if let back = item.exposedBack {
                            Text(String(format: "R%02d · %02d", back.roll, back.frame))
                        } else {
                            Text(String(format: "NO. %02d", item.frameNumber ?? 1))
                        }
                        Text("· " + item.recipe.effectiveFormatLabel)
                    }
                    .font(.system(.caption, design: .monospaced).bold()).foregroundStyle(BrandColor.amber)
                    Text(film.title).font(.headline).lineLimit(2).minimumScaleFactor(0.76)
                    Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption).foregroundStyle(BrandColor.cream.opacity(0.76))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if !emojiText.isEmpty {
                    Text(String(emojiText.prefix(1))).font(.title3)
                }
            }
            perforations
        }
        .foregroundStyle(BrandColor.cream)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(BrandColor.obsidian, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline))
    }

    private var perforations: some View {
        Canvas { c, size in
            let n = max(2, Int(size.width / 16))
            let step = (size.width - 9) / CGFloat(n - 1)
            for i in 0..<n {
                c.fill(Path(roundedRect: CGRect(x: CGFloat(i) * step, y: 0, width: 9, height: 5),
                            cornerRadius: 1.4), with: .color(BrandColor.cream.opacity(0.34)))
            }
        }.frame(height: 5).accessibilityHidden(true)
    }

    private var notebook: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Button {
                    promptIndex = (promptIndex + 1) % 5
                    HapticsEngine.shared.dialTick()
                } label: {
                    JournalCompanion(pose: writing ? .writing : moodPose, weather: selectedWeather)
                        .id("\(promptIndex)-\(selectedMood ?? "")-\(selectedWeather ?? "")-\(writing)")
                        .frame(width: 70, height: 70)
                        .contentShape(Rectangle())
                }.accessibilityLabel("小格，换一个手记问题")
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Text("小格").font(.subheadline.bold())
                        Text(writing ? "陪你写" : "轻点换个问题")
                            .font(.caption2).foregroundStyle(palette.textMuted)
                    }
                    Text(prompt).font(.caption).foregroundStyle(palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .contentTransition(.opacity)
                }
                Spacer(minLength: 0)
            }.animation(reduced ? nil : .smooth(duration: 0.24), value: promptIndex)
            TextField("写下此刻的光和故事…", text: $noteText, axis: .vertical)
                .lineLimit(3...9).font(.body).lineSpacing(4).focused($focusedField, equals: .note)
                .padding(.horizontal, 4).padding(.vertical, 6)
                .accessibilityLabel("手记正文")
            Divider()
            HStack(spacing: 7) {
                Image(systemName: "mappin.and.ellipse").foregroundStyle(palette.accentSecondary)
                TextField("拍摄地点", text: $locationText).font(.subheadline).focused($focusedField, equals: .location)
                if savedDraft == draft && !noteText.isEmpty {
                    Image(systemName: "checkmark.circle.fill").font(.caption)
                        .foregroundStyle(palette.accentSecondary)
                        .accessibilityLabel("已记下")
                }
                Text("\(noteText.count) 字").font(.caption.monospacedDigit()).foregroundStyle(palette.textMuted)
            }.frame(minHeight: 34)
        }
        .padding(14).background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(palette.hairline))
    }

    private var feelings: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("当时的心情").font(.subheadline.bold())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 7) {
                ForEach(FilmMoodOption.allCases) { mood in
                    let active = selectedMood == mood.rawValue
                    Button {
                        withAnimation(reduced ? nil : .smooth(duration: 0.24)) {
                            selectedMood = active ? nil : mood.rawValue
                        }
                        HapticsEngine.shared.dialTick()
                    } label: {
                        HStack(spacing: 4) {
                            Text(mood.emoji).font(.caption)
                            Text(mood.title).font(.caption.weight(.semibold))
                        }
                        .lineLimit(1).minimumScaleFactor(0.80)
                        .frame(maxWidth: .infinity, minHeight: 41)
                        .foregroundStyle(active ? BrandColor.obsidian : palette.textPrimary)
                        .background(active ? BrandColor.amber : palette.surface, in: RoundedRectangle(cornerRadius: 11))
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
    }

    private var conditions: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("天气与光线").font(.subheadline.bold())
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 7) {
                ForEach(FilmWeatherOption.allCases) { weather in
                    let active = selectedWeather == weather.rawValue
                    Button {
                        withAnimation(reduced ? nil : .smooth(duration: 0.22)) {
                            selectedWeather = active ? nil : weather.rawValue
                        }
                        HapticsEngine.shared.dialTick()
                    } label: {
                        Label(weather.title, systemImage: weather.symbolName)
                            .font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.72)
                            .frame(maxWidth: .infinity, minHeight: 41)
                            .foregroundStyle(active ? BrandColor.obsidian : palette.textPrimary)
                            .background(active ? BrandColor.teal : palette.surface, in: RoundedRectangle(cornerRadius: 11))
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
    }

    private var stampsAndEmoji: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: 4)) {
                ForEach(FilmVisualStamp.allCases) { stamp in
                    let active = selectedStamps.contains(stamp.rawValue)
                    Button {
                        if active { selectedStamps.remove(stamp.rawValue) }
                        else { selectedStamps.insert(stamp.rawValue) }
                        HapticsEngine.shared.dialTick()
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: stamp.symbolName)
                            Text(stamp.title).font(.caption2)
                        }
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(active ? palette.accentSecondary : palette.textPrimary)
                        .background(active ? palette.accentSecondarySoft : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 9))
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(quickEmojis, id: \.self) { e in
                        Button { emojiText = emojiText == e ? "" : e } label: {
                            Text(e).font(.title3).frame(width: 41, height: 41)
                                .background(emojiText == e ? palette.accentSecondarySoft : .clear, in: Circle())
                        }
                    }
                }
            }
            HStack {
                TextField("自定义贴纸", text: $emojiText).focused($focusedField, equals: .sticker)
                if !emojiText.isEmpty { Button("清除") { emojiText = "" } }
            }.font(.subheadline).padding(10).background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
        }
    }

    private var exposureDetails: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let t = item.telemetry {
                LabeledContent("光圈 · 快门", value: "ƒ/\(t.apertureLabel)   \(t.shutterLabel)")
                LabeledContent("ISO / EI", value: "\(t.iso)")
                LabeledContent("测光", value: String(format: "%@   EV %.1f", t.meteringModeName, t.measuredEV100))
                LabeledContent("色温", value: "\(t.kelvin) K   \(t.tintLabel)")
            } else if !item.exifSummary.isEmpty {
                Text(item.exifSummary)
            }
            LabeledContent("胶片", value: film.title)
            LabeledContent("工艺", value: item.recipe.scanFilm ? "底片直扫" : PrintPaperOption.find(item.recipe.printPaperID).title)
        }.font(.system(.caption, design: .monospaced)).monospacedDigit()
    }
}


/// Only the small sticker gets display ticks. Between gestures there is a
/// quiet gap; scrolling it away, locking the phone or reducing motion stops it.
private struct JournalCompanion: View {
    let pose: RollBuddy.Pose
    let weather: String?
    @State private var visible = true
    @State private var cycle = 0
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var active: Bool { visible && scenePhase == .active && !reduce }

    var body: some View {
        Group {
            if #available(iOS 18, *) {
                face.onScrollVisibilityChange(threshold: 0.25) { visible = $0 }
            } else { face }
        }
        .task(id: active) {
            guard active else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(pose == .writing ? 1540 : 5600)) }
                catch { return }
                cycle += 1
            }
        }
        .accessibilityHidden(true)
    }

    private var face: some View {
        ZStack(alignment: .topTrailing) {
            Circle().fill(BrandColor.amber.opacity(0.13))
            if active {
                RollBuddySticker(pose: pose, duration: pose == .writing ? 1.42 : 1.78)
                    .id(cycle)
            } else {
                RollBuddy(pose: pose)
            }
            if let weather, let light = FilmWeatherOption(rawValue: weather), pose != .rain && pose != .sleep {
                Image(systemName: light.symbolName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(BrandColor.amber)
                    .frame(width: 21, height: 21)
                    .background(BrandColor.obsidian, in: Circle())
                    .rotationEffect(.degrees(active && cycle.isMultiple(of: 2) ? -9 : 8))
                    .animation(reduce ? nil : .smooth(duration: 0.58), value: cycle)
            }
        }
    }
}
