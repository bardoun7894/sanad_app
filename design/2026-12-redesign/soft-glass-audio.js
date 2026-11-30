/* Sanad Quiet Acoustics — Live Web Audio Synthesizer (Zero External Files) */
(function (global) {
  let ctx = null;
  let enabled = true;

  function ensureCtx() {
    if (!enabled) return null;
    const AudioCtx = global.AudioContext || global.webkitAudioContext;
    if (!AudioCtx) return null;
    if (!ctx) ctx = new AudioCtx();
    if (ctx.state === 'suspended') ctx.resume().catch(() => {});
    return ctx;
  }

  function tone(c, opts) {
    const now = c.currentTime + (opts.delay || 0);
    const dur = opts.dur || 0.14;
    const osc = c.createOscillator();
    const filter = c.createBiquadFilter();
    const gain = c.createGain();

    osc.type = opts.type || 'sine';
    osc.frequency.setValueAtTime(opts.f0, now);
    if (opts.f1) {
      osc.frequency.exponentialRampToValueAtTime(opts.f1, now + dur);
    }

    filter.type = 'lowpass';
    filter.frequency.setValueAtTime(opts.cutoff || 2200, now);

    const peak = opts.vol || 0.08;
    gain.gain.setValueAtTime(0.0001, now);
    gain.gain.linearRampToValueAtTime(peak, now + (opts.attack || 0.008));
    gain.gain.exponentialRampToValueAtTime(0.0001, now + dur);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(c.destination);
    osc.start(now);
    osc.stop(now + dur + 0.02);
  }

  function pulseWave() {
    const wave = document.getElementById('sgSoundWave');
    if (!wave) return;
    wave.classList.remove('is-playing');
    void wave.offsetWidth;
    wave.classList.add('is-playing');
  }

  const CUES = {
    tap(c) {
      tone(c, { f0: 620, f1: 390, dur: 0.048, vol: 0.055, cutoff: 1600 });
    },
    glide(c) {
      tone(c, { f0: 440, f1: 587.3, dur: 0.10, vol: 0.05, cutoff: 1800, attack: 0.014 });
    },
    reaction(c) {
      tone(c, { f0: 587.3, f1: 880, dur: 0.12, vol: 0.065, type: 'triangle', cutoff: 2100 });
    },
    comment(c) {
      tone(c, { f0: 659.2, f1: 987.8, dur: 0.14, vol: 0.06, cutoff: 2400 });
    },
    unlock(c) {
      [523.25, 659.25, 783.99].forEach((f, i) => {
        tone(c, { f0: f, delay: i * 0.075, dur: 0.28, vol: 0.065, type: 'sine', cutoff: 2600 });
      });
    },
    complete(c) {
      [523.25, 659.25, 1046.5].forEach((f, i) => {
        tone(c, { f0: f, delay: i * 0.055, dur: 0.52, vol: 0.075, type: i === 2 ? 'triangle' : 'sine', cutoff: 2800, attack: 0.015 });
      });
    },
    celebrate(c) {
      [523.25, 659.25, 783.99, 987.77, 1174.66].forEach((f, i) => {
        tone(c, { f0: f, delay: i * 0.085, dur: 0.62, vol: 0.065, type: 'sine', cutoff: 3000, attack: 0.018 });
      });
    }
  };

  global.SanadAudio = {
    play(cue) {
      const c = ensureCtx();
      if (!c || !CUES[cue]) return;
      CUES[cue](c);
      pulseWave();
    },
    setEnabled(val) {
      enabled = Boolean(val);
    },
    isEnabled() {
      return enabled;
    }
  };
})(window);
