class_name Player
extends CharacterBody3D
## Contrôleur FPS — portage de js/game/player.js.
## Déplacement (course, sprint, sprint tactique double-Shift, marche tactique,
## accroupi, glissade, saut), vue souris, arme M4A1 hitscan avec recul,
## dispersion, rechargement, viseur (ADS), sons et viewmodel GLB.

signal ammo_changed(mag: int, reserve: int)
signal reload_changed(active: bool)
signal weapon_fired
signal weapon_changed(id: String, slot_name: String)

# Viewmodel — placements exacts du web (WeaponViewModel.js / WeaponModels.js) :
# root animé (hanche → ADS) + maquette M4A1 placée au preset « rifle ».
const GUN_VIEW_LENGTH := 0.86
## FOV de référence du viewmodel : l'arme garde sa place/taille écran d'origine
## quelle que soit la FOV choisie dans les Paramètres.
const VIEWMODEL_BASE_FOV := 72.0
const VIEWMODEL_HIP_FOV := 72.0
const GUN_ROOT_HIP := Vector3(0.18, -0.15, -0.30)
const GUN_ROOT_ADS := Vector3(0.02, -0.115, -0.32)
const GUN_PRESET_POS := Vector3(0.14, -0.15, -0.34)
const ADS_SIGHT_Z := -0.32
const MOUSE_SENS_BASE := 0.0021
const MAX_IMPACTS := 64
const SHELL_POOL_SIZE := 36
const WALL_BLOCK_DIST := 1.35
const WALL_BLOCK_MIN := 0.72
const WALL_BLOCK_POS := Vector3(0.15, -0.21, 0.03)
const WALL_BLOCK_PITCH := 1.15
const PUFF_POOL_SIZE := 72

var cfg: Dictionary = {}
var weapon: Dictionary = {}
# Loadout d'entraînement : arme principale (slot 1) + secondaire (slot 2)
var slots := {"primary": "ar_m4a1", "secondary": "usp"}
## Loadout du profil actif à appliquer au démarrage (renseigné par l'arène avant
## l'ajout au tree ; vide = loadout de départ de weapons.json).
var loadout_override: Dictionary = {}
var active_slot := "primary"
var ammo_state: Dictionary = {}
var infinite_ammo := true
var silencer := false
# Équipements létal / tactique actifs (ids d'ExplosivesData, choisis dans la
# boutique d'entraînement ou le loadout du lobby).
var lethal_id := "he"
var tactical_id := "flash"

# --- État joueur -----------------------------------------------------------
var yaw := 0.0
var pitch := 0.0
var recoil_pitch := 0.0
var recoil_yaw := 0.0
var _recoil_recover_delay := 0.0
var _recoil_shot_index := 0
var _recoil_h_side := 1.0
var _vm_recoil_yaw := 0.0
var health := GameSettings.PLAYER_MAX_HEALTH
var max_health := GameSettings.PLAYER_MAX_HEALTH
var armor := 0.0
var plates := 0
var money := int(GameSettings.GAME["br_start_money"])
var kills := 0
var deaths := 0
var alive := true
var spawn_point := Vector3.ZERO
var sites: Array = []

# --- Mouvement -------------------------------------------------------------
var crouching := false
var tactical_walk := false
var sprinting := false
var tactical_sprint := false
var tac_sprint_active := false
var tac_sprint_stamina := 5.0
var tac_sprint_exhausted := false
var _last_sprint_tap_ms := -1e9
var _tac_sprint_source := "key"
var gp_crouch_toggle := false
var pad_move := Vector2.ZERO
var pad_mag := 0.0
var _gp_device := -1
var _gp_look_calibrated := false
var _gp_look_bias := Vector2.ZERO
var _slide_timer := 0.0
var _slide_cooldown := 0.0
var _slide_vx := 0.0
var _slide_vz := 0.0
var _eye_height := 1.65
var _step_dist := 0.0
var _bob_time := 0.0

# --- Arme ------------------------------------------------------------------
var mag := 30
var reserve := 90
var fire_cooldown := 0.0
var reload_timer := 0.0
var _shell_reload_active := false
var _shell_reload_total := 0
var _shell_reload_done := 0
var _shell_reload_elapsed := 0.0
var _shell_reload_interval := 0.0
## Cartouches insérées depuis le début du rechargement courant (shotgun).
var reload_shells_inserted := 0
var ads := false
var _aim_t := 0.0
var _fire_bloom := 0.0   # spreadExtra (radians, 0..0.04) comme le web
var _moving_input := false
var _sway := Vector2.ZERO
var _vm_recoil_z := 0.0
var _vm_recoil_pitch := 0.0
var _flash_timer := 0.0
var _flash_max := 0.06
var _flash_star_mat: StandardMaterial3D
var _flash_core_mat: StandardMaterial3D
var _eject_local := Vector3.ZERO
var _shells: Array = []          # pool de 36 douilles recyclées
var _shell_cursor := 0
var _shell_mesh: CylinderMesh
var _shell_mat: StandardMaterial3D

# --- Visée (ADS centrée style CoD : œilleton point rouge au centre écran) ---
var _gun_top_y := 0.0245
var _sight_local := Vector3(GUN_PRESET_POS.x, 0.075, GUN_PRESET_POS.z + 0.12)
var _ads_root := GUN_ROOT_ADS
var _optic: Node3D
var _bolt_node: MeshInstance3D
var _bolt_base := Vector3.ZERO
var _bolt_travel := 0.04
var _bolt_kick := 0.0
var _vm_shake := 0.0
var _vm_shake_time := 0.0
var _wall_block := 0.0

# --- Réglage viewmodel (hot-reload JSON + souris en jeu, F6/F5/F7) ----------
var tuning_mode := false
var tuning_preview_ads := false
## Lab de réglage : matériaux unis sans textures (arme + bras), démarrage rapide.
var simple_viewmodel := false
var _tuning_raw: Dictionary = {}
var _tuning_loaded := false
var _sight_local_base := Vector3.ZERO
var _ads_root_base := GUN_ROOT_ADS
var _ads_scope_base := false
var _ads_sight_z_base := ADS_SIGHT_Z
var _ads_fov_override := -1.0
var _tuning_applied_mode := ""

# --- Échelles / hissage (player.js : climbLadder, mantle) ------------------
var climb_ladder_id := -1
var ladder_cooldown := 0.0
var ladder_climb_dir := 0
var climb_dist := 0.0
var mantle_timer := 0.0
var mantle_duration := 0.32
var mantle_from := Vector3.ZERO
var mantle_to := Vector3.ZERO
var mantle_ladder_id := -1

# --- Nœuds -----------------------------------------------------------------
var head: Node3D
var camera: Camera3D
var gun_root: Node3D
var gun_wrap: Node3D
# Passe viewmodel dediee (camera FOV fixe, calque 2)
var _vm_layer: CanvasLayer
var _vm_display: TextureRect
var _vm_viewport: SubViewport
var _vm_camera: Camera3D
## Repère écran du tuner : centre de l'arme dans le repère de gun_root.
var _vm_anchor_local := Vector3.ZERO
var muzzle_flash: Node3D
var flash_light: OmniLight3D
var _muzzle_local := Vector3(0.0, 0.0, -0.4)
var shoot_sfx: AudioStreamPlayer
var reload_sfx: AudioStreamPlayer
var step_sfx: AudioStreamPlayer
var impact_sfx: AudioStreamPlayer
var mech_sfx: AudioStreamPlayer
var _mech_streams: Dictionary = {}
var jump_sfx: AudioStreamPlayer
var slide_sfx: AudioStreamPlayer
var ladder_sfx: AudioStreamPlayer

var _step_streams_sand: Array[AudioStream] = []
var _step_streams_stone: Array[AudioStream] = []
var _impacts: Array[MeshInstance3D] = []   # pool de 64 impacts recyclés
var _impact_cursor := 0
var _impact_count := 0
var _impact_quad: QuadMesh
var _impact_mat: StandardMaterial3D
var _puff_pool: Array = []
var _puff_mats: Array[StandardMaterial3D] = []
var _puff_mesh: BoxMesh
var _puff_cursor := 0


func _ready() -> void:
	cfg = GameSettings.GAME
	slots = GameData.starting_loadout().duplicate()
	_apply_loadout_override()
	active_slot = "primary"
	weapon = GameSettings.weapons()[str(slots[active_slot])]
	_init_ammo_state()
	add_to_group("player")
	collision_layer = 1
	collision_mask = 1
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.25
	_eye_height = float(cfg["player_eye_height"])
	tac_sprint_stamina = float(cfg["tac_sprint_duration"])
	mag = int(weapon["mag_size"])
	reserve = int(weapon["reserve_ammo"])
	_build_body()
	_build_audio()
	_build_flash_assets()
	_load_viewmodel_tuning_file()
	_build_viewmodel()
	_build_impact_assets()
	_apply_look()


func setup_arena(spawn_pos: Vector3, spawn_yaw: float, arena_sites: Array) -> void:
	spawn_point = spawn_pos
	global_position = spawn_pos + Vector3(0.0, 0.05, 0.0)
	yaw = spawn_yaw
	pitch = 0.0
	sites = arena_sites
	rotation.y = yaw
	_apply_look()


# ===========================================================================
# Réglage viewmodel : JSON hot-reload (F5) + placement souris (F6/F7)
# ===========================================================================
const TUNING_PATH := "res://data/viewmodel_tuning.json"


func _default_tuning_raw() -> Dictionary:
	return {
		"schema": 1,
		"_doc": "F5 recharge ce fichier pour l'arme en cours, F6 mode réglage simple de l'arme, F7 sauvegarde. Sections hip / ads séparées par arme : weapon_offset (x droite/gauche, y haut/bas, z avant/arrière), weapon_pitch/yaw/roll_deg, weapon_scale ; sight_offset, ads_sight_z, ads_fov dans ads (placement auto de la visée, optionnel). Offsets en mètres, rotations en degrés. 'base' = dernier réglage sauvegardé (copié aux armes sans réglage propre quand on les édite), 'weapons' = réglages sauvegardés par arme.",
		"defaults": {
			"weapon_offset": [0.0, 0.0, 0.0],
			"weapon_pitch_deg": 0.0,
			"weapon_yaw_deg": 0.0,
			"weapon_roll_deg": 0.0,
			"weapon_scale": 1.0,
			"sight_offset": [0.0, 0.0, 0.0],
			"ads_sight_z": null,
			"ads_fov": null,
		},
		"base": {"hip": {}, "ads": {}},
		"weapons": {},
	}


func _entry_has_tuning(w_v: Variant) -> bool:
	if not (w_v is Dictionary):
		return false
	for k in (w_v as Dictionary):
		if k == "hip" or k == "ads":
			var sec: Variant = (w_v as Dictionary)[k]
			if sec is Dictionary and not (sec as Dictionary).is_empty():
				return true
		else:
			return true
	return false


func _ensure_tuning_base() -> void:
	var base_v: Variant = _tuning_raw.get("base", {})
	if not (base_v is Dictionary):
		base_v = {}
	for mode in ["hip", "ads"]:
		var sec: Variant = (base_v as Dictionary).get(mode, {})
		if not (sec is Dictionary):
			(base_v as Dictionary)[mode] = {}
	_tuning_raw["base"] = base_v


func _load_viewmodel_tuning_file() -> bool:
	_tuning_loaded = true
	_tuning_raw = {}
	if FileAccess.file_exists(TUNING_PATH):
		var txt := FileAccess.get_file_as_string(TUNING_PATH)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			_tuning_raw = parsed as Dictionary
			if not _tuning_raw.has("defaults") or not (_tuning_raw["defaults"] is Dictionary):
				_tuning_raw["defaults"] = _default_tuning_raw()["defaults"]
			if not _tuning_raw.has("weapons") or not (_tuning_raw["weapons"] is Dictionary):
				_tuning_raw["weapons"] = {}
			# Migration : pas encore de modèle commun -> reprendre le premier
			# réglage d'arme sauvegardé (ex. ak47) comme données de base à
			# copier aux autres armes non encore réglées.
			if not _tuning_raw.has("base") or not (_tuning_raw["base"] is Dictionary):
				var migrated := {"hip": {}, "ads": {}}
				var weapons_v: Variant = _tuning_raw["weapons"]
				if weapons_v is Dictionary:
					for wid in (weapons_v as Dictionary):
						var w_v: Variant = (weapons_v as Dictionary)[wid]
						if not _entry_has_tuning(w_v):
							continue
						for k in (w_v as Dictionary):
							if k == "hip" or k == "ads":
								continue
							(migrated["hip"] as Dictionary)[k] = (w_v as Dictionary)[k]
							(migrated["ads"] as Dictionary)[k] = (w_v as Dictionary)[k]
						for mode in ["hip", "ads"]:
							var sec: Variant = (w_v as Dictionary).get(mode, {})
							if sec is Dictionary:
								for k in (sec as Dictionary):
									(migrated[mode] as Dictionary)[k] = (sec as Dictionary)[k]
						break
				_tuning_raw["base"] = migrated
			_ensure_tuning_base()
			return true
		push_warning("viewmodel_tuning.json invalide — valeurs par défaut")
	_tuning_raw = _default_tuning_raw()
	return false


## Copie le modèle commun (base) dans l'arme courante avant édition : les
## autres armes non réglées héritent ainsi des valeurs sauvegardées, et les
## modifications de cette arme restent isolées dans son entrée `weapons`.
func _ensure_tuning_from_base() -> void:
	if not _tuning_loaded:
		_load_viewmodel_tuning_file()
	var wid := str(weapon.get("id", ""))
	if wid == "":
		return
	if not _tuning_raw.has("weapons") or not (_tuning_raw["weapons"] is Dictionary):
		_tuning_raw["weapons"] = {}
	var weapons: Dictionary = _tuning_raw["weapons"]
	if _entry_has_tuning(weapons.get(wid, {})):
		return
	var base_v: Variant = _tuning_raw.get("base", {})
	if not (base_v is Dictionary):
		return
	var entry := {"hip": {}, "ads": {}}
	var has_data := false
	for mode in ["hip", "ads"]:
		var sec: Variant = (base_v as Dictionary).get(mode, {})
		if sec is Dictionary:
			for k in (sec as Dictionary):
				if k == "hip" or k == "ads":
					continue
				(entry[mode] as Dictionary)[k] = (sec as Dictionary)[k]
				has_data = true
	if not has_data:
		return
	weapons[wid] = entry


## Armes ayant un réglage sauvegardé dans viewmodel_tuning.json (pour le lab :
## affichage en vert dans la liste des armes).
func saved_tuning_weapon_ids() -> Array:
	var out: Array = []
	if not FileAccess.file_exists(TUNING_PATH):
		return out
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_PATH))
	if not (parsed is Dictionary):
		return out
	var weapons_v: Variant = (parsed as Dictionary).get("weapons", {})
	if weapons_v is Dictionary:
		for wid in (weapons_v as Dictionary):
			if _entry_has_tuning((weapons_v as Dictionary)[wid]):
				out.append(str(wid))
	return out


func _tuning_for(wid: String, mode: String = "") -> Dictionary:
	if not _tuning_loaded:
		_load_viewmodel_tuning_file()
	var out: Dictionary = {}
	var defs_v: Variant = _tuning_raw.get("defaults", {})
	if defs_v is Dictionary:
		for k in (defs_v as Dictionary):
			out[k] = (defs_v as Dictionary)[k]
	var weapons_v: Variant = _tuning_raw.get("weapons", {})
	var w_v: Variant = {}
	if weapons_v is Dictionary:
		w_v = (weapons_v as Dictionary).get(wid, {})
	if _entry_has_tuning(w_v):
		# Arme réglée : son entrée complète prime (self-contained).
		for k in (w_v as Dictionary):
			if k == "hip" or k == "ads":
				continue
			out[k] = (w_v as Dictionary)[k]
		if mode == "hip" or mode == "ads":
			var sub_v: Variant = (w_v as Dictionary).get(mode, {})
			if sub_v is Dictionary:
				for k in (sub_v as Dictionary):
					out[k] = (sub_v as Dictionary)[k]
	else:
		# Arme non réglée : hérite du dernier réglage sauvegardé (base).
		var base_v: Variant = _tuning_raw.get("base", {})
		if base_v is Dictionary and (mode == "hip" or mode == "ads"):
			var bsec: Variant = (base_v as Dictionary).get(mode, {})
			if bsec is Dictionary:
				for k in (bsec as Dictionary):
					if k == "hip" or k == "ads":
						continue
					out[k] = (bsec as Dictionary)[k]
	return out


