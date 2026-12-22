// Zone collines en terrasses reliées par des rampes
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

  // -------------------------------------------------------------------------
  // Zone COLLINES (nord) : terrasses + rampes praticables, bunker, belvédère
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildHillsZone = function () {
    const hillOpts = { tag: 'hill', radar: false };
    // Terrasses (plateaux) — colliders pleins, sommets praticables
    this._addBox(-55, 0, 160, 190, 2.2, 72, 'cliff', hillOpts);   // T1 : x[-150,40], z[124,196]
    this._addBox(-70, 0, 171, 100, 4.4, 50, 'cliff', hillOpts);   // T2 : x[-120,-20], z[146,196]
    this._addBox(-72.5, 0, 182, 55, 6.6, 28, 'cliff', hillOpts);  // T3 : x[-100,-45], z[168,196]

    // Habillage sable/roche des sommets : posés AU-DESSUS du dessus des boîtes
    // de falaise (2.2 / 4.4 / 6.6). Avant, ils étaient à 2.12 / 4.32 / 6.52
    // (soit 1 cm SOUS le sommet) : le dessus de la falaise masquait le sable et
    // les deux surfaces z-fightingaient à distance (plaques claires qui
    // clignotaient sur les terrasses).
    const capOpts = { collide: false, shootable: false, radar: false, castShadow: false };
    this._addBox(-55, 2.2, 160, 188, 0.04, 70, 'hillTop', capOpts);
    this._addBox(-70, 4.4, 171, 98, 0.04, 48, 'hillTop', capOpts);
    this._addBox(-72.5, 6.6, 182, 53, 0.04, 26, 'hillTop', capOpts);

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
  };
