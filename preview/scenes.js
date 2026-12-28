/**
 * Procedural photographic test scenes with authentic dynamic range, highlights,
 * shadows, and color temperatures for LumaMeter's pixel-level metering engine.
 */

export const SCENES = [
  {
    id: 'golden-portrait',
    name: '逆光人像',
    subtitle: '黄金时刻 · 高反差逆光',
    baseEV100: 13.5,
    baseKelvin: 3800,
    hint: '试试点测光拖到人脸 vs 背后落日'
  },
  {
    id: 'neon-tokyo',
    name: '雨夜霓虹',
    subtitle: '赛博街景 · 暗部与高光共存',
    baseEV100: 6.2,
    baseKelvin: 4600,
    hint: '切换「高光重点」看招牌保护效果'
  },
  {
    id: 'courtyard-arch',
    name: '光影庭院',
    subtitle: '午后建筑 · 极端明暗反差',
    baseEV100: 14.8,
    baseKelvin: 5600,
    hint: '用 A/B 双点钉住暗部廊柱与亮墙'
  },
  {
    id: 'studio-still',
    name: '影棚静物',
    subtitle: '伦勃朗光 · 标准中灰渐变',
    baseEV100: 9.4,
    baseKelvin: 5200,
    hint: '开启「伪色」观察绿色 18% 中灰'
  }
];

function drawGoldenPortrait(ctx, w, h, time) {
  // Warm sunset sky gradient
  const sky = ctx.createLinearGradient(0, 0, 0, h);
  sky.addColorStop(0.0, '#2a3352');
  sky.addColorStop(0.28, '#8a4c4b');
  sky.addColorStop(0.55, '#e2884b');
  sky.addColorStop(0.76, '#f6c278');
  sky.addColorStop(1.0, '#1e1718');
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, w, h);

  // Subtle breathing sun position
  const sunX = w * 0.72 + Math.sin(time * 0.35) * 4;
  const sunY = h * 0.36;

  // Atmospheric sun halo
  const halo = ctx.createRadialGradient(sunX, sunY, w * 0.02, sunX, sunY, w * 0.65);
  halo.addColorStop(0.0, 'rgba(255, 252, 235, 1)');
  halo.addColorStop(0.09, 'rgba(255, 238, 180, 0.96)');
  halo.addColorStop(0.25, 'rgba(252, 168, 86, 0.55)');
  halo.addColorStop(0.58, 'rgba(222, 108, 52, 0.16)');
  halo.addColorStop(1.0, 'rgba(222, 108, 52, 0)');
  ctx.fillStyle = halo;
  ctx.fillRect(0, 0, w, h);

  // Bright sun disc (triggers Zebra >95% IRE)
  ctx.beginPath();
  ctx.arc(sunX, sunY, w * 0.075, 0, Math.PI * 2);
  ctx.fillStyle = '#fffdf5';
  ctx.fill();

  // Distant sea/horizon ridge
  ctx.fillStyle = '#2d2326';
  ctx.beginPath();
  ctx.moveTo(0, h * 0.67);
  ctx.quadraticCurveTo(w * 0.25, h * 0.61, w * 0.55, h * 0.66);
  ctx.quadraticCurveTo(w * 0.82, h * 0.63, w, h * 0.68);
  ctx.lineTo(w, h);
  ctx.lineTo(0, h);
  ctx.closePath();
  ctx.fill();

  // Bokeh highlights in background
  const bokehs = [
    [0.18, 0.48, 0.06, 0.22],
    [0.86, 0.52, 0.045, 0.28],
    [0.58, 0.28, 0.032, 0.2],
    [0.14, 0.28, 0.04, 0.14]
  ];
  for (const [bx, by, br, ba] of bokehs) {
    ctx.beginPath();
    ctx.arc(w * bx, h * by, w * br, 0, Math.PI * 2);
    ctx.fillStyle = `rgba(255, 224, 158, ${ba})`;
    ctx.fill();
  }

  // Subject silhouette (classic backlit portrait: dark shadow side + bright rim + warm cheek)
  const cx = w * 0.42;
  const headY = h * 0.41;
  const headR = w * 0.135;

  // Shoulders / coat (deep Zone II-III shadow)
  ctx.fillStyle = '#181416';
  ctx.beginPath();
  ctx.ellipse(cx - w * 0.01, h * 0.94, w * 0.34, h * 0.36, 0, Math.PI, Math.PI * 2);
  ctx.lineTo(cx + w * 0.34, h);
  ctx.lineTo(cx - w * 0.36, h);
  ctx.closePath();
  ctx.fill();

  // Rim highlight on right shoulder from setting sun
  ctx.strokeStyle = 'rgba(255, 212, 132, 0.85)';
  ctx.lineWidth = Math.max(2, w * 0.012);
  ctx.beginPath();
  ctx.arc(cx - w * 0.01, h * 0.94, w * 0.335, -0.95, -0.1);
  ctx.stroke();

  // Neck
  ctx.fillStyle = '#332220';
  ctx.fillRect(cx - headR * 0.34, headY + headR * 0.78, headR * 0.68, headR * 0.85);

  // Head hair/shadow base
  ctx.beginPath();
  ctx.ellipse(cx, headY, headR * 1.02, headR * 1.2, 0, 0, Math.PI * 2);
  ctx.fillStyle = '#1c1414';
  ctx.fill();

  // Soft warm lit face plane (Zone V-VI target for skin metering)
  const faceGrad = ctx.createRadialGradient(
    cx + headR * 0.52,
    headY - headR * 0.08,
    headR * 0.08,
    cx + headR * 0.12,
    headY + headR * 0.1,
    headR * 1.15
  );
  faceGrad.addColorStop(0.0, '#f3c396');
  faceGrad.addColorStop(0.38, '#b97e5d');
  faceGrad.addColorStop(0.75, '#4b312a');
  faceGrad.addColorStop(1.0, '#1a1213');
  ctx.beginPath();
  ctx.ellipse(cx + headR * 0.12, headY + headR * 0.04, headR * 0.82, headR * 1.04, 0.06, 0, Math.PI * 2);
  ctx.fillStyle = faceGrad;
  ctx.fill();

  // Golden rim glow along hair edge
  ctx.strokeStyle = 'rgba(255, 226, 156, 0.92)';
  ctx.lineWidth = Math.max(2, w * 0.011);
  ctx.beginPath();
  ctx.ellipse(cx, headY, headR * 1.0, headR * 1.18, 0, -1.25, 0.7);
  ctx.stroke();

  // Subtle lens flare veil
  const flare = ctx.createLinearGradient(sunX, sunY, cx - w * 0.25, h * 0.82);
  flare.addColorStop(0.0, 'rgba(255, 232, 180, 0.22)');
  flare.addColorStop(0.5, 'rgba(244, 152, 82, 0.07)');
  flare.addColorStop(1.0, 'rgba(255, 200, 120, 0)');
  ctx.fillStyle = flare;
  ctx.fillRect(0, 0, w, h);
}

