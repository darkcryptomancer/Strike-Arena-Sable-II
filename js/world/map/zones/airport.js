// Zone aéroport : piste, terminal, hangar, tour et avions
import * as THREE from 'three';
import { TacticalMap } from '../TacticalMap.js';
import { door, win } from '../openings.js';

  // -------------------------------------------------------------------------
  // Zone AÉROPORT (est) : piste, taxiway, terminal, hangar, tour, avions
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildAirportZone = function () {
    const fOpts = { radar: false };
    // Clôtures périphériques (hauteur 1.8) avec porte ouest (z[-8,8]) et porte sud (x[168,176])
    this._addWallZ(95, -61, 106, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallZ(95, 65, 114, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(122, 146.5, 103, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(-114, 131.5, 73, 1.8, 0.4, 'wallPlaster', [], fOpts);
    this._addWallX(-114, 187, 22, 1.8, 0.4, 'wallPlaster', [], fOpts);

    // Chaussées : accès + parking + aire de trafic + taxiway + piste
    const flat = { collide: false, castShadow: false, radar: false };
    this._addBox(111.5, 0.006, 0, 33, 0.025, 16, 'asphalt', flat); // route d'accès x[95,128] (s'arrête au tarmac)
    this._addBox(113, 0.012, -40, 30, 0.025, 56, 'floorConcrete', flat); // parking sud du terminal
    this._addBox(136, 0.014, 0, 16, 0.03, 136, 'floorConcrete', flat); // aire de trafic x[128,144]
    this._addBox(143, 0.014, -90, 18, 0.03, 44, 'floorConcrete', flat); // parvis hangar x[134,152]
    this._addBox(148, 0.012, 11, 8, 0.025, 158, 'asphalt', flat); // taxiway x[144,152], z[-68,90] (s'arrête au parvis)
    this._addBox(156, 0.012, 30, 8, 0.025, 10, 'asphalt', flat); // connecteur nord
    this._addBox(156, 0.012, -33, 8, 0.025, 10, 'asphalt', flat); // connecteur sud
    this._addBox(172, 0.012, 0, 24, 0.025, 236, 'asphalt', flat); // piste x[160,184], z[-118,118]

    // Marquages de piste
    this._addBox(160.8, 0.05, 0, 0.35, 0.012, 234, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    this._addBox(183.2, 0.05, 0, 0.35, 0.012, 234, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    for (let z = -98; z <= 98; z += 12) {
      this._addBox(172, 0.05, z, 0.55, 0.012, 5, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
    }
    for (const zEnd of [-110, 110]) {
      for (let i = 0; i < 6; i++) {
        const bx = 163.5 + i * 3.4;
        this._addBox(bx, 0.05, zEnd, 1.5, 0.012, 7, 'runwayMark', { collide: false, castShadow: false, radar: false, shootable: false });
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
    // Échelle extérieure (mur est) → toit
    this._addLadder(128, 26, 1, 0, 5.3);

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
    // Échelle extérieure (mur sud) → toit
    this._addLadder(117, -104, 0, -1, 5.7);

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
  };
