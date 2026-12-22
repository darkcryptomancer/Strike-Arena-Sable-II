// Anneau extérieur : boucle routière au-delà de la vieille enceinte, dunes nord,
// zone cargo est, canyon ouest et côte sud. Aucun asset lourd : kits low-poly existants.
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

TacticalMap.prototype._buildOuterRing = function () {
  const road = { collide: false, castShadow: false, radar: false };

  // ===== BOUCLE ROUTIÈRE (nord / est / ouest) =====
  this._addBox(0, 0.008, 225, 456, 0.02, 14, 'asphalt', road);
  this._addBox(225, 0.008, 55, 14, 0.02, 340, 'asphalt', road);
  this._addBox(-225, 0.008, 55, 14, 0.02, 340, 'asphalt', road);
  for (let x = -210; x <= 210; x += 12) {
    if (Math.abs(x) < 8) continue;
    this._addMark(x, 225, 3.0, 0.16, 'markYellow');
  }
  for (let z = -105; z <= 215; z += 12) {
    this._addMark(225, z, 0.16, 3.0, 'markYellow');
    this._addMark(-225, z, 0.16, 3.0, 'markYellow');
  }
  for (const [lx, lz, ry] of [[-140, 218, 0], [140, 218, 0], [218, 100, -Math.PI / 2], [218, -60, -Math.PI / 2], [-218, 100, Math.PI / 2], [-218, -60, Math.PI / 2]]) {
    this._addToonLamp(lx, lz, ry);
  }

  // ===== DUNES NORD : désert rocheux, relais, tour de guet =====
  for (const [rx, rz, key, len, ry] of [
    [70, 216, 'q_rock_1', 5.0, 0.4], [-80, 214, 'q_rock_3', 6.2, 1.1], [150, 210, 'q_rock_2', 4.4, 0.7],
    [-160, 212, 'q_rock_1', 5.4, 0.2], [10, 248, 'q_rock_3', 7.0, 0.9], [205, 240, 'q_rock_2', 5.0, 0.5],
    [-205, 242, 'q_rock_1', 6.0, 1.3], [120, 246, 'q_rock_2', 4.0, 0.1],
  ]) {
    this._addProp(key, rx, rz, { targetLen: len, rotY: ry, tag: 'rock', surface: 'stone' });
  }
  // Poste de relais
  this._roomShell(40, 238, 10, 8, 3.4, 'wallPlaster', {
    s: [door(40, 2.0)],
    n: [win(40, 1.4)],
    w: [win(238, 1.4)],
    e: [win(238, 1.4)],
  });
  this._addBox(43, 0, 236.5, 1.2, 0.8, 1.0, 'crateDark', { radar: false });
  this._addBox(37, 0, 240.5, 1.6, 1.2, 1.4, 'crate', { radar: false });
  this._addCeilingLamp(40, 238, 3.2);
  this._addSign('RELAIS NORD', 40, 2.7, 233.78, Math.PI, 'rgba(28,32,38,0.92)', '#e6f4ff', '#5ca9e6', 0.55);
  this._addTower(-60, 232);
  for (const [px, pz, ph] of [[-58, 224, 0.75], [56, 222, 0.7], [-120, 230, 0.8], [180, 232, 0.65]]) {
    this._addPlant(px, pz, 0.05, ph, px * 0.2);
  }
  this._addProp('toon_sack', -30, 220, { targetLen: 3.35, rotY: 0, tag: 'sandbag' });
  this._addProp('toon_barrel', -27, 221.5, { targetH: 1.12, rotY: 0.4, tag: 'barrel' });
  this._addModelCar('car_truck', -100, 216, true);
  this._addProp('toon_broken_car', 100, 219, { targetLen: 4.8, rotY: 0.4, tag: 'car', surface: 'metal' });
  this._addProp('toon_tires', 96, 222, { rotY: 0.9, tag: 'tires' });
  for (const [cx, cz] of [[-30, 246], [86, 240], [-186, 228], [170, 244], [-10, 212]]) this._addCactus(cx, cz);
  for (const [tx, tz, tk, th] of [[-140, 240, 'q_dead_2', 6.0], [196, 218, 'q_twisted_1', 5.6], [-196, 216, 'palm', 4.6], [20, 210, 'q_pine_1', 5.8]]) {
    this._addTree(tx, tz, tk, th);
  }
  for (const [gx, gz, key, gh] of [
    [-190, 222, 'q_grass_dry_tall', 0.75], [-110, 240, 'q_grass_dry_short', 0.5], [30, 244, 'q_grass_dry_tall', 0.72],
    [90, 228, 'q_grass_dry_short', 0.52], [160, 236, 'q_grass_dry_tall', 0.78], [-40, 214, 'q_grass_dry_short', 0.5],
  ]) {
    this._addGrass(key, gx, gz, gh, 0.05, gx * 0.17);
  }

  // ===== ZONE CARGO EST : entrepôt, conteneurs, fret =====
  this._roomShell(245, 60, 14, 12, 4.2, 'wallPlaster', {
    w: [door(60, 2.2)],
    n: [win(245, 1.8)],
    s: [win(245, 1.8)],
  });
  this._addBox(249, 0, 57, 1.8, 1.4, 1.8, 'crate', { radar: false });
  this._addBox(249, 0, 63, 1.4, 0.8, 1.4, 'crateDark', { radar: false });
  this._addCeilingLamp(245, 60, 4.0);
  this._addSign('CARGO', 237.78, 3.1, 60, -Math.PI / 2, 'rgba(120,70,25,0.92)', '#fff2d6', '#e5a93c', 0.5);

  this._addContainer(212, 10, true, 'containerBlue');
  this._addContainer(212, -14, true, 'containerRed');
  this._addContainer(240, -24, false, 'containerGreen');
  this._addContainer(244, -38, false, 'containerRust');
  this._addBox(214, 2.6, -14, 2.2, 1.4, 3.6, 'containerRust', { tag: 'container', radar: false });
  this._addProp('toon_container_long', 246, 90, { targetLen: 5.6, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });
  this._addModelCar('car_truck', 238, 20, true);
  this._addModelCar('car_van', 236, -50, true);
  for (const [bx, bz] of [[210, 30], [211, -2], [247, 12], [246, -8]]) this._addBarrel(bx, bz, Math.random() < 0.5 ? 'barrelRed' : 'barrelBlue');
  for (const [pk, px, pz, cl] of [
    ['toon_pallet', 214, 44, { targetLen: 1.7, rotY: 0.2, tag: 'pallet' }],
    ['toon_pallet', 216, 46.5, { targetLen: 1.7, rotY: 1.1, tag: 'pallet' }],
    ['toon_crate', 212, -60, { targetH: 1.1, rotY: 0.3, tag: 'crate' }],
    ['toon_box_2', 214, -62, { targetLen: 1.2, rotY: 0.6, tag: 'box' }],
    ['toon_barrier_single', 218, 130, { rotY: -Math.PI / 2, tag: 'barrier', surface: 'metal' }],
    ['toon_barrier_single', 218, 132.1, { rotY: -Math.PI / 2 + 0.1, tag: 'barrier', surface: 'metal' }],
    ['toon_trash', 240, 100, { rotY: Math.PI / 2, tag: 'dumpster' }],
    ['toon_cone', 214, 24, { rotY: 0.3, collide: false, tag: 'cone' }],
  ]) {
    this._addProp(pk, px, pz, cl);
  }
  for (const [tx, tz, tk, th] of [[206, 140, 'palm', 4.6], [252, -60, 'q_twisted_2', 6.2], [206, -80, 'q_dead_1', 5.6]]) {
    this._addTree(tx, tz, tk, th);
  }

  // ===== CANYON OUEST : formations rocheuses, camp de bric-à-brac =====
  for (const [rx, rz, key, len, ry] of [
    [-240, 30, 'q_rock_3', 8.0, 0.3], [-236, 8, 'q_rock_1', 6.5, 1.2], [-246, -14, 'q_rock_2', 7.2, 0.8],
    [-238, -44, 'q_rock_3', 8.6, 1.5], [-242, -70, 'q_rock_1', 6.0, 0.2], [-234, 52, 'q_rock_2', 5.4, 0.9],
    [-250, 44, 'q_rock_1', 7.0, 1.8], [-232, 120, 'q_rock_3', 6.4, 0.6], [-248, 160, 'q_rock_2', 7.4, 1.1],
  ]) {
    this._addProp(key, rx, rz, { targetLen: len, rotY: ry, tag: 'rock', surface: 'stone' });
  }
  this._addProp('toon_structure_1', -245, -20, { rotY: Math.PI / 2, tag: 'building', surface: 'metal' });
  this._addWaterTower(-246, -78);
  this._addProp('toon_broken_car', -230, -45, { targetLen: 4.8, rotY: 1.2, tag: 'car', surface: 'metal' });
  this._addProp('toon_barrel_spilled', -232, -40, { rotY: 0.5, tag: 'barrel', collide: false });
  this._addProp('toon_tires', -228, -36, { rotY: 0.4, tag: 'tires' });
  this._addProp('toon_container_small', -252, -55, { targetLen: 3.0, rotY: Math.PI / 2, tag: 'container', surface: 'metal' });
  this._addProp('toon_tank', -236, 70, { targetLen: 5.0, rotY: 0.35, tag: 'tank', surface: 'metal' });
  this._addProp('toon_gastank', -228, 74, { targetH: 1.5, rotY: 0.3, tag: 'gastank' });
  this._addBarrel(-232, -22, 'barrelRed');
  this._addBarrel(-231, -23.4, 'barrelBlue');
  this._addBarrel(-228, 66, 'barrelGreen');
  this._addProp('toon_sack_small', -226, 60, { targetLen: 2.5, rotY: Math.PI / 2, tag: 'sandbag' });
  this._addModelCar('car_suv', -238, 100, true);
  for (const [cx, cz] of [[-236, 140], [-228, 180], [-214, -90], [-250, 96]]) this._addCactus(cx, cz);
  for (const [tx, tz, tk, th] of [[-240, 190, 'q_twisted_1', 6.6], [-230, -100, 'palm', 4.6], [-252, 130, 'q_dead_2', 6.0]]) {
    this._addTree(tx, tz, tk, th);
  }
  for (const [gx, gz, key, gh] of [
    [-238, 56, 'q_grass_dry_tall', 0.78], [-230, 12, 'q_grass_dry_short', 0.5], [-244, -34, 'q_grass_dry_tall', 0.75],
    [-236, 112, 'q_grass_dry_short', 0.55], [-246, 172, 'q_grass_dry_tall', 0.72],
  ]) {
    this._addGrass(key, gx, gz, gh, 0.05, gx * 0.13);
  }

  // ===== CÔTE SUD : bateaux au large et palmiers côtiers =====
  this._addModelBoat('boat_sail', -120, -225, 0.5, 5.6);
  this._addModelBoat('boat_row', 80, -240, 1.2, 3.2);
  this._addModelBoat('boat_speed', 160, -222, -0.3, 4.8);
  for (const [tx, tz, th] of [[-220, -138, 4.6], [222, -141, 4.4], [-235, -132, 4.8], [238, -133, 4.6]]) {
    this._addTree(tx, tz, 'palm', th);
  }
  for (const [bx, bz, rh] of [[-226, -128, 0.4], [228, -126, 1.4], [-244, -124, 2.4]]) {
    this._addQuatBush('q_bush_flowers', bx, bz, 0.05, 1.15, rh);
  }

  // ===== COINS NORD-OUEST / NORD-EST : repères =====
  this._addProp('q_rock_2', 232, 200, { targetLen: 5.4, rotY: 0.5, tag: 'rock', surface: 'stone' });
  this._addProp('q_rock_1', -232, 196, { targetLen: 5.8, rotY: 1.2, tag: 'rock', surface: 'stone' });
  this._addTree(232, 180, 'palm_tall', 5.2);
  this._addTree(-234, 184, 'palm', 4.6);
};
