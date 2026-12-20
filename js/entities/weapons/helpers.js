// Petites fabriques de matériaux et de pièces pour les modèles d'armes
import * as THREE from 'three';

export function mat(color, rough = 0.42, metal = 0.7) {
  return new THREE.MeshStandardMaterial({ color, roughness: rough, metalness: metal });
}

export function addPart(group, geo, material, x, y, z, rx = 0, ry = 0, rz = 0) {
  const m = new THREE.Mesh(geo, material);
  m.position.set(x, y, z);
  m.rotation.set(rx, ry, rz);
  group.add(m);
  return m;
}
