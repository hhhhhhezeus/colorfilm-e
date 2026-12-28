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
}
