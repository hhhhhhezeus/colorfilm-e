#if canImport(CoreGraphics)
import CoreGraphics
#endif
import XCTest
#if canImport(LumaMeterCore)
@testable import LumaMeterCore
#else
@testable import LumaMeter
#endif

final class ExposureCalculatorTests: XCTestCase {
    private func idxAperture(_ f: Double) -> Int {
        ExposureCalculator.apertures.firstIndex { $0.value == f }!
    }
    private func idxShutter(_ label: String) -> Int {
        ExposureCalculator.shutters.firstIndex { $0.label == label }!
    }
    private func idxISO(_ iso: Int) -> Int {
        ExposureCalculator.isos.firstIndex(of: iso)!
    }

    func testScaleCounts() {
        XCTAssertEqual(ExposureCalculator.apertures.count, 31)
        XCTAssertEqual(ExposureCalculator.shutters.count, 55)
        XCTAssertEqual(ExposureCalculator.isos.count, 31)
        XCTAssertEqual(ExposureCalculator.evComps.count, 19)
    }

    func testSunny16Rule() {
        let res = ExposureCalculator.calculate(
            mode: .aperturePriority,
            ev100: 15,
            isoIndex: idxISO(100),
            apertureIndex: idxAperture(16),
            shutterIndex: 0,
            evCompIndex: 9
        )
        XCTAssertEqual(res.shutter.label, "1/125")
        XCTAssertNil(res.warning)
    }

    func testEVCompSignConvention() {
        let base = ExposureCalculator.calculate(
            mode: .aperturePriority,
            ev100: 12,
            isoIndex: idxISO(100),
            apertureIndex: idxAperture(4.0),
            shutterIndex: 0,
            evCompIndex: 9 // 0.0
        )
        let plus1 = ExposureCalculator.calculate(
            mode: .aperturePriority,
            ev100: 12,
            isoIndex: idxISO(100),
            apertureIndex: idxAperture(4.0),
            shutterIndex: 0,
            evCompIndex: 12 // +1.0
        )
        XCTAssertLessThan(plus1.targetEV, base.targetEV)
        XCTAssertEqual(base.targetEV - plus1.targetEV, 1.0, accuracy: 0.01)
        XCTAssertGreaterThan(plus1.shutter.seconds, base.shutter.seconds)
    }

    func testProgramShift() {
        let pBase = ExposureCalculator.calculate(
            mode: .program,
            ev100: 13,
            isoIndex: idxISO(100),
            apertureIndex: 0,
            shutterIndex: 0,
            evCompIndex: 9,
            programShiftSteps: 0
        )
        let pShifted = ExposureCalculator.calculate(
            mode: .program,
            ev100: 13,
            isoIndex: idxISO(100),
            apertureIndex: 0,
            shutterIndex: 0,
            evCompIndex: 9,
            programShiftSteps: 3
        )
        XCTAssertFalse(pBase.isProgramShifted)
        XCTAssertTrue(pShifted.isProgramShifted)
        XCTAssertEqual(pShifted.displayModeBadge, "P*")
        XCTAssertGreaterThan(pShifted.apertureIndex, pBase.apertureIndex)
        XCTAssertLessThan(pShifted.shutterIndex, pBase.shutterIndex)
        XCTAssertEqual(pShifted.setEV, pBase.setEV, accuracy: 0.25)
    }

    func testManualDeltaAndMatch() {
        let dark = ExposureCalculator.calculate(
            mode: .manual,
            ev100: 12,
            isoIndex: idxISO(100),
            apertureIndex: idxAperture(8.0),
            shutterIndex: idxShutter("1/125"),
            evCompIndex: 9
        )
        XCTAssertLessThan(dark.deltaEV, -0.7)

        let matchedShutter = ExposureCalculator.matchManualShutter(ev100: 12, iso: 100, apertureIndex: idxAperture(8.0))
        XCTAssertEqual(ExposureCalculator.shutters[matchedShutter].label, "1/60")
    }

    func testZoneSystemAndComparison() {
        XCTAssertEqual(ExposureCalculator.evToZone(spotEV100: 12, exposureEV100: 12).roman, "V")
        XCTAssertEqual(ExposureCalculator.evToZone(spotEV100: 10, exposureEV100: 12).roman, "III")
        XCTAssertEqual(ExposureCalculator.evToZone(spotEV100: 15, exposureEV100: 12).roman, "VIII")

        let slide = ExposureCalculator.compareZones(spotA: 10, spotB: 14.5)
        XCTAssertEqual(slide.deltaEV, 4.5, accuracy: 0.001)
        XCTAssertTrue(slide.slideOk)

        let wide = ExposureCalculator.compareZones(spotA: 8, spotB: 17.5)
        XCTAssertFalse(wide.negativeOk)
        XCTAssertTrue(wide.digitalOk)
    }

    func testFilterAndLeicaMClamping() {
        let clear = ExposureCalculator.calculate(
            mode: .aperturePriority, ev100: 12, isoIndex: idxISO(100), apertureIndex: idxAperture(4.0), shutterIndex: 0, evCompIndex: 9
        )
        let nd8 = ExposureCalculator.calculate(
            mode: .aperturePriority, ev100: 12, isoIndex: idxISO(100), apertureIndex: idxAperture(4.0), shutterIndex: 0, evCompIndex: 9, filterStops: 3.0
        )
        XCTAssertEqual(nd8.ev100, 9.0, accuracy: 0.001)
        XCTAssertGreaterThan(nd8.shutter.seconds / clear.shutter.seconds, 7.2)

        let leica = ExposureCalculator.calculate(
            mode: .aperturePriority, ev100: 16, isoIndex: idxISO(400), apertureIndex: idxAperture(1.0), shutterIndex: 0, evCompIndex: 9, cameraProfile: .leicaM
        )
        XCTAssertEqual(leica.aperture.label, "1.4")
        XCTAssertEqual(leica.shutter.label, "1/1000")
        XCTAssertNotNil(leica.warning)
    }

    func testReciprocityAndEquivalentPairs() {
        let p400 = ExposureCalculator.computeReciprocity(meteredSeconds: 4.0, film: .portra400)
        XCTAssertTrue(p400.isAdjusted)
        XCTAssertEqual(p400.seconds, pow(4.0, 1.35), accuracy: 0.01)

        let acros = ExposureCalculator.computeReciprocity(meteredSeconds: 60.0, film: .acros)
        XCTAssertFalse(acros.isAdjusted)

        let pairs = ExposureCalculator.generateEquivalentPairs(
            centerApertureIndex: idxAperture(4.0),
            centerShutterIndex: idxShutter("1/250"),
            count: 5
        )
        XCTAssertEqual(pairs.count, 5)
    }

    func testFilmFormatAspectRatiosAndPhysicalMM() {
        XCTAssertEqual(FilmFormat.allCases.count, 6)
        XCTAssertEqual(FilmFormat.f6x6.aspectRatio(isPortrait: false), 1.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f6x6.aspectRatio(isPortrait: true), 1.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f6x7.aspectRatio(isPortrait: false), 7.0 / 6.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f6x7.aspectRatio(isPortrait: true), 6.0 / 7.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f135.aspectRatio(isPortrait: false), 1.5, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f645.aspectRatio(isPortrait: false), 4.0 / 3.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.f4x5.aspectRatio(isPortrait: false), 1.25, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.xpan.aspectRatio(isPortrait: false), 65.0 / 24.0, accuracy: 0.0001)
        XCTAssertEqual(FilmFormat.xpan.aspectRatio(isPortrait: true), 24.0 / 65.0, accuracy: 0.0001)

        XCTAssertEqual(FilmFormat.f135.filmFormatMM, 36.0)
        XCTAssertEqual(FilmFormat.f6x6.filmFormatMM, 56.0)
        XCTAssertEqual(FilmFormat.f6x7.filmFormatMM, 70.0)
        XCTAssertEqual(FilmFormat.f4x5.filmFormatMM, 120.0)
        XCTAssertEqual(FilmFormat.xpan.filmFormatMM, 65.0)

        let fit = FilmFormat.f6x6.fittedRect(inWidth: 400, height: 300, isPortrait: false)
        XCTAssertEqual(fit.width, 300, accuracy: 0.001)
        XCTAssertEqual(fit.height, 300, accuracy: 0.001)
        XCTAssertEqual(fit.x, 50, accuracy: 0.001)
        XCTAssertEqual(fit.y, 0, accuracy: 0.001)
    }

