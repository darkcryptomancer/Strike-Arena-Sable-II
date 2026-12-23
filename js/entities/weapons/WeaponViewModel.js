// Vue à la première personne : placement, recul, balayage et rechargement
import * as THREE from 'three';

// Texture d'éclair de bouche (canvas) : halo chaud et, optionnellement, rayons.
function makeFlashTexture(withSpikes) {
  const c = document.createElement('canvas');
  c.width = 128;
  c.height = 128;
  const ctx = c.getContext('2d');
  const cx = 64;
  const cy = 64;
  const g = ctx.createRadialGradient(cx, cy, 2, cx, cy, 62);
  g.addColorStop(0, 'rgba(255, 255, 240, 1)');
  g.addColorStop(0.22, 'rgba(255, 232, 160, 0.95)');
  g.addColorStop(0.5, 'rgba(255, 176, 64, 0.42)');
  g.addColorStop(1, 'rgba(255, 120, 20, 0)');
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, 128, 128);

  if (withSpikes) {
    ctx.globalCompositeOperation = 'lighter';
    for (let i = 0; i < 7; i++) {
      const a = (i / 7) * Math.PI * 2 + 0.35;
      const len = i % 2 === 0 ? 62 : 34;
      ctx.save();
      ctx.translate(cx, cy);
      ctx.rotate(a);
      const spike = ctx.createLinearGradient(0, 0, len, 0);
      spike.addColorStop(0, 'rgba(255, 246, 214, 0.95)');
      spike.addColorStop(1, 'rgba(255, 150, 32, 0)');
      ctx.fillStyle = spike;
      ctx.beginPath();
      ctx.moveTo(0, -4.5);
      ctx.lineTo(len, 0);
      ctx.lineTo(0, 4.5);
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    }
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

export class WeaponViewModel {
  constructor(camera) {
    this.camera = camera;
    this.root = new THREE.Group();
    this.root.position.set(0.24, -0.22, -0.44);
    this.camera.add(this.root);

    this.models = {};
    this.muzzleOffsets = {};
    this.activeId = null;

    this.recoilZ = 0;
    this.recoilPitch = 0;
    this.swayX = 0;
    this.swayY = 0;
    this.bobTime = 0;
    this.reloadProgress = 0;
    this.isReloading = false;
    this.slashTimer = 0;
    this.adsAmount = 0;

    // Flash de bouche : éclair texturé (rayons + cœur brillant) face caméra
    this.muzzleFlash = new THREE.Group();
    this.flashStar = new THREE.Mesh(
      new THREE.PlaneGeometry(0.36, 0.36),
      new THREE.MeshBasicMaterial({
        map: makeFlashTexture(true),
        transparent: true,
        opacity: 0,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        side: THREE.DoubleSide,
      })
    );
    this.flashCore = new THREE.Mesh(
      new THREE.PlaneGeometry(0.16, 0.16),
      new THREE.MeshBasicMaterial({
        map: makeFlashTexture(false),
        transparent: true,
        opacity: 0,
        depthWrite: false,
        blending: THREE.AdditiveBlending,
        side: THREE.DoubleSide,
      })
    );
    this.muzzleFlash.add(this.flashStar, this.flashCore);
    this.root.add(this.muzzleFlash);

    // Point d'éjection des douilles (décalé à droite de la bouche du canon)
    this.ejectPort = new THREE.Object3D();
    this.root.add(this.ejectPort);

    this.flashTimer = 0;
    this.flashMax = 0.06;

    this._buildAll();
    this.setWeapon('usp');
  }
}

WeaponViewModel.prototype.setWeapon = function (id) {
    this.activeId = id;
    for (const [k, m] of Object.entries(this.models)) {
      m.visible = k === id;
    }
    const off = this.muzzleOffsets[id] || new THREE.Vector3(0, 0, -0.4);
    this.muzzleFlash.position.copy(off);
    this.ejectPort.position.copy(off).add(new THREE.Vector3(0.09, 0.045, 0.02));
    this.isReloading = false;
    this.reloadProgress = 0;
  };

WeaponViewModel.prototype.setVisible = function (vis) {
    this.root.visible = vis;
  };

// Applique une finition colorée aux armes (null = couleurs d'origine).
WeaponViewModel.prototype.applyFinish = function (colorHex) {
    const tint = colorHex != null ? new THREE.Color(colorHex) : null;
    for (const group of Object.values(this.models)) {
      group.traverse((o) => {
        if (!o.isMesh || !o.material || o.userData.handPart) return;
        const m = o.material;
        if (!m.userData.finishBase) {
          m.userData.finishBase = {
            color: m.color.clone(),
            emissive: m.emissive ? m.emissive.clone() : null,
          };
        }
        const base = m.userData.finishBase;
        if (!tint) {
          m.color.copy(base.color);
          if (m.emissive && base.emissive) m.emissive.copy(base.emissive);
          return;
        }
        m.color.copy(base.color).lerp(tint, 0.6);
        if (m.emissive) {
          m.emissive.copy(tint);
          m.emissiveIntensity = 0.35;
        }
      });
    }
  };

WeaponViewModel.prototype.triggerFire = function (isKnife = false) {
    if (isKnife) {
      this.slashTimer = 0.24;
      return;
    }
    this.recoilZ = 0.085;
    this.recoilPitch = 0.11;
    this.flashTimer = this.flashMax;
    this.flashStar.material.opacity = 0.95;
    this.flashCore.material.opacity = 1;
    this.flashStar.rotation.z = Math.random() * Math.PI * 2;
    const s = 0.75 + Math.random() * 0.6;
    this.muzzleFlash.scale.set(s, s, s);
  };

WeaponViewModel.prototype.triggerReload = function (duration) {
    this.isReloading = true;
    this.reloadDuration = duration;
    this.reloadProgress = 0;
  };

WeaponViewModel.prototype.addSway = function (dx, dy) {
    this.swayX = Math.max(-0.04, Math.min(0.04, this.swayX - dx * 0.0002));
    this.swayY = Math.max(-0.03, Math.min(0.03, this.swayY + dy * 0.0002));
  };

WeaponViewModel.prototype.update = function (dt, moveSpeedNorm, adsTarget = false) {
    this.recoilZ = THREE.MathUtils.lerp(this.recoilZ, 0, Math.min(1, dt * 16));
    this.recoilPitch = THREE.MathUtils.lerp(this.recoilPitch, 0, Math.min(1, dt * 14));
    this.swayX = THREE.MathUtils.lerp(this.swayX, 0, Math.min(1, dt * 10));
    this.swayY = THREE.MathUtils.lerp(this.swayY, 0, Math.min(1, dt * 10));

    // Transition viseur (ADS) : l'arme remonte vers le centre de l'écran
    const adsGoal = (adsTarget && !this.isReloading) ? 1 : 0;
    this.adsAmount = THREE.MathUtils.lerp(this.adsAmount, adsGoal, Math.min(1, dt * 14));
    const ads = this.adsAmount;

    if (this.flashTimer > 0) {
      this.flashTimer = Math.max(0, this.flashTimer - dt);
      const k = this.flashTimer / this.flashMax;
      this.flashStar.material.opacity = k * 0.95;
      this.flashCore.material.opacity = k;
    }

    let bobX = 0;
    let bobY = 0;
    if (moveSpeedNorm > 0.05) {
      this.bobTime += dt * (6 + moveSpeedNorm * 5.5);
      bobX = Math.sin(this.bobTime) * 0.012 * moveSpeedNorm;
      bobY = Math.abs(Math.cos(this.bobTime)) * 0.01 * moveSpeedNorm;
    } else {
      this.bobTime += dt * 1.4;
      bobY = Math.sin(this.bobTime) * 0.003;
    }

    let reloadDrop = 0;
    let reloadRoll = 0;
    if (this.isReloading) {
      this.reloadProgress += dt / Math.max(0.2, this.reloadDuration);
      const t = Math.sin(Math.min(1, this.reloadProgress) * Math.PI);
      reloadDrop = -0.17 * t;
      reloadRoll = 0.55 * t;
      if (this.reloadProgress >= 1) this.isReloading = false;
    }

    let slashRotY = 0;
    let slashZ = 0;
    if (this.slashTimer > 0) {
      this.slashTimer -= dt;
      const t = Math.sin((1 - Math.max(0, this.slashTimer / 0.24)) * Math.PI);
      slashRotY = t * 0.85;
      slashZ = -t * 0.16;
    }

    // En visée : arme recentrée, moins de balancement/bob
    const swayScale = 1 - ads * 0.72;
    const bobScale = 1 - ads * 0.65;
    const baseX = 0.24 + (0.02 - 0.24) * ads;
    const baseY = -0.22 + (-0.115 + 0.22) * ads;
    const baseZ = -0.44 + (-0.32 + 0.44) * ads;
    this.root.position.set(
      baseX + (this.swayX + bobX) * swayScale,
      baseY + (this.swayY - bobY) * swayScale + reloadDrop,
      baseZ + this.recoilZ + slashZ
    );
    this.root.rotation.set(this.recoilPitch * (1 + ads * 0.3), slashRotY, reloadRoll);
  };
