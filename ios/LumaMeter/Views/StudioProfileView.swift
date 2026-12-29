import SwiftUI

struct StudioProfileView: View {
    @Binding var selectedTheme: AppTheme
    @ObservedObject var studioStore: StudioProfileStore
    @ObservedObject var darkroomStore: DarkroomLibraryStore
    @ObservedObject var logStore: ExposureLogStore
    @ObservedObject var spektra: SpektraFilmEngine
    var onGoToCamera: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.verticalSizeClass) private var vertical
    @State private var day = Date()
    @State private var editing: DarkroomPhotoItem?
    @State private var profile = false
    @State private var log = false
    @State private var showLicenses = false
    @State private var opened = false
    @AppStorage("colorfilm_recompose") private var recompose = true
    @AppStorage("colorfilm_quiet_surprises") private var surprises = true
    @AppStorage("colorfilm_feedback") private var feedback = true
    @AppStorage("colorfilm_welcome_reminder") private var welcomeReminder = true
    @AppStorage("colorfilm_lens_smudge_tip") private var lensSmudgeTip = true
    private let calendar = Calendar(identifier:.gregorian)
    private var palette: ThemePalette { selectedTheme.palette }
    private var items: [DarkroomPhotoItem] { darkroomStore.items }

    var body: some View {
        let month = FilmMonth(date:day,items:items)
        let horizontal = vertical == .compact
        let layout = horizontal ? AnyLayout(HStackLayout(alignment:.top,spacing:16)) : AnyLayout(VStackLayout(spacing:16))
        ScrollView {
            VStack(alignment:.leading,spacing:18) {
                header.workspacePart(.heading)
                layout {
                    FilmActivityView(month:month,palette:palette,selection:$day,onMonth:jump).workspacePart(.surface)
                        .frame(maxWidth:.infinity)
                    VStack(alignment:.leading,spacing:20) {
                        journal(month).workspacePart(.instruments)
                        summary.workspacePart(.actions)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
                DailyPhotoWisdomCard(palette: palette)
                HStack {
                    Text("外观").font(.headline)
                    Spacer()
                    Picker("外观",selection:$selectedTheme) {
                        ForEach(AppTheme.allCases) { Text($0.shortName).tag($0) }
                    }.pickerStyle(.segmented).frame(maxWidth:256)
                }
                VStack(spacing:12) {
                    Toggle("切换页面时重组控件",isOn:$recompose)
                    Divider()
                    Toggle("测光与快门触感",isOn:$feedback)
                    Divider()
                    Toggle("偶尔收到拍摄彩蛋",isOn:$surprises)
                    Divider()
                    Toggle("日常开屏提醒",isOn:$welcomeReminder)
                    Divider()
                    Toggle("脏镜头自动擦拭提醒",isOn:$lensSmudgeTip)
                }.font(.subheadline).tint(palette.accentTertiary)
                .padding(16).background(palette.surface,in:RoundedRectangle(cornerRadius:16))
                Button {
                    showLicenses = true
                    HapticsEngine.shared.modeClick()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "info.circle")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(palette.accentSecondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("关于与开源许可")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(palette.textPrimary)
                            Text("GPL-3.0 · spektrafilm · SpektraLab · 音频署名")
                                .font(.caption)
                                .foregroundStyle(palette.textMuted)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textDim)
                    }
                    .padding(16)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal,16).padding(.vertical,18)
            .frame(maxWidth:980)
            .frame(maxWidth:.infinity)
        }
        .foregroundStyle(palette.textPrimary).background(palette.background)
        .onAppear {
            guard !opened else { return }
            opened = true
            if let last = items.first(where: { $0.source == "camera" }) {day = last.createdAt}
        }
        .sheet(isPresented:$profile) {
            EditStudioProfileSheet(palette:palette,name:$studioStore.photographerName,motto:$studioStore.photographerMotto)
                .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(isPresented:$log) {
            ExposureLogSheet(store:logStore,palette:palette)
                .preferredColorScheme(palette.preferredColorScheme)
        }
        .sheet(isPresented:$showLicenses) {
            OpenSourceLicensesSheet(palette: palette)
                .preferredColorScheme(palette.preferredColorScheme)
        }
        .fullScreenCover(item:$editing) { item in
            DarkroomEditorView(palette:palette,item:item,spektra:spektra,darkroomStore:darkroomStore)
                .preferredColorScheme(palette.preferredColorScheme)
        }
    }

    private var header: some View {
        HStack(spacing:12) {
            ColorFilmMiniIconMark(size:29).padding(10)
                .background(BrandColor.obsidian,in:RoundedRectangle(cornerRadius:13))
            VStack(alignment:.leading,spacing:4) {
                Text(studioStore.photographerName.isEmpty ? "ColorFilm E" : studioStore.photographerName)
                    .font(.title3.bold()).lineLimit(1)
                Text(studioStore.photographerMotto).font(.caption).lineLimit(2).foregroundStyle(palette.textMuted)
            }
            Spacer(minLength:4)
            Button { profile = true } label: {
                Image(systemName:"pencil").frame(width:44,height:44).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("编辑个人资料")
        }
    }

    private func jump(_ offset:Int) {
        var next = Date()
        if offset != 0, let date = calendar.date(byAdding:.month,value:offset,to:day) {
            let nextMonth = FilmMonth(date:date, items:items)
            next = nextMonth.byDay.keys.max() ?? min(date,Date())
        }
        withAnimation(reduce ? nil : .smooth(duration:0.28)) { day = next }
        HapticsEngine.shared.dialTick()
    }

    private func journal(_ month:FilmMonth) -> some View {
        let photos = month.byDay[calendar.startOfDay(for:day)] ?? []
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(day,format:.dateTime.month().day().weekday(.wide)).font(.headline)
                Spacer()
                Text("\(photos.count) 张").font(.subheadline.monospacedDigit()).foregroundStyle(palette.textMuted)
            }
            if photos.isEmpty {
                HStack {
                    Text("这一天还没有留下照片").font(.subheadline).foregroundStyle(palette.textMuted)
                    Spacer()
                    Button("去拍摄", action:onGoToCamera).font(.subheadline.bold()).foregroundStyle(palette.accentTertiary)
                }.frame(minHeight:44)
            } else {
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHStack(spacing:10) {
                        ForEach(photos) { item in
                            Button { editing = item } label: {
                                VStack(alignment:.leading,spacing:6) {
                                    ZStack {
                                        (palette.preferredColorScheme == .dark ? Color(hex: 0x111214) : palette.surfaceSecondary)
                                        if let picture = darkroomStore.thumbnailImage(for:item) {
                                            Image(uiImage:picture)
                                                .resizable()
                                                .scaledToFit()
                                                .padding(5)
                                                .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                                        }
                                    }
                                    .frame(width:158,height:128)
                                    .clipShape(RoundedRectangle(cornerRadius:10, style: .continuous))
                                    .overlay(RoundedRectangle(cornerRadius:10, style: .continuous).strokeBorder(palette.hairline, lineWidth: 0.7))
                                    Text(SpektraFilmOption.find(item.recipe.filmStockID).title)
                                        .font(.subheadline.weight(.semibold))
                                    if let t = item.telemetry {
                                        Text(verbatim:"ƒ/\(t.apertureLabel)  \(t.shutterLabel)  ISO \(t.iso)")
                                            .font(.system(size:10,design:.monospaced)).minimumScaleFactor(0.76)
                                    } else { Text(item.recipe.effectiveFormatLabel).font(.caption) }
                                    if let note = item.note, !note.isEmpty { Text(note).font(.caption) }
                                }.lineLimit(1).frame(width:158,alignment:.leading)
                            }.buttonStyle(.plain).accessibilityHint("打开暗房精修")
                        }
                    }
                }.id(day).transition(.opacity)
            }
        }
    }

    private var summary: some View {
        let stats = studioStore.mergedStockStats(darkroomItems:items)
        let formats = studioStore.mergedFormatStats(darkroomItems:items)
        let shots = studioStore.effectiveShutterCount(darkroomItems:items)
        let rolls = studioStore.estimatedRolls(darkroomItems:items)
        let picks = items.filter(\.isPick).count
        return VStack(alignment:.leading,spacing:14) {
            HStack {
                Text("拍摄记录").font(.headline)
                if let topFmt = formats.first?.label {
                    Text(topFmt)
                        .font(.system(size:10,weight:.bold,design:.monospaced))
                        .foregroundStyle(BrandColor.obsidian)
                        .padding(.horizontal,6).padding(.vertical,2)
                        .background(BrandColor.amber,in:Capsule())
                }
                Spacer()
                Button { log = true } label: { Label("测光笔记",systemImage:"book") }
                    .font(.subheadline).foregroundStyle(palette.accentTertiary)
            }
            HStack(spacing:8) {
                metric("快门",String(shots))
                metric("折合胶卷",String(format:"%.1f卷",rolls))
                metric("测光",String(studioStore.totalMeterReadings))
                metric("精选",String(picks))
            }
            if !stats.isEmpty {
                Divider()
                ForEach(stats.prefix(5)) { stat in
                    HStack(spacing:10) {
                        Text(stat.title).lineLimit(1).minimumScaleFactor(0.7).frame(width:108,alignment:.leading)
                        GeometryReader { geo in
                            Capsule().fill(palette.surfaceSecondary)
                                .overlay(alignment:.leading) {
                                    Capsule().fill(stat.color).frame(width:geo.size.width * (opened ? stat.share : 0))
                                        .animation(reduce ? nil : .smooth(duration:0.52),value:opened)
                                }
                        }.frame(height:6)
                        Text(String(format:"%d · %.1f卷",stat.count,stat.estimatedRolls))
                            .font(.system(size:10,weight:.medium,design:.monospaced))
                            .foregroundStyle(palette.textMuted)
                            .frame(minWidth:64,alignment:.trailing)
                    }.font(.caption.weight(.medium))
                }
            }
        }.padding(16).background(palette.surface,in:RoundedRectangle(cornerRadius:16))
    }

    private func metric(_ title:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:6) {
            Text(title).font(.caption).foregroundStyle(palette.textMuted)
            Text(value).font(.system(size:21,weight:.semibold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
}

private struct EditStudioProfileSheet: View {
    let palette: ThemePalette
    @Binding var name: String
    @Binding var motto: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("摄影师名片") {
                    TextField("昵称", text: $name)
                    TextField("个性签名", text: $motto)
                }
                Section {
                    HStack {
                        Spacer()
                        ColorFilmBrandBadge(size: 16, lightOnDark: palette.preferredColorScheme == .dark)
                        Spacer()
                    }
                }
            }
            .navigationTitle("编辑资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                        .fontWeight(.bold)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct OpenSourceLicensesSheet: View {
    let palette: ThemePalette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("ColorFilm E") {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            ColorFilmBrandBadge(size: 15, lightOnDark: palette.preferredColorScheme == .dark, textColor: palette.textPrimary)
                            Spacer()
                            Text("GPL-3.0")
                                .font(.caption2.weight(.bold))
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(palette.surfaceSecondary, in: Capsule())
                        }
                        Text("独立开源项目，程序与渲染引擎源码遵循 GNU General Public License v3.0 or later，按“现状”分发且不附带任何担保。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Link("https://github.com/hhhhhhezeus/colorfilm-e", destination: URL(string: "https://github.com/hhhhhhezeus/colorfilm-e")!)
                            .font(.caption)
                    }
                    .padding(.vertical, 2)
                }

                Section("81λ 光谱管线与上游项目") {
                    licenseRow(
                        title: "spektrafilm",
                        author: "Andrea Volpato",
                        badge: "GPL-3.0 / CC BY-SA 4.0",
                        detail: "核心 81 波段物理光谱胶片管线（代码 GPL-3.0）及 18 款胶卷/相纸实测光谱档案（CC BY-SA 4.0）。本项目将其移植并适配为原生 Swift / Metal 管线与序列化模型数据。",
                        urlString: "https://github.com/andreavolpato/spektrafilm"
                    )
                    licenseRow(
                        title: "SpektraLab & Film-Simulation",
                        author: "Hanze Qiu (JamesQiu2005) · trouble123456",
                        badge: "GPL-3.0",
                        detail: "观片台连片几何、透射曲线与原厂边字数据（edgeTapes.bin）适配来源。",
                        urlString: "https://github.com/JamesQiu2005/SpektraLab"
                    )
                    licenseRow(
                        title: "Hanatos 光谱数据与算法参考",
                        author: "Johannes Hanika · Colour 0.4.6 · Random123 · NumPy",
                        badge: "BSD-3-Clause",
                        detail: "共享光谱辐照度数据与 CAM16-UCS 色域压缩、随机采样算法参考。",
                        urlString: "https://github.com/colour-science/colour/tree/v0.4.6"
                    )
                }

                Section("机械快门与过片音效（Freesound）") {
                    audioRow("哈苏 500C/M", "tim.kahn（合作方 Blue Moon Camera and Machine）", "CC BY 4.0")
                    audioRow("莱卡 M3", "petrich0r", "CC BY 4.0")
                    audioRow("尼康 FM2", "hmilleo", "CC0 1.0")
                    audioRow("禄来双反", "hmilleo · treesound1951", "CC0 1.0")
                    audioRow("Contax / 35mm SLR", "jgrzinich · Pantax", "CC0 1.0 / CC BY 4.0")
                }

                Section("商标与免责声明") {
                    Text("文中涉及的 Kodak、Portra、Gold、Ultramax、Ektar、Vision3、Ektachrome、Kodachrome、Fujifilm、Provia、Velvia、Pro 400H、Superia、Hasselblad、XPan、Leica、Nikon、Rolleiflex、Contax 等名称与商标均归各自权利人所有。ColorFilm E 为独立社区项目，与上述品牌及上游开源项目无官方隶属或背书关系。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .navigationTitle("关于与开源许可")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func licenseRow(title: String, author: String, badge: String, detail: String, urlString: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.subheadline.weight(.semibold))
                Spacer()
                Text(badge)
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(palette.accentSecondary)
            }
            Text(author).font(.caption).foregroundStyle(.secondary)
            Text(detail).font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if let url = URL(string: urlString) {
                Link(urlString, destination: url).font(.caption2)
            }
        }
        .padding(.vertical, 2)
    }

    private func audioRow(_ camera: String, _ author: String, _ license: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(camera).font(.caption.weight(.semibold))
                Text(author).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer()
            Text(license)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Daily Photography Wisdom Card (Quotes & Practical Film Craft Tips)

private struct PhotoWisdomEntry: Identifiable {
    enum Category: String, CaseIterable {
        case all = "全部"
        case quote = "大师名言"
        case tip = "胶片技法"
    }

    let id: Int
    let category: Category
    let text: String
    let attribution: String
    let accent: Color

    static let library: [PhotoWisdomEntry] = [
        PhotoWisdomEntry(id: 0, category: .quote, text: "光影创造了摄影，拥抱光影，欣赏光影，热爱光影。", attribution: "乔治·伊斯曼 · George Eastman", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 1, category: .quote, text: "你不是用相机拍照片，你拍下的是你读过的书、走过的路和爱过的人。", attribution: "安塞尔·亚当斯 · Ansel Adams", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 2, category: .quote, text: "前一万张照片都是最糟糕的。", attribution: "亨利·卡蒂埃-布列松 · Henri Cartier-Bresson", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 3, category: .quote, text: "如果照片不够好，那是因为你靠得不够近。", attribution: "罗伯特·卡帕 · Robert Capa", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 4, category: .quote, text: "色彩是摄影的语言，而黑白则是它的诗。", attribution: "特德·格兰特 · Ted Grant", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 5, category: .quote, text: "好照片是一张知道何时停止注视的照片。", attribution: "约翰·萨考斯基 · John Szarkowski", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 6, category: .quote, text: "真正重要的不是器材，而是你的眼睛与光线的相遇。", attribution: "索尔·莱特 · Saul Leiter", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 7, category: .quote, text: "拍照时请先感受你的呼吸，再让快门轻轻落下。", attribution: "薇薇安·迈尔 · Vivian Maier", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 8, category: .quote, text: "阴影和光线一样重要，留白让画面学会呼吸。", attribution: "杉本博司 · Hiroshi Sugimoto", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 9, category: .tip, text: "彩色负片「宁过勿欠」：暗部比高光更怕欠曝，测光对准暗部细节并放在 Zone III 往往更通透。", attribution: "曝光法则 · Zone System", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 10, category: .tip, text: "使用 500T 拍摄夜景霓虹时，将高光放在 Zone VII–VIII 并避免过度拉亮阴影，能得到最干净的绯红光晕。", attribution: "电影卷实拍 · 500T", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 11, category: .tip, text: "大光比日落逆光场景，用点测光分别测量暗部 A 点与亮部 B 点，先看宽容度再决定曝光补偿。", attribution: "测光联动 · A/B 反差分析", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 12, category: .tip, text: "安全快门经验值：等效焦距的倒数。例如 50mm 尽量不低于 1/60s，开启水平仪双手贴胸更稳。", attribution: "手持技巧 · 清晰度", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 13, category: .tip, text: "阴天是拍人像的天然巨大柔光箱，使用 Portra 400 或 Gold 200 适度 +0.7 EV 肤色会格外清透。", attribution: "日光人像 · 色彩还原", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 14, category: .tip, text: "长曝光超过 1 秒时别忘了考虑倒易律失效，在测光表设置里启用胶片倒易曲线可自动补偿时间。", attribution: "慢门笔记 · 倒易律", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 15, category: .tip, text: "6×6 方画幅最适合居中对称与留白构图，试着把主体放在交叉点或水平线上，画面会更沉静。", attribution: "中画幅构图 · 6×6", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 16, category: .tip, text: "反转片（如正片/幻灯片）恰恰相反，要为高光测光，以免亮部死白失去层次。", attribution: "胶片特性 · 宽容度", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 17, category: .tip, text: "黄金时刻只有日出后与日落前约 40 分钟，低角度暖光会给普通街角披上一层电影感。", attribution: "光线时钟 · 5000K→3200K", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 18, category: .tip, text: "街拍来不及精确对焦时，打开测光分析里的「景深标尺」，把对焦环拨到超焦距 H 就能让半距到无穷远都清晰。", attribution: "估焦技法 · Hyperfocal", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 19, category: .tip, text: "电影卷 Vision3 的防光晕炭黑层被洗掉后，强逆光与霓虹会在片基反射出迷人的绯红光晕——这就是 ECN-2 改冲 C-41 的魅力。", attribution: "光学物理 · Halation", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 20, category: .tip, text: "老派暗房编辑会用红蜡笔（Chinagraph）直接在接触印相页上圈出好片。给底片点亮 ★ 精选后，导出印相页会自动画上蜡笔圈。", attribution: "暗房工艺 · Contact Sheet", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 21, category: .tip, text: "长曝光下的倒易律失效源自低照度时银盐潜影效率下降。Provia 100F 在 128 秒内几乎免补偿，而 Velvia 50 超过 4 秒就需显著延长时间。", attribution: "慢门物理 · Schwarzschild", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 22, category: .tip, text: "用 3200K 灯光卷（如 500T）拍正午日光时，加装 Wratten 85B 暖调滤镜可平衡约 2300K 色温差，减少扫片去蓝压力。", attribution: "色温校正 · 85B / 80A", accent: BrandColor.amber),
        PhotoWisdomEntry(id: 23, category: .tip, text: "迫冲 +1/+2 档拍弱光时，反差会明显增强且颗粒更锐利；测光表会自动按 EI 感光度换算，无需手动心算。", attribution: "迫冲策略 · Push Processing", accent: BrandColor.teal),
        PhotoWisdomEntry(id: 24, category: .tip, text: "拍摄逆光人像时，切到「点测光」直接对准面部阴影处或颧骨，再按你想呈现的肤色亮度落在 Zone V 或 VI。", attribution: "人像测光 · 点测光", accent: BrandColor.coral),
        PhotoWisdomEntry(id: 25, category: .tip, text: "雪景、沙滩和纯白墙面会让测光表误以为场景过亮而压成 18% 灰，记得主动 +1.0 到 +1.7 EV 补偿找回洁白层次。", attribution: "曝光常识 · 高反射场景", accent: BrandColor.amber)
    ]
}

private struct DailyPhotoWisdomCard: View {
    let palette: ThemePalette
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var selectedCategory: PhotoWisdomEntry.Category = .all
    @State private var index: Int = {
        let day = Calendar.current.ordinality(of: .day, in: .year, for: Date()) ?? 1
        return day % PhotoWisdomEntry.library.count
    }()
    @State private var flipAngle: Double = 0
    @State private var isFlipping = false
    @State private var flipTask: Task<Void, Never>? = nil

    private var filtered: [PhotoWisdomEntry] {
        if selectedCategory == .all { return PhotoWisdomEntry.library }
        return PhotoWisdomEntry.library.filter { $0.category == selectedCategory }
    }

    private var current: PhotoWisdomEntry {
        let pool = filtered
        guard !pool.isEmpty else { return PhotoWisdomEntry.library[0] }
        return pool[index % pool.count]
    }

    private var todayFestival: ColorFilmFestival? {
        ColorFilmFestival.detect()
    }

    private func advance() {
        guard !isFlipping else { return }
        HapticsEngine.shared.dialTick()
        if reduce {
            index = (index + 1) % max(1, filtered.count)
            return
        }
        flipTask?.cancel()
        isFlipping = true
        withAnimation(.easeIn(duration: 0.16)) {
            flipAngle = 90
        }
        flipTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(160))
            guard !Task.isCancelled else { isFlipping = false; return }
            index = (index + 1) % max(1, filtered.count)
            flipAngle = -90
            withAnimation(.interpolatingSpring(stiffness: 260, damping: 24)) {
                flipAngle = 0
            }
            try? await Task.sleep(for: .milliseconds(240))
            guard !Task.isCancelled else { isFlipping = false; return }
            isFlipping = false
        }
    }

    var body: some View {
        let entry = current
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 1.5).fill(entry.accent).frame(width: 4, height: 14)
                    Text("每日暗房笺")
                        .font(.headline)
                }
                if let fest = todayFestival {
                    Text(fest.badgeTitle)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(BrandColor.obsidian)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(fest.accentColor, in: Capsule())
                }
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    ForEach(PhotoWisdomEntry.Category.allCases, id: \.rawValue) { cat in
                        let active = selectedCategory == cat
                        Button {
                            withAnimation(.snappy(duration: 0.22)) {
                                selectedCategory = cat
                                index = 0
                            }
                            HapticsEngine.shared.dialTick()
                        } label: {
                            Text(cat.rawValue)
                                .font(.system(size: 10.5, weight: active ? .bold : .medium))
                                .foregroundStyle(active ? BrandColor.obsidian : palette.textMuted)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3.5)
                                .background(active ? BrandColor.cream : palette.surfaceSecondary, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: entry.category == .quote ? "quote.opening" : "lightbulb.max.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(entry.accent)
                    Text(entry.category.rawValue)
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(entry.accent)
                    Spacer()
                    Button(action: advance) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 10.5, weight: .semibold))
                            Text("换一笺")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(palette.textMuted)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(palette.surfaceSecondary, in: Capsule())
                    }
                    .buttonStyle(TactileSpringButtonStyle(pressedScale: 0.94))
                }

                Text(entry.text)
                    .font(.system(size: 14.5, weight: .medium))
                    .lineSpacing(4)
                    .foregroundStyle(palette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("— \(entry.attribution)")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(14)
            .background(palette.surfaceSecondary.opacity(0.65), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(entry.accent.opacity(0.24), lineWidth: 0.8))
            .rotation3DEffect(.degrees(flipAngle), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            .contentShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture(perform: advance)
        }
        .padding(16)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(palette.hairline, lineWidth: 0.6))
        .onDisappear { flipTask?.cancel(); flipTask = nil; isFlipping = false }
    }
}