    func testStockLatitudeAssessmentAndSpectralAdvice() {
        let velvia = FilmLatitudeProfile(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 2.5, highlightZoneMax: 7.7, recommendedBiasEV: -0.3)
        let portra = FilmLatitudeProfile(nativeISO: 400, nativeKelvin: 5500, shadowZoneMin: 1.0, highlightZoneMax: 9.8, recommendedBiasEV: 0.5)

        let vHighContrast = ExposureCalculator.assessStockFit(spotA: 9.0, spotB: 16.0, exposureEV100: 12.0, profile: velvia, stockTitle: "Velvia 100")
        XCTAssertFalse(vHighContrast.fitsLatitude)
        XCTAssertTrue(vHighContrast.shadowsClipped)
        XCTAssertTrue(vHighContrast.highlightsClipped)

        let pHighContrast = ExposureCalculator.assessStockFit(spotA: 9.0, spotB: 16.0, exposureEV100: 12.0, profile: portra, stockTitle: "Portra 400")
        XCTAssertTrue(pHighContrast.fitsLatitude)

        let adv85B = ExposureCalculator.spectralFilterAdvice(ambientKelvin: 5600, stockNativeKelvin: 3200, stockCode: "K·5219")
        XCTAssertEqual(adv85B?.needed, .warming85B)

        let adv80A = ExposureCalculator.spectralFilterAdvice(ambientKelvin: 3200, stockNativeKelvin: 5500, stockCode: "K·P400")
        XCTAssertEqual(adv80A?.needed, .cooling80A)

        XCTAssertNil(ExposureCalculator.spectralFilterAdvice(ambientKelvin: 5400, stockNativeKelvin: 5500, stockCode: "K·P400"))

        let tel = MeteringTelemetry(
            measuredEV100: 13.0,
            exposureEV100: 12.5,
            evCompEV: 0.5,
            kelvin: 3200,
            tintLabel: "偏绿 +G",
            apertureLabel: "2.8",
            shutterLabel: "1/250",
            iso: 400,
            meteringModeName: "点测光",
            spotDeltaEV: 9.0,
            pushPullStops: 1,
            spectralFilter: .none
        )
        let cal = ExposureCalculator.autoCalibrateEnlarger(telemetry: tel, profile: portra)
        XCTAssertLessThan(cal.printExposureEV, 0.0)
        XCTAssertGreaterThan(cal.yFilterShift, 1.0)
        XCTAssertGreaterThan(cal.mFilterShift, 1.0)
        XCTAssertGreaterThan(cal.preflashExposure, 0.01)
    }
}

final class RearLensTests: XCTestCase {
    func testMissingUltraWideAndLimitedZoom() {
        XCTAssertEqual(LensFocalLengths().available(wideLimit: 1.9), [.wide])
        XCTAssertEqual(LensFocalLengths(ultraWide: 13).available(wideLimit: 2), [.ultraWide, .wide, .crop2])
    }

    func testNativeUltraWide() {
        XCTAssertEqual(LensFocalLengths(ultraWide: 13).zoomLabel(.ultraWide), "0.5×")
        XCTAssertEqual(RearLens.ultraWide.deviceZoom, 1)
        XCTAssertEqual(RearLens.crop3.deviceZoom, 3)
    }
}

final class FinderMappingTests: XCTestCase {
    func testAspectFillSpotForWideAndTallCrops() {
        let spot = NormalizedSpot(x: 0.2, y: 0.8)
        let square = spot.inSensor(previewAspect: 1, sensorAspect: 0.75)
        XCTAssertEqual(square.x, 0.2, accuracy: 0.0001)
        XCTAssertEqual(square.y, 0.725, accuracy: 0.0001)
        let tall = spot.inSensor(previewAspect: 0.5, sensorAspect: 0.75)
        XCTAssertEqual(tall.x, 0.3, accuracy: 0.0001)
        XCTAssertEqual(tall.y, 0.8, accuracy: 0.0001)
    }

    func testDevicePointOfInterestConversion() {
        let center = NormalizedSpot(x: 0.5, y: 0.5).devicePointOfInterest(previewAspect: 0.75, sensorAspect: 0.75)
        XCTAssertEqual(center.x, 0.5, accuracy: 0.0001)
        XCTAssertEqual(center.y, 0.5, accuracy: 0.0001)

        let topLeft = NormalizedSpot(x: 0.1, y: 0.2).devicePointOfInterest(previewAspect: 0.75, sensorAspect: 0.75)
        XCTAssertEqual(topLeft.x, 0.2, accuracy: 0.0001)
        XCTAssertEqual(topLeft.y, 0.9, accuracy: 0.0001)
    }

    func testHardwareExposureClampingPreservesEV() {
        // Shutter faster than hardware min -> ISO drops proportionally
        let fast = ExposureCalculator.clampHardwareExposure(
            targetShutter: 1.0 / 20000.0,
            targetISO: 400,
            minDuration: 1.0 / 10000.0,
            maxDuration: 1.0,
            minISO: 50,
            maxISO: 3200
        )
        XCTAssertTrue(fast.wasClamped)
        XCTAssertEqual(fast.duration, 1.0 / 10000.0, accuracy: 1e-6)
        XCTAssertEqual(fast.iso, 200.0, accuracy: 0.5)

        // ISO above hardware max -> shutter lengthens proportionally
        let highISO = ExposureCalculator.clampHardwareExposure(
            targetShutter: 1.0 / 60.0,
            targetISO: 6400,
            minDuration: 1.0 / 10000.0,
            maxDuration: 1.0,
            minISO: 50,
            maxISO: 3200
        )
        XCTAssertTrue(highISO.wasClamped)
        XCTAssertEqual(highISO.iso, 3200.0, accuracy: 0.5)
        XCTAssertEqual(highISO.duration, 1.0 / 30.0, accuracy: 1e-4)

        // Within hardware bounds -> untouched
        let ok = ExposureCalculator.clampHardwareExposure(
            targetShutter: 1.0 / 125.0,
            targetISO: 400,
            minDuration: 1.0 / 10000.0,
            maxDuration: 1.0,
            minISO: 50,
            maxISO: 3200
        )
        XCTAssertFalse(ok.wasClamped)
        XCTAssertEqual(ok.duration, 1.0 / 125.0, accuracy: 1e-6)
        XCTAssertEqual(ok.iso, 400.0, accuracy: 0.5)
    }
}

#if !canImport(LumaMeterCore)
final class FilmEdgePrintTests: XCTestCase {
    func testStockAndFrameRegistration() throws {
        var layout = FilmEdgeLayout.newDefault(seed: 10)
        layout.setFrameChoice(.roll66)
        func code(_ n: Int) throws -> [UInt8] {
            try XCTUnwrap(FilmEdgePrint(stock: "kodak_portra_400", frame: n, layout: layout, positive: false)).bytes
        }
        XCTAssertEqual(try code(1), try code(13))
        XCTAssertNotEqual(try code(2), try code(1))
        let first = try code(1)
        let rail = first[0] & 0x80 != 0 ? FactoryTape.width * FactoryTape.band : 768
        XCTAssertEqual(first.count, 2 + 2 * rail)
        XCTAssertTrue(first[2..<(2 + rail)].contains { $0 != 0 })
        XCTAssertTrue(first[(2 + rail)...].contains { $0 != 0 })
        for stock in SpektraFilmOption.all {
            XCTAssertNotNil(FilmEdgePrint.names[stock.stockID])
        }
        layout.setFrameChoice(.film35Full)
        XCTAssertEqual(try code(1), try code(37))
        XCTAssertEqual(try code(1)[1], 0)
    }

