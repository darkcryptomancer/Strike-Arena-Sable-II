extends Control
## Lobby / menu principal Godot — équivalent de #main-menu (refonte Warzone) du web :
## barre supérieure (marque, onglets LOBBY/ARMES/OPÉRATEURS/PERSONNALISER/PASSE/
## ÉVÉNEMENT/BOUTIQUE + PROFIL/RÉGLAGES, portefeuille, joueur/niveau/XP),
## onglet LOBBY (bandeau de rotation de carte, DAILY, quête du champion, carte,
## loadout actif, opérations, carte ENTRAÎNEMENT avec vignette cliquable → page
## de chargement de l'arène, vignettes des 4 cartes à venir, cartes d'équipe),
## sous-menus (PROFIL fonctionnel via ProfileStore, RÉGLAGES = SettingsPanel,
## autres = panneaux « bientôt »). Les cartes ne sont pas encore jouables ;
## seul le terrain d'entraînement se lance.

const BG_PATH := "res://assets/images/lobby_background.webp"
const COVER_PATH := "res://assets/images/cover.webp"
const TRAINING_THUMB_PATH := "res://assets/images/duskdrop_training_ground_background.webp"
const LOADING_SCENE := "res://scenes/loading.tscn"
const ROTATION_PERIOD := 300.0
const MAP_ORDER := ["sable", "alpes", "metropole", "atoll"]
const MAP_INFO := {
	"sable": {
		"name": "MAP_SABLE", "desc": "MAP_SABLE_DESC",
		"thumb": "res://assets/images/thumb_map_sable_2.webp",
	},
	"alpes": {
		"name": "MAP_ALPS", "desc": "MAP_ALPS_DESC",
		"thumb": "res://assets/images/thumb_map_alpes.webp",
	},
	"metropole": {
		"name": "MAP_METROPOLIS", "desc": "MAP_METROPOLIS_DESC",
		"thumb": "res://assets/images/thumb_map_metropole.webp",
	},
	"atoll": {
		"name": "MAP_ATOLL", "desc": "MAP_ATOLL_DESC",
		"thumb": "res://assets/images/thumb_map_atol.webp",
	},
}
const NAV_TABS := [
	{"id": "play", "label": "NAV_LOBBY"},
	{"id": "loadout", "label": "NAV_WEAPONS"},
	{"id": "operators", "label": "NAV_OPERATORS"},
	{"id": "customize", "label": "NAV_CUSTOMIZE"},
	{"id": "pass", "label": "NAV_PASS"},
	{"id": "challenges", "label": "NAV_EVENT"},
	{"id": "shop", "label": "NAV_STORE"},
	{"id": "profile", "label": "NAV_PROFILE"},
	{"id": "settings", "label": "NAV_SETTINGS"},
]
const SUB_INFO := {
	"loadout": {"title": "LOBBY_SUB_WEAPONS_TITLE", "desc": "LOBBY_SUB_WEAPONS_DESC"},
	"operators": {"title": "LOBBY_SUB_OPERATORS_TITLE", "desc": "LOBBY_SUB_OPERATORS_DESC"},
	"customize": {"title": "LOBBY_SUB_CUSTOMIZE_TITLE", "desc": "LOBBY_SUB_CUSTOMIZE_DESC"},
	"pass": {"title": "LOBBY_SUB_PASS_TITLE", "desc": "LOBBY_SUB_PASS_DESC"},
	"challenges": {"title": "LOBBY_SUB_EVENT_TITLE", "desc": "LOBBY_SUB_EVENT_DESC"},
	"shop": {"title": "LOBBY_SUB_STORE_TITLE", "desc": "LOBBY_SUB_STORE_DESC"},
	"profile": {"title": "LOBBY_SUB_PROFILE_TITLE", "desc": "LOBBY_SUB_PROFILE_DESC"},
}

const COL_TEXT := Color("#eef3f8")
const COL_MUTED := Color("#98a6b5")
const COL_ACCENT := Color("#ff8a2a")
const COL_ACCENT_LIGHT := Color("#ffbd80")
const COL_ACCENT_SOFT := Color("#ffd0a1")
const COL_GLASS := Color(14.0 / 255.0, 10.0 / 255.0, 7.0 / 255.0, 0.84)
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.14)
const COL_NAV_IDLE := Color("#9fb0c1")

var _font_regular: Font
var _font_semi: Font
var _font_bold: Font
var _font_black: Font

var _nav_buttons: Dictionary = {}
var _maps_selected := "sable"
var _selected_team := "br"
var _active_tab := "play"
var _starting := false
var _rotation_left := ROTATION_PERIOD
var _i18n: Array = []

var _top_row: HBoxContainer
var _credits_label: Label
var _player_name_label: Label
var _level_label: Label
var _avatar_label: Label
var _xp_bar: ProgressBar
var _play_root: VBoxContainer
var _sub_root: MarginContainer
var _settings_host: CenterContainer
var _settings_panel: SettingsPanel
var _sub_kicker: Label
var _sub_title: Label
var _sub_content: VBoxContainer
var _sub_scroll: ScrollContainer
var _sub_back: Button
var _training_button: Button
var _sable_button: Button
var _map_thumb_buttons: Dictionary = {}
var _team_buttons: Dictionary = {}
var _rotation_count_label: Label
var _rotation_map_label: Label
var _map_card_name: Label
var _map_card_desc: Label
var _map_dots: Array = []
var _daily_list: VBoxContainer
var _quest_fill: ColorRect
var _quest_bar_bg: Control
var _gp_badge_label: Label
var _sub_status_label: Label
var _music: AudioStreamPlayer
var _profile_button: Button
var _profile_menu_layer: Control
var _profile_menu_panel: PanelContainer
var _profile_menu_list: VBoxContainer
var _profile_menu_dynamic: VBoxContainer
var _profile_menu_name: Label
var _profile_menu_status: Label
var _profile_menu_buttons: Array = []
var _profile_menu_open := false
var _quit_game_button: Button
# --- Onglet ARMES / loadout ------------------------------------------------
var _loadout_chip_labels: Dictionary = {}
var _loadout_slot_buttons: Array = []
var _loadout_card_buttons: Dictionary = {}
var _loadout_option_buttons: Dictionary = {}
var _loadout_option_list: Array = []
var _loadout_edit_slot := ""
var _loadout_active_index := 0
## Fiche arme (page dédiée) : arme affichée et rôle d'origine.
var _loadout_view_weapon := ""
var _loadout_view_slot := ""
var _loadout_view_tab := "attachments"
var _loadout_card_change_buttons: Dictionary = {}
var _loadout_view_back_btn: Button
var _loadout_view_change_btn: Button
var _loadout_editor_first_ctrl: Control
var _loadout_picker_default_focus: Control
var _loadout_picker_close_btn: Button
var _loadout_view_tab_buttons: Dictionary = {}
## Aperçu 3D (SubViewport) de l'arme dans la fiche.
var _preview_viewport: SubViewport
var _preview_root: Node3D
var _preview_camera: Camera3D
var _preview_yaw := PI
var _preview_pitch := 0.0
var _preview_zoom := 1.0
var _preview_base_dist := 0.65
var _preview_dragging := false
## Mode d'entrée : à la souris, aucun focus ne reste « collé » sur un bouton ;
## au clavier/manette, le focus est visible et la navigation ui_* reprend la main.
var _mouse_mode := false
var _pending_mouse_release := false
## Gâchette LT (-1) / RT (+1) actuellement enfoncée pour changer d'onglet (anti-répétition).
var _tab_trigger_dir := 0
# --- Lobby (onglet LOBBY) : opérateur 3D, modes, niveau ----------------------
var _lobby_op_pivot: Node3D
var _lobby_op_time := 0.0
var _lobby_op_viewport: SubViewport
var _lobby_op_skeleton: Skeleton3D
var _lobby_op_anim: AnimationPlayer
var _lobby_op_weapon_nodes: Array = []
var _lobby_op_scene_root: Node3D
var _lobby_op_locker_root: Node3D
var _lobby_spot_light: SpotLight3D
var _lobby_warm_light: OmniLight3D
var _lobby_cool_light: DirectionalLight3D
var _mode_buttons: Dictionary = {}
var _selected_mode := "br"
var _mode_desc_label: Label
var _level_buttons: Dictionary = {}
const LOBBY_MODES := [
	["br", "LOBBY_MODE_BR", "LOBBY_MODE_BR_DESC"],
	["duo", "LOBBY_MODE_DUO", "LOBBY_MODE_DUO_DESC"],
	["dm", "LOBBY_MODE_DM", "LOBBY_MODE_DM_DESC"],
	["ctf", "LOBBY_MODE_CTF", "LOBBY_MODE_CTF_DESC"],
	["tac", "LOBBY_MODE_TAC", "LOBBY_MODE_TAC_DESC"],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	UserSettings.ensure_loaded()
	GameSettings.register_inputs()
	KeybindSettings.apply_all()
	UserSettings.apply_language()
	ProfileStore.ensure_loaded()
	_make_fonts()
	_build_background()
	_build_music()
	_build_main_vbox()
	_build_topbar()
	_build_body()
	_build_profile_menu()
	_show_tab("play", false)
	_refresh_player_info()
	_update_rotation_texts()
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if _training_button != null:
		_training_button.grab_focus.call_deferred()
	set_process(true)
	process_priority = 10
	# Referme l'écran de chargement (splash → lobby) une fois le menu prêt.
	ScreenFade.hide_loading()


func _exit_tree() -> void:
	if _music != null:
		_music.stop()
		_music.stream = null


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if not mb.pressed:
			# Libération du focus APRÈS le clic (au relâchement) pour ne jamais
			# annuler l'activation du bouton cliqué.
			if _mouse_mode:
				_pending_mouse_release = true
				_release_focus_for_mouse.call_deferred()
			return
		var was_mouse := _mouse_mode
		_mouse_mode = true
		if not was_mouse:
			_style_nav_buttons()
	elif event is InputEventMouseMotion:
		if not _mouse_mode:
			_mouse_mode = true
			_style_nav_buttons()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		_enter_pad_mode()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		_enter_pad_mode()
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		# LT / RT : changement d'onglet du menu (gâchettes analogiques gauche / droite).
		# Seuil bas (0.2) car selon la manette/pilote la gâchette gauche ne monte pas
		# forcément à 1.0 (plage -1..1 ou 0..1) ; hystérésis pour éviter les répétitions.
		if jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT:
			var dir := 1 if jm.axis == JOY_AXIS_TRIGGER_RIGHT else -1
			if jm.axis_value >= 0.2:
				if _tab_trigger_dir == 0:
					_tab_trigger_dir = dir
					# Panneau Paramètres ouvert : LT/RT changent les onglets INTERNES du
					# panneau (gérés par SettingsPanel._input), pas les onglets du lobby.
					if _settings_host != null and _settings_host.visible:
						return
					var capturing_bind: bool = _settings_panel != null and _settings_panel._capturing
					if not capturing_bind:
						_enter_pad_mode()
						_cycle_tab(dir)
						get_viewport().set_input_as_handled()
			elif _tab_trigger_dir == dir or jm.axis_value < 0.1:
				_tab_trigger_dir = 0
			return
		if absf(jm.axis_value) >= 0.5:
			_enter_pad_mode()


func _enter_pad_mode() -> void:
	if _mouse_mode:
		_mouse_mode = false
		_pending_mouse_release = false
		_style_nav_buttons()
	if get_viewport().gui_get_focus_owner() == null:
		var target := _default_focus_for_tab()
		if target != null and target.is_visible_in_tree():
			target.grab_focus()


## Retour arrière : bouton B de la manette Xbox (action ui_cancel, aussi liée à
## Échap clavier) — ferme les Paramètres ou revient d'un sous-menu au lobby.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	if not event.is_action_pressed("ui_cancel"):
		return
	if _profile_menu_open:
		_close_profile_menu()
		get_viewport().set_input_as_handled()
		return
	if _settings_host != null and _settings_host.visible:
		if _settings_panel != null:
			_settings_panel._on_back_pressed()
			get_viewport().set_input_as_handled()
	elif _active_tab == "loadout" and _loadout_edit_slot != "":
		# B referme d'abord le sélecteur d'emplacement avant de quitter l'onglet.
		var prev_slot := _loadout_edit_slot
		_loadout_edit_slot = ""
		_build_sub_tab("loadout")
		if not _mouse_mode:
			_grab_loadout_focus.call_deferred("card", prev_slot)
		get_viewport().set_input_as_handled()
	elif _active_tab == "loadout" and _loadout_view_weapon != "":
		# Puis referme la fiche arme (retour à la page loadout).
		_on_loadout_view_back()
		get_viewport().set_input_as_handled()
	elif _active_tab != "play":
		_on_sub_back()
		get_viewport().set_input_as_handled()


func _default_focus_for_tab() -> Control:
	if _nav_buttons.has(_active_tab):
		var nav_btn := _nav_buttons[_active_tab] as Button
		if nav_btn != null and nav_btn.is_visible_in_tree():
			return nav_btn
	if _active_tab == "settings" and _settings_host.visible:
		var s := _settings_panel._first_slider as Control
		if s != null and s.is_visible_in_tree():
			return s
		return _settings_panel._back_button as Control
	if _active_tab == "loadout":
		return _loadout_default_focus_control()
	if _active_tab != "play":
		return _sub_back as Control
	return _training_button as Control


func _release_focus_for_mouse() -> void:
	if not _pending_mouse_release:
		return
	_pending_mouse_release = false
	# Ne pas interférer avec les contrôles du panneau Paramètres (popup dropdown…).
	if _settings_host != null and _settings_host.visible:
		return
	if not _mouse_mode:
		return
	if get_viewport().gui_get_focus_owner() != null:
		get_viewport().gui_release_focus()


func _build_music() -> void:
	_music = AudioStreamPlayer.new()
	_music.name = "MenuMusic"
	_music.stream = GameData.load_audio("menu_theme")
	GameData.apply_bus(_music, "Music")
	_music.volume_db = -8.0
	add_child(_music)
	if _music.stream != null:
		_music.play()


## Aperçu 3D de l'opérateur dans le lobby (façon web : modèle soldat + disque orange).
func _build_lobby_operator_preview() -> TextureRect:
	var view := TextureRect.new()
	view.name = "OperatorPreview"
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.custom_minimum_size = Vector2(560.0, 420.0)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.name = "OperatorViewport"
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.size = Vector2i(1120, 840)
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(vp)
	view.texture = vp.get_texture()
	_lobby_op_viewport = vp
	view.resized.connect(_on_lobby_operator_resized.bind(view, vp))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#ffeedd")
	env.ambient_light_energy = 0.95
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32.0, 28.0, 0.0)
	key.light_energy = 2.2
	key.light_color = Color("#ffffff")
	key.shadow_enabled = false
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12.0, -150.0, 0.0)
	rim.light_energy = 1.25
	rim.light_color = COL_ACCENT
	rim.shadow_enabled = false
	vp.add_child(rim)
	var rim2 := DirectionalLight3D.new()
	rim2.rotation_degrees = Vector3(-22.0, 140.0, 0.0)
	rim2.light_energy = 0.65
	rim2.light_color = Color("#ffc48a")
	rim2.shadow_enabled = false
	vp.add_child(rim2)
	# Projecteur théâtral au-dessus de la scène (personnage + table)
	var spot := SpotLight3D.new()
	spot.name = "OperatorSpot"
	spot.position = Vector3(0.25, 3.0, 3.1)
	spot.rotation_degrees = Vector3(-46.0, 0.0, 0.0)
	spot.light_color = Color("#fff0dc")
	spot.light_energy = 3.1
	spot.spot_range = 9.5
	spot.spot_angle = 36.0
	spot.spot_attenuation = 1.1
	spot.shadow_enabled = false
	vp.add_child(spot)
	_lobby_spot_light = spot
	# Contre-jour froid bleuté pour détacher les silhouettes
	var cool := DirectionalLight3D.new()
	cool.name = "OperatorCoolRim"
	cool.rotation_degrees = Vector3(-18.0, -122.0, 0.0)
	cool.light_color = Color("#6fa6e8")
	cool.light_energy = 0.8
	cool.shadow_enabled = false
	vp.add_child(cool)
	_lobby_cool_light = cool
	# Rebond chaud orangé près du sol
	var warm := OmniLight3D.new()
	warm.name = "OperatorWarmBounce"
	warm.position = Vector3(-0.35, -0.55, 0.7)
	warm.light_color = Color("#ff8a2a")
	warm.light_energy = 0.95
	warm.omni_range = 2.6
	warm.omni_attenuation = 1.5
	warm.shadow_enabled = false
	vp.add_child(warm)
	_lobby_warm_light = warm
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.05
	cam.far = 30.0
	cam.position = Vector3(0.0, 1.05, 5.0)
	cam.rotation = Vector3(-atan2(1.17, 5.0), 0.0, 0.0)
	vp.add_child(cam)
	var scene_root := Node3D.new()
	scene_root.name = "OperatorSceneRoot"
	vp.add_child(scene_root)
	_lobby_op_scene_root = scene_root
	var pivot := Node3D.new()
	pivot.name = "OperatorPivot"
	pivot.position = Vector3(-0.55, 0.0, 0.0)
	scene_root.add_child(pivot)
	_lobby_op_pivot = pivot
	# Disque orange au sol (comme le lobby web)
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.85
	disc_mesh.bottom_radius = 0.85
	disc_mesh.height = 0.02
	disc_mesh.radial_segments = 48
	var disc_mat := StandardMaterial3D.new()
	disc_mat.albedo_color = Color(1.0, 0.54, 0.16, 0.22)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mesh.material = disc_mat
	var disc := MeshInstance3D.new()
	disc.name = "OperatorDisc"
	disc.mesh = disc_mesh
	disc.position = Vector3(-0.55, -1.06, 0.0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.add_child(disc)
	# Halo doux au sol autour du personnage et de la table
	var halo_mesh := CylinderMesh.new()
	halo_mesh.top_radius = 1.45
	halo_mesh.bottom_radius = 1.45
	halo_mesh.height = 0.01
	halo_mesh.radial_segments = 48
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(1.0, 0.54, 0.16, 0.07)
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mesh.material = halo_mat
	var halo := MeshInstance3D.new()
	halo.name = "OperatorHalo"
	halo.mesh = halo_mesh
	halo.position = Vector3(0.0, -1.07, -0.18)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scene_root.add_child(halo)
	# Poussières lumineuses en suspension
	scene_root.add_child(_build_lobby_dust())
	# Modèle opérateur : Vinish Casual Man (squelette 65 os, tenue de base)
	var model_path := "res://assets/models/vinish/premium-heroes-and-creatures/man-casual.glb"
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var op := packed.instantiate() as Node3D
			if op != null:
				var raw := _node_aabb(op)
				if raw.size.y > 0.001:
					var s := 2.1 / raw.size.y
					var holder := Node3D.new()
					holder.scale = Vector3(s, s, s)
					var centered := Node3D.new()
					centered.position = -raw.get_center()
					centered.add_child(op)
					holder.add_child(centered)
					pivot.add_child(holder)
					_preview_no_shadow(op)
					if not model_path.contains("/vinish/"):
						_apply_operator_palette(op)
					_setup_lobby_operator(op)
				else:
					op.queue_free()
	_refresh_lobby_operator_weapons()
	return view


## Fines particules lumineuses (poussières/braises) flottant dans la scène.
func _build_lobby_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "LobbyDustMotes"
	p.amount = 26
	p.lifetime = 6.5
	p.preprocess = 5.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.35, 1.05, 0.55)
	p.position = Vector3(0.05, 0.15, -0.10)
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 35.0
	p.gravity = Vector3(0.0, -0.015, 0.0)
	p.initial_velocity_min = 0.025
	p.initial_velocity_max = 0.085
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.15
	p.color = Color(1.0, 0.72, 0.42, 0.62)
	var sm := SphereMesh.new()
	sm.radius = 0.013
	sm.height = 0.026
	sm.radial_segments = 8
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.74, 0.46, 0.7)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.62, 0.30)
	mat.emission_energy_multiplier = 1.2
	mat.vertex_color_use_as_albedo = true
	sm.material = mat
	p.mesh = sm
	p.local_coords = true
	return p


func _on_lobby_operator_resized(view: TextureRect, vp: SubViewport) -> void:
	var sz := Vector2i(maxi(2, int(view.size.x * 2.0)), maxi(2, int(view.size.y * 2.0)))
	if vp.size != sz and sz.x > 2 and sz.y > 2:
		vp.size = sz


