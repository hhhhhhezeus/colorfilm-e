/**
 * LumaMeter (光尺) — Exact ISO 2720 / APEX Exposure & Metering Optics Engine
 * Self-contained ES Module shared by the interactive preview and verified by unit tests.
 */

export const APERTURES = [
  { value: 1.0, label: '1.0' },
  { value: 1.1, label: '1.1' },
  { value: 1.2, label: '1.2' },
  { value: 1.4, label: '1.4' },
  { value: 1.6, label: '1.6' },
  { value: 1.8, label: '1.8' },
  { value: 2.0, label: '2.0' },
  { value: 2.2, label: '2.2' },
  { value: 2.5, label: '2.5' },
  { value: 2.8, label: '2.8' },
  { value: 3.2, label: '3.2' },
  { value: 3.5, label: '3.5' },
  { value: 4.0, label: '4.0' },
  { value: 4.5, label: '4.5' },
  { value: 5.0, label: '5.0' },
  { value: 5.6, label: '5.6' },
  { value: 6.3, label: '6.3' },
  { value: 7.1, label: '7.1' },
  { value: 8.0, label: '8.0' },
  { value: 9.0, label: '9.0' },
  { value: 10, label: '10' },
  { value: 11, label: '11' },
  { value: 13, label: '13' },
  { value: 14, label: '14' },
  { value: 16, label: '16' },
  { value: 18, label: '18' },
  { value: 20, label: '20' },
  { value: 22, label: '22' },
  { value: 25, label: '25' },
  { value: 29, label: '29' },
  { value: 32, label: '32' }
];

export const SHUTTERS = [
  { seconds: 30, label: '30"' },
  { seconds: 25, label: '25"' },
  { seconds: 20, label: '20"' },
  { seconds: 15, label: '15"' },
  { seconds: 13, label: '13"' },
  { seconds: 10, label: '10"' },
  { seconds: 8, label: '8"' },
  { seconds: 6, label: '6"' },
  { seconds: 5, label: '5"' },
  { seconds: 4, label: '4"' },
  { seconds: 3.2, label: '3.2"' },
  { seconds: 2.5, label: '2.5"' },
  { seconds: 2, label: '2"' },
  { seconds: 1.6, label: '1.6"' },
  { seconds: 1.3, label: '1.3"' },
  { seconds: 1, label: '1"' },
  { seconds: 0.8, label: '0.8"' },
  { seconds: 0.6, label: '0.6"' },
  { seconds: 0.5, label: '0.5"' },
  { seconds: 0.4, label: '0.4"' },
  { seconds: 1 / 3, label: '1/3' },
  { seconds: 1 / 4, label: '1/4' },
  { seconds: 1 / 5, label: '1/5' },
  { seconds: 1 / 6, label: '1/6' },
  { seconds: 1 / 8, label: '1/8' },
  { seconds: 1 / 10, label: '1/10' },
  { seconds: 1 / 13, label: '1/13' },
  { seconds: 1 / 15, label: '1/15' },
  { seconds: 1 / 20, label: '1/20' },
  { seconds: 1 / 25, label: '1/25' },
  { seconds: 1 / 30, label: '1/30' },
  { seconds: 1 / 40, label: '1/40' },
  { seconds: 1 / 50, label: '1/50' },
  { seconds: 1 / 60, label: '1/60' },
  { seconds: 1 / 80, label: '1/80' },
  { seconds: 1 / 100, label: '1/100' },
  { seconds: 1 / 125, label: '1/125' },
  { seconds: 1 / 160, label: '1/160' },
  { seconds: 1 / 200, label: '1/200' },
  { seconds: 1 / 250, label: '1/250' },
  { seconds: 1 / 320, label: '1/320' },
  { seconds: 1 / 400, label: '1/400' },
  { seconds: 1 / 500, label: '1/500' },
  { seconds: 1 / 640, label: '1/640' },
  { seconds: 1 / 800, label: '1/800' },
  { seconds: 1 / 1000, label: '1/1000' },
  { seconds: 1 / 1250, label: '1/1250' },
  { seconds: 1 / 1600, label: '1/1600' },
  { seconds: 1 / 2000, label: '1/2000' },
  { seconds: 1 / 2500, label: '1/2500' },
  { seconds: 1 / 3200, label: '1/3200' },
  { seconds: 1 / 4000, label: '1/4000' },
  { seconds: 1 / 5000, label: '1/5000' },
  { seconds: 1 / 6400, label: '1/6400' },
  { seconds: 1 / 8000, label: '1/8000' }
];

export const ISOS = [
  25, 32, 40, 50, 64, 80, 100, 125, 160, 200,
  250, 320, 400, 500, 640, 800, 1000, 1250, 1600, 2000,
  2500, 3200, 4000, 5000, 6400, 8000, 10000, 12800, 16000, 20000, 25600
];

export const EV_COMPS = Array.from({ length: 19 }, (_, idx) => {
  const val = Number(((idx - 9) / 3).toFixed(1));
  return {
    value: val,
    label: val === 0 ? '0.0' : val > 0 ? `+${val.toFixed(1)}` : val.toFixed(1)
  };
});

export const ZONE_ROMANS = ['0', 'I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X'];