    func testTapeHeaderAndFramePitch() {
        XCTAssertNil(FactoryTape(data: Data()))
        XCTAssertNil(FactoryTape(data: Data([255,255,255,255])))
        XCTAssertNil(FactoryTape(data: Data([1,0,0,0,0])))
        XCTAssertTrue(Set(FactoryTape.stockKeys.keys).isSubset(of: Set(SpektraFilmOption.all.map(\.stockID))))
        XCTAssertEqual(FactoryTape.transport(.film35Half).count, 72)
        XCTAssertEqual(FactoryTape.transport(.film35Full).pitch, 38)
        XCTAssertEqual(FactoryTape.transport(.roll645).count, 16)
        XCTAssertEqual(FactoryTape.transport(.roll66).count, 12)
        XCTAssertEqual(FactoryTape.transport(.roll67).count, 10)
        XCTAssertEqual(FactoryTape.transport(.roll69).count, 8)
    }

    func testSingleFilmEdgeKeepsTheGateAndRails() throws {
        for choice in [FilmEdgeLayout.FrameChoice.roll66, .film35Full, .roll645, .roll67, .film35Panorama] {
            var layout = FilmEdgeLayout.newDefault(seed: 104)
            layout.setFrameChoice(choice)
            layout.distress.enlargerPrint = true
            let mark = try XCTUnwrap(FilmEdgePrint(stock: "kodak_portra_400", frame: 6, layout: layout, positive: false))
            for size in [layout.gateSize, CGSize(width: layout.gateSize.height, height: layout.gateSize.width)] {
                let g = try XCTUnwrap(FilmEdgeGeometry(imageSize: size, layout: layout, longEdge: 1550, imprint: mark))
                let region = g.trimmedCanvas
                XCTAssertTrue(region.contains(g.gate))
                XCTAssertGreaterThan(region.minX,0)
                XCTAssertGreaterThan(region.minY,0)
                XCTAssertLessThan(region.width,CGFloat(g.width))
                XCTAssertLessThan(region.height,CGFloat(g.height))
                let half = g.portrait ? region.width/2 : region.height/2
                let rail = layout.format == .roll120 ? 30.5 : 17.5
                XCTAssertLessThan(abs(half*g.millimetersPerPixel-rail),0.33)
            }
            layout.distress.enlargerPrint = false
            let scan = try XCTUnwrap(FilmEdgeGeometry(imageSize: layout.gateSize, layout: layout, longEdge: 1550, imprint: mark))
            XCTAssertEqual(scan.trimmedCanvas, CGRect(x:0,y:0,width:scan.width,height:scan.height))
        }
    }

    func testRenderingAndOldSettings() throws {
        let old = Data(#"{"filmEdgeEnabled":true}"#.utf8)
        var settings = try JSONDecoder().decode(DarkroomRecipe.self, from: old)
        XCTAssertTrue(settings.edgePrintEnabled)
        settings.filmFormat = .f6x6
        settings.syncFilmEdgeToFormat()
        let layout = settings.filmEdgeLayout
        let imprint = FilmEdgePrint(stock: "kodak_portra_400", frame: 4, layout: layout, positive: false)
        let g = try XCTUnwrap(FilmEdgeGeometry(imageSize: layout.gateSize, layout: layout, longEdge: 1400, imprint: imprint))
        XCTAssertTrue(g.notched)
        XCTAssertGreaterThan(g.carrierHalf.across, 30)
        XCTAssertEqual(try JSONDecoder().decode(DarkroomRecipe.self, from: JSONEncoder().encode(settings)),settings)
        settings.filmFormat = .f4x5
        settings.syncFilmEdgeToFormat()
        XCTAssertFalse(settings.filmEdgeEnabled)
    }
}
#endif

#if os(iOS) && !SWIFT_PACKAGE
import AVFoundation
import CoreGraphics

final class CameraBundleTests: XCTestCase {
    func testUpgradeKeepsIdentityAndNewDisplayName() {
        let app = Bundle.main
        XCTAssertEqual(app.bundleIdentifier, "com.lumameter.app")
        XCTAssertEqual(app.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, "ColorFilm E")
        XCTAssertEqual(app.object(forInfoDictionaryKey: "CFBundleName") as? String, "ColorFilm E")
    }

    func testStripGroupingAndRollBoundaries() {
        func item(_ index: Int, _ format: FilmFormat = .f6x6) -> DarkroomPhotoItem {
            var recipe = DarkroomRecipe()
            recipe.filmFormat = format
            recipe.syncFilmEdgeToFormat()
            var photo = DarkroomPhotoItem(source: "camera", originalFilename: "", developedFilename: "",
                                          recipe: recipe, exifSummary: "")
            photo.frameNumber = index
            return photo
        }
        func runs(_ photos: [DarkroomPhotoItem], mode: TableMode = .film) -> [BenchRun] {
            BenchLayout(items: photos, mode: mode, linked: true, size: CGSize(width: 280, height: 245)).runs
        }
        XCTAssertEqual(runs([item(7),item(6)]).first?.frames.compactMap(\.frameNumber), [6,7])
        XCTAssertEqual(runs([item(13),item(12)]).count, 2)
        XCTAssertEqual(runs([item(6),item(4)]).count, 2)
        XCTAssertEqual(runs([item(7),item(6,.f135)]).count, 2)
        XCTAssertEqual(runs([item(7),item(6)], mode: .print).count, 2)
        let vertical = runs([item(2,.f645), item(1,.f645)])
        XCTAssertEqual(vertical.count, 1)
        XCTAssertEqual(vertical.first?.upright, true)
        let roll = runs([item(3,.f135),item(2,.f135),item(1,.f135)])
        XCTAssertEqual(roll.first?.frames.count, 3)
        XCTAssertEqual(roll.first?.size.width, 114)
    }

    func testTransmissionAndRealPerforations() throws {
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f135
        recipe.filmEdgeEnabled = false
        recipe.selectFilmStock("kodak_gold_200")
        var photo = DarkroomPhotoItem(source: "camera", originalFilename: "", developedFilename: "",
                                      recipe: recipe, exifSummary: "")
        let ctx = try XCTUnwrap(TableFilm.context(720,480))
        ctx.setFillColor(gray: 0.5, alpha: 1)
        ctx.fill(CGRect(x: 0,y: 0,width: 720,height: 480))
        let original = try XCTUnwrap(ctx.makeImage())
        func sample(_ image: CGImage, x: Double, y: Double) throws -> [UInt8] {
            let data = try XCTUnwrap(image.dataProvider?.data)
            let address = try XCTUnwrap(CFDataGetBytePtr(data))
            let offset = Int(y * Double(image.height))*image.bytesPerRow + Int(x * Double(image.width))*4
            return (0..<4).map { address[offset+$0] }
        }
        let film = TableFilm(photo, mode: .film).render(original)
        let value = try sample(film,x: 0.5,y: 0.5)
        XCTAssertGreaterThan(value[0], value[1])
        XCTAssertGreaterThan(value[1], value[2])
        let neutral = try sample(TableFilm(photo,mode: .neutral).render(original), x: 0.5, y: 0.5)
        XCTAssertEqual(neutral[0],neutral[2])
        let inverted = try sample(TableFilm(photo,mode: .inverted).render(original), x: 0.5, y: 0.5)
        XCTAssertGreaterThan(inverted[0],neutral[0])
        XCTAssertTrue(original === TableFilm(photo,mode: .print).render(original))
        for n in 0..<8 {
            for y in [3.407/35, 1-3.407/35] {
                XCTAssertEqual(try sample(film, x: (Double(n)+0.5)/8, y: y)[3], 0)
            }
        }
        photo.recipe.filmFormat = .f6x6
        let roll = TableFilm(photo,mode: .film).render(original)
        XCTAssertEqual(try sample(roll,x: 0.0625,y: 3.407/35)[3],255)
    }

