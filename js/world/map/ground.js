// Sol, rues et marquages au sol
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';

  // -------------------------------------------------------------------------
  // Sol, rues, trottoirs, marquages
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildGroundAndStreets = function () {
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
  };
