// Matériaux, textures et éclairage du monde
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';
import { createSkyTexture } from './textures.js';
import { mat } from '../../entities/weapons/helpers.js';

TacticalMap.prototype._cloneTex = function (tex, rx, ry) {
    const t = tex.clone();
    t.needsUpdate = true;
    t.wrapS = THREE.RepeatWrapping;
    t.wrapT = THREE.RepeatWrapping;
    t.repeat.set(rx, ry);
    // Filtrage anisotrope : sans ça les textures de mur/toit scintillent
    // (clignotement) dès qu'on les regarde de biais ou en mouvement.
    t.anisotropy = 8;
    return t;
  };

TacticalMap.prototype._flatMat = function (color, opts = {}) {
    return new THREE.MeshStandardMaterial({
      color,
      roughness: opts.roughness ?? 0.92,
      metalness: opts.metalness ?? 0.03,
    });
  };

TacticalMap.prototype._makeMat = function (key, rx = 1, ry = 1, opts = {}) {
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
  };

TacticalMap.prototype._cachedMat = function (key, rx, ry, opts = {}) {
    const ck = `${key}|${rx}|${ry}|${opts.roughness ?? ''}|${opts.metalness ?? ''}|${opts.tint ?? ''}|${opts.normalScale ?? ''}`;
    let m = this._matCacheMap.get(ck);
    if (!m) {
      m = this._makeMat(key, rx, ry, opts);
      this._matCacheMap.set(ck, m);
    }
    return m;
  };

