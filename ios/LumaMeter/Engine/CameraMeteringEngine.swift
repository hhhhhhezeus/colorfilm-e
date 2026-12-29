import Foundation
import AVFoundation
import CoreMedia
import CoreImage
import CoreGraphics
#if os(iOS)
import UIKit
#endif

enum CameraFlashMode: String, CaseIterable, Identifiable {
    case off
    case auto
    case on

    var id: String { rawValue }

    var title: String {
        switch self {
        case .off: return "关闭"
        case .auto: return "自动"
        case .on: return "开启"
        }
    }

    var iconName: String {
        switch self {
        case .off: return "bolt.slash"
        case .auto: return "bolt.badge.a"
        case .on: return "bolt.fill"
        }
    }

    var next: CameraFlashMode {
        switch self {
        case .off: return .auto
        case .auto: return .on
        case .on: return .off
        }
    }

    #if os(iOS)
    var avFlashMode: AVCaptureDevice.FlashMode {
        switch self {
        case .off: return .off
        case .auto: return .auto
        case .on: return .on
        }
    }
    #endif
}

/// Real-time hardware AVFoundation light metering, color temperature, histogram,
/// dual-point Zone A/B EV sampling, and Zebra / False Color overlay processor.
final class CameraMeteringEngine: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var hasFirstVideoFrame = false
    @Published private(set) var portraitVideoAspect: CGFloat = 0.75
    @Published var isUsingSimulatorFallback = false
    @Published var authorizationDenied = false
    @Published var cameraErrorMessage: String? = nil

    @Published private(set) var activeLens: RearLens = .wide
    @Published private(set) var availableLenses: [RearLens] = [.wide]
    @Published private(set) var isChangingLens = false
    @Published private(set) var isCapturingPhoto = false
    @Published var flashMode: CameraFlashMode = .off
    @Published private(set) var isFlashAvailable: Bool = false
    @Published var lensError: String?
    @Published var isLensSmudgeSuspected = false
    @Published var lensJustCleaned = false

    @Published var measuredEV100: Double = 12.5
    @Published var spotEV100: Double = 12.5
    @Published var spotAEV100: Double? = nil
    @Published var spotBEV100: Double? = nil
    @Published var kelvin: Int = 5500
    @Published var tintLabel: String = "0"
    @Published var histogram: [Float] = Array(repeating: 0.08, count: 64)
    @Published var overlayImage: CGImage? = nil

    // Split AF / AE reticle state
    @Published var focusPoint: NormalizedSpot? = nil
    @Published var exposurePoint: NormalizedSpot? = nil
    @Published var isFocusExposureSplit: Bool = false

    // Hardware custom shutter / ISO / WB exposure lock state
    @Published private(set) var isManualHardwareExposure: Bool = false
    @Published private(set) var appliedHardwareShutterLabel: String? = nil
    @Published private(set) var appliedHardwareISO: Int? = nil
    @Published private(set) var isManualWhiteBalance: Bool = false
    @Published private(set) var manualKelvin: Int = 5500
    @Published private(set) var supportsManualExposure = false
    @Published private(set) var isManualShutter: Bool = false
    @Published private(set) var isManualISO: Bool = false
    @Published private(set) var liveShutterSeconds: Double = 1.0 / 125.0
    @Published private(set) var liveISO: Int = 100
    @Published private(set) var liveAperture: Double = 1.78
    @Published private(set) var minHardwareISO: Double = 32
    @Published private(set) var maxHardwareISO: Double = 3200
    @Published private(set) var minHardwareShutter: Double = 1.0 / 8000.0
    @Published private(set) var maxHardwareShutter: Double = 0.5
    @Published private(set) var optics = LensFocalLengths()
    @Published private(set) var supportsVariableAperture = false
    @Published private(set) var apertureStops: [Float] = []
    @Published private(set) var selectedAperture: Float?

    func focalLabel(for lens: RearLens) -> String { optics.focalLabel(lens) }

    // UI writes on the main thread. Each video frame sees one consistent snapshot.
    private struct MeterInput {
        var meteringMode: MeteringMode = .matrix
        var overlayMode: VisualOverlayMode = .none
        var calibrationOffsetEV: Double = 0.0
        var isPixelAnalysisEnabled: Bool = true
        var spotPos: NormalizedSpot = NormalizedSpot(x: 0.5, y: 0.5)
        var spotA: NormalizedSpot? = nil
        var spotB: NormalizedSpot? = nil
        var gate = CGSize(width: 1, height: 1)
        var warming = false
    }
    private var input = MeterInput()
    private var previousWindow: MeterWindow?
    private var previousCamera: String?
    private var previousSpot: NormalizedSpot?
    private var previewRotation = 90
    var finderRotation: Int { pixelBufferLock.withLock { previewRotation } }

    // The session starts immediately. Avoid driving invisible controls and histograms during launch.
    func setWarmingUp(_ warming: Bool) {
        pixelBufferLock.withLock { input.warming = warming }
    }

    func setMeterGate(_ fraction: CGSize) {
        pixelBufferLock.withLock { input.gate = fraction }
    }

    var meteringMode: MeteringMode {
        get { pixelBufferLock.withLock { input.meteringMode } }
        set { pixelBufferLock.withLock { input.meteringMode = newValue } }
    }
    var overlayMode: VisualOverlayMode {
        get { pixelBufferLock.withLock { input.overlayMode } }
        set { pixelBufferLock.withLock { input.overlayMode = newValue } }
    }
    var calibrationOffsetEV: Double {
        get { pixelBufferLock.withLock { input.calibrationOffsetEV } }
        set { pixelBufferLock.withLock { input.calibrationOffsetEV = newValue } }
    }
    var isPixelAnalysisEnabled: Bool {
        get { pixelBufferLock.withLock { input.isPixelAnalysisEnabled } }
        set { pixelBufferLock.withLock { input.isPixelAnalysisEnabled = newValue } }
    }
    var spotPos: NormalizedSpot {
        get { pixelBufferLock.withLock { input.spotPos } }
        set { pixelBufferLock.withLock { input.spotPos = newValue } }
    }
    var spotA: NormalizedSpot? {
        get { pixelBufferLock.withLock { input.spotA } }
        set { pixelBufferLock.withLock { input.spotA = newValue } }
    }
    var spotB: NormalizedSpot? {
        get { pixelBufferLock.withLock { input.spotB } }
        set { pixelBufferLock.withLock { input.spotB = newValue } }
    }

    // Confined to sessionQueue. An f-stop belongs to one physical lens.
    private var manualAperture: Float?
    private var manualTargetShutter: Double? = nil
    private var manualTargetISO: Int? = nil
    private var requestedExposureBias: Double = 0.0
    private var smoothedEV100: Double? = nil
    private var lastMeteringMode: MeteringMode = .matrix
    private var manualTargetKelvin: Int? = nil
    private var currentRotationAngle: CGFloat = 90

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private var activePhotoDelegates: [UUID: PhotoCaptureDelegate] = [:]
    private let sessionQueue = DispatchQueue(label: "com.lumameter.session", qos: .userInitiated)
    private let videoQueue = DispatchQueue(label: "com.lumameter.video", qos: .userInteractive)
    // Session mutations belong to sessionQueue. Read each frame's actual
    // device from its input port, including during a physical lens change.
    private var captureDevice: AVCaptureDevice?
    private var exposureLocked = false
    private var manualShutterPinned = false
    private var manualISOPinned = false
    private let videoOutput = AVCaptureVideoDataOutput()
    private var sessionObservers: [NSObjectProtocol] = []
    private var lastAnalysisTime: CFTimeInterval = 0
    private var lastSmudgeCheckTime: CFTimeInterval = 0
    private var smudgeHits: Int = 0
    private var smudgeCooldownUntil: CFTimeInterval = 0
    private var smudgeAlertShown: Bool = false
    private let pixelBufferLock = NSLock()
    private var lastPixelBuffer: CVPixelBuffer?
    private var previewAspect = 0.0

    func dismissLensSmudgeAlert() {
        pixelBufferLock.withLock {
            smudgeCooldownUntil = CACurrentMediaTime() + 60.0
            smudgeHits = 0
            smudgeAlertShown = false
        }
        isLensSmudgeSuspected = false
        lensJustCleaned = false
    }

    func setPreviewSize(_ size: CGSize) {
        pixelBufferLock.lock()
        previewAspect = size.width / max(1, size.height)
        pixelBufferLock.unlock()
    }

    private func evaluateLensSmudgeIfNeeded(
        pixelBuffer: CVPixelBuffer,
        device: AVCaptureDevice,
        hardwareEV100: Double,
        now: CFTimeInterval
    ) {
        guard now - lastSmudgeCheckTime >= 0.80 else { return }
        lastSmudgeCheckTime = now

        let enabled = UserDefaults.standard.object(forKey: "colorfilm_lens_smudge_tip") as? Bool ?? true
        let cooldown = pixelBufferLock.withLock { smudgeCooldownUntil }

        guard enabled,
              now >= cooldown,
              !device.isAdjustingFocus,
              !device.isAdjustingExposure,
              hardwareEV100 >= 4.2,
              !isChangingLens,
              !isCapturingPhoto else {
            let wasShown = pixelBufferLock.withLock { smudgeAlertShown }
            if !enabled && wasShown {
                pixelBufferLock.withLock { smudgeAlertShown = false; smudgeHits = 0 }
                DispatchQueue.main.async { self.isLensSmudgeSuspected = false }
            }
            return
        }

        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }

        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        guard width >= 64, height >= 64, bytesPerRow >= width * 4 else { return }

        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)
        let cols = 36
        let rows = 27
        var lumas = [Float](repeating: 0, count: cols * rows)
        var hist = [Int](repeating: 0, count: 64)

        let startX = Int(Double(width) * 0.10)
        let endX = Int(Double(width) * 0.90)
        let startY = Int(Double(height) * 0.10)
        let endY = Int(Double(height) * 0.90)
        let spanX = max(1, endX - startX)
        let spanY = max(1, endY - startY)

        for r in 0..<rows {
            let y = startY + (r * spanY) / max(1, rows - 1)
            let rowPtr = ptr.advanced(by: y * bytesPerRow)
            for c in 0..<cols {
                let x = startX + (c * spanX) / max(1, cols - 1)
                let b = Float(rowPtr[x * 4])
                let g = Float(rowPtr[x * 4 + 1])
                let rd = Float(rowPtr[x * 4 + 2])
                let yVal = (0.2126 * rd + 0.7152 * g + 0.0722 * b) / 255.0
                lumas[r * cols + c] = yVal
                let bin = min(63, max(0, Int(yVal * 64.0)))
                hist[bin] += 1
            }
        }

        let total = cols * rows
        func percentile(_ frac: Double) -> Float {
            let target = Int(Double(total) * frac)
            var acc = 0
            for i in 0..<64 {
                acc += hist[i]
                if acc >= target { return (Float(i) + 0.5) / 64.0 }
            }
            return 1.0
        }

        let p10 = percentile(0.10)
        let p90 = percentile(0.90)
        let p95 = percentile(0.95)

        var gradSum: Float = 0
        var strongEdges = 0
        var gradCount = 0
        for r in 0..<(rows - 1) {
            for c in 0..<(cols - 1) {
                let cur = lumas[r * cols + c]
                let gx = abs(lumas[r * cols + c + 1] - cur)
                let gy = abs(lumas[(r + 1) * cols + c] - cur)
                let mag = gx + gy
                gradSum += mag
                if mag > 0.065 { strongEdges += 1 }
                gradCount += 1
            }
        }

        let edgeEnergy = gradCount > 0 ? gradSum / Float(gradCount) : 1.0
        let strongEdgeRatio = gradCount > 0 ? Float(strongEdges) / Float(gradCount) : 1.0

        // Veiling glare / smudge optical signature:
        // bright highlight present + lifted shadow floor + smeared low-energy interior gradients
        let suspected = (p95 >= 0.68) && (p10 >= 0.15) && ((p95 - p10) >= 0.20) &&
                        ((p90 - p10) <= 0.56) && (edgeEnergy < 0.024) && (strongEdgeRatio < 0.055)

        var showAlert: Bool? = nil
        var showCleaned = false
        pixelBufferLock.withLock {
            smudgeHits = suspected ? min(5, smudgeHits + 1) : max(0, smudgeHits - 2)
            if smudgeHits >= 3 && !smudgeAlertShown {
                smudgeAlertShown = true
                showAlert = true
            } else if smudgeHits == 0 && smudgeAlertShown {
                smudgeAlertShown = false
                showAlert = false
                showCleaned = true
            }
        }

        if let showAlert {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.isLensSmudgeSuspected = showAlert
                if showCleaned {
                    self.lensJustCleaned = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
                        self?.lensJustCleaned = false
                    }
                }
            }
        }
    }
    private var simTimer: Timer?
    private var simPhase: Double = 0
    private lazy var ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private static let srgbLUT: [Double] = (0..<256).map { i in
        let c = Double(i) / 255.0
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    override init() {
        super.init()
        registerSessionObservers()
    }

    deinit {
        sessionObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    private func registerSessionObservers() {
        let nc = NotificationCenter.default
        sessionObservers.append(
            nc.addObserver(forName: .AVCaptureSessionDidStartRunning, object: session, queue: .main) { [weak self] _ in
                self?.isSessionRunning = true
                self?.cameraErrorMessage = nil
            }
        )
        sessionObservers.append(
            nc.addObserver(forName: .AVCaptureSessionDidStopRunning, object: session, queue: .main) { [weak self] _ in
                self?.isSessionRunning = false
                self?.hasFirstVideoFrame = false
            }
        )
        sessionObservers.append(
            nc.addObserver(forName: .AVCaptureSessionWasInterrupted, object: session, queue: .main) { [weak self] _ in
                self?.isSessionRunning = false
            }
        )
        sessionObservers.append(
            nc.addObserver(forName: .AVCaptureSessionInterruptionEnded, object: session, queue: .main) { [weak self] _ in
                guard let self = self else { return }
                self.sessionQueue.async { [weak self] in
                    guard let self = self, !self.session.isRunning else { return }
                    self.session.startRunning()
                }
            }
        )
        sessionObservers.append(
            nc.addObserver(forName: .AVCaptureSessionRuntimeError, object: session, queue: .main) { [weak self] note in
                guard let self = self else { return }
                let err = (note.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription ?? "相机会话运行异常"
                self.cameraErrorMessage = err
                self.isSessionRunning = false
                self.sessionQueue.async { [weak self] in
                    guard let self = self, !self.session.isRunning else { return }
                    self.session.startRunning()
                }
            }
        )
    }

    func start() {
        #if targetEnvironment(simulator)
        startSimulatorFallback()
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            authorizationDenied = false
            cameraErrorMessage = nil
            configureAndStartSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.authorizationDenied = false
                        self?.cameraErrorMessage = nil
                        self?.configureAndStartSession()
                    } else {
                        self?.authorizationDenied = true
                    }
                }
            }
        default:
            authorizationDenied = true
        }
        #endif
    }

    func stop() {
        simTimer?.invalidate()
        simTimer = nil
        pixelBufferLock.lock()
        lastPixelBuffer = nil
        pixelBufferLock.unlock()
        sessionQueue.async { [weak self] in
            guard let self = self, self.session.isRunning else { return }
            self.session.stopRunning()
            DispatchQueue.main.async { [weak self] in
                self?.isSessionRunning = false
                self?.hasFirstVideoFrame = false
                self?.overlayImage = nil
            }
        }
    }

    private func configureOrientation() {
        for connection in [videoOutput.connection(with: .video), photoOutput.connection(with: .video)] {
            if let connection, connection.isVideoRotationAngleSupported(currentRotationAngle) {
                connection.videoRotationAngle = currentRotationAngle
            }
        }
    }

    func setVideoRotationAngle(_ angle: CGFloat) {
        sessionQueue.async { [weak self] in
            guard let self, angle != self.currentRotationAngle else { return }
            self.currentRotationAngle = angle
            self.pixelBufferLock.withLock {
                self.previewRotation = Int(angle.rounded())
                self.lastPixelBuffer = nil
            }
            self.configureOrientation()
        }
    }

    private static func equivalentMM(_ device: AVCaptureDevice) -> Double? {
        let format = device.activeFormat
        var nominal = 0.0
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) { nominal = Double(device.nominalFocalLengthIn35mmFilm) }
        #endif
        let dimensions = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
        let corrected = device.isGeometricDistortionCorrectionEnabled ? format.geometricDistortionCorrectedVideoFieldOfView : 0
        let fov = corrected > 0 && corrected < 179 ? corrected : format.videoFieldOfView
        return LensFocalLengths.calibrated(nominal: nominal, horizontalFOV: Double(fov),
            aspect: Double(dimensions.width) / max(1, Double(dimensions.height)))
    }

    private func discoverOptics(main: AVCaptureDevice) {
        let ultra = AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
        let tele = AVCaptureDevice.default(.builtInTelephotoCamera, for: .video, position: .back)
        let wide = Self.equivalentMM(main) ?? 26
        let profile = LensFocalLengths(wide: wide, ultraWide: ultra.map { Self.equivalentMM($0) ?? wide / 2 },
                                       telephoto: tele.flatMap(Self.equivalentMM))
        let lenses = profile.available(wideLimit: Double(main.maxAvailableVideoZoomFactor))
        DispatchQueue.main.async {
            self.optics = profile
            self.availableLenses = lenses
            self.activeLens = .wide
        }
    }

    // A fixed lens has one reported stop. On a variable lens validate the actual
    // exposure mode, since auto ISO + auto duration is not universal.
    private func apertureOptions(_ device: AVCaptureDevice) -> (variable: Bool, stops: [Float]) {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            let format = device.activeFormat
            let stops = HardwareAperture.stops(minimum: format.minLensAperture,
                maximum: format.maxLensAperture, recommended: format.recommendedLensApertureStops)
            guard stops.count > 1 else { return (false, []) }
            guard device.isExposureModeSupported(.custom) else { return (true, []) }
            let duration = exposureLocked || manualShutterPinned ? AVCaptureDevice.currentExposureDuration : AVCaptureDevice.autoExposureDuration
            let iso = exposureLocked || manualISOPinned ? AVCaptureDevice.currentISO : AVCaptureDevice.autoISO
            return (true, stops.filter { stop in
                format.supportsExposureModeCustom(lensAperture: stop, duration: duration, iso: iso)
                    || (manualTargetShutter != nil && format.supportsExposureModeCustom(lensAperture: stop,
                        duration: AVCaptureDevice.currentExposureDuration, iso: AVCaptureDevice.currentISO))
            })
        }
        #endif
        return (false, [])
    }

    private func publishAperture(_ device: AVCaptureDevice) {
        let options = apertureOptions(device)
        let selected = manualAperture
        DispatchQueue.main.async {
            if self.apertureStops != options.stops { self.apertureStops = options.stops }
            if self.supportsVariableAperture != options.variable { self.supportsVariableAperture = options.variable }
            if self.selectedAperture != selected { self.selectedAperture = selected }
        }
    }

    @MainActor func setAperture(_ stop: Float?) {
        guard !isChangingLens, !isCapturingPhoto, isSessionRunning else { return }
        enqueueAperture(stop)
    }

    private func enqueueAperture(_ stop: Float?) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice else { return }
            if let stop, !self.apertureOptions(device).stops.contains(stop) { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.manualAperture = stop
                self.applyLock(to: device)
            } catch {
                DispatchQueue.main.async { self.lensError = "光圈调节失败，请重试" }
            }
        }
    }

    private func publishDeviceCapabilities(_ device: AVCaptureDevice) {
        publishAperture(device)
        let custom = device.isExposureModeSupported(.custom)
        let ap = Double(device.lensAperture)
        let minI = Double(device.activeFormat.minISO)
        let maxI = Double(device.activeFormat.maxISO)
        let minS = max(1e-6, CMTimeGetSeconds(device.activeFormat.minExposureDuration))
        let maxS = max(minS, CMTimeGetSeconds(device.activeFormat.maxExposureDuration))
        let hasFlash = device.hasFlash && device.isFlashAvailable
        DispatchQueue.main.async {
            self.liveAperture = ap
            self.supportsManualExposure = custom
            self.minHardwareISO = minI
            self.maxHardwareISO = maxI
            self.minHardwareShutter = minS
            self.maxHardwareShutter = maxS
            self.isFlashAvailable = hasFlash
        }
    }

    private func configureLens(_ device: AVCaptureDevice, zoom: CGFloat) throws {
        try device.lockForConfiguration()
        defer { device.unlockForConfiguration() }
        guard zoom >= device.minAvailableVideoZoomFactor, zoom <= device.maxAvailableVideoZoomFactor
        else { throw LensError.unsupported }
        if captureDevice?.uniqueID != device.uniqueID { manualAperture = nil }
        device.videoZoomFactor = zoom
        applyLock(to: device)
    }

    private enum LensError: Error { case unsupported, connection }

    @MainActor
    func selectLens(_ lens: RearLens) {
        guard !isChangingLens, !isCapturingPhoto, lens != activeLens,
              availableLenses.contains(lens), isSessionRunning else { return }
        lensError = nil
        isChangingLens = true
        enqueueLensChange(lens)
    }

    private func enqueueLensChange(_ lens: RearLens) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            do {
                try self.switchInput(to: lens)
                DispatchQueue.main.async {
                    self.activeLens = lens
                    self.overlayImage = nil
                    self.isChangingLens = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.isChangingLens = false
                    self.lensError = "暂时无法切换到" + lens.description + "，请重试"
                }
            }
        }
    }

    private func switchInput(to lens: RearLens) throws {
        guard session.isRunning, activePhotoDelegates.isEmpty,
              let old = session.inputs.first as? AVCaptureDeviceInput else { throw LensError.connection }
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case .ultraWide: type = .builtInUltraWideCamera
        case .telephoto: type = .builtInTelephotoCamera
        default: type = .builtInWideAngleCamera
        }
        if old.device.deviceType == type {
            try configureLens(old.device, zoom: lens.deviceZoom)
            return
        }
        guard let device = AVCaptureDevice.default(type, for: .video, position: .back) else {
            throw LensError.unsupported
        }
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        session.removeInput(old)
        do {
            guard session.canAddInput(input) else { throw LensError.connection }
            session.addInput(input)
            guard videoOutput.connection(with: .video) != nil, photoOutput.connection(with: .video) != nil
            else { throw LensError.connection }
            try configureLens(device, zoom: lens.deviceZoom)
            captureDevice = device
            configureOrientation()
            session.commitConfiguration()
            publishDeviceCapabilities(device)
            pixelBufferLock.lock()
            lastPixelBuffer = nil
            pixelBufferLock.unlock()
        } catch {
            if session.inputs.contains(input) { session.removeInput(input) }
            if session.canAddInput(old) {
                session.addInput(old)
                configureOrientation()
            } else {
                captureDevice = nil
                DispatchQueue.main.async { self.cameraErrorMessage = "相机连接中断，请重新启动取景" }
            }
            session.commitConfiguration()
            throw error
        }
    }

    private func applyLock(to device: AVCaptureDevice) {
        defer { publishAperture(device) }
        var requestedTime: CMTime?
        var requestedISO: Float?
        if let targetD = manualTargetShutter, let targetI = manualTargetISO,
           device.isExposureModeSupported(.custom) {
            let minD = CMTimeGetSeconds(device.activeFormat.minExposureDuration)
            let maxD = CMTimeGetSeconds(device.activeFormat.maxExposureDuration)
            let clamped = ExposureCalculator.clampHardwareExposure(
                targetShutter: targetD,
                targetISO: targetI,
                minDuration: minD,
                maxDuration: maxD,
                minISO: Double(device.activeFormat.minISO),
                maxISO: Double(device.activeFormat.maxISO)
            )
            let proposedTime = CMTime(seconds: clamped.duration, preferredTimescale: 1_000_000_000)
            let time = min(device.activeFormat.maxExposureDuration, max(device.activeFormat.minExposureDuration, proposedTime))
            requestedTime = time
            requestedISO = Float(clamped.iso)
        }
        var applied = false
        var shutterHeld = requestedTime != nil
        var isoHeld = requestedISO != nil
        #if compiler(>=6.4)
        if #available(iOS 27.0, *), device.isExposureModeSupported(.custom),
           manualAperture != nil || requestedTime != nil {
            let format = device.activeFormat
            let fixedDuration = requestedTime ?? AVCaptureDevice.currentExposureDuration
            let fixedISO = requestedISO ?? AVCaptureDevice.currentISO
            let lockTime = exposureLocked || manualShutterPinned
            let lockISO = exposureLocked || manualISOPinned
            let duration = lockTime ? fixedDuration : AVCaptureDevice.autoExposureDuration
            let iso = lockISO ? fixedISO : AVCaptureDevice.autoISO
            let aperture = manualAperture ?? AVCaptureDevice.autoLensAperture
            // Prefer genuine shutter/ISO priority. If a format requires both to
            // be held, publish both actual values instead of labelling one AUTO.
            if format.supportsExposureModeCustom(lensAperture: aperture, duration: duration, iso: iso) {
                device.setExposureModeCustom(lensAperture: aperture, duration: duration, iso: iso, completionHandler: nil)
                shutterHeld = lockTime && requestedTime != nil
                isoHeld = lockISO && requestedISO != nil
                applied = true
            } else if requestedTime != nil,
                      format.supportsExposureModeCustom(lensAperture: aperture, duration: fixedDuration, iso: fixedISO) {
                device.setExposureModeCustom(lensAperture: aperture, duration: fixedDuration, iso: fixedISO, completionHandler: nil)
                applied = true
            } else if manualAperture != nil {
                manualAperture = nil
                DispatchQueue.main.async { self.lensError = "当前镜头不支持该光圈组合，已恢复默认光圈。" }
            }
        }
        #endif
        if !applied, let time = requestedTime, let iso = requestedISO {
            device.setExposureModeCustom(duration: time, iso: iso, completionHandler: nil)
        } else if !applied {
            let exposure: AVCaptureDevice.ExposureMode = exposureLocked ? .locked : .continuousAutoExposure
            if device.isExposureModeSupported(exposure) { device.exposureMode = exposure }
            if exposure == .continuousAutoExposure {
                let minBias = Double(device.minExposureTargetBias)
                let maxBias = Double(device.maxExposureTargetBias)
                let clamped = Float(max(minBias, min(maxBias, requestedExposureBias)))
                device.setExposureTargetBias(clamped, completionHandler: nil)
            }
        }
        let shutter = shutterHeld ? requestedTime.map { ExposureCalculator.formatSeconds(CMTimeGetSeconds($0)) } : nil
        let sensitivity = isoHeld ? requestedISO.map { Int($0.rounded()) } : nil
        let pinnedTime = manualShutterPinned && shutter != nil
        let pinnedISO = manualISOPinned && sensitivity != nil
        DispatchQueue.main.async {
            self.isManualHardwareExposure = shutter != nil || sensitivity != nil
            self.isManualShutter = pinnedTime
            self.isManualISO = pinnedISO
            self.appliedHardwareShutterLabel = shutter
            self.appliedHardwareISO = sensitivity
        }

        if let targetK = manualTargetKelvin, device.isWhiteBalanceModeSupported(.locked) {
            let tt = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: Float(targetK), tint: 0)
            var gains = device.deviceWhiteBalanceGains(for: tt)
            let maxGain = max(1.0, device.maxWhiteBalanceGain)
            gains.redGain = min(max(gains.redGain, 1.0), maxGain)
            gains.greenGain = min(max(gains.greenGain, 1.0), maxGain)
            gains.blueGain = min(max(gains.blueGain, 1.0), maxGain)
            device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
            DispatchQueue.main.async {
                self.isManualWhiteBalance = true
                self.manualKelvin = targetK
            }
        } else {
            let whiteBalance: AVCaptureDevice.WhiteBalanceMode = exposureLocked ? .locked : .continuousAutoWhiteBalance
            if device.isWhiteBalanceModeSupported(whiteBalance) { device.whiteBalanceMode = whiteBalance }
        }
    }

    func setManualWhiteBalance(kelvin: Int?) {
        let clampedK = kelvin.map { max(2500, min(8500, $0)) }
        DispatchQueue.main.async {
            if let k = clampedK {
                self.isManualWhiteBalance = true
                self.manualKelvin = k
            } else {
                self.isManualWhiteBalance = false
            }
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.manualTargetKelvin = clampedK
            guard let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.applyLock(to: device)
            } catch {}
        }
    }

    func setManualShutter(_ seconds: Double?) {
        if let seconds, !seconds.isFinite || seconds <= 0 { return }
        changeExposure(shutter: seconds, iso: nil, choosingShutter: true)
    }

    func setManualISO(_ iso: Int?) {
        if let iso, iso < 1 { return }
        changeExposure(shutter: nil, iso: iso, choosingShutter: false)
    }

    private func changeExposure(shutter: Double?, iso: Int?, choosingShutter: Bool) {
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice, device.isExposureModeSupported(.custom),
                  self.activePhotoDelegates.isEmpty else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if choosingShutter {
                    self.manualShutterPinned = shutter != nil
                    self.manualTargetShutter = shutter
                } else {
                    self.manualISOPinned = iso != nil
                    self.manualTargetISO = iso
                }
                // When priority mode is unavailable a single AUTO tap must
                // release the linked pair, not silently pin the current value.
                if shutter == nil && iso == nil && (self.manualShutterPinned || self.manualISOPinned) {
                    var canReleaseOne = false
                    #if compiler(>=6.4)
                    if #available(iOS 27.0, *) {
                        canReleaseOne = device.activeFormat.supportsExposureModeCustom(
                            lensAperture: self.manualAperture ?? AVCaptureDevice.autoLensAperture,
                            duration: self.manualShutterPinned ? AVCaptureDevice.currentExposureDuration : AVCaptureDevice.autoExposureDuration,
                            iso: self.manualISOPinned ? AVCaptureDevice.currentISO : AVCaptureDevice.autoISO)
                    }
                    #endif
                    if !canReleaseOne {
                        self.manualShutterPinned = false
                        self.manualISOPinned = false
                    }
                }
                if self.manualShutterPinned || self.manualISOPinned {
                    if !self.manualShutterPinned { self.manualTargetShutter = max(1e-6, CMTimeGetSeconds(device.exposureDuration)) }
                    if !self.manualISOPinned { self.manualTargetISO = max(1, Int(device.iso.rounded())) }
                    self.exposureLocked = false
                } else {
                    self.manualTargetShutter = nil
                    self.manualTargetISO = nil
                }
                self.applyLock(to: device)
            } catch {
                DispatchQueue.main.async { self.lensError = "当前未能调节曝光，请重试。" }
            }
        }
    }

    func clearAllManualControls() {
        DispatchQueue.main.async {
            self.isManualHardwareExposure = false
            self.appliedHardwareShutterLabel = nil
            self.appliedHardwareISO = nil
            self.isManualShutter = false
            self.isManualISO = false
            self.isManualWhiteBalance = false
        }
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.manualShutterPinned = false
            self.manualISOPinned = false
            self.manualTargetShutter = nil
            self.manualTargetISO = nil
            self.manualTargetKelvin = nil
            self.manualAperture = nil
            guard let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.applyLock(to: device)
            } catch {}
        }
    }

    func applyHardwareManualExposure(shutterSeconds: Double, iso: Int) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.manualShutterPinned = true
            self.manualISOPinned = true
            self.manualTargetShutter = shutterSeconds
            self.manualTargetISO = iso
            self.exposureLocked = false
            guard let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.applyLock(to: device)
            } catch {
                // Keep UI clear if hardware rejects custom exposure
            }
        }
    }

    func clearHardwareManualExposure() {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.manualShutterPinned = false
            self.manualISOPinned = false
            self.manualTargetShutter = nil
            self.manualTargetISO = nil
            DispatchQueue.main.async {
                self.isManualHardwareExposure = false
                self.appliedHardwareShutterLabel = nil
                self.appliedHardwareISO = nil
                self.isManualShutter = false
                self.isManualISO = false
            }
            guard let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.applyLock(to: device)
            } catch {}
        }
    }

    private func currentPreviewAspectAndSensorAspect() -> (preview: Double, sensor: Double, rotation: Int) {
        pixelBufferLock.lock()
        let preview = previewAspect
        let rotation = previewRotation
        let buf = lastPixelBuffer
        pixelBufferLock.unlock()
        let sensor: Double
        if let buf {
            sensor = Double(CVPixelBufferGetWidth(buf)) / max(1.0, Double(CVPixelBufferGetHeight(buf)))
        } else {
            sensor = rotation % 180 == 0 ? 4.0 / 3.0 : 0.75
        }
        return (preview > 0 ? preview : sensor, sensor, rotation)
    }

    // AF/AE reticles are expressed in the exposed rectangle, excluding the shaded surround.
    func setFocusAndExposure(at point: NormalizedSpot, gateAspect: Double) {
        DispatchQueue.main.async {
            self.focusPoint = point
            self.exposurePoint = point
            self.isFocusExposureSplit = false
        }
        let aspects = currentPreviewAspectAndSensorAspect()
        let poi = point.devicePointOfInterest(previewAspect: gateAspect, sensorAspect: aspects.sensor, rotationAngle: aspects.rotation)
        let cgPOI = CGPoint(x: poi.x, y: poi.y)
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.autoFocus) {
                    device.focusPointOfInterest = cgPOI
                    device.focusMode = .autoFocus
                }
                if self.manualTargetShutter == nil && !self.exposureLocked &&
                    device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = cgPOI
                    if self.manualAperture != nil { self.applyLock(to: device) }
                    else { device.exposureMode = .continuousAutoExposure }
                }
            } catch {}
        }
    }

    func setFocusOnly(at point: NormalizedSpot, gateAspect: Double) {
        DispatchQueue.main.async {
            self.focusPoint = point
            if self.exposurePoint == nil {
                self.exposurePoint = NormalizedSpot(x: min(0.86, point.x + 0.14), y: point.y)
            }
            self.isFocusExposureSplit = true
        }
        let aspects = currentPreviewAspectAndSensorAspect()
        let poi = point.devicePointOfInterest(previewAspect: gateAspect, sensorAspect: aspects.sensor, rotationAngle: aspects.rotation)
        let cgPOI = CGPoint(x: poi.x, y: poi.y)
        sessionQueue.async { [weak self] in
            guard let device = self?.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.autoFocus) {
                    device.focusPointOfInterest = cgPOI
                    device.focusMode = .autoFocus
                }
            } catch {}
        }
    }

    func setExposureOnly(at point: NormalizedSpot, gateAspect: Double) {
        DispatchQueue.main.async {
            self.exposurePoint = point
            if self.focusPoint == nil {
                self.focusPoint = NormalizedSpot(x: max(0.14, point.x - 0.14), y: point.y)
            }
            self.isFocusExposureSplit = true
        }
        let aspects = currentPreviewAspectAndSensorAspect()
        let poi = point.devicePointOfInterest(previewAspect: gateAspect, sensorAspect: aspects.sensor, rotationAngle: aspects.rotation)
        let cgPOI = CGPoint(x: poi.x, y: poi.y)
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice else { return }
            guard self.manualTargetShutter == nil && !self.exposureLocked else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = cgPOI
                    if self.manualAperture != nil { self.applyLock(to: device) }
                    else { device.exposureMode = .continuousAutoExposure }
                }
            } catch {}
        }
    }

    func resetFocusAndExposure() {
        DispatchQueue.main.async {
            self.focusPoint = nil
            self.exposurePoint = nil
            self.isFocusExposureSplit = false
        }
        let center = CGPoint(x: 0.5, y: 0.5)
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isFocusPointOfInterestSupported && device.isFocusModeSupported(.continuousAutoFocus) {
                    device.focusPointOfInterest = center
                    device.focusMode = .continuousAutoFocus
                }
                if self.manualTargetShutter == nil && !self.exposureLocked &&
                    device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = center
                    if self.manualAperture != nil { self.applyLock(to: device) }
                    else { device.exposureMode = .continuousAutoExposure }
                }
            } catch {}
        }
    }

    func setHardwareExposureLocked(_ locked: Bool) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.exposureLocked = locked
            guard let device = self.captureDevice else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                self.applyLock(to: device)
            } catch {
                // The meter still freezes its displayed EV when hardware lock is unavailable.
            }
        }
    }

    func updateSpotMeteringPOI(_ spot: NormalizedSpot) {
        let aspects = currentPreviewAspectAndSensorAspect()
        let poi = spot.devicePointOfInterest(previewAspect: aspects.preview, sensorAspect: aspects.sensor, rotationAngle: aspects.rotation)
        let cgPOI = CGPoint(x: poi.x, y: poi.y)
        sessionQueue.async { [weak self] in
            guard let self, let device = self.captureDevice else { return }
            guard self.manualTargetShutter == nil && !self.exposureLocked else { return }
            do {
                try device.lockForConfiguration()
                defer { device.unlockForConfiguration() }
                if device.isExposurePointOfInterestSupported && device.isExposureModeSupported(.continuousAutoExposure) {
                    device.exposurePointOfInterest = cgPOI
                    if self.manualAperture != nil { self.applyLock(to: device) }
                    else { device.exposureMode = .continuousAutoExposure }
                }
            } catch {}
        }
    }

    func applyExposureBias(_ ev: Double) {
        sessionQueue.async { [weak self] in
            guard let self else { return }
            self.requestedExposureBias = ev
            guard let device = self.captureDevice,
                  device.exposureMode != .locked,
                  self.manualTargetShutter == nil else { return }
            let minBias = Double(device.minExposureTargetBias)
            let maxBias = Double(device.maxExposureTargetBias)
            let clamped = Float(max(minBias, min(maxBias, ev)))
            do {
                try device.lockForConfiguration()
                device.setExposureTargetBias(clamped, completionHandler: nil)
                device.unlockForConfiguration()
            } catch {
                // Ignore if device rejects bias adjustment
            }
        }
    }

    #if os(iOS)
    @MainActor
    func cycleFlashMode() {
        flashMode = flashMode.next
    }

    @MainActor
    func captureHighResPhoto(onRelease: @escaping (Bool) -> Void, completion: @escaping (Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>) -> Void) {
        guard !isCapturingPhoto, !isChangingLens else {
            completion(.failure(LensError.connection))
            return
        }
        isCapturingPhoto = true
        let requestedFlash = flashMode.avFlashMode
        let simulateFlash = (flashMode == .on)
        let finish: (Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>) -> Void = { [weak self] result in
            self?.isCapturingPhoto = false
            completion(result)
        }
        #if targetEnvironment(simulator)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1440, height: 1080))
        let demo = renderer.image { ctx in
            let colors = [
                UIColor(red: 0.14, green: 0.18, blue: 0.28, alpha: 1).cgColor,
                UIColor(red: 0.85, green: 0.56, blue: 0.36, alpha: 1).cgColor,
                UIColor(red: 0.12, green: 0.11, blue: 0.12, alpha: 1).cgColor
            ]
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.55, 1]) {
                ctx.cgContext.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 1440, y: 1080), options: [])
            }
        }
        onRelease(simulateFlash)
        DispatchQueue.main.async { finish(.success((image: demo, flashFired: simulateFlash, encoded: nil))) }
        #else
        enqueueCapture(requestedFlash: requestedFlash, onRelease: onRelease, finish: finish)
        #endif
    }

    private func enqueueCapture(requestedFlash: AVCaptureDevice.FlashMode, onRelease: @escaping (Bool) -> Void, finish: @escaping (Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self, self.session.isRunning, self.photoOutput.connection(with: .video)?.isActive == true else {
                DispatchQueue.main.async {
                    finish(.failure(NSError(domain: "CameraMeteringEngine", code: -1, userInfo: [NSLocalizedDescriptionKey: "相机尚未就绪"])))
                }
                return
            }
            var restoredLockAfterFlash = false
            if requestedFlash != .off, let device = self.captureDevice,
               device.exposureMode == .custom || device.exposureMode == .locked || device.whiteBalanceMode == .locked {
                do {
                    try device.lockForConfiguration()
                    if device.isExposureModeSupported(.continuousAutoExposure) &&
                        (device.exposureMode == .custom || device.exposureMode == .locked) {
                        device.exposureMode = .continuousAutoExposure
                        restoredLockAfterFlash = true
                    }
                    if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) &&
                        device.whiteBalanceMode == .locked &&
                        (self.exposureLocked || self.manualTargetKelvin == nil) {
                        device.whiteBalanceMode = .continuousAutoWhiteBalance
                        restoredLockAfterFlash = true
                    }
                    device.unlockForConfiguration()
                } catch {}
            }
            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .balanced
            if self.photoOutput.supportedFlashModes.contains(requestedFlash) {
                settings.flashMode = requestedFlash
            } else {
                settings.flashMode = .off
            }
            if #available(iOS 18.0, *), self.photoOutput.isShutterSoundSuppressionSupported {
                settings.isShutterSoundSuppressionEnabled = true
            }
            let reqID = UUID()
            let shouldRestoreLock = restoredLockAfterFlash
            let delegate = PhotoCaptureDelegate(onRelease: onRelease) { [weak self] result in
                self?.sessionQueue.async { [weak self] in
                    guard let self else {
                        DispatchQueue.main.async { finish(result) }
                        return
                    }
                    if shouldRestoreLock, let device = self.captureDevice {
                        do {
                            try device.lockForConfiguration()
                            defer { device.unlockForConfiguration() }
                            self.applyLock(to: device)
                        } catch {}
                    }
                    self.activePhotoDelegates.removeValue(forKey: reqID)
                    DispatchQueue.main.async { finish(result) }
                }
            }
            self.activePhotoDelegates[reqID] = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }
    #endif

    func captureSnapshotJPEG(aspectRatio: Double? = nil) -> Data? {
        pixelBufferLock.lock()
        let buffer = lastPixelBuffer
        pixelBufferLock.unlock()
        guard let buffer = buffer else { return nil }
        let ciImage = CIImage(cvPixelBuffer: buffer)
        guard let cg = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        #if os(iOS)
        let base = UIImage(cgImage: cg)
        if let ratio = aspectRatio,
           let cropped = SpektraFilmEngine.normalizeCropAndResize(base, aspectRatio: ratio, maxLongEdge: 720) {
            return UIImage(cgImage: cropped).jpegData(compressionQuality: 0.78)
        }
        return base.jpegData(compressionQuality: 0.72)
        #else
        return nil
        #endif
    }

    private func startSimulatorFallback() {
        isUsingSimulatorFallback = true
        isSessionRunning = false
        simTimer?.invalidate()
        simTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.simPhase += 0.12
            let base = 12.6 + sin(self.simPhase) * 0.45 + self.calibrationOffsetEV
            self.measuredEV100 = base
            self.spotEV100 = base + (self.spotPos.x - 0.5) * 3.0 - (self.spotPos.y - 0.5) * 2.0
            self.kelvin = 5200 + Int(sin(self.simPhase * 0.7) * 250)
            self.tintLabel = "+1G"
            if let a = self.spotA { self.spotAEV100 = base - 1.8 + (a.x - 0.5) * 2.0 }
            else { self.spotAEV100 = nil }
            if let b = self.spotB { self.spotBEV100 = base + 2.1 + (b.x - 0.5) * 2.0 }
            else { self.spotBEV100 = nil }

            var hist = [Float](repeating: 0, count: 64)
            for i in 0..<64 {
                let x = Double(i) / 63.0
                let v = exp(-pow((x - 0.45) / 0.24, 2)) + 0.35 * exp(-pow((x - 0.82) / 0.1, 2))
                hist[i] = Float(min(1.0, v))
            }
            self.histogram = hist
        }
    }

    private func configureAndStartSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                DispatchQueue.main.async {
                    self.isSessionRunning = true
                    self.cameraErrorMessage = nil
                }
                return
            }

            if self.session.inputs.isEmpty {
                self.session.beginConfiguration()
                if self.session.canSetSessionPreset(.photo) {
                    self.session.sessionPreset = .photo
                } else if self.session.canSetSessionPreset(.hd1920x1080) {
                    self.session.sessionPreset = .hd1920x1080
                } else if self.session.canSetSessionPreset(.hd1280x720) {
                    self.session.sessionPreset = .hd1280x720
                } else {
                    self.session.sessionPreset = .high
                }

                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
                        else {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.cameraErrorMessage = "未找到可用的后置摄像头"
                    }
                    return
                }

                let input: AVCaptureDeviceInput
                do {
                    input = try AVCaptureDeviceInput(device: device)
                } catch {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.cameraErrorMessage = "无法初始化相机输入：\(error.localizedDescription)"
                    }
                    return
                }

                guard self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.cameraErrorMessage = "无法添加相机输入到采集会话"
                    }
                    return
                }

                self.captureDevice = device
                self.session.addInput(input)

                let output = self.videoOutput
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: self.videoQueue)
                if !self.session.outputs.contains(output), self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                }
                if !self.session.outputs.contains(self.photoOutput), self.session.canAddOutput(self.photoOutput) {
                    self.session.addOutput(self.photoOutput)
                }
                self.configureOrientation()
                self.session.commitConfiguration()
                self.publishDeviceCapabilities(device)
                self.discoverOptics(main: device)
            }

            self.session.startRunning()
            let running = self.session.isRunning
            DispatchQueue.main.async {
                self.isSessionRunning = running
                if !running && self.cameraErrorMessage == nil {
                    self.cameraErrorMessage = "相机采集会话启动失败，请重试"
                }
            }
        }
    }
}

