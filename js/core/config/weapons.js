// Définition des armes. Les maquettes 3D viennent du pack Quaternius Guns50
// (CC0, via Touhid-HZ/shooter-asset-library) : chaque variante du pack est une
// arme distincte avec ses propres caractéristiques. `model` = clé du GLB
// chargée dans assets.js.

// Statistiques communes par famille d'arme (chaque arme les ajuste ensuite)
const GUN_BASES = {
  rifle: {
    slot: 1,
    category: 'rifle',
    price: 2900,
    damage: 34,
    headshotMult: 3.2,
    fireRate: 0.095,
    magSize: 30,
    reserveAmmo: 90,
    reloadTime: 2.2,
    range: 175,
    auto: true,
    moveSpeedMult: 0.92,
    killReward: 300,
    recoilPitch: 0.026,
    recoilYaw: 0.015,
    baseSpread: 0.005,
    moveSpread: 0.044,
    adsFov: 45,
    sound: 'rifle_t',
    teams: ['CT', 'T'],
  },
  bullpup: {
    slot: 1,
    category: 'rifle',
    price: 3100,
    damage: 33,
    headshotMult: 3.2,
    fireRate: 0.09,
    magSize: 30,
    reserveAmmo: 90,
    reloadTime: 2.1,
    range: 165,
    auto: true,
    moveSpeedMult: 0.93,
    killReward: 300,
    recoilPitch: 0.024,
    recoilYaw: 0.013,
    baseSpread: 0.005,
    moveSpread: 0.040,
    adsFov: 45,
    sound: 'rifle_ct',
    teams: ['CT', 'T'],
  },
  smg: {
    slot: 1,
    category: 'smg',
    price: 1500,
    damage: 22,
    headshotMult: 2.5,
    fireRate: 0.075,
    magSize: 30,
    reserveAmmo: 120,
    reloadTime: 2.0,
    range: 95,
    auto: true,
    moveSpeedMult: 0.98,
    killReward: 600,
    recoilPitch: 0.013,
    recoilYaw: 0.009,
    baseSpread: 0.009,
    moveSpread: 0.02,
    adsFov: 48,
    sound: 'smg',
    teams: ['CT', 'T'],
  },
  pistol: {
    slot: 2,
    category: 'pistol',
    price: 400,
    damage: 26,
    headshotMult: 3.2,
    fireRate: 0.18,
    magSize: 12,
    reserveAmmo: 36,
    reloadTime: 1.8,
    range: 120,
    auto: false,
    moveSpeedMult: 1.0,
    killReward: 300,
    recoilPitch: 0.018,
    recoilYaw: 0.008,
    baseSpread: 0.005,
    moveSpread: 0.025,
    adsFov: 52,
    sound: 'pistol',
    teams: ['CT', 'T'],
  },
  revolver: {
    slot: 2,
    category: 'pistol',
    price: 900,
    damage: 48,
    headshotMult: 3.2,
    fireRate: 0.38,
    magSize: 6,
    reserveAmmo: 30,
    reloadTime: 2.1,
    range: 130,
    auto: false,
    moveSpeedMult: 0.97,
    killReward: 300,
    recoilPitch: 0.05,
    recoilYaw: 0.02,
    baseSpread: 0.004,
    moveSpread: 0.05,
    adsFov: 50,
    sound: 'deagle',
    teams: ['CT', 'T'],
  },
  shotgun: {
    slot: 1,
    category: 'shotgun',
    price: 2000,
    damage: 15,
    headshotMult: 1.8,
    fireRate: 0.85,
    magSize: 6,
    reserveAmmo: 24,
    reloadTime: 2.8,
    range: 45,
    auto: false,
    moveSpeedMult: 0.92,
    killReward: 300,
    recoilPitch: 0.05,
    recoilYaw: 0.02,
    baseSpread: 0.01,
    moveSpread: 0.05,
    adsFov: 60,
    sound: 'shotgun',
    teams: ['CT', 'T'],
    pellets: 8,
    pelletSpread: 0.05,
  },
  sniper: {
    slot: 1,
    category: 'sniper',
    price: 4750,
    damage: 112,
    headshotMult: 3.5,
    fireRate: 1.35,
    magSize: 5,
    reserveAmmo: 25,
    reloadTime: 2.9,
    range: 420,
    auto: false,
    moveSpeedMult: 0.84,
    killReward: 100,
    recoilPitch: 0.065,
    recoilYaw: 0.014,
    baseSpread: 0.001,
    moveSpread: 0.085,
    unscopedSpread: 0.065,
    hasScope: true,
    adsFov: 22,
    sound: 'sniper',
    teams: ['CT', 'T'],
  },
};

