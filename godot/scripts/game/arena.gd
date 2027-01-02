extends Node3D
## Scène de jeu — assemble l'environnement, l'arène Sable, le joueur, le HUD,
## la musique et le menu pause. Un mode « --smoke » (args utilisateur) exécute
## un test automatisé sans affichage : `godot --headless --path godot -- --smoke`.

const ARENA_MUSIC_ID := "military_training_ground_ambient"
const GLASS_SFX_ID := "window_glass_broken"
const TARGET_SFX_ID := "bullet_hit_on_body"
const CRATE_SFX_ID := "open_crate"
const DOOR_SFX_ID := "open_wood_door"
const CHEST_SFX_ID := "open_military_chest"
const METAL_HIT_SFX_ID := "bullet_loud_metal_impact"
const COL_ACCENT := Color("#e6b87f")
const DEBRIS_POOL_SIZE := 120

var builder: ArenaBuilder
var using_baked_scene := false
var map_id := "training"
var player: Player
var hud: GameHud
var pause_layer: CanvasLayer
var music: AudioStreamPlayer
var glass_sfx: AudioStreamPlayer
var target_sfx: AudioStreamPlayer
var crate_sfx: AudioStreamPlayer
var metal_sfx: AudioStreamPlayer
var door_sfx: AudioStreamPlayer
var chest_sfx: AudioStreamPlayer
var shop: TrainingShop
var _glass_shards: Array = []
var _glass_shard_mesh: BoxMesh
var _glass_shard_mat: StandardMaterial3D
var _debris: Array = []
var _debris_mesh: BoxMesh
var _debris_mats: Array[StandardMaterial3D] = []
var _debris_cursor := 0
var _sky_life: SkyLife
var _shop_open := false
var _near_shop := false
var _near_chest_prompt := false
var _lamp_timer := 0.0
var _coord_label: Label = null
var _coord_timer := 0.0
var _map_pois: Array = []
var _editor: SableEditor = null
var _viewmodel_tuner: ViewmodelTuner = null
var _zone_alert_layer: CanvasLayer
var _zone_vignette: TextureRect
var _zone_alert_label: Label
var _zone_voice: AudioStreamPlayer
var _zone_outside := false
var _zone_voice_cd := 0.0
var _zone_pulse := 0.0
var _zone_center := Vector2.ZERO
var _zone_radius := 455.0
var _hit_flash: MeshInstance3D
var _hit_flash_mat: StandardMaterial3D
var _hit_flash_life := 0.0
var _hit_flash_max := 0.14
var _dmg_labels: Array[Label3D] = []
var _dmg_fx: Array = []
var _dmg_cursor := 0
var _is_paused := false
var _resume_button: Button
var _settings_button: Button
var _pause_box: VBoxContainer
var _pause_title_label: Label
var _pause_sub_label: Label
var _pause_hint_label: Label
var _pause_menu_button: Button
var _pause_quit_button: Button
var _settings_panel: SettingsPanel
var _settings_open := false
var _pause_fade_tween: Tween
var _grenades: Array = []
var _placed: Array = []
var _fire_zones: Array = []
var _flares: Array = []
var _lethal_id := "he"
var _tactical_id := "flash"
var _grenade_cooldown := 0.0
var _tactical_cooldown := 0.0
var _grenade_last_explosion := Vector3.ZERO
var _grenade_explosion_count := 0
var _grenade_detonation_count := 0
var _fx_flash_tex: ImageTexture
var _fx_flash_quad: QuadMesh
var _fx_puff_tex: ImageTexture
var _fx_puff_quad: QuadMesh
var _fx_particle_mesh: SphereMesh
var _fx_fire_mesh: SphereMesh


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UserSettings.ensure_loaded()
	KeybindSettings.apply_all()
	UserSettings.apply_language()
	# Chargement progressif quand la scène est lancée par loading.tscn : la page
	# de chargement reste affichée et reçoit la progression entre les étapes.
	var loader: Node = get_meta("loader", null) if has_meta("loader") else null
	var progressive := loader != null and is_instance_valid(loader)
	if has_meta("map_id"):
		map_id = str(get_meta("map_id"))
	if map_id == "":
		map_id = "training"
	if progressive:
		loader.call("set_progress", 0.06, tr("LOAD_ENV_INIT"))
		await get_tree().process_frame
	_setup_environment()
	if progressive:
		loader.call("set_progress", 0.12, tr("LOAD_SABLE2") if map_id == "sable" else tr("LOAD_SABLE"))
		await get_tree().process_frame

	builder = _create_builder()
	builder.add_to_group("arena_builder")
	add_child(builder)
	var arena_meta := builder.build_sable()
	# La scène pré-cuite ne conserve pas les surcharges de matériaux posées sur
	# les nœuds internes des GLB (comptoir militaire) : on les réapplique ici.
	# Le comptoir est un wrapper frère des BuyStation (pas leur enfant).
	if using_baked_scene:
		for n in builder.find_children("*", "Node3D", true, false):
			if str(n.name).to_lower().contains("shop service counter"):
				builder.call("_militaryize_shop", n)
	builder.glass_broken.connect(_on_glass_broken)
	builder.target_knocked.connect(_on_target_knocked)
	builder.breakable_destroyed.connect(_on_breakable_destroyed)
	builder.door_opened.connect(_on_door_opened)
	_setup_glass_fx()
	_setup_equipment_fx()
	_setup_hit_fx()
	_setup_shop()
	if map_id == "sable" and builder.has_method("prefetch_around"):
		# Précharge en tâche de fond les 36 chunks pendant l'écran de chargement :
		# le streaming en jeu ne fait plus d'E/S disque (supprime les micro-freezes).
		if progressive:
			loader.call("set_progress", 0.44, tr("LOAD_SABLE2"))
			await get_tree().process_frame
		builder.call("prefetch_around", arena_meta.get("player_spawn", Vector3.ZERO), 3)
		await builder.call("prefetch_wait", 10.0)
		await get_tree().process_frame
	# Ciel vivant : nuages qui dérivent + volées d'oiseaux au loin
	_sky_life = SkyLife.new()
	_sky_life.name = "SkyLife"
	add_child(_sky_life)

	if progressive:
		loader.call("set_progress", 0.50, tr("LOAD_SKY"))
		await get_tree().process_frame
	_spawn_player(arena_meta)
	if progressive:
		loader.call("set_progress", 0.62, tr("LOAD_HUD"))
		await get_tree().process_frame
	_setup_hud(arena_meta)
	if map_id == "sable":
		_setup_zone_alert(arena_meta)
		_setup_editor()
	_setup_viewmodel_tuner()
	_sync_equipment_hud()
	if progressive:
		loader.call("set_progress", 0.72, tr("LOAD_SFX"))
		await get_tree().process_frame
	_setup_music()
	UserSettings.apply_display()
	_setup_pause_menu()
	if progressive:
		loader.call("set_progress", 0.80, tr("LOAD_WARMUP"))
		await get_tree().process_frame
	if DisplayServer.get_name() != "headless":
		await _setup_warmup()
	if progressive:
		loader.call("set_progress", 0.94, tr("LOAD_FINAL"))
		await get_tree().process_frame
		await get_tree().process_frame

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if progressive:
		loader.call("set_progress", 1.0, tr("LOAD_READY"))
		await get_tree().process_frame
		loader.call("finish")

	if OS.get_cmdline_user_args().has("--smoke") and map_id == "training":
		_run_smoke_test.call_deferred(arena_meta)


## Récupère l'arène pré-cuite si elle existe et correspond aux sources, sinon
## retombe sur la génération GDScript à la volée (source de vérité).
func _create_builder() -> ArenaBuilder:
	if map_id == "sable":
		using_baked_scene = false
		var sable_builder := Sable2Builder.new()
		sable_builder.name = "Arena"
		return sable_builder
	var packed: PackedScene = null
	if has_meta("baked_scene"):
		packed = get_meta("baked_scene") as PackedScene
	if packed == null and ResourceLoader.exists(ArenaBuilder.BAKED_PATH):
		packed = ResourceLoader.load(ArenaBuilder.BAKED_PATH) as PackedScene
	if packed != null:
		var inst := packed.instantiate() as ArenaBuilder
		if inst != null:
			if inst.is_baked_current():
				using_baked_scene = true
				inst.name = "Arena"
				return inst
			inst.free()
	using_baked_scene = false
	var generated := ArenaBuilder.new()
	generated.name = "Arena"
	return generated


# ===========================================================================
# Environnement (équivalent de _buildSkyAndLighting dans materials.js)
# ===========================================================================
func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#4676ac")
	sky_mat.sky_horizon_color = Color("#e3d8c4")
	sky_mat.ground_horizon_color = Color("#d9c3a0")
	sky_mat.ground_bottom_color = Color("#9c8c72")
	sky_mat.sky_curve = 0.30
	sky_mat.ground_curve = 0.06
	sky_mat.sun_angle_max = 10.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat
	env.sky = sky

	# Lumière ambiante de ciel (plus neutre que le soleil) : garde les intérieurs
	# et les zones d'ombre lisibles sans jaunir ni brûler les façades exposées.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bfd0e6")
	env.ambient_light_energy = 0.44

	# Brume sableuse (FogExp2 0xdcc8a4, densité 0.0019 côté web) ; allégée sur
	# Sable II (1200 m) pour laisser lire le décor lointain non jouable.
	env.fog_enabled = true
	env.fog_light_color = Color("#d8c6a6")
	env.fog_density = 0.0013 if map_id == "sable" else 0.0020
	env.fog_sky_affect = 0.0

	# ACES Filmic (comme la réf. web) avec exposition contenue : plus de murs ni
	# de comptoirs blancs écrasés.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 1.0

	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	# Soleil : DirectionalLight depuis (48, 70, 32) vers l'origine, ombres portées
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color("#fff4e2")
	sun.light_energy = 0.36
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 0.85
	add_child(sun)
	sun.look_at_from_position(Vector3(48.0, 70.0, 32.0), Vector3.ZERO, Vector3.UP)

	# Contre-jour bleuté depuis (-40, 28, -32), sans ombre
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.light_color = Color("#9bc2ea")
	fill.light_energy = 0.17
	fill.shadow_enabled = false
	# N'apparaît pas comme un second disque solaire (noir) dans le ciel.
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(fill)
	fill.look_at_from_position(Vector3(-40.0, 28.0, -32.0), Vector3.ZERO, Vector3.UP)


# ===========================================================================
# Joueur, HUD, musique, pause
# ===========================================================================
func _spawn_player(arena_meta: Dictionary) -> void:
	var spawn_pos := Vector3(0.0, 0.0, -45.0)
	var spawn_yaw := 0.0
	if arena_meta.has("player_spawn"):
		spawn_pos = arena_meta["player_spawn"]
		spawn_yaw = float(arena_meta.get("player_yaw", 0.0))
	else:
		var ct_spawns: Array = arena_meta["spawns"]["CT"]
		spawn_pos = ct_spawns[1] if ct_spawns.size() > 1 else Vector3(0.0, 0.0, -45.0)
		var dir := Vector3.ZERO - spawn_pos
		dir.y = 0.0
		spawn_yaw = atan2(-dir.x, -dir.z)

	player = Player.new()
	player.name = "Player"
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	# Loadout actif du profil (armes principale/secondaire choisies dans le lobby).
	player.loadout_override = ProfileStore.get_active_loadout()
	add_child(player)
	player.setup_arena(spawn_pos, spawn_yaw, arena_meta["sites"])
	if map_id == "sable" and player.camera != null:
		player.camera.far = 1500.0
	_init_equipment_from_loadout()


func _init_equipment_from_loadout() -> void:
	_lethal_id = "he"
	_tactical_id = "flash"
	var lo := ProfileStore.get_active_loadout()
	var lv: Variant = lo.get("lethal", null)
	if lv is String and ExplosivesData.is_valid_lethal(str(lv)):
		_lethal_id = str(lv)
	var tv: Variant = lo.get("tactical", null)
	if tv is String and ExplosivesData.is_valid_tactical(str(tv)):
		_tactical_id = str(tv)
	if player != null:
		player.lethal_id = _lethal_id
		player.tactical_id = _tactical_id


func _sync_equipment_hud() -> void:
	if hud != null:
		hud.set_equipment_ids(_lethal_id, _tactical_id)


func _setup_editor() -> void:
	_editor = SableEditor.new()
	_editor.name = "SableEditor"
	add_child(_editor)
	_editor.setup(self)


func _setup_viewmodel_tuner() -> void:
	_viewmodel_tuner = ViewmodelTuner.new()
	_viewmodel_tuner.name = "ViewmodelTuner"
	add_child(_viewmodel_tuner)
	_viewmodel_tuner.setup(player, self)


func _setup_hud(arena_meta: Dictionary) -> void:
	hud = GameHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(player, arena_meta)
	_map_pois = arena_meta.get("pois", [])
	if map_id == "sable":
		# Repère de localisation permanent (coordonnées X/Z + chunk + POI proche) :
		# visible sur les captures pour cibler précisément les corrections.
		_coord_label = Label.new()
		_coord_label.name = "CoordsLabel"
		_coord_label.anchor_left = 1.0
		_coord_label.anchor_right = 1.0
		_coord_label.offset_left = -280.0
		_coord_label.offset_right = -12.0
		_coord_label.offset_top = 64.0
		_coord_label.offset_bottom = 86.0
		_coord_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_coord_label.add_theme_font_size_override("font_size", 12)
		_coord_label.add_theme_color_override("font_color", Color("#ffe6a0"))
		_coord_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		_coord_label.add_theme_constant_override("outline_size", 4)
		_coord_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(_coord_label)


func _update_coords() -> void:
	if _coord_label == null or player == null:
		return
	var p := player.global_position
	var near_name := ""
	var best := 1.0e12
	for pv in _map_pois:
		if not (pv is Dictionary):
			continue
		var pd: Dictionary = pv
		var dx := p.x - float(pd.get("x", 0.0))
		var dz := p.z - float(pd.get("z", 0.0))
		var d2 := dx * dx + dz * dz
		var rr := float(pd.get("radius", 64.0)) + 18.0
		if d2 < rr * rr and d2 < best:
			best = d2
			near_name = str(pd.get("name", ""))
	var cell := Sable2Generator.chunk_of(p.x, p.z)
	var txt := "X %.0f  Z %.0f  ·  CH %d_%d" % [p.x, p.z, cell.x, cell.y]
	if near_name != "":
		txt += "  ·  " + near_name
	_coord_label.text = txt


# ===========================================================================
# Vitres cassables : son + éclats (combat.js : playGlassBreak / _spawnGlassShards)
# ===========================================================================
func _setup_glass_fx() -> void:
	glass_sfx = AudioStreamPlayer.new()
	glass_sfx.name = "GlassSfx"
	glass_sfx.stream = GameData.load_audio(GLASS_SFX_ID)
	glass_sfx.volume_db = -2.0
	GameData.apply_bus(glass_sfx, "SFX")
	add_child(glass_sfx)
	_glass_shard_mesh = BoxMesh.new()
	_glass_shard_mesh.size = Vector3(0.1, 0.015, 0.14)
	# Pool de 16 éclats avec un seul matériau partagé : créé au démarrage,
	# recyclé à chaque vitre brisée (aucune allocation pendant le jeu).
	_glass_shard_mat = StandardMaterial3D.new()
	_glass_shard_mat.albedo_color = Color(205.0 / 255.0, 238.0 / 255.0, 245.0 / 255.0, 0.85)
	_glass_shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_shard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass_shard_mat.roughness = 0.08
	_glass_shard_mat.metallic = 0.2
	for i in range(16):
		var mi := MeshInstance3D.new()
		mi.name = "GlassShard%d" % i
		mi.mesh = _glass_shard_mesh
		mi.material_override = _glass_shard_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_glass_shards.append({
			"mesh": mi, "active": false, "vel": Vector3.ZERO, "spin": Vector3.ZERO, "life": 0.0,
		})

	target_sfx = AudioStreamPlayer.new()
	target_sfx.name = "TargetSfx"
	target_sfx.stream = GameData.load_audio(TARGET_SFX_ID)
	target_sfx.volume_db = -2.0
	GameData.apply_bus(target_sfx, "SFX")
	add_child(target_sfx)

	# Sons de destruction (caisse bois) + métal (barils) + porte automatique
	crate_sfx = AudioStreamPlayer.new()
	crate_sfx.name = "CrateSfx"
	crate_sfx.stream = GameData.load_audio(CRATE_SFX_ID)
	crate_sfx.max_polyphony = 3
	crate_sfx.volume_db = -3.0
	GameData.apply_bus(crate_sfx, "SFX")
	add_child(crate_sfx)

	metal_sfx = AudioStreamPlayer.new()
	metal_sfx.name = "MetalSfx"
	metal_sfx.stream = GameData.load_audio(METAL_HIT_SFX_ID)
	metal_sfx.max_polyphony = 4
	metal_sfx.volume_db = -3.0
	GameData.apply_bus(metal_sfx, "SFX")
	add_child(metal_sfx)

	door_sfx = AudioStreamPlayer.new()
	door_sfx.name = "DoorSfx"
	# Vrai son de porte bois (open_wood_door), sinon repli synthétisé.
	door_sfx.stream = GameData.load_audio(DOOR_SFX_ID)
	if door_sfx.stream == null:
		door_sfx.stream = _make_door_stream()
	door_sfx.max_polyphony = 3
	door_sfx.volume_db = -4.0
	GameData.apply_bus(door_sfx, "SFX")
	add_child(door_sfx)

	# Ouverture / fermeture du coffre à loot (open_military_chest)
	chest_sfx = AudioStreamPlayer.new()
	chest_sfx.name = "ChestSfx"
	chest_sfx.stream = GameData.load_audio(CHEST_SFX_ID)
	chest_sfx.max_polyphony = 2
	chest_sfx.volume_db = -2.0
	GameData.apply_bus(chest_sfx, "SFX")
	add_child(chest_sfx)

	# Pool de débris de destruction (caisses / barils / souk) : 120 morceaux
	# pré-créés, matériaux partagés, recyclés au bris (zéro allocation).
	_debris_mesh = BoxMesh.new()
	_debris_mesh.size = Vector3(0.11, 0.09, 0.13)
	var deb_cols := [
		Color("#b0844f"), Color("#7a5a35"), Color("#9aa3ab"),
		Color("#5a6168"), Color("#a23b2c"), Color("#35617f"),
	]
	for col in deb_cols:
		var dm := StandardMaterial3D.new()
		dm.albedo_color = col
		dm.roughness = 0.82
		dm.metallic = 0.05 if col != Color("#9aa3ab") else 0.55
		_debris_mats.append(dm)
	for i in range(DEBRIS_POOL_SIZE):
		var dmi := MeshInstance3D.new()
		dmi.name = "Debris%d" % i
		dmi.mesh = _debris_mesh
		dmi.material_override = _debris_mats[0]
		dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dmi.visible = false
		add_child(dmi)
		_debris.append({"mesh": dmi, "active": false, "vel": Vector3.ZERO, "spin": Vector3.ZERO,
			"life": 0.0, "scale": 1.0})


