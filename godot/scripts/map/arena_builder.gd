class_name ArenaBuilder
extends Node3D
## Construit le terrain d'entraînement Sable (arène compacte 96 × 96 m) en 3D + collisions.
## Réutilise le générateur compact de js/world/map/arenas.js (ARENA_CONFIGS.sable,
## _buildArena4v4, _arenaDrawStreets, _arenaBuildBlock, _arenaBuildSiteRoom,
## _arenaAddThemeProps), structures.js (_addBox, _addWallX/Z, _roomShell,
## portes automatiques) et props.js (_addBarrel, _addTree, _addModelCar).

const ARENA_RING_W := 6.0
const WALL_T := 0.35
const WALL_TILE_SANDSTONE := 3.2
const WALL_TILE_DEFAULT := 4.2
const DOOR_OPEN_SPEED := 5.5
const DOOR_TRIGGER_DIST := 2.6

const BAKED_PATH := "res://maps/baked/sable_training.scn"
const BAKE_VERSION := 1
const BAKE_HASH_FILES := [
	"res://scripts/map/arena_builder.gd",
	"res://scripts/map/map_materials.gd",
	"res://scripts/game/loot_chest.gd",
	"res://scripts/player/viewmodel_extras.gd",
]

const MODEL_BASE := "res://assets/models/"
const PROP_PATHS := {
	"palm": "props/palm.glb",
	"palm_tall": "props/palm_tall.glb",
	"tree": "props/tree.glb",
	# Vehicules premium Vinish.dev (remplacement des Cars Pack CC0 supprimes)
	"car_taxi": "vinish/premium-work-vehicles/city-taxi.glb",
	"car_suv": "vinish/premium-vehicles/luxury-suv.glb",
	"car_sedan": "vinish/premium-vehicles/flagship-luxury-saloon.glb",
	"car_police": "vinish/premium-work-vehicles/police-pursuit-saloon.glb",
	"car_van": "vinish/premium-vehicles/vip-luxury-van.glb",
	"car_truck": "vinish/premium-vehicles/luxury-crew-cab-pickup.glb",
	"supply_crate": "props/supply_crate.glb",
	"storage_chest": "props/storage_chest.glb",
	"shop_service": "props/shop_service.glb",
}

signal glass_broken(pos: Vector3, normal: Vector3)
signal target_knocked(pos: Vector3, normal: Vector3, damage: float)
signal breakable_destroyed(pos: Vector3, kind: String, mat_key: String)
signal door_opened(pos: Vector3)

const GLASS_LAYER := 2
const TARGET_LAYER := 4

var collision_body: StaticBody3D
var doors: Array[Dictionary] = []
var radar_walls: Array[Dictionary] = []
var glass_panes: Array[Dictionary] = []
var ladders: Array[Dictionary] = []
var targets: Array[Dictionary] = []
var posters: Array[MeshInstance3D] = []
var breakables: Array[Dictionary] = []
var collider_surfaces: Array[String] = []
var lamp_lights: Array[OmniLight3D] = []
var _block_info: Dictionary = {}
var _site_info: Dictionary = {}
var _buy_station_count := 0
var _loot_chest_count := 0
var loot_chests: Array = []
var _target_mat: StandardMaterial3D
var _poster_mats: Array[StandardMaterial3D] = []
var _target_hole_mat: StandardMaterial3D
var _target_hole_mesh: QuadMesh
var meta: Dictionary = {}

# --- Scène pré-cuite (remplie par tools/bake_map.gd, relue au chargement) ---
@export var baked_source_hash := ""
@export var baked_meta: Dictionary = {}
@export var baked_doors: Array = []
@export var baked_glass: Array = []
@export var baked_targets: Array = []
@export var baked_breakables: Array = []
@export var baked_posters: Array = []
@export var baked_lamp_lights: Array = []
@export var baked_loot_chests: Array = []


## Empreinte des sources qui déterminent la carte (invalidité du bake).
static func compute_bake_source_hash() -> String:
	var parts := PackedStringArray()
	parts.append("v%d" % BAKE_VERSION)
	for path in BAKE_HASH_FILES:
		var txt := FileAccess.get_file_as_string(path)
		if txt == "" and not FileAccess.file_exists(path):
			txt = "missing:" + path
		parts.append(txt)
	parts.append(str(GameSettings.SABLE_ARENA))
	return "v%d:%s" % [BAKE_VERSION, "\n".join(parts).sha256_text()]


func has_baked_data() -> bool:
	return baked_source_hash != "" and not baked_meta.is_empty()


## Vrai si la scène pré-cuite correspond aux sources actuelles du générateur.
## En build exporté les sources .gd ne sont pas lisibles : on se contente alors
## du préfixe de version (le bake est refait à chaque export).
func is_baked_current() -> bool:
	if not has_baked_data():
		return false
	var prefix := "v%d:" % BAKE_VERSION
	if not str(baked_source_hash).begins_with(prefix):
		return false
	if OS.has_feature("template"):
		return true
	return str(baked_source_hash) == compute_bake_source_hash()


# ===========================================================================
# Point d'entrée
# ===========================================================================
func build_sable() -> Dictionary:
	if has_baked_data():
		return _bind_baked()
	var cfg: Dictionary = GameSettings.SABLE_ARENA
	meta = {"id": cfg["id"], "name": cfg["name"], "spawns": {}, "sites": [], "bounds": {}}
	radar_walls.clear()
	glass_panes.clear()
	ladders.clear()
	targets.clear()
	loot_chests.clear()
	posters.clear()
	breakables.clear()
	collider_surfaces.clear()
	lamp_lights.clear()
	_block_info.clear()
	_site_info.clear()
	_buy_station_count = 0

	collision_body = StaticBody3D.new()
	collision_body.name = "WorldCollision"
	add_child(collision_body)

	var size: float = float(cfg["size"])
	var half := size * 0.5
	var ring_center := half - ARENA_RING_W * 0.5
	var build_extent := half - ARENA_RING_W

	var col_blocks := _split_blocks(cfg["lanes_x"], float(cfg["street_w"]), build_extent)
	var row_blocks := _split_blocks(cfg["lanes_z"], float(cfg["street_w"]), build_extent)

	var cells: Array = []
	for col in range(col_blocks.size()):
		var column: Array = []
		var bx: Array = col_blocks[col]
		for row in range(row_blocks.size()):
			var bz: Array = row_blocks[row]
			column.append({
				"col": col,
				"row": row,
				"x0": float(bx[0]),
				"x1": float(bx[1]),
				"z0": float(bz[0]),
				"z1": float(bz[1]),
				"cx": (float(bx[0]) + float(bx[1])) * 0.5,
				"cz": (float(bz[0]) + float(bz[1])) * 0.5,
				"w": float(bx[1]) - float(bx[0]),
				"d": float(bz[1]) - float(bz[0]),
			})
		cells.append(column)

	var site_a_cell: Dictionary = _cell_at(cells, cfg["site_a"])
	var site_b_cell: Dictionary = _cell_at(cells, cfg["site_b"])

	var ct_spawns: Array = []
	var t_spawns: Array = []
	for x in cfg["lanes_x"]:
		ct_spawns.append(Vector3(float(x), 0.0, -ring_center))
		t_spawns.append(Vector3(float(x), 0.0, ring_center))
	meta["spawns"] = {"CT": ct_spawns, "T": t_spawns}

	var site_radius := float(cfg.get("site_radius", 4.8))
	meta["sites"] = [
		{
			"id": "A",
			"label": cfg["site_names"][0],
			"center": Vector3(float(site_a_cell["cx"]), 0.0, float(site_a_cell["cz"])),
			"radius": site_radius,
		},
		{
			"id": "B",
			"label": cfg["site_names"][1],
			"center": Vector3(float(site_b_cell["cx"]), 0.0, float(site_b_cell["cz"])),
			"radius": site_radius,
		},
	]
	meta["bounds"] = {"min_x": -half, "max_x": half, "min_z": -half, "max_z": half}
	meta["cells"] = cells

	_build_custom_ground(size, cfg["ground"], cfg["wall_mat"], float(cfg["wall_h"]))
	_draw_streets(cfg, half, ring_center)

	for col in range(cells.size()):
		for row in range(cells[col].size()):
			if (col == int(site_a_cell["col"]) and row == int(site_a_cell["row"])) \
					or (col == int(site_b_cell["col"]) and row == int(site_b_cell["row"])):
				continue
			_arena_build_block(cfg, cells[col][row])
	_arena_build_site_room(cfg, site_a_cell, "A")
	_arena_build_site_room(cfg, site_b_cell, "B")
	_arena_add_theme_props(cfg, half)
	_build_buy_stations(cfg.get("buy_stations", []))
	_build_ladders()
	_add_souk_details(cfg, half)
	_build_wall_posters()
	_build_targets()
	_merge_static_meshes()

	meta["radar_walls"] = radar_walls
	meta["buy_stations"] = cfg.get("buy_stations", [])
	meta["glass_count"] = glass_panes.size()
	meta["ladders"] = ladders
	meta["targets_count"] = targets.size()
	meta["breakables_count"] = breakables.size()
	return meta


# ===========================================================================
# Bake : export des données vers la scène pré-cuite + rebranchement au chargement
# ===========================================================================
func _path_of(node: Variant) -> String:
	if node == null or not (node is Node) or not is_instance_valid(node):
		return ""
	var n := node as Node
	if n == self:
		return "."
	if not is_ancestor_of(n):
		return ""
	return str(get_path_to(n))


func _node_at(path: String) -> Node:
	if path == "" or path == ".":
		return null
	return get_node_or_null(NodePath(path))


## Remplit les propriétés @export sérialisées par PackedScene (outil bake_map.gd).
## Les seules références conservées sont des chemins de nœuds ; les tableaux
## d'exécution (doors, glass_panes, targets...) sont reconstruits au chargement.
func make_bake_data() -> void:
	baked_source_hash = compute_bake_source_hash()
	baked_meta = meta.duplicate(true)
	baked_doors.clear()
	for d in doors:
		baked_doors.append({
			"pivot_path": _path_of(d["pivot"]),
			"hinge_x": float(d["hinge_x"]), "hinge_z": float(d["hinge_z"]),
			"base_y": float(d["base_y"]), "along_x": bool(d["along_x"]),
			"width": float(d["width"]), "height": float(d["height"]),
			"cx": float(d["cx"]), "cz": float(d["cz"]),
		})
	baked_glass.clear()
	for g in glass_panes:
		baked_glass.append({
			"mesh_path": _path_of(g["mesh"]), "body_path": _path_of(g["body"]),
			"shape_path": _path_of(g["shape"]),
			"center": g["center"], "size": g["size"],
		})
	baked_targets.clear()
	for t in targets:
		baked_targets.append({
			"pivot_path": _path_of(t["pivot"]), "body_path": _path_of(t["body"]),
			"shape_path": _path_of(t["shape"]), "hole_path": _path_of(t.get("hole")),
			"center": t["center"], "yaw": float(t["yaw"]),
		})
	baked_breakables.clear()
	for b in breakables:
		baked_breakables.append({
			"mesh_path": _path_of(b["mesh"]), "body_path": _path_of(b["body"]),
			"shape_path": _path_of(b["shape"]),
			"kind": str(b["kind"]), "mat_key": str(b["mat_key"]),
			"center": b["center"], "size": b["size"],
		})
	baked_posters.clear()
	for p in posters:
		baked_posters.append(_path_of(p))
	baked_lamp_lights.clear()
	for l in lamp_lights:
		baked_lamp_lights.append(_path_of(l))
	baked_loot_chests.clear()
	for c in loot_chests:
		baked_loot_chests.append(_path_of(c))