func _current_tuning_mode() -> String:
	if tuning_mode:
		return "ads" if tuning_preview_ads else "hip"
	return _tuning_applied_mode if _tuning_applied_mode != "" else "hip"


func get_viewmodel_tuning_value(key: String, fallback: Variant = null) -> Variant:
	var t := _tuning_for(str(weapon.get("id", "")), _current_tuning_mode())
	return t.get(key, fallback)


func _tuning_vec3(v: Variant) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if v is Vector3:
		return v as Vector3
	return Vector3.ZERO


func _ads_fov_effective() -> float:
	return float(weapon.get("ads_fov", 45.0)) if _ads_fov_override < 0.0 else _ads_fov_override


func get_effective_ads_sight_z() -> float:
	var t := _tuning_for(str(weapon.get("id", "")), "ads")
	var zv: Variant = t.get("ads_sight_z", null)
	if zv is float or zv is int:
		return float(zv)
	return _ads_sight_z_base


func get_effective_ads_fov() -> float:
	return _ads_fov_effective()


func _weapon_tuning_current() -> Dictionary:
	var wid := str(weapon.get("id", ""))
	var mode := _tuning_applied_mode if _tuning_applied_mode != "" else "hip"
	return _tuning_for(wid, mode)


func _apply_weapon_tuning_state(aiming: bool) -> void:
	var wid := str(weapon.get("id", ""))
	var mode := "ads" if aiming else "hip"
	_tuning_applied_mode = mode
	# Paramètres de visée : toujours lus dans la section ADS (sight_offset,
	# ads_sight_z, ads_fov), avec repli sur defaults / anciens réglages plats.
	var t_ads := _tuning_for(wid, "ads")
	var off := _tuning_vec3(t_ads.get("sight_offset", null))
	_sight_local = _sight_local_base + off
	if _ads_scope_base:
		_ads_root = _ads_root_base
	else:
		var z_used := _ads_sight_z_base
		var zv: Variant = t_ads.get("ads_sight_z", null)
		if zv is float or zv is int:
			z_used = float(zv)
		_ads_root = Vector3(-_sight_local.x, -_sight_local.y, z_used - _sight_local.z)
	var fv: Variant = t_ads.get("ads_fov", null)
	_ads_fov_override = float(fv) if (fv is float or fv is int) else -1.0


func _ensure_tuning_state(aiming: bool) -> void:
	var mode := "ads" if aiming else "hip"
	if mode != _tuning_applied_mode:
		_apply_weapon_tuning_state(aiming)


func set_viewmodel_tuning_value(key: String, value: Variant) -> void:
	var wid := str(weapon.get("id", ""))
	if not _tuning_raw.has("weapons") or not (_tuning_raw["weapons"] is Dictionary):
		_tuning_raw["weapons"] = {}
	var weapons: Dictionary = _tuning_raw["weapons"]
	if not weapons.has(wid) or not (weapons[wid] is Dictionary):
		weapons[wid] = {}
	var w: Dictionary = weapons[wid]
	var edit_mode := "ads" if (tuning_mode and tuning_preview_ads) else "hip"
	if not tuning_mode:
		edit_mode = "ads" if ads else "hip"
	var bucket := "ads" if key in ["sight_offset", "ads_sight_z", "ads_fov"] else edit_mode
	if not w.has(bucket) or not (w[bucket] is Dictionary):
		w[bucket] = {}
	(w[bucket] as Dictionary)[key] = value
	_apply_weapon_tuning_state(edit_mode == "ads")


func reload_viewmodel_tuning() -> bool:
	var ok := _load_viewmodel_tuning_file()
	if tuning_mode:
		_ensure_tuning_from_base()
	var wid := str(weapon.get("id", ""))
	var aiming := tuning_preview_ads if tuning_mode else ads
	_apply_weapon_tuning_state(aiming)
	print("[TUNING] rechargé (%s) pour %s [%s] : %s" % [
		"ok" if ok else "valeurs par défaut", wid, "ads" if aiming else "hip",
		str(_tuning_for(wid, "ads" if aiming else "hip"))])
	return ok


func _tuning_snapshot_for(wid: String) -> Dictionary:
	var out := {"hip": {}, "ads": {}}
	var weapons_v: Variant = _tuning_raw.get("weapons", {})
	var w_v: Variant = {}
	if weapons_v is Dictionary:
		w_v = (weapons_v as Dictionary).get(wid, {})
	if not _entry_has_tuning(w_v):
		w_v = _tuning_raw.get("base", {})
	if not (w_v is Dictionary):
		return out
	for k in (w_v as Dictionary):
		if k == "hip" or k == "ads":
			continue
		(out["hip"] as Dictionary)[k] = (w_v as Dictionary)[k]
		(out["ads"] as Dictionary)[k] = (w_v as Dictionary)[k]
	for mode in ["hip", "ads"]:
		var sec: Variant = (w_v as Dictionary).get(mode, {})
		if sec is Dictionary:
			for k in (sec as Dictionary):
				(out[mode] as Dictionary)[k] = (sec as Dictionary)[k]
	return out.duplicate(true)


func save_viewmodel_tuning() -> bool:
	if not _tuning_raw.has("schema"):
		_tuning_raw["schema"] = 1
	if not _tuning_raw.has("defaults") or not (_tuning_raw["defaults"] is Dictionary):
		_tuning_raw["defaults"] = _default_tuning_raw()["defaults"]
	if not _tuning_raw.has("weapons") or not (_tuning_raw["weapons"] is Dictionary):
		_tuning_raw["weapons"] = {}
	_ensure_tuning_base()
	var wid := str(weapon.get("id", ""))
	if wid != "":
		var snap := _tuning_snapshot_for(wid)
		# L'arme courante est enregistrée complète et devient le modèle commun
		# copié aux autres armes (fusils, SMG, etc.) non encore réglées.
		(_tuning_raw["weapons"] as Dictionary)[wid] = snap
		_tuning_raw["base"] = {
			"hip": (snap["hip"] as Dictionary).duplicate(true),
			"ads": (snap["ads"] as Dictionary).duplicate(true),
		}
	var txt := JSON.stringify(_tuning_raw, "\t") + "\n"
	var path := TUNING_PATH
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		path = "user://viewmodel_tuning.json"
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("Impossible de sauvegarder viewmodel_tuning.json")
		return false
	f.store_string(txt)
	f.close()
	if path != TUNING_PATH:
		push_warning("viewmodel_tuning.json non inscriptible dans res:// — sauvegardé dans %s" % path)
	return true


func set_tuning_mode(on: bool) -> void:
	tuning_mode = on
	tuning_preview_ads = false
	if on:
		velocity = Vector3.ZERO
		ads = false
		_aim_t = 0.0
		_sway = Vector2.ZERO
		_vm_shake = 0.0
		_ensure_tuning_from_base()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


# ===========================================================================
# Loadout d'entraînement : sélection d'armes (boutique) et munitions infinies
# ===========================================================================
## Applique primary/secondary validés du loadout de profil (avant création de
## l'arme et du viewmodel).
func _apply_loadout_override() -> void:
	if loadout_override.is_empty():
		return
	var ws: Dictionary = GameSettings.weapons()
	var p_raw: Variant = loadout_override.get("primary", null)
	if p_raw is String and ws.has(str(p_raw)):
		var pw: Dictionary = ws[str(p_raw)]
		if int(pw.get("slot", 0)) == 1:
			slots["primary"] = str(p_raw)
	var s_raw: Variant = loadout_override.get("secondary", null)
	if s_raw is String and ws.has(str(s_raw)):
		var sw: Dictionary = ws[str(s_raw)]
		if int(sw.get("slot", 0)) == 2 or str(sw.get("category", "")) == "sniper":
			slots["secondary"] = str(s_raw)


func _init_ammo_state() -> void:
	ammo_state.clear()
	var ws: Dictionary = GameSettings.weapons()
	for slot_name in slots:
		var id := str(slots[slot_name])
		if ws.has(id):
			var w: Dictionary = ws[id]
			ammo_state[id] = {"mag": int(w["mag_size"]), "reserve": int(w["reserve_ammo"])}


func set_infinite_ammo(enabled: bool) -> void:
	infinite_ammo = enabled
	ammo_changed.emit(mag, reserve)


## Choisit une arme du loadout depuis la boutique d'entraînement et l'équipe
## immédiatement (munitions remises à plein pour l'essayer).
func select_loadout_weapon(id: String) -> bool:
	var ws: Dictionary = GameSettings.weapons()
	if not ws.has(id):
		return false
	var w: Dictionary = ws[id]
	var slot_name := "primary" if int(w.get("slot", 1)) == 1 else "secondary"
	slots[slot_name] = id
	ammo_state[id] = {"mag": int(w["mag_size"]), "reserve": int(w["reserve_ammo"])}
	_equip_id(id)
	return true


## Fait défiler les armes du loadout (R1/RB = +1, L1/LB = -1).
func _cycle_weapon(dir: int) -> void:
	var order: Array = ["primary", "secondary"]
	var cur := 0 if active_slot == "primary" else 1
	var nxt := (cur + dir + order.size()) % order.size()
	equip_slot(str(order[nxt]))


## Bascule entre l'arme principale (slot 1) et la secondaire (slot 2).
func equip_slot(slot_name: String) -> bool:
	if not slots.has(slot_name):
		return false
	var id := str(slots[slot_name])
	if str(weapon.get("id", "")) == id:
		active_slot = slot_name
		return false
	return _equip_id(id)


func _equip_id(id: String) -> bool:
	var ws: Dictionary = GameSettings.weapons()
	if not ws.has(id):
		return false
	var cur_id := str(weapon.get("id", ""))
	if cur_id != "" and cur_id != id:
		ammo_state[cur_id] = {"mag": mag, "reserve": reserve}
	var w: Dictionary = ws[id]
	weapon = w
	active_slot = "primary" if int(w.get("slot", 1)) == 1 else "secondary"
	var st: Dictionary = ammo_state.get(id, {})
	mag = int(st.get("mag", int(w["mag_size"])))
	reserve = int(st.get("reserve", int(w["reserve_ammo"])))
	reload_timer = 0.0
	_shell_reload_active = false
	_shell_reload_total = 0
	_shell_reload_done = 0
	_shell_reload_elapsed = 0.0
	_shell_reload_interval = 0.0
	reload_shells_inserted = 0
	fire_cooldown = 0.25
	_aim_t = 0.0
	ads = false
	_fire_bloom = 0.0
	_flash_timer = 0.0
	recoil_pitch = 0.0
	recoil_yaw = 0.0
	_recoil_recover_delay = 0.0
	_recoil_shot_index = 0
	_recoil_h_side = 1.0
	_vm_recoil_yaw = 0.0
	_bolt_kick = 0.0
	_vm_shake = 0.0
	_sway = Vector2.ZERO
	_apply_weapon_audio()
	_build_viewmodel()
	reload_changed.emit(false)
	ammo_changed.emit(mag, reserve)
	weapon_changed.emit(id, active_slot)
	return true


func is_scoped() -> bool:
	return bool(weapon.get("has_scope", false)) and ads \
		and reload_timer <= 0.0 and _slide_timer <= 0.0 and _aim_t > 0.55


# ===========================================================================
# Construction des nœuds
# ===========================================================================
func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = float(cfg["player_radius"])
	shape.height = float(cfg["player_height"])
	var cs := CollisionShape3D.new()
	cs.name = "BodyShape"
	cs.shape = shape
	cs.position = Vector3(0.0, shape.height * 0.5, 0.0)
	add_child(cs)

	head = Node3D.new()
	head.name = "Head"
	head.position = Vector3(0.0, _eye_height, 0.0)
	add_child(head)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = UserSettings.fov
	camera.near = 0.05
	camera.far = 600.0
	camera.current = true
	camera.cull_mask = 1
	head.add_child(camera)
	# Passe viewmodel dédiée : le calque 2 (arme + bras + lumières dédiées) est
	# rendu par une seconde caméra à FOV fixe dans un SubViewport transparent,
	# superposé au monde et sous le HUD.
	_vm_layer = CanvasLayer.new()
	_vm_layer.name = "ViewmodelLayer"
	_vm_layer.layer = 1
	add_child(_vm_layer)
	_vm_viewport = SubViewport.new()
	_vm_viewport.name = "ViewmodelViewport"
	_vm_viewport.transparent_bg = true
	_vm_viewport.handle_input_locally = false
	_vm_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vm_viewport.msaa_3d = Viewport.MSAA_2X
	# Monde dédié au viewmodel : les lumières de la scène (soleil, intérieurs)
	# n'éclairent pas l'arme et nos lumières dédiées n'éclairent pas le décor.
	_vm_viewport.own_world_3d = true
	var vp_size: Vector2i = get_viewport().size if get_viewport() != null else Vector2i(1280, 720)
	_vm_viewport.size = Vector2i(maxi(1, vp_size.x), maxi(1, vp_size.y))
	_vm_layer.add_child(_vm_viewport)
	# Rendu 1:1 pixels fenetre : un SubViewportContainer en taille logique
	# (1280x720) etait etire en 1920x1080+ et rendait l'arme floue/baveuse.
	_vm_display = TextureRect.new()
	_vm_display.name = "ViewmodelDisplay"
	_vm_display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vm_display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_vm_display.stretch_mode = TextureRect.STRETCH_SCALE
	_vm_display.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_vm_layer.add_child(_vm_display)
	_vm_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vm_display.texture = _vm_viewport.get_texture()
	if get_viewport() != null:
		get_viewport().size_changed.connect(_on_window_resized)
	_vm_camera = Camera3D.new()
	_vm_camera.name = "ViewmodelCamera"
	# Monde isolé : calques 1+2 pour que la caméra voie aussi les lumières
	# (VisualInstance3D calque 1 par défaut) qui éclairent l'arme (calque 2).
	_vm_camera.cull_mask = 3
	_vm_camera.fov = VIEWMODEL_HIP_FOV
	_vm_camera.near = 0.05
	_vm_camera.far = 10.0
	var vm_env := Environment.new()
	vm_env.background_mode = Environment.BG_CLEAR_COLOR
	vm_env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	vm_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	vm_env.ambient_light_color = Color(0.94, 0.92, 0.90)
	vm_env.ambient_light_energy = 0.40
	_vm_camera.environment = vm_env
	_vm_camera.current = true
	_vm_viewport.add_child(_vm_camera)
	_vm_camera.global_transform = camera.global_transform
	# Remplissage camera-facing pour le viewmodel (calque 2 uniquement) : sans
	# lumiere du monde, les faces arriere/dos des armes restaient noires en ADS.
	var vm_fill := DirectionalLight3D.new()
	vm_fill.name = "ViewmodelFillLight"
	vm_fill.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	vm_fill.light_color = Color("#fff5e6")
	vm_fill.light_energy = 0.38
	vm_fill.light_specular = 0.5
	vm_fill.shadow_enabled = false
	_vm_camera.add_child(vm_fill)
	vm_fill.transform = Transform3D(Basis.looking_at(Vector3(-0.35, -0.85, -0.42).normalized(), Vector3.UP), Vector3.ZERO)


## Garde le viewport du viewmodel à la résolution pixel réelle de la fenêtre
## (net à toute taille/résolution, y compris plein écran).
func _on_window_resized() -> void:
	if _vm_viewport == null or get_viewport() == null:
		return
	var sz: Vector2i = get_viewport().size
	_vm_viewport.size = Vector2i(maxi(1, sz.x), maxi(1, sz.y))


func _view_preset(cat: String) -> Array:
	match cat:
		# Pistolets et PM : réduits et un peu éloignés (ils paraissaient plus
		# gros que les fusils à l'écran).
		"pistol": return [0.42, Vector3(0.16, -0.155, -0.35)]
		# PM : alignés sur les fusils (plus à droite, plus bas, longueur réduite)
		"smg": return [0.52, Vector3(0.20, -0.205, -0.30)]
		# Fusils à pompe : reculés vers le corps comme les fusils d'assaut.
		"shotgun": return [0.82, Vector3(0.195, -0.20, -0.30)]
		"sniper": return [0.98, Vector3(0.14, -0.15, -0.36)]
		# Fusils d'assaut (M4A1, AK-47, G3A3) : reculés vers le corps (plus à
		# droite, plus bas, plus près) car ils avançaient trop au centre de l'écran.
		"rifle": return [0.86, Vector3(0.195, -0.20, -0.295)]
		_: return [0.86, Vector3(0.14, -0.15, -0.34)]


