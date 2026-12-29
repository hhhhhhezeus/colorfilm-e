import SwiftUI

struct GearCalibrationSheet: View {
    let palette: ThemePalette
    let currentMeasuredEV: Double
    @Binding var cameraProfile: CameraProfile
    @Binding var filmProfile: FilmReciprocityProfile
    @Binding var filterPreset: FilterPreset
    @Binding var calibrationEV: Double
    var activeStockID: String? = nil
    var activeStockTitle: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var refEVText: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    // Camera Body Mechanical Limits
                    groupCard(title: "相机机身档位限制", trailing: cameraProfile.specLabel) {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(CameraProfile.allCases) { profile in
                                selectChip(title: profile.shortName, sub: profile.specLabel, active: cameraProfile == profile) {
                                    cameraProfile = profile
                                    HapticsEngine.shared.modeClick()
                                }
                            }
                        }
                    }

                    // Film Stock Reciprocity Failure
                    groupCard(title: "胶片倒易律失效修正", trailing: filmProfile.note) {
                        if let stockID = activeStockID, let stockTitle = activeStockTitle {
                            let recommended = FilmReciprocityProfile.recommended(forStockID: stockID)
                            let matched = filmProfile == recommended
                            Button {
                                filmProfile = recommended
                                HapticsEngine.shared.latch(locked: true)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: matched ? "checkmark.circle.fill" : "wand.and.stars")
                                        .font(.system(size: 11, weight: .bold))
                                    Text(matched ? "已匹配当前胶卷 \(stockTitle)（\(recommended.shortName)）" : "一键匹配 \(stockTitle) → \(recommended.shortName)")
                                        .font(.system(size: 11, weight: .semibold))
                                        .lineLimit(1)
                                }
                                .foregroundColor(matched ? palette.accent : BrandColor.obsidian)
                                .frame(maxWidth: .infinity)
                                .frame(height: 30)
                                .background(matched ? palette.accentSoft : BrandColor.amber, in: RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(FilmReciprocityProfile.allCases) { film in
                                selectChip(title: film.shortName, sub: film.note, active: filmProfile == film) {
                                    filmProfile = film
                                    HapticsEngine.shared.modeClick()
                                }
                            }
                        }
                    }

                    // Filter / ND Factor
                    groupCard(title: "滤镜 / ND 减光系数", trailing: filterPreset.stops > 0 ? "-\(filterPreset.stops) EV" : "0 EV") {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 6) {
                            ForEach(FilterPreset.allCases) { filter in
                                selectChip(title: filter.shortName, sub: filter.stops > 0 ? "+\(Int(filter.stops))" : "0", active: filterPreset == filter) {
                                    filterPreset = filter
                                    HapticsEngine.shared.modeClick()
                                }
                            }
                        }
                    }

                    // Sensor Calibration Offset
                    groupCard(title: "传感器校准偏移", trailing: String(format: "%+.1f EV", calibrationEV)) {
                        Slider(value: $calibrationEV, in: -2.0...2.0, step: 0.1)
                            .tint(palette.accent)
                        HStack(spacing: 8) {
                            TextField("参考表 EV100", text: $refEVText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 12, design: .monospaced))
                                .padding(.horizontal, 8)
                                .frame(height: 32)
                                .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 7))
                            Button("一键校准") {
                                if let val = Double(refEVText) {
                                    calibrationEV = ExposureCalculator.clamp(((val - currentMeasuredEV) * 10).rounded() / 10, -2.0, 2.0)
                                    HapticsEngine.shared.latch(locked: true)
                                }
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: 7))
                            .foregroundColor(palette.accent)

                            Button("归零") {
                                calibrationEV = 0
                                refEVText = ""
                                HapticsEngine.shared.modeClick()
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .frame(height: 32)
                            .background(palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 7))
                            .foregroundColor(palette.textPrimary)
                        }
                    }
                }
                .padding(14)
            }
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("器材与校准设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func groupCard<Content: View>(title: String, trailing: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.system(size: 11.5, weight: .semibold)).foregroundColor(palette.textMuted)
                Spacer()
                Text(trailing).font(.system(size: 10, design: .monospaced)).foregroundColor(palette.accentSecondary)
            }
            content()
        }
        .padding(12)
        .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairline, lineWidth: 1))
    }

    private func selectChip(title: String, sub: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text(title).font(.system(size: 11.5, weight: .bold)).foregroundColor(active ? palette.accent : palette.textPrimary)
                Text(sub).font(.system(size: 9, design: .monospaced)).foregroundColor(palette.textMuted).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .padding(.horizontal, 4)
            .background(active ? palette.accentSoft : palette.surfaceSecondary, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? palette.accent : palette.hairline, lineWidth: 1))
        }
    }
}
