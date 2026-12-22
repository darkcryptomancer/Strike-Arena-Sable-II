import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const TEXTURE_LIST = [
  'wall_plaster',
  'wall_sandstone',
  'wall_accent',
  'floor_concrete',
  'floor_sand',
  'crate_wood',
  'door_metal',
  'metal_plate',
];

// Résolution des textures du monde : basse résolution assumée, style toon
// (aplats), beaucoup plus légère à uploader et à échantillonner qu'un 1024².
const TEXTURE_SIZE = 256;

// Convertit une texture photographique en texture stylisée « toon » :
// basse résolution, couleurs plus vives et aplats simplifiés (façon Fortnite).
export function toStylizedTexture(tex, size = TEXTURE_SIZE) {
  const canvas = document.createElement('canvas');
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext('2d');
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(tex.image, 0, 0, size, size);

  const img = ctx.getImageData(0, 0, size, size);
  const d = img.data;
  const levels = 7; // paliers par canal : aspect aplat « cartoon »
  const step = 255 / levels;
  for (let i = 0; i < d.length; i += 4) {
    const r = d[i];
    const g = d[i + 1];
    const b = d[i + 2];
    const lum = 0.299 * r + 0.587 * g + 0.114 * b;
    // Saturation + contraste légers avant quantification
    const sr = lum + (r - lum) * 1.35;
    const sg = lum + (g - lum) * 1.35;
    const sb = lum + (b - lum) * 1.35;
    d[i] = Math.max(0, Math.min(255, Math.round(sr / step) * step));
    d[i + 1] = Math.max(0, Math.min(255, Math.round(sg / step) * step));
    d[i + 2] = Math.max(0, Math.min(255, Math.round(sb / step) * step));
  }
  ctx.putImageData(img, 0, 0);

  const out = new THREE.CanvasTexture(canvas);
  out.wrapS = tex.wrapS;
  out.wrapT = tex.wrapT;
  out.colorSpace = tex.colorSpace;
  out.anisotropy = 2;
  out.needsUpdate = true;
  tex.dispose();
  return out;
}

