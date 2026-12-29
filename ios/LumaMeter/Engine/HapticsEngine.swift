import Foundation
#if os(iOS)
import UIKit
#endif

@MainActor
final class HapticsEngine {
    static let shared = HapticsEngine()

    #if os(iOS)
    // UIKit owns the feedback engine lifecycle across interruptions and app suspension.
    private lazy var lightImpact = UIImpactFeedbackGenerator(style: .light)
    private lazy var softImpact = UIImpactFeedbackGenerator(style: .soft)
    private lazy var mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private lazy var rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private lazy var heavyImpact = UIImpactFeedbackGenerator(style: .heavy)
    private lazy var selectionFeedback = UISelectionFeedbackGenerator()
    private var releaseTask: Task<Void, Never>?
    private var windTask: Task<Void, Never>?
    private var active: Bool {
        UIApplication.shared.applicationState == .active &&
        (UserDefaults.standard.object(forKey: "colorfilm_feedback") as? Bool ?? true)
    }
    #endif

    private init() {}

    func prepareMeter() {
        #if os(iOS)
        if active { rigidImpact.prepare() }
        #endif
    }

    func meterConfirmation() {
        #if os(iOS)
        guard active else { return }
        releaseTask?.cancel()
        rigidImpact.impactOccurred(intensity: 0.88)
        softImpact.prepare()
        releaseTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(72)) } catch { return }
            guard let self, active else { return }
            softImpact.impactOccurred(intensity: 0.42)
        }
        #endif
    }

    func prepareShutter() {
        #if os(iOS)
        guard active else { return }
        rigidImpact.prepare()
        heavyImpact.prepare()
        mediumImpact.prepare()
        lightImpact.prepare()
        #endif
    }

    func dialTick() {
        #if os(iOS)
        guard active else { return }
        selectionFeedback.selectionChanged()
        selectionFeedback.prepare()
        #endif
    }

    func modeClick() {
        #if os(iOS)
        guard active else { return }
        mediumImpact.impactOccurred(intensity: 0.72)
        #endif
    }

    /// Quiet, crisp tactile pulse for light-meter logging without mechanical shutter kick.
    func meterTick() {
        #if os(iOS)
        guard active else { return }
        rigidImpact.impactOccurred(intensity: 0.62)
        #endif
    }

    func latch(locked: Bool) {
        #if os(iOS)
        guard active else { return }
        rigidImpact.impactOccurred(intensity: locked ? 0.90 : 0.55)
        #endif
    }

    func cancelFilmAdvance() {
        #if os(iOS)
        windTask?.cancel()
        windTask = nil
        #endif
    }

    func cancelPendingFeedback() {
        #if os(iOS)
        releaseTask?.cancel()
        releaseTask = nil
        cancelFilmAdvance()
        #endif
    }

    /// Two-stage Hasselblad mechanical leaf-shutter & mirror-return haptic kick.
    func shutter() {
        #if os(iOS)
        cancelPendingFeedback()
        guard active else { return }
        let settle = ContinuousClock.now.advanced(by: .milliseconds(110))
        heavyImpact.impactOccurred(intensity: 1)
        rigidImpact.prepare()
        releaseTask = Task { [weak self] in
            do { try await Task.sleep(until: settle, clock: .continuous) } catch { return }
            guard let self, !Task.isCancelled, active,
                  ContinuousClock.now < settle.advanced(by: .milliseconds(55)) else { return }
            rigidImpact.impactOccurred(intensity: 0.58)
        }
        #endif
    }

    #if os(iOS)
    func filmAdvance(startingAt start: ContinuousClock.Instant) {
        cancelFilmAdvance()
        guard active else { return }
        windTask = Task { [weak self] in
            for ms in [40, 170, 260, 330, 390, 460, 540, 700] {
                let beat = start.advanced(by: .milliseconds(ms))
                do { try await Task.sleep(until: beat, clock: .continuous) } catch { return }
                guard let self, !Task.isCancelled, active else { return }
                guard ContinuousClock.now < beat.advanced(by: .milliseconds(45)) else { continue }
                if ms == 700 {
                    lightImpact.impactOccurred(intensity: 0.38)
                } else {
                    softImpact.impactOccurred(intensity: 0.14)
                }
            }
        }
    }

    /// Rhythmic soft wave mimicking liquid chemical agitation in a developing tank.
    func liquidSlosh() {
        guard active else { return }
        Task { [weak self] in
            let beats: [(Int, CGFloat, Bool)] = [(0, 0.35, true), (130, 0.52, false), (130, 0.38, true), (130, 0.56, false), (150, 0.28, true)]
            for (waitMs, intensity, isSoft) in beats {
                if waitMs > 0 {
                    do { try await Task.sleep(for: .milliseconds(waitMs)) } catch { return }
                }
                guard let self, self.active else { return }
                if isSoft {
                    self.softImpact.impactOccurred(intensity: intensity)
                } else {
                    self.mediumImpact.impactOccurred(intensity: intensity)
                }
            }
        }
    }

    /// Escalating 4-beat tactile chime for unlocking an Easter Egg milestone.
    func celebrationCascade() {
        guard active else { return }
        Task { [weak self] in
            guard let self else { return }
            self.softImpact.impactOccurred(intensity: 0.45)
            do { try await Task.sleep(for: .milliseconds(85)) } catch { return }
            guard self.active else { return }
            self.lightImpact.impactOccurred(intensity: 0.65)
            do { try await Task.sleep(for: .milliseconds(90)) } catch { return }
            guard self.active else { return }
            self.mediumImpact.impactOccurred(intensity: 0.85)
            do { try await Task.sleep(for: .milliseconds(105)) } catch { return }
            guard self.active else { return }
            self.rigidImpact.impactOccurred(intensity: 1.0)
        }
    }
    #endif
}