## Palette de l'opérateur : peau, tenue camo verte, gilet noir, casque vert
## (matériaux d'origine du GLTF sont trop sombres).
func _apply_operator_palette(root_node: Node) -> void:
	var palette := {
		"Skin": Color("#c98e6b"),
		"Main": Color("#4c6a34"),
		"Black": Color("#1a1c1d"),
		"DarkGreen": Color("#2d4322"),
		"Face": Color("#0d0d0f"),
		"Helmet": Color("#3d5928"),
	}
	var stack: Array = [root_node]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for c in node.get_children():
			stack.append(c)
		if not (node is MeshInstance3D):
			continue
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in range(mi.mesh.get_surface_count()):
			var src := mi.get_active_material(si) as StandardMaterial3D
			var nm := src.resource_name if src != null else ""
			if not palette.has(nm):
				# Repli : reconnaître via la couleur sombre/verte d'origine
				if src != null:
					var c0 := src.albedo_color
					if c0.r > 0.7 and c0.g > 0.7:
						nm = "Face"
					elif c0.g > c0.r * 1.25 and c0.g > c0.b * 1.2:
						nm = "Main"
			if not palette.has(nm):
				continue
			var mat := StandardMaterial3D.new()
			mat.resource_name = "Operator_" + nm
			mat.albedo_color = palette[nm]
			mat.roughness = 0.55 if nm == "Face" else 0.82
			mat.metallic = 0.0
			mi.set_surface_override_material(si, mat)


func _find_node_by_class(root_node: Node, cls: String) -> Node:
	if root_node.is_class(cls):
		return root_node
	for c in root_node.get_children():
		var found := _find_node_by_class(c, cls)
		if found != null:
			return found
	return null


## Lance l'animation Idle du soldat et prépare l'attache des armes du loadout.
func _setup_lobby_operator(op: Node3D) -> void:
	var anim := _find_node_by_class(op, "AnimationPlayer") as AnimationPlayer
	_lobby_op_anim = anim
	if anim != null:
		var list := anim.get_animation_list()
		var pick := ""
		for an in list:
			if str(an) == "Idle":
				pick = "Idle"
				break
		if pick == "" and not list.is_empty():
			pick = str(list[0])
		if pick != "":
			var a := anim.get_animation(pick)
			if a != null:
				a.loop_mode = Animation.LOOP_LINEAR
			anim.play(pick)
	_lobby_op_skeleton = _find_node_by_class(op, "Skeleton3D") as Skeleton3D
	# Godot 4.8 : l'import glTF ne renseigne plus le NodePath `skeleton` des
	# MeshInstance3D skinés ; on relie les maillages au squelette de l'opérateur.
	if _lobby_op_skeleton != null:
		for n in op.find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if mi == null or mi.skin == null:
				continue
			if not mi.skeleton.is_empty() and mi.is_inside_tree() \
					and mi.get_node_or_null(mi.skeleton) == _lobby_op_skeleton:
				continue
			mi.skeleton = mi.get_path_to(_lobby_op_skeleton)


## (Ré)construit le casier du loadout posé à côté de l'opérateur : arme
## principale en haut, arme secondaire au milieu, équipement en bas.
func _refresh_lobby_operator_weapons() -> void:
	if _lobby_op_scene_root == null or not is_instance_valid(_lobby_op_scene_root):
		return
	if _lobby_op_locker_root != null and is_instance_valid(_lobby_op_locker_root):
		_lobby_op_locker_root.queue_free()
	_lobby_op_locker_root = null
	var lo := ProfileStore.get_active_loadout()
	var weapons: Dictionary = GameSettings.weapons()
	var locker := _build_loadout_table(lo, weapons)
	_lobby_op_scene_root.add_child(locker)
	_lobby_op_locker_root = locker


func _locker_mat(color: Color, roughness: float, metallic: float, glow: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if glow:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.55
	return m


func _add_locker_box(parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_locker_cyl(parent: Node3D, pos: Vector3, radius: float, height: float,
		mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_loadout_table(lo: Dictionary, weapons: Dictionary) -> Node3D:
	var table := Node3D.new()
	table.name = "LoadoutTable"
	# Table d'atelier en légère diagonale derrière l'opérateur (à droite).
	table.position = Vector3(0.52, -1.04, -0.42)
	table.rotation.y = deg_to_rad(-26.0)
	var m_wood := _locker_mat(Color("#bd8f52"), 0.8, 0.02)
	var m_wood2 := _locker_mat(Color("#ac8046"), 0.84, 0.02)
	var m_steel := _locker_mat(Color("#2f4b54"), 0.55, 0.35)
	var m_steel_hi := _locker_mat(Color("#3d606b"), 0.48, 0.45)
	var m_black := _locker_mat(Color("#141617"), 0.85, 0.1)
	var m_orange := _locker_mat(COL_ACCENT, 0.45, 0.3, true)

	# Plateau : planches de bois (longueur 1.70 le long de X, profondeur ~0.72 en Z)
	var plank_depth := 0.132
	var plank_gap := 0.014
	for pi in range(5):
		var pz := -0.364 + pi * (plank_depth + plank_gap)
		var mat := m_wood if pi % 2 == 0 else m_wood2
		_add_locker_box(table, Vector3(0.0, 0.79, pz), Vector3(1.70, 0.045, plank_depth), mat)
	# Ceinture sous le plateau
	_add_locker_box(table, Vector3(0.0, 0.728, -0.295), Vector3(1.56, 0.06, 0.032), m_steel)
	_add_locker_box(table, Vector3(0.0, 0.728, 0.295), Vector3(1.56, 0.06, 0.032), m_steel)
	_add_locker_box(table, Vector3(-0.73, 0.728, 0.0), Vector3(0.035, 0.06, 0.56), m_steel)
	_add_locker_box(table, Vector3(0.73, 0.728, 0.0), Vector3(0.035, 0.06, 0.56), m_steel)
	# Pieds métal (4) + patins noirs
	for lx in [-0.72, 0.72]:
		for lz in [-0.29, 0.29]:
			_add_locker_box(table, Vector3(lx, 0.39, lz), Vector3(0.055, 0.70, 0.055), m_steel_hi)
			_add_locker_box(table, Vector3(lx, 0.022, lz), Vector3(0.085, 0.044, 0.085), m_black)
	# Barres en H entre les pieds
	for lz in [-0.29, 0.29]:
		_add_locker_box(table, Vector3(0.0, 0.30, lz), Vector3(1.44, 0.045, 0.045), m_steel)
		_add_locker_box(table, Vector3(-0.72, 0.34, 0.0), Vector3(0.04, 0.04, 0.56), m_steel)
		_add_locker_box(table, Vector3(0.72, 0.34, 0.0), Vector3(0.04, 0.04, 0.56), m_steel)
	# Petit liseré orange discret sous le bord avant du plateau
	_add_locker_box(table, Vector3(0.0, 0.752, 0.345), Vector3(1.62, 0.012, 0.012), m_orange)

	# --- Armes posées à plat sur le plateau --------------------------------
	var p_id := ProfileStore.loadout_weapon(lo, "primary")
	if p_id != "" and weapons.has(p_id):
		var w: Dictionary = weapons[p_id]
		_place_weapon_flat(table, w, 0.86, Vector3(-0.06, 0.828, 0.02), 14.0)
	var s_id := ProfileStore.loadout_weapon(lo, "secondary")
	if s_id != "" and weapons.has(s_id):
		var ws: Dictionary = weapons[s_id]
		_place_weapon_flat(table, ws, 0.30, Vector3(0.55, 0.828, 0.10), -18.0)
	# Équipement létal sélectionné (GLB) posé sur le plateau.
	var lethal_pick: Variant = lo.get("lethal", null)
	var lethal_id := str(lethal_pick) if lethal_pick is String else ""
	if ExplosivesData.is_valid_lethal(lethal_id):
		var equip := _make_operator_weapon(_equipment_preview_data(lethal_id), 0.22, true)
		if equip != null:
			equip.position = Vector3(0.50, 0.9225, -0.19)
			equip.rotation.y = deg_to_rad(28.0)
			table.add_child(equip)

	# Lumière douce au-dessus du plateau
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 1.25, 0.15)
	lamp.light_color = Color("#ffd2a6")
	lamp.light_energy = 0.55
	lamp.omni_range = 1.5
	lamp.shadow_enabled = false
	table.add_child(lamp)
	# Petit projecteur dédié au plateau (met en valeur les armes posées)
	var tspot := SpotLight3D.new()
	tspot.name = "TableSpot"
	tspot.position = Vector3(0.0, 2.1, 1.15)
	tspot.rotation_degrees = Vector3(-52.0, 0.0, 0.0)
	tspot.light_color = Color("#fff0dc")
	tspot.light_energy = 2.4
	tspot.spot_range = 6.0
	tspot.spot_angle = 34.0
	tspot.spot_attenuation = 1.2
	tspot.shadow_enabled = false
	table.add_child(tspot)
	return table


## Pose une arme à plat sur le plateau (profil visible de dessus), orientée en biais.
func _place_weapon_flat(table: Node3D, w: Dictionary, target_len: float, pos_local: Vector3,
		yaw_deg: float) -> void:
	var holder := Node3D.new()
	holder.position = pos_local
	holder.rotation.y = deg_to_rad(yaw_deg)
	table.add_child(holder)
	var gun := _make_operator_weapon(w, target_len, true)
	if gun == null:
		return
	# Le profil de l'arme est dans le plan XY : basculer autour de X pour le
	# coucher à plat sur la table (face visible depuis le dessus).
	gun.rotation.x = -PI * 0.5
	holder.add_child(gun)


func _make_operator_weapon(weapon: Dictionary, target_len: float, barrel_left: bool = true) -> Node3D:
	var model_path := str(weapon.get("model", ""))
	if model_path == "" or not ResourceLoader.exists(model_path):
		return null
	var packed := load(model_path) as PackedScene
	if packed == null:
		return null
	var gun := packed.instantiate() as Node3D
	if gun == null:
		return null
	var raw := _node_aabb(gun)
	var max_dim := maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
	if max_dim <= 0.0001:
		gun.queue_free()
		return null
	var wrapper := Node3D.new()
	wrapper.name = "OperatorWeapon"
	var orient := Node3D.new()
	var is_vinish := model_path.contains("/vinish/")
	# Canon vers la gauche (profil) ou vers la droite.
	if is_vinish:
		# Vinish : canon +Z → rotation -90° (gauche) ou +90° (droite).
		orient.rotation.y = -PI * 0.5 if barrel_left else PI * 0.5
	else:
		orient.rotation.y = PI if barrel_left else 0.0
	var sc := target_len / max_dim
	var holder := Node3D.new()
	holder.scale = Vector3(sc, sc, sc)
	var centered := Node3D.new()
	centered.position = -raw.get_center()
	centered.add_child(gun)
	holder.add_child(centered)
	if weapon.has("slot") and not bool(weapon.get("has_scope", false)):
		ViewmodelExtras.attach_holographic_sight(centered, gun, raw,
			str(weapon.get("category", "rifle")), false)
	orient.add_child(holder)
	wrapper.add_child(orient)
	_set_preview_materials(gun)
	_preview_no_shadow(gun)
	return wrapper


## Applique le style sélectionné / non sélectionné aux boutons de mode du lobby.
func _refresh_lobby_mode() -> void:
	for mid_v in _mode_buttons:
		var mid := str(mid_v)
		var btn := _mode_buttons[mid_v] as Button
		if btn == null:
			continue
		var active := mid == _selected_mode
		btn.add_theme_color_override("font_color", Color("#ffd0a1") if active else Color("#a9b8c8"))
		btn.add_theme_stylebox_override("normal", _sb(Color(1.0, 0.54, 0.16, 0.16) if active else Color(1.0, 1.0, 1.0, 0.035),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.12), 2 if active else 1, 4, 4.0, 3.0))
		btn.add_theme_stylebox_override("hover", _sb(Color(1.0, 0.54, 0.16, 0.12), COL_ACCENT, 1, 4, 4.0, 3.0))
		btn.add_theme_stylebox_override("pressed", _sb(Color(1.0, 0.54, 0.16, 0.2), COL_ACCENT, 2, 4, 4.0, 3.0))
	if _mode_desc_label != null:
		for mode_def_v in LOBBY_MODES:
			var mode_def: Array = mode_def_v
			if str(mode_def[0]) == _selected_mode:
				_mode_desc_label.text = tr(str(mode_def[2]))
				break


func _on_mode_pressed(mode_id: String) -> void:
	_selected_mode = mode_id
	_refresh_lobby_mode()


## Niveau de joueur (Rookie / Veteran / Elite) surligné selon le niveau du profil.
func _refresh_lobby_level() -> void:
	var level := int(ProfileStore.get_value("level", 1))
	var skill := "rookie"
	if level >= 25:
		skill = "elite"
	elif level >= 10:
		skill = "veteran"
	for sk_v in _level_buttons:
		var sk := str(sk_v)
		var btn := _level_buttons[sk_v] as Button
		if btn == null:
			continue
		var active := sk == skill
		btn.add_theme_color_override("font_color", Color("#ffd0a1") if active else Color("#a9b8c8"))
		btn.add_theme_stylebox_override("normal", _sb(Color(1.0, 0.54, 0.16, 0.16) if active else Color(1.0, 1.0, 1.0, 0.035),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.12), 2 if active else 1, 4, 4.0, 3.0))
		btn.add_theme_stylebox_override("hover", _sb(Color(1.0, 0.54, 0.16, 0.12), COL_ACCENT, 1, 4, 4.0, 3.0))
		btn.add_theme_stylebox_override("pressed", _sb(Color(1.0, 0.54, 0.16, 0.2), COL_ACCENT, 2, 4, 4.0, 3.0))


func _process(dt: float) -> void:
	if _lobby_op_pivot != null and is_instance_valid(_lobby_op_pivot) and _play_root != null and _play_root.visible:
		_lobby_op_time += dt
		_lobby_op_pivot.rotation.y = sin(_lobby_op_time * 0.6) * 0.07
		if _lobby_spot_light != null and is_instance_valid(_lobby_spot_light):
			_lobby_spot_light.light_energy = 3.1 + sin(_lobby_op_time * 1.1) * 0.18
		if _lobby_warm_light != null and is_instance_valid(_lobby_warm_light):
			_lobby_warm_light.light_energy = 0.95 + sin(_lobby_op_time * 2.3 + 0.8) * 0.14
		if _lobby_cool_light != null and is_instance_valid(_lobby_cool_light):
			_lobby_cool_light.light_energy = 0.75 + sin(_lobby_op_time * 0.7) * 0.08
	# Fiche arme : stick droit de la manette pour pivoter l'aperçu 3D.
	if _active_tab == "loadout" and _loadout_view_weapon != "" and _preview_root != null and is_instance_valid(_preview_root):
		var rx := 0.0
		var ry := 0.0
		for dev_v in Input.get_connected_joypads():
			var dev := int(dev_v)
			var ax := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X)
			var ay := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
			if absf(ax) > absf(rx):
				rx = ax
			if absf(ay) > absf(ry):
				ry = ay
		if absf(rx) < 0.18:
			rx = 0.0
		if absf(ry) < 0.18:
			ry = 0.0
		if rx != 0.0 or ry != 0.0:
			_preview_yaw += rx * dt * 1.9
			_preview_pitch = clampf(_preview_pitch + ry * dt * 1.9, -1.2, 1.2)
			_apply_preview_transform()
	_rotation_left -= dt
	if _rotation_left <= 0.0:
		_rotation_left += ROTATION_PERIOD
		var idx := MAP_ORDER.find(_maps_selected)
		if idx < 0:
			idx = 0
		_select_map(str(MAP_ORDER[(idx + 1) % MAP_ORDER.size()]))
	_update_rotation_texts()


# ===========================================================================
# Polices / boîtes à outils
# ===========================================================================
func _make_fonts() -> void:
	_font_regular = _make_font(400)
	_font_semi = _make_font(600)
	_font_bold = _make_font(800)
	_font_black = _make_font(900)


func _make_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji", "Noto Sans", "Arial", "sans-serif",
	])
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


func _sb(bg: Color, border: Color, bw: int, radius: int, mh: float = 0.0, mv: float = 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mh
	sb.content_margin_right = mh
	sb.content_margin_top = mv
	sb.content_margin_bottom = mv
	sb.anti_aliasing = true
	return sb


func _panel(bg: Color, border: Color, bw: int, radius: int, mh: float, mv: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, border, bw, radius, mh, mv))
	return p


func _glass(mh: float = 12.0, mv: float = 10.0) -> PanelContainer:
	var p := _panel(COL_GLASS, COL_BORDER, 1, 10, mh, mv)
	return p


## Cadre de focus manette/clavier bien visible : bord clair 3 px + halo orange
## et léger débord autour du contrôle (cartes à vignette, boutons).
func _focus_glow_sb(bg: Color, radius: int, mh: float = 0.0, mv: float = 0.0,
		border: Color = Color("#ffe2c4"), border_w: int = 3) -> StyleBoxFlat:
	var sb := _sb(bg, border, border_w, radius, mh, mv)
	sb.expand_margin_left = 2.0
	sb.expand_margin_right = 2.0
	sb.expand_margin_top = 2.0
	sb.expand_margin_bottom = 2.0
	sb.shadow_color = Color(1.0, 0.54, 0.16, 0.55)
	sb.shadow_size = 10
	return sb


func _label(text: String, size: int, color: Color, font: Font, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _tr_label(key: String, size: int, color: Color, font: Font,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, register: bool = true) -> Label:
	var lbl := _label(tr(key), size, color, font, align)
	if register:
		_i18n.append([lbl, key])
	return lbl


func _button(text: String, callback: Callable, min_size: Vector2 = Vector2(0.0, 38.0),
		font_size: int = 13, primary: bool = false) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_ALL
	btn.add_theme_font_override("font", _font_bold)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE if primary else COL_TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE if primary else Color("#14161a"))
	btn.add_theme_color_override("font_pressed_color", Color.WHITE if primary else Color("#14161a"))
	btn.add_theme_color_override("font_focus_color", Color.WHITE if primary else Color("#14161a"))
	var normal := _sb(Color("#ff8a2a") if primary else Color(0.08, 0.10, 0.13, 0.9),
		Color("#ffb066") if primary else COL_ACCENT, 1 if primary else 2, 5, 12.0, 6.0)
	var hover := _sb(Color("#ffa24a") if primary else COL_ACCENT, Color("#ffd9b3") if primary else COL_ACCENT, 1, 5, 12.0, 6.0)
	var pressed := _sb(Color("#c96a20") if primary else Color("#c99a5c"), COL_ACCENT, 1, 5, 12.0, 6.0)
	var focus := _focus_glow_sb(Color("#ff9a3c") if not primary else Color("#ffa24a"), 5, 12.0, 6.0)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", focus)
	btn.pressed.connect(callback)
	return btn


func _kicker(key: String, register: bool = true) -> Label:
	return _tr_label(key, 7, COL_ACCENT_LIGHT, _font_bold, HORIZONTAL_ALIGNMENT_LEFT, register)


func _bar(parent_size: Vector2, fill_color: Color, bg_color: Color) -> Control:
	var bg := ColorRect.new()
	bg.color = bg_color
	bg.custom_minimum_size = parent_size
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return bg


