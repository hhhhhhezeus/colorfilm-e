import assert from 'node:assert/strict';
import {
  APERTURES,
  SHUTTERS,
  ISOS,
  EV_COMPS,
  calculateExposure,
  matchManualShutter,
  matchManualAperture,
  evToZone,
  compareZones,
  analyzeImageData,
  applyMonochromeOverlay,
  applyZebraOverlay,
  applyFalseColorOverlay,
  computeReciprocity,
  generateEquivalentPairs
} from './optics.js';

function idxAperture(val) {
  const i = APERTURES.findIndex((a) => a.value === val);
  assert.notEqual(i, -1, `Aperture ${val} should exist`);
  return i;
}
function idxShutter(label) {
  const i = SHUTTERS.findIndex((s) => s.label === label);
  assert.notEqual(i, -1, `Shutter ${label} should exist`);
  return i;
}
function idxISO(val) {
  const i = ISOS.indexOf(val);
  assert.notEqual(i, -1, `ISO ${val} should exist`);
  return i;
}
function idxComp(val) {
  const i = EV_COMPS.findIndex((c) => Math.abs(c.value - val) < 0.01);
  assert.notEqual(i, -1, `EV Comp ${val} should exist`);
  return i;
}

// 1. Scale integrity checks
assert.equal(APERTURES.length, 31, 'APERTURES should have 31 1/3-stop entries');
assert.equal(SHUTTERS.length, 55, 'SHUTTERS should have 55 1/3-stop entries');
assert.equal(ISOS.length, 31, 'ISOS should have 31 1/3-stop entries');
assert.equal(EV_COMPS.length, 19, 'EV_COMPS should have 19 entries (-3.0 to +3.0)');

// 2. Sunny 16 Rule: EV100 = 15, ISO 100, f/16 -> 1/100 or 1/125
{
  const res = calculateExposure({
    mode: 'A',
    ev100: 15,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(16),
    evCompIndex: idxComp(0)
  });
  assert.equal(res.shutter.label, '1/125', `Sunny 16 at f/16 ISO100 should pick ~1/125 (got ${res.shutter.label})`);
  assert.equal(res.warning, null);
}

// 3. EV Compensation sign convention:
// Positive evComp (+1.0) = brighter image = MORE exposure = LOWER targetEV = SLOWER shutter
{
  const base = calculateExposure({
    mode: 'A',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(4.0),
    evCompIndex: idxComp(0)
  });
  const plus1 = calculateExposure({
    mode: 'A',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(4.0),
    evCompIndex: idxComp(1.0)
  });
  assert.ok(plus1.targetEV < base.targetEV, 'Positive evComp must lower targetEV');
  assert.ok(Math.abs((base.targetEV - plus1.targetEV) - 1.0) < 0.01);
  assert.ok(plus1.shutter.seconds > base.shutter.seconds, '+1 EV comp must give slower shutter (more light)');
}

// 4. Shutter Priority (S) & Overflow warning
{
  const res = calculateExposure({
    mode: 'S',
    ev100: 12,
    isoIndex: idxISO(400),
    shutterIndex: idxShutter('1/500'),
    evCompIndex: idxComp(0)
  });
  // sceneEVAtISO = 12 + 2 = 14; t = 1/500 => N^2 = 2^14 / 500 = 32.768 => N ≈ 5.72 => f/5.6
  assert.equal(res.aperture.label, '5.6');

  const darkWarn = calculateExposure({
    mode: 'S',
    ev100: 2,
    isoIndex: idxISO(100),
    shutterIndex: idxShutter('1/1000'),
    evCompIndex: idxComp(0)
  });
  assert.equal(darkWarn.warning, 'under', 'Extreme dark S-mode should warn underexposure');
  assert.ok(darkWarn.overflowStops > 1);
}

// 5. Program Mode (P) and Program Shift (P*)
{
  const pBase = calculateExposure({
    mode: 'P',
    ev100: 13,
    isoIndex: idxISO(100),
    evCompIndex: idxComp(0),
    programShiftSteps: 0
  });
  const pShifted = calculateExposure({
    mode: 'P',
    ev100: 13,
    isoIndex: idxISO(100),
    evCompIndex: idxComp(0),
    programShiftSteps: 3 // +1 stop narrower aperture, -1 stop faster? Wait: +shift narrows f/, slows t
  });
  assert.equal(pBase.isProgramShifted, false);
  assert.equal(pShifted.isProgramShifted, true);
  assert.ok(pShifted.apertureIndex > pBase.apertureIndex, 'Positive shift closes aperture down');
  assert.ok(pShifted.shutterIndex < pBase.shutterIndex, 'Positive shift slows shutter to preserve EV');
  assert.ok(Math.abs(pShifted.setEV - pBase.setEV) < 0.25, 'Program shift preserves total EV');
}