func _build_flash_assets() -> void:
	var star_tex := ViewmodelExtras.make_flash_texture(true)
	var core_tex := ViewmodelExtras.make_flash_texture(false)
	_flash_star_mat = ViewmodelExtras.make_flash_material(star_tex)
	_flash_core_mat = ViewmodelExtras.make_flash_material(core_tex)
	_flash_star_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_flash_core_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	_shell_mesh = ViewmodelExtras.make_shell_mesh()
	_shell_mat = ViewmodelExtras.make_shell_material()


## Cherche la hauteur réelle du dessus de l'arme (vertex le plus haut des
## maillages) autour de (center_x, target_z) dans le repère de gun_root :
## permet de poser le viseur exactement sur le dessus du boîtier/rail de
## chaque modèle (avant, il flottait sur certaines armes).
func _top_surface_y(center_x: float, target_z: float, sample_half: float = 0.06) -> float:
	if gun_root == null:
		return -1e9
	var best := -1e9
	var stack: Array = [[gun_root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		for c in node.get_children():
			var child_xf := xf
			if c is Node3D:
				child_xf = xf * (c as Node3D).transform
			stack.append([c, child_xf])
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for surf in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(surf)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p: Vector3 = xf * v
				if absf(p.x - center_x) <= sample_half and absf(p.z - target_z) <= sample_half:
					if p.y > best:
						best = p.y
	return best


## Centre du verre d'optique (matériaux Lens / Optic_Glass) dans le repère de
## gun_root, ou (1e9,1e9,1e9) si le modèle n'a pas de verre détecté.
func _find_optic_lens_local() -> Vector3:
	if gun_root == null:
		return Vector3(1e9, 1e9, 1e9)
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
	var found := false
	var stack: Array = [[gun_root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		for c in node.get_children():
			var child_xf := xf
			if c is Node3D:
				child_xf = xf * (c as Node3D).transform
			stack.append([c, child_xf])
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for surf in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(surf)
			if mat == null:
				continue
			var nm := str(mat.resource_name).to_lower()
			if not (nm.contains("lens") or nm.contains("optic_glass")):
				continue
			var arr := mi.mesh.surface_get_arrays(surf)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p: Vector3 = xf * v
				mn = Vector3(minf(mn.x, p.x), minf(mn.y, p.y), minf(mn.z, p.z))
				mx = Vector3(maxf(mx.x, p.x), maxf(mx.y, p.y), maxf(mx.z, p.z))
				found = true
	if not found:
		return Vector3(1e9, 1e9, 1e9)
	return (mn + mx) * 0.5


## Centre X (repère gun_root) des sommets du dessus de la mire autour de
## (center_x, target_z, top_y) : centre du cran de mire / guidon.
func _top_surface_x_center(center_x: float, target_z: float, top_y: float, sample_half: float = 0.08) -> float:
	if gun_root == null:
		return center_x
	var mn := 1e9
	var mx := -1e9
	var stack: Array = [[gun_root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		for c in node.get_children():
			var child_xf := xf
			if c is Node3D:
				child_xf = xf * (c as Node3D).transform
			stack.append([c, child_xf])
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for surf in range(mi.mesh.get_surface_count()):
			var arr := mi.mesh.surface_get_arrays(surf)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in verts:
				var p: Vector3 = xf * v
				if absf(p.z - target_z) <= 0.035 and absf(p.x - center_x) <= sample_half \
						and p.y >= top_y - 0.006 and p.y <= top_y + 0.004:
					mn = minf(mn, p.x)
					mx = maxf(mx, p.x)
	if mx >= mn:
		return (mn + mx) * 0.5
	return center_x


func _build_viewmodel() -> void:
	if gun_root != null and is_instance_valid(gun_root):
		gun_root.queue_free()
		gun_root = null
	_optic = null
	var cat := str(weapon.get("category", "rifle"))
	var vp := _view_preset(cat)
	var preset_len: float = float(vp[0])
	var preset_pos: Vector3 = vp[1]

	gun_root = Node3D.new()
	gun_root.name = "GunRoot"
	var fov_comp := _viewmodel_fov_comp()
	gun_root.position = Vector3(GUN_ROOT_HIP.x * fov_comp, GUN_ROOT_HIP.y * fov_comp, GUN_ROOT_HIP.z)
	gun_root.scale = Vector3(fov_comp, fov_comp, 1.0)
	gun_root.rotation_order = EULER_ORDER_XYZ
	if _vm_camera != null and is_instance_valid(_vm_camera):
		_vm_camera.add_child(gun_root)
	else:
		camera.add_child(gun_root)
	_vm_anchor_local = preset_pos

	gun_wrap = Node3D.new()
	gun_wrap.name = "GunWrap"
	gun_wrap.position = preset_pos
	gun_root.add_child(gun_wrap)

	_gun_top_y = preset_pos.y + 0.07
	_muzzle_local = preset_pos + Vector3(0.0, 0.0, -preset_len * 0.45)
	var has_scope := bool(weapon.get("has_scope", false))
	var holo_sight: Node3D = null
	var model_path: String = str(weapon.get("model", ""))
	var is_vinish := model_path.contains("/vinish/")
	if model_path != "" and ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var gun := packed.instantiate() as Node3D
			if gun != null:
				var raw := _combined_aabb(gun)
				var max_dim := maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
				if max_dim > 0.0001:
					var s := preset_len / max_dim
					_gun_top_y = preset_pos.y + raw.size.y * s * 0.5
					var center := raw.get_center()
					var muzzle_raw := _find_muzzle_local_z(gun, raw) if is_vinish else _find_muzzle_local(gun, raw)
					var centered := Node3D.new()
					centered.position = -center
					centered.add_child(gun)
					var orient := Node3D.new()
					orient.name = "Orient"
					# Guns50 : canon +X → rotation +90° ; Vinish : canon +Z → rotation 180°.
					orient.rotation.y = PI if is_vinish else PI * 0.5
					orient.scale = Vector3(s, s, s)
					orient.add_child(centered)
					gun_wrap.add_child(orient)
					_disable_shadow_cast(gun)
					if simple_viewmodel:
						ViewmodelExtras.apply_simplified_weapon_materials(gun)
					else:
						ViewmodelExtras.apply_weapon_materials(gun, str(weapon.get("id", "")), is_vinish)
					# Toutes les armes sans lunette reçoivent le viseur holographique.
					if not has_scope:
						holo_sight = ViewmodelExtras.attach_holographic_sight(centered, gun, raw, cat, true)
					# Bouche du canon dans le repère de gun_root : rotation Y +90°
					# (Guns50, canon +X) ou 180° (Vinish, canon +Z).
					if is_vinish:
						_muzzle_local = Vector3(
							-(muzzle_raw.x - center.x),
							muzzle_raw.y - center.y,
							-(muzzle_raw.z - center.z)
						) * s + preset_pos
					else:
						_muzzle_local = Vector3(
							muzzle_raw.z - center.z,
							muzzle_raw.y - center.y,
							-(muzzle_raw.x - center.x)
						) * s + preset_pos
				else:
					gun.queue_free()

	# Plus de bras ni de mains : l'arme seule est affichée (viewmodel simple).
	# Pose ADS : lunette = scope HUD (modèle masqué) ; sinon le viseur
	# holographique est monté sur toutes les armes et l'ADS s'aligne sur le
	# centre de son réticule (repli : ancienne mire/optique du modèle).
	var optic_kind := str(weapon.get("optic", ""))
	if has_scope:
		_sight_local = Vector3(preset_pos.x, _gun_top_y + 0.05, preset_pos.z + 0.06)
		_ads_root = GUN_ROOT_ADS
	elif holo_sight != null:
		var holo_xf := _node_xform_in_gun_root(holo_sight)
		_sight_local = holo_xf * ViewmodelExtras.HOLO_RETICLE_LOCAL
		_ads_root = Vector3(-_sight_local.x, -_sight_local.y, ADS_SIGHT_Z - _sight_local.z)
	else:
		var lens_center := _find_optic_lens_local() if optic_kind == "red_dot" else Vector3(1e9, 1e9, 1e9)
		if lens_center.x < 1e8:
			_sight_local = lens_center
			_ads_root = Vector3(-_sight_local.x, -_sight_local.y, ADS_SIGHT_Z - _sight_local.z)
		else:
			# Balaie le dessus de l'arme du plus près de la caméra vers l'avant :
			# on garde la première zone arrière nettement plus haute (boîtier /
			# rail / crosse de visée) pour poser la ligne de mire.
			var best_z: float = preset_pos.z + 0.12
			var best_top := _top_surface_y(preset_pos.x, best_z)
			for off in [0.08, 0.04, 0.0, -0.04, -0.08]:
				var z: float = preset_pos.z + float(off)
				var ty := _top_surface_y(preset_pos.x, z)
				if ty > best_top + 0.012:
					best_top = ty
					best_z = z
			if best_top < -1000.0:
				best_top = _gun_top_y
				best_z = preset_pos.z + 0.12
			# Mire fer : ligne de mire réelle au sommet des mires, centrée en X
			# sur le cran de mire arrière (pas sur le centre de l'arme) ; l'œil
			# se place à ADS_SIGHT_Z (32 cm) derrière la mire pour voir à travers
			# le cran et le guidon sans que la crosse ni le boîtier ne masquent
			# l'écran. Aucune découpe géométrique de l'arme n'est appliquée.
			var sight_x := _top_surface_x_center(preset_pos.x, best_z, best_top)
			_sight_local = Vector3(sight_x, best_top, best_z)
			_ads_root = Vector3(-_sight_local.x, -_sight_local.y, ADS_SIGHT_Z - _sight_local.z)
		# Réticule/viseur procédural retiré : le HUD dessine le point rouge pour
		# les optiques red_dot et le réticule HUD reste actif pour les mires.

	# Base ADS mémorisée pour le réglage en direct (offsets / eye relief / FOV).
	_sight_local_base = _sight_local
	_ads_root_base = _ads_root
	_ads_scope_base = has_scope
	_ads_sight_z_base = ADS_SIGHT_Z

	if tuning_mode:
		_ensure_tuning_from_base()
	# Applique le réglage JSON de l'arme (sections hip / ads séparées).
	_apply_weapon_tuning_state(false)

	# Éclair de bouche additif (étoile + cœur), à la pointe du canon
	muzzle_flash = Node3D.new()
	muzzle_flash.name = "MuzzleFlash"
	muzzle_flash.position = _muzzle_local
	muzzle_flash.visible = false
	gun_root.add_child(muzzle_flash)
	var star_mesh := QuadMesh.new()
	star_mesh.size = Vector2(0.36, 0.36)
	var star := MeshInstance3D.new()
	star.name = "FlashStar"
	star.mesh = star_mesh
	star.material_override = _flash_star_mat
	star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash.add_child(star)
	var core_mesh := QuadMesh.new()
	core_mesh.size = Vector2(0.16, 0.16)
	var core := MeshInstance3D.new()
	core.name = "FlashCore"
	core.mesh = core_mesh
	core.material_override = _flash_core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash.add_child(core)

	flash_light = OmniLight3D.new()
	flash_light.name = "MuzzleLight"
	flash_light.position = _muzzle_local + Vector3(0.0, 0.03, -0.10)
	flash_light.light_color = Color("#ffd9a0")
	flash_light.light_energy = 2.4
	flash_light.omni_range = 8.0
	flash_light.shadow_enabled = false
	flash_light.visible = false
	gun_root.add_child(flash_light)

	# Point d'éjection des douilles : fenêtre d'éjection de la culasse, sur le
	# côté droit de la carcasse (près de la poignée), pas à la bouche du canon.
	_eject_local = Vector3(
		preset_pos.x - 0.055,
		preset_pos.y + 0.07,
		preset_pos.z + (0.055 if cat == "pistol" else 0.115)
	)
	# Culasse procédurale retirée (choix utilisateur : trop imposante) :
	# l'arme reste telle quelle, sans bloc métallique ajouté.
	_bolt_node = null
	# Lunette 3D procédurale retirée : les modèles AWP / SVD ont déjà la leur.
	# (Le scope HUD reste actif en ADS pour ces deux armes.)
	# Tout le viewmodel (arme GLB + viseur + éclair) sur le calque 2 : les
	# lumières dédiées (cull_mask 2) n'éclairent que lui, pas le décor.
	for n in gun_root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).layers = 2
	# Éclairage dédié au viewmodel : reflets spéculaires et contre-jour façon vitrine.
	_build_viewmodel_lights()


## Éclairage dédié à l'arme du viewmodel (monde isolé du SubViewport) : une
## lumière clé chaude au-dessus du boîtier et un contre-jour froid vers le
## canon. Elles donnent aux finitions métal/polymère des reflets spéculaires
## nets sur les arêtes sans toucher au décor.
func _build_viewmodel_lights() -> void:
	if gun_root == null:
		return
	var key := DirectionalLight3D.new()
	key.name = "ViewModelKeyLight"
	key.transform = Transform3D(
		Basis.looking_at(Vector3(-0.35, -0.85, -0.45).normalized(), Vector3.UP), Vector3.ZERO)
	key.light_color = Color(1.0, 0.96, 0.90)
	key.light_energy = 1.00
	key.light_specular = 0.8
	key.shadow_enabled = false
	gun_root.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.name = "ViewModelRimLight"
	rim.transform = Transform3D(
		Basis.looking_at(Vector3(0.55, -0.30, -0.75).normalized(), Vector3.UP), Vector3.ZERO)
	rim.light_color = Color(0.72, 0.80, 0.96)
	rim.light_energy = 0.30
	rim.light_specular = 0.7
	rim.shadow_enabled = false
	gun_root.add_child(rim)


## Lunette de fusil de précision (AWP / SVD) visible à la hanche : tube, cloche
## avant, oculaire, tourelles et deux colliers sur le rail (non utilisée : les
## modèles ont déjà leur lunette, conservée pour référence).
func _build_rifle_scope(preset_pos: Vector3) -> void:
	var scope := Node3D.new()
	scope.name = "RifleScope"
	scope.position = Vector3(preset_pos.x, _gun_top_y + 0.078, preset_pos.z - 0.01)
	gun_root.add_child(scope)
	var body := StandardMaterial3D.new()
	body.albedo_color = Color("#121417")
	body.metallic = 0.55
	body.roughness = 0.42
	var lens_mat := StandardMaterial3D.new()
	lens_mat.albedo_color = Color("#16222e")
	lens_mat.metallic = 0.4
	lens_mat.roughness = 0.08
	var parts := [
		[0.021, 0.021, 0.32, Vector3(0.0, 0.0, 0.0), body],
		[0.029, 0.022, 0.075, Vector3(0.0, 0.0, -0.185), body],
		[0.024, 0.022, 0.065, Vector3(0.0, 0.0, 0.165), body],
	]
	for p in parts:
		var cm := CylinderMesh.new()
		cm.top_radius = float(p[0])
		cm.bottom_radius = float(p[1])
		cm.height = float(p[2])
		cm.radial_segments = 16
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = p[4] as Material
		mi.rotation.x = PI * 0.5
		mi.position = p[3] as Vector3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scope.add_child(mi)
	# Lentilles
	for lz in [-0.223, 0.198]:
		var lm := CylinderMesh.new()
		lm.top_radius = 0.026 if lz < 0.0 else 0.0205
		lm.bottom_radius = lm.top_radius
		lm.height = 0.004
		lm.radial_segments = 16
		var lens := MeshInstance3D.new()
		lens.mesh = lm
		lens.material_override = lens_mat
		lens.rotation.x = PI * 0.5
		lens.position = Vector3(0.0, 0.0, lz)
		lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scope.add_child(lens)
	# Tourelles de réglage (dessus + droite)
	var tur_mesh := CylinderMesh.new()
	tur_mesh.top_radius = 0.012
	tur_mesh.bottom_radius = 0.013
	tur_mesh.height = 0.03
	tur_mesh.radial_segments = 10
	var tur_top := MeshInstance3D.new()
	tur_top.mesh = tur_mesh
	tur_top.material_override = body
	tur_top.position = Vector3(0.0, 0.032, -0.01)
	tur_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scope.add_child(tur_top)
	var tur_side := MeshInstance3D.new()
	tur_side.mesh = tur_mesh
	tur_side.material_override = body
	tur_side.rotation.z = PI * 0.5
	tur_side.position = Vector3(0.032, 0.0, -0.01)
	tur_side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scope.add_child(tur_side)
	# Colliers de montage sur le rail
	for mz in [-0.09, 0.07]:
		var mm := BoxMesh.new()
		mm.size = Vector3(0.03, 0.07, 0.032)
		var mount := MeshInstance3D.new()
		mount.mesh = mm
		mount.material_override = body
		mount.position = Vector3(0.0, -0.048, mz)
		mount.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scope.add_child(mount)


## Culasse mobile procédurale (cache/levier sur le côté droit de la carcasse)
## animée au tir et pendant le rechargement.
func _build_bolt(preset_pos: Vector3, cat: String) -> void:
	_bolt_node = null
	var mat := StandardMaterial3D.new()
	# Acier clair : la culasse tranche nettement avec le boîtier sombre
	mat.albedo_color = Color("#aab2bc")
	mat.roughness = 0.30
	mat.metallic = 0.82
	var block_mesh := BoxMesh.new()
	# Culasse placée sur le côté GAUCHE de l'arme (x négatif) : c'est la face
	# visible par le joueur (la face droite est cachée / hors écran). Elle
	# dépasse de la carcasse avec un levier bien visible qui coulisse vers
	# l'arrière (+z, vers la caméra) à chaque tir.
	if cat == "pistol":
		_bolt_travel = 0.058
		_bolt_base = Vector3(preset_pos.x - 0.038, preset_pos.y + 0.045, preset_pos.z + 0.02)
		block_mesh.size = Vector3(0.032, 0.022, 0.085)
	elif cat == "sniper":
		_bolt_travel = 0.095
		_bolt_base = Vector3(preset_pos.x - 0.045, preset_pos.y + 0.055, preset_pos.z + 0.10)
		block_mesh.size = Vector3(0.04, 0.036, 0.105)
	elif cat == "shotgun":
		_bolt_travel = 0.08
		_bolt_base = Vector3(preset_pos.x - 0.031, preset_pos.y + 0.055, preset_pos.z + 0.085)
		block_mesh.size = Vector3(0.036, 0.034, 0.12)
	else:
		_bolt_travel = 0.08
		_bolt_base = Vector3(preset_pos.x - 0.031, preset_pos.y + 0.055, preset_pos.z + 0.09)
		block_mesh.size = Vector3(0.036, 0.034, 0.11)
	var block := MeshInstance3D.new()
	block.name = "Bolt"
	block.mesh = block_mesh
	block.material_override = mat
	block.position = _bolt_base
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun_root.add_child(block)
	_bolt_node = block

	if cat == "sniper":
		# Poignée de culasse (levier + pommeau) dépassant vers le centre de l'écran
		var handle_mesh := CylinderMesh.new()
		handle_mesh.top_radius = 0.008
		handle_mesh.bottom_radius = 0.008
		handle_mesh.height = 0.07
		var handle := MeshInstance3D.new()
		handle.mesh = handle_mesh
		handle.material_override = mat
		handle.rotation.z = PI * 0.5
		handle.position = Vector3(-0.05, 0.0, 0.022)
		handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		block.add_child(handle)
		var knob_mesh := SphereMesh.new()
		knob_mesh.radius = 0.017
		knob_mesh.height = 0.034
		knob_mesh.radial_segments = 12
		knob_mesh.rings = 6
		var knob := MeshInstance3D.new()
		knob.name = "BoltKnob"
		knob.mesh = knob_mesh
		knob.material_override = mat
		knob.position = Vector3(-0.088, 0.0, 0.022)
		knob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		block.add_child(knob)
	else:
		# Levier d'armement en saillie sur le côté visible (vers le centre de l'écran)
		var lever_mesh := BoxMesh.new()
		lever_mesh.size = Vector3(0.034, 0.018, 0.03)
		var lever := MeshInstance3D.new()
		lever.name = "BoltLever"
		lever.mesh = lever_mesh
		lever.material_override = mat
		lever.position = Vector3(-0.028, 0.004, 0.018)
		lever.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		block.add_child(lever)
		# Stries sombres à l'arrière de la culasse pour marquer le mouvement
		var stripe_mat := StandardMaterial3D.new()
		stripe_mat.albedo_color = Color("#2a2f36")
		stripe_mat.roughness = 0.6
		stripe_mat.metallic = 0.4
		for i in range(3):
			var stripe_mesh := BoxMesh.new()
			stripe_mesh.size = Vector3(0.04, 0.026, 0.006)
			var stripe := MeshInstance3D.new()
			stripe.mesh = stripe_mesh
			stripe.material_override = stripe_mat
			stripe.position = Vector3(-0.002, 0.0, 0.036 + float(i) * 0.011)
			stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			block.add_child(stripe)

func _build_optic() -> void:
	if gun_root == null:
		return
	if _optic != null and is_instance_valid(_optic):
		_optic.queue_free()
	_optic = Node3D.new()
	_optic.name = "RedDotSight"
	_optic.position = _sight_local
	gun_root.add_child(_optic)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("#1a1e23")
	body_mat.roughness = 0.46
	body_mat.metallic = 0.55

	# Lunette point rouge : un seul anneau épais et lisse (fini le double cercle)
	var torus := TorusMesh.new()
	torus.outer_radius = 0.036
	torus.inner_radius = 0.027
	torus.rings = 48
	torus.ring_segments = 14
	var ring := MeshInstance3D.new()
	ring.name = "SightRing"
	ring.mesh = torus
	ring.material_override = body_mat
	ring.rotation.x = PI * 0.5
	ring.position = Vector3(0.0, 0.0, 0.002)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(ring)

	# Socle profilé discret sur le rail
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(0.03, 0.02, 0.058)
	var base := MeshInstance3D.new()
	base.name = "SightBase"
	base.mesh = base_mesh
	base.material_override = body_mat
	base.position = Vector3(0.0, -0.039, -0.004)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(base)
	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(0.046, 0.009, 0.036)
	var foot := MeshInstance3D.new()
	foot.name = "SightFoot"
	foot.mesh = foot_mesh
	foot.material_override = body_mat
	foot.position = Vector3(0.0, -0.051, -0.005)
	foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(foot)

	# Verre de la lunette : disque translucide légèrement teinté bleu-vert
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.0272
	lens_mesh.bottom_radius = 0.0272
	lens_mesh.height = 0.0012
	lens_mesh.radial_segments = 40
	lens_mesh.rings = 1
	var lens_mat := StandardMaterial3D.new()
	lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lens_mat.albedo_color = Color(0.45, 0.72, 0.95, 0.07)
	lens_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lens_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	lens_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var lens := MeshInstance3D.new()
	lens.name = "SightLens"
	lens.mesh = lens_mesh
	lens.material_override = lens_mat
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(0.0, 0.0, -0.002)
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(lens)

	# Reflet sur le verre : un ovale lumineux doux, incliné en diagonale, additif
	# et fondu vers les bords (aucun bord carré) — simple suggestion de vitre.
	var glint_grad := Gradient.new()
	glint_grad.offsets = PackedFloat32Array([0.0, 0.40, 1.0])
	glint_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.50),
		Color(0.86, 0.95, 1.0, 0.18),
		Color(0.80, 0.92, 1.0, 0.0),
	])
	var glint_tex := GradientTexture2D.new()
	glint_tex.gradient = glint_grad
	glint_tex.width = 64
	glint_tex.height = 64
	glint_tex.fill = GradientTexture2D.FILL_RADIAL
	glint_tex.fill_from = Vector2(0.5, 0.5)
	glint_tex.fill_to = Vector2(0.5, 0.0)
	var glint_mat := StandardMaterial3D.new()
	glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glint_mat.albedo_texture = glint_tex
	glint_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.55)
	glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glint_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glint_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var glint_mesh := QuadMesh.new()
	glint_mesh.size = Vector2(0.036, 0.011)
	var glint := MeshInstance3D.new()
	glint.name = "SightGlassGlint"
	glint.mesh = glint_mesh
	glint.material_override = glint_mat
	glint.position = Vector3(0.005, 0.008, -0.0004)
	glint.rotation.z = -0.55
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(glint)

	# Point rouge net : petite sphère + discret halo rond (fill_to = rayon 0,5
	# pour que le dégradé s'annule avant les bords du quad : plus de carré rose)
	var dot_mat := StandardMaterial3D.new()
	dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dot_mat.albedo_color = Color("#ff2e22")
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.0018
	dot_mesh.height = 0.0036
	dot_mesh.radial_segments = 10
	dot_mesh.rings = 5
	var dot := MeshInstance3D.new()
	dot.name = "RedDot"
	dot.mesh = dot_mesh
	dot.material_override = dot_mat
	dot.position = Vector3(0.0, 0.0, 0.001)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(dot)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.30, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.30, 0.20, 0.95),
		Color(1.0, 0.16, 0.10, 0.70),
		Color(1.0, 0.12, 0.08, 0.20),
		Color(1.0, 0.10, 0.06, 0.0),
	])
	var dot_tex := GradientTexture2D.new()
	dot_tex.gradient = grad
	dot_tex.width = 64
	dot_tex.height = 64
	dot_tex.fill = GradientTexture2D.FILL_RADIAL
	dot_tex.fill_from = Vector2(0.5, 0.5)
	dot_tex.fill_to = Vector2(0.5, 0.0)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_texture = dot_tex
	glow_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var glow_mesh := QuadMesh.new()
	glow_mesh.size = Vector2(0.012, 0.012)
	var glow := MeshInstance3D.new()
	glow.name = "RedDotGlow"
	glow.mesh = glow_mesh
	glow.material_override = glow_mat
	glow.position = Vector3(0.0, 0.0, 0.0005)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.add_child(glow)