function drawNeonTokyo(ctx, w, h, time) {
  // Deep rain-night sky
  const bg = ctx.createLinearGradient(0, 0, 0, h);
  bg.addColorStop(0.0, '#05070e');
  bg.addColorStop(0.52, '#0d1120');
  bg.addColorStop(0.68, '#171525');
  bg.addColorStop(1.0, '#07080d');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  // Dark flanking buildings
  ctx.fillStyle = '#090b12';
  ctx.fillRect(0, 0, w * 0.28, h * 0.69);
  ctx.fillRect(w * 0.7, 0, w * 0.3, h * 0.69);

  // Midground alley buildings
  ctx.fillStyle = '#111524';
  ctx.fillRect(w * 0.28, h * 0.08, w * 0.42, h * 0.62);

  // Neon signs (pulsing slightly)
  const pulse = 0.92 + Math.sin(time * 2.1) * 0.08;

  // Magenta vertical sign (left)
  const magGlow = ctx.createRadialGradient(w * 0.2, h * 0.31, 2, w * 0.2, h * 0.31, w * 0.28);
  magGlow.addColorStop(0, `rgba(255, 58, 168, ${0.55 * pulse})`);
  magGlow.addColorStop(1, 'rgba(255, 58, 168, 0)');
  ctx.fillStyle = magGlow;
  ctx.fillRect(0, 0, w * 0.55, h * 0.7);

  ctx.fillStyle = `rgba(255, 224, 245, ${0.98 * pulse})`;
  ctx.shadowColor = '#ff38a8';
  ctx.shadowBlur = 18;
  ctx.fillRect(w * 0.16, h * 0.16, w * 0.075, h * 0.29);
  ctx.shadowBlur = 0;

  // Cyan horizontal sign (right)
  const cyanGlow = ctx.createRadialGradient(w * 0.76, h * 0.26, 2, w * 0.76, h * 0.26, w * 0.28);
  cyanGlow.addColorStop(0, 'rgba(34, 232, 255, 0.5)');
  cyanGlow.addColorStop(1, 'rgba(34, 232, 255, 0)');
  ctx.fillStyle = cyanGlow;
  ctx.fillRect(w * 0.42, 0, w * 0.58, h * 0.65);

  ctx.fillStyle = '#dcfbff';
  ctx.shadowColor = '#22e8ff';
  ctx.shadowBlur = 16;
  ctx.fillRect(w * 0.61, h * 0.22, w * 0.27, h * 0.085);
  ctx.shadowBlur = 0;

  // Warm tungsten storefront window (middle-gray to bright highlight)
  const shop = ctx.createLinearGradient(0, h * 0.46, 0, h * 0.67);
  shop.addColorStop(0, '#ffd485');
  shop.addColorStop(1, '#c97832');
  ctx.fillStyle = shop;
  ctx.fillRect(w * 0.34, h * 0.47, w * 0.26, h * 0.19);
  // Dark mullion frame
  ctx.strokeStyle = '#181414';
  ctx.lineWidth = 3;
  ctx.strokeRect(w * 0.34, h * 0.47, w * 0.26, h * 0.19);
  ctx.beginPath();
  ctx.moveTo(w * 0.47, h * 0.47);
  ctx.lineTo(w * 0.47, h * 0.66);
  ctx.stroke();

  // Small cool white streetlight (hot clipped point for Zebra)
  ctx.beginPath();
  ctx.arc(w * 0.51, h * 0.15, w * 0.032, 0, Math.PI * 2);
  ctx.fillStyle = '#ffffff';
  ctx.fill();

  // Wet asphalt road reflections
  const road = ctx.createLinearGradient(0, h * 0.68, 0, h);
  road.addColorStop(0, '#10121a');
  road.addColorStop(1, '#040509');
  ctx.fillStyle = road;
  ctx.fillRect(0, h * 0.68, w, h * 0.32);

  // Shimmering colored streaks on wet road
  const drawStreak = (x, cw, y0, ch, color) => {
    const g = ctx.createLinearGradient(0, y0, 0, y0 + ch);
    g.addColorStop(0, color);
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.fillRect(x - cw / 2, y0, cw, ch);
  };
  drawStreak(w * 0.2, w * 0.13, h * 0.69, h * 0.28, 'rgba(255, 62, 172, 0.36)');
  drawStreak(w * 0.47, w * 0.24, h * 0.69, h * 0.26, 'rgba(255, 188, 92, 0.32)');
  drawStreak(w * 0.74, w * 0.16, h * 0.69, h * 0.29, 'rgba(34, 224, 255, 0.34)');

  // Subtle horizontal rain ripples
  ctx.fillStyle = 'rgba(255,255,255,0.06)';
  for (let i = 0; i < 16; i++) {
    const ry = h * (0.71 + (i * 0.017) % 0.26);
    const rx = ((i * 73 + time * 12) % 100) * 0.01 * w;
    ctx.fillRect(rx, ry, w * 0.12, 1);
  }
}

