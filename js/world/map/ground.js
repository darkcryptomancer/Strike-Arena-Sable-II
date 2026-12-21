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
    // Le sol est la surface la plus lointaine de la scène : on le repousse
    // légèrement dans le depth buffer pour éviter le z-fighting avec tous les
    // calques posés dessus (routes, trottoirs, taches, marquages), surtout
    // visible à distance quand on regarde la carte du ciel.
    ground.material.polygonOffset = true;
    ground.material.polygonOffsetFactor = 0;
    ground.material.polygonOffsetUnits = 8;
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
    this._addBox(-156, 0.006, -59.5, 8, 0.02, 119, 'asphalt', { collide: false, castShadow: false, radar: false });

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

    this._buildGroundVariation();
  };

  // Tache de sol organique (polygone irrégulier) posée sur le sable.
  // Déterministe (graine) pour que la carte soit identique à chaque chargement.
TacticalMap.prototype._addGroundPatch = function (cx, cz, radius, matKey, seed = 1, y = 0.006) {
    let s = seed % 2147483647;
    if (s <= 0) s += 2147483646;
    const rand = () => {
      s = (s * 16807) % 2147483647;
      return s / 2147483647;
    };
    const shape = new THREE.Shape();
    const n = 16;
    for (let i = 0; i <= n; i++) {
      const a = (i / n) * Math.PI * 2;
      const r = radius * (0.7 + rand() * 0.55);
      const px = Math.cos(a) * r;
      const pz = Math.sin(a) * r;
      if (i === 0) shape.moveTo(px, pz);
      else shape.lineTo(px, pz);
    }
    const geo = new THREE.ShapeGeometry(shape);
    geo.rotateX(-Math.PI / 2);
    const mesh = new THREE.Mesh(geo, this.matCache[matKey]);
    mesh.position.set(cx, y, cz);
    mesh.receiveShadow = true;
    mesh.userData.surface = 'sand';
    this.group.add(mesh);
  };

  // Variations de surface au sol pour éviter le « tout sable »
TacticalMap.prototype._buildGroundVariation = function () {
    this._addGroundPatch(-140, 62, 78, 'groundGrass', 7);   // quartier résidentiel
    this._addGroundPatch(-20, 106, 24, 'groundGrass', 11);  // pied des collines
    this._addGroundPatch(-70, -140, 22, 'groundGrass', 13); // palmiers de la plage
    this._addGroundPatch(70, 142, 50, 'groundGravel', 23);  // parc industriel
    this._addGroundPatch(-160, -2, 40, 'groundDirt', 31);   // avant-poste
    this._addGroundPatch(-150, -80, 44, 'groundRock', 41);  // désert ouest
    this._addGroundPatch(128, 142, 46, 'groundRock', 43);   // désert nord-est
    this._addGroundPatch(150, -140, 38, 'groundRock', 53);  // côte rocheuse est
  };
