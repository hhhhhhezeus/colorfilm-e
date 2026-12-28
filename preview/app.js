import {
  APERTURES,
  SHUTTERS,
  ISOS,
  EV_COMPS,
  FRAMELINES,
  CAMERA_PROFILES,
  FILTER_PRESETS,
  FILM_PROFILES,
  METERING_LABELS,
  getCameraProfile,
  getFilmProfile,
  formatSeconds,
  clamp,
  formatEV,
  calculateExposure,
  matchManualShutter,
  evToZone,
  compareZones,
  analyzeImageData,
  applyMonochromeOverlay,
  applyZebraOverlay,
  applyFalseColorOverlay
} from './optics.js';
import { SCENES, renderScene } from './scenes.js';
import { haptics } from './haptics-audio.js';

const THEMES = [
  { id: 'instrument', short: '仪表', name: '精密相机仪表风' },
  { id: 'cinemaHUD', short: 'HUD', name: '现代专业取景器 HUD' },
  { id: 'silverRangefinder', short: '银灰', name: '复古银灰机械风' }
];

const OVERLAY_MODES = [
  { id: 'none', label: '关闭' },
  { id: 'mono', label: '黑白' },
  { id: 'zebra', label: '斑马纹' },
  { id: 'falseColor', label: '伪色' }
];

const ZOOM_LEVELS = [1, 2, 3];

const MODE_DESCRIPTIONS = {
  P: '程序自动 · 可拨盘偏移',
  'P*': '程序偏移 · 等效组合切换',
  A: '光圈优先 · 自动匹配快门',
  S: '快门优先 · 自动匹配光圈',
  M: '全手动 · 独立控制与归零'
};

const STORAGE_KEY = 'lumameter_exposure_log_v1';

// App State
const state = {
  theme: 'instrument',
  sceneId: 'golden-portrait',
  useWebcam: false,
  evTrim: 0,

  mode: 'A',
  meteringMode: 'matrix',
  dialTarget: 'aperture', // 'aperture' | 'shutter' | 'iso' | 'evComp' | 'programShift'
  overlayMode: 'none',
  framelineIndex: 0,
  showHistogram: true,
  zoomIndex: 0,
  zenMode: false,

  cameraProfileId: 'full',
  filmProfileId: 'none',
  filterId: 'none',
  calibrationEV: 0,

  apertureIndex: 9, // f/2.8
  shutterIndex: 39, // 1/250
  isoIndex: 6, // ISO 100
  evCompIndex: 9, // 0.0 EV
  programShiftSteps: 0,

  aelLocked: false,
  lockedEV100: null,
  measuredEV100: 13.5,
  currentKelvin: 3800,
  currentTintLabel: '0',
  spotPos: { x: 0.45, y: 0.42 },

  pinPlacement: null, // 'A' | 'B' | null
  spotA: null,
  spotB: null,

  dialVisualOffset: 0,
  audioEnabled: true,

  rollName: 'Roll #01 · Kodak Portra 400',
  logs: []
};

// Load persisted notebook
try {
  const raw = localStorage.getItem(STORAGE_KEY);
  if (raw) {
    const parsed = JSON.parse(raw);
    if (typeof parsed.rollName === 'string' && parsed.rollName.trim()) state.rollName = parsed.rollName;
    if (Array.isArray(parsed.logs)) state.logs = parsed.logs;
  }
} catch {
  // Ignore storage errors
}

function saveLogs() {
  try {
    localStorage.setItem(
      STORAGE_KEY,
      JSON.stringify({ rollName: state.rollName, logs: state.logs })
    );
  } catch {
    // Quota fallback: drop oldest thumbnails if needed
  }
}

// DOM refs
const $ = (id) => document.getElementById(id);
const vfCanvas = $('vf-canvas');
const vfCtx = vfCanvas.getContext('2d', { willReadFrequently: true });
const sourceCanvas = document.createElement('canvas');
sourceCanvas.width = vfCanvas.width;
sourceCanvas.height = vfCanvas.height;
const sourceCtx = sourceCanvas.getContext('2d', { willReadFrequently: true });

const histCanvas = $('hist-canvas');
const histCtx = histCanvas.getContext('2d');

const viewfinderEl = $('viewfinder');
const matrixGridEl = $('matrix-grid');
const centerRingEl = $('center-weight-ring');
const highlightBadgeEl = $('highlight-badge');
const spotReticleEl = $('spot-reticle');
const spotReticleEvEl = $('spot-reticle-ev');
const zonePinAEl = $('zone-pin-a');
const zonePinALbl = $('zone-pin-a-lbl');
const zonePinBEl = $('zone-pin-b');
const zonePinBLbl = $('zone-pin-b-lbl');
const framelineBoxEl = $('frameline-box');
const framelineTagEl = $('frameline-tag');

// Populate 5x5 matrix grid cells
for (let i = 0; i < 25; i++) {
  const cell = document.createElement('div');
  cell.className = 'matrix-cell';
  matrixGridEl.appendChild(cell);
}

// Webcam video element
const webcamVideo = document.createElement('video');
webcamVideo.autoplay = true;
webcamVideo.playsInline = true;
webcamVideo.muted = true;
let webcamStream = null;

// Responsive iPhone scaling
function updatePhoneScale() {
  const availH = window.innerHeight - 38;
  const availW = window.innerWidth - 28;
  const scaleH = availH / 872;
  const scaleW = window.innerWidth <= 960 ? availW / 413 : 1;
  const scale = clamp(Math.min(scaleH, scaleW, 0.89), 0.56, 0.89);
  document.documentElement.style.setProperty('--phone-scale', scale.toFixed(3));
}
window.addEventListener('resize', updatePhoneScale);
updatePhoneScale();

// Live status bar clock
function updateClock() {
  const now = new Date();
  $('ios-clock').textContent = `${String(now.getHours()).padStart(2, '0')}:${String(now.getMinutes()).padStart(2, '0')}`;
}
updateClock();
setInterval(updateClock, 30000);

// Toast helper
let toastTimer = null;
function showToast(msg) {
  const el = $('app-toast');
  el.textContent = msg;
  el.classList.add('show');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('show'), 1800);
}

function getCurrentScene() {
  return SCENES.find((s) => s.id === state.sceneId) || SCENES[0];
}

function getCurrentFilter() {
  return FILTER_PRESETS.find((f) => f.id === state.filterId) || FILTER_PRESETS[0];
}

function getEffectiveEV100() {
  return state.aelLocked && state.lockedEV100 !== null ? state.lockedEV100 : state.measuredEV100;
}

function getCurrentExposure() {
  const ev100 = getEffectiveEV100();
  const filter = getCurrentFilter();
  return calculateExposure({
    mode: state.mode,
    ev100,
    isoIndex: state.isoIndex,
    apertureIndex: state.apertureIndex,
    shutterIndex: state.shutterIndex,
    evCompIndex: state.evCompIndex,
    programShiftSteps: state.programShiftSteps,
    calibrationEV: state.calibrationEV,
    filterStops: filter.stops,
    cameraProfileId: state.cameraProfileId,
    filmProfileId: state.filmProfileId
  });
}

