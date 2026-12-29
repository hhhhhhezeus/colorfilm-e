import SwiftUI

struct FilmStockSheet: View {
    let palette: ThemePalette
    @ObservedObject var spektra: SpektraFilmEngine
    @ObservedObject var studioStore: StudioProfileStore
    let activeFormat: FilmFormat
    @State private var confirmReload = false
    @State private var buddyTap = 0
    @State private var exchange: RollExchange?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dismiss) private var dismiss
    @AppStorage("colorfilm_favorite_stocks") private var favoriteStockIDsRaw: String = "kodak_portra_400,kodak_gold_200,kodak_vision3_500t"

    private var favoriteIDs: [String] {
        favoriteStockIDsRaw.split(separator: ",").map(String.init).filter { !$0.isEmpty }
    }

    private var favoriteStocks: [SpektraFilmOption] {
        favoriteIDs.compactMap { id in SpektraFilmOption.all.first { $0.stockID == id } }
    }

    private func toggleFavorite(_ stockID: String) {
        var ids = favoriteIDs
        if let idx = ids.firstIndex(of: stockID) {
            ids.remove(at: idx)
        } else {
            ids.insert(stockID, at: 0)
        }
        favoriteStockIDsRaw = ids.joined(separator: ",")
        HapticsEngine.shared.dialTick()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    filmBackPanel
                    // Physical Darkroom Switches
                    VStack(spacing: 8) {
                        HStack {
                            Text("暗房物理显影选项")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(palette.textMuted)
                            Spacer()
                            Text("底片 \(Int(activeFormat.filmFormatMM))mm")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(palette.accentSecondary)
                        }
                        HStack(spacing: 6) {
                            toggleChip("物理颗粒", active: spektra.activeCameraRecipe.enableGrain) {
                                spektra.activeCameraRecipe.enableGrain.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                            toggleChip("红光光晕", active: spektra.activeCameraRecipe.enableHalation) {
                                spektra.activeCameraRecipe.enableHalation.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                            toggleChip("相纸放大", active: !spektra.activeCameraRecipe.scanFilm) {
                                spektra.activeCameraRecipe.scanFilm.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                        }
                        HStack(spacing: 6) {
                            toggleChip("黑白银盐", active: spektra.activeCameraRecipe.monochrome) {
                                spektra.activeCameraRecipe.monochrome.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                            toggleChip("柔光镜", active: spektra.activeCameraRecipe.enableDiffusion) {
                                spektra.activeCameraRecipe.enableDiffusion.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                            toggleChip("日期背", active: spektra.activeCameraRecipe.dateBackEnabled) {
                                spektra.activeCameraRecipe.dateBackEnabled.toggle()
                                HapticsEngine.shared.modeClick()
                            }
                        }
                    }
                    .padding(12)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))

                    // Active Film Technical Datasheet + Quick Push/Pull
                    activeDatasheetCard

                    // Pinned Favorite Film Stocks (1-tap quick switch)
                    if !favoriteStocks.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 5) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundColor(BrandColor.amber)
                                Text("常用胶卷")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(palette.textMuted)
                                Spacer()
                                Text("点卡片右上角 ★ 收藏")
                                    .font(.system(size: 9.5))
                                    .foregroundColor(palette.textDim)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 7) {
                                    ForEach(favoriteStocks) { film in
                                        let active = spektra.activeCameraRecipe.filmStockID == film.stockID
                                        Button {
                                            mount(film)
                                            HapticsEngine.shared.modeClick()
                                        } label: {
                                            HStack(spacing: 5) {
                                                Text(film.code)
                                                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                                                    .foregroundColor(active ? BrandColor.obsidian : BrandColor.amber)
                                                Text(film.title)
                                                    .font(.system(size: 11.5, weight: .semibold))
                                                    .foregroundColor(active ? BrandColor.obsidian : palette.textPrimary)
                                                    .lineLimit(1)
                                            }
                                            .padding(.horizontal, 10)
                                            .frame(height: 30)
                                            .background(active ? BrandColor.amber : palette.surfaceSecondary, in: Capsule())
                                            .overlay(Capsule().stroke(active ? BrandColor.amber : palette.hairline, lineWidth: 0.8))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(BrandColor.amber.opacity(0.28), lineWidth: 1))
                    }

                    // Categorized Film Stocks
                    ForEach(SpektraFilmCategory.allCases) { category in
                        let items = SpektraFilmOption.all.filter { $0.category == category }
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(category.rawValue)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(palette.textMuted)
                                Spacer()
                                Text("\(items.count) 款")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(palette.textDim)
                            }
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                                ForEach(items) { film in
                                    let active = spektra.activeCameraRecipe.filmStockID == film.stockID
                                    let isFav = favoriteIDs.contains(film.stockID)
                                    ZStack(alignment: .topTrailing) {
                                        Button {
                                            mount(film)
                                            HapticsEngine.shared.modeClick()
                                        } label: {
                                            VStack(alignment: .leading, spacing: 2) {
                                                HStack(spacing: 4) {
                                                    Text(film.code)
                                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                                        .foregroundColor(active ? palette.accent : palette.accentSecondary)
                                                    if active {
                                                        Image(systemName: "checkmark.circle.fill")
                                                            .font(.system(size: 10.5))
                                                            .foregroundColor(palette.accent)
                                                    }
                                                    Spacer(minLength: 22)
                                                }
                                                Text(film.title)
                                                    .font(.system(size: 12.5, weight: .bold))
                                                    .foregroundColor(palette.textPrimary)
                                                    .lineLimit(1)
                                                Text(film.subtitle)
                                                    .font(.system(size: 9.5))
                                                    .foregroundColor(palette.textMuted)
                                                    .lineLimit(1)
                                            }
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 8)
                                            .background(active ? palette.accentSoft : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(active ? palette.accent : palette.hairline, lineWidth: active ? 1.4 : 1))
                                        }
                                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.96))

                                        Button {
                                            toggleFavorite(film.stockID)
                                        } label: {
                                            Image(systemName: isFav ? "star.fill" : "star")
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(isFav ? BrandColor.amber : palette.textDim)
                                                .frame(width: 30, height: 28)
                                                .contentShape(Rectangle())
                                        }
                                        .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.85))
                                        .accessibilityLabel(isFav ? "取消收藏\(film.title)" : "收藏\(film.title)")
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
                    }

                    // Print Paper Picker
                    if !spektra.activeCameraRecipe.scanFilm {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("暗房放大相纸 / 电影拷贝")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(palette.textMuted)
                            LazyVGrid(columns: [GridItem(.flexible(), spacing: 7), GridItem(.flexible(), spacing: 7)], spacing: 7) {
                                ForEach(PrintPaperOption.all) { paper in
                                    let active = spektra.activeCameraRecipe.printPaperID == paper.id
                                    Button {
                                        spektra.activeCameraRecipe.printPaperID = paper.id
                                        HapticsEngine.shared.modeClick()
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(paper.code)
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundColor(active ? palette.accent : palette.accentSecondary)
                                            Text(paper.title)
                                                .font(.system(size: 11.5, weight: .semibold))
                                                .foregroundColor(palette.textPrimary)
                                                .lineLimit(1)
                                            Text(paper.subtitle)
                                                .font(.system(size: 9))
                                                .foregroundColor(palette.textMuted)
                                                .lineLimit(1)
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 9)
                                        .padding(.vertical, 7)
                                        .background(active ? palette.accentSoft : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 9))
                                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(active ? palette.accent : palette.hairline, lineWidth: active ? 1.4 : 1))
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
                    }

                    Text("81λ 物理光谱胶片管线与实测档案基于 Andrea Volpato 的 spektrafilm（代码 GPL-3.0 · 档案 CC BY-SA 4.0）")
                        .font(.system(size: 10))
                        .foregroundColor(palette.textDim)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                }
                .padding(14)
            }
            .background(palette.background.ignoresSafeArea())
            .overlay(alignment: .top) {
                if let exchange {
                    RollExchangeView(event: exchange)
                        .id(exchange.id)
                        .padding(14)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
            }
            .navigationTitle("装卷与暗房相纸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .task(id: exchange?.id) {
            guard exchange != nil else { return }
            try? await Task.sleep(for: .milliseconds(reduce ? 950 : 2080))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.16)) { exchange = nil }
        }
        .onAppear { spektra.prewarm() }
        .alert("提前换一卷？", isPresented: $confirmReload) {
            Button("取消", role: .cancel) { }
            Button("装入新卷") { reload() }
        } message: {
            Text("只将当前胶片和画幅的计数移到下一卷。已拍照片和测光笔记都会保留。")
        }
    }

    private func mount(_ film: SpektraFilmOption) {
        guard film.stockID != spektra.activeCameraRecipe.filmStockID else { return }
        spektra.activeCameraRecipe.selectFilmStock(film.stockID)
        guard activeFormat.rollCapacity != nil else { exchange = nil; return }
        exchange = RollExchange(format: activeFormat, film: film, back: studioStore.filmBack(film.stockID, activeFormat))
    }

    private func reload() {
        studioStore.reloadFilm(spektra.activeCameraRecipe.filmStockID, activeFormat)
        let id = spektra.activeCameraRecipe.filmStockID
        exchange = RollExchange(format: activeFormat, film: SpektraFilmOption.find(id), back: studioStore.filmBack(id, activeFormat))
        HapticsEngine.shared.latch(locked: true)
    }

    private var filmBackPanel: some View {
        let film = SpektraFilmOption.find(spektra.activeCameraRecipe.filmStockID)
        let back = studioStore.filmBack(film.stockID, activeFormat)
        let tint = film.stockID.hasPrefix("fuji") ? BrandColor.teal : (film.category == .cinema ? BrandColor.coral : BrandColor.amber)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Button {
                    buddyTap = (buddyTap + 1) % RollBuddy.Pose.allCases.count
                    HapticsEngine.shared.dialTick()
                } label: {
                    let full = activeFormat.rollCapacity == back.frame
                    let index = (buddyTap + (full ? RollBuddy.Pose.heart.rawValue : 0)) % RollBuddy.Pose.allCases.count
                    RollBuddySticker(pose: RollBuddy.Pose.allCases[index])
                        .id("\(film.stockID)-\(back.roll)-\(index)")
                        .frame(width: 47, height: 47)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("小格")
                .accessibilityValue(RollBuddy.Pose.allCases[(buddyTap + (activeFormat.rollCapacity == back.frame ? 2 : 0)) % RollBuddy.Pose.allCases.count].title)
                .accessibilityHint("轻点切换胶卷表情")
                VStack(alignment: .leading, spacing: 4) {
                    Text(film.title).font(.headline).foregroundStyle(BrandColor.cream)
                    Text(activeFormat.rawValue + (activeFormat == .f4x5 ? "  ·  页片" : String(format: "  ·  ROLL %02d", back.roll)))
                        .font(.system(.caption, design: .monospaced).weight(.semibold))
                        .foregroundStyle(tint)
                }
                .lineLimit(1).minimumScaleFactor(0.78)
                Spacer(minLength: 0)
                Text(back.counter(activeFormat))
                    .font(.system(size: 21, weight: .bold, design: .monospaced))
                    .foregroundStyle(BrandColor.cream).contentTransition(.numericText())
                    .fixedSize(horizontal: true, vertical: false)
            }
            if let capacity = activeFormat.rollCapacity {
                FilmTransportStrip(format: activeFormat, frame: back.frame, capacity: capacity, tint: tint)
                    .id(FilmBack.key(film.stockID, activeFormat) + String(back.roll))
                HStack(spacing: 4) {
                    Text(back.frame >= capacity ? "已拍满，下次拍摄自动换卷" : "还可拍 \(capacity - back.frame) 张")
                        .font(.caption).foregroundStyle(BrandColor.cream.opacity(0.8))
                        .lineLimit(1).minimumScaleFactor(0.8)
                    Spacer(minLength: 2)
                    Button {
                        if back.frame == capacity { reload() } else { confirmReload = true }
                    } label: {
                        Label("换卷", systemImage: "arrow.triangle.2.circlepath")
                            .font(.subheadline.bold()).foregroundStyle(tint)
                            .frame(minWidth: 68, minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(back.frame == 0)
                    .opacity(back.frame == 0 ? 0.4 : 1)
                }.padding(.vertical, -6)
            }
        }
        .padding(14)
        .background(BrandColor.obsidian, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(BrandColor.cream.opacity(0.14)))
        .animation(reduce ? nil : .smooth(duration: 0.26), value: back)
    }

    private var activeDatasheetCard: some View {
        let film = SpektraFilmOption.find(spektra.activeCameraRecipe.filmStockID)
        let push = spektra.activeCameraRecipe.pushPullStops
        let ratedISO = max(1, Int((Double(film.latitudeProfile.nativeISO) * pow(2.0, Double(push))).rounded()))
        let profile = film.latitudeProfile
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(film.code)
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(palette.accent)
                Text(film.title)
                    .font(.system(size: 13.5, weight: .bold))
                    .foregroundColor(palette.textPrimary)
                    .lineLimit(1)
                Text(film.processBadge)
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundColor(BrandColor.obsidian)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(film.isPositive ? BrandColor.coral : BrandColor.teal, in: Capsule())
                Spacer(minLength: 4)
                Text("EI \(ratedISO)")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundColor(BrandColor.amber)
                Text("\(profile.nativeKelvin)K")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(palette.textMuted)
            }

            // Visual Zone 0–X Latitude Bar
            VStack(spacing: 4) {
                HStack(spacing: 2) {
                    ForEach(0...10, id: \.self) { z in
                        let inside = Double(z) >= profile.shadowZoneMin && Double(z) <= profile.highlightZoneMax
                        let isMid = z == 5
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(inside ? (isMid ? BrandColor.amber : BrandColor.teal.opacity(0.82)) : palette.surfaceSecondary)
                            .frame(height: 11)
                            .overlay {
                                if isMid {
                                    RoundedRectangle(cornerRadius: 2.5).stroke(BrandColor.cream.opacity(0.85), lineWidth: 0.8)
                                }
                            }
                    }
                }
                HStack {
                    Text("0")
                    Spacer()
                    Text("V")
                        .fontWeight(.bold)
                        .foregroundColor(BrandColor.amber)
                    Spacer()
                    Text(String(format: "宽容度 %.1f 档 · X", profile.usableStops))
                }
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(palette.textDim)
            }

            Text("倒易律 \(film.reciprocityProfile.note) · \(film.meteringTip)")
                .font(.system(size: 10.5))
                .foregroundColor(palette.textMuted)
                .lineLimit(2)

            HStack(spacing: 6) {
                Text("迫冲 / 降冲")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundColor(palette.textMuted)
                Spacer()
                ForEach([-1, 0, 1, 2], id: \.self) { stop in
                    let active = push == stop
                    let label = stop == 0 ? "标准" : (stop > 0 ? "+\(stop) Push" : "\(stop) Pull")
                    Button {
                        withAnimation(.snappy(duration: 0.2)) {
                            spektra.activeCameraRecipe.pushPullStops = stop
                        }
                        HapticsEngine.shared.dialTick()
                    } label: {
                        Text(label)
                            .font(.system(size: 10, weight: active ? .bold : .medium, design: .monospaced))
                            .foregroundColor(active ? palette.onAccent : palette.textPrimary)
                            .padding(.horizontal, 8)
                            .frame(height: 26)
                            .background(active ? palette.accent : palette.surfaceSecondary, in: Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
                }
            }
        }
        .padding(12)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(BrandColor.teal.opacity(0.32), lineWidth: 1))
    }

    private func toggleChip(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Circle()
                    .fill(active ? palette.accent : palette.textDim.opacity(0.5))
                    .frame(width: 6, height: 6)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(active ? palette.textPrimary : palette.textMuted)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 31)
            .background(active ? palette.accentSoft : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
        }
    }
}