    func testLegacyPreviewHidesOnlyImplicitPaper() throws {
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f6x6
        recipe.filmEdgeEnabled = true
        recipe.syncFilmEdgeToFormat()
        recipe.filmEdgeSelection.mode = .manual
        recipe.filmEdgeSelection.manualType = .negativePrint
        var item = DarkroomPhotoItem(source: "camera", originalFilename: "", developedFilename: "",
                                     recipe: recipe, exifSummary: "")
        let image = try XCTUnwrap(TableFilm.context(1519,1550)?.makeImage())
        let oldView = TableFilm(item,mode: .print).render(image)
        XCTAssertLessThan(oldView.width, image.width)
        XCTAssertGreaterThan(oldView.width, 1400)
        item.recipe.galleryBorder = .whiteEXIF
        XCTAssertTrue(TableFilm(item,mode: .print).render(image) === image)
        item.recipe.galleryBorder = .none
        item.trimmedPrint = true
        XCTAssertTrue(TableFilm(item,mode: .print).render(oldView) === oldView)
        let legacy = try JSONEncoder().encode(item)
        XCTAssertEqual(try JSONDecoder().decode(DarkroomPhotoItem.self,from: legacy).trimmedPrint, true)
    }

    func testBundledFilmRails() throws {
        let tape = try XCTUnwrap(FactoryTape.shared)
        for stock in FactoryTape.stockKeys.keys {
            for format in [FilmEdgeLayout.FrameChoice.film35Full, .roll66] {
                let pixels = try XCTUnwrap(tape.exposure(stock: stock, frame: 6, choice: format))
                XCTAssertEqual(pixels.count, 2 * FactoryTape.width * FactoryTape.band)
                XCTAssertTrue(pixels.contains { $0 != 0 }, stock)
            }
        }
    }

    func testCameraRecordingsCoverFeedbackBeats() throws {
        for profile in ShutterSoundProfile.allCases {
            for name in [profile.shutterResourceName, profile.windResourceName] {
                let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "m4a"), "Missing \(name).m4a")
                let file = try AVAudioFile(forReading: url)
                let duration = Double(file.length) / file.fileFormat.sampleRate
                XCTAssertGreaterThan(duration, 0.12, "\(name).m4a too short")
            }
        }
    }
}
#endif

final class MeterControlsTests: XCTestCase {
    func testFilmRatingAndReturningToMeter() {
        var meter = MeterControls()
        meter.syncStock(id: "400", nativeISO: 400, push: 0)
        let reading = meter.reading(ev100: 10)
        XCTAssertEqual(reading.iso, 400)
        meter.select(.iso, from: reading)
        XCTAssertNotEqual(meter.target, .iso)
        meter.toggleISOLock()
        XCTAssertEqual(meter.target, .iso)
        meter.select(.iso, from: reading)
        meter.tune(to: 6, on: meter.scale(for: reading))
        meter.syncStock(id: "400", nativeISO: 400, push: 0)
        XCTAssertEqual(meter.reading(ev100: 10).iso, 100)
        meter.syncStock(id: "400", nativeISO: 400, push: 1)
        XCTAssertFalse(meter.isoUnlocked)
        XCTAssertNotEqual(meter.target, .iso)
        XCTAssertEqual(meter.reading(ev100: 10).iso, 800)
        meter.syncStock(id: "50", nativeISO: 50, push: -1)
        XCTAssertEqual(meter.reading(ev100: 10).iso, 25)
    }

    func testTappingAutoValueHoldsCurrentExposure() {
        var meter = MeterControls()
        let start = meter.reading(ev100: 10)
        meter.select(.shutter, from: start)
        let switched = meter.reading(ev100: 10)
        XCTAssertEqual(meter.mode, .shutterPriority)
        XCTAssertEqual(meter.target, .shutter)
        XCTAssertEqual(switched.shutterIndex, start.shutterIndex)
        meter.select(.aperture, from: switched)
        XCTAssertEqual(meter.mode, .aperturePriority)
        XCTAssertEqual(meter.aperture, switched.apertureIndex)
    }

    func testManualMeterIgnoresBiasAndMatchesWithinCameraLimits() {
        var meter = MeterControls()
        meter.body = .hasselblad
        meter.bias = 15
        meter.setMode(.manual, from: meter.reading(ev100: 10))
        for light in [1.0, 10, 21] {
            let reading = meter.reading(ev100: light)
            XCTAssertEqual(reading.evComp, 0)
            meter.select(.evComp, from: reading)
            let corrected = meter.reading(ev100: light)
            if light == 10 { XCTAssertLessThan(abs(corrected.deltaEV), 0.2) }
            XCTAssertTrue((meter.body.minShutterIndex...meter.body.maxShutterIndex).contains(meter.shutter))
        }
        meter.setMode(.aperturePriority, from: meter.reading(ev100: 10))
        XCTAssertEqual(meter.reading(ev100: 10).evComp, 2)
    }

    func testScaleBoundsAndProgramShiftFollowTheSelectedBody() {
        for body in CameraProfile.allCases {
            for light in [-2.0, 8.0, 12.0, 20.0] {
                var meter = MeterControls()
                meter.body = body
                meter.toggleISOLock()
                for mode in ShootingMode.allCases {
                    meter.setMode(mode, from: meter.reading(ev100: light))
                    for field in [DialTarget.aperture, .shutter, .iso, .evComp] {
                        meter.select(field, from: meter.reading(ev100: light))
                        let scale = meter.scale(for: meter.reading(ev100: light))
                        for value in [1000, -1000] {
                            meter.tune(to: value, on: scale)
                            let adjusted = meter.scale(for: meter.reading(ev100: light))
                            XCTAssertEqual(adjusted.index, scale.bounded(value))
                            XCTAssertFalse(adjusted.label(value).isEmpty)
                        }
                    }
                }
            }
        }
    }
}

final class MeterSamplingTests: XCTestCase {
    func testManualISOAndRelockPreserveExposureMode() {
        var meter = MeterControls()
        meter.syncStock(id: "200", nativeISO: 200, push: 1)
        meter.setMode(.shutterPriority, from: meter.reading(ev100: 11))
        meter.toggleISOLock()
        let scale = meter.scale(for: meter.reading(ev100: 11))
        meter.tune(to: 6, on: scale)
        XCTAssertEqual(meter.reading(ev100: 11).iso, 100)
        meter.toggleISOLock()
        meter.tune(to: 7, on: scale)
        XCTAssertEqual(meter.reading(ev100: 11).iso, 400)
        XCTAssertEqual(meter.target, .shutter)
        XCTAssertFalse(meter.isoUnlocked)
    }

    func testPointOfInterestAfterAspectFillAndRotation() {
        let spot = NormalizedSpot(x: 0.25, y: 0.8)
        for (degrees, x, y) in [(0, 0.3125, 0.8), (90, 0.8, 0.6875),
                                (180, 0.6875, 0.2), (270, 0.2, 0.3125)] {
            let mapped = spot.devicePointOfInterest(previewAspect: 1, sensorAspect: 4.0 / 3, rotationAngle: degrees)
            XCTAssertEqual(mapped.x, x, accuracy: 1e-8)
            XCTAssertEqual(mapped.y, y, accuracy: 1e-8)
        }
    }

    func testSquareGateCropsBothAspectFillAndMask() {
        let landscape = MeterWindow(width: 1600, height: 1200, aspect: 2, gate: CGSize(width: 0.5, height: 1))
        XCTAssertEqual(landscape.x, 400..<1200)
        XCTAssertEqual(landscape.y, 200..<1000)
        let portrait = MeterWindow(width: 1200, height: 1600, aspect: 0.5, gate: CGSize(width: 1, height: 0.5))
        XCTAssertEqual(portrait.y, landscape.x)
        XCTAssertEqual(portrait.x, landscape.y)
    }

    func testHighlightModeDoesNotBrightenFlatFields() {
        for light in [0.0, 0.01, 0.18, 0.84, 1.0] {
            XCTAssertEqual(ExposureCalculator.highlightEV(scene: 12, percentile97: light, reference: light), 12)
        }
        XCTAssertEqual(ExposureCalculator.highlightEV(scene: 12, percentile97: 0.8, reference: 0.05), 13.7, accuracy: 1e-8)
    }

