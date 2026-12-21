// Constantes partagées par les modules des bots

// Variantes de personnages ennemis (CC0 Quaternius Toon Shooter) chargées dans assets/models/
export const ENEMY_MODEL_VARIANTS = ['enemy', 'enemy_soldier', 'enemy_hazmat'];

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
