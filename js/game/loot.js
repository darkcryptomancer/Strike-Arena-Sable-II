// Caisses de butin et ramassage d’armes
import * as THREE from 'three';
import { StrikeArenaGame } from './StrikeArenaGame.js';
import { WEAPONS } from '../core/config.js';
import { addPart, mat } from '../entities/weapons/helpers.js';

  // -------------------------------------------------------------------------
  // Butin : caisses d'armes (style Warzone) + armes lâchées par les ennemis
  // -------------------------------------------------------------------------

StrikeArenaGame.prototype._getLootAssets = function () {
    if (this._lootAssets) return this._lootAssets;
    this._lootAssets = {
      crateBodyMat: new THREE.MeshStandardMaterial({ color: 0x4d5a3b, roughness: 0.7, metalness: 0.15 }),
      crateLidMat: new THREE.MeshStandardMaterial({ color: 0x3d4830, roughness: 0.65, metalness: 0.2 }),
      crateTrimMat: new THREE.MeshStandardMaterial({ color: 0x20251a, roughness: 0.8, metalness: 0.1 }),
      crateLatchMat: new THREE.MeshStandardMaterial({ color: 0xd9b24a, roughness: 0.35, metalness: 0.6, emissive: 0x2e2308 }),
      hitMat: new THREE.MeshBasicMaterial(),
      ringGeo: new THREE.TorusGeometry(0.62, 0.032, 6, 26),
      ringGold: new THREE.MeshBasicMaterial({ color: 0xffc857, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false }),
      ringCyan: new THREE.MeshBasicMaterial({ color: 0x6fd3ff, transparent: true, opacity: 0.85, side: THREE.DoubleSide, depthWrite: false }),
      ammoBoxMat: new THREE.MeshStandardMaterial({ color: 0x4d5a34, roughness: 0.65, metalness: 0.25 }),
      ammoBandMat: new THREE.MeshStandardMaterial({ color: 0xd9b24a, roughness: 0.4, metalness: 0.5, emissive: 0x2e2308 }),
      plateMat: new THREE.MeshStandardMaterial({ color: 0x9fb4c4, roughness: 0.35, metalness: 0.55 }),
    };
    return this._lootAssets;
  };

StrikeArenaGame.prototype._spawnLootCrate = function (x, z, weaponId, baseY = 0) {
    const w = WEAPONS[weaponId];
    if (!w) return;
    const A = this._getLootAssets();
    const pickup = {
      type: 'crate',
      weaponId,
      mag: w.magSize,
      reserve: w.reserveAmmo,
      opened: false,
      phase: Math.random() * 6,
    };

    const g = new THREE.Group();
    g.position.set(x, baseY, z);
    const addPart = (geo, mat, px, py, pz) => {
      const m = new THREE.Mesh(geo, mat);
      m.position.set(px, py, pz);
      m.castShadow = true;
      m.receiveShadow = true;
      m.userData.lootRef = pickup;
      g.add(m);
      return m;
    };
    const body = addPart(new THREE.BoxGeometry(0.95, 0.5, 0.62), A.crateBodyMat, 0, 0.3, 0);
    const lid = addPart(new THREE.BoxGeometry(1.0, 0.14, 0.67), A.crateLidMat, 0, 0.62, 0);
    const stripL = addPart(new THREE.BoxGeometry(0.07, 0.52, 0.64), A.crateTrimMat, -0.29, 0.3, 0);
    const stripR = addPart(new THREE.BoxGeometry(0.07, 0.52, 0.64), A.crateTrimMat, 0.29, 0.3, 0);
    const latch = addPart(new THREE.BoxGeometry(0.2, 0.13, 0.06), A.crateLatchMat, 0, 0.56, 0.34);
    pickup.lid = lid;

    const ring = new THREE.Mesh(A.ringGeo, A.ringGold.clone());
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    pickup.ring = ring;
    pickup.ringMat = ring.material;

    const hitbox = new THREE.Mesh(new THREE.BoxGeometry(1.3, 1.2, 1.2), A.hitMat);
    hitbox.position.y = 0.55;
    hitbox.visible = false;
    hitbox.userData.lootRef = pickup;
    g.add(hitbox);
    pickup.hitbox = hitbox;
    pickup.mesh = g;

    this.scene.add(g);
    g.updateMatrixWorld(true);
    this.lootPickups.push(pickup);
    this.lootHitMeshes.push(hitbox);

    // Collision + balistique de la caisse
    this.map.colliders.push({
      minX: x - 0.55, maxX: x + 0.55, minY: baseY, maxY: baseY + 0.7,
      minZ: z - 0.45, maxZ: z + 0.45, tag: 'lootcrate', isCrate: false, loot: true,
    });
    for (const m of [body, lid, stripL, stripR, latch]) {
      m.userData.lootCrate = true;
      this.map.shootMeshes.push(m);
    }
  };