    func testTemporalFilterIndependentOfCadence() {
        let once = ExposureCalculator.filteredEV(10.6, previous: 10, interval: 0.24)
        let half = ExposureCalculator.filteredEV(10.6, previous: 10, interval: 0.12)
        XCTAssertEqual(ExposureCalculator.filteredEV(10.6, previous: half, interval: 0.12), once, accuracy: 1e-8)
        XCTAssertEqual(ExposureCalculator.filteredEV(12, previous: 10, interval: 0.12), 12)
        XCTAssertEqual(ExposureCalculator.filteredEV(10.3, previous: 10, interval: 1), 10.3)
    }

    func testStockFitRespectsBothEndsBeforeClamping() {
        let stock = FilmLatitudeProfile(nativeISO: 100, nativeKelvin: 5500, shadowZoneMin: 0, highlightZoneMax: 10)
        func fit(_ a: Double, _ b: Double, _ exposure: Double = 12) -> StockZoneAssessment {
            ExposureCalculator.assessStockFit(spotA: a, spotB: b, exposureEV100: exposure, profile: stock, stockTitle: "Test")
        }
        XCTAssertEqual(fit(16, 7).zoneA, 9)
        XCTAssertTrue(fit(6, 18).shadowsClipped)
        XCTAssertTrue(fit(6, 18).highlightsClipped)
        XCTAssertEqual(fit(6, 18).recommendedShiftEV, 0)
        XCTAssertEqual(fit(6.9, 12).recommendedShiftEV, 1.0 / 3, accuracy: 1e-8)
        XCTAssertEqual(fit(12, 17.4).recommendedShiftEV, -2.0 / 3, accuracy: 1e-8)
        XCTAssertEqual(fit(6.9, 16.8).recommendedShiftEV, 0)
        for i in 40...200 {
            let a = Double(i) / 10
            let shift = fit(a, 12).recommendedShiftEV
            XCTAssertTrue(fit(a, 12, 12 - shift).fitsLatitude)
        }
    }
}

final class PortraitCameraTests: XCTestCase {
    func testSensorSurroundLeavesCroppedPhotoAndFocusPointUnchanged() {
        for format in FilmFormat.allCases {
            for vertical in [false, true] {
                let aspect = format.aspectRatio(isPortrait: vertical)
                for sensor in [0.75, 9.0/16.0] {
                    for size in [CGSize(width: 320, height: 484), CGSize(width: 375, height: 570),
                                 CGSize(width: 402, height: 722), CGSize(width: 440, height: 818)] {
                        for immersive in [true, false] {
                            let layout = PortraitCameraLayout(size: size, aspect: aspect, sensor: sensor, immersive: immersive)
                            let height = layout.imageHeight
                            XCTAssertEqual(layout.header + layout.dock + layout.lensRail + height, size.height, accuracy: 0.001)
                            let bounds = CGSize(width: size.width, height: height)
                            let finder = FilmFinderLayout(in: bounds, aspect: aspect, sensor: sensor, showSurround: true)
                            let masked = FilmFinderLayout(in: bounds, aspect: aspect, sensor: sensor, showSurround: false)
                            XCTAssertEqual(finder.gate, masked.gate)
                            XCTAssertEqual(masked.preview, masked.gate)
                            let gate = finder.gate
                            let preview = finder.preview
                            XCTAssertEqual(gate.width / gate.height, aspect, accuracy: 1e-8)
                            XCTAssertGreaterThanOrEqual(preview.width, gate.width)
                            XCTAssertGreaterThanOrEqual(preview.height, gate.height)
                            XCTAssertLessThanOrEqual(preview.width, bounds.width + 1e-8)
                            XCTAssertLessThanOrEqual(preview.height, bounds.height + 1e-8)
                            let point = NormalizedSpot(x: 0.22, y: 0.84)
                            let inPreview = NormalizedSpot(x: 0.5 + (point.x - 0.5) * gate.width / preview.width,
                                                           y: 0.5 + (point.y - 0.5) * gate.height / preview.height)
                            let before = point.devicePointOfInterest(previewAspect: aspect, sensorAspect: sensor)
                            let after = inPreview.devicePointOfInterest(previewAspect: preview.width / preview.height, sensorAspect: sensor)
                            XCTAssertEqual(before.x, after.x, accuracy: 1e-8)
                            XCTAssertEqual(before.y, after.y, accuracy: 1e-8)
                        }
                    }
                }
            }
        }
    }

    func testPortraitPhoneUsesFullSensorForStandardHorizontalNegative() {
        let size = CGSize(width: 402, height: 722)
        let layout = PortraitCameraLayout(size: size, aspect: 1.5, sensor: 0.75, immersive: false)
        let finder = FilmFinderLayout(in: CGSize(width: 402, height: layout.imageHeight),
                                      aspect: 1.5, sensor: 0.75, showSurround: true)
        XCTAssertEqual(finder.gate, CGSize(width: 402, height: 268))
        XCTAssertEqual(finder.preview, CGSize(width: 402, height: 536))
        XCTAssertGreaterThanOrEqual(layout.lensRail, 44)
    }

    func testTallFormatGetsMoreSpaceAndImmersiveUsesEntireWidthFor135() {
        let ratio = FilmFormat.f135.aspectRatio(isPortrait: true)
        let ordinary = PortraitCameraLayout(size: CGSize(width: 402, height: 722), aspect: ratio, sensor: 0.75, immersive: false)
        let expanded = PortraitCameraLayout(size: CGSize(width: 402, height: 778), aspect: ratio, sensor: 0.75, immersive: true)
        XCTAssertGreaterThanOrEqual(ordinary.imageHeight, 598)
        XCTAssertGreaterThan(expanded.imageHeight, ordinary.imageHeight)
        let frame = FilmFinderLayout(in: CGSize(width: 402, height: expanded.imageHeight),
                                     aspect: ratio, sensor: 0.75, showSurround: true)
        XCTAssertEqual(frame.gate.width, 402, accuracy: 1e-8)
        XCTAssertEqual(frame.gate.height, 603, accuracy: 1e-8)
    }
}

extension ExposureCalculatorTests {
    func testFinderLevelFollowsPreviewRotation() throws {
        for (rotation, x, y) in [(90, 0.0, -1.0), (0, -1, 0), (180, 1, 0), (270, 0, 1)] {
            let level = try XCTUnwrap(FinderLevel(gravityX: x, gravityY: y, rotation: rotation))
            XCTAssertTrue(level.aligned)
            XCTAssertFalse(level.flat)
            XCTAssertEqual(level.roll, 0, accuracy: 0.001)
        }
        let tilt = 7.0 * Double.pi / 180
        for (rotation, x, y) in [(90, sin(tilt), -cos(tilt)), (0, -cos(tilt), -sin(tilt)),
                                 (180, cos(tilt), sin(tilt)), (270, -sin(tilt), cos(tilt))] {
            let level = try XCTUnwrap(FinderLevel(gravityX: x, gravityY: y, rotation: rotation))
            XCTAssertFalse(level.aligned)
            XCTAssertEqual(level.roll, -7, accuracy: 0.001)
        }
    }

    func testFinderLevelFlatAlignmentAndHysteresis() throws {
        let centered = try XCTUnwrap(FinderLevel(gravityX: 0, gravityY: 0, rotation: 90))
        XCTAssertTrue(centered.flat && centered.aligned)
        let offset = try XCTUnwrap(FinderLevel(gravityX: 0.08, gravityY: -0.1, rotation: 0))
        XCTAssertTrue(offset.flat)
        XCTAssertFalse(offset.aligned)
        XCTAssertEqual(offset.x, 0.1)
        XCTAssertEqual(offset.y, -0.08)
        let nearEdge = try XCTUnwrap(FinderLevel(gravityX: 0, gravityY: -0.27, rotation: 90, previous: offset))
        XCTAssertTrue(nearEdge.flat)
        let out = try XCTUnwrap(FinderLevel(gravityX: 0, gravityY: -0.35, rotation: 90, previous: nearEdge))
        XCTAssertFalse(out.flat)
        XCTAssertFalse(try XCTUnwrap(FinderLevel(gravityX: 0, gravityY: -0.27, rotation: 90, previous: out)).flat)
    }