function setTheme(themeId, announce = false) {
  state.theme = themeId;
  document.documentElement.setAttribute('data-theme', themeId);
  document.querySelectorAll('[data-theme-pick]').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.themePick === themeId);
  });
  const info = THEMES.find((t) => t.id === themeId) || THEMES[0];
  $('tiny-theme').textContent = info.short;
  if (announce) {
    haptics.modeClick();
    showToast(`已切换：${info.name}`);
  }
}

function setMode(mode) {
  state.mode = mode;
  if (mode !== 'P') state.programShiftSteps = 0;
  // Auto-select sensible default dial target when switching modes
  if (mode === 'P') state.dialTarget = 'programShift';
  else if (mode === 'A') state.dialTarget = 'aperture';
  else if (mode === 'S') state.dialTarget = 'shutter';
  else if (mode === 'M') state.dialTarget = 'shutter';

  document.querySelectorAll('.mode-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.mode === mode);
  });
  haptics.modeClick();
  updateExposureUI();
}

function setMetering(meter) {
  state.meteringMode = meter;
  document.querySelectorAll('.meter-btn').forEach((btn) => {
    btn.classList.toggle('active', btn.dataset.meter === meter);
  });
  matrixGridEl.classList.toggle('visible', meter === 'matrix');
  centerRingEl.classList.toggle('visible', meter === 'center');
  spotReticleEl.classList.toggle('visible', meter === 'spot');
  highlightBadgeEl.classList.toggle('visible', meter === 'highlight');
  haptics.modeClick();
  showToast(`测光模式：${METERING_LABELS[meter]}`);
  updateExposureUI();
}

function applyFrameline() {
  const fl = FRAMELINES[state.framelineIndex] || FRAMELINES[0];
  $('tiny-frameline').textContent = fl.label;
  framelineTagEl.textContent = fl.label;
  if (fl.ratio >= 0.99) {
    framelineBoxEl.classList.add('full');
    framelineBoxEl.style.transform = 'scale(1)';
  } else {
    framelineBoxEl.classList.remove('full');
    framelineBoxEl.style.transform = `scale(${fl.ratio.toFixed(3)})`;
  }
}

function stepActiveDial(delta) {
  if (delta === 0) return;
  const d = delta > 0 ? 1 : -1;
  let changed = false;

  switch (state.dialTarget) {
    case 'aperture': {
      const next = clamp(state.apertureIndex + d, 0, APERTURES.length - 1);
      if (next !== state.apertureIndex) {
        state.apertureIndex = next;
        changed = true;
      }
      break;
    }
    case 'shutter': {
      const next = clamp(state.shutterIndex + d, 0, SHUTTERS.length - 1);
      if (next !== state.shutterIndex) {
        state.shutterIndex = next;
        changed = true;
      }
      break;
    }
    case 'iso': {
      const next = clamp(state.isoIndex + d, 0, ISOS.length - 1);
      if (next !== state.isoIndex) {
        state.isoIndex = next;
        changed = true;
      }
      break;
    }
    case 'evComp': {
      const next = clamp(state.evCompIndex + d, 0, EV_COMPS.length - 1);
      if (next !== state.evCompIndex) {
        state.evCompIndex = next;
        changed = true;
      }
      break;
    }
    case 'programShift': {
      const next = clamp(state.programShiftSteps + d, -18, 18);
      if (next !== state.programShiftSteps) {
        state.programShiftSteps = next;
        changed = true;
      }
      break;
    }
  }

  if (changed) {
    state.dialVisualOffset -= d * 12;
    $('knurled-track').style.setProperty('--dial-offset', `${state.dialVisualOffset}px`);
    haptics.dialTick();
    updateExposureUI();
  }
}

let lastAnalysis = null;
let lastBulbTargetSeconds = 4.0;
let lastBulbMeteredSeconds = 4.0;

function renderEquivStrip(res) {
  const strip = $('equiv-strip');
  if (!strip) return;
  strip.innerHTML = '';
  for (const pair of res.equivalentPairs || []) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `equiv-chip${pair.isCurrent ? ' current' : ''}${pair.isSlowHandhold ? ' slow' : ''}`;
    btn.title = pair.isReciprocityAdjusted
      ? `已含倒易律修正（原快门 ${pair.baseShutterLabel}）`
      : pair.isSlowHandhold ? '慢速快门，建议脚架或稳定支撑' : '点击切换至该等效曝光组合';

    const fEl = document.createElement('span');
    fEl.className = 'eq-f';
    fEl.textContent = `f/${pair.apertureLabel}`;

    const sEl = document.createElement('span');
    sEl.className = 'eq-s';
    sEl.textContent = pair.shutterLabel;

    btn.append(fEl, sEl);
    btn.addEventListener('click', () => {
      if (state.mode === 'P') {
        state.programShiftSteps = clamp(state.programShiftSteps + pair.shiftSteps, -18, 18);
      } else if (state.mode === 'A') {
        state.apertureIndex = pair.apertureIndex;
      } else if (state.mode === 'S') {
        state.shutterIndex = pair.shutterIndex;
      } else {
        state.apertureIndex = pair.apertureIndex;
        state.shutterIndex = pair.shutterIndex;
      }
      haptics.dialTick();
      updateExposureUI();
    });
    strip.appendChild(btn);
  }
}