StrikeArenaGame.prototype._spawnLootCrates = function () {
    // [x, z, hauteur du support (0 par défaut), arme]
    const spots = [
      // Ville
      [41, -22, 0], [21, 27, 0], [-42, -21.5, 0], [54, 36, 0], [-42, 22, 0],
      [62.5, -43, 0], [68, 64, 0], [60, -70, 0], [-54, -70, 0], [-58, 60, 0],
      // Plage / promenade
      [-48, -140.5, 0], [10, -128.5, 0], [108, -140, 0], [-118, -140, 0], [-146, -20, 0],
      // Aéroport
      [124.5, 35.5, 0], [110, -79, 0], [156, -50, 0], [178, 58, 0],
      // Collines (terrasses)
      [8, 132, 2.2], [-105, 180, 4.4], [-55, 181, 6.6],
    ];
    const pool = ['mp5', 'ak47', 'deagle', 'uzi', 'shotgun', 'awp', 'mp5', 'ak47',
      'deagle', 'awp', 'uzi', 'mp5', 'shotgun', 'ak47', 'deagle', 'awp', 'ak47', 'rocket'];
    for (let i = pool.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [pool[i], pool[j]] = [pool[j], pool[i]];
    }
    spots.forEach((s, i) => this._spawnLootCrate(s[0], s[1], pool[i % pool.length], s[2] || 0));
    this.map.rebuildColliderGrid();
  };

// Décale un point de dépôt pour garder une distance minimale avec le butin déjà
// au sol (caisses, armes, munitions, plaques) : chaque item reste séparé et ciblable.
StrikeArenaGame.prototype._spreadLootPos = function (pos, minDist = 1.7) {
    const out = pos.clone();
    for (let iter = 0; iter < 10; iter++) {
      let moved = false;
      for (const l of this.lootPickups) {
        const b = l.mesh?.position;
        if (!b) continue;
        let dx = out.x - b.x;
        let dz = out.z - b.z;
        let d = Math.hypot(dx, dz);
        if (d >= minDist) continue;
        if (d < 1e-4) {
          const ang = (iter + 1) * 2.1;
          dx = Math.cos(ang);
          dz = Math.sin(ang);
          d = 0;
        } else {
          dx /= d;
          dz /= d;
        }
        const push = minDist - d + 0.02;
        out.x += dx * push;
        out.z += dz * push;
        moved = true;
      }
      if (!moved) break;
    }
    return out;
};

StrikeArenaGame.prototype._spawnWeaponLoot = function (weaponId, mag, reserve, pos) {
    const w = WEAPONS[weaponId];
    if (!w || (w.slot !== 1 && w.slot !== 2)) return null;
    if (!this.viewModel || !this.viewModel.models[weaponId]) return null;
    const A = this._getLootAssets();
    const pickup = {
      type: 'weapon',
      weaponId,
      mag: mag ?? w.magSize,
      reserve: reserve ?? w.reserveAmmo,
      opened: false,
      phase: Math.random() * 6,
      baseY: 0.82,
    };

    const g = new THREE.Group();
    const ox = (Math.random() - 0.5) * 0.35;
    const oz = (Math.random() - 0.5) * 0.35;
    const spot = this._spreadLootPos(new THREE.Vector3(pos.x + ox, 0, pos.z + oz));
    g.position.set(spot.x, pos.y || 0, spot.z);

    // Modèle 3D de l'arme (clone du viewmodel, recentré)
    const clone = this.viewModel.models[weaponId].clone(true);
    clone.visible = true;
    clone.traverse((c) => { if (c.isMesh) c.visible = true; });
    const holder = new THREE.Group();
    holder.add(clone);
    clone.updateMatrixWorld(true);
    const box = new THREE.Box3().setFromObject(clone);
    if (!box.isEmpty()) {
      const c = box.getCenter(new THREE.Vector3());
      clone.position.sub(c);
    }
    holder.position.y = pickup.baseY;
    holder.rotation.y = Math.random() * Math.PI * 2;
    holder.rotation.z = 0.2;
    g.add(holder);
    pickup.visual = holder;

    const ring = new THREE.Mesh(A.ringGeo, A.ringCyan.clone());
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    pickup.ring = ring;
    pickup.ringMat = ring.material;

    const hitbox = new THREE.Mesh(new THREE.BoxGeometry(1.0, 0.95, 1.0), A.hitMat);
    hitbox.position.y = 0.82;
    hitbox.visible = false;
    hitbox.userData.lootRef = pickup;
    g.add(hitbox);
    pickup.hitbox = hitbox;
    pickup.mesh = g;

    this.scene.add(g);
    g.updateMatrixWorld(true);
    this.lootPickups.push(pickup);
    this.lootHitMeshes.push(hitbox);
    return pickup;
  };

