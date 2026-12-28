import SwiftUI

struct ExposureLogSheet: View {
    @ObservedObject var store: ExposureLogStore
    let palette: ThemePalette
    @Environment(\.dismiss) private var dismiss
    @State private var rollNameDraft: String = ""

    var body: some View {
        NavigationStack {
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
                        Text("调节好参数后点击主界面的快门按钮，即可将缩略图、光圈快门、测光模式与色温存入本卷笔记。")
                            .font(.caption)
                            .foregroundColor(palette.textMuted)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 36)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(store.roll.entries) { entry in
                            entryRow(entry)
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
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("胶片曝光笔记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !store.roll.entries.isEmpty {
                        ShareLink(item: store.exportCSV(), preview: SharePreview("\(store.roll.name).csv")) {
                            Label("导出 CSV", systemImage: "square.and.arrow.up")
                                .font(.caption.weight(.semibold))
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
        .onAppear { rollNameDraft = store.roll.name }
    }

    @ViewBuilder
    private func entryRow(_ entry: FilmLogEntry) -> some View {
        HStack(alignment: .top, spacing: 10) {
            if let url = store.thumbnailURL(for: entry),
               let data = try? Data(contentsOf: url),
               let uiImage = UIImage(data: data) {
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

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(String(format: "#%02d", entry.frame))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.accent)
                    Text("\(entry.aperture) · \(entry.shutter) · ISO\(entry.iso)")
                        .font(.system(size: 12.5, weight: .bold, design: .monospaced))
                        .foregroundColor(palette.textPrimary)
                }
                Text("\(entry.mode) · \(entry.metering) · EV\(String(format: "%.1f", entry.ev100)) · \(entry.kelvin)K · \(entry.focal)\(entry.zoneDelta.map { String(format: " · Δ%.1fEV", $0) } ?? "")")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(palette.textMuted)
                    .lineLimit(2)

                TextField("添加拍摄备注（冲洗后核对）…", text: Binding(
                    get: { entry.note },
                    set: { store.updateNote(entryID: entry.id, note: $0) }
                ))
                .font(.caption)
                .foregroundColor(palette.textPrimary)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 6))
            }
        }
        .padding(.vertical, 4)
    }
}