function updateExposureUI() {
  const rawEV100 = getEffectiveEV100();
  const filter = getCurrentFilter();
  const res = getCurrentExposure();
  const ev100 = res.effectiveEV100;

  // Sync calculated aperture/shutter back for clean visual readouts (do not overwrite locked controls)
  const displayMode = res.mode === 'P' && res.isProgramShifted ? 'P*' : res.mode;
  $('active-mode-pill').textContent = displayMode;
  $('active-mode-desc').textContent = MODE_DESCRIPTIONS[displayMode];

  $('val-aperture').textContent = res.aperture.label;
  $('val-shutter').textContent = res.isReciprocityActive ? res.compensatedShutterLabel : res.shutter.label;
  $('val-iso').textContent = String(res.iso);

  renderEquivStrip(res);

  // Active Gear dot & viewfinder filter/low-light badges
  const gearActive =
    state.cameraProfileId !== 'full' ||
    state.filmProfileId !== 'none' ||
    state.filterId !== 'none' ||
    Math.abs(state.calibrationEV) >= 0.05;
  $('btn-gear').classList.toggle('has-active', gearActive);

  const filterBadge = $('vf-filter-badge');
  if (filter.stops > 0) {
    filterBadge.style.display = 'inline-flex';
    filterBadge.textContent = `${filter.short} -${filter.stops}`;
  } else {
    filterBadge.style.display = 'none';
  }

  const llBtn = $('btn-lowlight-fix');
  llBtn.style.display = res.isLowLightWarning && state.evCompIndex === 9 ? 'inline-flex' : 'none';

  // Reciprocity / Long-Exposure Bulb Timer pill
  const bulbBtn = $('btn-bulb-trigger');
  const showBulb = res.isReciprocityActive || res.compensatedShutterSeconds >= 1.0;
  if (showBulb) {
    lastBulbTargetSeconds = Math.max(1.0, res.compensatedShutterSeconds);
    lastBulbMeteredSeconds = Math.max(0.5, res.idealShutterSeconds);
    bulbBtn.style.display = 'inline-flex';
    $('recip-pill-text').textContent = res.isReciprocityActive
      ? `倒易律 ${res.compensatedShutterLabel} · 计时`
      : `B门计时 ${formatSeconds(res.compensatedShutterSeconds)}`;
  } else {
    bulbBtn.style.display = 'none';
  }

  // Tile lock/active indicators
  const isApertureDial = state.dialTarget === 'aperture' || (state.mode === 'P' && state.dialTarget === 'programShift');
  const isShutterDial = state.dialTarget === 'shutter';
  const isIsoDial = state.dialTarget === 'iso';

  $('tile-aperture').classList.toggle('selected', isApertureDial);
  $('tile-shutter').classList.toggle('selected', isShutterDial);
  $('tile-iso').classList.toggle('selected', isIsoDial);

  $('tag-aperture').textContent =
    state.mode === 'S' ? '自动' : state.mode === 'P' ? (res.isProgramShifted ? 'P*偏移' : '程序') : isApertureDial ? '拨盘' : '锁定';
  $('tag-shutter').textContent =
    state.mode === 'A' ? '自动' : state.mode === 'P' ? (res.isProgramShifted ? 'P*偏移' : '程序') : isShutterDial ? '拨盘' : '锁定';
  $('tag-iso').textContent = isIsoDial ? '拨盘' : '感光';

  // Out-of-range warning & M-mode Match button
  const warnEl = $('warn-pill');
  if (res.warning) {
    warnEl.classList.add('visible');
    warnEl.textContent = res.warning === 'over' ? `过曝 +${res.overflowStops.toFixed(1)}` : `欠曝 -${res.overflowStops.toFixed(1)}`;
  } else {
    warnEl.classList.remove('visible');
  }
  $('btn-match').classList.toggle('visible', state.mode === 'M' && Math.abs(res.deltaEV) >= 0.2);

  // EV Comp tiny readout
  $('tiny-ev-comp').textContent = EV_COMPS[state.evCompIndex].label;
  $('btn-ev-comp').classList.toggle('active', state.dialTarget === 'evComp');

  // Dial header text
  const dialLabelMap = {
    aperture: `光圈 f/${res.aperture.label}`,
    shutter: `快门 ${res.shutter.label}`,
    iso: `感光度 ISO ${res.iso}`,
    evComp: `曝光补偿 ${EV_COMPS[state.evCompIndex].label} EV`,
    programShift: res.isProgramShifted ? `程序偏移 P* (已偏 ${res.appliedShift > 0 ? '+' : ''}${(res.appliedShift / 3).toFixed(1)}档)` : '程序偏移 P*（转动拨盘）'
  };
  $('dial-target-name').textContent = dialLabelMap[state.dialTarget];

  // Top telemetry strip
  $('ev-text').textContent = `${state.aelLocked ? 'LOCK ' : ''}EV ${ev100.toFixed(1)}`;
  $('ev-pill').classList.toggle('accent', state.aelLocked);
  $('kelvin-text').textContent = `${state.currentKelvin}K${state.currentTintLabel !== '0' ? ` · ${state.currentTintLabel}` : ''}`;

  // Analog EV Needle (-3 to +3)
  const needleVal = res.needleEV;
  const clampedPct = ((clamp(needleVal, -3, 3) + 3) / 6) * 100;
  const needleEl = $('ev-needle');
  needleEl.style.left = `${clampedPct.toFixed(2)}%`;
  const centered = Math.abs(needleVal) < 0.22;
  needleEl.classList.toggle('centered', centered);

  const needleValEl = $('needle-value');
  needleValEl.textContent = `${formatEV(needleVal, true)} EV`;
  needleValEl.classList.toggle('good', centered && state.mode === 'M');
  needleValEl.classList.toggle('warn', state.mode === 'M' && Math.abs(needleVal) >= 1.5);
  $('needle-label').textContent = state.mode === 'M' ? '实时测光偏移 (负暗 / 正亮)' : '曝光补偿 EV';

  // Ansel Adams Zone System Bar
  const activeMeterEV = state.meteringMode === 'spot' && lastAnalysis ? lastAnalysis.evSpot : ev100;
  const zInfo = evToZone(activeMeterEV, res.exposureEV100);
  $('zone-tag').textContent = `ZONE ${zInfo.roman}`;
  $('zone-desc').textContent = zInfo.description;
  $('zone-marker').style.left = `${(zInfo.zone / 10) * 100}%`;

  // Spot reticle badge
  if (lastAnalysis) {
    const zSpot = evToZone(lastAnalysis.evSpot, res.exposureEV100);
    spotReticleEvEl.textContent = `Z ${zSpot.roman} · ${lastAnalysis.evSpot.toFixed(1)}`;
  }

  // Dual-point Zone A / B comparison
  const abAEl = $('zone-ab-a');
  const abBEl = $('zone-ab-b');
  let evA = null;
  let evB = null;

  if (state.spotA && lastAnalysis && lastAnalysis.spotA_EV100 !== null) {
    evA = lastAnalysis.spotA_EV100;
    const zA = evToZone(evA, res.exposureEV100);
    zonePinAEl.classList.add('visible');
    zonePinAEl.classList.toggle('flip-up', state.spotA.y > 0.68);
    zonePinAEl.style.left = `${state.spotA.x * 100}%`;
    zonePinAEl.style.top = `${state.spotA.y * 100}%`;
    zonePinALbl.textContent = `Z ${zA.roman}`;
    abAEl.classList.add('visible');
    abAEl.style.left = `${(zA.zone / 10) * 100}%`;
  } else {
    zonePinAEl.classList.remove('visible');
    abAEl.classList.remove('visible');
  }

  if (state.spotB && lastAnalysis && lastAnalysis.spotB_EV100 !== null) {
    evB = lastAnalysis.spotB_EV100;
    const zB = evToZone(evB, res.exposureEV100);
    zonePinBEl.classList.add('visible');
    zonePinBEl.classList.toggle('flip-up', state.spotB.y > 0.68);
    zonePinBEl.style.left = `${state.spotB.x * 100}%`;
    zonePinBEl.style.top = `${state.spotB.y * 100}%`;
    zonePinBLbl.textContent = `Z ${zB.roman}`;
    abBEl.classList.add('visible');
    abBEl.style.left = `${(zB.zone / 10) * 100}%`;
  } else {
    zonePinBEl.classList.remove('visible');
    abBEl.classList.remove('visible');
  }

  if (evA !== null && evB !== null) {
    const cmp = compareZones(evA, evB);
    $('zone-delta').textContent = `Δ ${cmp.deltaEV.toFixed(1)}EV · ${cmp.slideOk ? '反转片可载' : cmp.negativeOk ? '负片可载' : cmp.digitalOk ? 'RAW可载' : '超高反差'}`;
  } else if (evA !== null) {
    $('zone-delta').textContent = '已标记 A，再点 B';
  } else if (evB !== null) {
    $('zone-delta').textContent = '已标记 B，再点 A';
  } else {
    $('zone-delta').textContent = '点A/B测反差';
  }

  $('btn-pin-clear').style.display = state.spotA || state.spotB ? 'inline-flex' : 'none';
  $('btn-pin-a').classList.toggle('active-a', state.pinPlacement === 'A');
  $('btn-pin-b').classList.toggle('active-b', state.pinPlacement === 'B');

  // Dock EV badge
  const scene = getCurrentScene();
  const baseEv = clamp(scene.baseEV100 + state.evTrim, 1, 17);
  $('dock-ev-badge').textContent = state.useWebcam ? `实时 · EV ${ev100.toFixed(1)}` : `基准 EV ${baseEv.toFixed(1)}`;
}

