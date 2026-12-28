import Foundation
import AVFoundation
import CoreMedia
import CoreImage
import CoreGraphics
#if os(iOS)
import UIKit
#endif

/// Real-time hardware AVFoundation light metering, color temperature, histogram,
/// dual-point Zone A/B EV sampling, and Zebra / False Color overlay processor.
final class CameraMeteringEngine: NSObject, ObservableObject {
    @Published var isSessionRunning = false
    @Published var isUsingSimulatorFallback = false
    @Published var authorizationDenied = false

    @Published var measuredEV100: Double = 12.5
    @Published var spotEV100: Double = 12.5
    @Published var spotAEV100: Double? = nil
    @Published var spotBEV100: Double? = nil
    @Published var kelvin: Int = 5500
    @Published var tintLabel: String = "0"
    @Published var histogram: [Float] = Array(repeating: 0.08, count: 64)
    @Published var overlayImage: CGImage? = nil

    var meteringMode: MeteringMode = .matrix
    var overlayMode: VisualOverlayMode = .none
    var calibrationOffsetEV: Double = 0.0
    var spotPos: NormalizedSpot = NormalizedSpot(x: 0.5, y: 0.5)
    var spotA: NormalizedSpot? = nil
    var spotB: NormalizedSpot? = nil

    let session = AVCaptureSession()
    private let videoQueue = DispatchQueue(label: "com.lumameter.video", qos: .userInteractive)
    private var captureDevice: AVCaptureDevice?
    private var lastAnalysisTime: CFTimeInterval = 0
    private var lastPixelBuffer: CVPixelBuffer?
    private var simTimer: Timer?
    private var simPhase: Double = 0
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private static let srgbLUT: [Double] = (0..<256).map { i in
        let c = Double(i) / 255.0
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    func start() {
        #if targetEnvironment(simulator)
        startSimulatorFallback()
        #else
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndStartSession()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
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
        if session.isRunning {
            videoQueue.async { [weak self] in
                self?.session.stopRunning()
                DispatchQueue.main.async {
                    self?.isSessionRunning = false
                }
            }
        }
    }

    func setOpticalZoom(factor: CGFloat) {
        guard let device = captureDevice else { return }
        let clamped = max(1.0, min(factor, min(device.activeFormat.videoMaxZoomFactor, 5.0)))
        do {
            try device.lockForConfiguration()
            device.videoZoomFactor = clamped
            device.unlockForConfiguration()
        } catch {
            // Leave current zoom if unavailable
        }
    }

    func setHardwareExposureLocked(_ locked: Bool) {
        guard let device = captureDevice else { return }
        do {
            try device.lockForConfiguration()
            device.exposureMode = locked ? .locked : .continuousAutoExposure
            if device.isWhiteBalanceModeSupported(locked ? .locked : .continuousAutoWhiteBalance) {
                device.whiteBalanceMode = locked ? .locked : .continuousAutoWhiteBalance
            }
            device.unlockForConfiguration()
        } catch {
            // Leave software AEL freeze active even if hardware lock fails.
        }
    }

    func captureSnapshotJPEG() -> Data? {
        guard let buffer = lastPixelBuffer else { return nil }
        let ciImage = CIImage(cvPixelBuffer: buffer)
        guard let cg = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        #if os(iOS)
        return UIImage(cgImage: cg).jpegData(compressionQuality: 0.72)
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
        videoQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.inputs.isEmpty {
                self.session.beginConfiguration()
                self.session.sessionPreset = .hd1280x720

                guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                      let input = try? AVCaptureDeviceInput(device: device),
                      self.session.canAddInput(input) else {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async { self.startSimulatorFallback() }
                    return
                }
                self.captureDevice = device
                self.session.addInput(input)

                let output = AVCaptureVideoDataOutput()
                output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
                output.alwaysDiscardsLateVideoFrames = true
                output.setSampleBufferDelegate(self, queue: self.videoQueue)
                if self.session.canAddOutput(output) {
                    self.session.addOutput(output)
                }
                if let conn = output.connection(with: .video), conn.isVideoRotationAngleSupported(90) {
                    conn.videoRotationAngle = 90
                }
                self.session.commitConfiguration()
            }
            self.session.startRunning()
            DispatchQueue.main.async {
                self.isSessionRunning = self.session.isRunning
            }
        }
    }
}