## Petit son de porte automatique (servo + glissement + butée), synthétisé.
func _make_door_stream() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.32
	var count := int(rate * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var noise_state := 0.0
	for i in range(count):
		var t := float(i) / float(rate)
		var env := clampf(t / 0.02, 0.0, 1.0) * clampf((dur - t) / 0.09, 0.0, 1.0)
		# Glissement (bruit filtré) + moteur doux + claquement final
		noise_state = noise_state * 0.82 + rng.randf_range(-1.0, 1.0) * 0.18
		var slide := noise_state * 0.35 * env
		var servo := sin(TAU * (170.0 + 90.0 * t) * t) * 0.16 * env
		var thump := sin(TAU * 62.0 * t) * 0.22 * clampf((t - 0.20) / 0.02, 0.0, 1.0) * clampf((dur - t) / 0.08, 0.0, 1.0)
		var s := clampf(slide + servo + thump, -1.0, 1.0)
		data.encode_s16(i * 2, int(s * 22000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


# ===========================================================================
# Destruction (caisses / barils) + porte automatique + boutique
# ===========================================================================
func _on_door_opened(pos: Vector3) -> void:
	if door_sfx == null or door_sfx.stream == null or player == null:
		return
	var d := pos.distance_to(player.global_position)
	if d > 26.0:
		return
	door_sfx.pitch_scale = randf_range(0.95, 1.05)
	door_sfx.volume_db = lerpf(-1.0, -20.0, clampf(d / 26.0, 0.0, 1.0))
	door_sfx.play()


func _on_breakable_destroyed(pos: Vector3, kind: String, mat_key: String) -> void:
	if kind == "barrel":
		if metal_sfx != null and metal_sfx.stream != null:
			metal_sfx.pitch_scale = randf_range(0.86, 0.98)
			metal_sfx.play()
	elif crate_sfx != null and crate_sfx.stream != null:
		crate_sfx.pitch_scale = randf_range(0.82, 0.96)
		crate_sfx.play()
	_spawn_debris(pos, kind, mat_key)


func _spawn_debris(point: Vector3, kind: String, mat_key: String) -> void:
	if _debris.is_empty():
		return
	var count := 14
	var mat_ids: Array = [0, 1] if kind == "crate" else [2, 3]
	if kind == "barrel":
		if mat_key == "barrelRed":
			mat_ids.append(4)
		elif mat_key == "barrelBlue":
			mat_ids.append(5)
	for i in range(count):
		var d: Dictionary = _debris[_debris_cursor]
		_debris_cursor = (_debris_cursor + 1) % _debris.size()
		var mi: MeshInstance3D = d["mesh"]
		mi.material_override = _debris_mats[int(mat_ids[randi() % mat_ids.size()])]
		var sc := randf_range(0.55, 1.35)
		d["scale"] = sc
		mi.scale = Vector3.ONE * sc
		mi.visible = true
		mi.global_position = point + Vector3(
			(randf() - 0.5) * 0.7, (randf() - 0.35) * 0.8, (randf() - 0.5) * 0.7)
		mi.rotation = Vector3(randf() * PI, randf() * PI, randf() * PI)
		d["active"] = true
		d["vel"] = Vector3((randf() - 0.5) * 4.6, randf() * 3.2 + 0.8, (randf() - 0.5) * 4.6)
		d["spin"] = Vector3((randf() - 0.5) * 14.0, (randf() - 0.5) * 14.0, (randf() - 0.5) * 14.0)
		d["life"] = 0.9 + randf() * 0.5


func _update_debris(dt: float) -> void:
	for d in _debris:
		if not bool(d["active"]):
			continue
		d["life"] = float(d["life"]) - dt
		var mesh: MeshInstance3D = d["mesh"]
		if float(d["life"]) <= 0.0:
			d["active"] = false
			mesh.visible = false
			continue
		var vel: Vector3 = d["vel"]
		vel.y -= 15.0 * dt
		var pos := mesh.global_position + vel * dt
		if pos.y < 0.055:
			pos.y = 0.055
			vel.y *= -0.32
			vel.x *= 0.68
			vel.z *= 0.68
		d["vel"] = vel
		mesh.global_position = pos
		mesh.rotation += (d["spin"] as Vector3) * dt
		var k := clampf(float(d["life"]) / 0.3, 0.0, 1.0)
		mesh.scale = Vector3.ONE * float(d["scale"]) * k


## Effet d'impact dynamique sur les cibles (style Warzone) : éclair additif
## au point d'impact, gerbe d'étincelles/éclats et chiffre de dégâts flottant.
func _setup_hit_fx() -> void:
	_hit_flash_mat = StandardMaterial3D.new()
	_hit_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hit_flash_mat.albedo_texture = ViewmodelExtras.make_flash_texture(true)
	_hit_flash_mat.albedo_color = Color(1.0, 0.92, 0.75, 0.0)
	_hit_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_flash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_hit_flash_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_hit_flash_mat.billboard_keep_scale = true
	_hit_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_hit_flash_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 0.55)
	_hit_flash = MeshInstance3D.new()
	_hit_flash.name = "TargetHitFlash"
	_hit_flash.mesh = quad
	_hit_flash.material_override = _hit_flash_mat
	_hit_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hit_flash.visible = false
	add_child(_hit_flash)

	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Segoe UI", "Arial Black", "Arial", "sans-serif"])
	font.font_weight = 900
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	for i in range(6):
		var lbl := Label3D.new()
		lbl.name = "DamageNumber%d" % i
		lbl.text = ""
		lbl.font = font
		lbl.font_size = 72
		lbl.pixel_size = 0.0048
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.shaded = false
		lbl.double_sided = true
		lbl.modulate = Color("#ffe066")
		lbl.outline_modulate = Color(0.06, 0.05, 0.035, 0.95)
		lbl.outline_size = 18
		lbl.render_priority = 2
		lbl.visible = false
		add_child(lbl)
		_dmg_labels.append(lbl)
		# Emplacement recyclé (aucune allocation/dictionnaire par coup).
		_dmg_fx.append({
			"label": lbl, "active": false, "life": 0.0, "max_life": 0.7,
			"vel": Vector3.ZERO, "rise": 0.0,
		})


func _spawn_target_hit_fx(pos: Vector3, normal: Vector3, damage: float) -> void:
	_hit_flash.visible = true
	_hit_flash.global_position = pos + normal * 0.05
	_hit_flash.scale = Vector3.ONE * randf_range(0.75, 1.15)
	_hit_flash_life = _hit_flash_max
	_hit_flash_mat.albedo_color = Color(1.0, 0.92, 0.75, 1.0)
	if player != null:
		player._spawn_impact_puff(pos, normal, "metal")
		player._spawn_impact_puff(pos, normal, "wood")
	if damage > 0.5 and not _dmg_fx.is_empty():
		var d: Dictionary = _dmg_fx[_dmg_cursor]
		_dmg_cursor = (_dmg_cursor + 1) % _dmg_fx.size()
		var lbl: Label3D = d["label"]
		lbl.text = str(int(round(damage)))
		lbl.modulate = Color("#ffe066")
		lbl.global_position = pos + normal * 0.10 + Vector3(0.0, 0.12, 0.0)
		lbl.scale = Vector3.ONE * 1.4
		lbl.visible = true
		d["active"] = true
		d["life"] = 0.7
		d["max_life"] = 0.7
		d["vel"] = Vector3(randf_range(-0.35, 0.35), 1.25, randf_range(-0.35, 0.35))
		d["rise"] = 0.0


func has_active_dmg_fx() -> bool:
	for d in _dmg_fx:
		if bool(d.get("active", false)):
			return true
	return false


func _update_hit_fx(dt: float) -> void:
	if _hit_flash_life > 0.0:
		_hit_flash_life = maxf(0.0, _hit_flash_life - dt)
		var fk := _hit_flash_life / _hit_flash_max
		_hit_flash_mat.albedo_color = Color(1.0, 0.92, 0.75, fk)
		_hit_flash.scale += Vector3.ONE * dt * 3.4
		if _hit_flash_life <= 0.0:
			_hit_flash.visible = false
	for d in _dmg_fx:
		if not bool(d["active"]):
			continue
		d["life"] = float(d["life"]) - dt
		var lbl: Label3D = d["label"]
		if float(d["life"]) <= 0.0:
			d["active"] = false
			lbl.visible = false
			continue
		lbl.global_position += (d["vel"] as Vector3) * dt
		var k := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		lbl.modulate.a = clampf(k * 2.4, 0.0, 1.0)
		d["rise"] = float(d["rise"]) + dt
		var pop := clampf(float(d["rise"]) / 0.14, 0.0, 1.0)
		lbl.scale = Vector3.ONE * lerpf(1.4, 1.0, pop)


func _setup_shop() -> void:
	shop = TrainingShop.new()
	shop.name = "TrainingShop"
	add_child(shop)
	shop.weapon_selected.connect(_on_shop_weapon_selected)
	shop.lethal_selected.connect(_on_shop_lethal_selected)
	shop.tactical_selected.connect(_on_shop_tactical_selected)
	shop.infinite_toggled.connect(_on_shop_infinite_toggled)
	shop.silencer_toggled.connect(_on_shop_silencer_toggled)
	shop.closed.connect(_close_shop)


func _update_shop_prompt() -> void:
	if player == null or not player.alive:
		if _near_shop and hud != null:
			hud.hide_action_prompt()
		_near_shop = false
		_near_chest_prompt = false
		return
	# Coffre à loot le plus proche (interaction F / X : ouvrir / fermer, avec son)
	var near_chest: LootChest = null
	var best_d := 1e9
	for c in builder.loot_chests:
		if c is LootChest and is_instance_valid(c):
			var lc := c as LootChest
			var cd := lc.global_position.distance_squared_to(player.global_position)
			if cd < lc.trigger_radius * lc.trigger_radius and cd < best_d:
				best_d = cd
				near_chest = lc
	if near_chest != null:
		if _near_shop and hud != null:
			hud.hide_action_prompt()
		_near_shop = false
		_near_chest_prompt = true
		if hud != null:
			var chest_hint := tr("PROMPT_CLOSE_CHEST") if near_chest.is_open() else tr("PROMPT_OPEN_CHEST")
			hud.show_action_prompt(chest_hint)
		if Input.is_action_just_pressed("interact") and not _shop_open:
			_interact_chest(near_chest)
		return
	_near_chest_prompt = false
	var near := false
	for st in builder.meta.get("buy_stations", []):
		if st is Array and (st as Array).size() >= 2:
			var sx := float(st[0])
			var sz := float(st[1])
			if Vector2(player.global_position.x - sx, player.global_position.z - sz).length() < 2.8:
				near = true
				break
	if near:
		if not _near_shop:
			hud.show_action_prompt(tr("PROMPT_TRAINING_SHOP"))
		if Input.is_action_just_pressed("interact") and not _shop_open:
			_open_shop()
	else:
		if _near_shop:
			hud.hide_action_prompt()
	_near_shop = near


## Ouvre / ferme un coffre à loot avec le son militaire (open_military_chest.ogg).
func _interact_chest(chest: LootChest) -> void:
	if chest == null or not is_instance_valid(chest):
		return
	var opening := not chest.is_open()
	if opening:
		chest.open_chest()
	else:
		chest.close_chest()
	if chest_sfx != null and chest_sfx.stream != null:
		chest_sfx.pitch_scale = randf_range(0.97, 1.04) if opening else randf_range(0.86, 0.92)
		chest_sfx.volume_db = -1.0 if opening else -6.0
		chest_sfx.play()


func _open_shop() -> void:
	if _shop_open or shop == null or player == null:
		return
	_shop_open = true
	_near_shop = false
	if hud != null:
		hud.hide_action_prompt()
	get_tree().paused = true
	shop.open(player)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _close_shop() -> void:
	if not _shop_open:
		return
	_shop_open = false
	if shop != null:
		shop.close()
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_shop_weapon_selected(id: String) -> void:
	if player != null:
		player.select_loadout_weapon(id)
	if shop != null:
		shop.refresh()


func _on_shop_lethal_selected(id: String) -> void:
	if not ExplosivesData.is_valid_lethal(id):
		return
	_lethal_id = id
	_grenade_cooldown = 0.0
	if player != null:
		player.lethal_id = id
	_sync_equipment_hud()
	if shop != null:
		shop.refresh()


func _on_shop_tactical_selected(id: String) -> void:
	if not ExplosivesData.is_valid_tactical(id):
		return
	_tactical_id = id
	_tactical_cooldown = 0.0
	if player != null:
		player.tactical_id = id
	_sync_equipment_hud()
	if shop != null:
		shop.refresh()


func _on_shop_infinite_toggled(enabled: bool) -> void:
	if player != null:
		player.set_infinite_ammo(enabled)


func _on_shop_silencer_toggled(enabled: bool) -> void:
	if player != null:
		player.set_silencer(enabled)


## Cible d'entraînement touchée : son d'impact + hitmarker (la chute est animée
## par ArenaBuilder._process).
func _on_target_knocked(pos: Vector3, normal: Vector3, damage: float) -> void:
	if target_sfx != null and target_sfx.stream != null:
		target_sfx.pitch_scale = randf_range(0.92, 1.06)
		target_sfx.play()
	if hud != null:
		hud.flash_hitmarker(false)
	_spawn_target_hit_fx(pos, normal, damage)


func _on_glass_broken(pos: Vector3, normal: Vector3) -> void:
	if glass_sfx != null and glass_sfx.stream != null:
		glass_sfx.pitch_scale = randf_range(0.95, 1.05)
		glass_sfx.play()
	_spawn_glass_shards(pos + normal * 0.02)


func _spawn_glass_shards(point: Vector3) -> void:
	# 16 éclats recyclés (couleur #cdeef5, opacité 0,85), projection + gravité + rebond
	for p in _glass_shards:
		var mi: MeshInstance3D = p["mesh"]
		p["active"] = true
		mi.visible = true
		mi.scale = Vector3.ONE
		mi.global_position = point + Vector3(
			(randf() - 0.5) * 0.6, (randf() - 0.5) * 0.7, (randf() - 0.5) * 0.6)
		mi.rotation = Vector3(randf() * PI, randf() * PI, randf() * PI)
		p["vel"] = Vector3((randf() - 0.5) * 3.6, randf() * 2.6 + 0.6, (randf() - 0.5) * 3.6)
		p["spin"] = Vector3((randf() - 0.5) * 12.0, (randf() - 0.5) * 12.0, (randf() - 0.5) * 12.0)
		p["life"] = 0.7 + randf() * 0.5


func _update_glass_shards(dt: float) -> void:
	for p in _glass_shards:
		if not bool(p["active"]):
			continue
		p["life"] = float(p["life"]) - dt
		var mesh: MeshInstance3D = p["mesh"]
		if float(p["life"]) <= 0.0:
			p["active"] = false
			mesh.visible = false
			continue
		var vel: Vector3 = p["vel"]
		vel.y -= 14.0 * dt
		var pos := mesh.global_position + vel * dt
		if pos.y < 0.05:
			pos.y = 0.05
			vel.y *= -0.3
			vel.x *= 0.7
			vel.z *= 0.7
		p["vel"] = vel
		mesh.global_position = pos
		mesh.rotation += (p["spin"] as Vector3) * dt
		mesh.scale = Vector3.ONE * clampf(float(p["life"]) / 0.25, 0.0, 1.0)


func has_active_glass_shards() -> bool:
	for p in _glass_shards:
		if bool(p.get("active", false)):
			return true
	return false


func _process(dt: float) -> void:
	if _editor != null and _editor.is_active():
		return
	if _is_paused or _shop_open:
		return
	_update_glass_shards(dt)
	_update_debris(dt)
	_update_hit_fx(dt)
	# Culling des lampes intérieures : seules les plus proches restent actives
	# (réduit fortement le coût de l'éclairage par pixel en GL Compatibility).
	_lamp_timer -= dt
	if _lamp_timer <= 0.0 and builder != null and player != null:
		_lamp_timer = 0.3
		var pp := player.global_position
		if map_id == "sable":
			# Sable II : seules les 5 lampes les plus proches restent actives.
			var scored: Array = []
			for l in builder.lamp_lights:
				if is_instance_valid(l):
					scored.append([l.global_position.distance_squared_to(pp), l])
			scored.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
			for i in range(scored.size()):
				(scored[i][1] as OmniLight3D).visible = i < 5 and float(scored[i][0]) < 28.0 * 28.0
		else:
			for l in builder.lamp_lights:
				if is_instance_valid(l):
					l.visible = l.global_position.distance_squared_to(pp) < 24.0 * 24.0
	if map_id == "sable":
		_update_zone_alert(dt)
		if _coord_label != null:
			_coord_timer -= dt
			if _coord_timer <= 0.0:
				_coord_timer = 0.12
				_update_coords()
		if _sky_life != null and player != null:
			_sky_life.position = Vector3(player.global_position.x, 0.0, player.global_position.z)


# ===========================================================================
# Alerte de zone Sable II : hors du cercle sûr, bord rouge + message + voix
# ===========================================================================
func _setup_zone_alert(arena_meta: Dictionary) -> void:
	var zone: Dictionary = arena_meta.get("zone", {})
	var zc: Dictionary = zone.get("center", {})
	_zone_center = Vector2(float(zc.get("x", 0.0)), float(zc.get("z", 0.0)))
	_zone_radius = float(zone.get("start_radius", 455.0))
	_zone_alert_layer = CanvasLayer.new()
	_zone_alert_layer.name = "ZoneAlert"
	_zone_alert_layer.layer = 60
	add_child(_zone_alert_layer)

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 0.82, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.05, 0.03, 0.0), Color(1.0, 0.05, 0.03, 0.04),
		Color(1.0, 0.06, 0.04, 0.34), Color(1.0, 0.05, 0.03, 0.72),
	])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.width = 256
	gt.height = 256
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 1.0)
	_zone_vignette = TextureRect.new()
	_zone_vignette.name = "ZoneVignette"
	_zone_vignette.texture = gt
	_zone_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_zone_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_zone_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_vignette.visible = false
	_zone_alert_layer.add_child(_zone_vignette)
	_zone_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_zone_alert_label = Label.new()
	_zone_alert_label.name = "ZoneWarning"
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Impact", "Arial Black", "Segoe UI", "Noto Sans", "sans-serif"])
	font.font_weight = 900
	font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_zone_alert_label.add_theme_font_override("font", font)
	_zone_alert_label.add_theme_font_size_override("font_size", 34)
	_zone_alert_label.add_theme_color_override("font_color", Color("#ff463a"))
	_zone_alert_label.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.02, 0.92))
	_zone_alert_label.add_theme_constant_override("outline_size", 10)
	_zone_alert_label.text = tr("ZONE_RETURN_WARNING")
	_zone_alert_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_alert_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_zone_alert_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zone_alert_label.visible = false
	_zone_alert_layer.add_child(_zone_alert_label)
	_zone_alert_label.anchor_left = 0.0
	_zone_alert_label.anchor_right = 1.0
	_zone_alert_label.anchor_top = 0.0
	_zone_alert_label.anchor_bottom = 0.0
	_zone_alert_label.offset_left = 0.0
	_zone_alert_label.offset_right = 0.0
	_zone_alert_label.offset_top = 118.0
	_zone_alert_label.offset_bottom = 178.0

	_zone_voice = AudioStreamPlayer.new()
	_zone_voice.name = "ZoneVoice"
	_zone_voice.volume_db = -1.5
	_zone_voice.max_polyphony = 1
	GameData.apply_bus(_zone_voice, "Voice")
	add_child(_zone_voice)


