// Annonceur vocal : synthèse vocale du navigateur (Web Speech API)
// Reprend les répliques d'annonceur façon Warzone (zone, gaz, éliminations…).
// La voix est choisie automatiquement parmi les meilleures disponibles
// (voix neuronales puis Google), avec un choix manuel possible dans les réglages.

const VOICE_STORAGE_KEY = 'strike_arena_voice';

export class Announcer {
  constructor() {
    this.supported =
      typeof window !== 'undefined' &&
      'speechSynthesis' in window &&
      typeof SpeechSynthesisUtterance !== 'undefined';
    this.enabled = true;
    this.volume = 0.85;
    this.rate = 1.0;
    this.pitch = 1.0; // pas de déformation : les voix récentes sont déjà bien timbrées
    this.voice = null;
    this._last = new Map();
    if (!this.supported) return;
    this._pickVoice();
    const refresh = () => this._pickVoice();
    window.speechSynthesis.addEventListener?.('voiceschanged', refresh);
    window.speechSynthesis.onvoiceschanged = refresh;
  }

  // Voix françaises disponibles sur ce navigateur / système
  frenchVoices() {
    if (!this.supported) return [];
    return (window.speechSynthesis.getVoices?.() || []).filter((v) => /^fr/i.test(v.lang));
  }

  // Plus le score est haut, plus la voix est naturelle
  _voiceScore(v) {
    const name = v.name.toLowerCase();
    let s = 0;
    if (/natural|neural|online/.test(name)) s += 120; // voix neuronales (Edge, Safari)
    if (/google/.test(name)) s += 70; // voix Google (Chrome)
    if (/premium|enhanced|expressive/.test(name)) s += 60;
    if (/compact/.test(name)) s -= 25; // variantes compressées
    if (/espeak|pico|festival|\bsam\b|robot/.test(name)) s -= 120; // voix très robotiques
    // Voix SAPI classiques de Windows : Julie est la moins robotique des trois
    if (/julie/.test(name)) s += 28;
    else if (/hortense/.test(name)) s += 4;
    else if (/\bpaul\b/.test(name)) s -= 4;
    if (/denise|vivienne|eloise|amélie|amelie|céline|celine|thomas|zira/.test(name)) s += 12;
    if (/^fr-fr/i.test(v.lang)) s += 30;
    else if (/^fr/i.test(v.lang)) s += 8;
    if (v.localService === false) s += 20; // souvent des voix cloud plus naturelles
    if (v.default) s += 3;
    return s;
  }

  _pickVoice() {
    const voices = window.speechSynthesis.getVoices?.() || [];
    if (!voices.length) return;
    const fr = voices.filter((v) => /^fr/i.test(v.lang));
    const pool = fr.length ? fr : voices;

    // Choix manuel mémorisé s'il est encore disponible
    let saved = null;
    try {
      saved = localStorage.getItem(VOICE_STORAGE_KEY);
    } catch {
      saved = null;
    }
    if (saved) {
      const match = pool.find((v) => v.name === saved);
      if (match) {
        this.voice = match;
        return;
      }
    }
    this.voice = pool.slice().sort((a, b) => this._voiceScore(b) - this._voiceScore(a))[0];
  }

  // name vide = retour à la sélection automatique
  setVoice(name) {
    if (!name) {
      try {
        localStorage.removeItem(VOICE_STORAGE_KEY);
      } catch {
        /* stockage indisponible */
      }
      this._pickVoice();
      return;
    }
    const v = (window.speechSynthesis?.getVoices?.() || []).find((x) => x.name === name);
    if (!v) return;
    this.voice = v;
    try {
      localStorage.setItem(VOICE_STORAGE_KEY, name);
    } catch {
      /* stockage indisponible */
    }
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
