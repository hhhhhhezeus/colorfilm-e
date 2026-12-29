import SwiftUI
#if os(iOS)
import UIKit
#endif

struct BulbTimerSheet: View {
    let palette: ThemePalette
    let filmName: String
    let targetSeconds: Double
    let meteredSeconds: Double
    var initialProfile: FilmReciprocityProfile = .none
    var onSelectProfile: ((FilmReciprocityProfile) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss

    @AppStorage("colorfilm_bulb_safelight") private var redSafelight = false
    @State private var selectedProfile: FilmReciprocityProfile = .none
    @State private var selectedMetered: Double = 4.0
    @State private var remaining: Double = 4.0
    @State private var isRunning = false
    @State private var endDate: Date? = nil
    @State private var countdownTask: Task<Void, Never>? = nil
    @State private var lastCountdownSecond: Int? = nil

    private let quickMeteredOptions: [Double] = [1, 2, 4, 8, 15, 30, 60]

    private var activeReciprocity: (seconds: Double, isAdjusted: Bool, label: String) {
        ExposureCalculator.computeReciprocity(meteredSeconds: selectedMetered, film: selectedProfile)
    }

    private var effectiveTarget: Double {
        max(1.0, activeReciprocity.seconds)
    }

    private var addedStops: Double {
        guard selectedMetered > 0.001 else { return 0 }
        return max(0, log2(effectiveTarget / selectedMetered))
    }

    private var bgColor: Color { redSafelight ? .black : palette.background }
    private var surfaceColor: Color { redSafelight ? Color(hex: 0x140404) : palette.surface }
    private var ringTrackColor: Color { redSafelight ? Color(hex: 0x2C0808) : palette.surfaceSecondary }
    private var accentColor: Color { redSafelight ? Color(hex: 0xD92B2B) : palette.accent }
    private var onAccentColor: Color { redSafelight ? .black : palette.onAccent }
    private var primaryInk: Color { redSafelight ? Color(hex: 0xFF3B3B) : palette.textPrimary }
    private var secondaryInk: Color { redSafelight ? Color(hex: 0xA82424) : palette.textMuted }
    private var borderColor: Color { redSafelight ? Color(hex: 0x6E1818) : palette.hairlineStrong }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    // Header film + reciprocity badge
                    HStack(spacing: 8) {
                        Text(selectedProfile == .none ? filmName : selectedProfile.shortName)
                            .font(.caption.weight(.bold))
                            .foregroundColor(primaryInk)
                        if activeReciprocity.isAdjusted {
                            Text(String(format: "+%.1f EV", addedStops))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundColor(onAccentColor)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(accentColor, in: Capsule())
                        }
                    }
                    .padding(.top, 4)

                    // Countdown Ring
                    ZStack {
                        Circle()
                            .stroke(ringTrackColor, lineWidth: 11)
                            .frame(width: 196, height: 196)
                        Circle()
                            .trim(from: 0, to: CGFloat(max(0, min(1, 1.0 - remaining / max(effectiveTarget, 0.1)))))
                            .stroke(accentColor, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 196, height: 196)
                            .animation(.linear(duration: 0.08), value: remaining)

                        VStack(spacing: 5) {
                            Text(ExposureCalculator.formatSeconds(remaining))
                                .font(.system(size: 40, weight: .bold, design: .monospaced))
                                .foregroundColor(primaryInk)
                                .monospacedDigit()
                            Text("原测光 \(ExposureCalculator.formatSeconds(selectedMetered)) → \(activeReciprocity.label)")
                                .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                                .foregroundColor(secondaryInk)
                            if isRunning {
                                Text(redSafelight ? "红光防炫目 · 屏幕常亮" : "屏幕常亮倒计时")
                                    .font(.system(size: 9.5, design: .monospaced))
                                    .foregroundColor(accentColor)
                            }
                        }
                    }

                    // Controls
                    HStack(spacing: 12) {
                        Button {
                            toggleTimer()
                        } label: {
                            Text(isRunning ? "暂停" : (remaining <= 0.05 ? "重新开始" : "开始曝光"))
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(onAccentColor)
                                .frame(maxWidth: .infinity)
                                .frame(height: 46)
                                .background(accentColor, in: RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)

                        Button {
                            stopTimer()
                            remaining = effectiveTarget
                            HapticsEngine.shared.modeClick()
                        } label: {
                            Text("重置")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(primaryInk)
                                .frame(width: 96, height: 46)
                                .background(surfaceColor, in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).stroke(borderColor, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 20)

                    // Inline Reciprocity Calculator
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("倒易律胶片曲线")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(secondaryInk)
                            Spacer()
                            Text(selectedProfile.note)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(accentColor)
                        }

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(FilmReciprocityProfile.allCases) { profile in
                                    let active = selectedProfile == profile
                                    Button {
                                        stopTimer()
                                        selectedProfile = profile
                                        onSelectProfile?(profile)
                                        remaining = effectiveTarget
                                        HapticsEngine.shared.dialTick()
                                    } label: {
                                        Text(profile.shortName)
                                            .font(.system(size: 11, weight: active ? .bold : .medium))
                                            .foregroundColor(active ? onAccentColor : primaryInk)
                                            .padding(.horizontal, 10)
                                            .frame(height: 30)
                                            .background(active ? accentColor : ringTrackColor, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        HStack(spacing: 6) {
                            ForEach(quickMeteredOptions, id: \.self) { sec in
                                let active = abs(selectedMetered - sec) < 0.05
                                Button {
                                    stopTimer()
                                    selectedMetered = sec
                                    remaining = effectiveTarget
                                    HapticsEngine.shared.dialTick()
                                } label: {
                                    Text(ExposureCalculator.formatSeconds(sec))
                                        .font(.system(size: 11, weight: active ? .bold : .medium, design: .monospaced))
                                        .foregroundColor(active ? onAccentColor : primaryInk)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 30)
                                        .background(active ? accentColor : ringTrackColor, in: RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(14)
                    .background(surfaceColor, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(borderColor.opacity(0.6), lineWidth: 0.8))
                    .padding(.horizontal, 16)
                }
                .padding(.vertical, 12)
            }
            .background(bgColor.ignoresSafeArea())
            .navigationTitle("B门 / 倒易律计时器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            redSafelight.toggle()
                        }
                        HapticsEngine.shared.modeClick()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: redSafelight ? "moon.fill" : "moon")
                            Text("红光")
                        }
                        .font(.caption.weight(.bold))
                        .foregroundColor(redSafelight ? Color(hex: 0xFF3B3B) : palette.textPrimary)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { stopTimer(); dismiss() }
                        .foregroundColor(redSafelight ? Color(hex: 0xFF3B3B) : palette.accent)
                }
            }
            .toolbarBackground(bgColor, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
        .onAppear {
            selectedProfile = initialProfile
            selectedMetered = max(1.0, meteredSeconds)
            let initialTarget = max(targetSeconds, activeReciprocity.seconds)
            remaining = max(1.0, initialTarget)
            if abs(targetSeconds - activeReciprocity.seconds) > 0.2 && initialProfile == .none {
                remaining = max(1.0, targetSeconds)
            }
        }
        .onDisappear { stopTimer() }
    }

    private func setIdleTimerDisabled(_ disabled: Bool) {
        #if os(iOS)
        UIApplication.shared.isIdleTimerDisabled = disabled
        #endif
    }

    private func toggleTimer() {
        if isRunning {
            stopTimer()
            return
        }
        if remaining <= 0.05 { remaining = effectiveTarget }
        let deadline = Date().addingTimeInterval(remaining)
        endDate = deadline
        lastCountdownSecond = nil
        isRunning = true
        setIdleTimerDisabled(true)
        HapticsEngine.shared.shutter()

        countdownTask?.cancel()
        countdownTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let endDate else { return }
                let left = max(0, endDate.timeIntervalSinceNow)
                remaining = left
                if left > 0 && left <= 3.0 {
                    let sec = Int(ceil(left))
                    if sec >= 1 && sec <= 3 && sec != lastCountdownSecond {
                        lastCountdownSecond = sec
                        HapticsEngine.shared.dialTick()
                    }
                }
                if left <= 0 {
                    stopTimer()
                    HapticsEngine.shared.latch(locked: true)
                    CameraSoundEngine.shared.playHasselbladShutter(withFilmWind: false)
                    return
                }
            }
        }
    }

    private func stopTimer() {
        countdownTask?.cancel()
        countdownTask = nil
        endDate = nil
        lastCountdownSecond = nil
        isRunning = false
        setIdleTimerDisabled(false)
    }
}