    func testFinderLevelRejectsInvalidReadingsAndSuppressesJitter() throws {
        XCTAssertNil(FinderLevel(gravityX: .nan, gravityY: 0, rotation: 90))
        XCTAssertNil(FinderLevel(gravityX: 0, gravityY: .infinity, rotation: 90))
        XCTAssertNil(FinderLevel(gravityX: 0, gravityY: 0, rotation: 45))
        let upright = try XCTUnwrap(FinderLevel(gravityX: 0, gravityY: -1, rotation: 90))
        XCTAssertTrue(try XCTUnwrap(FinderLevel(gravityX: 0.015, gravityY: -0.99, rotation: 90, previous: upright)).aligned)
        XCTAssertFalse(try XCTUnwrap(FinderLevel(gravityX: 0.015, gravityY: -0.99, rotation: 90)).aligned)
        XCTAssertFalse(try XCTUnwrap(FinderLevel(gravityX: 0.03, gravityY: -0.99, rotation: 90, previous: upright)).aligned)
    }

    func testExpandedReciprocityProfilesAndStockMapping() {
        let gold = ExposureCalculator.computeReciprocity(meteredSeconds: 10, film: .gold200)
        XCTAssertTrue(gold.isAdjusted)
        XCTAssertEqual(gold.seconds, pow(10.0, 1.32), accuracy: 0.01)

        let v500 = ExposureCalculator.computeReciprocity(meteredSeconds: 10, film: .vision3_500t)
        XCTAssertTrue(v500.isAdjusted)
        XCTAssertEqual(v500.seconds, pow(10.0, 1.38), accuracy: 0.01)

        let proviaShort = ExposureCalculator.computeReciprocity(meteredSeconds: 120, film: .provia100f)
        XCTAssertFalse(proviaShort.isAdjusted)
        XCTAssertEqual(proviaShort.seconds, 120, accuracy: 0.001)
        let proviaLong = ExposureCalculator.computeReciprocity(meteredSeconds: 200, film: .provia100f)
        XCTAssertTrue(proviaLong.isAdjusted)
        XCTAssertEqual(proviaLong.seconds, 224, accuracy: 0.01)

        let ektShort = ExposureCalculator.computeReciprocity(meteredSeconds: 10, film: .ektachrome100)
        XCTAssertFalse(ektShort.isAdjusted)
        XCTAssertEqual(ektShort.seconds, 10, accuracy: 0.001)
        let ektLong = ExposureCalculator.computeReciprocity(meteredSeconds: 20, film: .ektachrome100)
        XCTAssertTrue(ektLong.isAdjusted)
        XCTAssertEqual(ektLong.seconds, pow(2.0, 1.25) * 10.0, accuracy: 0.01)

        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "kodak_vision3_500t"), .vision3_500t)
        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "kodak_gold_200"), .gold200)
        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "kodak_portra_400"), .portra400)
        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "fujifilm_provia_100f"), .provia100f)
        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "fujifilm_velvia_100"), .velvia50)
        XCTAssertEqual(FilmReciprocityProfile.recommended(forStockID: "kodak_ektachrome_100"), .ektachrome100)
    }

    func testDepthOfFieldAndHyperfocalPhysics() {
        let dof135 = ExposureCalculator.computeDepthOfField(focalLengthMM: 35, aperture: 8.0, subjectMeters: 2.0, format: .f135)
        XCTAssertEqual(dof135.hyperfocalMeters, 5.14, accuracy: 0.05)
        XCTAssertFalse(dof135.isInfinitySharp)
        XCTAssertLessThan(dof135.nearMeters, 2.0)
        XCTAssertNotNil(dof135.farMeters)
        XCTAssertGreaterThan(dof135.farMeters ?? 0, 2.0)

        let dofHyper = ExposureCalculator.computeDepthOfField(focalLengthMM: 35, aperture: 8.0, subjectMeters: dof135.hyperfocalMeters, format: .f135)
        XCTAssertTrue(dofHyper.isInfinitySharp)
        XCTAssertNil(dofHyper.farMeters)
        XCTAssertEqual(dofHyper.nearMeters, dof135.hyperfocalMeters * 0.5, accuracy: 0.08)

        let dof66 = ExposureCalculator.computeDepthOfField(focalLengthMM: 35, aperture: 8.0, subjectMeters: 2.0, format: .f6x6)
        XCTAssertEqual(dof66.circleOfConfusionMM, 0.050, accuracy: 0.0001)
        XCTAssertLessThan(dof66.hyperfocalMeters, dof135.hyperfocalMeters)

        XCTAssertEqual(ExposureCalculator.formatDistance(nil), "∞")
        XCTAssertEqual(ExposureCalculator.formatDistance(0.84), "0.84m")
        XCTAssertEqual(ExposureCalculator.formatDistance(5.14), "5.1m")
        XCTAssertEqual(ExposureCalculator.formatDistance(14.7), "15m")
    }

    func testOptimalOrientationMaximizesSensorUtilizationForAllFormats() {
        let portraitSensor = 0.75
        let landscapeSensor = 4.0 / 3.0
        for fmt in FilmFormat.allCases {
            if fmt.isSquare {
                XCTAssertFalse(fmt.optimalIsPortrait(forSensorAspect: portraitSensor))
                XCTAssertFalse(fmt.optimalIsPortrait(forSensorAspect: landscapeSensor))
                continue
            }
            XCTAssertTrue(fmt.optimalIsPortrait(forSensorAspect: portraitSensor), "\(fmt.rawValue) should prefer portrait on 3:4 sensor")
            XCTAssertFalse(fmt.optimalIsPortrait(forSensorAspect: landscapeSensor), "\(fmt.rawValue) should prefer landscape on 4:3 sensor")

            let pRatio = fmt.aspectRatio(isPortrait: true)
            let lRatio = fmt.aspectRatio(isPortrait: false)
            let pCovOnPortrait = min(pRatio / portraitSensor, portraitSensor / pRatio)
            let lCovOnPortrait = min(lRatio / portraitSensor, portraitSensor / lRatio)
            XCTAssertGreaterThan(pCovOnPortrait, lCovOnPortrait, "\(fmt.rawValue) portrait coverage must beat landscape on portrait sensor")

            let lCovOnLandscape = min(lRatio / landscapeSensor, landscapeSensor / lRatio)
            let pCovOnLandscape = min(pRatio / landscapeSensor, landscapeSensor / pRatio)
            XCTAssertGreaterThan(lCovOnLandscape, pCovOnLandscape, "\(fmt.rawValue) landscape coverage must beat portrait on landscape sensor")
        }
    }
}

#if os(iOS) && !canImport(LumaMeterCore)
extension ExposureCalculatorTests {
    func testPickUsesExistingStampAndPreservesOtherAnnotations() throws {
        var photo = DarkroomPhotoItem(source: "camera", originalFilename: "orig.jpg",
                                     developedFilename: "dev.jpg", recipe: DarkroomRecipe(),
                                     exifSummary: "", note: "黄昏", stamps: ["travel", "legacy"],
                                     customEmoji: "🍊")
        let original = photo
        photo.togglePick()
        XCTAssertTrue(photo.isPick)
        XCTAssertEqual(photo.stamps, ["travel", "legacy", "pick"])
        photo = try JSONDecoder().decode(DarkroomPhotoItem.self, from: JSONEncoder().encode(photo))
        photo.togglePick()
        XCTAssertEqual(photo, original)
        photo.stamps = ["pick", "pick"]
        photo.togglePick()
        XCTAssertNil(photo.stamps)
        XCTAssertFalse(photo.isPick)
    }
}
#endif

extension ExposureCalculatorTests {
    func testFilmBackSeparateFormatsAndAutomaticAdvance() throws {
        var counters = [String: FilmBack]()
        for format in FilmFormat.allCases {
            let key = FilmBack.key("portra", format)
            let capacity = format.rollCapacity ?? 50
            for _ in 1...capacity { counters[key, default: FilmBack()].expose(format) }
            XCTAssertEqual(counters[key]?.frame, capacity)
            counters[key]?.expose(format)
            XCTAssertEqual(counters[key]?.roll, format == .f4x5 ? 1 : 2)
            XCTAssertEqual(counters[key]?.frame, format == .f4x5 ? 51 : 1)
        }
        XCTAssertEqual(counters.count, FilmFormat.allCases.count)
        XCTAssertNil(counters[FilmBack.key("gold", .f135)])
        let loaded = try JSONDecoder().decode([String:FilmBack].self, from: JSONEncoder().encode(counters))
        XCTAssertEqual(loaded, counters)
    }

