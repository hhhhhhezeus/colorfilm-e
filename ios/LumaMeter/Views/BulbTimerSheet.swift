import SwiftUI

struct BulbTimerSheet: View {
    let palette: ThemePalette
    let filmName: String
    let targetSeconds: Double
    let meteredSeconds: Double
    @Environment(\.dismiss) private var dismiss

    @State private var remaining: Double = 4.0
    @State private var isRunning = false
    @State private var timer: Timer? = nil

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Text(filmName)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(palette.textMuted)

                ZStack {
                    Circle()
                        .stroke(palette.surfaceSecondary, lineWidth: 10)
                        .frame(width: 190, height: 190)
                    Circle()
                        .trim(from: 0, to: CGFloat(max(0, min(1, 1.0 - remaining / max(targetSeconds, 0.1)))))
                        .stroke(palette.accent, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 190, height: 190)
                        .animation(.linear(duration: 0.1), value: remaining)

                    VStack(spacing: 4) {
                        Text(ExposureCalculator.formatSeconds(remaining))
                            .font(.system(size: 38, weight: .bold, design: .monospaced))
                            .foregroundColor(palette.textPrimary)
                        Text("原测光 \(ExposureCalculator.formatSeconds(meteredSeconds))")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(palette.textMuted)
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        toggleTimer()
                    } label: {
                        Text(isRunning ? "暂停" : (remaining <= 0.05 ? "重新开始" : "开始曝光"))
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(palette.onAccent)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .background(palette.accent, in: RoundedRectangle(cornerRadius: 12))
                    }

                    Button {
                        stopTimer()
                        remaining = targetSeconds
                        HapticsEngine.shared.modeClick()
                    } label: {
                        Text("重置")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(palette.textPrimary)
                            .frame(width: 100, height: 46)
                            .background(palette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(palette.hairlineStrong, lineWidth: 1))
                    }
                }
                .padding(.horizontal, 24)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.background.ignoresSafeArea())
            .navigationTitle("B门 / 倒易律计时器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") { stopTimer(); dismiss() }
                }
            }
        }
        .onAppear { remaining = max(1.0, targetSeconds) }
        .onDisappear { stopTimer() }
    }

    private func toggleTimer() {
        if isRunning {
            stopTimer()
            return
        }
        if remaining <= 0.05 { remaining = max(1.0, targetSeconds) }
        isRunning = true
        HapticsEngine.shared.shutter()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
            remaining = max(0, remaining - 0.1)
            if remaining <= 0 {
                stopTimer()
                HapticsEngine.shared.latch(locked: true)
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
        isRunning = false
    }
}
