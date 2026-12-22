// Carte de Sable II : état, collisions, grille spatiale, ligne de vue et raycast
import * as THREE from 'three';

export class TacticalMap {
  constructor(scene, textures, models = null) {
    this.scene = scene;
    this.textures = textures;
    this.models = models || {};
    this.group = new THREE.Group();
    this.scene.add(this.group);

    this.colliders = []; // AABB {minX, maxX, minY, maxY, minZ, maxZ, tag, isCrate}
    this.ramps = []; // Rampes praticables : {minX,maxX,minZ,maxZ,axis,h0,h1}
    this.ladders = []; // Échelles grimpables : zone d'entrée + géométrie de montée
    this.shootMeshes = []; // Meshes utilisés pour raycast balles
    this.radarWalls = []; // Pour dessin du radar 2D
    this._matCacheMap = new Map();
    this._unitBox = new THREE.BoxGeometry(1, 1, 1);
    this._colliderGrid = new Map();
    this._gridCell = 8;
    this._queryMark = 0;

    // Grande carte 520 x 520 m : Ville (centre), Plage (sud), Aéroport (est), Collines (nord), anneau extérieur
    this.bounds = { minX: -260, maxX: 260, minZ: -260, maxZ: 260 };

    // Spawns 4v4 (ville) + 8 spawns Battle Royale répartis sur les 4 zones
    this.spawns = {
      CT: [
        new THREE.Vector3(-4, 0, -79),
        new THREE.Vector3(0, 0, -81),
        new THREE.Vector3(4, 0, -79),
        new THREE.Vector3(0, 0, -76),
      ],
      T: [
        new THREE.Vector3(-4, 0, 81),
        new THREE.Vector3(0, 0, 83),
        new THREE.Vector3(4, 0, 81),
        new THREE.Vector3(0, 0, 77),
      ],
      BR: [
        new THREE.Vector3(0, 0, -79),
        new THREE.Vector3(0, 0, 80),
        new THREE.Vector3(0, 0, 0),
        new THREE.Vector3(-80, 0, -132),
        new THREE.Vector3(-160, 0, -121),
        new THREE.Vector3(172, 0, -110),
        new THREE.Vector3(172, 0, 110),
        new THREE.Vector3(-90, 6.6, 186),
      ],
    };

    this.bombSites = [
      { id: 'A', label: 'Site A — Entrepôt', center: new THREE.Vector3(36, 0, -32), radius: 6.0 },
      { id: 'B', label: 'Site B — Entrepôt', center: new THREE.Vector3(-40, 0, 32), radius: 6.0 },
    ];

    this.poiNodes = [
      'center', 'site_a', 'site_b', 'plaza', 'terminal_in', 'hangar_in', 'runway_mid',
      'prom_c', 'bar_in', 'pier_end', 'hut1_in', 'peak', 't2_mid', 'outpost', 'north_gate',
      'ramp1_top', 'prom_e2',
      // Anneau extérieur
      'ring_n', 'ring_e', 'ring_w', 'ring_ne', 'ring_nw', 'ring_sw', 'ring_se',
    ];

    this.zones = [
      // Ville (centre)
      { name: 'Spawn CT', minX: -10, maxX: 10, minZ: -88, maxZ: -68 },
      { name: 'Spawn T', minX: -10, maxX: 10, minZ: 68, maxZ: 88 },
      { name: 'Site A', minX: 18, maxX: 54, minZ: -48, maxZ: -16 },
      { name: 'Site B', minX: -58, maxX: -22, minZ: 16, maxZ: 48 },
      { name: 'Café Le Sable', minX: 14, maxX: 38, minZ: 14, maxZ: 38 },
      { name: 'Résidence Est', minX: 48, maxX: 72, minZ: 16, maxZ: 44 },
      { name: 'Les Palmiers', minX: -52, maxX: -24, minZ: -46, maxZ: -16 },
      { name: 'Kiosque', minX: 60, maxX: 72, minZ: -46, maxZ: -34 },
      // Nouvelles zones
      { name: 'Bar Le Lagon', minX: -52, maxX: -32, minZ: -144, maxZ: -130 },
      { name: 'Cabane 1', minX: 52, maxX: 58, minZ: -140, maxZ: -134 },
      { name: 'Cabane 2', minX: 92, maxX: 98, minZ: -140, maxZ: -134 },
      { name: 'Terminal', minX: 98, maxX: 128, minZ: 10, maxZ: 42 },
      { name: 'Hangar', minX: 100, maxX: 134, minZ: -104, maxZ: -74 },
      { name: 'Plage', minX: -260, maxX: 260, minZ: -150, maxZ: -124 },
      { name: 'Promenade', minX: -260, maxX: 260, minZ: -124, maxZ: -114 },
      { name: 'Mer', minX: -260, maxX: 260, minZ: -260, maxZ: -150 },
      { name: 'Piste', minX: 160, maxX: 184, minZ: -118, maxZ: 118 },
      { name: 'Aéroport', minX: 95, maxX: 200, minZ: -122, maxZ: 122 },
      { name: 'Sommet', minX: -100, maxX: -45, minZ: 168, maxZ: 196 },
      { name: 'Plateau 2', minX: -120, maxX: -20, minZ: 146, maxZ: 196 },
      { name: 'Collines', minX: -150, maxX: 40, minZ: 104, maxZ: 200 },
      { name: 'Avant-poste Ouest', minX: -190, maxX: -130, minZ: -40, maxZ: 30 },
      // Anneau extérieur (au-delà de la vieille enceinte)
      { name: 'Dunes Nord', minX: -260, maxX: 260, minZ: 200, maxZ: 260 },
      { name: 'Cargo Est', minX: 200, maxX: 260, minZ: -120, maxZ: 200 },
      { name: 'Canyon Ouest', minX: -260, maxX: -200, minZ: -120, maxZ: 200 },
      // Rues de la ville
      { name: 'Rue Centrale', minX: -10, maxX: 10, minZ: -88, maxZ: 88 },
      { name: 'Rue du Marché', minX: -80, maxX: 80, minZ: -10, maxZ: 10 },
      { name: 'Place Est', minX: 38, maxX: 80, minZ: 44, maxZ: 88 },
      { name: 'Place Ouest', minX: -80, maxX: -10, minZ: 48, maxZ: 88 },
      { name: 'Parking Sud-Est', minX: 54, maxX: 80, minZ: -88, maxZ: -10 },
      { name: 'Marché Sud-Ouest', minX: -80, maxX: -10, minZ: -88, maxZ: -46 },
      { name: 'Désert', minX: -260, maxX: 260, minZ: -260, maxZ: 260 },
    ];

    this._initMaterials();
    this._buildSkyAndLighting();
    this._buildGroundAndStreets();
    this._buildBuildings();
    this._buildProps();
    this._buildKitDistricts();
    this._buildBeachZone();
    this._buildAirportZone();
    this._buildHillsZone();
    this._buildOutskirts();
    this._buildOuterRing();
    this._buildDecals();
    this._bakeStatic();
    this._buildNavGraph();
    this.rebuildColliderGrid();
  }
}

  // Recentre la zone d'ombre autour du joueur (grande carte)
  // Retourne true si la zone a bougé (pour ne régénérer la shadow map que dans ce cas).