/// Perforations belong only to 135 stock. The 120 strip uses uninterrupted rails.
struct FilmTransportStrip: View {
    let format: FilmFormat
    let frame: Int
    let capacity: Int
    let tint: Color
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var advanced = false

    var body: some View {
        let perforated = format == .f135 || format == .xpan
        VStack(spacing: 4) {
            edge(perforated)
            HStack(spacing: 2) {
                ForEach(0..<capacity, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1.2)
                        .fill(index < frame ? tint : BrandColor.cream.opacity(0.15))
                        .overlay {
                            if index == frame {
                                RoundedRectangle(cornerRadius: 1.2).strokeBorder(tint, lineWidth: 1.4)
                            }
                        }
                }
            }.frame(height: 16)
            edge(perforated)
        }
        .offset(x: advanced || reduce ? 0 : -34)
        .opacity(advanced || reduce ? 1 : 0.3)
        .clipped()
        .onAppear {
            withAnimation(reduce ? nil : .smooth(duration: 0.38)) { advanced = true }
        }
        .accessibilityHidden(true)
    }

    private func edge(_ perforated: Bool) -> some View {
        Canvas { c, size in
            if perforated {
                let n = max(1, Int(size.width / 9))
                let pitch = size.width / CGFloat(n)
                for i in 0..<n {
                    let rect = CGRect(x: pitch * (CGFloat(i) + 0.25), y: 0, width: pitch / 2, height: size.height)
                    c.fill(Path(roundedRect: rect, cornerRadius: 0.8), with: .color(BrandColor.cream.opacity(0.56)))
                }
            } else {
                c.fill(Path(CGRect(origin: .zero, size: size)), with: .color(BrandColor.cream.opacity(0.38)))
            }
        }.frame(height: perforated ? 3.5 : 1)
    }
}


