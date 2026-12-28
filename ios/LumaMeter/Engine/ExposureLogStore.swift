import Foundation
import CoreLocation
#if os(iOS)
import UIKit
#endif

final class ExposureLogStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var roll: FilmRoll = FilmRoll()

    private let fileManager = FileManager.default
    private let locationManager = CLLocationManager()
    private var lastLocation: CLLocation?

    private var storeDirectory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("LumaMeter", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var rollURL: URL { storeDirectory.appendingPathComponent("active_roll.json") }
    private var thumbsDir: URL {
        let dir = storeDirectory.appendingPathComponent("thumbs", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        load()
    }

    func requestLocationIfNeeded() {
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            locationManager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        lastLocation = locations.last
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Non-fatal: geotags are optional.
    }

    func load() {
        guard let data = try? Data(contentsOf: rollURL),
              let decoded = try? JSONDecoder().decode(FilmRoll.self, from: data) else {
            return
        }
        roll = decoded
    }

    func save() {
        guard let data = try? JSONEncoder().encode(roll) else { return }
        try? data.write(to: rollURL, options: .atomic)
    }

    func updateRollName(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        roll.name = trimmed.isEmpty ? "Roll #01" : trimmed
        save()
    }

    func addEntry(
        result: ExposureResult,
        metering: MeteringMode,
        kelvin: Int,
        tintLabel: String,
        focal: FocalFrameline,
        zoneDelta: Double?,
        thumbnailJPEG: Data?
    ) {
        let nextFrame = (roll.entries.map(\.frame).max() ?? 0) + 1
        var thumbFile: String? = nil
        if let jpg = thumbnailJPEG {
            let name = "frame_\(UUID().uuidString.prefix(8)).jpg"
            let url = thumbsDir.appendingPathComponent(name)
            if (try? jpg.write(to: url, options: .atomic)) != nil {
                thumbFile = name
            }
        }

        let entry = FilmLogEntry(
            frame: nextFrame,
            mode: result.displayModeBadge,
            metering: metering.fullName,
            aperture: "f/\(result.aperture.label)",
            shutter: result.shutter.label,
            iso: result.iso,
            ev100: (result.ev100 * 10).rounded() / 10,
            evComp: ExposureCalculator.formatEV(result.evComp, showPlus: true),
            kelvin: kelvin,
            tintLabel: tintLabel,
            focal: focal.rawValue,
            zoneDelta: zoneDelta,
            latitude: lastLocation?.coordinate.latitude,
            longitude: lastLocation?.coordinate.longitude,
            thumbnailFilename: thumbFile
        )
        roll.entries.insert(entry, at: 0)
        save()
    }

    func updateNote(entryID: UUID, note: String) {
        guard let idx = roll.entries.firstIndex(where: { $0.id == entryID }) else { return }
        roll.entries[idx].note = note
        save()
    }

    func deleteEntry(entryID: UUID) {
        if let idx = roll.entries.firstIndex(where: { $0.id == entryID }) {
            if let file = roll.entries[idx].thumbnailFilename {
                try? fileManager.removeItem(at: thumbsDir.appendingPathComponent(file))
            }
            roll.entries.remove(at: idx)
            save()
        }
    }

    func thumbnailURL(for entry: FilmLogEntry) -> URL? {
        guard let file = entry.thumbnailFilename else { return nil }
        return thumbsDir.appendingPathComponent(file)
    }

    func exportCSV() -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = ["Frame,Time,Mode,Metering,Aperture,Shutter,ISO,EV100,EVComp,Kelvin,Tint,Focal,ZoneDelta,Lat,Lon,Note"]
        for e in roll.entries.reversed() {
            let escaped = e.note.replacingOccurrences(of: "\"", with: "\"\"")
            let row = [
                "\(e.frame)",
                df.string(from: e.createdAt),
                e.mode,
                e.metering,
                e.aperture,
                e.shutter,
                "\(e.iso)",
                String(format: "%.1f", e.ev100),
                e.evComp,
                "\(e.kelvin)K",
                e.tintLabel,
                e.focal,
                e.zoneDelta.map { String(format: "%.1f", $0) } ?? "",
                e.latitude.map { String(format: "%.5f", $0) } ?? "",
                e.longitude.map { String(format: "%.5f", $0) } ?? "",
                "\"\(escaped)\""
            ].joined(separator: ",")
            lines.append(row)
        }
        return lines.joined(separator: "\n")
    }

    func exportMarkdown() -> String {
        var lines = [
            "# \(roll.name)",
            "",
            "| 张号 | 光圈 | 快门 | ISO | 档位 | 测光 | EV100 | 色温 | 框线 | 反差 | 备注 |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
        ]
        for e in roll.entries.reversed() {
            let delta = e.zoneDelta.map { String(format: "Δ%.1fEV", $0) } ?? "-"
            let note = e.note.isEmpty ? "-" : e.note
            lines.append("| #\(String(format: "%02d", e.frame)) | \(e.aperture) | \(e.shutter) | \(e.iso) | \(e.mode) | \(e.metering) | \(String(format: "%.1f", e.ev100)) | \(e.kelvin)K | \(e.focal) | \(delta) | \(note) |")
        }
        return lines.joined(separator: "\n")
    }
}
