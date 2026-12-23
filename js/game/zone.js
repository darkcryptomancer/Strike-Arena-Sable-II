// Zone de gaz qui se referme (Battle Royale, style Warzone) : cercles
// successifs, dégâts hors zone et affichage (mur de gaz, anneau, radar, HUD).
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { ZONE_CONFIG } from '../core/config.js';
import { $ } from '../ui/dom.js';

// Texture de la paroi de gaz : dégradé vertical (dense en bas, évanescent en
// haut) + volutes, répétée horizontalement autour du cercle.
function makeGasWallTexture() {
  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 256;
  const ctx = canvas.getContext('2d');
  const grad = ctx.createLinearGradient(0, 0, 0, 256);
  grad.addColorStop(0, 'rgba(150,255,165,0)');
  grad.addColorStop(0.55, 'rgba(130,240,150,0.4)');
  grad.addColorStop(0.85, 'rgba(120,235,145,0.8)');
  grad.addColorStop(1, 'rgba(170,255,185,0.98)');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 128, 256);
  // Volutes verticales plus ou moins lumineuses
  for (let i = 0; i < 80; i++) {
    const x = Math.random() * 128;
    const y = Math.random() * 256;
    const h = 20 + Math.random() * 100;
    const a = 0.04 + Math.random() * 0.1;
    const streak = ctx.createLinearGradient(0, y, 0, y + h);
    streak.addColorStop(0, 'rgba(185,255,195,0)');
    streak.addColorStop(0.5, `rgba(185,255,195,${a})`);
    streak.addColorStop(1, 'rgba(185,255,195,0)');
    ctx.fillStyle = streak;
    ctx.fillRect(x, y, 1 + Math.random() * 2, h);
  }
  const tex = new THREE.CanvasTexture(canvas);
  tex.wrapS = THREE.RepeatWrapping;
  tex.wrapT = THREE.ClampToEdgeWrapping;
  tex.repeat.set(8, 1);
  tex.flipY = false; // le haut de la texture correspond au haut de la paroi
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// Crée (une seule fois) les visuels de la zone.
StrikeArenaGame.prototype._initGasMeshes = function () {
  if (this.gasWall) return;
  const wallGeo = new THREE.CylinderGeometry(1, 1, 1, 72, 1, true);
  wallGeo.translate(0, 0.5, 0); // base à y = 0

  // Paroi principale : texture dégradée, assez opaque pour lire un vrai mur
  this.gasWallTexture = makeGasWallTexture();
  this.gasWall = new THREE.Mesh(
    wallGeo,
    new THREE.MeshBasicMaterial({
      map: this.gasWallTexture,
      color: 0xb8ffc0,
      transparent: true,
      opacity: 0.62,
      side: THREE.DoubleSide,
      depthWrite: false,
    })
  );
  this.gasWall.frustumCulled = false;
  this.gasWall.renderOrder = 3;
  this.scene.add(this.gasWall);

  // Halo extérieur additif : épaisseur lumineuse visible de loin
  this.gasGlow = new THREE.Mesh(
    wallGeo,
    new THREE.MeshBasicMaterial({
      color: 0x8dff9a,
      transparent: true,
      opacity: 0.16,
      side: THREE.DoubleSide,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
    })
  );
  this.gasGlow.frustumCulled = false;
  this.gasGlow.renderOrder = 2;
  this.scene.add(this.gasGlow);

  const ringGeo = new THREE.RingGeometry(0.955, 1, 96);
  ringGeo.rotateX(-Math.PI / 2);
  this.gasRing = new THREE.Mesh(
    ringGeo,
    new THREE.MeshBasicMaterial({
      color: 0xa8ffb0,
      transparent: true,
      opacity: 0.95,
      depthWrite: false,
      side: THREE.DoubleSide,
    })
  );
  this.gasRing.renderOrder = 4;
  this.scene.add(this.gasRing);
};

StrikeArenaGame.prototype._hideGasZone = function () {
  this.zone = null;
  if (this.gasWall) this.gasWall.visible = false;
  if (this.gasGlow) this.gasGlow.visible = false;
  if (this.gasRing) this.gasRing.visible = false;
  this._gasCoughTimer = 0;
  const overlay = $('gas-overlay');
  if (overlay) overlay.style.opacity = 0;
  const info = $('gas-info');
  if (info) info.classList.add('hidden');
};

// Démarre la zone au lancement d'un round Battle Royale.
StrikeArenaGame.prototype._startGasZone = function () {
  this._initGasMeshes();
  const cfg = ZONE_CONFIG;
  this.zone = {
    center: new THREE.Vector3((Math.random() - 0.5) * 40, 0, (Math.random() - 0.5) * 40),
    radius: cfg.startRadius,
    phaseIndex: 0,
    mode: 'wait', // wait | shrink | final
    timer: cfg.phases[0].wait,
    dps: cfg.phases[0].dps,
    tick: 0,
    fromRadius: cfg.startRadius,
    fromCenter: new THREE.Vector3(),
    targetRadius: cfg.startRadius,
    targetCenter: new THREE.Vector3(),
  };
  this.zone.fromCenter.copy(this.zone.center);
  this.zone.targetCenter.copy(this.zone.center);
  this.gasWall.visible = true;
  if (this.gasGlow) this.gasGlow.visible = true;
  this.gasRing.visible = true;
  this._gasOverlay = 0;
  this._gasCoughTimer = 0;
  this._gasTime = 0;
  this._updateGasVisuals();
};