const MODEL_PATHS = {
  enemy: 'enemy.glb',
  enemy_soldier: 'enemy_soldier.glb',
  enemy_hazmat: 'enemy_hazmat.glb',
  weapon_rifle: 'weapon_rifle.glb',
  // Armes Quaternius Guns50 (CC0, low-poly) pour la vue à la première personne.
  // Chaque variante du pack est une arme distincte (voir GUN_CATALOG dans weapons.js).
  g50_bayonet: 'weapons/q-guns50-bayonet.glb',
  g50_pistol_1: 'weapons/q-guns50-pistol-1.glb',
  g50_pistol_2: 'weapons/q-guns50-pistol-2.glb',
  g50_pistol_3: 'weapons/q-guns50-pistol-3.glb',
  g50_pistol_4: 'weapons/q-guns50-pistol-4.glb',
  g50_pistol_5: 'weapons/q-guns50-pistol-5.glb',
  g50_pistol_6: 'weapons/q-guns50-pistol-6.glb',
  g50_revolver_1: 'weapons/q-guns50-revolver-1.glb',
  g50_revolver_2: 'weapons/q-guns50-revolver-2.glb',
  g50_revolver_3: 'weapons/q-guns50-revolver-3.glb',
  g50_revolver_4: 'weapons/q-guns50-revolver-4.glb',
  g50_revolver_5: 'weapons/q-guns50-revolver-5.glb',
  g50_smg_1: 'weapons/q-guns50-submachinegun-1.glb',
  g50_smg_2: 'weapons/q-guns50-submachinegun-2.glb',
  g50_smg_3: 'weapons/q-guns50-submachinegun-3.glb',
  g50_smg_4: 'weapons/q-guns50-submachinegun-4.glb',
  g50_smg_5: 'weapons/q-guns50-submachinegun-5.glb',
  g50_shotgun_1: 'weapons/q-guns50-shotgun-1.glb',
  g50_shotgun_2: 'weapons/q-guns50-shotgun-2.glb',
  g50_shotgun_3: 'weapons/q-guns50-shotgun-3.glb',
  g50_shotgun_4: 'weapons/q-guns50-shotgun-4.glb',
  g50_shotgun_sawedoff: 'weapons/q-guns50-shotgun-sawedoff.glb',
  g50_shotgun_shortstock: 'weapons/q-guns50-shotgun-shortstock.glb',
  g50_sniper_1: 'weapons/q-guns50-sniperrifle-1.glb',
  g50_sniper_2: 'weapons/q-guns50-sniperrifle-2.glb',
  g50_sniper_3: 'weapons/q-guns50-sniperrifle-3.glb',
  g50_sniper_4: 'weapons/q-guns50-sniperrifle-4.glb',
  g50_sniper_5: 'weapons/q-guns50-sniperrifle-5.glb',
  g50_sniper_6: 'weapons/q-guns50-sniperrifle-6.glb',
  g50_ar_1: 'weapons/q-guns50-assaultrifle-1.glb',
  g50_ar_2: 'weapons/q-guns50-assaultrifle-2.glb',
  g50_ar_3: 'weapons/q-guns50-assaultrifle-3.glb',
  g50_ar_4: 'weapons/q-guns50-assaultrifle-4.glb',
  g50_ar_5: 'weapons/q-guns50-assaultrifle-5.glb',
  g50_ar2_1: 'weapons/q-guns50-assaultrifle2-1.glb',
  g50_ar2_2: 'weapons/q-guns50-assaultrifle2-2.glb',
  g50_ar2_3: 'weapons/q-guns50-assaultrifle2-3.glb',
  g50_ar2_4: 'weapons/q-guns50-assaultrifle2-4.glb',
  g50_bullpup_1: 'weapons/q-guns50-bullpup-1.glb',
  g50_bullpup_2: 'weapons/q-guns50-bullpup-2.glb',
  g50_bullpup_3: 'weapons/q-guns50-bullpup-3.glb',
  // Accessoires montables sur les armes
  at_bayonet: 'weapons/attachments/q-guns50-bayonet.glb',
  at_bipod: 'weapons/attachments/q-guns50-bipod.glb',
  at_flashlight: 'weapons/attachments/q-guns50-flashlight.glb',
  at_grip: 'weapons/attachments/q-guns50-grip.glb',
  at_scope_1: 'weapons/attachments/q-guns50-scope-1.glb',
  at_scope_2: 'weapons/attachments/q-guns50-scope-2.glb',
  at_scope_3: 'weapons/attachments/q-guns50-scope-3.glb',
  at_silencer_1: 'weapons/attachments/q-guns50-silencer-1.glb',
  at_silencer_2: 'weapons/attachments/q-guns50-silencer-2.glb',
  at_silencer_3: 'weapons/attachments/q-guns50-silencer-3.glb',
  at_silencer_long: 'weapons/attachments/q-guns50-silencer-long.glb',
  at_silencer_short: 'weapons/attachments/q-guns50-silencer-short.glb',
  at_stock: 'weapons/attachments/q-guns50-stock.glb',
  at_tripod: 'weapons/attachments/q-guns50-tripod.glb',
  // Lance-roquettes et grenades (Kenney, CC0)
  wpn_rocketlauncher: 'weapons/k-weapon-rocketlauncher.glb',
  wpn_grenade: 'weapons/k-weapon-grenade.glb',
  wpn_grenadeflash: 'weapons/k-weapon-grenadeflash.glb',
};

