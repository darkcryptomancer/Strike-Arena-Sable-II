// Zone périphérie / avant-poste ouest
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

  // -------------------------------------------------------------------------
  // Secteur OUEST : avant-poste, désert, rochers
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildOutskirts = function () {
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
  };