func _bind_baked() -> Dictionary:
	doors.clear()
	radar_walls.clear()
	glass_panes.clear()
	ladders.clear()
	targets.clear()
	posters.clear()
	breakables.clear()
	collider_surfaces.clear()
	lamp_lights.clear()
	loot_chests.clear()
	_block_info.clear()
	_site_info.clear()
	_buy_station_count = 0
	_loot_chest_count = 0
	meta = baked_meta.duplicate(true)

	collision_body = get_node_or_null("WorldCollision") as StaticBody3D
	if collision_body != null:
		for ch in collision_body.get_children():
			if ch is CollisionShape3D:
				collider_surfaces.append(str(ch.get_meta("surface", "concrete")))

	for e in baked_doors:
		var d: Dictionary = e
		doors.append({
			"pivot": _node_at(str(d.get("pivot_path", ""))) as Node3D,
			"hinge_x": float(d.get("hinge_x", 0.0)), "hinge_z": float(d.get("hinge_z", 0.0)),
			"base_y": float(d.get("base_y", 0.0)), "along_x": bool(d.get("along_x", true)),
			"width": float(d.get("width", 1.75)), "height": float(d.get("height", 2.35)),
			"cx": float(d.get("cx", 0.0)), "cz": float(d.get("cz", 0.0)),
			"open": 0.0, "target": 0.0, "want": 0, "sign": 1.0, "last_angle": 999.0,
		})

	for i in range(baked_glass.size()):
		var g: Dictionary = baked_glass[i]
		var body := _node_at(str(g.get("body_path", ""))) as StaticBody3D
		if body != null:
			body.set_meta("glass_index", i)
		glass_panes.append({
			"mesh": _node_at(str(g.get("mesh_path", ""))) as MeshInstance3D,
			"body": body,
			"shape": _node_at(str(g.get("shape_path", ""))) as CollisionShape3D,
			"center": g.get("center", Vector3.ZERO),
			"size": g.get("size", Vector3.ONE),
			"broken": false,
		})

	for i in range(baked_targets.size()):
		var t: Dictionary = baked_targets[i]
		var pivot := _node_at(str(t.get("pivot_path", ""))) as Node3D
		var body := _node_at(str(t.get("body_path", ""))) as StaticBody3D
		var hole := _node_at(str(t.get("hole_path", ""))) as MeshInstance3D
		if hole == null and pivot != null:
			hole = pivot.get_node_or_null("TargetHole") as MeshInstance3D
		if body != null:
			body.set_meta("target_index", i)
		targets.append({
			"id": i, "pivot": pivot, "body": body,
			"shape": _node_at(str(t.get("shape_path", ""))) as CollisionShape3D,
			"hole": hole,
			"center": t.get("center", Vector3.ZERO), "yaw": float(t.get("yaw", 0.0)),
			"down": false, "angle": 0.0, "vel": 0.0, "settled": false,
		})

	for i in range(baked_breakables.size()):
		var b: Dictionary = baked_breakables[i]
		var body := _node_at(str(b.get("body_path", ""))) as StaticBody3D
		var kind := str(b.get("kind", "crate"))
		if body != null:
			body.set_meta("breakable_index", i)
			body.set_meta("breakable_kind", kind)
		breakables.append({
			"id": i, "kind": kind, "mat_key": str(b.get("mat_key", "crate")),
			"mesh": _node_at(str(b.get("mesh_path", ""))) as Node3D,
			"body": body,
			"shape": _node_at(str(b.get("shape_path", ""))) as CollisionShape3D,
			"center": b.get("center", Vector3.ZERO),
			"size": b.get("size", Vector3.ONE),
			"down": false,
		})

	for p in baked_posters:
		var mi := _node_at(str(p)) as MeshInstance3D
		if mi != null:
			posters.append(mi)
	for l in baked_lamp_lights:
		var light := _node_at(str(l)) as OmniLight3D
		if light != null:
			lamp_lights.append(light)
	for c in baked_loot_chests:
		var chest := _node_at(str(c))
		if chest != null:
			if chest is LootChest and (chest as LootChest).lids.is_empty():
				(chest as LootChest).rebind_tree()
			loot_chests.append(chest)

	radar_walls.clear()
	var baked_rw: Variant = meta.get("radar_walls", [])
	if baked_rw is Array:
		for rw in (baked_rw as Array):
			if rw is Dictionary:
				radar_walls.append(rw as Dictionary)
	ladders.clear()
	var baked_ladders: Variant = meta.get("ladders", [])
	if baked_ladders is Array:
		for ld in (baked_ladders as Array):
			if ld is Dictionary:
				ladders.append(ld as Dictionary)
	meta["radar_walls"] = radar_walls
	meta["ladders"] = ladders

	# Réutilise les matériaux déjà présents sur les nœuds pré-cuits (pas de
	# nouvelle allocation pour le warmup des shaders).
	_target_mat = null
	_target_hole_mat = null
	_poster_mats.clear()
	for t in targets:
		var pivot := t.get("pivot") as Node3D
		if pivot != null:
			var img := pivot.get_node_or_null("TargetImage") as MeshInstance3D
			if img != null and img.material_override is StandardMaterial3D:
				_target_mat = img.material_override as StandardMaterial3D
				break
	for t in targets:
		var hole := t.get("hole") as MeshInstance3D
		if hole != null and hole.material_override is StandardMaterial3D:
			_target_hole_mat = hole.material_override as StandardMaterial3D
			break
	var found: Array = [null, null, null]
	for p in posters:
		var mat := p.material_override
		if not (mat is StandardMaterial3D):
			continue
		var sm := mat as StandardMaterial3D
		var tex_path := ""
		if sm.albedo_texture != null:
			tex_path = sm.albedo_texture.resource_path
		if tex_path.ends_with("wall_target.webp"):
			found[0] = sm
		elif tex_path.ends_with("wall_target_2.webp"):
			found[1] = sm
		elif tex_path.ends_with("training_room_poster.webp"):
			found[2] = sm
	for m in found:
		if m is StandardMaterial3D:
			_poster_mats.append(m as StandardMaterial3D)
		else:
			_poster_mats.append(null)
	return meta


# ===========================================================================
# Utilitaires grille / hash
# ===========================================================================
func _split_blocks(lanes: Array, street_w: float, extent: float) -> Array:
	var sorted: Array = lanes.duplicate()
	sorted.sort()
	var blocks: Array = []
	var cursor := -extent
	for center in sorted:
		var a: float = float(center) - street_w * 0.5
		var b: float = float(center) + street_w * 0.5
		if a > cursor + 0.05:
			blocks.append([cursor, a])
		cursor = b
	if cursor < extent - 0.05:
		blocks.append([cursor, extent])
	return blocks


func _cell_at(cells: Array, pair: Array) -> Dictionary:
	var c: int = clampi(int(pair[0]), 0, cells.size() - 1)
	var r: int = clampi(int(pair[1]), 0, (cells[c] as Array).size() - 1)
	return cells[c][r]


func _arena_hash(col: int, row: int, seed_v: int) -> int:
	# Reprise exacte du hash 32 bits non signé de arenas.js
	var a: int = (col + 1) * 73856093
	var b: int = (row + 1) * 19349663
	var c: int = (seed_v if seed_v != 0 else 1) * 83492791
	return (a ^ b ^ c) & 0xFFFFFFFF


# ===========================================================================
# Ouvertures (openings.js)
# ===========================================================================
func _door_op(at: float, width: float = 1.75) -> Dictionary:
	return {"at": at, "width": width, "bottom": 0.0, "top": 2.35}


func _win_op(at: float, width: float = 2.0) -> Dictionary:
	return {
		"at": at,
		"width": maxf(2.0, width),
		# Fenêtres plus hautes : allège abaissée et linteau relevé pour sauter
		# au travers sans se cogner (murs de 4,0 m minimum).
		"bottom": 0.45,
		"top": 3.4,
	}


# ===========================================================================
# Primitives géométriques
# ===========================================================================
func _box_material(mat_key: String, w: float, h: float, d: float) -> Material:
	if mat_key == "wallPlaster" or mat_key == "wallSandstone" or mat_key == "wallAccent":
		var tile := WALL_TILE_SANDSTONE if mat_key == "wallSandstone" else WALL_TILE_DEFAULT
		var rx: int = maxi(1, int(round(maxf(w, d) / tile)))
		var ry: int = maxi(1, int(round(h / tile)))
		return MapMaterials.wall_material(mat_key, rx, ry)
	# Sols texturés (textures CC0 Poly Haven) : tuilage selon les dimensions
	# réelles de la boîte pour des dalles / bitume / carrelage crédibles.
	var floor_specs := {
		"asphalt": ["road_asphalt", 2.05],
		"sidewalk": ["sidewalk_pavers", 1.92],
		"floorInterior": ["floor_tiles_brown", 1.7],
		"roof": ["roof_concrete", 2.0],
	}
	if floor_specs.has(mat_key):
		var sp: Array = floor_specs[mat_key]
		var tile_m: float = float(sp[1])
		var frx: int = maxi(1, int(round(w / tile_m)))
		var fry: int = maxi(1, int(round(d / tile_m)))
		var fopts: Dictionary = {"roughness": 0.94, "normal_scale": 0.75}
		if mat_key == "floorInterior":
			fopts = {"roughness": 0.82, "normal_scale": 0.85}
		elif mat_key == "roof":
			fopts = {"roughness": 0.95, "normal_scale": 0.8, "tint": Color("#b5a794")}
		elif mat_key == "asphalt":
			fopts = {"roughness": 0.9, "normal_scale": 0.9}
		elif mat_key == "sidewalk":
			fopts = {"roughness": 0.9, "normal_scale": 0.8}
		return MapMaterials.get_tex_mat(str(sp[0]), frx, fry, fopts)
	return MapMaterials.flat(mat_key)


func _add_box(x: float, y: float, z: float, w: float, h: float, d: float,
		mat_key: String, opts: Dictionary = {}) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(w, h, d)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _box_material(mat_key, w, h, d)
	mi.position = Vector3(x, y + h * 0.5, z)
	if not bool(opts.get("cast_shadow", true)):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if bool(opts.get("collide", true)):
		_add_collider(Vector3(x, y + h * 0.5, z), Vector3(w, h, d), Basis.IDENTITY, _surface_for_mat(mat_key))
		# Emprise radar 2D (même règle que structures.js : opts.radar !== false et y < 2,2)
		if bool(opts.get("radar", true)) and y < 2.2:
			var kind := "wall"
			if mat_key == "crate" or mat_key == "crateDark":
				kind = "crate"
			elif mat_key == "door":
				kind = "door"
			radar_walls.append({
				"x": x - w * 0.5,
				"z": z - d * 0.5,
				"w": w,
				"d": d,
				"kind": kind,
			})
	return mi


func _surface_for_mat(mat_key: String) -> String:
	if mat_key == "metal" or mat_key == "metalDark" or mat_key == "door" \
			or mat_key == "barrelRed" or mat_key == "barrelBlue" or mat_key == "barrelGreen" \
			or mat_key == "shopScreen" or mat_key == "ledGreen" or mat_key == "ledRed" \
			or mat_key == "brass":
		return "metal"
	if mat_key == "crate" or mat_key == "crateDark" or mat_key == "woodDark" or mat_key == "woodLight":
		return "wood"
	return "concrete"


func _add_collider(center: Vector3, size: Vector3, basis: Basis = Basis.IDENTITY,
		surface: String = "concrete") -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = Transform3D(basis, center)
	cs.set_meta("surface", surface)
	collision_body.add_child(cs)
	collider_surfaces.append(surface)


## Type de surface d'un collider du monde (index de forme du raycast) :
## "metal", "wood" ou "concrete" — pilote le son et les étincelles d'impact.
func get_collider_surface(shape_index: int, collider_body: Variant = null) -> String:
	if collider_body != null and collider_body != collision_body:
		return "concrete"
	if collision_body != null and shape_index >= 0 and shape_index < collision_body.get_child_count():
		var ch := collision_body.get_child(shape_index)
		if ch.has_meta("surface"):
			return str(ch.get_meta("surface"))
	if shape_index >= 0 and shape_index < collider_surfaces.size():
		return collider_surfaces[shape_index]
	return "concrete"


func _add_road(x: float, z: float, w: float, d: float, mat_key: String) -> void:
	_add_box(x, 0.01, z, w, 0.02, d, mat_key, {"collide": false, "cast_shadow": false})


func _add_ceiling_lamp(x: float, z: float, y: float) -> void:
	_add_box(x, y, z, 0.55, 0.08, 0.55, "lampGlow", {"collide": false, "cast_shadow": false})
	# Petite source lumineuse pour éclairer l'intérieur (équivalent de l'émissif
	# + lumière ambiante du jeu web, nécessaire avec le rendu Compatibility).
	# Suivie dans lamp_lights pour n'activer que les lampes proches du joueur.
	var light := OmniLight3D.new()
	light.position = Vector3(x, y - 0.35, z)
	light.light_color = Color("#ffe8bf")
	light.light_energy = 0.9
	light.omni_range = 7.5
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	add_child(light)
	lamp_lights.append(light)


