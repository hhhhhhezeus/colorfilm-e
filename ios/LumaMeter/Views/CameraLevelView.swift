import CoreMotion
import SwiftUI

/// Scoped to the finder so motion ticks never invalidate the camera or meter controls.
struct CameraLevelView: View {
    let camera: CameraMeteringEngine
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var reading: FinderLevel?

    var body: some View {
        ZStack {
            if let reading, phase == .active {
                let tint = reading.aligned ? Color(hex: 0x74F7BC) : Color.white
                if reading.flat {
                    target(reading)
                        .foregroundStyle(tint)
                        .transition(.opacity)
                } else {
                    horizon(reading)
                        .foregroundStyle(tint)
                        .opacity(max(0, min(1, (24 - abs(reading.roll)) / 12)))
                        .transition(.opacity)
                }
            }
        }
        .shadow(color: .black.opacity(0.85), radius: 1.2, y: 0.5)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: reading?.aligned)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: reading?.flat)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: phase) {
            guard phase == .active else { return }
            await trackGravity()
        }
    }

    private func horizon(_ level: FinderLevel) -> some View {
        ZStack {
            HStack(spacing: 100) {
                Capsule().frame(width: 14, height: 2)
                Capsule().frame(width: 14, height: 2)
            }
            HStack(spacing: 42) {
                Capsule().frame(width: 26, height: 2)
                Capsule().frame(width: 26, height: 2)
            }
            .rotationEffect(.degrees(level.aligned ? 0 : max(-24, min(24, level.roll))))
        }
        .animation(reduceMotion ? nil : .linear(duration: 0.06), value: level.roll)
    }

    private func target(_ level: FinderLevel) -> some View {
        ZStack {
            Circle().stroke(lineWidth: 1.4).frame(width: 14, height: 14)
            ForEach(0..<4) { tick in
                Capsule().frame(width: 1.4, height: 5).offset(y: -13)
                    .rotationEffect(.degrees(Double(tick) * 90))
            }
            Circle().fill(level.aligned ? Color(hex: 0x74F7BC) : BrandColor.amber)
                .frame(width: 7, height: 7)
                .offset(x: level.aligned ? 0 : level.x * 86, y: level.aligned ? 0 : level.y * 86)
                .animation(reduceMotion ? nil : .linear(duration: 0.06), value: level)
        }
    }

    @MainActor private func trackGravity() async {
        let motion = CMMotionManager()
        guard motion.isDeviceMotionAvailable else { return }
        motion.deviceMotionUpdateInterval = 1.0 / 30
        motion.startDeviceMotionUpdates(using: .xArbitraryZVertical)
        defer { motion.stopDeviceMotionUpdates() }
        // Pull just the latest sample. No queued updates after a long camera frame.
        while !Task.isCancelled {
            if let g = motion.deviceMotion?.gravity,
               let next = FinderLevel(gravityX: g.x, gravityY: g.y,
                                      rotation: camera.finderRotation, previous: reading) {
                if let old = reading, old.flat == next.flat, old.aligned == next.aligned {
                    let moved = next.flat ? hypot(next.x - old.x, next.y - old.y) > 0.002
                                          : abs(next.roll - old.roll) > 0.08
                    if !next.aligned && moved { reading = next }
                } else {
                    reading = next
                }
            }
            do { try await Task.sleep(for: .milliseconds(33)) } catch { return }
        }
    }
}
