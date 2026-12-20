// Accessoires et mobilier urbain (arbres, voitures, caisses, lampadaires…)
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';

  // -------------------------------------------------------------------------
  // Briques de base
  // -------------------------------------------------------------------------

  // -------------------------------------------------------------------------
  // Modèles GLB CC0 (Kenney / Quaternius via shooter-asset-library)
  // -------------------------------------------------------------------------

TacticalMap.prototype._addPropModel = function (key, x, y, z, opts = {}) {
    const src = this.models && this.models[key];
    if (!src) return null;
    const obj = src.clone(true);
    obj.visible = true;
    obj.traverse((c) => {
      if (c.isMesh) {
        c.visible = true;
        c.castShadow = opts.castShadow ?? true;
        c.receiveShadow = true;
        if (opts.surface) c.userData.surface = opts.surface;
      }
    });
    obj.updateMatrixWorld(true);
    let box = new THREE.Box3().setFromObject(obj);
    let size = box.getSize(new THREE.Vector3());
    if (!isFinite(size.x) || size.x + size.y + size.z < 1e-5) return null;
    let scale = 1;
    if (opts.targetH) scale = opts.targetH / Math.max(0.0001, size.y);
    else if (opts.targetLen) scale = opts.targetLen / Math.max(0.0001, Math.max(size.x, size.z));
    else if (opts.scale) scale = opts.scale;
    obj.scale.multiplyScalar(scale);
    obj.updateMatrixWorld(true);
    box = new THREE.Box3().setFromObject(obj);
    const center = box.getCenter(new THREE.Vector3());
    obj.position.x -= center.x;
    obj.position.z -= center.z;
    obj.position.y -= box.min.y;
    const wrapper = new THREE.Group();
    wrapper.add(obj);
    let rotY = opts.rotY || 0;
    if (opts.align === 'x' || opts.align === 'z') {
      const sz = box.getSize(new THREE.Vector3());
      const longIsX = sz.x >= sz.z;
      const wantX = opts.align === 'x';
      if (longIsX !== wantX) rotY += Math.PI / 2;
    }
    if (opts.flip) rotY += Math.PI;
    wrapper.rotation.y = rotY;
    wrapper.position.set(x, y, z);
    this.group.add(wrapper);
    if (opts.shootable !== false) {
      obj.traverse((c) => {
        if (c.isMesh) this.shootMeshes.push(c);
      });
    }
    return wrapper;
  };

  // Arbre / palmier isolé avec petit collider de tronc
TacticalMap.prototype._addTree = function (x, z, key = 'palm', targetH = 4.4, baseY = 0) {
    const w = this._addPropModel(key, x, baseY, z, {
      targetH,
      rotY: (x * 0.37 + z * 0.61) % (Math.PI * 2),
      surface: 'wood',
    });
    if (w) {
      this.colliders.push({
        minX: x - 0.3, maxX: x + 0.3, minY: baseY, maxY: baseY + Math.min(2.4, targetH * 0.6),
        minZ: z - 0.3, maxZ: z + 0.3, tag: 'tree', isCrate: false,
      });
    }
  };

TacticalMap.prototype._addCactus = function (x, z, baseY = 0) {
    const w = this._addPropModel('cactus', x, baseY, z, {
      targetH: 1.7, rotY: (x * 0.23 + z * 0.41) % (Math.PI * 2), surface: 'wood',
    });
    if (w) {
      this.colliders.push({
        minX: x - 0.3, maxX: x + 0.3, minY: baseY, maxY: baseY + 1.6,
        minZ: z - 0.3, maxZ: z + 0.3, tag: 'cactus', isCrate: false,
      });
    }
  };

TacticalMap.prototype._addBench = function (x, z, rotY = 0, baseY = 0) {
    if (!this.models || !this.models.bench) return;
    this._addPropModel('bench', x, baseY, z, { targetH: 0.95, rotY, surface: 'wood' });
    this.colliders.push({
      minX: x - 0.9, maxX: x + 0.9, minY: baseY, maxY: baseY + 0.95,
      minZ: z - 0.35, maxZ: z + 0.35, tag: 'bench', isCrate: false,
    });
  };

  // Accessoire GLB générique avec collider ajusté à son empreinte au sol