StrikeArenaGame.prototype._spawnAmmoLoot = function (pos) {
    const A = this._getLootAssets();
    const pickup = { type: 'ammo', opened: false, phase: Math.random() * 6 };

    const g = new THREE.Group();
    const spot = this._spreadLootPos(new THREE.Vector3(pos.x, 0, pos.z));
    g.position.set(spot.x, pos.y || 0, spot.z);

    const box = new THREE.Mesh(new THREE.BoxGeometry(0.38, 0.24, 0.26), A.ammoBoxMat);
    box.position.y = 0.14;
    box.castShadow = true;
    box.receiveShadow = true;
    box.userData.lootRef = pickup;
    g.add(box);
    const band = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.06, 0.28), A.ammoBandMat);
    band.position.y = 0.19;
    g.add(band);

    const ring = new THREE.Mesh(A.ringGeo, A.ringGold.clone());
    ring.rotation.x = -Math.PI / 2;
    ring.position.y = 0.07;
    g.add(ring);
    pickup.ring = ring;
    pickup.ringMat = ring.material;

    const hitbox = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.8, 0.9), A.hitMat);
    hitbox.position.y = 0.35;
    hitbox.visible = false;
    hitbox.userData.lootRef = pickup;
    g.add(hitbox);
    pickup.hitbox = hitbox;
    pickup.mesh = g;

    this.scene.add(g);
    g.updateMatrixWorld(true);
    this.lootPickups.push(pickup);
    this.lootHitMeshes.push(hitbox);
    return pickup;
  };

// Plaques d'armure au sol (style Warzone)
StrikeArenaGame.prototype._spawnPlateLoot = function (pos, count = 1) {
  const A = this._getLootAssets();
  const pickup = { type: 'plate', count, opened: false, phase: Math.random() * 6 };

  const g = new THREE.Group();
  const spot = this._spreadLootPos(new THREE.Vector3(pos.x, 0, pos.z));
  g.position.set(spot.x, pos.y || 0, spot.z);

  for (let i = 0; i < Math.min(3, count); i++) {
    const plate = new THREE.Mesh(new THREE.BoxGeometry(0.36, 0.055, 0.26), A.plateMat);
    plate.position.set(0, 0.12 + i * 0.06, 0);
    plate.rotation.y = i * 0.3;
    plate.castShadow = true;
    plate.receiveShadow = true;
    g.add(plate);
  }

  const ring = new THREE.Mesh(A.ringGeo, A.ringCyan.clone());
  ring.rotation.x = -Math.PI / 2;
  ring.position.y = 0.07;
  g.add(ring);
  pickup.ring = ring;
  pickup.ringMat = ring.material;

  const hitbox = new THREE.Mesh(new THREE.BoxGeometry(0.9, 0.8, 0.9), A.hitMat);
  hitbox.position.y = 0.35;
  hitbox.visible = false;
  hitbox.userData.lootRef = pickup;
  g.add(hitbox);
  pickup.hitbox = hitbox;
  pickup.mesh = g;

  this.scene.add(g);
  g.updateMatrixWorld(true);
  this.lootPickups.push(pickup);
  this.lootHitMeshes.push(hitbox);
  return pickup;
};