extension CameraMeteringEngine: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = CACurrentMediaTime()
        guard now - lastAnalysisTime >= 0.085,
              let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let device = captureDevice else { return }
        lastAnalysisTime = now
        lastPixelBuffer = pixelBuffer

        // 1) Derive true hardware EV100 from camera sensor telemetry
        let aperture = max(Double(device.lensAperture), 0.7)
        let duration = max(CMTimeGetSeconds(device.exposureDuration), 1e-6)
        let iso = max(Double(device.iso), 12.5)
        let hardwareEV100 = log2((aperture * aperture) / duration) - log2(iso / 100.0) + calibrationOffsetEV

        // 2) Hardware White Balance (Kelvin & Tint)
        let wbValues = device.temperatureAndTintValues(for: device.deviceWhiteBalanceGains)
        let kelvinRounded = Int((max(2400, min(9500, wbValues.temperature)) / 50).rounded()) * 50
        let tintInt = Int(max(-15, min(15, (wbValues.tint / 10.0).rounded())))
        let tintStr = tintInt == 0 ? "0" : (tintInt > 0 ? "+\(tintInt)G" : "\(abs(tintInt))M")

        // 3) Pixel-level metering weighting, histogram, Zone A/B spots & optional overlay
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }

        guard let baseAddr = CVPixelBufferGetBaseAddress(pixelBuffer) else { return }
        let width = CVPixelBufferGetWidth(pixelBuffer)
        let height = CVPixelBufferGetHeight(pixelBuffer)
        let bytesPerRow = CVPixelBufferGetBytesPerRow(pixelBuffer)
        let ptr = baseAddr.assumingMemoryBound(to: UInt8.self)

        let step = max(2, Int(sqrt(Double(width * height) / 10000.0)))
        var rawHist = [UInt32](repeating: 0, count: 64)
        var cellLogSum = [Double](repeating: 0, count: 25)
        var cellCount = [Int](repeating: 0, count: 25)
        var lumaSamples: [Double] = []
        lumaSamples.reserveCapacity(12000)

        var centerLogSum = 0.0
        var centerCount = 0
        var outerLogSum = 0.0
        var outerCount = 0

        let cx = Double(width) * 0.5
        let cy = Double(height) * 0.5
        let centerR2 = pow(Double(min(width, height)) * 0.28, 2)
        let gray18 = 0.18
        let minLin = 0.0005

        for y in stride(from: 0, to: height, by: step) {
            let gy = min(4, (y * 5) / height)
            let dy = Double(y) - cy
            let rowPtr = ptr.advanced(by: y * bytesPerRow)
            for x in stride(from: 0, to: width, by: step) {
                let b = Int(rowPtr[x * 4])
                let g = Int(rowPtr[x * 4 + 1])
                let r = Int(rowPtr[x * 4 + 2])

                let luma01 = (0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)) / 255.0
                let bin = min(63, max(0, Int(luma01 * 64.0)))
                rawHist[bin] += 1

                let lin = 0.2126 * Self.srgbLUT[r] + 0.7152 * Self.srgbLUT[g] + 0.0722 * Self.srgbLUT[b]
                let logLin = log2(max(lin, minLin))
                lumaSamples.append(lin)

                let gx = min(4, (x * 5) / width)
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

        func sampleSpot(_ pos: NormalizedSpot, radiusFrac: Double = 0.03) -> Double {
            let scx = pos.x * Double(width)
            let scy = pos.y * Double(height)
            let r = max(2.0, Double(min(width, height)) * radiusFrac)
            let r2 = r * r
            var sum = 0.0
            var cnt = 0
            for y in max(0, Int(scy - r))...min(height - 1, Int(scy + r)) {
                let dy = Double(y) - scy
                let row = ptr.advanced(by: y * bytesPerRow)
                for x in max(0, Int(scx - r))...min(width - 1, Int(scx + r)) {
                    let dx = Double(x) - scx
                    if dx * dx + dy * dy > r2 { continue }
                    let lin = 0.2126 * Self.srgbLUT[Int(row[x * 4 + 2])]
                        + 0.7152 * Self.srgbLUT[Int(row[x * 4 + 1])]
                        + 0.0722 * Self.srgbLUT[Int(row[x * 4])]
                    sum += log2(max(lin, minLin))
                    cnt += 1
                }
            }
            guard cnt > 0 else { return hardwareEV100 }
            let avgLin = pow(2.0, sum / Double(cnt))
            return hardwareEV100 + log2(max(avgLin, minLin) / gray18)
        }

        // Metering mode EV100 calculation
        let modeEV: Double
        let spotMeasured = sampleSpot(spotPos)

        switch meteringMode {
        case .matrix:
            var wSum = 0.0
            var wTot = 0.0
            for gy in 0..<5 {
                for gx in 0..<5 {
                    let idx = gy * 5 + gx
                    let avg = cellCount[idx] > 0 ? cellLogSum[idx] / Double(cellCount[idx]) : log2(gray18)
                    let cellLin = pow(2.0, avg)
                    var w = (gx >= 1 && gx <= 3 && gy >= 1 && gy <= 3) ? 1.3 : 1.0
                    if gy == 0 && cellLin > 0.45 { w *= 0.65 }
                    wSum += avg * w
                    wTot += w
                }
            }
            let avgLin = pow(2.0, wSum / max(wTot, 1e-6))
            modeEV = hardwareEV100 + log2(max(avgLin, minLin) / gray18)

        case .centerWeighted:
            let cAvg = centerCount > 0 ? centerLogSum / Double(centerCount) : log2(gray18)
            let oAvg = outerCount > 0 ? outerLogSum / Double(outerCount) : cAvg
            let avgLin = pow(2.0, cAvg * 0.6 + oAvg * 0.4)
            modeEV = hardwareEV100 + log2(max(avgLin, minLin) / gray18)

        case .spot:
            modeEV = spotMeasured

        case .highlightWeighted:
            lumaSamples.sort()
            let p97Idx = min(max(0, Int(Double(lumaSamples.count) * 0.97)), max(0, lumaSamples.count - 1))
            let p97 = lumaSamples.isEmpty ? gray18 : lumaSamples[p97Idx]
            modeEV = hardwareEV100 + log2(max(p97, minLin) / gray18) - 2.3
        }

        let evA = spotA.map { sampleSpot($0, radiusFrac: 0.028) }
        let evB = spotB.map { sampleSpot($0, radiusFrac: 0.028) }
        let overlayCG = buildOverlayImage(ptr: ptr, width: width, height: height, bytesPerRow: bytesPerRow)

        DispatchQueue.main.async {
            self.measuredEV100 = modeEV
            self.spotEV100 = spotMeasured
            self.spotAEV100 = evA
            self.spotBEV100 = evB
            self.kelvin = kelvinRounded
            self.tintLabel = tintStr
            self.histogram = normHist
            self.overlayImage = overlayCG
        }
    }

    private func buildOverlayImage(ptr: UnsafePointer<UInt8>, width: Int, height: Int, bytesPerRow: Int) -> CGImage? {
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