function drawHistogram(hist) {
  if (!state.showHistogram) return;
  const w = histCanvas.width;
  const h = histCanvas.height;
  histCtx.clearRect(0, 0, w, h);

  // Subtle zone vertical guides (25%, 50%, 75%)
  histCtx.strokeStyle = 'rgba(255,255,255,0.16)';
  histCtx.lineWidth = 1;
  for (const frac of [0.25, 0.5, 0.75]) {
    const x = Math.round(w * frac) + 0.5;
    histCtx.beginPath();
    histCtx.moveTo(x, 0);
    histCtx.lineTo(x, h);
    histCtx.stroke();
  }

  const accent = getComputedStyle(document.documentElement).getPropertyValue('--app-accent').trim() || '#e03c28';
  histCtx.fillStyle = 'rgba(255,255,255,0.78)';
  const barW = w / hist.length;
  for (let i = 0; i < hist.length; i++) {
    const bh = hist[i] * (h - 2);
    if (i >= 61 && hist[i] > 0.08) histCtx.fillStyle = accent;
    else histCtx.fillStyle = 'rgba(255,255,255,0.78)';
    histCtx.fillRect(i * barW, h - bh, Math.max(1, barW - 0.35), bh);
  }
}

// ======================================================================
// Main Real-Time Viewfinder Render & Metering Loop
// ======================================================================
let lastMeterAt = 0;
let zebraPhase = 0;

function tick(now) {
  const tSec = now * 0.001;
  const w = sourceCanvas.width;
  const h = sourceCanvas.height;

  // 1) Draw active source (webcam or procedural photographic scene) with optional 1x/2x/3x optical zoom crop
  const zoom = ZOOM_LEVELS[state.zoomIndex] || 1;
  if (state.useWebcam && webcamVideo.readyState >= 2) {
    const vw = webcamVideo.videoWidth;
    const vh = webcamVideo.videoHeight;
    const scale = Math.max(w / vw, h / vh) * zoom;
    const sw = w / scale;
    const sh = h / scale;
    const sx = (vw - sw) / 2;
    const sy = (vh - sh) / 2;
    sourceCtx.drawImage(webcamVideo, sx, sy, sw, sh, 0, 0, w, h);
  } else if (zoom > 1) {
    const zw = Math.round(w * zoom);
    const zh = Math.round(h * zoom);
    sourceCtx.save();
    sourceCtx.translate(-(zw - w) / 2, -(zh - h) / 2);
    renderScene(sourceCtx, state.sceneId, zw, zh, tSec);
    sourceCtx.restore();
  } else {
    renderScene(sourceCtx, state.sceneId, w, h, tSec);
  }

  // Apply gentle visual brightness shift when user moves ambient EV trim slider
  if (state.evTrim !== 0) {
    const alpha = clamp(Math.abs(state.evTrim) * 0.075, 0, 0.55);
    sourceCtx.fillStyle = state.evTrim > 0 ? `rgba(255,250,238,${alpha})` : `rgba(4,6,10,${alpha})`;
    sourceCtx.fillRect(0, 0, w, h);
  }

  // 2) Analyze pixels (~12 fps for crisp real-time telemetry without CPU churn)
  const shouldAnalyze = now - lastMeterAt >= 85 || !lastAnalysis;
  const frameImg = sourceCtx.getImageData(0, 0, w, h);

  if (shouldAnalyze) {
    lastMeterAt = now;
    const scene = getCurrentScene();
    const baseEv = clamp((state.useWebcam ? 10.5 : scene.baseEV100) + state.evTrim, 1, 17);
    const analysis = analyzeImageData(frameImg, {
      sceneBaseEV100: baseEv,
      sceneBaseKelvin: state.useWebcam ? 5400 : scene.baseKelvin,
      meteringMode: state.meteringMode,
      spotPos: state.spotPos,
      spotA: state.spotA,
      spotB: state.spotB
    });
    lastAnalysis = analysis;
    state.measuredEV100 = analysis.measuredEV100;
    state.currentKelvin = analysis.kelvin;
    state.currentTintLabel = analysis.tintLabel;

    drawHistogram(analysis.histogram);
    updateExposureUI();
  }

  // 3) Render live viewfinder canvas with optional Monochrome / Zebra / False Color overlay
  if (state.overlayMode === 'mono') {
    applyMonochromeOverlay(frameImg);
    vfCtx.putImageData(frameImg, 0, 0);
  } else if (state.overlayMode === 'zebra') {
    zebraPhase += 0.35;
    applyZebraOverlay(frameImg, 94, zebraPhase);
    vfCtx.putImageData(frameImg, 0, 0);
  } else if (state.overlayMode === 'falseColor') {
    applyFalseColorOverlay(frameImg);
    vfCtx.putImageData(frameImg, 0, 0);
  } else {
    vfCtx.putImageData(frameImg, 0, 0);
  }

  requestAnimationFrame(tick);
}

// ======================================================================
// Interactive Viewfinder Pointer Handling (Spot Drag & Zone A/B Pinning)
// ======================================================================
let draggingSpot = false;

function vfNormFromEvent(e) {
  const rect = viewfinderEl.getBoundingClientRect();
  return {
    x: clamp((e.clientX - rect.left) / rect.width, 0.04, 0.96),
    y: clamp((e.clientY - rect.top) / rect.height, 0.04, 0.96)
  };
}

function moveSpot(pos) {
  state.spotPos = pos;
  spotReticleEl.style.left = `${pos.x * 100}%`;
  spotReticleEl.style.top = `${pos.y * 100}%`;
  lastMeterAt = 0; // force immediate re-meter
}