    func testFilmBackManualChangeAndCounters() {
        var back = FilmBack()
        back.reload()
        XCTAssertEqual(back.roll, 1)
        back.expose(.f6x6)
        XCTAssertEqual(back.counter(.f6x6), "01/12")
        back.reload()
        XCTAssertEqual(back.counter(.f6x6), "00/12")
        XCTAssertEqual(back.roll, 2)
        XCTAssertEqual(FilmFormat.f135.rollCapacity, 36)
        XCTAssertNil(FilmFormat.f4x5.rollCapacity)
    }

    func testWorkspaceShiftStaysBoundedAcrossOrientationChanges() {
        for source in [CGRect.null, .zero, .infinite, CGRect(x: -1200, y: -8000, width: 2600, height: 100)] {
            for target in [CGRect.zero, CGRect(x: 40, y: 20, width: 330, height: 80)] {
                for direction in [-1.0, 1.0] {
                    for sideways in [true, false] {
                        for slot in 0...3 {
                            let move = WorkspaceShift(from: source, to: target, direction: direction,
                                                      slot: CGFloat(slot), sideways: sideways)
                            XCTAssertTrue(abs(move.dx) <= 40 && abs(move.dy) <= 36)
                            XCTAssertTrue((0.94...1.035).contains(move.scale))
                        }
                    }
                }
            }
        }
        let box = CGRect(x: 0, y: 0, width: 300, height: 44)
        let next = WorkspaceShift(from: nil, to: box, direction: 1, slot: 2, sideways: false)
        let prev = WorkspaceShift(from: nil, to: box, direction: -1, slot: 2, sideways: false)
        XCTAssertGreaterThan(next.dx, 0)
        XCTAssertEqual(prev.dx, -next.dx)
    }

    func testHolidayReelFollowsLocalMidnight() throws {
        let date = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-28T16:01:00Z"))
        let shanghai = try XCTUnwrap(TimeZone(identifier:"Asia/Shanghai"))
        let utc = try XCTUnwrap(TimeZone(secondsFromGMT:0))
        XCTAssertEqual(ColorFilmFestival.detect(for: date, timeZone: shanghai), .yearEnd)
        XCTAssertNil(ColorFilmFestival.detect(for: date, timeZone: utc))
        // Preserve the existing lunar-first ordering when two celebrations coincide.
        let overlap = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-08-19T03:01:00Z"))
        XCTAssertEqual(ColorFilmFestival.detect(for: overlap, timeZone: shanghai), .qixi)
        let photoDay = try XCTUnwrap(ISO8601DateFormatter().date(from: "2025-08-19T03:01:00Z"))
        XCTAssertEqual(ColorFilmFestival.detect(for: photoDay, timeZone: shanghai), .worldPhotoDay)
    }

    func testHolidayReelIncludesLunarEveAndSkipsLeapMonths() throws {
        var lunar = Calendar(identifier: .chinese)
        lunar.timeZone = try XCTUnwrap(TimeZone(identifier:"Asia/Shanghai"))
        let start = try XCTUnwrap(ISO8601DateFormatter().date(from: "2020-01-01T04:00:00Z"))
        var eves = 0
        var leapMonths = 0
        for offset in 0..<7305 {
            let day = start.addingTimeInterval(Double(offset) * 86400)
            let info = lunar.dateComponents([.month, .day], from: day)
            if info.month == 1 && info.day == 1 && info.isLeapMonth != true {
                let previous = try XCTUnwrap(lunar.date(byAdding: .day, value: -1, to: day))
                XCTAssertEqual(ColorFilmFestival.detect(for: previous, timeZone: lunar.timeZone), .springFestival)
                XCTAssertEqual(ColorFilmFestival.detect(for: day, timeZone: lunar.timeZone), .springFestival)
                eves += 1
            }
            if info.isLeapMonth == true && [5, 7, 8].contains(info.month ?? 0) && info.day == (info.month == 8 ? 15 : info.month) {
                XCTAssertNotEqual(ColorFilmFestival.detect(for: day, timeZone: lunar.timeZone), info.month == 5 ? .dragonBoat : (info.month == 7 ? .qixi : .midAutumn))
                leapMonths += 1
            }
            if info.month == 8 && info.day == 15 && info.isLeapMonth != true {
                XCTAssertEqual(ColorFilmFestival.detect(for: day, timeZone: lunar.timeZone), .midAutumn)
            }
        }
        XCTAssertEqual(eves, 20)
        XCTAssertGreaterThan(leapMonths, 0)
    }
}

extension ExposureCalculatorTests {
    func testPhysicalOpticsAndCrops() {
        let basic = LensFocalLengths(wide: 26, ultraWide: 13)
        XCTAssertEqual(basic.available(wideLimit: 5).map(basic.focalLabel), ["13mm", "26mm", "52mm", "78mm"])
        let triple = LensFocalLengths(wide: 26, ultraWide: 13, telephoto: 77)
        XCTAssertEqual(triple.available(wideLimit: 8), [.ultraWide, .wide, .crop2, .telephoto])
        XCTAssertEqual(triple.zoomLabel(.telephoto), "3×")
        XCTAssertEqual(RearLens.telephoto.deviceZoom, 1)
        let long = LensFocalLengths(wide: 24, ultraWide: 13, telephoto: 120)
        XCTAssertEqual(long.available(wideLimit: 3).map(long.focalLabel), ["13mm","24mm","48mm","72mm","120mm"])
        let dual = LensFocalLengths(wide: 28, telephoto: 56)
        XCTAssertEqual(dual.available(wideLimit: 3), [.wide, .telephoto, .crop3])
        XCTAssertEqual(LensFocalLengths.calibrated(nominal: 24, horizontalFOV: 0, aspect: 1), 24)
        XCTAssertNil(LensFocalLengths.calibrated(nominal: .nan, horizontalFOV: 180, aspect: 1))
        XCTAssertEqual(LensFocalLengths.calibrated(nominal: 0, horizontalFOV: 67.3, aspect: 4.0/3) ?? 0, 26, accuracy: 0.1)
    }

    func testVariableApertureRange() {
        XCTAssertEqual(HardwareAperture.stops(minimum: 1.8, maximum: 1.8, recommended: [1.8]), [])
        XCTAssertEqual(HardwareAperture.stops(minimum: 1.4, maximum: 4, recommended: [2,1.4,2,4,5,.nan,0]), [1.4,2,4])
        XCTAssertEqual(HardwareAperture.stops(minimum: 2, maximum: 4, recommended: []), [2,4])
    }
}

extension ExposureCalculatorTests {
    func testProLimitsAndNonstandardStops() {
        let iso = ProExposureStops.iso(minimum: 34.3, maximum: 4081.92)
        XCTAssertEqual(iso.first, 35)
        XCTAssertEqual(iso.last, 4081)
        XCTAssertTrue(iso.contains(200))
        XCTAssertEqual(iso, Array(Set(iso)).sorted())
        let times = ProExposureStops.shutter(minimum: 1 / 7411, maximum: 0.3125)
        XCTAssertTrue(times.contains(1 / 125))
        XCTAssertEqual(times.first, 1 / 7411)
        XCTAssertEqual(times.last, 0.3125)
        XCTAssertTrue(ProExposureStops.iso(minimum: 45, maximum: 44).isEmpty)
        XCTAssertTrue(ProExposureStops.shutter(minimum: .nan, maximum: 1).isEmpty)
    }
}

