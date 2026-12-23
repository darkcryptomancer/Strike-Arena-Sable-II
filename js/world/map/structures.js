// Briques de construction : murs, pièces, ouvertures et panneaux
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';
import { createDecalTexture } from './textures.js';
import { door } from './openings.js';
import { mat } from '../../entities/weapons/helpers.js';

TacticalMap.prototype._addBox = function (x, y, z, w, h, d, matKey, opts = {}) {
    let mat;
    if (matKey === 'wallPlaster' || matKey === 'wallSandstone' || matKey === 'wallAccent') {
      const tile = matKey === 'wallSandstone' ? 3.2 : 4.2;
      const rx = Math.max(1, Math.round(Math.max(w, d) / tile));
      const ry = Math.max(1, Math.round(h / tile));
      const baseKey = matKey === 'wallPlaster' ? 'wall_plaster' : matKey === 'wallSandstone' ? 'wall_sandstone' : 'wall_accent';
      mat = this._cachedMat(baseKey, rx, ry, { roughness: 0.9, normalScale: 0.65 });
    } else if (matKey === 'floorConcrete') {
      mat = this.matCache.concreteFlat;
    } else if (matKey === 'door') {
      mat = this._cachedMat('door_metal', Math.max(1, Math.round(Math.max(w, d) / 2.2)), Math.max(1, Math.round(h / 2.8)), { roughness: 0.62, metalness: 0.45, normalScale: 0.85 });
    } else {
      mat = this.matCache[matKey] || this.matCache.metal;
    }

    const mesh = new THREE.Mesh(this._unitBox, mat);
    mesh.scale.set(w, h, d);
    mesh.position.set(x, y + h * 0.5, z);
    mesh.castShadow = opts.castShadow ?? true;
    mesh.receiveShadow = true;
    mesh.userData.surface = opts.surface || (matKey === 'crate' || matKey === 'crateDark' ? 'wood' : (matKey === 'door' || matKey === 'metal' || matKey === 'metalDark' || matKey === 'lampPole' ? 'metal' : 'stone'));
    this.group.add(mesh);

    if (opts.shootable !== false) {
      this.shootMeshes.push(mesh);
    }

    if (opts.collide !== false) {
      const box = {
        minX: x - w * 0.5,
        maxX: x + w * 0.5,
        minY: y,
        maxY: y + h,
        minZ: z - d * 0.5,
        maxZ: z + d * 0.5,
        tag: opts.tag || matKey,
        isCrate: matKey === 'crate' || matKey === 'crateDark',
      };
      this.colliders.push(box);

      if (opts.radar !== false && y < 2.2) {
        this.radarWalls.push({
          x: box.minX,
          z: box.minZ,
          w,
          d,
          kind: box.isCrate ? 'crate' : matKey === 'door' ? 'door' : 'wall',
        });
      }
    }
    return mesh;
  };

  // Vitre cassable dans une ouverture de fenêtre : fine paroi de verre
  // raycastable (les balles du joueur la brisent). Pas de collider : elle ne
  // bloque ni les déplacements, ni la ligne de vue des bots.
  TacticalMap.prototype._addWindowGlass = function (x, y, z, w, h, d) {
    if (h <= 0.05 || Math.max(w, d) <= 0.05) return;
    const mesh = new THREE.Mesh(this._unitBox, this.matCache.windowGlass);
    mesh.scale.set(w, h, d);
    mesh.position.set(x, y + h * 0.5, z);
    mesh.castShadow = false;
    mesh.receiveShadow = false;
    mesh.userData.breakable = 'glass';
    mesh.userData.surface = 'glass';
    this.group.add(mesh);
    this.shootMeshes.push(mesh);
    (this.glassPanes ||= []).push(mesh);
    return mesh;
  };

  // Remet toutes les vitres en place (nouvelle partie / nouveau round)
  TacticalMap.prototype.restoreGlass = function () {
    for (const mesh of this.glassPanes || []) {
      mesh.userData.broken = false;
      if (!mesh.parent) this.group.add(mesh);
      if (!this.shootMeshes.includes(mesh)) this.shootMeshes.push(mesh);
    }
  };

  // Mur le long de X (centré en z), avec ouvertures de portes / fenêtres
