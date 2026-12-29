import Foundation
import SwiftUI

struct ShutterMilestoneEvent: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let message: String
}

struct StockUsageStat: Identifiable {
    var id: String { stockID }
    let stockID: String
    let title: String
    let code: String
    let category: String
    let count: Int
    let share: Double
    let estimatedRolls: Double
    let color: Color
}

struct FormatUsageStat: Identifiable {
    var id: String { formatRaw }
    let formatRaw: String
    let label: String
    let count: Int
    let share: Double
}

@MainActor
final class StudioProfileStore: ObservableObject {
    nonisolated private static let storageKey = "colorfilm_studio_profile_v1"

    private struct Snapshot: Codable {
        var totalShutterCount: Int = 0
        var totalMeterReadings: Int = 0
        var dailyShotCounts: [String: Int] = [:]
        var stockUsageHistory: [String: Int] = [:]
        var formatUsageHistory: [String: Int] = [:]
        var filmBacks: [String: FilmBack]?
        var photographerName: String = "ColorFilm E"
        var photographerMotto: String = "I love film"
    }

    @Published private(set) var filmBacks: [String: FilmBack]?
    @Published var totalShutterCount: Int = 0
    @Published var totalMeterReadings: Int = 0
    @Published var dailyShotCounts: [String: Int] = [:]
    @Published var stockUsageHistory: [String: Int] = [:]
    @Published var formatUsageHistory: [String: Int] = [:]
    @Published var photographerName: String = "ColorFilm E" { didSet { persist() } }
    @Published var photographerMotto: String = "I love film" { didSet { persist() } }

    @Published var activeEasterEgg: ShutterMilestoneEvent? = nil

    private var isLoading = false