func _play_zone_voice() -> void:
	if _zone_voice == null:
		return
	var locale := TranslationServer.get_locale()
	var id := "fr_retournez_dans_la_zone_de_combat" if locale.begins_with("fr") else "en_return_to_the_combat_zone"
	var st := GameData.load_audio(id)
	if st == null:
		return
	_zone_voice.stream = st
	_zone_voice.play()
	_zone_voice_cd = maxf(4.5, st.get_length() + 1.6)


func _update_zone_alert(dt: float) -> void:
	if _zone_alert_layer == null or player == null or not is_instance_valid(player):
		return
	var dist := Vector2(player.global_position.x - _zone_center.x, player.global_position.z - _zone_center.y).length()
	var outside := dist > _zone_radius
	if outside:
		if not _zone_outside:
			_zone_outside = true
			_zone_voice_cd = 0.0
		_zone_voice_cd -= dt
		if _zone_voice_cd <= 0.0:
			_play_zone_voice()
	else:
		_zone_outside = false
	_zone_pulse += dt
	_zone_vignette.visible = outside
	_zone_alert_label.visible = outside
	if outside:
		var pulse := absf(sin(_zone_pulse * 3.2))
		_zone_alert_label.modulate = Color(1.0, 0.36, 0.30, 0.55 + 0.45 * pulse)
		_zone_vignette.modulate.a = 0.68 + 0.32 * pulse
		_zone_alert_label.text = tr("ZONE_RETURN_WARNING")


# ===========================================================================
# Précompilation (warmup) : rend une seule fois, pendant le chargement, tous
# les matériaux/effets créés à la volée (éclair de bouche, impacts, poussière,
# éclats de verre, cibles, affiches, boutique) et pré-décode les sons de tir /
# vitre / cible. Évite les freezes de 0,5–1 s au premier tir et à la première
# vitre brisée (compilation de shaders OpenGL Compatibility).
# ===========================================================================
func _setup_warmup() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _warmup_visuals()
	await _warmup_sounds()


func _warmup_visuals() -> void:
	if player == null or player.camera == null or builder == null:
		return
	var root := Node3D.new()
	root.name = "WarmupFX"
	# Petites quads en bas de l'écran, derrière le HUD, pendant 3 images
	root.position = Vector3(0.0, -0.43, -0.72)
	root.scale = Vector3.ONE * 0.004
	player.camera.add_child(root)
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mats: Array = [
		player._impact_mat,
		player._puff_mats[0] if player._puff_mats.size() > 0 else null,
		player._puff_mats[1] if player._puff_mats.size() > 1 else null,
		_glass_shard_mat,
		builder.call("_get_target_material"),
		builder.call("_get_poster_material", 0),
		builder.call("_get_poster_material", 2),
		MapMaterials.flat("woodDark"),
		MapMaterials.flat("awningBlue"),
		MapMaterials.flat("shopScreen"),
		MapMaterials.flat("metalDark"),
		player._puff_mats[2] if player._puff_mats.size() > 2 else null,
		player._puff_mats[3] if player._puff_mats.size() > 3 else null,
		_debris_mats[0] if _debris_mats.size() > 0 else null,
		_debris_mats[4] if _debris_mats.size() > 4 else null,
		_hit_flash_mat,
	]
	var idx := 0
	for mat in mats:
		if mat == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat as Material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3((float(idx) - 5.0) * 1.15, 0.0, 0.0)
		root.add_child(mi)
		idx += 1
	# Maillages dédiés : éclat de verre, douille, éclair étoile + cœur
	var shard := MeshInstance3D.new()
	shard.mesh = _glass_shard_mesh
	shard.material_override = _glass_shard_mat
	shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shard.position = Vector3(0.0, 1.25, 0.0)
	root.add_child(shard)
	var shell := MeshInstance3D.new()
	shell.mesh = player._shell_mesh
	shell.material_override = player._shell_mat
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.position = Vector3(1.15, 1.25, 0.0)
	root.add_child(shell)
	player._flash_star_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.02)
	player._flash_core_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.02)
	for fm in [player._flash_star_mat, player._flash_core_mat]:
		var fmi := MeshInstance3D.new()
		fmi.mesh = quad
		fmi.material_override = fm
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fmi.position = Vector3(-1.15, 1.25, 0.0)
		root.add_child(fmi)
	# Panneau Label3D de la boutique (même police/contour que _add_sign)
	var lbl := Label3D.new()
	lbl.text = "SHOP"
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Arial Black", "Segoe UI", "Noto Sans", "sans-serif"])
	font.font_weight = 800
	lbl.font = font
	lbl.font_size = 96
	lbl.pixel_size = 0.00313
	lbl.modulate = Color("#eafff2")
	lbl.outline_modulate = Color("#7ee787")
	lbl.outline_size = 14
	lbl.double_sided = true
	lbl.shaded = false
	lbl.position = Vector3(0.0, 2.4, 0.0)
	root.add_child(lbl)
	# Chiffres de dégâts flottants des cibles (Label3D, police 900 + contour 18) :
	# premier atlas de glyphes et premier rendu du Label3D faits ici pour éviter
	# un freeze au premier impact sur une cible.
	var cam_tf: Transform3D = player.camera.global_transform
	var warm_text := "0123456789"
	for lbl3 in _dmg_labels:
		if lbl3 == null:
			continue
		lbl3.text = warm_text
		lbl3.visible = true
		lbl3.scale = Vector3.ONE
		lbl3.global_position = cam_tf.origin - cam_tf.basis.z * 0.85
	# Éclair de bouche réel (nœud du viewmodel, mêmes enfants que le tir) allumé
	# en même temps que la lumière le temps du warmup.
	if player.muzzle_flash != null:
		player.muzzle_flash.visible = true
	if player.flash_light != null:
		player.flash_light.visible = true
		player.flash_light.light_energy = 0.01
	for i in range(3):
		await get_tree().process_frame
	player._flash_star_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	player._flash_core_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.0)
	if player.muzzle_flash != null:
		player.muzzle_flash.visible = false
	if player.flash_light != null:
		player.flash_light.visible = false
	for lbl3 in _dmg_labels:
		if lbl3 == null:
			continue
		lbl3.text = ""
		lbl3.visible = false
	root.queue_free()


func _warmup_sounds() -> void:
	var players: Array = []
	if player != null:
		players.append(player.shoot_sfx)
		players.append(player.reload_sfx)
		players.append(player.jump_sfx)
		players.append(player.slide_sfx)
		players.append(player.ladder_sfx)
		players.append(player.impact_sfx)
		players.append(player.mech_sfx)
	players.append(glass_sfx)
	players.append(target_sfx)
	players.append(crate_sfx)
	players.append(metal_sfx)
	players.append(door_sfx)
	players.append(chest_sfx)
	var used: Array = []
	for ap in players:
		if ap == null or ap.stream == null:
			continue
		used.append([ap, ap.volume_db])
		ap.volume_db = -80.0
		ap.play()
	# Pré-décodage des sons de tir / rechargement de toutes les armes du loadout
	# + sons mécaniques (pompe, culasse)
	var temp_players: Array = []
	var seen_paths := {}
	var warm_paths: Array = [GameData.audio_path("shotgun_pump"), GameData.audio_path("bolt_cock")]
	for sp in GameData.silenced_audio_paths():
		warm_paths.append(sp)
	for wid in GameSettings.weapons():
		var w: Dictionary = GameSettings.weapons()[wid]
		for key in ["shot_sound", "reload_sound"]:
			var wp := str(w.get(key, ""))
			if wp != "" and not warm_paths.has(wp):
				warm_paths.append(wp)
	for path in warm_paths:
		if seen_paths.has(path) or not ResourceLoader.exists(path):
			continue
		seen_paths[path] = true
		var stream := load(path) as AudioStream
		if stream == null:
			continue
		var tap := AudioStreamPlayer.new()
		tap.stream = stream
		tap.volume_db = -80.0
		GameData.apply_bus(tap, "SFX")
		add_child(tap)
		tap.play()
		temp_players.append(tap)
	# Sons mécaniques (pompe / culasse sniper) : le player n'a pas de stream au
	# repos, on lui en prête un le temps du warmup pour pré-décoder son OGG.
	if player != null and player.mech_sfx != null and not player._mech_streams.is_empty():
		player.mech_sfx.stream = player._mech_streams.get("pump")
		player.mech_sfx.volume_db = -80.0
		player.mech_sfx.play()
	var step_old_db := -10.0
	if player != null and player.step_sfx != null and not player._step_streams_sand.is_empty():
		step_old_db = player.step_sfx.volume_db
		player.step_sfx.stream = player._step_streams_sand[0]
		player.step_sfx.volume_db = -80.0
		player.step_sfx.play()
		used.append([player.step_sfx, step_old_db])
	await get_tree().process_frame
	await get_tree().process_frame
	for pair in used:
		var ap: AudioStreamPlayer = pair[0]
		ap.stop()
		ap.volume_db = float(pair[1])
	if player != null and player.mech_sfx != null:
		player.mech_sfx.stream = null
		player.mech_sfx.volume_db = -5.0
	for tap in temp_players:
		var t: AudioStreamPlayer = tap
		t.stop()
		t.stream = null
		t.queue_free()
	if player != null and player.step_sfx != null:
		player.step_sfx.stream = null


func _setup_music() -> void:
	music = AudioStreamPlayer.new()
	music.name = "ArenaMusic"
	# Ambiance OGG (boucle activée via audio.json par GameData.load_audio).
	music.stream = GameData.load_audio(ARENA_MUSIC_ID)
	GameData.apply_bus(music, "Music")
	music.volume_db = -17.0
	add_child(music)
	if music.stream != null:
		music.play()


func _setup_pause_menu() -> void:
	pause_layer = CanvasLayer.new()
	pause_layer.name = "PauseLayer"
	pause_layer.layer = 10
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_layer.visible = false
	add_child(pause_layer)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.72)
	pause_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	pause_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var holder := VBoxContainer.new()
	holder.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(holder)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	holder.add_child(box)
	_pause_box = box

	_pause_title_label = Label.new()
	_pause_title_label.text = tr("PAUSE_TITLE")
	_pause_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title_label.add_theme_font_size_override("font_size", 52)
	_pause_title_label.add_theme_color_override("font_color", Color("#f4f1e8"))
	_pause_title_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	_pause_title_label.add_theme_constant_override("outline_size", 8)
	box.add_child(_pause_title_label)

	_pause_sub_label = Label.new()
	_pause_sub_label.text = tr("PAUSE_SUB")
	_pause_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_sub_label.add_theme_font_size_override("font_size", 16)
	_pause_sub_label.add_theme_color_override("font_color", COL_ACCENT)
	box.add_child(_pause_sub_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 10.0)
	box.add_child(spacer)

	_resume_button = _make_menu_button(tr("PAUSE_RESUME"), _resume)
	box.add_child(_resume_button)
	_settings_button = _make_menu_button(tr("PAUSE_SETTINGS"), _open_settings)
	box.add_child(_settings_button)
	_pause_menu_button = _make_menu_button(tr("PAUSE_MENU"), _back_to_menu)
	box.add_child(_pause_menu_button)
	_pause_quit_button = _make_menu_button(tr("PAUSE_QUIT"), _quit_game)
	box.add_child(_pause_quit_button)

	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.visible = false
	_settings_panel.closed.connect(_close_settings)
	_settings_panel.language_changed.connect(_on_language_changed)
	holder.add_child(_settings_panel)

	_pause_hint_label = Label.new()
	_pause_hint_label.text = tr("PAUSE_HINT")
	_pause_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_hint_label.add_theme_font_size_override("font_size", 13)
	_pause_hint_label.add_theme_color_override("font_color", Color(0.85, 0.87, 0.90, 0.82))
	box.add_child(_pause_hint_label)


## Changement de langue dans les Paramètres : retraduit pause, HUD, boutique et carte.
func _on_language_changed() -> void:
	if _pause_title_label != null:
		_pause_title_label.text = tr("PAUSE_TITLE")
	if _pause_sub_label != null:
		_pause_sub_label.text = tr("PAUSE_SUB")
	if _pause_hint_label != null:
		_pause_hint_label.text = tr("PAUSE_HINT")
	if _resume_button != null:
		_resume_button.text = tr("PAUSE_RESUME")
	if _settings_button != null:
		_settings_button.text = tr("PAUSE_SETTINGS")
	if _pause_menu_button != null:
		_pause_menu_button.text = tr("PAUSE_MENU")
	if _pause_quit_button != null:
		_pause_quit_button.text = tr("PAUSE_QUIT")
	if hud != null and is_instance_valid(hud):
		hud.retranslate()
	if shop != null and is_instance_valid(shop):
		shop.retranslate()


