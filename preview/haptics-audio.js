/**
 * Mechanical camera audio feedback synthesizer (Web Audio API).
 * Lazily unlocked on first user gesture; toggleable at any time.
 */

class HapticsAudio {
  constructor() {
    this.ctx = null;
    this.enabled = true;
    this.lastTickAt = 0;
  }

  setEnabled(on) {
    this.enabled = Boolean(on);
  }

  _ensure() {
    if (!this.enabled) return null;
    if (!this.ctx && typeof window !== 'undefined') {
      const AC = window.AudioContext || window.webkitAudioContext;
      if (AC) this.ctx = new AC();
    }
    if (this.ctx && this.ctx.state === 'suspended') {
      this.ctx.resume().catch(() => {});
    }
    return this.ctx;
  }

  // Crisp 12ms knurled dial detent click
  dialTick() {
    const nowMs = performance.now();
    if (nowMs - this.lastTickAt < 28) return;
    this.lastTickAt = nowMs;

    const ctx = this._ensure();
    if (!ctx) return;
    const t = ctx.currentTime;

    const bufLen = Math.floor(ctx.sampleRate * 0.014);
    const buffer = ctx.createBuffer(1, bufLen, ctx.sampleRate);
    const ch = buffer.getChannelData(0);
    for (let i = 0; i < bufLen; i++) {
      const env = Math.exp(-i / (bufLen * 0.22));
      ch[i] = (Math.random() * 2 - 1) * env;
    }

    const src = ctx.createBufferSource();
    src.buffer = buffer;

    const filter = ctx.createBiquadFilter();
    filter.type = 'bandpass';
    filter.frequency.setValueAtTime(2400, t);
    filter.Q.setValueAtTime(3.2, t);

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.09, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.014);

    src.connect(filter).connect(gain).connect(ctx.destination);
    src.start(t);
  }

  // Heavier mechanical detent for mode / metering switches
  modeClick() {
    const ctx = this._ensure();
    if (!ctx) return;
    const t = ctx.currentTime;

    const osc = ctx.createOscillator();
    osc.type = 'triangle';
    osc.frequency.setValueAtTime(260, t);
    osc.frequency.exponentialRampToValueAtTime(85, t + 0.032);

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.14, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.038);

    osc.connect(gain).connect(ctx.destination);
    osc.start(t);
    osc.stop(t + 0.042);
  }

  // Crisp latch sound for AEL lock / pin drop
  latch(locked = true) {
    const ctx = this._ensure();
    if (!ctx) return;
    const t = ctx.currentTime;

    const osc = ctx.createOscillator();
    osc.type = 'sine';
    osc.frequency.setValueAtTime(locked ? 680 : 480, t);
    osc.frequency.exponentialRampToValueAtTime(locked ? 1040 : 320, t + 0.045);

    const gain = ctx.createGain();
    gain.gain.setValueAtTime(0.08, t);
    gain.gain.exponentialRampToValueAtTime(0.001, t + 0.055);

    osc.connect(gain).connect(ctx.destination);
    osc.start(t);
    osc.stop(t + 0.06);
  }

  // Classic leaf-shutter double click when logging an exposure frame
  shutter() {
    const ctx = this._ensure();
    if (!ctx) return;
    const t = ctx.currentTime;

    const fire = (offset, peakFreq, vol, dur) => {
      const len = Math.floor(ctx.sampleRate * dur);
      const buffer = ctx.createBuffer(1, len, ctx.sampleRate);
      const ch = buffer.getChannelData(0);
      for (let i = 0; i < len; i++) {
        ch[i] = (Math.random() * 2 - 1) * Math.exp(-i / (len * 0.28));
      }
      const src = ctx.createBufferSource();
      src.buffer = buffer;

      const filter = ctx.createBiquadFilter();
      filter.type = 'bandpass';
      filter.frequency.setValueAtTime(peakFreq, t + offset);
      filter.Q.setValueAtTime(1.4, t + offset);

      const gain = ctx.createGain();
      gain.gain.setValueAtTime(vol, t + offset);
      gain.gain.exponentialRampToValueAtTime(0.001, t + offset + dur);

      src.connect(filter).connect(gain).connect(ctx.destination);
      src.start(t + offset);
    };

    fire(0, 1450, 0.2, 0.045);
    fire(0.055, 920, 0.14, 0.05);
  }

  // Gentle warm brass chime when Bulb exposure timer completes
  timerChime() {
    const ctx = this._ensure();
    if (!ctx) return;
    const t = ctx.currentTime;
    const freqs = [587.33, 880, 1174.66];
    freqs.forEach((f, idx) => {
      const osc = ctx.createOscillator();
      osc.type = 'sine';
      osc.frequency.setValueAtTime(f, t + idx * 0.09);
      const gain = ctx.createGain();
      gain.gain.setValueAtTime(0.001, t + idx * 0.09);
      gain.gain.exponentialRampToValueAtTime(0.11, t + idx * 0.09 + 0.02);
      gain.gain.exponentialRampToValueAtTime(0.001, t + idx * 0.09 + 0.55);
      osc.connect(gain).connect(ctx.destination);
      osc.start(t + idx * 0.09);
      osc.stop(t + idx * 0.09 + 0.58);
    });
  }
}

export const haptics = new HapticsAudio();