// 6. Manual Mode (M) deltaEV sign & one-tap Match helper
{
  // Scene EV100=12, ISO 100 => target setEV = 12
  // Set f/8 (AV=6) @ 1/125 (TV=6.97) => setEV ≈ 12.97 => darker than scene => deltaEV < 0
  const mDark = calculateExposure({
    mode: 'M',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(8.0),
    shutterIndex: idxShutter('1/125')
  });
  assert.ok(mDark.deltaEV < -0.7, `Underexposed M setting must have negative deltaEV (got ${mDark.deltaEV})`);

  // Match shutter for f/8 @ EV12 ISO 100 -> t = 64/4096 = 1/64 -> 1/60
  const matchedS = matchManualShutter(12, 100, idxAperture(8.0));
  assert.equal(SHUTTERS[matchedS].label, '1/60');
  const mMatched = calculateExposure({
    mode: 'M',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(8.0),
    shutterIndex: matchedS
  });
  assert.ok(Math.abs(mMatched.deltaEV) < 0.2, `Matched shutter should zero deltaEV (got ${mMatched.deltaEV})`);

  const matchedA = matchManualAperture(12, 100, idxShutter('1/60'));
  assert.equal(APERTURES[matchedA].label, '8.0');
}

// 7. Ansel Adams Zone System & A/B dynamic range comparison
{
  const zV = evToZone(12, 12);
  assert.equal(zV.index, 5);
  assert.equal(zV.roman, 'V');

  const zIII = evToZone(10, 12);
  assert.equal(zIII.index, 3);
  assert.equal(zIII.roman, 'III');

  const zVIII = evToZone(15, 12);
  assert.equal(zVIII.index, 8);
  assert.equal(zVIII.roman, 'VIII');

  const cmpSlide = compareZones(10, 14.5);
  assert.equal(cmpSlide.deltaEV, 4.5);
  assert.equal(cmpSlide.slideOk, true);
  assert.equal(cmpSlide.negativeOk, true);

  const cmpWide = compareZones(8, 17.5);
  assert.equal(cmpWide.slideOk, false);
  assert.equal(cmpWide.negativeOk, false);
  assert.equal(cmpWide.digitalOk, true);
}

// 8. Pixel-level metering across all 4 modes on a high-contrast synthetic frame
{
  const w = 100;
  const h = 100;
  const buf = new Uint8ClampedArray(w * h * 4);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const idx = (y * w + x) * 4;
      // Dark background (RGB 30), bright center patch (RGB 160), blazing top-right highlight (RGB 250)
      let v = 30;
      const inCenter = Math.hypot(x - 50, y - 50) < 22;
      const inCorner = x > 75 && y < 25;
      if (inCorner) v = 250;
      else if (inCenter) v = 160;
      buf[idx] = v;
      buf[idx + 1] = v;
      buf[idx + 2] = v;
      buf[idx + 3] = 255;
    }
  }
  const img = { data: buf, width: w, height: h };
  const spotCenter = analyzeImageData(img, {
    sceneBaseEV100: 12,
    meteringMode: 'spot',
    spotPos: { x: 0.5, y: 0.5 }
  });
  const spotDark = analyzeImageData(img, {
    sceneBaseEV100: 12,
    meteringMode: 'spot',
    spotPos: { x: 0.1, y: 0.9 }
  });
  const matrix = analyzeImageData(img, { sceneBaseEV100: 12, meteringMode: 'matrix' });
  const center = analyzeImageData(img, { sceneBaseEV100: 12, meteringMode: 'center' });
  const highlight = analyzeImageData(img, { sceneBaseEV100: 12, meteringMode: 'highlight' });

  assert.ok(spotCenter.evSpot > spotDark.evSpot + 2.5, 'Spot on bright center must be much brighter than dark corner');
  assert.ok(center.measuredEV100 > matrix.measuredEV100, 'Center-weighted should read brighter than matrix when center is bright');
  assert.ok(highlight.measuredEV100 > matrix.measuredEV100, 'Highlight-weighted should read higher to protect the bright patch');
  assert.equal(matrix.histogram.length, 64);

  // Verify overlays mutate pixel buffer cleanly without throwing
  const zebraCopy = { data: new Uint8ClampedArray(buf), width: w, height: h };
  applyZebraOverlay(zebraCopy, 95, 2);
  const cornerIdx = (10 * w + 85) * 4;
  assert.ok(zebraCopy.data[cornerIdx] !== 250 || zebraCopy.data[cornerIdx + 2] !== 250, 'Zebra must mark bright corner pixels');

  const fcCopy = { data: new Uint8ClampedArray(buf), width: w, height: h };
  applyFalseColorOverlay(fcCopy);
  // Highlight corner (IRE > 94) should become Signal Red #E53935 (229, 57, 53)
  assert.equal(fcCopy.data[cornerIdx], 229);
  assert.equal(fcCopy.data[cornerIdx + 1], 57);
  assert.equal(fcCopy.data[cornerIdx + 2], 53);

  // Monochrome overlay produces strict grayscale (R === G === B)
  const monoCopy = { data: new Uint8ClampedArray(buf), width: w, height: h };
  monoCopy.data[0] = 220; monoCopy.data[1] = 80; monoCopy.data[2] = 30;
  applyMonochromeOverlay(monoCopy);
  assert.equal(monoCopy.data[0], monoCopy.data[1]);
  assert.equal(monoCopy.data[1], monoCopy.data[2]);
}