viewfinderEl.addEventListener('pointerdown', (e) => {
  if (e.target.closest('.vf-pin-bar') || e.target.closest('.vf-histogram') || e.target.closest('.vf-top-left')) return;
  const pos = vfNormFromEvent(e);

  if (state.pinPlacement === 'A') {
    state.spotA = pos;
    state.pinPlacement = null;
    lastMeterAt = 0;
    haptics.latch(true);
    showToast('已标记暗部/基准点 A');
    updateExposureUI();
    return;
  }
  if (state.pinPlacement === 'B') {
    state.spotB = pos;
    state.pinPlacement = null;
    lastMeterAt = 0;
    haptics.latch(true);
    showToast('已标记亮部/对照点 B');
    updateExposureUI();
    return;
  }

  // Auto-switch to spot metering when user clicks/drags viewfinder directly
  if (state.meteringMode !== 'spot') {
    setMetering('spot');
  }
  draggingSpot = true;
  viewfinderEl.setPointerCapture(e.pointerId);
  moveSpot(pos);
});

viewfinderEl.addEventListener('pointermove', (e) => {
  if (!draggingSpot) return;
  moveSpot(vfNormFromEvent(e));
});

viewfinderEl.addEventListener('pointerup', () => {
  draggingSpot = false;
});

viewfinderEl.addEventListener('pointercancel', () => {
  draggingSpot = false;
});

// Zone Pin toolbar
$('btn-pin-a').addEventListener('click', (e) => {
  e.stopPropagation();
  state.pinPlacement = state.pinPlacement === 'A' ? null : 'A';
  haptics.modeClick();
  if (state.pinPlacement === 'A') showToast('请点击取景画面标记点 A');
  updateExposureUI();
});

$('btn-pin-b').addEventListener('click', (e) => {
  e.stopPropagation();
  state.pinPlacement = state.pinPlacement === 'B' ? null : 'B';
  haptics.modeClick();
  if (state.pinPlacement === 'B') showToast('请点击取景画面标记点 B');
  updateExposureUI();
});

$('btn-pin-clear').addEventListener('click', (e) => {
  e.stopPropagation();
  state.spotA = null;
  state.spotB = null;
  state.pinPlacement = null;
  lastMeterAt = 0;
  haptics.modeClick();
  updateExposureUI();
});

// Histogram collapse/expand
$('vf-histogram').addEventListener('click', (e) => {
  e.stopPropagation();
  state.showHistogram = !state.showHistogram;
  $('vf-histogram').classList.toggle('collapsed', !state.showHistogram);
  haptics.modeClick();
});

// ======================================================================
// Exposure Readouts, Knurled Dial, Mode & Tool Buttons
// ======================================================================
$('tile-aperture').addEventListener('click', () => {
  state.dialTarget = state.mode === 'P' ? 'programShift' : state.mode === 'S' ? 'evComp' : 'aperture';
  haptics.modeClick();
  updateExposureUI();
});

$('tile-shutter').addEventListener('click', () => {
  state.dialTarget = state.mode === 'P' ? 'programShift' : state.mode === 'A' ? 'evComp' : 'shutter';
  haptics.modeClick();
  updateExposureUI();
});

$('tile-iso').addEventListener('click', () => {
  state.dialTarget = 'iso';
  haptics.modeClick();
  updateExposureUI();
});

$('btn-ev-comp').addEventListener('click', () => {
  state.dialTarget = 'evComp';
  haptics.modeClick();
  updateExposureUI();
});

$('btn-match').addEventListener('click', () => {
  if (state.mode !== 'M') return;
  const matched = matchManualShutter(getCurrentExposure().effectiveEV100, ISOS[state.isoIndex], state.apertureIndex, 0);
  state.shutterIndex = matched;
  haptics.latch(true);
  showToast(`已匹配快门 ${SHUTTERS[matched].label}`);
  updateExposureUI();
});

// Optical Zoom toggle (1x / 2x / 3x)
$('btn-zoom').addEventListener('click', (e) => {
  e.stopPropagation();
  state.zoomIndex = (state.zoomIndex + 1) % ZOOM_LEVELS.length;
  const z = ZOOM_LEVELS[state.zoomIndex];
  $('btn-zoom').textContent = `${z}x`;
  lastMeterAt = 0;
  haptics.modeClick();
  showToast(z === 1 ? '主摄视角 1x' : `长焦测光放大 ${z}x`);
});

// Low-Light Advisory quick fix (+0.7 EV)
$('btn-lowlight-fix').addEventListener('click', (e) => {
  e.stopPropagation();
  state.evCompIndex = 11; // +0.7 EV
  haptics.latch(true);
  showToast('已应用暗光防欠曝补偿 +0.7 EV');
  updateExposureUI();
});

// Zen Street Mode / Pro Mode Toggle
function toggleZenMode() {
  state.zenMode = !state.zenMode;
  $('iphone-screen').classList.toggle('zen-mode', state.zenMode);
  $('btn-zen').classList.toggle('active', state.zenMode);
  $('btn-zen').setAttribute('aria-pressed', String(state.zenMode));
  $('zen-btn-label').textContent = state.zenMode ? '专业' : '极简';
  haptics.modeClick();
  showToast(state.zenMode ? '极简街拍模式：大字高对比度' : '专业测光模式：全工具展开');
}
$('btn-zen').addEventListener('click', toggleZenMode);

// Knurled wheel interactions (drag, wheel, nudge, keyboard)
const knurledEl = $('knurled-wheel');
let dialDragActive = false;
let dialLastX = 0;
let dialAccum = 0;

knurledEl.addEventListener('pointerdown', (e) => {
  dialDragActive = true;
  dialLastX = e.clientX;
  dialAccum = 0;
  knurledEl.setPointerCapture(e.pointerId);
});

knurledEl.addEventListener('pointermove', (e) => {
  if (!dialDragActive) return;
  const dx = e.clientX - dialLastX;
  dialLastX = e.clientX;
  dialAccum += dx;
  const stepPx = 18;
  while (Math.abs(dialAccum) >= stepPx) {
    stepActiveDial(dialAccum > 0 ? -1 : 1);
    dialAccum -= Math.sign(dialAccum) * stepPx;
  }
});

knurledEl.addEventListener('pointerup', () => {
  dialDragActive = false;
});
knurledEl.addEventListener('pointercancel', () => {
  dialDragActive = false;
});

knurledEl.addEventListener(
  'wheel',
  (e) => {
    e.preventDefault();
    stepActiveDial(e.deltaY > 0 ? -1 : 1);
  },
  { passive: false }
);

knurledEl.addEventListener('keydown', (e) => {
  if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') {
    e.preventDefault();
    stepActiveDial(-1);
  } else if (e.key === 'ArrowRight' || e.key === 'ArrowUp') {
    e.preventDefault();
    stepActiveDial(1);
  }
});

$('dial-prev').addEventListener('click', () => stepActiveDial(-1));
$('dial-next').addEventListener('click', () => stepActiveDial(1));

// Mode & Metering buttons
document.querySelectorAll('.mode-btn').forEach((btn) => {
  btn.addEventListener('click', () => setMode(btn.dataset.mode));
});
document.querySelectorAll('.meter-btn').forEach((btn) => {
  btn.addEventListener('click', () => setMetering(btn.dataset.meter));
});

