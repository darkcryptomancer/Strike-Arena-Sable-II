# Crédits & Licences des Assets — Strike Arena (Sable II)

Tous les assets graphiques, sonores, musicaux et moteurs utilisés dans ce projet sont **gratuits et libres de droit** (CC0 1.0 Domaine Public, CC-BY 3.0 avec attribution, ou licence MIT).

## Modèles 3D (CC0 1.0 — Domaine Public)
Source : **Quaternius** via **Touhid-HZ/shooter-asset-library** — https://github.com/Touhid-HZ/shooter-asset-library
- `assets/models/enemy.glb` — `q-toonshooter-character-enemy.glb` (personnage riggé avec 17 animations et variantes d'armes)
- `assets/models/enemy_soldier.glb` — `q-toonshooter-character-soldier.glb` (variante soldat, 17 animations et variantes d'armes)
- `assets/models/enemy_hazmat.glb` — `q-toonshooter-character-hazmat.glb` (variante combinaison hazmat, 17 animations et variantes d'armes)
- `assets/models/weapon_rifle.glb` — `q-guns50-assaultrifle-2.glb` (fusil d'assaut style AK-47)
- `assets/models/weapons/q-guns50-*.glb` — **Quaternius Guns50** (CC0) : 40 armes à feu (fusils d'assaut, bullpups, PM, pistolets, revolvers, fusils à pompe, fusils de précision) + baïonnette
- `assets/models/weapons/attachments/q-guns50-*.glb` — accessoires Guns50 (viseurs, silencieux, poignées, bipied, lampe, baïonnette, crosse, trépied)

### Personnages animés (CC0 1.0)
- `assets/models/characters/*.gltf` — **Ultimate Animated Character Pack** par **Quaternius** (quaternius.com) : 51 personnages (soldats, ninjas, cowboys, pirates, chevaliers, robots de science-fiction…), squelette et animations communs. Les animations dupliquées ont été retirées de chaque fichier (seul `Soldier_Male.gltf` conserve le jeu complet, partagé à l'exécution).

### Décor GLB CC0 (Kenney / Quaternius via shooter-asset-library)
- `assets/models/props/` — nature et mobilier Kenney : `palm.glb`, `palm_tall.glb`, `tree.glb`, `cactus.glb`, `trashcan.glb`
- `assets/models/props/car/` — **Kenney Car Kit** : `car_sedan.glb`, `car_suv.glb`, `car_van.glb`, `car_taxi.glb`, `car_police.glb`, `car_truck.glb` + `Textures/colormap.png`
- `assets/models/props/watercraft/` — **Kenney Watercraft Kit** : `boat_speed.glb`, `boat_row.glb`, `boat_sail.glb` + `Textures/colormap.png`
- `assets/models/props/survival/` — **Kenney Survival Kit** : `barrel.glb`, `crate.glb` + `Textures/colormap.png`
- `assets/models/props/retro/` — **Kenney Retro Urban Kit** : `bench.glb`, `dumpster.glb`, `pallet.glb`, `barrier.glb` + `Textures/{metal,metal_wall,planks,roof,signs,wall}.png`
- `assets/models/props/quat/` — **Quaternius Stylized Nature MegaKit** (édition Standard gratuite, 19 modèles) : `q_twisted_1/2.glb` (arbres rouges tordus), `q_dead_1/2.glb` (arbres morts), `q_common_1.glb`, `q_pine_1.glb`, `q_bush.glb`, `q_bush_flowers.glb`, `q_plant_1.glb` (agave), `q_grass_{green,dry}_{short,tall}.glb`, `q_rock_1/2/3.glb`, `q_pebble_1/2/3.glb`
- `assets/models/props/toon/` — **Quaternius Toon Shooter Game Kit** (32 modèles glTF, textures intégrées) : conteneurs, caisses, cartons, palettes, planches, sacs de sable, barrières, benne, lampadaire, cônes, barils, jerricans, bouteille de gaz, pneus, débris, épave, tank, structure toon, arbres toon, canalisations, château d'eau, sofa
- Textures des kits Kenney d'origine (CC0 1.0, kenney.nl) placées dans les sous-dossiers `Textures/` correspondants.

## Textures PBR 3D (CC0 1.0 — Domaine Public)
Source : **Poly Haven** — https://polyhaven.com/textures
- `assets/textures/wall_plaster.jpg` — *Beige Wall 001* (`beige_wall_001`)
- `assets/textures/wall_sandstone.jpg` + `_normal.jpg` — *Sandstone Blocks 04* (`sandstone_blocks_04`)
- `assets/textures/wall_accent.jpg` — *Yellow Plaster* (`yellow_plaster`)
- `assets/textures/floor_concrete.jpg` — *Concrete Floor Worn 001* (`concrete_floor_worn_001`)
- `assets/textures/floor_sand.jpg` + `_normal.jpg` — *Coast Sand 01* (`coast_sand_01`)
- `assets/textures/crate_wood.jpg` + `_normal.jpg` — *Wooden Planks* (`wooden_planks`)
- `assets/textures/door_metal.jpg` + `_normal.jpg` — *Rusty Corrugated Iron* (`rusty_corrugated_iron`)
- `assets/textures/metal_plate.jpg` — *Metal Plate 02* (`metal_plate_02`)

## Effets Sonores (SFX) — CC BY 4.0
Source : **vinish.dev — Free Sound Effects** (https://vinish.dev/free-sound-effects) — Licence : **Creative Commons Attribution 4.0 (CC BY 4.0)**
Crédit : *Sound effects by vinish.dev (https://vinish.dev/free-sound-effects), CC BY 4.0* (pas de modification ; bruits de pas découpés en pas simples)
- **Armes** (`guns-and-reloads`) :
  - `assets/sfx/pistol_shot.wav` (`pistol_shot.wav` — Gun - Pistol Shot)
  - `assets/sfx/silencer_shot.wav` (`pistol_silenced.wav` — Gun - Silenced Pistol)
  - `assets/sfx/deagle_shot.wav` (`revolver_shot.wav` — Gun - Revolver Shot)
  - `assets/sfx/rifle_t_shot.wav` (`rifle_shot.wav` — Gun - Rifle Shot)
  - `assets/sfx/sniper_shot.wav` (`sniper_shot.wav` — Gun - Sniper Shot with Echo)
  - `assets/sfx/reload_pistol.wav` (`pistol_reload.wav` — Gun - Pistol Reload)
  - `assets/sfx/reload_rifle.wav` (`rifle_reload.wav` — Gun - Rifle Reload)
  - `assets/sfx/bolt_cock.wav` (`bolt_action_cycle.wav` — Gun - Bolt Action Cycle)
- **Bruits de pas** (`stylised-footsteps`) — `steps_sand.wav` et `steps_stone.wav` découpés en 3 pas simples chacun :
  - `assets/sfx/step_sand_1.wav`, `step_sand_2.wav`, `step_sand_3.wav` (Footsteps - Sand)
  - `assets/sfx/step_stone_1.wav`, `step_stone_2.wav`, `step_stone_3.wav` (Footsteps - Stone)
- **Explosion** (`explosions`) :
  - `assets/sfx/explosion.wav` (`explosion_grenade.wav` — Explosion - Grenade)

## Musiques (CC0 1.0 — Domaine Public)
- `assets/music/menu_theme.mp3` — *Cyberpunk Menu Music* (OpenGameArt : https://opengameart.org/content/cyberpunk-menu-music) — Licence : **CC0 1.0**
- `assets/music/tactical_loop.ogg` — *Searching* par **qubodup** (OpenGameArt : https://opengameart.org/content/searching) — Licence : **CC0 1.0**

## Moteur 3D
- `vendor/three.module.min.js` — **Three.js v0.170.0** (https://threejs.org) — Licence : **MIT**
- `vendor/three/examples/jsm/loaders/GLTFLoader.js`, `vendor/three/examples/jsm/utils/BufferGeometryUtils.js`, `vendor/three/examples/jsm/utils/SkeletonUtils.js` — **Three.js v0.170.0** — Licence : **MIT**