// [id, nom affiché, famille, modèle GLB, caractéristiques propres]
// Les noms s'inspirent des armes réelles les plus proches des maquettes du pack.
const GUN_CATALOG = [
  // Fusils d'assaut
  ['ak47', 'AK-47', 'rifle', 'g50_ar_2', { sound: 'ak_47_shot', price: 2700, damage: 36, fireRate: 0.1, reloadTime: 2.3, range: 180, moveSpeedMult: 0.91, recoilPitch: 0.028, recoilYaw: 0.018 }],
  ['ar_m4a1', 'M4A1', 'rifle', 'g50_ar_1', { sound: 'm4a1_shot', price: 3100, damage: 33, fireRate: 0.088, reloadTime: 2.1, range: 170, moveSpeedMult: 0.93, }],
  ['ar_aks74u', 'AKS-74U', 'rifle', 'g50_ar_3', { sound: 'aks74u_shot', price: 2300, damage: 30, fireRate: 0.08, reloadTime: 2.0, range: 130, moveSpeedMult: 0.96 }],
  ['ar_g3a3', 'G3A3', 'rifle', 'g50_ar_4', { sound: 'g3a3_shot', price: 3300, damage: 41, fireRate: 0.12, magSize: 20, reserveAmmo: 80, reloadTime: 2.4, range: 200, moveSpeedMult: 0.88, recoilPitch: 0.032 }],
  ['ar_fal', 'FAL', 'rifle', 'g50_ar_5', { sound: 'fal_shot', price: 3400, damage: 42, fireRate: 0.11, magSize: 20, reserveAmmo: 80, reloadTime: 2.3, range: 195, moveSpeedMult: 0.89, recoilPitch: 0.031 }],
  ['ar_m16a1', 'M16A1', 'rifle', 'g50_ar2_1', { sound: 'm16a1_shot', price: 2800, damage: 35, fireRate: 0.1, magSize: 20, reserveAmmo: 80, reloadTime: 2.0, range: 185, }],
  ['ar_m16a4', 'M16A4', 'rifle', 'g50_ar2_2', { sound: 'm16a4_shot', price: 3000, damage: 34, fireRate: 0.092, reloadTime: 2.1, range: 180, }],
  ['ar_mk18', 'Mk18', 'rifle', 'g50_ar2_3', { sound: 'mk18_shot', price: 2600, damage: 31, fireRate: 0.085, reloadTime: 1.9, range: 140, moveSpeedMult: 0.95, }],
  ['ar_xm177', 'XM177', 'rifle', 'g50_ar2_4', { sound: 'xm177_shot', price: 2500, damage: 30, fireRate: 0.082, reloadTime: 1.9, range: 135, moveSpeedMult: 0.96, }],

  // Fusils bullpup
  ['bp_aug_a1', 'AUG A1', 'bullpup', 'g50_bullpup_1', { sound: 'aug_a1_shot', price: 3000, damage: 33, fireRate: 0.09, range: 170 }],
  ['bp_aug_a3', 'AUG A3', 'bullpup', 'g50_bullpup_2', { sound: 'aug_a3_shot', price: 3200, damage: 34, fireRate: 0.088, reloadTime: 2.0, range: 175 }],
  ['bp_tavor', 'Tavor 21', 'bullpup', 'g50_bullpup_3', { sound: 'tavor_21_shot', price: 3000, damage: 32, fireRate: 0.086, reloadTime: 2.0, range: 165, moveSpeedMult: 0.94 }],

  // Pistolets-mitrailleurs
  ['uzi', 'MAC-10', 'smg', 'g50_smg_1', { sound: 'mac10_shot', price: 1200, damage: 18, fireRate: 0.055, reloadTime: 1.8, range: 70, moveSpeedMult: 1.0, }],
  ['smg_mp9', 'MP9', 'smg', 'g50_smg_2', { sound: 'mp9_shot', price: 1400, damage: 20, fireRate: 0.065, reloadTime: 1.9, range: 85, moveSpeedMult: 1.0 }],
  ['smg_mat49', 'MAT-49', 'smg', 'g50_smg_3', { sound: 'mat49_shot', price: 1600, damage: 24, fireRate: 0.085, magSize: 32, reserveAmmo: 128, reloadTime: 2.1, range: 100, moveSpeedMult: 0.97 }],
  ['smg_ump45', 'UMP-45', 'smg', 'g50_smg_4', { sound: 'ump45_shot', price: 1800, damage: 28, fireRate: 0.1, magSize: 25, reserveAmmo: 100, reloadTime: 2.2, range: 105, moveSpeedMult: 0.95 }],
  ['mp5', 'MP5', 'smg', 'g50_smg_5', { sound: 'mp5_shot', price: 1500, damage: 22, fireRate: 0.08, reloadTime: 2.1, range: 95 }],

  // Pistolets
  ['glock', 'Glock 17', 'pistol', 'g50_pistol_1', { sound: 'glock_17_shot', price: 200, damage: 23, fireRate: 0.145, magSize: 17, reserveAmmo: 51, reloadTime: 1.7, range: 110 }],
  ['usp', 'USP Match', 'pistol', 'g50_pistol_6', { sound: 'usp_match_shot', price: 200, damage: 28, fireRate: 0.17, range: 120 }],
  ['pistol_g19', 'Glock 19', 'pistol', 'g50_pistol_2', { sound: 'glock_19_shot', price: 250, damage: 22, fireRate: 0.14, magSize: 15, reserveAmmo: 45, reloadTime: 1.6, range: 105 }],
  ['pistol_m1911', 'M1911', 'pistol', 'g50_pistol_3', { sound: 'm1911_shot', price: 500, damage: 34, fireRate: 0.22, magSize: 7, reserveAmmo: 28, reloadTime: 1.9, range: 125 }],
  ['pistol_p226', 'P226', 'pistol', 'g50_pistol_4', { sound: 'p226_shot', price: 450, damage: 27, fireRate: 0.18, magSize: 15, reserveAmmo: 45, range: 115 }],
  ['deagle', 'Desert Eagle', 'pistol', 'g50_pistol_5', { sound: 'desert_eagle_shot', price: 700, damage: 54, headshotMult: 3.4, fireRate: 0.34, magSize: 7, reserveAmmo: 35, reloadTime: 2.0, range: 140, moveSpeedMult: 0.96, recoilPitch: 0.048, recoilYaw: 0.016, baseSpread: 0.004, moveSpread: 0.055, adsFov: 50 }],

  // Revolvers
  ['rev_python', 'Colt Python', 'revolver', 'g50_revolver_1', { sound: 'python_shot', price: 900, damage: 48 }],
  ['rev_anaconda', 'Colt Anaconda', 'revolver', 'g50_revolver_2', { sound: 'anaconda_shot', price: 1000, damage: 52, fireRate: 0.4, reloadTime: 2.2, range: 135 }],
  ['rev_m629', 'Model 629', 'revolver', 'g50_revolver_3', { sound: 'model_629_shot', price: 950, damage: 50, fireRate: 0.39, range: 132 }],
  ['rev_detective', 'Detective Special', 'revolver', 'g50_revolver_4', { sound: 'detective_shot', price: 600, damage: 40, fireRate: 0.3, reserveAmmo: 24, reloadTime: 1.8, range: 100, moveSpeedMult: 1.0 }],
  ['rev_peacemaker', 'Peacemaker', 'revolver', 'g50_revolver_5', { sound: 'peacemaker_shot', price: 850, damage: 50, fireRate: 0.45, reloadTime: 2.4, range: 140 }],

  // Fusils à pompe
  ['shotgun', 'Mossberg 590', 'shotgun', 'g50_shotgun_2', { sound: 'mossberg_590_shot', damage: 15, range: 45 }],
  ['sg_870', 'Remington 870', 'shotgun', 'g50_shotgun_1', { sound: 'remington_870_shot', price: 1900, damage: 16, fireRate: 0.9, magSize: 5, reserveAmmo: 20, reloadTime: 2.7, range: 46 }],
  ['sg_1897', 'Winchester 1897', 'shotgun', 'g50_shotgun_3', { sound: 'winchester_1897_shot', price: 1800, damage: 14, fireRate: 0.7, magSize: 5, reserveAmmo: 20, reloadTime: 3.0, range: 42 }],
  ['sg_ithaca', 'Ithaca 37', 'shotgun', 'g50_shotgun_4', { sound: 'ithaca_37_shot', price: 2100, damage: 15, fireRate: 0.8, magSize: 5, reserveAmmo: 20, reloadTime: 2.6, range: 50 }],
  ['sg_sawedoff', 'Canon scié', 'shotgun', 'g50_shotgun_sawedoff', { sound: 'sawedoff_shot', price: 900, damage: 18, fireRate: 0.6, magSize: 2, reserveAmmo: 12, reloadTime: 2.2, range: 28, moveSpeedMult: 1.0 }],
  ['sg_shortstock', 'Mossberg 500', 'shotgun', 'g50_shotgun_shortstock', { sound: 'mossberg_500_shot', price: 1950, damage: 15, fireRate: 0.82, magSize: 5, reserveAmmo: 20, reloadTime: 2.7, range: 44 }],

  // Fusils de précision
  ['awp', 'AWP', 'sniper', 'g50_sniper_3', { sound: 'awp_shot', damage: 112, range: 420 }],
  ['sn_700', 'Remington 700', 'sniper', 'g50_sniper_1', { sound: 'remington_700_shot', price: 4300, damage: 105, fireRate: 1.2, reloadTime: 2.8, range: 380, moveSpeedMult: 0.86 }],
  ['sn_awm', 'AWM', 'sniper', 'g50_sniper_2', { sound: 'awm_shot', price: 5000, damage: 120, fireRate: 1.45, reloadTime: 3.0, range: 450, moveSpeedMult: 0.82 }],
  ['sn_m24', 'M24', 'sniper', 'g50_sniper_4', { sound: 'm24_shot', price: 4400, damage: 108, fireRate: 1.3, range: 400, moveSpeedMult: 0.85 }],
  ['sn_svd', 'SVD', 'sniper', 'g50_sniper_5', { sound: 'svd_shot', price: 3800, damage: 86, fireRate: 0.6, magSize: 10, reserveAmmo: 40, reloadTime: 2.6, range: 350, moveSpeedMult: 0.88, adsFov: 26 }],
  ['sn_m82', 'Barrett M82', 'sniper', 'g50_sniper_6', { sound: 'barrett_m82_shot', price: 5600, damage: 135, fireRate: 1.6, magSize: 10, reserveAmmo: 30, reloadTime: 3.2, range: 480, moveSpeedMult: 0.8 }],
];

