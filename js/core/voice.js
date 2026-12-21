// Annonceur vocal : synthèse vocale du navigateur (Web Speech API)
// Reprend les répliques d'annonceur façon Warzone (zone, gaz, éliminations…).

export class Announcer {
  constructor() {
    this.supported =
      typeof window !== 'undefined' &&
      'speechSynthesis' in window &&
      typeof SpeechSynthesisUtterance !== 'undefined';
    this.enabled = true;
    this.volume = 0.85;
    this.rate = 1.0;
    this.pitch = 0.85; // voix un peu grave, ton « annonceur »
    this.voice = null;
    this._last = new Map();
    if (!this.supported) return;
    this._pickVoice();
    window.speechSynthesis.addEventListener?.('voiceschanged', () => this._pickVoice());
  }

  _pickVoice() {
    const voices = window.speechSynthesis.getVoices?.() || [];
    if (!voices.length) return;
    const fr = voices.filter((v) => /^fr/i.test(v.lang));
    this.voice = fr.find((v) => /google|natural|premium/i.test(v.name)) || fr[0] || voices[0];
  }

  // opts : { key, cooldown (ms), interrupt, volume, rate, pitch }
  say(text, opts = {}) {
    if (!this.enabled || !this.supported || !text) return;
    const now = performance.now();
    const key = opts.key || text;
    if (now - (this._last.get(key) ?? -1e9) < (opts.cooldown ?? 1500)) return;
    this._last.set(key, now);

    const synth = window.speechSynthesis;
    if (opts.interrupt) synth.cancel();
    const u = new SpeechSynthesisUtterance(text);
    if (this.voice) u.voice = this.voice;
    u.lang = this.voice?.lang || 'fr-FR';
    u.volume = Math.max(0, Math.min(1, opts.volume ?? this.volume));
    u.rate = opts.rate ?? this.rate;
    u.pitch = opts.pitch ?? this.pitch;
    synth.speak(u);
  }

  stop() {
    if (this.supported) window.speechSynthesis.cancel();
  }
}