TacticalMap.prototype.updateShadowFocus = function (pos) {
    if (!this.sun || !pos) return false;
    if (Math.hypot(pos.x - this._shadowFocus.x, pos.z - this._shadowFocus.z) < 5) return false;
    const sx = Math.round(pos.x);
    const sz = Math.round(pos.z);
    this._shadowFocus.x = sx;
    this._shadowFocus.z = sz;
    this.sun.target.position.set(sx, 0, sz);
    this.sun.position.set(sx + 48, 70, sz + 32);
    this.sun.target.updateMatrixWorld();
    return true;
  };

TacticalMap.prototype.getZoneName = function (pos) {
    for (const z of this.zones) {
      if (pos.x >= z.minX && pos.x <= z.maxX && pos.z >= z.minZ && pos.z <= z.maxZ) {
        return z.name;
      }
    }
    return 'Sable II';
  };

TacticalMap.prototype.getBombSiteAt = function (pos) {
    for (const s of this.bombSites) {
      const dx = pos.x - s.center.x;
      const dz = pos.z - s.center.z;
      if (dx * dx + dz * dz <= s.radius * s.radius) {
        return s;
      }
    }
    return null;
  };

  // -------------------------------------------------------------------------
  // Grille spatiale (broadphase) pour collisions, ligne de vue et tirs
  // -------------------------------------------------------------------------

