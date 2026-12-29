import Foundation
#if os(iOS)
import ImageIO
import UIKit
#endif

@MainActor
final class DarkroomLibraryStore: ObservableObject {
    @Published var items: [DarkroomPhotoItem] = []
    @Published var contentRevision: Int = 0
    @Published var customFormulas: [DarkroomFormula] = []
    private let ioQueue = DispatchQueue(label: "com.colorfilme.library.io", qos: .utility)
    #if os(iOS)
    @Published private var thumbCache: [UUID: UIImage] = [:]
    private var thumbOrder: [UUID] = []
    private var loadingThumbIDs: Set<UUID> = []
    private let maxThumbCacheCount = 48
    private var memoryWarningObserver: NSObjectProtocol?
    #endif

    private let fileManager = FileManager.default

    private var rootDir: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("LumaMeter/Darkroom", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private var originalsDir: URL { ensureSubdir("originals") }
    private var developedDir: URL { ensureSubdir("developed") }
    private let counterKey = "lumameter_last_film_frame"
    func reserveFrame() -> Int {
        let next = max(UserDefaults.standard.integer(forKey: counterKey), items.compactMap(\.frameNumber).max() ?? 0) + 1
        UserDefaults.standard.set(next, forKey: counterKey)
        return next
    }

    private var libraryURL: URL { rootDir.appendingPathComponent("library.json") }
    private var formulasURL: URL { rootDir.appendingPathComponent("formulas.json") }

    var allFormulas: [DarkroomFormula] {
        DarkroomFormula.builtIns + customFormulas
    }

    init() {
        load()
        #if os(iOS)
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.thumbCache.removeAll()
                self?.thumbOrder.removeAll()
                SyncBenchImageCache.shared.removeAll()
                Task { await BenchRenderer.shared.clearCache() }
            }
        }
        #endif
    }

    deinit {
        #if os(iOS)
        if let obs = memoryWarningObserver {
            NotificationCenter.default.removeObserver(obs)
        }
        #endif
    }

    private func ensureSubdir(_ name: String) -> URL {
        let dir = rootDir.appendingPathComponent(name, isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    func load() {
        if let data = try? Data(contentsOf: libraryURL),
           let decoded = try? JSONDecoder().decode([DarkroomPhotoItem].self, from: data) {
            items = decoded.enumerated().map { i, item in
                var copy = item
                if copy.frameNumber == nil {
                    copy.frameNumber = decoded.count - i
                    copy.placedByHand = true  // retain the previous table positions
                }
                return copy
            }
        }
        if let data = try? Data(contentsOf: formulasURL),
           let decoded = try? JSONDecoder().decode([DarkroomFormula].self, from: data) {
            customFormulas = decoded
        }
    }

    private func writeLibrary(_ photos: [DarkroomPhotoItem]) throws {
        try JSONEncoder().encode(photos).write(to: libraryURL, options: .atomic)
    }

    private func saveLibrary() {
        let targetURL = libraryURL
        guard let encoded = try? JSONEncoder().encode(items) else { return }
        ioQueue.async {
            try? encoded.write(to: targetURL, options: .atomic)
        }
    }

    /// One stamp shared by camera review, darkroom and light table. Only publish
    /// the change after it has been saved, including any other annotations.
    func togglePick(id: UUID) -> Bool {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return false }
        var updated = items
        updated[index].togglePick()
        do {
            try writeLibrary(updated)
            items = updated
            return true
        } catch {
            return false
        }
    }

    private func saveFormulas() {
        if let data = try? JSONEncoder().encode(customFormulas) {
            try? data.write(to: formulasURL, options: .atomic)
        }
    }

    #if os(iOS)
    @discardableResult
    func addPhoto(
        originalImage: UIImage,
        highlights: Data? = nil,
        developedImage: UIImage,
        recipe: DarkroomRecipe,
        exifSummary: String,
        source: String,
        frameNumber: Int,
        exposedBack: FilmBack? = nil,
        telemetry: MeteringTelemetry? = nil
    ) -> DarkroomPhotoItem {
        let id = UUID()
        let prefix = id.uuidString.prefix(8)
        let origName = "orig_\(prefix).jpg"
        let devName = "dev_\(prefix).jpg"

        if let origData = originalImage.jpegData(compressionQuality: 0.90) {
            try? origData.write(to: originalsDir.appendingPathComponent(origName), options: .atomic)
        }
        if let devData = developedImage.jpegData(compressionQuality: 0.96) {
            try? devData.write(to: developedDir.appendingPathComponent(devName), options: .atomic)
        }

        if let highlights {
            try? highlights.write(to: Self.highlightURL(for: developedDir.appendingPathComponent(devName)), options: .atomic)
        }
        let angle = Double.random(in: -2.2...2.2)
        var item = DarkroomPhotoItem(
            id: id,
            source: source,
            originalFilename: origName,
            developedFilename: devName,
            recipe: recipe,
            exifSummary: exifSummary,
            tableRotation: angle,
            telemetry: telemetry
        )
        item.frameNumber = frameNumber
        item.exposedBack = exposedBack
        item.trimmedPrint = true
        items.insert(item, at: 0)
        cacheThumbnail(Self.makeThumbnail(from: developedImage, maxEdge: 320), for: id)
        saveLibrary()
        return item
    }

    func updatePhoto(id: UUID, developedImage: UIImage, recipe: DarkroomRecipe) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        if let devData = developedImage.jpegData(compressionQuality: 0.96) {
            try? devData.write(to: developedDir.appendingPathComponent(items[idx].developedFilename), options: .atomic)
        }
        items[idx].trimmedPrint = true
        items[idx].recipe = recipe
        cacheThumbnail(Self.makeThumbnail(from: developedImage, maxEdge: 320), for: id)
        contentRevision &+= 1
        SyncBenchImageCache.shared.removeAll()
        Task { await BenchRenderer.shared.clearCache() }
        saveLibrary()
    }

    private func cacheThumbnail(_ image: UIImage, for id: UUID) {
        thumbCache[id] = image
        thumbOrder.removeAll { $0 == id }
        thumbOrder.append(id)
        while thumbOrder.count > maxThumbCacheCount {
            let evicted = thumbOrder.removeFirst()
            thumbCache.removeValue(forKey: evicted)
        }
    }

    func thumbnailImage(for item: DarkroomPhotoItem) -> UIImage? {
        if let cached = thumbCache[item.id] { return cached }
        if loadingThumbIDs.contains(item.id) { return nil }
        loadingThumbIDs.insert(item.id)
        let url = developedDir.appendingPathComponent(item.developedFilename)
        let id = item.id
        Task { @MainActor [weak self] in
            let thumb: UIImage? = await Task.detached(priority: .utility) {
                Self.decodeSubsampledThumbnail(at: url, maxPixelSize: 480)
            }.value
            guard let self = self else { return }
            self.loadingThumbIDs.remove(id)
            if let thumb = thumb {
                self.cacheThumbnail(thumb, for: id)
            }
        }
        return nil
    }

    nonisolated private static func decodeSubsampledThumbnail(at url: URL, maxPixelSize: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    nonisolated private static func makeThumbnail(from image: UIImage, maxEdge: CGFloat) -> UIImage {
        let size = image.size
        let long = max(size.width, size.height)
        guard long > maxEdge, long > 0 else { return image }
        let scale = maxEdge / long
        let target = CGSize(width: max(1, (size.width * scale).rounded()), height: max(1, (size.height * scale).rounded()))
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: target, format: fmt).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    func loadOriginalImage(for item: DarkroomPhotoItem) -> UIImage? {
        let url = originalsDir.appendingPathComponent(item.originalFilename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }

    nonisolated static func highlightURL(for developed: URL) -> URL {
        developed.deletingPathExtension().appendingPathExtension("light.png")
    }

    func developedFile(for item: DarkroomPhotoItem) -> URL {
        developedDir.appendingPathComponent(item.developedFilename)
    }

    func loadDevelopedImage(for item: DarkroomPhotoItem) -> UIImage? {
        let url = developedDir.appendingPathComponent(item.developedFilename)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
    #endif

    func deletePhoto(id: UUID) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let removed = items.remove(at: idx)
        try? fileManager.removeItem(at: originalsDir.appendingPathComponent(removed.originalFilename))
        try? fileManager.removeItem(at: developedDir.appendingPathComponent(removed.developedFilename))
        #if os(iOS)
        try? fileManager.removeItem(at: Self.highlightURL(for: developedFile(for: removed)))
        thumbCache.removeValue(forKey: id)
        thumbOrder.removeAll { $0 == id }
        loadingThumbIDs.remove(id)
        SyncBenchImageCache.shared.removeAll()
        Task { await BenchRenderer.shared.clearCache() }
        #endif
        contentRevision &+= 1
        saveLibrary()
    }

    func updateLightTablePosition(id: UUID, x: Double, y: Double, rotation: Double? = nil) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].placedByHand = true
        items[idx].tableX = min(0.92, max(0.08, x))
        items[idx].tableY = min(0.90, max(0.10, y))
        if let rot = rotation { items[idx].tableRotation = rot }
        saveLibrary()
    }

    func updateAnnotations(id: UUID, note: String?, stamps: [String], customEmoji: String?) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].note = (trimmedNote?.isEmpty == false) ? trimmedNote : nil
        items[idx].stamps = stamps.isEmpty ? nil : stamps
        let trimmedEmoji = customEmoji?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].customEmoji = (trimmedEmoji?.isEmpty == false) ? trimmedEmoji : nil
        saveLibrary()
    }

    func updateJournal(
        id: UUID,
        note: String?,
        mood: String?,
        weather: String?,
        locationName: String?,
        stamps: [String],
        customEmoji: String?
    ) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        let trimmedNote = note?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].note = (trimmedNote?.isEmpty == false) ? trimmedNote : nil
        items[idx].mood = (mood?.isEmpty == false) ? mood : nil
        items[idx].weather = (weather?.isEmpty == false) ? weather : nil
        let trimmedLocation = locationName?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].locationName = (trimmedLocation?.isEmpty == false) ? trimmedLocation : nil
        items[idx].stamps = stamps.isEmpty ? nil : stamps
        let trimmedEmoji = customEmoji?.trimmingCharacters(in: .whitespacesAndNewlines)
        items[idx].customEmoji = (trimmedEmoji?.isEmpty == false) ? trimmedEmoji : nil
        saveLibrary()
    }

    func arrangeLightTable(style: LightTableArrangementStyle) {
        switch style {
        case .neatStrips:
            resetLightTableLayout()
        case .naturalScatter:
            let slots: [(Double, Double, Double)] = [
                (0.28, 0.25, -5.2), (0.72, 0.24, 4.1),
                (0.27, 0.52, 3.6),  (0.73, 0.50, -6.1),
                (0.30, 0.77, -3.4), (0.71, 0.78, 5.8)
            ]
            for i in items.indices {
                let slot = slots[i % slots.count]
                let jx = Double((i * 17) % 7 - 3) * 0.012
                let jy = Double((i * 23) % 7 - 3) * 0.010
                items[i].placedByHand = true
                items[i].tableX = min(0.84, max(0.16, slot.0 + jx))
                items[i].tableY = min(0.84, max(0.16, slot.1 + jy))
                items[i].tableRotation = slot.2
            }
            saveLibrary()
        case .groupByStock:
            items.sort {
                if $0.recipe.filmStockID != $1.recipe.filmStockID {
                    return $0.recipe.filmStockID < $1.recipe.filmStockID
                }
                return $0.createdAt > $1.createdAt
            }
            resetLightTableLayout()
        }
    }

    func resetLightTableLayout() {
        for i in items.indices {
            items[i].placedByHand = false
            items[i].tableX = 0.5
            items[i].tableY = 0.5
            items[i].tableRotation = 0
        }
        saveLibrary()
    }

    func saveCustomFormula(name: String, recipe: DarkroomRecipe) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let stock = SpektraFilmOption.find(recipe.filmStockID)
        let formula = DarkroomFormula(
            id: UUID(),
            name: trimmed,
            subtitle: "\(stock.code) · \(recipe.effectiveFormatLabel) · 自定义",
            isBuiltIn: false,
            recipe: recipe
        )
        customFormulas.insert(formula, at: 0)
        saveFormulas()
    }

    func deleteCustomFormula(id: UUID) {
        customFormulas.removeAll { $0.id == id }
        saveFormulas()
    }
}