export const ZONE_DESCRIPTIONS = [
  '纯黑无细节（死黑）',
  '极暗微弱影调，无纹理',
  '深阴影，隐约可见轮廓',
  '暗部纹理基准（深色衣物/树干）',
  '暗调皮肤、树荫与浅阴影',
  '18% 标准中灰（测光表基准）',
  '亮部肤色质感、浅灰墙面',
  '浅色衣物、亮灰建筑立面',
  '高光质感极限（雪面纹理/白墙）',
  '近乎纯白，仅余极微弱层次',
  '纯白高光溢出（死白）'
];

export const METERING_LABELS = {
  matrix: '评价测光',
  center: '中央重点',
  spot: '点测光',
  highlight: '高光重点'
};

export const FRAMELINES = [
  { id: '24', label: '24mm', ratio: 1.0, cropDesc: '全画幅基准' },
  { id: '28', label: '28mm', ratio: 24 / 28, cropDesc: '人文经典广角' },
  { id: '35', label: '35mm', ratio: 24 / 35, cropDesc: '旁轴黄金视角' },
  { id: '50', label: '50mm', ratio: 24 / 50, cropDesc: '标准人眼透视' },
  { id: '85', label: '85mm', ratio: 24 / 85, cropDesc: '经典人像中长焦' }
];

// Camera body mechanical gear limits (prevents impossible readings on vintage bodies)
// Indices correspond to APERTURES (0=f/1.0 .. 30=f/32) and SHUTTERS (0=30" .. 54=1/8000)
export const CAMERA_PROFILES = [
  {
    id: 'full',
    name: '全范围机身',
    short: '全范围',
    spec: 'f/1.0–f/32 · 30"–1/8000',
    minApertureIndex: 0,
    maxApertureIndex: 30,
    minShutterIndex: 0,
    maxShutterIndex: 54
  },
  {
    id: 'leicaM',
    name: 'Leica M 经典旁轴',
    short: 'Leica M',
    spec: 'f/1.4–f/16 · 1"–1/1000',
    minApertureIndex: 3,   // f/1.4
    maxApertureIndex: 24,  // f/16
    minShutterIndex: 15,   // 1"
    maxShutterIndex: 45    // 1/1000
  },
  {
    id: 'nikonFM2',
    name: 'Nikon FM2 机械单反',
    short: 'FM2',
    spec: 'f/1.4–f/22 · 1"–1/4000',
    minApertureIndex: 3,   // f/1.4
    maxApertureIndex: 27,  // f/22
    minShutterIndex: 15,   // 1"
    maxShutterIndex: 51    // 1/4000
  },
  {
    id: 'hasselblad',
    name: '哈苏 500C/M 中画幅',
    short: '500C/M',
    spec: 'f/2.8–f/22 · 1"–1/500',
    minApertureIndex: 9,   // f/2.8
    maxApertureIndex: 27,  // f/22
    minShutterIndex: 15,   // 1"
    maxShutterIndex: 42    // 1/500
  }
];

// Optical filter & ND factor presets (positive stops block light -> slower shutter)
export const FILTER_PRESETS = [
  { id: 'none', label: '无滤镜', short: '无', stops: 0 },
  { id: 'y2', label: '黄镜 Y2', short: 'Y2', stops: 1.0 },
  { id: 'o2', label: '橙镜 O2', short: 'O2', stops: 2.0 },
  { id: 'r25', label: '红镜 R25', short: 'R25', stops: 3.0 },
  { id: 'nd8', label: 'ND8', short: 'ND8', stops: 3.0 },
  { id: 'nd64', label: 'ND64', short: 'ND64', stops: 6.0 },
  { id: 'nd1000', label: 'ND1000', short: 'ND1K', stops: 10.0 }
];

// Film stock reciprocity failure profiles (Schwarzschild law & datasheet curves)
export const FILM_PROFILES = [
  { id: 'none', name: '数码 / 无倒易律修正', short: '数码', note: '无长曝补偿' },
  { id: 'portra400', name: 'Kodak Portra 400', short: 'Portra 400', note: '>1" 按 t^1.35' },
  { id: 'trix400', name: 'Kodak Tri-X 400', short: 'Tri-X', note: '>1" 按 t^1.54' },
  { id: 'hp5', name: 'Ilford HP5+ 400', short: 'HP5+', note: '>1" 按 t^1.31' },
  { id: 'fp4', name: 'Ilford FP4+ 125', short: 'FP4+', note: '>1" 按 t^1.26' },
  { id: 'acros', name: 'Fuji Acros 100 II', short: 'Acros II', note: '≤120" 免补偿' },
  { id: 'velvia50', name: 'Fuji Velvia 50', short: 'Velvia 50', note: '2–4"×1.26 · ≥4" t^1.42' }
];

export function getCameraProfile(profileId = 'full') {
  return CAMERA_PROFILES.find((p) => p.id === profileId) || CAMERA_PROFILES[0];
}

export function getFilmProfile(filmId = 'none') {
  return FILM_PROFILES.find((f) => f.id === filmId) || FILM_PROFILES[0];
}