TacticalMap.prototype._addProp = function (key, x, z, opts = {}) {
    if (!this.models || !this.models[key]) return null;
    const baseY = opts.baseY || 0;
    const w = this._addPropModel(key, x, baseY, z, {
      targetH: opts.targetH,
      targetLen: opts.targetLen,
      rotY: opts.rotY || 0,
      surface: opts.surface,
      shootable: opts.shootable,
      castShadow: opts.castShadow,
    });
    if (!w) return null;
    if (opts.collide !== false) {
      w.updateMatrixWorld(true);
      const box = new THREE.Box3().setFromObject(w);
      const hx = Math.max(0.15, (box.max.x - box.min.x) * 0.5);
      const hz = Math.max(0.15, (box.max.z - box.min.z) * 0.5);
      const top = baseY + Math.max(0.15, box.max.y - box.min.y);
      this.colliders.push({
        minX: x - hx, maxX: x + hx, minY: baseY, maxY: top,
        minZ: z - hz, maxZ: z + hz,
        tag: opts.tag || key, isCrate: !!opts.isCrate,
      });
    }
    return w;
  };

TacticalMap.prototype._addModelCar = function (key, x, z, alongX = false, baseY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY: alongX ? Math.PI / 2 : 0, targetH: 1.55, tag: 'car', surface: 'metal',
    });
  };

TacticalMap.prototype._addModelBoat = function (key, x, z, rotY = 0, targetLen = 4.6) {
    return this._addProp(key, x, z, {
      baseY: 0.02, rotY, targetLen, tag: 'boat', surface: 'wood',
    });
  };

  // Petits végétaux / cailloux Quaternius (décor sans collision ni raycast)
TacticalMap.prototype._addGrass = function (key, x, z, h = 0.75, baseY = 0, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetH: h, collide: false, shootable: false, castShadow: false,
    });
  };

TacticalMap.prototype._addPlant = function (x, z, baseY = 0, h = 0.75, rotY = 0) {
    return this._addProp('q_plant_1', x, z, {
      baseY, rotY, targetH: h, collide: false, shootable: false, castShadow: false,
    });
  };

TacticalMap.prototype._addPebbles = function (key, x, z, baseY = 0, len = 1.6, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetLen: len, collide: false, shootable: false, castShadow: false,
    });
  };

TacticalMap.prototype._addQuatBush = function (key, x, z, baseY = 0, h = 1.2, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetH: h, collide: false, surface: 'wood',
    });
  };

  // Lampadaire Toon Shooter : collider limité au mât (le bras passe au-dessus)
TacticalMap.prototype._addToonLamp = function (x, z, rotY = 0, baseY = 0) {
    const w = this._addProp('toon_streetlight', x, z, {
      baseY, rotY, collide: false, surface: 'metal',
    });
    if (!w) return null;
    this.colliders.push({
      minX: x - 0.22, maxX: x + 0.22, minY: baseY, maxY: baseY + 3.2,
      minZ: z - 0.22, maxZ: z + 0.22, tag: 'lamp', isCrate: false,
    });
    return w;
  };

TacticalMap.prototype._addBarrel = function (x, z, colorKey = 'barrelRed') {
    const geo = new THREE.CylinderGeometry(0.42, 0.42, 1.18, 16);
    const mesh = new THREE.Mesh(geo, this.matCache[colorKey]);
    mesh.position.set(x, 0.59, z);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    mesh.userData.surface = 'metal';
    this.group.add(mesh);
    this.shootMeshes.push(mesh);

    const ringGeo = new THREE.TorusGeometry(0.43, 0.025, 6, 16);
    ringGeo.rotateX(Math.PI / 2);
    for (const ry of [0.22, 0.59, 0.96]) {
      const r = new THREE.Mesh(ringGeo, this.matCache.metal);
      r.position.set(x, ry, z);
      this.group.add(r);
    }

    this.colliders.push({
      minX: x - 0.42,
      maxX: x + 0.42,
      minY: 0,
      maxY: 1.18,
      minZ: z - 0.42,
      maxZ: z + 0.42,
      tag: 'barrel',
      isCrate: false,
    });
  };