func _build_audio() -> void:
	shoot_sfx = AudioStreamPlayer.new()
	shoot_sfx.name = "ShootSfx"
	shoot_sfx.stream = _load_stream(str(weapon.get("shot_sound", "")))
	shoot_sfx.max_polyphony = 4
	shoot_sfx.volume_db = -4.0
	GameData.apply_bus(shoot_sfx, "SFX")
	add_child(shoot_sfx)

	reload_sfx = AudioStreamPlayer.new()
	reload_sfx.name = "ReloadSfx"
	reload_sfx.stream = _load_stream(str(weapon.get("reload_sound", "")))
	reload_sfx.volume_db = -4.0
	GameData.apply_bus(reload_sfx, "SFX")
	add_child(reload_sfx)

	step_sfx = AudioStreamPlayer.new()
	step_sfx.name = "StepSfx"
	step_sfx.volume_db = -10.0
	GameData.apply_bus(step_sfx, "SFX")
	add_child(step_sfx)

	# Saut (player_jump, volume 0,7) et glissade (fast_tactical_slide, 0,82)
	jump_sfx = AudioStreamPlayer.new()
	jump_sfx.name = "JumpSfx"
	jump_sfx.stream = _load_stream(GameData.audio_path("player_jump"))
	jump_sfx.volume_db = -3.0
	GameData.apply_bus(jump_sfx, "SFX")
	add_child(jump_sfx)

	slide_sfx = AudioStreamPlayer.new()
	slide_sfx.name = "SlideSfx"
	slide_sfx.stream = _load_stream(GameData.audio_path("fast_tactical_slide"))
	slide_sfx.volume_db = -1.7
	GameData.apply_bus(slide_sfx, "SFX")
	add_child(slide_sfx)

	# Échelle métallique (up_to_metal_ladder, volume 0,82)
	ladder_sfx = AudioStreamPlayer.new()
	ladder_sfx.name = "LadderSfx"
	ladder_sfx.stream = _load_stream(GameData.audio_path("up_to_metal_ladder"))
	ladder_sfx.volume_db = -1.7
	GameData.apply_bus(ladder_sfx, "SFX")
	add_child(ladder_sfx)

	# Impact de balle sur le métal (bullet_loud_metal_impact)
	impact_sfx = AudioStreamPlayer.new()
	impact_sfx.name = "MetalImpactSfx"
	impact_sfx.stream = _load_stream(GameData.audio_path("bullet_loud_metal_impact"))
	impact_sfx.max_polyphony = 4
	impact_sfx.volume_db = -3.0
	GameData.apply_bus(impact_sfx, "SFX")
	add_child(impact_sfx)

	# Effets mécaniques d'armes : pompe du fusil à pompe, culasse du sniper
	mech_sfx = AudioStreamPlayer.new()
	mech_sfx.name = "MechSfx"
	mech_sfx.max_polyphony = 2
	mech_sfx.volume_db = -5.0
	GameData.apply_bus(mech_sfx, "SFX")
	add_child(mech_sfx)
	_mech_streams["pump"] = _load_stream(GameData.audio_path("shotgun_pump"))
	_mech_streams["bolt"] = _load_stream(GameData.audio_path("bolt_cock"))


## Vrai si l'arme courante possède une version silencieuse et que l'option
## SILENCIEUX de la boutique d'entraînement est active.
func _silenced_active() -> bool:
	return silencer and GameSettings.silenced_sound_for(weapon) != ""


func _shot_stream_path() -> String:
	if silencer:
		var sp := GameSettings.silenced_sound_for(weapon)
		if sp != "":
			return sp
	return str(weapon.get("shot_sound", ""))


## Active/désactive les sons de tir avec silencieux (boutique d'entraînement).
func set_silencer(enabled: bool) -> void:
	silencer = enabled
	if shoot_sfx != null:
		shoot_sfx.stream = _load_stream(_shot_stream_path())


func _apply_weapon_audio() -> void:
	var reload_path := str(weapon.get("reload_sound", ""))
	if shoot_sfx != null:
		shoot_sfx.stream = _load_stream(_shot_stream_path())
	if reload_sfx != null:
		reload_sfx.stream = _load_stream(reload_path)


func _build_impact_assets() -> void:
	_impact_mat = ViewmodelExtras.shared_impact_material()
	# Pool de poussière d'impact : maillages + 2 matériaux partagés créés une
	# fois au démarrage (plus aucune allocation de matériau au moment de tirer).
	_puff_mesh = BoxMesh.new()
	_puff_mesh.size = Vector3(0.03, 0.03, 0.03)
	# 0/1 poussière béton, 2 étincelles métal, 3 éclats bois
	for col in [Color(0.86, 0.79, 0.64, 0.95), Color(0.56, 0.49, 0.39, 0.95),
			Color(1.0, 0.82, 0.48, 0.95), Color(0.69, 0.52, 0.31, 0.95)]:
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.albedo_color = col
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_puff_mats.append(pm)
	var fx_parent := get_parent()
	if fx_parent == null:
		fx_parent = self
	for i in range(PUFF_POOL_SIZE):
		var pmi := MeshInstance3D.new()
		pmi.name = "ImpactPuff%d" % i
		pmi.mesh = _puff_mesh
		pmi.material_override = _puff_mats[0]
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.visible = false
		fx_parent.add_child(pmi)
		_puff_pool.append({
			"mesh": pmi, "active": false, "vel": Vector3.ZERO, "spin": Vector3.ZERO,
			"life": 0.0, "max_life": 1.0, "scale": 1.0,
		})

	# Pools recyclés (zéro allocation au tir) : 36 douilles et 64 impacts.
	_shells.clear()
	_shell_cursor = 0
	for i in range(SHELL_POOL_SIZE):
		var shell := MeshInstance3D.new()
		shell.name = "ShellCasing%d" % i
		shell.mesh = _shell_mesh
		shell.material_override = _shell_mat
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shell.visible = false
		fx_parent.add_child(shell)
		_shells.append({
			"mesh": shell, "active": false, "vel": Vector3.ZERO,
			"spin": Vector3.ZERO, "life": 0.0,
		})
	_impacts.clear()
	_impact_cursor = 0
	_impact_count = 0
	_impact_quad = QuadMesh.new()
	_impact_quad.size = Vector2(0.1, 0.1)
	for i in range(MAX_IMPACTS):
		var marker := MeshInstance3D.new()
		marker.name = "BulletHole%d" % i
		marker.mesh = _impact_quad
		marker.material_override = _impact_mat
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.visible = false
		fx_parent.add_child(marker)
		_impacts.append(marker)

	for i in range(1, 4):
		var sand := _load_stream(GameData.audio_path("step_sand_%d" % i))
		if sand != null:
			_step_streams_sand.append(sand)
		var stone := _load_stream(GameData.audio_path("step_stone_%d" % i))
		if stone != null:
			_step_streams_stone.append(stone)