export function formatSeconds(seconds) {
  if (!Number.isFinite(seconds) || seconds <= 0) return '--';
  if (seconds < 0.75) {
    const denom = Math.max(1, Math.round(1 / seconds));
    return `1/${denom}`;
  }
  if (seconds < 10) return `${seconds.toFixed(1).replace(/\.0$/, '')}"`;
  if (seconds < 60) return `${Math.round(seconds)}"`;
  const total = Math.round(seconds);
  const mins = Math.floor(total / 60);
  const secs = total % 60;
  if (mins < 60) return secs === 0 ? `${mins}m` : `${mins}m${secs}s`;
  const hrs = Math.floor(mins / 60);
  const remM = mins % 60;
  return remM === 0 ? `${hrs}h` : `${hrs}h${remM}m`;
}

/**
 * Film reciprocity failure calculator.
 * Returns { compensatedSeconds, isAdjusted, label, factor }.
 */
export function computeReciprocity(meteredSeconds, filmId = 'none') {
  const safeT = Math.max(0.0001, meteredSeconds);
  let compensated = safeT;

  switch (filmId) {
    case 'portra400':
      if (safeT > 1.0) compensated = Math.pow(safeT, 1.35);
      break;
    case 'trix400':
      if (safeT > 1.0) compensated = Math.pow(safeT, 1.54);
      break;
    case 'hp5':
      if (safeT > 1.0) compensated = Math.pow(safeT, 1.31);
      break;
    case 'fp4':
      if (safeT > 1.0) compensated = Math.pow(safeT, 1.26);
      break;
    case 'acros':
      // Acros II famously requires no compensation up to 120s
      if (safeT > 120.0) compensated = safeT * 1.41;
      break;
    case 'velvia50':
      if (safeT >= 4.0) compensated = Math.pow(safeT, 1.42);
      else if (safeT >= 2.0) compensated = safeT * 1.26;
      break;
    case 'none':
    default:
      break;
  }

  const isAdjusted = compensated > safeT * 1.03;
  return {
    meteredSeconds: safeT,
    compensatedSeconds: compensated,
    isAdjusted,
    factor: compensated / safeT,
    label: formatSeconds(compensated)
  };
}

export const clamp = (v, min, max) => Math.max(min, Math.min(max, v));

export const formatEV = (val, showPlus = false) => {
  const rounded = Math.abs(val) < 0.05 ? 0 : val;
  if (rounded === 0) return '0.0';
  return `${rounded > 0 && showPlus ? '+' : ''}${rounded.toFixed(1)}`;
};

/**
 * Find nearest aperture index using logarithmic (stop-space) distance within bounds.
 */
export function nearestApertureIndex(targetF, minIdx = 0, maxIdx = APERTURES.length - 1) {
  const targetLog = Math.log2(Math.max(targetF, 0.5));
  let bestIdx = clamp(minIdx, 0, APERTURES.length - 1);
  let bestDiff = Infinity;
  const hi = clamp(maxIdx, bestIdx, APERTURES.length - 1);
  for (let i = bestIdx; i <= hi; i++) {
    const diff = Math.abs(Math.log2(APERTURES[i].value) - targetLog);
    if (diff < bestDiff) {
      bestDiff = diff;
      bestIdx = i;
    }
  }
  return bestIdx;
}

/**
 * Find nearest shutter index using logarithmic (stop-space) distance within bounds.
 */
export function nearestShutterIndex(targetSeconds, minIdx = 0, maxIdx = SHUTTERS.length - 1) {
  const targetLog = Math.log2(Math.max(targetSeconds, 1e-6));
  let bestIdx = clamp(minIdx, 0, SHUTTERS.length - 1);
  let bestDiff = Infinity;
  const hi = clamp(maxIdx, bestIdx, SHUTTERS.length - 1);
  for (let i = bestIdx; i <= hi; i++) {
    const diff = Math.abs(Math.log2(SHUTTERS[i].seconds) - targetLog);
    if (diff < bestDiff) {
      bestDiff = diff;
      bestIdx = i;
    }
  }
  return bestIdx;
}

export function computeSetEV(apertureIndex, shutterIndex) {
  const N = APERTURES[clamp(apertureIndex, 0, APERTURES.length - 1)].value;
  const t = SHUTTERS[clamp(shutterIndex, 0, SHUTTERS.length - 1)].seconds;
  return Math.log2((N * N) / t);
}

/**
 * Compute authentic Program Line base (apertureIndex, shutterIndex) for targetEV.
 * Below EV 7: wide open f/1.4, shutter solves for EV.
 * EV 7..19: split stops evenly from f/1.4 @ 1/60 (EV 7) up to f/16 @ 1/2000 (EV 19).
 * Above EV 19: close down to f/32 or max shutter 1/8000.
 */
function solveProgramBase(targetEV) {
  const wideOpenIdx = 3; // f/1.4
  if (targetEV <= 7.0) {
    const N = APERTURES[wideOpenIdx].value;
    const t = (N * N) / Math.pow(2, targetEV);
    return {
      apertureIndex: wideOpenIdx,
      shutterIndex: nearestShutterIndex(t)
    };
  }

  // Anchor at EV 7.0 -> f/1.4 (AV = 0.97) @ 1/60 (TV = 5.91) ≈ 6.88; we split delta smoothly
  const evAbove = targetEV - 7.0;
  // Exact split: half of stops to aperture (Av), half to shutter (Tv)
  const baseAv = Math.log2(1.4 * 1.4); // 0.971
  const targetAv = clamp(baseAv + evAbove * 0.5, baseAv, Math.log2(16 * 16));
  const idealF = Math.sqrt(Math.pow(2, targetAv));
  const apertureIndex = nearestApertureIndex(idealF);
  const actualN = APERTURES[apertureIndex].value;
  const t = (actualN * actualN) / Math.pow(2, targetEV);
  const shutterIndex = nearestShutterIndex(t);

  return { apertureIndex, shutterIndex };
}