function toggleAEL() {
  state.aelLocked = !state.aelLocked;
  if (state.aelLocked) {
    state.lockedEV100 = state.measuredEV100;
    showToast(`已锁定测光 EV ${getCurrentExposure().effectiveEV100.toFixed(1)}`);
  } else {
    state.lockedEV100 = null;
    showToast('已解除 AEL 锁定');
  }
  $('btn-ael').classList.toggle('active', state.aelLocked);
  $('btn-ael').setAttribute('aria-pressed', String(state.aelLocked));
  haptics.latch(state.aelLocked);
  updateExposureUI();
}

// AEL Lock
$('btn-ael').addEventListener('click', toggleAEL);

// Physical iPhone Side Hardware Buttons
$('hw-btn-action').addEventListener('click', toggleZenMode);
$('hw-btn-vol-up').addEventListener('click', toggleAEL);
$('hw-btn-vol-down').addEventListener('click', () => logCurrentShot());

// Convenient desktop keyboard mirrors for hardware buttons
window.addEventListener('keydown', (e) => {
  if (['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName)) return;
  if (e.code === 'Space') {
    e.preventDefault();
    toggleAEL();
  } else if (e.key === 'z' || e.key === 'Z') {
    toggleZenMode();
  } else if (e.key === 'Enter' && document.activeElement?.tagName !== 'BUTTON') {
    logCurrentShot();
  }
});

// Visual overlay toggle (OFF / Zebra / False Color)
$('btn-overlay').addEventListener('click', () => {
  const curIdx = OVERLAY_MODES.findIndex((o) => o.id === state.overlayMode);
  const next = OVERLAY_MODES[(curIdx + 1) % OVERLAY_MODES.length];
  state.overlayMode = next.id;
  $('tiny-overlay').textContent = next.label;
  $('btn-overlay').classList.toggle('active', next.id !== 'none');
  $('fc-legend').classList.toggle('visible', next.id === 'falseColor');
  haptics.modeClick();
  showToast(`视觉辅助：${next.label}`);
});

// Frameline cycle
$('btn-frameline').addEventListener('click', () => {
  state.framelineIndex = (state.framelineIndex + 1) % FRAMELINES.length;
  applyFrameline();
  haptics.modeClick();
  const fl = FRAMELINES[state.framelineIndex];
  showToast(`框线：${fl.label} · ${fl.cropDesc}`);
});

// Theme cycle button inside phone
$('btn-cycle-theme').addEventListener('click', () => {
  const curIdx = THEMES.findIndex((t) => t.id === state.theme);
  const next = THEMES[(curIdx + 1) % THEMES.length];
  setTheme(next.id, true);
});

// ======================================================================
// Film Exposure Notebook (Log Shot, Sheet, Edit, Delete, CSV / MD Export)
// ======================================================================
function captureThumbnail() {
  const tmp = document.createElement('canvas');
  tmp.width = 160;
  tmp.height = 128;
  const tctx = tmp.getContext('2d');
  tctx.drawImage(sourceCanvas, 0, 0, tmp.width, tmp.height);
  return tmp.toDataURL('image/jpeg', 0.72);
}

function logCurrentShot() {
  const res = getCurrentExposure();
  const ev100 = res.effectiveEV100;
  const filter = getCurrentFilter();
  const film = getFilmProfile(state.filmProfileId);
  const cam = getCameraProfile(state.cameraProfileId);

  // Trigger viewfinder flash + mechanical shutter sound
  const flash = $('vf-flash');
  flash.classList.add('fire');
  requestAnimationFrame(() => requestAnimationFrame(() => flash.classList.remove('fire')));
  haptics.shutter();

  let zoneDelta = null;
  if (state.spotA && state.spotB && lastAnalysis?.spotA_EV100 !== null && lastAnalysis?.spotB_EV100 !== null) {
    zoneDelta = Number(Math.abs(lastAnalysis.spotB_EV100 - lastAnalysis.spotA_EV100).toFixed(1));
  }

  const nextFrameNum = state.logs.length > 0 ? Math.max(...state.logs.map((l) => l.frame)) + 1 : 1;
  const entry = {
    id: `${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
    frame: nextFrameNum,
    timestamp: new Date().toLocaleTimeString('zh-CN', { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
    mode: res.mode === 'P' && res.isProgramShifted ? 'P*' : res.mode,
    metering: METERING_LABELS[state.meteringMode],
    aperture: `f/${res.aperture.label}`,
    shutter: res.isReciprocityActive ? `${res.compensatedShutterLabel}(倒易)` : res.shutter.label,
    iso: res.iso,
    ev100: Number(ev100.toFixed(1)),
    evComp: formatEV(res.evComp, true),
    kelvin: `${state.currentKelvin}K`,
    focal: FRAMELINES[state.framelineIndex].label,
    filter: filter.stops > 0 ? filter.short : '',
    filmStock: film.id !== 'none' ? film.short : '',
    cameraProfile: cam.id !== 'full' ? cam.short : '',
    zoneDelta,
    scene: state.useWebcam ? '实时摄像头' : getCurrentScene().name,
    note: '',
    thumb: captureThumbnail()
  };

  state.logs.unshift(entry);
  saveLogs();
  renderNotebook();
  showToast(`已记录第 #${String(nextFrameNum).padStart(2, '0')} 张 · ${entry.aperture} ${entry.shutter}`);
}

function renderNotebook() {
  const count = state.logs.length;
  $('log-count-badge').textContent = String(count);
  $('sheet-count-text').textContent = `共 ${count} 张记录`;
  $('roll-name-input').value = state.rollName;

  const listEl = $('sheet-list');
  listEl.innerHTML = '';

  if (count === 0) {
    const empty = document.createElement('div');
    empty.className = 'sheet-empty';
    empty.textContent = '还没有曝光记录。调节好参数后，点击底部红色快门按钮即可把缩略图、光圈快门、测光模式、色温与反差保存到本卷笔记。';
    listEl.appendChild(empty);
    return;
  }

  for (const item of state.logs) {
    const card = document.createElement('div');
    card.className = 'log-card';

    const img = document.createElement('img');
    img.className = 'log-thumb';
    img.src = item.thumb;
    img.alt = `第 ${item.frame} 张缩略图`;

    const body = document.createElement('div');
    body.className = 'log-body';

    const top = document.createElement('div');
    top.className = 'log-top';

    const left = document.createElement('div');
    left.style.display = 'flex';
    left.style.alignItems = 'center';
    left.style.gap = '6px';
    const frameSpan = document.createElement('span');
    frameSpan.className = 'log-frame';
    frameSpan.textContent = `#${String(item.frame).padStart(2, '0')}`;
    const paramSpan = document.createElement('span');
    paramSpan.className = 'log-params';
    paramSpan.textContent = `${item.aperture} · ${item.shutter} · ISO${item.iso}`;
    left.append(frameSpan, paramSpan);

    const delBtn = document.createElement('button');
    delBtn.type = 'button';
    delBtn.className = 'log-del-btn';
    delBtn.textContent = '删除';
    delBtn.addEventListener('click', () => {
      state.logs = state.logs.filter((l) => l.id !== item.id);
      saveLogs();
      renderNotebook();
    });

    top.append(left, delBtn);

    const meta = document.createElement('div');
    meta.className = 'log-meta';
    const extras = [item.cameraProfile, item.filmStock, item.filter].filter(Boolean).join(' · ');
    meta.textContent = `${item.mode} · ${item.metering} · EV${item.ev100} · ${item.kelvin} · ${item.focal}${extras ? ` · ${extras}` : ''}${item.zoneDelta !== null ? ` · Δ${item.zoneDelta}EV` : ''} · ${item.timestamp}`;

    const noteInput = document.createElement('input');
    noteInput.type = 'text';
    noteInput.className = 'log-note-input';
    noteInput.placeholder = '添加拍摄备注（冲洗后核对）…';
    noteInput.value = item.note || '';
    noteInput.addEventListener('change', () => {
      item.note = noteInput.value;
      saveLogs();
    });

    body.append(top, meta, noteInput);
    card.append(img, body);
    listEl.appendChild(card);
  }
}

function downloadFile(filename, content, mime) {
  const blob = new Blob([content], { type: mime });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

$('btn-log-shot').addEventListener('click', logCurrentShot);

function closeAllOverlays() {
  $('sheet-backdrop').classList.remove('open');
  $('log-sheet').classList.remove('open');
  $('gear-sheet').classList.remove('open');
  $('bulb-modal').classList.remove('open');
}

function openSheet(open) {
  closeAllOverlays();
  if (open) {
    $('sheet-backdrop').classList.add('open');
    $('log-sheet').classList.add('open');
    renderNotebook();
  }
}

$('btn-notebook').addEventListener('click', () => openSheet(true));
$('btn-close-sheet').addEventListener('click', () => closeAllOverlays());
$('sheet-backdrop').addEventListener('click', () => {
  stopBulbTimer();
  closeAllOverlays();
});

// ======================================================================
// Gear / Filter / Film Reciprocity / Sensor Calibration Sheet
// ======================================================================
function renderGearSheet() {
  const cam = getCameraProfile(state.cameraProfileId);
  const film = getFilmProfile(state.filmProfileId);
  const filter = getCurrentFilter();

  $('gear-camera-spec').textContent = cam.spec;
  $('gear-film-note').textContent = film.note;
  $('gear-filter-note').textContent = filter.stops > 0 ? `${filter.label} (-${filter.stops} EV)` : '0 EV';
  $('gear-cal-val').textContent = `${state.calibrationEV > 0 ? '+' : ''}${state.calibrationEV.toFixed(1)} EV`;
  $('gear-cal-slider').value = String(state.calibrationEV);

  const camGrid = $('gear-camera-grid');
  camGrid.innerHTML = '';
  for (const p of CAMERA_PROFILES) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `gear-chip${state.cameraProfileId === p.id ? ' active' : ''}`;
    btn.innerHTML = `<strong>${p.short}</strong><span>${p.spec}</span>`;
    btn.addEventListener('click', () => {
      state.cameraProfileId = p.id;
      haptics.modeClick();
      renderGearSheet();
      updateExposureUI();
    });
    camGrid.appendChild(btn);
  }

  const filmGrid = $('gear-film-grid');
  filmGrid.innerHTML = '';
  for (const f of FILM_PROFILES) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `gear-chip${state.filmProfileId === f.id ? ' active' : ''}`;
    btn.innerHTML = `<strong>${f.short}</strong><span>${f.note}</span>`;
    btn.addEventListener('click', () => {
      state.filmProfileId = f.id;
      haptics.modeClick();
      renderGearSheet();
      updateExposureUI();
    });
    filmGrid.appendChild(btn);
  }

  const filterGrid = $('gear-filter-grid');
  filterGrid.innerHTML = '';
  for (const fl of FILTER_PRESETS) {
    const btn = document.createElement('button');
    btn.type = 'button';
    btn.className = `gear-chip${state.filterId === fl.id ? ' active' : ''}`;
    btn.innerHTML = `<strong>${fl.short}</strong><span>${fl.stops > 0 ? `+${fl.stops}` : '0'}</span>`;
    btn.addEventListener('click', () => {
      state.filterId = fl.id;
      haptics.modeClick();
      renderGearSheet();
      updateExposureUI();
    });
    filterGrid.appendChild(btn);
  }
}

$('btn-gear').addEventListener('click', () => {
  closeAllOverlays();
  renderGearSheet();
  $('sheet-backdrop').classList.add('open');
  $('gear-sheet').classList.add('open');
  haptics.modeClick();
});
$('btn-close-gear').addEventListener('click', closeAllOverlays);

$('gear-cal-slider').addEventListener('input', (e) => {
  state.calibrationEV = Number(e.target.value);
  $('gear-cal-val').textContent = `${state.calibrationEV > 0 ? '+' : ''}${state.calibrationEV.toFixed(1)} EV`;
  updateExposureUI();
});

$('btn-apply-ref-cal').addEventListener('click', () => {
  const val = parseFloat($('gear-ref-ev').value);
  if (!Number.isFinite(val)) return showToast('请输入参考测光表 EV100');
  const raw = getEffectiveEV100();
  state.calibrationEV = clamp(Number((val - raw).toFixed(1)), -2.0, 2.0);
  renderGearSheet();
  updateExposureUI();
  haptics.latch(true);
  showToast(`已对齐参考表，偏移 ${state.calibrationEV > 0 ? '+' : ''}${state.calibrationEV.toFixed(1)} EV`);
});

$('btn-reset-cal').addEventListener('click', () => {
  state.calibrationEV = 0;
  $('gear-ref-ev').value = '';
  renderGearSheet();
  updateExposureUI();
  haptics.modeClick();
});

// ======================================================================
// Built-in Bulb / Reciprocity Countdown Timer
// ======================================================================
const BULB_CIRC = 2 * Math.PI * 64;
let bulbRemaining = 0;
let bulbTotal = 8;
let bulbTimerId = null;

function renderBulbDisplay() {
  $('bulb-time-main').textContent = formatSeconds(bulbRemaining);
  const progress = bulbTotal > 0 ? clamp(1 - bulbRemaining / bulbTotal, 0, 1) : 0;
  $('bulb-ring-fg').style.strokeDashoffset = `${(BULB_CIRC * progress).toFixed(2)}`;
  $('btn-bulb-toggle').textContent = bulbTimerId ? '暂停' : bulbRemaining <= 0.05 ? '完成 / 重来' : '开始曝光';
}

function stopBulbTimer() {
  if (bulbTimerId) {
    clearInterval(bulbTimerId);
    bulbTimerId = null;
  }
}

$('btn-bulb-trigger').addEventListener('click', () => {
  stopBulbTimer();
  bulbTotal = Math.max(1, lastBulbTargetSeconds);
  bulbRemaining = bulbTotal;
  const film = getFilmProfile(state.filmProfileId);
  $('bulb-film-name').textContent = film.id !== 'none' ? film.name : '长曝倒计时';
  $('bulb-time-sub').textContent =
    Math.abs(lastBulbTargetSeconds - lastBulbMeteredSeconds) > 0.2
      ? `原测光 ${formatSeconds(lastBulbMeteredSeconds)} → 倒易律补偿`
      : `目标快门 ${formatSeconds(lastBulbMeteredSeconds)}`;
  renderBulbDisplay();
  closeAllOverlays();
  $('sheet-backdrop').classList.add('open');
  $('bulb-modal').classList.add('open');
  haptics.modeClick();
});

$('btn-close-bulb').addEventListener('click', () => {
  stopBulbTimer();
  closeAllOverlays();
});

$('btn-bulb-toggle').addEventListener('click', () => {
  if (bulbTimerId) {
    stopBulbTimer();
    renderBulbDisplay();
    return;
  }
  if (bulbRemaining <= 0.05) bulbRemaining = bulbTotal;
  haptics.shutter();
  const startedAt = performance.now();
  const startRem = bulbRemaining;
  bulbTimerId = setInterval(() => {
    const elapsed = (performance.now() - startedAt) / 1000;
    bulbRemaining = Math.max(0, startRem - elapsed);
    renderBulbDisplay();
    if (bulbRemaining <= 0) {
      stopBulbTimer();
      renderBulbDisplay();
      haptics.timerChime();
      showToast('曝光计时完成，请关闭快门');
    }
  }, 80);
  renderBulbDisplay();
});

$('btn-bulb-reset').addEventListener('click', () => {
  stopBulbTimer();
  bulbRemaining = bulbTotal;
  renderBulbDisplay();
  haptics.modeClick();
});

$('roll-name-input').addEventListener('change', (e) => {
  state.rollName = e.target.value.trim() || 'Roll #01';
  saveLogs();
});

$('btn-export-csv').addEventListener('click', () => {
  if (state.logs.length === 0) return showToast('暂无记录可导出');
  const header = 'Frame,Time,Mode,Metering,Aperture,Shutter,ISO,EV100,EVComp,Kelvin,Focal,ZoneDelta,Note\n';
  const rows = state.logs
    .slice()
    .reverse()
    .map((l) =>
      [
        l.frame,
        l.timestamp,
        l.mode,
        l.metering,
        l.aperture,
        l.shutter,
        l.iso,
        l.ev100,
        l.evComp,
        l.kelvin,
        l.focal,
        l.zoneDelta ?? '',
        `"${(l.note || '').replace(/"/g, '""')}"`
      ].join(',')
    )
    .join('\n');
  downloadFile(`${state.rollName.replace(/[^\w\u4e00-\u9fa5-]+/g, '_')}.csv`, '\uFEFF' + header + rows, 'text/csv;charset=utf-8');
  showToast('已导出 CSV 曝光记录');
});

$('btn-export-md').addEventListener('click', () => {
  if (state.logs.length === 0) return showToast('暂无记录可导出');
  const lines = [
    `# ${state.rollName}`,
    '',
    '| 张号 | 光圈 | 快门 | ISO | 档位 | 测光 | EV100 | 色温 | 框线 | 反差 | 备注 |',
    '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |'
  ];
  for (const l of state.logs.slice().reverse()) {
    lines.push(`| #${String(l.frame).padStart(2, '0')} | ${l.aperture} | ${l.shutter} | ${l.iso} | ${l.mode} | ${l.metering} | ${l.ev100} | ${l.kelvin} | ${l.focal} | ${l.zoneDelta !== null ? `Δ${l.zoneDelta}EV` : '-'} | ${l.note || '-'} |`);
  }
  downloadFile(`${state.rollName.replace(/[^\w\u4e00-\u9fa5-]+/g, '_')}.md`, lines.join('\n'), 'text/markdown;charset=utf-8');
  showToast('已导出 Markdown 笔记');
});

// ======================================================================
// Outer Desktop Studio Dock Controls
// ======================================================================
document.querySelectorAll('[data-theme-pick]').forEach((btn) => {
  btn.addEventListener('click', () => setTheme(btn.dataset.themePick, true));
});

function stopWebcam() {
  if (webcamStream) {
    webcamStream.getTracks().forEach((t) => t.stop());
    webcamStream = null;
  }
  state.useWebcam = false;
  $('btn-webcam').classList.remove('active');
  $('webcam-label').textContent = '启用电脑摄像头实时测光';
}

document.querySelectorAll('.scene-btn').forEach((btn) => {
  btn.addEventListener('click', () => {
    stopWebcam();
    state.sceneId = btn.dataset.scene;
    document.querySelectorAll('.scene-btn').forEach((b) => b.classList.toggle('active', b === btn));
    const sc = getCurrentScene();
    $('scene-hint-banner').textContent = sc.hint;
    lastMeterAt = 0;
    haptics.modeClick();
    showToast(`场景：${sc.name}`);
  });
});

$('btn-webcam').addEventListener('click', async () => {
  if (state.useWebcam) {
    stopWebcam();
    lastMeterAt = 0;
    showToast('已切回测试场景');
    return;
  }
  if (!navigator.mediaDevices?.getUserMedia) {
    showToast('当前环境不支持摄像头访问');
    return;
  }
  try {
    webcamStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: 'environment' }, audio: false });
    webcamVideo.srcObject = webcamStream;
    state.useWebcam = true;
    document.querySelectorAll('.scene-btn').forEach((b) => b.classList.remove('active'));
    $('btn-webcam').classList.add('active');
    $('webcam-label').textContent = '正在实时测光（点击关闭）';
    $('scene-hint-banner').textContent = '已接入真实摄像头画面，拖动点测光对准不同物体即可测光';
    lastMeterAt = 0;
    showToast('已开启实时摄像头测光');
  } catch {
    showToast('未获得摄像头权限');
  }
});

$('ev-trim-slider').addEventListener('input', (e) => {
  state.evTrim = Number(e.target.value);
  $('ev-trim-label').textContent = `${state.evTrim > 0 ? '+' : ''}${state.evTrim.toFixed(1)} EV`;
  lastMeterAt = 0;
});

$('btn-audio-toggle').addEventListener('click', () => {
  state.audioEnabled = !state.audioEnabled;
  haptics.setEnabled(state.audioEnabled);
  $('btn-audio-toggle').textContent = state.audioEnabled ? '已开启' : '已静音';
  $('btn-audio-toggle').classList.toggle('active', state.audioEnabled);
  if (state.audioEnabled) haptics.modeClick();
});

// Boot
setTheme('instrument', false);
matrixGridEl.classList.add('visible');
applyFrameline();
renderNotebook();
updateExposureUI();
requestAnimationFrame(tick);
