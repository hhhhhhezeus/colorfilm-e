import SwiftUI
#if os(iOS)
import UIKit
#endif

struct ExposureLogSheet: View {
    @ObservedObject var store: ExposureLogStore
    let palette: ThemePalette
    @Environment(\.dismiss) private var dismiss
    @AppStorage("colorfilm_roll_sequence") private var rollSequence: Int = 1
    @State private var rollNameDraft: String = ""
    @State private var showNewRollAlert: Bool = false
    @State private var viewingArchive: Bool = false
    @State private var selectedArchivedRoll: FilmRoll? = nil
    @State private var toastMessage: String? = nil
    @State private var toastTask: Task<Void, Never>? = nil

    private var activeExportRoll: FilmRoll {
        if viewingArchive, let selected = selectedArchivedRoll {
            return selected
        }
        return store.roll
    }

    private var safeFileStem: String {
        activeExportRoll.name
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: " ", with: "_")
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !store.archivedRolls.isEmpty {
                    Picker("视图", selection: $viewingArchive) {
                        Text("当前卷").tag(false)
                        Text("历史归档 (\(store.archivedRolls.count))").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(palette.surface)
                    .overlay(Divider().background(palette.hairline), alignment: .bottom)
                    .onChange(of: viewingArchive) { _, isArch in
                        if !isArch { selectedArchivedRoll = nil }
                    }
                }

                if viewingArchive {
                    if let archRoll = selectedArchivedRoll {
                        archiveDetailView(archRoll)
                    } else {
                        archiveListView
                    }
                } else {
                    currentRollView
                }
            }
            .overlay(alignment: .bottom) {
                if let toastMessage {
                    Text(toastMessage)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.84), in: Capsule())
                        .padding(.bottom, 16)
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .animation(.spring(response: 0.25, dampingFraction: 0.85), value: toastMessage)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle(viewingArchive ? (selectedArchivedRoll?.name ?? "历史归档") : "胶片曝光笔记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    HStack(spacing: 12) {
                        if viewingArchive, selectedArchivedRoll != nil {
                            Button {
                                selectedArchivedRoll = nil
                            } label: {
                                Label("返回", systemImage: "chevron.left")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        if !activeExportRoll.entries.isEmpty {
                            Menu {
                                ShareLink(
                                    item: store.exportCSV(for: activeExportRoll),
                                    preview: SharePreview("\(safeFileStem).csv")
                                ) {
                                    Label("导出 CSV 表格", systemImage: "tablecells")
                                }
                                ShareLink(
                                    item: store.exportMarkdown(for: activeExportRoll),
                                    preview: SharePreview("\(safeFileStem).md")
                                ) {
                                    Label("导出 Markdown 笔记", systemImage: "doc.richtext")
                                }
                                ShareLink(
                                    item: store.exportExifToolScript(for: activeExportRoll),
                                    preview: SharePreview("\(safeFileStem)_exiftool.sh")
                                ) {
                                    Label("导出 ExifTool 脚本 (.sh)", systemImage: "terminal")
                                }
                                Divider()
                                Button {
                                    copyExifToolScript()
                                } label: {
                                    Label("复制 ExifTool 脚本", systemImage: "doc.on.doc")
                                }
                            } label: {
                                Label("导出", systemImage: "square.and.arrow.up")
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        if !viewingArchive && !store.roll.entries.isEmpty {
                            Button("换新卷") {
                                showNewRollAlert = true
                            }
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BrandColor.amber)
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        store.updateRollName(rollNameDraft)
                        dismiss()
                    }
                }
            }
        }
        .alert("归档并开启新一卷？", isPresented: $showNewRollAlert) {
            Button("取消", role: .cancel) {}
            Button("归档并换新卷", role: .destructive) {
                rollSequence += 1
                let nextName = String(format: "Roll #%02d", rollSequence)
                store.startNewRoll(name: nextName)
                rollNameDraft = store.roll.name
                HapticsEngine.shared.latch(locked: true)
                showToast("旧卷已自动存入「历史归档」")
            }
        } message: {
            Text("当前胶卷的所有测光数据与备注将自动存入「历史归档」，随时可导出 CSV / ExifTool 脚本。")
        }
        .onAppear { rollNameDraft = store.roll.name }
        .onDisappear { toastTask?.cancel() }
    }