StrikeArenaGame.prototype._clampZoneCenter = function (c, radius) {
  const b = ZONE_CONFIG.bounds;
  const clamp = (v, min, max) => {
    const lo = min + radius;
    const hi = max - radius;
    return lo >= hi ? (min + max) / 2 : Math.max(lo, Math.min(hi, v));
  };
  c.x = clamp(c.x, b.minX, b.maxX);
  c.z = clamp(c.z, b.minZ, b.maxZ);
};

StrikeArenaGame.prototype._updateGasVisuals = function (dt = 0) {
  const z = this.zone;
  if (!z || !this.gasWall) return;
  this._gasTime = (this._gasTime || 0) + dt;

  // Mur de gaz animé : paroi texturée + halo, à l'échelle du cercle
  this.gasWall.position.set(z.center.x, 0, z.center.z);
  this.gasWall.scale.set(z.radius, 120, z.radius);
  this.gasWall.material.opacity = 0.6 + Math.sin(this._gasTime * 2.1) * 0.06;
  if (this.gasGlow) {
    this.gasGlow.position.copy(this.gasWall.position);
    this.gasGlow.scale.set(z.radius * 1.035, 120, z.radius * 1.035);
    this.gasGlow.material.opacity = 0.13 + Math.sin(this._gasTime * 1.7) * 0.05;
  }
  if (this.gasWallTexture) {
    // Densité de volutes constante quelle que soit la taille du cercle
    this.gasWallTexture.repeat.x = Math.max(8, z.radius * 0.25);
    this.gasWallTexture.offset.x = (this._gasTime * 0.012) % 1;
    this.gasWallTexture.offset.y = Math.sin(this._gasTime * 0.35) * 0.015;
  }

  this.gasRing.position.set(z.center.x, 0.07, z.center.z);
  this.gasRing.scale.set(z.radius, 1, z.radius);
  this.gasRing.material.opacity = 0.85 + Math.sin(this._gasTime * 3) * 0.12;

  const p = this.player;
  const outside = p.alive && Math.hypot(p.pos.x - z.center.x, p.pos.z - z.center.z) > z.radius;
  const target = outside ? 0.75 : 0;
  if (this._gasOverlay !== target) {
    this._gasOverlay = target;
    const overlay = $('gas-overlay');
    if (overlay) overlay.style.opacity = target;
  }
};

StrikeArenaGame.prototype._applyGasDamage = function (amount) {
  const z = this.zone;
  const p = this.player;
  if (p.alive && Math.hypot(p.pos.x - z.center.x, p.pos.z - z.center.z) > z.radius) {
    this.announcer.say('Gaz toxique. Repliez-vous.', { key: 'gas', cooldown: 9000 });
    this._damagePlayer(amount, null, { name: 'Gaz toxique' }, false);
  }
  for (const b of this.bots) {
    if (!b.alive) continue;
    if (Math.hypot(b.pos.x - z.center.x, b.pos.z - z.center.z) <= z.radius) continue;
    const killed = b.takeDamage(amount, false);
    if (killed) this._onKill(null, b, { name: 'Gaz toxique', killReward: 0 }, false);
  }
};

StrikeArenaGame.prototype._updateGas = function (dt) {
  const z = this.zone;
  if (!z) return;
  const cfg = ZONE_CONFIG;
  const phase = cfg.phases[Math.min(z.phaseIndex, cfg.phases.length - 1)];
  z.dps = phase.dps;

  if (z.mode !== 'final') {
    z.timer -= dt;

    if (z.mode === 'wait') {
      if (z.timer <= 0) {
        z.mode = 'shrink';
        z.timer = phase.shrink;
        z.fromRadius = z.radius;
        z.fromCenter.copy(z.center);
        z.targetRadius = phase.radius;
        // Nouveau centre aléatoire contenu dans le cercle actuel
        const maxOff = Math.max(0, z.radius - phase.radius) * 0.85;
        const a = Math.random() * Math.PI * 2;
        const d = Math.sqrt(Math.random()) * maxOff;
        z.targetCenter.set(
          z.center.x + Math.cos(a) * d,
          0,
          z.center.z + Math.sin(a) * d
        );
        this._clampZoneCenter(z.targetCenter, z.targetRadius);
        this._showBanner('LA ZONE SE RÉTRÉCIT', 'Repliez-vous dans le cercle sûr', 2.2);
        this.announcer.say('La zone se referme.', { interrupt: true });
      }
    } else {
      const t = 1 - Math.max(0, z.timer) / phase.shrink;
      z.radius = z.fromRadius + (z.targetRadius - z.fromRadius) * t;
      z.center.lerpVectors(z.fromCenter, z.targetCenter, t);
      if (z.timer <= 0) {
        z.radius = z.targetRadius;
        z.center.copy(z.targetCenter);
        z.phaseIndex++;
        if (z.phaseIndex < cfg.phases.length) {
          z.mode = 'wait';
          z.timer = cfg.phases[z.phaseIndex].wait;
        } else {
          z.mode = 'final';
        }
      }
    }
  }

  this._updateGasVisuals(dt);

  // Toux périodique tant que le joueur est vivant dans le gaz
  const p = this.player;
  if (p.alive && Math.hypot(p.pos.x - z.center.x, p.pos.z - z.center.z) > z.radius) {
    this._gasCoughTimer -= dt;
    if (this._gasCoughTimer <= 0) {
      this.audio.playGasCough();
      this._gasCoughTimer = 1.7 + Math.random() * 0.6;
    }
  } else {
    this._gasCoughTimer = 0;
  }

  // Dégâts par paliers (0.5 s) hors zone
  z.tick += dt;
  if (z.tick >= 0.5) {
    const amount = z.tick * z.dps;
    z.tick = 0;
    this._applyGasDamage(amount);
  }
};