TacticalMap.prototype._addWallX = function (z, xCenter, length, height, thickness, matKey, openings = [], opts = {}) {
    const x0 = xCenter - length / 2;
    const x1 = xCenter + length / 2;
    const ops = [...openings].sort((a, b) => a.at - b.at);
    let cursor = x0;
    for (const op of ops) {
      const a = Math.max(x0, op.at - op.width / 2);
      const b = Math.min(x1, op.at + op.width / 2);
      if (a > cursor + 0.04) {
        this._addBox((cursor + a) / 2, 0, z, a - cursor, height, thickness, matKey, opts);
      }
      const bottom = op.bottom ?? 0;
      const top = op.top ?? height;
      if (bottom > 0.04) {
        this._addBox(op.at, 0, z, b - a, bottom, thickness, matKey, opts);
        // Appui de fenêtre décoratif
        if (bottom > 0.3) {
          this._addBox(op.at, bottom - 0.07, z, b - a + 0.26, 0.1, thickness + 0.18, 'trim', { collide: false, shootable: false, radar: false, castShadow: false });
          this._addWindowGlass((a + b) / 2, bottom, z, b - a, top - bottom, 0.05);
        }
      }
      if (top < height - 0.04) {
        this._addBox(op.at, top, z, b - a, height - top, thickness, matKey, opts);
      }
      cursor = b;
    }
    if (cursor < x1 - 0.04) {
      this._addBox((cursor + x1) / 2, 0, z, x1 - cursor, height, thickness, matKey, opts);
    }
  };

  // Mur le long de Z (centré en x), avec ouvertures de portes / fenêtres
TacticalMap.prototype._addWallZ = function (x, zCenter, length, height, thickness, matKey, openings = [], opts = {}) {
    const z0 = zCenter - length / 2;
    const z1 = zCenter + length / 2;
    const ops = [...openings].sort((a, b) => a.at - b.at);
    let cursor = z0;
    for (const op of ops) {
      const a = Math.max(z0, op.at - op.width / 2);
      const b = Math.min(z1, op.at + op.width / 2);
      if (a > cursor + 0.04) {
        this._addBox(x, 0, (cursor + a) / 2, thickness, height, a - cursor, matKey, opts);
      }
      const bottom = op.bottom ?? 0;
      const top = op.top ?? height;
      if (bottom > 0.04) {
        this._addBox(x, 0, op.at, thickness, bottom, b - a, matKey, opts);
        if (bottom > 0.3) {
          this._addBox(x, bottom - 0.07, op.at, thickness + 0.18, 0.1, b - a + 0.26, 'trim', { collide: false, shootable: false, radar: false, castShadow: false });
          this._addWindowGlass(x, bottom, (a + b) / 2, 0.05, top - bottom, b - a);
        }
      }
      if (top < height - 0.04) {
        this._addBox(x, top, op.at, thickness, height - top, b - a, matKey, opts);
      }
      cursor = b;
    }
    if (cursor < z1 - 0.04) {
      this._addBox(x, 0, (cursor + z1) / 2, thickness, height, z1 - cursor, matKey, opts);
    }
  };

  // Coque de bâtiment : 4 murs avec ouvertures + dalle intérieure + toit + acrotère