/**
 * Generate 5 adjacent full-stop equivalent (Aperture, Shutter) pairs centered on current exposure.
 * Constrained to the active camera body mechanical limits.
 */
export function generateEquivalentPairs({
  centerApertureIndex,
  centerShutterIndex,
  cameraProfileId = 'full',
  filmProfileId = 'none',
  count = 5
} = {}) {
  const profile = getCameraProfile(cameraProfileId);
  const half = Math.floor(count / 2);
  const pairs = [];

  for (let k = -half; k <= half; k++) {
    const stopOffset = k * 3; // 3 x 1/3-stop = 1 full stop
    const aIdx = centerApertureIndex + stopOffset;
    const sIdx = centerShutterIndex - stopOffset;
    if (
      aIdx < profile.minApertureIndex ||
      aIdx > profile.maxApertureIndex ||
      sIdx < profile.minShutterIndex ||
      sIdx > profile.maxShutterIndex
    ) {
      continue;
    }
    const ap = APERTURES[aIdx];
    const sh = SHUTTERS[sIdx];
    const rec = computeReciprocity(sh.seconds, filmProfileId);
    pairs.push({
      stopOffset: k,
      shiftSteps: stopOffset,
      apertureIndex: aIdx,
      shutterIndex: sIdx,
      apertureLabel: ap.label,
      shutterLabel: rec.isAdjusted ? rec.label : sh.label,
      baseShutterLabel: sh.label,
      isCurrent: k === 0,
      isSlowHandhold: rec.compensatedSeconds > 1 / 59,
      isReciprocityAdjusted: rec.isAdjusted
    });
  }

  // Fallback: always include center if clamped tightly
  if (pairs.length === 0) {
    const aIdx = clamp(centerApertureIndex, profile.minApertureIndex, profile.maxApertureIndex);
    const sIdx = clamp(centerShutterIndex, profile.minShutterIndex, profile.maxShutterIndex);
    const rec = computeReciprocity(SHUTTERS[sIdx].seconds, filmProfileId);
    pairs.push({
      stopOffset: 0,
      shiftSteps: 0,
      apertureIndex: aIdx,
      shutterIndex: sIdx,
      apertureLabel: APERTURES[aIdx].label,
      shutterLabel: rec.isAdjusted ? rec.label : SHUTTERS[sIdx].label,
      baseShutterLabel: SHUTTERS[sIdx].label,
      isCurrent: true,
      isSlowHandhold: rec.compensatedSeconds > 1 / 59,
      isReciprocityAdjusted: rec.isAdjusted
    });
  }

  return pairs;
}

/**
 * Core APEX Exposure Calculator supporting P (with P* Shift), A, S, and M modes,
 * plus sensor calibration, optical ND/filter factors, camera body limits, and film reciprocity.
 *
 * Sign conventions:
 * - effectiveEV100 = rawEV100 + calibrationEV - filterStops
 *   (ND8 +3 stops blocks 3 stops of light -> film sees EV - 3 -> 8x slower shutter)
 * - sceneEVAtISO = effectiveEV100 + log2(iso / 100)
 * - targetEV = sceneEVAtISO - evComp
 *   (positive evComp = brighter image = more exposure = LOWER targetEV)
 * - In M mode: deltaEV = sceneEVAtISO - setEV
 *   (negative deltaEV = underexposed/dark; positive deltaEV = overexposed/bright)
 */