// Personnages du pack « Ultimate Animated Character Pack » (Quaternius, CC0) :
// même squelette et mêmes animations pour tous. Soldier_Male garde ses animations
// (référence partagée) ; les autres fichiers sont allégés (animations retirées).
const CHARACTER_FILES = [
  'BlueSoldier_Female', 'BlueSoldier_Male',
  'Casual2_Female', 'Casual2_Male',
  'Casual3_Female', 'Casual3_Male',
  'Casual_Bald', 'Casual_Female', 'Casual_Male',
  'Chef_Female', 'Chef_Hat', 'Chef_Male',
  'Cow',
  'Cowboy_Female', 'Cowboy_Hair', 'Cowboy_Male',
  'Doctor_Female_Old', 'Doctor_Female_Young', 'Doctor_Male_Old', 'Doctor_Male_Young',
  'Elf',
  'Goblin_Female', 'Goblin_Male',
  'Kimono_Female', 'Kimono_Male',
  'Knight_Golden_Female', 'Knight_Golden_Male', 'Knight_Male',
  'Ninja_Female', 'Ninja_Male', 'Ninja_Male_Hair', 'Ninja_Sand', 'Ninja_Sand_Female',
  'OldClassy_Female', 'OldClassy_Male',
  'Pirate_Female', 'Pirate_Male',
  'Pug',
  'Soldier_Female', 'Soldier_Male',
  'Suit_Female', 'Suit_Male',
  'VikingHelmet', 'Viking_Female', 'Viking_Male',
  'Witch', 'Wizard',
  'Worker_Female', 'Worker_Male',
  'Zombie_Female', 'Zombie_Male',
];

export const CHARACTER_MODEL_VARIANTS = CHARACTER_FILES.map(
  (name) => `char_${name.toLowerCase().replace(/[^a-z0-9]+/g, '_')}`
);

for (const name of CHARACTER_FILES) {
  MODEL_PATHS[`char_${name.toLowerCase().replace(/[^a-z0-9]+/g, '_')}`] = `characters/${name}.gltf`;
}

const MODEL_LIST = Object.keys(MODEL_PATHS);