/// Motion never drives the counter. By the time this appears the back is
/// mounted, so dismissing the sheet or switching again is always safe.
struct RollExchange: Identifiable {
    let id = UUID()
    let format: FilmFormat
    let film: SpektraFilmOption
    let back: FilmBack
    var perforated: Bool { format == .f135 || format == .xpan }
    var ink: Color {
        film.stockID.hasPrefix("fuji") ? BrandColor.teal :
            (film.category == .cinema ? BrandColor.coral : BrandColor.amber)
    }
}

struct RollExchangeView: View {
    let event: RollExchange
    var compact = false
    @State private var progress: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduced

    private var phase: CGFloat { reduced ? 1 : progress }
    private var status: String {
        if phase < 0.34 { return event.perforated ? "回卷" : "收卷" }
        if phase < 0.61 { return "装入" }
        if phase < 0.9 { return "过片" }
        return event.back.frame > 1 ? "接着拍" : "已就绪"
    }

    var body: some View {
        HStack(spacing: compact ? 0 : 12) {
            RollTransport(phase: phase, perforated: event.perforated, ink: event.ink)
                .frame(maxWidth: compact ? 117 : 125)
                .frame(height: compact ? 34 : 60)
            if !compact {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(String(format: "ROLL %02d", event.back.roll))
                        Text(status).contentTransition(.opacity)
                    }.foregroundStyle(event.ink)
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                    Text(event.film.title).foregroundStyle(BrandColor.cream)
                        .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.72)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, compact ? 1 : 16)
        .padding(.vertical, compact ? 1 : 7)
        .frame(maxWidth: .infinity)
        .background(BrandColor.obsidian, in: RoundedRectangle(cornerRadius: compact ? 6 : 16))
        .overlay(RoundedRectangle(cornerRadius: compact ? 6 : 16).strokeBorder(event.ink.opacity(0.32)))
        .shadow(color: .black.opacity(compact ? 0 : 0.32), radius: 11, y: 6)
        .background {
            if !reduced && progress < 1 {
                FilmPlayback(duration: compact ? 1.34 : 1.76) { progress = $0 }.allowsHitTesting(false)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("装入 \(event.film.title)，第 \(event.back.roll) 卷")
    }
}

struct RollTransport: View {
    let phase: CGFloat
    let perforated: Bool
    let ink: Color

    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width / 182, size.height / 84)
            ctx.translateBy(x: (size.width - 182 * scale) / 2, y: (size.height - 84 * scale) / 2)
            ctx.scaleBy(x: scale, y: scale)
            func ease(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
                let x = min(1, max(0, (phase - a) / (b - a)))
                return x * x * (3 - 2 * x)
            }
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 2) -> Path {
                Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r)
            }
            let take = ease(0, 0.34), feed = ease(0.55, 0.91)
            let length = 105 * (1 - take + feed)
            let old = phase < 0.435
            let color = old ? Color(hex: 0xBA8970) : ink
            let left = old && !perforated ? 163 - length : 45
            let aluminum: GraphicsContext.Shading = .linearGradient(
                Gradient(colors: [.gray, .white, Color(hex: 0x737477), Color(hex: 0x25272B)]),
                startPoint: CGPoint(x: 5, y: 0), endPoint: CGPoint(x: 59, y: 0))

            // Spool, pressure rollers and the advancing leader.
            for y: CGFloat in [9, 69] {
                ctx.fill(box(148, y, 28, 7, 3), with: .color(.gray))
            }
            ctx.fill(box(152, 16, 20, 53), with: .color(Color(hex: 0x454348)))
            for index in 0..<4 {
                let angle = CGFloat(index) * .pi / 2 + (feed + take) * 3.4 * .pi
                if cos(angle) > 0 {
                    ctx.fill(box(161 + 9 * sin(angle), 17, 2, 51), with: .color(.white.opacity(0.36)))
                }
            }
            if length > 0.1 {
                ctx.drawLayer { c in
                    let width = length * 1.12
                    let band = box(left, 17, width, 51, 3)
                    c.clip(to: band)
                    c.fill(band, with: .linearGradient(Gradient(colors: [Color(hex: 0x642F22), Color(hex: 0xAD6540), Color(hex: 0x613323)]),
                        startPoint: .init(x: 50, y: 20), endPoint: .init(x: 148, y: 68)))
                    let step: CGFloat = perforated ? 50 : 58
                    let end = old && !perforated ? left + 126 : left + width
                    for i in 0..<4 {
                        let x = end - step * CGFloat(i + 1)
                        c.fill(box(x + 2, 25, step - 4, 35), with: .color(old ? Color(hex: 0x46312F) : Color.black.opacity(0.28)))
                        if perforated {
                            for j in 0..<6 {
                                for y: CGFloat in [19, 62] {
                                    c.fill(box(x + CGFloat(j) * step / 6, y, 4.6, 4, 1), with: .color(BrandColor.obsidian))
                                }
                            }
                        }
                    }
                    c.fill(box(end - 17, 39, 11, 2), with: .color(BrandColor.cream))
                }
            }
            ctx.drawLayer { c in
                let lift = old ? -96 * ease(0.28, 0.435) : 97 * (1 - ease(0.435, 0.62))
                c.translateBy(x: 0, y: lift)
                let spool: GraphicsContext.Shading = perforated ? aluminum : .color(Color(hex: 0x454348))
                c.fill(box(22, perforated ? 1 : 6, 19, perforated ? 82 : 72), with: spool)
                c.fill(box(8, 12, 48, 61, 3), with: .color(perforated ? color : BrandColor.cream))
                for y: CGFloat in [9, 70] {
                    c.fill(box(perforated ? 5 : 2, y, perforated ? 54 : 60, 6), with: spool)
                }
                c.fill(box(8, 15, 48, 55), with: .linearGradient(
                    Gradient(colors: [.black.opacity(0.44), .white.opacity(0.32), .clear, .black.opacity(0.42)]),
                    startPoint: .init(x: 8, y: 0), endPoint: .init(x: 56, y: 0)))
                if !perforated { c.fill(box(8, 27, 48, 32, 0), with: .color(color)) }
                c.fill(box(8, 32, 48, 22, 0), with: .color(BrandColor.obsidian))
                let label = Text(perforated ? "135" : "120").font(.system(size: 15, weight: .heavy, design: .monospaced)).foregroundColor(BrandColor.cream)
                c.draw(label, at: CGPoint(x: 32, y: 43))
                if perforated {
                    for k in 0..<3 {
                        c.fill(box(20 + CGFloat(k) * 9, 59, 6, 4, 1), with: .color(BrandColor.obsidian))
                    }
                } else {
                    c.fill(box(15, 63, 34, 1.25), with: .color(BrandColor.obsidian))
                }
            }
        }.clipped()
    }
}

/// Auto advance on the first exposure of the next roll. Runs only on
/// the film badge so viewfinder gestures and the shutter stay available.
struct AutoRollIndicator: ViewModifier {
    let format: FilmFormat
    let film: SpektraFilmOption
    let back: FilmBack
    @State private var event: RollExchange?
    func body(content: Content) -> some View {
        content.overlay {
            if let event {
                RollExchangeView(event: event, compact: true)
                    .id(event.id).allowsHitTesting(false)
            }
        }
        .onChange(of: FilmBack.key(film.stockID, format)) { _, _ in event = nil }
        .onChange(of: back) { previous, current in
            guard let capacity = format.rollCapacity, previous.frame == capacity,
                  current.frame == 1, current.roll == previous.roll + 1 else { return }
            event = RollExchange(format: format, film: film, back: current)
        }
        .task(id: event?.id) {
            guard event != nil else { return }
            try? await Task.sleep(for: .milliseconds(1530))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.15)) { event = nil }
        }
    }
}