// 9. Filter/ND factor compensation sign & Calibration offset
{
  const clear = calculateExposure({
    mode: 'A',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(4.0),
    evCompIndex: idxComp(0),
    filterStops: 0
  });
  const nd8 = calculateExposure({
    mode: 'A',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(4.0),
    evCompIndex: idxComp(0),
    filterStops: 3.0 // ND8 blocks 3 stops -> film sees EV9 -> 8x slower shutter
  });
  assert.equal(nd8.effectiveEV100, 9);
  const ratio = nd8.shutter.seconds / clear.shutter.seconds;
  assert.ok(ratio > 7.2 && ratio < 8.8, `ND8 (+3 stops) should slow shutter ~8x (got ${ratio.toFixed(2)}x)`);

  const calibrated = calculateExposure({
    mode: 'A',
    ev100: 12,
    isoIndex: idxISO(100),
    apertureIndex: idxAperture(4.0),
    calibrationEV: 0.5
  });
  assert.equal(calibrated.effectiveEV100, 12.5);
  assert.equal(calculateExposure({ mode: 'A', ev100: 3.5 }).isLowLightWarning, true);
  assert.equal(calculateExposure({ mode: 'A', ev100: 8.5 }).isLowLightWarning, false);
}

// 10. Camera Body Limits (Leica M caps shutter at 1/1000 and aperture f/1.4 - f/16)
{
  const res = calculateExposure({
    mode: 'A',
    ev100: 16,
    isoIndex: idxISO(400),
    apertureIndex: idxAperture(1.0), // should clamp to f/1.4
    cameraProfileId: 'leicaM'
  });
  assert.equal(res.aperture.label, '1.4', 'Leica M should clamp f/1.0 up to f/1.4');
  assert.equal(res.shutter.label, '1/1000', 'Leica M should cap shutter at 1/1000');
  assert.equal(res.warning, 'over', 'Leica M should warn overexposure when ideal shutter exceeds 1/1000');
}

// 11. Film Reciprocity Failure math
{
  const p400 = computeReciprocity(4.0, 'portra400');
  assert.equal(p400.isAdjusted, true);
  assert.ok(Math.abs(p400.compensatedSeconds - Math.pow(4.0, 1.35)) < 0.01);

  const hp5 = computeReciprocity(10.0, 'hp5');
  assert.ok(Math.abs(hp5.compensatedSeconds - Math.pow(10.0, 1.31)) < 0.01);

  const acrosShort = computeReciprocity(60.0, 'acros');
  assert.equal(acrosShort.isAdjusted, false, 'Acros II needs no reciprocity compensation <= 120s');
  const acrosLong = computeReciprocity(150.0, 'acros');
  assert.equal(acrosLong.isAdjusted, true);

  const velviaMid = computeReciprocity(3.0, 'velvia50');
  assert.ok(Math.abs(velviaMid.compensatedSeconds - 3.0 * 1.26) < 0.01);
  const velviaLong = computeReciprocity(10.0, 'velvia50');
  assert.ok(Math.abs(velviaLong.compensatedSeconds - Math.pow(10.0, 1.42)) < 0.01);
}

// 12. Simultaneous Equivalent Exposure Strip invariance
{
  const pairs = generateEquivalentPairs({
    centerApertureIndex: idxAperture(4.0),
    centerShutterIndex: idxShutter('1/250'),
    cameraProfileId: 'full',
    count: 5
  });
  assert.equal(pairs.length, 5, 'Should return 5 adjacent full-stop pairs');
  const centerEV = Math.log2((4.0 * 4.0) / (1 / 250));
  for (const p of pairs) {
    const N = APERTURES[p.apertureIndex].value;
    const t = SHUTTERS[p.shutterIndex].seconds;
    const ev = Math.log2((N * N) / t);
    assert.ok(Math.abs(ev - centerEV) < 0.25, `Equivalent pair f/${N} ${SHUTTERS[p.shutterIndex].label} must preserve EV`);
  }
  const slowPair = generateEquivalentPairs({
    centerApertureIndex: idxAperture(16),
    centerShutterIndex: idxShutter('1/15'),
    count: 3
  });
  assert.ok(slowPair.some((p) => p.isSlowHandhold), 'Should flag slow handhold shutter speeds');
}

console.log('ALL OPTICS TESTS PASSED (12/12 suites)');
