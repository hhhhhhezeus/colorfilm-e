import SwiftUI

@main
struct ColorfilmEApp: App {
    @AppStorage("lumameter_theme") private var themeRaw: String = AppTheme.instrument.rawValue

    private var activeTheme: AppTheme {
        AppTheme(rawValue: themeRaw) ?? .instrument
    }

    var body: some Scene {
        WindowGroup {
            RootTabView(selectedTheme: Binding(
                get: { activeTheme },
                set: { themeRaw = $0.rawValue }
            ))
            .preferredColorScheme(activeTheme.palette.preferredColorScheme)
        }
    }
}