# ===========================================================================
# Sol, rues
# ===========================================================================
func _build_custom_ground(size: float, mat_key: String, wall_mat: String, wall_h: float) -> void:
	var ground_size := size * 1.25
	var plane := PlaneMesh.new()
	plane.size = Vector2(ground_size, ground_size)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	if mat_key == "sandGround":
		# Sable crédible CC0 Poly Haven (« aerial_sand », tuile de 15 m)
		var rep: int = maxi(1, int(round(ground_size / 15.0)))
		mi.material_override = MapMaterials.get_tex_mat("ground_sand_ph", rep, rep,
			{"roughness": 0.96, "normal_scale": 0.75, "fallback": Color("#d8c39d")})
	else:
		mi.material_override = MapMaterials.flat(mat_key)
	mi.position = Vector3(0.0, 0.0, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Collider de sol (le joueur Godot a besoin d'une vraie surface physique).
	_add_collider(Vector3(0.0, -1.0, 0.0), Vector3(220.0, 2.0, 220.0))

	var half := size * 0.5 + 1.0
	var span := size + 4.0
	_add_box(-half, 0.0, 0.0, 2.0, wall_h, span, wall_mat, {"radar": false})
	_add_box(half, 0.0, 0.0, 2.0, wall_h, span, wall_mat, {"radar": false})
	_add_box(0.0, 0.0, -half, span, wall_h, 2.0, wall_mat, {"radar": false})
	_add_box(0.0, 0.0, half, span, wall_h, 2.0, wall_mat, {"radar": false})


func _draw_streets(cfg: Dictionary, half: float, ring_center: float) -> void:
	var road_mat: String = cfg.get("road_mat", "asphalt")
	var sw: float = float(cfg["street_w"])
	var lanes_x: Array = (cfg["lanes_x"] as Array).duplicate()
	lanes_x.sort()
	var lanes_z: Array = (cfg["lanes_z"] as Array).duplicate()
	lanes_z.sort()
	var edge := half - ARENA_RING_W

	for x in lanes_x:
		_add_road(float(x), 0.0, sw, half * 2.0, road_mat)
	_add_road(-ring_center, 0.0, ARENA_RING_W, half * 2.0, road_mat)
	_add_road(ring_center, 0.0, ARENA_RING_W, half * 2.0, road_mat)

	for z in lanes_z:
		_draw_horizontal_street(float(z), sw, lanes_x, edge, sw, road_mat)
	_draw_horizontal_street(-ring_center, ARENA_RING_W, lanes_x, edge, sw, road_mat)
	_draw_horizontal_street(ring_center, ARENA_RING_W, lanes_x, edge, sw, road_mat)


func _draw_horizontal_street(center_z: float, depth: float, lanes_x: Array, edge: float,
		sw: float, road_mat: String) -> void:
	var cursor := -edge
	for lx in lanes_x:
		var a: float = float(lx) - sw * 0.5
		var b: float = float(lx) + sw * 0.5
		if a > cursor + 0.05:
			_add_road((cursor + a) * 0.5, center_z, a - cursor, depth, road_mat)
		cursor = maxf(cursor, b)
	if cursor < edge - 0.05:
		_add_road((cursor + edge) * 0.5, center_z, edge - cursor, depth, road_mat)


# ===========================================================================
# Murs, ouvertures, vitres
# ===========================================================================
func _add_wall_x(z: float, x_center: float, length: float, height: float, thickness: float,
		mat_key: String, openings: Array = [], opts: Dictionary = {}) -> void:
	var base_y: float = float(opts.get("base_y", 0.0))
	var x0 := x_center - length * 0.5
	var x1 := x_center + length * 0.5
	var ops: Array = openings.duplicate()
	ops.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	var cursor := x0
	for op in ops:
		var op_at: float = float(op["at"])
		var op_w: float = float(op["width"])
		var a := maxf(x0, op_at - op_w * 0.5)
		var b := minf(x1, op_at + op_w * 0.5)
		if a > cursor + 0.04:
			_add_box((cursor + a) * 0.5, base_y, z, a - cursor, height, thickness, mat_key, opts)
		var bottom: float = float(op.get("bottom", 0.0))
		var top: float = float(op.get("top", height))
		if bottom > 0.04:
			_add_box(op_at, base_y, z, b - a, bottom, thickness, mat_key, opts)
			if bottom > 0.3:
				var vis := {"collide": false, "cast_shadow": false}
				_add_box(op_at, base_y + bottom - 0.07, z, b - a + 0.26, 0.1, thickness + 0.18, "trim", vis)
				_add_window_glass((a + b) * 0.5, base_y + bottom, z, b - a, top - bottom, 0.05)
		if top < height - 0.04:
			_add_box(op_at, base_y + top, z, b - a, height - top, thickness, mat_key, opts)
		if bool(op.get("locked", false)):
			_add_locked_door(a, z, b - a, top, true, base_y)
		elif bottom <= 0.04 and top <= 2.7 and b - a >= 1.2 and b - a <= 2.8 and bool(opts.get("door", true)):
			_add_door_panel(a, z, b - a, top, true, base_y)
		cursor = b
	if cursor < x1 - 0.04:
		_add_box((cursor + x1) * 0.5, base_y, z, x1 - cursor, height, thickness, mat_key, opts)


func _add_wall_z(x: float, z_center: float, length: float, height: float, thickness: float,
		mat_key: String, openings: Array = [], opts: Dictionary = {}) -> void:
	var base_y: float = float(opts.get("base_y", 0.0))
	var z0 := z_center - length * 0.5
	var z1 := z_center + length * 0.5
	var ops: Array = openings.duplicate()
	ops.sort_custom(func(a, b): return float(a["at"]) < float(b["at"]))
	var cursor := z0
	for op in ops:
		var op_at: float = float(op["at"])
		var op_w: float = float(op["width"])
		var a := maxf(z0, op_at - op_w * 0.5)
		var b := minf(z1, op_at + op_w * 0.5)
		if a > cursor + 0.04:
			_add_box(x, base_y, (cursor + a) * 0.5, thickness, height, a - cursor, mat_key, opts)
		var bottom: float = float(op.get("bottom", 0.0))
		var top: float = float(op.get("top", height))
		if bottom > 0.04:
			_add_box(x, base_y, op_at, thickness, bottom, b - a, mat_key, opts)
			if bottom > 0.3:
				var vis := {"collide": false, "cast_shadow": false}
				_add_box(x, base_y + bottom - 0.07, op_at, thickness + 0.18, 0.1, b - a + 0.26, "trim", vis)
				_add_window_glass(x, base_y + bottom, (a + b) * 0.5, 0.05, top - bottom, b - a)
		if top < height - 0.04:
			_add_box(x, base_y + top, op_at, thickness, height - top, b - a, mat_key, opts)
		if bool(op.get("locked", false)):
			_add_locked_door(x, a, b - a, top, false, base_y)
		elif bottom <= 0.04 and top <= 2.7 and b - a >= 1.2 and b - a <= 2.8 and bool(opts.get("door", true)):
			_add_door_panel(x, a, b - a, top, false, base_y)
		cursor = b
	if cursor < z1 - 0.04:
		_add_box(x, base_y, (cursor + z1) * 0.5, thickness, height, z1 - cursor, mat_key, opts)


func _add_window_glass(x: float, y: float, z: float, w: float, h: float, d: float) -> void:
	if h <= 0.05 or maxf(w, d) <= 0.05:
		return
	var size := Vector3(w, h, d)
	var center := Vector3(x, y + h * 0.5, z)
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = "WindowGlass"
	mi.mesh = mesh
	mi.material_override = MapMaterials.flat("windowGlass")
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Paroi de verre raycastable par les balles (couche 2) mais sans collision
	# avec le joueur ni les déplacements, comme le web (glassPanes).
	var idx := glass_panes.size()
	var body := StaticBody3D.new()
	body.name = "GlassBody%d" % idx
	body.collision_layer = GLASS_LAYER
	body.collision_mask = 0
	body.position = center
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.set_meta("glass_index", idx)
	add_child(body)
	glass_panes.append({
		"mesh": mi,
		"body": body,
		"shape": cs,
		"center": center,
		"size": size,
		"broken": false,
	})


## Brise une vitre (balle ou contact) : la cache, coupe sa détection et émet
## glass_broken pour les éclats et le son (arena.gd).
func break_glass(index: int, hit_pos: Vector3, normal: Vector3 = Vector3.ZERO) -> bool:
	if index < 0 or index >= glass_panes.size():
		return false
	var pane: Dictionary = glass_panes[index]
	if bool(pane["broken"]):
		return false
	pane["broken"] = true
	var mi: MeshInstance3D = pane.get("mesh") as MeshInstance3D
	if is_instance_valid(mi):
		mi.visible = false
	var mmi: MultiMeshInstance3D = pane.get("mm") as MultiMeshInstance3D
	if mmi != null and is_instance_valid(mmi) and mmi.multimesh != null:
		var midx := int(pane.get("mm_index", -1))
		if midx >= 0 and midx < mmi.multimesh.instance_count:
			var ctr: Vector3 = pane.get("center", Vector3.ZERO)
			mmi.multimesh.set_instance_transform(midx, Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), ctr))
	var body: StaticBody3D = pane.get("body") as StaticBody3D
	if is_instance_valid(body):
		body.collision_layer = 0
	var cs: CollisionShape3D = pane.get("shape") as CollisionShape3D
	if is_instance_valid(cs):
		cs.set_deferred("disabled", true)
	glass_broken.emit(hit_pos, normal)
	return true


# ===========================================================================
# Boutiques en jeu (mêmes comptoirs que _addBuyStation de maps.js)
# ===========================================================================
func _build_buy_stations(stations: Array) -> void:
	for s in stations:
		if s is Array and (s as Array).size() >= 2:
			var arr: Array = s
			_add_buy_station(float(arr[0]), float(arr[1]),
				float(arr[2]) if arr.size() > 2 else 0.0)
		elif s is Dictionary:
			var d: Dictionary = s
			_add_buy_station(float(d.get("x", 0.0)), float(d.get("z", 0.0)), float(d.get("rot", 0.0)))


func _add_buy_station(x: float, z: float, rot_y: float) -> void:
	var shop := Node3D.new()
	shop.name = "BuyStation%d" % _buy_station_count
	_buy_station_count += 1
	shop.position = Vector3(x, 0.0, z)
	shop.rotation.y = rot_y
	add_child(shop)

	# Comptoir de service (shop-service.glb, 2600 mm) revisité style militaire :
	# teintes olive / vert armée, métal canon de fusil et marquages pochoir blancs.
	var info := _spawn_prop("shop_service", x, 0.0, z, 1.55, rot_y)
	if not info.is_empty():
		_militaryize_shop(info["wrapper"] as Node3D)
		_add_shop_wood_stencil(info["wrapper"] as Node3D)
	# Colliders : le comptoir (2,7 × 1,1 × 0,75)
	var basis := Basis(Vector3.UP, rot_y)
	var origin := Vector3(x, 0.0, z)
	_add_collider(origin + basis * Vector3(0.0, 0.55, 0.0), Vector3(2.7, 1.1, 0.75), basis, "metal")

	# Largage de loadout (supply-crate.glb) exposé à côté du comptoir :
	# purement décoratif, sans collider ni interaction (aperçu du rendu),
	# avec marquage militaire blanc en anglais.
	var crate_pos := origin + basis * Vector3(2.35, 0.0, 0.2)
	var crate_info := _spawn_prop("supply_crate", crate_pos.x, 0.0, crate_pos.z, 0.95, rot_y + 0.35)
	if not crate_info.is_empty():
		_add_crate_stencil(crate_info["wrapper"] as Node3D, crate_info["size"] as Vector3)

	# Coffre à loot (storage-chest.glb) de l'autre côté du comptoir : couvercle
	# animé à l'approche du joueur (décoratif pour l'instant, sans collider).
	var chest_pos := origin + basis * Vector3(-2.35, 0.0, 0.2)
	_add_loot_chest(chest_pos.x, chest_pos.z, rot_y + 0.08)


func _shop_box(parent: Node3D, pos: Vector3, size: Vector3, mat_key: String, cast_shadow: bool) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MapMaterials.flat(mat_key)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_sign(text: String, pos: Vector3, rot_y: float, bg: Color, fg: Color, border: Color,
		scale: float) -> Node3D:
	var sign := Node3D.new()
	sign.name = "Sign_" + text
	sign.position = pos
	sign.rotation.y = rot_y
	add_child(sign)
	var w := 3.4 * scale
	var h := 1.7 * scale
	# Bordure (quad un peu plus grand, derrière) puis fond coloré
	var border_mi := MeshInstance3D.new()
	var border_mesh := QuadMesh.new()
	border_mesh.size = Vector2(w + 0.06, h + 0.06)
	border_mi.mesh = border_mesh
	border_mi.material_override = _unshaded_sign_mat(border)
	border_mi.position = Vector3(0.0, 0.0, -0.004)
	border_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(border_mi)
	var bg_mi := MeshInstance3D.new()
	var bg_mesh := QuadMesh.new()
	bg_mesh.size = Vector2(w, h)
	bg_mi.mesh = bg_mesh
	bg_mi.material_override = _unshaded_sign_mat(bg)
	bg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign.add_child(bg_mi)
	# Texte (Label3D non éclairé, double face comme le panneau web)
	var lbl := Label3D.new()
	lbl.name = "Text"
	lbl.text = text
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial Black", "Segoe UI", "Noto Sans", "sans-serif"])
	font.font_weight = 800
	lbl.font = font
	lbl.font_size = 96
	lbl.pixel_size = h / 190.0
	lbl.modulate = fg
	lbl.outline_modulate = border
	lbl.outline_size = 14
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.double_sided = true
	lbl.shaded = false
	lbl.no_depth_test = false
	lbl.position = Vector3(0.0, 0.0, 0.005)
	sign.add_child(lbl)
	return sign


func _unshaded_sign_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


# ===========================================================================
# Échelles grimpables (structures.js : _addLadder) — pour tester la montée
# ===========================================================================
func _build_ladders() -> void:
	# Quatre échelles sur les façades extérieures des blocs donnant sur la rue
	# périphérique (une par côté de l'arène).
	var specs := [
		["4,2", 1.0, 0.0],
		["0,2", -1.0, 0.0],
		["2,4", 0.0, 1.0],
		["2,0", 0.0, -1.0],
	]
	for sp in specs:
		var key: String = sp[0]
		if not _block_info.has(key):
			continue
		var b: Dictionary = _block_info[key]
		var nx: float = float(sp[1])
		var nz: float = float(sp[2])
		var lx := float(b["cx"]) + nx * float(b["w"]) * 0.5
		var lz := float(b["cz"]) + nz * float(b["d"]) * 0.5
		_add_ladder(lx, lz, nx, nz, float(b["roof_y"]))


