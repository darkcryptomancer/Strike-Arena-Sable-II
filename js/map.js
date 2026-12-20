import * as THREE from 'three';
import { mergeGeometries } from '../vendor/three/examples/jsm/utils/BufferGeometryUtils.js';

function createDecalTexture(text, bg, fg, border) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 256;
  const ctx = c.getContext('2d');
  if (bg) {
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, 512, 256);
  }
  if (border) {
    ctx.strokeStyle = border;
    ctx.lineWidth = 14;
    ctx.strokeRect(12, 12, 488, 232);
  }
  ctx.fillStyle = fg;
  const family = '"Segoe UI", Arial, sans-serif';
  // Ajuste automatiquement la taille pour que le texte tienne dans le panneau
  let fontSize = 132;
  ctx.font = `bold ${fontSize}px ${family}`;
  const maxWidth = 452;
  while (ctx.measureText(text).width > maxWidth && fontSize > 22) {
    fontSize -= 3;
    ctx.font = `bold ${fontSize}px ${family}`;
  }
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(text, 256, 134);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createSiteFloorTexture(letter, accentColor) {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 512;
  const ctx = c.getContext('2d');
  ctx.clearRect(0, 0, 512, 512);
  ctx.strokeStyle = accentColor;
  ctx.lineWidth = 16;
  ctx.setLineDash([36, 20]);
  ctx.strokeRect(24, 24, 464, 464);
  ctx.setLineDash([]);
  ctx.beginPath();
  ctx.arc(256, 256, 150, 0, Math.PI * 2);
  ctx.lineWidth = 12;
  ctx.strokeStyle = accentColor;
  ctx.stroke();
  ctx.fillStyle = accentColor;
  ctx.font = '900 220px "Segoe UI", Arial, sans-serif';
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(letter, 256, 268);
  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

function createSkyTexture() {
  const c = document.createElement('canvas');
  c.width = 512;
  c.height = 256;
  const ctx = c.getContext('2d');
  const grad = ctx.createLinearGradient(0, 0, 0, 256);
  grad.addColorStop(0.0, '#2a5f9e');
  grad.addColorStop(0.38, '#5f9ed0');
  grad.addColorStop(0.55, '#d8c7a3');
  grad.addColorStop(0.62, '#e6b87f');
  grad.addColorStop(1.0, '#a68964');
  ctx.fillStyle = grad;
  ctx.fillRect(0, 0, 512, 256);

  const sun = ctx.createRadialGradient(360, 78, 8, 360, 78, 95);
  sun.addColorStop(0, 'rgba(255,250,225,0.95)');
  sun.addColorStop(0.25, 'rgba(255,232,175,0.45)');
  sun.addColorStop(1, 'rgba(255,232,175,0)');
  ctx.fillStyle = sun;
  ctx.fillRect(0, 0, 512, 256);

  ctx.fillStyle = 'rgba(255, 248, 232, 0.22)';
  for (let i = 0; i < 16; i++) {
    const x = (i * 57) % 512;
    const y = 34 + (i % 5) * 16;
    ctx.beginPath();
    ctx.ellipse(x, y, 36 + (i % 3) * 18, 6 + (i % 2) * 4, 0, 0, Math.PI * 2);
    ctx.fill();
  }

  const tex = new THREE.CanvasTexture(c);
  tex.colorSpace = THREE.SRGBColorSpace;
  return tex;
}

// Ouvertures de murs : porte (passage libre) et fenêtre (allège + linteau)
const door = (at, width = 1.75) => ({ at, width, bottom: 0, top: 2.35 });
const win = (at, width = 1.7, bottom = 1.1, top = 2.25) => ({ at, width, bottom, top });

export class TacticalMap {
  constructor(scene, textures, models = null) {
    this.scene = scene;
    this.textures = textures;
    this.models = models || {};
    this.group = new THREE.Group();
    this.scene.add(this.group);

    this.colliders = []; // AABB {minX, maxX, minY, maxY, minZ, maxZ, tag, isCrate}
    this.ramps = []; // Rampes praticables : {minX,maxX,minZ,maxZ,axis,h0,h1}
    this.shootMeshes = []; // Meshes utilisés pour raycast balles
    this.radarWalls = []; // Pour dessin du radar 2D
    this._matCacheMap = new Map();
    this._unitBox = new THREE.BoxGeometry(1, 1, 1);
    this._colliderGrid = new Map();
    this._gridCell = 8;
    this._queryMark = 0;

    // Grande carte 400 x 400 m : Ville (centre), Plage (sud), Aéroport (est), Collines (nord)
    this.bounds = { minX: -200, maxX: 200, minZ: -200, maxZ: 200 };

    // Spawns 4v4 (ville) + 8 spawns Battle Royale répartis sur les 4 zones
    this.spawns = {
      CT: [
        new THREE.Vector3(-4, 0, -79),
        new THREE.Vector3(0, 0, -81),
        new THREE.Vector3(4, 0, -79),
        new THREE.Vector3(0, 0, -76),
      ],
      T: [
        new THREE.Vector3(-4, 0, 81),
        new THREE.Vector3(0, 0, 83),
        new THREE.Vector3(4, 0, 81),
        new THREE.Vector3(0, 0, 77),
      ],
      BR: [
        new THREE.Vector3(0, 0, -79),
        new THREE.Vector3(0, 0, 80),
        new THREE.Vector3(0, 0, 0),
        new THREE.Vector3(-80, 0, -132),
        new THREE.Vector3(-160, 0, -121),
        new THREE.Vector3(172, 0, -110),
        new THREE.Vector3(172, 0, 110),
        new THREE.Vector3(-90, 6.6, 186),
      ],
    };

    this.bombSites = [
      { id: 'A', label: 'Site A — Entrepôt', center: new THREE.Vector3(36, 0, -32), radius: 6.0 },
      { id: 'B', label: 'Site B — Entrepôt', center: new THREE.Vector3(-40, 0, 32), radius: 6.0 },
    ];

    this.poiNodes = [
      'center', 'site_a', 'site_b', 'plaza', 'terminal_in', 'hangar_in', 'runway_mid',
      'prom_c', 'bar_in', 'pier_end', 'hut1_in', 'peak', 't2_mid', 'outpost', 'north_gate',
      'ramp1_top', 'prom_e2',
    ];

    this.zones = [
      // Ville (centre)
      { name: 'Spawn CT', minX: -10, maxX: 10, minZ: -88, maxZ: -68 },
      { name: 'Spawn T', minX: -10, maxX: 10, minZ: 68, maxZ: 88 },
      { name: 'Site A', minX: 18, maxX: 54, minZ: -48, maxZ: -16 },
      { name: 'Site B', minX: -58, maxX: -22, minZ: 16, maxZ: 48 },
      { name: 'Café Le Sable', minX: 14, maxX: 38, minZ: 14, maxZ: 38 },
      { name: 'Résidence Est', minX: 48, maxX: 72, minZ: 16, maxZ: 44 },
      { name: 'Les Palmiers', minX: -52, maxX: -24, minZ: -46, maxZ: -16 },
      { name: 'Kiosque', minX: 60, maxX: 72, minZ: -46, maxZ: -34 },
      // Nouvelles zones
      { name: 'Bar Le Lagon', minX: -52, maxX: -32, minZ: -144, maxZ: -130 },
      { name: 'Cabane 1', minX: 52, maxX: 58, minZ: -140, maxZ: -134 },
      { name: 'Cabane 2', minX: 92, maxX: 98, minZ: -140, maxZ: -134 },
      { name: 'Terminal', minX: 98, maxX: 128, minZ: 10, maxZ: 42 },
      { name: 'Hangar', minX: 100, maxX: 134, minZ: -104, maxZ: -74 },
      { name: 'Plage', minX: -200, maxX: 200, minZ: -150, maxZ: -124 },
      { name: 'Promenade', minX: -200, maxX: 200, minZ: -124, maxZ: -114 },
      { name: 'Mer', minX: -200, maxX: 200, minZ: -200, maxZ: -150 },
      { name: 'Piste', minX: 160, maxX: 184, minZ: -118, maxZ: 118 },
      { name: 'Aéroport', minX: 95, maxX: 200, minZ: -122, maxZ: 122 },
      { name: 'Sommet', minX: -100, maxX: -45, minZ: 168, maxZ: 196 },
      { name: 'Plateau 2', minX: -120, maxX: -20, minZ: 146, maxZ: 196 },
      { name: 'Collines', minX: -150, maxX: 40, minZ: 104, maxZ: 200 },
      { name: 'Avant-poste Ouest', minX: -190, maxX: -130, minZ: -40, maxZ: 30 },
      // Rues de la ville
      { name: 'Rue Centrale', minX: -10, maxX: 10, minZ: -88, maxZ: 88 },
      { name: 'Rue du Marché', minX: -80, maxX: 80, minZ: -10, maxZ: 10 },
      { name: 'Place Est', minX: 38, maxX: 80, minZ: 44, maxZ: 88 },
      { name: 'Place Ouest', minX: -80, maxX: -10, minZ: 48, maxZ: 88 },
      { name: 'Parking Sud-Est', minX: 54, maxX: 80, minZ: -88, maxZ: -10 },
      { name: 'Marché Sud-Ouest', minX: -80, maxX: -10, minZ: -88, maxZ: -46 },
      { name: 'Désert', minX: -200, maxX: 200, minZ: -200, maxZ: 200 },
    ];

    this._initMaterials();
    this._buildSkyAndLighting();
    this._buildGroundAndStreets();
    this._buildBuildings();
    this._buildProps();
    this._buildBeachZone();
    this._buildAirportZone();
    this._buildHillsZone();
    this._buildOutskirts();
    this._buildDecals();
    this._bakeStatic();
    this._buildNavGraph();
    this.rebuildColliderGrid();
  }

  _cloneTex(tex, rx, ry) {
    const t = tex.clone();
    t.needsUpdate = true;
    t.wrapS = THREE.RepeatWrapping;
    t.wrapT = THREE.RepeatWrapping;
    t.repeat.set(rx, ry);
    return t;
  }

  _makeMat(key, rx = 1, ry = 1, opts = {}) {
    const tex = this.textures[key];
    const params = {
      roughness: opts.roughness ?? 0.88,
      metalness: opts.metalness ?? 0.05,
    };
    if (tex) {
      params.map = this._cloneTex(tex, rx, ry);
    } else {
      params.color = opts.fallback ?? 0xc4aa82;
    }
    const norKey = `${key}_normal`;
    if (this.textures[norKey]) {
      params.normalMap = this._cloneTex(this.textures[norKey], rx, ry);
      params.normalScale = new THREE.Vector2(opts.normalScale ?? 0.75, opts.normalScale ?? 0.75);
    }
    if (opts.tint) {
      params.color = opts.tint;
    }
    return new THREE.MeshStandardMaterial(params);
  }

  _cachedMat(key, rx, ry, opts = {}) {
    const ck = `${key}|${rx}|${ry}|${opts.roughness ?? ''}|${opts.metalness ?? ''}|${opts.tint ?? ''}|${opts.normalScale ?? ''}`;
    let m = this._matCacheMap.get(ck);
    if (!m) {
      m = this._makeMat(key, rx, ry, opts);
      this._matCacheMap.set(ck, m);
    }
    return m;
  }

  _initMaterials() {
    this.matCache = {
      crate: this._makeMat('crate_wood', 1, 1, { roughness: 0.84, fallback: 0x9c7244 }),
      crateDark: this._makeMat('crate_wood', 1, 1, { roughness: 0.88, tint: 0xbda282, fallback: 0x735232 }),
      metal: this._makeMat('metal_plate', 1, 1, { roughness: 0.55, metalness: 0.18, tint: 0x9aa3ab, fallback: 0x7d868e }),
      metalDark: new THREE.MeshStandardMaterial({ color: 0x454b52, roughness: 0.55, metalness: 0.35 }),
      trim: new THREE.MeshStandardMaterial({ color: 0x8f8270, roughness: 0.9 }),
      beam: new THREE.MeshStandardMaterial({ color: 0x5c422a, roughness: 0.9 }),
      barrelRed: new THREE.MeshStandardMaterial({ color: 0x9e3226, roughness: 0.52, metalness: 0.45 }),
      barrelBlue: new THREE.MeshStandardMaterial({ color: 0x2f5a78, roughness: 0.55, metalness: 0.4 }),
      barrelGreen: new THREE.MeshStandardMaterial({ color: 0x3b5a33, roughness: 0.6, metalness: 0.3 }),
      // Voirie & extérieur
      asphalt: this._makeMat('floor_sand', 22, 2, { roughness: 0.95, tint: 0x8a8e97, fallback: 0x777b82 }),
      sidewalk: this._makeMat('floor_concrete', 10, 1, { roughness: 0.92, tint: 0xc2bbac, fallback: 0xc2bbac }),
      roof: this._makeMat('floor_concrete', 5, 5, { roughness: 0.95, tint: 0x968c80, fallback: 0x968c80 }),
      ceiling: new THREE.MeshStandardMaterial({ color: 0xd8d0c0, roughness: 0.95, emissive: 0x3d382f }),
      floorInterior: this._makeMat('floor_sand', 4, 4, { roughness: 0.86, tint: 0xc9c1b2, fallback: 0xc9c1b2 }),
      curb: new THREE.MeshStandardMaterial({ color: 0x9a958a, roughness: 0.9 }),
      sandbag: new THREE.MeshStandardMaterial({ color: 0xb8a67e, roughness: 0.95 }),
      // Détails urbains
      carRed: new THREE.MeshStandardMaterial({ color: 0x9c2f2a, roughness: 0.45, metalness: 0.35 }),
      carBlue: new THREE.MeshStandardMaterial({ color: 0x2f5878, roughness: 0.45, metalness: 0.35 }),
      carWhite: new THREE.MeshStandardMaterial({ color: 0xd6d3c8, roughness: 0.5, metalness: 0.25 }),
      carGrey: new THREE.MeshStandardMaterial({ color: 0x6b7178, roughness: 0.45, metalness: 0.4 }),
      carRust: new THREE.MeshStandardMaterial({ color: 0x8a5a3a, roughness: 0.75, metalness: 0.2 }),
      carGreen: new THREE.MeshStandardMaterial({ color: 0x3f5a45, roughness: 0.5, metalness: 0.3 }),
      carGlass: new THREE.MeshStandardMaterial({ color: 0x1b242c, roughness: 0.15, metalness: 0.5 }),
      tire: new THREE.MeshStandardMaterial({ color: 0x15171a, roughness: 0.95, metalness: 0.05 }),
      containerBlue: this._makeMat('metal_plate', 4, 1, { roughness: 0.62, metalness: 0.12, tint: 0x4f86ab, fallback: 0x4f86ab }),
      containerRed: this._makeMat('metal_plate', 4, 1, { roughness: 0.64, metalness: 0.12, tint: 0xa84b3d, fallback: 0xa84b3d }),
      containerGreen: this._makeMat('metal_plate', 4, 1, { roughness: 0.64, metalness: 0.12, tint: 0x4f7d55, fallback: 0x4f7d55 }),
      containerRust: this._makeMat('metal_plate', 4, 1, { roughness: 0.8, metalness: 0.1, tint: 0x946b47, fallback: 0x946b47 }),
      dumpster: this._makeMat('metal_plate', 2, 1, { roughness: 0.72, metalness: 0.12, tint: 0x466a55, fallback: 0x466a55 }),
      lampPole: new THREE.MeshStandardMaterial({ color: 0x3a4046, roughness: 0.5, metalness: 0.6 }),
      lampGlow: new THREE.MeshBasicMaterial({ color: 0xfff0c4 }),
      markWhite: new THREE.MeshBasicMaterial({ color: 0xd9d6c8 }),
      markYellow: new THREE.MeshBasicMaterial({ color: 0xc9b56a }),
      woodDark: new THREE.MeshStandardMaterial({ color: 0x5a4128, roughness: 0.9 }),
      leaf: new THREE.MeshStandardMaterial({ color: 0x4f7a3f, roughness: 0.9 }),
      awningRed: new THREE.MeshStandardMaterial({ color: 0xa34a3a, roughness: 0.85 }),
      awningBlue: new THREE.MeshStandardMaterial({ color: 0x355f7a, roughness: 0.85 }),
      awningOchre: new THREE.MeshStandardMaterial({ color: 0xb0853c, roughness: 0.85 }),
      towerRoof: new THREE.MeshStandardMaterial({ color: 0x5d6b66, roughness: 0.8 }),
      // Nouveaux matériaux (grande carte)
      water: new THREE.MeshStandardMaterial({ color: 0x2f7392, roughness: 0.18, metalness: 0.25, transparent: true, opacity: 0.86 }),
      waterDeep: new THREE.MeshStandardMaterial({ color: 0x1f5875, roughness: 0.2, metalness: 0.2, transparent: true, opacity: 0.92 }),
      foam: new THREE.MeshBasicMaterial({ color: 0xdceff2, transparent: true, opacity: 0.62 }),
      wetSand: new THREE.MeshStandardMaterial({ color: 0x9c8a68, roughness: 0.55 }),
      deckWood: this._makeMat('crate_wood', 4, 1, { roughness: 0.85, tint: 0xc9a97a, fallback: 0x9a7a4e }),
      deckWoodDark: this._makeMat('crate_wood', 2, 1, { roughness: 0.9, tint: 0x8a6f4c, fallback: 0x6f5638 }),
      rock: this._makeMat('wall_sandstone', 2, 1, { roughness: 0.95, tint: 0x9a8a78 }),
      hillTop: this._makeMat('floor_sand', 6, 6, { roughness: 0.96, tint: 0xb9a482 }),
      cliff: this._makeMat('wall_sandstone', 4, 2, { roughness: 0.95, tint: 0xb09a78 }),
      planeBody: new THREE.MeshStandardMaterial({ color: 0xd9dde0, roughness: 0.4, metalness: 0.35 }),
      planeStripe: new THREE.MeshStandardMaterial({ color: 0xb23a32, roughness: 0.5, metalness: 0.2 }),
      planeDark: new THREE.MeshStandardMaterial({ color: 0x20262c, roughness: 0.5, metalness: 0.4 }),
      runwayMark: new THREE.MeshBasicMaterial({ color: 0xe8e6dc }),
    };
  }

  _buildSkyAndLighting() {
    const skyGeo = new THREE.SphereGeometry(420, 32, 16);
    const skyMat = new THREE.MeshBasicMaterial({
      map: createSkyTexture(),
      side: THREE.BackSide,
      fog: false,
    });
    const sky = new THREE.Mesh(skyGeo, skyMat);
    this.scene.add(sky);

    this.scene.fog = new THREE.FogExp2(0xdcc8a4, 0.0019);

    const hemi = new THREE.HemisphereLight(0xcce4ff, 0xa88a62, 0.88);
    this.scene.add(hemi);
    // Ambiance douce pour les intérieurs (les toits bloquent le soleil)
    const ambient = new THREE.AmbientLight(0xfff1dc, 0.52);
    this.scene.add(ambient);

    const sun = new THREE.DirectionalLight(0xfff0d0, 1.55);
    sun.position.set(48, 70, 32);
    sun.castShadow = true;
    sun.shadow.mapSize.set(1024, 1024);
    sun.shadow.camera.near = 10;
    sun.shadow.camera.far = 220;
    const d = 62;
    sun.shadow.camera.left = -d;
    sun.shadow.camera.right = d;
    sun.shadow.camera.top = d;
    sun.shadow.camera.bottom = -d;
    sun.shadow.bias = -0.0005;
    this.scene.add(sun);
    this.scene.add(sun.target);
    this.sun = sun;
    this._shadowFocus = { x: NaN, z: NaN };

    const fill = new THREE.DirectionalLight(0x9bc2ea, 0.35);
    fill.position.set(-40, 28, -32);
    this.scene.add(fill);
  }

  // Recentre la zone d'ombre autour du joueur (grande carte)
  // Retourne true si la zone a bougé (pour ne régénérer la shadow map que dans ce cas).
  updateShadowFocus(pos) {
    if (!this.sun || !pos) return false;
    if (Math.hypot(pos.x - this._shadowFocus.x, pos.z - this._shadowFocus.z) < 2.5) return false;
    const sx = Math.round(pos.x);
    const sz = Math.round(pos.z);
    this._shadowFocus.x = sx;
    this._shadowFocus.z = sz;
    this.sun.target.position.set(sx, 0, sz);
    this.sun.position.set(sx + 48, 70, sz + 32);
    this.sun.target.updateMatrixWorld();
    return true;
  }

  // -------------------------------------------------------------------------
  // Briques de base
  // -------------------------------------------------------------------------

  // -------------------------------------------------------------------------
  // Modèles GLB CC0 (Kenney / Quaternius via shooter-asset-library)
  // -------------------------------------------------------------------------

  _addPropModel(key, x, y, z, opts = {}) {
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
  }

  // Arbre / palmier isolé avec petit collider de tronc
  _addTree(x, z, key = 'palm', targetH = 4.4, baseY = 0) {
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
  }

  _addCactus(x, z, baseY = 0) {
    const w = this._addPropModel('cactus', x, baseY, z, {
      targetH: 1.7, rotY: (x * 0.23 + z * 0.41) % (Math.PI * 2), surface: 'wood',
    });
    if (w) {
      this.colliders.push({
        minX: x - 0.3, maxX: x + 0.3, minY: baseY, maxY: baseY + 1.6,
        minZ: z - 0.3, maxZ: z + 0.3, tag: 'cactus', isCrate: false,
      });
    }
  }

  _addBench(x, z, rotY = 0, baseY = 0) {
    if (!this.models || !this.models.bench) return;
    this._addPropModel('bench', x, baseY, z, { targetH: 0.95, rotY, surface: 'wood' });
    this.colliders.push({
      minX: x - 0.9, maxX: x + 0.9, minY: baseY, maxY: baseY + 0.95,
      minZ: z - 0.35, maxZ: z + 0.35, tag: 'bench', isCrate: false,
    });
  }

  // Accessoire GLB générique avec collider ajusté à son empreinte au sol
  _addProp(key, x, z, opts = {}) {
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
  }

  _addModelCar(key, x, z, alongX = false, baseY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY: alongX ? Math.PI / 2 : 0, targetH: 1.55, tag: 'car', surface: 'metal',
    });
  }

  _addModelBoat(key, x, z, rotY = 0, targetLen = 4.6) {
    return this._addProp(key, x, z, {
      baseY: 0.02, rotY, targetLen, tag: 'boat', surface: 'wood',
    });
  }

  // Petits végétaux / cailloux Quaternius (décor sans collision ni raycast)
  _addGrass(key, x, z, h = 0.75, baseY = 0, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetH: h, collide: false, shootable: false, castShadow: false,
    });
  }

  _addPlant(x, z, baseY = 0, h = 0.75, rotY = 0) {
    return this._addProp('q_plant_1', x, z, {
      baseY, rotY, targetH: h, collide: false, shootable: false, castShadow: false,
    });
  }

  _addPebbles(key, x, z, baseY = 0, len = 1.6, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetLen: len, collide: false, shootable: false, castShadow: false,
    });
  }

  _addQuatBush(key, x, z, baseY = 0, h = 1.2, rotY = 0) {
    return this._addProp(key, x, z, {
      baseY, rotY, targetH: h, collide: false, surface: 'wood',
    });
  }

  // Lampadaire Toon Shooter : collider limité au mât (le bras passe au-dessus)
  _addToonLamp(x, z, rotY = 0, baseY = 0) {
    const w = this._addProp('toon_streetlight', x, z, {
      baseY, rotY, collide: false, surface: 'metal',
    });
    if (!w) return null;
    this.colliders.push({
      minX: x - 0.22, maxX: x + 0.22, minY: baseY, maxY: baseY + 3.2,
      minZ: z - 0.22, maxZ: z + 0.22, tag: 'lamp', isCrate: false,
    });
    return w;
  }

  _addBox(x, y, z, w, h, d, matKey, opts = {}) {
    let mat;
    if (matKey === 'wallPlaster' || matKey === 'wallSandstone' || matKey === 'wallAccent') {
      const tile = matKey === 'wallSandstone' ? 3.2 : 4.2;
      const rx = Math.max(1, Math.round(Math.max(w, d) / tile));
      const ry = Math.max(1, Math.round(h / tile));
      const baseKey = matKey === 'wallPlaster' ? 'wall_plaster' : matKey === 'wallSandstone' ? 'wall_sandstone' : 'wall_accent';
      mat = this._cachedMat(baseKey, rx, ry, { roughness: 0.9, normalScale: 0.65 });
    } else if (matKey === 'floorConcrete') {
      mat = this._cachedMat('floor_concrete', Math.max(1, Math.round(w / 4)), Math.max(1, Math.round(d / 4)), { roughness: 0.9 });
    } else if (matKey === 'door') {
      mat = this._cachedMat('door_metal', Math.max(1, Math.round(Math.max(w, d) / 2.2)), Math.max(1, Math.round(h / 2.8)), { roughness: 0.62, metalness: 0.45, normalScale: 0.85 });
    } else {
      mat = this.matCache[matKey] || this.matCache.metal;
    }

    const mesh = new THREE.Mesh(this._unitBox, mat);
    mesh.scale.set(w, h, d);
    mesh.position.set(x, y + h * 0.5, z);
    mesh.castShadow = opts.castShadow ?? true;
    mesh.receiveShadow = true;
    mesh.userData.surface = opts.surface || (matKey === 'crate' || matKey === 'crateDark' ? 'wood' : (matKey === 'door' || matKey === 'metal' || matKey === 'metalDark' || matKey === 'lampPole' ? 'metal' : 'stone'));
    this.group.add(mesh);

    if (opts.shootable !== false) {
      this.shootMeshes.push(mesh);
    }

    if (opts.collide !== false) {
      const box = {
        minX: x - w * 0.5,
        maxX: x + w * 0.5,
        minY: y,
        maxY: y + h,
        minZ: z - d * 0.5,
        maxZ: z + d * 0.5,
        tag: opts.tag || matKey,
        isCrate: matKey === 'crate' || matKey === 'crateDark',
      };
      this.colliders.push(box);

      if (opts.radar !== false && y < 2.2) {
        this.radarWalls.push({
          x: box.minX,
          z: box.minZ,
          w,
          d,
          kind: box.isCrate ? 'crate' : matKey === 'door' ? 'door' : 'wall',
        });
      }
    }
    return mesh;
  }

  // Mur le long de X (centré en z), avec ouvertures de portes / fenêtres
  _addWallX(z, xCenter, length, height, thickness, matKey, openings = [], opts = {}) {
    const x0 = xCenter - length / 2;
    const x1 = xCenter + length / 2;
    const ops = [...openings].sort((a, b) => a.at - b.at);
    let cursor = x0;
    for (const op of ops) {
      const a = Math.max(x0, op.at - op.width / 2);
      const b = Math.min(x1, op.at + op.width / 2);
      if (a > cursor + 0.04) {
        this._addBox((cursor + a) / 2, 0, z, a - cursor, height, thickness, matKey, opts);
      }
      const bottom = op.bottom ?? 0;
      const top = op.top ?? height;
      if (bottom > 0.04) {
        this._addBox(op.at, 0, z, b - a, bottom, thickness, matKey, opts);
        // Appui de fenêtre décoratif
        if (bottom > 0.3) {
          this._addBox(op.at, bottom - 0.07, z, b - a + 0.26, 0.1, thickness + 0.18, 'trim', { collide: false, shootable: false, radar: false, castShadow: false });
        }
      }
      if (top < height - 0.04) {
        this._addBox(op.at, top, z, b - a, height - top, thickness, matKey, opts);
      }
      cursor = b;
    }
    if (cursor < x1 - 0.04) {
      this._addBox((cursor + x1) / 2, 0, z, x1 - cursor, height, thickness, matKey, opts);
    }
  }

  // Mur le long de Z (centré en x), avec ouvertures de portes / fenêtres
  _addWallZ(x, zCenter, length, height, thickness, matKey, openings = [], opts = {}) {
    const z0 = zCenter - length / 2;
    const z1 = zCenter + length / 2;
    const ops = [...openings].sort((a, b) => a.at - b.at);
    let cursor = z0;
    for (const op of ops) {
      const a = Math.max(z0, op.at - op.width / 2);
      const b = Math.min(z1, op.at + op.width / 2);
      if (a > cursor + 0.04) {
        this._addBox(x, 0, (cursor + a) / 2, thickness, height, a - cursor, matKey, opts);
      }
      const bottom = op.bottom ?? 0;
      const top = op.top ?? height;
      if (bottom > 0.04) {
        this._addBox(x, 0, op.at, thickness, bottom, b - a, matKey, opts);
        if (bottom > 0.3) {
          this._addBox(x, bottom - 0.07, op.at, thickness + 0.18, 0.1, b - a + 0.26, 'trim', { collide: false, shootable: false, radar: false, castShadow: false });
        }
      }
      if (top < height - 0.04) {
        this._addBox(x, top, op.at, thickness, height - top, b - a, matKey, opts);
      }
      cursor = b;
    }
    if (cursor < z1 - 0.04) {
      this._addBox(x, 0, (cursor + z1) / 2, thickness, height, z1 - cursor, matKey, opts);
    }
  }

  // Coque de bâtiment : 4 murs avec ouvertures + dalle intérieure + toit + acrotère
  _roomShell(cx, cz, w, d, h, matKey, openings = {}, opts = {}) {
    const t = opts.thickness ?? 0.35;
    const x0 = cx - w / 2;
    const x1 = cx + w / 2;
    const z0 = cz - d / 2;
    const z1 = cz + d / 2;
    const wallOpts = { tag: opts.tag || 'wall' };
    this._addWallX(z0, cx, w, h, t, matKey, openings.s || [], wallOpts);
    this._addWallX(z1, cx, w, h, t, matKey, openings.n || [], wallOpts);
    this._addWallZ(x0, cz, d, h, t, matKey, openings.w || [], wallOpts);
    this._addWallZ(x1, cz, d, h, t, matKey, openings.e || [], wallOpts);

    // Dalle de sol intérieure + plafond clair
    if (opts.floor !== false) {
      this._addBox(cx, 0.03, cz, w - t, 0.05, d - t, 'floorInterior', { collide: false, castShadow: false, radar: false });
    }
    if (opts.ceiling !== false) {
      this._addBox(cx, h - 0.07, cz, w - t, 0.06, d - t, 'ceiling', { collide: false, shootable: false, radar: false, castShadow: false });
    }

    // Bandes décoratives de façade (corniche + plinthe)
    const vis = { collide: false, shootable: false, radar: false, castShadow: false };
    const fw = 0.12;
    const fo = 0.09;
    this._addBox(cx, h - 0.3, z0 - fo, w + 0.3, 0.3, fw, 'trim', vis);
    this._addBox(cx, h - 0.3, z1 + fo, w + 0.3, 0.3, fw, 'trim', vis);
    this._addBox(x0 - fo, h - 0.3, cz, fw, 0.3, d + 0.3, 'trim', vis);
    this._addBox(x1 + fo, h - 0.3, cz, fw, 0.3, d + 0.3, 'trim', vis);
    this._addBox(cx, 0, z0 - fo * 0.7, w + 0.26, 0.35, 0.1, 'roof', vis);
    this._addBox(cx, 0, z1 + fo * 0.7, w + 0.26, 0.35, 0.1, 'roof', vis);
    this._addBox(x0 - fo * 0.7, 0, cz, 0.1, 0.35, d + 0.26, 'roof', vis);
    this._addBox(x1 + fo * 0.7, 0, cz, 0.1, 0.35, d + 0.26, 'roof', vis);

    // Toit + acrotère
    if (opts.roof !== false) {
      const roofMat = opts.roofMat || 'roof';
      this._addBox(cx, h, cz, w + 0.5, 0.3, d + 0.5, roofMat, { tag: 'roof' });
      const py = h + 0.3;
      const ph = 0.42;
      const pt = 0.3;
      const oh = 0.25;
      this._addBox(cx, py, z0 - oh + pt / 2, w + 0.5, ph, pt, roofMat, { radar: false });
      this._addBox(cx, py, z1 + oh - pt / 2, w + 0.5, ph, pt, roofMat, { radar: false });
      this._addBox(x0 - oh + pt / 2, py, cz, pt, ph, d + 0.5, roofMat, { radar: false });
      this._addBox(x1 + oh - pt / 2, py, cz, pt, ph, d + 0.5, roofMat, { radar: false });
    }
    return { x0, x1, z0, z1 };
  }

  _addSign(text, x, y, z, rotY, bg, fg, border, scale = 1) {
    const tex = createDecalTexture(text, bg, fg, border);
    const mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(3.4 * scale, 1.7 * scale),
      new THREE.MeshBasicMaterial({ map: tex, side: THREE.DoubleSide })
    );
    mesh.position.set(x, y, z);
    mesh.rotation.y = rotY;
    this.group.add(mesh);
    return mesh;
  }

  _addCeilingLamp(x, z, y) {
    this._addBox(x, y, z, 0.55, 0.08, 0.55, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
  }

  _addBarrel(x, z, colorKey = 'barrelRed') {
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
  }

  _addLamp(x, z, armDx, armDz) {
    this._addBox(x, 0, z, 0.16, 4.4, 0.16, 'lampPole', { tag: 'lamp', radar: false });
    if (armDx !== 0) {
      this._addBox(x + armDx * 0.7, 4.26, z, 1.4, 0.1, 0.1, 'lampPole', { collide: false, shootable: false, radar: false });
      this._addBox(x + armDx * 1.35, 4.12, z, 0.45, 0.14, 0.28, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
    } else {
      this._addBox(x, 4.26, z + armDz * 0.7, 0.1, 0.1, 1.4, 'lampPole', { collide: false, shootable: false, radar: false });
      this._addBox(x, 4.12, z + armDz * 1.35, 0.28, 0.14, 0.45, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
    }
  }

  _addMark(x, z, w, d, matKey = 'markWhite') {
    this._addBox(x, 0.034, z, w, 0.006, d, matKey, { collide: false, shootable: false, radar: false, castShadow: false });
  }

  _addCar(x, z, alongX, paintKey = 'carRed') {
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
  }

  _addContainer(x, z, alongX, matKey) {
    if (!alongX) {
      this._addBox(x, 0, z, 2.5, 2.6, 6.0, matKey, { tag: 'container', radar: false });
      this._addBox(x, 2.6, z, 2.5, 0.08, 6.0, 'metalDark', { collide: false, shootable: false, radar: false, castShadow: false });
    } else {
      this._addBox(x, 0, z, 6.0, 2.6, 2.5, matKey, { tag: 'container', radar: false });
      this._addBox(x, 2.6, z, 6.0, 0.08, 2.5, 'metalDark', { collide: false, shootable: false, radar: false, castShadow: false });
    }
  }

  _addStall(x, z, alongX, awningKey = 'awningRed') {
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
  }

  _addSandbags(x, z, length, alongX = true) {
    const w = alongX ? length : 0.55;
    const d = alongX ? 0.55 : length;
    this._addBox(x, 0, z, w, 0.34, d, 'sandbag', { tag: 'sandbag', radar: false });
    this._addBox(x, 0.34, z, w * 0.9, 0.28, Math.max(0.35, d * 0.82), 'sandbag', { tag: 'sandbag', radar: false });
  }

  _addDumpster(x, z, alongX = false) {
    const w = alongX ? 2.2 : 1.4;
    const d = alongX ? 1.4 : 2.2;
    this._addBox(x, 0, z, w, 1.15, d, 'dumpster', { tag: 'dumpster', radar: false });
    this._addBox(x, 1.15, z, w + 0.08, 0.1, d + 0.08, 'metalDark', { collide: false, shootable: false, radar: false });
  }

  _addPlanter(x, z) {
    this._addBox(x, 0, z, 1.0, 0.55, 1.0, 'curb', { tag: 'planter', radar: false });
    this._addBox(x, 0.55, z, 0.16, 2.1, 0.16, 'woodDark', { collide: false, shootable: false, radar: false });
    // Palmes stylisées
    this._addBox(x, 2.55, z, 2.0, 0.07, 0.34, 'leaf', { collide: false, shootable: false, radar: false });
    this._addBox(x, 2.55, z, 0.34, 0.07, 2.0, 'leaf', { collide: false, shootable: false, radar: false });
    this._addBox(x, 2.66, z, 1.3, 0.06, 1.3, 'leaf', { collide: false, shootable: false, radar: false });
  }

  _addTower(x, z) {
    this._addBox(x, 0, z, 3.2, 3.2, 3.2, 'wallSandstone', { tag: 'tower' });
    this._addBox(x, 3.2, z, 2.4, 4.6, 2.4, 'wallPlaster', { radar: false });
    this._addBox(x, 7.8, z, 3.0, 0.3, 3.0, 'trim', { collide: false, radar: false });
    const roof = new THREE.Mesh(new THREE.ConeGeometry(2.1, 2.2, 4), this.matCache.towerRoof);
    roof.position.set(x, 9.2, z);
    roof.rotation.y = Math.PI / 4;
    roof.castShadow = true;
    this.group.add(roof);
  }

  _addWaterTower(x, z) {
    this._addBox(x, 0, z, 2.4, 3.4, 2.4, 'metal', { tag: 'watertower', radar: false });
    const tank = new THREE.Mesh(new THREE.CylinderGeometry(2.1, 2.1, 2.5, 16), this.matCache.containerBlue);
    tank.position.set(x, 4.65, z);
    tank.castShadow = true;
    this.group.add(tank);
    const top = new THREE.Mesh(new THREE.ConeGeometry(2.2, 1.1, 16), this.matCache.metalDark);
    top.position.set(x, 6.45, z);
    top.castShadow = true;
    this.group.add(top);
  }

  // -------------------------------------------------------------------------
  // Sol, rues, trottoirs, marquages
  // -------------------------------------------------------------------------

  _buildGroundAndStreets() {
    // Sol désertique (couvre toute la carte 400 x 400 m)
    const groundGeo = new THREE.PlaneGeometry(460, 460);
    groundGeo.rotateX(-Math.PI / 2);
    const ground = new THREE.Mesh(groundGeo, this._cachedMat('floor_sand', 42, 42, { roughness: 0.95 }));
    ground.receiveShadow = true;
    ground.userData.surface = 'sand';
    this.group.add(ground);
    this.shootMeshes.push(ground);

    // Enceinte extérieure de la région (400 x 400 m)
    const outerH = 6.0;
    this._addBox(-201, 0, 0, 2, outerH, 404, 'wallSandstone', { radar: false });
    this._addBox(201, 0, 0, 2, outerH, 404, 'wallSandstone', { radar: false });
    this._addBox(0, 0, -201, 404, outerH, 2, 'wallSandstone', { radar: false });
    this._addBox(0, 0, 201, 404, outerH, 2, 'wallSandstone', { radar: false });

    // Enceinte de la vieille ville avec 4 portes (une par rue principale)
    const wallH = 5.2;
    this._addBox(-81, 0, -49.5, 2, wallH, 83, 'wallSandstone', { radar: false });
    this._addBox(-81, 0, 49.5, 2, wallH, 83, 'wallSandstone', { radar: false });
    this._addBox(81, 0, -49.5, 2, wallH, 83, 'wallSandstone', { radar: false });
    this._addBox(81, 0, 49.5, 2, wallH, 83, 'wallSandstone', { radar: false });
    this._addBox(-45, 0, -89, 74, wallH, 2, 'wallSandstone', { radar: false });
    this._addBox(45, 0, -89, 74, wallH, 2, 'wallSandstone', { radar: false });
    this._addBox(-45, 0, 89, 74, wallH, 2, 'wallSandstone', { radar: false });
    this._addBox(45, 0, 89, 74, wallH, 2, 'wallSandstone', { radar: false });

    // Asphalte : Rue du Marché (E-O) + Rue Centrale (N-S, coupée à l'intersection)
    this._addBox(0, 0.01, 0, 160, 0.02, 16, 'asphalt', { collide: false, castShadow: false, radar: false });
    this._addBox(0, 0.01, -48, 16, 0.02, 80, 'asphalt', { collide: false, castShadow: false, radar: false });
    this._addBox(0, 0.01, 48, 16, 0.02, 80, 'asphalt', { collide: false, castShadow: false, radar: false });

    // Routes d'accès vers les nouvelles zones
    // Nord : porte de la vieille ville -> pied des collines
    this._addBox(0, 0.01, 98, 16, 0.02, 20, 'asphalt', { collide: false, castShadow: false, radar: false });
    // Sud : porte de la vieille ville -> promenade de la plage
    this._addBox(0, 0.01, -101, 16, 0.02, 26, 'asphalt', { collide: false, castShadow: false, radar: false });
    // Est : porte -> entrée de l'aéroport
    this._addBox(87.5, 0.01, 0, 15, 0.02, 16, 'asphalt', { collide: false, castShadow: false, radar: false });
    // Ouest : porte -> avant-poste
    this._addBox(-120, 0.01, 0, 80, 0.02, 16, 'asphalt', { collide: false, castShadow: false, radar: false });
    // Promenade de la plage (E-O) sur toute la largeur
    this._addBox(0, 0.01, -119, 380, 0.02, 10, 'asphalt', { collide: false, castShadow: false, radar: false });
    // Axe avant-poste ouest -> promenade
    this._addBox(-156, 0.01, -59.5, 8, 0.02, 119, 'asphalt', { collide: false, castShadow: false, radar: false });

    // Trottoirs (visuels, non bloquants)
    const swOpts = { collide: false, castShadow: false, radar: false };
    for (const sx of [-1, 1]) {
      this._addBox(sx * 9, 0.02, -48, 2.0, 0.07, 80, 'sidewalk', swOpts);
      this._addBox(sx * 9, 0.02, 48, 2.0, 0.07, 80, 'sidewalk', swOpts);
      this._addBox(sx * 45, 0.02, 9, 70, 0.07, 2.0, 'sidewalk', swOpts);
      this._addBox(sx * 45, 0.02, -9, 70, 0.07, 2.0, 'sidewalk', swOpts);
    }

    // Lignes centrales discontinues
    for (let z = -84; z <= 84; z += 6) {
      if (Math.abs(z) < 14) continue;
      this._addMark(0, z, 0.16, 2.4, 'markYellow');
    }
    for (let x = -78; x <= 78; x += 6) {
      if (Math.abs(x) < 14) continue;
      this._addMark(x, 0, 2.4, 0.16, 'markYellow');
    }

    // Passages piétons autour de l'intersection
    for (const zc of [-11.5, 11.5]) {
      for (const x of [-5, -3, -1, 1, 3, 5]) this._addMark(x, zc, 0.9, 2.6, 'markWhite');
    }
    for (const xc of [-11.5, 11.5]) {
      for (const z of [-5, -3, -1, 1, 3, 5]) this._addMark(xc, z, 2.6, 0.9, 'markWhite');
    }
    // Marquages des routes extérieures
    for (let z = -108; z <= -94; z += 6) this._addMark(0, z, 0.16, 2.4, 'markYellow');
    for (let z = 92; z <= 104; z += 6) this._addMark(0, z, 0.16, 2.4, 'markYellow');
    for (let x = 84; x <= 92; x += 6) this._addMark(x, 0, 2.4, 0.16, 'markYellow');
    for (let x = -156; x <= -84; x += 8) this._addMark(x, 0, 2.4, 0.16, 'markYellow');
    for (let x = -186; x <= 186; x += 12) {
      if (Math.abs(x - 0) < 6) continue;
      this._addMark(x, -119, 3.0, 0.16, 'markYellow');
    }
  }

  // -------------------------------------------------------------------------
  // Helpers : rampes, rochers, avions, bateaux, parasols
  // -------------------------------------------------------------------------

  _addRamp(minX, maxX, minZ, maxZ, axis, h0, h1) {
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
  }

  _addParasol(x, z, colorKey = 'awningRed') {
    this._addBox(x, 0, z, 0.09, 2.15, 0.09, 'lampPole', { collide: false, shootable: false, radar: false, castShadow: false });
    const canopy = new THREE.Mesh(new THREE.ConeGeometry(1.5, 0.55, 8), this.matCache[colorKey]);
    canopy.position.set(x, 2.32, z);
    canopy.castShadow = true;
    this.group.add(canopy);
    this._addBox(x + 0.9, 0.01, z - 0.5, 0.85, 0.04, 1.9, colorKey, { collide: false, shootable: false, radar: false, castShadow: false });
  }

  _addAirplane(x, z) {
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
  }

  // -------------------------------------------------------------------------
  // Zone PLAGE (sud) : promenade, sable, mer, paillotes, bar, ponton
  // -------------------------------------------------------------------------

  _buildBeachZone() {
    // Mer (au-dessus du sol, eau peu profonde) + écume
    this._addBox(0, 0.04, -176, 424, 0.05, 52, 'water', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.035, -197, 424, 0.05, 22, 'waterDeep', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.088, -150.1, 400, 0.01, 1.4, 'foam', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.012, -151.4, 400, 0.02, 2.8, 'wetSand', { collide: false, castShadow: false, radar: false });

    // Trottoir nord de la promenade + lampadaires
    this._addBox(-105, 0.02, -112.8, 170, 0.07, 2.4, 'sidewalk', { collide: false, castShadow: false, radar: false });
    this._addBox(100, 0.02, -112.8, 180, 0.07, 2.4, 'sidewalk', { collide: false, castShadow: false, radar: false });
    for (const x of [-150, -115, -80, -45, -10, 25, 60, 85, 130, 165]) {
      this._addLamp(x, -125.6, 0, 1);
    }
    for (const x of [-130, -95, -60, -25, 10, 75, 110, 145]) {
      this._addLamp(x, -112.4, 0, -1);
    }

    // Véhicules le long de la promenade (côté nord, hors chaussée)
    this._addModelCar('car_sedan', -110, -111.0, true);
    this._addModelCar('car_van', 30, -111.0, true);
    this._addModelCar('car_taxi', 140, -111.0, true);

    // ===== BAR LE LAGON : x[-52,-32], z[-144,-130] =====
    this._roomShell(-42, -137, 20, 14, 3.5, 'wallAccent', {
      n: [door(-42, 2.2), win(-48, 1.6), win(-36, 1.6)],
      s: [win(-42, 2.0)],
      w: [win(-137, 1.8)],
      e: [win(-137, 1.8)],
    });
    this._addBox(-49, 0, -137, 1.2, 1.05, 5.0, 'woodDark', { radar: false });
    this._addBox(-46, 0, -140.5, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(-35.2, 0, -138, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(-34.4, 0, -142, 1.5, 1.2, 1.5, 'crate', { radar: false });
    this._addCeilingLamp(-45, -137, 3.3);
    this._addCeilingLamp(-36, -137, 3.3);
    this._addSign('BAR LE LAGON', -42, 2.95, -129.78, 0, 'rgba(20,55,90,0.92)', '#e6f4ff', '#e5a93c', 0.55);
    this._addBox(-42, 2.68, -129.5, 3.4, 0.12, 0.85, 'awningOchre', { collide: false, shootable: false, radar: false, castShadow: false });

    // ===== CABANES DE PLAGE (visitables) =====
    for (const [hx, matKey] of [[55, 'wallSandstone'], [95, 'wallPlaster']]) {
      this._roomShell(hx, -137, 6, 6, 3.0, matKey, {
        n: [door(hx, 1.7)],
        s: [win(hx, 1.4, 1.2, 2.1)],
        w: [],
        e: [],
      });
      this._addBox(hx + 1.9, 0, -138.6, 0.8, 0.5, 1.6, 'crateDark', { radar: false });
      this._addCeilingLamp(hx, -137, 2.8);
    }

    // ===== PONTON EN BOIS (plateforme basse praticable) =====
    this._addBox(0, 0, -146, 4.4, 0.26, 44, 'deckWood', { tag: 'pier', radar: false });
    this._addBox(0, 0, -166, 9.0, 0.26, 6.0, 'deckWood', { tag: 'pier', radar: false });
    for (let z = -127; z >= -169; z -= 6.5) {
      this._addBox(-2.1, -0.05, z, 0.2, 0.75, 0.2, 'deckWoodDark', { collide: false, shootable: false, radar: false });
      this._addBox(2.1, -0.05, z, 0.2, 0.75, 0.2, 'deckWoodDark', { collide: false, shootable: false, radar: false });
    }
    for (const sx of [-2.15, 2.15]) {
      this._addBox(sx, 0.86, -146, 0.08, 0.08, 41, 'deckWoodDark', { collide: false, shootable: false, radar: false });
    }

    // ===== PLAGE : parasols, bateaux, rochers, détails =====
    this._addParasol(-120, -138, 'awningRed');
    this._addParasol(-100, -141, 'awningOchre');
    this._addParasol(-18, -141, 'awningBlue');
    this._addParasol(8, -139, 'awningRed');
    this._addParasol(36, -137, 'awningOchre');
    this._addParasol(72, -141, 'awningBlue');
    this._addParasol(112, -138, 'awningRed');
    this._addParasol(150, -136, 'awningOchre');
    // Bateaux GLB (vitesse, barque, voilier) au large / près du ponton
    this._addModelBoat('boat_speed', 36, -157, 0.55, 4.8);
    this._addModelBoat('boat_row', -72, -156, Math.PI / 2, 3.2);
    this._addModelBoat('boat_sail', 94, -166, -0.35, 5.6);
    // Palmiers côtiers : bord de promenade + sable
    for (const tx of [-132, -96, -64, 46, 104, 152]) this._addTree(tx, -110.6, 'palm_tall', 5.2);
    for (const [tx, tz] of [[-128, -136], [-106, -144], [-74, -138], [-22, -137], [16, -138], [36, -140], [68, -144], [104, -137], [136, -142], [160, -138]]) {
      this._addTree(tx, tz, 'palm', 4.6);
    }
    // Végétation sèche et rochers Quaternius (Styled Nature MegaKit)
    for (const [cx, cz] of [[-146, -134], [-86, -146], [154, -148]]) this._addCactus(cx, cz);
    for (const [bx, bz, rh] of [[-124, -148, 0.5], [28, -146, 1.2], [84, -146, 2.0], [146, -145, 2.7], [48, -149, 0.8]]) {
      this._addQuatBush('q_bush_flowers', bx, bz, 0.05, 1.2, rh);
    }
    for (const [bx, bz, rh] of [[-64, -133, 0.3], [66, -133, 1.1], [116, -133, 2.2]]) {
      this._addQuatBush('q_bush_flowers', bx, bz, 0.05, 1.15, rh);
    }
    this._addProp('q_rock_1', -138, -143, { targetLen: 4.2, rotY: 0.5, baseY: 0.05, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', 14, -144, { targetLen: 3.2, rotY: -0.4, baseY: 0.05, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_3', 128, -146, { targetLen: 3.8, rotY: 1.0, baseY: 0.05, tag: 'rock', surface: 'stone' });
    for (const [px, pz, pl] of [[-133.5, -140, 1.8], [-141, -146.5, 1.4], [18, -141.5, 1.5], [124, -142, 1.7], [60, -147, 1.3]]) {
      this._addPebbles('q_pebble_1', px, pz, 0.05, pl, px * 0.3);
    }
    for (const [px, pz] of [[-88, -136], [-30, -147], [44, -147], [112, -133], [158, -144]]) {
      this._addPlant(px, pz, 0.05, 0.72 + ((px * 7) % 3) * 0.08, px * 0.2);
    }
    for (const [gx, gz, key, gh] of [
      [-124, -132, 'q_grass_dry_tall', 0.8], [-112, -148, 'q_grass_dry_short', 0.55], [-90, -132, 'q_grass_dry_short', 0.5],
      [-66, -142, 'q_grass_dry_tall', 0.75], [-52, -147, 'q_grass_dry_short', 0.55], [-34, -134, 'q_grass_dry_tall', 0.7],
      [-12, -144, 'q_grass_dry_short', 0.5], [24, -144, 'q_grass_dry_tall', 0.75], [40, -132, 'q_grass_dry_short', 0.55],
      [62, -147, 'q_grass_dry_tall', 0.8], [80, -135, 'q_grass_dry_short', 0.5], [116, -146, 'q_grass_dry_tall', 0.75],
      [142, -132, 'q_grass_dry_short', 0.55], [152, -146, 'q_grass_dry_tall', 0.8], [164, -130, 'q_grass_dry_short', 0.5],
    ]) {
      this._addGrass(key, gx, gz, gh, 0.05, gx * 0.17);
    }
    for (const [gx, gz, key, gh] of [
      [-56, -132, 'q_grass_green_tall', 0.65], [-36, -129.5, 'q_grass_green_short', 0.45], [-30, -135.5, 'q_grass_green_short', 0.4],
      [62, -133.5, 'q_grass_green_tall', 0.6], [88, -132.5, 'q_grass_green_short', 0.45], [100, -136, 'q_grass_green_tall', 0.6],
    ]) {
      this._addGrass(key, gx, gz, gh, 0.05, gx * 0.13);
    }
    // Mobilier de plage / terrasse
    this._addBench(-10, -129.5, 0);
    this._addBench(10, -129.5, 0);
    this._addBench(-70, -126.4, 0);
    this._addBench(72, -126.4, 0);
    this._addProp('trashcan', -60, -127.4, { targetH: 0.95, tag: 'trashcan' });
    this._addProp('trashcan', 66, -127.4, { targetH: 0.95, tag: 'trashcan' });
    this._addProp('toon_pallet', -29.4, -131.0, { targetLen: 1.7, rotY: 0.15, tag: 'pallet' });
    this._addProp('toon_crate', -29.4, -133.0, { targetH: 1.15, rotY: 0.3, tag: 'crate' });
    this._addProp('barrel', -56.6, -127.6, { targetH: 0.95, tag: 'barrel' });
    this._addProp('toon_crate', 90.6, -131.8, { targetH: 1.1, rotY: 0.4, tag: 'crate' });
    this._addProp('toon_barrel', 99.6, -133.0, { targetH: 1.05, rotY: 0.5, tag: 'barrel' });
    this._addProp('toon_box_2', -29.8, -135.8, { targetLen: 1.15, rotY: 0.3, tag: 'box' });
    this._addProp('toon_box_1', -76.2, -129.6, { targetLen: 1.0, rotY: 0.5, tag: 'box' });
    this._addProp('toon_box_2', -75.8, -131.3, { targetLen: 1.2, rotY: -0.2, tag: 'box' });
    this._addProp('toon_gastank', -34.2, -127.4, { targetH: 1.45, rotY: 0.2, tag: 'gastank' });
    for (const [cx, cz, ry] of [[-38.4, -128.6, 0.3], [-45.6, -128.6, 1.7], [-72.2, -130.4, 0.8]]) {
      this._addProp('toon_cone', cx, cz, { rotY: ry, collide: false, tag: 'cone' });
    }
    this._addBarrel(-24, -131, 'barrelBlue');
    this._addBarrel(-23.1, -131.2, 'barrelRed');
    this._addProp('toon_trash', -54.2, -127.2, { rotY: Math.PI / 2, tag: 'dumpster' });
    this._addStall(-80, -128.5, true, 'awningBlue');
    this._addStall(118, -127.8, true, 'awningOchre');
    this._addPlanter(-62, -128.2);
    this._addPlanter(100, -128.2);
    this._addProp('toon_sack_small', 24, -126.2, { targetLen: 2.5, rotY: 0, tag: 'sandbag' });
  }

  // -------------------------------------------------------------------------
  // Zone AÉROPORT (est) : piste, taxiway, terminal, hangar, tour, avions
  // -------------------------------------------------------------------------

  _buildAirportZone() {
    const fOpts = { radar: false };
    // Clôtures périphériques (hauteur 1.8) avec porte ouest (z[-8,8]) et porte sud (x[168,176])
    this._addWallZ(95, -61, 106, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallZ(95, 65, 114, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(122, 146.5, 103, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(-114, 131.5, 73, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(-114, 187, 22, 1.8, 0.4, 'wallPlaster', [], fOpts);

    // Chaussées : accès + parking + aire de trafic + taxiway + piste
    const flat = { collide: false, castShadow: false, radar: false };
    this._addBox(121.5, 0.012, 0, 53, 0.025, 16, 'asphalt', flat); // route d'accès x[95,148]
    this._addBox(113, 0.012, -40, 30, 0.025, 56, 'floorConcrete', flat); // parking sud du terminal
    this._addBox(136, 0.014, 0, 16, 0.03, 136, 'floorConcrete', flat); // aire de trafic x[128,144]
    this._addBox(143, 0.014, -90, 18, 0.03, 44, 'floorConcrete', flat); // parvis hangar x[134,152]
    this._addBox(148, 0.012, 0, 8, 0.025, 180, 'asphalt', flat); // taxiway x[144,152], z[-90,90]
    this._addBox(156, 0.012, 30, 8, 0.025, 10, 'asphalt', flat); // connecteur nord
    this._addBox(156, 0.012, -33, 8, 0.025, 10, 'asphalt', flat); // connecteur sud
    this._addBox(172, 0.012, 0, 24, 0.025, 236, 'asphalt', flat); // piste x[160,184], z[-118,118]

    // Marquages de piste
    this._addBox(160.8, 0.038, 0, 0.35, 0.008, 234, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(183.2, 0.038, 0, 0.35, 0.008, 234, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    for (let z = -98; z <= 98; z += 12) {
      this._addBox(172, 0.038, z, 0.55, 0.008, 5, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    }
    for (const zEnd of [-110, 110]) {
      for (let i = 0; i < 6; i++) {
        const bx = 163.5 + i * 3.4;
        this._addBox(bx, 0.038, zEnd, 1.5, 0.008, 7, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
      }
    }
    // Feux de piste (visuels)
    for (let z = -110; z <= 110; z += 20) {
      this._addBox(159.2, 0.05, z, 0.22, 0.16, 0.22, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
      this._addBox(184.8, 0.05, z, 0.22, 0.16, 0.22, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
    }
    // Manche à air
    this._addBox(157, 0, 14, 0.14, 3.6, 0.14, 'lampPole', { collide: false, shootable: false, radar: false });
    const sock = new THREE.Mesh(new THREE.ConeGeometry(0.42, 1.6, 8), this.matCache.awningRed);
    sock.rotation.z = Math.PI / 2;
    sock.position.set(157.8, 3.4, 14);
    this.group.add(sock);

    // ===== TERMINAL : x[98,128], z[10,42] =====
    this._roomShell(113, 26, 30, 32, 5.0, 'wallPlaster', {
      n: [win(106, 2.2), win(120, 2.2)],
      s: [door(120, 3.0), win(104, 2.0), win(112, 2.0), win(125, 1.6)],
      w: [door(26, 1.8), win(16, 1.8), win(36, 1.8)],
      e: [win(16, 1.8), win(36, 1.8)],
    });
    // Comptoirs d'enregistrement le long du mur nord
    this._addBox(114, 0, 38.6, 20, 1.1, 1.2, 'woodDark', { radar: false });
    this._addBox(102.5, 0, 20, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(102.5, 0, 33, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(125.5, 0, 14.5, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(125, 0, 39, 1.8, 1.5, 1.6, 'crate', { radar: false });
    this._addCeilingLamp(108, 20, 4.8);
    this._addCeilingLamp(120, 26, 4.8);
    this._addCeilingLamp(114, 36, 4.8);
    this._addBox(108, 5.3, 34, 1.2, 0.6, 1.0, 'metal', { radar: false });
    this._addSign('AÉROPORT', 113, 4.15, 9.78, Math.PI, 'rgba(20,55,90,0.92)', '#e6f4ff', '#5ca9e6', 0.8);
    this._addBox(120, 2.7, 9.45, 3.6, 0.12, 0.85, 'awningBlue', { collide: false, shootable: false, radar: false, castShadow: false });

    // ===== HANGAR : x[100,134], z[-104,-74] =====
    this._roomShell(117, -89, 34, 30, 5.4, 'wallSandstone', {
      n: [win(108, 2.4), win(126, 2.4)],
      s: [win(108, 2.4), win(126, 2.4)],
      w: [door(-80, 1.8)],
      e: [{ at: -89, width: 10.0, bottom: 0, top: 4.4 }],
    });
    this._addBox(106, 0, -79, 2.0, 1.6, 2.0, 'crate', { radar: false });
    this._addBox(106, 0, -98, 2.2, 1.8, 2.2, 'crateDark', { radar: false });
    this._addBox(128, 0, -78.5, 2.0, 1.5, 2.0, 'crate', { radar: false });
    this._addBox(128, 0, -99, 2.2, 1.9, 2.2, 'crateDark', { radar: false });
    this._addBox(118, 0, -75.3, 8.0, 1.7, 0.8, 'metal', { radar: false });
    this._addBarrel(102.5, -102, 'barrelRed');
    this._addBarrel(103.4, -101.6, 'barrelBlue');
    this._addCeilingLamp(112, -89, 5.2);
    this._addCeilingLamp(126, -89, 5.2);
    this._addBox(110, 5.7, -96, 1.4, 0.6, 1.2, 'metal', { radar: false });
    this._addSign('HANGAR', 134.24, 4.85, -89, Math.PI / 2, 'rgba(28,32,38,0.92)', '#e6f4ff', '#5ca9e6', 0.55);

    // ===== TOUR DE CONTRÔLE (136, 86) =====
    this._addBox(136, 0, 86, 6.0, 3.4, 6.0, 'wallPlaster', { tag: 'tower' });
    this._addBox(136, 3.4, 86, 3.4, 4.2, 3.4, 'wallSandstone', { radar: false });
    this._addBox(136, 7.6, 86, 5.2, 1.5, 5.2, 'metal', { radar: false });
    this._addBox(136, 8.05, 86, 5.32, 0.7, 5.32, 'carGlass', { collide: false, shootable: false, radar: false, castShadow: false });
    this._addBox(136, 9.1, 86, 5.8, 0.3, 5.8, 'roof', { radar: false });
    this._addBox(136, 9.4, 86, 0.16, 3.2, 0.16, 'lampPole', { collide: false, shootable: false, radar: false });
    this._addBox(136, 12.6, 86, 0.34, 0.24, 0.34, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });

    // Avions stationnés sur l'aire de trafic
    this._addAirplane(137, -36);
    this._addAirplane(137, 32);

    // Parking du terminal : voitures GLB
    this._addModelCar('car_suv', 104, -25, false);
    this._addModelCar('car_van', 118, -52, false);
    this._addModelCar('car_sedan', 99.6, -16, false);
    this._addModelCar('car_taxi', 107, -39, true);
    this._addModelCar('car_police', 123, -30, false);
    this._addModelCar('car_truck', 112, -58, true);
    this._addModelCar('car_sedan', 100.8, -46, false);

    // Parvis du terminal : bancs, barrières, poubelles
    this._addBench(114, 6, 0);
    this._addBench(126, 6, 0);
    this._addBench(122, 20, Math.PI / 2);
    this._addProp('toon_sofa', 116, 26.2, { rotY: 0, tag: 'sofa' });
    for (const bx of [131.5, 134.6, 137.7]) this._addProp('toon_barrier_single', bx, 4.2, { rotY: 0, tag: 'barrier', surface: 'metal' });
    this._addProp('trashcan', 116, 8.0, { targetH: 0.95, tag: 'trashcan' });
    this._addProp('trashcan', 124, 8.0, { targetH: 0.95, tag: 'trashcan' });
    this._addProp('trashcan', 126.6, 36.5, { targetH: 0.95, tag: 'trashcan' });

    // Fret & balisage Toon Shooter Game Kit autour du hangar / taxiway
    this._addProp('toon_box_2', 139.8, -79.6, { targetLen: 1.3, rotY: 0.2, tag: 'box' });
    this._addProp('toon_box_3', 138.2, -80.8, { targetH: 1.8, rotY: 0.3, tag: 'box' });
    this._addProp('toon_pallet', 141.4, -77.2, { targetLen: 1.7, rotY: 0.1, tag: 'pallet' });
    this._addProp('toon_gastank', 137.6, -97.8, { targetH: 1.5, tag: 'gastank' });
    this._addProp('toon_gascan', 138.7, -97.3, { targetH: 1.05, rotY: 0.5, tag: 'gascan' });
    this._addProp('toon_barrier_single', 155.2, -22, { rotY: 0.1, tag: 'barrier', surface: 'metal' });
    this._addProp('toon_barrier_single', 157.3, -22.2, { rotY: -0.1, tag: 'barrier', surface: 'metal' });
    this._addProp('toon_barrel', 158.8, -24.6, { targetH: 1.05, tag: 'barrel' });
    this._addProp('toon_trash', 131, 36, { rotY: 0, tag: 'dumpster' });
    this._addProp('toon_box_2', 131.5, 33.4, { targetLen: 1.2, rotY: 0.2, tag: 'box' });
    this._addProp('toon_box_1', 131.6, 32.2, { targetLen: 1.0, rotY: -0.4, tag: 'box' });
    this._addProp('toon_watertank', 139.5, 44, { rotY: 0.4, tag: 'watertank', surface: 'metal' });
    this._addProp('toon_pipes', 149.2, -76, { rotY: 0.15, tag: 'pipes', collide: false });
    this._addTree(132, 44, 'toon_tree_1', 5.6);
    this._addTree(97.5, -10, 'toon_tree_2', 5.8);
    this._addPlant(97.5, 40, 0.02, 0.85);
    this._addPlant(97.5, -42, 0.02, 0.8);
    for (const [gx, gz, key, gh] of [[96.8, -36, 'q_grass_dry_short', 0.5], [96.8, -20, 'q_grass_dry_tall', 0.7], [96.8, 28, 'q_grass_dry_short', 0.5], [153.6, 34, 'q_grass_dry_tall', 0.7], [153.6, -56, 'q_grass_dry_short', 0.5]]) {
      this._addGrass(key, gx, gz, gh, 0.05, gx);
    }
    for (const [cx, cz, ry] of [[128.5, 2.2, 0.2], [129.7, 2.2, 1.4], [139.4, 2.4, 0.6], [153.6, -23.8, 1.0], [154.8, -23.6, 2.0]]) {
      this._addProp('toon_cone', cx, cz, { rotY: ry, collide: false, tag: 'cone' });
    }
    this._addToonLamp(128.2, 8.4, Math.PI);
    this._addToonLamp(108, 8.6, Math.PI);

    // Terminal : cartons derrière le comptoir
    this._addProp('toon_box_1', 112, 40.5, { targetLen: 0.98, rotY: 0.15, tag: 'box' });
    this._addProp('toon_crate', 100.8, 39.6, { targetH: 1.0, rotY: 0.2, tag: 'crate' });
    // Hangar : fret supplémentaire
    this._addProp('toon_box_2', 129.8, -86, { targetLen: 1.2, rotY: 0.4, tag: 'box' });
    this._addProp('toon_crate', 131.0, -83.4, { targetH: 1.3, rotY: 0.2, tag: 'crate' });
    this._addProp('toon_pallet_broken', 131.6, -94, { targetLen: 1.7, rotY: 0.5, collide: false });

    // Conteneurs Toon Shooter Game Kit
    this._addProp('toon_container_long', 102, -66, { targetLen: 5.6, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });
    this._addProp('toon_container_small', 116, -66, { targetLen: 3.0, rotY: 0, tag: 'container', surface: 'metal' });
    this._addProp('toon_container_long', 158, 48, { targetLen: 5.2, rotY: 0, tag: 'container', surface: 'metal' });
    this._addProp('toon_trash', 96.9, 22, { rotY: Math.PI / 2, tag: 'dumpster' });
    this._addProp('toon_gastank', 98.2, 13.0, { targetH: 1.4, tag: 'gastank' });
    this._addProp('toon_gascan', 99.1, 13.5, { targetH: 1.05, rotY: 0.6, tag: 'gascan' });
  }

  // -------------------------------------------------------------------------
  // Zone COLLINES (nord) : terrasses + rampes praticables, bunker, belvédère
  // -------------------------------------------------------------------------

  _buildHillsZone() {
    const hillOpts = { tag: 'hill', radar: false };
    // Terrasses (plateaux) — colliders pleins, sommets praticables
    this._addBox(-55, 0, 160, 190, 2.2, 72, 'cliff', hillOpts);   // T1 : x[-150,40], z[124,196]
    this._addBox(-70, 0, 171, 100, 4.4, 50, 'cliff', hillOpts);   // T2 : x[-120,-20], z[146,196]
    this._addBox(-72.5, 0, 182, 55, 6.6, 28, 'cliff', hillOpts);  // T3 : x[-100,-45], z[168,196]

    // Habillage sable/roche des sommets
    const capOpts = { collide: false, shootable: false, radar: false, castShadow: false };
    this._addBox(-55, 2.12, 160, 188, 0.07, 70, 'hillTop', capOpts);
    this._addBox(-70, 4.32, 171, 98, 0.07, 48, 'hillTop', capOpts);
    this._addBox(-72.5, 6.52, 182, 53, 0.07, 26, 'hillTop', capOpts);

    // Rampes praticables
    this._addRamp(-4.5, 4.5, 108, 124, 'z', 0, 2.2);      // sol -> T1
    this._addRamp(-34, -26, 130, 146, 'z', 2.2, 4.4);     // T1 -> T2
    this._addRamp(-76, -68, 152, 168, 'z', 4.4, 6.6);     // T2 -> T3

    // Rochers Quaternius sur les plateaux (hors trajets de navigation)
    this._addProp('q_rock_3', 20, 152, { targetLen: 4.4, rotY: 0.5, baseY: 2.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -112, 139, { targetLen: 3.8, rotY: -0.3, baseY: 2.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', -10, 168, { targetLen: 3.4, rotY: 0.8, baseY: 2.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -104, 168, { targetLen: 4.0, rotY: 1.1, baseY: 4.4, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', -36, 184, { targetLen: 3.6, rotY: 0.3, baseY: 4.4, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_3', -88, 190, { targetLen: 3.2, rotY: 1.4, baseY: 6.6, tag: 'rock', surface: 'stone' });
    this._addPlanter(12, 136);
    this._addPlanter(-100, 155);
    this._addBox(-132, 2.2, 150, 8, 1.6, 2.2, 'metal', { radar: false });
    this._addBox(-128, 2.2, 166, 2.2, 1.2, 2.2, 'crateDark', { radar: false });
    this._addBarrel(-140, 184, 'barrelRed');
    this._addBarrel(-139.1, 183.6, 'barrelBlue');

    // Végétation, rochers et mobilier GLB sur les terrasses (Quaternius Styled Nature)
    this._addTree(26, 138, 'q_twisted_1', 6.6, 2.2);
    this._addTree(32, 172, 'q_dead_1', 6.2, 2.2);
    this._addTree(14, 188, 'q_common_1', 5.2, 2.2);
    this._addTree(-14, 186, 'q_twisted_2', 6.0, 2.2);
    this._addTree(-42, 166, 'q_twisted_1', 6.8, 4.4);
    this._addTree(-112, 174, 'q_dead_2', 6.6, 4.4);
    this._addTree(-90, 152, 'q_common_1', 5.4, 4.4);
    this._addTree(-94, 184, 'q_twisted_2', 6.4, 6.6);
    this._addTree(-50, 174, 'q_dead_1', 6.0, 6.6);
    this._addTree(48, 136, 'q_common_1', 5.6, 0);
    this._addTree(50, 170, 'q_pine_1', 6.6, 0);
    this._addTree(46, 186, 'q_dead_2', 6.2, 0);
    for (const [cx, cz, by] of [[34, 150, 2.2], [10, 170, 2.2], [-114, 162, 4.4], [-38, 162, 4.4], [-98, 190, 6.6], [-58, 194, 6.6]]) {
      this._addCactus(cx, cz, by);
    }
    for (const [bx, bz, by, rh] of [[30, 158, 2.2, 0.4], [18, 178, 2.2, 1.3], [-44, 176, 4.4, 2.1], [-108, 186, 4.4, 0.7], [-92, 170, 6.6, 1.8]]) {
      this._addQuatBush('q_bush', bx, bz, by, 1.25, rh);
    }
    for (const [bx, bz, by, rh] of [[-62, 172, 6.6, 0.5], [44, 150, 0, 1.5], [54, 184, 0, 2.6]]) {
      this._addQuatBush('q_bush_flowers', bx, bz, by, 1.2, rh);
    }
    this._addProp('q_rock_3', 34, 182, { targetLen: 3.2, rotY: 0.4, baseY: 2.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -110, 186, { targetLen: 2.6, rotY: 0.2, baseY: 4.4, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', -84, 176, { targetLen: 2.8, rotY: 1.0, baseY: 6.6, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', 12, 150, { targetLen: 1.6, rotY: 0.7, baseY: 2.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -56, 178, { targetLen: 1.4, rotY: 0.3, baseY: 6.6, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -96, 176, { targetLen: 2.0, rotY: 1.4, baseY: 6.6, tag: 'rock', surface: 'stone' });
    for (const [px, pz, py, pl, pk] of [
      [23, 147, 2.2, 1.8, 'q_pebble_1'], [17, 156, 2.2, 1.4, 'q_pebble_2'], [-108, 142, 2.2, 1.7, 'q_pebble_3'],
      [-115, 136, 2.2, 1.3, 'q_pebble_1'], [-14, 165, 2.2, 1.5, 'q_pebble_2'], [-101, 171, 4.4, 1.6, 'q_pebble_3'],
      [-33, 187, 4.4, 1.5, 'q_pebble_1'], [-39, 180, 4.4, 1.3, 'q_pebble_2'], [-85, 187, 6.6, 1.5, 'q_pebble_3'],
      [-91, 193, 6.6, 1.3, 'q_pebble_1'],
    ]) {
      this._addPebbles(pk, px, pz, py, pl, px * 0.4);
    }
    for (const [px, pz, py, ph] of [[30, 162, 2.2, 0.72], [18, 146, 2.2, 0.62], [-110, 158, 4.4, 0.78], [-44, 160, 4.4, 0.68], [-92, 178, 6.6, 0.72], [-48, 180, 6.6, 0.65], [-70, 193, 6.6, 0.78]]) {
      this._addPlant(px, pz, py, ph, px * 0.3);
    }
    for (const [gx, gz, gy, key, gh] of [
      [22, 144, 2.2, 'q_grass_dry_short', 0.5], [28, 166, 2.2, 'q_grass_dry_tall', 0.78], [8, 146, 2.2, 'q_grass_dry_short', 0.5],
      [18, 174, 2.2, 'q_grass_dry_tall', 0.75], [36, 178, 2.2, 'q_grass_dry_short', 0.52], [12, 190, 2.2, 'q_grass_dry_tall', 0.8],
      [-4, 170, 2.2, 'q_grass_dry_short', 0.55], [-10, 152, 2.2, 'q_grass_dry_tall', 0.72], [-30, 140, 2.2, 'q_grass_dry_short', 0.5],
      [-36, 172, 4.4, 'q_grass_dry_tall', 0.78], [-38, 150, 4.4, 'q_grass_dry_short', 0.52], [-54, 168, 4.4, 'q_grass_dry_tall', 0.8],
      [-104, 152, 4.4, 'q_grass_dry_short', 0.5], [-108, 166, 4.4, 'q_grass_dry_tall', 0.75], [-116, 180, 4.4, 'q_grass_dry_short', 0.55],
      [-88, 164, 4.4, 'q_grass_dry_tall', 0.78], [-110, 190, 4.4, 'q_grass_dry_short', 0.5],
      [-90, 174, 6.6, 'q_grass_dry_tall', 0.78], [-70, 172, 6.6, 'q_grass_dry_short', 0.52], [-58, 176, 6.6, 'q_grass_dry_tall', 0.8],
      [-64, 194, 6.6, 'q_grass_dry_short', 0.5], [-50, 194, 6.6, 'q_grass_dry_tall', 0.75],
      [42, 140, 0, 'q_grass_dry_short', 0.55], [44, 158, 0, 'q_grass_dry_tall', 0.8], [54, 160, 0, 'q_grass_dry_short', 0.5],
      [52, 178, 0, 'q_grass_dry_tall', 0.78], [44, 190, 0, 'q_grass_dry_short', 0.52], [56, 142, 0, 'q_grass_dry_tall', 0.78],
      [42, 176, 0, 'q_grass_dry_short', 0.5],
    ]) {
      this._addGrass(key, gx, gz, gh, gy + 0.05, gx * 0.19);
    }
    this._addProp('toon_pallet', -133, 170, { targetLen: 1.7, rotY: 0.2, baseY: 2.2, tag: 'pallet' });
    this._addProp('toon_crate', -100, 158, { targetH: 1.05, rotY: 0.3, baseY: 4.4, tag: 'crate' });
    this._addProp('toon_barrel', -101.5, 159.2, { targetH: 1.05, rotY: 0.4, baseY: 4.4, tag: 'barrel' });
    // Balisage et fret Toon Shooter Game Kit sur les terrasses et au pied des collines
    this._addProp('toon_crate', 16, 183.8, { targetH: 1.1, rotY: 0.2, baseY: 2.2, tag: 'crate' });
    this._addProp('toon_box_2', 17.5, 184.7, { targetLen: 1.15, rotY: 0.4, baseY: 2.2, tag: 'box' });
    this._addProp('toon_crate', 8.5, 109.0, { targetH: 1.15, rotY: 0.2, baseY: 0, tag: 'crate' });
    this._addProp('toon_box_2', 9.7, 110.8, { targetLen: 1.15, rotY: -0.3, baseY: 0, tag: 'box' });
    this._addProp('toon_barrier_single', -20, 133.2, { rotY: 0.15, baseY: 2.2, tag: 'barrier', surface: 'metal' });
    this._addProp('toon_cone', -22.8, 131.6, { rotY: 0.4, baseY: 2.25, collide: false, tag: 'cone' });
    this._addProp('toon_cone', -19.6, 130.2, { rotY: 1.2, baseY: 2.25, collide: false, tag: 'cone' });
    this._addProp('toon_cone', 5.6, 109.5, { rotY: 0.8, baseY: 0.05, collide: false, tag: 'cone' });
    this._addProp('toon_cone', 5.6, 125.5, { rotY: 2.1, baseY: 2.25, collide: false, tag: 'cone' });
    this._addProp('toon_sack_small', -62, 194.2, { targetLen: 2.5, rotY: 0, baseY: 6.6, tag: 'sandbag' });
    this._addProp('toon_barrel', -68.2, 193.2, { targetH: 1.05, baseY: 6.6, tag: 'barrel' });
    this._addBench(-76, 187.5, 0, 6.6);

    // ===== BUNKER / OBSERVATOIRE au sommet : x[-66,-52], z[182,192] =====
    this._roomShell(-59, 187, 14, 10, 3.2, 'wallSandstone', {
      n: [win(-56, 1.4, 1.2, 2.1)],
      s: [win(-62, 1.4, 1.2, 2.1)],
      w: [door(185.5, 2.0)],
      e: [win(187, 1.4, 1.2, 2.1)],
    });
    this._addBox(-55.5, 0, 189.6, 1.8, 0.9, 1.2, 'metal', { radar: false });
    this._addBox(-63.5, 0, 189.8, 1.4, 0.7, 1.0, 'crateDark', { radar: false });
    this._addCeilingLamp(-59, 187, 3.0);
    this._addSign('OBSERVATOIRE', -59, 3.0, 181.78, Math.PI, 'rgba(28,32,38,0.92)', '#ffe6c7', '#e5a93c', 0.5);
  }

  // -------------------------------------------------------------------------
  // Secteur OUEST : avant-poste, désert, rochers
  // -------------------------------------------------------------------------

  _buildOutskirts() {
    // ===== AVANT-POSTE OUEST : bureau x[-174,-160], z[-34,-22] =====
    this._roomShell(-167, -28, 14, 12, 3.4, 'wallPlaster', {
      n: [win(-169, 1.4), win(-164, 1.4)],
      s: [win(-167, 1.8)],
      w: [win(-28, 1.6)],
      e: [door(-28, 2.0)],
    });
    this._addBox(-171, 0, -31.5, 1.5, 0.8, 1.0, 'woodDark', { radar: false });
    this._addBox(-161.5, 0, -32.5, 1.8, 1.5, 1.6, 'crate', { radar: false });
    this._addCeilingLamp(-167, -28, 3.2);
    this._addSign('AVANT-POSTE', -159.78, 2.85, -28, Math.PI / 2, 'rgba(120,70,25,0.92)', '#fff2d6', '#e5a93c', 0.55);

    // Checkpoint : conteneurs, barils, sacs de sable, véhicules
    this._addProp('toon_container_small', -176, 6, { targetLen: 3.0, rotY: 0, tag: 'container', surface: 'metal' });
    this._addProp('toon_container_long', -140, 14, { targetLen: 5.6, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });
    this._addProp('toon_sack', -146, 9.3, { targetLen: 3.35, rotY: 0, tag: 'sandbag' });
    this._addProp('toon_sack_small', -165.8, 9.2, { targetLen: 2.5, rotY: 0, tag: 'sandbag' });
    this._addProp('toon_barrel', -169.2, 12.2, { targetH: 1.12, rotY: 0.2, tag: 'barrel' });
    this._addProp('toon_barrel', -168.1, 12.6, { targetH: 1.12, rotY: 0.8, tag: 'barrel' });
    this._addProp('toon_gastank', -150.6, -12.5, { targetH: 1.5, rotY: 0.3, tag: 'gastank' });
    this._addProp('toon_gascan', -146.4, -11.9, { targetH: 1.05, rotY: 0.4, tag: 'gascan' });
    this._addProp('toon_broken_car', -131.5, 10.2, { targetLen: 4.8, rotY: Math.PI / 2, tag: 'car', surface: 'metal' });
    this._addProp('toon_barrel_spilled', -127.4, 7.0, { rotY: 0.5, tag: 'barrel', collide: false });
    this._addProp('toon_tires', -135.6, 8.2, { rotY: 0.4, tag: 'tires' });
    this._addProp('toon_debris_pile', -130.5, 6.8, { rotY: 0.3, collide: false, castShadow: false });
    this._addProp('toon_planks', -136.8, 10.8, { rotY: 0.7, collide: false, castShadow: false });
    // Décor Toon Shooter Game Kit : avant-poste militaire
    this._addProp('toon_structure_1', -170, 22.5, { rotY: 0, tag: 'building', surface: 'metal' });
    this._addProp('toon_tank', -157.5, 15.5, { targetLen: 5.0, rotY: 0.35, tag: 'tank', surface: 'metal' });
    this._addProp('toon_barrier_large', -160.5, 4.4, { rotY: 0, tag: 'barrier', surface: 'metal' });
    this._addProp('toon_crate', -172.3, 4.8, { targetH: 1.1, rotY: 0.2, tag: 'crate' });
    this._addProp('toon_box_2', -170.5, 5.4, { targetLen: 1.2, rotY: 0.4, tag: 'box' });
    this._addProp('toon_box_1', -169.8, 4.1, { targetLen: 1.0, rotY: -0.3, tag: 'box' });
    for (const [cx, cz, ry] of [[-155.0, 3.4, 0.3], [-152.2, 2.6, 1.2], [-149.4, 2.8, 2.1]]) {
      this._addProp('toon_cone', cx, cz, { rotY: ry, collide: false, tag: 'cone' });
    }
    this._addTree(-181, 15, 'toon_tree_2', 5.8);
    this._addTree(-149, 24, 'toon_tree_3', 5.4);
    this._addTree(-137, 4.5, 'toon_tree_1', 5.2);
    this._addTree(-178, 34, 'toon_tree_4', 5.2);
    this._addToonLamp(-142, 3.4, Math.PI);
    this._addToonLamp(-122, 3.4, Math.PI);
    this._addCar(-178, -32, false, 'carGrey');
    this._addDumpster(-176, -14, false);
    this._addStall(-144, -14, true, 'awningOchre');
    this._addPlanter(-142, -8.5);

    // Secteur ouest : véhicules, végétation, mobilier GLB
    this._addModelCar('car_suv', -148, -50, true);
    this._addModelCar('car_truck', -176, -78.5, false);
    this._addModelCar('car_van', -124, -42, true);
    this._addTree(-188, 22, 'palm', 4.8);
    this._addTree(-126, 36, 'q_dead_2', 6.4);
    this._addTree(-168, -58, 'palm', 4.4);
    this._addTree(-136, -88, 'q_twisted_1', 6.6);
    this._addTree(-190, -128, 'palm', 4.6);
    this._addTree(-88, -48, 'palm', 4.2);
    this._addTree(-90, 70, 'q_pine_1', 6.2);
    this._addTree(-188, 74, 'q_twisted_2', 6.4);
    for (const [cx, cz] of [[-166, 28], [-122, 52], [-188, -92], [-146, -102], [-96, 34], [-104, -28]]) this._addCactus(cx, cz);
    for (const [bx, bz, rh] of [[-180, 35, 0.5], [-150, 52, 1.1], [-192, -55, 2.0], [-130, -70, 0.7], [-110, 72, 1.6], [-98, -102, 2.4]]) {
      this._addQuatBush('q_bush', bx, bz, 0, 1.2, rh);
    }
    for (const [bx, bz, rh] of [[-172, 90, 0.4], [-118, -108, 1.2], [-140, -138, 2.2]]) {
      this._addQuatBush('q_bush_flowers', bx, bz, 0, 1.15, rh);
    }
    for (const [gx, gz, key, gh] of [
      [-184, 10, 'q_grass_dry_short', 0.5], [-168, 26.5, 'q_grass_dry_tall', 0.75], [-148, 30, 'q_grass_dry_short', 0.55],
      [-136, 22, 'q_grass_dry_tall', 0.72], [-186, -20, 'q_grass_dry_short', 0.5], [-166, -46, 'q_grass_dry_tall', 0.78],
      [-150, -62, 'q_grass_dry_short', 0.52], [-132, -80, 'q_grass_dry_tall', 0.75], [-180, -94, 'q_grass_dry_short', 0.5],
      [-140, -108, 'q_grass_dry_tall', 0.72], [-112, -56, 'q_grass_dry_short', 0.55], [-102, 68, 'q_grass_dry_tall', 0.78],
      [-186, 66, 'q_grass_dry_short', 0.5], [-162, 46, 'q_grass_dry_tall', 0.75], [-124, 82, 'q_grass_dry_short', 0.52],
      [-178, -108, 'q_grass_dry_tall', 0.72],
    ]) {
      this._addGrass(key, gx, gz, gh, 0.05, gx * 0.11);
    }
    for (const [px, pz, ph] of [[-166, 46, 0.75], [-146, 40, 0.68], [-128, 74, 0.78], [-188, -44, 0.65], [-142, -92, 0.72], [-106, 84, 0.7], [-96, 52, 0.62]]) {
      this._addPlant(px, pz, 0.05, ph, px * 0.23);
    }
    for (const [pk, px, pz, pl] of [['q_pebble_1', -180, 40, 1.8], ['q_pebble_2', -124, 64, 1.5], ['q_pebble_3', -170, -66, 1.7], ['q_pebble_1', -108, -32, 1.4]]) {
      this._addPebbles(pk, px, pz, 0.05, pl, px);
    }
    this._addProp('toon_trash', -151.5, -10.2, { rotY: Math.PI / 2, tag: 'dumpster' });
    this._addProp('toon_crate', -148, -19, { targetH: 1.0, rotY: 0.4, tag: 'crate' });
    this._addProp('toon_pallet', -150, -16, { targetLen: 1.7, rotY: -0.1, tag: 'pallet' });
    this._addProp('toon_barrel', -152.5, -16.4, { targetH: 1.05, rotY: 0.3, tag: 'barrel' });
    this._addProp('toon_barrier_single', -162.6, 7.4, { rotY: 0.12, tag: 'barrier', surface: 'metal' });
    this._addBench(-171, -19.3, 0);
    this._addProp('trashcan', -158, -18.2, { targetH: 0.95, tag: 'trashcan' });
    this._addProp('q_rock_1', -126, -72, { targetLen: 3.0, rotY: 0.6, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_3', -176, 58, { targetLen: 3.4, rotY: 0.9, tag: 'rock', surface: 'stone' });

    // Rochers & dunes épars dans le désert ouest (Quaternius)
    this._addProp('q_rock_3', -185, 45, { targetLen: 5.6, rotY: 0.3, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', -120, 60, { targetLen: 4.6, rotY: 1.0, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', -175, -70, { targetLen: 5.0, rotY: 0.7, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_3', -185, -150, { targetLen: 5.2, rotY: 1.2, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', -105, -35, { targetLen: 3.0, rotY: 0.5, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_3', 60, 150, { targetLen: 5.4, rotY: 0.6, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_1', 110, 160, { targetLen: 5.6, rotY: 1.1, tag: 'rock', surface: 'stone' });
    this._addProp('q_rock_2', 175, 160, { targetLen: 5.0, rotY: 0.4, tag: 'rock', surface: 'stone' });
    this._addPlanter(-110, 40);
    this._addPlanter(-100, -60);
  }

  // -------------------------------------------------------------------------
  // Bâtiments visitables + mobilier intérieur
  // -------------------------------------------------------------------------

  _buildBuildings() {
    // ===== ENTREPÔT A — SITE A (Sud-Est) : x[18,54], z[-48,-16] =====
    this._roomShell(36, -32, 36, 32, 4.4, 'wallSandstone', {
      n: [door(36, 2.4), win(24, 2.2), win(48, 2.2)],
      s: [win(26, 2.4), win(46, 2.4)],
      w: [door(-32, 4.2), win(-42, 1.8), win(-22, 1.8)],
      e: [win(-32, 2.4), win(-42, 1.8)],
    });
    // Couverture intérieure + mobilier (hors couloirs de navigation)
    this._addBox(45, 0, -28, 2.2, 1.7, 2.2, 'crate', { radar: false });
    this._addBox(45, 0, -40, 2.1, 1.9, 2.1, 'crateDark', { radar: false });
    this._addBox(45, 1.9, -40, 1.7, 1.25, 1.7, 'crate', { radar: false });
    this._addBox(27, 0, -25, 2.0, 1.5, 2.0, 'crate', { radar: false });
    this._addBox(27, 0, -40, 2.2, 1.6, 2.2, 'crateDark', { radar: false });
    this._addBox(23.5, 0, -39.5, 1.8, 1.3, 1.8, 'crate', { radar: false });
    // Étagères le long des murs
    this._addBox(47, 0, -46.9, 8.0, 1.9, 0.85, 'metal', { radar: false });
    this._addBox(46, 0, -17.05, 6.0, 1.8, 0.8, 'metal', { radar: false });
    this._addBarrel(20.6, -44.8, 'barrelRed');
    this._addBarrel(20.6, -43.5, 'barrelBlue');
    this._addCeilingLamp(27, -24, 4.2);
    this._addCeilingLamp(45, -38, 4.2);
    this._addCeilingLamp(36, -30, 4.2);
    // Toit : unités de ventilation
    this._addBox(26, 4.7, -40, 1.4, 0.7, 1.1, 'metal', { radar: false });
    this._addBox(47, 4.7, -22, 1.2, 0.6, 1.2, 'metal', { radar: false });

    // ===== APPARTEMENTS LES PALMIERS (Sud-Ouest) : x[-52,-24], z[-46,-16] =====
    this._roomShell(-38, -31, 28, 30, 4.6, 'wallPlaster', {
      n: [door(-40, 2.0), win(-47, 1.7), win(-31, 1.8)],
      s: [win(-47, 1.6), win(-33, 1.7)],
      w: [door(-36, 1.7), win(-24, 1.6), win(-41, 1.5)],
      e: [win(-24, 1.7), win(-41, 1.7)],
    });
    // Cloisons intérieures
    this._addWallZ(-38, -31, 29.6, 4.55, 0.22, 'wallPlaster', [door(-34, 1.7)], { tag: 'partition' });
    this._addWallX(-30, -44.95, 13.7, 4.55, 0.22, 'wallPlaster', [door(-45, 1.7)], { tag: 'partition' });
    this._addWallX(-36, -31.1, 13.6, 4.55, 0.22, 'wallPlaster', [door(-30, 1.7)], { tag: 'partition' });
    // Mobilier — pièce Nord-Ouest
    this._addBox(-49, 0, -21, 1.5, 0.5, 2.0, 'crateDark', { radar: false });
    this._addBox(-49, 0, -27, 1.4, 0.8, 0.9, 'woodDark', { radar: false });
    this._addBox(-46, 0, -17.3, 1.6, 1.1, 1.2, 'crate', { radar: false });
    // Pièce Sud-Ouest
    this._addBox(-50, 0, -32, 1.2, 0.8, 0.9, 'woodDark', { radar: false });
    this._addBox(-50, 0, -44, 1.5, 1.2, 1.5, 'crate', { radar: false });
    this._addBox(-41, 0, -44, 1.4, 0.5, 1.9, 'crateDark', { radar: false });
    // Pièce Nord-Est
    this._addBox(-36, 0, -18, 1.6, 1.2, 1.4, 'crate', { radar: false });
    this._addBox(-27, 0, -22, 1.4, 0.8, 1.4, 'woodDark', { radar: false });
    this._addBox(-26, 0, -30, 1.4, 0.8, 0.9, 'woodDark', { radar: false });
    // Pièce Sud-Est
    this._addBox(-35, 0, -44, 1.6, 1.3, 1.4, 'crateDark', { radar: false });
    this._addBox(-26, 0, -42.5, 1.2, 0.75, 1.8, 'crateDark', { radar: false });
    this._addBarrel(-50.5, -45, 'barrelGreen');
    this._addCeilingLamp(-44, -24, 4.4);
    this._addCeilingLamp(-45, -38, 4.4);
    this._addCeilingLamp(-31, -26, 4.4);
    this._addCeilingLamp(-31, -41, 4.4);
    // Toit
    this._addBox(-45, 4.9, -40, 1.2, 0.6, 1.0, 'metal', { radar: false });
    this._addBox(-30, 4.9, -22, 1.0, 0.7, 1.0, 'metal', { radar: false });

    // ===== CAFÉ LE SABLE (Nord-Est) : x[14,38], z[14,38] =====
    this._roomShell(26, 26, 24, 24, 4.0, 'wallAccent', {
      n: [door(26, 1.7), win(34, 1.6)],
      s: [door(26, 2.0), win(19, 1.8), win(34, 1.6)],
      w: [door(26, 2.0), win(18, 1.8), win(34, 1.8)],
      e: [win(20, 1.8), win(32, 1.8)],
    });
    // Cloisons cuisine (coin nord-est)
    this._addWallX(32, 32.4, 10.8, 3.95, 0.22, 'wallPlaster', [door(32, 1.6)], { tag: 'partition' });
    this._addWallZ(27, 35.0, 6.0, 3.95, 0.22, 'wallPlaster', [], { tag: 'partition' });
    // Comptoir + tables
    this._addBox(31, 0, 20, 1.2, 1.05, 5.0, 'woodDark', { radar: false });
    this._addBox(18, 0, 19.5, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(18, 0, 30.5, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(18, 0, 34.8, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(22, 0, 17.6, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(34, 0, 27, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(35, 0, 20, 1.4, 0.95, 1.4, 'crateDark', { radar: false });
    this._addBox(35, 0, 30.5, 1.8, 1.2, 1.6, 'crate', { radar: false });
    // Cuisine
    this._addBox(35.5, 0, 35.5, 3.5, 1.0, 1.0, 'metal', { radar: false });
    this._addBox(30, 0, 37.2, 4.0, 1.0, 0.8, 'metal', { radar: false });
    this._addCeilingLamp(24, 24, 3.8);
    this._addCeilingLamp(32, 22, 3.8);
    this._addCeilingLamp(32, 35, 3.8);
    // Toit terrasse : tables + unité
    this._addBox(20, 4.3, 20, 1.2, 0.6, 1.0, 'metal', { radar: false });
    this._addBox(33, 4.3, 22, 1.0, 0.5, 1.0, 'metal', { radar: false });

    // ===== RÉSIDENCE EST (Nord-Est) : x[48,72], z[16,44] =====
    this._roomShell(60, 30, 24, 28, 4.4, 'wallPlaster', {
      n: [door(66, 1.7), win(52, 1.6), win(70, 1.4)],
      s: [door(54, 2.0), win(49.4, 1.4), win(57.6, 1.4), win(68, 1.8)],
      w: [door(26, 1.8), win(20, 1.6), win(34, 1.6)],
      e: [win(22, 1.6), win(34, 1.6), win(40, 1.4)],
    });
    // Cloison centrale avec porte
    this._addWallZ(60, 30, 27.6, 4.35, 0.22, 'wallPlaster', [door(34, 1.8)], { tag: 'partition' });
    // Aile Ouest
    this._addBox(57, 0, 19, 3.4, 1.05, 1.1, 'woodDark', { radar: false });
    this._addBox(49.4, 0, 21, 1.1, 0.5, 2.4, 'crateDark', { radar: false });
    this._addBox(57, 0, 40, 1.8, 1.4, 1.8, 'crate', { radar: false });
    this._addBox(51, 0, 38, 1.4, 0.8, 1.4, 'woodDark', { radar: false });
    this._addBox(51, 0, 30, 1.4, 0.8, 1.4, 'woodDark', { radar: false });
    // Aile Est
    this._addBox(69, 0, 26, 1.4, 0.8, 1.4, 'crateDark', { radar: false });
    this._addBox(70.2, 0, 32, 1.2, 0.5, 2.2, 'crateDark', { radar: false });
    this._addBox(62, 0, 19, 2.0, 1.6, 2.0, 'crate', { radar: false });
    this._addBox(62, 0, 41, 1.4, 0.8, 1.4, 'woodDark', { radar: false });
    this._addBox(70, 0, 41, 1.6, 1.3, 1.6, 'crateDark', { radar: false });
    this._addCeilingLamp(54, 26, 4.2);
    this._addCeilingLamp(53, 38, 4.2);
    this._addCeilingLamp(66, 26, 4.2);
    this._addCeilingLamp(66, 38, 4.2);
    // Toit
    this._addBox(55, 4.7, 36, 1.2, 0.6, 1.0, 'metal', { radar: false });
    this._addBox(67, 4.7, 22, 1.2, 0.7, 1.2, 'metal', { radar: false });

    // ===== KIOSQUE (Sud-Est) : x[60,72], z[-46,-34] =====
    this._roomShell(66, -40, 12, 12, 3.2, 'wallAccent', {
      n: [win(66, 2.0)],
      s: [win(66, 2.0)],
      w: [door(-40, 1.6)],
      e: [win(-40, 1.8)],
    });
    this._addBox(68, 0, -44.2, 5.0, 1.05, 1.3, 'woodDark', { radar: false });
    this._addBox(71.2, 0, -37, 1.0, 1.8, 4.0, 'metal', { radar: false });
    this._addBox(63, 0, -35.2, 1.6, 1.2, 1.4, 'crate', { radar: false });
    this._addCeilingLamp(66, -40, 3.0);
    this._addBox(64, 3.5, -42, 1.0, 0.5, 0.9, 'metal', { radar: false });

    // ===== ENTREPÔT B — SITE B (Nord-Ouest) : x[-58,-22], z[16,48] =====
    this._roomShell(-40, 32, 36, 32, 4.4, 'wallSandstone', {
      n: [win(-48, 2.4), win(-32, 2.4)],
      s: [door(-40, 2.6), win(-52, 2.0), win(-28, 2.0)],
      w: [win(24, 2.0), win(40, 2.0)],
      e: [door(32, 4.2), win(22, 2.0), win(42, 2.0)],
    });
    this._addBox(-32, 0, 26, 2.2, 1.7, 2.2, 'crate', { radar: false });
    this._addBox(-32, 0, 38, 2.1, 1.6, 2.1, 'crateDark', { radar: false });
    this._addBox(-32, 1.6, 38, 1.7, 1.25, 1.7, 'crate', { radar: false });
    this._addBox(-48, 0, 24, 2.0, 1.5, 2.0, 'crate', { radar: false });
    this._addBox(-48, 0, 40, 2.2, 1.9, 2.2, 'crateDark', { radar: false });
    this._addBox(-26, 0, 42, 1.8, 1.3, 1.8, 'crate', { radar: false });
    this._addBox(-57.05, 0, 32, 0.9, 1.9, 7.0, 'metal', { radar: false });
    this._addBarrel(-55, 18.5, 'barrelRed');
    this._addBarrel(-54.1, 18.8, 'barrelBlue');
    this._addCeilingLamp(-28, 26, 4.2);
    this._addCeilingLamp(-50, 38, 4.2);
    this._addCeilingLamp(-40, 30, 4.2);
    this._addBox(-47, 4.7, 24, 1.4, 0.7, 1.1, 'metal', { radar: false });
    this._addBox(-27, 4.7, 40, 1.2, 0.6, 1.2, 'metal', { radar: false });
  }

  // -------------------------------------------------------------------------
  // Détails urbains : mobilier, véhicules, conteneurs, lampadaires...
  // -------------------------------------------------------------------------

  _buildProps() {
    // --- Lampadaires Rue Centrale (trottoirs x = ±9) ---
    for (const z of [-64, -44, -20, 20, 44, 64]) {
      this._addLamp(9, z, -1, 0);
      this._addLamp(-9, z, 1, 0);
    }
    // --- Lampadaires Rue du Marché (trottoirs z = ±9) ---
    for (const x of [-66, -48, -20, 18, 36, 60, 74]) {
      this._addLamp(x, 9, 0, -1);
    }
    for (const x of [-66, -46, -22, 24, 44, 68]) {
      this._addLamp(x, -9, 0, 1);
    }

    // --- Véhicules le long des rues ---
    this._addCar(-5.6, -44, false, 'carRed');
    this._addCar(5.6, 48, false, 'carBlue');
    this._addCar(-5.6, 60, false, 'carWhite');
    this._addCar(44, -5.6, true, 'carGrey');
    this._addCar(-24, 5.6, true, 'carRust');
    this._addCar(70, 5.6, true, 'carGreen');

    // --- Parking Sud-Est ---
    this._addCar(66, -56, false, 'carWhite');
    this._addCar(72, -50, true, 'carRust');
    this._addContainer(70, -77, true, 'containerBlue');
    this._addContainer(59, -63, false, 'containerRed');
    this._addContainer(57.5, -58.5, false, 'containerGreen');
    this._addBox(59.8, 2.6, -63, 2.2, 1.4, 3.6, 'containerRust', { tag: 'container', radar: false });
    this._addBarrel(75.5, -52.7, 'barrelBlue');
    this._addBarrel(75.5, -51.3, 'barrelRed');
    this._addDumpster(12.6, -43, false);
    this._addDumpster(12.6, -52, false);

    // --- Marché Sud-Ouest ---
    this._addStall(-74, -60, false, 'awningRed');
    this._addStall(-72, -75, true, 'awningOchre');
    this._addStall(-42, -70, true, 'awningBlue');
    this._addStall(-27, -61, false, 'awningRed');
    this._addCar(-36, -74, true, 'carBlue');
    this._addContainer(-58, -83, true, 'containerGreen');
    this._addBarrel(-70, -55, 'barrelRed');
    this._addBarrel(-69.1, -54.6, 'barrelBlue');
    this._addBarrel(-30, -66, 'barrelGreen');
    this._addBarrel(-52, -78, 'barrelRed');

    // --- Place Nord-Est ---
    this._addTower(74, 82);
    this._addCar(50, 58, false, 'carRed');
    this._addContainer(48, 78, true, 'containerBlue');
    this._addContainer(74, 56, false, 'containerRed');
    this._addStall(58, 60, true, 'awningOchre');
    this._addStall(42, 68, false, 'awningBlue');
    this._addBarrel(74, 64, 'barrelRed');
    this._addBarrel(73.1, 63.5, 'barrelBlue');
    this._addBarrel(44, 62, 'barrelGreen');

    // --- Place Nord-Ouest ---
    this._addWaterTower(-72, 82);
    this._addCar(-40, 76, true, 'carGrey');
    this._addContainer(-73, 60, false, 'containerGreen');
    this._addContainer(-46, 82, true, 'containerRust');
    this._addStall(-52, 66, true, 'awningBlue');
    this._addStall(-32, 62, false, 'awningOchre');
    this._addBarrel(-76, 78, 'barrelRed');
    this._addBarrel(-75.1, 77.5, 'barrelBlue');
    this._addBarrel(-54, 58, 'barrelGreen');

    // --- Couvertures de rue / entrées ---
    this._addSandbags(31, -14.9, 2.4, true);
    this._addSandbags(-31, 14.9, 2.4, true);
    this._addSandbags(15.8, -38.5, 2.0, false);
    this._addSandbags(-66, 8.6, 2.6, true);
    this._addBarrel(15.6, -36.6, 'barrelBlue');
    this._addBarrel(15.6, -27.4, 'barrelRed');
    this._addBarrel(-18.6, 36.2, 'barrelRed');
    this._addBarrel(-18.6, 27.8, 'barrelBlue');

    // --- Plantations / palmiers ---
    this._addPlanter(40.5, 22);
    this._addPlanter(18, 44);
    this._addPlanter(25, -14.8);
    this._addPlanter(56, 62);
    this._addPlanter(-14, 44);
    this._addPlanter(-56, -52);
    this._addPlanter(20, 12.4);
    this._addPlanter(-20, -12.4);

    // --- Détritus / petits détails visuels ---
    this._addDumpster(41, 16, false);
    this._addDumpster(-58, 12.5, true);
    this._addDumpster(20, 44, true);
    this._addBox(12.7, 0, 32, 0.9, 0.55, 1.2, 'crateDark', { radar: false });
    this._addBox(-64, 0, -48, 1.2, 0.9, 1.2, 'crate', { radar: false });

    // --- Couvertures & aménagements de rue ---
    this._addCar(34, 5.6, true, 'carGrey');
    this._addStall(46, -12.5, true, 'awningRed');
    this._addBox(-24, 0, 14.8, 1.6, 0.75, 0.9, 'crateDark', { radar: false });
    this._addStall(-46, 12.5, true, 'awningOchre');

    // --- Auvents & auvents d'entrée (visuels) ---
    const visOpts = { collide: false, shootable: false, radar: false, castShadow: false };
    this._addBox(13.55, 2.62, 26, 0.95, 0.12, 3.0, 'awningRed', visOpts);
    this._addBox(26, 2.62, 13.55, 3.0, 0.12, 0.95, 'awningRed', visOpts);
    this._addBox(-40, 2.72, -15.6, 2.6, 0.12, 0.9, 'awningOchre', visOpts);
    this._addBox(-40, 2.75, 15.65, 3.1, 0.14, 1.05, 'metal', visOpts);
    this._addBox(36, 2.78, -15.65, 3.0, 0.14, 1.05, 'metal', visOpts);
    this._addBox(54, 2.72, 15.65, 2.6, 0.12, 0.9, 'awningOchre', visOpts);
    this._addBox(59.65, 2.6, -40, 0.9, 0.12, 2.2, 'awningBlue', visOpts);
  }

  // -------------------------------------------------------------------------
  // Enseignes & marquages au sol
  // -------------------------------------------------------------------------

  _buildDecals() {
    const redBg = 'rgba(120,25,20,0.9)';
    const blueBg = 'rgba(20,55,90,0.9)';
    const darkBg = 'rgba(28,32,38,0.92)';

    // Sites (façades + sol)
    this._addSign('SITE A', 36, 3.35, -15.78, 0, redBg, '#ffe6c7', '#e5a93c', 0.85);
    this._addSign('SITE B', -40, 3.35, 15.78, Math.PI, blueBg, '#e6f4ff', '#5ca9e6', 0.85);

    const floorA = new THREE.Mesh(
      new THREE.PlaneGeometry(8.5, 8.5),
      new THREE.MeshBasicMaterial({ map: createSiteFloorTexture('A', 'rgba(235, 88, 65, 0.72)'), transparent: true, depthWrite: false })
    );
    floorA.rotation.x = -Math.PI / 2;
    floorA.position.set(36, 0.092, -32);
    this.group.add(floorA);

    const floorB = new THREE.Mesh(
      new THREE.PlaneGeometry(8.5, 8.5),
      new THREE.MeshBasicMaterial({ map: createSiteFloorTexture('B', 'rgba(235, 88, 65, 0.72)'), transparent: true, depthWrite: false })
    );
    floorB.rotation.x = -Math.PI / 2;
    floorB.position.set(-40, 0.092, 32);
    this.group.add(floorB);

    // Enseignes des bâtiments
    this._addSign('ENTREPÔT A', 24, 3.45, -15.78, 0, darkBg, '#ffe6c7', '#e5a93c', 0.8);
    this._addSign('ENTREPÔT B', -28, 3.45, 15.78, Math.PI, darkBg, '#e6f4ff', '#5ca9e6', 0.8);
    this._addSign('CAFÉ LE SABLE', 13.78, 3.2, 30, -Math.PI / 2, 'rgba(120,70,25,0.92)', '#fff2d6', '#e5a93c', 0.78);
    this._addSign('CAFÉ', 26, 3.25, 13.78, Math.PI, 'rgba(120,70,25,0.92)', '#fff2d6', '#e5a93c', 0.62);
    this._addSign('RÉSIDENCE EST', 62, 3.35, 15.78, Math.PI, darkBg, '#eef3f8', '#9aa9b8', 0.82);
    this._addSign('LES PALMIERS', -40, 3.35, -15.78, 0, darkBg, '#ffe6c7', '#e5a93c', 0.82);
    this._addSign('KIOSQUE', 59.78, 2.72, -40, -Math.PI / 2, blueBg, '#e6f4ff', '#5ca9e6', 0.5);
  }

  // -------------------------------------------------------------------------
  // Graphe de navigation (rues + intérieurs + coins BR)
  // -------------------------------------------------------------------------

  _buildNavGraph() {
    const nodes = [
      // Axe Rue Centrale (x = 0)
      { id: 'vs_s', x: 0, z: -72 },
      { id: 'vs_s2', x: 0, z: -52 },
      { id: 'vs_s3', x: 0, z: -28 },
      { id: 'mid_north', x: 0, z: -21 },
      { id: 'vs_s4', x: 0, z: -12 },
      { id: 'mid_doors', x: 0, z: -6 },
      { id: 'center', x: 0, z: 0 },
      { id: 'vs_n4', x: 0, z: 12 },
      { id: 'vs_n3', x: 0, z: 28 },
      { id: 'vs_n2', x: 0, z: 52 },
      { id: 'vs_n', x: 0, z: 72 },
      // Axe Rue du Marché (z = 0)
      { id: 'hs_w', x: -72, z: 0 },
      { id: 'hs_w2', x: -52, z: 0 },
      { id: 'hs_w3', x: -28, z: 0 },
      { id: 'hs_w4', x: -12, z: 0 },
      { id: 'hs_e4', x: 12, z: 0 },
      { id: 'hs_e3', x: 28, z: 0 },
      { id: 'hs_e2', x: 52, z: 0 },
      { id: 'hs_e', x: 72, z: 0 },
      // Entrepôt A (Site A)
      { id: 'site_a', x: 36, z: -32 },
      { id: 'site_a_front', x: 36, z: -12 },
      { id: 'site_a_back', x: 14, z: -32 },
      { id: 'short_a', x: 20, z: -12 },
      { id: 'long_mid', x: 56, z: -12 },
      { id: 'kiosk_out', x: 57, z: -40 },
      { id: 'kiosk_in', x: 66, z: -40 },
      { id: 'se_east', x: 77, z: -56 },
      { id: 'se_north', x: 77, z: -12 },
      { id: 'br_se', x: 64, z: -72 },
      // Appartements Les Palmiers
      { id: 'apt_north', x: -40, z: -12 },
      { id: 'apt_nw', x: -40, z: -24 },
      { id: 'apt_wdoor', x: -45, z: -30 },
      { id: 'apt_sw', x: -45, z: -36 },
      { id: 'apt_vdoor', x: -38, z: -34 },
      { id: 'apt_ne', x: -30, z: -26 },
      { id: 'apt_se', x: -30, z: -40 },
      { id: 'apt_west_out', x: -58, z: -36 },
      // Café Le Sable
      { id: 'cafe_west_out', x: 11.5, z: 26 },
      { id: 'cafe_in', x: 24, z: 24 },
      { id: 'cafe_south_out', x: 26, z: 11.5 },
      { id: 'cafe_nw', x: 11.5, z: 41 },
      { id: 'cafe_north_out', x: 26, z: 41 },
      { id: 'cafe_kdoor', x: 32, z: 32 },
      { id: 'cafe_kitchen', x: 32, z: 35 },
      // Résidence Est
      { id: 'res_west_out', x: 44, z: 26 },
      { id: 'res_west_in', x: 53, z: 26 },
      { id: 'res_south_out', x: 54, z: 11.5 },
      { id: 'res_pdoor', x: 60, z: 34 },
      { id: 'res_east_in', x: 66, z: 30 },
      { id: 'res_north_out', x: 66, z: 47 },
      { id: 'res_sw', x: 44, z: 11.5 },
      // Entrepôt B (Site B)
      { id: 'site_b', x: -40, z: 32 },
      { id: 'site_b_back', x: -18, z: 32 },
      { id: 'b_tun_north', x: -40, z: 12 },
      { id: 'mid_west', x: -12, z: 12 },
      // Coins Battle Royale
      { id: 'br_sw', x: -64, z: -72 },
      { id: 'br_ne', x: 62, z: 70 },
      { id: 'br_nw', x: -64, z: 70 },
      // Portes de ville + routes extérieures
      { id: 'north_gate', x: 0, z: 94 },
      { id: 'hill_base', x: 0, z: 106 },
      { id: 'south_gate', x: 0, z: -94 },
      { id: 'east_gate', x: 86, z: 0 },
      { id: 'west_gate', x: -86, z: 0 },
      { id: 'west_road', x: -120, z: 0 },
      { id: 'outpost', x: -156, z: 0 },
      { id: 'office_front', x: -156.9, z: -28 },
      { id: 'office_in', x: -166, z: -28 },
      // Collines (terrasses + rampes)
      { id: 'ramp1_top', x: 0, z: 127 },
      { id: 'ramp2_bottom', x: -30, z: 128 },
      { id: 'ramp2_top', x: -30, z: 149 },
      { id: 't2_mid', x: -62, z: 158 },
      { id: 'ramp3_bottom', x: -72, z: 150 },
      { id: 'ramp3_top', x: -72, z: 170 },
      { id: 'peak', x: -78, z: 184 },
      { id: 'bunker_in', x: -60, z: 186 },
      // Plage
      { id: 'prom_w', x: -160, z: -119 },
      { id: 'prom_w2', x: -80, z: -119 },
      { id: 'prom_bar', x: -42, z: -119 },
      { id: 'prom_c', x: 0, z: -119 },
      { id: 'prom_e', x: 55, z: -119 },
      { id: 'prom_hut2', x: 95, z: -119 },
      { id: 'prom_e2', x: 120, z: -119 },
      { id: 'prom_far_e', x: 170, z: -119 },
      { id: 'pier_root', x: 0, z: -132 },
      { id: 'pier_end', x: 0, z: -165 },
      { id: 'bar_in', x: -42, z: -136 },
      { id: 'hut1_in', x: 55, z: -137 },
      { id: 'hut2_in', x: 95, z: -137 },
      // Aéroport
      { id: 'airport_gate', x: 99, z: 0 },
      { id: 'plaza', x: 120, z: 0 },
      { id: 'terminal_in', x: 120, z: 24 },
      { id: 'taxi_c', x: 148, z: 0 },
      { id: 'taxi_n', x: 148, z: 55 },
      { id: 'taxi_s', x: 148, z: -70 },
      { id: 'runway_mid', x: 172, z: 0 },
      { id: 'runway_n', x: 172, z: 70 },
      { id: 'runway_s', x: 172, z: -70 },
      { id: 'hangar_out', x: 140, z: -89 },
      { id: 'hangar_in', x: 116, z: -89 },
    ];

    const edges = [
      // Axe vertical
      ['vs_s', 'vs_s2'], ['vs_s2', 'vs_s3'], ['vs_s3', 'mid_north'], ['mid_north', 'vs_s4'],
      ['vs_s4', 'mid_doors'], ['mid_doors', 'center'], ['center', 'vs_n4'], ['vs_n4', 'vs_n3'], ['vs_n3', 'vs_n2'], ['vs_n2', 'vs_n'],
      // Axe horizontal
      ['hs_w', 'hs_w2'], ['hs_w2', 'hs_w3'], ['hs_w3', 'hs_w4'], ['hs_w4', 'center'],
      ['center', 'hs_e4'], ['hs_e4', 'hs_e3'], ['hs_e3', 'hs_e2'], ['hs_e2', 'hs_e'],
      // Entrepôt A
      ['site_a', 'site_a_front'], ['site_a', 'site_a_back'],
      ['site_a_front', 'short_a'], ['site_a_front', 'hs_e3'],
      ['short_a', 'hs_e4'], ['site_a_back', 'vs_s3'],
      // Kiosque + parking SE
      ['kiosk_out', 'kiosk_in'], ['kiosk_out', 'long_mid'],
      ['long_mid', 'hs_e2'], ['long_mid', 'hs_e'], ['long_mid', 'se_north'],
      ['br_se', 'se_east'], ['se_east', 'se_north'], ['se_north', 'hs_e'],
      // Appartements
      ['apt_north', 'apt_nw'], ['apt_nw', 'apt_wdoor'], ['apt_wdoor', 'apt_sw'],
      ['apt_sw', 'apt_vdoor'], ['apt_vdoor', 'apt_ne'], ['apt_ne', 'apt_se'],
      ['apt_sw', 'apt_west_out'], ['apt_west_out', 'hs_w2'], ['apt_north', 'hs_w3'],
      // Café
      ['cafe_west_out', 'cafe_in'], ['cafe_south_out', 'cafe_in'], ['cafe_north_out', 'cafe_in'],
      ['cafe_in', 'cafe_kdoor'], ['cafe_kdoor', 'cafe_kitchen'],
      ['cafe_west_out', 'hs_e4'], ['cafe_west_out', 'cafe_nw'], ['cafe_nw', 'cafe_north_out'],
      ['cafe_south_out', 'hs_e3'],
      // Résidence Est
      ['res_west_out', 'res_west_in'], ['res_south_out', 'res_west_in'],
      ['res_west_in', 'res_pdoor'], ['res_pdoor', 'res_east_in'], ['res_east_in', 'res_north_out'],
      ['res_west_out', 'res_sw'], ['res_sw', 'hs_e2'],
      // Entrepôt B
      ['b_tun_north', 'site_b'], ['site_b', 'site_b_back'],
      ['site_b_back', 'vs_n3'], ['b_tun_north', 'hs_w3'],
      ['b_tun_north', 'mid_west'], ['mid_west', 'vs_n4'],
      // Coins BR
      ['br_ne', 'vs_n'], ['br_ne', 'res_north_out'],
      ['br_nw', 'vs_n'], ['br_sw', 'hs_w'],
      // Sorties de ville
      ['vs_n', 'north_gate'], ['north_gate', 'hill_base'], ['hill_base', 'ramp1_top'],
      ['ramp1_top', 'ramp2_bottom'], ['ramp2_bottom', 'ramp2_top'], ['ramp2_top', 't2_mid'],
      ['t2_mid', 'ramp3_bottom'], ['ramp3_bottom', 'ramp3_top'], ['ramp3_top', 'peak'],
      ['peak', 'bunker_in'],
      ['vs_s', 'south_gate'], ['south_gate', 'prom_c'],
      ['prom_w', 'prom_w2'], ['prom_w2', 'prom_bar'], ['prom_bar', 'prom_c'], ['prom_c', 'prom_e'],
      ['prom_e', 'prom_hut2'], ['prom_hut2', 'prom_e2'], ['prom_e2', 'prom_far_e'],
      ['prom_c', 'pier_root'], ['pier_root', 'pier_end'],
      ['prom_bar', 'bar_in'], ['prom_e', 'hut1_in'], ['prom_hut2', 'hut2_in'],
      ['outpost', 'office_front'], ['office_front', 'prom_w'], ['office_front', 'office_in'],
      ['west_road', 'outpost'], ['west_gate', 'west_road'],
      ['hs_w', 'west_gate'],
      ['hs_e', 'east_gate'], ['east_gate', 'airport_gate'], ['airport_gate', 'plaza'],
      ['plaza', 'terminal_in'], ['plaza', 'taxi_c'],
      ['taxi_c', 'taxi_n'], ['taxi_c', 'taxi_s'], ['taxi_c', 'runway_mid'],
      ['runway_mid', 'runway_n'], ['runway_mid', 'runway_s'],
      ['runway_n', 'taxi_n'], ['taxi_s', 'hangar_out'], ['hangar_out', 'hangar_in'],
      ['prom_far_e', 'runway_s'],
    ];

    this.navNodes = nodes;
    this.navMap = new Map(nodes.map((n) => [n.id, { ...n, adj: [] }]));
    for (const [a, b] of edges) {
      if (!this.navMap.has(a) || !this.navMap.has(b)) {
        console.warn(`Nav edge invalide: ${a} -> ${b}`);
        continue;
      }
      this.navMap.get(a).adj.push(b);
      this.navMap.get(b).adj.push(a);
    }
  }

  getNearestNavNode(pos) {
    let best = null;
    let bestD = Infinity;
    for (const n of this.navNodes) {
      const dx = n.x - pos.x;
      const dz = n.z - pos.z;
      const d = dx * dx + dz * dz;
      if (d < bestD) {
        bestD = d;
        best = n.id;
      }
    }
    return best;
  }

  findPath(fromPos, targetNodeId) {
    const startId = this.getNearestNavNode(fromPos);
    if (!startId || !this.navMap.has(targetNodeId)) return [];
    if (startId === targetNodeId) {
      const n = this.navMap.get(targetNodeId);
      return [new THREE.Vector3(n.x, 0, n.z)];
    }

    const queue = [[startId]];
    const visited = new Set([startId]);
    while (queue.length) {
      const path = queue.shift();
      const cur = path[path.length - 1];
      if (cur === targetNodeId) {
        return path.map((id) => {
          const n = this.navMap.get(id);
          return new THREE.Vector3(n.x, 0, n.z);
        });
      }
      for (const next of this.navMap.get(cur).adj) {
        if (!visited.has(next)) {
          visited.add(next);
          queue.push([...path, next]);
        }
      }
    }
    return [];
  }

  // -------------------------------------------------------------------------
  // Optimisation : fusion des maillages statiques par matériau
  // Réduit le nombre de draw calls (plusieurs centaines -> quelques dizaines).
  // -------------------------------------------------------------------------

  _deinterleaveAttribute(attr) {
    if (!attr.isInterleavedBufferAttribute) return attr;
    const Ctor = attr.array ? attr.array.constructor : Float32Array;
    const arr = new Ctor(attr.count * attr.itemSize);
    for (let i = 0; i < attr.count; i++) {
      for (let c = 0; c < attr.itemSize; c++) {
        arr[i * attr.itemSize + c] = attr.getComponent(i, c);
      }
    }
    return new THREE.BufferAttribute(arr, attr.itemSize, attr.normalized);
  }

  _bakeStatic() {
    this.group.updateMatrixWorld(true);
    const buckets = new Map();
    const meshToKey = new Map();
    const meshes = [];
    const skipped = [];
    this.group.traverse((o) => { if (o.isMesh) meshes.push(o); });

    for (const mesh of meshes) {
      if (mesh.isSkinnedMesh || mesh.isInstancedMesh || Array.isArray(mesh.material)) {
        skipped.push(mesh);
        continue;
      }
      const geo = mesh.geometry;
      if (!geo || !geo.attributes || !geo.attributes.position) {
        skipped.push(mesh);
        continue;
      }
      if (geo.morphAttributes && Object.keys(geo.morphAttributes).length) {
        skipped.push(mesh);
        continue;
      }
      const shootable = this.shootMeshes.includes(mesh);
      const surface = mesh.userData?.surface || '';
      const attrsSig = Object.keys(geo.attributes).sort().map((k) => {
        const a = geo.attributes[k];
        const ctor = a.array ? a.array.constructor.name : 'x';
        return `${k}:${a.itemSize}:${a.normalized ? 1 : 0}:${ctor}`;
      }).join(',');
      const key = `${mesh.material.uuid}|${mesh.castShadow ? 1 : 0}|${mesh.receiveShadow ? 1 : 0}|${surface}|${shootable ? 1 : 0}|${geo.index ? 'i' : 'n'}|${attrsSig}`;

      let g;
      try {
        g = geo.clone();
        for (const name of Object.keys(g.attributes)) {
          g.setAttribute(name, this._deinterleaveAttribute(g.attributes[name]));
        }
        g.applyMatrix4(mesh.matrixWorld);
      } catch (e) {
        continue;
      }
      let b = buckets.get(key);
      if (!b) {
        b = {
          material: mesh.material,
          castShadow: mesh.castShadow,
          receiveShadow: mesh.receiveShadow,
          surface,
          shootable,
          geos: [],
          srcMeshes: [],
        };
        buckets.set(key, b);
      }
      b.geos.push(g);
      b.srcMeshes.push(mesh);
      meshToKey.set(mesh, key);
    }

    const mergedByKey = new Map();
    const fallbackKeys = new Set();
    for (const [key, b] of buckets) {
      let mergedGeo = null;
      if (b.geos.length === 1) {
        mergedGeo = b.geos[0];
      } else {
        try {
          mergedGeo = mergeGeometries(b.geos, false);
        } catch (e) {
          mergedGeo = null;
        }
        if (!mergedGeo) {
          fallbackKeys.add(key);
          for (const g of b.geos) g.dispose?.();
          continue;
        }
        for (const g of b.geos) g.dispose?.();
      }
      mergedGeo.computeBoundingBox();
      mergedGeo.computeBoundingSphere();
      const m = new THREE.Mesh(mergedGeo, b.material);
      m.castShadow = b.castShadow;
      m.receiveShadow = b.receiveShadow;
      m.matrixAutoUpdate = false;
      m.userData.surface = b.surface || undefined;
      mergedByKey.set(key, m);
    }

    // Remplace tout le contenu statique du groupe par les maillages fusionnés
    for (const c of [...this.group.children]) this.group.remove(c);
    for (const m of mergedByKey.values()) this.group.add(m);

    // Maillages non fusionnables (rare) : réattachés tels quels en coordonnées monde
    for (const mesh of skipped) {
      mesh.updateWorldMatrix(true, false);
      mesh.matrix.copy(mesh.matrixWorld);
      mesh.matrixAutoUpdate = false;
      mesh.matrixWorldNeedsUpdate = true;
      this.group.add(mesh);
    }
    for (const key of fallbackKeys) {
      const b = buckets.get(key);
      for (const mesh of b.srcMeshes) {
        mesh.updateWorldMatrix(true, false);
        mesh.matrix.copy(mesh.matrixWorld);
        mesh.matrixAutoUpdate = false;
        mesh.matrixWorldNeedsUpdate = true;
        this.group.add(mesh);
      }
    }

    // Remappe les références de raycast vers les maillages fusionnés
    const newShoot = new Set();
    for (const old of this.shootMeshes) {
      const key = meshToKey.get(old);
      if (!key) {
        newShoot.add(old);
        continue;
      }
      if (fallbackKeys.has(key)) {
        newShoot.add(old);
      } else {
        const mm = mergedByKey.get(key);
        if (mm) newShoot.add(mm);
      }
    }
    this.shootMeshes = [...newShoot];
  }

  getZoneName(pos) {
    for (const z of this.zones) {
      if (pos.x >= z.minX && pos.x <= z.maxX && pos.z >= z.minZ && pos.z <= z.maxZ) {
        return z.name;
      }
    }
    return 'Sable II';
  }

  getBombSiteAt(pos) {
    for (const s of this.bombSites) {
      const dx = pos.x - s.center.x;
      const dz = pos.z - s.center.z;
      if (dx * dx + dz * dz <= s.radius * s.radius) {
        return s;
      }
    }
    return null;
  }

  // -------------------------------------------------------------------------
  // Grille spatiale (broadphase) pour collisions, ligne de vue et tirs
  // -------------------------------------------------------------------------

  rebuildColliderGrid() {
    this._colliderGrid = new Map();
    const cell = this._gridCell;
    for (const c of this.colliders) {
      const ix0 = Math.floor(c.minX / cell);
      const ix1 = Math.floor(c.maxX / cell);
      const iz0 = Math.floor(c.minZ / cell);
      const iz1 = Math.floor(c.maxZ / cell);
      for (let ix = ix0; ix <= ix1; ix++) {
        for (let iz = iz0; iz <= iz1; iz++) {
          const key = ix * 100000 + iz;
          let bucket = this._colliderGrid.get(key);
          if (!bucket) {
            bucket = [];
            this._colliderGrid.set(key, bucket);
          }
          bucket.push(c);
        }
      }
    }
  }

  _collectCandidates(minX, maxX, minZ, maxZ, out) {
    const cell = this._gridCell;
    const mark = ++this._queryMark;
    const ix0 = Math.floor(minX / cell);
    const ix1 = Math.floor(maxX / cell);
    const iz0 = Math.floor(minZ / cell);
    const iz1 = Math.floor(maxZ / cell);
    for (let ix = ix0; ix <= ix1; ix++) {
      for (let iz = iz0; iz <= iz1; iz++) {
        const bucket = this._colliderGrid.get(ix * 100000 + iz);
        if (!bucket) continue;
        for (const c of bucket) {
          if (c._qmark === mark) continue;
          c._qmark = mark;
          out.push(c);
        }
      }
    }
    return out;
  }

  _segmentCandidates(x0, z0, x1, z1) {
    const cell = this._gridCell;
    const mark = ++this._queryMark;
    const out = [];
    const dx = x1 - x0;
    const dz = z1 - z0;
    const len = Math.hypot(dx, dz);
    const steps = Math.max(1, Math.ceil(len / (cell * 0.5)));
    for (let i = 0; i <= steps; i++) {
      const x = x0 + dx * i / steps;
      const z = z0 + dz * i / steps;
      const ix = Math.floor(x / cell);
      const iz = Math.floor(z / cell);
      for (let ax = ix - 1; ax <= ix + 1; ax++) {
        for (let az = iz - 1; az <= iz + 1; az++) {
          const bucket = this._colliderGrid.get(ax * 100000 + az);
          if (!bucket) continue;
          for (const c of bucket) {
            if (c._qmark === mark) continue;
            c._qmark = mark;
            out.push(c);
          }
        }
      }
    }
    return out;
  }

  rampHeightAt(x, z) {
    let h = 0;
    for (const r of this.ramps) {
      if (x < r.minX || x > r.maxX || z < r.minZ || z > r.maxZ) continue;
      const t = r.axis === 'z'
        ? (z - r.minZ) / (r.maxZ - r.minZ)
        : (x - r.minX) / (r.maxX - r.minX);
      const yy = r.h0 + (r.h1 - r.h0) * Math.max(0, Math.min(1, t));
      if (yy > h) h = yy;
    }
    return h;
  }

  // Résolution collision cylindre vs AABB + rampes (mouvement fluide + saut sur caisses)
  resolvePosition(pos, radius, height, velocityY) {
    let onGround = false;
    let groundY = 0;

    pos.x = Math.max(this.bounds.minX + radius, Math.min(this.bounds.maxX - radius, pos.x));
    pos.z = Math.max(this.bounds.minZ + radius, Math.min(this.bounds.maxZ - radius, pos.z));

    const rampY = this.rampHeightAt(pos.x, pos.z);
    const cands = this._collectCandidates(
      pos.x - radius - 0.5, pos.x + radius + 0.5,
      pos.z - radius - 0.5, pos.z + radius + 0.5, []
    );

    for (const c of cands) {
      const closestX = Math.max(c.minX, Math.min(pos.x, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
      const dx = pos.x - closestX;
      const dz = pos.z - closestZ;
      const distSq = dx * dx + dz * dz;

      if (distSq >= radius * radius) continue;

      // Est-on au-dessus de l'obstacle ?
      if (pos.y >= c.maxY - 0.35 && velocityY <= 0.5) {
        if (c.maxY > groundY) {
          groundY = c.maxY;
        }
        continue;
      }

      // Si on est vraiment en dessous de l'obstacle (linteau)
      if (pos.y + height <= c.minY + 0.05) {
        continue;
      }

      // Push horizontalement
      const dist = Math.sqrt(distSq);
      if (dist > 0.0001) {
        const push = radius - dist;
        pos.x += (dx / dist) * push;
        pos.z += (dz / dist) * push;
      } else {
        const left = pos.x - c.minX;
        const right = c.maxX - pos.x;
        const front = pos.z - c.minZ;
        const back = c.maxZ - pos.z;
        const m = Math.min(left, right, front, back);
        if (m === left) pos.x = c.minX - radius;
        else if (m === right) pos.x = c.maxX + radius;
        else if (m === front) pos.z = c.minZ - radius;
        else pos.z = c.maxZ + radius;
      }
    }

    if (rampY > groundY) groundY = rampY;

    if (pos.y <= groundY) {
      pos.y = groundY;
      onGround = true;
    } else if (
      rampY > 0 && rampY >= groundY - 0.01 && velocityY <= 0.5 &&
      pos.y <= rampY + 0.35 && pos.y >= rampY - 0.75
    ) {
      // Suit la pente de la rampe (montée / descente)
      pos.y = rampY;
      groundY = rampY;
      onGround = true;
    }

    return { onGround, groundY };
  }

  // Test de ligne de vue rapide (segment vs AABB) pour les bots
  hasLineOfSight(from, to) {
    const dirX = to.x - from.x;
    const dirY = to.y - from.y;
    const dirZ = to.z - from.z;
    const cands = this._segmentCandidates(from.x, from.z, to.x, to.z);

    for (const c of cands) {
      let tmin = 0;
      let tmax = 1;

      if (Math.abs(dirX) < 1e-6) {
        if (from.x < c.minX || from.x > c.maxX) continue;
      } else {
        let tx1 = (c.minX - from.x) / dirX;
        let tx2 = (c.maxX - from.x) / dirX;
        if (tx1 > tx2) [tx1, tx2] = [tx2, tx1];
        tmin = Math.max(tmin, tx1);
        tmax = Math.min(tmax, tx2);
        if (tmin > tmax) continue;
      }

      if (Math.abs(dirY) < 1e-6) {
        if (from.y < c.minY || from.y > c.maxY) continue;
      } else {
        let ty1 = (c.minY - from.y) / dirY;
        let ty2 = (c.maxY - from.y) / dirY;
        if (ty1 > ty2) [ty1, ty2] = [ty2, ty1];
        tmin = Math.max(tmin, ty1);
        tmax = Math.min(tmax, ty2);
        if (tmin > tmax) continue;
      }

      if (Math.abs(dirZ) < 1e-6) {
        if (from.z < c.minZ || from.z > c.maxZ) continue;
      } else {
        let tz1 = (c.minZ - from.z) / dirZ;
        let tz2 = (c.maxZ - from.z) / dirZ;
        if (tz1 > tz2) [tz1, tz2] = [tz2, tz1];
        tmin = Math.max(tmin, tz1);
        tmax = Math.min(tmax, tz2);
        if (tmin > tmax) continue;
      }

      if (tmin > 0.02 && tmin < 0.98) return false;
    }
    return true;
  }

  // Distance du premier obstacle solide le long d'un rayon (pour les tirs bots)
  raycastColliders(origin, dir, maxDist = 120) {
    const x1 = origin.x + dir.x * maxDist;
    const z1 = origin.z + dir.z * maxDist;
    const cands = this._segmentCandidates(origin.x, origin.z, x1, z1);
    let best = maxDist;
    for (const c of cands) {
      let tmin = 0;
      let tmax = best;
      let ok = true;
      if (Math.abs(dir.x) < 1e-8) {
        if (origin.x < c.minX || origin.x > c.maxX) ok = false;
      } else {
        let t1 = (c.minX - origin.x) / dir.x;
        let t2 = (c.maxX - origin.x) / dir.x;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (Math.abs(dir.y) < 1e-8) {
        if (origin.y < c.minY || origin.y > c.maxY) ok = false;
      } else {
        let t1 = (c.minY - origin.y) / dir.y;
        let t2 = (c.maxY - origin.y) / dir.y;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (Math.abs(dir.z) < 1e-8) {
        if (origin.z < c.minZ || origin.z > c.maxZ) ok = false;
      } else {
        let t1 = (c.minZ - origin.z) / dir.z;
        let t2 = (c.maxZ - origin.z) / dir.z;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (tmin > 0.001 && tmin < best) best = tmin;
    }
    return best;
  }
}
