// Zone plage : bar, cabanes, ponton et bateaux
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

  // -------------------------------------------------------------------------
  // Zone PLAGE (sud) : promenade, sable, mer, paillotes, bar, ponton
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildBeachZone = function () {
    // Mer (au-dessus du sol, eau peu profonde) + écume
    this._addBox(0, 0.04, -205, 560, 0.05, 110, 'water', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.02, -235, 560, 0.05, 50, 'waterDeep', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.1, -150.1, 560, 0.01, 1.4, 'foam', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(0, 0.012, -151.4, 560, 0.02, 2.8, 'wetSand', { collide: false, castShadow: false, radar: false });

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
    // Échelle extérieure (mur sud) → toit
    this._addLadder(-49, -144, 0, -1, 3.8);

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
  };
