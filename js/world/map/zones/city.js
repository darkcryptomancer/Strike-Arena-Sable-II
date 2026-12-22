// Zone ville : bâtiments, accessoires et décals
import * as THREE from 'three';
import { TacticalMap } from '../TacticalMap.js';
import { createSiteFloorTexture } from '../textures.js';
import { door, win } from '../openings.js';

  // -------------------------------------------------------------------------
  // Bâtiments visitables + mobilier intérieur
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildBuildings = function () {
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
    // Échelle extérieure (mur ouest) → toit
    this._addLadder(18, -24, -1, 0, 4.7);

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
    // Échelle extérieure (mur nord) → toit
    this._addLadder(-26, -16, 0, 1, 4.9);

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
    // Échelle extérieure (mur ouest) → toit terrasse
    this._addLadder(14, 22, -1, 0, 4.3);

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
    // Échelle extérieure (mur ouest) → toit
    this._addLadder(48, 30, -1, 0, 4.7);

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
    // Échelle extérieure (mur est) → toit
    this._addLadder(72, -44, 1, 0, 3.5);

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
    // Échelle extérieure (mur est) → toit
    this._addLadder(-22, 26, 1, 0, 4.7);
  };

  // -------------------------------------------------------------------------
  // Détails urbains : mobilier, véhicules, conteneurs, lampadaires...
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildProps = function () {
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
  };

  // -------------------------------------------------------------------------
  // Enseignes & marquages au sol
  // -------------------------------------------------------------------------

TacticalMap.prototype._buildDecals = function () {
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
  };