TacticalMap.prototype.rebuildColliderGrid = function () {
    this._colliderGrid = new Map();
    const cell = this._gridCell;
    for (const c of this.colliders) {
      const ix0 = Math.floor(c.minX / cell);
      const ix1 = Math.floor(c.maxX / cell);
      const iz0 = Math.floor(c.minZ / cell);
      const iz1 = Math.floor(c.maxZ / cell);
      for (let ix = ix0; ix <= ix1; ix++) {
        for (let iz = iz0; iz <= iz1; iz++) {
          const key = ix * 100000 + iz;
          let bucket = this._colliderGrid.get(key);
          if (!bucket) {
            bucket = [];
            this._colliderGrid.set(key, bucket);
          }
          bucket.push(c);
        }
      }
    }
  };

TacticalMap.prototype._collectCandidates = function (minX, maxX, minZ, maxZ, out) {
    const cell = this._gridCell;
    const mark = ++this._queryMark;
    const ix0 = Math.floor(minX / cell);
    const ix1 = Math.floor(maxX / cell);
    const iz0 = Math.floor(minZ / cell);
    const iz1 = Math.floor(maxZ / cell);
    for (let ix = ix0; ix <= ix1; ix++) {
      for (let iz = iz0; iz <= iz1; iz++) {
        const bucket = this._colliderGrid.get(ix * 100000 + iz);
        if (!bucket) continue;
        for (const c of bucket) {
          if (c._qmark === mark) continue;
          c._qmark = mark;
          out.push(c);
        }
      }
    }
    return out;
  };

TacticalMap.prototype._segmentCandidates = function (x0, z0, x1, z1) {
    const cell = this._gridCell;
    const mark = ++this._queryMark;
    const out = [];
    const dx = x1 - x0;
    const dz = z1 - z0;
    const len = Math.hypot(dx, dz);
    const steps = Math.max(1, Math.ceil(len / (cell * 0.5)));
    for (let i = 0; i <= steps; i++) {
      const x = x0 + dx * i / steps;
      const z = z0 + dz * i / steps;
      const ix = Math.floor(x / cell);
      const iz = Math.floor(z / cell);
      for (let ax = ix - 1; ax <= ix + 1; ax++) {
        for (let az = iz - 1; az <= iz + 1; az++) {
          const bucket = this._colliderGrid.get(ax * 100000 + az);
          if (!bucket) continue;
          for (const c of bucket) {
            if (c._qmark === mark) continue;
            c._qmark = mark;
            out.push(c);
          }
        }
      }
    }
    return out;
  };