export function calculateExposure({
  mode = 'A',
  ev100 = 12,
  isoIndex = 6, // ISO 100
  apertureIndex = 15, // f/5.6
  shutterIndex = 36, // 1/125
  evCompIndex = 9, // 0.0 EV
  programShiftSteps = 0,
  calibrationEV = 0,
  filterStops = 0,
  cameraProfileId = 'full',
  filmProfileId = 'none'
} = {}) {
  const profile = getCameraProfile(cameraProfileId);
  const safeIsoIdx = clamp(isoIndex, 0, ISOS.length - 1);
  const safeCompIdx = clamp(evCompIndex, 0, EV_COMPS.length - 1);
  const iso = ISOS[safeIsoIdx];
  const evComp = EV_COMPS[safeCompIdx].value;

  const rawEV100 = ev100;
  const effectiveEV100 = rawEV100 + calibrationEV - filterStops;
  const isLowLightWarning = rawEV100 < 5.0;

  const sceneEVAtISO = effectiveEV100 + Math.log2(iso / 100);
  const targetEV = sceneEVAtISO - evComp;

  let outApertureIdx = clamp(apertureIndex, profile.minApertureIndex, profile.maxApertureIndex);
  let outShutterIdx = clamp(shutterIndex, profile.minShutterIndex, profile.maxShutterIndex);
  let idealShutterSeconds = SHUTTERS[outShutterIdx].seconds;
  let warning = null;
  let overflowStops = 0;
  let appliedShift = 0;
  let isProgramShifted = false;

  if (mode === 'P') {
    const base = solveProgramBase(targetEV);
    let aIdx = clamp(base.apertureIndex, profile.minApertureIndex, profile.maxApertureIndex);
    let sIdx = clamp(base.shutterIndex, profile.minShutterIndex, profile.maxShutterIndex);

    // Re-solve shutter within camera body limits after clamping aperture
    const clampedN = APERTURES[aIdx].value;
    idealShutterSeconds = (clampedN * clampedN) / Math.pow(2, targetEV);
    sIdx = nearestShutterIndex(idealShutterSeconds, profile.minShutterIndex, profile.maxShutterIndex);

    if (programShiftSteps !== 0) {
      const maxPosShift = Math.min(profile.maxApertureIndex - aIdx, sIdx - profile.minShutterIndex);
      const maxNegShift = -Math.min(aIdx - profile.minApertureIndex, profile.maxShutterIndex - sIdx);
      appliedShift = clamp(Math.round(programShiftSteps), maxNegShift, maxPosShift);
      aIdx += appliedShift;
      sIdx -= appliedShift;
      isProgramShifted = appliedShift !== 0;
      idealShutterSeconds = SHUTTERS[sIdx].seconds;
    }

    outApertureIdx = aIdx;
    outShutterIdx = sIdx;

    const achievedEV = computeSetEV(outApertureIdx, outShutterIdx);
    const diff = targetEV - achievedEV;
    if (Math.abs(diff) > 0.35) {
      warning = diff > 0 ? 'over' : 'under';
      overflowStops = Math.abs(diff);
    }
  } else if (mode === 'A') {
    const N = APERTURES[outApertureIdx].value;
    idealShutterSeconds = (N * N) / Math.pow(2, targetEV);
    outShutterIdx = nearestShutterIndex(idealShutterSeconds, profile.minShutterIndex, profile.maxShutterIndex);
    const minT = SHUTTERS[profile.maxShutterIndex].seconds;
    const maxT = SHUTTERS[profile.minShutterIndex].seconds;
    if (idealShutterSeconds < minT) {
      warning = 'over';
      overflowStops = Math.log2(minT / idealShutterSeconds);
    } else if (idealShutterSeconds > maxT) {
      warning = 'under';
      overflowStops = Math.log2(idealShutterSeconds / maxT);
    }
  } else if (mode === 'S') {
    const t = SHUTTERS[outShutterIdx].seconds;
    idealShutterSeconds = t;
    const idealN = Math.sqrt(Math.max(t * Math.pow(2, targetEV), 1e-6));
    outApertureIdx = nearestApertureIndex(idealN, profile.minApertureIndex, profile.maxApertureIndex);
    const minN = APERTURES[profile.minApertureIndex].value;
    const maxN = APERTURES[profile.maxApertureIndex].value;
    if (idealN > maxN) {
      warning = 'over';
      overflowStops = 2 * Math.log2(idealN / maxN);
    } else if (idealN < minN) {
      warning = 'under';
      overflowStops = 2 * Math.log2(minN / idealN);
    }
  }
  // Mode 'M' leaves outApertureIdx and outShutterIdx independent within camera bounds.

  const setEV = computeSetEV(outApertureIdx, outShutterIdx);
  const exposureEV100 = setEV - Math.log2(iso / 100);
  // In M mode: deltaEV < 0 means underexposed (dark), deltaEV > 0 means overexposed (bright).
  const deltaEV = sceneEVAtISO - setEV;

  const aperture = APERTURES[outApertureIdx];
  const shutter = SHUTTERS[outShutterIdx];

  // Reciprocity failure uses ideal shutter duration when in Bulb zone (> max shutter), else selected shutter
  const baseForReciprocity =
    mode !== 'M' && idealShutterSeconds > shutter.seconds * 1.15 ? idealShutterSeconds : shutter.seconds;
  const reciprocity = computeReciprocity(baseForReciprocity, filmProfileId);

  const equivalentPairs = generateEquivalentPairs({
    centerApertureIndex: outApertureIdx,
    centerShutterIndex: outShutterIdx,
    cameraProfileId,
    filmProfileId,
    count: 5
  });

  return {
    mode,
    isProgramShifted,
    appliedShift,
    rawEV100,
    ev100: effectiveEV100,
    effectiveEV100,
    calibrationEV,
    filterStops,
    cameraProfileId: profile.id,
    filmProfileId,
    isLowLightWarning,
    isoIndex: safeIsoIdx,
    iso,
    evCompIndex: safeCompIdx,
    evComp,
    sceneEVAtISO,
    targetEV,
    setEV,
    exposureEV100,
    deltaEV,
    apertureIndex: outApertureIdx,
    aperture,
    shutterIndex: outShutterIdx,
    shutter,
    idealShutterSeconds,
    compensatedShutterSeconds: reciprocity.compensatedSeconds,
    compensatedShutterLabel: reciprocity.label,
    isReciprocityActive: reciprocity.isAdjusted,
    equivalentPairs,
    warning,
    overflowStops,
    needleEV: mode === 'M' ? deltaEV : evComp
  };
}

/**
 * One-tap Manual Match helpers: solve shutter (or aperture) to zero out deltaEV.
 */
export function matchManualShutter(ev100, iso, apertureIndex, evComp = 0) {
  const N = APERTURES[clamp(apertureIndex, 0, APERTURES.length - 1)].value;
  const targetEV = ev100 + Math.log2(iso / 100) - evComp;
  const idealT = (N * N) / Math.pow(2, targetEV);
  return nearestShutterIndex(idealT);
}

