import Foundation
import CoreLocation
#if os(iOS)
import ImageIO
import UIKit
#endif

final class ExposureLogStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var roll: FilmRoll = FilmRoll()
    @Published var archivedRolls: [FilmRoll] = []
    #if os(iOS)
    @Published private var thumbCache: [String: UIImage] = [:]
    private var loadingThumbFiles: Set<String> = []
    #endif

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
    private var archiveURL: URL { storeDirectory.appendingPathComponent("archived_rolls.json") }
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
        if let data = try? Data(contentsOf: rollURL),
           let decoded = try? JSONDecoder().decode(FilmRoll.self, from: data) {
            roll = decoded
        }
        if let archData = try? Data(contentsOf: archiveURL),
           let decodedArch = try? JSONDecoder().decode([FilmRoll].self, from: archData) {
            archivedRolls = decodedArch
        }
    }

    func save() {
        guard let data = try? JSONEncoder().encode(roll) else { return }
        try? data.write(to: rollURL, options: .atomic)
    }

    private func saveArchive() {
        guard let data = try? JSONEncoder().encode(archivedRolls) else { return }
        try? data.write(to: archiveURL, options: .atomic)
    }

    func deleteArchivedRoll(id: UUID) {
        archivedRolls.removeAll { $0.id == id }
        saveArchive()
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
        focal: String,
        zoneDelta: Double?,
        thumbnailJPEG: Data?,
        filmFormat: String? = nil,
        filmStock: String? = nil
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
            focal: focal,
            zoneDelta: zoneDelta,
            latitude: lastLocation?.coordinate.latitude,
            longitude: lastLocation?.coordinate.longitude,
            thumbnailFilename: thumbFile,
            filmFormat: filmFormat,
            filmStock: filmStock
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

    func startNewRoll(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !roll.entries.isEmpty {
            // Preserve lightweight archived roll metadata (strip thumbnail filenames before deleting files)
            var archived = roll
            archived.entries = roll.entries.map { entry in
                var copy = entry
                copy.thumbnailFilename = nil
                return copy
            }
            archivedRolls.insert(archived, at: 0)
            if archivedRolls.count > 40 {
                archivedRolls = Array(archivedRolls.prefix(40))
            }
            saveArchive()
        }
        for entry in roll.entries {
            if let file = entry.thumbnailFilename {
                try? fileManager.removeItem(at: thumbsDir.appendingPathComponent(file))
            }
        }
        #if os(iOS)
        thumbCache.removeAll()
        loadingThumbFiles.removeAll()
        #endif
        roll = FilmRoll(name: trimmed.isEmpty ? "Roll #01" : trimmed, entries: [])
        save()
    }

    #if os(iOS)
    @MainActor
    func thumbnailImage(for entry: FilmLogEntry) -> UIImage? {
        guard let file = entry.thumbnailFilename else { return nil }
        if let hit = thumbCache[file] { return hit }
        if loadingThumbFiles.contains(file) { return nil }
        loadingThumbFiles.insert(file)
        let url = thumbsDir.appendingPathComponent(file)
        Task { @MainActor [weak self] in
            let decoded: UIImage? = await Task.detached(priority: .utility) {
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                let opts: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                    kCGImageSourceThumbnailMaxPixelSize: 220
                ]
                guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, opts as CFDictionary) else { return nil }
                return UIImage(cgImage: cg)
            }.value
            guard let self else { return }
            self.loadingThumbFiles.remove(file)
            if let decoded {
                self.thumbCache[file] = decoded
            }
        }
        return nil
    }
    #endif

    private func csvField(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return value
    }

    func exportCSV(for targetRoll: FilmRoll? = nil) -> String {
        let source = targetRoll ?? roll
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines = ["Frame,Time,Mode,Metering,Aperture,Shutter,ISO,EV100,EVComp,Kelvin,Tint,Focal,FilmFormat,FilmStock,ZoneDelta,Lat,Lon,Note"]
        for e in source.entries.reversed() {
            let row = [
                "\(e.frame)",
                csvField(df.string(from: e.createdAt)),
                csvField(e.mode),
                csvField(e.metering),
                csvField(e.aperture),
                csvField(e.shutter),
                "\(e.iso)",
                String(format: "%.1f", e.ev100),
                csvField(e.evComp),
                "\(e.kelvin)K",
                csvField(e.tintLabel),
                csvField(e.focal),
                csvField(e.filmFormat ?? ""),
                csvField(e.filmStock ?? ""),
                e.zoneDelta.map { String(format: "%.1f", $0) } ?? "",
                e.latitude.map { String(format: "%.5f", $0) } ?? "",
                e.longitude.map { String(format: "%.5f", $0) } ?? "",
                csvField(e.note)
            ].joined(separator: ",")
            lines.append(row)
        }
        return lines.joined(separator: "\n")
    }

    func exportMarkdown(for targetRoll: FilmRoll? = nil) -> String {
        let source = targetRoll ?? roll
        var lines = [
            "# \(source.name)",
            "",
            "| 张号 | 光圈 | 快门 | ISO | 档位 | 测光 | EV100 | 色温 | 焦段 | 画幅 | 胶卷 | 反差 | 备注 |",
            "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"
        ]
        for e in source.entries.reversed() {
            let delta = e.zoneDelta.map { String(format: "Δ%.1fEV", $0) } ?? "-"
            let note = e.note.isEmpty ? "-" : e.note
            lines.append("| #\(String(format: "%02d", e.frame)) | \(e.aperture) | \(e.shutter) | \(e.iso) | \(e.mode) | \(e.metering) | \(String(format: "%.1f", e.ev100)) | \(e.kelvin)K | \(e.focal) | \(e.filmFormat ?? "-") | \(e.filmStock ?? "-") | \(delta) | \(note) |")
        }
        return lines.joined(separator: "\n")
    }

    func exportExifToolScript(for targetRoll: FilmRoll? = nil) -> String {
        let source = targetRoll ?? roll
        let df = DateFormatter()
        df.dateFormat = "yyyy:MM:dd HH:mm:ss"
        let ordered = source.entries.reversed()

        func shQuote(_ raw: String) -> String {
            "'" + raw.replacingOccurrences(of: "'", with: "'\"'\"'") + "'"
        }

        var lines: [String] = [
            "#!/usr/bin/env bash",
            "# ColorFilm E — ExifTool 胶片扫描元数据批量写回脚本",
            "# 胶卷: \(source.name)（共 \(ordered.count) 张）",
            "# 用法: bash exiftool_write.sh [扫描文件目录，默认当前目录]",
            "# 前置要求: 已安装 exiftool (macOS: brew install exiftool)",
            "set -euo pipefail",
            "",
            "DIR=\"${1:-.}\"",
            "shopt -s nullglob nocaseglob",
            "FILES=(\"$DIR\"/*.jpg \"$DIR\"/*.jpeg \"$DIR\"/*.tif \"$DIR\"/*.tiff)",
            "shopt -u nullglob nocaseglob",
            "",
            "if [ \"${#FILES[@]}\" -eq 0 ]; then",
            "  echo \"未在 $DIR 找到 JPG/TIFF 扫描文件\"",
            "  exit 1",
            "fi",
            "",
            "IFS=$'\\n' SORTED=($(printf '%s\\n' \"${FILES[@]}\" | sort))",
            "unset IFS",
            ""
        ]

        for (idx, e) in ordered.enumerated() {
            let fnum = e.aperture.replacingOccurrences(of: "f/", with: "").replacingOccurrences(of: "ƒ/", with: "")
            let shutterClean = e.shutter.replacingOccurrences(of: "\"", with: "")
            let focalClean = e.focal.replacingOccurrences(of: "mm", with: "")
            let stock = e.filmStock ?? "Unknown"
            let format = e.filmFormat ?? ""
            var commentParts = ["ColorFilm E", source.name, String(format: "#%02d", e.frame), stock]
            if !format.isEmpty { commentParts.append(format) }
            commentParts.append(String(format: "EV%.1f", e.ev100))
            commentParts.append("\(e.kelvin)K")
            if !e.note.isEmpty { commentParts.append(e.note) }
            let comment = commentParts.joined(separator: " | ")

            var args: [String] = [
                "-overwrite_original",
                "-FNumber=\(shQuote(fnum))",
                "-ExposureTime=\(shQuote(shutterClean))",
                "-ISO=\(e.iso)",
                "-FocalLength=\(shQuote(focalClean))",
                "-DateTimeOriginal=\(shQuote(df.string(from: e.createdAt)))",
                "-UserComment=\(shQuote(comment))"
            ]
            if let lat = e.latitude, let lon = e.longitude {
                args.append("-GPSLatitude=\(String(format: "%.6f", abs(lat)))")
                args.append("-GPSLatitudeRef=\(lat >= 0 ? "N" : "S")")
                args.append("-GPSLongitude=\(String(format: "%.6f", abs(lon)))")
                args.append("-GPSLongitudeRef=\(lon >= 0 ? "E" : "W")")
            }
            lines.append("if [ \"${#SORTED[@]}\" -gt \(idx) ]; then")
            lines.append("  echo \"写入 #\(String(format: "%02d", e.frame)) -> ${SORTED[\(idx)]}\"")
            lines.append("  exiftool \(args.joined(separator: " ")) \"${SORTED[\(idx)]}\"")
            lines.append("fi")
        }
        lines.append("")
        lines.append("echo \"完成！已按顺序匹配并写入元数据。\"")
        return lines.joined(separator: "\n")
    }
}