StrikeArenaGame.prototype._clearLoot = function () {    for (const l of this.lootPickups) {
      if (l.mesh) this.scene.remove(l.mesh);
      if (l.ringMat) l.ringMat.dispose();
    }
    this.lootPickups = [];
    this.lootHitMeshes = [];
    if (this.map) {
      this.map.colliders = this.map.colliders.filter((c) => !c.loot);
      this.map.shootMeshes = this.map.shootMeshes.filter((m) => !m.userData.lootCrate);
      this.map.rebuildColliderGrid();
    }
  };

StrikeArenaGame.prototype._updateLoot = function (dt) {
    this._lootTime += dt;
    for (const l of this.lootPickups) {
      if (!l.ring) continue;
      const t = this._lootTime + l.phase;
      const pulse = 1 + Math.sin(t * 3) * 0.07;
      l.ring.scale.set(pulse, pulse, 1);
      if (l.ringMat) l.ringMat.opacity = 0.6 + Math.sin(t * 3) * 0.22;
      if (l.type === 'weapon' && l.visual) {
        l.visual.rotation.y = t * 1.35;
        l.visual.position.y = l.baseY + Math.sin(t * 2.2) * 0.06;
      }
    }
  };

StrikeArenaGame.prototype._getTargetedLoot = function () {
    if (!this.lootHitMeshes.length) return null;
    const origin = this.camera.position;
    // Optimisation : ne lance le rayon que si un butin est à portée
    let anyNear = false;
    for (const h of this.lootHitMeshes) {
      const lp = h.parent.position;
      const dx = lp.x - origin.x;
      const dz = lp.z - origin.z;
      if (dx * dx + dz * dz < 30) { anyNear = true; break; }
    }
    if (!anyNear) return null;
    const dir = new THREE.Vector3(0, 0, -1).applyQuaternion(this.camera.quaternion).normalize();
    const ray = this._lootRay;
    ray.set(origin, dir);
    ray.far = 4.8;
    const hits = ray.intersectObjects(this.lootHitMeshes, false);
    if (!hits.length) return null;
    // Occlusion rapide par les colliders (grille spatiale)
    const wallDist = this.map.raycastColliders(origin, dir, hits[0].distance);
    if (wallDist < hits[0].distance - 0.05) return null;
    const ref = hits[0].object.userData?.lootRef;
    return ref && !ref.opened ? ref : null;
  };

StrikeArenaGame.prototype._tryLootInteraction = function () {
    const p = this.player;
    if (!p || !p.alive || this.screen !== 'playing') return false;
    const ref = this._getTargetedLoot();
    if (!ref) return false;
    return this._lootPickup(ref);
  };

// Retire un butin de la scène et des listes de ramassage.
StrikeArenaGame.prototype._consumeLootPickup = function (pickup) {
    if (!pickup || pickup.opened) return;
    pickup.opened = true;
    if (pickup.mesh) this.scene.remove(pickup.mesh);
    if (pickup.ringMat) pickup.ringMat.dispose();
    this.lootHitMeshes = this.lootHitMeshes.filter((m) => m !== pickup.hitbox);
    this.lootPickups = this.lootPickups.filter((l) => l !== pickup);
  };

// Ouvre une caisse de butin (joueur ou bot) : libère l'arme et les munitions au sol.
StrikeArenaGame.prototype._openLootCrate = function (pickup, fromPos) {
  if (!pickup || pickup.opened || pickup.type !== 'crate') return false;
  pickup.opened = true;
  if (pickup.lid) {
    pickup.lid.rotation.x = -1.05;
    pickup.lid.position.y = 0.66;
    pickup.lid.position.z = -0.26;
  }
  if (pickup.ringMat) {
    pickup.ringMat.color.setHex(0x66707a);
    pickup.ringMat.opacity = 0.22;
  }
  pickup.ring = null;

  const dir = new THREE.Vector3(fromPos.x - pickup.mesh.position.x, 0, fromPos.z - pickup.mesh.position.z);
  if (dir.lengthSq() < 0.01) dir.set(0, 0, 1);
  dir.normalize();
  const base = pickup.mesh.position.clone();
  const perp = new THREE.Vector3(dir.z, 0, -dir.x);
  // Éventail large devant la caisse (rayon 2,2 m, écart de 60°) : arme au centre,
  // munitions et plaques sur les côtés, tous bien séparés entre eux et de la caisse.
  const radius = 2.2;
  const side = radius * Math.sin(Math.PI / 3);
  const front = radius * Math.cos(Math.PI / 3);
  const dropPos = base.clone().addScaledVector(dir, radius);
  dropPos.y = base.y;

  if (WEAPONS[pickup.weaponId]) this._spawnWeaponLoot(pickup.weaponId, pickup.mag, pickup.reserve, dropPos);
  this._spawnAmmoLoot(base.clone().addScaledVector(dir, front).addScaledVector(perp, side));
  // Plaques d'armure (style Warzone)
  this._spawnPlateLoot(base.clone().addScaledVector(dir, front).addScaledVector(perp, -side), 1 + (Math.random() < 0.4 ? 1 : 0));

  this.audio.playOpenCrate?.({ pos: pickup.mesh.position, ...this._getListenerInfo() });
  return true;
};