TacticalMap.prototype.rampHeightAt = function (x, z) {
    let h = 0;
    for (const r of this.ramps) {
      if (x < r.minX || x > r.maxX || z < r.minZ || z > r.maxZ) continue;
      const t = r.axis === 'z'
        ? (z - r.minZ) / (r.maxZ - r.minZ)
        : (x - r.minX) / (r.maxX - r.minX);
      const yy = r.h0 + (r.h1 - r.h0) * Math.max(0, Math.min(1, t));
      if (yy > h) h = yy;
    }
    return h;
  };

  // Échelle dont la zone contient la position du joueur (montée automatique), ou null.
  TacticalMap.prototype.getLadderAt = function (pos) {
    for (const l of this.ladders) {
      if (pos.x < l.minX || pos.x > l.maxX) continue;
      if (pos.z < l.minZ || pos.z > l.maxZ) continue;
      if (pos.y < l.minY || pos.y > l.maxY) continue;
      return l;
    }
    return null;
  };

  // Cherche un rebord franchissable devant le joueur (hissage / mantle).
  // Retourne { x, z, y } du point d'atterrissage sur le dessus, ou null.
  TacticalMap.prototype.findMantleLedge = function (pos, radius, height, maxRise, moveDir = null) {
    const cands = this._collectCandidates(
      pos.x - radius - 0.8, pos.x + radius + 0.8,
      pos.z - radius - 0.8, pos.z + radius + 0.8, []
    );
    let best = null;
    for (const c of cands) {
      const rise = c.maxY - pos.y;
      if (rise < 0.3 || rise > maxRise) continue;
      if (c.maxY < 0.4) continue; // marche basse : gérée par le step-up existant

      const closestX = Math.max(c.minX, Math.min(pos.x, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
      let dx = pos.x - closestX;
      let dz = pos.z - closestZ;
      let d = Math.hypot(dx, dz);
      if (d > radius + 0.4) continue;

      if (d > 1e-4) {
        dx /= d;
        dz /= d;
        // Il faut pousser vers l'obstacle, pas latéralement ou à l'opposé
        if (moveDir && dx * -moveDir.x + dz * -moveDir.z < 0.35) continue;
      } else {
        // Centre déjà dans l'empreinte : viser la face la plus proche
        const left = pos.x - c.minX, right = c.maxX - pos.x, front = pos.z - c.minZ, back = c.maxZ - pos.z;
        const m = Math.min(left, right, front, back);
        dx = m === left ? -1 : m === right ? 1 : 0;
        dz = m === front ? -1 : m === back ? 1 : 0;
        d = 0;
      }

      // Point d'atterrissage sur le dessus de l'obstacle
      const clampAxis = (v, min, max) => (max - min > 0.8
        ? Math.max(min + 0.3, Math.min(max - 0.3, v))
        : (min + max) / 2);
      const tx = clampAxis(pos.x - dx * (d + 0.55), c.minX, c.maxX);
      const tz = clampAxis(pos.z - dz * (d + 0.55), c.minZ, c.maxZ);

      // Espace libre au-dessus du rebord pour le gabarit du joueur ?
      let blocked = false;
      for (const o of cands) {
        if (o === c) continue;
        if (o.maxY <= c.maxY + 0.05) continue;
        if (o.minY >= c.maxY + height - 0.1) continue;
        if (tx + radius > o.minX && tx - radius < o.maxX && tz + radius > o.minZ && tz - radius < o.maxZ) {
          blocked = true;
          break;
        }
      }
      if (blocked) continue;

      if (!best || rise < best.rise) best = { x: tx, z: tz, y: c.maxY, rise };
    }
    return best;
  };

  // Résolution collision cylindre vs AABB + rampes (mouvement fluide + saut sur caisses)
TacticalMap.prototype.resolvePosition = function (pos, radius, height, velocityY) {
    let onGround = false;
    let groundY = 0;

    pos.x = Math.max(this.bounds.minX + radius, Math.min(this.bounds.maxX - radius, pos.x));
    pos.z = Math.max(this.bounds.minZ + radius, Math.min(this.bounds.maxZ - radius, pos.z));

    const rampY = this.rampHeightAt(pos.x, pos.z);
    const cands = this._collectCandidates(
      pos.x - radius - 0.5, pos.x + radius + 0.5,
      pos.z - radius - 0.5, pos.z + radius + 0.5, []
    );

    for (const c of cands) {
      const closestX = Math.max(c.minX, Math.min(pos.x, c.maxX));
      const closestZ = Math.max(c.minZ, Math.min(pos.z, c.maxZ));
      const dx = pos.x - closestX;
      const dz = pos.z - closestZ;
      const distSq = dx * dx + dz * dz;

      if (distSq >= radius * radius) continue;

      // Est-on au-dessus de l'obstacle ? (même en montée : on laisse passer le saut)
      if (pos.y >= c.maxY - 0.35) {
        if (c.maxY > groundY) {
          groundY = c.maxY;
        }
        continue;
      }

      // Si on est vraiment en dessous de l'obstacle (linteau)
      if (pos.y + height <= c.minY + 0.05) {
        continue;
      }

      // Push horizontalement
      const dist = Math.sqrt(distSq);
      if (dist > 0.0001) {
        const push = radius - dist;
        pos.x += (dx / dist) * push;
        pos.z += (dz / dist) * push;
      } else {
        const left = pos.x - c.minX;
        const right = c.maxX - pos.x;
        const front = pos.z - c.minZ;
        const back = c.maxZ - pos.z;
        const m = Math.min(left, right, front, back);
        if (m === left) pos.x = c.minX - radius;
        else if (m === right) pos.x = c.maxX + radius;
        else if (m === front) pos.z = c.minZ - radius;
        else pos.z = c.maxZ + radius;
      }
    }

    if (rampY > groundY) groundY = rampY;

    if (pos.y <= groundY) {
      pos.y = groundY;
      onGround = true;
    } else if (
      rampY > 0 && rampY >= groundY - 0.01 && velocityY <= 0.5 &&
      pos.y <= rampY + 0.35 && pos.y >= rampY - 0.75
    ) {
      // Suit la pente de la rampe (montée / descente)
      pos.y = rampY;
      groundY = rampY;
      onGround = true;
    }

    return { onGround, groundY };
  };

  // Test de ligne de vue rapide (segment vs AABB) pour les bots
TacticalMap.prototype.hasLineOfSight = function (from, to) {
    const dirX = to.x - from.x;
    const dirY = to.y - from.y;
    const dirZ = to.z - from.z;
    const cands = this._segmentCandidates(from.x, from.z, to.x, to.z);

    for (const c of cands) {
      let tmin = 0;
      let tmax = 1;

      if (Math.abs(dirX) < 1e-6) {
        if (from.x < c.minX || from.x > c.maxX) continue;
      } else {
        let tx1 = (c.minX - from.x) / dirX;
        let tx2 = (c.maxX - from.x) / dirX;
        if (tx1 > tx2) [tx1, tx2] = [tx2, tx1];
        tmin = Math.max(tmin, tx1);
        tmax = Math.min(tmax, tx2);
        if (tmin > tmax) continue;
      }

      if (Math.abs(dirY) < 1e-6) {
        if (from.y < c.minY || from.y > c.maxY) continue;
      } else {
        let ty1 = (c.minY - from.y) / dirY;
        let ty2 = (c.maxY - from.y) / dirY;
        if (ty1 > ty2) [ty1, ty2] = [ty2, ty1];
        tmin = Math.max(tmin, ty1);
        tmax = Math.min(tmax, ty2);
        if (tmin > tmax) continue;
      }

      if (Math.abs(dirZ) < 1e-6) {
        if (from.z < c.minZ || from.z > c.maxZ) continue;
      } else {
        let tz1 = (c.minZ - from.z) / dirZ;
        let tz2 = (c.maxZ - from.z) / dirZ;
        if (tz1 > tz2) [tz1, tz2] = [tz2, tz1];
        tmin = Math.max(tmin, tz1);
        tmax = Math.min(tmax, tz2);
        if (tmin > tmax) continue;
      }

      if (tmin > 0.02 && tmin < 0.98) return false;
    }
    return true;
  };

  // Distance du premier obstacle solide le long d'un rayon (pour les tirs bots)
TacticalMap.prototype.raycastColliders = function (origin, dir, maxDist = 120) {
    const x1 = origin.x + dir.x * maxDist;
    const z1 = origin.z + dir.z * maxDist;
    const cands = this._segmentCandidates(origin.x, origin.z, x1, z1);
    let best = maxDist;
    for (const c of cands) {
      let tmin = 0;
      let tmax = best;
      let ok = true;
      if (Math.abs(dir.x) < 1e-8) {
        if (origin.x < c.minX || origin.x > c.maxX) ok = false;
      } else {
        let t1 = (c.minX - origin.x) / dir.x;
        let t2 = (c.maxX - origin.x) / dir.x;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (Math.abs(dir.y) < 1e-8) {
        if (origin.y < c.minY || origin.y > c.maxY) ok = false;
      } else {
        let t1 = (c.minY - origin.y) / dir.y;
        let t2 = (c.maxY - origin.y) / dir.y;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (Math.abs(dir.z) < 1e-8) {
        if (origin.z < c.minZ || origin.z > c.maxZ) ok = false;
      } else {
        let t1 = (c.minZ - origin.z) / dir.z;
        let t2 = (c.maxZ - origin.z) / dir.z;
        if (t1 > t2) [t1, t2] = [t2, t1];
        tmin = Math.max(tmin, t1);
        tmax = Math.min(tmax, t2);
        if (tmin > tmax) ok = false;
      }
      if (!ok) continue;
      if (tmin > 0.001 && tmin < best) best = tmin;
    }
    return best;
  };
