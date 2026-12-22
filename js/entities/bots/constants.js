// Constantes partagées par les modules des bots

// Armes présentes dans le GLB du personnage ennemi
export const ENEMY_GLB_WEAPONS = [
  'AK', 'GrenadeLauncher', 'Knife_1', 'Knife_2', 'Pistol', 'Revolver',
  'Revolver_Small', 'RocketLauncher', 'ShortCannon', 'Shotgun', 'Shovel',
  'SMG', 'Sniper', 'Sniper_2',
];

// Mappage entre les IDs d'armes config.js et les noms de maillages GLB
export const WEAPON_MESH_MAP = {
  knife: 'Knife_1',
  usp: 'Pistol',
  glock: 'Pistol',
  deagle: 'Revolver', // ou Pistole/Revolver_Small selon modèle
  mp5: 'SMG',
  m4a4: 'AK', // Modèle de fusil par défaut, pas de M4 spécifique
  ak47: 'AK',
  awp: 'Sniper_2',
};

// Catégorie de voix (cri de mort) d'un personnage du pack
const MONSTER_VOICES = new Set(['cow', 'pug', 'goblin_female', 'goblin_male', 'zombie_female', 'zombie_male']);
const FEMALE_VOICES = new Set(['witch']);

export function characterVoiceKind(variantKey) {
  const name = String(variantKey || '').replace(/^char_/, '');
  if (MONSTER_VOICES.has(name)) return 'monster';
  if (name.includes('female') || FEMALE_VOICES.has(name)) return 'female';
  return 'male';
}

// ---------------------------------------------------------------------------
// Attache des armes sur les personnages du pack Quaternius
// (Ultimate Animated Character Pack, squelette commun, os « FistR »).
// Valeurs calibrées sur la pose de visée « Shoot_OneHanded » du pack et la
// pose « Idle_Shoot » du personnage ennemi d'origine : à la visée, le support
// d'arme est aligné sur le repère monde (arme vers +Z, comme le joueur).
// ---------------------------------------------------------------------------
export const PACK_WEAPON_HOLDER = {
  pos: [-0.4665, -1.4349, -1.6341],
  quat: [0.0591, 0.8225, 0.5519, 0.1243],
  scale: 1.75,
};

// Pour chaque arme : transform local dans le support + position de la bouche du canon.
// Orientation : axe long de l'arme vers +Z (devant), second axe vers +Y (haut).
export const PACK_WEAPON_TRANSFORMS = {
  AK: { pos: [-0.1942, 1.1657, 0.4682], quat: [0, -0.7071, 0, 0.7071], scale: [0.3299, 0.3299, 0.3299], muzzle: [-0.1942, 1.2026, 1.2795] },
  Pistol: { pos: [-0.1942, 1.1657, 0.4682], quat: [0, -0.7071, 0, 0.7071], scale: [0.085, 0.085, 0.085], muzzle: [-0.1942, 1.2782, 0.982] },
  SMG: { pos: [-0.1942, 1.1657, 0.4682], quat: [-0.5, 0.5, 0.5, 0.5], scale: [0.7894, 0.7894, 0.7894], muzzle: [-0.1942, 1.2087, 1.2674] },
  Sniper_2: { pos: [-0.1942, 1.1657, 0.4682], quat: [-0.5, 0.5, 0.5, 0.5], scale: [0.7236, 0.7236, 0.7236], muzzle: [-0.1942, 1.2227, 1.468] },
  Revolver: { pos: [-0.1942, 1.1657, 0.4682], quat: [0, -0.7071, 0, 0.7071], scale: [0.0868, 0.0868, 0.0868], muzzle: [-0.1942, 1.3084, 1.0534] },
  Knife_1: { pos: [-0.1942, 1.1657, 0.4682], quat: [0.5, -0.5, 0.5, -0.5], scale: [0.1447, 0.1447, 0.1447], muzzle: [-0.1942, 1.1478, 0.6541] },
  Shotgun: { pos: [-0.1942, 1.1657, 0.4682], quat: [-0.5, 0.5, 0.5, 0.5], scale: [0.7894, 0.7894, 0.7894], muzzle: [-0.1942, 1.1696, 1.4549] },
};