func _add_ladder(x: float, z: float, nx: float, nz: float, roof_y: float,
		opts: Dictionary = {}) -> void:
	var width := float(opts.get("width", 0.78))
	var rail := 0.06
	var wall_half := 0.175
	var standoff := float(opts.get("standoff", 0.55))
	var vis_off := wall_half + float(opts.get("vis_gap", 0.42))
	var base_y := float(opts.get("base_y", 0.0))
	var roof_clear := 0.0 if not bool(opts.get("parapet", true)) else 0.42
	var rail_top := roof_y + roof_clear + 0.05
	var top_y := rail_top
	var vx := x + nx * vis_off
	var vz := z + nz * vis_off
	var along_x := absf(nx) < 0.5
	var vis := {"collide": false, "cast_shadow": false, "radar": false}
	var top_arm := 0.85

	# Rails verticaux + retours à angle droit vers le toit (purement visuels)
	for side in [-1.0, 1.0]:
		var sf: float = float(side)
		var ox: float = (sf * width * 0.5) if along_x else 0.0
		var oz: float = 0.0 if along_x else (sf * width * 0.5)
		_add_box(vx + ox, base_y, vz + oz, rail, rail_top - base_y, rail, "metalDark", vis)
		var ax: float = vx + ox - nx * (top_arm * 0.5)
		var az: float = vz + oz - nz * (top_arm * 0.5)
		_add_box(ax, rail_top - rail, az,
			rail if along_x else top_arm, rail, top_arm if along_x else rail, "metalDark", vis)
	# Barreaux
	var ry := base_y + 0.26
	while ry < rail_top - 0.1:
		_add_box(vx, ry, vz, width if along_x else rail, 0.05, rail if along_x else width, "metal", vis)
		ry += 0.34

	# Zone de détection (centre du joueur) devant le mur, comme le web
	var half_w := width * 0.5 + 0.3
	var near := 0.25
	var far := 1.05
	var min_x: float
	var max_x: float
	var min_z: float
	var max_z: float
	if along_x:
		min_x = x - half_w
		max_x = x + half_w
		min_z = z + wall_half + near if nz > 0.0 else z - wall_half - far
		max_z = z + wall_half + far if nz > 0.0 else z - wall_half - near
	else:
		min_z = z - half_w
		max_z = z + half_w
		min_x = x + wall_half + near if nx > 0.0 else x - wall_half - far
		max_x = x + wall_half + far if nx > 0.0 else x - wall_half - near

	var exit_x := x - nx * 1.0
	var exit_z := z - nz * 1.0
	var id := ladders.size()
	ladders.append({
		"id": id,
		"x": x + nx * (wall_half + standoff),
		"z": z + nz * (wall_half + standoff),
		"min_x": min_x, "max_x": max_x, "min_z": min_z, "max_z": max_z,
		"min_y": base_y - 0.8, "max_y": top_y + 0.6,
		"base_y": base_y, "roof_y": roof_y, "top_y": top_y,
		"in_x": -nx, "in_z": -nz,
		"exit_x": exit_x, "exit_z": exit_z, "exit_y": roof_y + 0.05,
	})


## Échelle dont la zone contient la position du joueur (montée auto), ou {}.
func get_ladder_at(pos: Vector3) -> Dictionary:
	for l in ladders:
		if pos.x >= float(l["min_x"]) and pos.x <= float(l["max_x"]) \
				and pos.z >= float(l["min_z"]) and pos.z <= float(l["max_z"]) \
				and pos.y >= float(l["min_y"]) and pos.y <= float(l["max_y"]):
			return l
		# Zone de toit : près du point de sortie, à hauteur du toit
		if pos.y >= float(l["top_y"]) - 1.4 and pos.y <= float(l["top_y"]) + 1.0:
			var dx := pos.x - float(l["exit_x"])
			var dz := pos.z - float(l["exit_z"])
			if dx * dx + dz * dz <= 1.7 * 1.7:
				return l
	return {}


## Échelle la plus proche dans un petit rayon (rattrapage d'approche de biais).
func get_ladder_near(pos: Vector3, radius: float = 1.4) -> Dictionary:
	var best: Dictionary = {}
	var best_d := radius * radius
	for l in ladders:
		if pos.y < float(l["min_y"]) or pos.y > float(l["max_y"]):
			continue
		var dx := pos.x - float(l["x"])
		var dz := pos.z - float(l["z"])
		var out_x := -float(l["in_x"])
		var out_z := -float(l["in_z"])
		if dx * out_x + dz * out_z < -0.35:
			continue
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = l
	return best


# ===========================================================================
# Affiches murales (wall_target.webp) : décor uniquement, quelques-unes dans
# les pièces (aucun collider, tirer dessus ne fait rien)
# ===========================================================================
func _get_poster_material(variant: int = 0) -> StandardMaterial3D:
	var paths := [
		"res://assets/textures/targets/wall_target.webp",
		"res://assets/textures/targets/wall_target_2.webp",
		"res://assets/textures/targets/training_room_poster.webp",
	]
	while _poster_mats.size() < paths.size():
		_poster_mats.append(null)
	var vi := clampi(variant, 0, paths.size() - 1)
	if _poster_mats[vi] != null:
		return _poster_mats[vi]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(paths[vi]) as Texture2D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.metallic = 0.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_poster_mats[vi] = m
	return m


func _build_wall_posters() -> void:
	_poster_mats.clear()
	var specs: Array = []
	for key in _site_info:
		specs.append([_site_info[key], str(key)])
	# Quelques blocs avec portes seulement (pas de spam sur tous les murs)
	for key in ["2,2", "1,1", "1,3", "2,3"]:
		if _block_info.has(key):
			specs.append([_block_info[key], key])
	for i in range(specs.size()):
		var sp: Array = specs[i]
		# Alterne les deux affiches (wall_target.webp / wall_target_2.webp)
		_place_poster(sp[0] as Dictionary, str(sp[1]), i % 2)
	_place_training_poster()


## Panneau unique du début d'entraînement (training_room_poster.webp) : grand
## panneau encadré sur la façade sud du bloc (2,0), face au point de spawn
## (-10 ; -45), visible dès le lancement de la partie.
func _place_training_poster() -> void:
	if not _block_info.has("2,0"):
		return
	var b: Dictionary = _block_info["2,0"]
	var cx := float(b["cx"])
	var z0 := float(b["z0"])
	var post := Node3D.new()
	post.name = "TrainingRoomPoster"
	post.position = Vector3(cx - 6.7, 1.75, z0 - 0.175 - 0.03)
	post.rotation.y = PI
	add_child(post)
	# Cadre sombre discret derrière le panneau
	var frame := MeshInstance3D.new()
	var fm := QuadMesh.new()
	fm.size = Vector2(2.04, 2.67)
	frame.mesh = fm
	frame.material_override = _unshaded_sign_mat(Color("#161513"))
	frame.position = Vector3(0.0, 0.0, -0.005)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.add_child(frame)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 2.533)
	var mi := MeshInstance3D.new()
	mi.name = "Poster"
	mi.mesh = quad
	mi.material_override = _get_poster_material(2)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	post.add_child(mi)
	posters.append(mi)


func _place_poster(room: Dictionary, key: String, variant: int = 0) -> void:
	var cx := float(room["cx"])
	var cz := float(room["cz"])
	var w := float(room["w"])
	var d := float(room["d"])
	var x0 := float(room["x0"])
	var x1 := float(room["x1"])
	var z0 := float(room["z0"])
	var z1 := float(room["z1"])
	var hsh := int(room.get("hsh", key.hash()))
	var side := absi(hsh) % 4
	var sgn := 1.0 if ((hsh >> 3) & 1) == 0 else -1.0
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 1.2)
	var mi := MeshInstance3D.new()
	mi.name = "WallPoster_%s" % key.replace(",", "_")
	mi.mesh = quad
	mi.material_override = _get_poster_material(variant)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	match side:
		0:
			mi.position = Vector3(cx + sgn * w * 0.27, 1.62, z0 + 0.175 + 0.02)
			mi.rotation.y = 0.0
		1:
			mi.position = Vector3(cx + sgn * w * 0.27, 1.62, z1 - 0.175 - 0.02)
			mi.rotation.y = PI
		2:
			mi.position = Vector3(x0 + 0.175 + 0.02, 1.62, cz + sgn * d * 0.27)
			mi.rotation.y = PI * 0.5
		_:
			mi.position = Vector3(x1 - 0.175 - 0.02, 1.62, cz + sgn * d * 0.27)
			mi.rotation.y = -PI * 0.5
	posters.append(mi)


# ===========================================================================
# Cibles d'entraînement (target.png) : silhouettes d'ennemis dans les pièces,
# elles tombent quand on tire dessus (collision couche 4, sans bloquer le joueur)
# ===========================================================================
func _get_target_material() -> StandardMaterial3D:
	if _target_mat != null:
		return _target_mat
	_target_mat = StandardMaterial3D.new()
	_target_mat.albedo_texture = load("res://assets/textures/targets/target.png") as Texture2D
	_target_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_target_mat.alpha_scissor_threshold = 0.35
	_target_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_target_mat.roughness = 0.85
	_target_mat.metallic = 0.0
	_target_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _target_mat


func _get_target_hole_material() -> StandardMaterial3D:
	if _target_hole_mat == null:
		_target_hole_mat = ViewmodelExtras.shared_impact_material()
	return _target_hole_mat


func _get_target_hole_mesh() -> QuadMesh:
	if _target_hole_mesh == null:
		_target_hole_mesh = QuadMesh.new()
		_target_hole_mesh.size = Vector2(0.075, 0.075)
	return _target_hole_mesh


func _build_targets() -> void:
	# Salles de site (grandes salles de tir) : 2 cibles chacune, orientées vers
	# les portes ouest / est pour être vues de face en entrant
	for key in _site_info:
		var r: Dictionary = _site_info[key]
		_add_target(r, -2.2, -3.4, str(key), -PI * 0.5)
		_add_target(r, 2.0, 3.2, str(key), PI * 0.5)
	# Quelques blocs avec portes : 1 cible (2 dans le bloc central)
	var block_specs := {
		"2,2": [Vector2(-1.8, -2.4), Vector2(2.0, 2.3)],
		"1,1": [Vector2(-1.5, -1.5)],
		"1,3": [Vector2(1.5, 1.6)],
		"2,0": [Vector2(-1.6, 1.4)],
		"2,4": [Vector2(1.5, -1.5)],
		"0,2": [Vector2(1.4, -1.5)],
		"4,2": [Vector2(-1.5, 1.5)],
	}
	for key in block_specs:
		if not _block_info.has(key):
			continue
		var r2: Dictionary = _block_info[key]
		for off in block_specs[key]:
			_add_target(r2, float((off as Vector2).x), float((off as Vector2).y), str(key))


func _add_target(room: Dictionary, ox: float, oz: float, key: String,
		yaw_override: float = NAN) -> void:
	var cx := float(room["cx"])
	var cz := float(room["cz"])
	var x := cx + ox
	var z := cz + oz
	var yaw := 0.0
	if not is_nan(yaw_override):
		yaw = yaw_override
	elif absf(ox) > 0.001 or absf(oz) > 0.001:
		yaw = atan2(-ox, -oz) # face au centre de la pièce
	var pivot := Node3D.new()
	pivot.name = "Target%d_%s" % [targets.size(), key.replace(",", "_")]
	pivot.position = Vector3(x, 0.0, z)
	pivot.rotation = Vector3(0.0, yaw, 0.0)
	add_child(pivot)

	# Socle + poteau en bois (cibles agrandies : 1,28 × 1,71 m, bien lisibles)
	var wood := MapMaterials.flat("woodDark")
	var base_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.05, 0.36)
	base_mi.mesh = bm
	base_mi.material_override = wood
	base_mi.position = Vector3(0.0, 0.025, 0.0)
	pivot.add_child(base_mi)
	var post_mi := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.075, 1.15, 0.06)
	post_mi.mesh = pm
	post_mi.material_override = wood
	post_mi.position = Vector3(0.0, 0.575, -0.05)
	pivot.add_child(post_mi)

	# Silhouette ennemie détourée (target.png), format 3:4
	var quad := QuadMesh.new()
	quad.size = Vector2(1.28, 1.7067)
	var img := MeshInstance3D.new()
	img.name = "TargetImage"
	img.mesh = quad
	img.material_override = _get_target_material()
	img.position = Vector3(0.0, 0.953, 0.02)
	img.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(img)

	# Boîte de collision (couche 4 : touchée par les balles, pas par le joueur)
	var body := StaticBody3D.new()
	body.name = "TargetBody"
	body.collision_layer = TARGET_LAYER
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.12, 1.58, 0.18)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, 0.95, 0.02)
	body.add_child(cs)
	pivot.add_child(body)
	# Trou d'impact pré-créé (masqué) : recyclé au tir, zéro allocation.
	var hole := MeshInstance3D.new()
	hole.name = "TargetHole"
	hole.mesh = _get_target_hole_mesh()
	hole.material_override = _get_target_hole_material()
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hole.visible = false
	pivot.add_child(hole)
	var idx := targets.size()
	body.set_meta("target_index", idx)
	targets.append({
		"id": idx, "pivot": pivot, "body": body, "shape": cs, "hole": hole,
		"center": Vector3(x, 0.95, z), "yaw": yaw,
		"down": false, "angle": 0.0, "vel": 0.0, "settled": false,
	})


