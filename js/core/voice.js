// Annonceur vocal : joue les répliques enregistrées dans la langue courante
// (assets/sfx/VOICES/manifest.json). Plus de synthèse vocale.
import { phraseSlug } from './i18n.js';

export class Announcer {
  constructor() {
    this.enabled = true;
    this.volume = 0.85;
    this.lines = new Map();
    this._lineAudio = null;
    this._last = new Map();
  }

  // Charge les répliques enregistrées si l'utilisateur en a généré
  async loadLines(urls = ['assets/sfx/VOICES/manifest.json', 'assets/sfx/voice/manifest.json']) {
    for (const url of Array.isArray(urls) ? urls : [urls]) {
      try {
        const res = await fetch(url);
        if (!res.ok) continue;
        const data = await res.json();
        this.lines = new Map(Object.entries(data));
        return true;
      } catch {
        /* essaie le chemin suivant */
      }
    }
    return false;
  }

  _stopLine() {
    if (!this._lineAudio) return;
    this._lineAudio.pause();
    this._lineAudio.currentTime = 0;
    this._lineAudio = null;
  }

  // opts : { key, cooldown (ms), interrupt, volume }
  say(text, opts = {}) {
    if (!this.enabled || !text) return;
    const now = performance.now();
    const key = opts.key || text;
    if (now - (this._last.get(key) ?? -1e9) < (opts.cooldown ?? 1500)) return;
    this._last.set(key, now);

    const lineUrl = this.lines.get(phraseSlug(text));
    if (!lineUrl) return; // aucune réplique enregistrée pour cette phrase
    if (opts.interrupt) this._stopLine();
    const a = new Audio(lineUrl);
    a.volume = Math.max(0, Math.min(1, opts.volume ?? this.volume));
    this._lineAudio = a;
    a.play().catch(() => {});
  }

  stop() {
    this._stopLine();
  }
}
