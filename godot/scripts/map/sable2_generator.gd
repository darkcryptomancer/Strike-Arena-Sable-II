class_name Sable2Generator
extends RefCounted
## Générateur déterministe de la carte Battle Royale Sable II (item 46 TODO-PLAN).
##
## - Carte 1200 × 1200 m (±600), zone utile 1000 × 1000 m (±500), 36 chunks de 200 m
##   (grille 6 × 6, `chunk_x_z.scn`), 15 POI + oasis (landmark) sur grille 4 × 4.
## - `compute_layout(cfg)` : plan déterministe (bâtiments, GLB, caisses, graphe POI).
## - `build_chunk(cfg, layout, cx, cz)` : construit un chunk avec :
##   * bâtiments visitables multi-étages (murs texturés UV métriques, fenêtres
##     larges vitrées + cadres/meneaux/volets, portes, portes condamnées, escaliers
##     en marches avec collision lisse, toits en pente ou toits-terrasses garnis,
##     mobilier procédural disposé par pièce, éclairage, coffres, échelles) ;
##   * identité de POI (piste/tour/hangar/avion pour l'aérodrome, lagune/plage
##     pour le village côtier, conteneurs/grue pour le port, piscine pour l'hôtel,
##     étals de souk pour le marché, dôme/solaire pour l'observatoire, etc.) ;
##   * mobilier urbain et végétation (palmiers, arbres, buissons, herbes, rochers,
##     lampadaires, véhicules/bâtiments/props premium Vinish.dev) ;
##   * station d'achat militaire (auvent, comptoir, caisses, sacs de sable) ;
##   * fusion complète par matériau en quelques MeshInstance multi-surfaces
##     (pièces procédurales + modèles GLB aplatis) pour un rendu fluide.
## - Budget par chunk (maps.json `chunk_budget`) : nœuds 160, triangles 120 000,
##   props GLB 10, lumières 10 (réel : ≤ 6 lampes, modèles aplatis sans sous-scènes).

const WORLD_HALF := 600.0
const PLAYABLE_HALF := 500.0
const CHUNK_SIZE := 200.0
const ROAD_LINES := [-432.0, -216.0, 0.0, 216.0, 432.0]
const GRID := 6
const WALL_T := 0.3
const DOOR_W := 1.9
const DOOR_H := 2.35
const GLASS_MAX := 320
const BREAKABLE_MAX := 3
const LOOT_MAX := 3
const GLB_MAX := 1
const LIGHT_MAX := 6

const ARCHETYPES := {
	"residence": {"w": 13.0, "d": 10.0, "floors": [2, 3], "fh": 3.3, "roof": "gable"},
	"tower": {"w": 15.0, "d": 13.0, "floors": [3, 3], "fh": 3.3, "roof": "flat"},
	"hangar": {"w": 20.0, "d": 14.0, "floors": [1, 1], "fh": 6.2, "roof": "gable"},
	"shop": {"w": 13.0, "d": 10.0, "floors": [2, 2], "fh": 3.4, "roof": "flat"},
	"villa": {"w": 14.0, "d": 10.5, "floors": [1, 2], "fh": 3.3, "roof": "gable"},
	"manor": {"w": 17.0, "d": 13.0, "floors": [3, 3], "fh": 3.3, "roof": "flat"},
	"cabin": {"w": 11.0, "d": 9.5, "floors": [1, 1], "fh": 3.0, "roof": "gable"},
	"office": {"w": 16.0, "d": 12.0, "floors": [3, 3], "fh": 3.3, "roof": "flat"},
}

const THEME_SEQUENCES := {
	"downtown": ["office", "tower", "shop", "tower", "manor", "office", "shop", "tower", "manor", "office", "shop", "residence"],
	"oldtown": ["manor", "residence", "shop", "manor", "residence", "villa", "shop", "manor", "residence", "villa", "manor", "residence"],
	"residential": ["villa", "residence", "villa", "residence", "residence", "villa", "shop", "residence", "villa", "residence"],
	"village": ["villa", "cabin", "residence", "villa", "cabin", "shop", "villa", "residence", "cabin"],
	"airfield": ["hangar", "hangar", "cabin", "hangar", "office", "hangar", "cabin", "hangar", "tower", "hangar", "cabin", "hangar"],
	"port": ["hangar", "hangar", "office", "hangar", "tower", "hangar", "shop", "hangar", "hangar", "cabin", "hangar"],
	"civic": ["manor", "tower", "residence", "shop", "manor", "residence", "tower", "shop", "manor", "residence"],
	"hotel": ["tower", "villa", "shop", "manor", "tower", "residence", "villa", "tower", "shop", "manor", "tower"],
	"industrial": ["hangar", "shop", "hangar", "tower", "hangar", "shop", "hangar", "residence", "hangar"],
	"market": ["shop", "manor", "residence", "shop", "villa", "shop", "residence", "manor", "shop", "villa"],
	"tech": ["office", "tower", "manor", "shop", "office", "residence", "villa", "tower", "shop"],
}

const THEME_WALLS := {
	"downtown": ["wallConcrete", "wallWhite", "wallPlasterPainted", "wallSandstone"],
	"oldtown": ["wallOchre", "wallWhite", "wallSandstone", "wallPlasterDamaged"],
	"residential": ["wallPlaster", "wallWhite", "wallSandstone", "wallPlasterPainted"],
	"village": ["wallWhite", "wallBlue", "wallPlaster", "wallSandstone"],
	"airfield": ["wallConcrete", "wallSandstone", "wallOlive", "wallPlasterDamaged"],
	"port": ["wallConcrete", "wallOlive", "wallSandstone", "wallPlasterDamaged"],
	"civic": ["wallWhite", "wallSandstone", "wallPlaster", "wallStone"],
	"hotel": ["wallWhite", "wallPlaster", "wallSandstone", "wallPlasterPainted"],
	"industrial": ["wallConcrete", "wallSandstone", "wallOlive", "wallPlasterDamaged"],
	"market": ["wallOchre", "wallSandstone", "wallWhite", "wallPlasterDamaged"],
	"tech": ["wallWhite", "wallConcrete", "wallPlasterPainted", "wallSandstone"],
}

const THEME_FLOORS := {
	"downtown": ["floorConcrete", "floorInterior", "floorCobble"],
	"oldtown": ["floorInterior", "floorCobble", "floorWood", "floorOak"],
	"residential": ["floorWood", "floorOak", "floorInterior"],
	"village": ["floorWood", "floorInterior", "floorCobble"],
	"airfield": ["floorConcrete", "floorInterior"],
	"port": ["floorConcrete", "floorInterior"],
	"civic": ["floorInterior", "floorConcrete", "floorCobble"],
	"hotel": ["floorInterior", "floorOak", "floorCobble"],
	"industrial": ["floorConcrete"],
	"market": ["floorCobble", "floorInterior", "floorSand"],
	"tech": ["floorInterior", "floorConcrete"],
}

## Modeles premium Vinish.dev vendorises (LOD2 extrait + decimation gltfpack).
const PM_DIR := "res://assets/models/vinish/"
const PM := {
	"palm": "premium-living-trees/coconut-palm.glb",
	"baobab": "premium-living-trees/baobab-tree.glb",
	"bush_hibiscus": "premium-blooming-flowers/hibiscus-bush.glb",
	"bush_lavender": "premium-blooming-flowers/lavender-bush.glb",
	"bush_rose": "premium-blooming-flowers/red-rose-bush.glb",
	"orchid": "premium-blooming-flowers/potted-orchid.glb",
	"peony": "premium-blooming-flowers/pink-peony.glb",
	"cactus_tall": "premium-gardens/cactus-tall.glb",
	"cactus_pear": "premium-gardens/cactus-prickly-pear.glb",
	"cactus_barrel": "premium-gardens/cactus-barrel.glb",
	"cactus_small": "premium-gardens/cactus-small.glb",
	"agave": "premium-gardens/agave.glb",
	"dry_grass": "premium-gardens/dry-grass.glb",
	"tumbleweed": "premium-gardens/tumbleweed.glb",
	"cliff": "premium-natural-wonders/rockslide-cliff.glb",
	"rock_a": "premium-natural-wonders/rock-a.glb",
	"rock_b": "premium-natural-wonders/rock-b.glb",
	"rock_c": "premium-natural-wonders/rock-c.glb",
	"suv": "premium-vehicles/luxury-suv.glb",
	"pickup": "premium-vehicles/luxury-crew-cab-pickup.glb",
	"saloon": "premium-vehicles/flagship-luxury-saloon.glb",
	"van": "premium-vehicles/vip-luxury-van.glb",
	"taxi": "premium-work-vehicles/city-taxi.glb",
	"police": "premium-work-vehicles/police-pursuit-saloon.glb",
	"ambulance": "premium-work-vehicles/ambulance-van.glb",
	"school_bus": "premium-work-vehicles/school-bus.glb",
	"box_truck": "premium-work-vehicles/box-delivery-truck.glb",
	"dump_truck": "premium-work-vehicles/tipper-dump-truck.glb",
	"camper": "premium-work-vehicles/camper-van.glb",
	"bus": "premium-buses/classic-1950s-bus.glb",
	"plane": "premium-aircraft/bush-plane.glb",
	"boat": "premium-boats/wooden-runabout.glb",
	"tractor": "premium-farm-machines/loader-tractor.glb",
	"traffic_light": "premium-street-machines/traffic-light-set.glb",
	"street_clock": "premium-street-machines/street-clock.glb",
	"crossing": "premium-street-machines/pedestrian-crossing-signal.glb",
	"vending": "premium-street-machines/drinks-vending-machine.glb",
	"tent": "premium-survival-camp/canvas-tent.glb",
	"watchtower": "premium-survival-camp/camp-watchtower.glb",
	"shed": "premium-survival-camp/storage-shed.glb",
	"campfire": "premium-survival-camp/survival-campfire.glb",
	"workbench": "premium-survival-camp/camp-workbench.glb",
	"market_stall": "premium-medieval-village/market-stall.glb",
	"well": "premium-medieval-village/stone-well.glb",
	"workshop": "premium-medieval-village/carpenter-workshop.glb",
	"tavern": "premium-medieval-village/tavern.glb",
	"bakery": "premium-medieval-village/village-bakery.glb",
	"forge": "premium-medieval-village/blacksmith-forge.glb",
	"potion_shop": "premium-medieval-village/potion-shop.glb",
	"stable": "premium-medieval-village/village-stable.glb",
	"clock_tower": "premium-medieval-village/village-clock-tower.glb",
	"radar": "premium-sci-fi-base-machines/radar-dish.glb",
	"crate": "premium-sci-fi-base-machines/supply-crate.glb",
	"observatory": "premium-lab-machines/observatory-telescope.glb",
	"crane": "premium-mining-giants/tower-crane.glb",
	"fuel_pump": "premium-garage-and-fuel/fuel-pump.glb",
	"tiki_hut": "premium-pirate-island/tiki-hut.glb",
	"locomotive": "premium-trains/small-tank-engine.glb",
	"milling": "premium-factory-machines/milling-machine.glb",
	"lathe": "premium-factory-machines/metal-lathe.glb",
}


static func pm(key: String) -> String:
	return PM_DIR + str(PM.get(key, ""))


const THEME_GLBS := {
	"airfield": ["watchtower"],
	"port": ["shed"],
	"downtown": ["clock_tower"],
	"oldtown": ["tavern"],
	"residential": ["bakery"],
	"village": ["market_stall"],
	"industrial": ["workshop"],
	"market": ["market_stall"],
	"hotel": ["tiki_hut"],
	"civic": ["well"],
	"tech": ["radar"],
}

const GLB_INFO := {
	"suv": {"h": 0.0, "half": 3.0},
	"pickup": {"h": 0.0, "half": 3.2},
	"saloon": {"h": 0.0, "half": 3.0},
	"taxi": {"h": 0.0, "half": 2.8},
	"van": {"h": 0.0, "half": 3.2},
	"police": {"h": 0.0, "half": 2.9},
	"ambulance": {"h": 0.0, "half": 3.5},
	"bus": {"h": 0.0, "half": 5.2},
	"school_bus": {"h": 0.0, "half": 5.0},
	"box_truck": {"h": 0.0, "half": 3.8},
	"dump_truck": {"h": 0.0, "half": 4.4},
	"camper": {"h": 0.0, "half": 3.2},
	"plane": {"h": 0.0, "half": 5.5},
	"boat": {"h": 0.0, "half": 4.0},
	"tractor": {"h": 0.0, "half": 3.6},
	"market_stall": {"h": 2.89, "half": 3.2},
	"well": {"h": 3.54, "half": 2.5},
	"workshop": {"h": 3.85, "half": 4.6},
	"tavern": {"h": 7.9, "half": 4.8},
	"bakery": {"h": 5.0, "half": 4.4},
	"forge": {"h": 5.2, "half": 4.4},
	"potion_shop": {"h": 7.5, "half": 4.0},
	"stable": {"h": 5.8, "half": 4.8},
	"clock_tower": {"h": 11.2, "half": 3.4},
	"radar": {"h": 6.1, "half": 2.8},
	"crate": {"h": 1.6, "half": 1.3},
	"observatory": {"h": 6.5, "half": 4.2},
	"crane": {"h": 22.0, "half": 6.0},
	"fuel_pump": {"h": 2.2, "half": 1.5},
	"tiki_hut": {"h": 3.3, "half": 3.5},
	"locomotive": {"h": 3.4, "half": 4.0},
	"milling": {"h": 2.4, "half": 1.6},
	"lathe": {"h": 1.7, "half": 1.6},
	"tent": {"h": 2.15, "half": 2.3},
	"watchtower": {"h": 5.9, "half": 2.2},
	"shed": {"h": 2.35, "half": 2.6},
	"campfire": {"h": 1.8, "half": 1.8},
	"workbench": {"h": 2.0, "half": 1.8},
	"street_clock": {"h": 4.0, "half": 1.0},
	"traffic_light": {"h": 3.8, "half": 1.9},
	"crossing": {"h": 3.05, "half": 1.8},
	"vending": {"h": 2.0, "half": 1.1},
	"cliff": {"h": 11.2, "half": 6.5},
}

const METRIC_MATS := {
	"wallPlaster": {"tex": "wall_plaster", "tile": 3.0, "opts": {"roughness": 0.9, "normal_scale": 0.55, "tint": Color("#e3d5bb")}},
	"wallPlasterDamaged": {"tex": "sable/damaged_plaster", "tile": 3.0, "opts": {"roughness": 0.92, "normal_scale": 0.8, "tint": Color("#e0d2bb")}},
	"wallPlasterPainted": {"tex": "sable/painted_plaster_wall", "tile": 3.0, "opts": {"roughness": 0.9, "normal_scale": 0.7, "tint": Color("#ece3d3")}},
	"wallStone": {"tex": "sable/plastered_stone_wall", "tile": 3.2, "opts": {"roughness": 0.93, "normal_scale": 0.8, "tint": Color("#d8c9b0")}},
	"wallConcrete": {"tex": "sable/concrete_block_wall", "tile": 2.8, "opts": {"roughness": 0.93, "normal_scale": 0.8, "tint": Color("#c9c3b6")}},
	"wallSandstone": {"tex": "wall_sandstone", "tile": 3.2, "opts": {"roughness": 0.92, "normal_scale": 0.7, "tint": Color("#d8c19a")}},
	"wallAccent": {"tex": "wall_accent", "tile": 3.0, "opts": {"roughness": 0.9, "normal_scale": 0.6, "tint": Color("#c98f5a")}},
	"wallBlue": {"tex": "sable/painted_plaster_wall", "tile": 2.8, "opts": {"roughness": 0.88, "normal_scale": 0.6, "tint": Color("#a9c9d8")}},
	"wallOchre": {"tex": "sable/damaged_plaster", "tile": 2.8, "opts": {"roughness": 0.92, "normal_scale": 0.8, "tint": Color("#e2b370")}},
	"wallWhite": {"tex": "sable/painted_plaster_wall", "tile": 3.0, "opts": {"roughness": 0.88, "normal_scale": 0.6, "tint": Color("#f1ece0")}},
	"wallOlive": {"tex": "sable/damaged_plaster", "tile": 2.8, "opts": {"roughness": 0.92, "normal_scale": 0.8, "tint": Color("#9aa07a")}},
	"roofTerracotta": {"tex": "sable/clay_roof_tiles", "tile": 1.4, "opts": {"roughness": 0.9, "normal_scale": 1.0}},
	"roofTerracottaDark": {"tex": "sable/clay_roof_tiles_02", "tile": 1.4, "opts": {"roughness": 0.9, "normal_scale": 1.0, "tint": Color("#c9b4a2")}},
	"roof": {"tex": "roof_concrete", "tile": 2.2, "opts": {"roughness": 0.95, "normal_scale": 0.85, "tint": Color("#a89b8a")}},
	"floorInterior": {"tex": "floor_tiles_brown", "tile": 1.7, "opts": {"roughness": 0.82, "normal_scale": 0.85}},
	"floorWood": {"tex": "sable/wood_planks", "tile": 1.8, "opts": {"roughness": 0.8, "normal_scale": 0.7, "tint": Color("#d6b48c")}},
	"floorOak": {"tex": "sable/oak_wood_planks", "tile": 1.8, "opts": {"roughness": 0.8, "normal_scale": 0.7}},
	"floorConcrete": {"tex": "floor_concrete", "tile": 2.4, "opts": {"roughness": 0.9, "normal_scale": 0.75}},
	"floorCobble": {"tex": "sable/cobblestone_floor_08", "tile": 3.0, "opts": {"roughness": 0.92, "normal_scale": 0.85, "tint": Color("#e6d8c2")}},
	"floorSand": {"tex": "floor_sand", "tile": 2.6, "opts": {"roughness": 0.95, "normal_scale": 0.7}},
	"woodPlanks": {"tex": "sable/wood_planks", "tile": 1.6, "opts": {"roughness": 0.84, "normal_scale": 0.7}},
	"woodOak": {"tex": "sable/oak_wood_planks", "tile": 1.6, "opts": {"roughness": 0.82, "normal_scale": 0.7}},
	"asphalt": {"tex": "road_asphalt", "tile": 2.4, "opts": {"roughness": 0.92, "normal_scale": 0.9}},
	"roadAsphalt": {"tex": "road_asphalt", "tile": 2.8, "opts": {"roughness": 0.93, "normal_scale": 0.9, "tint": Color("#d6d8da")}},
	"roadPavement": {"tex": "sable/cobblestone_floor_08", "tile": 2.1, "opts": {"roughness": 0.9, "normal_scale": 0.8, "tint": Color("#efe4d2")}},
	"sidewalk": {"tex": "sable/cobblestone_floor_08", "tile": 2.0, "opts": {"roughness": 0.9, "normal_scale": 0.8, "tint": Color("#e8dcc8")}},
	"crate": {"tex": "crate_wood", "tile": 1.1, "opts": {"roughness": 0.84}},
	"crateDark": {"tex": "crate_wood", "tile": 1.1, "opts": {"roughness": 0.88, "tint": Color("#bda282")}},
	"metal": {"tex": "metal_plate", "tile": 1.6, "opts": {"roughness": 0.55, "metalness": 0.18, "tint": Color("#9aa3ab")}},
	"metalOlive": {"tex": "metal_plate", "tile": 1.6, "opts": {"roughness": 0.62, "metalness": 0.12, "tint": Color("#6f7654")}},
	"metalRust": {"tex": "sable/rusty_metal_02", "tile": 1.5, "opts": {"roughness": 0.82, "metalness": 0.1, "tint": Color("#b08a6a")}},
	"metalCorrugated": {"tex": "door_metal", "tile": 1.4, "opts": {"roughness": 0.72, "metalness": 0.3, "normal_scale": 0.9}},
	"metalBlue": {"tex": "sable/blue_metal_plate", "tile": 1.6, "opts": {"roughness": 0.6, "metalness": 0.2}},
	"metalRed": {"tex": "sable/blue_metal_plate", "tile": 1.6, "opts": {"roughness": 0.62, "metalness": 0.18, "tint": Color("#b24f3f")}},
	"metalGreen": {"tex": "metal_plate", "tile": 1.6, "opts": {"roughness": 0.62, "metalness": 0.15, "tint": Color("#5d7a62")}},
	"metalOrange": {"tex": "metal_plate", "tile": 1.6, "opts": {"roughness": 0.65, "metalness": 0.15, "tint": Color("#bd7a36")}},
	"metalWhite": {"tex": "metal_plate", "tile": 1.6, "opts": {"roughness": 0.6, "metalness": 0.12, "tint": Color("#dcd8cb")}},
	"door": {"tex": "door_metal", "tile": 1.4, "opts": {"roughness": 0.62, "metalness": 0.45, "normal_scale": 0.85}},
	"groundDirt": {"tex": "ground_dirt", "tile": 4.5, "opts": {"roughness": 0.97, "normal_scale": 0.6, "tint": Color("#c9b08a")}},
	"groundGravel": {"tex": "ground_gravel", "tile": 3.2, "opts": {"roughness": 0.96, "normal_scale": 0.7, "tint": Color("#b8a88e")}},
	"groundGrass": {"tex": "ground_sparse_grass", "tile": 4.0, "opts": {"roughness": 0.97, "normal_scale": 0.6, "tint": Color("#b7b48a")}},
	"groundRocks": {"tex": "ground_aerial_rocks_01", "tile": 5.0, "opts": {"roughness": 0.96, "normal_scale": 0.7, "tint": Color("#cdb894")}},
	"groundBeach": {"tex": "ground_sand_ph", "tile": 4.5, "opts": {"roughness": 0.96, "normal_scale": 0.72, "tint": Color("#efe1c2")}},
	"groundSandLight": {"tex": "ground_sand_ph", "tile": 5.5, "opts": {"roughness": 0.96, "normal_scale": 0.7, "tint": Color("#e6d5b2")}},
	"groundSandMid": {"tex": "ground_sand_ph", "tile": 5.5, "opts": {"roughness": 0.96, "normal_scale": 0.7, "tint": Color("#cab690")}},
	"groundSand": {"tex": "ground_sand_ph", "tile": 6.0, "opts": {"roughness": 0.96, "normal_scale": 0.7, "tint": Color("#d8c39d")}},
}