    private static let dayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.calendar = Calendar(identifier: .gregorian)
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        return df
    }()

    init() {
        load()
    }

    nonisolated static func savedPhotographerName() -> String? {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return nil
        }
        let trimmed = snap.photographerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func load() {
        isLoading = true
        defer { isLoading = false }
        guard let data = UserDefaults.standard.data(forKey: Self.storageKey),
              let snap = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return
        }
        totalShutterCount = snap.totalShutterCount
        totalMeterReadings = snap.totalMeterReadings
        dailyShotCounts = snap.dailyShotCounts
        stockUsageHistory = snap.stockUsageHistory
        formatUsageHistory = snap.formatUsageHistory
        filmBacks = snap.filmBacks
        var migratedDefaults = false
        if snap.photographerName == "银盐玩家" {
            photographerName = "ColorFilm E"
            migratedDefaults = true
        } else {
            photographerName = snap.photographerName
        }
        if snap.photographerMotto == "用 81λ 光谱记录每一束光" {
            photographerMotto = "I love film"
            migratedDefaults = true
        } else {
            photographerMotto = snap.photographerMotto
        }
        if migratedDefaults {
            isLoading = false
            persist()
        }
    }

    private func persist() {
        guard !isLoading else { return }
        let snap = Snapshot(
            totalShutterCount: totalShutterCount,
            totalMeterReadings: totalMeterReadings,
            dailyShotCounts: dailyShotCounts,
            stockUsageHistory: stockUsageHistory,
            formatUsageHistory: formatUsageHistory,
            filmBacks: filmBacks,
            photographerName: photographerName,
            photographerMotto: photographerMotto
        )
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    func recordMeterReading() {
        totalMeterReadings += 1
        persist()
    }

    /// Older profiles recorded separate stock and format totals. Only retained camera
    /// shots can be matched to a particular back. Never recount after edits or deletion.
    func restoreFilmBacksIfNeeded(from items: [DarkroomPhotoItem]) {
        guard filmBacks == nil else { return }
        var backs: [String: FilmBack] = [:]
        for photo in items where photo.source == "camera" {
            guard let format = photo.recipe.filmFormat else { continue }
            let key = FilmBack.key(photo.recipe.filmStockID, format)
            backs[key, default: FilmBack()].expose(format)
        }
        filmBacks = backs
        persist()
    }

    func filmBack(_ stock: String, _ format: FilmFormat) -> FilmBack {
        filmBacks?[FilmBack.key(stock, format)] ?? FilmBack()
    }

    func reloadFilm(_ stock: String, _ format: FilmFormat) {
        guard format.rollCapacity != nil else { return }
        filmBacks?[FilmBack.key(stock, format)]?.reload()
        persist()
    }

    func recordShutter(stockID: String, format: FilmFormat) {
        if filmBacks == nil { filmBacks = [:] }
        if let capacity = format.rollCapacity, filmBack(stockID, format).frame == capacity {
            dismissEasterEgg()
        }
        filmBacks?[FilmBack.key(stockID, format), default: FilmBack()].expose(format)
        totalShutterCount += 1
        let dayKey = Self.dayFormatter.string(from: Date())
        dailyShotCounts[dayKey, default: 0] += 1
        stockUsageHistory[stockID, default: 0] += 1
        formatUsageHistory[format.rawValue, default: 0] += 1
        persist()
        guard UserDefaults.standard.object(forKey:"colorfilm_quiet_surprises") as? Bool != false else { return }
        let today = Date()
        let days = Calendar.current.dateComponents([.day], from:dailyShotCounts.keys.compactMap { Self.dayFormatter.date(from:$0) }.min() ?? today, to:today).day ?? 0
        switch totalShutterCount {
        case 1: present("第一张，留给今天", "多年以后，你也许会想起，按下快门那一刻的自己。")
        case 12: present("第十二格", "小小的卷轴转了一圈。下一张，换你站到镜头前吧。")
        case 36: present("多送你一格", "老相机偶尔能拍到第 37 张。把它留给一直替大家拍照的人。")
        case 100, 365, 1000:
            present("第 \(totalShutterCount) 格", days > 0 ? "从第一张到今天，已经过了 \(days) 天。翻回去看看，那天的光还在。" : "今天拍了好多张。哪一张让你忍不住又看了一眼？")
        default: break
        }
    }

    private func present(_ title: String, _ message: String) {
        activeEasterEgg = ShutterMilestoneEvent(title: title, message: message)
    }

    func triggerSecretSpectrum() {
        let ideas = ["拍一件和你同龄的东西。", "找一张藏在门窗里的脸。", "拍下今天最长的一道影子。", "给一件快用完的东西拍张毕业照。"]
        present("这一格，换个玩法", ideas.randomElement() ?? ideas[0])
    }

    func triggerStarTrail() {
        let days = dailyShotCounts.values.filter { $0 > 0 }.count
        let line = days > 0 ? "你在 \(days) 个日子里停下来拍过照。今天，给那位总在镜头后面的人也留一张吧。" :
            "拍一张你每天都会经过的地方。以后最难找回来的，也许正是这个普通的下午。"
        present("给未来的你", line)
    }

    func dismissEasterEgg() {
        activeEasterEgg = nil
    }

    func effectiveShutterCount(darkroomItems: [DarkroomPhotoItem]) -> Int {
        max(totalShutterCount, darkroomItems.lazy.filter { $0.source == "camera" }.count)
    }

    func estimatedRolls(darkroomItems: [DarkroomPhotoItem]) -> Double {
        let stats = mergedFormatStats(darkroomItems: darkroomItems)
        guard !stats.isEmpty else {
            return Double(effectiveShutterCount(darkroomItems: darkroomItems)) / 36.0
        }
        var total = 0.0
        for s in stats {
            guard let capacity = FilmFormat(rawValue: s.formatRaw)?.rollCapacity else { continue }
            total += Double(s.count) / Double(capacity)
        }
        return total
    }

    func mergedStockStats(darkroomItems: [DarkroomPhotoItem]) -> [StockUsageStat] {
        var libraryCounts: [String: Int] = [:]
        for item in darkroomItems where item.source == "camera" {
            libraryCounts[item.recipe.filmStockID, default: 0] += 1
        }
        let allIDs = Set(stockUsageHistory.keys).union(libraryCounts.keys)
        let merged = allIDs.compactMap { id -> (String, Int)? in
            let n = max(stockUsageHistory[id] ?? 0, libraryCounts[id] ?? 0)
            return n > 0 ? (id, n) : nil
        }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
        let total = max(1, merged.reduce(0) { $0 + $1.1 })
        return merged.map { id, count in
            let opt = SpektraFilmOption.find(id)
            let color: Color
            if id.hasPrefix("fuji") { color = BrandColor.teal }
            else if opt.category == .cinema { color = BrandColor.coral }
            else { color = BrandColor.amber }
            return StockUsageStat(
                stockID: id,
                title: opt.title,
                code: opt.code,
                category: opt.category.rawValue,
                count: count,
                share: Double(count) / Double(total),
                estimatedRolls: Double(count) / 36.0,
                color: color
            )
        }
    }

    func mergedFormatStats(darkroomItems: [DarkroomPhotoItem]) -> [FormatUsageStat] {
        var libraryCounts: [String: Int] = [:]
        for item in darkroomItems where item.source == "camera" {
            let key = (item.recipe.filmFormat ?? .f135).rawValue
            libraryCounts[key, default: 0] += 1
        }
        let allKeys = Set(formatUsageHistory.keys).union(libraryCounts.keys)
        let merged = allKeys.compactMap { key -> (String, Int)? in
            let n = max(formatUsageHistory[key] ?? 0, libraryCounts[key] ?? 0)
            return n > 0 ? (key, n) : nil
        }.sorted { $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1 }
        let total = max(1, merged.reduce(0) { $0 + $1.1 })
        return merged.map { key, count in
            FormatUsageStat(
                formatRaw: key,
                label: key,
                count: count,
                share: Double(count) / Double(total)
            )
        }
    }

}
