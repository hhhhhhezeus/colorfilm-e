import SwiftUI

struct FormatPickerSheet: View {
    let palette: ThemePalette
    @Binding var selectedFormat: FilmFormat
    @Binding var isPortrait: Bool
    var sensorAspect: Double = 0.75
    @Environment(\.dismiss) private var dismiss

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    // Orientation Toggle
                    HStack(spacing: 8) {
                        Text("构图方向")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(palette.textMuted)
                        Spacer()
                        HStack(spacing: 4) {
                            orientationChip(title: "横构图", icon: "rectangle", active: !isPortrait) {
                                isPortrait = false
                                HapticsEngine.shared.modeClick()
                            }
                            orientationChip(title: "竖构图", icon: "rectangle.portrait", active: isPortrait) {
                                isPortrait = true
                                HapticsEngine.shared.modeClick()
                            }
                        }
                        .opacity(selectedFormat.isSquare ? 0.42 : 1.0)
                        .disabled(selectedFormat.isSquare)
                    }
                    .padding(12)
                    .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))

                    // 6 Classic Film Formats
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(FilmFormat.allCases) { fmt in
                            let active = fmt == selectedFormat
                            Button {
                                if fmt != selectedFormat {
                                    selectedFormat = fmt
                                    isPortrait = fmt.optimalIsPortrait(forSensorAspect: sensorAspect)
                                }
                                HapticsEngine.shared.modeClick()
                            } label: {
                                VStack(spacing: 7) {
                                    aspectPreview(format: fmt, active: active)
                                        .frame(height: 44)
                                    VStack(spacing: 2) {
                                        Text(fmt.rawValue)
                                            .font(.system(size: 14, weight: .bold, design: .monospaced))
                                            .foregroundColor(active ? palette.accent : palette.textPrimary)
                                        Text("\(fmt.ratioLabel) · \(Int(fmt.filmFormatMM))mm")
                                            .font(.system(size: 9.5, design: .monospaced))
                                            .foregroundColor(palette.textMuted)
                                        Text(fmt.caption)
                                            .font(.system(size: 8.5))
                                            .foregroundColor(palette.textDim)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .padding(.horizontal, 6)
                                .background(active ? palette.accentSoft : palette.surface, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? palette.accent : palette.hairline, lineWidth: active ? 1.5 : 1))
                            }
                        }
                    }

                    Text("物理底片宽度（36 / 56 / 70 / 120 / 65mm）会同步传给 81λ 光谱引擎，自动还原不同画幅的真实颗粒比例。")
                        .font(.caption2)
                        .foregroundColor(palette.textDim)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 12)
                }
                .padding(14)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("胶片画幅")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func orientationChip(title: String, icon: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 10.5))
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            .foregroundColor(active ? palette.onAccent : palette.textMuted)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .background(active ? palette.accent : palette.surfaceSecondary, in: Capsule())
        }
    }

    private func aspectPreview(format: FilmFormat, active: Bool) -> some View {
        let ratio = format.aspectRatio(isPortrait: isPortrait)
        let maxW: CGFloat = 56
        let maxH: CGFloat = 38
        let w: CGFloat
        let h: CGFloat
        if ratio > Double(maxW / maxH) {
            w = maxW
            h = maxW / CGFloat(ratio)
        } else {
            h = maxH
            w = maxH * CGFloat(ratio)
        }
        return RoundedRectangle(cornerRadius: 3)
            .fill(active ? palette.accent.opacity(0.18) : palette.surfaceSecondary)
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(active ? palette.accent : palette.textMuted, lineWidth: 1.5))
            .frame(width: w, height: h)
    }
}
