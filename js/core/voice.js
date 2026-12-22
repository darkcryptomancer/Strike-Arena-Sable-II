// Annonceur vocal : synthèse vocale du navigateur (Web Speech API)
// Reprend les répliques d'annonceur façon Warzone (zone, gaz, éliminations…).
// La voix est choisie automatiquement parmi les meilleures disponibles dans la
// langue courante (anglais par défaut, français en option), avec un choix
// manuel possible dans les réglages.

import { getLanguage, phraseSlug } from './i18n.js';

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
    // Répliques pré-enregistrées (assets/sfx/voice/manifest.json) : prioritaires sur la TTS
    this.lines = new Map();
    this._lineAudio = null;
    if (!this.supported) return;
    this._pickVoice();
    const refresh = () => this._pickVoice();
    window.speechSynthesis.addEventListener?.('voiceschanged', refresh);
    window.speechSynthesis.onvoiceschanged = refresh;
  }

  // Voix disponibles dans la langue courante du jeu
  voicesForLanguage() {
    if (!this.supported) return [];
    const lang = getLanguage();
    const re = lang === 'fr' ? /^fr/i : /^en/i;
    return (window.speechSynthesis.getVoices?.() || []).filter((v) => re.test(v.lang));
  }

  // Plus le score est haut, plus la voix est naturelle
  _voiceScore(v) {
    const name = v.name.toLowerCase();
    const lang = getLanguage();
    let s = 0;
    if (/natural|neural|online/.test(name)) s += 120; // voix neuronales (Edge, Safari)
    if (/google/.test(name)) s += 70; // voix Google (Chrome)
    if (/premium|enhanced|expressive/.test(name)) s += 60;
    if (/compact/.test(name)) s -= 25; // variantes compressées
    if (/espeak|pico|festival|\bsam\b|robot/.test(name)) s -= 120; // voix très robotiques
    if (lang === 'fr') {
      // Voix SAPI classiques de Windows : Julie est la moins robotique des trois
      if (/julie/.test(name)) s += 28;
      else if (/hortense/.test(name)) s += 4;
      else if (/\bpaul\b/.test(name)) s -= 4;
      if (/denise|vivienne|eloise|amélie|amelie|céline|celine|thomas/.test(name)) s += 12;
      if (/^fr-fr/i.test(v.lang)) s += 30;
      else if (/^fr/i.test(v.lang)) s += 8;
    } else {
      // Voix anglaises usuelles (Edge / Chrome / Windows / macOS)
      if (/aria|jenny|guy|samantha|zira|david|mark|allison|ava|tom/.test(name)) s += 20;
      if (/^en-us/i.test(v.lang)) s += 30;
      else if (/^en-gb/i.test(v.lang)) s += 24;
      else if (/^en/i.test(v.lang)) s += 8;
    }
    if (v.localService === false) s += 20; // souvent des voix cloud plus naturelles
    if (v.default) s += 3;
    return s;
  }

  // Meilleure voix disponible pour une langue donnée (null si aucune)
  _pickVoiceForLang(lang) {
    if (!this.supported) return null;
    const re = lang === 'fr' ? /^fr/i : /^en/i;
    const pool = (window.speechSynthesis.getVoices?.() || []).filter((v) => re.test(v.lang));
    if (!pool.length) return null;
    return pool.slice().sort((a, b) => this._voiceScore(b) - this._voiceScore(a))[0];
  }

  _pickVoice() {
    const voices = window.speechSynthesis.getVoices?.() || [];
    if (!voices.length) return;
    const lang = getLanguage();
    const re = lang === 'fr' ? /^fr/i : /^en/i;
    // Pas de repli hors langue : mieux vaut la voix par défaut du navigateur
    // pour la bonne langue qu'une voix française qui lit de l'anglais.
    const pool = voices.filter((v) => re.test(v.lang));
    if (!pool.length) { this.voice = null; return; }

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

  // opts : { key, cooldown (ms), interrupt, volume, rate, pitch }
  say(text, opts = {}) {
    if (!this.enabled || !this.supported || !text) return;
    const now = performance.now();
    const key = opts.key || text;
    if (now - (this._last.get(key) ?? -1e9) < (opts.cooldown ?? 1500)) return;
    this._last.set(key, now);

    // Réplique enregistrée fournie dans assets/sfx/voice/ (prioritaire sur la TTS)
    const lineUrl = this.lines.get(phraseSlug(text));
    if (lineUrl) {
      if (opts.interrupt) this._stopLine();
      const a = new Audio(lineUrl);
      a.volume = Math.max(0, Math.min(1, opts.volume ?? this.volume));
      this._lineAudio = a;
      a.play().catch(() => {});
      return;
    }

    const synth = window.speechSynthesis;
    if (opts.interrupt) synth.cancel();
    const u = new SpeechSynthesisUtterance(text);
    const lang = getLanguage();
    const targetLocale = lang === 'fr' ? 'fr-FR' : 'en-US';
    // À chaque énoncé : garde la voix choisie si elle est dans la langue,
    // sinon prend la meilleure voix de la langue (jamais une voix française
    // pour lire de l'anglais).
    const fits = this.voice && this.voice.lang.toLowerCase().startsWith(lang);
    const voice = fits ? this.voice : this._pickVoiceForLang(lang);
    if (voice) u.voice = voice;
    u.lang = voice?.lang || targetLocale;
    u.volume = Math.max(0, Math.min(1, opts.volume ?? this.volume));
    u.rate = opts.rate ?? this.rate;
    u.pitch = opts.pitch ?? this.pitch;
    synth.speak(u);
  }

  stop() {
    if (this.supported) window.speechSynthesis.cancel();
    this._stopLine();
  }
}