export const WEAPONS = {
  knife: {
    id: 'knife',
    name: 'Baïonnette',
    slot: 3,
    category: 'melee',
    model: 'g50_bayonet',
    price: 0,
    damage: 42,
    headshotMult: 1.5,
    fireRate: 0.48,
    magSize: 0,
    reserveAmmo: 0,
    reloadTime: 0,
    range: 2.6,
    auto: true,
    moveSpeedMult: 1.08,
    killReward: 1500,
    recoilPitch: 0,
    recoilYaw: 0,
    baseSpread: 0,
    moveSpread: 0,
    adsFov: 60,
    sound: 'knife',
    teams: ['CT', 'T'],
  },
};

for (const [id, name, family, model, stats] of GUN_CATALOG) {
  WEAPONS[id] = { ...GUN_BASES[family], ...stats, id, name, model };
}

// Toutes les armes à feu du catalogue (ordre d'affichage de l'armurerie / du butin)
export const WEAPON_IDS = GUN_CATALOG.map(([id]) => id);

// ---------------------------------------------------------------------------
// Accessoires montables (mêmes maquettes Quaternius Guns50)
// ---------------------------------------------------------------------------
export const ATTACHMENT_SLOTS = {
  scope: 'VISEUR',
  muzzle: 'CANON',
  underbarrel: 'SOUS-CANON',
  stock: 'CROSSE',
};