func _load_stream(path: String) -> AudioStream:
	if path == "" or not ResourceLoader.exists(path):
		return null
	return load(path) as AudioStream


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


func _disable_shadow_cast(node: Node) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadow_cast(child)


func _find_muzzle_local(root: Node3D, raw: AABB) -> Vector3:
	# Équivalent de findMuzzleLocal (WeaponModels.js) : moyenne des sommets
	# situés à l'extrémité avant (+X) du modèle, dans le repère de root.
	var tol: float = maxf(0.01, raw.size.x * 0.01)
	var max_x := raw.position.x + raw.size.x
	var sum := Vector3.ZERO
	var count := 0
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var px: Transform3D = item[1]
		var local := px
		if n != root and n is Node3D:
			local = px * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var faces: PackedVector3Array = (n as MeshInstance3D).mesh.get_faces()
			for v in faces:
				var p: Vector3 = local * v
				if p.x >= max_x - tol:
					sum += p
					count += 1
		for child in n.get_children():
			stack.append([child, local])
	if count > 0:
		return sum / float(count)
	return Vector3(max_x, raw.get_center().y, raw.get_center().z)


## Équivalent de _find_muzzle_local pour les modèles Vinish orientés +Z
## (canon vers +Z dans le repère GLB) : moyenne des sommets à l'extrémité +Z.
func _find_muzzle_local_z(root: Node3D, raw: AABB) -> Vector3:
	var tol: float = maxf(0.01, raw.size.z * 0.01)
	var max_z := raw.position.z + raw.size.z
	var sum := Vector3.ZERO
	var count := 0
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var px: Transform3D = item[1]
		var local := px
		if n != root and n is Node3D:
			local = px * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var faces: PackedVector3Array = (n as MeshInstance3D).mesh.get_faces()
			for v in faces:
				var pt: Vector3 = local * v
				if pt.z >= max_z - tol:
					sum += pt
					count += 1
		for child in n.get_children():
			stack.append([child, local])
	if count > 0:
		return sum / float(count)
	return Vector3(raw.get_center().x, raw.get_center().y, max_z)


# ===========================================================================
# Entrées
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if not alive:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		var ads_factor := 1.0
		if ads:
			ads_factor = maxf(0.4, camera.fov / maxf(1.0, UserSettings.fov))
		var sens := mouse_look_scale(ads_factor)
		yaw -= m.relative.x * sens
		pitch -= m.relative.y * sens
		pitch = clampf(pitch, -1.45, 1.45)
		_add_sway(m.relative.x, m.relative.y)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		# Double-tap de l'action Sprint (suit un remapping éventuel, item 7).
		if k.is_action("sprint"):
			var now := Time.get_ticks_msec()
			if now - _last_sprint_tap_ms < 340:
				_try_start_tactical_sprint()
			_last_sprint_tap_ms = now


# ===========================================================================
# Boucle physique
# ===========================================================================
func _physics_process(dt: float) -> void:
	if not alive:
		return
	if tuning_mode:
		_ensure_tuning_from_base()
		# Mode réglage : pas de déplacement / tir / caméra. La pose viewmodel
		# (hip ou aperçu ADS), le FOV et le viewmodel sont mis à jour une seule
		# fois par frame dans _process (évite le double bob qui faisait trembler
		# l'arme pendant les réglages).
		ads = tuning_preview_ads
		_ensure_tuning_state(ads)
		return

	# Changement d'arme du loadout : 1 / 2 (clavier), R1/L1 (RB/LB) pour faire
	# défiler, ou croix haut / droite (manette) pour choisir directement.
	if not _tacmap_open():
		if Input.is_action_just_pressed("weapon_next"):
			_cycle_weapon(1)
		elif Input.is_action_just_pressed("weapon_prev"):
			_cycle_weapon(-1)
		elif Input.is_action_just_pressed("weapon_1"):
			equip_slot("primary")
		elif Input.is_action_just_pressed("weapon_2"):
			equip_slot("secondary")

	if _slide_cooldown > 0.0:
		_slide_cooldown = maxf(0.0, _slide_cooldown - dt)

	# Manette : sticks analogiques (gauche = déplacement, droit = visée).
	var joy_device := _get_joypad()
	if joy_device != -1:
		pad_move = _radial_deadzone(
			Input.get_joy_axis(joy_device, JOY_AXIS_LEFT_X),
			Input.get_joy_axis(joy_device, JOY_AXIS_LEFT_Y),
			UserSettings.pad_move_deadzone,
			GameSettings.GP_MOVE_EXPONENT
		)
		var look := _read_pad_look(joy_device)
		if look.length_squared() > 0.0:
			var scope_mult := 1.0
			if ads:
				scope_mult = maxf(0.5, float(weapon["ads_fov"]) / maxf(1.0, UserSettings.fov))
			var look_speed := pad_look_speed(scope_mult)
			yaw -= look.x * look_speed * dt
			pitch -= look.y * look_speed * 0.78 * dt
			pitch = clampf(pitch, -1.42, 1.42)
			_add_sway(look.x * 16.0, look.y * 16.0)
	else:
		pad_move = Vector2.ZERO
		_gp_look_calibrated = false
	pad_mag = pad_move.length()

	# Entrées clavier/souris + stick gauche (additionnées comme dans player.js)
	var kb_input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var kb_moving := kb_input.length() > 0.04
	var pad_moving := pad_mag > 0.04
	var pad_silent_walk := pad_moving and not kb_moving and pad_mag < GameSettings.GP_WALK_MAX
	var pad_sprint := pad_moving and not kb_moving and pad_mag >= GameSettings.GP_SPRINT_THRESHOLD

	var fwd := -kb_input.y - pad_move.y
	var strafe := kb_input.x + pad_move.x
	var raw_len := sqrt(fwd * fwd + strafe * strafe)
	var is_moving := raw_len > 0.04
	var forward_input := fwd > 0.15
	var shift_held := Input.is_action_pressed("sprint")
	var alt_held := Input.is_action_pressed("tactical_walk")
	var crouch_key := Input.is_action_pressed("crouch")

	if Input.is_action_just_pressed("tactical_sprint"):
		_try_start_tactical_sprint("pad")

	tactical_walk = alt_held or pad_silent_walk
	ads = Input.is_action_pressed("aim") and reload_timer <= 0.0 and _slide_timer <= 0.0
	_ensure_tuning_state(ads)
	if ads:
		tac_sprint_active = false

	# Accroupi manette (B) : bascule, ou glissade si le joueur sprinte
	if not _tacmap_open() and Input.is_action_just_pressed("crouch_pad"):
		var slide_ok := _slide_timer <= 0.0 and _slide_cooldown <= 0.0 and is_on_floor() \
			and forward_input and not tactical_walk and not ads
		if slide_ok and (sprinting or tactical_sprint or tac_sprint_active or pad_sprint or shift_held):
			_start_slide()
			gp_crouch_toggle = false
		else:
			gp_crouch_toggle = not gp_crouch_toggle

	# Déclenchement de la glissade : accroupi pendant un sprint
	if Input.is_action_just_pressed("crouch") and _slide_timer <= 0.0 and _slide_cooldown <= 0.0 \
			and is_on_floor() and forward_input and (sprinting or tactical_sprint or shift_held) \
			and not tactical_walk and not ads:
		_start_slide()

	if _slide_timer > 0.0:
		crouching = true
	else:
		crouching = crouch_key or gp_crouch_toggle

	# Sprint tactique (double Shift clavier / L3 manette) : durée limitée + recharge
	if tac_sprint_active:
		if crouching or tactical_walk or not forward_input or ads:
			tac_sprint_active = false
		elif _tac_sprint_source == "pad":
			if pad_mag < 0.3:
				tac_sprint_active = false
		elif not shift_held:
			tac_sprint_active = false
	if tac_sprint_active:
		tac_sprint_stamina = maxf(0.0, tac_sprint_stamina - dt)
		if tac_sprint_stamina <= 0.0:
			tac_sprint_active = false
			tac_sprint_exhausted = true
	else:
		tac_sprint_stamina = minf(
			float(cfg["tac_sprint_duration"]),
			tac_sprint_stamina + float(cfg["tac_sprint_recharge"]) * dt
		)
		if tac_sprint_exhausted and tac_sprint_stamina >= float(cfg["tac_sprint_player_restart"]):
			tac_sprint_exhausted = false

	tactical_sprint = tac_sprint_active and is_moving and forward_input and not crouching and not tactical_walk and not ads
	sprinting = not tactical_sprint and is_moving and forward_input and not crouching and not tactical_walk and not ads and (shift_held or pad_sprint)

	# Vitesse cible (identique à player.js)
	var speed := float(cfg["run_speed"])
	if crouching:
		speed = float(cfg["crouch_speed"])
	elif tactical_walk:
		speed = float(cfg["tactical_walk_speed"])
	elif tactical_sprint:
		speed = float(cfg["tactical_sprint_speed"])
	elif sprinting:
		speed = float(cfg["sprint_speed"])
	speed *= float(weapon.get("move_speed_mult", 1.0))
	if ads:
		speed *= 0.68

	_moving_input = raw_len > 0.2 or pad_mag > 0.05
	# Direction de déplacement normalisée (échelles / hissage, comme player.js)
	var move_dir := Vector2.ZERO
	if raw_len > 0.04:
		var nf := fwd / raw_len
		var ns := strafe / raw_len
		var sin_y := sin(yaw)
		var cos_y := cos(yaw)
		move_dir = Vector2(-sin_y * nf + cos_y * ns, -cos_y * nf - sin_y * ns)

	# Échelles & hissage : état 1 = accroché, 2 = hissage en cours (déplacement géré)
	var ladder_state := _update_ladders(dt, move_dir, raw_len)

	var was_sliding := _slide_timer > 0.0
	var slide_plan_speed := 0.0
	if ladder_state == 0:
		if _slide_timer > 0.0:
			_slide_timer = maxf(0.0, _slide_timer - dt)
			var k: float = maxf(0.0, _slide_timer / float(cfg["slide_duration"]))
			var plan := Vector3(_slide_vx, 0.0, _slide_vz) * (0.35 + 0.65 * k)
			velocity.x = plan.x
			velocity.z = plan.z
			slide_plan_speed = plan.length()
			if _slide_timer <= 0.0:
				_end_slide()
		elif raw_len > 0.04:
			var clamped: float = minf(1.0, raw_len)
			var nf2 := fwd / raw_len
			var ns2 := strafe / raw_len
			var sin_y2 := sin(yaw)
			var cos_y2 := cos(yaw)
			velocity.x = (-sin_y2 * nf2 + cos_y2 * ns2) * speed * clamped
			velocity.z = (-cos_y2 * nf2 - sin_y2 * ns2) * speed * clamped
		else:
			velocity.x = move_toward(velocity.x, 0.0, 60.0 * dt)
			velocity.z = move_toward(velocity.z, 0.0, 60.0 * dt)

		# Saut + gravité
		if Input.is_action_just_pressed("jump") and is_on_floor() and not crouching and _slide_timer <= 0.0:
			velocity.y = float(cfg["jump_velocity"])
			if jump_sfx != null and jump_sfx.stream != null:
				jump_sfx.pitch_scale = randf_range(0.96, 1.04)
				jump_sfx.play()
		else:
			if not is_on_floor():
				velocity.y -= float(cfg["gravity"]) * dt
			elif velocity.y < 0.0:
				velocity.y = 0.0

		move_and_slide()
		if alive:
			_check_glass_collision()

	if was_sliding and _slide_timer > 0.0 and ladder_state == 0:
		var actual := Vector2(velocity.x, velocity.z).length()
		if actual < slide_plan_speed * 0.25:
			_end_slide()

	# Hauteur des yeux (accroupi / debout)
	var target_eye: float = float(cfg["player_crouch_eye_height"]) if crouching else float(cfg["player_eye_height"])
	_eye_height = lerpf(_eye_height, target_eye, 1.0 - exp(-14.0 * dt))
	head.position.y = _eye_height

	# Pas (seulement en course / sprint, pas en marche tactique ni accroupi)
	if ladder_state == 0 and is_on_floor() and not tactical_walk and not crouching \
			and _slide_timer <= 0.0 and raw_len > 0.55:
		var moved := Vector2(velocity.x, velocity.z).length() * dt
		_step_dist += moved
		var threshold: float = 2.3
		if tactical_sprint:
			threshold = 2.9
		elif sprinting:
			threshold = 2.6
		if _step_dist > threshold:
			_step_dist = 0.0
			_play_footstep(1.25 if tactical_sprint else (1.1 if sprinting else 1.0))

	# Sécurité : ne jamais tomber hors du monde
	if global_position.y < -20.0:
		global_position = spawn_point + Vector3(0.0, 0.05, 0.0)
		velocity = Vector3.ZERO

	# La pose caméra est appliquée AVANT le tir : le projectile part sur
	# l'orientation réellement affichée à l'écran (le réticule). Le recul
	# ajouté par _fire() ne fait monter la caméra qu'à la frame suivante : le
	# tir atteint donc le point visé, puis le recul se déclenche.
	_apply_look()
	_update_weapon(dt)
	_update_wall_block(dt)


# ===========================================================================
# Échelles & hissage (portage de player.js : climbLadder, mantleTimer)
# ===========================================================================
func _ladder_by_id(id: int) -> Dictionary:
	if id < 0:
		return {}
	var builder := get_tree().get_first_node_in_group("arena_builder")
	if builder == null:
		return {}
	var arr: Array = builder.get("ladders")
	if id >= 0 and id < arr.size():
		return arr[id]
	return {}


func _start_mantle(to: Vector3, ladder_id: int = -1) -> void:
	mantle_timer = 0.32
	mantle_duration = 0.32
	mantle_from = global_position
	mantle_to = to
	mantle_ladder_id = ladder_id
	velocity = Vector3.ZERO
	ads = false


func _play_ladder_sound(descending: bool) -> void:
	if ladder_sfx == null or ladder_sfx.stream == null:
		return
	ladder_sfx.pitch_scale = (0.86 if descending else 0.97) + randf() * 0.08
	ladder_sfx.play()