StrikeArenaGame.prototype._lootPickup = function (pickup) {
    if (!pickup || pickup.opened) return false;
    const p = this.player;

    // Caisse : s'ouvre et révèle l'arme proposée + des munitions au sol.
    // Le joueur choisit ensuite de les ramasser ou non.
    if (pickup.type === 'crate') {
      if (!this._openLootCrate(pickup, p.pos)) return false;
      const w = WEAPONS[pickup.weaponId];
      this._showBanner('CAISSE OUVERTE', w ? `${w.name} au sol` : '', 1.5);
      return true;
    }

    // Plaque d'armure : stockée, puis posée avec [V]
    if (pickup.type === 'plate') {
      const maxPlates = 3;
      if (p.plates >= maxPlates) return false; // stock plein : la plaque reste au sol
      this._consumeLootPickup(pickup);
      const before = p.plates;
      p.plates = Math.min(maxPlates, p.plates + (pickup.count || 1));
      this.audio.playPickup?.();
      this._showBanner(
        'PLAQUES D’ARMURE',
        `+${p.plates - before} (${p.plates}/${maxPlates}) — [V] pour poser`,
        1.4
      );
      this._updateHUD();
      return true;
    }

    // Munitions : recharge la réserve des armes à feu possédées
    if (pickup.type === 'ammo') {
      this._consumeLootPickup(pickup);

      let gained = 0;
      for (const id of [p.primaryId, p.pistolId]) {
        const w = WEAPONS[id];
        const st = p.ammo[id];
        if (!w || !st || w.magSize <= 0) continue;
        const add = Math.min(w.reserveAmmo - st.res, Math.ceil(w.reserveAmmo * 0.5));
        if (add > 0) {
          st.res += add;
          gained += add;
        }
      }
      this.audio.playPickup?.();
      this._showBanner('MUNITIONS', gained > 0 ? `+${gained} balles en réserve` : 'Réserve déjà pleine', 1.2);
      this._updateHUD();
      return true;
    }

    // Arme au sol : équipe et échange l'arme du même emplacement (un pistolet
    // remplace un pistolet, un fusil un fusil). L'ancienne arme reprend la place
    // de l'arme ramassée.
    const w = WEAPONS[pickup.weaponId];
    if (!w || (w.slot !== 1 && w.slot !== 2)) return false;
    const swapPos = pickup.mesh ? pickup.mesh.position.clone() : p.pos.clone();
    this._consumeLootPickup(pickup);

    const newAmmo = {
      mag: Math.max(1, Math.min(w.magSize, pickup.mag ?? w.magSize)),
      res: Math.max(0, Math.min(w.reserveAmmo, pickup.reserve ?? w.reserveAmmo)),
    };

    if (w.slot === 1) {
      if (p.primaryId) {
        const old = p.ammo[p.primaryId];
        this._spawnWeaponLoot(p.primaryId, old?.mag ?? 0, old?.res ?? 0, swapPos);
      }
      p.primaryId = w.id;
      p.ammo[w.id] = newAmmo;
    } else {
      if (p.pistolId && p.pistolId !== w.id) {
        const old = p.ammo[p.pistolId];
        this._spawnWeaponLoot(p.pistolId, old?.mag ?? 0, old?.res ?? 0, swapPos);
      }
      p.pistolId = w.id;
      p.ammo[w.id] = newAmmo;
    }

    this._equipWeapon(w.id);
    this.audio.playPickup?.();
    this._showBanner('ARME RÉCUPÉRÉE', w.name, 1.5);
    this._updateHUD();
    return true;
  };