#if os(iOS) && !SWIFT_PACKAGE
import CoreImage
import UIKit
extension ExposureCalculatorTests {
    func testJournalMoodAndLightCountAsNotes() throws {
        var photo = DarkroomPhotoItem(source: "camera", originalFilename: "a.jpg", developedFilename: "b.jpg",
                                     recipe: DarkroomRecipe(), exifSummary: "")
        XCTAssertFalse(photo.hasJournalEntry)
        photo.mood = FilmMoodOption.calm.rawValue
        XCTAssertTrue(photo.hasJournalEntry)
        photo.mood = nil
        photo.weather = FilmWeatherOption.rainy.rawValue
        XCTAssertTrue(photo.hasJournalEntry)
        let recovered = try JSONDecoder().decode(DarkroomPhotoItem.self, from: JSONEncoder().encode(photo))
        XCTAssertEqual(recovered.resolvedWeather, .rainy)
    }

    func testLatentRailAndPartialRollRegistration() throws {
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f6x6
        recipe.syncFilmEdgeToFormat()
        var old = DarkroomPhotoItem(source: "camera", originalFilename: "a", developedFilename: "b",
                                    recipe: recipe, exifSummary: "")
        old.frameNumber = 44
        XCTAssertEqual(old.edgeFrame, 44)
        var back = FilmBack()
        for _ in 0..<3 { back.expose(.f6x6) }
        old.exposedBack = back
        back.reload()
        var current = old
        current.id = UUID()
        current.frameNumber = 45
        current.exposedBack = back.nextExposure(.f6x6)
        XCTAssertEqual(current.edgeFrame, 1)
        XCTAssertEqual(back.frame, 0)
        XCTAssertNil(back.nextExposure(.f4x5))
        let restored = try JSONDecoder().decode(DarkroomPhotoItem.self, from: JSONEncoder().encode(current))
        XCTAssertEqual(restored.exposedBack?.roll, 2)
        XCTAssertEqual(TableFilm(restored, mode: .developed).number, 1)
        XCTAssertEqual(BenchLayout(items: [restored, old], mode: .film, linked: true,
                                   size: CGSize(width: 320, height: 600)).runs.count, 2)
        for id in ["kodak_portra_400", "fujifilm_velvia_100"] {
            let print = try XCTUnwrap(FilmEdgePrint(stock: id, frame: 1, layout: recipe.filmEdgeLayout, positive: false))
            XCTAssertEqual(print.bytes.count, 2 + 2 * FactoryTape.band * FactoryTape.width)
            XCTAssertTrue(print.bytes.dropFirst(2).contains { $0 > 90 })
            XCTAssertTrue(print.bytes.dropFirst(2).contains { $0 > 5 && $0 < 80 })
        }
    }

    func testTableHighlightModesAndCacheIsolation() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        let map = DarkroomLibraryStore.highlightURL(for: url)
        defer {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.removeItem(at: map)
        }
        let cs = try XCTUnwrap(CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3))
        let sRGB = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let ctx = CIContext()
        let rect = CGRect(x: 0, y: 0, width: 360, height: 240)
        func field(_ value: CGFloat) -> CIImage {
            CIImage(color: CIColor(red: value, green: value, blue: value, alpha: 1, colorSpace: cs)!).cropped(to: rect)
        }
        let bright = field(0.63).cropped(to: CGRect(x: 180, y: 0, width: 180, height: 240))
        let test = bright.composited(over: field(0.045))
        try XCTUnwrap(ctx.pngRepresentation(of: test, format: .RGBA8, colorSpace: sRGB)).write(to: url)
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f135
        recipe.filmEdgeEnabled = false
        recipe.isFormatPortrait = false
        let item = DarkroomPhotoItem(source: "camera", originalFilename: "a", developedFilename: "b",
                                     recipe: recipe, exifSummary: "")
        let frame = TableFilm(item, mode: .developed)
        func sample(_ image: CGImage, _ x: CGFloat, _ y: CGFloat) -> Float {
            let input = CIImage(cgImage: image)
            var rgb = [Float](repeating: 0, count: 4)
            let bounds = CGRect(x: floor(x * input.extent.width), y: floor(y * input.extent.height), width: 1, height: 1)
            ctx.render(input, toBitmap: &rgb, rowBytes: 16, bounds: bounds, format: .RGBAf, colorSpace: cs)
            return rgb[1]
        }
        var images = [CGImage]()
        for mode in [TableHighlights.standard, .natural, .vivid] {
            let result = await BenchRenderer.shared.render(frame, file: url, revision: 0, large: false, hdrLevel: 5, highlights: mode)
            images.append(try XCTUnwrap(result))
        }
        let light = images.map { sample($0, 0.75, 0.50) }
        XCTAssertGreaterThan(light[1], light[0] + 0.05)
        XCTAssertGreaterThan(light[2], light[1] + 0.36)
        XCTAssertGreaterThan(light[2], 1.20)
        for image in images.dropFirst() {
            XCTAssertEqual(sample(image, 0.25, 0.5), sample(images[0], 0.25, 0.5), accuracy: 0.002)
            XCTAssertEqual(sample(image, 0.3, 0.01), sample(images[0], 0.3, 0.01), accuracy: 0.002)
        }
        try XCTUnwrap(ctx.pngRepresentation(of: field(0.6), format: .RGBA8, colorSpace: sRGB)).write(to: map)
        let tagged = await BenchRenderer.shared.render(frame, file: url, revision: 1, large: false, hdrLevel: 5)
        let enhanced = try XCTUnwrap(tagged)
        XCTAssertGreaterThan(sample(enhanced, 0.75, 0.50), light[2])
        XCTAssertEqual(sample(enhanced, 0.25, 0.50), sample(images[0], 0.25, 0.5), accuracy: 0.002)
    }

    func testOriginalHDRHighlightMap() async throws {
        let ctx = CIContext()
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.itur_2100_HLG))
        let linear = try XCTUnwrap(CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3))
        let white = CIColor(red: 2.8, green: 2.8, blue: 2.8, alpha: 1, colorSpace: linear)!
        let field = CIImage(color: white).cropped(to: CGRect(x: 0, y: 0, width: 256, height: 192))
        let source = try ctx.heif10Representation(of: field, colorSpace: space)
        let bytes = await BenchRenderer.shared.highlightMap(from: source)
        let png = try XCTUnwrap(bytes)
        let decoded = try XCTUnwrap(CIImage(data: png))
        XCTAssertEqual(decoded.extent.width, 256)
        var rgba = [Float](repeating: 0, count: 4)
        ctx.render(decoded, toBitmap: &rgba, rowBytes: 16, bounds: CGRect(x: 10,y: 10,width: 1,height: 1),
                   format: .RGBAf, colorSpace: linear)
        XCTAssertGreaterThan(rgba[0], 0.1)
    }

    func testHDRFilmGateAndHighlights() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        let white = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 640, height: 480))
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let ctx = CIContext()
        let encoded = try XCTUnwrap(ctx.pngRepresentation(of: white, format: .RGBA8, colorSpace: space))
        try encoded.write(to: file)
        let noMap = await BenchRenderer.shared.highlightMap(from: encoded)
        XCTAssertNil(noMap)
        var recipe = DarkroomRecipe()
        recipe.filmFormat = .f135
        recipe.filmEdgeEnabled = false
        var item = DarkroomPhotoItem(source: "camera", originalFilename: "orig", developedFilename: "dev",
                                     recipe: recipe, exifSummary: "")
        for portrait in [true, false] {
            item.recipe.isFormatPortrait = portrait
            let film = TableFilm(item, mode: .developed)
            let area = film.imageArea(in: film.dimensions)
            XCTAssertGreaterThan(min(area.minX, area.minY), 0)
            XCTAssertEqual(area.width < area.height, portrait)
            let hdr = await BenchRenderer.shared.render(film, file: file, revision: 0, large: true, hdrLevel: 5)
            let image = try XCTUnwrap(hdr)
            XCTAssertEqual(image.bitsPerComponent, 16)
            if #available(iOS 26, *) {
                XCTAssertGreaterThan(image.calculatedContentHeadroom, 1.2)
                let rail = try XCTUnwrap(image.cropping(to: CGRect(x: 0, y: 0, width: 6, height: 6)))
                XCTAssertLessThanOrEqual(rail.calculatedContentHeadroom, 1.01)
            }
        }
    }
}
#endif