export function matchManualAperture(ev100, iso, shutterIndex, evComp = 0) {
  const t = SHUTTERS[clamp(shutterIndex, 0, SHUTTERS.length - 1)].seconds;
  const targetEV = ev100 + Math.log2(iso / 100) - evComp;
  const idealN = Math.sqrt(Math.max(t * Math.pow(2, targetEV), 1e-6));
  return nearestApertureIndex(idealN);
}

/**
 * Ansel Adams Zone System (Zone 0 - X)
 * Anchored at Zone V = middle gray (spotEV100 === exposureEV100).
 */
export function evToZone(spotEV100, exposureEV100) {
  const rawZone = 5.0 + (spotEV100 - exposureEV100);
  const zone = clamp(rawZone, 0, 10);
  const rounded = clamp(Math.round(zone), 0, 10);
  return {
    zone,
    rawZone,
    index: rounded,
    roman: ZONE_ROMANS[rounded],
    description: ZONE_DESCRIPTIONS[rounded]
  };
}

export function compareZones(spotA_EV100, spotB_EV100) {
  const deltaEV = Math.abs(spotB_EV100 - spotA_EV100);
  const midpointEV = (spotA_EV100 + spotB_EV100) / 2;
  const slideOk = deltaEV <= 5.0;
  const negativeOk = deltaEV <= 8.5;
  const digitalOk = deltaEV <= 11.0;

  let verdict = '超出常规宽容度';
  if (deltaEV <= 5.0) verdict = '适合反转片 / 负片 / 数码';
  else if (deltaEV <= 8.5) verdict = '适合彩色负片 / 数码 RAW';
  else if (deltaEV <= 11.0) verdict = '建议数码 RAW / HDR 包围';

  return {
    deltaEV,
    midpointEV,
    slideOk,
    negativeOk,
    digitalOk,
    verdict
  };
}