## Cible touchée par une balle : marque l'impact, coupe la collision et la fait
## basculer en arrière (gravité + rebond amorti) jusqu'au sol.
func hit_target(index: int, hit_pos: Vector3, normal: Vector3 = Vector3.ZERO,
		damage: float = 0.0) -> bool:
	if index < 0 or index >= targets.size():
		return false
	var t: Dictionary = targets[index]
	if bool(t["down"]):
		return false
	t["down"] = true
	t["vel"] = 2.3 + randf() * 1.1
	var pivot: Node3D = t["pivot"]
	# À-coup dynamique à l'impact (petite torsion avant la bascule)
	pivot.rotation.z = randf_range(-0.09, 0.09)

	# Trou de balle sur la silhouette : maillage pré-créé réutilisé (tombe avec
	# la cible car enfant du pivot), aucune allocation pendant le jeu.
	var local_hit := pivot.to_local(hit_pos)
	local_hit.z = 0.02 + 0.008
	var hole: MeshInstance3D = t.get("hole", null)
	if hole != null and is_instance_valid(hole):
		hole.position = local_hit
		hole.visible = true

	var body: StaticBody3D = t["body"]
	if is_instance_valid(body):
		body.collision_layer = 0
	var cs: CollisionShape3D = t["shape"]
	if is_instance_valid(cs):
		cs.set_deferred("disabled", true)
	target_knocked.emit(hit_pos, normal, damage)
	return true


func _process(dt: float) -> void:
	if get_tree().paused:
		return
	for t in targets:
		if not bool(t["down"]) or bool(t["settled"]):
			continue
		t["vel"] = float(t["vel"]) + 10.5 * dt
		var ang := float(t["angle"]) - float(t["vel"]) * dt
		if ang <= -PI * 0.5:
			ang = -PI * 0.5
			if float(t["vel"]) > 3.2:
				t["vel"] = -float(t["vel"]) * 0.24
			else:
				t["settled"] = true
				t["vel"] = 0.0
		t["angle"] = ang
		var pivot: Node3D = t["pivot"]
		pivot.rotation.x = ang


func _room_shell(cx: float, cz: float, w: float, d: float, h: float, mat_key: String,
		openings: Dictionary = {}, opts: Dictionary = {}) -> Dictionary:
	var t: float = float(opts.get("thickness", WALL_T))
	var base_y: float = float(opts.get("base_y", 0.0))
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var z0 := cz - d * 0.5
	var z1 := cz + d * 0.5
	var wall_opts := {"tag": opts.get("tag", "wall"), "base_y": base_y}

	_add_wall_x(z0, cx, w, h, t, mat_key, openings.get("s", []), wall_opts)
	_add_wall_x(z1, cx, w, h, t, mat_key, openings.get("n", []), wall_opts)
	_add_wall_z(x0, cz, d, h, t, mat_key, openings.get("w", []), wall_opts)
	_add_wall_z(x1, cz, d, h, t, mat_key, openings.get("e", []), wall_opts)

	var vis := {"collide": false, "cast_shadow": false}

	# Dalle de sol intérieure + plafond clair
	if bool(opts.get("floor", true)):
		_add_box(cx, base_y + 0.03, cz, w - t, 0.05, d - t, "floorInterior", vis)
	if bool(opts.get("ceiling", true)):
		_add_box(cx, base_y + h - 0.07, cz, w - t, 0.06, d - t, "ceiling", vis)

	# Bandes décoratives de façade (corniche + plinthe)
	var fw := 0.12
	var fo := 0.09
	_add_box(cx, base_y + h - 0.3, z0 - fo, w + 0.3, 0.3, fw, "trim", vis)
	_add_box(cx, base_y + h - 0.3, z1 + fo, w + 0.3, 0.3, fw, "trim", vis)
	_add_box(x0 - fo, base_y + h - 0.3, cz, fw, 0.3, d + 0.3, "trim", vis)
	_add_box(x1 + fo, base_y + h - 0.3, cz, fw, 0.3, d + 0.3, "trim", vis)
	_add_box(cx, base_y, z0 - fo * 0.7, w + 0.26, 0.35, 0.1, "roof", vis)
	_add_box(cx, base_y, z1 + fo * 0.7, w + 0.26, 0.35, 0.1, "roof", vis)
	_add_box(x0 - fo * 0.7, base_y, cz, 0.1, 0.35, d + 0.26, "roof", vis)
	_add_box(x1 + fo * 0.7, base_y, cz, 0.1, 0.35, d + 0.26, "roof", vis)

	# Toit + acrotère
	if bool(opts.get("roof", true)):
		_add_box(cx, base_y + h, cz, w + 0.5, 0.3, d + 0.5, "roof", {"tag": "roof"})
		var py := base_y + h + 0.3
		var ph := 0.42
		var pt := 0.3
		var oh := 0.25
		_add_box(cx, py, z0 - oh + pt * 0.5, w + 0.5, ph, pt, "roof", {"radar": false})
		_add_box(cx, py, z1 + oh - pt * 0.5, w + 0.5, ph, pt, "roof", {"radar": false})
		_add_box(x0 - oh + pt * 0.5, py, cz, pt, ph, d + 0.5, "roof", {"radar": false})
		_add_box(x1 + oh - pt * 0.5, py, cz, pt, ph, d + 0.5, "roof", {"radar": false})

	return {"x0": x0, "x1": x1, "z0": z0, "z1": z1}


# ===========================================================================
# Portes automatiques (structures.js : _addDoorPanel / updateDoors)
# ===========================================================================
func _add_door_panel(hinge_x: float, hinge_z: float, width: float, height: float,
		along_x: bool, base_y: float) -> void:
	var pivot := Node3D.new()
	pivot.position = Vector3(hinge_x, base_y, hinge_z)
	pivot.rotation.y = 0.0 if along_x else -PI * 0.5
	add_child(pivot)

	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(width, height - 0.04, 0.08)
	panel.mesh = pm
	panel.material_override = MapMaterials.flat("door")
	panel.position = Vector3(width * 0.5, (height - 0.04) * 0.5, 0.0)
	pivot.add_child(panel)

	var gw := clampf(width * 0.34, 0.34, 0.62)
	var glass := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(gw, 0.44, 0.11)
	glass.mesh = gm
	glass.material_override = MapMaterials.flat("windowGlass")
	glass.position = Vector3(width * 0.5, height * 0.68, 0.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(glass)

	var handle := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.08, 0.06, 0.14)
	handle.mesh = hm
	handle.material_override = MapMaterials.flat("metalDark")
	handle.position = Vector3(width - 0.16, height * 0.48, 0.09)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(handle)

	# Voyant vert fixe au-dessus de l'embrasure (visible des deux côtés)
	var led := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(width * 0.72, 0.07, 0.42) if along_x else Vector3(0.42, 0.07, width * 0.72)
	led.mesh = lm
	led.material_override = MapMaterials.flat("ledGreen")
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	led.position = Vector3(
		hinge_x + (width * 0.5 if along_x else 0.0),
		base_y + height + 0.075,
		hinge_z + (0.0 if along_x else width * 0.5)
	)
	add_child(led)

	var cx := hinge_x + (width * 0.5 if along_x else 0.0)
	var cz := hinge_z + (0.0 if along_x else width * 0.5)
	doors.append({
		"pivot": pivot,
		"hinge_x": hinge_x,
		"hinge_z": hinge_z,
		"base_y": base_y,
		"along_x": along_x,
		"width": width,
		"height": height,
		"cx": cx,
		"cz": cz,
		"open": 0.0,
		"target": 0.0,
		"want": 0,
		"sign": 1.0,
		"last_angle": 999.0,
	})


func _add_locked_door(hinge_x: float, hinge_z: float, width: float, height: float,
		along_x: bool, base_y: float) -> void:
	# Porte condamnée : panneau fixe + voyant rouge + collision pleine
	# (non utilisée par l'arène Sable, conservée pour les autres cartes).
	var pivot := Node3D.new()
	pivot.position = Vector3(hinge_x, base_y, hinge_z)
	pivot.rotation.y = 0.0 if along_x else -PI * 0.5
	add_child(pivot)

	var panel := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(width, height - 0.04, 0.1)
	panel.mesh = pm
	panel.material_override = MapMaterials.get_tex_mat("door_metal", 1, 1, {"roughness": 0.82, "metalness": 0.35, "normal_scale": 0.9})
	panel.position = Vector3(width * 0.5, (height - 0.04) * 0.5, 0.0)
	pivot.add_child(panel)

	var led := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(width * 0.72, 0.07, 0.42) if along_x else Vector3(0.42, 0.07, width * 0.72)
	led.mesh = lm
	led.material_override = MapMaterials.flat("ledRed")
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	led.position = Vector3(
		hinge_x + (width * 0.5 if along_x else 0.0),
		base_y + height + 0.075,
		hinge_z + (0.0 if along_x else width * 0.5)
	)
	add_child(led)

	if along_x:
		_add_collider(Vector3(hinge_x + width * 0.5, base_y + height * 0.5, hinge_z), Vector3(width, height, 0.18), Basis.IDENTITY, "metal")
	else:
		_add_collider(Vector3(hinge_x, base_y + height * 0.5, hinge_z + width * 0.5), Vector3(0.18, height, width), Basis.IDENTITY, "metal")