## Retourne 0 = déplacement normal, 1 = accroché à une échelle, 2 = hissage.
func _update_ladders(dt: float, move_dir: Vector2, raw_len: float) -> int:
	if ladder_cooldown > 0.0:
		ladder_cooldown = maxf(0.0, ladder_cooldown - dt)
	var builder := get_tree().get_first_node_in_group("arena_builder")
	if builder == null:
		return 0

	# Saut pour quitter l'échelle (Espace / A) : écart vers l'extérieur + impulsion
	if climb_ladder_id >= 0 and mantle_timer <= 0.0 and Input.is_action_just_pressed("jump"):
		var lj: Dictionary = _ladder_by_id(climb_ladder_id)
		if not lj.is_empty():
			global_position -= Vector3(float(lj["in_x"]), 0.0, float(lj["in_z"])) * 0.42
			velocity = Vector3(0.0, float(cfg["jump_velocity"]) * 0.62, 0.0)
			climb_ladder_id = -1
			ladder_climb_dir = 0
			ladder_cooldown = 0.35
			if jump_sfx != null and jump_sfx.stream != null:
				jump_sfx.pitch_scale = randf_range(0.96, 1.04)
				jump_sfx.play()
			return 0

	# Hissage en cours : trajet interpolé vers le rebord (smoothstep)
	if mantle_timer > 0.0:
		mantle_timer = maxf(0.0, mantle_timer - dt)
		var t := 1.0 - mantle_timer / maxf(0.01, mantle_duration)
		var k := t * t * (3.0 - 2.0 * t)
		var pos := global_position
		pos.x = lerpf(mantle_from.x, mantle_to.x, k)
		pos.z = lerpf(mantle_from.z, mantle_to.z, k)
		pos.y = lerpf(mantle_from.y, mantle_to.y, minf(1.0, k * 1.35))
		global_position = pos
		velocity = Vector3.ZERO
		if mantle_timer <= 0.0:
			global_position = mantle_to
			if mantle_ladder_id >= 0:
				climb_ladder_id = mantle_ladder_id
				mantle_ladder_id = -1
				ladder_cooldown = 0.0
			else:
				mantle_ladder_id = -1
		return 2

	# Détection de l'échelle (zone devant le mur, rattrapage d'approche de biais)
	var ladder: Dictionary = builder.call("get_ladder_at", global_position)
	if ladder.is_empty() and ladder_cooldown <= 0.0 and raw_len > 0.2:
		var near: Dictionary = builder.call("get_ladder_near", global_position, 1.45)
		if not near.is_empty():
			var dot_near: float = move_dir.x * float(near["in_x"]) + move_dir.y * float(near["in_z"])
			if dot_near > 0.35:
				ladder = near

	if not ladder.is_empty() and ladder_cooldown <= 0.0:
		var lid := int(ladder["id"])
		var toward: float = move_dir.x * float(ladder["in_x"]) + move_dir.y * float(ladder["in_z"])
		var exit_y := float(ladder["exit_y"])
		var top_y := float(ladder["top_y"])
		var on_roof_level := absf(global_position.y - exit_y) < 0.55
		if climb_ladder_id != lid:
			if on_roof_level:
				# Depuis le toit : marcher vers la façade → hissage par-dessus l'acrotère
				if is_on_floor() and raw_len > 0.2 and toward < -0.25:
					_start_mantle(Vector3(float(ladder["x"]), top_y - 0.06, float(ladder["z"])), lid)
					return 2
			elif raw_len > 0.2 and toward > 0.25 and global_position.y < top_y - 0.15:
				climb_ladder_id = lid

	# Montée / descente fluide, verrouillé sur l'axe de l'échelle
	if climb_ladder_id >= 0:
		var l: Dictionary = _ladder_by_id(climb_ladder_id)
		if l.is_empty() or ladder.is_empty() or int(ladder["id"]) != climb_ladder_id:
			climb_ladder_id = -1
			ladder_climb_dir = 0
			return 0
		var toward2: float = move_dir.x * float(l["in_x"]) + move_dir.y * float(l["in_z"])
		var exit_y2 := float(l["exit_y"])
		var top_y2 := float(l["top_y"])
		var base_y := float(l["base_y"])
		var pos2 := global_position
		var k2 := minf(1.0, dt * 16.0)
		pos2.x += (float(l["x"]) - pos2.x) * k2
		pos2.z += (float(l["z"]) - pos2.z) * k2
		var climb := 1 if toward2 > 0.2 else (-1 if toward2 < -0.2 else 0)
		if climb != 0:
			var prev_y := pos2.y
			pos2.y = clampf(pos2.y + float(climb) * float(cfg["ladder_speed"]) * dt, base_y, top_y2)
			var moved_y := absf(pos2.y - prev_y)
			climb_dist += moved_y
			if moved_y > 0.0005:
				if climb > 0:
					if ladder_climb_dir != 1:
						ladder_climb_dir = 1
						climb_dist = 0.0
						_play_ladder_sound(false)
					elif climb_dist > 1.7:
						climb_dist = 0.0
						_play_ladder_sound(false)
				else:
					if ladder_climb_dir != -1:
						ladder_climb_dir = -1
						climb_dist = 0.0
						_play_ladder_sound(true)
					elif climb_dist > 1.7:
						climb_dist = 0.0
						_play_ladder_sound(true)
		global_position = pos2
		velocity = Vector3.ZERO
		sprinting = false
		tactical_sprint = false
		tac_sprint_active = false
		ads = false
		if pos2.y >= top_y2 - 0.01 and climb > 0:
			# Haut de l'échelle : bascule fluide sur le toit
			_start_mantle(Vector3(float(l["exit_x"]), exit_y2, float(l["exit_z"])), -1)
			climb_ladder_id = -1
			ladder_climb_dir = 0
			return 2
		elif pos2.y <= base_y + 0.01 and climb < 0:
			# Bas de l'échelle : pieds au sol
			pos2.y = base_y
			global_position = pos2
			climb_ladder_id = -1
			ladder_cooldown = 0.2
			ladder_climb_dir = 0
			return 0
		return 1
	return 0


func _process(dt: float) -> void:
	# Éclair de bouche : fondu additif sur 60 ms (comme WeaponViewModel.update)
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - dt)
		var k := _flash_timer / _flash_max
		if _flash_star_mat != null:
			_flash_star_mat.albedo_color = Color(1.0, 1.0, 1.0, k * 0.95)
			_flash_core_mat.albedo_color = Color(1.0, 1.0, 1.0, k)
		if flash_light != null:
			flash_light.light_energy = 2.4 * k
		if _flash_timer <= 0.0:
			if muzzle_flash != null:
				muzzle_flash.visible = false
			if flash_light != null:
				flash_light.visible = false
	_update_shells(dt)
	_update_impact_puffs(dt)

	# Récupération du recul style Warzone : le recul s'accumule pendant la
	# rafale (motif vertical + dérive horizontale en S), puis la visée revient
	# progressivement à sa position d'origine après un court délai sans tir.
	_recoil_recover_delay = maxf(0.0, _recoil_recover_delay - dt)
	if _recoil_recover_delay <= 0.0:
		_recoil_shot_index = 0
		var rec := 1.0 - exp(-8.5 * dt)
		recoil_pitch = lerpf(recoil_pitch, 0.0, rec)
		recoil_yaw = lerpf(recoil_yaw, 0.0, rec)
	_fire_bloom = lerpf(_fire_bloom, 0.0, minf(1.0, dt * 5.2))
	_sway = _sway.lerp(Vector2.ZERO, minf(1.0, dt * 10.0))
	_vm_recoil_z = lerpf(_vm_recoil_z, 0.0, minf(1.0, dt * 16.0))
	_vm_recoil_pitch = lerpf(_vm_recoil_pitch, 0.0, minf(1.0, dt * 14.0))
	_vm_recoil_yaw = lerpf(_vm_recoil_yaw, 0.0, minf(1.0, dt * 14.0))
	# Culasse : recul rapide au tir puis retour (recul de culasse + verrouillage
	# en arrière pendant la phase culasse du rechargement)
	_bolt_kick = lerpf(_bolt_kick, 0.0, minf(1.0, dt * 7.5))
	_vm_shake = maxf(0.0, _vm_shake - dt * 4.8)
	_vm_shake_time += dt * 42.0
	var bolt_offset := _bolt_kick * _bolt_travel
	if reload_timer > 0.0:
		var rt := clampf(1.0 - reload_timer / float(weapon["reload_time"]), 0.0, 1.0)
		if rt >= 0.68 and rt < 0.86:
			bolt_offset = maxf(bolt_offset, sin(((rt - 0.68) / 0.18) * PI) * _bolt_travel)
		elif rt >= 0.86:
			bolt_offset = maxf(bolt_offset, (1.0 - (rt - 0.86) / 0.14) * _bolt_travel)
	if _bolt_node != null and is_instance_valid(_bolt_node):
		_bolt_node.position = _bolt_base + Vector3(0.0, 0.0, bolt_offset)

	# Visée (ADS) : transition douce du FOV (72 base, élargi sprint/glissade)
	var ads_target := 1.0 if ads else 0.0
	_aim_t = lerpf(_aim_t, ads_target, minf(1.0, dt * 14.0))
	var base_fov: float = maxf(1.0, UserSettings.fov)
	var target_fov: float = _ads_fov_effective() if ads else base_fov
	if not ads:
		if _slide_timer > 0.0:
			var sl_k := clampf(_slide_timer / float(cfg["slide_duration"]), 0.0, 1.0)
			target_fov = base_fov + 5.0 + 5.0 * sl_k
		elif tactical_sprint:
			target_fov = base_fov + 6.0
		elif sprinting:
			target_fov = base_fov + 3.0
	camera.fov = lerpf(camera.fov, target_fov, minf(1.0, dt * 12.0))
	if absf(camera.fov - target_fov) < 0.06:
		camera.fov = target_fov
	_update_viewmodel(dt)


# ===========================================================================
# Mouvement : helpers
# ===========================================================================
func _tacmap_open() -> bool:
	var arena := get_parent()
	if arena == null:
		return false
	var h: Variant = arena.get("hud")
	if h != null and h.has_method("is_tacmap_open"):
		return bool(h.call("is_tacmap_open"))
	return false


## Traversée d'une vitre au contact (marche, saut, glissade) : même test AABB
## que _checkGlassCollision de combat.js.
func _check_glass_collision() -> void:
	var builder := get_tree().get_first_node_in_group("arena_builder")
	if builder == null:
		return
	var panes: Array = builder.get("glass_panes")
	if panes.is_empty():
		return
	var r: float = float(cfg["player_radius"])
	var h: float = 1.26 if crouching else float(cfg["player_height"])
	var p := global_position
	for i in range(panes.size()):
		var pane: Dictionary = panes[i]
		if bool(pane["broken"]):
			continue
		var ctr: Vector3 = pane["center"]
		var sz: Vector3 = pane["size"]
		var pb: Variant = pane.get("basis")
		if pb is Basis:
			# Vitre orientée (Sable II) : test OBB avec la capsule du joueur.
			var b := pb as Basis
			var hx := sz.x * 0.5
			var hy := sz.y * 0.5
			var hz := sz.z * 0.5
			var mid := Vector3(p.x, p.y + h * 0.5, p.z) - ctr
			var lp := b.transposed() * mid
			if absf(lp.x) > hx + r or absf(lp.z) > hz + r or absf(lp.y) > hy + h * 0.5:
				continue
			var lcl := Vector3(clampf(lp.x, -hx, hx), clampf(lp.y, -hy, hy), clampf(lp.z, -hz, hz))
			var point2 := ctr + b * lcl
			var dl := lp - lcl
			var n2 := b * Vector3(signf(dl.x), 0.0, signf(dl.z))
			if n2.length_squared() < 0.01:
				n2 = b * Vector3(0.0, 0.0, 1.0 if dl.z >= 0.0 else -1.0)
			builder.call("break_glass", i, point2, n2.normalized())
			continue
		var hx2 := sz.x * 0.5
		var hy2 := sz.y * 0.5
		var hz2 := sz.z * 0.5
		if p.x + r < ctr.x - hx2 or p.x - r > ctr.x + hx2:
			continue
		if p.z + r < ctr.z - hz2 or p.z - r > ctr.z + hz2:
			continue
		if p.y + h < ctr.y - hy2 or p.y > ctr.y + hy2:
			continue
		var point := Vector3(
			clampf(p.x, ctr.x - hx2, ctr.x + hx2),
			clampf(p.y + h * 0.5, ctr.y - hy2, ctr.y + hy2),
			clampf(p.z, ctr.z - hz2, ctr.z + hz2)
		)
		var normal := Vector3.ZERO
		if absf(point.x - ctr.x) >= hx2 - 0.002:
			normal = Vector3(signf(p.x - ctr.x), 0.0, 0.0)
		elif absf(point.z - ctr.z) >= hz2 - 0.002:
			normal = Vector3(0.0, 0.0, signf(p.z - ctr.z))
		builder.call("break_glass", i, point, normal)


func _get_joypad() -> int:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		_gp_device = -1
		return -1
	if not pads.has(_gp_device):
		_gp_device = int(pads[0])
		_gp_look_calibrated = false
		_gp_look_bias = Vector2.ZERO
	return _gp_device


## Sensibilité de visée souris (radians par pixel de mouvement), réglable
## dans les paramètres (UserSettings.mouse_sensitivity).
func mouse_look_scale(ads_factor: float = 1.0) -> float:
	return MOUSE_SENS_BASE * UserSettings.mouse_sensitivity * ads_factor


## Vitesse de visée manette (rad/s), réglable dans les paramètres
## (UserSettings.pad_look_sensitivity, multiplicateur de GP_LOOK_SENS).
func pad_look_speed(scope_mult: float = 1.0) -> float:
	return GameSettings.GP_LOOK_SENS * UserSettings.pad_look_sensitivity * scope_mult


func _radial_deadzone(x: float, y: float, deadzone: float, exponent: float) -> Vector2:
	var mag := sqrt(x * x + y * y)
	if mag < deadzone:
		return Vector2.ZERO
	var clamped: float = minf(1.0, (mag - deadzone) / (1.0 - deadzone))
	var curved: float = pow(clamped, exponent)
	return Vector2(x, y) * (curved / mag)


func _read_pad_look(device: int) -> Vector2:
	var rx := Input.get_joy_axis(device, JOY_AXIS_RIGHT_X)
	var ry := Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)
	var raw_mag := sqrt(rx * rx + ry * ry)
	# Apprentissage du point de repos du stick droit (dérive d'une manette usée),
	# comme GamepadManager.poll dans js/core/gamepad.js.
	if not _gp_look_calibrated:
		if raw_mag < 0.45:
			_gp_look_bias = Vector2(rx, ry)
			_gp_look_calibrated = true
	elif raw_mag < 0.3:
		var rate := 0.01 if raw_mag < 0.08 else 0.0008
		_gp_look_bias.x += (rx - _gp_look_bias.x) * rate
		_gp_look_bias.y += (ry - _gp_look_bias.y) * rate
	var look := _radial_deadzone(
		rx - _gp_look_bias.x,
		ry - _gp_look_bias.y,
		UserSettings.pad_look_deadzone,
		GameSettings.GP_LOOK_EXPONENT
	)
	if look.length() < 0.012:
		return Vector2.ZERO
	return look


func _try_start_tactical_sprint(source: String = "key") -> void:
	if not alive or crouching or tactical_walk or ads or _slide_timer > 0.0:
		return
	if tac_sprint_exhausted:
		return
	if tac_sprint_stamina < float(cfg["tac_sprint_min"]):
		return
	if source == "pad":
		if _gp_device == -1 or pad_mag < 0.3 or -pad_move.y < 0.15:
			return
	elif not Input.is_action_pressed("move_forward"):
		return
	tac_sprint_active = true
	_tac_sprint_source = source


func _start_slide() -> void:
	var dir := Vector3(velocity.x, 0.0, velocity.z)
	if dir.length() < 1.0:
		dir = Vector3(-sin(yaw), 0.0, -cos(yaw))
	dir = dir.normalized()
	var cur_speed := Vector2(velocity.x, velocity.z).length()
	cur_speed = maxf(cur_speed, float(cfg["run_speed"]) * float(weapon.get("move_speed_mult", 1.0)))
	_slide_vx = dir.x * cur_speed * float(cfg["slide_speed_mult"])
	_slide_vz = dir.z * cur_speed * float(cfg["slide_speed_mult"])
	_slide_timer = float(cfg["slide_duration"])
	tac_sprint_active = false
	if slide_sfx != null and slide_sfx.stream != null:
		slide_sfx.pitch_scale = randf_range(0.97, 1.03)
		slide_sfx.play()


func _end_slide() -> void:
	_slide_timer = 0.0
	_slide_vx = 0.0
	_slide_vz = 0.0
	_slide_cooldown = float(cfg["slide_cooldown"])


func _apply_look() -> void:
	rotation.y = yaw
	if head == null:
		return
	head.rotation.x = clampf(pitch + recoil_pitch, -1.45, 1.45)
	head.rotation.y = recoil_yaw
	# Micro-tremblement caméra en tir automatique soutenu (Warzone)
	head.rotation.z = sin(_vm_shake_time * 1.71) * 0.0038 * _vm_shake
	if camera != null:
		var roll := 0.0
		if _slide_timer > 0.0:
			var slide_k := clampf(_slide_timer / float(cfg["slide_duration"]), 0.0, 1.0)
			roll = sin(slide_k * PI) * float(cfg["slide_camera_roll"])
		camera.rotation.z = roll


func _play_footstep(vol_mult: float) -> void:
	var stream: AudioStream = null
	var in_site := false
	for site in sites:
		var c: Vector3 = site["center"]
		var r: float = float(site["radius"])
		if Vector2(global_position.x - c.x, global_position.z - c.z).length() <= r:
			in_site = true
			break
	var pool := _step_streams_stone if in_site else _step_streams_sand
	if pool.is_empty():
		return
	stream = pool[randi() % pool.size()]
	step_sfx.stream = stream
	step_sfx.volume_db = -10.0 + linear_to_db(clampf(vol_mult, 0.1, 2.0))
	step_sfx.pitch_scale = randf_range(0.94, 1.06)
	step_sfx.play()


