// Optimisation du rendu : fusion des maillages statiques
import * as THREE from 'three';
import { TacticalMap } from './TacticalMap.js';
import { mat } from '../../entities/weapons/helpers.js';

  // -------------------------------------------------------------------------
  // Optimisation : fusion des maillages statiques par matériau
  // Réduit le nombre de draw calls (plusieurs centaines -> quelques dizaines).
  // -------------------------------------------------------------------------

TacticalMap.prototype._deinterleaveAttribute = function (attr) {
    if (!attr.isInterleavedBufferAttribute) return attr;
    const Ctor = attr.array ? attr.array.constructor : Float32Array;
    const arr = new Ctor(attr.count * attr.itemSize);
    for (let i = 0; i < attr.count; i++) {
      for (let c = 0; c < attr.itemSize; c++) {
        arr[i * attr.itemSize + c] = attr.getComponent(i, c);
      }
    }
    return new THREE.BufferAttribute(arr, attr.itemSize, attr.normalized);
  };

TacticalMap.prototype._bakeStatic = function () {
    this.group.updateMatrixWorld(true);
    const buckets = new Map();
    const meshToKey = new Map();
    const meshes = [];
    const skipped = [];
    this.group.traverse((o) => { if (o.isMesh) meshes.push(o); });

    for (const mesh of meshes) {
      if (mesh.isSkinnedMesh || mesh.isInstancedMesh || Array.isArray(mesh.material)) {
        skipped.push(mesh);
        continue;
      }
      // Objets cassables (vitres) : jamais fusionnés, il faut pouvoir les retirer un par un
      if (mesh.userData?.breakable) {
        skipped.push(mesh);
        continue;
      }
      const geo = mesh.geometry;
      if (!geo || !geo.attributes || !geo.attributes.position) {
        skipped.push(mesh);
        continue;
      }
      if (geo.morphAttributes && Object.keys(geo.morphAttributes).length) {
        skipped.push(mesh);
        continue;
      }
      const shootable = this.shootMeshes.includes(mesh);
      const surface = mesh.userData?.surface || '';
      const attrsSig = Object.keys(geo.attributes).sort().map((k) => {
        const a = geo.attributes[k];
        const ctor = a.array ? a.array.constructor.name : 'x';
        return `${k}:${a.itemSize}:${a.normalized ? 1 : 0}:${ctor}`;
      }).join(',');
      const key = `${mesh.material.uuid}|${mesh.castShadow ? 1 : 0}|${mesh.receiveShadow ? 1 : 0}|${mesh.renderOrder || 0}|${surface}|${shootable ? 1 : 0}|${geo.index ? 'i' : 'n'}|${attrsSig}`;

      let g;
      try {
        g = geo.clone();
        for (const name of Object.keys(g.attributes)) {
          g.setAttribute(name, this._deinterleaveAttribute(g.attributes[name]));
        }
        g.applyMatrix4(mesh.matrixWorld);
      } catch (e) {
        continue;
      }
      let b = buckets.get(key);
      if (!b) {
        b = {
          material: mesh.material,
          castShadow: mesh.castShadow,
          receiveShadow: mesh.receiveShadow,
          renderOrder: mesh.renderOrder || 0,
          surface,
          shootable,
          geos: [],
          srcMeshes: [],
        };
        buckets.set(key, b);
      }
      b.geos.push(g);
      b.srcMeshes.push(mesh);
      meshToKey.set(mesh, key);
    }

    const mergedByKey = new Map();
    const fallbackKeys = new Set();
    for (const [key, b] of buckets) {
      let mergedGeo = null;
      if (b.geos.length === 1) {
        mergedGeo = b.geos[0];
      } else {
        try {
          mergedGeo = mergeGeometries(b.geos, false);
        } catch (e) {
          mergedGeo = null;
        }
        if (!mergedGeo) {
          fallbackKeys.add(key);
          for (const g of b.geos) g.dispose?.();
          continue;
        }
        for (const g of b.geos) g.dispose?.();
      }
      mergedGeo.computeBoundingBox();
      mergedGeo.computeBoundingSphere();
      const m = new THREE.Mesh(mergedGeo, b.material);
      m.castShadow = b.castShadow;
      m.receiveShadow = b.receiveShadow;
      m.renderOrder = b.renderOrder || 0;
      m.matrixAutoUpdate = false;
      m.userData.surface = b.surface || undefined;
      mergedByKey.set(key, m);
    }

    // Remplace tout le contenu statique du groupe par les maillages fusionnés
    for (const c of [...this.group.children]) this.group.remove(c);
    for (const m of mergedByKey.values()) this.group.add(m);

    // Maillages non fusionnables (rare) : réattachés tels quels en coordonnées monde
    for (const mesh of skipped) {
      mesh.updateWorldMatrix(true, false);
      mesh.matrix.copy(mesh.matrixWorld);
      mesh.matrixAutoUpdate = false;
      mesh.matrixWorldNeedsUpdate = true;
      this.group.add(mesh);
    }
    for (const key of fallbackKeys) {
      const b = buckets.get(key);
      for (const mesh of b.srcMeshes) {
        mesh.updateWorldMatrix(true, false);
        mesh.matrix.copy(mesh.matrixWorld);
        mesh.matrixAutoUpdate = false;
        mesh.matrixWorldNeedsUpdate = true;
        this.group.add(mesh);
      }
    }

    // Remappe les références de raycast vers les maillages fusionnés
    const newShoot = new Set();
    for (const old of this.shootMeshes) {
      const key = meshToKey.get(old);
      if (!key) {
        newShoot.add(old);
        continue;
      }
      if (fallbackKeys.has(key)) {
        newShoot.add(old);
      } else {
        const mm = mergedByKey.get(key);
        if (mm) newShoot.add(mm);
      }
    }
    this.shootMeshes = [...newShoot];
  };