TacticalMap.prototype._roomShell = function (cx, cz, w, d, h, matKey, openings = {}, opts = {}) {
    const t = opts.thickness ?? 0.35;
    const x0 = cx - w / 2;
    const x1 = cx + w / 2;
    const z0 = cz - d / 2;
    const z1 = cz + d / 2;
    const wallOpts = { tag: opts.tag || 'wall' };
    this._addWallX(z0, cx, w, h, t, matKey, openings.s || [], wallOpts);
    this._addWallX(z1, cx, w, h, t, matKey, openings.n || [], wallOpts);
    this._addWallZ(x0, cz, d, h, t, matKey, openings.w || [], wallOpts);
    this._addWallZ(x1, cz, d, h, t, matKey, openings.e || [], wallOpts);

    // Dalle de sol intérieure + plafond clair
    if (opts.floor !== false) {
      this._addBox(cx, 0.03, cz, w - t, 0.05, d - t, 'floorInterior', { collide: false, castShadow: false, radar: false });
    }
    if (opts.ceiling !== false) {
      this._addBox(cx, h - 0.07, cz, w - t, 0.06, d - t, 'ceiling', { collide: false, shootable: false, radar: false, castShadow: false });
    }

    // Bandes décoratives de façade (corniche + plinthe)
    const vis = { collide: false, shootable: false, radar: false, castShadow: false };
    const fw = 0.12;
    const fo = 0.09;
    this._addBox(cx, h - 0.3, z0 - fo, w + 0.3, 0.3, fw, 'trim', vis);
    this._addBox(cx, h - 0.3, z1 + fo, w + 0.3, 0.3, fw, 'trim', vis);
    this._addBox(x0 - fo, h - 0.3, cz, fw, 0.3, d + 0.3, 'trim', vis);
    this._addBox(x1 + fo, h - 0.3, cz, fw, 0.3, d + 0.3, 'trim', vis);
    this._addBox(cx, 0, z0 - fo * 0.7, w + 0.26, 0.35, 0.1, 'roof', vis);
    this._addBox(cx, 0, z1 + fo * 0.7, w + 0.26, 0.35, 0.1, 'roof', vis);
    this._addBox(x0 - fo * 0.7, 0, cz, 0.1, 0.35, d + 0.26, 'roof', vis);
    this._addBox(x1 + fo * 0.7, 0, cz, 0.1, 0.35, d + 0.26, 'roof', vis);

    // Toit + acrotère
    if (opts.roof !== false) {
      const roofMat = opts.roofMat || 'roof';
      this._addBox(cx, h, cz, w + 0.5, 0.3, d + 0.5, roofMat, { tag: 'roof' });
      const py = h + 0.3;
      const ph = 0.42;
      const pt = 0.3;
      const oh = 0.25;
      this._addBox(cx, py, z0 - oh + pt / 2, w + 0.5, ph, pt, roofMat, { radar: false });
      this._addBox(cx, py, z1 + oh - pt / 2, w + 0.5, ph, pt, roofMat, { radar: false });
      this._addBox(x0 - oh + pt / 2, py, cz, pt, ph, d + 0.5, roofMat, { radar: false });
      this._addBox(x1 + oh - pt / 2, py, cz, pt, ph, d + 0.5, roofMat, { radar: false });
    }
    return { x0, x1, z0, z1 };
  };

  // Échelle murale grimpable automatiquement : marcher vers elle suffit (aucun bouton).
  // (x, z) : point sur l'axe du mur ; (nx, nz) : normale extérieure ; roofY : dessus du toit praticable (h + 0.3).
  TacticalMap.prototype._addLadder = function (x, z, nx, nz, roofY, opts = {}) {
    const width = opts.width ?? 0.78;
    const rail = 0.06;
    const wallHalf = 0.175; // demi-épaisseur standard des murs de _roomShell
    const standoff = 0.55; // distance mur / joueur pendant la montée
    const visOff = wallHalf + 0.12; // plan visuel de l'échelle contre la façade
    const topY = roofY + 0.5; // bascule au-dessus de l'acrotère
    const railTop = roofY + 0.62;

    const vx = x + nx * visOff;
    const vz = z + nz * visOff;
    const alongX = Math.abs(nx) < 0.5; // mur orienté en Z → barreaux le long de X

    // Rails verticaux + barreaux : purement visuels (aucune collision, les balles passent)
    const vis = { collide: false, shootable: false, radar: false };
    for (const side of [-1, 1]) {
      const ox = alongX ? (side * width) / 2 : 0;
      const oz = alongX ? 0 : (side * width) / 2;
      this._addBox(vx + ox, 0, vz + oz, rail, railTop, rail, 'metalDark', vis);
    }
    for (let y = 0.26; y < railTop - 0.18; y += 0.34) {
      this._addBox(vx, y, vz, alongX ? width : rail, 0.05, alongX ? rail : width, 'metal', vis);
    }

    // Zone de détection (centre du joueur) devant le mur
    const halfW = width / 2 + 0.3;
    const near = 0.25;
    const far = 1.05;
    let minX, maxX, minZ, maxZ;
    if (alongX) {
      minX = x - halfW;
      maxX = x + halfW;
      minZ = nz > 0 ? z + wallHalf + near : z - wallHalf - far;
      maxZ = nz > 0 ? z + wallHalf + far : z - wallHalf - near;
    } else {
      minZ = z - halfW;
      maxZ = z + halfW;
      minX = nx > 0 ? x + wallHalf + near : x - wallHalf - far;
      maxX = nx > 0 ? x + wallHalf + far : x - wallHalf - near;
    }

    this.ladders.push({
      x: x + nx * (wallHalf + standoff),
      z: z + nz * (wallHalf + standoff),
      minX, maxX, minZ, maxZ,
      minY: -0.8,
      maxY: topY + 0.6,
      baseY: opts.baseY ?? 0,
      topY,
      inX: -nx, // direction vers le mur (pour grimper)
      inZ: -nz,
      // Point d'atterrissage : sur le toit, à l'intérieur de l'acrotère
      exitX: x - nx * 1.0,
      exitZ: z - nz * 1.0,
      exitY: roofY + 0.05,
    });
  };

TacticalMap.prototype._addSign = function (text, x, y, z, rotY, bg, fg, border, scale = 1) {
    const tex = createDecalTexture(text, bg, fg, border);
    const mesh = new THREE.Mesh(
      new THREE.PlaneGeometry(3.4 * scale, 1.7 * scale),
      new THREE.MeshBasicMaterial({ map: tex, side: THREE.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 })
    );
    mesh.position.set(x, y, z);
    mesh.rotation.y = rotY;
    this.group.add(mesh);
    return mesh;
  };

TacticalMap.prototype._addCeilingLamp = function (x, z, y) {
    this._addBox(x, y, z, 0.55, 0.08, 0.55, 'lampGlow', { collide: false, shootable: false, radar: false, castShadow: false });
  };