func _build_background() -> void:
	var bg := TextureRect.new()
	bg.name = "Background"
	if ResourceLoader.exists(BG_PATH):
		bg.texture = load(BG_PATH) as Texture2D
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile horizontal (bords sombres, centre plus clair) façon .wz-lobby-bg.
	var hgrad := Gradient.new()
	hgrad.offsets = PackedFloat32Array([0.0, 0.28, 0.52, 0.78, 1.0])
	hgrad.colors = PackedColorArray([
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.92),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.55),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.12),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.55),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.92),
	])
	var htex := GradientTexture2D.new()
	htex.gradient = hgrad
	htex.width = 256
	htex.height = 4
	htex.fill = GradientTexture2D.FILL_LINEAR
	htex.fill_from = Vector2(0.0, 0.0)
	htex.fill_to = Vector2(1.0, 0.0)
	var hrect := TextureRect.new()
	hrect.texture = htex
	hrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hrect.stretch_mode = TextureRect.STRETCH_SCALE
	hrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hrect)
	hrect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile vertical (bas très sombre, haut modéré).
	var vgrad := Gradient.new()
	vgrad.offsets = PackedFloat32Array([0.0, 0.36, 0.68, 1.0])
	vgrad.colors = PackedColorArray([
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.45),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.10),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.22),
		Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.95),
	])
	var vtex := GradientTexture2D.new()
	vtex.gradient = vgrad
	vtex.width = 4
	vtex.height = 256
	vtex.fill = GradientTexture2D.FILL_LINEAR
	vtex.fill_from = Vector2(0.0, 0.0)
	vtex.fill_to = Vector2(0.0, 1.0)
	var vrect := TextureRect.new()
	vrect.texture = vtex
	vrect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vrect.stretch_mode = TextureRect.STRETCH_SCALE
	vrect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vrect)
	vrect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_main_vbox() -> void:
	var root := VBoxContainer.new()
	root.name = "Shell"
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ===========================================================================
# Barre supérieure
# ===========================================================================
func _build_topbar() -> void:
	var top := PanelContainer.new()
	top.name = "Topbar"
	top.custom_minimum_size = Vector2(0.0, 64.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(12.0 / 255.0, 9.0 / 255.0, 6.0 / 255.0, 0.92)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.12)
	sb.border_width_bottom = 1
	top.add_theme_stylebox_override("panel", sb)
	get_node("Shell").add_child(top)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 4)
	top.add_child(margin)

	_top_row = HBoxContainer.new()
	_top_row.add_theme_constant_override("separation", 10)
	margin.add_child(_top_row)

	# Marque
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 0)
	brand.custom_minimum_size = Vector2(176.0, 0.0)
	brand.alignment = BoxContainer.ALIGNMENT_CENTER
	_top_row.add_child(brand)
	brand.add_child(_tr_label("LOBBY_KICKER", 7, COL_ACCENT_LIGHT, _font_bold))
	brand.add_child(_label("DUSKDROP", 21, COL_TEXT, _font_black))
	brand.add_child(_tr_label("LOBBY_BRAND_SUB", 7, Color("#aebbc9"), _font_bold))

	# Onglets
	var nav := HBoxContainer.new()
	nav.name = "Nav"
	nav.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", 1)
	_top_row.add_child(nav)
	for tab_v in NAV_TABS:
		var tab: Dictionary = tab_v
		var id := str(tab["id"])
		var key := str(tab["label"])
		var btn := Button.new()
		btn.name = "Nav_" + id
		btn.text = tr(key)
		btn.focus_mode = Control.FOCUS_ALL
		btn.custom_minimum_size = Vector2(0.0, 54.0)
		btn.add_theme_font_override("font", _font_bold)
		btn.add_theme_font_size_override("font_size", 9)
		btn.add_theme_color_override("font_color", COL_NAV_IDLE)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		btn.add_theme_color_override("font_focus_color", Color.WHITE)
		btn.pressed.connect(_on_nav_pressed.bind(id))
		nav.add_child(btn)
		_nav_buttons[id] = btn
		_i18n.append([btn, key])
	_style_nav_buttons()

	# Portefeuille + joueur
	var wallet := _panel(Color(6.0 / 255.0, 11.0 / 255.0, 17.0 / 255.0, 0.55),
		Color(1.0, 0.54, 0.16, 0.35), 1, 6, 9.0, 5.0)
	var wallet_row := HBoxContainer.new()
	wallet_row.add_theme_constant_override("separation", 6)
	wallet.add_child(wallet_row)
	var coin := Label.new()
	coin.text = "●"
	coin.add_theme_font_size_override("font_size", 13)
	coin.add_theme_color_override("font_color", Color("#ffb066"))
	wallet_row.add_child(coin)
	_credits_label = _label("0", 12, Color("#d9ecff"), _font_black)
	wallet_row.add_child(_credits_label)
	_top_row.add_child(wallet)

	# Chip joueur cliquable : ouvre le menu Profil (profils + QUIT GAME).
	_profile_button = Button.new()
	_profile_button.name = "ProfileButton"
	_profile_button.focus_mode = Control.FOCUS_ALL
	_profile_button.custom_minimum_size = Vector2(188.0, 44.0)
	_profile_button.add_theme_stylebox_override("normal",
		_sb(Color(1.0, 1.0, 1.0, 0.045), COL_BORDER, 1, 6, 5.0, 4.0))
	_profile_button.add_theme_stylebox_override("hover",
		_sb(Color(1.0, 0.54, 0.16, 0.12), COL_ACCENT, 2, 6, 5.0, 4.0))
	_profile_button.add_theme_stylebox_override("pressed",
		_sb(Color(1.0, 0.54, 0.16, 0.2), COL_ACCENT, 2, 6, 5.0, 4.0))
	_profile_button.add_theme_stylebox_override("focus",
		_focus_glow_sb(Color(1.0, 0.54, 0.16, 0.12), 6, 5.0, 4.0))
	_profile_button.pressed.connect(_toggle_profile_menu)
	_top_row.add_child(_profile_button)
	var chip_row := HBoxContainer.new()
	chip_row.add_theme_constant_override("separation", 7)
	chip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_button.add_child(chip_row)
	chip_row.anchor_right = 1.0
	chip_row.anchor_bottom = 1.0
	chip_row.offset_left = 5.0
	chip_row.offset_top = 4.0
	chip_row.offset_right = -6.0
	chip_row.offset_bottom = -4.0
	var avatar := _panel(Color("#ff8a2a"), Color.TRANSPARENT, 0, 4, 0.0, 0.0)
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	avatar.custom_minimum_size = Vector2(32.0, 32.0)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_avatar_label = _label("OP", 10, Color("#fff8f2"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	avatar.add_child(_avatar_label)
	chip_row.add_child(avatar)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.custom_minimum_size = Vector2(112.0, 0.0)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_row.add_child(info)
	_player_name_label = _label("", 10, Color("#f3f7fb"), _font_bold)
	_player_name_label.clip_text = true
	info.add_child(_player_name_label)
	var lvl_row := HBoxContainer.new()
	lvl_row.add_theme_constant_override("separation", 6)
	lvl_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(lvl_row)
	_level_label = _label("", 8, COL_ACCENT_SOFT, _font_bold)
	lvl_row.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.min_value = 0.0
	_xp_bar.max_value = 1000.0
	_xp_bar.show_percentage = false
	_xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar.custom_minimum_size = Vector2(76.0, 4.0)
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.add_theme_stylebox_override("background", _sb(Color(1.0, 1.0, 1.0, 0.10), Color.TRANSPARENT, 0, 2))
	_xp_bar.add_theme_stylebox_override("fill", _sb(Color("#ff8a2a"), Color.TRANSPARENT, 0, 2))
	lvl_row.add_child(_xp_bar)


func _style_nav_buttons() -> void:
	for tab_v in NAV_TABS:
		var id := str((tab_v as Dictionary)["id"])
		var btn := _nav_buttons.get(id) as Button
		if btn == null:
			continue
		var active := id == _active_tab
		var normal := _sb(Color(1.0, 0.54, 0.16, 0.18) if active else Color.TRANSPARENT,
			Color.TRANSPARENT, 0, 0, 8.0, 2.0)
		normal.border_width_bottom = 2
		normal.border_color = COL_ACCENT if active else Color.TRANSPARENT
		var hover := _sb(Color(1.0, 1.0, 1.0, 0.06), Color.TRANSPARENT, 0, 0, 8.0, 2.0)
		hover.border_width_bottom = 2
		hover.border_color = Color(1.0, 54.0 / 255.0, 0.16, 0.4)
		var pressed := _sb(Color(1.0, 0.54, 0.16, 0.26), COL_ACCENT, 0, 0, 8.0, 2.0)
		pressed.border_width_bottom = 2
		var focus: StyleBoxFlat
		if _mouse_mode:
			# Mode souris : pas de cadre de focus qui reste « collé ».
			focus = _sb(Color.TRANSPARENT, Color.TRANSPARENT, 0, 4, 8.0, 2.0)
			focus.border_width_bottom = 2
			focus.border_color = COL_ACCENT if active else Color.TRANSPARENT
		else:
			focus = _focus_glow_sb(Color(1.0, 0.54, 0.16, 0.34), 5, 8.0, 2.0)
			focus.expand_margin_left = 1.0
			focus.expand_margin_right = 1.0
			focus.expand_margin_top = 1.0
			focus.expand_margin_bottom = 0.0
		btn.add_theme_stylebox_override("normal", normal)
		btn.add_theme_stylebox_override("hover", hover)
		btn.add_theme_stylebox_override("pressed", pressed)
		btn.add_theme_stylebox_override("focus", focus)
		btn.add_theme_color_override("font_color", Color.WHITE if active else COL_NAV_IDLE)


# ===========================================================================
# Corps : onglet LOBBY + sous-menus + hôte Paramètres
# ===========================================================================
func _build_body() -> void:
	var body := MarginContainer.new()
	body.name = "Body"
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	get_node("Shell").add_child(body)

	# --- Onglet LOBBY -------------------------------------------------------
	_play_root = VBoxContainer.new()
	_play_root.name = "LobbyTab"
	_play_root.add_theme_constant_override("separation", 6)
	body.add_child(_play_root)

	# Bandeau rotation de carte
	var banner_wrap := CenterContainer.new()
	banner_wrap.custom_minimum_size = Vector2(0.0, 34.0)
	_play_root.add_child(banner_wrap)
	var banner := _panel(Color(14.0 / 255.0, 9.0 / 255.0, 6.0 / 255.0, 0.88),
		Color(1.0, 0.54, 0.16, 0.48), 1, 6, 16.0, 5.0)
	banner_wrap.add_child(banner)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 8)
	banner.add_child(brow)
	var dot := Label.new()
	dot.text = "●"
	dot.add_theme_font_size_override("font_size", 9)
	dot.add_theme_color_override("font_color", COL_ACCENT)
	brow.add_child(dot)
	brow.add_child(_tr_label("LOBBY_CURRENT_MAP", 7, Color("#f0c9a4"), _font_bold))
	_rotation_map_label = _label("", 12, Color("#fff8f2"), _font_black)
	brow.add_child(_rotation_map_label)
	var sep := _label("•", 12, Color(1.0, 0.69, 0.4, 0.55), _font_bold)
	brow.add_child(sep)
	brow.add_child(_tr_label("LOBBY_CHANGE_IN", 7, Color("#f0c9a4"), _font_bold))
	_rotation_count_label = _label("05:00", 12, Color("#ffb066"), _font_black)
	_rotation_count_label.custom_minimum_size = Vector2(48.0, 0.0)
	_rotation_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brow.add_child(_rotation_count_label)

	# Zone centrale : colonne gauche (DAILY) / héros / colonne droite
	var mid_margin := MarginContainer.new()
	mid_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_margin.add_theme_constant_override("margin_left", 20)
	mid_margin.add_theme_constant_override("margin_right", 20)
	_play_root.add_child(mid_margin)
	var mid := HBoxContainer.new()
	mid.add_theme_constant_override("separation", 12)
	mid_margin.add_child(mid)

	# Colonne gauche : DAILY
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(292.0, 0.0)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_theme_constant_override("separation", 8)
	mid.add_child(left)
	var daily_panel := _glass(12.0, 10.0)
	left.add_child(daily_panel)
	var daily_box := VBoxContainer.new()
	daily_box.add_theme_constant_override("separation", 8)
	daily_panel.add_child(daily_box)
	var daily_head := HBoxContainer.new()
	daily_box.add_child(daily_head)
	var dh_left := VBoxContainer.new()
	dh_left.add_theme_constant_override("separation", 1)
	daily_head.add_child(dh_left)
	dh_left.add_child(_kicker("LOBBY_DAILY"))
	var daily_timer := _label("00H 00M", 14, Color("#fff8f2"), _font_black)
	dh_left.add_child(daily_timer)
	var dh_spacer := Control.new()
	dh_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_head.add_child(dh_spacer)
	var days_badge := _panel(Color(1.0, 0.54, 0.16, 0.14), Color(1.0, 0.54, 0.16, 0.35), 1, 4, 7.0, 3.0)
	days_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	days_badge.add_child(_tr_label("LOBBY_DAILY_DAYS", 8, COL_ACCENT_SOFT, _font_bold))
	daily_head.add_child(days_badge)
	_daily_list = VBoxContainer.new()
	_daily_list.add_theme_constant_override("separation", 6)
	daily_box.add_child(_daily_list)
	var view_btn := _button("", _on_view_challenges, Vector2(0.0, 28.0), 8)
	view_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view_btn.name = "ViewChallengesButton"
	daily_box.add_child(view_btn)
	_reg_button(view_btn, "LOBBY_VIEW_CHALLENGES")

	# Centre : opérateur 3D (façon lobby web)
	var center := Control.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(center)
	var hero := CenterContainer.new()
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hero)
	hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero.add_child(_build_lobby_operator_preview())

	# Colonne droite
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(304.0, 0.0)
	right.size_flags_horizontal = Control.SIZE_SHRINK_END
	right.add_theme_constant_override("separation", 7)
	mid.add_child(right)

	# Quête du champion
	var quest := _glass(12.0, 9.0)
	right.add_child(quest)
	var qrow := HBoxContainer.new()
	qrow.add_theme_constant_override("separation", 9)
	quest.add_child(qrow)
	var qico := _tr_label("✦", 15, Color("#ffe4c8"), _font_black, HORIZONTAL_ALIGNMENT_CENTER)
	qico.custom_minimum_size = Vector2(26.0, 26.0)
	qrow.add_child(qico)
	var qmain := VBoxContainer.new()
	qmain.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	qmain.add_theme_constant_override("separation", 1)
	qrow.add_child(qmain)
	qmain.add_child(_kicker("LOBBY_QUEST_KICKER"))
	qmain.add_child(_tr_label("LOBBY_QUEST_TITLE", 11, Color("#fff8f2"), _font_black))
	var qdesc := _tr_label("LOBBY_QUEST_DESC", 8, COL_MUTED, _font_regular)
	qdesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	qmain.add_child(qdesc)
	var qbar := Control.new()
	qbar.custom_minimum_size = Vector2(0.0, 4.0)
	qbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qmain.add_child(qbar)
	var qbg := ColorRect.new()
	qbg.color = Color(1.0, 1.0, 1.0, 0.10)
	qbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qbar.add_child(qbg)
	qbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_quest_fill = ColorRect.new()
	_quest_fill.color = COL_ACCENT
	_quest_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	qbar.add_child(_quest_fill)
	_quest_fill.anchor_bottom = 1.0
	_quest_fill.offset_right = 4.0

	# Carte en rotation
	var map_card := _glass(12.0, 9.0)
	right.add_child(map_card)
	var map_box := VBoxContainer.new()
	map_box.add_theme_constant_override("separation", 1)
	map_card.add_child(map_box)
	map_box.add_child(_kicker("LOBBY_MAP_ROTATION"))
	var map_row := HBoxContainer.new()
	map_box.add_child(map_row)
	_map_card_name = _label("", 13, Color("#fff8f2"), _font_black)
	_map_card_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_row.add_child(_map_card_name)
	var dots := HBoxContainer.new()
	dots.add_theme_constant_override("separation", 4)
	map_row.add_child(dots)
	for i in range(MAP_ORDER.size()):
		var mdot := Label.new()
		mdot.text = "●"
		mdot.add_theme_font_size_override("font_size", 8)
		mdot.add_theme_color_override("font_color", Color("#ff8a2a") if i == 0 else Color(1.0, 1.0, 1.0, 0.22))
		dots.add_child(mdot)
		_map_dots.append(mdot)
	_map_card_desc = _label("", 8, COL_MUTED, _font_regular)
	_map_card_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map_box.add_child(_map_card_desc)

	# Loadout actif
	var load_card := _glass(12.0, 9.0)
	right.add_child(load_card)
	var load_box := VBoxContainer.new()
	load_box.add_theme_constant_override("separation", 4)
	load_card.add_child(load_box)
	load_box.add_child(_kicker("LOBBY_LOADOUT_KICKER"))
	_loadout_chip_labels.clear()
	var load_row1 := HBoxContainer.new()
	load_row1.add_theme_constant_override("separation", 5)
	load_box.add_child(load_row1)
	load_row1.add_child(_loadout_chip("LOBBY_PRIMARY", "—"))
	load_row1.add_child(_loadout_chip("LOBBY_SECONDARY", "—"))
	var load_row2 := HBoxContainer.new()
	load_row2.add_theme_constant_override("separation", 5)
	load_box.add_child(load_row2)
	load_row2.add_child(_loadout_chip("LOBBY_EQUIPMENT", "—"))
	load_row2.add_child(_loadout_chip("LOBBY_PERK", "—"))
	var edit_loadout_btn := _button("", _on_lobby_edit_loadout, Vector2(0.0, 28.0), 8, true)
	edit_loadout_btn.name = "EditLoadoutButton"
	edit_loadout_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_box.add_child(edit_loadout_btn)
	_reg_button(edit_loadout_btn, "LOBBY_LOADOUT_EDIT")

	# Opérations
	var ops := _glass(12.0, 9.0)
	right.add_child(ops)
	var ops_box := VBoxContainer.new()
	ops_box.add_theme_constant_override("separation", 5)
	ops.add_child(ops_box)
	ops_box.add_child(_kicker("LOBBY_OPERATIONS"))
	_mode_buttons.clear()
	var mode_rows: Array = []
	for r in range(2):
		var mr := HBoxContainer.new()
		mr.add_theme_constant_override("separation", 3)
		ops_box.add_child(mr)
		mode_rows.append(mr)
	for mi in range(LOBBY_MODES.size()):
		var mode_def: Array = LOBBY_MODES[mi]
		var mode_id := str(mode_def[0])
		var mk := str(mode_def[1])
		var mbtn := Button.new()
		mbtn.text = tr(mk)
		mbtn.focus_mode = Control.FOCUS_NONE
		mbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mbtn.add_theme_font_override("font", _font_bold)
		mbtn.add_theme_font_size_override("font_size", 7)
		mbtn.add_theme_color_override("font_color", Color("#a9b8c8"))
		mbtn.add_theme_color_override("font_pressed_color", Color("#ffd0a1"))
		mbtn.pressed.connect(_on_mode_pressed.bind(mode_id))
		(mode_rows[mi / 3] as HBoxContainer).add_child(mbtn)
		_mode_buttons[mode_id] = mbtn
		_i18n.append([mbtn, mk])
	_mode_desc_label = _label("", 7, COL_MUTED, _font_regular)
	_mode_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ops_box.add_child(_mode_desc_label)
	ops_box.add_child(_kicker("LOBBY_YOUR_LEVEL", false))
	_level_buttons.clear()
	var level_row := HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 3)
	ops_box.add_child(level_row)
	for sk in [["rookie", "LOBBY_SKILL_ROOKIE"], ["veteran", "LOBBY_SKILL_VETERAN"], ["elite", "LOBBY_SKILL_ELITE"]]:
		var skill_id := str((sk as Array)[0])
		var skill_key := str((sk as Array)[1])
		var sbtn := Button.new()
		sbtn.text = tr(skill_key)
		sbtn.focus_mode = Control.FOCUS_NONE
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.add_theme_font_override("font", _font_bold)
		sbtn.add_theme_font_size_override("font_size", 7)
		sbtn.add_theme_color_override("font_color", Color("#a9b8c8"))
		sbtn.add_theme_color_override("font_pressed_color", Color("#ffd0a1"))
		level_row.add_child(sbtn)
		_level_buttons[skill_id] = sbtn
		_i18n.append([sbtn, skill_key])
	_gp_badge_label = _label("", 7, Color("#9db4c9"), _font_semi, HORIZONTAL_ALIGNMENT_CENTER)
	_gp_badge_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ops_box.add_child(_gp_badge_label)
	_refresh_lobby_mode()
	_refresh_lobby_level()

	# --- Bas du lobby : entraînement + vignettes cartes / équipes ------------
	var bottom_margin := MarginContainer.new()
	bottom_margin.add_theme_constant_override("margin_left", 20)
	bottom_margin.add_theme_constant_override("margin_right", 20)
	bottom_margin.add_theme_constant_override("margin_bottom", 4)
	_play_root.add_child(bottom_margin)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	bottom_margin.add_child(bottom)

	var left_bottom := VBoxContainer.new()
	left_bottom.custom_minimum_size = Vector2(380.0, 0.0)
	left_bottom.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_bottom.add_theme_constant_override("separation", 6)
	bottom.add_child(left_bottom)

	_training_button = _build_training_card()
	left_bottom.add_child(_training_button)
	_sable_button = _build_sable_card()
	left_bottom.add_child(_sable_button)

	var thumbs := HBoxContainer.new()
	thumbs.name = "MapThumbs"
	thumbs.add_theme_constant_override("separation", 6)
	left_bottom.add_child(thumbs)
	for map_id in MAP_ORDER:
		thumbs.add_child(_build_map_thumb(str(map_id)))

	var team_box := VBoxContainer.new()
	team_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_box.add_theme_constant_override("separation", 5)
	bottom.add_child(team_box)
	var team_head := HBoxContainer.new()
	team_box.add_child(team_head)
	var team_k := _kicker("LOBBY_TEAM_KICKER")
	team_k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team_head.add_child(team_k)
	team_head.add_child(_tr_label("LOBBY_TEAM_HINT", 8, COL_MUTED, _font_semi, HORIZONTAL_ALIGNMENT_RIGHT))
	var team_cards := HBoxContainer.new()
	team_cards.add_theme_constant_override("separation", 9)
	team_cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	team_box.add_child(team_cards)
	team_cards.add_child(_build_team_card("br", "LOBBY_TEAM_SOLO", "1", false))
	team_cards.add_child(_build_team_card("duo", "LOBBY_TEAM_DUO", "2", false))
	team_cards.add_child(_build_team_card("trios", "LOBBY_TEAM_TRIO", "3", true))
	team_cards.add_child(_build_team_card("quads", "LOBBY_TEAM_QUAD", "4", true))

	# Aide en bas
	var hint_wrap := CenterContainer.new()
	hint_wrap.custom_minimum_size = Vector2(0.0, 20.0)
	_play_root.add_child(hint_wrap)
	var hint_row := HBoxContainer.new()
	hint_row.add_theme_constant_override("separation", 16)
	hint_wrap.add_child(hint_row)
	hint_row.add_child(_tr_label("LOBBY_HINTS", 8, Color(0.72, 0.78, 0.84, 0.85), _font_semi, HORIZONTAL_ALIGNMENT_CENTER))
	var vinish_link := LinkButton.new()
	vinish_link.name = "VinishSupportLink"
	vinish_link.text = "Soutenir Vinish.dev — modèles 3D CC BY 4.0"
	vinish_link.focus_mode = Control.FOCUS_NONE
	vinish_link.add_theme_font_size_override("font_size", 9)
	vinish_link.add_theme_color_override("font_color", Color(1.0, 0.72, 0.3, 0.92))
	vinish_link.add_theme_color_override("font_hover_color", Color(1.0, 0.86, 0.56, 1.0))
	vinish_link.pressed.connect(func(): OS.shell_open("https://vinish.dev/free-3d-models/"))
	hint_row.add_child(vinish_link)

	# --- Sous-menus ---------------------------------------------------------
	_sub_root = MarginContainer.new()
	_sub_root.name = "Submenu"
	_sub_root.visible = false
	_sub_root.add_theme_constant_override("margin_left", 30)
	_sub_root.add_theme_constant_override("margin_right", 30)
	_sub_root.add_theme_constant_override("margin_top", 18)
	_sub_root.add_theme_constant_override("margin_bottom", 18)
	body.add_child(_sub_root)
	var sub_vb := VBoxContainer.new()
	sub_vb.add_theme_constant_override("separation", 8)
	_sub_root.add_child(sub_vb)
	_sub_kicker = _label(tr("LOBBY_SUB_KICKER"), 8, COL_ACCENT_LIGHT, _font_bold)
	sub_vb.add_child(_sub_kicker)
	_sub_title = _label("", 22, COL_TEXT, _font_black)
	sub_vb.add_child(_sub_title)
	_sub_scroll = ScrollContainer.new()
	_sub_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sub_scroll.follow_focus = true
	_sub_scroll.resized.connect(_update_sub_scroll_mode)
	sub_vb.add_child(_sub_scroll)
	_sub_content = VBoxContainer.new()
	_sub_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_content.add_theme_constant_override("separation", 8)
	_sub_scroll.add_child(_sub_content)
	_sub_status_label = _label("", 10, COL_ACCENT_SOFT, _font_bold)
	sub_vb.add_child(_sub_status_label)
	_sub_back = _button("", _on_sub_back, Vector2(190.0, 32.0), 9)
	_sub_back.name = "SubBackButton"
	_sub_back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	sub_vb.add_child(_sub_back)
	_reg_button(_sub_back, "LOBBY_SUB_BACK")

	# --- Hôte Paramètres (SettingsPanel réutilisé) --------------------------
	_settings_host = CenterContainer.new()
	_settings_host.name = "SettingsHost"
	_settings_host.visible = false
	body.add_child(_settings_host)
	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	_settings_panel.closed.connect(_on_settings_closed)
	_settings_panel.language_changed.connect(_on_language_changed)
	_settings_host.add_child(_settings_panel)

	# Données dynamiques du lobby
	_select_map("sable")
	_rebuild_daily_rows()
	_refresh_quest()
	_refresh_gamepad_badge()