// Precompute sRGB -> linear luminance LUT for fast real-time metering
const SRGB_TO_LINEAR = new Float32Array(256);
for (let i = 0; i < 256; i++) {
  const c = i / 255;
  SRGB_TO_LINEAR[i] = c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

const GRAY_18 = 0.18;
const MIN_LIN = 0.0005;

function linToEVOffset(lin) {
  return Math.log2(Math.max(lin, MIN_LIN) / GRAY_18);
}

function estimateKelvinFromRGB(avgR, avgG, avgB, baseKelvin = 5500) {
  const safeR = Math.max(avgR, 1);
  const safeG = Math.max(avgG, 1);
  const safeB = Math.max(avgB, 1);

  // Correlated approximation from R/B ratio blended smoothly with scene baseline
  const rbRatio = safeR / safeB;
  // Warmer when R/B > 1, cooler when R/B < 1
  const estFromRatio = clamp(5600 / Math.pow(rbRatio, 0.72), 2400, 9500);
  const kelvin = Math.round(clamp(estFromRatio * 0.55 + baseKelvin * 0.45, 2400, 9500) / 50) * 50;

  // Green/Magenta tint shift (-15M to +15G)
  const expectedG = (safeR + safeB) * 0.5;
  const gShift = Math.round(clamp(((safeG - expectedG) / Math.max(expectedG, 1)) * 45, -15, 15));
  const tintLabel = gShift === 0 ? '0' : gShift > 0 ? `+${gShift}G` : `${Math.abs(gShift)}M`;

  return { kelvin, tint: gShift, tintLabel };
}

function sampleSpotEV(data, width, height, sceneBaseEV100, normPos, radiusFrac = 0.03) {
  const cx = clamp(normPos.x, 0, 1) * width;
  const cy = clamp(normPos.y, 0, 1) * height;
  const r = Math.max(2, Math.min(width, height) * radiusFrac);
  const r2 = r * r;

  const x0 = Math.max(0, Math.floor(cx - r));
  const x1 = Math.min(width - 1, Math.ceil(cx + r));
  const y0 = Math.max(0, Math.floor(cy - r));
  const y1 = Math.min(height - 1, Math.ceil(cy + r));

  let logSum = 0;
  let count = 0;

  for (let y = y0; y <= y1; y++) {
    const dy = y - cy;
    for (let x = x0; x <= x1; x++) {
      const dx = x - cx;
      if (dx * dx + dy * dy > r2) continue;
      const idx = (y * width + x) * 4;
      const lin =
        0.2126 * SRGB_TO_LINEAR[data[idx]] +
        0.7152 * SRGB_TO_LINEAR[data[idx + 1]] +
        0.0722 * SRGB_TO_LINEAR[data[idx + 2]];
      logSum += Math.log2(Math.max(lin, MIN_LIN));
      count++;
    }
  }

  if (count === 0) return sceneBaseEV100;
  const avgLin = Math.pow(2, logSum / count);
  return sceneBaseEV100 + linToEVOffset(avgLin);
}

/**
 * Pixel-level metering engine analyzing RGBA ImageData.
 * Supports: 'matrix' (5x5 weighted), 'center' (60/40), 'spot' (3% radius), 'highlight' (p97 - 2.3EV).
 */
export function analyzeImageData(
  imageData,
  {
    sceneBaseEV100 = 12,
    sceneBaseKelvin = 5500,
    meteringMode = 'matrix',
    spotPos = { x: 0.5, y: 0.5 },
    spotA = null,
    spotB = null
  } = {}
) {
  const { data, width, height } = imageData;
  const histogram = new Float32Array(64);
  const rawHist = new Uint32Array(64);

  // Sample stride for fast real-time processing while keeping high accuracy
  const totalPixels = width * height;
  const step = Math.max(1, Math.floor(Math.sqrt(totalPixels / 14000)));

  const cellLogSum = new Float64Array(25);
  const cellCount = new Uint32Array(25);
  const lumaSamples = [];

  let centerLogSum = 0;
  let centerCount = 0;
  let outerLogSum = 0;
  let outerCount = 0;

  let sumR = 0;
  let sumG = 0;
  let sumB = 0;
  let sampleCount = 0;

  const cx = width * 0.5;
  const cy = height * 0.5;
  const centerR = Math.min(width, height) * 0.28;
  const centerR2 = centerR * centerR;

  let clippedPixels = 0;
  let crushedPixels = 0;

  for (let y = 0; y < height; y += step) {
    const gy = Math.min(4, Math.floor((y / height) * 5));
    const dy = y - cy;
    for (let x = 0; x < width; x += step) {
      const idx = (y * width + x) * 4;
      const r = data[idx];
      const g = data[idx + 1];
      const b = data[idx + 2];

      // Perceived luma (Rec.709) for histogram / IRE stats
      const luma01 = (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255;
      const bin = clamp(Math.floor(luma01 * 64), 0, 63);
      rawHist[bin]++;
      if (luma01 >= 0.95) clippedPixels++;
      if (luma01 <= 0.05) crushedPixels++;

      const lin =
        0.2126 * SRGB_TO_LINEAR[r] +
        0.7152 * SRGB_TO_LINEAR[g] +
        0.0722 * SRGB_TO_LINEAR[b];
      const logLin = Math.log2(Math.max(lin, MIN_LIN));
      lumaSamples.push(lin);

      const gx = Math.min(4, Math.floor((x / width) * 5));
      const cellIdx = gy * 5 + gx;
      cellLogSum[cellIdx] += logLin;
      cellCount[cellIdx]++;

      const dx = x - cx;
      if (dx * dx + dy * dy <= centerR2) {
        centerLogSum += logLin;
        centerCount++;
      } else {
        outerLogSum += logLin;
        outerCount++;
      }

      sumR += r;
      sumG += g;
      sumB += b;
      sampleCount++;
    }
  }

  // Normalize histogram
  let maxBin = 1;
  for (let i = 0; i < 64; i++) {
    if (rawHist[i] > maxBin) maxBin = rawHist[i];
  }
  for (let i = 0; i < 64; i++) {
    histogram[i] = rawHist[i] / maxBin;
  }

  // Compute all 4 mode EV100 values simultaneously so UI can inspect or switch crisply
  // 1) Matrix (5x5 grid with 1.3x center boost and top-row sky highlight damping)
  let matrixWeightedSum = 0;
  let matrixWeightTotal = 0;
  const matrixGrid = [];
  for (let gy = 0; gy < 5; gy++) {
    for (let gx = 0; gx < 5; gx++) {
      const i = gy * 5 + gx;
      const avgLog = cellCount[i] > 0 ? cellLogSum[i] / cellCount[i] : Math.log2(GRAY_18);
      const cellLin = Math.pow(2, avgLog);
      const cellEV = sceneBaseEV100 + linToEVOffset(cellLin);
      matrixGrid.push(cellEV);

      let w = 1.0;
      if (gx >= 1 && gx <= 3 && gy >= 1 && gy <= 3) w *= 1.3;
      if (gy === 0 && cellLin > 0.45) w *= 0.65; // sky highlight damping
      matrixWeightedSum += avgLog * w;
      matrixWeightTotal += w;
    }
  }
  const evMatrix = sceneBaseEV100 + linToEVOffset(Math.pow(2, matrixWeightedSum / Math.max(matrixWeightTotal, 1e-6)));

  // 2) Center-Weighted (60% central circle, 40% outside)
  const centerAvg = centerCount > 0 ? centerLogSum / centerCount : Math.log2(GRAY_18);
  const outerAvg = outerCount > 0 ? outerLogSum / outerCount : centerAvg;
  const evCenter = sceneBaseEV100 + linToEVOffset(Math.pow(2, centerAvg * 0.6 + outerAvg * 0.4));

  // 3) Spot (3% radius around draggable spotPos)
  const evSpot = sampleSpotEV(data, width, height, sceneBaseEV100, spotPos, 0.03);

  // 4) Highlight-Weighted (97th percentile anchored +2.3 EV above middle gray)
  lumaSamples.sort((a, b) => a - b);
  const p97Idx = clamp(Math.floor(lumaSamples.length * 0.97), 0, Math.max(0, lumaSamples.length - 1));
  const p97Lin = lumaSamples.length > 0 ? lumaSamples[p97Idx] : GRAY_18;
  const evP97 = sceneBaseEV100 + linToEVOffset(p97Lin);
  const evHighlight = evP97 - 2.3;

  const evByMode = {
    matrix: evMatrix,
    center: evCenter,
    spot: evSpot,
    highlight: evHighlight
  };
  const measuredEV100 = evByMode[meteringMode] ?? evMatrix;

  const avgR = sampleCount > 0 ? sumR / sampleCount : 128;
  const avgG = sampleCount > 0 ? sumG / sampleCount : 128;
  const avgB = sampleCount > 0 ? sumB / sampleCount : 128;
  const wb = estimateKelvinFromRGB(avgR, avgG, avgB, sceneBaseKelvin);

  const spotA_EV100 = spotA ? sampleSpotEV(data, width, height, sceneBaseEV100, spotA, 0.028) : null;
  const spotB_EV100 = spotB ? sampleSpotEV(data, width, height, sceneBaseEV100, spotB, 0.028) : null;

  return {
    measuredEV100,
    evByMode,
    evSpot,
    histogram,
    matrixGrid,
    kelvin: wb.kelvin,
    tint: wb.tint,
    tintLabel: wb.tintLabel,
    clippedPercent: sampleCount > 0 ? (clippedPixels / sampleCount) * 100 : 0,
    crushedPercent: sampleCount > 0 ? (crushedPixels / sampleCount) * 100 : 0,
    spotA_EV100,
    spotB_EV100
  };
}

/**
 * Classic B&W monochrome film tonal preview (Rec.709 luminance + gentle S-curve contrast)
 * so photographers can evaluate Zone 0-X brightness without color distraction.
 */
export function applyMonochromeOverlay(imageData) {
  const { data, width, height } = imageData;
  const len = width * height * 4;
  for (let idx = 0; idx < len; idx += 4) {
    const luma = (0.2126 * data[idx] + 0.7152 * data[idx + 1] + 0.0722 * data[idx + 2]) / 255;
    // Subtle classic Tri-X style S-curve
    const curved = clamp(luma * luma * (3 - 2 * luma) * 0.45 + luma * 0.55, 0, 1);
    const v = Math.round(curved * 255);
    data[idx] = v;
    data[idx + 1] = v;
    data[idx + 2] = v;
  }
  return imageData;
}

/**
 * Draw crisp animated 45-degree diagonal Zebra stripes onto pixels >= thresholdIRE%.
 * Modifies imageData in place.
 */
export function applyZebraOverlay(imageData, thresholdIRE = 95, animPhase = 0) {
  const { data, width, height } = imageData;
  const threshold = (thresholdIRE / 100) * 255;
  const shift = Math.floor(animPhase) % 10;

  for (let y = 0; y < height; y++) {
    for (let x = 0; x < width; x++) {
      const idx = (y * width + x) * 4;
      const luma = 0.2126 * data[idx] + 0.7152 * data[idx + 1] + 0.0722 * data[idx + 2];
      if (luma >= threshold) {
        const stripe = (x + y + shift) % 10;
        if (stripe < 4) {
          // Dark charcoal stripe
          data[idx] = 20;
          data[idx + 1] = 20;
          data[idx + 2] = 24;
        } else {
          // High-visibility signal white/amber tint
          data[idx] = 255;
          data[idx + 1] = 236;
          data[idx + 2] = 205;
        }
      }
    }
  }
  return imageData;
}

/**
 * Standard cinema False Color IRE exposure heatmap.
 * Modifies imageData in place.
 */
export function applyFalseColorOverlay(imageData) {
  const { data, width, height } = imageData;
  const len = width * height * 4;

  for (let idx = 0; idx < len; idx += 4) {
    const r = data[idx];
    const g = data[idx + 1];
    const b = data[idx + 2];
    const ire = ((0.2126 * r + 0.7152 * g + 0.0722 * b) / 255) * 100;

    if (ire < 5) {
      // Crushed - Deep Purple #6A1B9A
      data[idx] = 106; data[idx + 1] = 27; data[idx + 2] = 154;
    } else if (ire < 15) {
      // Deep Shadow - Royal Blue #1565C0
      data[idx] = 21; data[idx + 1] = 101; data[idx + 2] = 192;
    } else if (ire < 38) {
      // Shadow detail - Dark-Mid Grayscale
      const v = Math.round(45 + ((ire - 15) / 23) * 65);
      data[idx] = v; data[idx + 1] = v; data[idx + 2] = v;
    } else if (ire < 48) {
      // Zone V 18% Middle Gray - Signal Green #43A047
      data[idx] = 67; data[idx + 1] = 160; data[idx + 2] = 71;
    } else if (ire < 56) {
      // Neutral Grayscale
      const v = Math.round(126 + ((ire - 48) / 8) * 28);
      data[idx] = v; data[idx + 1] = v; data[idx + 2] = v;
    } else if (ire < 68) {
      // Skin Tone Highlight - Warm Pink #EC407A
      data[idx] = 236; data[idx + 1] = 64; data[idx + 2] = 122;
    } else if (ire < 84) {
      // Light Grayscale
      const v = Math.round(176 + ((ire - 68) / 16) * 48);
      data[idx] = v; data[idx + 1] = v; data[idx + 2] = v;
    } else if (ire < 94) {
      // High Key / Near Clip - Amber Yellow #FBC02D
      data[idx] = 251; data[idx + 1] = 192; data[idx + 2] = 45;
    } else {
      // Clipped Highlight - Signal Red #E53935
      data[idx] = 229; data[idx + 1] = 57; data[idx + 2] = 53;
    }
  }
  return imageData;
}