export const ATTACHMENTS = {
  scope_1: { id: 'scope_1', name: 'Viseur reflex', slot: 'scope', model: 'at_scope_1', unlockLevel: 2, effects: { adsFov: -3 } },
  scope_2: { id: 'scope_2', name: 'Viseur 4x', slot: 'scope', model: 'at_scope_2', unlockLevel: 4, effects: { adsFov: -7, range: 20 } },
  scope_3: { id: 'scope_3', name: 'Lunette longue', slot: 'scope', model: 'at_scope_3', unlockLevel: 6, effects: { adsFov: -9, range: 30 } },
  silencer_1: { id: 'silencer_1', name: 'Silencieux', slot: 'muzzle', model: 'at_silencer_1', unlockLevel: 3, effects: { damage: -2, range: -10 } },
  silencer_2: { id: 'silencer_2', name: 'Silencieux lourd', slot: 'muzzle', model: 'at_silencer_2', unlockLevel: 5, effects: { damage: -3, range: -15, recoilPitch: -0.004 } },
  silencer_3: { id: 'silencer_3', name: 'Modérateur', slot: 'muzzle', model: 'at_silencer_3', unlockLevel: 7, effects: { damage: -4, range: -20, recoilPitch: -0.006 } },
  silencer_long: { id: 'silencer_long', name: 'Silencieux long', slot: 'muzzle', model: 'at_silencer_long', unlockLevel: 8, effects: { damage: -3, range: 5, moveSpeedMult: -0.02 } },
  silencer_short: { id: 'silencer_short', name: 'Silencieux court', slot: 'muzzle', model: 'at_silencer_short', unlockLevel: 2, effects: { damage: -1, range: -8 } },
  grip: { id: 'grip', name: 'Poignée avant', slot: 'underbarrel', model: 'at_grip', unlockLevel: 3, effects: { recoilPitch: -0.004, baseSpread: -0.001 } },
  bipod: { id: 'bipod', name: 'Bipied', slot: 'underbarrel', model: 'at_bipod', unlockLevel: 5, effects: { moveSpread: -0.012 } },
  flashlight: { id: 'flashlight', name: 'Lampe tactique', slot: 'underbarrel', model: 'at_flashlight', unlockLevel: 2, effects: {} },
  bayonet: { id: 'bayonet', name: 'Baïonnette', slot: 'underbarrel', model: 'at_bayonet', unlockLevel: 4, effects: { range: 0.5 } },
  stock: { id: 'stock', name: 'Crosse tactique', slot: 'stock', model: 'at_stock', unlockLevel: 4, effects: { recoilPitch: -0.003, moveSpread: -0.006 } },
  tripod: { id: 'tripod', name: 'Trépied', slot: 'underbarrel', model: 'at_tripod', unlockLevel: 7, effects: { moveSpeedMult: -0.04, baseSpread: -0.002 } },
};