func _reg_button(btn: Button, key: String) -> void:
	# Texte immédiat (sinon les boutons construits avec "" restent vides tant
	# qu'aucun changement de langue n'a eu lieu).
	btn.text = tr(key)
	_i18n.append([btn, key])


func _build_training_card() -> Button:
	var btn := Button.new()
	btn.name = "TrainingCard"
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(360.0, 78.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	btn.add_theme_stylebox_override("normal", _sb(Color(0.04, 0.05, 0.06, 0.92), Color(1.0, 0.54, 0.16, 0.55), 2, 8))
	btn.add_theme_stylebox_override("hover", _sb(Color(0.04, 0.05, 0.06, 0.92), COL_ACCENT, 2, 8))
	btn.add_theme_stylebox_override("pressed", _sb(Color(0.06, 0.06, 0.06, 0.95), COL_ACCENT, 2, 8))
	btn.add_theme_stylebox_override("focus", _focus_glow_sb(Color(0.06, 0.06, 0.055, 0.94), 8))
	btn.pressed.connect(_on_training_pressed)

	var tex := TextureRect.new()
	tex.name = "Thumb"
	if ResourceLoader.exists(TRAINING_THUMB_PATH):
		tex.texture = load(TRAINING_THUMB_PATH) as Texture2D
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex)
	tex.anchor_left = 0.0
	tex.anchor_top = 0.0
	tex.anchor_right = 1.0
	tex.anchor_bottom = 1.0
	tex.offset_left = 2.0
	tex.offset_top = 2.0
	tex.offset_right = -2.0
	tex.offset_bottom = -2.0

	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.01, 0.52)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(shade)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 2.0
	shade.offset_top = 2.0
	shade.offset_right = -2.0
	shade.offset_bottom = -2.0

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.offset_left = 2.0
	margin.offset_top = 2.0
	margin.offset_right = -2.0
	margin.offset_bottom = -2.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var text_box := VBoxContainer.new()
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)
	text_box.add_child(_tr_label("LOBBY_GAMEMODE_KICKER", 7, COL_ACCENT_LIGHT, _font_bold))
	text_box.add_child(_tr_label("LOBBY_GAMEMODE_TITLE", 13, Color("#fff8f2"), _font_black))
	text_box.add_child(_tr_label("LOBBY_GAMEMODE_SUB", 7, Color("#c7d3de"), _font_bold))
	var start_badge := _panel(Color("#ff8a2a"), Color("#ffb066"), 1, 5, 10.0, 5.0)
	start_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(start_badge)
	var go_box := VBoxContainer.new()
	go_box.alignment = BoxContainer.ALIGNMENT_CENTER
	go_box.add_theme_constant_override("separation", 0)
	go_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_badge.add_child(go_box)
	go_box.add_child(_tr_label("LOBBY_GAMEMODE_START", 11, Color("#1a1208"), _font_black, HORIZONTAL_ALIGNMENT_CENTER))
	go_box.add_child(_tr_label("LOBBY_GAMEMODE_START_SUB", 6, Color("#3a2410"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER))
	return btn


## Carte de lancement de la grande carte Battle Royale Sable II (item 46) :
## même style que la carte ENTRAÎNEMENT, focus initial inchangé sur celle-ci.
func _build_sable_card() -> Button:
	var btn := Button.new()
	btn.name = "SableCard"
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(360.0, 64.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	btn.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.035, 0.02, 0.92), Color(1.0, 0.54, 0.16, 0.55), 2, 8))
	btn.add_theme_stylebox_override("hover", _sb(Color(0.05, 0.035, 0.02, 0.92), COL_ACCENT, 2, 8))
	btn.add_theme_stylebox_override("pressed", _sb(Color(0.08, 0.05, 0.03, 0.95), COL_ACCENT, 2, 8))
	btn.add_theme_stylebox_override("focus", _focus_glow_sb(Color(0.07, 0.05, 0.03, 0.94), 8))
	btn.pressed.connect(_on_sable_pressed)

	var tex := TextureRect.new()
	tex.name = "Thumb"
	var sable_thumb := str((MAP_INFO.get("sable", {}) as Dictionary).get("thumb", ""))
	if sable_thumb != "" and ResourceLoader.exists(sable_thumb):
		tex.texture = load(sable_thumb) as Texture2D
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex)
	tex.anchor_right = 1.0
	tex.anchor_bottom = 1.0
	tex.offset_left = 2.0
	tex.offset_top = 2.0
	tex.offset_right = -2.0
	tex.offset_bottom = -2.0

	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.01, 0.56)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(shade)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 2.0
	shade.offset_top = 2.0
	shade.offset_right = -2.0
	shade.offset_bottom = -2.0

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(margin)
	margin.anchor_right = 1.0
	margin.anchor_bottom = 1.0
	margin.offset_left = 2.0
	margin.offset_top = 2.0
	margin.offset_right = -2.0
	margin.offset_bottom = -2.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var text_box := VBoxContainer.new()
	text_box.alignment = BoxContainer.ALIGNMENT_CENTER
	text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_box.add_theme_constant_override("separation", 0)
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text_box)
	text_box.add_child(_tr_label("LOBBY_SABLE_KICKER", 7, COL_ACCENT_LIGHT, _font_bold))
	text_box.add_child(_tr_label("LOBBY_SABLE_TITLE", 13, Color("#fff8f2"), _font_black))
	text_box.add_child(_tr_label("LOBBY_SABLE_SUB", 7, Color("#c7d3de"), _font_bold))
	var start_badge := _panel(Color("#ff8a2a"), Color("#ffb066"), 1, 5, 10.0, 5.0)
	start_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(start_badge)
	var go_box := VBoxContainer.new()
	go_box.alignment = BoxContainer.ALIGNMENT_CENTER
	go_box.add_theme_constant_override("separation", 0)
	go_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_badge.add_child(go_box)
	go_box.add_child(_tr_label("LOBBY_SABLE_START", 11, Color("#1a1208"), _font_black, HORIZONTAL_ALIGNMENT_CENTER))
	go_box.add_child(_tr_label("LOBBY_SABLE_START_SUB", 6, Color("#3a2410"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER))
	return btn


func _build_map_thumb(map_id: String) -> Button:
	var info: Dictionary = MAP_INFO[map_id]
	var btn := Button.new()
	btn.name = "MapThumb_" + map_id
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(0.0, 52.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	btn.add_theme_stylebox_override("normal", _sb(Color("#140c07"), Color(1.0, 1.0, 1.0, 0.16), 2, 6))
	btn.add_theme_stylebox_override("hover", _sb(Color("#140c07"), Color("#ffbd80"), 2, 6))
	btn.add_theme_stylebox_override("pressed", _sb(Color("#140c07"), COL_ACCENT, 2, 6))
	btn.add_theme_stylebox_override("focus", _focus_glow_sb(Color("#140c07"), 6))
	btn.pressed.connect(_select_map.bind(map_id))
	var tex := TextureRect.new()
	var thumb_path := str(info["thumb"])
	if ResourceLoader.exists(thumb_path):
		tex.texture = load(thumb_path) as Texture2D
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(tex)
	tex.anchor_right = 1.0
	tex.anchor_bottom = 1.0
	tex.offset_left = 2.0
	tex.offset_top = 2.0
	tex.offset_right = -2.0
	tex.offset_bottom = -2.0
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.02, 0.01, 0.4)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(shade)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 2.0
	shade.offset_top = 2.0
	shade.offset_right = -2.0
	shade.offset_bottom = -2.0
	var name_lbl := _tr_label(str(info["name"]), 6, Color("#fff8f2"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	name_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	name_lbl.add_theme_constant_override("outline_size", 4)
	name_lbl.clip_text = true
	btn.add_child(name_lbl)
	name_lbl.anchor_left = 0.0
	name_lbl.anchor_right = 1.0
	name_lbl.anchor_top = 1.0
	name_lbl.anchor_bottom = 1.0
	name_lbl.offset_left = 2.0
	name_lbl.offset_right = -2.0
	name_lbl.offset_top = -18.0
	name_lbl.offset_bottom = -2.0
	var lock_lbl := _tr_label("LOBBY_LOCKED", 6, COL_ACCENT_SOFT, _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	lock_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lock_lbl.add_theme_constant_override("outline_size", 3)
	btn.add_child(lock_lbl)
	lock_lbl.anchor_left = 0.0
	lock_lbl.anchor_right = 1.0
	lock_lbl.offset_left = 2.0
	lock_lbl.offset_right = -4.0
	lock_lbl.offset_top = 2.0
	lock_lbl.offset_bottom = 14.0
	_map_thumb_buttons[map_id] = btn
	return btn


func _build_team_card(team_id: String, label_key: String, count: String, locked: bool) -> Button:
	var btn := Button.new()
	btn.name = "TeamCard_" + team_id
	btn.focus_mode = Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	btn.disabled = locked
	btn.custom_minimum_size = Vector2(0.0, 118.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.clip_contents = true
	btn.add_theme_stylebox_override("normal", _sb(Color("#0a121c"), Color(1.0, 1.0, 1.0, 0.16), 2, 8))
	btn.add_theme_stylebox_override("hover", _sb(Color("#0a121c"), Color("#ffbd80"), 2, 8))
	btn.add_theme_stylebox_override("pressed", _sb(Color("#0a121c"), COL_ACCENT, 2, 8))
	btn.add_theme_stylebox_override("focus", _focus_glow_sb(Color("#0a121c"), 8))
	btn.add_theme_stylebox_override("disabled", _sb(Color("#080d13"), Color(1.0, 1.0, 1.0, 0.10), 2, 8))
	if locked:
		btn.modulate = Color(1.0, 1.0, 1.0, 0.62)
	else:
		btn.pressed.connect(_on_team_pressed.bind(team_id))
	var tex := TextureRect.new()
	if ResourceLoader.exists(COVER_PATH):
		tex.texture = load(COVER_PATH) as Texture2D
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tint_vals := {"br": Color(1.0, 0.93, 0.86), "duo": Color(0.9, 0.95, 1.0), "trios": Color(0.85, 0.9, 0.95), "quads": Color(0.82, 0.85, 0.9)}
	tex.modulate = (tint_vals.get(team_id, Color.WHITE) as Color) * Color(1.0, 1.0, 1.0, 0.88)
	btn.add_child(tex)
	tex.anchor_right = 1.0
	tex.anchor_bottom = 1.0
	tex.offset_left = 2.0
	tex.offset_top = 2.0
	tex.offset_right = -2.0
	tex.offset_bottom = -2.0
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.03, 0.05, 0.34)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(shade)
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.offset_left = 2.0
	shade.offset_top = 2.0
	shade.offset_right = -2.0
	shade.offset_bottom = -2.0
	# Compteur dans une petite pastille en haut à droite (comme le lobby web).
	var cnt_badge := _panel(Color(5.0 / 255.0, 10.0 / 255.0, 16.0 / 255.0, 0.66),
		Color(1.0, 1.0, 1.0, 0.28), 1, 11, 0.0, 0.0)
	cnt_badge.custom_minimum_size = Vector2(23.0, 23.0)
	cnt_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cnt_badge.add_child(_label(count, 10, Color("#ffead6"), _font_black, HORIZONTAL_ALIGNMENT_CENTER))
	btn.add_child(cnt_badge)
	cnt_badge.anchor_left = 1.0
	cnt_badge.anchor_right = 1.0
	cnt_badge.offset_left = -31.0
	cnt_badge.offset_right = -8.0
	cnt_badge.offset_top = 8.0
	cnt_badge.offset_bottom = 31.0
	# Nom du format en bas à gauche.
	var lbl := _tr_label(label_key, 14, Color.WHITE, _font_black)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(lbl)
	lbl.anchor_top = 1.0
	lbl.anchor_bottom = 1.0
	lbl.anchor_right = 1.0
	lbl.offset_left = 12.0
	lbl.offset_right = -10.0
	lbl.offset_top = -30.0
	lbl.offset_bottom = -8.0
	if locked:
		var lock_panel := _panel(Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.72),
			Color(1.0, 1.0, 1.0, 0.25), 1, 3, 5.0, 2.0)
		lock_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock_panel.add_child(_tr_label("LOBBY_LOCKED", 7, Color("#ffeacc"), _font_bold))
		btn.add_child(lock_panel)
		lock_panel.anchor_left = 1.0
		lock_panel.anchor_right = 1.0
		lock_panel.anchor_top = 1.0
		lock_panel.anchor_bottom = 1.0
		lock_panel.offset_left = -76.0
		lock_panel.offset_right = -8.0
		lock_panel.offset_top = -26.0
		lock_panel.offset_bottom = -8.0
	_team_buttons[team_id] = btn
	return btn


func _loadout_chip(label_key: String, weapon_name: String) -> PanelContainer:
	var p := _panel(Color(1.0, 1.0, 1.0, 0.045), Color(1.0, 1.0, 1.0, 0.08), 1, 5, 7.0, 5.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	p.add_child(vb)
	vb.add_child(_tr_label(label_key, 6, Color("#8fa3b7"), _font_bold))
	var val := _label(weapon_name, 9, Color("#fff1e2"), _font_bold)
	val.clip_text = true
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(val)
	_loadout_chip_labels[label_key] = val
	return p


# ===========================================================================
# Données dynamiques
# ===========================================================================
func _stat_value(key: String) -> int:
	var stats_v: Variant = ProfileStore.get_value("stats", {})
	if stats_v is Dictionary:
		return int((stats_v as Dictionary).get(key, 0))
	return 0


func _rebuild_daily_rows() -> void:
	if _daily_list == null:
		return
	for child in _daily_list.get_children():
		_daily_list.remove_child(child)
		child.queue_free()
	var kills := _stat_value("kills")
	var wins := _stat_value("wins")
	var rows := [
		{"name": "DAILY_1_NAME", "cur": mini(kills, 10), "max": 10, "xp": 150},
		{"name": "DAILY_2_NAME", "cur": mini(wins, 1), "max": 1, "xp": 200},
		{"name": "DAILY_3_NAME", "cur": 0, "max": 1, "xp": 50},
	]
	for r_v in rows:
		var r: Dictionary = r_v
		var row := _panel(Color(1.0, 1.0, 1.0, 0.035), Color(1.0, 1.0, 1.0, 0.08), 1, 6, 8.0, 6.0)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var ico := _panel(Color(1.0, 0.54, 0.16, 0.16), Color(1.0, 0.54, 0.16, 0.30), 1, 10, 0.0, 0.0)
		ico.custom_minimum_size = Vector2(20.0, 20.0)
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.add_child(_label("✧", 10, Color("#ffd6ad"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER))
		hb.add_child(ico)
		var main := VBoxContainer.new()
		main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		main.add_theme_constant_override("separation", 2)
		hb.add_child(main)
		main.add_child(_tr_label(str(r["name"]), 9, Color("#f1f6fb"), _font_bold, HORIZONTAL_ALIGNMENT_LEFT, false))
		var cur := int(r["cur"])
		var mx := int(r["max"])
		var bar_bg := ColorRect.new()
		bar_bg.color = Color(1.0, 1.0, 1.0, 0.10)
		bar_bg.custom_minimum_size = Vector2(0.0, 3.0)
		bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		main.add_child(bar_bg)
		var fill := ColorRect.new()
		fill.color = COL_ACCENT
		fill.anchor_bottom = 1.0
		fill.anchor_right = clampf(float(cur) / float(mx), 0.04, 1.0)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_bg.add_child(fill)
		var rw := VBoxContainer.new()
		rw.alignment = BoxContainer.ALIGNMENT_CENTER
		rw.add_theme_constant_override("separation", 0)
		hb.add_child(rw)
		rw.add_child(_label("%d/%d" % [cur, mx], 7, Color("#7f92a5"), _font_bold, HORIZONTAL_ALIGNMENT_RIGHT))
		rw.add_child(_label("+%d XP" % int(r["xp"]), 8, COL_ACCENT_SOFT, _font_bold, HORIZONTAL_ALIGNMENT_RIGHT))
		_daily_list.add_child(row)


func _refresh_quest() -> void:
	var kills := _stat_value("kills")
	if _quest_fill != null and _quest_fill.get_parent() != null:
		_quest_fill.anchor_right = clampf(float(kills) / 10.0, 0.04, 1.0)


func _refresh_player_info() -> void:
	var name_s := ProfileStore.active_name()
	if name_s == "":
		name_s = "Player"
	_player_name_label.text = name_s.to_upper()
	var level := int(ProfileStore.get_value("level", 1))
	_level_label.text = str(TranslationServer.translate("LOBBY_LVL")) % level
	var xp := int(ProfileStore.get_value("xp", 0))
	_xp_bar.value = float(xp % 1000)
	_credits_label.text = "%d" % int(ProfileStore.get_value("credits", 0))
	_avatar_label.text = name_s.substr(0, 2).to_upper()
	_refresh_lobby_loadout()
	_refresh_lobby_level()


func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	_refresh_gamepad_badge()


## Texte du badge manette selon les manettes connectées (nom du modèle).
func _gamepad_badge_text(names: Array) -> String:
	if names.is_empty():
		return "🎮 " + tr("LOBBY_GP_NONE")
	var first_name := str(names[0]).strip_edges()
	if first_name == "":
		first_name = tr("LOBBY_GP_GENERIC")
	var text := tr("LOBBY_GP_CONNECTED") % first_name
	if names.size() > 1:
		text += " (+%d)" % (names.size() - 1)
	return "🎮 " + text


func _refresh_gamepad_badge() -> void:
	if _gp_badge_label == null:
		return
	var names: Array = []
	for dev_v in Input.get_connected_joypads():
		var dev := int(dev_v)
		var nm := Input.get_joy_name(dev)
		names.append(nm)
	_gp_badge_label.text = _gamepad_badge_text(names)
	_gp_badge_label.add_theme_color_override("font_color",
		Color("#8fe08f") if not names.is_empty() else Color("#9db4c9"))


func _select_map(map_id: String) -> void:
	if not MAP_INFO.has(map_id):
		return
	_maps_selected = map_id
	var info: Dictionary = MAP_INFO[map_id]
	_map_card_name.text = tr(str(info["name"]))
	_map_card_desc.text = tr(str(info["desc"]))
	for i in range(MAP_ORDER.size()):
		if i < _map_dots.size():
			var dot := _map_dots[i] as Label
			dot.add_theme_color_override("font_color",
				COL_ACCENT if str(MAP_ORDER[i]) == map_id else Color(1.0, 1.0, 1.0, 0.22))
	for id_v in _map_thumb_buttons:
		var id := str(id_v)
		var btn := _map_thumb_buttons[id_v] as Button
		if btn == null:
			continue
		var active := id == map_id
		btn.add_theme_stylebox_override("normal", _sb(Color("#140c07"),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.16), 2, 6))
	_update_rotation_texts()


func _update_rotation_texts() -> void:
	if _rotation_map_label != null and MAP_INFO.has(_maps_selected):
		_rotation_map_label.text = tr(str((MAP_INFO[_maps_selected] as Dictionary)["name"]))
	if _rotation_count_label != null:
		var secs := maxi(0, int(ceil(_rotation_left)))
		_rotation_count_label.text = "%02d:%02d" % [secs / 60, secs % 60]


# ===========================================================================
# Navigation / onglets
# ===========================================================================
func _on_nav_pressed(tab_id: String) -> void:
	if not _mouse_mode and _nav_buttons.has(tab_id):
		var btn := _nav_buttons[tab_id] as Button
		if btn != null:
			btn.grab_focus()
	_show_tab(tab_id)


## Onglets parcourus par LT / RT, dans l'ordre du lobby web : LOBBY → … → PROFIL →
## RÉGLAGES (RT depuis PROFIL atteint donc les Paramètres). Pour éviter que LT
## depuis LOBBY ne rouvre le panneau juste après B, le bouclage arrière saute
## RÉGLAGES (LOBBY --LT--> PROFIL). Dans les Paramètres, LT/RT gèrent les onglets
## internes du panneau (SettingsPanel._input).
const PARENT_TABS := ["play", "loadout", "operators", "customize", "pass", "challenges", "shop", "profile", "settings"]


## Change d'onglet avec LT (-1) / RT (+1).
func _cycle_tab(dir: int) -> void:
	var ids: Array = PARENT_TABS
	var idx := ids.find(_active_tab)
	if idx < 0:
		idx = 0
	var next_idx := (idx + dir + ids.size()) % ids.size()
	if dir < 0 and str(ids[next_idx]) == "settings":
		# Bouclage arrière vers RÉGLAGES interdit (rouvrirait le panneau après B).
		next_idx = (next_idx - 1 + ids.size()) % ids.size()
	var target := str(ids[next_idx])
	_show_tab(target)
	if target != "settings" and not _mouse_mode and _nav_buttons.has(target):
		var btn := _nav_buttons[target] as Button
		if btn != null:
			btn.grab_focus()


func _show_tab(tab_id: String, move_focus: bool = true) -> void:
	if _profile_menu_open:
		_close_profile_menu(false)
	var prev_tab := _active_tab
	_active_tab = tab_id
	if tab_id == "loadout" and prev_tab != "loadout":
		_loadout_edit_slot = ""
		_loadout_view_weapon = ""
		_loadout_view_slot = ""
		_loadout_active_index = ProfileStore.active_loadout_index()
	_style_nav_buttons()
	if tab_id == "settings":
		_play_root.visible = false
		_sub_root.visible = false
		_settings_host.visible = true
		_settings_panel.open()
		if _mouse_mode:
			get_viewport().gui_release_focus.call_deferred()
		return
	_settings_host.visible = false
	if tab_id == "play":
		_play_root.visible = true
		_sub_root.visible = false
		_refresh_player_info()
		_rebuild_daily_rows()
		_refresh_quest()
		_update_rotation_texts()
		_fade_in_ctrl(_play_root)
	else:
		_play_root.visible = false
		_sub_root.visible = true
		_build_sub_tab(tab_id)
		_fade_in_ctrl(_sub_root)
		if move_focus and _sub_back != null:
			_sub_back.focus_neighbor_top = _sub_back.get_path_to(_nav_buttons[tab_id])
	_wire_top_nav_focus()


## Fondu d'apparition subtil d'un onglet / panneau du lobby.
func _fade_in_ctrl(ctrl: Control, duration: float = 0.16) -> void:
	if ctrl == null:
		return
	ctrl.modulate.a = 0.0
	var tw := ctrl.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(ctrl, "modulate:a", 1.0, duration)


func _wire_top_nav_focus() -> void:
	var nav_ids: Array = []
	for t in NAV_TABS:
		nav_ids.append(str((t as Dictionary)["id"]))
	for i in range(nav_ids.size()):
		var btn := _nav_buttons[nav_ids[i]] as Button
		if btn == null:
			continue
		# Gauche/droite déplacent le focus sur la barre (sans changer d'onglet,
		# A pour ouvrir l'onglet focalisé — comme le lobby web). LT/RT parcourent
		# directement les onglets principaux.
		var prev_id := str(nav_ids[(i - 1 + nav_ids.size()) % nav_ids.size()])
		var next_id := str(nav_ids[(i + 1) % nav_ids.size()])
		btn.focus_neighbor_left = btn.get_path_to(_nav_buttons[prev_id])
		btn.focus_neighbor_right = btn.get_path_to(_nav_buttons[next_id])
		var target: Control = _training_button
		if _active_tab == "settings":
			target = _settings_panel._first_slider as Control
			if target == null:
				target = _settings_panel._back_button as Control
		elif _active_tab == "loadout":
			target = _loadout_active_slot_control()
		elif _active_tab != "play":
			target = _sub_back
		if target != null:
			btn.focus_neighbor_bottom = btn.get_path_to(target)
	# Chip Profil cliquable : s'insère dans la barre après le dernier onglet.
	if _profile_button != null and not nav_ids.is_empty():
		var first_btn := _nav_buttons[str(nav_ids[0])] as Button
		var last_btn := _nav_buttons[str(nav_ids[nav_ids.size() - 1])] as Button
		if first_btn != null:
			_profile_button.focus_neighbor_right = _profile_button.get_path_to(first_btn)
			first_btn.focus_neighbor_left = first_btn.get_path_to(_profile_button)
		if last_btn != null:
			_profile_button.focus_neighbor_left = _profile_button.get_path_to(last_btn)
			last_btn.focus_neighbor_right = last_btn.get_path_to(_profile_button)
		var below_profile: Control = _training_button
		if _active_tab == "settings":
			below_profile = _settings_panel._first_slider as Control
			if below_profile == null:
				below_profile = _settings_panel._back_button as Control
		elif _active_tab == "loadout":
			below_profile = _loadout_active_slot_control()
		elif _active_tab != "play":
			below_profile = _sub_back
		if below_profile != null:
			_profile_button.focus_neighbor_bottom = _profile_button.get_path_to(below_profile)
	if _training_button != null:
		_training_button.focus_neighbor_top = _training_button.get_path_to(_nav_buttons["play"])
		if _sable_button != null and _active_tab == "play":
			_training_button.focus_neighbor_bottom = _training_button.get_path_to(_sable_button)
			_sable_button.focus_neighbor_top = _sable_button.get_path_to(_training_button)
			_sable_button.focus_neighbor_bottom = _sable_button.get_path_to(_map_thumb_buttons["sable"])
		else:
			_training_button.focus_neighbor_bottom = _training_button.get_path_to(_map_thumb_buttons["sable"])
	if _active_tab == "loadout":
		_wire_loadout_focus()


func _build_sub_tab(tab_id: String) -> void:
	for child in _sub_content.get_children():
		_sub_content.remove_child(child)
		child.queue_free()
	_sub_status_label.text = ""
	var info: Dictionary = SUB_INFO.get(tab_id, {})
	var title_key := str(info.get("title", "LOBBY_SUB_SOON"))
	var desc_key := str(info.get("desc", "LOBBY_SUB_SOON"))
	_sub_title.text = tr(title_key)
	var desc := _tr_label(desc_key, 10, COL_MUTED, _font_regular, HORIZONTAL_ALIGNMENT_LEFT, false)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_content.add_child(desc)
	if tab_id == "profile":
		_build_profile_tab()
	elif tab_id == "challenges":
		_build_challenges_tab()
	elif tab_id == "loadout":
		_build_loadout_tab()
	else:
		var card := _glass(18.0, 16.0)
		_sub_content.add_child(card)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)
		var soon := _label(tr("LOBBY_SUB_SOON"), 16, COL_ACCENT_SOFT, _font_black)
		vb.add_child(soon)
		var line := _label(tr(desc_key), 10, COL_MUTED, _font_regular)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(line)
	_schedule_sub_scroll_update()


## Masque la barre de défilement quand le contenu tient ou ne dépasse que de
## quelques pixels (évite un ascenseur parasite qui ne bouge que de 3-4 px).
func _update_sub_scroll_mode() -> void:
	if _sub_scroll == null or _sub_content == null:
		return
	var view_h := _sub_scroll.size.y
	if view_h <= 1.0:
		return
	var overflow := _sub_content.get_combined_minimum_size().y - view_h
	if overflow <= 32.0:
		if _sub_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_SHOW_NEVER:
			_sub_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
			_sub_scroll.scroll_vertical = 0
	else:
		if _sub_scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_AUTO:
			_sub_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO


func _schedule_sub_scroll_update() -> void:
	_update_sub_scroll_mode.call_deferred()
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree() and _sub_scroll != null:
		_update_sub_scroll_mode()


# ===========================================================================
# Onglet ARMES & LOADOUTS (5 loadouts façon Warzone, persistés dans ProfileStore)
# ===========================================================================
const LOADOUT_SLOT_KEYS := ["primary", "secondary", "lethal", "tactical", "plates", "perk"]
const LOADOUT_SLOT_LABEL_KEYS := {
	"primary": "LOADOUT_SLOT_PRIMARY",
	"secondary": "LOADOUT_SLOT_SECONDARY",
	"lethal": "LOADOUT_SLOT_LETHAL",
	"tactical": "LOADOUT_SLOT_TACTICAL",
	"plates": "LOADOUT_SLOT_PLATES",
	"perk": "LOADOUT_SLOT_PERK",
}


func _on_lobby_edit_loadout() -> void:
	_show_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("slot", str(ProfileStore.active_loadout_index()))


## Contrôle de focus pour l'entrée dans l'onglet ARMES : loadout actif (ou RETOUR).
func _loadout_active_slot_control() -> Control:
	if _loadout_slot_buttons.is_empty():
		return _sub_back as Control
	var i := clampi(_loadout_active_index, 0, _loadout_slot_buttons.size() - 1)
	return _loadout_slot_buttons[i] as Control


## Contrôle focalisé par défaut dans l'onglet ARMES selon la page affichée.
func _loadout_default_focus_control() -> Control:
	if _loadout_edit_slot != "":
		if _loadout_picker_default_focus != null and is_instance_valid(_loadout_picker_default_focus):
			return _loadout_picker_default_focus
		if not _loadout_option_list.is_empty():
			return _loadout_option_list[0] as Control
	if _loadout_view_weapon != "" and _loadout_view_back_btn != null:
		return _loadout_view_back_btn as Control
	return _loadout_active_slot_control()


func _refresh_lobby_loadout() -> void:
	if _loadout_chip_labels.is_empty():
		return
	var lo := ProfileStore.get_active_loadout()
	var weapons: Dictionary = GameSettings.weapons()
	for role in ["primary", "secondary"]:
		var key := "LOBBY_PRIMARY" if role == "primary" else "LOBBY_SECONDARY"
		var lbl := _loadout_chip_labels.get(key) as Label
		if lbl != null:
			lbl.text = _loadout_weapon_name(lo, role, weapons, "—")
	# Équipement : létal · tactique · plaques
	var parts: Array = []
	var lv: Variant = lo.get("lethal", null)
	var lid := str(lv) if lv is String else ""
	if ExplosivesData.is_valid_lethal(lid):
		parts.append(tr(ExplosivesData.short_key(lid)))
	var tv: Variant = lo.get("tactical", null)
	var tid := str(tv) if tv is String else ""
	if ExplosivesData.is_valid_tactical(tid):
		parts.append(tr(ExplosivesData.short_key(tid)))
	var plates := int(clampi(int(lo.get("plates", 0)), 0, 3))
	if plates > 0:
		parts.append(tr("LOBBY_PLATES_SHORT") % plates)
	var eq_lbl := _loadout_chip_labels.get("LOBBY_EQUIPMENT") as Label
	if eq_lbl != null:
		eq_lbl.text = " · ".join(PackedStringArray(parts)) if not parts.is_empty() else "—"
	var perk_lbl := _loadout_chip_labels.get("LOBBY_PERK") as Label
	if perk_lbl != null:
		var pdef := ProfileStore.perk_def(str(lo.get("perk", "none")))
		perk_lbl.text = tr(str(pdef.get("label", "PERK_NONE")))
	_refresh_lobby_operator_weapons()


func _loadout_weapon_name(lo: Dictionary, role: String, weapons: Dictionary, fallback: String) -> String:
	var wid := ProfileStore.loadout_weapon(lo, role)
	if wid != "" and weapons.has(wid):
		return str((weapons[wid] as Dictionary).get("name", wid))
	return fallback


func _weapon_category_key(w: Dictionary) -> String:
	if str(w.get("family", "")) == "revolver":
		return "LOADOUT_CAT_REVOLVER"
	match str(w.get("category", "")):
		"rifle":
			return "LOADOUT_CAT_RIFLE"
		"smg":
			return "LOADOUT_CAT_SMG"
		"pistol":
			return "LOADOUT_CAT_PISTOL"
		"shotgun":
			return "LOADOUT_CAT_BREAK" if str(w.get("reload_mode", "")) == "break" else "LOADOUT_CAT_SHOTGUN"
		"sniper":
			return "LOADOUT_CAT_SNIPER"
		"melee":
			return "LOADOUT_CAT_MELEE"
	return "LOADOUT_CAT_DEFAULT"


func _lethal_label_key(id: String) -> String:
	return ExplosivesData.label_key(id) if ExplosivesData.is_valid_lethal(id) else "LOADOUT_NONE"


func _lethal_desc_key(id: String) -> String:
	return ExplosivesData.desc_key(id) if ExplosivesData.is_valid_lethal(id) else "LOADOUT_LETHAL_NONE_DESC"


func _tactical_label_key(id: String) -> String:
	return ExplosivesData.label_key(id) if ExplosivesData.is_valid_tactical(id) else "LOADOUT_NONE"


func _tactical_desc_key(id: String) -> String:
	return ExplosivesData.desc_key(id) if ExplosivesData.is_valid_tactical(id) else "LOADOUT_TACTICAL_NONE_DESC"


func _weapon_rpm(w: Dictionary) -> int:
	var fr := float(w.get("fire_rate", 0.0))
	return roundi(60.0 / fr) if fr > 0.0001 else 0


## Résumé compact des caractéristiques pour les cartes du sélecteur.
func _weapon_short_stats(w: Dictionary) -> String:
	return "%s · %d dmg · %d rpm · %d/%d · %d m" % [
		tr(_weapon_category_key(w)),
		roundi(float(w.get("damage", 0.0))),
		_weapon_rpm(w),
		int(w.get("mag_size", 0)),
		int(w.get("reserve_ammo", 0)),
		roundi(float(w.get("range", 0.0))),
	]


func _loadout_slot_button(index: int, lo: Dictionary, weapons: Dictionary, active: bool) -> Button:
	var btn := Button.new()
	btn.name = "LoadoutSlot%d" % (index + 1)
	btn.focus_mode = Control.FOCUS_ALL
	btn.custom_minimum_size = Vector2(226.0, 48.0)
	btn.add_theme_stylebox_override("normal",
		_sb(Color(1.0, 0.54, 0.16, 0.14) if active else Color(1.0, 1.0, 1.0, 0.035),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.10), 2 if active else 1, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("hover",
		_sb(Color(1.0, 0.54, 0.16, 0.16), COL_ACCENT, 1, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("pressed",
		_sb(Color(1.0, 0.54, 0.16, 0.22), COL_ACCENT, 2, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("focus",
		_focus_glow_sb(Color(1.0, 0.54, 0.16, 0.14), 6, 0.0, 0.0))
	btn.pressed.connect(_on_loadout_slot_pressed.bind(index))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	hb.anchor_left = 0.0
	hb.anchor_top = 0.0
	hb.anchor_right = 1.0
	hb.anchor_bottom = 1.0
	hb.offset_left = 10.0
	hb.offset_top = 4.0
	hb.offset_right = -8.0
	hb.offset_bottom = -4.0
	var num := _label(str(index + 1), 12, COL_ACCENT if active else COL_MUTED, _font_black, HORIZONTAL_ALIGNMENT_CENTER)
	num.custom_minimum_size = Vector2(18.0, 0.0)
	hb.add_child(num)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var lname := str(lo.get("name", "Loadout %d" % (index + 1)))
	vb.add_child(_label(lname, 10, Color("#fff8f2"), _font_bold))
	var p_name := _loadout_weapon_name(lo, "primary", weapons, "—")
	var s_name := _loadout_weapon_name(lo, "secondary", weapons, "—")
	var sub := _label("%s · %s" % [p_name, s_name], 8, COL_ACCENT_SOFT if active else COL_MUTED, _font_regular)
	sub.clip_text = true
	vb.add_child(sub)
	_loadout_slot_buttons.append(btn)
	return btn


func _loadout_option_button(slot_key: String, value_key: String, name_text: String, sub_text: String,
		active: bool, disabled: bool, desc_text: String = "", thumb_weapon: Dictionary = {}) -> Button:
	var has_thumb := not thumb_weapon.is_empty()
	var btn := Button.new()
	btn.name = "LoadoutOpt_%s_%s" % [slot_key, value_key if value_key != "" else "none"]
	btn.set_meta("value_key", value_key)
	btn.focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
	btn.disabled = disabled
	btn.custom_minimum_size = Vector2(0.0, 150.0 if has_thumb else (62.0 if desc_text != "" else 42.0))
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal",
		_sb(Color(1.0, 0.54, 0.16, 0.12) if active else Color(1.0, 1.0, 1.0, 0.04),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.10), 2 if active else 1, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("hover",
		_sb(Color(1.0, 0.54, 0.16, 0.16), COL_ACCENT, 1, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("pressed",
		_sb(Color(1.0, 0.54, 0.16, 0.22), COL_ACCENT, 2, 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("focus",
		_focus_glow_sb(Color(1.0, 0.54, 0.16, 0.14), 6, 0.0, 0.0))
	btn.add_theme_stylebox_override("disabled",
		_sb(Color(1.0, 1.0, 1.0, 0.025), Color(1.0, 1.0, 1.0, 0.06), 1, 6, 0.0, 0.0))
	btn.pressed.connect(_on_loadout_option_pressed.bind(slot_key, value_key))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 1)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(vb)
	vb.anchor_left = 0.0
	vb.anchor_top = 0.0
	vb.anchor_right = 1.0
	vb.anchor_bottom = 1.0
	vb.offset_left = 7.0
	vb.offset_top = 5.0
	vb.offset_right = -7.0
	vb.offset_bottom = -5.0
	if has_thumb:
		var thumb := _build_weapon_preview(thumb_weapon, 84.0, false, true)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if disabled:
			thumb.modulate = Color(1.0, 1.0, 1.0, 0.35)
		vb.add_child(thumb)
	var nm := _label(name_text, 10, Color("#6c7885") if disabled else Color("#fff8f2"), _font_bold)
	nm.clip_text = true
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(nm)
	var sb_lbl := _label(sub_text, 8, Color("#5d6874") if disabled else (COL_ACCENT_SOFT if active else COL_MUTED), _font_regular)
	sb_lbl.clip_text = true
	sb_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(sb_lbl)
	if desc_text != "":
		var d_lbl := _label(desc_text, 8, Color("#3f4852") if disabled else Color(0.62, 0.68, 0.74, 0.9), _font_regular)
		d_lbl.clip_text = true
		d_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_child(d_lbl)
	_loadout_option_buttons[value_key] = btn
	_loadout_option_list.append(btn)
	return btn


func _build_loadout_tab() -> void:
	_loadout_slot_buttons.clear()
	_loadout_card_buttons.clear()
	_loadout_card_change_buttons.clear()
	_loadout_option_buttons.clear()
	_loadout_option_list.clear()
	_loadout_editor_first_ctrl = null
	_loadout_view_back_btn = null
	_loadout_view_change_btn = null
	_loadout_picker_default_focus = null
	_loadout_picker_close_btn = null
	_loadout_view_tab_buttons.clear()
	_preview_viewport = null
	_preview_root = null
	_preview_camera = null
	_preview_dragging = false
	var weapons: Dictionary = GameSettings.weapons()
	var active_idx := ProfileStore.active_loadout_index()
	_loadout_active_index = active_idx
	if _loadout_edit_slot != "" and not LOADOUT_SLOT_KEYS.has(_loadout_edit_slot):
		_loadout_edit_slot = ""
	if _loadout_view_weapon != "" and not weapons.has(_loadout_view_weapon):
		_loadout_view_weapon = ""
		_loadout_view_slot = ""
	var layout := HBoxContainer.new()
	layout.name = "LoadoutLayout"
	layout.add_theme_constant_override("separation", 14)
	_sub_content.add_child(layout)

	# Colonne gauche : les 5 loadouts
	var side := VBoxContainer.new()
	side.name = "LoadoutSide"
	side.custom_minimum_size = Vector2(226.0, 0.0)
	side.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_theme_constant_override("separation", 6)
	layout.add_child(side)
	side.add_child(_kicker("LOADOUT_SIDE_TITLE", false))
	for i in range(ProfileStore.LOADOUT_SLOT_COUNT):
		side.add_child(_loadout_slot_button(i, ProfileStore.get_loadout(i), weapons, i == active_idx))

	# Colonne droite : une seule page à la fois (loadout / sélecteur / fiche arme).
	var editor := VBoxContainer.new()
	editor.name = "LoadoutEditor"
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_theme_constant_override("separation", 8)
	layout.add_child(editor)
	var lo := ProfileStore.get_loadout(active_idx)
	if _loadout_edit_slot != "":
		_build_loadout_picker_page(editor, lo, weapons, _loadout_edit_slot)
	elif _loadout_view_weapon != "":
		_build_loadout_weapon_page(editor, lo, weapons)
	else:
		_build_loadout_overview(editor, lo, weapons, active_idx)
	_wire_loadout_focus()


## Carte de la page d'ensemble : en-tête (libellé + CHANGER), bouton corps
## (vignette 3D de l'arme ou valeur, sous-titre, finition, pied VOIR EN 3D / MODIFIER).
## Petite fiche pseudo-arme pour afficher le GLB d'un équipement dans les aperçus.
func _equipment_preview_data(id: String) -> Dictionary:
	var mp := ExplosivesData.model_path(id)
	if mp == "":
		return {}
	return {"id": "equip_" + id, "model": mp, "category": "pistol", "family": "grenade"}


func _loadout_overview_card(card_key: String, label_key: String, value_text: String, sub_text: String,
		footer_key: String, weapon: Dictionary = {}, desc_text: String = "",
		thumb_data: Dictionary = {}) -> PanelContainer:
	var panel := _panel(Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.93),
		Color(1.0, 0.54, 0.16, 0.28), 1, 7, 8.0, 6.0)
	panel.name = "LoadoutCardPanel_" + card_key
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(136.0, 188.0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.custom_minimum_size = Vector2(0.0, 20.0)
	vb.add_child(head)
	var lbl := _label(tr(label_key), 7, COL_MUTED, _font_bold)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.clip_text = true
	head.add_child(lbl)
	if not weapon.is_empty():
		var ch_btn := _button(tr("LOADOUT_CARD_CHANGE"), _on_loadout_card_change.bind(card_key),
			Vector2(58.0, 20.0), 6)
		ch_btn.name = "LoadoutChange_" + card_key
		ch_btn.focus_mode = Control.FOCUS_ALL
		ch_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(ch_btn)
		_loadout_card_change_buttons[card_key] = ch_btn
	var body := Button.new()
	body.name = "LoadoutCard_" + card_key
	body.focus_mode = Control.FOCUS_ALL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.custom_minimum_size = Vector2(0.0, 148.0)
	body.add_theme_stylebox_override("normal", _sb(Color.TRANSPARENT, Color.TRANSPARENT, 0, 5, 0.0, 0.0))
	body.add_theme_stylebox_override("hover",
		_sb(Color(1.0, 0.54, 0.16, 0.08), Color(1.0, 0.54, 0.16, 0.5), 1, 5, 0.0, 0.0))
	body.add_theme_stylebox_override("pressed",
		_sb(Color(1.0, 0.54, 0.16, 0.14), COL_ACCENT, 1, 5, 0.0, 0.0))
	body.add_theme_stylebox_override("focus", _focus_glow_sb(Color(1.0, 0.54, 0.16, 0.10), 5, 0.0, 0.0))
	body.pressed.connect(_on_loadout_card_pressed.bind(card_key))
	vb.add_child(body)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 1)
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(bvb)
	bvb.anchor_left = 0.0
	bvb.anchor_top = 0.0
	bvb.anchor_right = 1.0
	bvb.anchor_bottom = 1.0
	bvb.offset_left = 2.0
	bvb.offset_top = 1.0
	bvb.offset_right = -2.0
	bvb.offset_bottom = -1.0
	var thumb_src: Dictionary = weapon if not weapon.is_empty() else thumb_data
	if not thumb_src.is_empty():
		var thumb := _build_weapon_preview(thumb_src, 68.0, false, true)
		thumb.name = "WeaponThumb"
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(thumb)
	else:
		# Même hauteur réservée que les vignettes 3D pour aligner toutes les valeurs.
		var spacer := Control.new()
		spacer.custom_minimum_size = Vector2(0.0, 68.0)
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(spacer)
	var val_lbl := _label(value_text, 12, Color("#fff8f2"), _font_black)
	val_lbl.clip_text = true
	bvb.add_child(val_lbl)
	var sub_lbl := _label(sub_text, 7, COL_MUTED, _font_regular)
	sub_lbl.clip_text = true
	bvb.add_child(sub_lbl)
	if not weapon.is_empty():
		var fin := _label(tr("LOADOUT_FINISH_STANDARD"), 7, COL_ACCENT_SOFT, _font_bold)
		fin.clip_text = true
		bvb.add_child(fin)
	var grow := Control.new()
	grow.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.add_child(grow)
	var footer := _label(tr(footer_key), 7, COL_ACCENT_LIGHT, _font_bold)
	footer.clip_text = true
	bvb.add_child(footer)
	_loadout_card_buttons[card_key] = body
	return panel


## Page 1 : vue d'ensemble du loadout actif (6 cartes sur une rangée, façon web).
func _build_loadout_overview(editor: VBoxContainer, lo: Dictionary, weapons: Dictionary, active_idx: int) -> void:
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	editor.add_child(head)
	var lname := str(lo.get("name", "Loadout %d" % (active_idx + 1)))
	head.add_child(_label("LOADOUT %d — %s" % [active_idx + 1, lname], 12, Color("#fff8f2"), _font_black))
	var hint := _label(tr("LOADOUT_HINT"), 8, COL_MUTED, _font_regular)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(hint)
	var row := HBoxContainer.new()
	row.name = "LoadoutGrid"
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_child(row)

	for role in ["primary", "secondary"]:
		var wid := ProfileStore.loadout_weapon(lo, role)
		var w: Dictionary = weapons.get(wid, {}) if wid != "" else {}
		var value_text := tr("LOADOUT_WEAPON_NONE")
		var sub_text := tr("LOADOUT_PRIMARY_EMPTY") if role == "primary" else tr("LOADOUT_SECONDARY_DEFAULT")
		var footer := "LOADOUT_EDIT_SHORT"
		var desc_text := ""
		if not w.is_empty():
			value_text = str(w.get("name", wid))
			sub_text = tr(_weapon_category_key(w))
			footer = "LOADOUT_CARD_VIEW_3D"
			desc_text = GameData.localized_weapon_desc(w)
		row.add_child(_loadout_overview_card(role, str(LOADOUT_SLOT_LABEL_KEYS[role]), value_text, sub_text,
			footer, w, desc_text))
	var lethal_v: Variant = lo.get("lethal", null)
	var lethal_id := str(lethal_v) if lethal_v is String else ""
	row.add_child(_loadout_overview_card("lethal", "LOADOUT_SLOT_LETHAL", tr(_lethal_label_key(lethal_id)),
		tr(_lethal_desc_key(lethal_id)), "LOADOUT_EDIT_SHORT", {}, "",
		_equipment_preview_data(lethal_id) if ExplosivesData.is_valid_lethal(lethal_id) else {}))
	var tact_v: Variant = lo.get("tactical", null)
	var tact_id := str(tact_v) if tact_v is String else ""
	row.add_child(_loadout_overview_card("tactical", "LOADOUT_SLOT_TACTICAL", tr(_tactical_label_key(tact_id)),
		tr(_tactical_desc_key(tact_id)), "LOADOUT_EDIT_SHORT", {}, "",
		_equipment_preview_data(tact_id) if ExplosivesData.is_valid_tactical(tact_id) else {}))
	var plates := int(clampi(int(lo.get("plates", 0)), 0, 3))
	row.add_child(_loadout_overview_card("plates", "LOADOUT_SLOT_PLATES",
		tr("LOADOUT_PLATES_VALUE") % plates, tr("LOADOUT_PLATES_DESC"), "LOADOUT_EDIT_SHORT"))
	var perk_def := ProfileStore.perk_def(str(lo.get("perk", "none")))
	row.add_child(_loadout_overview_card("perk", "LOADOUT_SLOT_PERK", tr(str(perk_def.get("label", "PERK_NONE"))),
		tr(str(perk_def.get("desc", "PERK_NONE_DESC"))), "LOADOUT_EDIT_SHORT"))
	_loadout_editor_first_ctrl = _loadout_card_buttons.get("primary") as Control


## Page 2 : sélecteur d'emplacement (page dédiée : grille de cartes avec vignettes 3D).
func _build_loadout_picker_page(editor: VBoxContainer, lo: Dictionary, weapons: Dictionary, edit: String) -> void:
	var page := _panel(Color(10.0 / 255.0, 7.0 / 255.0, 5.0 / 255.0, 0.93),
		Color(1.0, 0.54, 0.16, 0.42), 1, 7, 11.0, 9.0)
	page.name = "LoadoutPickerPage"
	editor.add_child(page)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 8)
	page.add_child(pvb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	pvb.add_child(head)
	var title := _label(tr("LOADOUT_PICKER_TITLE") % tr(str(LOADOUT_SLOT_LABEL_KEYS.get(edit, "LOADOUT_SLOT_PRIMARY"))),
		11, COL_ACCENT_LIGHT, _font_bold)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close_btn := _button(tr("LOADOUT_PICKER_CLOSE"), _on_loadout_picker_close, Vector2(102.0, 26.0), 8)
	close_btn.name = "LoadoutPickerClose"
	head.add_child(close_btn)
	_loadout_picker_close_btn = close_btn
	var grid := GridContainer.new()
	grid.name = "LoadoutOptions"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pvb.add_child(grid)

	var cur_key := ""
	if edit == "primary" or edit == "secondary":
		var cur := ProfileStore.loadout_weapon(lo, edit)
		cur_key = cur
		grid.add_child(_loadout_option_button(edit, "", tr("LOADOUT_WEAPON_NONE"),
			tr("LOADOUT_PRIMARY_EMPTY") if edit == "primary" else tr("LOADOUT_SECONDARY_DEFAULT"),
			cur == "", false))
		for wid_v in GameData.weapon_ids():
			var wid := str(wid_v)
			if not ProfileStore.can_equip_loadout_role(wid, edit):
				continue
			var w: Dictionary = weapons.get(wid, {})
			if w.is_empty():
				continue
			var unlocked := ProfileStore.weapon_unlocked(wid)
			var sub_text := _weapon_short_stats(w)
			if not unlocked:
				sub_text = "%s · %s" % [tr(_weapon_category_key(w)),
					tr("LOADOUT_LOCK_LEVEL") % ProfileStore.weapon_unlock_level(wid)]
			grid.add_child(_loadout_option_button(edit, wid, str(w.get("name", wid)), sub_text,
				cur == wid, not unlocked, GameData.localized_weapon_desc(w), w))
	elif edit == "lethal":
		var lv: Variant = lo.get("lethal", null)
		var cur_l := str(lv) if lv is String else ""
		cur_key = cur_l
		for val_v in [""] + ExplosivesData.LETHAL_IDS:
			var val := str(val_v)
			var lkey := "LOADOUT_NONE" if val == "" else ExplosivesData.label_key(val)
			var dkey := "LOADOUT_LETHAL_NONE_DESC" if val == "" else ExplosivesData.desc_key(val)
			var gthumb: Dictionary = _equipment_preview_data(val) if val != "" else {}
			grid.add_child(_loadout_option_button(edit, val, tr(lkey), tr(dkey), cur_l == val, false, "", gthumb))
	elif edit == "tactical":
		var tv: Variant = lo.get("tactical", null)
		var cur_t := str(tv) if tv is String else ""
		cur_key = cur_t
		for val_v in [""] + ExplosivesData.TACTICAL_IDS:
			var val := str(val_v)
			var lkey := "LOADOUT_NONE" if val == "" else ExplosivesData.label_key(val)
			var dkey := "LOADOUT_TACTICAL_NONE_DESC" if val == "" else ExplosivesData.desc_key(val)
			var tthumb: Dictionary = _equipment_preview_data(val) if val != "" else {}
			grid.add_child(_loadout_option_button(edit, val, tr(lkey), tr(dkey), cur_t == val, false, "", tthumb))
	elif edit == "plates":
		var cur_p := int(clampi(int(lo.get("plates", 0)), 0, 3))
		cur_key = str(cur_p)
		for n in range(4):
			grid.add_child(_loadout_option_button(edit, str(n), str(n), tr("LOADOUT_PLATES_DESC"),
				cur_p == n, false))
	elif edit == "perk":
		var cur_pk := str(lo.get("perk", "none"))
		cur_key = cur_pk
		for p_v in ProfileStore.PERKS:
			var p: Dictionary = p_v
			var pid := str(p.get("id", "none"))
			var unlocked := ProfileStore.perk_unlocked(pid)
			var sub_text := tr(str(p.get("desc", ""))) if unlocked else tr("LOADOUT_LOCK_LEVEL") % int(p.get("unlock_level", 1))
			grid.add_child(_loadout_option_button(edit, pid, tr(str(p.get("label", pid))), sub_text,
				cur_pk == pid, not unlocked))
	# Focus manette par défaut : option actuellement équipée (ou première activable).
	_loadout_editor_first_ctrl = close_btn as Control
	_loadout_picker_default_focus = null
	for b_v in _loadout_option_list:
		var b := b_v as Button
		if b == null or b.disabled:
			continue
		if _loadout_picker_default_focus == null:
			_loadout_picker_default_focus = b as Control
		if str(b.get_meta("value_key", "")) == cur_key:
			_loadout_picker_default_focus = b as Control
			break
	if _loadout_picker_default_focus != null:
		_loadout_editor_first_ctrl = _loadout_picker_default_focus
	_wire_loadout_picker_focus(close_btn, 4)


## Navigation manette explicite dans la grille du sélecteur : saute les armes
## verrouillées, borde la grille vers le loadout (gauche), l'onglet ARMES (haut)
## et FERMER (droite/bas).
func _wire_loadout_picker_focus(close_btn: Button, cols: int) -> void:
	var cells: Array = []
	for i in range(_loadout_option_list.size()):
		var ob := _loadout_option_list[i] as Button
		if ob == null or ob.disabled:
			continue
		cells.append({"btn": ob, "col": i % cols, "row": i / cols})
	if cells.is_empty():
		return
	var top_ctrl := cells[0]["btn"] as Control
	var nav_btn := _nav_buttons.get("loadout") as Button
	for c_v in cells:
		var c: Dictionary = c_v
		var b := c["btn"] as Control
		var col := int(c["col"])
		var row := int(c["row"])
		var left_b: Control = b
		var right_b: Control = b
		for d_v in cells:
			var d: Dictionary = d_v
			if int(d["row"]) != row:
				continue
			if int(d["col"]) < col:
				left_b = d["btn"] as Control
			elif int(d["col"]) > col and right_b == b:
				right_b = d["btn"] as Control
		var up_b: Control = close_btn as Control
		if nav_btn != null:
			up_b = close_btn as Control
		var down_b: Control = close_btn as Control
		var up_row := -1
		var down_row := 999999
		for d_v in cells:
			var d: Dictionary = d_v
			var dr := int(d["row"])
			if dr < row and dr > up_row:
				up_row = dr
			if dr > row and dr < down_row:
				down_row = dr
		if up_row >= 0:
			up_b = _closest_in_row(cells, up_row, col)
		if down_row != 999999:
			down_b = _closest_in_row(cells, down_row, col)
		if col == 0:
			left_b = _loadout_active_slot_control()
		if right_b == b:
			right_b = close_btn as Control
		b.focus_neighbor_left = b.get_path_to(left_b)
		b.focus_neighbor_right = b.get_path_to(right_b)
		b.focus_neighbor_top = b.get_path_to(up_b)
		b.focus_neighbor_bottom = b.get_path_to(down_b)
	# FERMER : Gauche/Bas → première option, Haut → onglet ARMES, Droite → loadout
	close_btn.focus_neighbor_left = close_btn.get_path_to(top_ctrl)
	close_btn.focus_neighbor_bottom = close_btn.get_path_to(top_ctrl)
	if nav_btn != null:
		close_btn.focus_neighbor_top = close_btn.get_path_to(nav_btn)
	close_btn.focus_neighbor_right = close_btn.get_path_to(_loadout_active_slot_control())


func _closest_in_row(cells: Array, row: int, col: int) -> Control:
	var best: Control = null
	var best_d := 999999
	for c_v in cells:
		var c: Dictionary = c_v
		if int(c["row"]) != row:
			continue
		var d := absi(int(c["col"]) - col)
		if d < best_d:
			best_d = d
			best = c["btn"] as Control
	return best


## Page 3 : fiche arme façon Warzone (aperçu 3D interactif, caractéristiques,
## description en tête, panneau COMPOSANTS / CAMOS à droite).
func _build_loadout_weapon_page(editor: VBoxContainer, lo: Dictionary, weapons: Dictionary) -> void:
	var wid := _loadout_view_weapon
	if not weapons.has(wid):
		_loadout_view_weapon = ""
		return
	var w: Dictionary = weapons[wid]
	var unlocked := ProfileStore.weapon_unlocked(wid)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	editor.add_child(top)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 1)
	top.add_child(title_box)
	var slot_key := _loadout_view_slot if _loadout_view_slot != "" else ("primary" if int(w.get("slot", 1)) == 1 else "secondary")
	var slot_label := tr(str(LOADOUT_SLOT_LABEL_KEYS.get(slot_key, "LOADOUT_SLOT_PRIMARY")))
	var ammo := str(w.get("ammo_type", ""))
	var sub := "%s · %s" % [tr(_weapon_category_key(w)), slot_label]
	if ammo != "":
		sub += " · %s %s" % [tr("LOADOUT_SPEC_AMMO"), ammo]
	title_box.add_child(_label(sub.to_upper(), 8, COL_ACCENT_LIGHT, _font_bold))
	title_box.add_child(_label(str(w.get("name", wid)), 20, Color("#fff8f2"), _font_black))
	var desc := _label(GameData.localized_weapon_desc(w), 9, COL_MUTED, _font_regular)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_box.add_child(desc)
	if not unlocked:
		title_box.add_child(_label(tr("LOADOUT_LOCK_BANNER") % [ProfileStore.weapon_unlock_level(wid),
			int(ProfileStore.get_value("level", 1))], 9, Color("#ff9c7a"), _font_bold))
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	actions.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(actions)
	_loadout_view_back_btn = _button(tr("LOADOUT_VIEW_BACK"), _on_loadout_view_back, Vector2(174.0, 28.0), 7)
	_loadout_view_back_btn.name = "LoadoutWeaponBack"
	actions.add_child(_loadout_view_back_btn)
	_loadout_view_change_btn = _button(tr("LOADOUT_VIEW_CHANGE"), _on_loadout_weapon_change, Vector2(140.0, 28.0), 7)
	_loadout_view_change_btn.name = "LoadoutWeaponChange"
	actions.add_child(_loadout_view_change_btn)

	var main := HBoxContainer.new()
	main.name = "LoadoutWeaponMain"
	main.add_theme_constant_override("separation", 12)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_child(main)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 5)
	main.add_child(left)
	var stage := _panel(Color(8.0 / 255.0, 6.0 / 255.0, 4.0 / 255.0, 0.72), Color(1.0, 0.54, 0.16, 0.35), 1, 7, 0.0, 0.0)
	stage.name = "LoadoutWeaponStage"
	left.add_child(stage)
	stage.add_child(_build_weapon_preview(w, 196.0, true, false))
	left.add_child(_label(tr("LOADOUT_VIEW_3D_HINT"), 8, COL_MUTED, _font_regular, HORIZONTAL_ALIGNMENT_CENTER))
	var style_row := HBoxContainer.new()
	left.add_child(style_row)
	var st_l := _label(tr("LOADOUT_STYLE_LABEL"), 7, COL_MUTED, _font_bold)
	st_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style_row.add_child(st_l)
	style_row.add_child(_label(tr("LOADOUT_FINISH_STANDARD"), 8, COL_ACCENT_SOFT, _font_bold))
	left.add_child(_label(tr("LOADOUT_STATS_TITLE"), 8, COL_ACCENT_LIGHT, _font_bold))
	var dmg := float(w.get("damage", 0.0))
	var rpm := _weapon_rpm(w)
	var mob := maxf(float(w.get("move_speed_mult", 1.0)), 0.01)
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_DAMAGE"), dmg, 140.0, "%d" % roundi(dmg)))
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_RPM"), float(rpm), 700.0, tr("LOADOUT_STAT_RPM_VALUE") % rpm))
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_MAG"), float(w.get("mag_size", 0)), 35.0, "%d" % int(w.get("mag_size", 0))))
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_RESERVE"), float(w.get("reserve_ammo", 0)), 140.0, "%d" % int(w.get("reserve_ammo", 0))))
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_MOBILITY"), mob, 1.2, tr("LOADOUT_STAT_MOBILITY_VALUE") % roundi(mob * 100.0)))
	left.add_child(_loadout_stat_row(tr("LOADOUT_STAT_RANGE"), float(w.get("range", 0.0)), 500.0, tr("LOADOUT_STAT_RANGE_VALUE") % roundi(float(w.get("range", 0.0)))))
	var specs := HBoxContainer.new()
	specs.add_theme_constant_override("separation", 6)
	left.add_child(specs)
	specs.add_child(_loadout_spec_chip(tr("LOADOUT_SPEC_AMMO"), ammo if ammo != "" else "—"))
	specs.add_child(_loadout_spec_chip(tr("LOADOUT_SPEC_MODE"),
		tr("LOADOUT_MODE_AUTO") if bool(w.get("auto", false)) else tr("LOADOUT_MODE_SEMI")))
	specs.add_child(_loadout_spec_chip(tr("LOADOUT_SPEC_HEADSHOT"), "×%.1f" % float(w.get("headshot_mult", 1.0))))

	var panel := _panel(Color(12.0 / 255.0, 9.0 / 255.0, 6.0 / 255.0, 0.78),
		Color(1.0, 1.0, 1.0, 0.10), 1, 7, 10.0, 8.0)
	panel.name = "LoadoutWeaponPanel"
	panel.custom_minimum_size = Vector2(350.0, 0.0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	main.add_child(panel)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 8)
	panel.add_child(pvb)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	pvb.add_child(tabs)
	for tab_v in [["attachments", "LOADOUT_TAB_ATTACHMENTS"], ["camos", "LOADOUT_TAB_CAMOS"]]:
		var t_id := str((tab_v as Array)[0])
		var t_key := str((tab_v as Array)[1])
		var t_active := _loadout_view_tab == t_id
		var t_btn := Button.new()
		t_btn.name = "WeaponTab_" + t_id
		t_btn.text = tr(t_key)
		t_btn.focus_mode = Control.FOCUS_ALL
		t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_btn.custom_minimum_size = Vector2(0.0, 30.0)
		t_btn.add_theme_font_override("font", _font_bold)
		t_btn.add_theme_font_size_override("font_size", 8)
		t_btn.add_theme_color_override("font_color", Color.WHITE if t_active else COL_MUTED)
		t_btn.add_theme_color_override("font_hover_color", Color.WHITE)
		t_btn.add_theme_color_override("font_pressed_color", Color.WHITE)
		t_btn.add_theme_color_override("font_focus_color", Color.WHITE)
		t_btn.add_theme_stylebox_override("normal", _sb(Color(1.0, 0.54, 0.16, 0.16) if t_active else Color(1.0, 1.0, 1.0, 0.03),
			COL_ACCENT if t_active else Color(1.0, 1.0, 1.0, 0.10), 2 if t_active else 1, 5, 0.0, 0.0))
		t_btn.add_theme_stylebox_override("hover", _sb(Color(1.0, 0.54, 0.16, 0.14), COL_ACCENT, 1, 5, 0.0, 0.0))
		t_btn.add_theme_stylebox_override("pressed", _sb(Color(1.0, 0.54, 0.16, 0.2), COL_ACCENT, 2, 5, 0.0, 0.0))
		t_btn.add_theme_stylebox_override("focus", _focus_glow_sb(Color(1.0, 0.54, 0.16, 0.14), 5, 0.0, 0.0))
		t_btn.pressed.connect(_on_loadout_view_tab_pressed.bind(t_id))
		tabs.add_child(t_btn)
		_loadout_view_tab_buttons[t_id] = t_btn
	var tab_msg := _label(tr("LOADOUT_COMPONENTS_SOON") if _loadout_view_tab == "attachments" else tr("LOADOUT_CAMOS_SOON"),
		9, COL_MUTED, _font_regular)
	tab_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(tab_msg)
	# Onglets COMPOSANTS / CAMOS : Gauche/Droite entre les deux, Haut vers les
	# actions, Bas vers RETOUR AU LOBBY.
	var tab_ids := ["attachments", "camos"]
	for ti in range(tab_ids.size()):
		var tb := _loadout_view_tab_buttons.get(tab_ids[ti]) as Control
		if tb == null:
			continue
		var prev_tb := _loadout_view_tab_buttons.get(tab_ids[(ti - 1 + tab_ids.size()) % tab_ids.size()]) as Control
		var next_tb := _loadout_view_tab_buttons.get(tab_ids[(ti + 1) % tab_ids.size()]) as Control
		tb.focus_neighbor_left = tb.get_path_to(prev_tb)
		tb.focus_neighbor_right = tb.get_path_to(next_tb)
		var act_btn: Control = _loadout_view_change_btn if ti == 1 else _loadout_view_back_btn
		if act_btn != null:
			tb.focus_neighbor_top = tb.get_path_to(act_btn)
		tb.focus_neighbor_bottom = tb.get_path_to(_sub_back)
	_loadout_editor_first_ctrl = _loadout_view_back_btn as Control


func _loadout_stat_row(label_text: String, value: float, max_value: float, display: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var lbl := _label(label_text, 7, COL_MUTED, _font_bold)
	lbl.custom_minimum_size = Vector2(86.0, 0.0)
	lbl.clip_text = true
	row.add_child(lbl)
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0.0, 7.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(bar)
	var bg := ColorRect.new()
	bg.color = Color(1.0, 1.0, 1.0, 0.10)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ratio := clampf(value / maxf(max_value, 0.0001), 0.02, 1.0)
	var fill := ColorRect.new()
	fill.color = COL_ACCENT
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	fill.anchor_left = 0.0
	fill.anchor_top = 0.0
	fill.anchor_right = ratio
	fill.anchor_bottom = 1.0
	var val_lbl := _label(display, 8, COL_ACCENT_SOFT, _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	val_lbl.custom_minimum_size = Vector2(58.0, 0.0)
	row.add_child(val_lbl)
	return row


func _loadout_spec_chip(label_text: String, value_text: String) -> PanelContainer:
	var p := _panel(Color(1.0, 1.0, 1.0, 0.04), Color(1.0, 1.0, 1.0, 0.08), 1, 5, 7.0, 4.0)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	p.add_child(vb)
	vb.add_child(_label(label_text, 6, COL_MUTED, _font_bold))
	var v := _label(value_text, 8, Color("#fff1e2"), _font_bold)
	v.clip_text = true
	vb.add_child(v)
	return p


func _build_weapon_preview(weapon: Dictionary, height: float = 250.0, interactive: bool = true,
		once: bool = false) -> TextureRect:
	var view := TextureRect.new()
	view.name = "WeaponPreview"
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.custom_minimum_size = Vector2(0.0, height)
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if interactive:
		view.mouse_filter = Control.MOUSE_FILTER_STOP
		view.gui_input.connect(_on_preview_gui_input)
	else:
		view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vp := SubViewport.new()
	vp.name = "PreviewViewport"
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	# Rendu en suréchantillonnage ×2 (net même si la fenêtre est agrandie).
	vp.size = Vector2i(560, maxi(2, int(height * 2.0)))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE if once else SubViewport.UPDATE_WHEN_VISIBLE
	view.add_child(vp)
	view.texture = vp.get_texture()

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff0df")
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38.0, 32.0, 0.0)
	key.light_energy = 2.0
	key.light_color = Color("#ffffff")
	key.shadow_enabled = false
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-12.0, -150.0, 0.0)
	rim.light_energy = 1.8
	rim.light_color = COL_ACCENT
	rim.shadow_enabled = false
	vp.add_child(rim)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(25.0, 120.0, 0.0)
	fill.light_energy = 0.9
	fill.light_color = Color("#ffc48a")
	fill.shadow_enabled = false
	vp.add_child(fill)
	var cam := Camera3D.new()
	cam.name = "PreviewCamera"
	cam.fov = 30.0
	cam.near = 0.01
	cam.far = 40.0
	vp.add_child(cam)
	_fit_preview_camera(cam, vp)
	var pivot := Node3D.new()
	pivot.name = "PreviewPivot"
	# Vue de profil par défaut : canon vers la gauche (comme le rendu web).
	pivot.rotation = Vector3(0.0, PI, 0.0)
	vp.add_child(pivot)
	_attach_weapon_model(pivot, weapon)
	view.resized.connect(_on_preview_view_resized.bind(view, vp, cam, interactive, once))
	if interactive:
		_preview_zoom = 1.0
		_preview_yaw = PI
		_preview_pitch = 0.0
		_preview_base_dist = _fit_preview_camera(cam, vp)
		_preview_viewport = vp
		_preview_root = pivot
		_preview_camera = cam
	return view


## Cadre l'arme normalisée (longueur ~1) en vue de profil : remplit ~88 % de la
## largeur du viewport, quelle que soit son inclusion (vignette ou fiche).
func _fit_preview_camera(cam: Camera3D, vp: SubViewport) -> float:
	var aspect := float(maxi(vp.size.x, 2)) / float(maxi(vp.size.y, 2))
	var half_v := tan(deg_to_rad(cam.fov * 0.5))
	var tan_h := half_v * aspect
	var d := maxf(0.56 / maxf(tan_h, 0.001), 0.24 / maxf(half_v, 0.001))
	cam.position = Vector3(0.0, 0.0, d)
	cam.rotation = Vector3.ZERO
	return d


func _on_preview_view_resized(view: TextureRect, vp: SubViewport, cam: Camera3D,
		interactive: bool, once: bool) -> void:
	var sz := Vector2i(maxi(2, int(view.size.x * 2.0)), maxi(2, int(view.size.y * 2.0)))
	if vp.size == sz:
		return
	vp.size = sz
	if interactive and _preview_camera == cam:
		_preview_base_dist = _fit_preview_camera(cam, vp)
		_update_preview_camera()
	else:
		_fit_preview_camera(cam, vp)
		if once:
			vp.render_target_update_mode = SubViewport.UPDATE_ONCE


## Longueur relative d'affichage d'une arme (unité = longueur d'un fusil).
func _weapon_preview_length(weapon: Dictionary) -> float:
	if str(weapon.get("family", "")) == "revolver":
		return 0.48
	match str(weapon.get("category", "rifle")):
		"pistol":
			return 0.44
		"smg":
			return 0.66
		"shotgun":
			return 0.92
		"sniper":
			return 1.06
		"melee":
			return 0.55
	return 1.0


func _attach_weapon_model(pivot: Node3D, weapon: Dictionary) -> void:
	var model_path := str(weapon.get("model", ""))
	if model_path == "" or not ResourceLoader.exists(model_path):
		return
	var packed := load(model_path) as PackedScene
	if packed == null:
		return
	var gun := packed.instantiate() as Node3D
	if gun == null:
		return
	var raw := _node_aabb(gun)
	var max_dim := maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
	if max_dim <= 0.0001:
		gun.queue_free()
		return
	var holder := Node3D.new()
	holder.name = "WeaponHolder"
	# Taille harmonisée par catégorie : un pistolet reste plus petit qu'un fusil.
	var sc := _weapon_preview_length(weapon) / max_dim
	holder.scale = Vector3(sc, sc, sc)
	var centered := Node3D.new()
	centered.position = -raw.get_center()
	centered.add_child(gun)
	holder.add_child(centered)
	var is_vinish := model_path.contains("/vinish/")
	if weapon.has("slot") and not bool(weapon.get("has_scope", false)):
		ViewmodelExtras.attach_holographic_sight(centered, gun, raw,
			str(weapon.get("category", "rifle")), false)
	if is_vinish:
		# Profil : le canon +Z Vinish est tourné de +90° dans le pivot (pivot Y=PI).
		var orient := Node3D.new()
		orient.rotation.y = PI * 0.5
		orient.add_child(holder)
		pivot.add_child(orient)
	else:
		pivot.add_child(holder)
	# Matériaux d'origine du GLB (bois/acier comme le rendu web), sans la finition
	# orange du viewmodel de gameplay ; filtrage anisotrope pour un rendu net.
	_set_preview_materials(gun)
	_preview_no_shadow(gun)


func _set_preview_materials(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var mi := node as MeshInstance3D
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat is BaseMaterial3D:
				(mat as BaseMaterial3D).texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for c in node.get_children():
		_set_preview_materials(c)


func _node_aabb(root_node: Node3D) -> AABB:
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


func _preview_no_shadow(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_preview_no_shadow(c)


func _apply_preview_transform() -> void:
	if _preview_root != null and is_instance_valid(_preview_root):
		_preview_root.rotation = Vector3(_preview_pitch, _preview_yaw, 0.0)


func _update_preview_camera() -> void:
	if _preview_camera == null or not is_instance_valid(_preview_camera):
		return
	var z := _preview_base_dist / maxf(_preview_zoom, 0.01)
	_preview_camera.position = Vector3(0.0, 0.0, z)
	_preview_camera.rotation = Vector3.ZERO


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.double_click:
				_preview_yaw = PI
				_preview_pitch = 0.0
				_preview_zoom = 1.0
				_apply_preview_transform()
				_update_preview_camera()
			_preview_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_preview_zoom = clampf(_preview_zoom * 1.1, 0.6, 2.6)
			_update_preview_camera()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_preview_zoom = clampf(_preview_zoom / 1.1, 0.6, 2.6)
			_update_preview_camera()
	elif event is InputEventMouseMotion and _preview_dragging:
		var mm := event as InputEventMouseMotion
		_preview_yaw += mm.relative.x * 0.012
		_preview_pitch = clampf(_preview_pitch + mm.relative.y * 0.012, -1.2, 1.2)
		_apply_preview_transform()


func _on_loadout_slot_pressed(index: int) -> void:
	_loadout_active_index = ProfileStore.set_active_loadout(index)
	_loadout_edit_slot = ""
	_loadout_view_weapon = ""
	_loadout_view_slot = ""
	_refresh_lobby_loadout()
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("slot", str(index))


func _on_loadout_card_pressed(slot_key: String) -> void:
	if slot_key == "primary" or slot_key == "secondary":
		var lo := ProfileStore.get_loadout(_loadout_active_index)
		var wid := ProfileStore.loadout_weapon(lo, slot_key)
		if wid != "" and GameSettings.weapons().has(wid):
			_loadout_view_weapon = wid
			_loadout_view_slot = slot_key
			_loadout_view_tab = "attachments"
			_loadout_edit_slot = ""
			_build_sub_tab("loadout")
			if not _mouse_mode:
				_grab_loadout_focus.call_deferred("view_back", "")
			return
	var opening := _loadout_edit_slot != slot_key
	_loadout_edit_slot = slot_key if opening else ""
	_loadout_view_weapon = ""
	_build_sub_tab("loadout")
	if not _mouse_mode:
		if opening:
			_grab_loadout_focus.call_deferred("option", "")
		else:
			_grab_loadout_focus.call_deferred("card", slot_key)


func _on_loadout_card_change(slot_key: String) -> void:
	_loadout_view_weapon = ""
	_loadout_view_slot = ""
	_loadout_edit_slot = slot_key
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("option", "")


func _on_loadout_view_back() -> void:
	var prev_slot := _loadout_view_slot
	_loadout_view_weapon = ""
	_loadout_view_slot = ""
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("card", prev_slot if prev_slot != "" else "primary")


func _on_loadout_weapon_change() -> void:
	var slot_key := _loadout_view_slot if _loadout_view_slot != "" else "primary"
	_loadout_view_weapon = ""
	_loadout_view_slot = ""
	_loadout_edit_slot = slot_key
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("option", "")


func _on_loadout_view_tab_pressed(tab_id: String) -> void:
	_loadout_view_tab = tab_id
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("view_tab", tab_id)


func _on_loadout_picker_close() -> void:
	var prev_slot := _loadout_edit_slot
	_loadout_edit_slot = ""
	_build_sub_tab("loadout")
	if not _mouse_mode:
		_grab_loadout_focus.call_deferred("card", prev_slot)


func _on_loadout_option_pressed(slot_key: String, value_key: String) -> void:
	var ok := false
	if slot_key == "primary" or slot_key == "secondary":
		ok = ProfileStore.set_loadout_weapon(_loadout_active_index, slot_key, value_key)
	elif slot_key == "lethal":
		ProfileStore.update_loadout(_loadout_active_index, {"lethal": value_key if value_key != "" else null})
		ok = true
	elif slot_key == "tactical":
		ProfileStore.update_loadout(_loadout_active_index, {"tactical": value_key if value_key != "" else null})
		ok = true
	elif slot_key == "plates":
		ProfileStore.update_loadout(_loadout_active_index, {"plates": int(value_key)})
		ok = true
	elif slot_key == "perk":
		ProfileStore.update_loadout(_loadout_active_index, {"perk": value_key})
		ok = true
	if not ok:
		return
	_loadout_edit_slot = ""
	if (slot_key == "primary" or slot_key == "secondary") and value_key != "":
		_loadout_view_weapon = value_key
		_loadout_view_slot = slot_key
		_loadout_view_tab = "attachments"
	else:
		_loadout_view_weapon = ""
		_loadout_view_slot = ""
	_build_sub_tab("loadout")
	_sub_status_label.text = str(TranslationServer.translate("LOADOUT_SAVED"))
	_refresh_lobby_loadout()
	if not _mouse_mode:
		if _loadout_view_weapon != "":
			_grab_loadout_focus.call_deferred("view_back", "")
		else:
			_grab_loadout_focus.call_deferred("card", slot_key)


## Navigation clavier/manette explicite dans l'onglet ARMES : barre → loadouts →
## page active (cartes / sélecteur / fiche arme) → RETOUR.
func _wire_loadout_focus() -> void:
	if _loadout_slot_buttons.is_empty():
		return
	var nav_btn := _nav_buttons.get("loadout") as Button
	if nav_btn != null:
		nav_btn.focus_neighbor_bottom = nav_btn.get_path_to(_loadout_active_slot_control())
	var slots_n := _loadout_slot_buttons.size()
	for i in range(slots_n):
		var sb := _loadout_slot_buttons[i] as Control
		if i == 0:
			if nav_btn != null:
				sb.focus_neighbor_top = sb.get_path_to(nav_btn)
		else:
			sb.focus_neighbor_top = sb.get_path_to(_loadout_slot_buttons[i - 1] as Control)
		if i < slots_n - 1:
			sb.focus_neighbor_bottom = sb.get_path_to(_loadout_slot_buttons[i + 1] as Control)
		else:
			sb.focus_neighbor_bottom = sb.get_path_to(_sub_back)
		if _loadout_editor_first_ctrl != null:
			sb.focus_neighbor_right = sb.get_path_to(_loadout_editor_first_ctrl)
	if _loadout_edit_slot == "" and _loadout_view_weapon == "" and not _loadout_card_buttons.is_empty():
		var order := ["primary", "secondary", "lethal", "tactical", "plates", "perk"]
		var controls: Array = []
		for key in order:
			var c := _loadout_card_buttons.get(key) as Control
			if c != null:
				controls.append(c)
		for j in range(controls.size()):
			var ctrl := controls[j] as Control
			if j == 0:
				ctrl.focus_neighbor_left = ctrl.get_path_to(_loadout_active_slot_control())
			else:
				ctrl.focus_neighbor_left = ctrl.get_path_to(controls[j - 1] as Control)
			if j == controls.size() - 1:
				ctrl.focus_neighbor_right = ctrl.get_path_to(_loadout_active_slot_control())
			else:
				ctrl.focus_neighbor_right = ctrl.get_path_to(controls[j + 1] as Control)
			ctrl.focus_neighbor_top = ctrl.get_path_to(_loadout_active_slot_control())
			ctrl.focus_neighbor_bottom = ctrl.get_path_to(_sub_back)
		# Boutons CHANGER des cartes arme : Haut depuis la carte → CHANGER,
		# Gauche/Droite entre les deux CHANGER, A ouvre le sélecteur du rôle.
		var change_order := ["primary", "secondary"]
		for ci in range(change_order.size()):
			var ck := str(change_order[ci])
			var cbtn := _loadout_card_change_buttons.get(ck) as Control
			var cbody := _loadout_card_buttons.get(ck) as Control
			if cbtn == null or cbody == null:
				continue
			cbtn.focus_neighbor_top = cbtn.get_path_to(_loadout_active_slot_control())
			cbtn.focus_neighbor_bottom = cbtn.get_path_to(cbody)
			cbody.focus_neighbor_top = cbody.get_path_to(cbtn)
			if ci == 0:
				cbtn.focus_neighbor_left = cbtn.get_path_to(_loadout_active_slot_control())
				var next_ch := _loadout_card_change_buttons.get("secondary") as Control
				cbtn.focus_neighbor_right = cbtn.get_path_to(next_ch if next_ch != null else cbody)
			else:
				var prev_ch := _loadout_card_change_buttons.get("primary") as Control
				cbtn.focus_neighbor_left = cbtn.get_path_to(prev_ch if prev_ch != null else _loadout_active_slot_control())
				var lethal_body := _loadout_card_buttons.get("lethal") as Control
				cbtn.focus_neighbor_right = cbtn.get_path_to(lethal_body if lethal_body != null else _loadout_active_slot_control())
	if _loadout_view_weapon != "" and _loadout_view_back_btn != null and _loadout_view_change_btn != null:
		var back_slot := _loadout_active_slot_control()
		_loadout_view_back_btn.focus_neighbor_left = _loadout_view_back_btn.get_path_to(back_slot)
		_loadout_view_back_btn.focus_neighbor_right = _loadout_view_back_btn.get_path_to(_loadout_view_change_btn)
		_loadout_view_change_btn.focus_neighbor_left = _loadout_view_change_btn.get_path_to(_loadout_view_back_btn)
		_loadout_view_change_btn.focus_neighbor_right = _loadout_view_change_btn.get_path_to(back_slot)
		if nav_btn != null:
			_loadout_view_back_btn.focus_neighbor_top = _loadout_view_back_btn.get_path_to(nav_btn)
			_loadout_view_change_btn.focus_neighbor_top = _loadout_view_change_btn.get_path_to(nav_btn)
		var first_tab := _loadout_view_tab_buttons.get("attachments") as Control
		var below_ctrl: Control = first_tab if first_tab != null else _sub_back
		_loadout_view_back_btn.focus_neighbor_bottom = _loadout_view_back_btn.get_path_to(below_ctrl)
		_loadout_view_change_btn.focus_neighbor_bottom = _loadout_view_change_btn.get_path_to(below_ctrl)
	if _sub_back != null:
		var top_ctrl: Control = _loadout_editor_first_ctrl
		if top_ctrl == null:
			top_ctrl = _loadout_active_slot_control()
		if top_ctrl != null and top_ctrl != _sub_back:
			_sub_back.focus_neighbor_top = _sub_back.get_path_to(top_ctrl)
		_sub_back.focus_neighbor_left = _sub_back.get_path_to(_sub_back)
		_sub_back.focus_neighbor_right = _sub_back.get_path_to(_sub_back)


func _grab_loadout_focus(kind: String, key: String) -> void:
	if _active_tab != "loadout":
		return
	var ctrl: Control = null
	if kind == "slot":
		var idx := int(key)
		if idx >= 0 and idx < _loadout_slot_buttons.size():
			ctrl = _loadout_slot_buttons[idx] as Control
	elif kind == "card":
		ctrl = _loadout_card_buttons.get(key) as Control
	elif kind == "option":
		if key != "" and _loadout_option_buttons.has(key):
			ctrl = _loadout_option_buttons[key] as Control
		elif _loadout_picker_default_focus != null and is_instance_valid(_loadout_picker_default_focus):
			ctrl = _loadout_picker_default_focus
		elif not _loadout_option_list.is_empty():
			ctrl = _loadout_option_list[0] as Control
	elif kind == "view_back":
		ctrl = _loadout_view_back_btn as Control
	elif kind == "view_change":
		ctrl = _loadout_view_change_btn as Control
	elif kind == "view_tab":
		ctrl = _loadout_view_tab_buttons.get(key) as Control
	if ctrl == null and kind == "option" and _loadout_edit_slot != "":
		ctrl = _loadout_editor_first_ctrl
	if ctrl == null and not _loadout_slot_buttons.is_empty():
		var fi := clampi(_loadout_active_index, 0, _loadout_slot_buttons.size() - 1)
		ctrl = _loadout_slot_buttons[fi] as Control
	if ctrl != null and is_instance_valid(ctrl) and ctrl.is_visible_in_tree() and ctrl.focus_mode != Control.FOCUS_NONE:
		ctrl.grab_focus()

# ===========================================================================
# Menu Profil (chip joueur cliquable) : liste des profils + QUIT GAME
# ===========================================================================
func _build_profile_menu() -> void:
	_profile_menu_layer = Control.new()
	_profile_menu_layer.name = "ProfileMenuLayer"
	_profile_menu_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_profile_menu_layer.visible = false
	add_child(_profile_menu_layer)
	_profile_menu_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.0, 0.0, 0.0, 0.28)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_profile_menu_dim_input)
	_profile_menu_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_profile_menu_panel = PanelContainer.new()
	_profile_menu_panel.name = "ProfileMenuPanel"
	_profile_menu_panel.add_theme_stylebox_override("panel",
		_sb(Color(12.0 / 255.0, 9.0 / 255.0, 6.0 / 255.0, 0.97),
			Color(1.0, 0.54, 0.16, 0.55), 1, 8, 12.0, 10.0))
	_profile_menu_panel.custom_minimum_size = Vector2(292.0, 0.0)
	_profile_menu_layer.add_child(_profile_menu_panel)
	_profile_menu_panel.anchor_left = 1.0
	_profile_menu_panel.anchor_right = 1.0
	_profile_menu_panel.anchor_top = 0.0
	_profile_menu_panel.anchor_bottom = 0.0
	_profile_menu_panel.offset_left = -306.0
	_profile_menu_panel.offset_right = -14.0
	_profile_menu_panel.offset_top = 68.0
	_profile_menu_panel.offset_bottom = 68.0
	_profile_menu_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_profile_menu_panel.grow_vertical = Control.GROW_DIRECTION_END

	var vb := VBoxContainer.new()
	vb.name = "List"
	vb.add_theme_constant_override("separation", 6)
	_profile_menu_panel.add_child(vb)
	_profile_menu_list = vb

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(_tr_label("LOBBY_SUB_PROFILE_TITLE", 9, COL_ACCENT_LIGHT, _font_bold))
	_profile_menu_status = _label("", 8, COL_ACCENT_SOFT, _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_profile_menu_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_menu_status.clip_text = true
	head.add_child(_profile_menu_status)
	_profile_menu_name = _label(ProfileStore.active_name(), 14, COL_TEXT, _font_black)
	_profile_menu_name.clip_text = true
	vb.add_child(_profile_menu_name)
	var sep := ColorRect.new()
	sep.color = COL_BORDER
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(sep)

	_profile_menu_dynamic = VBoxContainer.new()
	_profile_menu_dynamic.name = "Dynamic"
	_profile_menu_dynamic.add_theme_constant_override("separation", 5)
	vb.add_child(_profile_menu_dynamic)


func _refresh_profile_menu() -> void:
	if _profile_menu_dynamic == null:
		return
	for child in _profile_menu_dynamic.get_children():
		_profile_menu_dynamic.remove_child(child)
		child.queue_free()
	_profile_menu_buttons.clear()
	_profile_menu_name.text = ProfileStore.active_name()
	_profile_menu_status.text = tr("LOBBY_PROFILE_ACTIVE")
	# Liste des profils locaux (bascule immédiate).
	for entry_v in ProfileStore.profile_list():
		var entry: Dictionary = entry_v
		var pid := str(entry["id"])
		var pname := str(entry["name"])
		var active := pid == ProfileStore.active_id
		var pbtn := _button(pname + ("  ·  " + tr("LOBBY_PROFILE_ACTIVE") if active else ""),
			_on_profile_menu_select.bind(pid), Vector2(0.0, 32.0), 10)
		pbtn.name = "ProfileEntry_" + pid
		pbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pbtn.disabled = active
		pbtn.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
		if active:
			pbtn.add_theme_stylebox_override("disabled",
				_sb(Color(1.0, 0.54, 0.16, 0.14), COL_ACCENT, 1, 5, 10.0, 5.0))
			pbtn.add_theme_color_override("font_disabled_color", COL_ACCENT_SOFT)
		_profile_menu_dynamic.add_child(pbtn)
		if not active:
			_profile_menu_buttons.append(pbtn)
	var new_btn := _button(tr("LOBBY_PROFILE_NEW"), _on_profile_menu_new, Vector2(0.0, 32.0), 10)
	new_btn.name = "ProfileMenuNew"
	_profile_menu_dynamic.add_child(new_btn)
	_profile_menu_buttons.append(new_btn)
	var sep2 := ColorRect.new()
	sep2.color = COL_BORDER
	sep2.custom_minimum_size = Vector2(0.0, 1.0)
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_profile_menu_dynamic.add_child(sep2)
	# QUIT GAME : quitte proprement le jeu après fondu.
	_quit_game_button = _button(tr("LOBBY_PROFILE_QUIT"), _on_quit_game, Vector2(0.0, 34.0), 10)
	_quit_game_button.name = "ProfileMenuQuit"
	_quit_game_button.add_theme_stylebox_override("normal",
		_sb(Color(0.42, 0.10, 0.08, 0.75), Color("#e2523f"), 1, 5, 12.0, 6.0))
	_quit_game_button.add_theme_stylebox_override("hover",
		_sb(Color("#c8352a"), Color("#ffd9b3"), 1, 5, 12.0, 6.0))
	_quit_game_button.add_theme_color_override("font_hover_color", Color.WHITE)
	_quit_game_button.add_theme_stylebox_override("focus",
		_focus_glow_sb(Color("#c8352a"), 5, 12.0, 6.0))
	_profile_menu_dynamic.add_child(_quit_game_button)
	_profile_menu_buttons.append(_quit_game_button)
	# Navigation manette verticale : premier ↔ chip profil, dernier ↔ premier.
	for i in range(_profile_menu_buttons.size()):
		var ctrl := _profile_menu_buttons[i] as Control
		if i == 0:
			ctrl.focus_neighbor_top = ctrl.get_path_to(_profile_button)
		else:
			ctrl.focus_neighbor_top = ctrl.get_path_to(_profile_menu_buttons[i - 1] as Control)
		if i == _profile_menu_buttons.size() - 1:
			ctrl.focus_neighbor_bottom = ctrl.get_path_to(_profile_menu_buttons[0] as Control)
		else:
			ctrl.focus_neighbor_bottom = ctrl.get_path_to(_profile_menu_buttons[i + 1] as Control)


func _toggle_profile_menu() -> void:
	if _profile_menu_open:
		_close_profile_menu()
	else:
		_open_profile_menu()


func _open_profile_menu() -> void:
	_refresh_profile_menu()
	if _profile_button != null and not _profile_menu_buttons.is_empty():
		var first_ctrl := _profile_menu_buttons[0] as Control
		_profile_button.focus_neighbor_bottom = _profile_button.get_path_to(first_ctrl)
	_profile_menu_open = true
	_profile_menu_layer.visible = true
	_fade_in_ctrl(_profile_menu_panel)
	if not _mouse_mode and not _profile_menu_buttons.is_empty():
		(_profile_menu_buttons[0] as Control).grab_focus.call_deferred()


func _close_profile_menu(restore_focus: bool = true) -> void:
	if not _profile_menu_open:
		return
	_profile_menu_open = false
	if _profile_menu_layer != null:
		_profile_menu_layer.visible = false
	if restore_focus and not _mouse_mode and _profile_button != null:
		_profile_button.grab_focus.call_deferred()


func _on_profile_menu_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_close_profile_menu()


func _on_profile_menu_select(pid: String) -> void:
	if ProfileStore.switch_profile(pid):
		_refresh_player_info()
		if _active_tab == "profile":
			_build_sub_tab("profile")
	_close_profile_menu()


func _on_profile_menu_new() -> void:
	var new_id := ProfileStore.create_profile("")
	if new_id != "" and ProfileStore.switch_profile(new_id):
		_refresh_player_info()
		if _active_tab == "profile":
			_build_sub_tab("profile")
	_close_profile_menu()


## Quitte le jeu depuis le menu Profil (fondu sortant puis arrêt propre).
func _on_quit_game() -> void:
	if _music != null:
		_music.stop()
	_close_profile_menu(false)
	await ScreenFade.fade_out()
	get_tree().quit()


func _build_profile_tab() -> void:
	var list := ProfileStore.profile_list()
	for entry_v in list:
		var entry: Dictionary = entry_v
		var pid := str(entry["id"])
		var pname := str(entry["name"])
		var active := pid == ProfileStore.active_id
		var row := _panel(Color(1.0, 0.54, 0.16, 0.10) if active else Color(1.0, 1.0, 1.0, 0.035),
			COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.10), 1, 7, 12.0, 8.0)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		row.add_child(hb)
		hb.add_child(_label(pname, 12, Color("#f5f8fb"), _font_bold))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(sp)
		if active:
			hb.add_child(_label(tr("LOBBY_PROFILE_ACTIVE"), 9, COL_ACCENT_SOFT, _font_bold))
		var btn := _button(tr("LOBBY_PROFILE_ACTIVE") if active else "SELECT", _on_profile_selected.bind(pid),
			Vector2(108.0, 30.0), 9)
		btn.disabled = active
		btn.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
		hb.add_child(btn)
		_sub_content.add_child(row)
	var new_btn := _button(tr("LOBBY_PROFILE_NEW"), _on_profile_new, Vector2(210.0, 34.0), 10, true)
	new_btn.name = "NewProfileButton"
	_sub_content.add_child(new_btn)


func _build_challenges_tab() -> void:
	var card := _glass(16.0, 12.0)
	_sub_content.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	vb.add_child(_label(tr("LOBBY_DAILY"), 10, COL_ACCENT_LIGHT, _font_bold))
	var kills := _stat_value("kills")
	var wins := _stat_value("wins")
	for line_v in [
		"%s — %d/10" % [tr("DAILY_1_NAME"), mini(kills, 10)],
		"%s — %d/1" % [tr("DAILY_2_NAME"), mini(wins, 1)],
		"%s — 0/1" % tr("DAILY_3_NAME"),
	]:
		vb.add_child(_label(str(line_v), 13, COL_TEXT, _font_semi))


func _on_profile_selected(pid: String) -> void:
	if ProfileStore.switch_profile(pid):
		_refresh_player_info()
		_build_sub_tab("profile")
		_sub_status_label.text = ProfileStore.active_name()


func _on_profile_new() -> void:
	var new_id := ProfileStore.create_profile("")
	if new_id == "":
		return
	ProfileStore.switch_profile(new_id)
	_refresh_player_info()
	_build_sub_tab("profile")
	_sub_status_label.text = str(TranslationServer.translate("LOBBY_PROFILE_CREATED")) % ProfileStore.active_name()


func _on_sub_back() -> void:
	_show_tab("play")
	if not _mouse_mode and _nav_buttons.has("play"):
		(_nav_buttons["play"] as Button).grab_focus.call_deferred()


func _on_settings_closed() -> void:
	_show_tab("play", false)
	if not _mouse_mode and _nav_buttons.has("settings"):
		(_nav_buttons["settings"] as Button).grab_focus.call_deferred()


func _on_language_changed() -> void:
	for entry_v in _i18n:
		var entry: Array = entry_v
		var ctrl := entry[0] as Control
		var key := str(entry[1])
		if ctrl != null and is_instance_valid(ctrl) and key != "":
			ctrl.set("text", tr(key))
	_refresh_player_info()
	_rebuild_daily_rows()
	_refresh_quest()
	_select_map(_maps_selected)
	_refresh_gamepad_badge()
	if _profile_menu_open:
		_refresh_profile_menu()
	_refresh_lobby_mode()
	_refresh_lobby_level()
	if _active_tab == "loadout":
		_build_sub_tab("loadout")


func _on_view_challenges() -> void:
	_show_tab("challenges")


func _on_team_pressed(team_id: String) -> void:
	if not _team_buttons.has(team_id):
		return
	_selected_team = team_id
	for id_v in _team_buttons:
		var id := str(id_v)
		var btn := _team_buttons[id_v] as Button
		if btn == null or btn.disabled:
			continue
		var active := id == team_id
		btn.add_theme_stylebox_override("normal",
			_sb(Color("#0a121c"), COL_ACCENT if active else Color(1.0, 1.0, 1.0, 0.16), 2, 8))


func _on_training_pressed() -> void:
	if _starting:
		return
	_starting = true
	GameSettings.pending_map_id = "training"
	if _training_button != null:
		_training_button.disabled = true
	if _sable_button != null:
		_sable_button.disabled = true
	ScreenFade.change_scene(LOADING_SCENE)


## Lance la grande carte Battle Royale Sable II (item 46) via loading.tscn.
func _on_sable_pressed() -> void:
	if _starting:
		return
	_starting = true
	GameSettings.pending_map_id = "sable"
	if _training_button != null:
		_training_button.disabled = true
	if _sable_button != null:
		_sable_button.disabled = true
	ScreenFade.change_scene(LOADING_SCENE)
