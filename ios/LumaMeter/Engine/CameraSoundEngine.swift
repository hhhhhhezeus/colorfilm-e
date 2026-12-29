import Foundation
import Combine
#if os(iOS)
import AVFoundation
import UIKit
#endif

enum ShutterSoundProfile: String, CaseIterable, Identifiable {
    case hasselblad
    case leicaM
    case nikonFM2
    case contaxT2
    case rollei

    var id: String { rawValue }

    var title: String {
        switch self {
        case .hasselblad: return "哈苏 500C/M · 中画幅实录"
        case .leicaM: return "徕卡 M3 · 旁轴布帘实录"
        case .nikonFM2: return "尼康 FM2 · 钛帘单反实录"
        case .contaxT2: return "经典 35mm · 机械过片实录"
        case .rollei: return "禄来双反 · 镜间快门实录"
        }
    }

    var shortName: String {
        switch self {
        case .hasselblad: return "哈苏 500C/M"
        case .leicaM: return "徕卡 M3"
        case .nikonFM2: return "尼康 FM2"
        case .contaxT2: return "经典 35mm"
        case .rollei: return "禄来双反"
        }
    }

    var shutterResourceName: String {
        switch self {
        case .hasselblad: return "hasselblad_shutter"
        case .leicaM: return "leica_m3_shutter"
        case .nikonFM2: return "nikon_fm2_shutter"
        case .contaxT2: return "contax_shutter"
        case .rollei: return "rollei_shutter"
        }
    }

    var windResourceName: String {
        switch self {
        case .hasselblad: return "hasselblad_wind"
        case .leicaM: return "leica_m3_wind"
        case .nikonFM2: return "nikon_fm2_wind"
        case .contaxT2: return "contax_wind"
        case .rollei: return "rollei_wind"
        }
    }

    var shutterVolume: Float {
        switch self {
        case .hasselblad: return 0.88
        case .leicaM: return 0.84
        case .nikonFM2: return 0.90
        case .contaxT2: return 0.86
        case .rollei: return 0.84
        }
    }

    var windVolume: Float {
        switch self {
        case .hasselblad: return 0.74
        case .leicaM: return 0.72
        case .nikonFM2: return 0.68
        case .contaxT2: return 0.70
        case .rollei: return 0.66
        }
    }

    var windGap: TimeInterval {
        switch self {
        case .hasselblad: return 0.162
        case .leicaM: return 0.115
        case .nikonFM2: return 0.125
        case .contaxT2: return 0.095
        case .rollei: return 0.130
        }
    }

    var creditText: String {
        switch self {
        case .hasselblad: return "哈苏 500C/M 实录剪辑 · tim.kahn (CC BY 4.0)"
        case .leicaM: return "Leica M3 实录剪辑 · petrich0r (CC BY 4.0)"
        case .nikonFM2: return "Nikon FM2 实录剪辑 · hmilleo (CC0 1.0)"
        case .contaxT2: return "35mm 机械快门与过片实录 · jgrzinich / Pantax (CC0 / CC BY 4.0)"
        case .rollei: return "Rolleiflex 实录剪辑 · hmilleo / treesound1951 (CC0 1.0)"
        }
    }

    var creditURL: URL? {
        switch self {
        case .hasselblad: return URL(string: "https://freesound.org/people/tim.kahn/sounds/155758/")
        case .leicaM: return URL(string: "https://freesound.org/people/petrich0r/sounds/683763/")
        case .nikonFM2: return URL(string: "https://freesound.org/people/hmilleo/sounds/412542/")
        case .contaxT2: return URL(string: "https://freesound.org/people/jgrzinich/sounds/170139/")
        case .rollei: return URL(string: "https://freesound.org/people/hmilleo/sounds/404845/")
        }
    }
}

@MainActor
final class CameraSoundEngine: ObservableObject {
    static let shared = CameraSoundEngine()
    private static let enabledKey = "lumameter_sound_enabled"
    private static let profileKey = "colorfilm_shutter_profile"

