import * as THREE from 'three';

function mat(color, rough = 0.42, metal = 0.7) {
  return new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal });
}

function addPart(group, geo, material, x, y, z, rx = 0, ry = 0, rz = 0) {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z);
  m.rotation.set(rx, ry, rz);
  group.add(m);
  return m;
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

    // Flash de bouche
    const flashGeo = new THREE.PlaneGeometry(0.18, 0.18);
    const flashMat = new THREE.MeshBasicMaterial({
      color: 0xffdf7a,
      transparent: true,
      opacity: 0,
      depthWrite: false,
      blending: THREE.AdditiveBlending,
      side: THREE.DoubleSide,
    });
    this.muzzleFlash = new THREE.Mesh(flashGeo, flashMat);
    this.root.add(this.muzzleFlash);

    this.muzzleLight = new THREE.PointLight(0xffc966, 0, 5.5);
    this.root.add(this.muzzleLight);
    this.flashTimer = 0;

    this._buildAll();
    this.setWeapon('usp');
  }

  applyLoadedModels(models) {
    if (!models) return;

    // Priorité : les modèles d'armes détaillés du GLB personnage (mêmes que les ennemis)
    const appliedEnemy = models.enemy ? this._applyEnemyWeaponModels(models.enemy) : false;

    // Fallback : ancien fusil GLB si enemy.glb n'a pas fourni les armes
    if (!appliedEnemy && models.weapon_rifle) {
      for (const id of ['ak47', 'm4a4']) {
        const rifleGroup = this.models[id];
        if (!rifleGroup) continue;
        rifleGroup.clear();

        const rifleModel = models.weapon_rifle.clone(true);
        rifleModel.traverse((child) => {
          if (child.isMesh && child.material) {
            const m = child.material.clone();
            m.metalness = 0.05; // le GLB est prévu pour metallic=1 → noir sans environment map
            m.roughness = 0.55;
            child.material = m;
          }
        });
        rifleModel.scale.setScalar(0.115);
        rifleModel.rotation.set(0, 1.66, 0);
        rifleModel.position.set(0.04, -0.05, -0.14);
        rifleGroup.add(rifleModel);
        this.muzzleOffsets[id] = new THREE.Vector3(0, 0.02, -0.58);
      }
    }

    // Réapplique l'arme active pour positionner le flash sur la nouvelle bouche
    if (this.activeId) this.setWeapon(this.activeId);
  }

  _applyEnemyWeaponModels(enemyModel) {
    const ENEMY_GLB_WEAPONS = [
      'AK', 'GrenadeLauncher', 'Knife_1', 'Knife_2', 'Pistol', 'Revolver',
      'Revolver_Small', 'RocketLauncher', 'ShortCannon', 'Shotgun', 'Shovel',
      'SMG', 'Sniper', 'Sniper_2',
    ];
    const nodes = {};
    enemyModel.traverse((o) => {
      if (o.name && ENEMY_GLB_WEAPONS.includes(o.name) && !nodes[o.name]) nodes[o.name] = o;
    });

    // ix / iy / iz = image des axes locaux bruts (X, Y, Z) du mesh dans l'espace caméra
    const STD = { ix: [0, 0, -1], iy: [0, 1, 0], iz: [1, 0, 0] };   // canon +X, haut +Y
    const FLAT = { ix: [0, 0, 1], iy: [1, 0, 0], iz: [0, 1, 0] };   // canon -X, haut +Z (mesh à plat)
    const KNIFE = { ix: [0, -1, 0], iy: [0, 0, -1], iz: [1, 0, 0] }; // lame +Y → avant

    const defs = {
      knife: { src: 'Knife_1', basis: KNIFE, scale: 0.055, rx: 0.25, ry: 0.25, pos: [0.12, -0.10, -0.18], muzzle: [0, 0, -0.2] },
      usp: { src: 'Pistol', basis: STD, scale: 0.042, ry: 0.06, pos: [0.09, -0.07, -0.20], muzzle: [0.08, 0.0, -0.35] },
      glock: { src: 'Pistol', basis: STD, scale: 0.042, ry: 0.06, pos: [0.09, -0.07, -0.20], muzzle: [0.08, 0.0, -0.35] },
      deagle: { src: 'Revolver', basis: STD, scale: 0.044, ry: 0.06, pos: [0.09, -0.07, -0.20], muzzle: [0.08, 0.04, -0.38] },
      mp5: { src: 'SMG', basis: FLAT, scale: 0.42, ry: 0.06, pos: [0.05, -0.05, -0.18], muzzle: [0.035, 0.035, -0.42] },
      m4a4: { src: 'AK', basis: STD, scale: 0.18, ry: 0.089, pos: [0.04, -0.04, -0.16], muzzle: [0.01, 0.04, -0.47] },
      ak47: { src: 'AK', basis: STD, scale: 0.18, ry: 0.089, pos: [0.04, -0.04, -0.16], muzzle: [0.01, 0.04, -0.47] },
      awp: { src: 'Sniper_2', basis: FLAT, scale: 0.42, ry: 0.06, pos: [0.05, -0.06, -0.16], muzzle: [0.03, 0.0, -0.56] },
    };

    let applied = 0;
    for (const [id, def] of Object.entries(defs)) {
      const src = nodes[def.src];
      const group = this.models[id];
      if (!src || !group) continue;

      const clone = src.clone(true);
      clone.position.set(0, 0, 0);
      clone.quaternion.identity();
      clone.scale.set(1, 1, 1);
      clone.traverse((c) => {
        if (c.isMesh && c.material) {
          c.material = c.material.clone();
          c.material.metalness = 0.05;
          c.material.roughness = 0.55;
          c.material.side = THREE.DoubleSide;
        }
      });

      // Centre le mesh brut sur l'origine
      const box = new THREE.Box3().setFromObject(clone);
      const center = box.getCenter(new THREE.Vector3());
      clone.position.set(-center.x, -center.y, -center.z);

      // Oriente les axes bruts vers l'espace caméra (canon vers -Z, haut vers +Y)
      const orientMatrix = new THREE.Matrix4().makeBasis(
        new THREE.Vector3(...def.basis.ix),
        new THREE.Vector3(...def.basis.iy),
        new THREE.Vector3(...def.basis.iz)
      );
      const orient = new THREE.Group();
      orient.quaternion.setFromRotationMatrix(orientMatrix);
      orient.add(clone);

      const wrap = new THREE.Group();
      wrap.add(orient);
      wrap.scale.setScalar(def.scale);
      wrap.rotation.set(def.rx || 0, def.ry || 0, def.rz || 0);
      wrap.position.set(...def.pos);

      group.clear();
      group.add(wrap);
      this.muzzleOffsets[id] = new THREE.Vector3(...def.muzzle);
      applied++;
    }
    return applied > 0;
  }

  _buildHand(g, x, y, z, sleeveColor = 0x2f4354) {
    addPart(g, new THREE.BoxGeometry(0.085, 0.08, 0.18), mat(sleeveColor, 0.85, 0.05), x, y - 0.02, z + 0.12);
    addPart(g, new THREE.BoxGeometry(0.068, 0.062, 0.075), mat(0xd2a885, 0.72, 0.02), x, y, z);
  }

  _buildAll() {
    const steel = mat(0x2d3238, 0.35, 0.85);
    const darkMetal = mat(0x1b1e22, 0.4, 0.8);
    const polymer = mat(0x25282c, 0.75, 0.12);
    const silver = mat(0xb8bec4, 0.25, 0.92);
    const wood = mat(0x7c4824, 0.78, 0.05);
    const awpGreen = mat(0x3a4d34, 0.72, 0.12);

    // 1. Couteau tactique
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.032, 0.042, 0.14), polymer, 0, -0.02, 0.04);
      addPart(g, new THREE.BoxGeometry(0.048, 0.018, 0.02), steel, 0, -0.006, -0.03);
      addPart(g, new THREE.BoxGeometry(0.012, 0.036, 0.2), silver, 0, 0.0, -0.14);
      addPart(g, new THREE.ConeGeometry(0.018, 0.06, 4), silver, 0, 0.0, -0.26, -Math.PI / 2, 0, Math.PI / 4);
      this._buildHand(g, 0.01, -0.04, 0.07);
      g.rotation.set(0.18, 0.25, -0.15);
      this.models.knife = g;
      this.muzzleOffsets.knife = new THREE.Vector3(0, 0, -0.2);
      this.root.add(g);
    }

    // 2. USP-Tactique (avec silencieux)
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.042, 0.052, 0.22), steel, 0, 0.04, -0.06);
      addPart(g, new THREE.BoxGeometry(0.038, 0.04, 0.18), polymer, 0, 0.01, -0.03);
      addPart(g, new THREE.BoxGeometry(0.034, 0.11, 0.048), polymer, 0, -0.05, 0.05, 0.2, 0, 0);
      addPart(g, new THREE.CylinderGeometry(0.016, 0.016, 0.16, 12), darkMetal, 0, 0.045, -0.24, Math.PI / 2, 0, 0);
      // Mires
      addPart(g, new THREE.BoxGeometry(0.012, 0.014, 0.01), silver, 0, 0.072, -0.15);
      this._buildHand(g, 0, -0.045, 0.08);
      this.models.usp = g;
      this.muzzleOffsets.usp = new THREE.Vector3(0, 0.045, -0.34);
      this.root.add(g);
    }

    // 3. Glock-18
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.042, 0.048, 0.21), darkMetal, 0, 0.04, -0.05);
      addPart(g, new THREE.BoxGeometry(0.038, 0.036, 0.18), polymer, 0, 0.01, -0.02);
      addPart(g, new THREE.BoxGeometry(0.034, 0.11, 0.048), polymer, 0, -0.05, 0.05, 0.22, 0, 0);
      addPart(g, new THREE.BoxGeometry(0.014, 0.012, 0.012), silver, 0, 0.07, -0.14);
      this._buildHand(g, 0, -0.045, 0.08, 0x453526);
      this.models.glock = g;
      this.muzzleOffsets.glock = new THREE.Vector3(0, 0.04, -0.18);
      this.root.add(g);
    }

    // 4. Desert Eagle (chromé imposant)
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.05, 0.062, 0.28), silver, 0, 0.048, -0.08);
      addPart(g, new THREE.BoxGeometry(0.044, 0.042, 0.2), steel, 0, 0.012, -0.03);
      addPart(g, new THREE.BoxGeometry(0.04, 0.12, 0.055), polymer, 0, -0.055, 0.05, 0.18, 0, 0);
      addPart(g, new THREE.BoxGeometry(0.016, 0.016, 0.014), darkMetal, 0, 0.082, -0.2);
      this._buildHand(g, 0, -0.05, 0.09);
      this.models.deagle = g;
      this.muzzleOffsets.deagle = new THREE.Vector3(0, 0.05, -0.25);
      this.root.add(g);
    }

    // 5. MP5-SD
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.055, 0.078, 0.34), darkMetal, 0, 0.03, -0.08);
      addPart(g, new THREE.BoxGeometry(0.046, 0.058, 0.2), polymer, 0, 0.025, -0.26);
      addPart(g, new THREE.CylinderGeometry(0.024, 0.024, 0.2, 12), darkMetal, 0, 0.03, -0.34, Math.PI / 2, 0, 0);
      // Chargeur courbé
      addPart(g, new THREE.BoxGeometry(0.03, 0.14, 0.048), steel, 0, -0.075, -0.14, 0.22, 0, 0);
      // Rail haut
      addPart(g, new THREE.BoxGeometry(0.026, 0.022, 0.16), steel, 0, 0.078, -0.06);
      this._buildHand(g, 0.01, -0.05, 0.08);
      this.models.mp5 = g;
      this.muzzleOffsets.mp5 = new THREE.Vector3(0, 0.03, -0.47);
      this.root.add(g);
    }

    // 6. M4A4
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.058, 0.085, 0.36), darkMetal, 0, 0.03, -0.06);
      addPart(g, new THREE.BoxGeometry(0.052, 0.065, 0.25), polymer, 0, 0.03, -0.31);
      addPart(g, new THREE.CylinderGeometry(0.013, 0.013, 0.24, 10), steel, 0, 0.038, -0.5, Math.PI / 2, 0, 0);
      // Crosse
      addPart(g, new THREE.BoxGeometry(0.048, 0.095, 0.18), polymer, 0, 0.01, 0.19);
      // Chargeur
      addPart(g, new THREE.BoxGeometry(0.034, 0.15, 0.06), steel, 0, -0.085, -0.14, 0.14, 0, 0);
      // Guidon / rail
      addPart(g, new THREE.BoxGeometry(0.026, 0.038, 0.14), steel, 0, 0.085, -0.04);
      addPart(g, new THREE.BoxGeometry(0.016, 0.055, 0.02), steel, 0, 0.07, -0.42);
      this._buildHand(g, 0.015, -0.05, 0.06, 0x2a4d6d);
      this.models.m4a4 = g;
      this.muzzleOffsets.m4a4 = new THREE.Vector3(0, 0.038, -0.64);
      this.root.add(g);
    }

    // 7. AK-47
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.056, 0.082, 0.34), steel, 0, 0.03, -0.05);
      // Garde-main bois
      addPart(g, new THREE.BoxGeometry(0.054, 0.068, 0.22), wood, 0, 0.026, -0.29);
      // Crosse bois
      addPart(g, new THREE.BoxGeometry(0.048, 0.095, 0.2), wood, 0, 0.005, 0.2);
      // Canon + tube gaz
      addPart(g, new THREE.CylinderGeometry(0.014, 0.014, 0.28, 10), darkMetal, 0, 0.032, -0.5, Math.PI / 2, 0, 0);
      addPart(g, new THREE.CylinderGeometry(0.011, 0.011, 0.18, 8), darkMetal, 0, 0.064, -0.34, Math.PI / 2, 0, 0);
      // Chargeur banane iconique
      addPart(g, new THREE.BoxGeometry(0.035, 0.16, 0.062), steel, 0, -0.085, -0.15, 0.32, 0, 0);
      // Guidon avant
      addPart(g, new THREE.BoxGeometry(0.014, 0.045, 0.02), darkMetal, 0, 0.068, -0.57);
      this._buildHand(g, 0.015, -0.05, 0.06, 0x4b3826);
      this.models.ak47 = g;
      this.muzzleOffsets.ak47 = new THREE.Vector3(0, 0.032, -0.66);
      this.root.add(g);
    }

    // 8. AWP (vert militaire + longue lunette)
    {
      const g = new THREE.Group();
      addPart(g, new THREE.BoxGeometry(0.058, 0.085, 0.56), awpGreen, 0, 0.015, -0.12);
      addPart(g, new THREE.BoxGeometry(0.054, 0.105, 0.22), awpGreen, 0, 0.005, 0.22);
      addPart(g, new THREE.CylinderGeometry(0.016, 0.018, 0.48, 12), darkMetal, 0, 0.04, -0.58, Math.PI / 2, 0, 0);
      // Frein de bouche
      addPart(g, new THREE.BoxGeometry(0.042, 0.042, 0.07), darkMetal, 0, 0.04, -0.82);
      // Lunette
      addPart(g, new THREE.CylinderGeometry(0.024, 0.024, 0.34, 12), darkMetal, 0, 0.105, -0.08, Math.PI / 2, 0, 0);
      addPart(g, new THREE.CylinderGeometry(0.032, 0.025, 0.09, 12), darkMetal, 0, 0.105, -0.26, Math.PI / 2, 0, 0);
      this._buildHand(g, 0.015, -0.05, 0.07);
      this.models.awp = g;
      this.muzzleOffsets.awp = new THREE.Vector3(0, 0.04, -0.88);
      this.root.add(g);
    }

    // 9. Grenades (HE / Flash)
    {
      const gHe = new THREE.Group();
      addPart(gHe, new THREE.SphereGeometry(0.062, 12, 10), mat(0x3a4a35, 0.7, 0.2), 0, 0, -0.04);
      addPart(gHe, new THREE.BoxGeometry(0.03, 0.035, 0.03), steel, 0, 0.065, -0.04);
      addPart(gHe, new THREE.TorusGeometry(0.058, 0.006, 6, 16), mat(0xe5a93c, 0.4, 0.4), 0, 0.01, -0.04, Math.PI / 2, 0, 0);
      this._buildHand(gHe, 0, -0.05, 0.04);
      this.models.he = gHe;
      this.muzzleOffsets.he = new THREE.Vector3(0, 0, -0.1);
      this.root.add(gHe);

      const gFl = new THREE.Group();
      addPart(gFl, new THREE.CylinderGeometry(0.042, 0.042, 0.13, 12), mat(0xb6bcc2, 0.4, 0.6), 0, 0, -0.04);
      addPart(gFl, new THREE.CylinderGeometry(0.044, 0.044, 0.025, 12), mat(0x5ca9e6, 0.5, 0.3), 0, 0.03, -0.04);
      this._buildHand(gFl, 0, -0.05, 0.04);
      this.models.flash = gFl;
      this.muzzleOffsets.flash = new THREE.Vector3(0, 0, -0.1);
      this.root.add(gFl);
    }
  }

  setWeapon(id) {
    this.activeId = id;
    for (const [k, m] of Object.entries(this.models)) {
      m.visible = k === id;
    }
    const off = this.muzzleOffsets[id] || new THREE.Vector3(0, 0, -0.4);
    this.muzzleFlash.position.copy(off);
    this.muzzleLight.position.copy(off);
    this.isReloading = false;
    this.reloadProgress = 0;
  }

  setVisible(vis) {
    this.root.visible = vis;
  }

  triggerFire(isKnife = false) {
    if (isKnife) {
      this.slashTimer = 0.24;
      return;
    }
    this.recoilZ = 0.085;
    this.recoilPitch = 0.11;
    this.flashTimer = 0.05;
    this.muzzleFlash.material.opacity = 0.92;
    this.muzzleFlash.rotation.z = Math.random() * Math.PI;
    const s = 0.75 + Math.random() * 0.65;
    this.muzzleFlash.scale.set(s, s, s);
    this.muzzleLight.intensity = 3.2;
  }

  triggerReload(duration) {
    this.isReloading = true;
    this.reloadDuration = duration;
    this.reloadProgress = 0;
  }

  addSway(dx, dy) {
    this.swayX = Math.max(-0.04, Math.min(0.04, this.swayX - dx * 0.0002));
    this.swayY = Math.max(-0.03, Math.min(0.03, this.swayY + dy * 0.0002));
  }

  update(dt, moveSpeedNorm, adsTarget = false) {
    this.recoilZ = THREE.MathUtils.lerp(this.recoilZ, 0, Math.min(1, dt * 16));
    this.recoilPitch = THREE.MathUtils.lerp(this.recoilPitch, 0, Math.min(1, dt * 14));
    this.swayX = THREE.MathUtils.lerp(this.swayX, 0, Math.min(1, dt * 10));
    this.swayY = THREE.MathUtils.lerp(this.swayY, 0, Math.min(1, dt * 10));

    // Transition viseur (ADS) : l'arme remonte vers le centre de l'écran
    const adsGoal = (adsTarget && !this.isReloading) ? 1 : 0;
    this.adsAmount = THREE.MathUtils.lerp(this.adsAmount, adsGoal, Math.min(1, dt * 14));
    const ads = this.adsAmount;

    if (this.flashTimer > 0) {
      this.flashTimer -= dt;
      if (this.flashTimer <= 0) {
        this.muzzleFlash.material.opacity = 0;
        this.muzzleLight.intensity = 0;
      }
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
  }
}
