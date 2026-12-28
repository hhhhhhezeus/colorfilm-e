import Foundation
#if os(iOS)
import UIKit
import CoreHaptics
#endif

final class HapticsEngine {
    static let shared = HapticsEngine()

    #if os(iOS)
    private var engine: CHHapticEngine?
    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let rigidImpact = UIImpactFeedbackGenerator(style: .rigid)
    private let mediumImpact = UIImpactFeedbackGenerator(style: .medium)
    private let selectionFeedback = UISelectionFeedbackGenerator()
    #endif

    private init() {
        #if os(iOS)
        lightImpact.prepare()
        rigidImpact.prepare()
        mediumImpact.prepare()
        selectionFeedback.prepare()
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics {
            do {
                engine = try CHHapticEngine()
                try engine?.start()
            } catch {
                engine = nil
            }
        }
        #endif
    }

    func dialTick() {
        #if os(iOS)
        if let engine = engine {
            let sharpness = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
            let intensity = CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.42)
            let event = CHHapticEvent(eventType: .hapticTransient, parameters: [intensity, sharpness], relativeTime: 0)
            if let pattern = try? CHHapticPattern(events: [event], parameters: []),
               let player = try? engine.makePlayer(with: pattern) {
                try? player.start(atTime: 0)
                return
            }
        }
        selectionFeedback.selectionChanged()
        #endif
    }

    func modeClick() {
        #if os(iOS)
        mediumImpact.impactOccurred(intensity: 0.72)
        #endif
    }

    func latch(locked: Bool) {
        #if os(iOS)
        rigidImpact.impactOccurred(intensity: locked ? 0.9 : 0.55)
        #endif
    }

    func shutter() {
        #if os(iOS)
        rigidImpact.impactOccurred(intensity: 1.0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.055) { [weak self] in
            self?.lightImpact.impactOccurred(intensity: 0.5)
        }
        #endif
    }
}