    @Published var isSoundEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isSoundEnabled, forKey: Self.enabledKey)
            if isSoundEnabled { prepare() } else { stop() }
        }
    }

    @Published var selectedProfile: ShutterSoundProfile {
        didSet {
            UserDefaults.standard.set(selectedProfile.rawValue, forKey: Self.profileKey)
            if isSoundEnabled { prepare() }
        }
    }

    #if os(iOS)
    private let playback = CameraPlayback()
    private var cycle: UInt = 0
    #endif

    private init() {
        isSoundEnabled = UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
        if let raw = UserDefaults.standard.string(forKey: Self.profileKey),
           let prof = ShutterSoundProfile(rawValue: raw) {
            selectedProfile = prof
        } else {
            selectedProfile = .hasselblad
        }
    }

    func toggleSound() {
        isSoundEnabled.toggle()
        HapticsEngine.shared.modeClick()
    }

    func prepare() {
        #if os(iOS)
        guard isSoundEnabled, UIApplication.shared.applicationState == .active else { return }
        playback.prepare(profile: selectedProfile)
        #endif
    }

    func stop() {
        #if os(iOS)
        cycle &+= 1
        HapticsEngine.shared.cancelFilmAdvance()
        playback.stop()
        #endif
    }

    func playHasselbladShutter(withFilmWind: Bool = true) {
        #if os(iOS)
        guard isSoundEnabled, UIApplication.shared.applicationState == .active else { return }
        cycle &+= 1
        let release = cycle
        let profile = selectedProfile
        HapticsEngine.shared.cancelFilmAdvance()
        playback.play(profile: profile, withFilmWind: withFilmWind) { [weak self] start in
            guard self?.cycle == release else { return }
            HapticsEngine.shared.filmAdvance(startingAt: start)
        }
        #endif
    }
}

#if os(iOS)
/// Serial-queue audio player playing 100% real field-recorded classic film camera shutter & wind sounds.
private final class CameraPlayback: @unchecked Sendable {
    private let queue = DispatchQueue(label: "com.lumameter.camera.audio", qos: .userInitiated)
    private var players: [String: AVAudioPlayer] = [:]
    private var activeShutter: AVAudioPlayer?
    private var activeWind: AVAudioPlayer?

    func prepare(profile: ShutterSoundProfile) {
        queue.async {
            _ = self.shutterPlayer(for: profile)
            _ = self.windPlayer(for: profile)
        }
    }

    func stop() {
        queue.async {
            self.activeWind?.stop()
            self.activeShutter?.stop()
            self.activeWind = nil
            self.activeShutter = nil
            self.players.removeAll()
        }
    }

    func play(profile: ShutterSoundProfile, withFilmWind: Bool, onWind: @escaping @MainActor @Sendable (ContinuousClock.Instant) -> Void) {
        queue.async {
            do {
                try AVAudioSession.sharedInstance().setCategory(.ambient)
            } catch {
                return
            }
            self.activeWind?.stop()
            guard let shutter = self.shutterPlayer(for: profile) else { return }
            shutter.currentTime = 0
            self.activeShutter = shutter
            guard shutter.play(), withFilmWind, let wind = self.windPlayer(for: profile) else { return }

            wind.currentTime = 0
            self.activeWind = wind
            let deadline = shutter.deviceCurrentTime + max(0, shutter.duration - shutter.currentTime) + profile.windGap
            guard wind.play(atTime: deadline) else { return }
            let start = ContinuousClock.now.advanced(by: .seconds(deadline - wind.deviceCurrentTime))
            DispatchQueue.main.async { onWind(start) }
        }
    }

    private func shutterPlayer(for profile: ShutterSoundProfile) -> AVAudioPlayer? {
        let key = "shutter_\(profile.rawValue)"
        if let cached = players[key] { return cached }
        let player = loadBundled(profile.shutterResourceName, volume: profile.shutterVolume)
        if let player { players[key] = player }
        return player
    }

    private func windPlayer(for profile: ShutterSoundProfile) -> AVAudioPlayer? {
        let key = "wind_\(profile.rawValue)"
        if let cached = players[key] { return cached }
        let player = loadBundled(profile.windResourceName, volume: profile.windVolume)
        if let player { players[key] = player }
        return player
    }

    private func loadBundled(_ name: String, volume: Float) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
        player.volume = volume
        return player.prepareToPlay() ? player : nil
    }
}
#endif