// Modèles de décor CC0 (Kenney / Quaternius via shooter-asset-library) dans assets/models/props/
const PROP_MODEL_PATHS = {
  palm: 'palm.glb', palm_tall: 'palm_tall.glb', tree: 'tree.glb', cactus: 'cactus.glb', trashcan: 'trashcan.glb',
  car_sedan: 'car/car_sedan.glb', car_suv: 'car/car_suv.glb', car_van: 'car/car_van.glb',
  car_taxi: 'car/car_taxi.glb', car_police: 'car/car_police.glb', car_truck: 'car/car_truck.glb',
  boat_speed: 'watercraft/boat_speed.glb', boat_row: 'watercraft/boat_row.glb', boat_sail: 'watercraft/boat_sail.glb',
  barrel: 'survival/barrel.glb', crate: 'survival/crate.glb',
  dumpster: 'retro/dumpster.glb', bench: 'retro/bench.glb', pallet: 'retro/pallet.glb', barrier: 'retro/barrier.glb',
  q_twisted_1: 'quat/q_twisted_1.glb', q_twisted_2: 'quat/q_twisted_2.glb',
  q_dead_1: 'quat/q_dead_1.glb', q_dead_2: 'quat/q_dead_2.glb',
  q_common_1: 'quat/q_common_1.glb', q_pine_1: 'quat/q_pine_1.glb',
  q_bush: 'quat/q_bush.glb', q_bush_flowers: 'quat/q_bush_flowers.glb',
  q_plant_1: 'quat/q_plant_1.glb',
  q_grass_green_short: 'quat/q_grass_green_short.glb', q_grass_green_tall: 'quat/q_grass_green_tall.glb',
  q_grass_dry_short: 'quat/q_grass_dry_short.glb', q_grass_dry_tall: 'quat/q_grass_dry_tall.glb',
  q_rock_1: 'quat/q_rock_1.glb', q_rock_2: 'quat/q_rock_2.glb', q_rock_3: 'quat/q_rock_3.glb',
  q_pebble_1: 'quat/q_pebble_1.glb', q_pebble_2: 'quat/q_pebble_2.glb', q_pebble_3: 'quat/q_pebble_3.glb',
  toon_container_long: 'toon/Container_Long.gltf', toon_container_small: 'toon/Container_Small.gltf',
  toon_crate: 'toon/Crate.gltf', toon_box_1: 'toon/CardboardBoxes_1.gltf', toon_box_2: 'toon/CardboardBoxes_2.gltf', toon_box_3: 'toon/CardboardBoxes_3.gltf',
  toon_pallet: 'toon/Pallet.gltf', toon_pallet_broken: 'toon/Pallet_Broken.gltf', toon_planks: 'toon/WoodPlanks.gltf',
  toon_sack: 'toon/SackTrench.gltf', toon_sack_small: 'toon/SackTrench_Small.gltf',
  toon_barrier_single: 'toon/Barrier_Single.gltf', toon_barrier_large: 'toon/Barrier_Large.gltf',
  toon_trash: 'toon/TrashContainer.gltf', toon_streetlight: 'toon/StreetLight.gltf',
  toon_cone: 'toon/TrafficCone.gltf', toon_barrel: 'toon/ExplodingBarrel.gltf', toon_barrel_spilled: 'toon/ExplodingBarrel_Spilled.gltf',
  toon_gascan: 'toon/GasCan.gltf', toon_gastank: 'toon/GasTank.gltf', toon_tires: 'toon/Debris_Tires.gltf',
  toon_debris_pile: 'toon/Debris_Pile.gltf', toon_broken_car: 'toon/Debris_BrokenCar.gltf', toon_pipes: 'toon/Pipes.gltf',
  toon_tank: 'toon/Tank.gltf', toon_watertank: 'toon/WaterTank_Platform.gltf',
  toon_tree_1: 'toon/Tree_1.gltf', toon_tree_2: 'toon/Tree_2.gltf', toon_tree_3: 'toon/Tree_3.gltf', toon_tree_4: 'toon/Tree_4.gltf',
  toon_sofa: 'toon/Sofa.gltf',
  toon_structure_1: 'toon/Structure_1.gltf',
  toon_watertank: 'toon/WaterTank.glb',

  // Kit de bâtiments/structures CC0 (Kenney via shooter-asset-library) - assets/models/props/kit/
  bld_shop_a: 'kit/city-commercial-building-a.glb', bld_shop_b: 'kit/city-commercial-building-b.glb',
  bld_shop_c: 'kit/city-commercial-building-c.glb', bld_shop_d: 'kit/city-commercial-building-d.glb',
  bld_shop_e: 'kit/city-commercial-building-e.glb', bld_shop_f: 'kit/city-commercial-building-f.glb',
  bld_shop_g: 'kit/city-commercial-building-g.glb', bld_shop_h: 'kit/city-commercial-building-h.glb',
  bld_shop_i: 'kit/city-commercial-building-i.glb', bld_shop_j: 'kit/city-commercial-building-j.glb',
  bld_shop_k: 'kit/city-commercial-building-k.glb', bld_shop_l: 'kit/city-commercial-building-l.glb',
  bld_shop_m: 'kit/city-commercial-building-m.glb', bld_shop_n: 'kit/city-commercial-building-n.glb',
  bld_tower_a: 'kit/city-commercial-building-skyscraper-a.glb', bld_tower_b: 'kit/city-commercial-building-skyscraper-b.glb',
  bld_tower_c: 'kit/city-commercial-building-skyscraper-c.glb', bld_tower_d: 'kit/city-commercial-building-skyscraper-d.glb',
  bld_tower_e: 'kit/city-commercial-building-skyscraper-e.glb',
  bld_factory_a: 'kit/city-industrial-building-a.glb', bld_factory_b: 'kit/city-industrial-building-b.glb',
  bld_factory_c: 'kit/city-industrial-building-c.glb', bld_factory_d: 'kit/city-industrial-building-d.glb',
  bld_factory_e: 'kit/city-industrial-building-e.glb', bld_factory_f: 'kit/city-industrial-building-f.glb',
  bld_factory_g: 'kit/city-industrial-building-g.glb', bld_factory_h: 'kit/city-industrial-building-h.glb',
  bld_house_a: 'kit/city-suburban-building-type-a.glb', bld_house_b: 'kit/city-suburban-building-type-b.glb',
  bld_house_c: 'kit/city-suburban-building-type-c.glb', bld_house_d: 'kit/city-suburban-building-type-d.glb',
  bld_house_e: 'kit/city-suburban-building-type-e.glb', bld_house_f: 'kit/city-suburban-building-type-f.glb',
  bld_house_g: 'kit/city-suburban-building-type-g.glb', bld_house_h: 'kit/city-suburban-building-type-h.glb',
  bld_house_i: 'kit/city-suburban-building-type-i.glb', bld_house_j: 'kit/city-suburban-building-type-j.glb',
  bld_block: 'kit/modular-buildings-building-block.glb',
  road_straight: 'kit/city-roads-road-straight.glb', road_intersection: 'kit/city-roads-road-intersection.glb',
  road_crossing: 'kit/city-roads-road-crossing.glb', road_bend: 'kit/city-roads-road-bend.glb',
  road_cone: 'kit/city-roads-construction-cone.glb',
  fence_wood: 'kit/city-suburban-fence.glb', planter_wood: 'kit/city-suburban-planter.glb',
  fac_short: 'kit/factory-structure-short.glb', fac_medium: 'kit/factory-structure-medium.glb',
  fac_high: 'kit/factory-structure-high.glb', fac_tall: 'kit/factory-structure-tall.glb',
  fac_wall: 'kit/factory-structure-wall.glb', fac_doorway: 'kit/factory-structure-doorway.glb',
  fac_window: 'kit/factory-structure-window.glb', fac_machine: 'kit/factory-machine.glb',
  fac_machine_fort: 'kit/factory-machine-fortified.glb',
  fac_cog_a: 'kit/factory-cog-a.glb', fac_cog_b: 'kit/factory-cog-b.glb', fac_cog_c: 'kit/factory-cog-c.glb',
  fac_pipe: 'kit/factory-pipe-large.glb', fac_hopper: 'kit/factory-hopper-square.glb',
};
const PROP_MODEL_LIST = Object.keys(PROP_MODEL_PATHS);