func _make_menu_button(text: String, callback: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(420.0, 56.0)
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color("#f4f1e8"))
	btn.add_theme_color_override("font_hover_color", Color("#14161a"))
	btn.add_theme_color_override("font_pressed_color", Color("#14161a"))
	btn.add_theme_color_override("font_focus_color", Color("#14161a"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.13, 0.92)
	normal.border_color = COL_ACCENT
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COL_ACCENT
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#c99a5c")

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.pressed.connect(callback)
	return btn


# ===========================================================================
# Boucle & entrées
# ===========================================================================
func _physics_process(dt: float) -> void:
	if _editor != null and _editor.is_active():
		return
	if _viewmodel_tuner != null and _viewmodel_tuner.is_active():
		return
	if _is_paused or _shop_open or player == null or builder == null:
		return
	builder.update_doors(player.global_position, dt)
	if builder.has_method("stream_to"):
		builder.call("stream_to", player.global_position)
	_update_shop_prompt()
	_grenade_cooldown = maxf(0.0, _grenade_cooldown - dt)
	_tactical_cooldown = maxf(0.0, _tactical_cooldown - dt)
	if hud != null:
		hud.set_grenade_state(_grenade_cooldown)
		hud.set_tactical_state(_tactical_cooldown)
	_update_grenades(dt)
	_update_placed(dt)
	_update_transients(dt)


func _input(event: InputEvent) -> void:
	# Mode réglage viewmodel (F6) : souris libre, la main suit la souris.
	if _viewmodel_tuner != null and _viewmodel_tuner.is_active():
		if _viewmodel_tuner.handle_input(event):
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventKey and event.pressed and not event.echo:
		var tk := event as InputEventKey
		var tkc := tk.keycode if tk.keycode != 0 else tk.physical_keycode
		if tkc == KEY_F6 and not _is_paused and not _shop_open and player != null and player.alive \
				and (_editor == null or not _editor.is_active()):
			_viewmodel_tuner.open()
			get_viewport().set_input_as_handled()
			return
	# F8 : mode création / construction kit en direct (Sable II).
	# F9 : grille de repérage au sol (coordonnées X/Z) pour localiser un bug.
	# F5 : hot-reload data/viewmodel_tuning.json pour l'arme en cours.
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		if kev.keycode == KEY_F8 or kev.physical_keycode == KEY_F8:
			if _editor != null:
				_editor.toggle()
				get_viewport().set_input_as_handled()
				return
		if _editor != null and _editor.is_active():
			return
		if kev.keycode == KEY_F5 or kev.physical_keycode == KEY_F5:
			if player != null and player.has_method("reload_viewmodel_tuning"):
				var ok: bool = bool(player.call("reload_viewmodel_tuning"))
				if hud != null:
					hud.show_banner("RÉGLAGES RECHARGÉS" if ok else "RÉGLAGES : ERREUR JSON",
						str(player.weapon.get("id", "")), 1.2)
			get_viewport().set_input_as_handled()
			return
		if kev.keycode == KEY_F9 or kev.physical_keycode == KEY_F9:
			if builder != null and builder.has_method("toggle_debug_grid"):
				builder.call("toggle_debug_grid")
				get_viewport().set_input_as_handled()
				return
	elif _editor != null and _editor.is_active():
		return
	# Boutique ouverte : Échap / B / F / Y / Start ferment la boutique
	if _shop_open:
		if not event.is_echo() and (event.is_action_pressed("ui_cancel") \
				or event.is_action_pressed("interact") or event.is_action_pressed("pause")):
			_close_shop()
			get_viewport().set_input_as_handled()
		return
	if hud == null or _is_paused:
		return
	# Manette X : contexte. Près d'un comptoir/coffre, X = interaction (géré par
	# _update_shop_prompt) ; hors boutique/coffre, X = recharger.
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_X:
			if not _near_shop and not _near_chest_prompt and player != null and player.alive \
					and not _is_paused and not hud.is_tacmap_open():
				player.start_reload()
				get_viewport().set_input_as_handled()
				return
	if not event.is_echo() and event.is_action_pressed("throw_grenade") \
			and player != null and player.alive and _grenade_cooldown <= 0.0 \
			and not hud.is_tacmap_open():
		_throw_grenade()
		get_viewport().set_input_as_handled()
		return
	if not event.is_echo() and event.is_action_pressed("throw_tactical") \
			and player != null and player.alive and _tactical_cooldown <= 0.0 \
			and not hud.is_tacmap_open():
		_use_tactical()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("tactical_map") and not event.is_echo():
		hud.toggle_tacmap()
		get_viewport().set_input_as_handled()
	elif hud.is_tacmap_open() and not event.is_echo() \
			and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		hud.set_tacmap_open(false)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not event.is_echo():
		if _is_paused and _settings_open:
			_close_settings()
		else:
			_toggle_pause()
		get_viewport().set_input_as_handled()
	elif _is_paused and event.is_action_pressed("ui_cancel"):
		if _settings_open:
			_close_settings()
		else:
			_resume()
		get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	if _is_paused:
		_resume()
	else:
		_pause()


func _pause() -> void:
	if _is_paused:
		return
	_is_paused = true
	_settings_open = false
	if _pause_box != null:
		_pause_box.visible = true
	if _settings_panel != null:
		_settings_panel.visible = false
	get_tree().paused = true
	pause_layer.visible = true
	if _pause_fade_tween != null and _pause_fade_tween.is_valid():
		_pause_fade_tween.kill()
	if _pause_box != null:
		_pause_box.modulate.a = 0.0
		_pause_fade_tween = create_tween()
		_pause_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_pause_fade_tween.tween_property(_pause_box, "modulate:a", 1.0, 0.16)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _resume_button != null:
		_resume_button.grab_focus.call_deferred()
	if music != null:
		music.volume_db = -27.0


func _resume() -> void:
	if not _is_paused:
		return
	_is_paused = false
	_settings_open = false
	if _pause_box != null:
		_pause_box.visible = true
	if _settings_panel != null:
		_settings_panel.visible = false
	get_tree().paused = false
	get_viewport().gui_release_focus()
	# Fondu sortant subtil de la pause avant de masquer le calque.
	if _pause_fade_tween != null and _pause_fade_tween.is_valid():
		_pause_fade_tween.kill()
	if _pause_box != null and pause_layer != null and pause_layer.visible:
		_pause_fade_tween = create_tween()
		_pause_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_pause_fade_tween.tween_property(_pause_box, "modulate:a", 0.0, 0.14)
		_pause_fade_tween.tween_callback(func() -> void:
			if not _is_paused and pause_layer != null:
				pause_layer.visible = false
			if _pause_box != null:
				_pause_box.modulate.a = 1.0
		)
	else:
		pause_layer.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if music != null:
		music.volume_db = -17.0


func _open_settings() -> void:
	if not _is_paused or _settings_panel == null:
		return
	_settings_open = true
	_pause_box.visible = false
	_settings_panel.open()


func _close_settings() -> void:
	if not _is_paused or not _settings_open:
		return
	_settings_open = false
	_settings_panel.visible = false
	_pause_box.visible = true
	if _pause_fade_tween != null and _pause_fade_tween.is_valid():
		_pause_fade_tween.kill()
	if _pause_box != null:
		_pause_box.modulate.a = 0.0
		_pause_fade_tween = create_tween()
		_pause_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_pause_fade_tween.tween_property(_pause_box, "modulate:a", 1.0, 0.16)
	if _settings_button != null:
		_settings_button.grab_focus.call_deferred()


func _back_to_menu() -> void:
	_is_paused = false
	_settings_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ScreenFade.change_scene("res://scenes/main_menu.tscn")


func _quit_game() -> void:
	get_tree().quit()


# ===========================================================================
# Test automatisé sans affichage : godot --headless --path godot -- --smoke
# ===========================================================================
func _send_pad_button(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _send_pad_axis(axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _tap_pad_button(button: int) -> void:
	_send_pad_button(button, true)
	await get_tree().process_frame
	_send_pad_button(button, false)
	for i in range(2):
		await get_tree().process_frame


func _finish_smoke(code: int) -> void:
	# Libère les flux OGG avant la sortie (évite les avertissements de fuite).
	if music != null:
		music.stop()
		music.stream = null
	for sfx in [glass_sfx, target_sfx, crate_sfx, metal_sfx, door_sfx, chest_sfx,
			player.jump_sfx, player.slide_sfx, player.ladder_sfx, player.step_sfx,
			player.shoot_sfx, player.reload_sfx, player.impact_sfx, player.mech_sfx]:
		if sfx != null:
			sfx.stop()
			sfx.stream = null
	# Libère aussi les grenades, explosions et lecteurs audio éphémères.
	for n in _grenades:
		var gb := (n as Dictionary).get("body") as Node
		if gb != null and is_instance_valid(gb):
			gb.queue_free()
	_grenades.clear()
	for p in _placed:
		var pn := (p as Dictionary).get("node") as Node
		if pn != null and is_instance_valid(pn):
			pn.queue_free()
	_placed.clear()
	for f in _fire_zones:
		var fn := (f as Dictionary).get("node") as Node
		if fn != null and is_instance_valid(fn):
			fn.queue_free()
	_fire_zones.clear()
	for fl in _flares:
		var fln := (fl as Dictionary).get("node") as Node
		if fln != null and is_instance_valid(fln):
			fln.queue_free()
	_flares.clear()
	_free_smoke_audio_and_fx(self)
	await get_tree().create_timer(0.55).timeout
	get_tree().quit(code)


func _free_smoke_audio_and_fx(node: Node) -> void:
	for c in node.get_children():
		_free_smoke_audio_and_fx(c)
	if node is AudioStreamPlayer:
		var ap := node as AudioStreamPlayer
		ap.stop()
		ap.stream = null
	elif node is AudioStreamPlayer3D:
		var ap3 := node as AudioStreamPlayer3D
		ap3.stop()
		ap3.stream = null
	if node != self:
		var nm := str(node.name)
		if nm.begins_with("GrenadeExplosion") or nm.begins_with("GrenadeSmoke") \
				or nm.begins_with("GrenadeFire") or nm.begins_with("GrenadeFlare") \
				or nm.begins_with("GrenadeFlash"):
			node.queue_free()


# ===========================================================================
# Grenade HE (terrain d'entraînement) : lancer, physique, explosion, dégâts
# ===========================================================================
func _throw_grenade() -> void:
	if player == null or not is_instance_valid(player) or not player.alive or player.camera == null:
		return
	var def := ExplosivesData.def(_lethal_id)
	if def.is_empty():
		return
	_grenade_cooldown = float(def.get("cooldown", 0.85))
	if str(def.get("kind", "throw")).begins_with("place_"):
		_place_equipment(_lethal_id)
		return
	if str(def.get("kind", "throw")) == "flare":
		_fire_flare()
		return
	_throw_throwable(_lethal_id)


func _use_tactical() -> void:
	if player == null or not is_instance_valid(player) or not player.alive or player.camera == null:
		return
	var def := ExplosivesData.def(_tactical_id)
	if def.is_empty():
		return
	_tactical_cooldown = float(def.get("cooldown", 1.5))
	if str(def.get("kind", "")) == "flare":
		_fire_flare()
		return
	_throw_throwable(_tactical_id)


func _throw_throwable(id: String) -> void:
	if player == null or not is_instance_valid(player) or player.camera == null:
		return
	var def := ExplosivesData.def(id)
	if def.is_empty():
		return
	var cam_xf := player.camera.global_transform
	var fwd := -cam_xf.basis.z
	var pos := cam_xf.origin + fwd * 0.55 + cam_xf.basis.x * 0.17 - cam_xf.basis.y * 0.14
	var body := RigidBody3D.new()
	body.name = "Grenade"
	body.mass = 0.35
	body.gravity_scale = 1.15
	body.collision_layer = 0
	body.collision_mask = 1
	body.continuous_cd = true
	body.contact_monitor = true
	body.max_contacts_reported = 4
	body.linear_damp = 0.05
	body.angular_damp = 0.6
	body.process_mode = Node.PROCESS_MODE_PAUSABLE
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.32
	pm.friction = 0.85
	body.physics_material_override = pm
	var cs := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.075
	cs.shape = shape
	body.add_child(cs)
	var mesh := _make_equipment_mesh(id)
	if mesh != null:
		body.add_child(mesh)
	add_child(body)
	body.global_position = pos
	body.linear_velocity = fwd * 13.0 + Vector3.UP * 3.1 + Vector3(player.velocity.x, 0.0, player.velocity.z) * 0.35
	body.angular_velocity = Vector3(randf_range(-6.0, 6.0), randf_range(-4.0, 4.0), randf_range(-6.0, 6.0))
	body.body_entered.connect(_on_grenade_body_entered.bind(body))
	_grenades.append({
		"body": body,
		"fuse": float(def.get("fuse", 2.1)),
		"id": id,
	})
	_play_sfx_2d("grenade_throw", 0.0)


## Son de chute au sol pour les grenades lancées (une fois par lancer, avant explosion).
func _on_grenade_body_entered(_other: Node, body: RigidBody3D) -> void:
	if body == null or not is_instance_valid(body) or body.has_meta("fall_played"):
		return
	if body.linear_velocity.length() < 0.8:
		return
	var pos := body.global_position
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.05, pos - Vector3.UP * 0.4)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	if normal.y < 0.45:
		return
	body.set_meta("fall_played", true)
	_play_sfx_3d("explosive_fall", pos, -1.0)


func _ground_point(from: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 3.0)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit.get("position", from)
		return hit_pos
	var fallback_y := player.global_position.y if player != null else 0.0
	return Vector3(from.x, fallback_y, from.z)


## Pose au sol un explosif (mine, claymore, C4, bombe artisanale).
func _place_equipment(id: String) -> void:
	var def := ExplosivesData.def(id)
	if def.is_empty() or player == null or player.camera == null:
		return
	var cam_xf := player.camera.global_transform
	var fwd := -cam_xf.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	fwd = fwd.normalized()
	var base := player.global_position + fwd * 1.45
	var pos := _ground_point(base + Vector3.UP * 0.5)
	var node := _make_equipment_mesh(id)
	if node == null:
		return
	node.name = "PlacedExplosive"
	add_child(node)
	node.global_position = pos + Vector3.UP * float(def.get("rest_y", 0.04))
	var yaw := atan2(-fwd.x, -fwd.z)
	if id == "pipe_bomb":
		node.rotation = Vector3(PI * 0.5, yaw, 0.0)
	else:
		node.rotation = Vector3(0.0, yaw, 0.0)
	_placed.append({
		"id": id,
		"node": node,
		"kind": str(def.get("kind", "place_timed")),
		"arm": float(def.get("arm", 0.8)),
		"fuse": float(def.get("fuse", 2.5)),
		"trigger_radius": float(def.get("trigger_radius", 1.5)),
	})


func _make_equipment_mesh(id: String) -> Node3D:
	var model_path := ExplosivesData.model_path(id)
	if model_path == "" or not ResourceLoader.exists(model_path):
		return null
	var packed := load(model_path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	var raw := _prop_aabb(inst)
	var max_dim := maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
	var target := float(ExplosivesData.def(id).get("size", 0.17))
	var sc := target / maxf(max_dim, 0.001)
	var holder := Node3D.new()
	holder.name = "EquipmentMesh"
	holder.scale = Vector3(sc, sc, sc)
	var centered := Node3D.new()
	centered.position = -raw.get_center()
	centered.add_child(inst)
	holder.add_child(centered)
	return holder


func _prop_aabb(root_node: Node3D) -> AABB:
	var out := AABB()
	var has := false
	var stack: Array = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node = item[0]
		var xf: Transform3D = item[1]
		if node is Node3D:
			xf = xf * (node as Node3D).transform
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var a: AABB = xf * (node as MeshInstance3D).get_aabb()
			if not has:
				out = a
				has = true
			else:
				out = out.merge(a)
		for c in node.get_children():
			stack.append([c, xf])
	return out


func _play_sfx_2d(id: String, vol_db: float = 0.0) -> void:
	var stream := GameData.load_audio(id)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "SFX"
	p.volume_db = vol_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _play_sfx_3d(id: String, pos: Vector3, vol_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream := GameData.load_audio(id)
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = "SFX"
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.unit_size = 10.0
	p.max_distance = 48.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()


func _update_grenades(dt: float) -> void:
	if _grenades.is_empty():
		return
	var i := 0
	while i < _grenades.size():
		var g: Dictionary = _grenades[i]
		var body := g.get("body") as RigidBody3D
		if body == null or not is_instance_valid(body):
			_grenades.remove_at(i)
			continue
		g["fuse"] = float(g["fuse"]) - dt
		if float(g["fuse"]) <= 0.0:
			var pos := body.global_position
			var id := str(g.get("id", "he"))
			_grenades.remove_at(i)
			body.queue_free()
			_detonate_equipment(id, pos)
			continue
		i += 1


func _update_placed(dt: float) -> void:
	var i := 0
	while i < _placed.size():
		var p: Dictionary = _placed[i]
		var node := p.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			_placed.remove_at(i)
			continue
		var arm := maxf(0.0, float(p.get("arm", 0.0)) - dt)
		p["arm"] = arm
		var detonate := false
		if str(p.get("kind", "")) == "place_timed":
			p["fuse"] = float(p.get("fuse", 0.0)) - dt
			if float(p["fuse"]) <= 0.0:
				detonate = true
		elif arm <= 0.0:
			var trig_r := float(p.get("trigger_radius", 1.5))
			var pp := node.global_position
			if player != null and is_instance_valid(player) and player.global_position.distance_to(pp) <= trig_r:
				detonate = true
			elif builder != null:
				for t in builder.targets:
					if not bool(t.get("down", false)) and (t.get("center", Vector3.ZERO) as Vector3).distance_to(pp) <= trig_r:
						detonate = true
						break
		if detonate:
			var id := str(p.get("id", "he"))
			var pos := node.global_position
			_placed.remove_at(i)
			node.queue_free()
			_detonate_equipment(id, pos)
			continue
		i += 1


func _update_transients(dt: float) -> void:
	var i := 0
	while i < _fire_zones.size():
		var f: Dictionary = _fire_zones[i]
		var node := f.get("node") as Node3D
		if node == null or not is_instance_valid(node):
			_fire_zones.remove_at(i)
			continue
		f["time"] = float(f.get("time", 0.0)) - dt
		f["tick"] = float(f.get("tick", 0.0)) - dt
		if float(f["time"]) <= 0.0:
			_fire_zones.remove_at(i)
			node.queue_free()
			continue
		if float(f["tick"]) <= 0.0:
			f["tick"] = 0.45
			_apply_blast_damage(f.get("pos", Vector3.ZERO), float(f.get("radius", 3.0)), false)
		i += 1
	var j := 0
	while j < _flares.size():
		var fl: Dictionary = _flares[j]
		var fn := fl.get("node") as Node3D
		if fn == null or not is_instance_valid(fn):
			_flares.remove_at(j)
			continue
		fl["life"] = float(fl.get("life", 0.0)) - dt
		if float(fl["life"]) <= 0.0:
			_flares.remove_at(j)
			fn.queue_free()
			continue
		var vel: Vector3 = fl.get("vel", Vector3.FORWARD * 26.0)
		vel.y -= 2.5 * dt
		vel = vel.normalized() * float(fl.get("speed", 26.0))
		fl["vel"] = vel
		fn.global_position += vel * dt
		j += 1


func _detonate_equipment(id: String, pos: Vector3) -> void:
	_grenade_detonation_count += 1
	var def := ExplosivesData.def(id)
	var kind := str(def.get("kind", "throw"))
	if kind == "flash":
		_explode_flash(pos, float(def.get("radius", 8.0)))
	elif kind == "smoke":
		_explode_smoke(pos, float(def.get("radius", 4.5)), float(def.get("smoke_duration", 8.0)))
	elif id == "molotov":
		_explode_grenade(pos, float(def.get("radius", 2.9)), id)
		_start_fire_zone(pos, float(def.get("fire_radius", 3.4)), float(def.get("fire_duration", 6.0)))
	else:
		_explode_grenade(pos, float(def.get("radius", 5.5)), id)


func _explode_grenade(pos: Vector3, radius: float = 5.5, id: String = "") -> void:
	_grenade_last_explosion = pos
	_grenade_explosion_count += 1
	_spawn_explosion_fx(pos, radius, id)
	_play_sfx_3d("explosion", pos)
	if player != null and is_instance_valid(player):
		var dp := player.global_position.distance_to(pos)
		var shake_r := maxf(12.0, radius * 2.2)
		if dp < shake_r and player.camera != null:
			var base_shake := 1.4
			player._vm_shake = maxf(player._vm_shake, base_shake * (1.0 - dp / shake_r))
	_apply_blast_damage(pos, radius, true)


func _apply_blast_damage(pos: Vector3, radius: float, break_glass: bool = true) -> void:
	if builder == null:
		return
	for ti in range(builder.targets.size()):
		var t: Dictionary = builder.targets[ti]
		if bool(t.get("down", false)):
			continue
		var tc: Vector3 = t.get("center", Vector3.ZERO)
		if tc.distance_to(pos) <= radius:
			var dir := tc - pos
			if dir.length_squared() < 0.001:
				dir = Vector3.UP
			builder.hit_target(ti, tc, dir.normalized(), 120.0)
	for bi in range(builder.breakables.size()):
		var b: Dictionary = builder.breakables[bi]
		if bool(b.get("down", false)):
			continue
		var bc: Vector3 = b.get("center", Vector3.ZERO)
		if bc.distance_to(pos) <= radius:
			builder.break_breakable(bi, bc, Vector3.UP)
	if break_glass:
		for gi in range(builder.glass_panes.size()):
			var pane: Dictionary = builder.glass_panes[gi]
			if bool(pane.get("broken", false)):
				continue
			var gc: Vector3 = pane.get("center", Vector3.ZERO)
			if gc.distance_to(pos) <= radius * 0.85:
				builder.break_glass(gi, gc, Vector3.FORWARD)


## Ressources d'effets d'explosifs partagées (évite les allocations et
## l'overdraw massif des grosses sphères transparentes à chaque explosion).
func _setup_equipment_fx() -> void:
	_fx_flash_tex = ViewmodelExtras.make_flash_texture(true)
	_fx_flash_quad = QuadMesh.new()
	_fx_flash_quad.size = Vector2(1.0, 1.0)
	_fx_puff_tex = _make_smoke_texture()
	_fx_puff_quad = QuadMesh.new()
	_fx_puff_quad.size = Vector2(1.0, 1.0)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.55, 0.2)
	pmat.emission_energy_multiplier = 2.0
	pmat.albedo_color = Color(1.0, 0.6, 0.25)
	_fx_particle_mesh = SphereMesh.new()
	_fx_particle_mesh.radius = 0.025
	_fx_particle_mesh.height = 0.05
	_fx_particle_mesh.radial_segments = 6
	_fx_particle_mesh.rings = 3
	_fx_particle_mesh.material = pmat
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.albedo_color = Color(1.0, 0.55, 0.15, 0.85)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.45, 0.1)
	fmat.emission_energy_multiplier = 1.8
	_fx_fire_mesh = SphereMesh.new()
	_fx_fire_mesh.radius = 0.11
	_fx_fire_mesh.height = 0.22
	_fx_fire_mesh.radial_segments = 8
	_fx_fire_mesh.rings = 4
	_fx_fire_mesh.material = fmat


func _make_smoke_texture() -> ImageTexture:
	const S := 64
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in range(S):
		for x in range(S):
			var dx := (float(x) + 0.5 - float(S) * 0.5) / (float(S) * 0.5)
			var dy := (float(y) + 0.5 - float(S) * 0.5) / (float(S) * 0.5)
			var r := sqrt(dx * dx + dy * dy)
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a * (3.0 - 2.0 * a) * 0.75
			a *= 0.82 + 0.18 * sin(float(x) * 12.9898 + float(y) * 78.233)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _spawn_explosion_fx(pos: Vector3, radius: float = 5.5, id: String = "") -> void:
	var root := Node3D.new()
	root.name = "GrenadeExplosion"
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	root.global_position = pos
	# Flash en quad billboard (1 seul draw call, pas de grosse sphère additive).
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _fx_flash_tex
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_flash_quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.scale = Vector3.ONE * 0.4
	var light := OmniLight3D.new()
	light.light_color = Color("#ffb066")
	light.light_energy = 4.8
	light.omni_range = maxf(10.0, radius * 1.7)
	light.shadow_enabled = false
	root.add_child(light)
	# Étincelles allégées (12 au lieu de 20) avec maillage partagé.
	var parts := CPUParticles3D.new()
	parts.amount = 12
	parts.one_shot = true
	parts.explosiveness = 1.0
	parts.lifetime = 0.45
	parts.direction = Vector3.UP
	parts.spread = 180.0
	parts.initial_velocity_min = 2.0
	parts.initial_velocity_max = 6.0
	parts.gravity = Vector3(0.0, -7.0, 0.0)
	parts.scale_amount_min = 0.5
	parts.scale_amount_max = 1.0
	parts.mesh = _fx_particle_mesh
	parts.emitting = true
	root.add_child(parts)
	var final_scale := maxf(2.6, radius * 1.35)
	var tw := root.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * final_scale, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(1.0, 0.8, 0.5, 0.0), 0.32)
	tw.parallel().tween_property(light, "light_energy", 0.0, 0.38)
	tw.chain().tween_callback(root.queue_free)


func _explode_flash(pos: Vector3, radius: float) -> void:
	_grenade_last_explosion = pos
	_spawn_flash_fx(pos, radius)
	_play_sfx_3d("flashbang", pos)
	if player != null and is_instance_valid(player):
		var dp := player.global_position.distance_to(pos)
		if dp <= radius:
			var strength := clampf(1.0 - dp / (radius * 1.1), 0.25, 1.0)
			if hud != null:
				hud.flash_screen(strength)
			if player.camera != null:
				player._vm_shake = maxf(player._vm_shake, 1.2 * strength)


func _spawn_flash_fx(pos: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = "GrenadeFlash"
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	root.global_position = pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = _fx_puff_tex
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = _fx_flash_quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	mi.scale = Vector3.ONE * 0.4
	var light := OmniLight3D.new()
	light.light_color = Color("#ffffff")
	light.light_energy = 8.0
	light.omni_range = maxf(9.0, radius * 1.7)
	light.shadow_enabled = false
	root.add_child(light)
	var tw := root.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * maxf(2.6, radius * 1.3), 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mat, "albedo_color", Color(1.0, 1.0, 1.0, 0.0), 0.26)
	tw.parallel().tween_property(light, "light_energy", 0.0, 0.3)
	tw.chain().tween_callback(root.queue_free)


func _explode_smoke(pos: Vector3, radius: float, duration: float) -> void:
	_grenade_last_explosion = pos
	_play_sfx_3d("explosion", pos, -12.0, 1.8)
	_spawn_smoke_fx(pos, radius, duration)


func _spawn_smoke_fx(pos: Vector3, radius: float, duration: float) -> void:
	var root := Node3D.new()
	root.name = "GrenadeSmoke"
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	root.global_position = pos + Vector3.UP * (0.9 + radius * 0.12)
	# Un seul système de 20 quads doux (au lieu de 54 grosses sphères opaques
	# en surimpression) : gros gain de fill-rate.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _fx_puff_tex
	mat.albedo_color = Color(0.80, 0.82, 0.84, 0.62)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var parts := CPUParticles3D.new()
	parts.amount = 20
	parts.lifetime = 6.0
	parts.explosiveness = 0.18
	parts.randomness = 0.7
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = radius * 0.55
	parts.direction = Vector3.UP
	parts.spread = 180.0
	parts.initial_velocity_min = 0.15
	parts.initial_velocity_max = 0.7
	parts.gravity = Vector3(0.0, 0.22, 0.0)
	parts.scale_amount_min = 2.2
	parts.scale_amount_max = 3.6
	parts.mesh = _fx_puff_quad
	parts.material_override = mat
	parts.emitting = true
	root.add_child(parts)
	var tw := root.create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(func() -> void:
		if not is_instance_valid(root):
			return
		for c in root.get_children():
			if c is CPUParticles3D:
				(c as CPUParticles3D).emitting = false)
	tw.tween_interval(6.0)
	tw.tween_callback(func() -> void:
		if is_instance_valid(root):
			root.queue_free())


func _start_fire_zone(pos: Vector3, radius: float, duration: float) -> void:
	var root := Node3D.new()
	root.name = "GrenadeFire"
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	root.global_position = pos + Vector3.UP * 0.15
	var parts := CPUParticles3D.new()
	parts.amount = 24
	parts.lifetime = 0.9
	parts.explosiveness = 0.65
	parts.randomness = 0.8
	parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius = radius * 0.85
	parts.direction = Vector3.UP
	parts.spread = 18.0
	parts.initial_velocity_min = 0.8
	parts.initial_velocity_max = 2.2
	parts.gravity = Vector3(0.0, 1.6, 0.0)
	parts.scale_amount_min = 1.0
	parts.scale_amount_max = 2.6
	parts.mesh = _fx_fire_mesh
	parts.emitting = true
	root.add_child(parts)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff8a33")
	light.light_energy = 2.4
	light.omni_range = maxf(4.0, radius * 1.8)
	light.shadow_enabled = false
	root.add_child(light)
	_fire_zones.append({
		"node": root,
		"pos": pos,
		"radius": radius,
		"time": duration,
		"tick": 0.15,
	})


func _fire_flare() -> void:
	if player == null or not is_instance_valid(player) or player.camera == null:
		return
	var cam_xf := player.camera.global_transform
	var fwd := -cam_xf.basis.z
	var root := Node3D.new()
	root.name = "GrenadeFlare"
	root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(root)
	root.global_position = cam_xf.origin + fwd * 0.9 + cam_xf.basis.x * 0.15 - cam_xf.basis.y * 0.12
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.35, 0.2)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.3, 0.15)
	mat.emission_energy_multiplier = 4.0
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 8
	sm.rings = 4
	sm.material = mat
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = Color("#ff5a36")
	light.light_energy = 5.0
	light.omni_range = 14.0
	light.shadow_enabled = false
	root.add_child(light)
	_flares.append({
		"node": root,
		"vel": fwd * 26.0 + Vector3.UP * 4.5,
		"speed": 26.0,
		"life": 8.0,
	})
	_play_sfx_2d("rocket_launch", -2.0)


