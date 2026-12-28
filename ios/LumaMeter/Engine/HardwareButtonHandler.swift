import SwiftUI
#if os(iOS)
import AVKit

/// Bridges physical iPhone Volume Up/Down hardware buttons to one-handed
/// AEL lock and Exposure Logging actions using iOS 17.2+ AVCaptureEventInteraction.
@available(iOS 17.2, *)
private struct HardwareCaptureEventView: UIViewRepresentable {
    var onPrimary: () -> Void
    var onSecondary: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        let interaction = AVCaptureEventInteraction(
            primary: { event in
                if event.phase == .ended { onPrimary() }
            },
            secondary: { event in
                if event.phase == .ended { onSecondary() }
            }
        )
        view.addInteraction(interaction)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
#endif

struct HardwareVolumeButtonsModifier: ViewModifier {
    var onVolumeUp: () -> Void
    var onVolumeDown: () -> Void

    func body(content: Content) -> some View {
        #if os(iOS)
        if #available(iOS 17.2, *) {
            content.background(
                HardwareCaptureEventView(onPrimary: onVolumeUp, onSecondary: onVolumeDown)
                    .allowsHitTesting(false)
            )
        } else {
            content
        }
        #else
        content
        #endif
    }
}

extension View {
    func onHardwareVolumeButtons(up: @escaping () -> Void, down: @escaping () -> Void) -> some View {
        modifier(HardwareVolumeButtonsModifier(onVolumeUp: up, onVolumeDown: down))
    }
}