export const ASSETS_CREDITS = {
  textures: [
    { name: 'beige_wall_001, sandstone_blocks_04, yellow_plaster, concrete_floor_worn_001, coast_sand_01, wooden_planks, rusty_corrugated_iron, metal_plate_02', source: 'Poly Haven (polyhaven.com)', license: 'CC0 1.0 (Domaine Public)' },
  ],
  sfx: [
    { name: 'Tirs, rechargements, culasse, pas (sable/pierre) et explosion', source: 'vinish.dev — Free Sound Effects (https://vinish.dev/free-sound-effects)', license: 'CC BY 4.0' },
  ],
  music: [
    { name: 'Thème du menu (cyberpunkmenu.mp3)', source: 'OpenGameArt — Cyberpunk Menu Music', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'Ambiance tactique (Searching.ogg)', source: 'OpenGameArt — Searching (qubodup)', license: 'CC0 1.0 (Domaine Public)' },
  ],
  engine: [
    { name: 'Three.js v0.170.0 (incl. GLTFLoader, BufferGeometryUtils, SkeletonUtils)', source: 'threejs.org', license: 'MIT' },
  ],
  models: [
    { name: 'enemy.glb (q-toonshooter-character-enemy.glb, 17 animations)', source: 'Quaternius via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'enemy_soldier.glb (q-toonshooter-character-soldier.glb) et enemy_hazmat.glb (q-toonshooter-character-hazmat.glb) — variantes d\'ennemis', source: 'Quaternius via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'weapon_rifle.glb (q-guns50-assaultrifle-2.glb — AK-47) et assets/models/weapons/q-guns50-*.glb — fusils d\'assaut, pistolets, revolver, PM, fusil à pompe, sniper, baïonnette (armes du joueur)', source: 'Quaternius via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'assets/models/props/*.glb + car/, watercraft/, survival/, retro/ — palmiers, arbres, cactus, poubelle ; voitures, bateaux, baril, caisse, benne, banc, palette, barrière', source: 'Kenney via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'assets/models/props/quat/*.glb — arbres rouges tordus, arbres morts, arbres verts, pins, buissons, agave, herbes sèches/vertes, rochers, galets (Stylized Nature MegaKit — édition Standard gratuite)', source: 'Quaternius via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'assets/models/props/toon/*.gltf — conteneurs, caisses, cartons, palettes, planches, sacs de sable, barrières, benne, lampadaire, cônes, barils, jerricans, bouteille de gaz, pneus, débris, épave, tank, structure toon, arbres toon, canalisations, château d\'eau, sofa (Toon Shooter Game Kit)', source: 'Quaternius (quaternius.com)', license: 'CC0 1.0 (Domaine Public)' },
  ],
};

export async function loadAllAssets(onProgress) {
  const textureLoader = new THREE.TextureLoader();
  const gltfLoader = new GLTFLoader();
  const assets = { textures: {}, models: {}, modelAnimations: {} };
  let loaded = 0;
  const total = TEXTURE_LIST.length + MODEL_LIST.length + PROP_MODEL_LIST.length;

  const textureJobs = TEXTURE_LIST.map((key) => {
    const isNormal = key.endsWith('_normal');
    return new Promise((resolve) => {
      textureLoader.load(
        `assets/textures/${key}.jpg`,
        (tex) => {
          tex.wrapS = THREE.RepeatWrapping;
          tex.wrapT = THREE.RepeatWrapping;
          tex.anisotropy = 2;
          tex.colorSpace = isNormal ? THREE.NoColorSpace : THREE.SRGBColorSpace;
          // Textures du monde allégées + stylisées (les normal maps ne sont plus chargées)
          assets.textures[key] = isNormal ? tex : toStylizedTexture(tex);
          loaded++;
          onProgress?.(loaded / total, `Texture : ${key}`);
          resolve();
        },
        undefined,
        () => {
          console.warn(`Texture manquante: ${key}`);
          loaded++;
          onProgress?.(loaded / total, `Fallback : ${key}`);
          resolve();
        }
      );
    });
  });

  const loadModel = (key, url) => new Promise((resolve) => {
    gltfLoader.load(
      url,
      (gltf) => {
        assets.models[key] = gltf.scene;
        assets.modelAnimations[key] = gltf.animations || [];
        // Filtrage anisotrope des textures des modèles : sans ça les façades,
        // toits et accessoires scintillent (clignotent) vus de biais ou en
        // mouvement. three.js plafonne la valeur au maximum du GPU.
        gltf.scene.traverse((o) => {
          if (!o.isMesh || !o.material) return;
          const mats = Array.isArray(o.material) ? o.material : [o.material];
          for (const m of mats) {
            for (const slot of ['map', 'normalMap', 'roughnessMap', 'metalnessMap', 'emissiveMap', 'aoMap']) {
              if (m[slot]) m[slot].anisotropy = 8;
            }
          }
        });
        loaded++;
        onProgress?.(loaded / total, `Modèle : ${key}`);
        resolve();
      },
      undefined,
      () => {
        console.warn(`Modèle manquant : ${key}`);
        loaded++;
        onProgress?.(loaded / total, `Fallback : ${key}`);
        resolve();
      }
    );
  });

  const modelJobs = [
    ...MODEL_LIST.map((key) => loadModel(key, `assets/models/${MODEL_PATHS[key]}`)),
    ...PROP_MODEL_LIST.map((key) => loadModel(key, `assets/models/props/${PROP_MODEL_PATHS[key]}`)),
  ];

  await Promise.all([...textureJobs, ...modelJobs]);

  // Le squelette est commun à tous les personnages du pack : on partage les clips
  // du seul fichier complet entre toutes les variantes.
  const sharedCharacterClips =
    CHARACTER_MODEL_VARIANTS.map((key) => assets.modelAnimations[key] || []).find((clips) => clips.length > 0) || [];
  for (const key of CHARACTER_MODEL_VARIANTS) {
    if (!(assets.modelAnimations[key] || []).length) assets.modelAnimations[key] = sharedCharacterClips;
  }

  return assets;
}
