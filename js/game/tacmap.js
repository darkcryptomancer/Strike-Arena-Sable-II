// Carte tactique plein écran (M / R3) : vue complète de la carte, zone de gaz,
// position du joueur et alliés.
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { GP } from '../core/gamepad.js';
import { $ } from '../ui/dom.js';

// Carte tactique injectée au chargement (index.html reste minimal).
const TACMAP_MARKUP = `
  <div id="map-overlay" class="overlay hidden">
    <div class="map-card">
      <div class="map-head">
        <span class="map-title">SABLE II</span>
        <span id="map-zone-info" class="map-zone-info"></span>
        <span class="map-close">[M] / [R3] Fermer</span>
      </div>
      <canvas id="map-canvas" width="720" height="720"></canvas>
    </div>
  </div>
`;
document.body.insertAdjacentHTML('beforeend', TACMAP_MARKUP);

StrikeArenaGame.prototype._toggleTacMap = function (open) {
  const want = typeof open === 'boolean' ? open : !this.mapOpen;
  if (want === this.mapOpen) return;
  if (want && this.screen !== 'playing') return;
  if (want) this.audio.stopTacSprintLoop();
  this.mapOpen = want;
  const overlay = $('map-overlay');
  if (overlay) overlay.classList.toggle('hidden', !want);
  if (want) this._renderTacMap();
};

StrikeArenaGame.prototype._updateTacMapInput = function () {
  if (!this.gamepad.connected) return;
  if (this.gamepad.pressed(GP.R3) || this.gamepad.pressed(GP.B) || this.gamepad.pressed(GP.START)) {
    this._toggleTacMap(false);
  }
};

StrikeArenaGame.prototype._renderTacMap = function () {
  const info = $('map-zone-info');
  if (info) {
    const z = this.zone;
    const sec = z ? Math.max(0, Math.ceil(z.timer)) : 0;
    info.textContent = !z ? ''
      : z.mode === 'shrink' ? '☣ GAZ : RÉTRÉCISSEMENT'
      : z.mode === 'final' ? '☣ ZONE FINALE'
      : `☣ ZONE DANS ${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`;
  }

  const canvas = $('map-canvas');
  if (!canvas || !this.map) return;
  const ctx = canvas.getContext('2d');
  const S = canvas.width;
  const b = this.map.bounds;
  const span = Math.max(b.maxX - b.minX, b.maxZ - b.minZ);
  const scale = S / span;
  const ox = (S - (b.maxX - b.minX) * scale) / 2;
  const oz = (S - (b.maxZ - b.minZ) * scale) / 2;
  const mx = (x) => ox + (x - b.minX) * scale;
  const mz = (z) => oz + (z - b.minZ) * scale;

  // Fond sable puis mer au sud
  ctx.fillStyle = '#c9b28a';
  ctx.fillRect(0, 0, S, S);
  ctx.fillStyle = '#3f7f96';
  ctx.fillRect(0, mz(-150), S, S - mz(-150));

  // Grille de 50 m
  ctx.strokeStyle = 'rgba(0, 0, 0, 0.09)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  for (let g = -200; g <= 200; g += 50) {
    ctx.moveTo(mx(g), 0); ctx.lineTo(mx(g), S);
    ctx.moveTo(0, mz(g)); ctx.lineTo(S, mz(g));
  }
  ctx.stroke();

  // Murs et bâtiments
  for (const w of this.map.radarWalls) {
    ctx.fillStyle = w.kind === 'crate' ? '#8b6a43' : w.kind === 'door' ? '#9e5c3f' : '#4a5560';
    ctx.fillRect(mx(w.x), mz(w.z), Math.max(1, w.w * scale), Math.max(1, w.d * scale));
  }

  // Sites de bombe (mode tactique legacy)
  if (!this._isBRMode()) {
    ctx.font = 'bold 15px sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    for (const s of this.map.bombSites) {
      ctx.fillStyle = 'rgba(235, 88, 65, 0.25)';
      ctx.beginPath();
      ctx.arc(mx(s.center.x), mz(s.center.z), s.radius * scale, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = '#ff8a65';
      ctx.fillText(s.id, mx(s.center.x), mz(s.center.z));
    }
  }

  // Zone de gaz
  if (this.zone) {
    const zx = mx(this.zone.center.x);
    const zz = mz(this.zone.center.z);
    const zr = this.zone.radius * scale;
    ctx.beginPath();
    ctx.rect(0, 0, S, S);
    ctx.arc(zx, zz, zr, 0, Math.PI * 2);
    ctx.fillStyle = 'rgba(96, 190, 110, 0.28)';
    ctx.fill('evenodd');
    ctx.beginPath();
    ctx.arc(zx, zz, zr, 0, Math.PI * 2);
    ctx.strokeStyle = '#8fe08f';
    ctx.lineWidth = 2.5;
    ctx.stroke();
    if (this.zone.mode === 'shrink') {
      ctx.beginPath();
      ctx.arc(mx(this.zone.targetCenter.x), mz(this.zone.targetCenter.z), this.zone.targetRadius * scale, 0, Math.PI * 2);
      ctx.strokeStyle = 'rgba(255, 255, 255, 0.75)';
      ctx.lineWidth = 1.5;
      ctx.setLineDash([6, 5]);
      ctx.stroke();
      ctx.setLineDash([]);
    }
  }

  // Alliés / coéquipier (Duo : binôme du joueur)
  ctx.fillStyle = '#5ca9e6';
  for (const bot of this.bots) {
    if (!bot.alive || !this._isAllyActor(bot, this.player)) continue;
    ctx.beginPath();
    ctx.arc(mx(bot.pos.x), mz(bot.pos.z), 4, 0, Math.PI * 2);
    ctx.fill();
  }

  // Ennemis en Battle Royale : tous les bots survivants hors coéquipiers
  if (this._isBRMode()) {
    for (const bot of this.bots) {
      if (!bot.alive || this._isAllyActor(bot, this.player)) continue;
      ctx.fillStyle = bot._tintColor ? `#${bot._tintColor().toString(16).padStart(6, '0')}` : '#ef5350';
      ctx.beginPath();
      ctx.arc(mx(bot.pos.x), mz(bot.pos.z), 4, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // Joueur : triangle orienté par le regard
  const px = mx(this.player.pos.x);
  const pz = mz(this.player.pos.z);
  const dx = -Math.sin(this.player.yaw);
  const dz = -Math.cos(this.player.yaw);
  ctx.fillStyle = '#ffffff';
  ctx.strokeStyle = '#0d1117';
  ctx.lineWidth = 1.5;
  ctx.beginPath();
  ctx.moveTo(px + dx * 11, pz + dz * 11);
  ctx.lineTo(px - dx * 5 - dz * 6, pz - dz * 5 + dx * 6);
  ctx.lineTo(px - dx * 5 + dz * 6, pz - dz * 5 - dx * 6);
  ctx.closePath();
  ctx.fill();
  ctx.stroke();
};