TacticalMap.prototype._addLamp = function (x, z, armDx, armDz) {
    this._addBox(x, 0, z, 0.16, 4.4, 0.16, 'lampPole', { tag: 'lamp', radar: false });
    if (armDx !== 0) {
      this._addBox(x + armDx * 0.7, 4.26, z, 1.4, 0.1, 0.1, 'lampPole', { collide: false, shootable: false, radar: false });
      this._addBox(x + armDx * 1.35, 4.12, z, 0.45, 0.14, 0.28, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
    } else {
      this._addBox(x, 4.26, z + armDz * 0.7, 0.1, 0.1, 1.4, 'lampPole', { collide: false, shootable: false, radar: false });
      this._addBox(x, 4.12, z + armDz * 1.35, 0.28, 0.14, 0.45, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
    }
  };

TacticalMap.prototype._addMark = function (x, z, w, d, matKey = 'markWhite') {
    this._addBox(x, 0.034, z, w, 0.006, d, matKey, { collide: false, shootable: false, radar: false, castShadow: false });
  };

TacticalMap.prototype._addCar = function (x, z, alongX, paintKey = 'carRed') {
    const L = 4.2;
    const W = 1.9;
    const opts = { tag: 'car', radar: false };
    if (!alongX) {
      this._addBox(x, 0.28, z, W, 0.55, L, paintKey, opts);
      this._addBox(x, 0.83, z - 0.15, W - 0.22, 0.52, L * 0.5, paintKey, opts);
      this._addBox(x, 0.9, z - 0.15, W - 0.16, 0.34, L * 0.5 + 0.04, 'carGlass', { collide: false, shootable: false, radar: false, castShadow: false });
      for (const sx of [-1, 1]) {
        for (const sz of [-1, 1]) {
          this._addBox(x + sx * (W / 2 - 0.05), 0, z + sz * (L * 0.31), 0.22, 0.62, 0.78, 'tire', { collide: false, shootable: false, radar: false, castShadow: false });
        }
      }
    } else {
      this._addBox(x, 0.28, z, L, 0.55, W, paintKey, opts);
      this._addBox(x - 0.15, 0.83, z, L * 0.5, 0.52, W - 0.22, paintKey, opts);
      this._addBox(x - 0.15, 0.9, z, L * 0.5 + 0.04, 0.34, W - 0.16, 'carGlass', { collide: false, shootable: false, radar: false, castShadow: false });
      for (const sx of [-1, 1]) {
        for (const sz of [-1, 1]) {
          this._addBox(x + sx * (L * 0.31), 0, z + sz * (W / 2 - 0.05), 0.78, 0.62, 0.22, 'tire', { collide: false, shootable: false, radar: false, castShadow: false });
        }
      }
    }
  };

TacticalMap.prototype._addContainer = function (x, z, alongX, matKey) {
    if (!alongX) {
      this._addBox(x, 0, z, 2.5, 2.6, 6.0, matKey, { tag: 'container', radar: false });
      this._addBox(x, 2.6, z, 2.5, 0.08, 6.0, 'metalDark', { collide: false, shootable: false, radar: false, castShadow: false });
    } else {
      this._addBox(x, 0, z, 6.0, 2.6, 2.5, matKey, { tag: 'container', radar: false });
      this._addBox(x, 2.6, z, 6.0, 0.08, 2.5, 'metalDark', { collide: false, shootable: false, radar: false, castShadow: false });
    }
  };

TacticalMap.prototype._addStall = function (x, z, alongX, awningKey = 'awningRed') {
    const tw = alongX ? 2.8 : 1.3;
    const td = alongX ? 1.3 : 2.8;
    this._addBox(x, 0, z, tw, 0.95, td, 'crateDark', { tag: 'stall', radar: false });
    // Poteaux + auvent (visuels)
    const hw = tw / 2 + 0.1;
    const hd = td / 2 + 0.1;
    for (const sx of [-1, 1]) {
      for (const sz of [-1, 1]) {
        this._addBox(x + sx * hw, 0, z + sz * hd, 0.08, 2.5, 0.08, 'lampPole', { collide: false, shootable: false, radar: false, castShadow: false });
      }
    }
    this._addBox(x, 2.5, z, tw + 0.7, 0.12, td + 0.7, awningKey, { collide: false, shootable: false, radar: false, castShadow: true });
  };

TacticalMap.prototype._addSandbags = function (x, z, length, alongX = true) {
    const w = alongX ? length : 0.55;
    const d = alongX ? 0.55 : length;
    this._addBox(x, 0, z, w, 0.34, d, 'sandbag', { tag: 'sandbag', radar: false });
    this._addBox(x, 0.34, z, w * 0.9, 0.28, Math.max(0.35, d * 0.82), 'sandbag', { tag: 'sandbag', radar: false });
  };

TacticalMap.prototype._addDumpster = function (x, z, alongX = false) {
    const w = alongX ? 2.2 : 1.4;
    const d = alongX ? 1.4 : 2.2;
    this._addBox(x, 0, z, w, 1.15, d, 'dumpster', { tag: 'dumpster', radar: false });
    this._addBox(x, 1.15, z, w + 0.08, 0.1, d + 0.08, 'metalDark', { collide: false, shootable: false, radar: false });
  };

TacticalMap.prototype._addPlanter = function (x, z) {
    this._addBox(x, 0, z, 1.0, 0.55, 1.0, 'curb', { tag: 'planter', radar: false });
    this._addBox(x, 0.55, z, 0.16, 2.1, 0.16, 'woodDark', { collide: false, shootable: false, radar: false });
    // Palmes stylisées
    this._addBox(x, 2.55, z, 2.0, 0.07, 0.34, 'leaf', { collide: false, shootable: false, radar: false });
    this._addBox(x, 2.55, z, 0.34, 0.07, 2.0, 'leaf', { collide: false, shootable: false, radar: false });
    this._addBox(x, 2.66, z, 1.3, 0.06, 1.3, 'leaf', { collide: false, shootable: false, radar: false });
  };

TacticalMap.prototype._addTower = function (x, z) {
    this._addBox(x, 0, z, 3.2, 3.2, 3.2, 'wallSandstone', { tag: 'tower' });
    this._addBox(x, 3.2, z, 2.4, 4.6, 2.4, 'wallPlaster', { radar: false });
    this._addBox(x, 7.8, z, 3.0, 0.3, 3.0, 'trim', { collide: false, radar: false });
    const roof = new THREE.Mesh(new THREE.ConeGeometry(2.1, 2.2, 4), this.matCache.towerRoof);
    roof.position.set(x, 9.2, z);
    roof.rotation.y = Math.PI / 4;
    roof.castShadow = true;
    this.group.add(roof);
  };

TacticalMap.prototype._addWaterTower = function (x, z) {
    this._addBox(x, 0, z, 2.4, 3.4, 2.4, 'metal', { tag: 'watertower', radar: false });
    const tank = new THREE.Mesh(new THREE.CylinderGeometry(2.1, 2.1, 2.5, 16), this.matCache.containerBlue);
    tank.position.set(x, 4.65, z);
    tank.castShadow = true;
    this.group.add(tank);
    const top = new THREE.Mesh(new THREE.ConeGeometry(2.2, 1.1, 16), this.matCache.metalDark);
    top.position.set(x, 6.45, z);
    top.castShadow = true;
    this.group.add(top);
  };

  // -------------------------------------------------------------------------
  // Helpers : rampes, rochers, avions, bateaux, parasols
  // -------------------------------------------------------------------------

TacticalMap.prototype._addRamp = function (minX, maxX, minZ, maxZ, axis, h0, h1) {
    const r = { minX, maxX, minZ, maxZ, axis, h0, h1 };
    this.ramps.push(r);
    const len = axis === 'z' ? maxZ - minZ : maxX - minX;
    const width = axis === 'z' ? maxX - minX : maxZ - minZ;
    const rise = h1 - h0;
    const slopeLen = Math.hypot(len, rise);
    const angle = Math.atan2(rise, len);
    const geo = new THREE.BoxGeometry(axis === 'z' ? width : slopeLen, 0.26, axis === 'z' ? slopeLen : width);
    const mesh = new THREE.Mesh(geo, this.matCache.hillTop);
    const cx = (minX + maxX) / 2;
    const cz = (minZ + maxZ) / 2;
    mesh.position.set(cx, (h0 + h1) / 2 - 0.13, cz);
    if (axis === 'z') mesh.rotation.x = -angle;
    else mesh.rotation.z = angle;
    mesh.receiveShadow = true;
    mesh.castShadow = true;
    this.group.add(mesh);
    this.shootMeshes.push(mesh);
  };

TacticalMap.prototype._addParasol = function (x, z, colorKey = 'awningRed') {
    this._addBox(x, 0, z, 0.09, 2.15, 0.09, 'lampPole', { collide: false, shootable: false, radar: false, castShadow: false });
    const canopy = new THREE.Mesh(new THREE.ConeGeometry(1.5, 0.55, 8), this.matCache[colorKey]);
    canopy.position.set(x, 2.32, z);
    canopy.castShadow = true;
    this.group.add(canopy);
    this._addBox(x + 0.9, 0.01, z - 0.5, 0.85, 0.04, 1.9, colorKey, { collide: false, shootable: false, radar: false, castShadow: false });
  };

TacticalMap.prototype._addAirplane = function (x, z) {
    // Avion de ligne statique aligné sur Z (aile le long de X)
    const g = new THREE.Group();
    g.position.set(x, 0, z);
    const add = (geo, matKey, px, py, pz, rx = 0) => {
      const m = new THREE.Mesh(geo, this.matCache[matKey]);
      m.position.set(px, py, pz);
      if (rx) m.rotation.x = rx;
      m.castShadow = true;
      m.receiveShadow = true;
      m.userData.surface = 'metal';
      g.add(m);
      this.shootMeshes.push(m);
      return m;
    };
    add(new THREE.CylinderGeometry(1.3, 1.3, 12, 10), 'planeBody', 0, 2.2, 0, Math.PI / 2);
    add(new THREE.ConeGeometry(1.3, 2.4, 10), 'planeBody', 0, 2.2, 7.2, Math.PI / 2);
    add(new THREE.ConeGeometry(1.1, 2.0, 10), 'planeBody', 0, 2.45, -7.0, -Math.PI / 2);
    add(new THREE.BoxGeometry(15.2, 0.26, 2.6), 'planeBody', 0, 1.85, -0.6);
    add(new THREE.BoxGeometry(5.2, 0.18, 1.7), 'planeBody', 0, 2.35, -5.6);
    add(new THREE.BoxGeometry(0.22, 2.5, 2.0), 'planeStripe', 0, 3.6, -5.8);
    add(new THREE.CylinderGeometry(0.58, 0.58, 2.2, 8), 'planeDark', -3.8, 1.4, 0.3, Math.PI / 2);
    add(new THREE.CylinderGeometry(0.58, 0.58, 2.2, 8), 'planeDark', 3.8, 1.4, 0.3, Math.PI / 2);
    add(new THREE.BoxGeometry(1.7, 0.35, 1.0), 'carGlass', 0, 3.55, 5.5);
    add(new THREE.BoxGeometry(2.66, 0.25, 11.6), 'planeStripe', 0, 2.2, 0);
    this.group.add(g);
    this.colliders.push({ minX: x - 1.45, maxX: x + 1.45, minY: 0, maxY: 3.3, minZ: z - 7.4, maxZ: z + 7.4, tag: 'plane', isCrate: false });
    this.colliders.push({ minX: x - 7.6, maxX: x + 7.6, minY: 0, maxY: 3.4, minZ: z - 1.9, maxZ: z + 0.7, tag: 'plane', isCrate: false });
  };