    private var currentRollView: some View {
        VStack(spacing: 0) {
            // Editable Roll Title Header
            HStack(spacing: 8) {
                TextField("胶卷名称", text: $rollNameDraft)
                    .font(.headline)
                    .foregroundColor(palette.textPrimary)
                    .onSubmit { store.updateRollName(rollNameDraft) }
                Spacer()
                Text("共 \(store.roll.entries.count) 张")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(palette.textMuted)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(palette.surface)
            .overlay(Divider().background(palette.hairline), alignment: .bottom)

            if store.roll.entries.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 32))
                        .foregroundColor(palette.textDim)
                    Text("还没有曝光记录")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(palette.textPrimary)
                    Text("调节好参数后点击主界面的「测光」按钮，即可将缩略图、光圈快门、测光模式与色温存入本卷笔记，并支持一键导出 ExifTool 写回扫描文件。")
                        .font(.caption)
                        .foregroundColor(palette.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 36)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.roll.entries) { entry in
                        entryRow(entry, editable: true)
                            .listRowBackground(palette.surface)
                    }
                    .onDelete { indexSet in
                        for idx in indexSet {
                            store.deleteEntry(entryID: store.roll.entries[idx].id)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var archiveListView: some View {
        List {
            ForEach(store.archivedRolls) { arch in
                Button {
                    selectedArchivedRoll = arch
                    HapticsEngine.shared.dialTick()
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(arch.name)
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(palette.textPrimary)
                            let stocks = Set(arch.entries.compactMap(\.filmStock)).joined(separator: " · ")
                            Text(stocks.isEmpty ? "共 \(arch.entries.count) 张测光记录" : "\(arch.entries.count) 张 · \(stocks)")
                                .font(.caption)
                                .foregroundColor(palette.textMuted)
                                .lineLimit(1)
                        }
                        Spacer()
                        if let first = arch.entries.last?.createdAt {
                            Text(first, format: .dateTime.year().month().day())
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundColor(palette.textDim)
                        }
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundColor(palette.textDim)
                    }
                    .padding(.vertical, 4)
                }
                .listRowBackground(palette.surface)
            }
            .onDelete { indexSet in
                for idx in indexSet {
                    store.deleteArchivedRoll(id: store.archivedRolls[idx].id)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func archiveDetailView(_ arch: FilmRoll) -> some View {
        List {
            ForEach(arch.entries) { entry in
                entryRow(entry, editable: false)
                    .listRowBackground(palette.surface)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private func copyExifToolScript() {
        #if os(iOS)
        UIPasteboard.general.string = store.exportExifToolScript(for: activeExportRoll)
        #endif
        HapticsEngine.shared.latch(locked: true)
        showToast("已复制 ExifTool 写回脚本")
    }

    private func showToast(_ text: String) {
        toastTask?.cancel()
        toastMessage = text
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(2000))
            guard !Task.isCancelled else { return }
            toastMessage = nil
        }
    }

    @ViewBuilder
    private func entryRow(_ entry: FilmLogEntry, editable: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if editable {
                if let uiImage = store.thumbnailImage(for: entry) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 68, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(palette.surfaceSecondary)
                        .frame(width: 68, height: 54)
                        .overlay(Image(systemName: "photo").foregroundColor(palette.textDim))
                }
            } else {
                Text(String(format: "#%02d", entry.frame))
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                    .foregroundColor(palette.accent)
                    .frame(width: 44, height: 44)
                    .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8))
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    if editable {
                        Text(String(format: "#%02d", entry.frame))
                            .font(.system(size: 11, weight: .bold, design: .monospaced))
                            .foregroundColor(palette.accent)
                    }
                    Text("\(entry.aperture) · \(entry.shutter) · ISO\(entry.iso)")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                }
                Text("\(entry.mode) · \(entry.metering) · EV\(String(format: "%.1f", entry.ev100)) · \(entry.kelvin)K · \(entry.focal)\(entry.filmFormat.map { " · \($0)" } ?? "")\(entry.filmStock.map { " · \($0)" } ?? "")\(entry.zoneDelta.map { String(format: " · Δ%.1fEV", $0) } ?? "")")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(2)

                if editable {
                    TextField("添加拍摄备注（冲洗后核对）…", text: Binding(
                        get: { entry.note },
                        set: { store.updateNote(entryID: entry.id, note: $0) }
                    ))
                    .font(.caption)
                    .foregroundColor(palette.textPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 6))
                } else if !entry.note.isEmpty {
                    Text(entry.note)
                        .font(.caption)
                        .foregroundColor(palette.textPrimary)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