# ===========================================================================
# Détails souk (étals, auvents, tapis, jarres, sacs, lanternes) + batching
# ===========================================================================
func _souk_box(parent: Node3D, pos: Vector3, size: Vector3, mat_key: String,
		cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = MapMaterials.flat(mat_key)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow \
		else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _souk_jar(parent: Node3D, base_pos: Vector3, radius: float, height: float, mat_key: String) -> void:
	var body_mesh := CylinderMesh.new()
	body_mesh.top_radius = radius * 0.62
	body_mesh.bottom_radius = radius * 0.5
	body_mesh.height = height * 0.78
	body_mesh.radial_segments = 12
	body_mesh.rings = 1
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = MapMaterials.flat(mat_key)
	body.position = base_pos + Vector3(0.0, height * 0.39, 0.0)
	parent.add_child(body)
	var belly_mesh := SphereMesh.new()
	belly_mesh.radius = radius
	belly_mesh.height = radius * 1.9
	belly_mesh.radial_segments = 12
	belly_mesh.rings = 6
	var belly := MeshInstance3D.new()
	belly.mesh = belly_mesh
	belly.material_override = MapMaterials.flat(mat_key)
	belly.position = base_pos + Vector3(0.0, height * 0.42, 0.0)
	parent.add_child(belly)
	var neck_mesh := CylinderMesh.new()
	neck_mesh.top_radius = radius * 0.55
	neck_mesh.bottom_radius = radius * 0.36
	neck_mesh.height = height * 0.24
	neck_mesh.radial_segments = 12
	neck_mesh.rings = 1
	var neck := MeshInstance3D.new()
	neck.mesh = neck_mesh
	neck.material_override = MapMaterials.flat(mat_key)
	neck.position = base_pos + Vector3(0.0, height * 0.88, 0.0)
	parent.add_child(neck)


func _add_souk_stall(x: float, z: float, rot: float, awning_key: String, cloth_key: String) -> void:
	var root := Node3D.new()
	root.name = "SoukStall"
	root.position = Vector3(x, 0.0, z)
	root.rotation.y = rot
	add_child(root)
	# Comptoir + plateau
	_souk_box(root, Vector3(0.0, 0.48, 0.0), Vector3(2.4, 0.96, 0.85), "woodDark")
	_souk_box(root, Vector3(0.0, 0.99, 0.0), Vector3(2.55, 0.07, 0.95), "woodLight")
	# Poteaux
	for sx in [-1.15, 1.15]:
		_souk_box(root, Vector3(float(sx), 1.48, 0.38), Vector3(0.07, 2.0, 0.07), "woodDark")
		_souk_box(root, Vector3(float(sx), 1.48, -0.38), Vector3(0.07, 2.0, 0.07), "woodDark")
	# Auvent rayé incliné
	for i in range(3):
		var bx := (float(i) - 1.0) * 0.88
		var band := _souk_box(root, Vector3(bx, 2.56, -0.08), Vector3(0.88, 0.045, 1.65),
			awning_key if i % 2 == 0 else cloth_key)
		band.rotation.x = -0.16
	# Marchandises : cageots, épices, jarres
	_souk_box(root, Vector3(-0.8, 1.1, 0.04), Vector3(0.56, 0.2, 0.44), "crate")
	_souk_box(root, Vector3(-0.8, 1.27, 0.04), Vector3(0.46, 0.14, 0.34), "clothOrange")
	_souk_box(root, Vector3(0.02, 1.1, 0.06), Vector3(0.52, 0.2, 0.42), "crateDark")
	_souk_box(root, Vector3(0.02, 1.27, 0.06), Vector3(0.42, 0.14, 0.32), "clothRed")
	_souk_jar(root, Vector3(0.84, 1.03, 0.02), 0.17, 0.42, "terracotta")
	_souk_jar(root, Vector3(1.04, 1.03, -0.1), 0.12, 0.3, "terracottaDark")
	# Collider comptoir (face aux joueurs)
	var basis := Basis(Vector3.UP, rot)
	_add_collider(Vector3(x, 0.0, z) + basis * Vector3(0.0, 0.5, 0.0),
		Vector3(2.5, 1.0, 0.95), basis, "wood")


func _souk_awning(wall_pos: Vector3, nx: float, nz: float, width: float,
		col_a: String, col_b: String) -> void:
	var root := Node3D.new()
	root.name = "SoukAwning"
	root.position = wall_pos
	root.rotation.y = atan2(nx, nz)
	add_child(root)
	for i in range(2):
		var bx := (float(i) - 0.5) * (width * 0.5)
		var band := _souk_box(root, Vector3(bx, 0.0, 0.45), Vector3(width * 0.5, 0.04, 0.95),
			col_a if i == 0 else col_b)
		band.rotation.x = 0.20
	# Barre de support + petits glands décoratifs
	_souk_box(root, Vector3(0.0, -0.06, 0.9), Vector3(width + 0.08, 0.05, 0.05), "woodDark")
	for k in range(3):
		_souk_box(root, Vector3((float(k) - 1.0) * width * 0.32, -0.2, 0.9),
			Vector3(0.035, 0.22, 0.035), col_a if k != 1 else col_b, false)


func _add_souk_rug(x: float, z: float, w: float, d: float, rot_y: float,
		outer_key: String, inner_key: String, center_key: String, y: float = 0.045) -> void:
	var root := Node3D.new()
	root.name = "SoukRug"
	root.position = Vector3(x, y, z)
	root.rotation.y = rot_y
	add_child(root)
	_souk_box(root, Vector3(0.0, 0.0, 0.0), Vector3(w, 0.012, d), outer_key, false)
	_souk_box(root, Vector3(0.0, 0.008, 0.0), Vector3(w * 0.82, 0.012, d * 0.78), inner_key, false)
	_souk_box(root, Vector3(0.0, 0.016, 0.0), Vector3(w * 0.42, 0.012, d * 0.4), center_key, false)


func _add_sack_pile(x: float, z: float) -> void:
	var root := Node3D.new()
	root.name = "SoukSacks"
	root.position = Vector3(x, 0.0, z)
	add_child(root)
	var offsets := [Vector3(0.0, 0.2, 0.0), Vector3(0.62, 0.18, 0.08), Vector3(0.28, 0.5, 0.05)]
	for i in range(offsets.size()):
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.26
		mesh.height = 0.78
		mesh.radial_segments = 10
		mesh.rings = 3
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = MapMaterials.flat("sack")
		mi.position = offsets[i] + Vector3(0.0, 0.0, 0.0)
		mi.rotation = Vector3(PI * 0.5 if i < 2 else 0.25, float(i) * 0.7, 0.0)
		root.add_child(mi)


func _add_lantern_string(x: float, z: float, span: float) -> void:
	var root := Node3D.new()
	root.name = "SoukLanterns"
	root.position = Vector3(x, 3.55, z)
	add_child(root)
	_souk_box(root, Vector3(0.0, 0.0, 0.0), Vector3(span, 0.025, 0.025), "rope", false)
	for i in range(3):
		var lx := (float(i) - 1.0) * span * 0.28
		var drop := 0.22 + 0.08 * absf(float(i) - 1.0)
		_souk_box(root, Vector3(lx, -drop * 0.5, 0.0), Vector3(0.02, drop, 0.02), "rope", false)
		var body := _souk_box(root, Vector3(lx, -drop - 0.11, 0.0), Vector3(0.13, 0.17, 0.13), "lampWarm", false)
		body.name = "LanternGlow"
		_souk_box(root, Vector3(lx, -drop - 0.2, 0.0), Vector3(0.16, 0.03, 0.16), "brass", false)


func _add_souk_details(cfg: Dictionary, _half: float) -> void:
	# --- Étals de marché autour de la rue périphérique ---
	var stalls := [
		[8.0, -45.0, PI, "awningRed", "clothCream"],
		[30.5, 44.85, 0.0, "awningBlue", "clothCream"],
		[-33.0, 44.7, 0.0, "awningRed", "clothOrange"],
		[-44.75, 22.0, PI * 0.5, "awningBlue", "clothCream"],
		[44.7, -22.0, -PI * 0.5, "awningRed", "clothCream"],
	]
	for sp in stalls:
		_add_souk_stall(float(sp[0]), float(sp[1]), float(sp[2]), str(sp[3]), str(sp[4]))

	# --- Auvents colorés sur les façades des ruelles ---
	var awnings := [
		[-11.8, 2.85, -22.0, 1.0, 0.0, "awningRed", "clothCream"],
		[-11.8, 2.85, 4.0, 1.0, 0.0, "awningBlue", "clothCream"],
		[-11.8, 2.85, 24.0, 1.0, 0.0, "clothOrange", "clothCream"],
		[-8.2, 2.85, -16.5, -1.0, 0.0, "awningBlue", "clothCream"],
		[-8.2, 2.85, 18.0, -1.0, 0.0, "awningRed", "clothOrange"],
		[8.2, 2.85, -18.0, 1.0, 0.0, "clothGreen", "clothCream"],
		[8.2, 2.85, 4.5, 1.0, 0.0, "awningRed", "clothCream"],
		[11.8, 2.85, -6.0, -1.0, 0.0, "awningBlue", "clothCream"],
		[11.8, 2.85, 22.0, -1.0, 0.0, "awningRed", "clothCream"],
	]
	for aw in awnings:
		_souk_awning(Vector3(float(aw[0]), float(aw[1]), float(aw[2])),
			float(aw[3]), float(aw[4]), 1.8, str(aw[5]), str(aw[6]))

	# --- Tapis devant les étals et dans les salles de site ---
	_add_souk_rug(8.0, -43.2, 2.8, 1.8, 0.0, "rugRed", "rugGold", "rugBlue")
	_add_souk_rug(30.5, 43.0, 2.8, 1.8, 0.0, "rugBlue", "rugGold", "rugRed")
	_add_souk_rug(-33.0, 42.9, 2.8, 1.8, 0.0, "rugRed", "clothCream", "rugBlue")
	_add_souk_rug(-42.9, 22.0, 2.8, 1.8, PI * 0.5, "rugBlue", "rugGold", "rugRed")
	_add_souk_rug(42.9, -22.0, 2.8, 1.8, PI * 0.5, "rugRed", "rugGold", "rugBlue")
	for key in _site_info:
		var si: Dictionary = _site_info[key]
		_add_souk_rug(float(si["cx"]) + 4.6, float(si["cz"]) - 2.2, 3.2, 2.1, 0.25,
			"rugRed", "rugGold", "rugBlue", 0.09)
		_add_souk_rug(float(si["cx"]) - 4.4, float(si["cz"]) + 2.6, 3.0, 2.0, -0.2,
			"rugBlue", "clothCream", "rugRed", 0.09)

	# --- Jarres d'angle et sacs de marchandises ---
	var jar_spots := [
		[-45.4, -12.5], [45.2, 13.5], [-13.4, 44.4], [13.6, 44.3],
		[-13.2, -44.3], [13.4, -44.4], [45.0, -39.5], [-45.0, 39.5],
	]
	for jp in jar_spots:
		var jx: float = float(jp[0])
		var jz: float = float(jp[1])
		_souk_jar(self, Vector3(jx, 0.0, jz), 0.24, 0.62, "terracotta")
		_souk_jar(self, Vector3(jx + 0.42, 0.0, jz + 0.12), 0.17, 0.44, "terracottaDark")
		_souk_jar(self, Vector3(jx - 0.1, 0.0, jz + 0.36), 0.13, 0.34, "terracotta")
	_add_sack_pile(10.4, -45.3)
	_add_sack_pile(28.0, 45.0)
	_add_sack_pile(-35.2, 45.0)
	_add_sack_pile(-44.9, 19.5)
	_add_sack_pile(44.8, -24.8)
	_add_sack_pile(-46.0, -10.0)

	# --- Guirlandes de lanternes entre les façades des deux ruelles ---
	_add_lantern_string(-10.0, -20.0, 3.6)
	_add_lantern_string(-10.0, 14.0, 3.6)
	_add_lantern_string(10.0, -10.0, 3.6)
	_add_lantern_string(10.0, 22.0, 3.6)

	# --- Caisses et barils supplémentaires (destructibles) ---
	_add_breakable_crate(13.2, -43.2, 0.9, 0.9, 0.9, str(cfg.get("crate_mat", "crate")))
	_add_breakable_crate(-13.0, 43.3, 0.9, 0.9, 0.9, "crateDark")
	_add_breakable_crate(43.4, 12.6, 0.9, 0.9, 0.9, "crate")
	_add_breakable_crate(-43.3, -13.2, 0.9, 0.9, 0.9, "crateDark")
	_add_breakable_crate(13.3, 43.4, 0.86, 0.86, 0.86, "crate")
	_add_breakable_crate(-13.1, -43.5, 0.86, 0.86, 0.86, "crate")
	_add_barrel(26.6, -44.0, "barrelBlue")
	_add_barrel(-28.4, 44.1, "barrelRed")


## Fusionne les maillages statiques (murs, toits, corniches, sols, props
## simples) par matériau + ombre en quelques gros maillages : énorme gain de
## draw calls en GL Compatibility (des centaines de boîtes -> une vingtaine).
func _merge_static_meshes() -> void:
	var protected := {}
	for b in breakables:
		var bm: Node = b["mesh"]
		if bm is MeshInstance3D:
			protected[bm.get_instance_id()] = true
	for p in posters:
		if p != null:
			protected[p.get_instance_id()] = true
	for g in glass_panes:
		var gm: Node = g["mesh"]
		if gm is MeshInstance3D:
			protected[gm.get_instance_id()] = true
	var groups: Dictionary = {}
	for ch in get_children():
		if not (ch is MeshInstance3D):
			continue
		var mi := ch as MeshInstance3D
		if mi.mesh == null or mi.material_override == null:
			continue
		if protected.has(mi.get_instance_id()):
			continue
		if mi.name == "Ground" or mi.name.begins_with("WallPoster") or mi.name == "WindowGlass":
			continue
		if mi.mesh.get_surface_count() != 1:
			continue
		var key := "%d|%d" % [mi.material_override.get_instance_id(), int(mi.cast_shadow)]
		if not groups.has(key):
			groups[key] = {"mat": mi.material_override, "cast": mi.cast_shadow, "items": []}
		(groups[key]["items"] as Array).append(mi)
	var merged_count := 0
	for key in groups:
		var grp: Dictionary = groups[key]
		var items: Array = grp["items"]
		if items.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ok := true
		for it in items:
			var mi: MeshInstance3D = it
			st.append_from(mi.mesh, 0, mi.transform)
		var merged_mesh: ArrayMesh = null
		if ok:
			merged_mesh = st.commit()
		if merged_mesh == null:
			continue
		for it in items:
			var mi: MeshInstance3D = it
			remove_child(mi)
			mi.queue_free()
		var merged := MeshInstance3D.new()
		merged.name = "StaticBatch%d" % merged_count
		merged_count += 1
		merged.mesh = merged_mesh
		merged.material_override = grp["mat"] as Material
		merged.cast_shadow = int(grp["cast"]) as GeometryInstance3D.ShadowCastingSetting
		add_child(merged)


func update_doors(pos: Vector3, dt: float) -> void:
	for d in doors:
		var dx: float = pos.x - float(d["cx"])
		var dz: float = pos.z - float(d["cz"])
		var dy: float = pos.y - float(d["base_y"])
		var near_y := dy >= -1.4 and dy <= 3.2
		var dist := sqrt(dx * dx + dz * dz) if near_y else INF
		var want := 1 if dist < DOOR_TRIGGER_DIST else 0
		if want == 1 and dist < DOOR_TRIGGER_DIST:
			if bool(d["along_x"]):
				d["sign"] = 1.0 if dz >= 0.0 else -1.0
			else:
				d["sign"] = -1.0 if dx >= 0.0 else 1.0
		var prev_want: int = int(d["want"])
		d["want"] = want
		d["target"] = float(want)
		if want == 1 and prev_want == 0:
			door_opened.emit(Vector3(float(d["cx"]), float(d["base_y"]) + 1.15, float(d["cz"])))
		var cur: float = float(d["open"])
		var tgt: float = float(d["target"])
		if cur != tgt:
			var diff := tgt - cur
			cur += signf(diff) * minf(absf(diff), dt * DOOR_OPEN_SPEED)
			d["open"] = cur
			_apply_door_angle(d)


func _apply_door_angle(d: Dictionary) -> void:
	var along_x: bool = bool(d["along_x"])
	var ang: float = float(d["open"]) * float(d["sign"]) * (-PI * 0.55 if along_x else PI * 0.55)
	if absf(ang - float(d["last_angle"])) < 0.0005:
		return
	d["last_angle"] = ang
	var pivot: Node3D = d["pivot"]
	pivot.rotation.y = ang + (0.0 if along_x else -PI * 0.5)


# ===========================================================================
# Blocs et salles de site (arenas.js)
# ===========================================================================
func _arena_build_block(cfg: Dictionary, cell: Dictionary) -> void:
	var key := "%d,%d" % [int(cell["col"]), int(cell["row"])]
	var doors_spec: String = str((cfg["doors"] as Dictionary).get(key, ""))
	var margin := 0.35
	var w: float = maxf(4.0, float(cell["w"]) - margin * 2.0)
	var d: float = maxf(4.0, float(cell["d"]) - margin * 2.0)
	var cx: float = float(cell["cx"])
	var cz: float = float(cell["cz"])
	var hsh := _arena_hash(int(cell["col"]), int(cell["row"]), int(cfg["seed"]))
	var walls: Array = cfg["walls"]
	var heights: Array = cfg["heights"]
	var wall_key: String = str(walls[hsh % walls.size()])
	var h: float = float(heights[(hsh >> 5) % heights.size()])
	var openings := {"s": [], "n": [], "w": [], "e": []}
	var sides := ["s", "n", "w", "e"]
	for si in range(4):
		var side: String = sides[si]
		var along_x: bool = side == "s" or side == "n"
		var dim: float = w if along_x else d
		var at: float = cx if along_x else cz
		if doors_spec.find(side) != -1:
			openings[side].append(_door_op(at, float(cfg.get("door_w", 2.2))))
		elif dim >= 5.4:
			var want_window: bool = doors_spec.length() > 0 or ((hsh >> (si + 8)) & 1) == 0
			if want_window:
				openings[side].append(_win_op(at, 2.0))
	_block_info[key] = {
		"cx": cx, "cz": cz, "w": w, "d": d, "h": h,
		"x0": cx - w * 0.5, "x1": cx + w * 0.5,
		"z0": cz - d * 0.5, "z1": cz + d * 0.5,
		"roof_y": h + 0.3,
		"has_doors": doors_spec != "",
		"hsh": hsh,
	}
	_room_shell(cx, cz, w, d, h, wall_key, openings, {"tag": "arena_block"})
	if doors_spec != "":
		_add_ceiling_lamp(cx, cz, h - 0.2)
		_add_breakable_crate(cx - w * 0.5 + 1.6, cz - d * 0.5 + 1.6, 1.0, 1.0, 1.0, str(cfg.get("crate_mat", "crate")))


func _arena_build_site_room(cfg: Dictionary, cell: Dictionary, _site_id: String) -> void:
	var margin := 0.35
	var w: float = float(cell["w"]) - margin * 2.0
	var d: float = float(cell["d"]) - margin * 2.0
	var cx: float = float(cell["cx"])
	var cz: float = float(cell["cz"])
	var h: float = float(cfg.get("site_h", 4.4))
	var dw: float = float(cfg.get("site_door_w", 2.8))
	var openings := {
		"w": [_door_op(cz, dw)],
		"e": [_door_op(cz, dw)],
		"s": [_win_op(cx, 2.0)] if w >= 5.4 else [],
		"n": [_win_op(cx, 2.0)] if w >= 5.4 else [],
	}
	_room_shell(cx, cz, w, d, h, str(cfg.get("site_wall", "wallAccent")), openings, {"tag": "arena_site"})
	_site_info["%d,%d" % [int(cell["col"]), int(cell["row"])]] = {
		"cx": cx, "cz": cz, "w": w, "d": d, "h": h,
		"x0": cx - w * 0.5, "x1": cx + w * 0.5,
		"z0": cz - d * 0.5, "z1": cz + d * 0.5,
		"roof_y": h + 0.3,
	}
	_add_ceiling_lamp(cx - minf(3.2, w * 0.25), cz, h - 0.2)
	_add_ceiling_lamp(cx + minf(3.2, w * 0.25), cz, h - 0.2)
	# Caisses de couverture dans les angles (centre et axe des portes dégagés)
	var ox: float = maxf(2.4, w * 0.5 - 1.8)
	var oz: float = maxf(2.4, d * 0.5 - 1.8)
	var crate_mat: String = str(cfg.get("crate_mat", "crate"))
	_add_breakable_crate(cx - ox, cz - oz, 1.05, 1.05, 1.05, crate_mat)
	_add_breakable_crate(cx + ox, cz + oz, 1.05, 1.05, 1.05, "crateDark")
	_add_breakable_crate(cx - maxf(1.4, ox - 1.15), cz + oz, 0.95, 0.95, 0.95, crate_mat)


# ===========================================================================
# Props (props.js / structures.js)
# ===========================================================================
func _add_breakable_crate(x: float, z: float, w: float = 1.1, h: float = 1.1,
		d: float = 1.1, mat_key: String = "crate", base_y: float = 0.0) -> void:
	# Caisse destructible : maillage seul + collider dédié (corps séparé pour
	# pouvoir être retiré au bris) + entrée radar.
	var mi := _add_box(x, base_y, z, w, h, d, mat_key, {"collide": false, "tag": "breakable"})
	if base_y < 2.2:
		radar_walls.append({
			"x": x - w * 0.5, "z": z - d * 0.5, "w": w, "d": d, "kind": "crate",
		})
	var idx := breakables.size()
	var body := StaticBody3D.new()
	body.name = "BreakableCrate%d" % idx
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(x, base_y + h * 0.5, z)
	var shape := BoxShape3D.new()
	shape.size = Vector3(w, h, d)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.set_meta("breakable_index", idx)
	body.set_meta("breakable_kind", "crate")
	add_child(body)
	breakables.append({
		"id": idx, "kind": "crate", "mat_key": mat_key, "mesh": mi, "body": body, "shape": cs,
		"center": Vector3(x, base_y + h * 0.5, z), "size": Vector3(w, h, d), "down": false,
	})


func _add_barrel(x: float, z: float, color_key: String = "barrelRed") -> void:
	var root := Node3D.new()
	root.name = "Barrel"
	root.position = Vector3(x, 0.0, z)
	add_child(root)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.42
	cyl.bottom_radius = 0.42
	cyl.height = 1.18
	cyl.radial_segments = 16
	cyl.rings = 1
	var mesh := MeshInstance3D.new()
	mesh.mesh = cyl
	mesh.material_override = MapMaterials.flat(color_key)
	mesh.position = Vector3(0.0, 0.59, 0.0)
	root.add_child(mesh)

	var torus := TorusMesh.new()
	torus.inner_radius = 0.405
	torus.outer_radius = 0.455
	torus.rings = 16
	torus.ring_segments = 6
	var ring_mat := MapMaterials.flat("metal")
	for ry in [0.22, 0.59, 0.96]:
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = ring_mat
		ring.position = Vector3(0.0, float(ry), 0.0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)

	var idx := breakables.size()
	var body := StaticBody3D.new()
	body.name = "BreakableBarrel%d" % idx
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = Vector3(x, 0.59, z)
	var shape := CylinderShape3D.new()
	shape.radius = 0.42
	shape.height = 1.18
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.set_meta("breakable_index", idx)
	body.set_meta("breakable_kind", "barrel")
	add_child(body)
	breakables.append({
		"id": idx, "kind": "barrel", "mat_key": color_key, "mesh": root, "body": body, "shape": cs,
		"center": Vector3(x, 0.59, z), "size": Vector3(0.84, 1.18, 0.84), "down": false,
	})


## Caisse / baril touché par une balle : masqué, collision coupée, débris
## (pool dans arena.gd) et son via le signal breakable_destroyed.
func break_breakable(index: int, hit_pos: Vector3, normal: Vector3 = Vector3.ZERO) -> bool:
	if index < 0 or index >= breakables.size():
		return false
	var b: Dictionary = breakables[index]
	if bool(b["down"]):
		return false
	b["down"] = true
	var mesh: Node3D = b["mesh"]
	if is_instance_valid(mesh):
		mesh.visible = false
	var body: StaticBody3D = b["body"]
	if is_instance_valid(body):
		body.collision_layer = 0
	var cs: CollisionShape3D = b["shape"]
	if is_instance_valid(cs):
		cs.set_deferred("disabled", true)
	breakable_destroyed.emit(hit_pos, str(b["kind"]), str(b["mat_key"]))
	return true


func _arena_add_theme_props(cfg: Dictionary, half: float) -> void:
	# Thème Sable II (seed 11) : caisses, barils, voitures et palmiers.
	var sw: float = float(cfg["street_w"])
	var lanes_x: Array = (cfg["lanes_x"] as Array).duplicate()
	lanes_x.sort()
	var lanes_z: Array = (cfg["lanes_z"] as Array).duplicate()
	lanes_z.sort()
	var off := sw * 0.5 - 0.48
	var corners := [
		[0, 0, 1, 1, "crate", "crate"],
		[1, 1, -1, -1, "crate", "crateDark"],
		[2, 1, 1, -1, "crate", "crate"],
		[3, 2, -1, 1, "crate", "crateDark"],
		[1, 3, 1, 1, "crate", "crateDark"],
		[2, 3, -1, -1, "crate", "crate"],
		[0, 2, 1, -1, "barrel", "barrelRed"],
		[3, 1, -1, 1, "barrel", "barrelBlue"],
	]
	for c in corners:
		var xi: int = int(c[0])
		var zi: int = int(c[1])
		if xi < 0 or xi >= lanes_x.size() or zi < 0 or zi >= lanes_z.size():
			continue
		var x: float = float(lanes_x[xi]) + float(c[2]) * off
		var z: float = float(lanes_z[zi]) + float(c[3]) * off
		if str(c[4]) == "barrel":
			_add_barrel(x, z, str(c[5]))
		else:
			_add_breakable_crate(x, z, 0.82, 0.9, 0.82, str(c[5]))

	_add_model_car("car_taxi", -37.0, -46.8, true)
	_add_model_car("car_suv", 37.0, 46.8, true)
	_add_tree(-46.4, 0.0, "palm", 4.6)
	_add_tree(46.4, 0.0, "palm", 4.6)

	# Petits amas de caisses aux coins de la rue périphérique
	var corner_mat: String = str(cfg.get("crate_mat", "crate"))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_breakable_crate(float(sx) * (half - 1.55), float(sz) * (half - 1.55), 0.85, 0.9, 0.85, corner_mat)


func _add_tree(x: float, z: float, key: String = "palm", target_h: float = 4.4, base_y: float = 0.0) -> void:
	var rot := fmod(x * 0.37 + z * 0.61, TAU)
	var info := _spawn_prop(key, x, base_y, z, target_h, rot)
	if info.is_empty():
		return
	var col_h: float = minf(2.4, target_h * 0.6)
	_add_collider(Vector3(x, base_y + col_h * 0.5, z), Vector3(0.6, col_h, 0.6), Basis.IDENTITY, "wood")


func _add_model_car(key: String, x: float, z: float, along_x: bool = false, base_y: float = 0.0) -> void:
	# Taille réelle du modèle GLB (voitures détaillées modélisées en mètres) :
	# target_h = 0 => aucune normalisation, échelle 1:1 crédible face au joueur.
	var rot := PI * 0.5 if along_x else 0.0
	var info := _spawn_prop(key, x, base_y, z, 0.0, rot)
	if info.is_empty():
		return
	var sz: Vector3 = info["size"]
	var wx: float = sz.z if along_x else sz.x
	var wz: float = sz.x if along_x else sz.z
	var top: float = maxf(0.15, sz.y)
	_add_collider(
		Vector3(x, base_y + top * 0.5, z),
		Vector3(maxf(0.3, wx), top, maxf(0.3, wz)), Basis.IDENTITY, "metal"
	)


## Charge un modèle GLB de props, le normalise (hauteur cible, centré au sol)
## puis le place. Reprend _addPropModel de props.js.
func _spawn_prop(model_key: String, x: float, base_y: float, z: float,
		target_h: float, rot_y: float) -> Dictionary:
	var rel: String = str(PROP_PATHS.get(model_key, ""))
	if rel == "":
		return {}
	var path := MODEL_BASE + rel
	if not ResourceLoader.exists(path):
		push_warning("ArenaBuilder : modèle introuvable " + path)
		return {}
	var packed := load(path) as PackedScene
	if packed == null:
		return {}
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return {}

	var raw := _combined_aabb(inst)
	if raw.size.y <= 0.0001:
		inst.queue_free()
		return {}
	# target_h <= 0 : conserve l'échelle native du modèle (voitures en mètres).
	var s := 1.0 if target_h <= 0.0 else target_h / raw.size.y
	var center := raw.get_center()
	# Normalisation : centre X/Z au pivot, base à y = 0, hauteur = target_h.
	# (On enveloppe dans un Node3D pour ne pas écraser le transform racine du GLB.)
	var holder := Node3D.new()
	holder.scale = Vector3(s, s, s)
	holder.position = Vector3(-center.x * s, -raw.position.y * s, -center.z * s)
	holder.add_child(inst)

	var wrapper := Node3D.new()
	wrapper.position = Vector3(x, base_y, z)
	wrapper.rotation.y = rot_y
	wrapper.add_child(holder)
	add_child(wrapper)
	return {"wrapper": wrapper, "size": raw.size * s}


## Cherche un MeshInstance3D par nom dans le sous-arbre et renvoie [mesh, transform]
## relatif au parent `root` (transform locale cumulée depuis les enfants de root).
func _find_mesh_local(root: Node3D, name_part: String) -> Array:
	var stack: Array = []
	for c in root.get_children():
		stack.append([c, Transform3D.IDENTITY])
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var px: Transform3D = item[1]
		var local := px
		if n is Node3D:
			local = px * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null \
				and str(n.name).to_lower().contains(name_part):
			return [n, local]
		for ch in n.get_children():
			stack.append([ch, local])
	return []


## Texte pochoir militaire blanc sur la bande contreplaqué (panneaux bois) du
## comptoir : « TACTICAL ARMORY » / « // AUTHORIZED PERSONNEL ONLY », centré
## sur la face avant réelle des panneaux (police Stencil, repli Impact).
func _add_shop_wood_stencil(wrapper: Node3D) -> void:
	if wrapper == null:
		return
	var found := _find_mesh_local(wrapper, "oak")
	if found.is_empty():
		return
	var mi := found[0] as MeshInstance3D
	var xf := found[1] as Transform3D
	var aabb := xf * mi.mesh.get_aabb()
	var front_z := aabb.position.z
	var fmin_y := 1e9
	var fmax_y := -1e9
	var fmin_x := 1e9
	var fmax_x := -1e9
	for surf in range(mi.mesh.get_surface_count()):
		var arr := mi.mesh.surface_get_arrays(surf)
		if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for v in verts:
			var p: Vector3 = xf * v
			if absf(p.z - front_z) < 0.02:
				fmin_y = minf(fmin_y, p.y)
				fmax_y = maxf(fmax_y, p.y)
				fmin_x = minf(fmin_x, p.x)
				fmax_x = maxf(fmax_x, p.x)
	if fmax_y - fmin_y < 0.08:
		fmin_y = aabb.position.y + aabb.size.y * 0.10
		fmax_y = aabb.position.y + aabb.size.y * 0.48
		fmin_x = aabb.position.x
		fmax_x = aabb.position.x + aabb.size.x
	# La face avant du mesh « oak veneer » couvre le plateau + la bande basse :
	# on garde la partie bois (bande basse sous le plateau).
	var band_top := minf(fmax_y, aabb.position.y + aabb.size.y * 0.80)
	var band_bot := fmin_y
	# si la face avant inclut le plateau (haut), on borne la bande à ~0.5 m
	if band_top - band_bot > 0.62:
		band_bot = band_top - 0.55
	var cx := (fmin_x + fmax_x) * 0.5
	var cy := (band_bot + band_top) * 0.5
	var band_h := maxf(0.2, band_top - band_bot)
	var band_w := maxf(0.5, fmax_x - fmin_x)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Stencil", "Black Ops One", "Impact", "Bahnschrift", "Arial Black", "Segoe UI", "sans-serif"])
	font.font_weight = 800
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var white := Color("#f5f2e6")
	var edge := Color(0.04, 0.04, 0.03, 0.7)
	# Ligne 1 : TACTICAL ARMORY (grand, centré)
	var line1 := Label3D.new()
	line1.name = "ShopWoodStencil1"
	line1.text = "TACTICAL ARMORY"
	line1.font = font
	line1.font_size = 64
	line1.pixel_size = (band_w * 0.56) / (64.0 * 7.6)
	line1.modulate = white
	line1.outline_modulate = edge
	line1.outline_size = 12
	line1.shaded = false
	line1.double_sided = true
	line1.position = Vector3(cx, cy + band_h * 0.14, front_z - 0.008)
	line1.rotation = Vector3(0.0, PI, 0.0)
	wrapper.add_child(line1)
	# Ligne 2 : // AUTHORIZED PERSONNEL ONLY (plus petit, centré dessous)
	var line2 := Label3D.new()
	line2.name = "ShopWoodStencil2"
	line2.text = "// AUTHORIZED PERSONNEL ONLY"
	line2.font = font
	line2.font_size = 64
	line2.pixel_size = (band_w * 0.80) / (64.0 * 15.4)
	line2.modulate = Color("#f5f2e6", 0.96)
	line2.outline_modulate = edge
	line2.outline_size = 10
	line2.shaded = false
	line2.double_sided = true
	line2.position = Vector3(cx, cy - band_h * 0.16, front_z - 0.008)
	line2.rotation = Vector3(0.0, PI, 0.0)
	wrapper.add_child(line2)


## Repeint le comptoir de service (shop-service.glb) en style militaire :
## multiplie les textures d'origine par une palette olive / vert armée / acier
## sombre et transforme les écrans en terminaux verts.
func _militaryize_shop(root: Node3D) -> void:
	if root == null:
		return
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var nm := (str(mi.name) + " " + str(mi.get_parent().name if mi.get_parent() != null else "")).to_lower()
		for surf in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(surf)
			if not (mat is StandardMaterial3D):
				continue
			var src := mat as StandardMaterial3D
			var m := src.duplicate() as StandardMaterial3D
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			if nm.contains("screen") or nm.contains("glass"):
				# Terminal militaire : vitre sombre + lueur verte
				m.albedo_color = Color(0.08, 0.14, 0.08)
				m.metallic = 0.35
				m.roughness = 0.15
				m.emission_enabled = true
				m.emission = Color(0.22, 0.85, 0.38)
				m.emission_energy_multiplier = 0.55
			elif nm.contains("oak") or nm.contains("top"):
				m.albedo_color = Color(0.42, 0.46, 0.29)  # olive drab (plateau)
				m.metallic = 0.05
				m.roughness = 0.62
			elif nm.contains("fascia") or nm.contains("plinth") or nm.contains("dark grey") or nm.contains("black plastic"):
				m.albedo_color = Color(0.20, 0.23, 0.18)  # vert armée sombre
				m.metallic = 0.10
				m.roughness = 0.68
			elif nm.contains("aluminium") or nm.contains("frame") or nm.contains("stand") or nm.contains("puck"):
				m.albedo_color = Color(0.27, 0.29, 0.27)  # acier canon
				m.metallic = 0.45
				m.roughness = 0.42
			else:
				m.albedo_color = Color(0.50, 0.52, 0.37)  # kaki clair (panneaux / caisses)
				m.metallic = 0.04
				m.roughness = 0.72
			mi.set_surface_override_material(surf, m)


## Marquage pochoir militaire blanc sur la caisse de largage de loadout
## (faces avant/arrière + dessus), style armée US en anglais.
func _add_crate_stencil(wrapper: Node3D, size: Vector3) -> void:
	if wrapper == null:
		return
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI", "Arial", "sans-serif"])
	font.font_weight = 800
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var white := Color("#f5f2e6")
	var edge := Color(0.05, 0.05, 0.04, 0.55)
	var w := maxf(0.2, size.x)
	var h := maxf(0.2, size.y)
	var d := maxf(0.2, size.z)
	var px := 0.0021 * (w / 1.5)
	# Faces verticales (locale +Z = face avant, -Z = face arrière)
	for side in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.name = "CrateStencil"
		lbl.text = "LOADOUT DROP"
		lbl.font = font
		lbl.font_size = 64
		lbl.pixel_size = px
		lbl.modulate = white
		lbl.outline_modulate = edge
		lbl.outline_size = 8
		lbl.shaded = false
		lbl.double_sided = true
		lbl.position = Vector3(0.0, h * 0.55, side * (d * 0.5 + 0.008))
		lbl.rotation = Vector3(0.0, 0.0 if side > 0.0 else PI, 0.0)
		wrapper.add_child(lbl)
		var sub := Label3D.new()
		sub.name = "CrateStencilSub"
		sub.text = "SUPPLY  ·  MIL-SPEC"
		sub.font = font
		sub.font_size = 40
		sub.pixel_size = px
		sub.modulate = Color("#f5f2e6", 0.92)
		sub.outline_modulate = edge
		sub.outline_size = 6
		sub.shaded = false
		sub.double_sided = true
		sub.position = Vector3(0.0, h * 0.30, side * (d * 0.5 + 0.008))
		sub.rotation = Vector3(0.0, 0.0 if side > 0.0 else PI, 0.0)
		wrapper.add_child(sub)
	# Dessus de la caisse
	var top := Label3D.new()
	top.name = "CrateStencilTop"
	top.text = "LOADOUT DROP"
	top.font = font
	top.font_size = 64
	top.pixel_size = px * 1.05
	top.modulate = white
	top.outline_modulate = edge
	top.outline_size = 8
	top.shaded = false
	top.double_sided = true
	top.position = Vector3(0.0, h + 0.008, 0.0)
	top.rotation = Vector3(-PI * 0.5, 0.0, PI)
	wrapper.add_child(top)


## Coffre à loot (storage-chest.glb) avec couvercle animé (LootChest) : les
## maillages « Chest lid » basculent autour de la charnière arrière quand le
## joueur s'approche. Décoratif (aucun collider) en attendant le butin.
func _add_loot_chest(x: float, z: float, rot_y: float) -> LootChest:
	var chest := LootChest.new()
	chest.name = "LootChest%d" % _loot_chest_count
	_loot_chest_count += 1
	chest.position = Vector3(x, 0.0, z)
	chest.rotation.y = rot_y
	add_child(chest)
	var rel: String = str(PROP_PATHS.get("storage_chest", ""))
	var path := MODEL_BASE + rel
	if rel == "" or not ResourceLoader.exists(path):
		return chest
	var packed := load(path) as PackedScene
	if packed == null:
		return chest
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return chest
	var raw := _combined_aabb(inst)
	if raw.size.y <= 0.0001:
		inst.queue_free()
		return chest
	var s := 0.72 / raw.size.y
	var center := raw.get_center()
	var holder := Node3D.new()
	holder.scale = Vector3(s, s, s)
	holder.position = Vector3(-center.x * s, -raw.position.y * s, -center.z * s)
	holder.add_child(inst)
	chest.add_child(holder)
	var lids: Array = []
	var body_top := 0.0
	var lid_z_max := -1e9
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D) or (n as MeshInstance3D).mesh == null:
			continue
		var mi := n as MeshInstance3D
		var a: AABB = mi.mesh.get_aabb()
		if str(mi.name).begins_with("Chest lid"):
			lids.append(mi)
			lid_z_max = maxf(lid_z_max, a.position.z + a.size.z)
		else:
			body_top = maxf(body_top, a.position.y + a.size.y)
	var hinge := Vector3(0.0, body_top, lid_z_max)
	chest.setup(lids, hinge, 1.78)
	var gl := OmniLight3D.new()
	gl.name = "LootGlow"
	gl.position = Vector3(0.0, (body_top + 0.16) * s, 0.0)
	gl.light_color = Color(1.0, 0.82, 0.45)
	gl.light_energy = 0.0
	gl.omni_range = 1.5
	gl.shadow_enabled = false
	gl.visible = false
	chest.add_child(gl)
	chest.glow = gl
	loot_chests.append(chest)
	# Marquage militaire blanc en anglais sur les faces avant/arrière.
	var cw := maxf(0.2, raw.size.x * s)
	var ch := 0.72
	var cd := maxf(0.2, raw.size.z * s)
	_add_chest_stencil(chest, cw, ch, cd)
	return chest