// Emplacements d'accessoires disponibles par catégorie d'arme
export const ATTACHMENTS_BY_CATEGORY = {
  rifle: ['scope', 'muzzle', 'underbarrel', 'stock'],
  smg: ['scope', 'muzzle', 'underbarrel', 'stock'],
  pistol: ['scope', 'muzzle'],
  shotgun: ['muzzle', 'underbarrel', 'stock'],
  sniper: ['scope', 'muzzle', 'underbarrel', 'stock'],
  melee: [],
  launcher: [],
};

// Copie des caractéristiques d'origine, avant application des accessoires
const WEAPON_BASE_STATS = new Map(Object.entries(WEAPONS).map(([id, w]) => [id, { ...w }]));

// Applique la configuration d'accessoires du joueur aux caractéristiques des armes
export function applyAttachmentLoadout(loadout = {}) {
  for (const [id, w] of Object.entries(WEAPONS)) {
    const base = WEAPON_BASE_STATS.get(id);
    if (!base) continue;
    Object.assign(w, base);
    for (const attId of loadout[id] || []) {
      const att = ATTACHMENTS[attId];
      if (!att) continue;
      for (const [k, v] of Object.entries(att.effects || {})) {
        if (typeof w[k] === 'number') w[k] = Math.round((w[k] + v) * 1000) / 1000;
      }
    }
  }
}

export const UTILITY_ITEMS = {
  armor: {
    id: 'armor',
    name: 'Gilet pare-balles + Casque',
    price: 1000,
    desc: '100 armure + protection tête',
  },
  he: {
    id: 'he',
    name: 'Grenade HE',
    price: 300,
    desc: 'Explosion à zone d’effet (touche 4)',
  },
  flash: {
    id: 'flash',
    name: 'Grenade Flashbang',
    price: 200,
    desc: 'Aveugle les ennemis (touche 5)',
  },
};

export const BUY_ORDER_BY_TEAM = {
  CT: ['deagle', 'mp5', 'ak47', 'awp'],
  T: ['deagle', 'mp5', 'ak47', 'awp'],
};