func _run_smoke_test(arena_meta: Dictionary) -> void:
	await get_tree().process_frame
	var fails: Array[String] = []
	var colliders: int = builder.collision_body.get_child_count()
	print("[SMOKE] Arène : %s | pré-cuite=%s | colliders=%d | portes=%d | noeuds=%d" % [
		str(arena_meta["name"]), str(using_baked_scene), colliders, builder.doors.size(), builder.get_child_count()])
	# 11 blocs traversants (18 portes) + 2 salles de site (2 portes chacune) = 22
	if builder.doors.size() != 22:
		fails.append("nombre de portes inattendu : %d (attendu 22)" % builder.doors.size())
	if colliders < 400:
		fails.append("trop peu de colliders : %d" % colliders)

	# 0) Liaisons manette enregistrées (boutons + gâchettes)
	var pad_buttons := {
		"jump": JOY_BUTTON_A,
		"crouch_pad": JOY_BUTTON_B,
		"reload": JOY_BUTTON_DPAD_DOWN,
		"interact": JOY_BUTTON_X,
		"tactical_sprint": JOY_BUTTON_LEFT_STICK,
		"scoreboard": JOY_BUTTON_BACK,
		"tactical_map": JOY_BUTTON_RIGHT_STICK,
		"weapon_1": JOY_BUTTON_DPAD_UP,
		"weapon_2": JOY_BUTTON_DPAD_RIGHT,
		"throw_grenade": JOY_BUTTON_RIGHT_SHOULDER,
		"throw_tactical": JOY_BUTTON_DPAD_LEFT,
		"weapon_next": JOY_BUTTON_Y,
		"weapon_prev": JOY_BUTTON_LEFT_SHOULDER,
		"pause": JOY_BUTTON_START,
		"ui_accept": JOY_BUTTON_A,
		"ui_cancel": JOY_BUTTON_B,
		"ui_up": JOY_BUTTON_DPAD_UP,
		"ui_down": JOY_BUTTON_DPAD_DOWN,
		"ui_left": JOY_BUTTON_DPAD_LEFT,
		"ui_right": JOY_BUTTON_DPAD_RIGHT,
	}
	var pad_axes := {
		"shoot": JOY_AXIS_TRIGGER_RIGHT,
		"aim": JOY_AXIS_TRIGGER_LEFT,
		"ui_up": JOY_AXIS_LEFT_Y,
		"ui_down": JOY_AXIS_LEFT_Y,
		"ui_left": JOY_AXIS_LEFT_X,
		"ui_right": JOY_AXIS_LEFT_X,
	}
	var pad_bound := 0
	for action in pad_buttons:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton:
				var jb := ev as InputEventJoypadButton
				if int(jb.button_index) == int(pad_buttons[action]) and jb.device == -1:
					pad_bound += 1
					break
	for action in pad_axes:
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion:
				var jm := ev as InputEventJoypadMotion
				if int(jm.axis) == int(pad_axes[action]) and jm.device == -1:
					pad_bound += 1
					break
	var pad_total: int = pad_buttons.size() + pad_axes.size()
	print("[SMOKE] Manette : %d/%d liaisons" % [pad_bound, pad_total])
	if pad_bound != pad_total:
		fails.append("liaisons manette incomplètes : %d/%d" % [pad_bound, pad_total])

	# 1) Chute initiale puis contact du sol
	for i in range(30):
		await get_tree().physics_frame
	if not player.is_on_floor():
		fails.append("le joueur n'est pas au sol (y=%.2f)" % player.global_position.y)

	# 2) Déplacement avant (touche maintenue 0,5 s)
	var start_pos := player.global_position
	var start_yaw := player.yaw
	Input.action_press("move_forward")
	for i in range(30):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	await get_tree().physics_frame
	var moved := Vector2(player.global_position.x - start_pos.x, player.global_position.z - start_pos.z).length()
	print("[SMOKE] Déplacement 0,5 s : %.2f m (yaw=%.2f)" % [moved, start_yaw])
	if moved < 1.5:
		fails.append("déplacement insuffisant : %.2f m" % moved)

	# 2b) Visée ADS centrée sur la mire/l'optique du modèle (réticule procédural retiré), FOV réduit
	player.select_loadout_weapon("ar_m4a1")
	Input.action_press("aim")
	for i in range(40):
		await get_tree().physics_frame
	# Le viewmodel est compensé en FOV (x/y mis à l'échelle) : comparer à la pose ADS compensée.
	var vm_comp := player._viewmodel_fov_comp()
	var ads_expected := Vector3(player._ads_root.x * vm_comp, player._ads_root.y * vm_comp, player._ads_root.z)
	var ads_dist := player.gun_root.position.distance_to(ads_expected)
	var sight_cam: Vector3 = player.camera.global_transform.affine_inverse() \
		* (player.gun_root.global_transform * player._sight_local)
	var ads_fov := player.camera.fov
	await get_tree().process_frame
	var reddot_seen := hud._reddot_overlay.visible
	var cross_seen := hud._crosshair.visible
	var dbg_wid := str(player.weapon.get("id", ""))
	var dbg_optic := str(player.weapon.get("optic", ""))
	var dbg_ads := player.ads
	var dbg_aim := player._aim_t
	var ads_ok := player.ads and ads_dist < 0.02 \
		and absf(sight_cam.x) < 0.012 and absf(sight_cam.y) < 0.012 \
		and absf(ads_fov - float(player.weapon["ads_fov"])) < 1.0 \
		and player._optic == null and not reddot_seen and not cross_seen
	Input.action_release("aim")
	for i in range(6):
		await get_tree().physics_frame
	print("[SMOKE] ADS optique : ligne de mire cam=(%.3f, %.3f, %.3f), FOV=%.1f (cible %.1f), reddot=%s cross=%s (id=%s optic=%s ads=%s aim=%.2f)" % [
		sight_cam.x, sight_cam.y, sight_cam.z, ads_fov, float(player.weapon["ads_fov"]),
		str(reddot_seen), str(cross_seen), dbg_wid, dbg_optic, str(dbg_ads), dbg_aim])
	if not ads_ok:
		fails.append("visée ADS incorrecte (écart=%.3f,%.3f FOV=%.1f reddot=%s cross=%s)" % [sight_cam.x, sight_cam.y, ads_fov, str(reddot_seen), str(cross_seen)])
	# ADS avec viseur holographique (ak47) : pointeur vert masqué, ni scope ni
	# point rouge HUD (le réticule du viseur holographique du modèle reste visible)
	player.select_loadout_weapon("ak47")
	Input.action_press("aim")
	for i in range(40):
		await get_tree().physics_frame
	var iron_ok := player.ads and not hud._crosshair.visible \
		and not hud._reddot_overlay.visible and not hud._scope_overlay.visible
	Input.action_release("aim")
	for i in range(6):
		await get_tree().physics_frame
	# Lunette (fusil de précision) : scope HUD + réticule rouge, crosshair masqué
	player.select_loadout_weapon("awp")
	Input.action_press("aim")
	for i in range(40):
		await get_tree().physics_frame
	var scope_ok := player.is_scoped() and hud._scope_overlay.visible \
		and not hud._crosshair.visible and not hud._reddot_overlay.visible
	Input.action_release("aim")
	for i in range(6):
		await get_tree().physics_frame
	player.select_loadout_weapon("usp")
	player.select_loadout_weapon("ar_m4a1")
	player.fire_cooldown = 0.0
	print("[SMOKE] Mires/Lunette : mire=%s lunette=%s" % [str(iron_ok), str(scope_ok)])
	if not iron_ok or not scope_ok:
		fails.append("visée mire/lunette incorrecte (mire=%s lunette=%s)" % [str(iron_ok), str(scope_ok)])

	# 3) Tir automatique (12 images physiques) + éclair / douilles / bras
	var mag0 := player.mag
	Input.action_press("shoot")
	for i in range(12):
		await get_tree().physics_frame
	Input.action_release("shoot")
	await get_tree().physics_frame
	print("[SMOKE] Tir : munitions %d -> %d / %d" % [mag0, player.mag, player.reserve])
	if player.mag >= mag0:
		fails.append("aucun tir effectué (mag=%d)" % player.mag)
	if player.gun_root == null or player.gun_root.get_child_count() == 0:
		fails.append("viewmodel d'arme absent")
	if player.muzzle_flash == null or player.muzzle_flash.get_child_count() != 2:
		fails.append("éclair de bouche incomplet (étoile + cœur)")
	if not player.has_active_shells():
		fails.append("aucune douille éjectée au tir")
	if not player.has_impacts() or not player.has_active_puffs():
		fails.append("impacts de balle / poussière absents")

	# 4) Rechargement complet
	player.start_reload()
	if player.reload_timer <= 0.0:
		fails.append("rechargement non déclenché")
	for i in range(140):
		await get_tree().physics_frame
	await get_tree().physics_frame
	print("[SMOKE] Rechargement : %d / %d" % [player.mag, player.reserve])
	if player.mag != int(player.weapon["mag_size"]):
		fails.append("chargeur non rechargé (mag=%d)" % player.mag)

	# 4b) HUD : widgets portés du web + tableau des scores (Tab / Back manette)
	var tab_ok := false
	for ev in InputMap.action_get_events("scoreboard"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_TAB:
			tab_ok = true
	var hud_ok: bool = tab_ok and hud._radar.walls.size() > 0 \
		and hud._damage_dir != null and hud._scope_overlay != null \
		and hud._kill_confirm_panel != null and hud._scoreboard_overlay != null \
		and hud._banner_panel != null and hud._action_prompt != null \
		and hud._drop_wrap != null and hud._downed_wrap != null \
		and hud._carry_c4 != null and hud._bomb_badge != null
	hud.show_damage(0.4, player.global_position + Vector3(8.0, 0.0, 0.0))
	hud.show_kill_confirm("BOT_01", "M4A1", true, 150)
	hud.show_banner("BATTLE ROYALE", "Test")
	hud.show_action_prompt("RÉANIMER", 0.5)
	hud.set_downed(9.5)
	hud.set_drop_hud(true, 120.0, 24.0)
	hud.set_bomb_planted(true)
	hud.set_carry_c4(true)
	hud.set_scoped(true)
	Input.action_press("scoreboard")
	for i in range(3):
		await get_tree().process_frame
	var sb_visible := hud._scoreboard_overlay.visible
	var kc_visible := hud._kill_confirm_panel.visible
	Input.action_release("scoreboard")
	for i in range(2):
		await get_tree().process_frame
	var sb_hidden := not hud._scoreboard_overlay.visible
	print("[SMOKE] HUD : widgets=%s Tab=%s scoreboard=%s/%s killconfirm=%s" % [
		str(hud._radar.walls.size() > 0), str(tab_ok), str(sb_visible), str(sb_hidden), str(kc_visible)])
	if not hud_ok or not sb_visible or not sb_hidden or not kc_visible:
		fails.append("HUD : widgets ou tableau des scores incomplets")
	hud.set_scoped(false)
	hud.hide_downed()
	hud.hide_action_prompt()
	hud.set_drop_hud(false)
	hud.set_bomb_planted(false)
	hud.set_carry_c4(false)

	# 4b-bis) Blocage d'arme contre un mur : l'arme se relève au lieu de traverser
	var saved_wall_pos := player.global_position
	var saved_wall_yaw := player.yaw
	player.global_position = Vector3(0.0, 0.05, -47.3)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.pitch = 0.0
	for i in range(16):
		await get_tree().physics_frame
	var wall_ok := player._wall_block > 0.6 and player.gun_root.rotation.x > 0.45
	print("[SMOKE] Blocage mur : wall_block=%.2f, rotation.x=%.2f rad" % [
		player._wall_block, player.gun_root.rotation.x])
	if not wall_ok:
		fails.append("blocage d'arme contre les murs inactif")
	player.global_position = saved_wall_pos
	player.velocity = Vector3.ZERO
	player.yaw = saved_wall_yaw
	for i in range(4):
		await get_tree().physics_frame

	# 4c) Carte tactique (R3 / M) : ouverture / fermeture via bouton manette simulé
	_send_pad_button(JOY_BUTTON_RIGHT_STICK, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_RIGHT_STICK, false)
	await get_tree().process_frame
	var map_open := hud.is_tacmap_open()
	_send_pad_button(JOY_BUTTON_RIGHT_STICK, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_RIGHT_STICK, false)
	await get_tree().process_frame
	var map_closed := not hud.is_tacmap_open()
	print("[SMOKE] Carte tactique R3 : ouverte=%s fermée=%s" % [str(map_open), str(map_closed)])
	if not map_open or not map_closed:
		fails.append("carte tactique R3 non fonctionnelle")

	# 4d) Boutiques (2 comptoirs 3D) + vitres cassables (balle, contact, son, éclats)
	var shop_count := 0
	for ch in builder.get_children():
		if str(ch.name).begins_with("BuyStation"):
			shop_count += 1
	var glass_n := builder.glass_panes.size()
	var glass_ray_ok := false
	var glass_break_ok := false
	var glass_contact_ok := false
	if glass_n >= 2:
		var p0: Dictionary = builder.glass_panes[0]
		var gc: Vector3 = p0["center"]
		var gsz: Vector3 = p0["size"]
		var axis := Vector3(1.0, 0.0, 0.0) if gsz.x < gsz.z else Vector3(0.0, 0.0, 1.0)
		var gq := PhysicsRayQueryParameters3D.create(gc + axis * 0.8, gc - axis * 0.3)
		var gh := player.get_world_3d().direct_space_state.intersect_ray(gq)
		if not gh.is_empty():
			var col: Variant = gh.get("collider")
			if col is Node and (col as Node).has_meta("glass_index") \
					and int((col as Node).get_meta("glass_index")) == 0:
				glass_ray_ok = true
		glass_break_ok = builder.break_glass(0, gc, axis)
		var shards_ok := _glass_shards.size() >= 16 and has_active_glass_shards() and glass_sfx.stream != null
		# Contact : le joueur traverse une autre vitre → elle se brise
		var p1: Dictionary = builder.glass_panes[1]
		var c1: Vector3 = p1["center"]
		var saved_pos := player.global_position
		player.global_position = Vector3(c1.x, 0.0, c1.z)
		player._check_glass_collision()
		player.global_position = saved_pos
		player.velocity = Vector3.ZERO
		glass_contact_ok = bool(builder.glass_panes[1]["broken"])
		glass_break_ok = glass_break_ok and shards_ok \
			and not (builder.glass_panes[0]["mesh"] as MeshInstance3D).visible
	print("[SMOKE] Boutiques : %d | Vitres : %d (rayon=%s, bris=%s, contact=%s, éclats+son=%s)" % [
		shop_count, glass_n, str(glass_ray_ok), str(glass_break_ok), str(glass_contact_ok), str(not _glass_shards.is_empty())])
	if shop_count != 2:
		fails.append("boutiques manquantes (%d/2)" % shop_count)
	if glass_n < 10 or not glass_ray_ok or not glass_break_ok or not glass_contact_ok:
		fails.append("vitres cassables incomplètes (n=%d)" % glass_n)

	# 4e) Affiches murales (décor sans collider) + cibles qui tombent au tir
	var poster_count := builder.posters.size()
	var target_n := builder.targets.size()
	var target_ray_ok := false
	var target_down_ok := false
	var hit_fx_ok := false
	if target_n > 0:
		var t0: Dictionary = builder.targets[0]
		var tc: Vector3 = t0["center"]
		var tyaw := float(t0["yaw"])
		var front := Vector3(sin(tyaw), 0.0, cos(tyaw))
		var tq := PhysicsRayQueryParameters3D.create(tc + front * 1.2, tc - front * 0.5)
		var th := player.get_world_3d().direct_space_state.intersect_ray(tq)
		if not th.is_empty():
			var col2: Variant = th.get("collider")
			if col2 is Node and (col2 as Node).has_meta("target_index") \
					and int((col2 as Node).get_meta("target_index")) == 0:
				target_ray_ok = true
		var first_hit: bool = builder.hit_target(0, tc, front, 33.0)
		hit_fx_ok = _hit_flash_life > 0.0 and has_active_dmg_fx()
		for i in range(45):
			await get_tree().physics_frame
		var pv: Node3D = t0["pivot"]
		target_down_ok = first_hit and bool(t0["down"]) and pv.rotation.x <= -PI * 0.5 + 0.02 \
			and target_sfx.stream != null and hit_fx_ok
	print("[SMOKE] Affiches : %d | Cibles : %d (rayon=%s, chute+FX=%s)" % [
		poster_count, target_n, str(target_ray_ok), str(target_down_ok)])
	if poster_count != 7 or builder.get_node_or_null("TrainingRoomPoster") == null:
		fails.append("affiches murales : %d (attendu 6 + panneau TRAINING GROUND)" % poster_count)
	if target_n < 10 or not target_ray_ok or not target_down_ok:
		fails.append("cibles d'entraînement incomplètes (n=%d)" % target_n)

	# 4f) Surfaces métal/bois, caisses & barils destructibles (pool de débris)
	var metal_ok := builder.collider_surfaces.has("metal") and builder.collider_surfaces.has("wood") \
		and player.impact_sfx.stream != null and builder.breakables.size() >= 25
	var breakable_ok := false
	var debris_ok := false
	for bb in builder.breakables:
		var bc: Vector3 = bb["center"]
		var bq := PhysicsRayQueryParameters3D.create(bc + Vector3(0.0, 0.0, 1.6), bc - Vector3(0.0, 0.0, 0.3))
		var bh := player.get_world_3d().direct_space_state.intersect_ray(bq)
		if not bh.is_empty():
			var bcol: Variant = bh.get("collider")
			if bcol is Node and (bcol as Node).has_meta("breakable_index") \
					and int((bcol as Node).get_meta("breakable_index")) == int(bb["id"]):
				breakable_ok = builder.break_breakable(int(bb["id"]), bh["position"], bh["normal"])
				break
	if breakable_ok:
		for i in range(8):
			await get_tree().physics_frame
		var debris_active := 0
		for dd in _debris:
			if bool(dd["active"]):
				debris_active += 1
		debris_ok = debris_active >= 12 and crate_sfx.stream != null and metal_sfx.stream != null
	print("[SMOKE] Métal/Destruction : surfaces=%s, breakables=%d, bris=%s, débris=%s" % [
		str(metal_ok), builder.breakables.size(), str(breakable_ok), str(debris_ok)])
	if not metal_ok or not breakable_ok or not debris_ok:
		fails.append("métal/destruction incomplets")

	# 4g) Boutique d'entraînement : loadout, armes multiples, munitions infinies
	# Catalogue complet des 40 armes web : modèles, sons et stats présents
	var ws_all: Dictionary = GameSettings.weapons()
	var missing_assets: Array = []
	for wid in ws_all:
		var wdef: Dictionary = ws_all[wid]
		if not ResourceLoader.exists(str(wdef.get("model", ""))):
			missing_assets.append("%s:model" % str(wid))
		if not ResourceLoader.exists(str(wdef.get("shot_sound", ""))):
			missing_assets.append("%s:sound" % str(wid))
	var catalog_ok := ws_all.size() == 31 and missing_assets.is_empty()
	print("[SMOKE] Catalogue : %d armes (attendu 31), manquants=%s" % [ws_all.size(), str(missing_assets)])
	if not catalog_ok:
		fails.append("catalogue d'armes incomplet (%d) ou assets manquants %s" % [ws_all.size(), str(missing_assets)])
	_open_shop()
	var shop_opened := _shop_open and get_tree().paused and shop.visible
	# Pistolet automatique (Glock 18) : sélectionné comme secondaire, rafale auto
	_on_shop_weapon_selected("pistol_g18")
	var g18_ok := str(player.weapon.get("id", "")) == "pistol_g18" \
		and bool(player.weapon.get("auto", false)) and int(player.mag) == 17
	_on_shop_weapon_selected("usp")
	_on_shop_weapon_selected("mp5")
	var mp5_ok := str(player.weapon.get("id", "")) == "mp5" and int(player.mag) == 30
	_on_shop_weapon_selected("awp")
	var awp_ok := str(player.weapon.get("id", "")) == "awp" and bool(player.weapon.get("has_scope", false)) \
		and int(player.mag) == 5
	var sec_ok := player.equip_slot("secondary") and str(player.weapon.get("id", "")) == "usp"
	var pri_ok := player.equip_slot("primary") and str(player.weapon.get("id", "")) == "awp"
	_close_shop()
	for i in range(3):
		await get_tree().physics_frame
	var shop_closed := not _shop_open and not get_tree().paused and not shop.visible
	# Rechargement avec réserve à 0 : possible en munitions infinies, bloqué sinon
	player.set_infinite_ammo(true)
	player.reload_timer = 0.0
	player.mag = 1
	player.reserve = 0
	player.start_reload()
	var inf_reload_started := player.reload_timer > 0.0
	for i in range(230):
		await get_tree().physics_frame
	var inf_ok := inf_reload_started and int(player.mag) == int(player.weapon["mag_size"]) and player.infinite_ammo
	player.set_infinite_ammo(false)
	player.reload_timer = 0.0
	player.mag = 1
	player.reserve = 0
	player.start_reload()
	var finite_ok := player.reload_timer <= 0.0
	player.select_loadout_weapon("ar_m4a1")
	player.set_infinite_ammo(true)
	player.mag = int(player.weapon["mag_size"])
	player.reserve = int(player.weapon["reserve_ammo"])
	player.reload_timer = 0.0
	# Changement d'arme manette Y (suivante) / LB (précédente)
	await _tap_pad_button(JOY_BUTTON_Y)
	await get_tree().physics_frame
	var rb_ok := str(player.weapon.get("id", "")) == "usp" and player.active_slot == "secondary"
	await _tap_pad_button(JOY_BUTTON_LEFT_SHOULDER)
	await get_tree().physics_frame
	var lb_ok := str(player.weapon.get("id", "")) == "ar_m4a1" and player.active_slot == "primary"
	print("[SMOKE] Boutique : ouverte=%s g18auto=%s mp5=%s awp=%s secondaire=%s principal=%s infini=%s fini=%s fermée=%s R1=%s L1=%s" % [
		str(shop_opened), str(g18_ok), str(mp5_ok), str(awp_ok), str(sec_ok), str(pri_ok),
		str(inf_ok), str(finite_ok), str(shop_closed), str(rb_ok), str(lb_ok)])
	if not (shop_opened and g18_ok and mp5_ok and awp_ok and sec_ok and pri_ok and inf_ok and finite_ok and shop_closed and rb_ok and lb_ok):
		fails.append("boutique/loadout/munitions infinies/changement manette R1-L1 incorrects")

	# Silencieux : un son dédié par famille (assaut / PM / sniper / pistolet / pompe)
	_on_shop_silencer_toggled(true)
	var sil_rifle := player.silencer and player.shoot_sfx.stream != null \
		and player._shot_stream_path().ends_with("assault_silenced.ogg")
	player.select_loadout_weapon("mp5")
	var sil_smg := player.shoot_sfx.stream != null and player._shot_stream_path().ends_with("smg_silenced.ogg")
	player.select_loadout_weapon("awp")
	var sil_sniper := player.shoot_sfx.stream != null and player._shot_stream_path().ends_with("sniper_silenced.ogg")
	player.select_loadout_weapon("usp")
	var sil_pistol := player.shoot_sfx.stream != null and player._shot_stream_path().ends_with("pistol_silenced.ogg")
	player.select_loadout_weapon("shotgun")
	var sil_shotgun := player.shoot_sfx.stream != null and player._shot_stream_path().ends_with("shotgun_silenced.ogg")
	_on_shop_silencer_toggled(false)
	player.select_loadout_weapon("usp")
	player.select_loadout_weapon("ar_m4a1")
	var sil_off := not player.silencer and not player._silenced_active() \
		and player.shoot_sfx.stream != null and player._shot_stream_path().ends_with("m4a1_shot.ogg")
	var sil_ok := sil_rifle and sil_smg and sil_sniper and sil_pistol and sil_shotgun and sil_off
	print("[SMOKE] Silencieux : assaut=%s pm=%s sniper=%s pistolet=%s pompe=%s retourNormal=%s" % [
		str(sil_rifle), str(sil_smg), str(sil_sniper), str(sil_pistol), str(sil_shotgun), str(sil_off)])
	if not sil_ok:
		fails.append("sons avec silencieux incorrects")

	# 5) Porte automatique : ouverture à proximité
	if builder.doors.size() > 0:
		var d0: Dictionary = builder.doors[0]
		var open_before: float = float(d0["open"])
		builder.update_doors(Vector3(float(d0["cx"]), 0.0, float(d0["cz"])), 0.6)
		var open_after: float = float(d0["open"])
		print("[SMOKE] Porte 0 : ouverture %.2f -> %.2f (son=%s)" % [
			open_before, open_after, str(door_sfx.stream != null)])
		if open_after < 0.99:
			fails.append("porte non ouverte (%.2f)" % open_after)
		if door_sfx.stream == null:
			fails.append("son de porte manquant")
		builder.update_doors(Vector3(999.0, 0.0, 999.0), 0.6)
		builder.update_doors(Vector3(999.0, 0.0, 999.0), 0.6)
		if float(d0["open"]) > 0.05:
			fails.append("porte non refermée (%.2f)" % float(d0["open"]))

	# 6) Saut
	var y_before := player.global_position.y
	Input.action_press("jump")
	for i in range(4):
		await get_tree().physics_frame
	Input.action_release("jump")
	var max_y := y_before
	for i in range(40):
		await get_tree().physics_frame
		max_y = maxf(max_y, player.global_position.y)
	print("[SMOKE] Saut : hauteur max %.2f m" % (max_y - y_before))
	if max_y - y_before < 0.7:
		fails.append("saut trop faible : %.2f m" % (max_y - y_before))
	# Sons dédiés : saut (player_jump.ogg) + glissade (Fast_tactical_slide.ogg)
	player._slide_cooldown = 0.0
	player._start_slide()
	var slide_sound_ok := player.slide_sfx.stream != null
	var slide_playing := player.slide_sfx.playing
	player._slide_timer = 0.0
	player._slide_vx = 0.0
	player._slide_vz = 0.0
	player._slide_cooldown = 0.0
	player.velocity = Vector3.ZERO
	print("[SMOKE] Sons : saut=%s (joué=%s) glissade=%s (joué=%s)" % [
		str(player.jump_sfx.stream != null), str(player.jump_sfx.playing),
		str(slide_sound_ok), str(slide_playing)])
	if player.jump_sfx.stream == null:
		fails.append("son de saut manquant")
	if not slide_sound_ok:
		fails.append("son de glissade manquant")

	# 7) Manette : A = saut (événement bouton réel simulé)
	for i in range(120):
		if player.is_on_floor():
			break
		await get_tree().physics_frame
	var pad_y := player.global_position.y
	_send_pad_button(JOY_BUTTON_A, true)
	for i in range(2):
		await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_A, false)
	var pad_max_y := pad_y
	for i in range(40):
		await get_tree().physics_frame
		pad_max_y = maxf(pad_max_y, player.global_position.y)
	print("[SMOKE] Manette A (saut) : hauteur max %.2f m" % (pad_max_y - pad_y))
	if pad_max_y - pad_y < 0.7:
		fails.append("saut manette (A) trop faible : %.2f m" % (pad_max_y - pad_y))

	# 8) Manette : RT = tir, Croix bas = rechargement
	var pad_mag0 := player.mag
	_send_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i in range(12):
		await get_tree().physics_frame
	_send_pad_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await get_tree().physics_frame
	print("[SMOKE] Manette RT (tir) : munitions %d -> %d" % [pad_mag0, player.mag])
	if player.mag >= pad_mag0:
		fails.append("tir manette (RT) sans effet (mag=%d)" % player.mag)
	_send_pad_button(JOY_BUTTON_DPAD_DOWN, true)
	for i in range(2):
		await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_DPAD_DOWN, false)
	await get_tree().physics_frame
	var pad_reload := player.reload_timer > 0.0
	print("[SMOKE] Manette Croix bas (rechargement) : déclenché=%s" % str(pad_reload))
	if not pad_reload:
		fails.append("rechargement manette (Croix bas) non déclenché")
	# X hors comptoir/coffre = recharger (X près d'un comptoir = interaction)
	player.reload_timer = 0.0
	player.mag = maxi(0, int(player.weapon["mag_size"]) - 1)
	player.reserve = maxi(1, int(player.weapon["reserve_ammo"]))
	_send_pad_button(JOY_BUTTON_X, true)
	for i in range(2):
		await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_X, false)
	await get_tree().physics_frame
	var pad_x_reload := player.reload_timer > 0.0
	print("[SMOKE] Manette X hors boutique (rechargement) : déclenché=%s" % str(pad_x_reload))
	if not pad_x_reload:
		fails.append("rechargement manette (X hors boutique) non déclenché")
	player.reload_timer = 0.0

	# 9) Manette : B = accroupi (bascule)
	for i in range(120):
		if player.is_on_floor():
			break
		await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_B, true)
	await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_B, false)
	await get_tree().physics_frame
	var crouched_pad := player.gp_crouch_toggle
	_send_pad_button(JOY_BUTTON_B, true)
	await get_tree().physics_frame
	_send_pad_button(JOY_BUTTON_B, false)
	await get_tree().physics_frame
	print("[SMOKE] Manette B (accroupi) : bascule %s -> %s" % [str(crouched_pad), str(player.gp_crouch_toggle)])
	if not crouched_pad or player.gp_crouch_toggle:
		fails.append("bascule accroupi manette (B) incorrecte")

	# 10) Manette : menu pause (Start ouvre, croix navigue, A valide, B reprend)
	_send_pad_button(JOY_BUTTON_START, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_START, false)
	for i in range(3):
		await get_tree().process_frame
	var pause_opened := _is_paused
	var focus_resume := get_viewport().gui_get_focus_owner() == _resume_button
	_send_pad_button(JOY_BUTTON_DPAD_DOWN, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_DPAD_DOWN, false)
	for i in range(2):
		await get_tree().process_frame
	var focus_down := get_viewport().gui_get_focus_owner()
	var moved_down := focus_down != null and focus_down != _resume_button and focus_down is Button
	_send_pad_button(JOY_BUTTON_DPAD_UP, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_DPAD_UP, false)
	for i in range(2):
		await get_tree().process_frame
	var back_on_resume := get_viewport().gui_get_focus_owner() == _resume_button
	_send_pad_button(JOY_BUTTON_A, true)
	for i in range(2):
		await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_A, false)
	for i in range(2):
		await get_tree().process_frame
	var resumed_by_a := not _is_paused
	print("[SMOKE] Manette pause : ouvert=%s focus=%s croix=%s retour=%s A=%s" % [
		str(pause_opened), str(focus_resume), str(moved_down), str(back_on_resume), str(resumed_by_a)])
	if not pause_opened or not focus_resume or not moved_down or not back_on_resume or not resumed_by_a:
		fails.append("navigation manette du menu pause incorrecte")

	# B referme aussi la pause (ui_cancel)
	_send_pad_button(JOY_BUTTON_START, true)
	await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_START, false)
	for i in range(3):
		await get_tree().process_frame
	var pause_reopened := _is_paused
	_send_pad_button(JOY_BUTTON_B, true)
	for i in range(2):
		await get_tree().process_frame
	_send_pad_button(JOY_BUTTON_B, false)
	for i in range(2):
		await get_tree().process_frame
	var resumed_by_b := not _is_paused
	print("[SMOKE] Manette pause : réouverture=%s, B reprend=%s" % [str(pause_reopened), str(resumed_by_b)])
	if not pause_reopened or not resumed_by_b:
		fails.append("reprise de la pause manette (B) incorrecte")

	# 10b) Paramètres (pause → PARAMÈTRES) : onglets CONTRÔLES / AFFICHAGE / AUDIO,
	# navigation manette complète (onglets, lignes, boutons), application en direct,
	# persistance après rechargement.
	var saved_all := {}
	for section in UserSettings.SECTIONS:
		saved_all[section] = {}
		for def_v in UserSettings.section_defs(section):
			var sk := str(def_v["key"])
			saved_all[section][sk] = UserSettings.get_setting(section, sk)
	UserSettings.set_control("mouse_sensitivity", 1.0)
	UserSettings.set_control("pad_look_sensitivity", 1.0)
	UserSettings.set_setting("display", "resolution", 0.0)
	UserSettings.set_setting("display", "render_scale_3d", 1.0)
	UserSettings.set_setting("display", "msaa_3d", 1.0)
	UserSettings.set_setting("audio", "music_volume", 1.0)
	UserSettings.set_setting("audio", "mute", 0.0)
	UserSettings.set_setting("general", "language", 0.0)
	UserSettings.apply_language()
	_on_language_changed()
	UserSettings.apply_display()
	UserSettings.apply_audio()
	await _tap_pad_button(JOY_BUTTON_START)
	var pause_for_settings := _is_paused
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var settings_focused := get_viewport().gui_get_focus_owner() == _settings_button
	await _tap_pad_button(JOY_BUTTON_A)
	await get_tree().process_frame
	var settings_open := _is_paused and _settings_open and _settings_panel.visible and not _pause_box.visible
	var first_focus := get_viewport().gui_get_focus_owner() as HSlider
	var sliders_ok := _settings_panel._sliders.size() == UserSettings.CONTROLS.size() \
		and first_focus != null
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var mouse_after := UserSettings.mouse_sensitivity
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var second_focus := get_viewport().gui_get_focus_owner()
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var pad_after := UserSettings.pad_look_sensitivity
	var second_slider_ok: bool = second_focus is HSlider and is_instance_valid(second_focus)
	# Haut ×2 : 2e ligne → 1re ligne → barre d'onglets (onglet actif CONTRÔLES)
	await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	var tab_controls_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["controls"]
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var tab_display_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["display"]
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var display_tab_ok: bool = _settings_panel._active_section == "display" \
		and _settings_panel._sliders.size() == UserSettings.DISPLAY.size() \
		and get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("window_mode")
	# Ligne 2 : résolution (jusqu'au 4K) ; ligne 3 : échelle de rendu 3D
	# (gauche −0.05) ; ligne 4 : MSAA (droite → 4×)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var resolution_row_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("resolution")
	# OptionButton : A ouvre la liste, Bas sélectionne l'option suivante, A valide.
	await _tap_pad_button(JOY_BUTTON_A)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad_button(JOY_BUTTON_A)
	var resolution_after := UserSettings.resolution
	var resolution_applied := resolution_after == 1 and UserSettings.resolution_size() == Vector2i(1366, 768)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var display_row2_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("render_scale_3d")
	# Échelle de rendu 3D : curseur continu (gauche −0.05).
	await _tap_pad_button(JOY_BUTTON_DPAD_LEFT)
	var scale_after := UserSettings.render_scale_3d
	var scale_applied := is_equal_approx(get_viewport().scaling_3d_scale, scale_after)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var display_row3_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("msaa_3d")
	# MSAA : liste déroulante (A, Bas → 4×, A).
	await _tap_pad_button(JOY_BUTTON_A)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad_button(JOY_BUTTON_A)
	var msaa_after := UserSettings.msaa_3d
	var msaa_applied := get_viewport().msaa_3d == msaa_after and msaa_after == 2
	# Remonte jusqu'à la barre d'onglets puis passe sur AUDIO (A)
	var tab_reached := false
	for i in range(12):
		if get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["display"]:
			tab_reached = true
			break
		await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var tab_audio_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["audio"]
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var audio_tab_ok: bool = _settings_panel._active_section == "audio" \
		and _settings_panel._sliders.size() == UserSettings.AUDIO.size() \
		and get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("music_volume")
	# Volume Music (gauche −0.05) puis 5 lignes plus bas : mute (droite → OUI)
	await _tap_pad_button(JOY_BUTTON_DPAD_LEFT)
	var music_after := UserSettings.music_volume
	var music_idx := AudioServer.get_bus_index("Music")
	var music_applied := music_idx >= 0 \
		and absf(AudioServer.get_bus_volume_db(music_idx) - linear_to_db(music_after)) < 0.01
	for i in range(5):
		await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var mute_row_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("mute")
	# Mute est un menu déroulant NON/OUI : A, Bas → OUI, A.
	await _tap_pad_button(JOY_BUTTON_A)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad_button(JOY_BUTTON_A)
	var mute_after := UserSettings.mute
	var mute_applied := mute_after == 1 and AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))
	# Haut ×6 (mute → 1re ligne → onglet actif AUDIO), droite → LANGUE, A ouvre l'onglet
	for i in range(6):
		await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	var audio_tab_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["audio"]
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var general_tab_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["general"]
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var general_tab_ok: bool = _settings_panel._active_section == "general" \
		and _settings_panel._sliders.size() == UserSettings.GENERAL.size() \
		and get_viewport().gui_get_focus_owner() == _settings_panel._sliders.get("language")
	# Dropdown LANGUE : A ouvre la liste, Bas sélectionne FRANÇAIS, A valide
	var lang_opt: OptionButton = _settings_panel._sliders["language"] as OptionButton
	var dropdown_ok: bool = lang_opt != null and lang_opt.item_count == 2 and lang_opt.selected == 0 \
		and lang_opt.get_item_text(0) == "ENGLISH" and lang_opt.get_item_text(1) == "FRANÇAIS"
	await _tap_pad_button(JOY_BUTTON_A)
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	await _tap_pad_button(JOY_BUTTON_A)
	var language_after := UserSettings.language
	var french_live: bool = language_after == 1 and TranslationServer.get_locale() == "fr" \
		and lang_opt.selected == 1 and lang_opt.get_item_text(1) == "FRANÇAIS" \
		and _settings_panel._subtitle.text == "LANGUE — INTERFACE" \
		and _resume_button.text == "REPRENDRE" \
		and hud._kc_title.text == "ENNEMI ÉLIMINÉ"
	# Persistance après rechargement : reset mémoire → load_settings → valeurs + refresh + réapplication
	UserSettings.reset_all()
	UserSettings.apply_language()
	UserSettings.apply_display()
	UserSettings.apply_audio()
	UserSettings.load_settings()
	UserSettings.apply_language()
	_settings_panel.refresh()
	var persisted_ok: bool = absf(UserSettings.mouse_sensitivity - 1.05) < 0.001 \
		and absf(UserSettings.pad_look_sensitivity - 1.10) < 0.001 \
		and absf(UserSettings.render_scale_3d - 0.95) < 0.001 \
		and UserSettings.msaa_3d == 2 \
		and absf(UserSettings.music_volume - 0.95) < 0.001 \
		and UserSettings.mute == 1 \
		and UserSettings.language == 1 and TranslationServer.get_locale() == "fr" \
		and lang_opt != null and lang_opt.selected == 1
	UserSettings.apply_display()
	UserSettings.apply_audio()
	var reapplied_ok: bool = get_viewport().msaa_3d == 2 \
		and is_equal_approx(get_viewport().scaling_3d_scale, 0.95) \
		and AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")) \
		and absf(AudioServer.get_bus_volume_db(music_idx) - linear_to_db(0.95)) < 0.01
	# Dropdown LANGUE : A ouvre la liste, Haut sélectionne ENGLISH, A valide
	await _tap_pad_button(JOY_BUTTON_A)
	await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	await _tap_pad_button(JOY_BUTTON_A)
	var back_en_ok: bool = UserSettings.language == 0 and TranslationServer.get_locale() == "en" \
		and lang_opt.selected == 0 and lang_opt.get_item_text(0) == "ENGLISH" \
		and _settings_panel._subtitle.text == "LANGUAGE — INTERFACE" \
		and _resume_button.text == "RESUME" \
		and hud._kc_title.text == "ENEMY ELIMINATED"
	# Onglet TOUCHES : barre d'onglets → BINDINGS, capture A puis annulation B (panneau conservé)
	await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var tab_keybinds_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["keybinds"]
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var keybinds_tab_ok: bool = _settings_panel._active_section == "keybinds" \
		and _settings_panel._bind_buttons.size() == KeybindSettings.ACTIONS.size() \
		and get_viewport().gui_get_focus_owner() == _settings_panel._bind_buttons.get("move_forward")
	await _tap_pad_button(JOY_BUTTON_A)
	await get_tree().process_frame
	var capture_started: bool = _settings_panel._capturing \
		and _settings_panel._capture_action == "move_forward" \
		and (_settings_panel._bind_buttons["move_forward"] as Button).text == tr("SETTINGS_PRESS_KEY")
	await _tap_pad_button(JOY_BUTTON_B)
	await get_tree().process_frame
	var capture_cancelled: bool = not _settings_panel._capturing and _is_paused \
		and _settings_open and _settings_panel.visible and _settings_panel._status_label.text == ""
	await _tap_pad_button(JOY_BUTTON_DPAD_UP)
	await _tap_pad_button(JOY_BUTTON_DPAD_LEFT)
	var back_general_tab_focus: bool = get_viewport().gui_get_focus_owner() == _settings_panel._tab_buttons["general"]
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	# Bas depuis la dernière ligne → RÉINITIALISER, droite → RETOUR, A ferme le panneau
	await _tap_pad_button(JOY_BUTTON_DPAD_DOWN)
	var reset_focus := get_viewport().gui_get_focus_owner() == _settings_panel._reset_button
	await _tap_pad_button(JOY_BUTTON_DPAD_RIGHT)
	var back_focus := get_viewport().gui_get_focus_owner() == _settings_panel._back_button
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var back_to_pause := _is_paused and not _settings_open and _pause_box.visible \
		and not _settings_panel.visible
	back_to_pause = back_to_pause and get_viewport().gui_get_focus_owner() == _settings_button
	# Rouvre (A sur PARAMÈTRES) puis B referme le panneau (ui_cancel), B reprend
	await _tap_pad_button(JOY_BUTTON_A)
	for i in range(2):
		await get_tree().process_frame
	var reopened_ok := _is_paused and _settings_open and _settings_panel.visible
	await _tap_pad_button(JOY_BUTTON_B)
	await get_tree().process_frame
	var closed_by_b := _is_paused and not _settings_open and _pause_box.visible \
		and not _settings_panel.visible
	await _tap_pad_button(JOY_BUTTON_B)
	var resumed_after_settings := not _is_paused
	# Restaure les réglages réels de l'utilisateur
	for section in UserSettings.SECTIONS:
		for k in saved_all[section]:
			UserSettings.set_setting(section, str(k), float(saved_all[section][k]))
	UserSettings.apply_language()
	UserSettings.apply_display()
	UserSettings.apply_audio()
	UserSettings.save_settings()
	var settings_ok: bool = pause_for_settings and settings_focused and settings_open and sliders_ok \
		and second_slider_ok and absf(mouse_after - 1.05) < 0.001 \
		and absf(pad_after - 1.10) < 0.001 \
		and tab_controls_focus and tab_display_focus and display_tab_ok \
		and resolution_row_focus and resolution_applied \
		and display_row2_focus \
		and absf(scale_after - 0.95) < 0.001 and scale_applied \
		and display_row3_focus and msaa_applied \
		and tab_reached and tab_audio_focus and audio_tab_ok \
		and absf(music_after - 0.95) < 0.001 and music_applied \
		and mute_row_focus and mute_applied \
		and audio_tab_focus and general_tab_focus and general_tab_ok \
		and dropdown_ok and french_live and back_en_ok \
		and tab_keybinds_focus and keybinds_tab_ok and capture_started and capture_cancelled \
		and back_general_tab_focus \
		and persisted_ok and reapplied_ok \
		and reset_focus and back_focus and back_to_pause \
		and reopened_ok and closed_by_b and resumed_after_settings
	print("[SMOKE] Paramètres : pause=%s focus=%s ouvert=%s curseurs=%s souris→%.2f manette→%.2f onglets=%s/%s affichage=%s (3D→%.2f msaa→%d) audio=%s (music→%.2f mute=%d) langue(dropdown/onglet/focus/FR/EN)=%s/%s/%s/%s/%s/%s touches=%s/%s/%s/%s/%s persistance=%s réappli=%s boutons=%s/%s retour=%s B=%s reprise=%s" % [
		str(pause_for_settings), str(settings_focused), str(settings_open), str(sliders_ok),
		mouse_after, pad_after, str(tab_controls_focus), str(tab_display_focus), str(display_tab_ok),
		scale_after, msaa_after, str(audio_tab_ok), music_after, mute_after,
		str(dropdown_ok), str(audio_tab_focus), str(general_tab_focus), str(general_tab_ok), str(french_live), str(back_en_ok),
		str(tab_keybinds_focus), str(keybinds_tab_ok), str(capture_started), str(capture_cancelled), str(back_general_tab_focus),
		str(persisted_ok), str(reapplied_ok), str(reset_focus), str(back_focus),
		str(back_to_pause), str(closed_by_b), str(resumed_after_settings)])
	if not settings_ok:
		fails.append("paramètres (onglets/navigation manette/application/persistance/langue) incorrects")

	# 11) Échelle de l'arène : montée automatique + bascule sur le toit
	var ladder_ok := false
	if builder.ladders.size() >= 4:
		var l0: Dictionary = builder.ladders[0]
		var saved_pos := player.global_position
		var saved_yaw := player.yaw
		player.global_position = Vector3(float(l0["x"]), 0.05, float(l0["z"]))
		player.velocity = Vector3.ZERO
		player.yaw = atan2(-float(l0["in_x"]), -float(l0["in_z"]))
		player.pitch = 0.0
		player.mantle_timer = 0.0
		player.climb_ladder_id = -1
		player._slide_timer = 0.0
		Input.action_press("move_forward")
		var ladder_max_y := 0.0
		var saw_ladder := false
		for i in range(280):
			await get_tree().physics_frame
			ladder_max_y = maxf(ladder_max_y, player.global_position.y)
			if player.climb_ladder_id >= 0:
				saw_ladder = true
			if saw_ladder and player.climb_ladder_id < 0 and player.mantle_timer <= 0.0 \
					and player.global_position.y > float(l0["roof_y"]) - 0.3:
				break
		Input.action_release("move_forward")
		for i in range(10):
			await get_tree().physics_frame
		ladder_ok = saw_ladder and player.is_on_floor() \
			and player.global_position.y >= float(l0["roof_y"]) - 0.15 \
			and player.global_position.y <= float(l0["roof_y"]) + 0.4 \
			and ladder_max_y > float(l0["roof_y"]) - 0.1
		print("[SMOKE] Échelle : accroche=%s montée jusqu'à y=%.2f (toit %.2f)" % [
			str(saw_ladder), ladder_max_y, float(l0["roof_y"])])
		player.global_position = saved_pos
		player.velocity = Vector3.ZERO
		player.yaw = saved_yaw
		player.climb_ladder_id = -1
		player.mantle_timer = 0.0
		player.ladder_cooldown = 0.0
		player.ladder_climb_dir = 0
	if builder.ladders.size() < 4 or not ladder_ok:
		fails.append("échelle de l'arène : montée non validée")

	# 6) Coffre à loot (storage-chest.glb) : interaction F/Y + son + couvercle animé
	var chest_ok := false
	if builder.loot_chests.size() > 0:
		var chest0: LootChest = builder.loot_chests[0]
		_interact_chest(chest0)
		var open_ok := chest0.is_open() and chest_sfx.stream != null
		for i in range(45):
			await get_tree().physics_frame
		var lid_ok := false
		if chest0.lids.size() > 0 and is_instance_valid(chest0.lids[0]):
			lid_ok = absf((chest0.lids[0] as Node3D).rotation.x) > 0.5 or \
				(chest0.lids[0] as Node3D).transform != Transform3D.IDENTITY
		_interact_chest(chest0)
		for i in range(45):
			await get_tree().physics_frame
		chest_ok = open_ok and lid_ok and not chest0.is_open()
	print("[SMOKE] Coffre loot : coffres=%d interaction=%s son=%s couvercle=%s" % [
		builder.loot_chests.size(), str(chest_ok), str(chest_sfx.stream != null), str(builder.loot_chests.size() > 0)])
	if not chest_ok:
		fails.append("coffre à loot : interaction / son / animation du couvercle incorrects")

	# 12) Grenade HE : lancer, physique, explosion, effet sur cible
	var grenade_ok := false
	var g_thrown := false
	var g_exploded := false
	var g_target := false
	_lethal_id = "he"
	_tactical_id = "flash"
	if player != null:
		player.lethal_id = _lethal_id
		player.tactical_id = _tactical_id
	_sync_equipment_hud()
	if builder.targets.size() > 1:
		_throw_grenade()
		g_thrown = _grenades.size() == 1 and _grenades[0].get("body") != null
		if g_thrown:
			_grenades[0]["fuse"] = 0.02
			for i in range(10):
				await get_tree().physics_frame
		g_exploded = _grenades.is_empty() and _grenade_explosion_count >= 1
		var gt: Dictionary = builder.targets[1]
		var gtc: Vector3 = gt["center"]
		_explode_grenade(gtc, 5.5, "he")
		for i in range(4):
			await get_tree().physics_frame
		g_target = bool(gt.get("down", false))
		grenade_ok = g_thrown and g_exploded and g_target
	print("[SMOKE] Grenade : lancer=%s explosion=%s cible=%s (explosions=%d)" % [
		str(g_thrown), str(g_exploded), str(g_target), _grenade_explosion_count])
	if not grenade_ok:
		fails.append("grenade HE : lancer/explosion/effet sur cible incorrects")

	# 13) Explosifs RAR : 12 modeles + grenade tactique flash + pose C4
	var models_ok := 0
	for eid_v in ExplosivesData.all_ids():
		var eid := str(eid_v)
		if ExplosivesData.def(eid).is_empty() or not ResourceLoader.exists(ExplosivesData.model_path(eid)):
			continue
		var em := _make_equipment_mesh(eid)
		if em == null:
			continue
		em.free()
		models_ok += 1
	var tac_count_before := _grenade_detonation_count
	var tac_ok := false
	_on_shop_tactical_selected("flash")
	_use_tactical()
	var tac_thrown := _grenades.size() == 1 and str(_grenades[0].get("id", "")) == "flash"
	if tac_thrown:
		_grenades[0]["fuse"] = 0.02
		for i in range(10):
			await get_tree().physics_frame
	tac_ok = tac_thrown and _grenades.is_empty() and _grenade_detonation_count > tac_count_before
	var place_ok := false
	_on_shop_lethal_selected("c4")
	_grenade_cooldown = 0.0
	_throw_grenade()
	if _placed.size() == 1 and str(_placed[0].get("id", "")) == "c4":
		_placed[0]["fuse"] = 0.02
		for i in range(10):
			await get_tree().physics_frame
		place_ok = _placed.is_empty()
	print("[SMOKE] Explosifs : modeles=%d/%d tactique=%s pose=%s (detonations=%d)" % [
		models_ok, ExplosivesData.all_ids().size(), str(tac_ok), str(place_ok), _grenade_detonation_count])
	if models_ok != ExplosivesData.all_ids().size() or not tac_ok or not place_ok:
		fails.append("explosifs RAR : modeles/tactique/pose incorrects")

	# 14) Shotgun : rechargement cartouche par cartouche + un son par cartouche
	var shell_ok := false
	player.select_loadout_weapon("shotgun")
	player.set_infinite_ammo(true)
	player.reload_timer = 0.0
	player.mag = 0
	player.reserve = 0
	player.start_reload()
	var shell_started := player.reload_timer > 0.0 and player.reload_shells_inserted == 1 \
		and player.reload_sfx.stream != null \
		and player.reload_sfx.stream.resource_path.ends_with("pump_shotgun_reload.ogg")
	for i in range(38):
		await get_tree().physics_frame
	var shell_mid := player.reload_shells_inserted >= 2 and player.mag == player.reload_shells_inserted \
		and player.reload_timer > 0.0
	for i in range(180):
		await get_tree().physics_frame
	shell_ok = shell_started and shell_mid and player.reload_timer <= 0.0 \
		and player.mag == int(player.weapon["mag_size"])
	print("[SMOKE] Shotgun : rechargement par cartouches=%s (inserees=%d, mag=%d/%d)" % [
		str(shell_ok), player.reload_shells_inserted, player.mag, int(player.weapon["mag_size"])])
	if not shell_ok:
		fails.append("shotgun : rechargement cartouche par cartouche / son par cartouche incorrects")

	# 14b) Fusil à bascule (canon scié juxtaposé) : son shotgun_pump une seule fois
	player.select_loadout_weapon("sg_sawedoff")
	player.set_infinite_ammo(true)
	player.reload_timer = 0.0
	player.mag = 0
	player.reserve = 0
	player.start_reload()
	var break_started := player.reload_timer > 0.0 and player.reload_shells_inserted == 0 \
		and str(player.weapon.get("reload_mode", "")) == "break" \
		and player.reload_sfx.stream != null \
		and player.reload_sfx.stream.resource_path.ends_with("shotgun_pump.ogg")
	for i in range(30):
		await get_tree().physics_frame
	var break_mid := player.reload_shells_inserted == 0 and player.reload_timer > 0.0 \
		and player.mag == 0
	for i in range(180):
		await get_tree().physics_frame
	var break_ok := break_started and break_mid and player.reload_timer <= 0.0 \
		and player.mag == int(player.weapon["mag_size"])
	print("[SMOKE] Fusil bascule : son unique=%s (mag=%d/%d, inserees=%d)" % [
		str(break_ok), player.mag, int(player.weapon["mag_size"]), player.reload_shells_inserted])
	if not break_ok:
		fails.append("fusil à bascule : rechargement shotgun_pump une seule fois incorrect")

	if fails.is_empty():
		print("[SMOKE] OK")
		await _finish_smoke(0)
	else:
		for f in fails:
			printerr("[SMOKE] ÉCHEC : ", f)
		await _finish_smoke(1)