extension CameraMeteringEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastAnalysisTime >= 0.12,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let device = (connection.inputPorts.first?.input as? AVCaptureDeviceInput)?.device else { return }
        pixelBufferLock.lock()
        guard !input.warming else {
            pixelBufferLock.unlock()
            return
        }
        let interval = now - lastAnalysisTime
        lastAnalysisTime = now
        lastPixelBuffer = pixelBuffer
        let aspect = previewAspect
        let settings = input
        pixelBufferLock.unlock()
        let meteringMode = settings.meteringMode

        // 1) Derive true scene hardware EV100 (compensating for active exposure bias & AE target offset)
        let aperture = max(Double(device.lensAperture), 0.7)
        let duration = max(CMTimeGetSeconds(device.exposureDuration), 1e-6)
        let iso = max(Double(device.iso), 12.5)
        let frameEV100 = log2((aperture * aperture) / duration) - log2(iso / 100.0) + settings.calibrationOffsetEV
        let targetOffset = Double(device.exposureTargetOffset)
        let targetBias = Double(device.exposureTargetBias)
        let sceneHardwareEV100 = frameEV100 + targetOffset + targetBias
        guard sceneHardwareEV100.isFinite, duration.isFinite, iso.isFinite else { return }
        let hardwareEV100 = sceneHardwareEV100

        // 2) Hardware White Balance (Kelvin & Tint)
        let maxGain = max(1.0, device.maxWhiteBalanceGain)
        var wbGains = device.deviceWhiteBalanceGains
        wbGains.redGain = min(max(wbGains.redGain, 1.0), maxGain)
        wbGains.greenGain = min(max(wbGains.greenGain, 1.0), maxGain)
        wbGains.blueGain = min(max(wbGains.blueGain, 1.0), maxGain)
        let wbValues = device.temperatureAndTintValues(for: wbGains)
        let kelvinRounded = Int((max(2400, min(9500, wbValues.temperature)) / 50).rounded()) * 50
        let tintInt = Int(max(-15, min(15, (wbValues.tint / 10.0).rounded())))
        let tintStr = tintInt == 0 ? "0" : (tintInt > 0 ? "+\(tintInt)G" : "\(abs(tintInt))M")

        // 2.5) Ultra-lightweight dirty-lens / veiling-glare check (runs in both Meter and Film Camera modes)
        evaluateLensSmudgeIfNeeded(pixelBuffer: pixelBuffer, device: device, hardwareEV100: hardwareEV100, now: now)

        // Skip expensive pixel lock, histogram, matrix & overlay math in pure Film Camera mode.
        let isoInt = Int(iso.rounded())
        if !settings.isPixelAnalysisEnabled && settings.overlayMode == .none {
            smoothedEV100 = nil
            let shortSide = min(CVPixelBufferGetWidth(pixelBuffer), CVPixelBufferGetHeight(pixelBuffer))
            let longSide = max(CVPixelBufferGetWidth(pixelBuffer), CVPixelBufferGetHeight(pixelBuffer))
            let nativeAspect = CGFloat(shortSide) / CGFloat(max(1, longSide))
            DispatchQueue.main.async {
                if self.portraitVideoAspect != nativeAspect { self.portraitVideoAspect = nativeAspect }
                if !self.hasFirstVideoFrame { self.hasFirstVideoFrame = true }
                if abs(self.measuredEV100 - hardwareEV100) >= 0.05 {
                    self.measuredEV100 = hardwareEV100
                }
                if self.kelvin != kelvinRounded {
                    self.kelvin = kelvinRounded
                }
                if abs(self.liveAperture - aperture) > 0.01 {
                    self.liveAperture = aperture
                }
                if abs(self.liveShutterSeconds - duration) > 1e-5 {
                    self.liveShutterSeconds = duration
                }
                if self.liveISO != isoInt {
                    self.liveISO = isoInt
                }
                self.tintLabel = tintStr
            }
            return
        }

        // 3) Pixel-level metering weighting, histogram, Zone A/B spots & optional overlay
        guard CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly) == kCVReturnSuccess else { return }
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)

        guard width > 0, height > 0, bytesPerRow >= width * 4 else { return }
        let window = MeterWindow(width: width, height: height, aspect: aspect, gate: settings.gate)
        let w = window.x.count, h = window.y.count
        let left = window.x.lowerBound, top = window.y.lowerBound
        let step = max(1, Int(sqrt(Double(w * h) / 3600.0)))
        var rawHist = [UInt32](repeating: 0, count: 64)
        var cellLogSum = [Double](repeating: 0, count: 25)
        var cellCount = [Int](repeating: 0, count: 25)
        let needLumaSamples = (meteringMode == .highlightWeighted)
        var lumaSamples: [Double] = []
        if needLumaSamples { lumaSamples.reserveCapacity(4000) }

        var centerLogSum = 0.0
        var centerCount = 0
        var outerLogSum = 0.0
        var outerCount = 0

        let cx = Double(width) * 0.5
        let cy = Double(height) * 0.5
        let centerR2 = pow(Double(min(w, h)) * 0.28, 2)
        let gray18 = 0.18
        let minLin = 0.0005

        for y in stride(from: top + step / 2, to: window.y.upperBound, by: step) {
            let gy = min(4, ((y - top) * 5) / h)
            let dy = Double(y) - cy
            let rowPtr = ptr.advanced(by: y * bytesPerRow)
            for x in stride(from: left + step / 2, to: window.x.upperBound, by: step) {
                let b = Int(rowPtr[x * 4])
                let g = Int(rowPtr[x * 4 + 1])
                let r = Int(rowPtr[x * 4 + 2])

                let luma01 = (0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)) / 255.0
                let bin = min(63, max(0, Int(luma01 * 64.0)))
                rawHist[bin] += 1

                let lin = 0.2126 * Self.srgbLUT[r] + 0.7152 * Self.srgbLUT[g] + 0.0722 * Self.srgbLUT[b]
                let logLin = log2(max(lin, minLin))
                if needLumaSamples { lumaSamples.append(lin) }

                let gx = min(4, ((x - left) * 5) / w)
                let cellIdx = gy * 5 + gx
                cellLogSum[cellIdx] += logLin
                cellCount[cellIdx] += 1

                let dx = Double(x) - cx
                if dx * dx + dy * dy <= centerR2 {
                    centerLogSum += logLin
                    centerCount += 1
                } else {
                    outerLogSum += logLin
                    outerCount += 1
                }
            }
        }

        let maxBin = max(1, rawHist.max() ?? 1)
        let normHist = rawHist.map { Float($0) / Float(maxBin) }

        // Log-average luminance inside the visible gate.
        var frameLogSum = 0.0
        var frameCellCount = 0
        for idx in 0..<25 where cellCount[idx] > 0 {
            frameLogSum += cellLogSum[idx] / Double(cellCount[idx])
            frameCellCount += 1
        }
        let frameAvgLin = frameCellCount > 0 ? pow(2.0, frameLogSum / Double(frameCellCount)) : gray18

        func sampleSpot(_ pos: NormalizedSpot, radiusFrac: Double = 0.03) -> Double {
            let sensor = pos.inSensor(previewAspect: aspect, sensorAspect: Double(width) / Double(height))
            let scx = min(Double(window.x.upperBound - 1), max(Double(left), sensor.x * Double(width)))
            let scy = min(Double(window.y.upperBound - 1), max(Double(top), sensor.y * Double(height)))
            let r = max(2.0, Double(min(w, h)) * radiusFrac)
            let r2 = r * r
            var sum = 0.0
            var cnt = 0
            for y in max(top, Int(scy - r))...min(window.y.upperBound - 1, Int(scy + r)) {
                let dy = Double(y) - scy
                let row = ptr.advanced(by: y * bytesPerRow)
                for x in max(left, Int(scx - r))...min(window.x.upperBound - 1, Int(scx + r)) {
                    let dx = Double(x) - scx
                    if dx * dx + dy * dy > r2 { continue }
                    let lin = 0.2126 * Self.srgbLUT[Int(row[x * 4 + 2])]
                        + 0.7152 * Self.srgbLUT[Int(row[x * 4 + 1])]
                        + 0.0722 * Self.srgbLUT[Int(row[x * 4])]
                    sum += log2(max(lin, minLin))
                    cnt += 1
                }
            }
            guard cnt > 0 else { return sceneHardwareEV100 }
            let spotAvgLin = pow(2.0, sum / Double(cnt))
            return sceneHardwareEV100 + log2(max(spotAvgLin, minLin) / max(frameAvgLin, minLin))
        }

        // Metering mode EV100 calculation
        let rawModeEV: Double
        let spotMeasured = sampleSpot(settings.spotPos)

        switch meteringMode {
        case .matrix:
            var wSum = 0.0
            var wTot = 0.0
            for gy in 0..<5 {
                for gx in 0..<5 {
                    let idx = gy * 5 + gx
                    let avg = cellCount[idx] > 0 ? cellLogSum[idx] / Double(cellCount[idx]) : log2(frameAvgLin)
                    let cellLin = pow(2.0, avg)
                    var w = (gx >= 1 && gx <= 3 && gy >= 1 && gy <= 3) ? 1.3 : 1.0
                    if gy == 0 && cellLin > 0.45 { w *= 0.65 }
                    wSum += avg * w
                    wTot += w
                }
            }
            let matrixWeightedLin = pow(2.0, wSum / max(wTot, 1e-6))
            let delta = max(-0.6, min(0.6, log2(max(matrixWeightedLin, minLin) / max(frameAvgLin, minLin))))
            rawModeEV = sceneHardwareEV100 + delta

        case .centerWeighted:
            let cAvg = centerCount > 0 ? centerLogSum / Double(centerCount) : log2(frameAvgLin)
            let oAvg = outerCount > 0 ? outerLogSum / Double(outerCount) : cAvg
            let centerWeightedLin = pow(2.0, cAvg * 0.6 + oAvg * 0.4)
            rawModeEV = sceneHardwareEV100 + log2(max(centerWeightedLin, minLin) / max(frameAvgLin, minLin))

        case .spot:
            rawModeEV = spotMeasured

        case .highlightWeighted:
            lumaSamples.sort()
            let p97Idx = min(max(0, Int(Double(lumaSamples.count) * 0.97)), max(0, lumaSamples.count - 1))
            let p97 = lumaSamples.isEmpty ? gray18 : lumaSamples[p97Idx]
            rawModeEV = ExposureCalculator.highlightEV(scene: sceneHardwareEV100, percentile97: p97, reference: frameAvgLin)
        }

        let stable = lastMeteringMode == meteringMode && previousWindow == window &&
            previousCamera == device.uniqueID && (meteringMode != .spot || previousSpot == settings.spotPos)
        let modeEV = ExposureCalculator.filteredEV(rawModeEV, previous: stable ? smoothedEV100 : nil, interval: interval)
        previousWindow = window
        previousCamera = device.uniqueID
        previousSpot = settings.spotPos
        smoothedEV100 = modeEV
        lastMeteringMode = meteringMode

        let evA = settings.spotA.map { sampleSpot($0, radiusFrac: 0.028) }
        let evB = settings.spotB.map { sampleSpot($0, radiusFrac: 0.028) }
        let overlayCG = buildOverlayImage(overlayMode: settings.overlayMode, ptr: ptr, width: width, height: height, bytesPerRow: bytesPerRow)

        DispatchQueue.main.async {
            if !self.hasFirstVideoFrame {
                self.hasFirstVideoFrame = true
            }
            if abs(self.liveAperture - aperture) > 0.01 { self.liveAperture = aperture }
            if abs(self.liveShutterSeconds - duration) > 1e-5 { self.liveShutterSeconds = duration }
            if self.liveISO != isoInt { self.liveISO = isoInt }
            if abs(self.measuredEV100 - modeEV) >= 0.015 { self.measuredEV100 = modeEV }
            if abs(self.spotEV100 - spotMeasured) >= 0.015 { self.spotEV100 = spotMeasured }
            if self.spotAEV100 != evA { self.spotAEV100 = evA }
            if self.spotBEV100 != evB { self.spotBEV100 = evB }
            if self.kelvin != kelvinRounded { self.kelvin = kelvinRounded }
            if self.tintLabel != tintStr { self.tintLabel = tintStr }
            if self.histogram != normHist { self.histogram = normHist }
            if overlayCG != nil || self.overlayImage != nil {
                self.overlayImage = overlayCG
            }
        }
    }

    private func buildOverlayImage(overlayMode: VisualOverlayMode, ptr: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int) -> CGImage? {
        guard overlayMode != .none else { return nil }
        // Downsample 4x for ultra-fast smooth overlay rendering
        let dw = max(1, width / 4)
        let dh = max(1, height / 4)
        var rgba = [UInt8](repeating: 0, count: dw * dh * 4)

        for y in 0..<dh {
            let srcRow = ptr.advanced(by: y * 4 * bytesPerRow)
            for x in 0..<dw {
                let sx = x * 4
                let b = Double(srcRow[sx * 4])
                let g = Double(srcRow[sx * 4 + 1])
                let r = Double(srcRow[sx * 4 + 2])
                let ire = ((0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0) * 100.0
                let dst = (y * dw + x) * 4

                switch overlayMode {
                case .monochrome:
                    let luma = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
                    let curved = max(0.0, min(1.0, luma * luma * (3.0 - 2.0 * luma) * 0.45 + luma * 0.55))
                    let v = UInt8(curved * 255.0)
                    rgba[dst] = v
                    rgba[dst + 1] = v
                    rgba[dst + 2] = v
                    rgba[dst + 3] = 255
                case .zebra:
                    if ire >= 94.0 {
                        let stripe = (x + y) % 6 < 3
                        rgba[dst] = stripe ? 20 : 255
                        rgba[dst + 1] = stripe ? 20 : 235
                        rgba[dst + 2] = stripe ? 24 : 195
                        rgba[dst + 3] = 220
                    }
                case .falseColor:
                    let color: (UInt8, UInt8, UInt8)
                    if ire < 5 { color = (106, 27, 154) }
                    else if ire < 15 { color = (21, 101, 192) }
                    else if ire < 38 { let v = UInt8(45 + ((ire - 15) / 23) * 65); color = (v, v, v) }
                    else if ire < 48 { color = (67, 160, 71) }
                    else if ire < 56 { let v = UInt8(126 + ((ire - 48) / 8) * 28); color = (v, v, v) }
                    else if ire < 68 { color = (236, 64, 122) }
                    else if ire < 84 { let v = UInt8(176 + ((ire - 68) / 16) * 48); color = (v, v, v) }
                    else if ire < 94 { color = (251, 192, 45) }
                    else { color = (229, 57, 53) }
                    rgba[dst] = color.0
                    rgba[dst + 1] = color.1
                    rgba[dst + 2] = color.2
                    rgba[dst + 3] = 225
                case .none:
                    break
                }
            }
        }

        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let provider = CGDataProvider(data: Data(rgba) as CFData) else { return nil }
        return CGImage(
            width: dw,
            height: dh,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: dw * 4,
            space: colorSpace,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}

#if os(iOS)
private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private let completion: (Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>) -> Void

    private let onRelease: (Bool) -> Void
    private var flashFired = false
    private var result: Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>?

    init(onRelease: @escaping (Bool) -> Void, completion: @escaping (Result<(image: UIImage, flashFired: Bool, encoded: Data?), Error>) -> Void) {
        self.onRelease = onRelease
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, willCapturePhotoFor resolvedSettings: AVCaptureResolvedPhotoSettings) {
        let fired = resolvedSettings.isFlashEnabled
        flashFired = fired
        DispatchQueue.main.async { self.onRelease(fired) }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        if let error {
            result = .failure(error)
        } else if let data = photo.fileDataRepresentation(), let image = UIImage(data: data) {
            result = .success((image: image, flashFired: flashFired, encoded: data))
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        if let error { completion(.failure(error)) }
        else if let result { completion(result) }
        else { completion(.failure(NSError(domain: "CameraMeteringEngine", code: -2, userInfo: [NSLocalizedDescriptionKey: "无法读取拍摄照片数据"]))) }
    }
}
#endif