function drawCourtyardArch(ctx, w, h) {
  // Crisp sunlit Mediterranean sky
  const sky = ctx.createLinearGradient(0, 0, 0, h * 0.65);
  sky.addColorStop(0, '#3668ad');
  sky.addColorStop(1, '#7bb1e0');
  ctx.fillStyle = sky;
  ctx.fillRect(0, 0, w, h);

  // Blazing sunlit concrete wall (right & upper center: Zone VIII-IX)
  const sunWall = ctx.createLinearGradient(w * 0.32, 0, w, h * 0.76);
  sunWall.addColorStop(0, '#f7f3eb');
  sunWall.addColorStop(0.65, '#ece4d7');
  sunWall.addColorStop(1, '#d8cebf');
  ctx.fillStyle = sunWall;
  ctx.fillRect(w * 0.34, 0, w * 0.66, h * 0.78);

  // Diagonal architectural sunbeam on bright concrete
  ctx.fillStyle = '#fffdf8';
  ctx.beginPath();
  ctx.moveTo(w * 0.42, h * 0.12);
  ctx.lineTo(w * 0.96, h * 0.06);
  ctx.lineTo(w * 0.96, h * 0.48);
  ctx.lineTo(w * 0.52, h * 0.68);
  ctx.closePath();
  ctx.fill();

  // Deep colonnade shadow on left (Zone I-II)
  const darkWall = ctx.createLinearGradient(0, 0, w * 0.45, h);
  darkWall.addColorStop(0, '#101319');
  darkWall.addColorStop(1, '#1d222c');
  ctx.fillStyle = darkWall;
  ctx.fillRect(0, 0, w * 0.4, h);

  // Arch cutout looking into mid-bright courtyard
  ctx.save();
  ctx.beginPath();
  ctx.moveTo(w * 0.09, h * 0.76);
  ctx.lineTo(w * 0.09, h * 0.36);
  ctx.arc(w * 0.24, h * 0.36, w * 0.15, Math.PI, 0, false);
  ctx.lineTo(w * 0.39, h * 0.76);
  ctx.closePath();
  const innerGrad = ctx.createLinearGradient(0, h * 0.2, 0, h * 0.78);
  innerGrad.addColorStop(0, '#6a7482');
  innerGrad.addColorStop(1, '#313742');
  ctx.fillStyle = innerGrad;
  ctx.fill();
  ctx.restore();

  // Sunlit stone floor (high-key diagonal light vs deep cast shadow)
  ctx.fillStyle = '#20242c';
  ctx.fillRect(0, h * 0.75, w, h * 0.25);

  ctx.fillStyle = '#dfd6c8';
  ctx.beginPath();
  ctx.moveTo(w * 0.39, h * 0.75);
  ctx.lineTo(w, h * 0.75);
  ctx.lineTo(w, h);
  ctx.lineTo(w * 0.18, h);
  ctx.closePath();
  ctx.fill();

  // Crisp shadow cast by arch pillar (great for A/B Zone test)
  ctx.fillStyle = '#181c23';
  ctx.beginPath();
  ctx.moveTo(w * 0.34, h * 0.75);
  ctx.lineTo(w * 0.5, h * 0.75);
  ctx.lineTo(w * 0.31, h);
  ctx.lineTo(w * 0.08, h);
  ctx.closePath();
  ctx.fill();

  // Subtle architectural louver lines on bright wall for tonal reference
  ctx.fillStyle = 'rgba(130, 122, 110, 0.28)';
  for (let i = 0; i < 6; i++) {
    ctx.fillRect(w * 0.62, h * (0.16 + i * 0.055), w * 0.22, 2);
  }
}