## Texte pochoir militaire blanc en anglais sur le coffre à loot (faces
## avant / arrière), même style que la caisse de largage de loadout.
func _add_chest_stencil(chest: Node3D, w: float, h: float, d: float) -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI", "Arial", "sans-serif"])
	font.font_weight = 800
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var white := Color("#f5f2e6")
	var edge := Color(0.03, 0.03, 0.03, 0.6)
	var px := 0.0016 * (w / 0.8)
	for side in [1.0, -1.0]:
		var lbl := Label3D.new()
		lbl.name = "ChestStencil"
		lbl.text = "FIELD SUPPLY"
		lbl.font = font
		lbl.font_size = 64
		lbl.pixel_size = px
		lbl.modulate = white
		lbl.outline_modulate = edge
		lbl.outline_size = 8
		lbl.shaded = false
		lbl.double_sided = true
		lbl.position = Vector3(0.0, h * 0.54, side * (d * 0.5 + 0.008))
		lbl.rotation = Vector3(0.0, 0.0 if side > 0.0 else PI, 0.0)
		chest.add_child(lbl)
		var sub := Label3D.new()
		sub.name = "ChestStencilSub"
		sub.text = "MILITARY CHEST"
		sub.font = font
		sub.font_size = 40
		sub.pixel_size = px
		sub.modulate = Color("#f5f2e6", 0.92)
		sub.outline_modulate = edge
		sub.outline_size = 6
		sub.shaded = false
		sub.double_sided = true
		sub.position = Vector3(0.0, h * 0.27, side * (d * 0.5 + 0.008))
		sub.rotation = Vector3(0.0, 0.0 if side > 0.0 else PI, 0.0)
		chest.add_child(sub)


func _combined_aabb(root: Node, parent_xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var has_value := false
	var result := AABB()
	var stack: Array = [[root, parent_xform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var px: Transform3D = item[1]
		var local := px
		if n is Node3D:
			local = px * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var a: AABB = local * (n as MeshInstance3D).mesh.get_aabb()
			if not has_value:
				result = a
				has_value = true
			else:
				result = result.merge(a)
		for child in n.get_children():
			stack.append([child, local])
	return result
