// Nouveaux quartiers bâtis avec les kits GLB CC0 (Kenney via shooter-asset-library)
// Ce module étend TacticalMap.prototype ; il est importé par world/map/index.js.
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

// Pose une grille de rues : carrefours + segments entre carrefours,
// sans aucun chevauchement de surfaces (évite le z-fighting).
TacticalMap.prototype._addStreetGrid = function (xs, zs, width = 7, opts = {}) {
  const y = opts.y ?? 0.002;
  const h = opts.h ?? 0.02;
  const o = { collide: false, castShadow: false, radar: false };
  for (let i = 0; i < xs.length; i++) {
    for (let j = 0; j < zs.length; j++) {
      this._addBox(xs[i], y, zs[j], width, h, width, 'asphalt', o); // carrefour
    }
  }
  for (let j = 0; j < zs.length; j++) {
    for (let i = 0; i + 1 < xs.length; i++) {
      const len = xs[i + 1] - xs[i] - width;
      if (len > 0) this._addBox((xs[i] + xs[i + 1]) / 2, y, zs[j], len, h, width, 'asphalt', o);
    }
  }
  for (let i = 0; i < xs.length; i++) {
    for (let j = 0; j + 1 < zs.length; j++) {
      const len = zs[j + 1] - zs[j] - width;
      if (len > 0) this._addBox(xs[i], y, (zs[j] + zs[j + 1]) / 2, width, h, len, 'asphalt', o);
    }
  }
};