function drawStudioStill(ctx, w, h) {
  // Neutral 18% middle-gray studio sweep backdrop with soft vignette
  const bg = ctx.createRadialGradient(w * 0.42, h * 0.34, w * 0.04, w * 0.5, h * 0.48, w * 0.78);
  bg.addColorStop(0.0, '#969490');
  bg.addColorStop(0.45, '#6e6d6b'); // Close to 18% middle gray / Zone V
  bg.addColorStop(1.0, '#1e1e20');
  ctx.fillStyle = bg;
  ctx.fillRect(0, 0, w, h);

  // Studio table surface
  const table = ctx.createLinearGradient(0, h * 0.66, 0, h);
  table.addColorStop(0, '#4d4a46');
  table.addColorStop(0.3, '#33312e');
  table.addColorStop(1, '#1a1918');
  ctx.fillStyle = table;
  ctx.fillRect(0, h * 0.66, w, h * 0.34);

  // Soft directional contact shadow
  ctx.fillStyle = 'rgba(10, 10, 12, 0.62)';
  ctx.beginPath();
  ctx.ellipse(w * 0.56, h * 0.75, w * 0.28, h * 0.045, 0.04, 0, Math.PI * 2);
  ctx.fill();

  // Ceramic vase lit by Rembrandt key light (shows Zone III to VIII smooth rolloff)
  const vx = w * 0.44;
  const vy = h * 0.51;
  ctx.save();
  ctx.beginPath();
  ctx.moveTo(vx - w * 0.06, vy - h * 0.2);
  ctx.lineTo(vx + w * 0.06, vy - h * 0.2);
  ctx.bezierCurveTo(vx + w * 0.07, vy - h * 0.1, vx + w * 0.18, vy - h * 0.04, vx + w * 0.16, vy + h * 0.14);
  ctx.quadraticCurveTo(vx + w * 0.13, vy + h * 0.24, vx + w * 0.08, vy + h * 0.24);
  ctx.lineTo(vx - w * 0.08, vy + h * 0.24);
  ctx.quadraticCurveTo(vx - w * 0.13, vy + h * 0.24, vx - w * 0.16, vy + h * 0.14);
  ctx.bezierCurveTo(vx - w * 0.18, vy - h * 0.04, vx - w * 0.07, vy - h * 0.1, vx - w * 0.06, vy - h * 0.2);
  ctx.closePath();

  const vaseGrad = ctx.createRadialGradient(vx - w * 0.08, vy - h * 0.04, w * 0.015, vx, vy + h * 0.02, w * 0.22);
  vaseGrad.addColorStop(0.0, '#f8f5ef'); // Specular key highlight
  vaseGrad.addColorStop(0.28, '#cfc7ba');
  vaseGrad.addColorStop(0.58, '#77716a'); // Zone V neutral
  vaseGrad.addColorStop(0.86, '#2e2b29');
  vaseGrad.addColorStop(1.0, '#181716');
  ctx.fillStyle = vaseGrad;
  ctx.fill();
  ctx.restore();

  // Classic brass rangefinder lens prop on table
  const lx = w * 0.67;
  const ly = h * 0.67;
  ctx.fillStyle = '#18191c';
  ctx.fillRect(lx - w * 0.09, ly - h * 0.06, w * 0.18, h * 0.11);
  // Machined silver aperture ring
  const ringGrad = ctx.createLinearGradient(lx - w * 0.09, 0, lx + w * 0.09, 0);
  ringGrad.addColorStop(0, '#555');
  ringGrad.addColorStop(0.32, '#eceae6');
  ringGrad.addColorStop(0.65, '#8c8984');
  ringGrad.addColorStop(1, '#262628');
  ctx.fillStyle = ringGrad;
  ctx.fillRect(lx - w * 0.09, ly - h * 0.035, w * 0.18, h * 0.022);
  // Subtle glass coating glint
  ctx.beginPath();
  ctx.ellipse(lx, ly - h * 0.06, w * 0.085, h * 0.018, 0, 0, Math.PI * 2);
  ctx.fillStyle = '#2d4454';
  ctx.fill();
  ctx.beginPath();
  ctx.ellipse(lx - w * 0.025, ly - h * 0.062, w * 0.025, h * 0.008, -0.2, 0, Math.PI * 2);
  ctx.fillStyle = 'rgba(205, 240, 255, 0.85)';
  ctx.fill();

  // Small 18% Kodak Gray Card & White/Black calibration patch on left
  const cardX = w * 0.11;
  const cardY = h * 0.56;
  const cw = w * 0.16;
  const ch = h * 0.18;
  ctx.fillStyle = '#757575'; // ~18% middle gray in sRGB (46% IRE -> Green in False Color!)
  ctx.fillRect(cardX, cardY, cw, ch);
  ctx.fillStyle = '#efefef';
  ctx.fillRect(cardX + cw * 0.12, cardY + ch * 0.12, cw * 0.24, ch * 0.2);
  ctx.fillStyle = '#151515';
  ctx.fillRect(cardX + cw * 0.64, cardY + ch * 0.12, cw * 0.24, ch * 0.2);
  ctx.strokeStyle = 'rgba(0,0,0,0.35)';
  ctx.lineWidth = 1;
  ctx.strokeRect(cardX, cardY, cw, ch);
}

export function renderScene(ctx, sceneId, width, height, time = 0) {
  ctx.save();
  switch (sceneId) {
    case 'neon-tokyo':
      drawNeonTokyo(ctx, width, height, time);
      break;
    case 'courtyard-arch':
      drawCourtyardArch(ctx, width, height);
      break;
    case 'studio-still':
      drawStudioStill(ctx, width, height);
      break;
    case 'golden-portrait':
    default:
      drawGoldenPortrait(ctx, width, height, time);
      break;
  }
  ctx.restore();
}