# ===========================================================================
# Arme
# ===========================================================================
func _update_weapon(dt: float) -> void:
	fire_cooldown = maxf(0.0, fire_cooldown - dt)
	if reload_timer > 0.0:
		reload_timer = maxf(0.0, reload_timer - dt)
		if _shell_reload_active:
			_shell_reload_elapsed += dt
			_fill_shotgun_shells()
			if reload_timer <= 0.0:
				while _shell_reload_done < _shell_reload_total:
					if not _insert_shotgun_shell():
						break
				_shell_reload_active = false
				reload_changed.emit(false)
				ammo_changed.emit(mag, reserve)
		elif reload_timer <= 0.0:
			var need: int = int(weapon["mag_size"]) - mag
			if infinite_ammo:
				# Munitions infinies : chargeur rechargé, réserve intacte
				mag += need
			else:
				var take: int = mini(need, reserve)
				mag += take
				reserve -= take
			reload_changed.emit(false)
			ammo_changed.emit(mag, reserve)

	if Input.is_action_just_pressed("reload") and reload_timer <= 0.0 \
			and mag < int(weapon["mag_size"]) and (reserve > 0 or infinite_ammo):
		start_reload()

	if reload_timer <= 0.0 and _slide_timer <= 0.0:
		var want_fire := Input.is_action_pressed("shoot") if bool(weapon["auto"]) else Input.is_action_just_pressed("shoot")
		if want_fire and fire_cooldown <= 0.0:
			if mag > 0:
				_fire()
			elif reserve > 0 or infinite_ammo:
				start_reload()


func _is_shotgun_weapon() -> bool:
	return str(weapon.get("family", "")) == "shotgun" or str(weapon.get("category", "")) == "shotgun"


## Seuls les fusils à pompe rechargent cartouche par cartouche ; les fusils à
## bascule (canon scié juxtaposé, Baikal IZH-18) s'ouvrent une seule fois.
func _uses_shell_reload() -> bool:
	return _is_shotgun_weapon() and str(weapon.get("reload_mode", "")) != "break"


## Insère une cartouche de shotgun (mag +1, réserve -1 sauf munitions infinies)
## et joue le son de rechargement une fois par cartouche.
func _insert_shotgun_shell() -> bool:
	if _shell_reload_done >= _shell_reload_total or mag >= int(weapon["mag_size"]):
		return false
	if reserve <= 0 and not infinite_ammo:
		return false
	mag += 1
	if not infinite_ammo:
		reserve -= 1
	_shell_reload_done += 1
	reload_shells_inserted = _shell_reload_done
	ammo_changed.emit(mag, reserve)
	if reload_sfx.stream != null:
		reload_sfx.stop()
		reload_sfx.play()
	return true


func _fill_shotgun_shells() -> void:
	while _shell_reload_done < _shell_reload_total:
		var next_time := float(_shell_reload_done) * _shell_reload_interval
		if _shell_reload_elapsed < next_time:
			break
		if not _insert_shotgun_shell():
			break


func start_reload() -> void:
	if reload_timer > 0.0 or mag >= int(weapon["mag_size"]) or (reserve <= 0 and not infinite_ammo):
		return
	reload_timer = float(weapon["reload_time"])
	ads = false
	reload_changed.emit(true)
	_shell_reload_active = false
	_shell_reload_total = 0
	_shell_reload_done = 0
	_shell_reload_elapsed = 0.0
	_shell_reload_interval = 0.0
	reload_shells_inserted = 0
	if _uses_shell_reload():
		var missing: int = int(weapon["mag_size"]) - mag
		var need: int = missing if infinite_ammo else mini(missing, reserve)
		if need <= 0:
			reload_timer = 0.0
			reload_changed.emit(false)
			return
		_shell_reload_active = true
		_shell_reload_total = need
		_shell_reload_interval = float(weapon["reload_time"]) / float(need)
		_insert_shotgun_shell()
		return
	if reload_sfx.stream != null:
		reload_sfx.play()


## Dispersion courante — portage exact de _performRaycastShot (combat.js) :
## baseSpread + spreadExtra (bloom de tir), pénalité de déplacement seulement
## quand on bouge vraiment, lunette non épaulée, tir en l'air, ADS ×0,45.
func _current_spread() -> float:
	var spread: float = float(weapon["base_spread"]) + _fire_bloom
	if _moving_input and not crouching:
		var move_penalty: float = float(weapon["move_spread"])
		if tactical_walk:
			move_penalty *= 0.35
		elif tactical_sprint:
			move_penalty *= 1.9
		elif sprinting:
			move_penalty *= 1.35
		spread += move_penalty
	if bool(weapon.get("has_scope", false)) and not is_scoped():
		spread += float(weapon.get("unscoped_spread", 0.0))
	if not is_on_floor():
		spread += 0.008 if is_scoped() else 0.055
	if ads and not is_scoped():
		spread *= 0.45
	return spread


func get_spread_radians() -> float:
	return _current_spread()


func _fire() -> void:
	mag -= 1
	fire_cooldown = float(weapon["fire_rate"])
	ammo_changed.emit(mag, reserve)
	var cat := str(weapon.get("category", "rifle"))
	var weapon_id_now := str(weapon.get("id", ""))

	# Tir immédiat (son + éclair de bouche) AVANT le recul et le raycast : le
	# coup part et s'entend au même instant, sans attendre les impacts/effets.
	if shoot_sfx.stream != null:
		# Fichiers OGG normalisés (crête -1 dBFS, RMS homogène par famille) :
		# shot_db ne fait que finir d'égaliser la loudness entre les armes.
		# Silencieux : son dédié (assault/smg/sniper/pistol/shotgun_silenced.ogg)
		# et volume réduit de 4 dB supplémentaires.
		var sil := _silenced_active()
		shoot_sfx.volume_db = float(weapon.get("shot_db", 0.0)) + (-4.0 if sil else 0.0)
		shoot_sfx.pitch_scale = randf_range(0.98, 1.03) if sil else randf_range(0.97, 1.04)
		shoot_sfx.play()
	if cat == "shotgun":
		_play_mech_delayed("pump", 0.32, 1.0, weapon_id_now)
	elif cat == "sniper":
		_play_mech_delayed("bolt", 0.55, 0.95, weapon_id_now)
	_flash_timer = _flash_max
	if _flash_star_mat != null:
		_flash_star_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
		_flash_core_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	if muzzle_flash != null:
		muzzle_flash.visible = true
		muzzle_flash.rotation.z = randf() * TAU
		var fs := randf_range(0.75, 1.35)
		if cat == "shotgun" or cat == "sniper":
			fs *= 1.3
		elif cat == "pistol":
			fs *= 0.72
		muzzle_flash.scale = Vector3(fs, fs, fs)
	if flash_light != null:
		flash_light.visible = true
		flash_light.light_energy = 2.4

	# Direction du tir figée AVANT d'ajouter le recul de CE tir : la balle part
	# exactement sur l'orientation actuelle du réticule, puis le recul monte
	# la caméra (le coup touche le point rouge avant que le canon ne se lève).
	var origin := global_position + Vector3(0.0, _eye_height, 0.0)
	var aim_pitch := clampf(pitch + recoil_pitch, -1.45, 1.45)
	var aim_yaw := yaw + recoil_yaw
	var aim_basis := Basis.from_euler(Vector3(aim_pitch, aim_yaw, 0.0), EULER_ORDER_YXZ)
	var base_dir := -aim_basis.z
	var spread := _current_spread()

	# Recul inspiré de Warzone : montée verticale accumulée pendant la rafale,
	# motif horizontal en S (dérive d'un côté puis inversion) avec jitter,
	# premier tir plus fort, léger adoucissement après 9 cartouches, atténuation
	# en ADS et accroupi. Les stats recoil_pitch / recoil_yaw de l'arme pilotent
	# l'ensemble ; la montée continue tant que l'arme tire (aucun plafond de
	# recul : seule la limite physique de visée ~1,45 rad l'arrête).
	var ads_k := 0.68 if ads else 1.0
	if crouching:
		ads_k *= 0.85
	var idx := _recoil_shot_index
	var first_shot := idx == 0
	if first_shot:
		_recoil_h_side = 1.0 if randf() < 0.5 else -1.0
	var climb_k := 1.15 if first_shot else (1.0 if idx < 9 else 0.88)
	recoil_pitch = minf(1.30, recoil_pitch + float(weapon["recoil_pitch"]) * ads_k * climb_k)
	var burst_pos := idx % 10
	var side_k := _recoil_h_side * (1.0 if burst_pos < 5 else -0.75)
	var yaw_kick := (side_k + randf_range(-0.35, 0.35)) * float(weapon["recoil_yaw"]) * ads_k
	recoil_yaw = clampf(recoil_yaw + yaw_kick, -0.45, 0.45)
	_recoil_shot_index = idx + 1
	_recoil_recover_delay = 0.20
	_fire_bloom = minf(0.04, _fire_bloom + float(weapon["recoil_pitch"]) * 0.3)
	var vm_k := 1.0
	if cat == "pistol":
		vm_k = 0.55
	elif cat == "shotgun":
		vm_k = 1.25
	elif cat == "sniper":
		vm_k = 1.35
	# Le kick visuel du viewmodel suit aussi le recul propre à l'arme.
	var recoil_ratio := clampf(float(weapon.get("recoil_pitch", 0.026)) / 0.026, 0.55, 2.2)
	_vm_recoil_z = 0.085 * vm_k * recoil_ratio
	_vm_recoil_pitch = 0.11 * vm_k * recoil_ratio
	_vm_recoil_yaw = clampf(_vm_recoil_yaw + yaw_kick * 1.6 + side_k * 0.012, -0.09, 0.09)
	_bolt_kick = 1.0
	# Tremblement d'arme façon Warzone : s'accumule en tir automatique soutenu
	_vm_shake = minf(1.35, _vm_shake + (0.44 if bool(weapon.get("auto", false)) else 0.30))

	# Rayon(s) tirés depuis la direction figée avant le recul (voir ci-dessus).
	var pellets := int(weapon.get("pellets", 1))
	var max_range := float(weapon["range"])
	if pellets <= 1:
		var d := base_dir
		if spread > 0.0:
			d = (d + aim_basis.x * randf_range(-spread * 0.5, spread * 0.5) \
				+ aim_basis.y * randf_range(-spread * 0.5, spread * 0.5)).normalized()
		_trace_bullet(origin, d, max_range)
	else:
		var extra := float(weapon.get("pellet_spread", 0.05))
		for i in range(pellets):
			var d2 := base_dir \
				+ aim_basis.x * (randf_range(-spread * 0.5, spread * 0.5) + randf_range(-extra * 0.5, extra * 0.5)) \
				+ aim_basis.y * (randf_range(-spread * 0.5, spread * 0.5) + randf_range(-extra * 0.5, extra * 0.5)) \
				+ Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), 0.0) * extra * 0.35
			_trace_bullet(origin, d2.normalized(), max_range)

	_spawn_shell_casing()
	weapon_fired.emit()


## Joue un son mécanique différé (pompe à 0,32 s, culasse sniper à 0,55 s)
## si la même arme est toujours équipée, comme playGunshot du web.
func _play_mech_delayed(key: String, delay: float, pitch: float, expected_id: String) -> void:
	await get_tree().create_timer(delay, false).timeout
	if not alive or str(weapon.get("id", "")) != expected_id:
		return
	var stream: AudioStream = _mech_streams.get(key)
	if mech_sfx == null or stream == null:
		return
	mech_sfx.stream = stream
	mech_sfx.pitch_scale = pitch * randf_range(0.97, 1.03)
	mech_sfx.play()
	_bolt_kick = 1.0


## Trace un projectile (hitscan) et gère vitre / cible / caisse ou baril / mur.
func _trace_bullet(origin: Vector3, dir: Vector3, max_range: float) -> void:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_range)
	query.exclude = [get_rid()]
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space.intersect_ray(query)
	var builder := get_tree().get_first_node_in_group("arena_builder")
	var wall_t := max_range
	if not hit.is_empty():
		wall_t = origin.distance_to(hit["position"] as Vector3)
	if builder != null and builder.has_method("break_glass"):
		var gh := _raycast_sable_glass(origin, dir, wall_t - 0.02, builder)
		if int(gh.get("idx", -1)) >= 0:
			builder.call("break_glass", int(gh["idx"]), gh["pos"], gh["normal"])
			return
	if hit.is_empty():
		return
	var hit_col: Variant = hit.get("collider")
	if hit_col is Node and (hit_col as Node).has_meta("glass_index"):
		if builder != null and builder.has_method("break_glass"):
			builder.call("break_glass", int((hit_col as Node).get_meta("glass_index")), hit["position"], hit["normal"])
	elif hit_col is Node and (hit_col as Node).has_meta("target_index"):
		if builder != null and builder.has_method("hit_target"):
			builder.call("hit_target", int((hit_col as Node).get_meta("target_index")),
				hit["position"], hit["normal"], float(weapon["damage"]))
	elif hit_col is Node and (hit_col as Node).has_meta("breakable_index"):
		var bkind := str((hit_col as Node).get_meta("breakable_kind", "crate"))
		if builder != null and builder.has_method("break_breakable"):
			builder.call("break_breakable", int((hit_col as Node).get_meta("breakable_index")), hit["position"], hit["normal"])
		_spawn_impact_puff(hit["position"], hit["normal"], "wood" if bkind == "crate" else "metal")
	else:
		var surface := "concrete"
		if builder != null and builder.has_method("get_collider_surface"):
			surface = str(builder.call("get_collider_surface", int(hit.get("shape", -1)), hit_col))
		_spawn_impact(hit["position"], hit["normal"], surface)

## Test rayon / vitres orientées Sable II (boîtes OBB sans collision physique).
func _raycast_sable_glass(origin: Vector3, dir: Vector3, max_t: float, builder: Node) -> Dictionary:
	var panes: Array = builder.get("glass_panes")
	var best_idx := -1
	var best_t := max_t
	var best_n := Vector3.ZERO
	for i in range(panes.size()):
		var pane: Dictionary = panes[i]
		if bool(pane.get("broken", false)) or not pane.has("mm_index"):
			continue
		var ctr: Vector3 = pane["center"]
		var sz: Vector3 = pane["size"]
		var b := Basis.IDENTITY
		var pb: Variant = pane.get("basis")
		if pb is Basis:
			b = pb as Basis
		var bt := b.transposed()
		var o := bt * (origin - ctr)
		var d := bt * dir
		var hx := sz.x * 0.5
		var hy := maxf(0.03, sz.y * 0.5)
		var hz := maxf(0.05, sz.z * 0.5)
		var tmin := 0.0
		var tmax := best_t
		var hit_axis := -1
		var hit_sign := 1.0
		var ok := true
		for axis in range(3):
			var oo := o.x
			var dd := d.x
			var hh := hx
			if axis == 1:
				oo = o.y
				dd = d.y
				hh = hy
			elif axis == 2:
				oo = o.z
				dd = d.z
				hh = hz
			if absf(dd) < 0.00001:
				if absf(oo) > hh:
					ok = false
					break
				continue
			var inv := 1.0 / dd
			var t1 := (-hh - oo) * inv
			var t2 := (hh - oo) * inv
			var sg := -1.0
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
				sg = 1.0
			if t1 > tmin:
				tmin = t1
				hit_axis = axis
				hit_sign = sg
			if t2 < tmax:
				tmax = t2
			if tmin > tmax:
				ok = false
				break
		if not ok or tmin <= 0.0 or tmin >= best_t:
			continue
		var nl := Vector3.ZERO
		if hit_axis == 0:
			nl = Vector3(hit_sign, 0.0, 0.0)
		elif hit_axis == 1:
			nl = Vector3(0.0, hit_sign, 0.0)
		else:
			nl = Vector3(0.0, 0.0, hit_sign)
		best_idx = i
		best_t = tmin
		best_n = (b * nl).normalized()
	return {"idx": best_idx, "t": best_t, "pos": origin + dir * best_t, "normal": best_n}


func _spawn_shell_casing() -> void:
	if gun_root == null or _shells.is_empty():
		return
	# Recyclage : réutilise l'emplacement suivant du pool (aucune allocation).
	var s: Dictionary = _shells[_shell_cursor]
	_shell_cursor = (_shell_cursor + 1) % _shells.size()
	var shell: MeshInstance3D = s["mesh"]
	var cat := str(weapon.get("category", "rifle"))
	var sbig := 1.0
	if cat == "sniper":
		sbig = 1.5
	elif cat == "shotgun":
		sbig = 1.35
	elif cat == "pistol":
		sbig = 0.85
	shell.scale = Vector3.ONE * sbig
	shell.visible = true
	shell.global_position = gun_root.global_transform * _eject_local
	shell.rotation = Vector3(randf() * PI, randf() * PI, randf() * PI)
	# Éjection vers la droite et le haut, dans le repère de la caméra
	var cbasis := camera.global_transform.basis
	var vel := cbasis.x * (1.5 + randf() * 1.2) \
		+ cbasis.y * (1.0 + randf() * 0.8) \
		+ cbasis.z * (0.25 + randf() * 0.35)
	s["active"] = true
	s["vel"] = vel
	s["spin"] = Vector3(randf_range(-13.0, 13.0), randf_range(-13.0, 13.0), randf_range(-13.0, 13.0))
	s["life"] = 1.2 + randf() * 0.4