const COLOR_MATS := {
	"trim": ["#8f8270", 0.9, 0.03, false],
	"metalDark": ["#3c4147", 0.55, 0.35, false],
	"woodDark": ["#4a3520", 0.9, 0.03, false],
	"woodLight": ["#8a6a45", 0.9, 0.02, false],
	"ceiling": ["#d8d0c0", 0.95, 0.0, false],
	"lampGlow": ["#fff0c4", 1.0, 0.0, true],
	"lampWarm": ["#ffd9a0", 1.0, 0.0, true],
	"ledGreen": ["#35ff7a", 1.0, 0.0, true],
	"ledRed": ["#ff3b30", 1.0, 0.0, true],
	"shopScreen": ["#7ee787", 1.0, 0.0, true],
	"terracotta": ["#b0643c", 0.86, 0.02, false],
	"terracottaDark": ["#8a4a2c", 0.88, 0.02, false],
	"rockWarm": ["#9c8a72", 0.95, 0.02, false],
	"brass": ["#b08d3c", 0.45, 0.65, false],
	"sack": ["#c2a26a", 0.96, 0.0, false],
	"barrelRed": ["#9e3226", 0.52, 0.45, false],
	"barrelBlue": ["#2f5a78", 0.55, 0.4, false],
	"barrelGreen": ["#3b5a33", 0.6, 0.3, false],
	"barrelYellow": ["#c79a2e", 0.55, 0.3, false],
	"awningBlue": ["#355f7a", 0.85, 0.03, false],
	"awningRed": ["#a34a3a", 0.85, 0.03, false],
	"awningGreen": ["#3f6b4a", 0.88, 0.03, false],
	"clothRed": ["#9e3b2e", 0.92, 0.0, false],
	"clothOrange": ["#c67a2e", 0.92, 0.0, false],
	"clothBlue": ["#2e5b78", 0.92, 0.0, false],
	"clothCream": ["#d6c39d", 0.94, 0.0, false],
	"clothGreen": ["#3f6b4a", 0.92, 0.0, false],
	"clothYellow": ["#c9a84a", 0.92, 0.0, false],
	"rugRed": ["#8e2f2a", 0.97, 0.0, false],
	"rugBlue": ["#284b63", 0.97, 0.0, false],
	"rugGold": ["#c9963c", 0.95, 0.0, false],
	"paintWhite": ["#e9e4d8", 0.82, 0.04, false],
	"paintCream": ["#d9cbb0", 0.86, 0.03, false],
	"paintYellow": ["#d9b13b", 0.72, 0.08, false],
	"paintRed": ["#a8382c", 0.72, 0.08, false],
	"paintBlue": ["#2f5f8a", 0.68, 0.1, false],
	"paintGreen": ["#3f7350", 0.72, 0.08, false],
	"olive": ["#5f6b47", 0.85, 0.05, false],
	"oliveDark": ["#414a31", 0.88, 0.05, false],
	"sandbag": ["#b7a37e", 0.97, 0.0, false],
	"water": ["#3d7f96", 0.08, 0.18, false],
	"waterDeep": ["#2b6076", 0.08, 0.18, false],
	"waterFoam": ["#d9e8ea", 0.35, 0.02, false],
	"solar": ["#1b2a44", 0.25, 0.45, false],
	"black": ["#161616", 0.7, 0.1, false],
	"tire": ["#1c1c1c", 0.92, 0.0, false],
	"foliage": ["#4d6b3a", 0.95, 0.0, false],
	"foliageDark": ["#3a5230", 0.95, 0.0, false],
	"windowGlass": ["#aad8e6", 0.08, 0.2, false],
	"skyBlue": ["#6ea7c9", 0.85, 0.02, false],
	"roofRust": ["#8c4f33", 0.9, 0.05, false],
}
const WATER_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
uniform sampler2D ripple_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 shallow_color : source_color = vec3(0.14, 0.55, 0.60);
uniform vec3 deep_color : source_color = vec3(0.025, 0.16, 0.27);
uniform vec3 foam_color : source_color = vec3(0.88, 0.96, 0.97);
uniform float speed = 0.035;
uniform float scale = 0.11;
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 uv = wpos.xz * scale;
	vec2 uv2 = uv * 2.1 + vec2(0.37, 0.61);
	vec4 c1 = texture(ripple_tex, uv + vec2(TIME * speed, TIME * speed * 0.5));
	vec4 c2 = texture(ripple_tex, uv2 - vec2(TIME * speed * 0.8, TIME * speed * 0.3));
	float caust = clamp(c1.r * 0.45 + c2.g * 0.45, 0.0, 1.0);
	float depth_t = clamp(c1.b * 0.55 + c2.b * 0.45, 0.0, 1.0);
	vec3 col = mix(deep_color, shallow_color, 0.18 + depth_t * 0.5 + caust * 0.22);
	col = mix(col, foam_color, smoothstep(0.86, 1.0, caust) * 0.32);
	ALBEDO = col;
	ROUGHNESS = 0.05;
	METALLIC = 0.12;
	SPECULAR = 0.75;
	ALPHA = 0.9;
	EMISSION = col * 0.04;
}
"""

const MAT_ALIAS := {
	"metalOlive": "olive", "metalWhite": "paintWhite", "metalBlue": "paintBlue", "metalRed": "paintRed",
	"metalGreen": "paintGreen", "metalOrange": "terracotta", "metalCorrugated": "metal", "metalRust": "metal",
	"woodOak": "woodLight", "woodPlanks": "woodLight", "wallStone": "trim",
	"lampWarm": "lampGlow", "ledGreen": "ledRed", "rugBlue": "rugRed", "rugGold": "rugRed",
	"clothOrange": "clothCream", "clothYellow": "clothCream", "clothGreen": "clothBlue",
	"paintCream": "paintWhite", "paintGreen": "olive", "awningGreen": "awningRed", "awningBlue": "awningRed",
	"barrelYellow": "barrelRed", "brass": "metalDark", "solar": "black", "concreteFlat": "trim",
	"floorConcrete": "sidewalk", "foliageDark": "foliage", "terracottaDark": "terracotta",
	"clothBlue": "clothCream", "crateDark": "crate", "sandbag": "clothCream", "barrelGreen": "barrelBlue",
}

const UNUSED := 1

static var _mat_cache: Dictionary = {}
static var _model_cache: Dictionary = {}
static var _unit_arrays: Dictionary = {}
static var _cyl_arrays: Dictionary = {}
static var _mesh_cache: Dictionary = {}
static var _water_mat: ShaderMaterial = null


static func clear_cache() -> void:
	_mat_cache.clear()
	_model_cache.clear()
	_unit_arrays.clear()
	_cyl_arrays.clear()
	_mesh_cache.clear()
	_water_mat = null


static func _water_material() -> ShaderMaterial:
	if _water_mat != null:
		return _water_mat
	var sh := Shader.new()
	sh.code = WATER_SHADER_CODE
	var m := ShaderMaterial.new()
	m.shader = sh
	var rip := load("res://assets/textures/sable/water_ripple.png") as Texture2D
	if rip != null:
		m.set_shader_parameter("ripple_tex", rip)
	_water_mat = m
	return m


static func material_for(mat_key: String) -> Material:
	if mat_key == "water" or mat_key == "waterDeep":
		return _water_material()
	if mat_key == "grassBlades":
		if not _mat_cache.has("grassBlades"):
			var bgm := StandardMaterial3D.new()
			var gt := load("res://assets/textures/sable/grass_blades.png") as Texture2D
			bgm.albedo_texture = gt
			bgm.albedo_color = Color("#eef2dc")
			bgm.roughness = 1.0
			bgm.metallic = 0.0
			bgm.cull_mode = BaseMaterial3D.CULL_DISABLED
			bgm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			bgm.alpha_scissor_threshold = 0.32
			bgm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			bgm.resource_name = "grassBlades"
			_mat_cache["grassBlades"] = bgm
		return _mat_cache["grassBlades"]
	if mat_key == "grassTuft":
		if not _mat_cache.has("grassTuft"):
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color("#767b4d")
			gm.roughness = 0.96
			gm.metallic = 0.0
			gm.cull_mode = BaseMaterial3D.CULL_DISABLED
			gm.vertex_color_use_as_albedo = false
			gm.resource_name = "grassTuft"
			_mat_cache["grassTuft"] = gm
		return _mat_cache["grassTuft"]
	var alias_guard := 0
	while MAT_ALIAS.has(mat_key) and alias_guard < 4:
		mat_key = str(MAT_ALIAS[mat_key])
		alias_guard += 1
	if _mat_cache.has(mat_key):
		return _mat_cache[mat_key]
	var m: Material = null
	if METRIC_MATS.has(mat_key):
		var spec: Dictionary = METRIC_MATS[mat_key]
		m = MapMaterials.get_tex_mat(str(spec["tex"]), 1, 1, spec["opts"])
	elif COLOR_MATS.has(mat_key):
		var c: Array = COLOR_MATS[mat_key]
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(str(c[0]))
		sm.roughness = float(c[1])
		sm.metallic = float(c[2])
		if bool(c[3]):
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if mat_key == "windowGlass":
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(0.62, 0.82, 0.9, 0.32)
			sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		elif mat_key == "water" or mat_key == "waterDeep":
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.albedo_color = Color(sm.albedo_color.r, sm.albedo_color.g, sm.albedo_color.b, 0.86)
		m = sm
	else:
		m = MapMaterials.flat(mat_key)
	if m != null and m.resource_name == "":
		m.resource_name = mat_key
	_mat_cache[mat_key] = m
	return m


static func mat_tile(mat_key: String) -> float:
	var alias_guard := 0
	while MAT_ALIAS.has(mat_key) and alias_guard < 4:
		mat_key = str(MAT_ALIAS[mat_key])
		alias_guard += 1
	if METRIC_MATS.has(mat_key):
		return float((METRIC_MATS[mat_key] as Dictionary).get("tile", 2.0))
	return 1.0


const SHADOW_MATS: Array = []


static func casts_shadow(mat_key: String) -> bool:
	if mat_key.begins_with("wall") or mat_key.begins_with("roof"):
		return true
	return SHADOW_MATS.has(mat_key)


static var _terrain_flats: Array = []
static var _terrain_ready := false


static func _prepare_terrain(_chunks: Dictionary, pois: Array) -> void:
	_terrain_flats.clear()
	for p_v in pois:
		var p: Dictionary = p_v
		var px := float(p["x"])
		var pz := float(p["z"])
		var radius := float(p["radius"])
		_terrain_flats.append([px, pz, radius + 26.0])
		# Emprises des themes qui debordent du disque POI (piste, quai, lagune).
		match str(p.get("theme", "")):
			"airfield":
				_terrain_flats.append([px - 72.0, pz + 82.0, 26.0])
				_terrain_flats.append([px, pz + 82.0, 32.0])
				_terrain_flats.append([px + 72.0, pz + 82.0, 26.0])
			"port":
				_terrain_flats.append([px - 32.0, pz - 76.0, 26.0])
				_terrain_flats.append([px, pz - 76.0, 30.0])
				_terrain_flats.append([px + 32.0, pz - 76.0, 26.0])
			"village":
				_terrain_flats.append([px - 76.0, pz - 28.0, 26.0])
				_terrain_flats.append([px - 76.0, pz, 30.0])
				_terrain_flats.append([px - 76.0, pz + 28.0, 26.0])
	_terrain_flats.append([-300.0, 300.0, 74.0])  # oasis
	_terrain_ready = true


## Relief marque de la zone de jeu : pads plats (0) dans les POI (rayon + 26 m,
## emprises des themes), les corridors routiers (±9 m) et l'oasis ; dunes et
## collines jusqu'a ~14 m ailleurs (fondu 12 m autour des pads, 17 m routes) + bordure +7 m.
static func terrain_h(x: float, z: float) -> float:
	if not _terrain_ready:
		return 0.0
	if absf(x) > 596.0 or absf(z) > 596.0:
		return 0.0
	var m := 1.0
	for c in ROAD_LINES:
		m = minf(m, smoothstep(9.0, 26.0, absf(x - float(c))))
		m = minf(m, smoothstep(9.0, 26.0, absf(z - float(c))))
	for fc in _terrain_flats:
		var dx := x - float(fc[0])
		var dz := z - float(fc[1])
		m = minf(m, smoothstep(float(fc[2]), float(fc[2]) + 12.0, sqrt(dx * dx + dz * dz)))
	if m <= 0.0001:
		return 0.0
	var h := 4.6 + 3.8 * sin(x * 0.017 + 0.4) * cos(z * 0.014 + 1.1) + 2.4 * sin((x + z) * 0.029 + 0.7) + 1.7 * sin(x * 0.058 + z * 0.021 + 1.3) * sin(z * 0.049 - x * 0.014 + 0.4) + 0.9 * sin(x * 0.11 + 0.6) * sin(z * 0.093 + 1.7) + 2.8 * pow(absf(sin(x * 0.0125 + z * 0.0083 + 0.9)), 2.2)
	h = maxf(0.0, h)
	var edge_d := maxf(absf(x), absf(z))
	var edge := smoothstep(470.0, 560.0, edge_d) * (1.0 - smoothstep(576.0, 596.0, edge_d))
	h += edge * 7.0
	return h * m


static func chunk_key(cx: int, cz: int) -> String:
	return "%d_%d" % [cx, cz]


static func chunk_of(x: float, z: float, world_half: float = WORLD_HALF, chunk_size: float = CHUNK_SIZE) -> Vector2i:
	return Vector2i(
		clampi(int(floor((x + world_half) / chunk_size)), 0, GRID - 1),
		clampi(int(floor((z + world_half) / chunk_size)), 0, GRID - 1))


static func chunk_center(cx: int, cz: int, world_half: float = WORLD_HALF, chunk_size: float = CHUNK_SIZE) -> Vector2:
	return Vector2(-world_half + (float(cx) + 0.5) * chunk_size, -world_half + (float(cz) + 0.5) * chunk_size)


static func chunk_scene_path(cfg: Dictionary, cx: int, cz: int) -> String:
	var dir := str(cfg.get("baked_dir", "res://maps/baked/sable"))
	if not dir.ends_with("/"):
		dir += "/"
	var pat := str(cfg.get("chunk_files", "chunk_{x}_{z}.scn"))
	return dir + pat.replace("{x}", str(cx)).replace("{z}", str(cz))


static func manifest_path(cfg: Dictionary) -> String:
	var dir := str(cfg.get("baked_dir", "res://maps/baked/sable"))
	if not dir.ends_with("/"):
		dir += "/"
	return dir + "manifest.json"


## Empreinte des sources qui déterminent les chunks (invalidation du bake).
static func compute_source_hash(cfg: Dictionary) -> String:
	var parts := PackedStringArray()
	for path in ["res://scripts/map/sable2_generator.gd", "res://scripts/map/map_materials.gd",
			"res://scripts/game/loot_chest.gd", "res://scripts/map/sable2_builder.gd"]:
		parts.append(FileAccess.get_file_as_string(path))
	parts.append(JSON.stringify(cfg))
	return "\n".join(parts).sha256_text()


# ===========================================================================
# Propriétés thème / sous-étage
# ===========================================================================
static func _theme_wall(theme: String, rng: RandomNumberGenerator) -> String:
	var arr: Array = THEME_WALLS.get(theme, THEME_WALLS["residential"])
	return str(arr[rng.randi() % arr.size()])


static func _theme_floor(theme: String, rng: RandomNumberGenerator, arch: String) -> String:
	if arch == "hangar":
		return "floorConcrete"
	var arr: Array = THEME_FLOORS.get(theme, THEME_FLOORS["residential"])
	return str(arr[rng.randi() % arr.size()])


# ===========================================================================
# Layout déterministe
# ===========================================================================
static func compute_layout(cfg: Dictionary) -> Dictionary:
	var dims: Dictionary = cfg.get("dimensions", {})
	var world_half := float(dims.get("size", 1200.0)) * 0.5
	var chunk := float(dims.get("chunk_size", 200.0))
	var grid := int(dims.get("chunks_x", 6))
	var seed_v := int(cfg.get("seed", 20260226))

	var chunks: Dictionary = {}
	for cz in range(grid):
		for cx in range(grid):
			chunks[chunk_key(cx, cz)] = {
				"cx": cx, "cz": cz, "poi": -1, "poi_id": "", "landmark": "",
				"center": chunk_center(cx, cz, world_half, chunk),
			}

	var buy_by_poi: Dictionary = {}
	for bs in cfg.get("buy_stations", []):
		if bs is Dictionary:
			buy_by_poi[str((bs as Dictionary).get("poi", ""))] = bs
	var spawn_by_poi: Dictionary = {}
	for sp in cfg.get("spawns", []):
		if sp is Dictionary:
			spawn_by_poi[str((sp as Dictionary).get("poi", ""))] = sp

	for lm in cfg.get("landmarks", []):
		if not (lm is Dictionary):
			continue
		var ld: Dictionary = lm
		var lc: Dictionary = ld.get("center", {})
		var lcx := clampi(int(floor((float(lc.get("x", 0.0)) + world_half) / chunk)), 0, grid - 1)
		var lcz := clampi(int(floor((float(lc.get("z", 0.0)) + world_half) / chunk)), 0, grid - 1)
		var lkey := chunk_key(lcx, lcz)
		chunks[lkey]["landmark"] = str(ld.get("id", "landmark"))
		chunks[lkey]["landmark_radius"] = float(ld.get("radius", 60.0))
		chunks[lkey]["landmark_name"] = str(ld.get("name", ""))

	var pois_out: Array = []
	var all_buildings: Array = []
	var pois_cfg: Array = cfg.get("pois", [])
	for pi in range(pois_cfg.size()):
		var p: Dictionary = pois_cfg[pi]
		var pid := str(p.get("id", "poi%d" % pi))
		var c: Dictionary = p.get("center", {})
		var px := float(c.get("x", 0.0))
		var pz := float(c.get("z", 0.0))
		var radius := float(p.get("radius", 64.0))
		var cx := clampi(int(floor((px + world_half) / chunk)), 0, grid - 1)
		var cz := clampi(int(floor((pz + world_half) / chunk)), 0, grid - 1)
		var key := chunk_key(cx, cz)
		var crng := RandomNumberGenerator.new()
		crng.seed = seed_v + pi * 7919 + 17

		var excluded: Array = []
		if spawn_by_poi.has(pid):
			var sp: Dictionary = spawn_by_poi[pid]
			excluded.append([float(sp.get("x", px)), float(sp.get("z", pz)), 3.2])
		if buy_by_poi.has(pid):
			var bs2: Dictionary = buy_by_poi[pid]
			excluded.append([float(bs2.get("x", px)), float(bs2.get("z", pz)), 3.4])
		var theme := str(p.get("theme", "residential"))
		for ex in _theme_exclusions(theme, pid, px, pz):
			excluded.append(ex)

		var blds := _layout_buildings(p, pi, pid, crng, px, pz, radius, excluded)
		var glbs := _layout_glbs(cfg, p, pi, crng, px, pz, radius, blds, excluded)
		var breaks := _layout_breakables(crng, px, pz, radius, blds, excluded)

		all_buildings.append_array(blds)
		pois_out.append({
			"id": pid, "name": str(p.get("name", pid)), "name_en": str(p.get("name_en", pid)),
			"x": px, "z": pz, "radius": radius, "weight": float(p.get("weight", 1.0)),
			"hot": bool(p.get("hot", false)), "theme": theme,
			"chunk": [cx, cz], "chunk_key": key,
			"buildings": blds, "glbs": glbs, "breakables": breaks,
			"buy_station": buy_by_poi.get(pid, null),
			"spawn": spawn_by_poi.get(pid, null),
		})
		chunks[key]["poi"] = pi
		chunks[key]["poi_id"] = pid
		chunks[key]["radius"] = radius
		chunks[key]["center"] = Vector2(px, pz)

	var graph: Array = []
	for a in range(pois_out.size()):
		for b in range(a + 1, pois_out.size()):
			var pa: Dictionary = pois_out[a]
			var pb: Dictionary = pois_out[b]
			var dx := float(pa["x"]) - float(pb["x"])
			var dz := float(pa["z"]) - float(pb["z"])
			var dist := sqrt(dx * dx + dz * dz)
			if dist <= 260.0:
				graph.append({"a": str(pa["id"]), "b": str(pb["id"]), "dist": dist})

	_prepare_terrain(chunks, pois_out)
	return {
		"seed": seed_v, "world_half": world_half, "chunk_size": chunk, "grid": grid,
		"chunks": chunks, "pois": pois_out, "poi_graph": graph,
		"buildings": all_buildings, "landmarks": cfg.get("landmarks", []),
		"spawns": cfg.get("spawns", []), "buy_stations": cfg.get("buy_stations", []),
	}


## Emplacements réservés aux structures emblématiques de chaque thème
## ([x, z, rayon]) pour que les bâtiments standards les laissent libres.
static func _theme_exclusions(theme: String, pid: String, px: float, pz: float) -> Array:
	var out: Array = []
	match theme:
		"airfield":
			out.append([px + 12.0, pz - 13.0, 8.5])
		"port":
			out.append([px + 11.0, pz - 11.0, 8.5])
		"hotel":
			out.append([px + 17.0, pz - 17.0, 8.0])
		"village":
			out.append([px - 32.0, pz + 2.0, 11.0])
		"tech":
			out.append([px - 12.0, pz + 12.0, 8.5])
		"civic":
			if pid == "caserne":
				out.append([px + 14.0, pz - 14.0, 6.5])
			elif pid == "gare":
				out.append([px + 20.0, pz - 20.0, 7.0])
		"downtown":
			out.append([px + 3.0, pz - 3.0, 3.2])
	return out


static func _half_diag(w: float, d: float) -> float:
	return sqrt(w * w + d * d) * 0.5


static func _place_ok(x: float, z: float, r: float, px: float, pz: float, radius: float,
		placed: Array, excluded: Array) -> bool:
	var dx := x - px
	var dz := z - pz
	if sqrt(dx * dx + dz * dz) + r > radius - 2.2:
		return false
	for e in excluded:
		var ex := float(e[0])
		var ez := float(e[1])
		var er := float(e[2])
		if sqrt((x - ex) * (x - ex) + (z - ez) * (z - ez)) < r + er:
			return false
	for pl in placed:
		var ox := x - float(pl[0])
		var oz := z - float(pl[1])
		if sqrt(ox * ox + oz * oz) < r + float(pl[2]) + 1.6:
			return false
	return true


static func _find_spot(rng: RandomNumberGenerator, px: float, pz: float, radius: float,
		r: float, placed: Array, excluded: Array, ring_seq: Array = []) -> Vector2:
	var rmin := r + 7.5
	var rmax := maxf(rmin + 1.0, radius - r - 2.6)
	var slot := int(ring_seq[3]) if ring_seq.size() > 3 else 0
	var ring_plan := [4, 4, 5]
	var acc := 0
	var my_ring := 0
	var my_slot := 0
	for ri in range(ring_plan.size()):
		if slot < acc + int(ring_plan[ri]):
			my_ring = ri
			my_slot = slot - acc
			break
		acc += int(ring_plan[ri])
	if slot >= acc:
		my_ring = 2
		my_slot = slot - acc
	var frac := [0.36, 0.60, 0.83][my_ring] as float
	var ring_n := int(ring_plan[my_ring])
	var ring_r := clampf(radius * frac, rmin, rmax)
	var base_ang := float(my_slot) / float(ring_n) * TAU + float(my_ring) * 0.62
	var offsets := [0.0, 0.32, -0.32, 0.62, -0.62, 0.95, -0.95, 1.35, -1.35, 1.8, -1.8, 2.3, -2.3, 2.9, -2.9, PI]
	for off in offsets:
		var ang := base_ang + float(off)
		var rr := clampf(ring_r + rng.randf_range(-2.0, 2.0), rmin, rmax)
		var x := px + cos(ang) * rr
		var z := pz + sin(ang) * rr
		if _place_ok(x, z, r, px, pz, radius, placed, excluded):
			return Vector2(x, z)
	for _i in range(500):
		var ang2 := rng.randf() * TAU
		var rr2 := rng.randf_range(rmin, rmax)
		var x2 := px + cos(ang2) * rr2
		var z2 := pz + sin(ang2) * rr2
		if _place_ok(x2, z2, r, px, pz, radius, placed, excluded):
			return Vector2(x2, z2)
	var ang3 := rng.randf() * TAU
	return Vector2(px + cos(ang3) * rmax, pz + sin(ang3) * rmax)


static func _layout_buildings(p: Dictionary, pi: int, pid: String, rng: RandomNumberGenerator,
		px: float, pz: float, radius: float, excluded: Array) -> Array:
	var theme := str(p.get("theme", "residential"))
	var seq: Array = THEME_SEQUENCES.get(theme, THEME_SEQUENCES["residential"])
	var walls_pal: Array = THEME_WALLS.get(theme, THEME_WALLS["residential"])
	var wall_a := str(walls_pal[0])
	var wall_b := str(walls_pal[mini(1, walls_pal.size() - 1)])
	var floor_pal: Array = THEME_FLOORS.get(theme, THEME_FLOORS["residential"])
	var floor_single := str(floor_pal[0])
	var count := clampi(int(p.get("buildings", 9)), 8, 12)
	var placed: Array = []
	var out: Array = []
	for k in range(count):
		var arch := str(seq[k % seq.size()])
		var def: Dictionary = ARCHETYPES.get(arch, ARCHETYPES["residence"])
		var w := float(def["w"])
		var d := float(def["d"])
		var fmin := int((def["floors"] as Array)[0])
		var fmax := int((def["floors"] as Array)[1])
		var floors := fmin if fmin == fmax else rng.randi_range(fmin, fmax)
		var fh := float(def["fh"])
		var wall := wall_a if k % 2 == 0 else wall_b
		var floor_mat := floor_single
		if arch == "hangar":
			floor_mat = "floorConcrete"
		var r := _half_diag(w, d)
		var ring_seq := [4, 4, 5, k]
		var spot := _find_spot(rng, px, pz, radius, r, placed, excluded, ring_seq)
		placed.append([spot.x, spot.y, r])
		var dx := spot.x - px
		var dz := spot.y - pz
		var yaw := atan2(-dx, -dz) if (absf(dx) + absf(dz)) > 0.5 else 0.0
		out.append({
			"id": "%s_%d" % [pid, k], "poi": pid, "index": k, "archetype": arch,
			"bid": "%s-%02d" % [pid.substr(0, 3).to_upper(), k + 1],
			"x": spot.x, "z": spot.y, "yaw": yaw, "w": w, "d": d,
			"floors": floors, "floor_h": fh, "wall": wall, "floor_mat": floor_mat,
			"roof": str(def.get("roof", "flat")), "half": r,
			"locked_back": (k % 3 == 2),
			"loot": (k % 3 == 0),
			"ladder": false, "ladder_side": "", "flat_roof": false,
		})
	# Échelles extérieures : 2 bâtiments à toit-terrasse (sinon promotion d'un toit).
	var order: Array = []
	for i in range(out.size()):
		order.append(i)
	order.sort_custom(func(a, b):
		var ha := float(out[a]["floors"]) * float(out[a]["floor_h"])
		var hb := float(out[b]["floors"]) * float(out[b]["floor_h"])
		if ha == hb:
			return int(a) < int(b)
		return ha > hb)
	var ladders := 0
	for oi in order:
		if ladders >= 2:
			break
		var bd: Dictionary = out[int(oi)]
		if str(bd["roof"]) != "flat":
			continue
		bd["ladder"] = true
		bd["ladder_side"] = "back"
		bd["flat_roof"] = true
		ladders += 1
	if ladders < 2:
		for oi in order:
			if ladders >= 2:
				break
			var bd2: Dictionary = out[int(oi)]
			if bool(bd2["ladder"]):
				continue
			bd2["flat_roof"] = true
			bd2["ladder"] = true
			bd2["ladder_side"] = "back"
			ladders += 1
	return out


static func _layout_glbs(cfg: Dictionary, p: Dictionary, _pi: int, rng: RandomNumberGenerator,
		px: float, pz: float, radius: float, blds: Array, excluded: Array) -> Array:
	var props: Dictionary = cfg.get("glb_props", {})
	var theme := str(p.get("theme", "residential"))
	var keys: Array = THEME_GLBS.get(theme, THEME_GLBS["residential"])
	var placed: Array = []
	for b in blds:
		placed.append([float(b["x"]), float(b["z"]), float(b["half"])])
	var out: Array = []
	var count := 0
	for kv in keys:
		if count >= GLB_MAX:
			break
		var key := str(kv)
		if not props.has(key):
			continue
		var info: Dictionary = GLB_INFO.get(key, {"h": 1.0, "half": 2.0})
		var half := float(info["half"])
		var ok := false
		var spot := Vector2.ZERO
		for _t in range(80):
			# Anneau extérieur (marges du chunk) pour les décors d'architecture/GLB.
			var ang := rng.randf() * TAU
			var rr := rng.randf_range(radius + half + 1.0, 94.0 - half)
			spot = Vector2(px + cos(ang) * rr, pz + sin(ang) * rr)
			var free := true
			for b in blds:
				if sqrt((spot.x - float(b["x"])) * (spot.x - float(b["x"])) + (spot.y - float(b["z"])) * (spot.y - float(b["z"]))) < float(b["half"]) + half + 2.0:
					free = false
					break
			if free:
				for e in excluded:
					if sqrt((spot.x - float(e[0])) * (spot.x - float(e[0])) + (spot.y - float(e[1])) * (spot.y - float(e[1]))) < half + float(e[2]):
						free = false
						break
			if free:
				for pl in placed:
					if sqrt((spot.x - float(pl[0])) * (spot.x - float(pl[0])) + (spot.y - float(pl[1])) * (spot.y - float(pl[1]))) < half + float(pl[2]) + 1.2:
						free = false
						break
			if free:
				ok = true
				break
		if not ok:
			continue
		placed.append([spot.x, spot.y, half])
		var yaw := atan2(px - spot.x, pz - spot.y) + PI + rng.randf_range(-0.25, 0.25)
		out.append({
			"key": key, "x": spot.x, "z": spot.y,
			"yaw": yaw, "target_h": float(info["h"]),
		})
		count += 1
	return out


static func _layout_breakables(rng: RandomNumberGenerator, px: float, pz: float, radius: float,
		blds: Array, excluded: Array) -> Array:
	var out: Array = []
	var kinds := [["crate", "crate"], ["barrel", "barrelRed"], ["barrel", "barrelBlue"], ["crate", "crateDark"]]
	var placed: Array = []
	for b in blds:
		placed.append([float(b["x"]), float(b["z"]), float(b["half"])])
	for e in excluded:
		placed.append([float(e[0]), float(e[1]), float(e[2])])
	var rmax := minf(radius - 4.0, 40.0)
	var tries := 0
	while out.size() < BREAKABLE_MAX and tries < 400:
		tries += 1
		var ang := rng.randf() * TAU
		var rr := rng.randf_range(7.0, maxf(8.0, rmax))
		var x := px + cos(ang) * rr
		var z := pz + sin(ang) * rr
		var free := true
		for pl in placed:
			if sqrt((x - float(pl[0])) * (x - float(pl[0])) + (z - float(pl[1])) * (z - float(pl[1]))) < float(pl[2]) + 1.5:
				free = false
				break
		if not free:
			continue
		placed.append([x, z, 1.1])
		var kd: Array = kinds[out.size() % kinds.size()]
		out.append({"kind": str(kd[0]), "mat": str(kd[1]), "x": x, "z": z})
	return out


# ===========================================================================
# Construction d'un chunk
# ===========================================================================
static func build_chunk(cfg: Dictionary, layout: Dictionary, cx: int, cz: int) -> Node3D:
	var cb := ChunkBuilder.new()
	cb.cfg = cfg
	cb.layout = layout
	cb.cx = cx
	cb.cz = cz
	return cb.build()


static func _surface_for_mat(mat_key: String) -> String:
	if METRIC_MATS.has(mat_key):
		return "metal" if (mat_key.begins_with("metal") or mat_key == "door") else "concrete"
	if mat_key == "metal" or mat_key == "metalDark" or mat_key == "door" or mat_key.begins_with("barrel") \
			or mat_key == "shopScreen" or mat_key == "ledGreen" or mat_key == "ledRed" or mat_key == "brass":
		return "metal"
	if mat_key == "crate" or mat_key == "crateDark" or mat_key == "woodDark" or mat_key == "woodLight":
		return "wood"
	return "concrete"


static func _radar_kind(mat_key: String) -> String:
	if mat_key == "crate" or mat_key == "crateDark" or mat_key.begins_with("barrel"):
		return "crate"
	if mat_key == "door":
		return "door"
	return "wall"


static func grass_mesh() -> ArrayMesh:
	if _mesh_cache.has("grass_mesh"):
		return _mesh_cache["grass_mesh"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var ang := float(i) * PI / 3.0 + 0.35
		var dir := Vector3(cos(ang), 0.0, sin(ang)) * 0.36
		var p0 := -dir
		var p1 := dir
		var top := Vector3(0.0, 0.56, 0.0)
		var top0 := top - dir * 0.78
		var top1 := top + dir * 0.78
		for v in [p0, p1, top1, p0, top1, top0]:
			var vv: Vector3 = v
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.0 if vv == p0 or vv == top0 else 1.0, 0.0 if vv.y > 0.3 else 1.0))
			st.add_vertex(vv)
	var m := st.commit()
	if m != null:
		m.surface_set_material(0, material_for("grassBlades"))
	_mesh_cache["grass_mesh"] = m
	return m


static func _merged_glb_mesh(path: String, mat_override: Material = null) -> ArrayMesh:
	var info: Dictionary = ChunkBuilder._model_parts(path)
	if not bool(info.get("ok", false)):
		return null
	var groups: Dictionary = {}
	for part in (info["parts"] as Array):
		var mat: Material = mat_override if mat_override != null else (part[3] as Material)
		if mat == null:
			mat = material_for("concreteFlat")
		var key := mat.get_instance_id()
		if not groups.has(key):
			groups[key] = {"mat": mat, "parts": []}
		(groups[key]["parts"] as Array).append(part)
	var out := ArrayMesh.new()
	for key in groups:
		var grp: Dictionary = groups[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in (grp["parts"] as Array):
			st.append_from(part[0] as Mesh, int(part[1]), part[2] as Transform3D)
		var tmp := st.commit()
		if tmp == null:
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tmp.surface_get_arrays(0))
		out.surface_set_material(out.get_surface_count() - 1, grp["mat"] as Material)
	if out.get_surface_count() == 0:
		return null
	return out


static func bush_mesh() -> ArrayMesh:
	if _mesh_cache.has("bush_mesh"):
		return _mesh_cache["bush_mesh"]
	var m := _merged_glb_mesh(pm("bush_lavender"))
	_mesh_cache["bush_mesh"] = m
	return m


static func rock_mesh() -> ArrayMesh:
	if _mesh_cache.has("rock_mesh"):
		return _mesh_cache["rock_mesh"]
	var m := _merged_glb_mesh(pm("rock_a"))
	_mesh_cache["rock_mesh"] = m
	return m

static func unit_box_arrays() -> Dictionary:
	if not _unit_arrays.is_empty():
		return _unit_arrays
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	var arr := bm.get_mesh_arrays()
	_unit_arrays = {
		"verts": arr[Mesh.ARRAY_VERTEX], "normals": arr[Mesh.ARRAY_NORMAL],
		"uvs": arr[Mesh.ARRAY_TEX_UV], "indices": arr[Mesh.ARRAY_INDEX],
	}
	return _unit_arrays


static func unit_cyl_arrays() -> Dictionary:
	if not _cyl_arrays.is_empty():
		return _cyl_arrays
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 1.0
	cm.radial_segments = 10
	cm.rings = 1
	var arr := cm.get_mesh_arrays()
	_cyl_arrays = {
		"verts": arr[Mesh.ARRAY_VERTEX], "normals": arr[Mesh.ARRAY_NORMAL],
		"uvs": arr[Mesh.ARRAY_TEX_UV], "indices": arr[Mesh.ARRAY_INDEX],
	}
	return _cyl_arrays


static func offset_box_mesh(size: Vector3, offset: Vector3) -> ArrayMesh:
	var bm := BoxMesh.new()
	bm.size = size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(bm, 0, Transform3D(Basis.IDENTITY, offset))
	return st.commit()


## Construit un ArrayMesh multi-surfaces (1 surface par matériau) à partir de
## boîtes texturées UV métriques : parts = [[mat_key, Vector3 centre, Vector3 taille, Basis?], ...].
static func build_parts_mesh(parts: Array) -> ArrayMesh:
	var groups: Dictionary = {}
	for p in parts:
		var mat_key := str(p[0])
		if not groups.has(mat_key):
			groups[mat_key] = []
		(groups[mat_key] as Array).append(p)
	var ua := unit_box_arrays()
	var verts: PackedVector3Array = ua["verts"]
	var normals: PackedVector3Array = ua["normals"]
	var indices: PackedInt32Array = ua["indices"]
	var mesh := ArrayMesh.new()
	for mat_key in groups:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var tile := mat_tile(mat_key)
		for p in (groups[mat_key] as Array):
			var center: Vector3 = p[1]
			var size: Vector3 = p[2]
			var basis: Basis = p[3] if p.size() > 3 and p[3] is Basis else Basis.IDENTITY
			var xf := Transform3D(basis * Basis.from_scale(size), center)
			var rot := basis.orthonormalized()
			for ii in indices:
				var vi := int(ii)
				var n: Vector3 = normals[vi]
				var pt: Vector3 = verts[vi]
				var lm := Vector3(pt.x * size.x, pt.y * size.y, pt.z * size.z)
				var u := 0.0
				var v := 0.0
				if absf(n.y) > 0.5:
					u = lm.x
					v = lm.z
				elif absf(n.x) > 0.5:
					u = lm.z
					v = lm.y
				else:
					u = lm.x
					v = lm.y
				st.set_uv(Vector2(u / tile, v / tile))
				st.set_normal((rot * n).normalized())
				st.add_vertex(xf * pt)
		var tmp := st.commit()
		if tmp == null:
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tmp.surface_get_arrays(0))
		mesh.surface_set_material(mesh.get_surface_count() - 1, material_for(mat_key))
	return mesh


static func door_panel_mesh(w: float, h: float) -> ArrayMesh:
	var key := "door_%.2f_%.2f" % [w, h]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var parts: Array = [
		["door", Vector3(w * 0.5, (h - 0.04) * 0.5, 0.0), Vector3(w, h - 0.04, 0.06)],
		["door", Vector3(w * 0.5, 0.18, 0.0), Vector3(w * 0.94, 0.26, 0.09)],
		["door", Vector3(w * 0.5, h * 0.5, 0.0), Vector3(0.07, h * 0.84, 0.085)],
		["door", Vector3(w - 0.17, h * 0.46, 0.085), Vector3(0.17, 0.055, 0.045)],
		["door", Vector3(w - 0.17, h * 0.46, -0.085), Vector3(0.17, 0.055, 0.045)],
		["door", Vector3(w * 0.5, h * 0.68, 0.04), Vector3(w * 0.40, h * 0.28, 0.035)],
	]
	var m := build_parts_mesh(parts)
	_mesh_cache[key] = m
	return m


static func crate_mesh(mat_key: String) -> ArrayMesh:
	var key := "crate_" + mat_key
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var parts: Array = []
	parts.append([mat_key, Vector3(0, 0, 0), Vector3(0.84, 0.84, 0.84)])
	for sx in [-0.45, 0.45]:
		for sz in [-0.45, 0.45]:
			parts.append(["woodDark", Vector3(sx, 0, sz), Vector3(0.09, 1.0, 0.09)])
	for sy in [-0.45, 0.45]:
		for sz in [-0.45, 0.45]:
			parts.append(["woodDark", Vector3(0, sy, sz), Vector3(1.0, 0.09, 0.09)])
		for sx in [-0.45, 0.45]:
			parts.append(["woodDark", Vector3(sx, sy, 0), Vector3(0.09, 0.09, 1.0)])
	parts.append(["woodDark", Vector3(0, 0, 0.47), Vector3(0.09, 1.24, 0.04), Basis(Vector3.BACK, 0.78)])
	parts.append(["woodDark", Vector3(0, 0, -0.47), Vector3(0.09, 1.24, 0.04), Basis(Vector3.BACK, -0.78)])
	parts.append(["woodDark", Vector3(0, 0.2, 0.49), Vector3(0.18, 0.12, 0.04)])
	var m := build_parts_mesh(parts)
	_mesh_cache[key] = m
	return m


static func barrel_mesh(color_key: String) -> ArrayMesh:
	var key := "barrel_" + color_key
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var uc := unit_cyl_arrays()
	var verts: PackedVector3Array = uc["verts"]
	var normals: PackedVector3Array = uc["normals"]
	var uvs: PackedVector2Array = uc["uvs"]
	var indices: PackedInt32Array = uc["indices"]
	var accents: Array = [["metalDark", 0.445, 1.18, 0.0], ["metalDark", 0.45, 0.06, 0.24], ["metalDark", 0.45, 0.06, 0.59], ["metalDark", 0.45, 0.06, 0.94]]
	var mats: Array = [color_key] + accents
	for mat_key in mats:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var entries: Array = []
		if mat_key == color_key:
			entries.append([0.42, 1.18, 0.0])
		else:
			for a in accents:
				if str(a[0]) == mat_key:
					entries.append([float(a[1]), float(a[2]), float(a[3])])
		for e in entries:
			var r := float(e[0])
			var hh := float(e[1])
			var y0 := float(e[2])
			var tile := mat_tile(mat_key) if mat_key == color_key else 1.0
			for ii in indices:
				var vi := int(ii)
				var n: Vector3 = normals[vi]
				var p: Vector3 = verts[vi]
				var pos := Vector3(p.x * r * 2.0, y0 + (p.y + 0.5) * hh, p.z * r * 2.0)
				var uv := uvs[vi]
				if mat_key == color_key:
					uv = Vector2(uv.x * TAU * r / tile, uv.y * hh / tile)
				st.set_normal(n)
				st.set_uv(uv)
				st.add_vertex(pos)
		var tmp := st.commit()
		if tmp == null:
			continue
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tmp.surface_get_arrays(0))
		mesh.surface_set_material(0, material_for(mat_key))
		if mat_key == color_key:
			_mesh_cache[key] = mesh
			return mesh
	var fallback := BoxMesh.new()
	fallback.size = Vector3(0.84, 1.18, 0.84)
	_mesh_cache[key] = Sable2Generator.build_parts_mesh([["barrelRed", Vector3(0.0, 0.0, 0.0), Vector3(0.84, 1.18, 0.84)]])
	return _mesh_cache[key] as ArrayMesh


static func chest_body_mesh() -> ArrayMesh:
	if _mesh_cache.has("chest_body"):
		return _mesh_cache["chest_body"]
	var parts: Array = [
		["olive", Vector3(0, 0.27, 0), Vector3(0.9, 0.52, 0.58)],
		["olive", Vector3(0, 0.05, 0), Vector3(0.94, 0.1, 0.62)],
		["olive", Vector3(-0.3, 0.28, 0.0), Vector3(0.07, 0.5, 0.62)],
		["olive", Vector3(0.3, 0.28, 0.0), Vector3(0.07, 0.5, 0.62)],
		["olive", Vector3(-0.47, 0.28, 0.0), Vector3(0.05, 0.44, 0.5)],
		["olive", Vector3(0.47, 0.28, 0.0), Vector3(0.05, 0.44, 0.5)],
		["olive", Vector3(0, 0.42, 0.305), Vector3(0.16, 0.14, 0.05)],
	]
	var m := build_parts_mesh(parts)
	_mesh_cache["chest_body"] = m
	return m


static func chest_lid_mesh() -> ArrayMesh:
	if _mesh_cache.has("chest_lid"):
		return _mesh_cache["chest_lid"]
	var parts: Array = [
		["olive", Vector3(0, 0.56, 0), Vector3(0.94, 0.1, 0.62)],
		["olive", Vector3(-0.3, 0.565, 0), Vector3(0.07, 0.105, 0.64)],
		["olive", Vector3(0.3, 0.565, 0), Vector3(0.07, 0.105, 0.64)],
		["olive", Vector3(0, 0.565, 0.33), Vector3(0.14, 0.11, 0.03)],
		["olive", Vector3(0, 0.615, -0.16), Vector3(0.7, 0.03, 0.05)],
	]
	var m := build_parts_mesh(parts)
	_mesh_cache["chest_lid"] = m
	return m


# ---------------------------------------------------------------------------
class ChunkBuilder:
	var cfg: Dictionary = {}
	var layout: Dictionary = {}
	var cx := 0
	var cz := 0
	var chunk: Node3D
	var static_root: Node3D
	var collision_body: StaticBody3D
	var doors_root: Node3D
	var glass_root: Node3D
	var breakables_root: Node3D
	var loot_root: Node3D
	var buy_root: Node3D
	var lights_root: Node3D
	var glb_root: Node3D
	var signs_root: Node3D
	var cur_xf: Transform3D = Transform3D.IDENTITY
	var cur_bd: Dictionary = {}
	var occupied: Array = []  # [x, z, r] emprises placées (pour disperser le décor)
	var mood: Dictionary = {}
	var _piece_basis: Basis = Basis.IDENTITY
	var _piece_yaw := 0.0
	var _piece_origin := Vector3.ZERO
	var _piece_fy := 0.0

	var groups: Dictionary = {}
	var glb_groups: Dictionary = {}
	var col_tris: Dictionary = {}
	var radar: Array = []
	var doors: Array = []
	var glass: Array = []
	var breakables: Array = []
	var loot: Array = []
	var ladders: Array = []
	var lamps: Array = []            # [Vector3 pos, int priority]
	var lamp_paths: Array = []
	var buy_stations: Array = []
	var glb_count := 0
	var glass_count := 0
	var glass_mm_xf: PackedFloat32Array = PackedFloat32Array()
	var nav_polygons := 0


	func build() -> Node3D:
		chunk = Node3D.new()
		chunk.name = "Chunk_%d_%d" % [cx, cz]
		static_root = _make_node("Static", chunk)
		collision_body = StaticBody3D.new()
		collision_body.name = "WorldCollision"
		collision_body.collision_layer = 1
		collision_body.collision_mask = 1
		chunk.add_child(collision_body)
		doors_root = _make_node("Doors", chunk)
		glass_root = _make_node("Glass", chunk)
		breakables_root = _make_node("Breakables", chunk)
		loot_root = _make_node("Loot", chunk)
		buy_root = _make_node("BuyStations", chunk)
		lights_root = _make_node("Lights", chunk)
		glb_root = _make_node("Glb", chunk)
		signs_root = _make_node("Signs", chunk)

		var key := Sable2Generator.chunk_key(cx, cz)
		var info: Dictionary = (layout.get("chunks", {}) as Dictionary).get(key, {})
		var poi_idx := int(info.get("poi", -1))
		var landmark := str(info.get("landmark", ""))
		var poi: Dictionary = {}
		var cc := Sable2Generator.chunk_center(cx, cz,
			float(layout.get("world_half", Sable2Generator.WORLD_HALF)),
			float(layout.get("chunk_size", Sable2Generator.CHUNK_SIZE)))
		if poi_idx >= 0:
			poi = layout["pois"][poi_idx]
			_build_poi(poi)
			_add_roadside(cc)
		elif landmark != "":
			_build_landmark(info, landmark)
		else:
			_build_wilderness(info)
		if poi.is_empty() and landmark == "":
			_scatter_wilderness(cc.x, cc.y)
		_commit_static()
		_commit_glb()
		_commit_collision()
		_commit_lights()
		_commit_glass()
		_add_ground_cover(cc.x, cc.y)
		_add_rocks(cc.x, cc.y, float(poi.get("radius", 0.0)), float(poi.get("x", cc.x)), float(poi.get("z", cc.y)))
		if not poi.is_empty():
			_build_nav(poi)
		elif landmark != "":
			_build_nav_disc(info.get("center", Vector2.ZERO), 13.0)

		chunk.set_meta("chunk_data", _make_chunk_data(str(info.get("poi_id", "")), landmark))
		return chunk


	func _make_node(nm: String, parent: Node) -> Node3D:
		var n := Node3D.new()
		n.name = nm
		parent.add_child(n)
		return n


	# --- primitives -------------------------------------------------------
	func box(mat_key: String, lx: float, ly: float, lz: float, w: float, h: float, d: float,
			opts: Dictionary = {}) -> void:
		var base := cur_xf
		if bool(opts.get("world", false)):
			base = Transform3D.IDENTITY
		var basis := Basis.IDENTITY
		if opts.has("basis") and opts["basis"] is Basis:
			basis = opts["basis"] as Basis
		else:
			if opts.has("yaw"):
				basis = Basis(Vector3.UP, float(opts["yaw"]))
			if opts.has("pitch"):
				basis = basis * Basis(Vector3.RIGHT, float(opts["pitch"]))
			if opts.has("roll"):
				basis = basis * Basis(Vector3.FORWARD, float(opts["roll"]))
		var center := Vector3(lx, ly + h * 0.5, lz)
		var xf := base * Transform3D(basis * Basis.from_scale(Vector3(w, h, d)), center)
		var rot := (base.basis * basis).orthonormalized()
		var cast := Sable2Generator.casts_shadow(mat_key)
		var mat_res := Sable2Generator.material_for(mat_key)
		var gkey := "%d|%d" % [mat_res.get_instance_id(), 1 if cast else 0]
		if not groups.has(gkey):
			groups[gkey] = {"mat": mat_res, "mat_key": mat_key, "cast": cast, "boxes": [], "cyls": [], "raw": []}
		(groups[gkey]["boxes"] as Array).append([xf, rot, Vector3(w, h, d), Sable2Generator.mat_tile(mat_key)])
		var collide := bool(opts.get("collide", true))
		if collide:
			var surf := Sable2Generator._surface_for_mat(mat_key)
			_append_col_box(surf, xf)
			if bool(opts.get("radar", true)):
				var world_center := base * center
				var half_x := 0.5 * (absf(rot.x.x) * w + absf(rot.x.y) * h + absf(rot.x.z) * d)
				var half_z := 0.5 * (absf(rot.z.x) * w + absf(rot.z.y) * h + absf(rot.z.z) * d)
				var bottom := world_center.y - 0.5 * (absf(rot.y.x) * w + absf(rot.y.y) * h + absf(rot.y.z) * d)
				if bottom < 2.2:
					radar.append({
						"x": world_center.x - half_x, "z": world_center.z - half_z,
						"w": half_x * 2.0, "d": half_z * 2.0,
						"kind": Sable2Generator._radar_kind(mat_key),
					})


	func cyl(mat_key: String, lx: float, ly: float, lz: float, radius: float, height: float,
			opts: Dictionary = {}) -> void:
		var base := cur_xf
		if bool(opts.get("world", false)):
			base = Transform3D.IDENTITY
		var basis := Basis.IDENTITY
		if opts.has("basis") and opts["basis"] is Basis:
			basis = opts["basis"] as Basis
		else:
			if opts.has("yaw"):
				basis = Basis(Vector3.UP, float(opts["yaw"]))
			if opts.has("pitch"):
				basis = basis * Basis(Vector3.RIGHT, float(opts["pitch"]))
			if opts.has("roll"):
				basis = basis * Basis(Vector3.FORWARD, float(opts["roll"]))
		var center := Vector3(lx, ly + height * 0.5, lz)
		var xf := base * Transform3D(basis * Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), center)
		var rot := (base.basis * basis).orthonormalized()
		var cast := Sable2Generator.casts_shadow(mat_key)
		var mat_res := Sable2Generator.material_for(mat_key)
		var gkey := "%d|%d" % [mat_res.get_instance_id(), 1 if cast else 0]
		if not groups.has(gkey):
			groups[gkey] = {"mat": mat_res, "mat_key": mat_key, "cast": cast, "boxes": [], "cyls": [], "raw": []}
		(groups[gkey]["cyls"] as Array).append([xf, rot, radius, height, Sable2Generator.mat_tile(mat_key)])
		if bool(opts.get("collide", false)):
			var siz := Vector3(radius * 1.8, height, radius * 1.8)
			var xfc := base * Transform3D(basis * Basis.from_scale(siz), center)
			_append_col_box(Sable2Generator._surface_for_mat(mat_key), xfc)
			if bool(opts.get("radar", true)):
				var wc := base * center
				if wc.y - height * 0.5 < 2.2:
					radar.append({"x": wc.x - radius, "z": wc.z - radius, "w": radius * 2.0, "d": radius * 2.0,
						"kind": Sable2Generator._radar_kind(mat_key)})


	## Collision seule (rampe lisse sous des marches d'escalier).
	func col_box(lx: float, ly: float, lz: float, w: float, h: float, d: float, opts: Dictionary = {}) -> void:
		var base := cur_xf
		var basis := Basis.IDENTITY
		if opts.has("pitch"):
			basis = basis * Basis(Vector3.RIGHT, float(opts["pitch"]))
		if opts.has("yaw"):
			basis = Basis(Vector3.UP, float(opts["yaw"])) * basis
		var center := Vector3(lx, ly + h * 0.5, lz)
		var xf := base * Transform3D(basis * Basis.from_scale(Vector3(w, h, d)), center)
		_append_col_box(str(opts.get("surface", "concrete")), xf)


	func _append_col_box(surf: String, xf: Transform3D) -> void:
		if not col_tris.has(surf):
			col_tris[surf] = []
		var ua := Sable2Generator.unit_box_arrays()
		var verts: PackedVector3Array = ua["verts"]
		var indices: PackedInt32Array = ua["indices"]
		var part := PackedVector3Array()
		part.resize(indices.size())
		for k in range(indices.size()):
			part[k] = xf * verts[int(indices[k])]
		(col_tris[surf] as Array).append(part)


	func add_collider_box(surface: String, center_world: Vector3, size: Vector3, yaw: float = 0.0,
			pitch: float = 0.0, pos: Variant = null) -> void:
		var basis := Basis(Vector3.UP, yaw)
		if pitch != 0.0:
			basis = basis * Basis(Vector3.RIGHT, pitch)
		basis = basis * Basis.from_scale(size)
		var c := center_world
		if pos is Vector3:
			c = pos as Vector3
		_append_col_box(surface, Transform3D(basis, c))


	# --- portes / vitres / coffres / caisses --------------------------------
	func add_door(hinge_local: Vector3, width: float, height: float, along_x_local: bool) -> void:
		var hinge_world := cur_xf * hinge_local
		var base_yaw := cur_xf.basis.get_euler().y + (0.0 if along_x_local else -PI * 0.5)
		var idx := doors.size()
		var pivot := Node3D.new()
		pivot.name = "DoorPivot_%d" % idx
		pivot.position = hinge_world
		pivot.rotation.y = base_yaw
		doors_root.add_child(pivot)
		var panel := MeshInstance3D.new()
		panel.name = "Panel"
		panel.mesh = Sable2Generator.door_panel_mesh(width, height)
		pivot.add_child(panel)
		var tangent := cur_xf.basis * (Vector3(1, 0, 0) if along_x_local else Vector3(0, 0, 1))
		var center := hinge_world + tangent.normalized() * width * 0.5
		doors.append({
			"pivot_path": "Doors/" + str(pivot.name),
			"base_yaw": base_yaw,
			"hinge_x": hinge_world.x, "hinge_z": hinge_world.z,
			"base_y": hinge_world.y, "along_x": along_x_local,
			"width": width, "height": height,
			"cx": center.x, "cz": center.z,
		})


	func add_glass(local_center: Vector3, width: float, height: float, along_x_local: bool) -> void:
		if glass_count >= Sable2Generator.GLASS_MAX:
			return
		var center_world := cur_xf * local_center
		var basis := cur_xf.basis.orthonormalized()
		var depth := 0.06
		var size := Vector3(width, height, depth) if along_x_local else Vector3(depth, height, width)
		var idx := glass_count
		glass_count += 1
		var xf := Transform3D(basis * Basis.from_scale(size), center_world)
		glass_mm_xf.append_array(_xf_pack(xf))
		glass.append({
			"center": center_world, "size": size, "basis": basis, "mm_index": idx,
		})

	func add_breakable(x: float, z: float, kind: String, mat_key: String) -> void:
		if breakables.size() >= Sable2Generator.BREAKABLE_MAX:
			return
		var idx := breakables.size()
		var mi := MeshInstance3D.new()
		mi.name = "BreakableMesh_%d" % idx
		var center: Vector3
		var size: Vector3
		var body := StaticBody3D.new()
		body.name = "BreakableBody_%d" % idx
		body.collision_layer = 1
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		if kind == "barrel":
			mi.mesh = Sable2Generator.barrel_mesh(mat_key)
			mi.position = Vector3(x, 0.0, z)
			center = Vector3(x, 0.59, z)
			size = Vector3(0.84, 1.18, 0.84)
			var shape := CylinderShape3D.new()
			shape.radius = 0.42
			shape.height = 1.18
			cs.shape = shape
		else:
			mi.mesh = Sable2Generator.crate_mesh(mat_key)
			mi.position = Vector3(x, 0.5, z)
			mi.rotation.y = float((x * 13.0 + z * 7.0) as float) * 0.37
			center = Vector3(x, 0.5, z)
			size = Vector3(1.0, 1.0, 1.0)
			var shape2 := BoxShape3D.new()
			shape2.size = Vector3(1.0, 1.0, 1.0)
			cs.shape = shape2
		breakables_root.add_child(mi)
		body.position = center
		body.add_child(cs)
		breakables_root.add_child(body)
		radar.append({"x": x - size.x * 0.5, "z": z - size.z * 0.5, "w": size.x, "d": size.z, "kind": "crate"})
		breakables.append({
			"mesh_path": "Breakables/" + str(mi.name), "body_path": "Breakables/" + str(body.name),
			"shape_path": "Breakables/" + str(body.name) + "/Shape",
			"kind": kind, "mat_key": mat_key, "center": center, "size": size,
		})


	func add_loot_chest(lx: float, ly: float, lz: float, yaw_local: float = 0.0) -> void:
		if loot.size() >= Sable2Generator.LOOT_MAX:
			return
		var world_pos := cur_xf * Vector3(lx, ly, lz)
		var world_yaw := cur_xf.basis.get_euler().y + yaw_local
		var idx := loot.size()
		var chest := LootChest.new()
		chest.name = "LootChest_%d" % idx
		chest.position = world_pos
		chest.rotation.y = world_yaw
		loot_root.add_child(chest)
		var body_mi := MeshInstance3D.new()
		body_mi.name = "ChestBody"
		body_mi.mesh = Sable2Generator.chest_body_mesh()
		chest.add_child(body_mi)
		var lid := MeshInstance3D.new()
		lid.name = "Chest lid"
		lid.mesh = Sable2Generator.chest_lid_mesh()
		chest.add_child(lid)
		var hinge := Vector3(0.0, 0.51, 0.32)
		chest.hinge = hinge
		chest.open_angle = -1.7
		chest.setup([lid], hinge, -1.7)
		var glow := OmniLight3D.new()
		glow.name = "LootGlow"
		glow.position = Vector3(0.0, 0.62, 0.0)
		glow.light_color = Color(1.0, 0.82, 0.45)
		glow.light_energy = 0.0
		glow.omni_range = 1.5
		glow.shadow_enabled = false
		glow.visible = false
		chest.add_child(glow)
		chest.glow = glow
		loot.append("Loot/" + str(chest.name))


	func add_lamp_local(lx: float, ly: float, lz: float, priority: int = 0) -> void:
		box("lampGlow", lx, ly, lz, 0.55, 0.07, 0.55, {"collide": false, "cast": false, "radar": false})
		box("metalDark", lx, ly + 0.07, lz, 0.7, 0.05, 0.7, {"collide": false, "cast": false, "radar": false})
		lamps.append([cur_xf * Vector3(lx, ly - 0.3, lz), priority])


	func add_label(text: String, lx: float, ly: float, lz: float, yaw_local: float, size: float, col: Color) -> void:
		var lbl := Label3D.new()
		lbl.name = "Sign_" + text.to_lower().replace(" ", "_").substr(0, 16)
		lbl.text = text
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI", "Noto Sans", "sans-serif"])
		font.font_weight = 800
		lbl.font = font
		lbl.font_size = 96
		lbl.pixel_size = size / 140.0
		lbl.modulate = col
		lbl.outline_modulate = Color(0.03, 0.03, 0.03, 0.85)
		lbl.outline_size = 10
		lbl.shaded = false
		lbl.double_sided = true
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = cur_xf * Vector3(lx, ly, lz)
		lbl.rotation.y = cur_xf.basis.get_euler().y + yaw_local
		signs_root.add_child(lbl)


	func _add_bid_label(bid: String, y: float) -> void:
		if bid == "":
			return
		var lbl := Label3D.new()
		lbl.name = "BID_" + bid.replace("-", "_")
		lbl.text = bid
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI", "Noto Sans", "sans-serif"])
		font.font_weight = 800
		lbl.font = font
		lbl.font_size = 96
		lbl.pixel_size = 0.0135
		lbl.modulate = Color("#ffd84a")
		lbl.outline_modulate = Color(0.02, 0.02, 0.02, 0.92)
		lbl.outline_size = 18
		lbl.shaded = false
		lbl.double_sided = true
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.fixed_size = false
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.position = cur_xf * Vector3(0.0, y, 0.0)
		lbl.add_to_group("debug_bid", true)
		signs_root.add_child(lbl)


	# --- modèles GLB aplatis (1 MeshInstance multi-surfaces par chunk) ------
	static func _model_parts(path: String) -> Dictionary:
		if Sable2Generator._model_cache.has(path):
			return Sable2Generator._model_cache[path]
		var res := {"ok": false, "raw": AABB(), "parts": []}
		if not ResourceLoader.exists(path):
			Sable2Generator._model_cache[path] = res
			return res
		var packed := load(path) as PackedScene
		if packed == null:
			Sable2Generator._model_cache[path] = res
			return res
		var inst := packed.instantiate() as Node3D
		if inst == null:
			Sable2Generator._model_cache[path] = res
			return res
		var parts: Array = []
		var raw := AABB()
		var has_raw := false
		var stack: Array = [[inst, Transform3D.IDENTITY]]
		while not stack.is_empty():
			var it: Array = stack.pop_back()
			var n: Node = it[0]
			var px: Transform3D = it[1]
			var xf := px
			if n is Node3D:
				xf = px * (n as Node3D).transform
			for c in n.get_children():
				stack.append([c, xf])
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				var mi := n as MeshInstance3D
				var a: AABB = xf * mi.mesh.get_aabb()
				if not has_raw:
					raw = a
					has_raw = true
				else:
					raw = raw.merge(a)
				for s in range(mi.mesh.get_surface_count()):
					var mat: Material = mi.get_active_material(s)
					if mat == null:
						mat = Sable2Generator.material_for("concreteFlat")
					parts.append([mi.mesh, s, xf, mat])
		inst.free()
		res["ok"] = has_raw and not parts.is_empty()
		res["raw"] = raw
		res["parts"] = parts
		Sable2Generator._model_cache[path] = res
		return res


	## Ajoute un modèle GLB aplati dans les groupes de matériaux du chunk.
	## opts : height | width_x | scale ; base_y ; yaw ; cast_shadow ; collider ;
	## surface ; col_scale ; col_h ; radar
	func add_scene_model(path: String, wx: float, wz: float, opts: Dictionary = {}) -> bool:
		var info: Dictionary = _model_parts(path)
		if not bool(info.get("ok", false)):
			return false
		var raw: AABB = info["raw"]
		var s := 1.0
		if opts.has("height"):
			s = float(opts["height"]) / raw.size.y
		elif opts.has("width_x"):
			s = float(opts["width_x"]) / maxf(0.01, raw.size.x)
		elif opts.has("span"):
			s = float(opts["span"]) / maxf(0.01, maxf(raw.size.x, raw.size.z))
		elif opts.has("scale"):
			s = float(opts["scale"])
		if raw.size.y <= 0.0001 or s <= 0.0:
			return false
		var base_y := float(opts.get("base_y", 0.0))
		var yaw := float(opts.get("yaw", 0.0))
		var center := raw.get_center()
		var norm := Transform3D(Basis.IDENTITY, Vector3(-center.x, -raw.position.y, -center.z))
		var world := Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s, s, s)), Vector3(wx, base_y, wz))
		var cast := bool(opts.get("cast_shadow", true))
		for part in (info["parts"] as Array):
			var mesh: Mesh = part[0]
			var surf := int(part[1])
			var lxf: Transform3D = part[2]
			var mat: Material = part[3]
			var gkey := "%d|%d" % [mat.get_instance_id(), 1 if cast else 0]
			if not glb_groups.has(gkey):
				glb_groups[gkey] = {"mat": mat, "cast": cast, "items": []}
			(glb_groups[gkey]["items"] as Array).append([mesh, surf, world * norm * lxf])
		if bool(opts.get("glb", false)):
			glb_count += 1
		var sz := raw.size * s
		if bool(opts.get("collider", false)):
			var cs := float(opts.get("col_scale", 0.9))
			var col_h := float(opts.get("col_h", sz.y))
			add_collider_box(str(opts.get("surface", "concrete")),
				Vector3(wx, base_y + col_h * 0.5, wz), Vector3(sz.x * cs, col_h, sz.z * cs), yaw)
			if bool(opts.get("radar", true)):
				var half_x := 0.5 * (absf(cos(yaw)) * sz.x + absf(sin(yaw)) * sz.z) * cs
				var half_z := 0.5 * (absf(sin(yaw)) * sz.x + absf(cos(yaw)) * sz.z) * cs
				radar.append({"x": wx - half_x, "z": wz - half_z, "w": half_x * 2.0, "d": half_z * 2.0, "kind": "wall"})
		return true


	# --- POI -----------------------------------------------------------------
	func _build_poi(poi: Dictionary) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var radius := float(poi["radius"])
		var theme := str(poi["theme"])
		var pid := str(poi["id"])
		mood = {"theme": theme, "pid": pid, "px": px, "pz": pz, "radius": radius}
		var prng := RandomNumberGenerator.new()
		prng.seed = int(cfg.get("seed", 20260226)) + px * 31 + pz * 17 + 99
		occupied.clear()
		occupied.append([px, pz, 2.4])
		var sp: Variant = poi.get("spawn", null)
		if sp is Dictionary:
			occupied.append([float((sp as Dictionary).get("x", px)), float((sp as Dictionary).get("z", pz)), 3.0])
		var bs: Variant = poi.get("buy_station", null)
		if bs is Dictionary:
			occupied.append([float((bs as Dictionary).get("x", px)), float((bs as Dictionary).get("z", pz)), 4.5])

		_ground_apron(poi)

		var blds: Array = poi.get("buildings", [])
		for bd_v in blds:
			var bd: Dictionary = bd_v
			_build_building(bd)
			occupied.append([float(bd["x"]), float(bd["z"]), float(bd["half"]) + 1.0])

		_build_theme_features(poi, prng)

		for g in poi.get("glbs", []):
			var gd: Dictionary = g
			var key := str(gd.get("key", ""))
			var path := str((cfg.get("glb_props", {}) as Dictionary).get(key, ""))
			if path == "":
				continue
			var info: Dictionary = Sable2Generator.GLB_INFO.get(key, {"h": 1.0, "half": 2.0})
			var is_vehicle := float(info["h"]) <= 0.0
			var opts := {"yaw": float(gd["yaw"]), "collider": true, "surface": "metal" if is_vehicle else "concrete",
				"col_scale": 0.9, "radar": true, "glb": true,
				"base_y": Sable2Generator.terrain_h(float(gd["x"]), float(gd["z"]))}
			if is_vehicle:
				opts["scale"] = 1.0
			else:
				opts["height"] = float(gd["target_h"])
			add_scene_model(path, float(gd["x"]), float(gd["z"]), opts)

		_add_town_dressing(poi, prng)
		_add_vegetation_poi(poi, prng)

		for br in poi.get("breakables", []):
			var bd2: Dictionary = br
			add_breakable(float(bd2["x"]), float(bd2["z"]), str(bd2["kind"]), str(bd2["mat"]))
		if bs is Dictionary:
			_add_buy_station(bs as Dictionary)

		# Étiquette de zone sur le bâtiment principal.
		var label_txt := ""
		match pid:
			"aerodrome": label_txt = "AIRFIELD"
			"port": label_txt = "HARBOUR"
			"caserne": label_txt = "BARRACKS"
			"hopital": label_txt = "HOSPITAL"
			"gare": label_txt = "BUS STATION"
			"hotel": label_txt = "HOTEL MIRAGE"
			"centre": label_txt = "DOWNTOWN"
			"marche": label_txt = "SPICE MARKET"
			"observatoire": label_txt = "OBSERVATORY"
			"village_cotier": label_txt = "COASTAL VILLAGE"
			"ecoles": label_txt = "SCHOOL"
			"residentiel": label_txt = "RESIDENTIAL"
			"palmiers": label_txt = "PALM RESIDENCE"
			"ateliers": label_txt = "WORKSHOPS"
			"vieille_ville": label_txt = "OLD TOWN"
		if label_txt != "" and not blds.is_empty():
			var best: Dictionary = blds[0]
			var best_h := 0.0
			for b_v in blds:
				var b: Dictionary = b_v
				var hh := float(b["floors"]) * float(b["floor_h"])
				if hh > best_h:
					best_h = hh
					best = b
			cur_xf = Transform3D(Basis(Vector3.UP, float(best["yaw"])), Vector3(float(best["x"]), 0.0, float(best["z"])))
			var top := best_h + 2.2
			var front_z := float(best["d"]) * 0.5 + 0.45
			var panel_w := minf(7.0, float(best["w"]) * 0.62)
			box("metalDark", 0.0, best_h + 0.35, front_z - 0.25, panel_w + 0.5, 1.35, 0.12, {"collide": false, "radar": false, "cast": false})
			box("awningBlue" if pid in ["port", "hopital", "gare"] else "awningRed", 0.0, best_h + 0.42, front_z - 0.14, panel_w, 1.05, 0.06, {"collide": false, "radar": false, "cast": false})
			add_label(label_txt, 0.0, top - 0.45, front_z - 0.02, 0.0, 1.05, Color("#fff4e0"))


	func _ground_apron(poi: Dictionary) -> void:
		# Place pavée réduite avec bordure fine ; le reste est le sable du terrain.
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var theme := str(poi["theme"])
		var plaza_mat := "floorCobble"
		if theme == "industrial" or theme == "airfield" or theme == "port":
			plaza_mat = "sidewalk"
		box(plaza_mat, px, 0.036, pz, 13.0, 0.02, 13.0, {"collide": false, "cast": false, "radar": false})
		for sx in [-1.0, 1.0]:
			box("trim", px + float(sx) * 6.6, 0.03, pz, 0.22, 0.05, 13.2, {"collide": false, "cast": false, "radar": false})
			box("trim", px, 0.03, pz + float(sx) * 6.6, 13.2, 0.05, 0.22, {"collide": false, "cast": false, "radar": false})

	func _build_theme_features(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var theme := str(poi["theme"])
		var pid := str(poi["id"])
		var radius := float(poi["radius"])
		cur_xf = Transform3D.IDENTITY
		match theme:
			"airfield":
				_build_airfield(poi, prng)
			"port":
				_build_port(poi, prng)
			"village":
				_build_village(poi, prng)
			"hotel":
				_build_hotel(poi, prng)
			"market", "oldtown":
				_build_souk(poi, prng, 6 if theme == "market" else 3)
			"downtown":
				_build_downtown(poi, prng)
			"tech":
				_build_observatory(poi, prng)
			"civic":
				_build_civic(poi, prng, pid)
			"industrial":
				_build_industrial(poi, prng)
			"residential":
				_build_residential(poi, prng)
		# Lampadaires de place (2-3) autour du centre.
		for i in range(3):
			var ang := float(i) / 3.0 * TAU + 0.6
			var x := px + cos(ang) * (radius * 0.55)
			var z := pz + sin(ang) * (radius * 0.55)
			if _spot_free(x, z, 1.8):
				_add_streetlight(x, z, ang + PI)
				occupied.append([x, z, 1.2])


	func _add_streetlight(x: float, z: float, yaw: float) -> void:
		var prev := cur_xf
		cur_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
		box("metalDark", 0.0, 0.0, 0.0, 0.34, 0.42, 0.34, {"collide": true, "radar": false})
		box("metalDark", 0.0, 0.42, 0.0, 0.13, 5.6, 0.13, {"collide": true, "radar": false})
		box("metalDark", 0.62, 5.9, 0.0, 1.3, 0.09, 0.09, {"collide": false, "radar": false})
		box("metalDark", 1.22, 5.78, 0.0, 0.56, 0.14, 0.3, {"collide": false, "radar": false})
		box("lampWarm", 1.22, 5.66, 0.0, 0.44, 0.12, 0.22, {"collide": false, "cast": false, "radar": false})
		cur_xf = prev


	func _add_palm(x: float, z: float, height: float = 6.5, base_y: float = 0.0) -> void:
		var prev := cur_xf
		cur_xf = Transform3D.IDENTITY
		add_scene_model(Sable2Generator.pm("palm"), x, z, {"height": height, "base_y": base_y, "yaw": float(int(absf(x + z * 2.0)) % 360) * 0.017, "collider": true, "surface": "wood", "col_scale": 0.28, "col_h": minf(3.2, height * 0.55), "radar": false, "cast_shadow": false})
		cur_xf = prev

	func _add_bush(x: float, z: float, base_y: float = 0.0) -> void:
		var keys := ["bush_hibiscus", "bush_lavender", "bush_rose"]
		var key: String = keys[int(absf(x * 3.0 + z * 7.0)) % keys.size()]
		add_scene_model(Sable2Generator.pm(key), x, z, {"height": 1.0 + 0.12 * float(int(absf(x + z)) % 3), "base_y": base_y, "yaw": float(int(absf(x * 2.0 + z)) % 360) * 0.02, "cast_shadow": false})

	func _add_cactus(x: float, z: float, base_y: float = 0.0) -> void:
		var keys := ["cactus_tall", "cactus_pear", "cactus_barrel", "cactus_small"]
		var key: String = keys[int(absf(x * 1.7 + z * 3.1)) % keys.size()]
		add_scene_model(Sable2Generator.pm(key), x, z, {"scale": 0.85 + 0.06 * float(int(absf(x + z)) % 5), "base_y": base_y, "yaw": float(int(absf(x + z)) % 360) * 0.02, "cast_shadow": false})

	func _add_grass(x: float, z: float, base_y: float = 0.0) -> void:
		var keys := ["dry_grass", "agave", "cactus_small", "tumbleweed", "dry_grass", "peony"]
		var key: String = keys[int(absf(x * 5.0 + z * 3.0)) % keys.size()]
		var sc := 0.8 + 0.1 * float(int(absf(x + z * 2.0)) % 5)
		if key == "peony" or key == "agave":
			sc = maxf(0.7, sc * 0.85)
		add_scene_model(Sable2Generator.pm(key), x, z, {"scale": sc, "base_y": base_y, "yaw": float(int(absf(x * 5.0 + z)) % 360) * 0.02, "cast_shadow": false})

	func _add_classic_building(x: float, z: float, yaw: float, kind: String, height: float = 8.0, base_y: float = 0.0) -> bool:
		var key := "bakery"
		match kind:
			"flat", "flat2", "bank", "tower":
				key = "clock_tower"
			"shop":
				key = "potion_shop" if int(absf(x + z)) % 2 == 0 else "bakery"
			"house", "house2", "house4", "house3", "house5":
				var arr := ["bakery", "stable", "potion_shop", "tavern", "forge"]
				key = arr[int(absf(x * 2.0 + z)) % arr.size()]
			_:
				key = "bakery"
		var prev := cur_xf
		cur_xf = Transform3D.IDENTITY
		var opts := {"yaw": yaw, "base_y": base_y, "collider": true, "surface": "concrete", "col_scale": 0.78, "radar": true}
		if key == "clock_tower":
			opts["height"] = maxf(11.2, height)
		var ok := add_scene_model(Sable2Generator.pm(key), x, z, opts)
		cur_xf = prev
		return ok

	func _add_vehicle_quat(kind: String, x: float, z: float, yaw: float, base_y: float = 0.0) -> void:
		var prev := cur_xf
		cur_xf = Transform3D.IDENTITY
		var key := kind
		if not PM.has(key) or not (key in ["suv", "pickup", "saloon", "taxi", "van", "police", "ambulance", "bus", "school_bus", "box_truck", "dump_truck", "camper", "tractor"]):
			match kind:
				"city_bus":
					key = "bus"
				"police":
					key = "police"
				_:
					key = "suv"
		add_scene_model(Sable2Generator.pm(key), x, z, {"scale": 1.0, "yaw": yaw + PI * 0.5, "base_y": base_y,
				"collider": true, "surface": "metal", "col_scale": 0.84,
				"cast_shadow": false, "radar": true})
		cur_xf = prev
	func _add_container(x: float, z: float, yaw: float, color: String, level: int = 0) -> void:
		var prev := cur_xf
		cur_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, z))
		var mat := "metal" + color
		var base_y := float(level) * 2.62
		box(mat, 0.0, base_y, 0.0, 6.0, 2.55, 2.45)
		# Portes / renforts / coins.
		box("metalDark", 0.0, base_y + 2.55, 0.0, 6.08, 0.07, 2.53, {"collide": false, "radar": false, "cast": false})
		for sx in [-2.94, 2.94]:
			for sz in [-1.15, 1.15]:
				box("metalDark", sx, base_y, sz, 0.14, 2.55, 0.14, {"collide": false, "radar": false, "cast": false})
		for sx in [-1.0, 1.0]:
			box("metalDark", 3.01, base_y + 0.1, sx, 0.05, 2.35, 0.07, {"collide": false, "radar": false, "cast": false})
		cur_xf = prev
		occupied.append([x, z, 3.6])


	func _add_sandbag_wall(x: float, z: float, yaw: float, length: float = 3.2, height: int = 2, base_y: float = 0.0) -> void:
		var prev := cur_xf
		cur_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, base_y, z))
		var rows := height
		for r in range(rows):
			var n := int(length / 0.62)
			for i in range(n):
				var off := (float(i) - float(n - 1) * 0.5) * 0.62 + (0.16 if r % 2 == 1 else 0.0)
				box("sandbag", off, float(r) * 0.26, 0.0, 0.58, 0.27, 0.42, {"yaw": 0.06 * float(i % 3 - 1)})
		cur_xf = prev
	func _add_tent(x: float, z: float, yaw: float, length: float = 4.2, width: float = 3.0, hex: float = 2.2, base_y: float = 0.0) -> void:
		var prev := cur_xf
		cur_xf = Transform3D.IDENTITY
		var ok := add_scene_model(Sable2Generator.pm("tent"), x, z, {"height": maxf(2.15, hex), "base_y": base_y, "yaw": yaw,
			"collider": true, "surface": "wood", "col_scale": 0.72, "radar": false, "cast_shadow": false})
		if not ok:
			cur_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, base_y, z))
			var pitch := atan2(hex, width * 0.5)
			var slope := sqrt(hex * hex + width * width * 0.25)
			box("olive", 0.0, 0.0, width * 0.25, length, 0.1, slope, {"pitch": -pitch, "yaw": 0.0, "collide": true})
			box("olive", 0.0, 0.0, -width * 0.25, length, 0.1, slope, {"pitch": pitch, "yaw": 0.0, "collide": true})
		cur_xf = prev
		occupied.append([x, z, maxf(length, width) * 0.55])
	func _add_crate_stack(x: float, z: float, mat: String = "crate", count: int = 3, base_y: float = 0.0) -> void:
		for i in range(count):
			var ox := float(i % 2) * 1.05 - 0.5
			var oz := float(i / 2) * 1.05
			box(mat, x + ox, base_y, z + oz, 1.0, 1.0, 1.0, {"world": true, "yaw": 0.1 * float(i)})
			box("woodDark", x + ox, base_y + 1.0, z + oz, 1.02, 0.06, 1.02, {"world": true, "yaw": 0.1 * float(i), "collide": false, "radar": false})
	func _add_barrel_decor(x: float, z: float, color: String = "barrelRed", base_y: float = 0.0) -> void:
		cyl(color, x, base_y, z, 0.42, 1.18, {"world": true, "collide": true, "radar": true})
		cyl("metalDark", x, base_y + 0.22, z, 0.44, 0.06, {"world": true, "collide": false, "radar": false})
		cyl("metalDark", x, base_y + 0.92, z, 0.44, 0.06, {"world": true, "collide": false, "radar": false})
	# --- thèmes -------------------------------------------------------------
	func _build_airfield(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Piste (dans la marge du chunk, hors disque POI) + marquages.
		var rz := pz + 84.0
		box("asphalt", px, 0.03, rz, 186.0, 0.045, 13.0, {"world": true, "collide": false, "cast": false, "radar": false})
		for i in range(18):
			var dx := -84.0 + float(i) * 9.8
			box("paintWhite", px + dx, 0.08, rz, 4.2, 0.012, 0.34, {"world": true, "collide": false, "cast": false, "radar": false})
		for s in [-1.0, 1.0]:
			box("paintWhite", px, 0.08, rz + s * 6.0, 184.0, 0.012, 0.22, {"world": true, "collide": false, "cast": false, "radar": false})
			for k in range(5):
				box("paintWhite", px + s * (86.0 - float(k) * 1.4), 0.08, rz, 0.7, 0.012, 8.0, {"world": true, "collide": false, "cast": false, "radar": false})
			for k in range(12):
				box("paintWhite", px - 80.0 + float(k) * 14.5, 0.08, rz + s * 7.0, 0.45, 0.012, 0.9, {"world": true, "collide": false, "cast": false, "radar": false})
		# Aire de parking bétonnée devant la piste.
		box("floorConcrete", px, 0.02, pz + 68.0, 92.0, 0.035, 24.0, {"world": true, "collide": false, "cast": false, "radar": false})
		for i in range(7):
			box("paintYellow", px - 36.0 + float(i) * 12.0, 0.065, pz + 68.0, 0.22, 0.012, 20.0, {"world": true, "collide": false, "cast": false, "radar": false})
		# Tour de contrôle.
		cur_xf = Transform3D(Basis(Vector3.UP, 0.3), Vector3(px + 12.0, 0.0, pz - 13.0))
		box("wallConcrete", 0.0, 0.0, 0.0, 8.0, 4.2, 8.0)
		box("wallOchre", 0.0, 4.2, 0.0, 6.0, 12.0, 6.0)
		box("wallOchre", 0.0, 8.2, 0.0, 6.5, 0.3, 6.5, {"collide": false, "radar": false, "cast": false})
		box("metalBlue", 0.0, 16.2, 0.0, 8.4, 0.45, 8.4)
		box("windowGlass", 0.0, 16.65, 0.0, 8.0, 2.0, 8.0, {"collide": true, "radar": false})
		box("metalDark", 0.0, 18.65, 0.0, 8.8, 0.35, 8.8)
		box("metalDark", 0.0, 19.0, 0.0, 4.4, 1.1, 4.4, {"collide": false, "radar": false})
		cyl("metalDark", 1.5, 20.1, -1.2, 0.08, 5.5, {"collide": false, "radar": false, "cast": false})
		box("ledRed", 1.5, 25.5, -1.2, 0.22, 0.22, 0.22, {"collide": false, "cast": false, "radar": false})
		box("metalDark", 0.0, 16.9, 4.15, 1.6, 0.55, 0.18, {"collide": false, "cast": false, "radar": false})
		cur_xf = Transform3D.IDENTITY
		occupied.append([px + 12.0, pz - 13.0, 7.5])
		# Avion cargo stationné + tentes + citernes.
		add_scene_model(Sable2Generator.pm("plane"), px + 28.0, pz + 68.0, {"span": 10.9, "yaw": 0.3, "collider": true, "surface": "metal", "col_scale": 0.62, "radar": true, "cast_shadow": true})
		occupied.append([px + 28.0, pz + 68.0, 6.0])
		_add_vehicle_quat("suv", px - 26.0, pz + 68.0, 0.2)
		_add_tent(px - 44.0, pz + 64.0, 0.15, 4.4, 3.0, 2.3)
		_add_tent(px - 44.0, pz + 74.0, -0.1, 4.4, 3.0, 2.3)
		_add_tent(px + 54.0, pz + 60.0, 0.4, 4.4, 3.0, 2.3)
		for i in range(3):
			_add_sandbag_wall(px - 36.0 + float(i) * 3.4, pz + 56.0, 0.05, 3.2, 2)
		for i in range(2):
			cyl("metalWhite", px - 66.0 + float(i) * 5.0, 0.0, pz + 76.0, 1.9, 5.2, {"world": true, "collide": true, "radar": true})
			cyl("metalDark", px - 66.0 + float(i) * 5.0, 5.2, pz + 76.0, 1.9, 0.25, {"world": true, "collide": false, "radar": false})
			cyl("metalRust", px - 66.0 + float(i) * 5.0, 0.25, pz + 76.0, 1.95, 0.3, {"world": true, "collide": false, "radar": false})
		for i in range(3):
			_add_barrel_decor(px + 50.0 + float(i) * 1.0, pz + 78.0, ["barrelRed", "barrelBlue", "barrelOlive"][i % 3] if i != 2 else "barrelGreen")
		# Manche à air.
		box("metalDark", px - 72.0, 0.0, pz + 72.0, 0.14, 6.0, 0.14, {"world": true, "collide": false, "radar": false})
		box("awningRed", px - 71.0, 5.4, pz + 72.0, 2.2, 0.6, 0.6, {"world": true, "yaw": 0.0, "pitch": 0.15, "collide": false, "radar": false})


	func _build_port(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Grue a tour premium (GLB Vinish) sur le quai.
		add_scene_model(Sable2Generator.pm("crane"), px + 11.0, pz - 11.0, {"height": 22.0, "yaw": 0.35, "collider": true,
			"surface": "metal", "col_scale": 0.32, "col_h": 2.4, "radar": false, "glb": true})
		cur_xf = Transform3D.IDENTITY
		occupied.append([px + 11.0, pz - 11.0, 8.0])
		# Quai béton + conteneurs empilés dans les marges du chunk.
		box("floorConcrete", px, 0.02, pz - 74.0, 120.0, 0.04, 34.0, {"world": true, "collide": false, "cast": false, "radar": false})
		var colors := ["Blue", "Red", "Green", "Orange", "White", "Rust"]
		var idx := 0
		for row in range(2):
			for col in range(4):
				var x := px - 48.0 + float(col) * 6.6
				var z := pz - 84.0 + float(row) * 5.2
				_add_container(x, z, 0.0 if row == 0 else 0.04, colors[(idx + row) % colors.size()], 0)
				if (idx + col) % 3 == 0:
					_add_container(x, z, 0.0 if row == 0 else -0.04, colors[(idx + 2) % colors.size()], 1)
				idx += 1
		for col in range(3):
			var x2 := px + 30.0 + float(col) * 6.6
			_add_container(x2, pz + 84.0, 0.0, colors[(col + 1) % colors.size()], 0)
			_add_container(x2, pz + 89.6, 0.05, colors[(col + 3) % colors.size()], 0)
		_add_vehicle_quat("bus", px - 12.0, pz - 64.0, 0.05)
		_add_vehicle_quat("van", px + 6.0, pz - 64.0, 0.0)
		for i in range(3):
			_add_crate_stack(px - 64.0 + float(i) * 2.6, pz - 60.0, ["crate", "crateDark"][i % 2], 3)
		for i in range(2):
			_add_barrel_decor(px + 62.0, pz - 60.0 + float(i) * 1.0, ["barrelBlue", "barrelRed"][i])


	func _build_village(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Lagune côtière dans la marge ouest du chunk + plage + ponton.
		box("water", px - 84.0, 0.018, pz, 28.0, 0.02, 98.0, {"world": true, "collide": false, "cast": false, "radar": false})
		# Plage : bande de sable clair + galets/rochers.
		box("groundBeach", px - 68.0, 0.035, pz + 4.0, 16.0, 0.025, 92.0, {"world": true, "collide": false, "cast": false, "radar": false})
		box("waterFoam", px - 76.0, 0.045, pz + 4.0, 1.6, 0.012, 92.0, {"world": true, "collide": false, "cast": false, "radar": false})
		# Ponton en bois sur pilotis.
		box("woodPlanks", px - 76.0, 0.32, pz + 2.0, 10.0, 0.16, 2.2, {"world": true, "collide": true, "radar": false})
		for i in range(5):
			for sz in [-0.9, 0.9]:
				cyl("woodDark", px - 71.5 - float(i) * 2.0, 0.0, pz + 2.0 + sz, 0.14, 0.7, {"world": true, "collide": false, "radar": false})
		# Barques premium (wooden-runabout) amarrees dans la lagune.
		for b in range(2):
			add_scene_model(Sable2Generator.pm("boat"), px - 79.0 - float(b) * 1.5, pz - 13.0 + float(b) * 27.0,
				{"scale": 1.0, "yaw": 0.12 + float(b) * 0.2, "base_y": 0.02, "collide": false, "cast_shadow": false})
		# Parasols + chaises longues sur la plage.
		for i in range(4):
			var x := px - 68.0 + float(i % 2) * 4.5
			var z := pz - 32.0 + float(i) * 18.0
			cyl("woodDark", x, 0.0, z, 0.05, 2.3, {"world": true, "collide": false, "radar": false})
			cyl("awningRed" if i % 2 == 0 else "awningBlue", x, 2.3, z, 1.5, 0.35, {"world": true, "collide": false, "radar": false})
			box("clothCream", x + 1.2, 0.05, z + 0.5, 1.9, 0.28, 0.65, {"world": true, "yaw": 0.4, "collide": false, "radar": false})
		for i in range(5):
			_add_palm(px - 66.0 + prng.randf_range(-3.0, 3.0), pz - 36.0 + float(i) * 17.0, 6.5 + prng.randf_range(0.0, 1.8))
		occupied.append([px - 72.0, pz, 16.0])
		for i in range(2):
			_add_sandbag_wall(px - 58.0, pz + 26.0 - float(i) * 30.0, 1.57, 2.6, 2)
		# Paillote premium sur la plage.
		add_scene_model(Sable2Generator.pm("tiki_hut"), px - 64.5, pz + 23.0, {"height": 3.3, "yaw": 0.5, "collider": true,
			"surface": "wood", "col_scale": 0.62, "radar": false, "cast_shadow": true})
		occupied.append([px - 64.5, pz + 23.0, 3.4])


	func _build_hotel(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var cx := px + 17.0
		var cz := pz - 17.0
		# Piscine + terrasse : dalles, bassin, eau, transats, parasols, palmiers.
		box("sidewalk", cx, 0.03, cz, 16.0, 0.04, 12.0, {"world": true, "collide": false, "cast": false, "radar": false})
		for sz in [-2.6, 2.6]:
			box("paintWhite", cx, 0.055, cz + sz, 11.0, 0.09, 0.28, {"world": true, "collide": false, "radar": false})
		for sx in [-5.4, 5.4]:
			box("paintWhite", cx + sx, 0.055, cz, 0.28, 0.09, 5.5, {"world": true, "collide": false, "radar": false})
		box("paintBlue", cx, 0.04, cz, 10.4, 0.02, 4.8, {"world": true, "collide": false, "cast": false, "radar": false})
		box("water", cx, 0.05, cz, 10.0, 0.02, 4.4, {"world": true, "collide": false, "cast": false, "radar": false})
		for i in range(4):
			var x := cx - 5.0 + float(i) * 3.3
			box("clothBlue" if i % 2 == 0 else "clothCream", x, 0.06, cz + 4.2, 1.9, 0.26, 0.68, {"world": true, "yaw": 0.0, "collide": false})
			box("woodDark", x, 0.04, cz + 4.2, 1.7, 0.1, 0.55, {"world": true, "collide": false, "radar": false})
		for i in range(2):
			var x2 := cx + (6.5 if i == 0 else -6.5)
			cyl("woodDark", x2, 0.0, cz + 4.0, 0.04, 2.3, {"world": true, "collide": false, "radar": false})
			cyl("awningRed", x2, 2.3, cz + 4.0, 1.4, 0.3, {"world": true, "collide": false, "radar": false})
		for i in range(4):
			_add_palm(cx - 6.0 + float(i) * 4.0, cz - 5.2 - float(i % 2) * 1.5, 6.8 + float(i % 2) * 0.6)
		occupied.append([cx, cz, 10.0])
		_add_vehicle_quat("taxi", px - 20.0, pz + 28.0, 1.2)
		_add_vehicle_quat("suv", px + 28.0, pz + 22.0, -0.5)


	func _build_souk(poi: Dictionary, prng: RandomNumberGenerator, count: int) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])

		var placed: Array = []
		var idx := 0
		var tries := 0
		while idx < count and tries < 160:
			tries += 1
			var ang := prng.randf() * TAU
			var rr := prng.randf_range(8.5, 17.0)
			var x := px + cos(ang) * rr
			var z := pz + sin(ang) * rr
			var ok := true
			for oc in occupied:
				if sqrt((x - float(oc[0])) * (x - float(oc[0])) + (z - float(oc[1])) * (z - float(oc[1]))) < float(oc[2]) + 3.1:
					ok = false
					break
			for pl in placed:
				if sqrt((x - float(pl[0])) * (x - float(pl[0])) + (z - float(pl[1])) * (z - float(pl[1]))) < 6.2:
					ok = false
					break
			if not ok:
				continue
			placed.append([x, z])
			_add_souk_stall(x, z, prng.randf() * TAU, idx)
			occupied.append([x, z, 3.0])
			idx += 1


	func _add_souk_stall(x: float, z: float, yaw: float, _variant: int) -> void:
		var prev := cur_xf
		cur_xf = Transform3D.IDENTITY
		add_scene_model(Sable2Generator.pm("market_stall"), x, z, {"height": 2.85, "yaw": yaw + PI * 0.5,
			"collider": true, "surface": "wood", "col_scale": 0.78, "radar": true, "cast_shadow": true})
		cur_xf = prev


	func _build_downtown(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Monument central (obélisque sur socle).
		cur_xf = Transform3D(Basis.IDENTITY, Vector3(px + 3.0, 0.0, pz - 3.0))
		box("wallStone", 0.0, 0.0, 0.0, 2.8, 0.8, 2.8)
		box("wallStone", 0.0, 0.8, 0.0, 2.0, 0.5, 2.0)
		box("wallWhite", 0.0, 1.3, 0.0, 1.1, 7.5, 1.1)
		box("brass", 0.0, 8.8, 0.0, 0.9, 0.5, 0.9, {"collide": false, "radar": false})
		cur_xf = Transform3D.IDENTITY
		occupied.append([px + 3.0, pz - 3.0, 2.6])
		# Voitures de ville + bus (procédurales).
		_add_vehicle_quat("taxi", px + 22.0, pz + 16.0, 1.1)
		_add_vehicle_quat("taxi", px - 18.0, pz - 22.0, 0.4)
		_add_vehicle_quat("bus", px - 20.0, pz + 12.0, 2.4)
		_add_classic_building(px + 30.0, pz + 70.0, -1.0, "flat", 13.0)
		_add_classic_building(px - 30.0, pz + 70.0, 1.0, "flat2", 12.0)
		occupied.append([px + 30.0, pz + 70.0, 8.0])
		occupied.append([px - 30.0, pz + 70.0, 8.0])


	func _build_observatory(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var ox := px - 12.0
		var oz := pz + 12.0
		add_scene_model(Sable2Generator.pm("observatory"), ox, oz, {"height": 9.0, "yaw": 0.4, "collider": true,
			"surface": "concrete", "col_scale": 0.85, "radar": false, "glb": true, "cast_shadow": true})
		cur_xf = Transform3D.IDENTITY
		cur_xf = Transform3D.IDENTITY
		occupied.append([ox, oz, 7.2])
		# Panneaux solaires + antennes.
		for i in range(6):
			var sx := px + 34.0 + float(i % 3) * 4.2
			var sz := pz - 78.0 + float(i / 3) * 5.5
			box("metalDark", sx, 0.25, sz, 3.4, 0.12, 1.9, {"world": true, "pitch": -0.45, "collide": true, "radar": false})
			box("solar", sx, 0.32, sz, 3.1, 0.06, 1.7, {"world": true, "pitch": -0.45, "collide": false, "radar": false, "cast": false})
		for i in range(2):
			var ax := px - 44.0 + float(i) * 88.0
			var az := pz - 30.0 + float(i) * 60.0
			box("metalDark", ax, 0.0, az, 0.28, 13.0, 0.28, {"world": true, "collide": false, "radar": false})
			box("metal", ax, 9.0, az, 2.8, 0.08, 0.08, {"world": true, "collide": false, "radar": false})
			box("metal", ax, 11.0, az, 2.0, 0.08, 0.08, {"world": true, "collide": false, "radar": false})
			box("ledRed", ax, 13.0, az, 0.24, 0.24, 0.24, {"world": true, "collide": false, "cast": false, "radar": false})
		_add_classic_building(px + 36.0, pz + 74.0, 2.6, "flat", 10.5)
		occupied.append([px + 36.0, pz + 74.0, 5.0])


	func _build_civic(poi: Dictionary, prng: RandomNumberGenerator, pid: String) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		if pid == "caserne":
			# Tour de guet + tentes + drapeau + sacs de sable.
			add_scene_model(Sable2Generator.pm("watchtower"), px + 14.0, pz - 14.0, {"height": 5.9, "yaw": 0.4, "collider": true,
				"surface": "wood", "col_scale": 0.55, "radar": false, "cast_shadow": true})
			occupied.append([px + 14.0, pz - 14.0, 6.0])
			_add_tent(px - 30.0, pz - 30.0, 0.4, 4.4, 3.0, 2.3)
			_add_tent(px - 30.0, pz - 20.0, 0.1, 4.4, 3.0, 2.3)
			_add_tent(px - 44.0, pz + 40.0, 1.2, 4.4, 3.0, 2.3)
			for i in range(4):
				_add_sandbag_wall(px - 10.0 + float(i) * 3.2, pz - 46.0, 0.0, 3.0, 2)
				_add_sandbag_wall(px + 8.0, pz - 52.0 + float(i) * 2.0, 1.57, 2.4, 2)
			# Mât de drapeau.
			box("metalDark", px + 26.0, 0.0, pz - 4.0, 0.14, 9.0, 0.14, {"world": true, "collide": false, "radar": false})
			box("paintRed", px + 27.4, 7.6, pz - 4.0, 2.6, 1.5, 0.08, {"world": true, "collide": false, "cast": false, "radar": false})
			box("paintWhite", px + 27.4, 8.35, pz - 4.0, 2.6, 0.14, 0.09, {"world": true, "collide": false, "cast": false, "radar": false})
			box("paintWhite", px + 27.4, 7.6, pz - 4.0, 0.5, 1.5, 0.09, {"world": true, "collide": false, "cast": false, "radar": false})
			_add_vehicle_quat("police", px - 16.0, pz + 24.0, 0.6)
			_add_vehicle_quat("van", px + 20.0, pz + 28.0, -0.3)
			for i in range(3):
				_add_crate_stack(px - 52.0 + float(i) * 2.4, pz - 4.0, ["crateDark", "olive"][i % 2], 3)
		elif pid == "hopital":
			# Croix rouge sur une façade + ambulance + auvent d'urgence.
			cur_xf = Transform3D(Basis.IDENTITY, Vector3(px, 0.0, pz))
			# Panneau croix rouge sur le bâtiment le plus haut (ajouté à la façade avant).
			_add_vehicle_quat("ambulance", px + 6.0, pz + 30.0, 0.2)
			_add_vehicle_quat("ambulance", px - 18.0, pz + 32.0, -0.1)
			# Auvent d'entrée (poteaux + toile blanche à croix).
			box("metalDark", px - 12.0, 0.0, pz + 14.0, 0.14, 3.0, 0.14, {"world": true, "collide": false, "radar": false})
			box("metalDark", px - 2.0, 0.0, pz + 14.0, 0.14, 3.0, 0.14, {"world": true, "collide": false, "radar": false})
			box("paintWhite", px - 7.0, 3.0, pz + 15.0, 11.0, 0.14, 3.0, {"world": true, "collide": false, "radar": false})
			box("paintRed", px - 7.0, 3.15, pz + 15.0, 2.6, 0.06, 0.7, {"world": true, "collide": false, "cast": false, "radar": false})
			box("paintRed", px - 7.0, 3.15, pz + 15.0, 0.7, 0.06, 2.2, {"world": true, "collide": false, "cast": false, "radar": false})
		elif pid == "gare":
			# Quais / auvents à bus + bus et voitures.
			for i in range(2):
				var qx := px + 22.0 + float(i) * 22.0
				var qz := pz - 20.0 - float(i) * 20.0
				box("floorConcrete", qx, 0.02, qz, 16.0, 0.04, 8.0, {"world": true, "collide": false, "cast": false, "radar": false})
				box("metalWhite", qx, 3.2, qz, 14.0, 0.2, 5.0, {"world": true, "collide": false, "radar": false})
				for sx in [-6.0, 0.0, 6.0]:
					box("metalDark", qx + sx, 0.0, qz, 0.22, 3.2, 0.22, {"world": true, "collide": true, "radar": false})
				box("metalDark", qx, 0.0, qz - 2.4, 14.0, 0.9, 0.12, {"world": true, "collide": false, "radar": false})
			_add_vehicle_quat("bus", px + 24.0, pz - 16.0, 0.1)
			_add_vehicle_quat("bus", px + 46.0, pz - 36.0, 0.1)
			_add_vehicle_quat("school_bus", px - 44.0, pz + 36.0, 1.4)
			_add_vehicle_quat("taxi", px - 20.0, pz + 20.0, 0.4)
			# Locomotive a vapeur premium exposee sur le parvis de la gare.
			add_scene_model(Sable2Generator.pm("locomotive"), px - 20.0, pz - 62.0, {"scale": 1.0, "yaw": 0.1, "collider": true,
				"surface": "metal", "col_scale": 0.72, "radar": true, "cast_shadow": true})
			occupied.append([px - 20.0, pz - 62.0, 4.6])
			occupied.append([px + 24.0, pz - 16.0, 9.0])
			occupied.append([px + 46.0, pz - 36.0, 9.0])
			occupied.append([px - 44.0, pz + 36.0, 8.0])
		else:
			_add_classic_building(px + 30.0, pz + 68.0, -1.0, "bank", 12.0)
			occupied.append([px + 30.0, pz + 68.0, 8.0])
			box("metalDark", px, 0.0, pz - 30.0, 0.14, 8.0, 0.14, {"world": true, "collide": false, "radar": false})
			box("paintWhite", px + 1.2, 6.8, pz - 30.0, 2.2, 1.2, 0.08, {"world": true, "collide": false, "cast": false, "radar": false})


	func _build_industrial(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Conteneurs épars + piles de pneus + fûts + palettes + ferraille.
		_add_container(px + 34.0, pz + 78.0, 0.2, "Rust", 0)
		_add_container(px + 34.0, pz + 83.0, -0.1, "Blue", 0)
		_add_container(px - 40.0, pz + 80.0, 0.1, "Green", 0)
		_add_container(px - 40.0, pz + 80.0, 0.0, "Orange", 1)
		_add_container(px - 70.0, pz - 30.0, 1.57, "Red", 0)
		for i in range(3):
			var tx := px + 44.0 + float(i % 2) * 1.6
			var tz := pz - 72.0 + float(i) * 1.4
			for k in range(3):
				cyl("tire", tx, float(k) * 0.3, tz, 0.55, 0.3, {"world": true, "collide": i == 0 and k == 0, "radar": false})
		for i in range(5):
			_add_barrel_decor(px - 56.0 + float(i) * 0.95, pz - 68.0 + float(i % 2) * 0.9,
				["barrelRed", "barrelBlue", "barrelGreen", "barrelYellow", "barrelRed"][i])
		for i in range(3):
			var x := px + 54.0 - float(i) * 2.2
			var z := pz + 60.0 + float(i % 2) * 1.4
			box("woodPlanks", x, 0.12, z, 1.3, 0.12, 1.05, {"world": true})
			box("woodDark", x, 0.24, z, 1.2, 0.1, 0.95, {"world": true, "yaw": 0.15})
		# Tuyaux métalliques empilés.
		for i in range(4):
			var pipe_cy := 0.31 + float(i / 2) * 0.54
			var pipe_b := Basis(Vector3.FORWARD, PI * 0.5)
			cyl("metal", px - 62.0, pipe_cy, pz + 36.0 + float(i % 2) * 0.64, 0.3, 4.8,
				{"world": true, "basis": pipe_b, "collide": false, "radar": false})


		# Machines-outils et pompe a carburant premium.
		add_scene_model(Sable2Generator.pm("milling"), px - 36.0, pz - 60.0, {"height": 2.4, "yaw": 0.4, "collider": true,
			"surface": "metal", "col_scale": 0.8, "radar": true, "cast_shadow": true})
		add_scene_model(Sable2Generator.pm("lathe"), px - 41.0, pz - 60.0, {"height": 1.7, "yaw": -0.3, "collider": true,
			"surface": "metal", "col_scale": 0.8, "radar": true, "cast_shadow": true})
		add_scene_model(Sable2Generator.pm("fuel_pump"), px + 40.0, pz - 64.0, {"height": 2.2, "yaw": 0.5, "collider": true,
			"surface": "metal", "col_scale": 0.7, "radar": true, "cast_shadow": true})
		occupied.append([px - 38.5, pz - 60.0, 4.0])
		occupied.append([px + 40.0, pz - 64.0, 2.2])


	func _build_residential(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		# Jardins : haies, clôtures, voitures, arbres.
		for i in range(4):
			var ang := float(i) / 4.0 * TAU + prng.randf_range(-0.2, 0.2)
			var rr := float(poi["radius"]) * 0.52
			var x := px + cos(ang) * rr
			var z := pz + sin(ang) * rr
			if _spot_free(x, z, 3.0):
				_add_palm(x, z, 6.5 + prng.randf_range(0.0, 1.2))
		_add_vehicle_quat("suv", px + 14.0, pz - 26.0, 0.2)
		_add_vehicle_quat("van", px - 22.0, pz + 20.0, 1.5)
		for i in range(3):
			var x := px - 36.0 + float(i) * 6.0
			var z := pz + 44.0
			if _spot_free(x, z, 2.4):
				box("foliageDark", x, 0.0, z, 4.4, 0.9, 1.0, {"world": true, "collide": false, "radar": false})
				box("foliage", x, 0.3, z, 4.4, 0.7, 1.06, {"world": true, "collide": false, "radar": false})


	func _spot_free(x: float, z: float, r: float) -> bool:
		if absf(x - float(mood.get("px", 0.0))) > 94.0 or absf(z - float(mood.get("pz", 0.0))) > 94.0:
			return false
		for oc in occupied:
			if sqrt((x - float(oc[0])) * (x - float(oc[0])) + (z - float(oc[1])) * (z - float(oc[1]))) < float(oc[2]) + r:
				return false
		return true


	func _add_town_dressing(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var radius := float(poi["radius"])
		var theme := str(poi["theme"])
		# Batiments premium (coques Vinish) dans la couronne du chunk.
		var classics: Array = []
		match theme:
			"residential", "village":
				classics = ["house2", "house4"]
			"oldtown", "market":
				classics = ["house", "shop"]
			"downtown", "hotel", "tech":
				classics = ["flat", "shop"]
			"civic":
				classics = ["flat", "house2"]
			_:
				classics = ["house4", "shop"]
		var placed := 0
		for k in range(classics.size()):
			if placed >= 1:
				break
			var kind := str(classics[k])
			var spot := Vector2.ZERO
			var ok := false
			for _t in range(80):
				var ang := prng.randf() * TAU
				var rr := prng.randf_range(radius + 8.0, 86.0)
				spot = Vector2(px + cos(ang) * rr, pz + sin(ang) * rr)
				if _spot_free(spot.x, spot.y, 5.6):
					ok = true
					break
			if not ok:
				continue
			var height := 11.0 if (kind == "flat" or kind == "flat2") else 7.5
			var yaw := atan2(px - spot.x, pz - spot.y) + PI + prng.randf_range(-0.3, 0.3)
			if _add_classic_building(spot.x, spot.y, yaw, kind, height, _gy(spot.x, spot.y)):
				occupied.append([spot.x, spot.y, 5.2])
				placed += 1
		# Abribus procédural sur la place (thèmes urbains).
		if theme in ["downtown", "hotel", "civic", "residential"]:
			for _t in range(30):
				var ang2 := prng.randf() * TAU
				var rr2 := prng.randf_range(radius * 0.4, radius * 0.8)
				var x2 := px + cos(ang2) * rr2
				var z2 := pz + sin(ang2) * rr2
				if _spot_free(x2, z2, 2.2):
					cur_xf = Transform3D(Basis(Vector3.UP, ang2), Vector3(x2, 0.0, z2))
					for sx2 in [-1.7, 1.7]:
						box("metalDark", sx2, 0.0, -0.5, 0.1, 2.6, 0.1, {"radar": false})
						box("metalDark", sx2, 0.0, 0.5, 0.1, 2.6, 0.1, {"radar": false})
					box("metal", 0.0, 2.6, 0.0, 3.7, 0.12, 1.3, {"radar": false})
					box("windowGlass", 0.0, 0.95, -0.5, 3.2, 1.5, 0.06, {"collide": false, "cast": false, "radar": false})
					box("woodLight", 0.0, 0.45, -0.1, 2.8, 0.09, 0.45, {"radar": false})
					box("metalDark", -1.3, 0.0, -0.1, 0.08, 0.45, 0.4, {"collide": false, "radar": false})
					box("metalDark", 1.3, 0.0, -0.1, 0.08, 0.45, 0.4, {"collide": false, "radar": false})
					cur_xf = Transform3D.IDENTITY
					occupied.append([x2, z2, 2.2])
					break
		# Mobilier urbain premium (1 par POI urbain).
		if theme in ["downtown", "hotel", "civic", "residential", "oldtown"]:
			var pk: String = ["street_clock", "vending", "crossing", "traffic_light"][int(absf(px + pz)) % 4]
			var pspot := Vector2.ZERO
			var pok := false
			for _t in range(60):
				var angp := prng.randf() * TAU
				var rrp := prng.randf_range(radius + 4.0, 80.0)
				pspot = Vector2(px + cos(angp) * rrp, pz + sin(angp) * rrp)
				if _spot_free(pspot.x, pspot.y, 2.0):
					pok = true
					break
			if pok and add_scene_model(Sable2Generator.pm(pk), pspot.x, pspot.y, {"scale": 1.0, "yaw": atan2(px - pspot.x, pz - pspot.y),
					"base_y": _gy(pspot.x, pspot.y), "collider": true, "surface": "metal", "col_scale": 0.6, "radar": false, "cast_shadow": false}):
				occupied.append([pspot.x, pspot.y, 1.8])

	func _add_vegetation_poi(poi: Dictionary, prng: RandomNumberGenerator) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var radius := float(poi["radius"])
		var theme := str(poi["theme"])
		var palm_target := 7
		if theme in ["village", "hotel", "residential", "market", "oldtown"]:
			palm_target = 10
		var palms := 0
		for _t in range(100):
			if palms >= palm_target:
				break
			var ang := prng.randf() * TAU
			var rr := prng.randf_range(radius * 0.3, 90.0)
			var x := px + cos(ang) * rr
			var z := pz + sin(ang) * rr
			if not _spot_free(x, z, 2.2) or _on_road(x, z):
				continue
			_add_palm(x, z, 5.8 + prng.randf_range(0.0, 2.2), _gy(x, z) - 0.1)
			occupied.append([x, z, 1.8])
			palms += 1
		for i in range(18):
			var ang2 := prng.randf() * TAU
			var rr2 := prng.randf_range(radius * 0.45, radius + 11.0)
			var x2 := px + cos(ang2) * rr2
			var z2 := pz + sin(ang2) * rr2
			if not _spot_free(x2, z2, 1.0) or _on_road(x2, z2):
				continue
			var gyv := _gy(x2, z2)
			if i % 4 == 0:
				_add_cactus(x2, z2, gyv)
			elif i % 2 == 0:
				_add_bush(x2, z2, gyv)
			else:
				_add_grass(x2, z2, gyv)
			occupied.append([x2, z2, 0.7])
	func _on_road(x: float, z: float) -> bool:
		for c in Sable2Generator.ROAD_LINES:
			if absf(x - c) < 8.0 or absf(z - c) < 8.0:
				return true
		return false


	func _add_roadside(cc: Vector2) -> void:
		# Mobilier le long des routes traversant le chunk POI (trottoirs ~5-6 m).
		var rng := RandomNumberGenerator.new()
		rng.seed = int(cfg.get("seed", 20260226)) + cx * 313 + cz * 617 + 41
		var k := 0
		for c_v in Sable2Generator.ROAD_LINES:
			var c := float(c_v)
			if absf(c - cc.x) < 96.0:
				var z := cc.y - 88.0
				while z < cc.y + 94.0:
					var side: float = 1.0 if k % 2 == 0 else -1.0
					var x: float = c + side * 9.2
					if absf(x - cc.x) < 94.0 and _spot_free(x, z, 1.3) and not (absf(z - c) < 16.0):
						if k % 4 == 0:
							_add_streetlight(x, z, 0.0 if side > 0.0 else PI)
							occupied.append([x, z, 1.1])
						elif k % 4 == 1:
							_add_palm(x, z, 5.8 + rng.randf_range(0.0, 1.8))
							occupied.append([x, z, 1.5])
						else:
							occupied.append([x, z, 1.1])
							_add_bush(x, z)
					k += 1
					z += 23.0
			if absf(c - cc.y) < 96.0:
				var x2 := cc.x - 88.0
				while x2 < cc.x + 94.0:
					var side2: float = 1.0 if k % 2 == 1 else -1.0
					var z2: float = c + side2 * 9.2
					if absf(z2 - cc.y) < 94.0 and _spot_free(x2, z2, 1.3) and not (absf(x2 - c) < 16.0):
						if k % 4 == 0:
							_add_streetlight(x2, z2, PI * 0.5 if side2 < 0.0 else -PI * 0.5)
							occupied.append([x2, z2, 1.1])
						elif k % 4 == 1:
							_add_palm(x2, z2, 5.8 + rng.randf_range(0.0, 1.8))
							occupied.append([x2, z2, 1.5])
						else:
							occupied.append([x2, z2, 1.1])
							_add_bush(x2, z2)
					k += 1
					x2 += 21.0


	# --- achats : dépôt militaire de campagne --------------------------------
	func _add_buy_station(bs: Dictionary) -> void:
		var x := float(bs.get("x", 0.0))
		var z := float(bs.get("z", 0.0))
		var rot := float(bs.get("rot", 0.0))
		var prev := cur_xf
		cur_xf = Transform3D(Basis(Vector3.UP, rot), Vector3(x, 0.0, z))
		# Comptoir robuste bois + acier.
		box("woodDark", 0.0, 0.0, 0.0, 2.8, 0.92, 0.85)
		box("woodOak", 0.0, 0.92, 0.0, 3.0, 0.09, 1.0, {"collide": false, "radar": false})
		box("metalOlive", 0.0, 0.15, 0.46, 2.6, 0.7, 0.06, {"collide": false, "radar": false})
		box("metalDark", -1.2, 0.0, 0.44, 0.12, 0.92, 0.1, {"collide": false, "radar": false})
		box("metalDark", 1.2, 0.0, 0.44, 0.12, 0.92, 0.1, {"collide": false, "radar": false})
		# Équipement sur le comptoir : terminal, caisse, radio.
		box("metalDark", 0.55, 1.01, -0.05, 0.42, 0.34, 0.34, {"collide": false, "radar": false})
		box("shopScreen", 0.55, 1.2, 0.125, 0.32, 0.22, 0.02, {"collide": false, "cast": false, "radar": false})
		box("metalOlive", -0.65, 1.01, 0.0, 0.55, 0.3, 0.38, {"collide": false, "radar": false})
		box("brass", -0.65, 1.31, 0.0, 0.35, 0.04, 0.2, {"collide": false, "radar": false})
		box("shopScreen", -1.1, 1.16, 0.2, 0.16, 0.18, 0.12, {"collide": false, "cast": false, "radar": false})
		# Auvent toile rayée sur 4 poteaux.
		for sx in [-1.45, 1.45]:
			for sz in [-0.55, 0.75]:
				box("woodDark", sx, 0.0, sz, 0.12, 2.8, 0.12, {"collide": true, "radar": false})
		var strips := 6
		for i in range(strips):
			var bx := (float(i) - float(strips - 1) * 0.5) * 0.52
			box("awningRed" if i % 2 == 0 else "clothCream", bx, 2.72, 0.15, 0.52, 0.06, 2.0,
				{"pitch": -0.2, "collide": true, "radar": false})
		# Enseigne suspendue « $ » + caisse de largage + sacs de sable + fûts.
		box("paintWhite", 0.0, 2.92, 0.98, 2.2, 0.62, 0.08, {"collide": false, "radar": false})
		add_label("$", 0.0, 3.22, 1.03, 0.0, 0.52, Color("#e0a12c"))
		_add_crate_stack(x + 2.4 + cos(rot) * 0.0, z + 0.2, "crate", 2)
		for i in range(2):
			box("crateDark", 2.25 + float(i) * 0.2, 0.0, -0.9 + float(i) * 0.9, 0.7, 0.7, 0.7, {"collide": true})
		cur_xf = prev
		# Sacs de sable de part et d'autre (monde).
		var right := Vector3(cos(rot), 0.0, -sin(rot))
		var fwd := Vector3(sin(rot), 0.0, cos(rot))
		_add_sandbag_wall(x + right.x * 3.4 + fwd.x * 0.8, z + right.z * 3.4 + fwd.z * 0.8, rot + PI * 0.5, 2.4, 2)
		_add_sandbag_wall(x - right.x * 3.4 + fwd.x * 0.8, z - right.z * 3.4 + fwd.z * 0.8, rot + PI * 0.5, 2.4, 2)
		_add_barrel_decor(x - right.x * 2.35 + fwd.x * 0.2, z - right.z * 2.35 + fwd.z * 0.2, "barrelOlive" if false else "barrelGreen")
		var chest_pos := Vector3(x, 0.0, z) - right * 2.35 + fwd * 0.2
		cur_xf = Transform3D(Basis(Vector3.UP, rot), chest_pos)
		add_loot_chest(0.0, 0.06, 0.0, 0.0)
		cur_xf = prev
		lamps.append([Vector3(x, 2.7, z) - right * 0.2 + fwd * 0.15, 10])
		occupied.append([x, z, 4.6])
		occupied.append([x + right.x * 3.3, z + right.z * 3.3, 2.2])
		occupied.append([x - right.x * 3.3, z - right.z * 3.3, 2.2])
		buy_stations.append({"x": x, "z": z, "rot": rot, "poi": str(bs.get("poi", ""))})


	# --- bâtiment -----------------------------------------------------------
	func _build_building(bd_in: Dictionary) -> void:
		var bd: Dictionary = bd_in.duplicate(true)
		cur_bd = bd
		var w := float(bd["w"])
		var d := float(bd["d"])
		var floors := int(bd["floors"])
		var fh := float(bd["floor_h"])
		var wall := str(bd["wall"])
		var floor_mat := str(bd.get("floor_mat", "floorInterior"))
		var arch := str(bd["archetype"])
		var theme := str(mood.get("theme", "residential"))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(hash(str(bd["id"]))) + 1337
		cur_xf = Transform3D(Basis(Vector3.UP, float(bd["yaw"])), Vector3(float(bd["x"]), 0.0, float(bd["z"])))
		var T := Sable2Generator.WALL_T
		var top_h := float(floors) * fh
		var gable := str(bd.get("roof", "flat")) == "gable" and not bool(bd.get("flat_roof", false))
		if arch == "hangar":
			gable = true
		var ladder_at_x := (-w * 0.5 + 0.95) if bool(bd.get("ladder", false)) else -999.0
		var door_w := 3.4 if arch == "hangar" else (2.05 if arch in ["shop", "manor", "civic"] else Sable2Generator.DOOR_W)
		var door_h := 3.6 if arch == "hangar" else Sable2Generator.DOOR_H
		var z_part := 0.0
		if arch != "hangar":
			z_part = d * 0.17
		var part_open_x := w * 0.20
		var sx := -w * 0.5 + T + 2.05
		var stair_w := 1.4
		var stairs := arch != "hangar" and arch != "cabin"
		var z0 := -d * 0.5 + T + 1.25
		var steps := 11
		var run := 4.25
		var stair_mat := "floorOak" if arch in ["residence", "villa", "manor", "hotel"] and theme != "downtown" else "floorConcrete"
		if theme in ["industrial", "port", "airfield"]:
			stair_mat = "metal"
		var roof_y := top_h + 0.3
		if gable:
			roof_y = top_h  # le toit en pente n'est pas une terrasse (échelle seulement si flat promu)

		# Socle / trottoir autour du bâtiment.
		box("sidewalk", 0.0, 0.0, 0.0, w + 2.6, 0.05, d + 2.6, {"collide": false, "cast": false, "radar": false})
		box("floorConcrete" if theme in ["industrial", "port", "airfield", "downtown"] else "sidewalk",
			w * 0.14, 0.055, d * 0.5 + 2.2, 2.0, 0.03, 4.4, {"collide": false, "cast": false, "radar": false})

		for f in range(floors):
			var by := float(f) * fh
			var ground := f == 0
			var front: Array = []
			var back: Array = []
			var left: Array = []
			var right: Array = []
			if ground:
				front.append({"at": 0.0, "width": door_w, "bottom": 0.0, "top": door_h, "door": true})
				if w >= 12.0:
					for sgn in [-1.0, 1.0]:
						var wx: float = float(sgn) * w * 0.31
						if absf(wx) - 1.25 > door_w * 0.5 + 0.35:
							front.append({"at": wx, "width": 2.35, "bottom": 0.5, "top": 2.95, "dress": true, "shutter": (sgn < 0.0)})
				if bool(bd.get("locked_back", false)):
					back.append({"at": w * 0.18, "width": 1.7, "bottom": 0.0, "top": 2.3, "locked": true})
				# Fenêtres arrière (hors colonne d'échelle).
				if w >= 12.0 and absf(0.0 - ladder_at_x) > 1.85:
					back.append({"at": 0.0, "width": 2.1, "bottom": 0.5, "top": 2.95})
				if d >= 9.5:
					left.append({"at": 0.0, "width": 2.6, "bottom": 0.5, "top": 2.95})
					right.append({"at": 0.0, "width": 2.6, "bottom": 0.5, "top": 2.95})
			else:
				var xs: Array = [-w * 0.25, w * 0.25]
				if w >= 15.0:
					xs = [-w * 0.29, 0.0, w * 0.29]
				if arch == "hangar":
					xs = [-w * 0.28, w * 0.28]
				for wx_v in xs:
					var wx2 := float(wx_v)
					front.append({"at": wx2, "width": 2.3, "bottom": 0.5, "top": 2.95, "dress": true,
						"shutter": (wx2 < 0.0), "balcony": (f == 1 and int(bd["index"]) % 2 == 0 and absf(wx2) > 2.0 and rng.randf() < 0.3)})
				# Arrière : 1 à 2 fenêtres (hors colonne d'échelle).
				var back_xs: Array = [0.0]
				for wx3_v in back_xs:
					var bx := float(wx3_v)
					if absf(bx - ladder_at_x) > 1.9:
						back.append({"at": bx, "width": 2.05, "bottom": 0.5, "top": 2.95, "dress": false})
				if d >= 9.5:
					var zs: Array = [0.0]
					if d >= 13.0 and arch in ["tower", "office", "manor", "hangar"]:
						zs = [-d * 0.26, d * 0.26]
					for sz_v in zs:
						left.append({"at": float(sz_v), "width": 2.2, "bottom": 0.5, "top": 2.95})
						right.append({"at": float(sz_v), "width": 2.2, "bottom": 0.5, "top": 2.95})
			_wall_x(d * 0.5, by, w, fh, wall, front, "front", true)
			_wall_x(-d * 0.5, by, w, fh, wall, back, "back", false)
			_wall_z(-w * 0.5, by, d, fh, wall, left, "left", false)
			_wall_z(w * 0.5, by, d, fh, wall, right, "right", false)
			# Cloison intérieure (séparation séjour / arrière-cuisine).
			if z_part != 0.0:
				_wall_x(z_part, by, w - T * 2.0, fh, wall, [{"at": part_open_x, "width": 1.75, "bottom": 0.0, "top": 2.35}], "part", false)
				box("trim", part_open_x - 0.95, by + 2.35, z_part, 0.12, 2.35, T + 0.1, {"collide": false, "cast": false, "radar": false})
				box("trim", part_open_x + 0.95, by + 2.35, z_part, 0.12, 2.35, T + 0.1, {"collide": false, "cast": false, "radar": false})
				box("trim", part_open_x, by + 2.4, z_part, 2.02, 0.12, T + 0.1, {"collide": false, "cast": false, "radar": false})
			# Dalle supérieure avec trémie d'escalier.
			if f >= 1:
				_slab_with_hole(w, d, floor_mat, fh, f, by, sx, stair_w, z0, run, stairs)
				if stairs:
					_stairs(fh, f, by, sx, stair_w, z0, run, steps, stair_mat)
			if f == floors - 1:
				box("ceiling", 0.0, by + fh - 0.07, 0.0, w - T, 0.05, d - T, {"collide": false, "cast": false, "radar": false})
			# Mobilier de l'étage.
			_furnish_floor(bd, f, by, w, d, fh, z_part, part_open_x, sx, stair_w, z0, run, theme, arch, rng)
			if f <= 1:
				add_lamp_local(0.0, by + fh - 0.1, z_part != 0.0 and (z_part + d * 0.5) * 0.5 or 0.0, 1)
				if f == 0 and floors > 1:
					add_lamp_local(0.0, by + fh - 0.1, -d * 0.22, 0)
			if bool(bd.get("loot", false)):
				if f == 0:
					add_loot_chest(w * 0.24, 0.07, d * 0.26, 0.35)
				elif f == 1:
					add_loot_chest(-w * 0.20, float(f) * fh + 0.0, -d * 0.20, -0.4)

		# Dalle rez-de-chaussée (posée après pour lisibilité des volumes).
		box(floor_mat, 0.0, 0.02, 0.0, w - T, 0.05, d - T, {"collide": true, "cast": false, "radar": false})

		# Toiture.
		var roof_rise := 0.0
		if gable:
			roof_rise = clampf(d * 0.22, 1.5, 2.8)
			_gable_roof(w, d, top_h, roof_rise, "roofTerracottaDark" if theme != "airfield" and arch != "hangar" else "metalRust", arch == "hangar")
		else:
			_flat_roof(bd, w, d, top_h, roof_y, rng, arch, theme)
		# Repère de localisation lisible en jeu (ex. HOT-03) au-dessus du toit.
		var bid_txt := str(bd.get("bid", ""))
		if bid_txt == "":
			bid_txt = "%s-%02d" % [str(bd.get("poi", "BLD")).substr(0, 3).to_upper(), int(bd.get("index", 0)) + 1]
		_add_bid_label(bid_txt, top_h + roof_rise + 1.0)

		# Détails de façade (corniche, chaînages d'angle, descentes d'eau, auvent boutique).
		_facade_dressing(bd, w, d, top_h, fh, floors, wall, arch, theme, gable)
		if arch == "shop" or arch == "manor" and theme == "market":
			_shop_awning(w, d, door_w)
		if arch == "shop" or arch == "office" or arch == "tower":
			_flat_sign(bd, w, d, top_h)

		# Échelle extérieure (mur arrière, hors fenêtres).
		if bool(bd.get("ladder", false)):
			var lz := -d * 0.5
			var wp := cur_xf * Vector3(ladder_at_x, 0.0, lz)
			var nrm := cur_xf.basis * Vector3(0.0, 0.0, -1.0)
			nrm.y = 0.0
			nrm = nrm.normalized()
			# Petit palier béton au pied.
			box("floorConcrete", ladder_at_x, 0.0, lz - 0.75, 1.8, 0.09, 1.3, {"collide": true, "cast": false, "radar": false})
			_add_ladder_world(wp.x, wp.z, nrm.x, nrm.z, roof_y)
		cur_bd = {}


	func _opening_mat(wall: String) -> String:
		return wall


	func _wall_x(z: float, by: float, length: float, height: float, wall: String,
			openings: Array, side: String, perimeter: bool) -> void:
		var ops: Array = openings.duplicate()
		ops.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
		var T := Sable2Generator.WALL_T
		var x0 := -length * 0.5 + (0.0 if perimeter else T)
		var x1 := length * 0.5 - (0.0 if perimeter else T)
		var cursor := x0
		for op in ops:
			var at := float(op["at"])
			var ow := float(op["width"])
			var a := maxf(x0 + T * 0.35, at - ow * 0.5)
			var b := minf(x1 - T * 0.35, at + ow * 0.5)
			if b - a < 0.3:
				continue
			if a > cursor + 0.05:
				box(wall, (cursor + a) * 0.5, by, z, a - cursor, height, T)
			_opening_x(z, by, at, b - a, height, wall, op, side)
			cursor = b
		if cursor < x1 - 0.05:
			box(wall, (cursor + x1) * 0.5, by, z, x1 - cursor, height, T)


	func _wall_z(x: float, by: float, length: float, height: float, wall: String,
			openings: Array, side: String, perimeter: bool) -> void:
		var ops: Array = openings.duplicate()
		ops.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
		var T := Sable2Generator.WALL_T
		var z0 := -length * 0.5 + (0.0 if perimeter else T)
		var z1 := length * 0.5 - (0.0 if perimeter else T)
		var cursor := z0
		for op in ops:
			var at := float(op["at"])
			var ow := float(op["width"])
			var a := maxf(z0 + T * 0.35, at - ow * 0.5)
			var b := minf(z1 - T * 0.35, at + ow * 0.5)
			if b - a < 0.3:
				continue
			if a > cursor + 0.05:
				box(wall, x, by, (cursor + a) * 0.5, T, height, a - cursor)
			_opening_z(x, by, at, b - a, height, wall, op, side)
			cursor = b
		if cursor < z1 - 0.05:
			box(wall, x, by, (cursor + z1) * 0.5, T, height, z1 - cursor)


	func _opening_x(z: float, by: float, at: float, w: float, height: float,
			wall: String, op: Dictionary, side: String) -> void:
		var T := Sable2Generator.WALL_T
		var bottom := float(op.get("bottom", 0.0))
		var top := float(op.get("top", height))
		if bottom > 0.04:
			box(wall, at, by, z, w, bottom, T)
		if top < height - 0.04:
			box(wall, at, by + top, z, w, height - top, T)
		if bottom > 0.3:
			_window_dress_x(z, by, at, w, bottom, top, T, op, side)
		if bool(op.get("locked", false)):
			box("door", at, by, z, w, top, 0.12)
			box("ledRed", at, by + top + 0.09, z, w * 0.7, 0.09, 0.5, {"collide": false, "cast": false, "radar": false})
			box("trim", at, by + top + 0.02, z, w + 0.28, 0.12, T + 0.14, {"collide": false, "cast": false, "radar": false})
		elif bool(op.get("door", false)):
			add_door(Vector3(at - w * 0.5, by, z), w, top, true)
			# Encadrement de porte.
			for sgn in [-1.0, 1.0]:
				box("trim", at + sgn * (w * 0.5 + 0.07), by, z, 0.14, top + 0.08, T + 0.1, {"collide": false, "cast": false, "radar": false})
			box("trim", at, by + top + 0.07, z, w + 0.28, 0.16, T + 0.12, {"collide": false, "cast": false, "radar": false})


	func _opening_z(x: float, by: float, at: float, w: float, height: float,
			wall: String, op: Dictionary, side: String) -> void:
		var T := Sable2Generator.WALL_T
		var bottom := float(op.get("bottom", 0.0))
		var top := float(op.get("top", height))
		if bottom > 0.04:
			box(wall, x, by, at, T, bottom, w)
		if top < height - 0.04:
			box(wall, x, by + top, at, T, height - top, w)
		if bottom > 0.3:
			_window_dress_z(x, by, at, w, bottom, top, T, op, side)
		if bool(op.get("locked", false)):
			box("door", x, by, at, 0.12, top, w)
			box("ledRed", x, by + top + 0.09, at, 0.5, 0.09, w * 0.7, {"collide": false, "cast": false, "radar": false})
			box("trim", x, by + top + 0.02, at, T + 0.14, 0.12, w + 0.28, {"collide": false, "cast": false, "radar": false})


	func _window_dress_x(z: float, by: float, at: float, w: float, bottom: float, top: float,
			T: float, op: Dictionary, side: String) -> void:
		var sill_y := by + bottom
		var gh := top - bottom
		var cy := by + (bottom + top) * 0.5
		var vis := {"collide": false, "cast": false, "radar": false}
		box("trim", at, sill_y - 0.08, z, w + 0.34, 0.13, T + 0.24, vis)
		box("trim", at, by + top - 0.03, z, w + 0.24, 0.11, T + 0.18, vis)
		if side == "front":
			for sgn in [-1.0, 1.0]:
				box("trim", at + float(sgn) * (w * 0.5 + 0.055), by + bottom, z, 0.11, gh, T + 0.12, vis)
		box("trim", at, by + bottom, z, 0.07, gh, T + 0.06, vis)
		if side == "front":
			box("trim", at, sill_y + gh * 0.55, z, w, 0.065, T + 0.06, vis)
		if bool(op.get("shutter", false)):
			var sc := ["awningBlue", "awningGreen", "woodLight", "paintBlue"][int(absf(at * 3.0 + z)) % 4] as String
			for sgn in [-1.0, 1.0]:
				box(sc, at + float(sgn) * (w * 0.5 + w * 0.17), by + bottom - 0.04, z, w * 0.30, gh + 0.1, 0.07, vis)
		if bool(op.get("balcony", false)):
			box("concreteFlat", at, sill_y - 0.26, z + 0.62, w + 0.8, 0.16, 1.15, {"cast": false, "radar": false})
			box("metalDark", at, sill_y + 0.86, z + 1.16, w + 0.8, 0.08, 0.08, vis)
			for i in range(4):
				box("metalDark", at - w * 0.5 - 0.3 + float(i) * (w + 0.6) / 3.0, sill_y - 0.1, z + 1.16, 0.06, 0.96, 0.06, vis)
		_glass_or_visual_x(z, cy, at, w, gh, T)
	func _window_dress_z(x: float, by: float, at: float, w: float, bottom: float, top: float,
			T: float, op: Dictionary, side: String) -> void:
		var sill_y := by + bottom
		var gh := top - bottom
		var cy := by + (bottom + top) * 0.5
		var vis := {"collide": false, "cast": false, "radar": false}
		box("trim", x, sill_y - 0.08, at, T + 0.24, 0.13, w + 0.30, vis)
		box("trim", x, by + top - 0.03, at, T + 0.18, 0.11, w + 0.2, vis)
		box("trim", x, by + bottom, at, T + 0.06, gh, 0.07, vis)
		_glass_or_visual_z(x, cy, at, w, gh, T)
	func _glass_or_visual_x(z: float, cy: float, at: float, w: float, h: float, T: float) -> void:
		if glass_count < Sable2Generator.GLASS_MAX:
			add_glass(Vector3(at, cy, z), w, h, true)
		else:
			box("windowGlass", at, cy - h * 0.5, z, w, h, 0.055, {"collide": false, "cast": false, "radar": false})

	func _glass_or_visual_z(x: float, cy: float, at: float, w: float, h: float, T: float) -> void:
		if glass_count < Sable2Generator.GLASS_MAX:
			add_glass(Vector3(x, cy, at), w, h, false)
		else:
			box("windowGlass", x, cy - h * 0.5, at, 0.055, h, w, {"collide": false, "cast": false, "radar": false})

	func _slab_with_hole(w: float, d: float, floor_mat: String, _fh: float, _f: int, by: float,
			sx: float, stair_w: float, z0: float, run: float, stairs: bool) -> void:
		var T := Sable2Generator.WALL_T
		var x0 := -w * 0.5 + T
		var x1 := w * 0.5 - T
		var zz0 := -d * 0.5 + T
		var zz1 := d * 0.5 - T
		var slab := {"cast": false, "radar": false}
		var th := 0.16
		if not stairs:
			box(floor_mat, 0.0, by - th, 0.0, x1 - x0, th, zz1 - zz0, slab)
			return
		# Trémie en fente au-dessus de la partie haute de la volée montante :
		# le palier du bas (z0) reste plein pour démarrer la volée suivante.
		var hx0 := clampf(sx - stair_w * 0.5 - 0.16, x0, x1)
		var hx1 := clampf(sx + stair_w * 0.5 + 0.16, x0, x1)
		var hz0 := clampf(z0 + run - 2.95, zz0, zz1)
		var hz1 := clampf(z0 + run, zz0, zz1)
		if hz0 > zz0 + 0.1:
			box(floor_mat, 0.0, by - th, (zz0 + hz0) * 0.5, x1 - x0, th, hz0 - zz0, slab)
		if zz1 > hz1 + 0.1:
			box(floor_mat, 0.0, by - th, (hz1 + zz1) * 0.5, x1 - x0, th, zz1 - hz1, slab)
		if hx0 > x0 + 0.1:
			box(floor_mat, (x0 + hx0) * 0.5, by - th, (hz0 + hz1) * 0.5, hx0 - x0, th, hz1 - hz0, slab)
		if x1 > hx1 + 0.1:
			box(floor_mat, (hx1 + x1) * 0.5, by - th, (hz0 + hz1) * 0.5, x1 - hx1, th, hz1 - hz0, slab)
		# Rebord de la trémie.
		box("woodDark", hx0 + 0.04, by, (hz0 + hz1) * 0.5, 0.08, 0.1, hz1 - hz0, {"collide": false, "cast": false, "radar": false})
		box("woodDark", hx1 - 0.04, by, (hz0 + hz1) * 0.5, 0.08, 0.1, hz1 - hz0, {"collide": false, "cast": false, "radar": false})
		box("woodDark", (hx0 + hx1) * 0.5, by, hz0 + 0.04, hx1 - hx0, 0.1, 0.08, {"collide": false, "cast": false, "radar": false})
	func _stairs(fh: float, f: int, by: float, sx: float, stair_w: float, z0: float, run: float,
			steps: int, mat: String) -> void:
		var base := float(f - 1) * fh
		var rise := fh / float(steps)
		var step_run := run / float(steps)
		# Marches visibles (1 boîte par marche, contremarche intégrée).
		for i in range(steps):
			var y := base + float(i) * rise
			var z := z0 + (float(i) + 0.5) * step_run
			box(mat, sx, y, z, stair_w, rise, step_run + 0.03, {"collide": false, "cast": false, "radar": false})
			box("woodDark" if mat != "metal" else "metalDark", sx, y + rise - 0.025, z + step_run * 0.5 - 0.02,
				stair_w, 0.03, 0.06, {"collide": false, "cast": false, "radar": false})
		var ang := atan2(fh, run)
		var length := sqrt(run * run + fh * fh)
		var side_mat := "woodDark" if mat != "metal" else "metalDark"
		for side in [-1.0, 1.0]:
			var lx: float = sx + float(side) * (stair_w * 0.5 + 0.05)
			box(side_mat, lx, base + fh * 0.5 - 0.07, z0 + run * 0.5, 0.08, 0.3, length,
				{"pitch": -ang, "collide": false, "cast": false, "radar": false})
			box("metalDark", lx, base + fh * 0.5 + 0.88, z0 + run * 0.5, 0.05, 0.05, length,
				{"pitch": -ang, "collide": false, "cast": false, "radar": false})
			for k in [0.05, 0.5, 0.95]:
				box("metalDark", lx, base + fh * float(k), z0 + run * float(k), 0.05, 0.94, 0.05,
					{"collide": false, "cast": false, "radar": false})
		# Collision lisse (rampe invisible) affleurant exactement les deux planchers.
		var bottom_top := 0.07 if f == 1 else base
		var mid_surface := (bottom_top + by) * 0.5
		var th := 0.2
		var cos_a := cos(ang)
		col_box(sx, mid_surface - (th * 0.5) * cos_a - th * 0.5, z0 + run * 0.5, stair_w + 0.14, th, length,
			{"pitch": -ang, "surface": "concrete"})
	func _furnish_floor(bd: Dictionary, f: int, by: float, w: float, d: float, _fh: float,
			z_part: float, part_open_x: float, sx: float, stair_w: float, z0: float, run: float,
			theme: String, arch: String, rng: RandomNumberGenerator) -> void:
		var T := Sable2Generator.WALL_T
		var fy := by + (0.07 if f == 0 else 0.0)
		var occ: Array = []
		if arch != "hangar":
			occ.append([sx - stair_w * 0.5 - 0.45, z0 - 0.4, sx + stair_w * 0.5 + 0.45, z0 + run + 0.7])
		occ.append([-1.25, d * 0.5 - 2.3, 1.25, d * 0.5 + 0.2])
		if z_part != 0.0:
			occ.append([part_open_x - 1.2, z_part - 1.25, part_open_x + 1.2, z_part + 1.25])
		var fr_z0 := (z_part + T * 0.5 + 0.3) if z_part != 0.0 else (-d * 0.5 + T + 0.45)
		var fr_z1 := d * 0.5 - T - 0.35
		var bk_z0 := -d * 0.5 + T + 0.35
		var bk_z1 := (z_part - T * 0.5 - 0.3) if z_part != 0.0 else fr_z1
		# Tableau mural face à l'entrée.
		if arch != "hangar":
			var px_w := -w * 0.22
			box("woodDark", px_w, fy + 1.5, d * 0.5 - T - 0.04, 1.0, 0.72, 0.04, {"collide": false, "cast": false, "radar": false})
			box("paintCream" if f % 2 == 0 else "rugBlue", px_w, fy + 1.56, d * 0.5 - T - 0.07, 0.84, 0.58, 0.02, {"collide": false, "cast": false, "radar": false})
		if arch == "hangar":
			_piece("rack", -w * 0.12, -d * 0.32, 0.0, fy, occ)
			_piece("rack", w * 0.18, -d * 0.32, PI, fy, occ)
			_piece("crate_stack", -w * 0.24, d * 0.18, 0.0, fy, occ)
			_piece("barrel", w * 0.36, d * 0.22, 0.0, fy, occ)
			_piece("workbench", w * 0.28, d * 0.02, -PI * 0.5, fy, occ)
		elif f > 0:
			if arch in ["residence", "villa", "cabin"] or theme in ["residential", "village", "hotel", "oldtown"]:
				_piece("bed", -w * 0.15, fr_z1 - 1.35, 0.0, fy, occ)
				_piece("wardrobe", w * 0.33, fr_z1 - 0.45, PI, fy, occ)
				_piece("rug", 0.0, fr_z0 + 2.1, 0.0, fy, occ)
				_piece("table", -w * 0.22, bk_z0 + 1.25, 0.0, fy, occ)
				_piece("chair", -w * 0.22 + 1.05, bk_z0 + 1.25, -PI * 0.5, fy, occ)
				_piece("plant_big", w * 0.36, fr_z0 + 0.5, 0.0, fy, occ)
			else:
				_piece("desk", -w * 0.16, fr_z0 + 1.55, 0.0, fy, occ)
				_piece("chair", -w * 0.16, fr_z0 + 2.4, PI, fy, occ)
				_piece("bookshelf", w * 0.3, fr_z1 - 0.42, PI, fy, occ)
				_piece("rack", w * 0.32, bk_z0 + 0.45, 0.0, fy, occ)
				_piece("crate_stack", -w * 0.34, bk_z0 + 1.5, 0.0, fy, occ)
		else:
			match arch:
				"shop", "market":
					_piece("counter", 0.0, d * 0.18, PI, fy, occ)
					_piece("rack", -w * 0.33, bk_z1 - 0.35, 0.0, fy, occ)
					_piece("rack", -w * 0.05, bk_z1 - 0.35, 0.0, fy, occ)
					_piece("fridge", w * 0.36, bk_z1 - 0.5, PI, fy, occ)
					_piece("crate_stack", -w * 0.32, fr_z0 + 0.75, 0.0, fy, occ)
					_piece("chair", w * 0.22, d * 0.18 + 0.95, 0.0, fy, occ)
					_piece("plant_big", w * 0.38, fr_z1 - 0.5, 0.0, fy, occ)
				"tower", "office", "tech":
					_piece("counter", -w * 0.12, d * 0.24, PI, fy, occ)
					_piece("sofa", w * 0.28, fr_z0 + 2.2, -PI * 0.5, fy, occ)
					_piece("table", w * 0.26, fr_z1 - 1.3, 0.0, fy, occ)
					_piece("plant_big", -w * 0.38, fr_z1 - 0.5, 0.0, fy, occ)
					_piece("bookshelf", -w * 0.34, bk_z1 - 0.35, 0.0, fy, occ)
					box("metalDark", part_open_x + 2.2, fy, z_part - 0.35, 1.8, 2.3, 0.4, {"radar": false, "cast": false})
					box("metal", part_open_x + 2.2, fy + 0.02, z_part - 0.16, 1.6, 2.2, 0.06, {"collide": false, "cast": false, "radar": false})
				_:
					_piece("sofa", -w * 0.2, fr_z0 + 1.35, 0.0, fy, occ)
					_piece("rug", 0.0, fr_z0 + 2.95, 0.0, fy, occ)
					_piece("table", w * 0.16, fr_z0 + 2.95, 0.0, fy, occ)
					_piece("chair", w * 0.16 - 1.1, fr_z0 + 2.95, PI * 0.5, fy, occ)
					_piece("tv", w * 0.38, fr_z0 + 0.5, -PI * 0.5, fy, occ)
					_piece("fridge", w * 0.36, bk_z1 - 0.5, PI, fy, occ)
					_piece("counter", 0.0, bk_z1 - 0.65, 0.0, fy, occ)
					_piece("wardrobe", w * 0.38, fr_z1 - 0.35, PI, fy, occ)
					_piece("plant_big", -w * 0.38, fr_z1 - 0.5, 0.0, fy, occ)


	func _pbox(mat: String, px: float, py: float, pz: float, w: float, h: float, d: float,
			collide: bool, extra: Dictionary = {}) -> void:
		var c: Vector3 = _piece_origin + _piece_basis * Vector3(px, 0.0, pz)
		var opts := {"yaw": _piece_yaw, "collide": collide, "cast": false, "radar": collide}
		for k in extra:
			opts[k] = extra[k]
		box(mat, c.x, _piece_fy + py, c.z, w, h, d, opts)


	func _pcol(w: float, h: float, d: float = -1.0) -> void:
		var dd := d if d > 0.0 else w
		var c: Vector3 = _piece_origin
		col_box(c.x, _piece_fy, c.z, w, h, dd, {"yaw": _piece_yaw, "surface": "wood"})


	## Pièce de mobilier procédurale (boîtes texturées, ~50–150 triangles) placée
	## sur une emprise vérifiée (pas de chevauchement avec escalier/portes/murs).
	func _piece(kind: String, lx: float, lz: float, yaw: float, fy: float, occ: Array) -> bool:
		var dims := {
			"bed": Vector2(1.65, 2.25), "bunk": Vector2(1.4, 2.15), "sofa": Vector2(2.2, 1.0),
			"table": Vector2(1.85, 1.05), "desk": Vector2(1.75, 0.8), "chair": Vector2(0.58, 0.58),
			"wardrobe": Vector2(1.35, 0.65), "bookshelf": Vector2(1.05, 0.4), "rack": Vector2(1.75, 0.55),
			"fridge": Vector2(0.82, 0.78), "counter": Vector2(2.65, 0.8), "tv": Vector2(1.65, 0.45),
			"plant_big": Vector2(0.72, 0.72), "barrel": Vector2(0.95, 0.95), "crate_stack": Vector2(2.2, 1.15),
			"workbench": Vector2(2.1, 0.8), "rug": Vector2(2.5, 1.7),
		}
		var dm: Vector2 = dims.get(kind, Vector2(1.0, 1.0))
		var q := int(round(yaw / (PI * 0.5)))
		var hx := dm.x * 0.5
		var hz := dm.y * 0.5
		if absi(q) % 2 == 1:
			var tmp := hx
			hx = hz
			hz = tmp
		var rect := [lx - hx, lz - hz, lx + hx, lz + hz]
		var blocked := false
		for o in occ:
			if float(rect[0]) < float(o[2]) and float(rect[2]) > float(o[0]) and float(rect[1]) < float(o[3]) and float(rect[3]) > float(o[1]):
				blocked = true
				break
		if blocked and kind != "rug" and kind != "rug_small":
			return false
		if kind != "rug":
			occ.append(rect)
		_piece_basis = Basis(Vector3.UP, yaw)
		_piece_yaw = yaw
		_piece_origin = Vector3(lx, 0.0, lz)
		_piece_fy = fy
		match kind:
			"bed":
				_pbox("woodDark", 0, 0, 0, 1.55, 0.32, 2.05, false)
				_pbox("clothCream", 0, 0.32, 0.02, 1.42, 0.22, 1.92, false)
				_pbox(["clothBlue", "clothRed", "clothGreen"][int(absf(lx * 3.0 + lz * 5.0)) % 3], 0, 0.5, 0.36, 1.44, 0.07, 1.15, false)
				_pbox("clothCream", -0.34, 0.54, -0.72, 0.52, 0.12, 0.36, false)
				_pbox("clothCream", 0.34, 0.54, -0.72, 0.52, 0.12, 0.36, false)
				_pbox("woodDark", 0, 0.1, -1.06, 1.6, 0.9, 0.09, false)
				_pcol(1.5, 0.5, 2.0)
			"bunk":
				for sx in [-0.62, 0.62]:
					for sz in [-0.98, 0.98]:
						_pbox("metalDark", sx, 0, sz, 0.07, 2.0, 0.07, false)
				_pbox("clothCream", 0, 0.45, 0, 1.2, 0.18, 1.95, false)
				_pbox("clothBlue", 0, 0.63, 0.3, 1.2, 0.06, 1.05, false)
				_pbox("clothCream", 0, 1.4, 0, 1.2, 0.18, 1.95, false)
				_pbox("clothGreen", 0, 1.58, 0.3, 1.2, 0.06, 1.05, false)
				_pbox("metalDark", 0, 0.92, 0.98, 1.3, 0.06, 0.06, false)
				_pcol(1.3, 0.6, 2.0)
			"sofa":
				_pbox("clothBlue", 0, 0.08, 0, 2.1, 0.36, 0.9, false)
				_pbox("clothCream", -0.5, 0.44, 0.06, 0.95, 0.16, 0.68, false)
				_pbox("clothCream", 0.5, 0.44, 0.06, 0.95, 0.16, 0.68, false)
				_pbox("clothBlue", 0, 0.44, -0.36, 2.1, 0.58, 0.2, false)
				_pbox("clothBlue", -0.96, 0.3, 0, 0.2, 0.48, 0.9, false)
				_pbox("clothBlue", 0.96, 0.3, 0, 0.2, 0.48, 0.9, false)
				_pcol(2.05, 0.55, 0.9)
			"table":
				_pbox("woodLight", 0, 0.72, 0, 1.72, 0.07, 0.95, false)
				for sx in [-0.72, 0.72]:
					for sz in [-0.34, 0.34]:
						_pbox("woodDark", sx, 0, sz, 0.09, 0.72, 0.09, false)
				_pcol(1.6, 0.72, 0.85)
			"desk":
				_pbox("woodDark", 0, 0.74, 0, 1.65, 0.06, 0.72, false)
				_pbox("woodLight", -0.56, 0, 0, 0.42, 0.74, 0.66, false)
				_pbox("woodLight", 0.56, 0, 0, 0.42, 0.74, 0.66, false)
				_pbox("black", 0, 0.82, -0.16, 0.52, 0.36, 0.06, false)
				_pbox("shopScreen", 0, 0.84, -0.12, 0.44, 0.27, 0.02, false)
				_pbox("metalDark", 0, 0.78, 0.14, 0.44, 0.03, 0.16, false)
				_pcol(1.6, 0.74, 0.7)
			"chair":
				_pbox("woodDark", 0, 0.43, 0, 0.46, 0.06, 0.46, false)
				_pbox("woodDark", 0, 0.49, -0.21, 0.46, 0.5, 0.06, false)
				_pbox("woodDark", -0.2, 0, 0, 0.05, 0.43, 0.44, false)
				_pbox("woodDark", 0.2, 0, 0, 0.05, 0.43, 0.44, false)
			"wardrobe":
				_pbox("woodDark", 0, 0, 0, 1.25, 2.0, 0.55, false)
				_pbox("woodLight", -0.31, 0.06, 0.29, 0.58, 1.86, 0.03, false)
				_pbox("woodLight", 0.31, 0.06, 0.29, 0.58, 1.86, 0.03, false)
				_pbox("metalDark", -0.06, 0.98, 0.32, 0.05, 0.24, 0.03, false)
				_pbox("metalDark", 0.06, 0.98, 0.32, 0.05, 0.24, 0.03, false)
				_pcol(1.25, 2.0, 0.55)
			"bookshelf":
				_pbox("woodDark", 0, 0, -0.16, 1.0, 2.0, 0.04, false)
				_pbox("woodDark", -0.49, 0, 0, 0.05, 2.0, 0.34, false)
				_pbox("woodDark", 0.49, 0, 0, 0.05, 2.0, 0.34, false)
				for y in [0.4, 0.85, 1.3, 1.72, 1.97]:
					_pbox("woodLight", 0, y, 0, 0.96, 0.05, 0.34, false)
				_pbox("rugRed", -0.28, 0.92, 0, 0.16, 0.36, 0.24, false)
				_pbox("rugBlue", -0.05, 0.92, 0, 0.14, 0.34, 0.24, false)
				_pbox("paintYellow", 0.2, 1.37, 0, 0.16, 0.34, 0.24, false)
				_pcol(1.0, 2.0, 0.35)
			"rack":
				for sx in [-0.82, 0.82]:
					for sz in [-0.22, 0.22]:
						_pbox("metalDark", sx, 0, sz, 0.06, 2.0, 0.06, false)
				for y in [0.42, 0.92, 1.42, 1.93]:
					_pbox("metal", 0, y, 0, 1.7, 0.05, 0.5, false)
				_pbox("crate", -0.45, 0.47, 0, 0.55, 0.42, 0.42, false)
				_pbox("crateDark", 0.3, 0.47, 0, 0.62, 0.4, 0.44, false)
				_pbox("crate", 0.1, 0.97, 0, 0.6, 0.44, 0.42, false)
				_pcol(1.7, 2.0, 0.5)
			"fridge":
				_pbox("metalWhite", 0, 0, 0, 0.75, 1.85, 0.7, false)
				_pbox("metalDark", 0, 1.04, 0.355, 0.7, 0.035, 0.02, false)
				_pbox("metalDark", 0.27, 1.12, 0.38, 0.04, 0.5, 0.05, false)
				_pcol(0.75, 1.85, 0.7)
			"counter":
				_pbox("woodDark", 0, 0, 0, 2.5, 0.92, 0.7, false)
				_pbox("metalOlive", 0, 0.14, 0.36, 2.3, 0.64, 0.05, false)
				_pbox("woodOak", 0, 0.92, 0, 2.7, 0.08, 0.85, false)
				_pbox("metalDark", -1.22, 0, 0.36, 0.1, 0.92, 0.1, false)
				_pbox("metalDark", 1.22, 0, 0.36, 0.1, 0.92, 0.1, false)
				_pbox("metalDark", 0.6, 1.0, -0.05, 0.38, 0.3, 0.3, false)
				_pbox("shopScreen", 0.6, 1.3, -0.05, 0.3, 0.03, 0.22, false)
				_pbox("metalDark", -0.6, 1.0, 0, 0.5, 0.22, 0.36, false)
				_pcol(2.5, 0.92, 0.7)
			"tv":
				_pbox("woodDark", 0, 0, 0, 1.6, 0.5, 0.4, false)
				_pbox("black", 0, 0.52, 0, 1.5, 0.86, 0.08, false)
				_pbox("rugBlue", 0, 0.56, 0.045, 1.32, 0.64, 0.02, false)
				_pcol(1.6, 0.55, 0.4)
			"plant_big":
				_pbox("terracotta", 0, 0, 0, 0.5, 0.46, 0.5, false)
				_pbox("woodDark", 0, 0.46, 0, 0.1, 0.5, 0.1, false)
				_pbox("foliage", 0, 0.86, 0, 0.72, 0.42, 0.72, false)
				_pbox("foliageDark", 0.06, 1.16, -0.04, 0.5, 0.32, 0.5, false)
			"barrel":
				var c2: Vector3 = _piece_origin
				cyl("barrelGreen", c2.x, fy, c2.z, 0.42, 1.12, {"collide": true, "cast": false, "radar": true})
			"crate_stack":
				_pbox("crate", -0.52, 0, 0.06, 0.95, 0.95, 0.95, false)
				_pbox("crateDark", 0.5, 0, 0.0, 0.95, 0.95, 0.95, false)
				_pbox("crateDark", -0.08, 0.95, 0.0, 0.82, 0.72, 0.82, false)
				_pcol(2.05, 1.1, 1.0)
			"workbench":
				_pbox("metalDark", 0, 0, 0, 1.95, 0.86, 0.7, false)
				_pbox("metal", 0, 0.86, 0, 2.05, 0.07, 0.78, false)
				_pbox("metalOlive", -0.5, 0.93, 0, 0.5, 0.3, 0.36, false)
				_pbox("metalRust", 0.35, 0.93, 0, 0.62, 0.24, 0.4, false)
				_pcol(1.95, 0.86, 0.7)
			"rug":
				var rm := ["rugRed", "rugBlue", "rugGold", "clothCream"][int(absf(lx * 3.0 + lz * 7.0)) % 4] as String
				_pbox(rm, 0, 0.012, 0, 2.4, 0.02, 1.6, false, {"radar": false, "cast": false})
		_piece_basis = Basis.IDENTITY
		return true
	func _model(_tag: String, path: String, lx: float, lz: float, lyaw: float, target: float,
			collide: bool, occ: Array, out_list: Array, mode: String = "height", extra: float = 0.0) -> void:
		var info: Dictionary = ChunkBuilder._model_parts(path)
		if not bool(info.get("ok", false)):
			return
		var raw: AABB = info["raw"]
		var s := 1.0
		if mode == "width_x" and extra > 0.0:
			s = extra / maxf(0.01, raw.size.x)
		else:
			s = target / maxf(0.01, raw.size.y)
		var size := raw.size * s
		# Emprise orientée (approx : rotation par 90°).
		var q := int(round(lyaw / (PI * 0.5)))
		var hx := size.x * 0.5
		var hz := size.z * 0.5
		if absi(q) % 2 == 1:
			var tmp := hx
			hx = hz
			hz = tmp
		var rect := [lx - hx - 0.08, lz - hz - 0.08, lx + hx + 0.08, lz + hz + 0.08]
		for o in occ:
			if float(rect[0]) < float(o[2]) and float(rect[2]) > float(o[0]) and float(rect[1]) < float(o[3]) and float(rect[3]) > float(o[1]):
				return
		occ.append(rect)
		var opts := {"yaw": 0.0, "collider": collide, "surface": "wood", "col_scale": 0.82,
			"cast_shadow": true, "radar": collide}
		if mode == "height":
			opts["height"] = target
		elif mode == "width_x":
			opts["width_x"] = extra if extra > 0.0 else target
		out_list.append([path, lx, lz, lyaw, opts])


	func _prism_tri(raw: Array, base: Transform3D, rot: Basis, tile: float, p0: Vector3, p1: Vector3, p2: Vector3,
			hint: Vector3) -> void:
		var nl := (p1 - p0).cross(p2 - p0)
		if nl.length_squared() < 1e-8:
			return
		if nl.dot(hint) < 0.0:
			var tmp := p1
			p1 = p2
			p2 = tmp
			nl = -nl
		var nw := (rot * nl.normalized()).normalized()
		raw.append([base * p0, base * p1, base * p2, nw,
			Vector2(p0.z / tile, p0.y / tile), Vector2(p1.z / tile, p1.y / tile), Vector2(p2.z / tile, p2.y / tile)])


	func _prism_gable(lx: float, by: float, half_d: float, rise: float, thickness: float, mat_key: String) -> void:
		var cast := Sable2Generator.casts_shadow(mat_key)
		var mat_res := Sable2Generator.material_for(mat_key)
		var gkey := "%d|%d" % [mat_res.get_instance_id(), 1 if cast else 0]
		if not groups.has(gkey):
			groups[gkey] = {"mat": mat_res, "mat_key": mat_key, "cast": cast, "boxes": [], "cyls": [], "raw": []}
		if not groups[gkey].has("raw"):
			groups[gkey]["raw"] = []
		var raw: Array = groups[gkey]["raw"]
		var tile := Sable2Generator.mat_tile(mat_key)
		var base := cur_xf
		var rot := base.basis.orthonormalized()
		var t := thickness * 0.5
		var xl := lx - t
		var xr := lx + t
		var Al := Vector3(xl, by, -half_d)
		var Bl := Vector3(xl, by, half_d)
		var Cl := Vector3(xl, by + rise, 0.0)
		var Ar := Vector3(xr, by, -half_d)
		var Br := Vector3(xr, by, half_d)
		var Cr := Vector3(xr, by + rise, 0.0)
		_prism_tri(raw, base, rot, tile, Al, Bl, Cl, Vector3(-1, 0, 0))
		_prism_tri(raw, base, rot, tile, Ar, Br, Cr, Vector3(1, 0, 0))
		_prism_tri(raw, base, rot, tile, Bl, Br, Cr, Vector3(0, 0.5, 1))
		_prism_tri(raw, base, rot, tile, Br, Cr, Cl, Vector3(0, 0.5, 1))
		_prism_tri(raw, base, rot, tile, Al, Ar, Cr, Vector3(0, 0.5, -1))
		_prism_tri(raw, base, rot, tile, Ar, Cl, Cr, Vector3(0, 0.5, -1))


	func _gable_roof(w: float, d: float, top_h: float, rise: float, mat: String, metal: bool) -> void:
		var ov := 0.55
		var half_span := d * 0.5 + ov
		var slope_len := sqrt(half_span * half_span + rise * rise)
		var pitch := atan2(rise, half_span)
		var rid_mat := "metalDark" if metal else "terracottaDark"
		for sgn in [1.0, -1.0]:
			var sf: float = float(sgn)
			box(mat, 0.0, top_h + rise * 0.5 - 0.11, sf * half_span * 0.5, w + ov * 2.0, 0.22, slope_len + 0.1,
				{"pitch": sf * pitch, "collide": true, "radar": false})
			box("woodDark" if not metal else "metalDark", 0.0, top_h - 0.08, sf * (half_span - 0.1), w + ov * 2.0, 0.13, 0.14,
				{"collide": false, "cast": false, "radar": false})
		# Faîtage + bardage de rive.
		box(rid_mat, 0.0, top_h + rise - 0.06, 0.0, w + ov * 2.0 + 0.06, 0.14, 0.36, {"collide": false, "radar": false})
		var wall_k := str(cur_bd.get("wall", "wallPlaster"))
		for sgn in [-1.0, 1.0]:
			_prism_gable(float(sgn) * (w * 0.5 - 0.15), top_h, d * 0.5 - 0.16, rise - 0.06, 0.3, wall_k)
		# Cheminée.
		var cx := float(cur_bd.get("index", 0) % 3 - 1) * w * 0.22
		box("wallStone", cx, top_h + 0.4, d * 0.16, 0.7, 1.8, 0.7, {"collide": false, "radar": false})
		box("terracottaDark", cx, top_h + 2.2, d * 0.16, 0.85, 0.16, 0.85, {"collide": false, "radar": false})
	func _flat_roof(bd: Dictionary, w: float, d: float, top_h: float, roof_y: float,
			rng: RandomNumberGenerator, arch: String, theme: String) -> void:
		var wall_k := str(bd.get("wall", "wallPlaster"))
		box("roof", 0.0, top_h, 0.0, w + 0.5, 0.3, d + 0.5, {"radar": false})
		var pw := 0.32
		var ph := 0.46
		for sz in [-1.0, 1.0]:
			var z := float(sz) * (d * 0.5 + 0.09)
			box(wall_k, 0.0, roof_y, z, w + 0.5, ph, pw, {"radar": false})
			box("trim", 0.0, roof_y + ph, z, w + 0.62, 0.09, pw + 0.12, {"collide": false, "cast": false, "radar": false})
		for sx2 in [-1.0, 1.0]:
			var x := float(sx2) * (w * 0.5 + 0.09)
			box(wall_k, x, roof_y, 0.0, pw, ph, d + 0.5, {"radar": false})
			box("trim", x, roof_y + ph, 0.0, pw + 0.12, 0.09, d + 0.62, {"collide": false, "cast": false, "radar": false})
		# Édicule d'accès + porte.
		var bulk_x := w * 0.24 * (1.0 if int(bd["index"]) % 2 == 0 else -1.0)
		var bulk_z := -d * 0.22
		box(wall_k, bulk_x, roof_y, bulk_z, 2.6, 2.3, 2.4, {"radar": false})
		box("roof", bulk_x, roof_y + 2.3, bulk_z, 3.0, 0.16, 2.8, {"radar": false, "cast": false})
		box("door", bulk_x, roof_y, bulk_z + 1.24, 1.0, 1.95, 0.08, {"collide": false, "cast": false, "radar": false})
		# Château d'eau surélevé.
		var vis := {"collide": false, "cast": false, "radar": false}
		if arch in ["tower", "manor", "office"]:
			var wx := -w * 0.28
			var wz := d * 0.2
			for lx in [-0.7, 0.7]:
				for lz in [-0.7, 0.7]:
					box("metalDark", wx + lx, roof_y, wz + lz, 0.09, 0.9, 0.09, vis)
			cyl("metalRust" if arch != "tower" and arch != "office" else "metalWhite", wx, roof_y + 0.9, wz, 0.85, 1.35, {"collide": true, "radar": false})
			cyl("metalDark", wx, roof_y + 2.25, wz, 0.9, 0.1, vis)
			cyl("metalDark", wx, roof_y + 2.35, wz, 0.62, 0.32, vis)
		# Climatiseurs / ventilation.
		for i in range(2):
			var ax := rng.randf_range(-w * 0.32, w * 0.32)
			var az := rng.randf_range(-d * 0.32, d * 0.08)
			if absf(ax - bulk_x) < 2.4 and absf(az - bulk_z) < 2.2:
				ax += 3.0 * (1.0 if ax >= bulk_x else -1.0)
			box("metal", ax, roof_y, az, 1.35, 0.78, 0.95, {"radar": false})
			box("metalDark", ax, roof_y + 0.78, az, 1.44, 0.07, 1.04, vis)
			cyl("metalDark", ax - 0.25, roof_y + 0.84, az, 0.28, 0.06, vis)
			cyl("metalDark", ax + 0.32, roof_y + 0.84, az, 0.22, 0.06, vis)
		# Conduit + antenne + panneau solaire + caisses.
		var vx := rng.randf_range(-w * 0.36, w * 0.36)
		var vz := rng.randf_range(-d * 0.34, d * 0.34)
		cyl("metalDark", vx, roof_y, vz, 0.13, 0.62, vis)
		box("metalDark", w * 0.34, roof_y, -d * 0.32, 0.08, 4.2, 0.08, vis)
		box("metalDark", w * 0.34, roof_y + 3.2, -d * 0.32, 1.2, 0.06, 0.06, vis)
		box("metalDark", w * 0.34, roof_y + 2.6, -d * 0.32, 0.9, 0.06, 0.06, vis)
		box("ledRed", w * 0.34, roof_y + 4.2, -d * 0.32, 0.16, 0.16, 0.16, {"collide": false, "cast": false, "radar": false})
		if arch in ["tower", "office", "tech", "hotel"]:
			var px2 := -w * 0.1
			var pz2 := d * 0.3
			box("metalDark", px2, roof_y + 0.5, pz2, 2.4, 0.08, 1.6, {"pitch": 0.38, "collide": false, "cast": false, "radar": false})
			box("solar", px2, roof_y + 0.57, pz2, 2.2, 0.05, 1.45, {"pitch": 0.38, "collide": false, "cast": false, "radar": false})
		if int(bd["index"]) % 3 == 0:
			box("crate", -w * 0.4, roof_y, -d * 0.38, 0.9, 0.9, 0.9, {"cast": false, "radar": false})
			box("crateDark", -w * 0.4 + 0.1, roof_y + 0.9, -d * 0.38, 0.7, 0.55, 0.7, {"collide": false, "cast": false, "radar": false})
	func _facade_dressing(bd: Dictionary, w: float, d: float, top_h: float, fh: float, floors: int,
			_wall: String, arch: String, theme: String, gable: bool) -> void:
		var vis := {"collide": false, "cast": false, "radar": false}
		box("wallStone", 0.0, 0.0, d * 0.5 + 0.07, w + 0.2, 0.52, 0.1, vis)
		box("wallStone", 0.0, 0.0, -d * 0.5 - 0.07, w + 0.2, 0.52, 0.1, vis)
		box("wallStone", w * 0.5 + 0.07, 0.0, 0.0, 0.1, 0.52, d + 0.2, vis)
		box("wallStone", -w * 0.5 - 0.07, 0.0, 0.0, 0.1, 0.52, d + 0.2, vis)
		if not gable:
			for f in range(1, floors):
				var y := float(f) * fh - 0.12
				box("trim", 0.0, y, d * 0.5 + 0.08, w + 0.18, 0.17, 0.1, vis)
				box("trim", 0.0, y, -d * 0.5 - 0.08, w + 0.18, 0.17, 0.1, vis)
				box("trim", w * 0.5 + 0.08, y, 0.0, 0.1, 0.17, d + 0.18, vis)
				box("trim", -w * 0.5 - 0.08, y, 0.0, 0.1, 0.17, d + 0.18, vis)
			box("trim", 0.0, top_h - 0.26, d * 0.5 + 0.1, w + 0.3, 0.26, 0.14, vis)
			box("trim", 0.0, top_h - 0.26, -d * 0.5 - 0.1, w + 0.3, 0.26, 0.14, vis)
			box("trim", w * 0.5 + 0.1, top_h - 0.26, 0.0, 0.14, 0.26, d + 0.3, vis)
			box("trim", -w * 0.5 - 0.1, top_h - 0.26, 0.0, 0.14, 0.26, d + 0.3, vis)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				box("wallStone" if theme != "downtown" else "trim", float(sx) * (w * 0.5 + 0.03), 0.5,
					float(sz) * (d * 0.5 + 0.03), 0.34, minf(top_h - 0.5, 8.6), 0.34, vis)
		for sx in [-1.0, 1.0]:
			box("metalDark", float(sx) * (w * 0.5 + 0.07), 0.3, d * 0.5 - 0.42, 0.09, top_h - 0.4, 0.09, vis)
			box("metalDark", float(sx) * (w * 0.5 - 0.42), 0.3, -d * 0.5 - 0.07, 0.09, top_h - 0.3, 0.09, vis)
		for i in range(1):
			var ay := float(1 + i % maxi(1, floors - 1)) * fh + 0.35
			if ay < top_h - 0.8:
				box("metal", float(i * 2 - 1) * w * 0.24, ay, -d * 0.5 - 0.26, 1.0, 0.58, 0.36,
					{"collide": false, "radar": false})
		for sgn in [-1.0, 1.0]:
			box("lampWarm", float(sgn) * 2.4, 2.35, d * 0.5 + 0.16, 0.16, 0.26, 0.2, vis)


	func _shop_awning(w: float, d: float, door_w: float) -> void:
		var strips := int(maxf(4.0, door_w + 2.2) / 0.52)
		for i in range(strips):
			var bx := (float(i) - float(strips - 1) * 0.5) * 0.52
			box("awningRed" if i % 2 == 0 else "clothCream", bx, 2.72, d * 0.5 + 0.62, 0.52, 0.05, 1.5,
				{"pitch": -0.34, "collide": false, "cast": false, "radar": false})
		box("metalDark", 0.0, 2.56, d * 0.5 + 1.32, float(strips) * 0.52, 0.08, 0.08, {"collide": false, "cast": false, "radar": false})
		for sgn in [-1.0, 1.0]:
			box("metalDark", float(sgn) * (float(strips) * 0.26 - 0.1), 2.55, d * 0.5 + 0.7, 0.05, 0.05, 1.3, {"collide": false, "cast": false, "radar": false})


	func _flat_sign(bd: Dictionary, w: float, d: float, top_h: float) -> void:
		var txt := ""
		var arch := str(bd["archetype"])
		if arch == "shop":
			txt = "SHOP"
		elif arch == "office":
			txt = "OFFICES"
		elif arch == "tower":
			txt = "HOTEL" if str(mood.get("theme", "")) == "hotel" else "TOWER"
		if txt == "":
			return
		box("metalDark", 0.0, top_h - 0.95, d * 0.5 + 0.16, 2.4, 0.62, 0.08, {"collide": false, "cast": false, "radar": false})
		add_label(txt, 0.0, top_h - 0.63, d * 0.5 + 0.21, 0.0, 0.48, Color("#ffe9c4"))


	func _add_ladder_world(x: float, z: float, nx: float, nz: float, roof_y: float) -> void:
		# Échelle métallique hors fenêtres : montants, barreaux, ancrages, retour toit.
		var width := 0.78
		var rail := 0.055
		var vis_off := 0.42
		var rail_top := roof_y + 0.42 + 0.38
		var vx := x + nx * vis_off
		var vz := z + nz * vis_off
		var along_x := absf(nx) < 0.5
		var vis := {"world": true, "collide": false, "cast": false, "radar": false}
		for side in [-1.0, 1.0]:
			var sf: float = float(side)
			var ox: float = (sf * width * 0.5) if along_x else 0.0
			var oz: float = 0.0 if along_x else (sf * width * 0.5)
			box("metalDark", vx + ox, 0.0, vz + oz, rail, rail_top, rail, vis)
			# Retour au-dessus de l'acrotère (crochet vers le toit).
			box("metalDark", vx + ox - nx * 0.5, rail_top - 0.1, vz + oz - nz * 0.5,
				rail if along_x else 1.0, rail, 1.0 if along_x else rail, vis)
			box("metalDark", vx + ox - nx * 0.1, rail_top - 0.38, vz + oz - nz * 0.1, rail * 0.8, 0.38, rail * 0.8, vis)
			# Ancrages muraux tous les 1,5 m.
			var ay := 1.2
			while ay < rail_top - 0.5:
				box("metalDark", x - nx * 0.02 + ox, ay, z - nz * 0.02 + oz,
					rail * 1.6 if along_x else 0.5, 0.05, 0.5 if along_x else rail * 1.6, vis)
				ay += 1.5
		var ry := 0.24
		while ry < rail_top - 0.3:
			box("metal", vx, ry, vz, width if along_x else rail, 0.045, rail if along_x else width, vis)
			ry += 0.32
		var lx := x + nx * 0.75
		var lz := z + nz * 0.75
		ladders.append({
			"x": lx, "z": lz,
			"min_x": lx - 1.15, "max_x": lx + 1.15, "min_z": lz - 1.15, "max_z": lz + 1.15,
			"min_y": -0.8, "max_y": rail_top + 0.6,
			"base_y": 0.0, "roof_y": roof_y, "top_y": rail_top,
			"in_x": -nx, "in_z": -nz,
			"exit_x": x - nx * 1.15, "exit_z": z - nz * 1.15, "exit_y": roof_y + 0.05,
		})


	# --- landmark (oasis) +荒野 ---------------------------------------------
	func _build_landmark(info: Dictionary, _landmark: String) -> void:
		var c: Vector2 = info.get("center", Vector2.ZERO)
		var px := c.x
		var pz := c.y
		mood = {"theme": "oasis", "pid": "oasis", "px": px, "pz": pz, "radius": 64.0}
		occupied.clear()
		occupied.append([px, pz, 5.0])
		var prng := RandomNumberGenerator.new()
		prng.seed = int(cfg.get("seed", 20260226)) + 9101
		# Oasis : bassin, herbe, palmiers, roseaux, ruines, campement.
		box("groundGrass", px, 0.015, pz, 48.0, 0.02, 40.0, {"world": true, "collide": false, "cast": false, "radar": false})
		box("groundBeach", px, 0.02, pz, 30.0, 0.02, 24.0, {"world": true, "collide": false, "cast": false, "radar": false})
		cyl("paintBlue", px, 0.03, pz, 9.5, 0.02, {"world": true, "collide": false, "cast": false, "radar": false})
		cyl("water", px, 0.045, pz, 9.1, 0.02, {"world": true, "collide": false, "cast": false, "radar": false})
		for i in range(10):
			var ang := float(i) / 10.0 * TAU + 0.2
			if i == 0 or i == 5:
				continue
			box("wallSandstone", px + cos(ang) * 17.0, 0.0, pz + sin(ang) * 17.0, 1.8, 1.4 + float(i % 3) * 0.4, 5.4,
				{"world": true, "yaw": -ang + PI * 0.5})
		# Colonnes brisées + autel.
		for i in range(4):
			var ang2 := 0.8 + float(i) * 0.7
			cyl("wallSandstone", px + cos(ang2) * 12.0, 0.0, pz + sin(ang2) * 12.0, 0.55, 1.2 + float(i % 2) * 0.9, {"world": true, "collide": true})
		box("wallStone", px + 3.6, 0.0, pz - 3.6, 2.8, 1.0, 2.2, {"world": true, "yaw": 0.4})
		for i in range(6):
			var ang3 := prng.randf() * TAU
			var rr := prng.randf_range(11.0, 22.0)
			var x := px + cos(ang3) * rr
			var z := pz + sin(ang3) * rr
			if _spot_free(x, z, 2.0):
				_add_palm(x, z, 6.0 + prng.randf_range(0.0, 2.4))
				occupied.append([x, z, 1.6])
		for i in range(8):
			var ang4 := prng.randf() * TAU
			var rr2 := prng.randf_range(10.0, 24.0)
			var x2 := px + cos(ang4) * rr2
			var z2 := pz + sin(ang4) * rr2
			if _spot_free(x2, z2, 1.0):
				if i % 3 == 0:
					_add_cactus(x2, z2)
				elif i % 2 == 0:
					_add_bush(x2, z2)
				else:
					_add_grass(x2, z2)
				occupied.append([x2, z2, 0.8])
		_add_tent(px - 24.0, pz + 20.0, 0.4, 4.2, 3.0, 2.2)
		_add_tent(px - 20.0, pz + 31.0, 0.1, 4.2, 3.0, 2.2)
		_add_crate_stack(px - 28.0, pz + 26.0, "crate", 3)
		_add_barrel_decor(px - 22.0, pz + 25.0, "barrelBlue")
		# Coffre dans les ruines.
		cur_xf = Transform3D(Basis.IDENTITY, Vector3(px + 3.6, 0.0, pz - 3.6))
		add_loot_chest(0.0, 1.05, 0.0, 0.4)
		cur_xf = Transform3D.IDENTITY
		_add_streetlight(px + 18.0, pz + 10.0, PI)


	func _build_wilderness(_info: Dictionary) -> void:
		pass
	func _gy(x: float, z: float) -> float:
		return Sable2Generator.terrain_h(x, z)


	func _add_pole_wires(x: float, z: float, yaw: float, span: float, dz_axis: bool) -> void:
		var prev := cur_xf
		cur_xf = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, _gy(x, z), z))
		box("woodDark", 0.0, 0.0, 0.0, 0.18, 7.4, 0.18, {"collide": true, "radar": false})
		box("woodDark", 0.0, 6.6, 0.0, 1.9, 0.1, 0.1, {"collide": false, "radar": false})
		box("metalDark", -0.72, 6.42, 0.0, 0.05, 0.2, 0.05, {"collide": false, "radar": false})
		box("metalDark", 0.72, 6.42, 0.0, 0.05, 0.2, 0.05, {"collide": false, "radar": false})
		if dz_axis:
			box("metalDark", -0.72, 6.3, span * 0.5, 0.035, 0.035, span, {"collide": false, "radar": false, "cast": false})
			box("metalDark", 0.72, 6.3, span * 0.5, 0.035, 0.035, span, {"collide": false, "radar": false, "cast": false})
		else:
			box("metalDark", span * 0.5, 6.3, -0.72, span, 0.035, 0.035, {"collide": false, "radar": false, "cast": false})
			box("metalDark", span * 0.5, 6.3, 0.72, span, 0.035, 0.035, {"collide": false, "radar": false, "cast": false})
		cur_xf = prev


	func _scatter_wilderness(ccx: float, ccz: float) -> void:
		var prng := RandomNumberGenerator.new()
		prng.seed = int(cfg.get("seed", 20260226)) + cx * 977 + cz * 131 + 77
		occupied.clear()
		var road_xs: Array = []
		var road_zs: Array = []
		for c in Sable2Generator.ROAD_LINES:
			if absf(float(c) - ccx) < 97.0:
				road_zs.append(float(c))
			if absf(float(c) - ccz) < 97.0:
				road_xs.append(float(c))
		# Lampadaires + arbres le long des routes.
		for rz in road_zs:
			var k := -1
			var x := ccx - 84.0
			while x < ccx + 92.0:
				k += 1
				if _on_road(x, float(rz)):
					x += 22.0
					continue
				var side := 1.0 if k % 2 == 0 else -1.0
				if k % 3 != 1:
					_add_streetlight(x, float(rz) + side * 7.6, 0.0 if side > 0.0 else PI)
				else:
					_add_palm(x + 4.0, float(rz) - side * 7.6, 6.0 + prng.randf_range(0.0, 1.8), _gy(x + 4.0, float(rz) - side * 7.6) - 0.1)
				x += 27.0
		for rx in road_xs:
			var k2 := -1
			var z := ccz - 84.0
			while z < ccz + 92.0:
				k2 += 1
				if _on_road(float(rx), z):
					z += 22.0
					continue
				var side2 := 1.0 if k2 % 2 == 0 else -1.0
				if k2 % 3 != 1:
					_add_streetlight(float(rx) + side2 * 7.6, z, PI * 0.5 if side2 < 0.0 else -PI * 0.5)
				else:
					_add_palm(float(rx) - side2 * 7.6, z + 4.0, 6.0 + prng.randf_range(0.0, 1.8), _gy(float(rx) - side2 * 7.6, z + 4.0) - 0.1)
				z += 27.0
		# Poteaux électriques + câbles (tous les ~44 m, côté route).
		if not road_zs.is_empty():
			var rz3: float = float(road_zs[0])
			var px0 := ccx - 66.0
			while px0 < ccx + 86.0:
				_add_pole_wires(px0, rz3 + 11.8, 0.0, 44.0, true)
				px0 += 44.0
		if not road_xs.is_empty():
			var rx3: float = float(road_xs[0])
			var pz0 := ccz - 66.0
			while pz0 < ccz + 86.0:
				_add_pole_wires(rx3 - 11.8, pz0, PI * 0.5, 44.0, false)
				pz0 += 44.0
		# Vegetation premium sur tout le chunk (epouse le relief).
		var palms := 0
		var baobabs := 0
		for _t in range(160):
			var x2 := ccx + prng.randf_range(-93.0, 93.0)
			var z2 := ccz + prng.randf_range(-93.0, 93.0)
			if _on_road(x2, z2):
				continue
			var r := prng.randf()
			var gy2 := _gy(x2, z2)
			if r < 0.06 and palms < 8:
				_add_palm(x2, z2, 5.5 + prng.randf_range(0.0, 2.6), gy2)
				palms += 1
			elif r < 0.075 and baobabs < 2:
				add_scene_model(Sable2Generator.pm("baobab"), x2, z2, {"height": 6.5 + prng.randf_range(0.0, 1.8), "base_y": gy2,
					"yaw": prng.randf() * TAU, "collider": true, "surface": "wood", "col_scale": 0.3,
					"col_h": 3.0, "radar": false, "cast_shadow": false})
				baobabs += 1
			elif r < 0.175:
				_add_bush(x2, z2, gy2)
			elif r < 0.275:
				_add_cactus(x2, z2, gy2)
			elif r < 0.395:
				_add_grass(x2, z2, gy2)
		# Campement / ruine / checkpoint / hameau (posé sur le terrain, avec socle).
		var kind := (cx * 3 + cz * 5) % 4
		var bx := ccx + prng.randf_range(-40.0, 40.0)
		var bz := ccz + prng.randf_range(-40.0, 40.0)
		for _try in range(12):
			if not _on_road(bx, bz) and _spot_free(bx, bz, 7.0):
				break
			bx = ccx + prng.randf_range(-55.0, 55.0)
			bz = ccz + prng.randf_range(-55.0, 55.0)
		if _on_road(bx, bz):
			bx += 18.0
		var by := _gy(bx, bz)
		# Socle stabilisé sous le campement.
		box("concreteFlat", bx, by - 0.35, bz, 9.0, 0.45, 10.0, {"world": true, "collide": true, "cast": false, "radar": false})
		if kind == 0:
			_add_tent(bx, bz, prng.randf() * TAU, 4.2, 3.0, 2.2, by + 0.1)
			_add_tent(bx + 5.5, bz + 1.5, prng.randf() * TAU, 4.2, 3.0, 2.2, by + 0.1)
			_add_crate_stack(bx - 4.0, bz + 2.0, "crate", 3, by + 0.1)
			_add_barrel_decor(bx - 5.2, bz + 0.4, "barrelRed", by + 0.1)
			_add_sandbag_wall(bx, bz - 4.0, 0.2, 3.2, 2, by + 0.1)
			var prev := cur_xf
			cur_xf = Transform3D(Basis.IDENTITY, Vector3(bx - 4.0, by + 0.1, bz - 1.0))
			add_loot_chest(0.0, 0.0, 0.0, 0.3)
			cur_xf = prev
			add_scene_model(Sable2Generator.pm("campfire"), bx + 1.6, bz + 0.2, {"scale": 1.0, "base_y": _gy(bx + 1.6, bz + 0.2) + 0.05, "yaw": 0.4, "collide": false, "cast_shadow": false})
			add_scene_model(Sable2Generator.pm("workbench"), bx + 2.8, bz + 3.4, {"height": 1.95, "base_y": _gy(bx + 2.8, bz + 3.4) + 0.05, "yaw": 0.5, "collider": true, "surface": "wood", "col_scale": 0.75, "radar": false, "cast_shadow": false})
		elif kind == 1:
			cur_xf = Transform3D(Basis(Vector3.UP, prng.randf() * PI), Vector3(bx, by + 0.1, bz))
			box("wallStone", -3.0, 0.0, 0.0, 0.7, 2.8, 7.0)
			box("wallStone", 3.0, 0.0, 0.0, 0.7, 1.6, 7.0)
			box("wallStone", 0.0, 0.0, 3.5, 6.7, 2.2, 0.7)
			box("wallStone", 0.0, 0.0, -3.5, 3.4, 1.4, 0.7)
			cyl("wallStone", 1.8, 0.0, -2.2, 0.5, 2.6, {"collide": true})
			cur_xf = Transform3D.IDENTITY
			_add_bush(bx + 4.0, bz + 4.0, by)
			_add_palm(bx - 6.0, bz + 5.0, 7.0, by)
			occupied.append([bx, bz, 6.0])
			var prev2 := cur_xf
			cur_xf = Transform3D(Basis.IDENTITY, Vector3(bx + 1.2, by + 0.1, bz - 1.0))
			add_loot_chest(0.0, 0.0, 0.0, 0.2)
			cur_xf = prev2
		elif kind == 2:
			_add_sandbag_wall(bx, bz, 0.0, 4.4, 3, by + 0.1)
			_add_sandbag_wall(bx, bz + 3.0, 1.57, 3.0, 2, by + 0.1)
			var prev3 := cur_xf
			cur_xf = Transform3D(Basis(Vector3.UP, 0.2), Vector3(bx + 7.0, by + 0.1, bz - 2.0))
			box("metalGreen", 0.0, 0.0, 0.0, 2.4, 2.3, 2.2, {"collide": true, "radar": true})
			box("metalDark", 0.0, 2.3, 0.0, 2.5, 0.1, 2.3, {"collide": false, "radar": false})
			box("windowGlass", 0.0, 1.2, 1.12, 1.4, 0.7, 0.05, {"collide": false, "cast": false, "radar": false})
			cur_xf = prev3
			_add_tent(bx - 4.0, bz - 4.0, 0.3, 4.0, 2.8, 2.0, _gy(bx - 4.0, bz - 4.0) + 0.1)
			_add_barrel_decor(bx + 2.0, bz - 3.0, "barrelBlue", _gy(bx + 2.0, bz - 3.0) + 0.1)
			add_scene_model(Sable2Generator.pm("crate"), bx + 3.4, bz + 1.0, {"scale": 0.9, "base_y": _gy(bx + 3.4, bz + 1.0) + 0.05, "yaw": 0.4,
				"collider": true, "surface": "metal", "col_scale": 0.8, "radar": false, "cast_shadow": false})
			occupied.append([bx, bz, 6.0])
		else:
			_add_classic_building(bx, bz, prng.randf() * TAU, ["house", "house2", "house4"][(cx + cz + 3) % 3], 7.5, by + 0.1)
			occupied.append([bx, bz, 6.5])
			_add_palm(bx + 8.0, bz + 4.0, 7.0, _gy(bx + 8.0, bz + 4.0))
			_add_palm(bx - 7.0, bz + 6.0, 6.0, _gy(bx - 7.0, bz + 6.0))
			_add_crate_stack(bx + 6.0, bz - 4.0, "crateDark", 2, by + 0.1)
			cyl("wallStone", bx - 6.0, by + 0.1, bz - 5.0, 1.2, 0.9, {"world": true, "collide": true})
			cyl("water", bx - 6.0, by + 1.0, bz - 5.0, 0.95, 0.04, {"world": true, "collide": false, "cast": false})
		# Véhicule abandonné sur le bord de route (terrain plat).
		if not road_zs.is_empty():
			var rz4: float = float(road_zs[0])
			var vx4 := ccx + prng.randf_range(-20.0, 20.0)
			_add_vehicle_quat("van" if (cx + cz) % 2 == 0 else "taxi", vx4, rz4 + 10.2, 0.05, _gy(vx4, rz4 + 10.2))
		elif not road_xs.is_empty():
			var rx4: float = float(road_xs[0])
			var vz5 := ccz + prng.randf_range(-20.0, 20.0)
			_add_vehicle_quat("van", rx4 + 10.2, vz5, PI * 0.5, _gy(rx4 + 10.2, vz5))
		# Affleurement rocheux premium (1 chunk sur 3).
		if (cx * 7 + cz * 5) % 3 == 0:
			var clx := ccx + prng.randf_range(-60.0, 60.0)
			var clz := ccz + prng.randf_range(-60.0, 60.0)
			if not _on_road(clx, clz) and _spot_free(clx, clz, 7.5):
				var cly := _gy(clx, clz)
				if add_scene_model(Sable2Generator.pm("cliff"), clx, clz, {"height": 9.5, "base_y": cly - 0.6, "yaw": prng.randf() * TAU,
						"collider": true, "surface": "concrete", "col_scale": 0.72, "radar": false, "cast_shadow": true}):
					occupied.append([clx, clz, 7.0])


	func _xf_pack(xf: Transform3D) -> PackedFloat32Array:
		var b := xf.basis
		var o := xf.origin
		return PackedFloat32Array([
			b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z, b.z.x, b.z.y, b.z.z, o.x, o.y, o.z,
		])


	func _finish_mm(mmi: MultiMeshInstance3D, mm: MultiMesh, packed: PackedFloat32Array, count: int) -> void:
		# Les chunks sont en coordonnées monde (origine 0,0,0) : la boîte de
		# culling du MultiMesh doit couvrir le chunk autour de son centre, sinon
		# vitres/végétation/rochers disparaissent dès qu'on tourne ou avance.
		var wh := float(layout.get("world_half", Sable2Generator.WORLD_HALF))
		var cs := float(layout.get("chunk_size", Sable2Generator.CHUNK_SIZE))
		var cc := Sable2Generator.chunk_center(cx, cz, wh, cs)
		var box := AABB(Vector3(cc.x - 106.0, -14.0, cc.y - 106.0), Vector3(212.0, 150.0, 212.0))
		mm.visible_instance_count = count
		mm.custom_aabb = box
		mmi.custom_aabb = box
		mmi.multimesh = mm
		mmi.set_meta("mm_xf", packed)
		mmi.set_meta("mm_vis", count)


	func _commit_glass() -> void:
		if glass_count <= 0 or glass_mm_xf.is_empty():
			return
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		mm.mesh = bm
		mm.instance_count = glass_count
		var n := mini(glass_count, glass_mm_xf.size() / 12)
		for i in range(n):
			var k := i * 12
			var ba := Vector3(glass_mm_xf[k], glass_mm_xf[k + 1], glass_mm_xf[k + 2])
			var bb := Vector3(glass_mm_xf[k + 3], glass_mm_xf[k + 4], glass_mm_xf[k + 5])
			var bc := Vector3(glass_mm_xf[k + 6], glass_mm_xf[k + 7], glass_mm_xf[k + 8])
			mm.set_instance_transform(i, Transform3D(Basis(ba, bb, bc), Vector3(glass_mm_xf[k + 9], glass_mm_xf[k + 10], glass_mm_xf[k + 11])))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "WindowGlass"
		mmi.material_override = Sable2Generator.material_for("windowGlass")
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_finish_mm(mmi, mm, glass_mm_xf, n)
		glass_root.add_child(mmi)
		for e in glass:
			(e as Dictionary)["mm_path"] = "Glass/WindowGlass"


	func _chunk_tris_now() -> int:
		var acc := {"nodes": 1, "triangles": 0, "surfaces": 0}
		_accumulate_stats(chunk, false, acc)
		return int(acc["triangles"])


	func _add_ground_cover(ccx: float, ccz: float) -> void:
		# Herbe texturée (quads croisés alpha-scissor, 6 tris/instance) et vrais
		# buissons GLB en MultiMesh, dans la limite du budget triangles du chunk.
		const TRI_CAP := 117400
		var rng := RandomNumberGenerator.new()
		rng.seed = int(cfg.get("seed", 20260226)) + cx * 419 + cz * 733 + 19
		var gmesh := Sable2Generator.grass_mesh()
		if gmesh != null:
			var head := maxi(0, TRI_CAP - _chunk_tris_now())
			var gcount := mini(440, int(float(head) * 0.42 / 6.0))
			if gcount > 0:
				var grass := MultiMesh.new()
				grass.transform_format = MultiMesh.TRANSFORM_3D
				grass.mesh = gmesh
				grass.instance_count = gcount
				var gplaced := 0
				var g_fx := PackedFloat32Array()
				for i in range(gcount):
					var x := ccx + rng.randf_range(-95.0, 95.0)
					var z := ccz + rng.randf_range(-95.0, 95.0)
					if _on_road(x, z):
						continue
					var blocked := false
					for oc in occupied:
						var dx := x - float(oc[0])
						var dz := z - float(oc[1])
						if dx * dx + dz * dz < (float(oc[2]) + 0.3) * (float(oc[2]) + 0.3):
							blocked = true
							break
					if blocked:
						continue
					var gy := Sable2Generator.terrain_h(x, z)
					var sc := rng.randf_range(0.85, 1.75)
					var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.8, 1.3), sc))
					var gx_f := Transform3D(b, Vector3(x, gy, z))
					grass.set_instance_transform(gplaced, gx_f)
					g_fx.append_array(_xf_pack(gx_f))
					gplaced += 1
				if gplaced > 0:
					var gmi := MultiMeshInstance3D.new()
					gmi.name = "Grass"
					_finish_mm(gmi, grass, g_fx, gplaced)
					gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					static_root.add_child(gmi)
		var bmesh := Sable2Generator.bush_mesh()
		if bmesh != null:
			var head2 := maxi(0, TRI_CAP - _chunk_tris_now())
			var bcount := mini(8, int(float(head2) / 980.0))
			if bcount > 0:
				var scrub := MultiMesh.new()
				scrub.transform_format = MultiMesh.TRANSFORM_3D
				scrub.mesh = bmesh
				scrub.instance_count = bcount
				var splaced := 0
				var s_fx := PackedFloat32Array()
				for i in range(bcount):
					var x := ccx + rng.randf_range(-90.0, 90.0)
					var z := ccz + rng.randf_range(-90.0, 90.0)
					if _on_road(x, z):
						continue
					var blocked := false
					for oc in occupied:
						var dx := x - float(oc[0])
						var dz := z - float(oc[1])
						if dx * dx + dz * dz < (float(oc[2]) + 0.4) * (float(oc[2]) + 0.4):
							blocked = true
							break
					if blocked:
						continue
					var gy := Sable2Generator.terrain_h(x, z)
					var sc := rng.randf_range(0.45, 0.95)
					var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc))
					var sx_f := Transform3D(b, Vector3(x, gy, z))
					scrub.set_instance_transform(splaced, sx_f)
					s_fx.append_array(_xf_pack(sx_f))
					splaced += 1
				if splaced > 0:
					var smi := MultiMeshInstance3D.new()
					smi.name = "Scrub"
					_finish_mm(smi, scrub, s_fx, splaced)
					smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					static_root.add_child(smi)

	func _add_rocks(center_x: float, center_z: float, poi_radius: float, poi_x: float, poi_z: float) -> void:
		const TRI_CAP := 117400
		var rmesh := Sable2Generator.rock_mesh()
		if rmesh == null:
			return
		var count := mini(14, int(float(maxi(0, TRI_CAP - _chunk_tris_now())) / 230.0))
		if count <= 0:
			return
		var rng := RandomNumberGenerator.new()
		rng.seed = int(cfg.get("seed", 20260226)) + cx * 131 + cz * 977 + 5
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rmesh
		mm.instance_count = count
		var r_fx := PackedFloat32Array()
		for i in range(count):
			var px := center_x + rng.randf_range(-92.0, 92.0)
			var pz := center_z + rng.randf_range(-92.0, 92.0)
			if poi_radius > 0.0 and sqrt((px - poi_x) * (px - poi_x) + (pz - poi_z) * (pz - poi_z)) < poi_radius + 2.0:
				px += 40.0 * (1.0 if px >= poi_x else -1.0)
				pz += 12.0 * (1.0 if pz >= poi_z else -1.0)
				px = clampf(px, center_x - 96.0, center_x + 96.0)
				pz = clampf(pz, center_z - 96.0, center_z + 96.0)
			var sc := rng.randf_range(0.45, 1.35)
			var gy := Sable2Generator.terrain_h(px, pz)
			var basis := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sc * rng.randf_range(0.8, 1.5), sc * rng.randf_range(0.55, 0.95), sc * rng.randf_range(0.8, 1.4)))
			var rx_f := Transform3D(basis, Vector3(px, gy + sc * 0.16, pz))
			mm.set_instance_transform(i, rx_f)
			r_fx.append_array(_xf_pack(rx_f))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rocks"
		_finish_mm(mmi, mm, r_fx, count)
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		static_root.add_child(mmi)

	# --- fusion / collisions / lumières / navigation ------------------------
	func _commit_static() -> void:
		var ua := Sable2Generator.unit_box_arrays()
		var verts: PackedVector3Array = ua["verts"]
		var normals: PackedVector3Array = ua["normals"]
		var indices: PackedInt32Array = ua["indices"]
		var uc := Sable2Generator.unit_cyl_arrays()
		var cverts: PackedVector3Array = uc["verts"]
		var cnormals: PackedVector3Array = uc["normals"]
		var cuvs: PackedVector2Array = uc["uvs"]
		var cindices: PackedInt32Array = uc["indices"]
		var masters: Array = [ArrayMesh.new(), ArrayMesh.new()]  # [sans ombre, avec ombre]
		var keys: Array = groups.keys()
		keys.sort()
		for gk in keys:
			var grp: Dictionary = groups[gk]
			var boxes: Array = grp["boxes"]
			var cyls: Array = grp["cyls"]
			if boxes.is_empty() and cyls.is_empty():
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for item in boxes:
				var xf: Transform3D = item[0]
				var rot: Basis = item[1]
				var size: Vector3 = item[2]
				var tile: float = item[3]
				for ii in indices:
					var vi := int(ii)
					var n: Vector3 = normals[vi]
					var pt: Vector3 = verts[vi]
					var lm := Vector3(pt.x * size.x, pt.y * size.y, pt.z * size.z)
					var u := 0.0
					var v := 0.0
					if absf(n.y) > 0.5:
						u = lm.x
						v = lm.z
					elif absf(n.x) > 0.5:
						u = lm.z
						v = lm.y
					else:
						u = lm.x
						v = lm.y
					st.set_uv(Vector2(u / tile, v / tile))
					st.set_normal((rot * n).normalized())
					st.add_vertex(xf * pt)
			for item in cyls:
				var xf2: Transform3D = item[0]
				var rot2: Basis = item[1]
				var radius: float = item[2]
				var height: float = item[3]
				var tile2: float = item[4]
				var u_scale := TAU * radius / tile2
				var v_scale := height / tile2
				for ii in cindices:
					var vi2 := int(ii)
					var n2: Vector3 = cnormals[vi2]
					var pt2: Vector3 = cverts[vi2]
					var uv2 := cuvs[vi2]
					st.set_uv(Vector2(uv2.x * u_scale, uv2.y * v_scale))
					st.set_normal((rot2 * n2).normalized())
					st.add_vertex(xf2 * pt2)
			for tri in (grp.get("raw", []) as Array):
				st.set_normal(tri[3])
				st.set_uv(tri[4])
				st.add_vertex(tri[0])
				st.set_normal(tri[3])
				st.set_uv(tri[5])
				st.add_vertex(tri[1])
				st.set_normal(tri[3])
				st.set_uv(tri[6])
				st.add_vertex(tri[2])
			var tmp := st.commit()
			if tmp == null:
				continue
			var idx := 1 if bool(grp["cast"]) else 0
			var am := masters[idx] as ArrayMesh
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tmp.surface_get_arrays(0))
			am.surface_set_material(am.get_surface_count() - 1, grp["mat"] as Material)
		var names := ["StaticNoShadow", "StaticShadow"]
		for i in range(2):
			var am2 := masters[i] as ArrayMesh
			if am2.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.name = names[i]
			mi.mesh = am2
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			static_root.add_child(mi)


	func _commit_glb() -> void:
		var masters: Array = [ArrayMesh.new(), ArrayMesh.new()]
		var keys: Array = glb_groups.keys()
		keys.sort()
		for gk in keys:
			var grp: Dictionary = glb_groups[gk]
			var items: Array = grp["items"]
			if items.is_empty():
				continue
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for it in items:
				st.append_from(it[0] as Mesh, int(it[1]), it[2] as Transform3D)
			var tmp := st.commit()
			if tmp == null:
				continue
			var idx := 1 if bool(grp["cast"]) else 0
			var am := masters[idx] as ArrayMesh
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tmp.surface_get_arrays(0))
			am.surface_set_material(am.get_surface_count() - 1, grp["mat"] as Material)
		var names := ["GlbNoShadow", "GlbShadow"]
		for i in range(2):
			var am2 := masters[i] as ArrayMesh
			if am2.get_surface_count() == 0:
				continue
			var mi := MeshInstance3D.new()
			mi.name = names[i]
			mi.mesh = am2
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if i == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glb_root.add_child(mi)


	func _commit_collision() -> void:
		var order := ["concrete", "metal", "wood"]
		for surf in order:
			if not col_tris.has(surf):
				continue
			var tris := PackedVector3Array()
			for part in (col_tris[surf] as Array):
				tris.append_array(part as PackedVector3Array)
			if tris.size() < 3:
				continue
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = false
			shape.set_faces(tris)
			var cs := CollisionShape3D.new()
			cs.name = "Col_%s" % surf
			cs.shape = shape
			cs.set_meta("surface", surf)
			collision_body.add_child(cs)


	func _commit_lights() -> void:
		var sorted_lamps: Array = lamps.duplicate()
		sorted_lamps.sort_custom(func(a, b):
			if int(a[1]) == int(b[1]):
				return false
			return int(a[1]) > int(b[1]))
		var n := mini(sorted_lamps.size(), Sable2Generator.LIGHT_MAX)
		for i in range(n):
			var lp: Vector3 = sorted_lamps[i][0]
			var light := OmniLight3D.new()
			light.name = "Lamp_%d" % i
			light.position = lp
			light.light_color = Color("#ffe8bf")
			light.light_energy = 1.0
			light.omni_range = 8.5
			light.omni_attenuation = 1.1
			light.shadow_enabled = false
			lights_root.add_child(light)
			lamp_paths.append("Lights/" + str(light.name))


	func _build_nav(poi: Dictionary) -> void:
		var px := float(poi["x"])
		var pz := float(poi["z"])
		var radius := float(poi["radius"]) - 2.0
		var blds: Array = poi.get("buildings", [])
		var blocked: Array = []
		for b in blds:
			blocked.append([float(b["x"]), float(b["z"]), float(b["half"]) + 2.2])
		var nm := _make_grid_navmesh(px, pz, radius, blocked)
		if nm == null:
			return
		var region := NavigationRegion3D.new()
		region.name = "Nav"
		region.navigation_mesh = nm
		chunk.add_child(region)
		nav_polygons = nm.get_polygon_count()


	func _build_nav_disc(center: Variant, radius: float) -> void:
		var c: Vector2 = center if center is Vector2 else Vector2.ZERO
		var nm := _make_grid_navmesh(c.x, c.y, radius, [])
		if nm == null:
			return
		var region := NavigationRegion3D.new()
		region.name = "Nav"
		region.navigation_mesh = nm
		chunk.add_child(region)
		nav_polygons = nm.get_polygon_count()


	func _make_grid_navmesh(px: float, pz: float, radius: float, blocked: Array) -> NavigationMesh:
		var step := 8.0
		var n := 25
		var origin := Vector2(px - float(n) * step * 0.5, pz - float(n) * step * 0.5)
		var verts := PackedVector3Array()
		verts.resize((n + 1) * (n + 1))
		for gz in range(n + 1):
			for gx in range(n + 1):
				verts[gz * (n + 1) + gx] = Vector3(origin.x + float(gx) * step, 0.08, origin.y + float(gz) * step)
		var nm := NavigationMesh.new()
		nm.vertices = verts
		var walkable: Array = []
		walkable.resize(n * n)
		for gz in range(n):
			for gx in range(n):
				var cxm := origin.x + (float(gx) + 0.5) * step
				var czm := origin.y + (float(gz) + 0.5) * step
				var ok := sqrt((cxm - px) * (cxm - px) + (czm - pz) * (czm - pz)) <= radius
				if ok:
					for bk in blocked:
						if sqrt((cxm - float(bk[0])) * (cxm - float(bk[0])) + (czm - float(bk[1])) * (czm - float(bk[1]))) < float(bk[2]):
							ok = false
							break
				walkable[gz * n + gx] = ok
		var comp_of: Array = []
		comp_of.resize(n * n)
		for i in range(n * n):
			comp_of[i] = -1
		var best_comp := -1
		var best_size := 0
		var comp_id := 0
		for start in range(n * n):
			if not bool(walkable[start]) or int(comp_of[start]) != -1:
				continue
			var size := 0
			var q: Array = [start]
			comp_of[start] = comp_id
			var head := 0
			while head < q.size():
				var cur := int(q[head])
				head += 1
				size += 1
				var gx := cur % n
				var gz := int(floor(float(cur) / float(n)))
				for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
					var nx := gx + int(d[0])
					var nz := gz + int(d[1])
					if nx < 0 or nx >= n or nz < 0 or nz >= n:
						continue
					var ni := nz * n + nx
					if bool(walkable[ni]) and int(comp_of[ni]) == -1:
						comp_of[ni] = comp_id
						q.append(ni)
			if size > best_size:
				best_size = size
				best_comp = comp_id
			comp_id += 1
		if best_comp < 0:
			return null
		for gz in range(n):
			for gx in range(n):
				if int(comp_of[gz * n + gx]) != best_comp:
					continue
				var i00 := gz * (n + 1) + gx
				var i10 := i00 + 1
				var i01 := i00 + (n + 1)
				var i11 := i01 + 1
				nm.add_polygon(PackedInt32Array([i00, i01, i11, i10]))
		if nm.get_polygon_count() == 0:
			return null
		return nm


	# --- données de chunk (chemins de nœuds) --------------------------------
	func _make_chunk_data(poi_id: String, landmark: String) -> Dictionary:
		var stats := _compute_stats()
		return {
			"cx": cx, "cz": cz, "poi_id": poi_id, "landmark": landmark,
			"doors": doors, "glass": glass, "breakables": breakables,
			"loot": loot, "lamps": lamp_paths, "ladders": ladders,
			"radar_walls": radar, "buy_stations": buy_stations,
			"glb_props": glb_count, "lights": lamp_paths.size(),
			"nav_polygons": nav_polygons,
			"stats": stats,
		}


	func _compute_stats() -> Dictionary:
		var acc := {"nodes": 1, "triangles": 0, "surfaces": 0}
		_accumulate_stats(chunk, false, acc)
		var glb_tris := 0
		var glb_surf := 0
		for ch in glb_root.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
				glb_tris += _mesh_tris((ch as MeshInstance3D).mesh)
				glb_surf += (ch as MeshInstance3D).mesh.get_surface_count()
		var proc_surf := 0
		for ch in static_root.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null:
				proc_surf += (ch as MeshInstance3D).mesh.get_surface_count()
			else:
				proc_surf += 1
		return {"nodes": int(acc["nodes"]), "triangles": int(acc["triangles"]),
			"surfaces": int(acc["surfaces"]), "glb_tris": glb_tris,
			"proc_tris": int(acc["triangles"]) - glb_tris,
			"proc_surf": proc_surf, "glb_surf": glb_surf,
			"glb_props": glb_count, "lights": lamp_paths.size()}


	func _accumulate_stats(n: Node, inside_glb: bool, acc: Dictionary) -> void:
		for ch in n.get_children():
			var ch_is_glb := ch.scene_file_path != ""
			if not inside_glb:
				acc["nodes"] = int(acc["nodes"]) + 1
			if ch is MeshInstance3D:
				var mi := ch as MeshInstance3D
				if mi.mesh != null:
					acc["triangles"] = int(acc["triangles"]) + _mesh_tris(mi.mesh)
					if not (ch is Label3D):
						acc["surfaces"] = int(acc["surfaces"]) + mi.mesh.get_surface_count()
			elif ch is MultiMeshInstance3D:
				var mmi := ch as MultiMeshInstance3D
				if mmi.multimesh != null and mmi.multimesh.mesh != null:
					acc["triangles"] = int(acc["triangles"]) + _mesh_tris(mmi.multimesh.mesh) * mmi.multimesh.visible_instance_count
					acc["surfaces"] = int(acc["surfaces"]) + 1
			_accumulate_stats(ch, inside_glb or ch_is_glb, acc)


	func _mesh_tris(mesh: Mesh) -> int:
		var total := 0
		for s in range(mesh.get_surface_count()):
			var arr := mesh.surface_get_arrays(s)
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
				total += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
				total += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
		return total