TacticalMap.prototype._buildKitDistricts = function () {
  // Pose un modèle du kit à une hauteur cible donnée (échelle proportionnelle).
  const put = (key, x, z, targetH, rotY = 0, tag = 'building') =>
    this._addProp(key, x, z, { targetH, rotY, tag, surface: 'stone' });

  const SHOP_KEYS = ['bld_shop_a', 'bld_shop_b', 'bld_shop_c', 'bld_shop_d', 'bld_shop_e', 'bld_shop_f', 'bld_shop_g', 'bld_shop_h'];
  const HOUSE_KEYS = ['bld_house_a', 'bld_house_b', 'bld_house_c', 'bld_house_d', 'bld_house_e', 'bld_house_f', 'bld_house_g', 'bld_house_h', 'bld_house_i', 'bld_house_j'];
  const FACTORY_KEYS = ['bld_factory_a', 'bld_factory_b', 'bld_factory_c', 'bld_factory_d', 'bld_factory_e', 'bld_factory_f'];

  // -------------------------------------------------------------------------
  // 0. Centre-ville : dalle urbaine (le sol de la vieille ville n'est plus en
  //    sable), les routes existantes restent au-dessus.
  // -------------------------------------------------------------------------
  this._addBox(0, 0.004, 0, 158, 0.006, 174, 'sidewalk', { collide: false, castShadow: false, radar: false });

  // -------------------------------------------------------------------------
  // 1. Front de mer : boutiques alignées entre la vieille ville et la plage
  //    (la route du sud à x = 0 et la promenade restent libres)
  // -------------------------------------------------------------------------
  const shopXs = [-74, -52, -30, 24, 46, 68];
  shopXs.forEach((x, i) => {
    if (i === 1 || i === 4) {
      // Boutique habitable (intérieur + porte côté trottoir nord)
      this._roomShell(x, -102, 12, 10, 7.5, 'wallAccent',
        { n: [door(x), win(x - 3.2), win(x + 3.2)], s: [win(x)] },
        { tag: 'shop' });
    } else {
      put(SHOP_KEYS[i % SHOP_KEYS.length], x, -102, 13 + (i % 3) * 2, i < 3 ? 0 : Math.PI, 'shop');
    }
  });
  const walkOpts = { collide: false, castShadow: false, radar: false };
  for (const z of [-96, -108]) {
    this._addBox(-42.5, 0.02, z, 65, 0.07, 3, 'sidewalk', walkOpts);
    this._addBox(42.5, 0.02, z, 65, 0.07, 3, 'sidewalk', walkOpts);
  }
  this._addLamp(-60, -104, 0, 1);
  this._addLamp(36, -104, 0, 1);

  // -------------------------------------------------------------------------
  // 2. Quartier ouest : grille de rues résidentielle (nord) et industrielle
  //    (sud), de part et d'autre de l'avant-poste existant.
  // -------------------------------------------------------------------------
  const GRID_X = [-178, -134, -90];

  // --- Nord : maisons de banlieue ---
  const resZ = [38, 80];
  this._addStreetGrid(GRID_X, resZ, 7);
  let hi = 0;
  for (let i = 0; i + 1 < GRID_X.length; i++) {
    for (let j = 0; j + 1 < resZ.length; j++) {
      const cx = (GRID_X[i] + GRID_X[i + 1]) / 2;
      const cz = (resZ[j] + resZ[j + 1]) / 2;
      for (const [ox, oz] of [[-10, -10], [10, -10], [-10, 10], [10, 10]]) {
        put(HOUSE_KEYS[hi % HOUSE_KEYS.length], cx + ox, cz + oz, 9.5 + (hi % 4) * 0.8, (hi % 4) * (Math.PI / 2), 'house');
        hi++;
      }
      // Cour intérieure : arbres et jardinières
      this._addTree(cx, cz, 'tree', 5.5);
      this._addTree(cx - 4, cz + 3, 'q_common_1', 4.5);
      this._addProp('planter_wood', cx + 4, cz - 3, { targetH: 1.2, rotY: 0, tag: 'planter' });
    }
  }
  // Jardins le long des avenues
  for (const x of [-160, -120, -96]) {
    this._addProp('planter_wood', x, 38, { targetH: 1.2, rotY: 0, tag: 'planter' });
    this._addProp('planter_wood', x, 80, { targetH: 1.2, rotY: 0, tag: 'planter' });
  }
  // Lampadaires aux carrefours
  for (const x of GRID_X) {
    for (const z of resZ) this._addLamp(x + 4.5, z + 4.5, -1, -1);
  }

  // --- Sud : zone industrielle ---
  const indZ = [-98, -56];
  this._addStreetGrid(GRID_X, indZ, 8);
  let fi = 0;
  for (let i = 0; i + 1 < GRID_X.length; i++) {
    for (let j = 0; j + 1 < indZ.length; j++) {
      const cx = (GRID_X[i] + GRID_X[i + 1]) / 2;
      const cz = (indZ[j] + indZ[j + 1]) / 2;
      put(FACTORY_KEYS[fi % FACTORY_KEYS.length], cx - 9, cz, 13 + (fi % 3) * 2, (fi % 2) * Math.PI, 'factory');
      put(FACTORY_KEYS[(fi + 2) % FACTORY_KEYS.length], cx + 10, cz + 3, 11 + (fi % 2) * 2, ((fi + 1) % 2) * Math.PI, 'factory');
      fi += 2;
    }
  }
  // Dalle béton sous la zone industrielle (au-dessus des taches de sol, sous les rues)
  this._addBox(-134, 0.007, -77, 86, 0.004, 40, 'floorConcrete', { collide: false, castShadow: false, radar: false });
  // Décors industriels
  this._addProp('fac_pipe', -120, -60, { targetH: 3.2, rotY: 0, tag: 'pipe', surface: 'metal' });
  this._addProp('fac_hopper', -104, -88, { targetH: 4.5, rotY: 0.4, tag: 'hopper', surface: 'metal' });
  this._addProp('toon_container_small', -150, -88, { targetLen: 4, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });

  // -------------------------------------------------------------------------
  // 3. Parc industriel nord-est (à l'est de la colline T1)
  // -------------------------------------------------------------------------
  const neX = [46, 88];
  const neZ = [106, 148, 190];
  this._addStreetGrid(neX, neZ, 8);
  let ni = 0;
  for (let i = 0; i + 1 < neX.length; i++) {
    for (let j = 0; j + 1 < neZ.length; j++) {
      const cx = (neX[i] + neX[i + 1]) / 2;
      const cz = (neZ[j] + neZ[j + 1]) / 2;
      put(FACTORY_KEYS[ni % FACTORY_KEYS.length], cx, cz - 10, 13 + (ni % 3) * 2.5, (ni % 2) * Math.PI, 'factory');
      put(FACTORY_KEYS[(ni + 3) % FACTORY_KEYS.length], cx, cz + 10, 11 + (ni % 2) * 2, ((ni + 1) % 2) * Math.PI, 'factory');
      ni += 2;
    }
  }
  this._addProp('toon_container_long', 50, 185, { targetLen: 6, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });

  // -------------------------------------------------------------------------
  // 4. Tours pour la silhouette de la ville (skyline)
  // -------------------------------------------------------------------------
  const towers = [
    ['bld_tower_a', -126, 24, 24],
    ['bld_tower_b', -102, -30, 20],
    ['bld_tower_c', -186, 50, 18],
    ['bld_tower_d', 96, 100, 22],
    ['bld_tower_e', -96, -122, 16],
  ];
  for (const [key, x, z, h] of towers) put(key, x, z, h, 0, 'tower');

  // -------------------------------------------------------------------------
  // 5. Château d'eau : réservoir posé sur la plateforme existante
  // -------------------------------------------------------------------------
  const wt = this._addProp('toon_watertank', -72, 82, { targetH: 3.6, baseY: 5.0, rotY: 0.3, tag: 'watertank' });
  if (!wt) {
    // Repli si le GLB n'est pas chargé
    this._addBox(-72, 5, 82, 2.6, 2.4, 2.6, 'metal', { radar: false });
  }

  // -------------------------------------------------------------------------
  // 6. Véhicules garés le long des rues
  // -------------------------------------------------------------------------
  const car = (key, x, z, rotY, h) =>
    this._addProp(key, x, z, { targetH: h, rotY, tag: 'car', surface: 'metal' });
  car('car_sedan', -160, 33, 0, 1.5);
  car('car_suv', -120, 33, 0, 1.6);
  car('car_van', -96, 34, Math.PI / 2, 1.8);
  car('car_taxi', 112, -22, 0, 1.5);
  car('car_police', 120, -44, Math.PI / 2, 1.5);
  car('car_truck', -110, -100, Math.PI / 2, 2.4);
  car('car_van', -20, -104, Math.PI / 2, 1.8);
  car('car_suv', 46, -92, 0, 1.6);

  // -------------------------------------------------------------------------
  // 7. Faubourg nord : deux rangées de maisons le long d'une avenue, entre la
  //    vieille ville et les collines (comble la grande zone vide).
  // -------------------------------------------------------------------------
  this._addBox(-95, 0.01, 106, 100, 0.02, 8, 'asphalt', { collide: false, castShadow: false, radar: false });
  let nwi = 0;
  for (let x = -140; x <= -50; x += 22) {
    put(HOUSE_KEYS[nwi % HOUSE_KEYS.length], x, 96, 9.5 + (nwi % 3), Math.PI, 'house');
    if (nwi % 2 === 0) {
      // Maison habitable : porte côté avenue, fenêtres
      this._roomShell(x, 116, 10, 9, 7, 'wallPlaster',
        { s: [door(x), win(x - 2.8), win(x + 2.8)], n: [win(x)], e: [], w: [] },
        { tag: 'house' });
    } else {
      put(HOUSE_KEYS[(nwi + 3) % HOUSE_KEYS.length], x, 116, 9 + (nwi % 3), 0, 'house');
    }
    nwi++;
  }
  for (const x of [-140, -104, -68]) this._addLamp(x, 106, 0, 1);
};