TacticalMap.prototype._initMaterials = function () {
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
      // Voirie & extérieur (couleurs unies : le type de sol donne la couleur)
      sandGround: this._flatMat(0xd8c39d, { roughness: 0.97 }),
      concreteFlat: this._flatMat(0xb0a89a, { roughness: 0.93 }),
      asphalt: this._flatMat(0x565a60, { roughness: 0.97 }),
      sidewalk: this._flatMat(0xb8b1a2, { roughness: 0.94 }),
      roof: this._makeMat('floor_concrete', 5, 5, { roughness: 0.95, tint: 0x968c80, fallback: 0x968c80 }),
      ceiling: new THREE.MeshStandardMaterial({ color: 0xd8d0c0, roughness: 0.95, emissive: 0x3d382f }),
      floorInterior: this._flatMat(0xbfb7a7, { roughness: 0.9 }),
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
      // Vitre de fenêtre cassable (bâtiments)
      windowGlass: new THREE.MeshStandardMaterial({
        color: 0xaad8e6,
        roughness: 0.08,
        metalness: 0.2,
        transparent: true,
        opacity: 0.28,
        depthWrite: false,
        side: THREE.DoubleSide,
      }),
      tire: new THREE.MeshStandardMaterial({ color: 0x15171a, roughness: 0.95, metalness: 0.05 }),
      containerBlue: this._makeMat('metal_plate', 4, 1, { roughness: 0.62, metalness: 0.12, tint: 0x4f86ab, fallback: 0x4f86ab }),
      containerRed: this._makeMat('metal_plate', 4, 1, { roughness: 0.64, metalness: 0.12, tint: 0xa84b3d, fallback: 0xa84b3d }),
      containerGreen: this._makeMat('metal_plate', 4, 1, { roughness: 0.64, metalness: 0.12, tint: 0x4f7d55, fallback: 0x4f7d55 }),
      containerRust: this._makeMat('metal_plate', 4, 1, { roughness: 0.8, metalness: 0.1, tint: 0x946b47, fallback: 0x946b47 }),
      dumpster: this._makeMat('metal_plate', 2, 1, { roughness: 0.72, metalness: 0.12, tint: 0x466a55, fallback: 0x466a55 }),
      lampPole: new THREE.MeshStandardMaterial({ color: 0x3a4046, roughness: 0.5, metalness: 0.6 }),
      lampGlow: new THREE.MeshBasicMaterial({ color: 0xfff0c4 }),
      markWhite: new THREE.MeshBasicMaterial({ color: 0xd9d6c8, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -24 }),
      markYellow: new THREE.MeshBasicMaterial({ color: 0xc9b56a, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -24 }),
      woodDark: new THREE.MeshStandardMaterial({ color: 0x5a4128, roughness: 0.9 }),
      leaf: new THREE.MeshStandardMaterial({ color: 0x4f7a3f, roughness: 0.9 }),
      awningRed: new THREE.MeshStandardMaterial({ color: 0xa34a3a, roughness: 0.85 }),
      awningBlue: new THREE.MeshStandardMaterial({ color: 0x355f7a, roughness: 0.85 }),
      awningOchre: new THREE.MeshStandardMaterial({ color: 0xb0853c, roughness: 0.85 }),
      towerRoof: new THREE.MeshStandardMaterial({ color: 0x5d6b66, roughness: 0.8 }),
      // Nouveaux matériaux (grande carte)
      water: new THREE.MeshStandardMaterial({ color: 0x2f7392, roughness: 0.18, metalness: 0.25, transparent: true, opacity: 0.86 }),
      // Eau profonde repoussée dans le depth buffer : l'eau peu profonde (plus
      // haute) gagne toujours le test de profondeur, même vue de loin.
      waterDeep: new THREE.MeshStandardMaterial({ color: 0x1f5875, roughness: 0.2, metalness: 0.2, transparent: true, opacity: 0.92, polygonOffset: true, polygonOffsetFactor: 0, polygonOffsetUnits: 2 }),
      // Écume tirée vers l'avant : elle reste au-dessus de l'eau quel que soit
      // l'ordre de tri des objets transparents.
      foam: new THREE.MeshBasicMaterial({ color: 0xdceff2, transparent: true, opacity: 0.62, polygonOffset: true, polygonOffsetFactor: 0, polygonOffsetUnits: -2 }),
      wetSand: new THREE.MeshStandardMaterial({ color: 0x9c8a68, roughness: 0.55 }),
      deckWood: this._makeMat('crate_wood', 4, 1, { roughness: 0.85, tint: 0xc9a97a, fallback: 0x9a7a4e }),
      deckWoodDark: this._makeMat('crate_wood', 2, 1, { roughness: 0.9, tint: 0x8a6f4c, fallback: 0x6f5638 }),
      rock: this._makeMat('wall_sandstone', 2, 1, { roughness: 0.95, tint: 0x9a8a78 }),
      hillTop: this._flatMat(0xc0ab88, { roughness: 0.97 }),
      cliff: this._makeMat('wall_sandstone', 4, 2, { roughness: 0.95, tint: 0xb09a78 }),
      planeBody: new THREE.MeshStandardMaterial({ color: 0xd9dde0, roughness: 0.4, metalness: 0.35 }),
      planeStripe: new THREE.MeshStandardMaterial({ color: 0xb23a32, roughness: 0.5, metalness: 0.2 }),
      planeDark: new THREE.MeshStandardMaterial({ color: 0x20262c, roughness: 0.5, metalness: 0.4 }),
      runwayMark: new THREE.MeshBasicMaterial({ color: 0xe8e6dc, polygonOffset: true, polygonOffsetFactor: -1, polygonOffsetUnits: -24 }),
      // Variations de sol (couleurs unies)
      groundGrass: this._flatMat(0x7a9455, { roughness: 0.96 }),
      groundDirt: this._flatMat(0x9a7a55, { roughness: 0.97 }),
      groundGravel: this._flatMat(0xa39d90, { roughness: 0.95 }),
      groundRock: this._flatMat(0x8f897d, { roughness: 0.96 }),
    };

    // Ordre de superposition des calques plats posés sur le sol, du plus bas au
    // plus haut. Ce décalage de profondeur DOIT suivre exactement l'ordre réel
    // des hauteurs : sinon, à distance, la surface « prioritaire » s'inverse et
    // les textures clignotent (z-fighting). Marge de 4 unités par couche (la
    // profondeur interpolée sur les grands triangles varie de quelques unités).
    //   1. taches de sol (y ≈ 0,006)   2. dalles / trottoirs (y ≈ 0,01)
    //   3. béton (parkings, dalles)    4. routes (y ≈ 0,02-0,037)
    //   5. sols intérieurs (y ≈ 0,03)  puis les marquages au sol (-24).
    const layers = [
      ['groundGrass', 1], ['groundDirt', 1], ['groundGravel', 1], ['groundRock', 1],
      ['sidewalk', 2],
      ['concreteFlat', 3],
      ['asphalt', 4],
      ['floorInterior', 5],
    ];
    for (const [key, level] of layers) {
      const m = this.matCache[key];
      if (!m) continue;
      m.polygonOffset = true;
      m.polygonOffsetFactor = 0;
      m.polygonOffsetUnits = -level * 4;
    }

    // Les taches de sol se chevauchent entre elles (formes organiques) et sont
    // toutes à la même hauteur : sans profondeur écrite, elles se recouvrent
    // dans l'ordre de dessin (déterministe) au lieu de clignoter (z-fighting).
    for (const key of ['groundGrass', 'groundDirt', 'groundGravel', 'groundRock']) {
      const m = this.matCache[key];
      if (m) m.depthWrite = false;
    }
  };

TacticalMap.prototype._buildSkyAndLighting = function () {
    const skyGeo = new THREE.SphereGeometry(560, 32, 16);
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
    const d = 46;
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
  };
