import * as THREE from 'three';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';

const TEXTURE_LIST = [
  'wall_plaster',
  'wall_sandstone',
  'wall_sandstone_normal',
  'wall_accent',
  'floor_concrete',
  'floor_sand',
  'floor_sand_normal',
  'crate_wood',
  'crate_wood_normal',
  'door_metal',
  'door_metal_normal',
  'metal_plate',
];

const MODEL_LIST = [
  'enemy',
  'weapon_rifle'
];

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
};
const PROP_MODEL_LIST = Object.keys(PROP_MODEL_PATHS);

export const ASSETS_CREDITS = {
  textures: [
    { name: 'beige_wall_001, sandstone_blocks_04, yellow_plaster, concrete_floor_worn_001, coast_sand_01, wooden_planks, rusty_corrugated_iron, metal_plate_02', source: 'Poly Haven (polyhaven.com)', license: 'CC0 1.0 (Domaine Public)' },
  ],
  sfx: [
    { name: 'Tirs (cz.wav, sks.wav, mosin.wav, shotty.wav — découpés en coups simples)', source: 'OpenGameArt — Gunshot Sounds (Vincent Sevedge)', license: 'CC-BY 3.0' },
    { name: 'Rechargements (gunreload1.wav, assaultriflereload1_0.wav, shotguncock_0.wav)', source: 'OpenGameArt — Gun Reload Sounds (Joaken)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'Tir silencieux (silencer.wav)', source: 'OpenGameArt — Hollywood Style Pistol Silencer', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'Bruits de pas sable & pierre (Fantozzi-footsteps)', source: 'OpenGameArt — Fantozzi\'s Footsteps (Raassh / Fantozzi)', license: 'CC0 1.0 (Domaine Public)' },
    { name: 'Explosion (synthetic_explosion_1.flac)', source: 'OpenGameArt — Synthesized Explosion (megaboots)', license: 'CC0 1.0 (Domaine Public)' },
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
    { name: 'weapon_rifle.glb (q-guns50-assaultrifle-2.glb — AK-47)', source: 'Quaternius via Touhid-HZ/shooter-asset-library (GitHub)', license: 'CC0 1.0 (Domaine Public)' },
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
          tex.anisotropy = 4;
          tex.colorSpace = isNormal ? THREE.NoColorSpace : THREE.SRGBColorSpace;
          assets.textures[key] = tex;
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
    ...MODEL_LIST.map((key) => loadModel(key, `assets/models/${key}.glb`)),
    ...PROP_MODEL_LIST.map((key) => loadModel(key, `assets/models/props/${PROP_MODEL_PATHS[key]}`)),
  ];

  await Promise.all([...textureJobs, ...modelJobs]);
  return assets;
}