func has_active_shells() -> bool:
	for s in _shells:
		if bool(s.get("active", false)):
			return true
	return false


func _update_shells(dt: float) -> void:
	for s in _shells:
		if not bool(s.get("active", false)):
			continue
		s["life"] = float(s["life"]) - dt
		if float(s["life"]) <= 0.0:
			s["active"] = false
			(s["mesh"] as MeshInstance3D).visible = false
			continue
		var vel: Vector3 = s["vel"]
		vel.y -= 12.0 * dt
		var mesh: MeshInstance3D = s["mesh"]
		var pos := mesh.global_position + vel * dt
		if pos.y < 0.02:
			pos.y = 0.02
			vel.y *= -0.35
			vel.x *= 0.6
			vel.z *= 0.6
			s["spin"] = (s["spin"] as Vector3) * 0.6
		s["vel"] = vel
		mesh.global_position = pos
		mesh.rotation += (s["spin"] as Vector3) * dt


func has_impacts() -> bool:
	return _impact_count > 0


func _spawn_impact(pos: Vector3, normal: Vector3, surface: String = "concrete") -> void:
	# Impact réaliste : trou irrégulier + éclat + fissures (texture procédurale),
	# orienté sur la surface avec rotation aléatoire, + éclats de poussière
	# (ou étincelles sur le métal avec son d'impact métallique). Le maillage
	# d'impact est recyclé depuis le pool (zéro allocation au tir).
	if surface == "metal" and impact_sfx != null and impact_sfx.stream != null:
		impact_sfx.pitch_scale = randf_range(0.94, 1.06)
		impact_sfx.play()
	if _impacts.is_empty():
		_spawn_impact_puff(pos, normal, surface)
		return
	var marker := _impacts[_impact_cursor]
	_impact_cursor = (_impact_cursor + 1) % _impacts.size()
	_impact_count += 1
	var imp_size := randf_range(0.085, 0.12)
	var up := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	var basis := Basis.looking_at(-normal, up)
	basis = Basis(normal, randf() * TAU) * basis
	basis = basis.scaled(Vector3.ONE * (imp_size / 0.1))
	marker.global_transform = Transform3D(basis, pos + normal * 0.012)
	marker.visible = true
	_spawn_impact_puff(pos, normal, surface)


## Petit jet de poussière / étincelles / éclats au point d'impact (pool
## recyclé, zéro allocation : évite tout freeze au premier tir).
func _spawn_impact_puff(pos: Vector3, normal: Vector3, surface: String = "concrete") -> void:
	if _puff_pool.is_empty():
		return
	var up_ref := Vector3.UP if absf(normal.y) < 0.95 else Vector3.RIGHT
	var t1 := normal.cross(up_ref).normalized()
	var t2 := normal.cross(t1).normalized()
	var count := 6
	if surface == "metal":
		count = 9
	for i in range(count):
		var puff: Dictionary = _puff_pool[_puff_cursor]
		_puff_cursor = (_puff_cursor + 1) % _puff_pool.size()
		var mi: MeshInstance3D = puff["mesh"]
		if surface == "metal":
			mi.material_override = _puff_mats[2]
		elif surface == "wood":
			mi.material_override = _puff_mats[3]
		else:
			mi.material_override = _puff_mats[0] if i < 4 else _puff_mats[1]
		var s := randf_range(0.6, 1.3)
		puff["scale"] = s
		mi.scale = Vector3.ONE * s
		mi.visible = true
		mi.global_position = pos + normal * 0.03 \
			+ Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.03), randf_range(-0.03, 0.03))
		mi.rotation = Vector3(randf() * PI, randf() * PI, randf() * PI)
		var dir := normal * randf_range(0.5, 2.0) + t1 * randf_range(-1.1, 1.1) \
			+ t2 * randf_range(-1.1, 1.1) + Vector3.UP * randf_range(0.1, 0.6)
		var life := randf_range(0.28, 0.48)
		puff["active"] = true
		puff["vel"] = dir * 1.35
		puff["spin"] = Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		puff["life"] = life
		puff["max_life"] = life


func _update_impact_puffs(dt: float) -> void:
	for p in _puff_pool:
		if not bool(p["active"]):
			continue
		p["life"] = float(p["life"]) - dt
		var mesh: MeshInstance3D = p["mesh"]
		if float(p["life"]) <= 0.0:
			p["active"] = false
			mesh.visible = false
			continue
		var vel: Vector3 = p["vel"]
		vel.y -= 9.0 * dt
		p["vel"] = vel
		var pos := mesh.global_position + vel * dt
		if pos.y < 0.02:
			pos.y = 0.02
			vel.y *= -0.25
			vel.x *= 0.6
			vel.z *= 0.6
			p["vel"] = vel
		mesh.global_position = pos
		mesh.rotation += (p["spin"] as Vector3) * dt
		var k := clampf(float(p["life"]) / float(p["max_life"]), 0.0, 1.0)
		mesh.scale = Vector3.ONE * float(p["scale"]) * lerpf(0.25, 1.0, k)


func has_active_puffs() -> bool:
	for p in _puff_pool:
		if bool(p["active"]):
			return true
	return false


## Blocage d'arme : rayon court devant la caméra ; quand un mur est plus proche
## que le canon, l'arme se relève (pose « wall block » style CoD) au lieu de
## traverser le mur.
func _update_wall_block(dt: float) -> void:
	var target := 0.0
	if alive and camera != null:
		var origin := camera.global_position
		var dir := -camera.global_transform.basis.z
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * WALL_BLOCK_DIST)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		query.collide_with_areas = false
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var d := (hit["position"] as Vector3).distance_to(origin)
			target = clampf((WALL_BLOCK_DIST - d) / (WALL_BLOCK_DIST - WALL_BLOCK_MIN), 0.0, 1.0)
	_wall_block = lerpf(_wall_block, target, 1.0 - exp(-10.0 * dt))


func _add_sway(dx: float, dy: float) -> void:
	_sway.x = clampf(_sway.x - dx * 0.0002, -0.04, 0.04)
	_sway.y = clampf(_sway.y + dy * 0.0002, -0.03, 0.03)


func get_crosshair_gap() -> float:
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var move_norm := clampf(hspeed / float(cfg["run_speed"]), 0.0, 1.6)
	var gap_base := 5.0 + move_norm * 9.0 + _fire_bloom * 260.0
	if not is_on_floor():
		gap_base += 12.0
	return gap_base * (0.45 if ads else 1.0)


func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)


## Facteur de compensation de la FOV utilisateur pour le viewmodel.
func _viewmodel_fov_comp() -> float:
	# Le viewmodel a sa propre camera (FOV fixe 72 deg / 55 deg en ADS) : pas
	# besoin de compenser le FOV monde ni le zoom ADS.
	return 1.0


func _update_viewmodel_camera() -> void:
	if _vm_camera == null or not is_instance_valid(_vm_camera):
		return
	if camera != null and is_instance_valid(camera):
		_vm_camera.global_transform = camera.global_transform
	# FOV du viewmodel : 72° en hip (référence historique), FOV ADS de l'arme en
	# visée (comme l'ancien rendu caméra monde) pour un cadrage cohérent.
	_vm_camera.fov = lerpf(VIEWMODEL_HIP_FOV, clampf(_ads_fov_effective(), 15.0, 90.0), clampf(_aim_t, 0.0, 1.0))


## Projette un point du viewmodel (repère gun_root) vers l'écran avec la caméra
## viewmodel (FOV 64° hip / 44° ADS) : le repère du tuner tombe exactement sur
## l'arme rendue.
func viewmodel_to_screen(gun_local: Vector3) -> Vector2:
	if gun_root == null or _vm_camera == null:
		return Vector2(-1e9, -1e9)
	var p: Vector3 = gun_root.transform * gun_local
	if p.z >= -0.001:
		return Vector2(-1e9, -1e9)
	var vsize := get_viewport().get_visible_rect().size
	var f := (vsize.y * 0.5) / tan(deg_to_rad(_vm_camera.fov) * 0.5)
	return vsize * 0.5 + Vector2(p.x * f / -p.z, -p.y * f / -p.z)


## Focale verticale en pixels de la caméra viewmodel (convertit un déplacement
## souris en mètres à une profondeur donnée).
func viewmodel_focal_px() -> float:
	if _vm_camera == null:
		return 1.0
	var h := get_viewport().get_visible_rect().size.y
	return maxf(1.0, (h * 0.5) / tan(deg_to_rad(_vm_camera.fov) * 0.5))


func get_viewmodel_anchor_local() -> Vector3:
	return _vm_anchor_local


## Profondeur caméra (z local, négatif devant) du centre de l'arme.
func get_viewmodel_anchor_cam_z() -> float:
	if gun_root == null:
		return -0.4
	return (gun_root.transform * _vm_anchor_local).z


## Transform d'un nœud dans le repère local de gun_root (chaîne des parents).
func _node_xform_in_gun_root(node: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != gun_root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf


func _update_viewmodel(dt: float) -> void:
	_update_viewmodel_camera()
	if gun_root == null:
		return
	var move_norm := 0.0
	if is_on_floor():
		move_norm = minf(1.6, Vector2(velocity.x, velocity.z).length() / float(cfg["run_speed"]))
	else:
		move_norm = 0.15

	# Balancement (bob) : même formule que WeaponViewModel.update.
	# En mode réglage F6 l'arme reste parfaitement fixe pour permettre des
	# ajustements précis (pas de bob, ni de sway, ni de tremblement).
	var bob_x := 0.0
	var bob_y := 0.0
	if not tuning_mode:
		if move_norm > 0.05:
			_bob_time += dt * (6.0 + move_norm * 5.5)
			bob_x = sin(_bob_time) * 0.012 * move_norm
			bob_y = absf(cos(_bob_time)) * 0.01 * move_norm
		else:
			_bob_time += dt * 1.4
			bob_y = sin(_bob_time) * 0.003

	# Rechargement multi-phases (abaissement, chargeur, culasse, retour)
	var reload_drop := 0.0
	var reload_roll := 0.0
	var reload_pitch := 0.0
	var reload_yaw := 0.0
	var reload_z := 0.0
	if reload_timer > 0.0:
		var t: float = clampf(1.0 - reload_timer / float(weapon["reload_time"]), 0.0, 1.0)
		if t < 0.18:
			var k := _ease(t / 0.18)
			reload_drop = -0.11 * k
			reload_roll = 0.38 * k
			reload_pitch = 0.16 * k
			reload_yaw = -0.10 * k
		elif t < 0.45:
			var k2 := _ease((t - 0.18) / 0.27)
			reload_drop = -0.11 - 0.09 * k2
			reload_roll = 0.38 + 0.34 * k2
			reload_pitch = 0.16 + 0.12 * k2
			reload_yaw = -0.10 - 0.06 * k2
			reload_z = 0.035 * k2
		elif t < 0.68:
			var k3 := _ease((t - 0.45) / 0.23)
			reload_drop = -0.20 + 0.11 * k3
			reload_roll = 0.72 - 0.36 * k3
			reload_pitch = 0.28 - 0.12 * k3
			reload_yaw = -0.16 + 0.08 * k3
			reload_z = 0.035 - 0.035 * k3
		elif t < 0.86:
			var k4 := sin(((t - 0.68) / 0.18) * PI)
			reload_drop = -0.09 - 0.025 * k4
			reload_roll = 0.36 + 0.10 * k4
			reload_pitch = 0.16 + 0.10 * k4
			reload_yaw = -0.08
			reload_z = 0.03 * k4
		else:
			var k5 := _ease((t - 0.86) / 0.14)
			reload_drop = -0.09 * (1.0 - k5)
			reload_roll = 0.36 * (1.0 - k5)
			reload_pitch = 0.16 * (1.0 - k5)
			reload_yaw = -0.08 * (1.0 - k5)

	# En visée : l'arme se centre sur l'œilleton (pose ADS calculée), le point
	# rouge reste sur l'axe de la caméra : quasi plus de bob ni de recul visuel.
	var sway_scale := 1.0 - _aim_t * 0.86
	var bob_scale := 1.0 - _aim_t * 0.88
	var base := GUN_ROOT_HIP.lerp(_ads_root, _aim_t)
	var sway_x := 0.0 if tuning_mode else _sway.x
	var sway_y := 0.0 if tuning_mode else _sway.y
	var pos := Vector3(
		base.x + (sway_x + bob_x) * sway_scale,
		base.y + (sway_y - bob_y) * sway_scale + reload_drop,
		base.z + _vm_recoil_z * (1.0 - _aim_t * 0.45) + reload_z
	)
	var rot := Vector3(
		_vm_recoil_pitch * (1.0 - _aim_t) + reload_pitch,
		reload_yaw + _vm_recoil_yaw * (1.0 - _aim_t * 0.5),
		reload_roll
	)
	# Blocage contre les murs : l'arme se relève au lieu de traverser
	if _wall_block > 0.001:
		pos = pos.lerp(WALL_BLOCK_POS, _wall_block)
		rot = rot.lerp(Vector3(WALL_BLOCK_PITCH, 0.0, 0.0), _wall_block)
	# Tremblement de l'arme en tir automatique (Warzone) : micro-vibrations
	# haute fréquence en position et rotation, atténuées en ADS.
	var sh := 0.0 if tuning_mode else _vm_shake * (1.0 - _aim_t * 0.50)
	if sh > 0.001:
		var st := _vm_shake_time
		pos += Vector3(
			(sin(st * 1.13 + 0.7) * 0.0052 + randf_range(-0.0018, 0.0018)) * sh,
			(cos(st * 1.71) * 0.0044 + randf_range(-0.0018, 0.0018)) * sh,
			sin(st * 0.93) * 0.0035 * sh
		)
		rot += Vector3(
			sin(st * 1.37) * 0.010 * sh,
			cos(st * 1.21) * 0.012 * sh,
			sin(st * 1.63 + 1.0) * 0.026 * sh
		)
	# Compensation FOV : mise à l'échelle x/y (et position x/y) du viewmodel pour
	# qu'il occupe exactement la même place et la même taille à l'écran qu'à 72°,
	# pendant que le monde et la visée ADS utilisent la FOV choisie.
	var comp := _viewmodel_fov_comp()
	# Placement de l'arme (arme + mains attachées) réglable par mode hip/ADS.
	var tw := _weapon_tuning_current()
	var w_scale_v: Variant = tw.get("weapon_scale", 1.0)
	var w_scale := float(w_scale_v) if (w_scale_v is float or w_scale_v is int) else 1.0
	if w_scale <= 0.05:
		w_scale = 1.0
	var w_off := _tuning_vec3(tw.get("weapon_offset", null))
	var w_rot := Vector3(
		deg_to_rad(float(tw.get("weapon_pitch_deg", 0.0))),
		deg_to_rad(float(tw.get("weapon_yaw_deg", 0.0))),
		deg_to_rad(float(tw.get("weapon_roll_deg", 0.0))))
	# En ADS, la rotation et l'échelle de réglage (weapon_pitch/yaw/roll_deg,
	# weapon_scale) pivotent autour du point de mire : la mire reste alignée au
	# centre de l'écran même si on incline/zoome l'arme pour la cadrer.
	var pos_final := Vector3(pos.x * comp, pos.y * comp, pos.z) + w_off
	if _aim_t > 0.0:
		var s_base := Vector3(_sight_local.x * comp, _sight_local.y * comp, _sight_local.z)
		var s_scaled := Vector3(_sight_local.x * comp * w_scale, _sight_local.y * comp * w_scale, _sight_local.z * w_scale)
		var rot_w := Basis.from_euler(w_rot)
		pos_final += (s_base - rot_w * s_scaled) * _aim_t
	gun_root.scale = Vector3(comp * w_scale, comp * w_scale, w_scale)
	gun_root.position = pos_final
	gun_root.rotation = rot + w_rot
	# Arme à lunette : le viewmodel s'efface quand la lunette HUD prend le relais
	if bool(weapon.get("has_scope", false)) and ads and _aim_t > 0.55:
		gun_root.visible = false
	elif not gun_root.visible:
		gun_root.visible = true




