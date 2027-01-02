class_name MapEditor
extends Node3D
## Editeur de carte autonome pour Sable II (application separee, sans HUD ni bots).
## Lancement : LANCER_EDITEUR_CARTE.bat (scene res://scenes/map_editor.tscn).
##
## - Monde Sable II complet via Sable2Builder (streaming 3x3 chunks autour camera).
## - Bibliotheque : modeles Vinish (res://data/vinish_assets.json) ranges par
##   categorie + GLB importes (index res://data/sable_uploads.json, categorie
##   reassignable). Recherche instantanee.
## - Camera libre 100 % clavier/souris (clic droit = viser, ZQSD/WASD physique).
## - Placement facon Icarus : fantome qui suit la surface sous le curseur (terrain,
##   batiments du monde et objets existants), alignement sur la surface, snap
##   grille + aretes, attachement automatique parent/enfant, pose en chaine.
## - Selection / multi-selection, gizmo 3D (deplacer X/Y/Z, pivoter, echelle),
##   glisser-deposer dans le viewport (Maj = rotation, Alt = vertical), panneau
##   numerique, outliner hierarchique, calques (visibilite / verrou), copier/coller/
##   dupliquer, undo/redo, attacher/detacher, supprimer, mode marche (F5).
## - Sauvegarde versionnee : res://data/sable_layout.json (chargee par le jeu).
##   Le mode `--selftest` (apres `--`) execute un test headless complet.

const SAVE_PATH := SableLayout.LAYOUT_PATH
const VINISH_MANIFEST := "res://data/vinish_assets.json"
const MAX_UNDO := 60
const MOVE_SENS := 0.0024
const GRID_OPTIONS := [0.25, 0.5, 1.0, 2.0]
const PACK_ORDER := [
	"premium-living-trees",
	"premium-blooming-flowers",
	"premium-gardens",
	"premium-natural-wonders",
	"premium-vehicles",
	"premium-work-vehicles",
	"premium-buses",
	"premium-aircraft",
	"premium-boats",
	"premium-farm-machines",
	"premium-street-machines",
	"premium-survival-camp",
	"premium-medieval-village",
	"premium-sci-fi-base-machines",
	"premium-lab-machines",
	"premium-mining-giants",
	"premium-garage-and-fuel",
	"premium-pirate-island",
	"premium-trains",
	"premium-factory-machines",
]
const LAYOUT_LAYER_BIT := 2
const HELP_TEXT := "Clic droit (maintenir) = viser | ZQSD/WASD = voler | Espace/C = monter/descendre | Maj = vitesse | Clic gauche = selectionner/glisser | Maj+glisser = pivoter | Alt+glisser = vertical | Ctrl+clic = multi | F5 = marcher"
const WALK_HELP_TEXT := "MODE MARCHE — ZQSD/WASD = marcher | Souris = regarder | Espace = saut | Maj = courir | F5 ou Echap = quitter"

# --- Monde / rendu ---
var builder: Sable2Builder
var _cam: Camera3D
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _cam_pos := Vector3.ZERO
var _cam_yaw := 0.0
var _cam_pitch := -0.35
var _look_active := false
var _stream_cell := Vector2i(-99, -99)
var _stream_timer := 0.0

# --- Layout et scene editable ---
var _layout: Dictionary = {}
var _objects: Array = []
var _by_id: Dictionary = {}
var _vis_root: Node3D
var _node_by_id: Dictionary = {}
var _template_cache: Dictionary = {}
var _selected: Array = []
var _primary := ""
var _undo: Array[String] = []
var _redo: Array[String] = []
var _clipboard: Array = []
var _dirty := false
var _id_seq := 1

# --- Bibliotheque ---
var _items_by_cat: Dictionary = {}
var _uploads: Array = []
var _visible_items: Array = []
var _current_cat := "all"
var _search_text := ""

# --- Placement / fantome ---
var _placing: Dictionary = {}
var _ghost_root: Node3D
var _ghost_model: Node3D
var _ghost_box_mi: MeshInstance3D
var _ghost_box_mesh: ImmediateMesh
var _ghost_yaw_deg := 0.0
var _ghost_preview := Transform3D.IDENTITY
var _ghost_local_xf := Transform3D.IDENTITY
var _ghost_parent := ""
var _ghost_valid := false
var _ghost_hit: Dictionary = {}
var _chain := false
var _auto_attach := true
var _snap_edges := true
var _snap_grid := true
var _grid_step := 1.0

# --- Drag / gizmo ---
var _drag_mode := ""
var _drag_press := Vector2.ZERO
var _drag_start_objs: Dictionary = {}
var _drag_start_hit := Vector3.ZERO
var _drag_plane_y := 0.0
var _drag_axis := Vector3.ZERO
var _drag_axis_t0 := 0.0
var _drag_pivot := Vector3.ZERO
var _drag_rot_prev := 0.0
var _drag_rot_start := 0.0
var _drag_rot_accum := 0.0
var _drag_rot_axis := Vector3.UP
var _drag_scale_start := 0.0
var _drag_undo_pushed := false
var _gizmo_root: Node3D
var _gizmo_mesh: ImmediateMesh
var _gizmo_handles: Array = []
var _gizmo_pivot := Vector3.ZERO
var _gizmo_scale := 1.0
var _sel_mesh: ImmediateMesh

# --- Mode marche ---
var _walk_active := false
var _walk_body: CharacterBody3D
var _walk_cam: Camera3D
var _walk_yaw := 0.0
var _walk_pitch := 0.0
var _walk_vel := Vector3.ZERO

# --- UI ---
var _ui: CanvasLayer
var _top_bar: HBoxContainer
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _status_lbl: Label
var _stats_lbl: Label
var _help_lbl: Label
var _sel_label: Label
var _cat_opt: OptionButton
var _search_edit: LineEdit
var _item_list: ItemList
var _up_cat_opt: OptionButton
var _up_assign_btn: Button
var _up_info: Label
var _chain_chk: CheckBox
var _attach_chk: CheckBox
var _edge_chk: CheckBox
var _snap_chk: CheckBox
var _grid_opt: OptionButton
var _outliner: Tree
var _outliner_sync := false
var _spins: Array = []
var _name_edit: LineEdit
var _layer_opt: OptionButton
var _lock_btn: Button
var _hide_btn: Button
var _syncing_ui := false
var _file_dialog: FileDialog
var _undo_btn: Button
var _redo_btn: Button
var _layer_boxes: Dictionary = {}


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--selftest"):
		get_tree().create_timer(180.0).timeout.connect(func() -> void:
			push_error("[EDITOR-SELFTEST] TIMEOUT")
			get_tree().quit(2))
		await _run_selftest()
		return
	_boot()


# ===========================================================================
# Demarrage
# ===========================================================================
func _boot() -> void:
	_layout = SableLayout.load_file(SAVE_PATH)
	_objects = _layout.get("objects", [])
	_rebuild_by_id()
	_update_id_seq()

	_setup_environment()
	builder = Sable2Builder.new()
	builder.name = "World"
	builder.prefetch_enabled = false
	builder.apply_editor_layout = false
	add_child(builder)
	var meta: Dictionary = builder.build_sable()
	var spawn: Variant = meta.get("player_spawn", Vector3.ZERO)
	_cam_pos = (spawn as Vector3) + Vector3(10.0, 18.0, 28.0)
	_cam_yaw = deg_to_rad(18.0)
	_cam_pitch = deg_to_rad(-28.0)
	_setup_camera()
	_setup_gizmo()
	_vis_root = Node3D.new()
	_vis_root.name = "LayoutObjects"
	add_child(_vis_root)
	_ghost_root = Node3D.new()
	_ghost_root.name = "Ghost"
	_ghost_root.visible = false
	add_child(_ghost_root)
	_setup_ghost_box()
	_load_library()
	_build_ui()
	_rebuild_all_nodes()
	_refresh_outliner()
	_sync_props()
	_show_status("Editeur Sable II pret. %d objet(s) dans sable_layout.json." % _objects.size())
	_stream_world(true)


func _setup_environment() -> void:
	_env = WorldEnvironment.new()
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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bfd0e6")
	env.ambient_light_energy = 0.44
	env.fog_enabled = true
	env.fog_light_color = Color("#d8c6a6")
	env.fog_density = 0.0013
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.environment = env
	add_child(_env)
	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.rotation_degrees = Vector3(-52.0, 38.0, 0.0)
	_sun.light_color = Color("#fff1db")
	_sun.light_energy = 1.45
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 220.0
	add_child(_sun)


func _setup_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "EditorCamera"
	_cam.fov = 68.0
	_cam.near = 0.15
	_cam.far = 2600.0
	add_child(_cam)
	_cam.current = true
	_apply_camera()


func _apply_camera() -> void:
	if _cam == null:
		return
	_cam.transform = Transform3D(Basis.from_euler(Vector3(_cam_pitch, _cam_yaw, 0.0)), _cam_pos)


func _setup_gizmo() -> void:
	_gizmo_root = Node3D.new()
	_gizmo_root.name = "Gizmo"
	add_child(_gizmo_root)
	_gizmo_mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "GizmoLines"
	mi.mesh = _gizmo_mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	_gizmo_root.add_child(mi)
	_gizmo_root.set_meta("mi", mi)
	# Contour de selection (AABB monde des objets selectionnes).
	_sel_mesh = ImmediateMesh.new()
	var mat2 := StandardMaterial3D.new()
	mat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat2.vertex_color_use_as_albedo = true
	mat2.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi2 := MeshInstance3D.new()
	mi2.name = "SelectionOutline"
	mi2.mesh = _sel_mesh
	mi2.material_override = mat2
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi2)


func _setup_ghost_box() -> void:
	_ghost_box_mesh = ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_box_mi = MeshInstance3D.new()
	_ghost_box_mi.name = "GhostBox"
	_ghost_box_mi.mesh = _ghost_box_mesh
	_ghost_box_mi.material_override = mat
	_ghost_box_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ghost_root.add_child(_ghost_box_mi)


# ===========================================================================
# Bibliotheque (Vinish + imports)
# ===========================================================================
func _load_library() -> void:
	_items_by_cat.clear()
	_uploads = SableLayout.load_uploads_index()
	for c in PACK_ORDER:
		_items_by_cat[c] = []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(VINISH_MANIFEST))
	if parsed is Dictionary:
		var packs: Dictionary = (parsed as Dictionary).get("packs", {})
		for pid in PACK_ORDER:
			if not packs.has(pid):
				continue
			var pack_v: Variant = packs[pid]
			if not (pack_v is Dictionary):
				continue
			var pack: Dictionary = pack_v
			var arr: Array = _items_by_cat[pid]
			for it_v in pack.get("items", []):
				if not (it_v is Dictionary):
					continue
				var it: Dictionary = it_v
				if str(it.get("kind", "")) != "model":
					continue
				var path := str(it.get("file", ""))
				if path == "":
					continue
				arr.append({
					"title": str(it.get("title", path.get_file().get_basename())),
					"path": path, "category": pid,
					"tris": int(it.get("tris", 0)), "upload": false, "uid": "",
				})
			arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return str(a["title"]).naturalnocasecmp_to(str(b["title"])) < 0)
	for up_v in _uploads:
		if not (up_v is Dictionary):
			continue
		var up: Dictionary = up_v
		var up_path := str(up.get("path", ""))
		if up_path == "":
			continue
		var item := {
			"title": str(up.get("title", up_path.get_file().get_basename())),
			"path": up_path,
			"category": str(up.get("category", "uploads")),
			"tris": int(up.get("tris", 0)), "upload": true, "uid": str(up.get("id", "")),
		}
		var cat := str(item["category"])
		if not _items_by_cat.has(cat):
			cat = "uploads"
			item["category"] = "uploads"
		(_items_by_cat[cat] as Array).append(item)


func _category_label(cat: String) -> String:
	if cat == "all":
		return "Toutes les categories"
	if cat == "uploads":
		return "Importes (non classes)"
	var lbl := str(SableLayout.CATEGORY_LABELS.get(cat, cat))
	return lbl


func _refresh_category_options() -> void:
	if _cat_opt == null:
		return
	_cat_opt.clear()
	_cat_opt.add_item("Toutes les categories")
	_cat_opt.set_item_metadata(0, "all")
	for c in PACK_ORDER:
		if (_items_by_cat.get(c, []) as Array).is_empty():
			continue
		_cat_opt.add_item("%s (%d)" % [_category_label(c), (_items_by_cat[c] as Array).size()])
		_cat_opt.set_item_metadata(_cat_opt.item_count - 1, c)
	_cat_opt.add_item("Importes (non classes)")
	_cat_opt.set_item_metadata(_cat_opt.item_count - 1, "uploads")
	# Selection courante.
	for i in range(_cat_opt.item_count):
		if str(_cat_opt.get_item_metadata(i)) == _current_cat:
			_cat_opt.select(i)
			return
	_current_cat = "all"
	_cat_opt.select(0)


func _refresh_upload_category_options() -> void:
	if _up_cat_opt == null:
		return
	_up_cat_opt.clear()
	_up_cat_opt.add_item("Importes (non classes)")
	_up_cat_opt.set_item_metadata(0, "uploads")
	for c in PACK_ORDER:
		_up_cat_opt.add_item(_category_label(c))
		_up_cat_opt.set_item_metadata(_up_cat_opt.item_count - 1, c)


func _refresh_item_list() -> void:
	if _item_list == null:
		return
	_item_list.clear()
	_visible_items.clear()
	var q := _search_text.strip_edges().to_lower()
	var cats: Array = []
	if _current_cat == "all":
		for c in PACK_ORDER:
			cats.append(c)
		cats.append("uploads")
	else:
		cats.append(_current_cat)
	for c in cats:
		var arr: Array = _items_by_cat.get(c, [])
		for it_v in arr:
			var it: Dictionary = it_v
			var title := str(it["title"])
			var path := str(it["path"])
			if q != "" and not (title.to_lower().contains(q) or path.to_lower().contains(q)):
				continue
			_visible_items.append(it)
			var prefix := "★ " if bool(it.get("upload", false)) else ""
			var idx := _item_list.add_item("%s%s  [%s]" % [prefix, title, _short_tris(int(it["tris"]))])
			_item_list.set_item_metadata(idx, _visible_items.size() - 1)
			if it.get("path", "") == str(_placing.get("path", "")):
				_item_list.select(idx)
	_update_upload_controls()


func _short_tris(t: int) -> String:
	if t >= 10000:
		return "%.1fk tris" % (float(t) / 1000.0)
	return "%d tris" % t


func _selected_library_item() -> Dictionary:
	if _item_list == null:
		return {}
	var sel := _item_list.get_selected_items()
	if sel.is_empty():
		return {}
	var li := int(sel[0])
	if li < 0 or li >= _item_list.item_count:
		return {}
	var vi := int(_item_list.get_item_metadata(li))
	if vi < 0 or vi >= _visible_items.size():
		return {}
	return _visible_items[vi]


func _update_upload_controls() -> void:
	if _up_info == null:
		return
	var it := _selected_library_item()
	var is_up := not it.is_empty() and bool(it.get("upload", false))
	_up_cat_opt.disabled = not is_up
	_up_assign_btn.disabled = not is_up
	if is_up:
		_up_info.text = "Import : %s" % str(it["title"])
		var cat := str(it.get("category", "uploads"))
		for i in range(_up_cat_opt.item_count):
			if str(_up_cat_opt.get_item_metadata(i)) == cat:
				_up_cat_opt.select(i)
				break
	else:
		_up_info.text = "Import : selectionnez un modele ★ pour changer sa categorie."


func _on_upload_assign() -> void:
	var it := _selected_library_item()
	if it.is_empty() or not bool(it.get("upload", false)):
		return
	var idx := _up_cat_opt.selected
	if idx < 0:
		return
	var new_cat := str(_up_cat_opt.get_item_metadata(idx))
	var uid := str(it.get("uid", ""))
	for up_v in _uploads:
		if up_v is Dictionary and str((up_v as Dictionary).get("id", "")) == uid:
			(up_v as Dictionary)["category"] = new_cat
			break
	SableLayout.save_uploads_index(_uploads)
	_load_library()
	_refresh_category_options()
	_refresh_item_list()
	_show_status("Modele importe '%s' range dans : %s" % [str(it["title"]), _category_label(new_cat)])


func _on_upload_pressed() -> void:
	if _file_dialog == null:
		_file_dialog = FileDialog.new()
		_file_dialog.title = "Importer un modele GLB / glTF"
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		_file_dialog.filters = PackedStringArray(["*.glb ; Modele GLB", "*.gltf ; Modele glTF"])
		_file_dialog.use_native_dialog = true
		_file_dialog.file_selected.connect(_on_upload_file_selected)
		add_child(_file_dialog)
	_file_dialog.popup_centered(Vector2i(860, 560))


func _on_upload_file_selected(src_path: String) -> void:
	if src_path == "" or not FileAccess.file_exists(src_path):
		return
	var base := src_path.get_file().get_basename().to_lower()
	var clean := ""
	for ch in base:
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "-" or ch == "_":
			clean += ch
		elif ch == " " or ch == ".":
			clean += "-"
	if clean == "":
		clean = "modele"
	var ext := src_path.get_extension().to_lower()
	if ext == "":
		ext = "glb"
	var abs_dir := ProjectSettings.globalize_path(SableLayout.UPLOAD_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var fname := clean + "." + ext
	var n := 2
	while FileAccess.file_exists(SableLayout.UPLOAD_DIR + fname):
		fname = "%s-%d.%s" % [clean, n, ext]
		n += 1
	var dst_res := SableLayout.UPLOAD_DIR + fname
	var dst_abs := ProjectSettings.globalize_path(dst_res)
	var err := DirAccess.copy_absolute(src_path, dst_abs)
	if err != OK:
		_show_status("Echec de la copie du modele (erreur %d)." % err)
		return
	# glTF + ressources externes : copie le dossier complet s'il y a un .gltf.
	if ext == "gltf":
		var src_dir := src_path.get_base_dir()
		var d := DirAccess.open(src_dir)
		if d != null:
			d.list_dir_begin()
			var fn := d.get_next()
			while fn != "":
				if not d.current_is_dir() and fn != src_path.get_file():
					var lf := fn.to_lower()
					if lf.ends_with(".bin") or lf.ends_with(".jpg") or lf.ends_with(".jpeg") or lf.ends_with(".png"):
						DirAccess.copy_absolute(src_dir.path_join(fn), abs_dir.path_join(fn))
				fn = d.get_next()
			d.list_dir_end()
	var uid := "up_%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	var label := src_path.get_file().get_basename().replace("_", " ").replace("-", " ").capitalize()
	var tris := 0
	var tpl := _get_template(dst_res)
	if not tpl.is_empty():
		tris = int(tpl.get("tris", 0))
	_uploads.append({
		"id": uid, "title": label, "path": dst_res, "category": "uploads",
		"source": src_path, "tris": tris, "uploaded": Time.get_datetime_string_from_system(true),
	})
	SableLayout.save_uploads_index(_uploads)
	_load_library()
	_refresh_category_options()
	_current_cat = "uploads"
	_refresh_category_options()
	_refresh_item_list()
	# Selectionne l'import pour permettre de lui assigner une categorie.
	for li in range(_item_list.item_count):
		var vi := int(_item_list.get_item_metadata(li))
		if vi >= 0 and vi < _visible_items.size() and str((_visible_items[vi] as Dictionary).get("uid", "")) == uid:
			_item_list.select(li)
			break
	_update_upload_controls()
	_show_status("Modele importe : %s (%d tris). Choisissez sa categorie puis Placez." % [fname, tris])


# ===========================================================================
# Modeles : templates normalises (pivot = base centree X/Z, Y = 0)
# ===========================================================================
func _get_template(path: String) -> Dictionary:
	if _template_cache.has(path):
		return _template_cache[path] as Dictionary
	var pivot := SableLayout.build_visual(path)
	if pivot == null:
		_template_cache[path] = {}
		push_warning("MapEditor: modele introuvable %s" % path)
		return {}
	var aabb := SableLayout.mesh_aabb(pivot)
	var tris := SableLayout.count_tris(pivot)
	var tpl := {"template": pivot, "aabb": aabb, "tris": tris}
	_template_cache[path] = tpl
	return tpl


func _spawn_model(path: String) -> Node3D:
	var tpl := _get_template(path)
	if tpl.is_empty():
		return null
	var src: Node3D = tpl["template"]
	var dup := src.duplicate() as Node3D
	dup.name = "Model"
	return dup


# ===========================================================================
# Interface (HUD editeur)
# ===========================================================================
func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 10
	add_child(_ui)
	var root_c := Control.new()
	root_c.name = "EditorUi"
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(root_c)

	# --- Barre superieure ---
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = 38
	root_c.add_child(bar)
	_top_bar = HBoxContainer.new()
	_top_bar.add_theme_constant_override("separation", 6)
	bar.add_child(_top_bar)
	_add_btn(_top_bar, "Sauver (Ctrl+S)", _save_layout, "Sauvegarde res://data/sable_layout.json")
	_add_btn(_top_bar, "Annuler", _undo_last, "Ctrl+Z")
	_undo_btn = _add_btn(_top_bar, "Retablir", _redo_last, "Ctrl+Y")
	_top_bar.add_child(VSeparator.new())
	_add_btn(_top_bar, "Attacher (P)", _attach_selected, "Attache les objets selectionnes a l'objet principal")
	_add_btn(_top_bar, "Detacher (O)", _detach_selected, "Detache du parent en gardant la position monde")
	_add_btn(_top_bar, "Dupliquer (Ctrl+D)", _duplicate_selected, "")
	_add_btn(_top_bar, "Copier (Ctrl+C)", _copy_selected, "")
	_add_btn(_top_bar, "Coller (Ctrl+V)", _paste_clipboard, "")
	_add_btn(_top_bar, "Supprimer (Suppr)", _delete_selected, "")
	_top_bar.add_child(VSeparator.new())
	_add_btn(_top_bar, "Mode marche (F5)", _toggle_walk, "Parcourir la carte a pied (collisions)")
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar.add_child(spacer)
	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.clip_text = true
	_status_lbl.custom_minimum_size.x = 360
	_top_bar.add_child(_status_lbl)

	# --- Panneau gauche : bibliotheque + placement ---
	_left_panel = PanelContainer.new()
	_left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_left_panel.offset_left = 8
	_left_panel.offset_top = 46
	_left_panel.offset_right = 8 + 328
	_left_panel.offset_bottom = -32
	root_c.add_child(_left_panel)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 4)
	_left_panel.add_child(lv)
	lv.add_child(_heading("BIBLIOTHEQUE"))
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Rechercher un modele..."
	_search_edit.clear_button_enabled = true
	_search_edit.text_changed.connect(_on_search_changed)
	lv.add_child(_search_edit)
	_cat_opt = OptionButton.new()
	_cat_opt.focus_mode = Control.FOCUS_NONE
	_cat_opt.item_selected.connect(_on_category_selected)
	lv.add_child(_cat_opt)
	_item_list = ItemList.new()
	_item_list.custom_minimum_size = Vector2(0, 250)
	_item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_item_list.focus_mode = Control.FOCUS_NONE
	_item_list.item_selected.connect(_on_item_selected)
	lv.add_child(_item_list)
	_add_btn(lv, "Importer un GLB...", _on_upload_pressed, "Copie le modele dans res://assets/models/vinish/uploads/ et l'ajoute a la bibliotheque")
	_up_info = Label.new()
	_up_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_up_info.add_theme_font_size_override("font_size", 11)
	lv.add_child(_up_info)
	var uh := HBoxContainer.new()
	lv.add_child(uh)
	_up_cat_opt = OptionButton.new()
	_up_cat_opt.focus_mode = Control.FOCUS_NONE
	_up_cat_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	uh.add_child(_up_cat_opt)
	_up_assign_btn = Button.new()
	_up_assign_btn.text = "Assigner"
	_up_assign_btn.focus_mode = Control.FOCUS_NONE
	_up_assign_btn.pressed.connect(_on_upload_assign)
	uh.add_child(_up_assign_btn)
	lv.add_child(HSeparator.new())
	lv.add_child(_heading("PLACEMENT (ICARUS)"))
	_chain_chk = CheckBox.new()
	_chain_chk.text = "Pose en chaine (rester en placement)"
	_chain_chk.focus_mode = Control.FOCUS_NONE
	_chain_chk.toggled.connect(func(v: bool) -> void: _chain = v)
	lv.add_child(_chain_chk)
	_attach_chk = CheckBox.new()
	_attach_chk.text = "Attachement auto sur les objets"
	_attach_chk.button_pressed = true
	_attach_chk.focus_mode = Control.FOCUS_NONE
	_attach_chk.toggled.connect(func(v: bool) -> void: _auto_attach = v)
	lv.add_child(_attach_chk)
	_edge_chk = CheckBox.new()
	_edge_chk.text = "Snap aretes / surfaces des objets"
	_edge_chk.button_pressed = true
	_edge_chk.focus_mode = Control.FOCUS_NONE
	_edge_chk.toggled.connect(func(v: bool) -> void: _snap_edges = v)
	lv.add_child(_edge_chk)
	var gh := HBoxContainer.new()
	lv.add_child(gh)
	_snap_chk = CheckBox.new()
	_snap_chk.text = "Snap grille"
	_snap_chk.button_pressed = true
	_snap_chk.focus_mode = Control.FOCUS_NONE
	_snap_chk.toggled.connect(func(v: bool) -> void: _snap_grid = v)
	gh.add_child(_snap_chk)
	_grid_opt = OptionButton.new()
	_grid_opt.focus_mode = Control.FOCUS_NONE
	for gs in GRID_OPTIONS:
		_grid_opt.add_item("%s m" % str(gs))
	_grid_opt.select(2)
	_grid_opt.item_selected.connect(func(i: int) -> void: _grid_step = float(GRID_OPTIONS[clampi(i, 0, GRID_OPTIONS.size() - 1)]))
	gh.add_child(_grid_opt)
	_add_btn(lv, "Placer l'element selectionne (Entree)", _start_placing_selected, "Active le fantome de placement du modele selectionne dans la liste")
	var tip := Label.new()
	tip.text = "Fantome : clic gauche = poser | molette = pivoter 15° | Echap = quitter"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 11)
	lv.add_child(tip)

	# --- Panneau droit : calques, outliner, proprietes ---
	_right_panel = PanelContainer.new()
	_right_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_right_panel.offset_left = -8 - 344
	_right_panel.offset_top = 46
	_right_panel.offset_right = -8
	_right_panel.offset_bottom = -32
	root_c.add_child(_right_panel)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 4)
	_right_panel.add_child(rv)
	rv.add_child(_heading("CALQUES"))
	var lg := GridContainer.new()
	lg.columns = 2
	rv.add_child(lg)
	for layer_name in SableLayout.LAYERS:
		var cb := CheckBox.new()
		cb.text = str(layer_name)
		cb.button_pressed = true
		cb.focus_mode = Control.FOCUS_NONE
		var lname := str(layer_name)
		cb.toggled.connect(func(v: bool) -> void: _set_layer_visible(lname, v))
		lg.add_child(cb)
		_layer_boxes[lname] = cb
	rv.add_child(HSeparator.new())
	rv.add_child(_heading("OUTLINER (CTRL+CLIC = MULTI)"))
	_outliner = Tree.new()
	_outliner.columns = 2
	_outliner.column_titles_visible = true
	_outliner.set_column_title(0, "Objet")
	_outliner.set_column_title(1, "Calque")
	_outliner.set_column_expand(0, true)
	_outliner.set_column_custom_minimum_width(1, 92)
	_outliner.hide_root = false
	_outliner.select_mode = Tree.SELECT_MULTI
	_outliner.custom_minimum_size = Vector2(0, 190)
	_outliner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_outliner.focus_mode = Control.FOCUS_NONE
	_outliner.item_selected.connect(_on_outliner_selected)
	_outliner.multi_selected.connect(func(_i: TreeItem, _c: int, _s: bool) -> void: _on_outliner_selected())
	rv.add_child(_outliner)
	_sel_label = Label.new()
	_sel_label.add_theme_font_size_override("font_size", 11)
	_sel_label.text = "Aucune selection"
	rv.add_child(_sel_label)
	rv.add_child(HSeparator.new())
	rv.add_child(_heading("PROPRIETES (LOCAL / PARENT)"))
	var nh := HBoxContainer.new()
	rv.add_child(nh)
	var nl := Label.new()
	nl.text = "Nom"
	nh.add_child(nl)
	_name_edit = LineEdit.new()
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_submitted.connect(func(_t: String) -> void: _on_name_changed())
	_name_edit.focus_exited.connect(_on_name_changed)
	nh.add_child(_name_edit)
	_props_grid_setup(rv)
	var lh := HBoxContainer.new()
	rv.add_child(lh)
	var ll := Label.new()
	ll.text = "Calque"
	lh.add_child(ll)
	_layer_opt = OptionButton.new()
	_layer_opt.focus_mode = Control.FOCUS_NONE
	_layer_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for layer_name in SableLayout.LAYERS:
		_layer_opt.add_item(str(layer_name))
	_layer_opt.item_selected.connect(_on_layer_selected)
	lh.add_child(_layer_opt)
	var bh := HBoxContainer.new()
	rv.add_child(bh)
	_lock_btn = _add_btn(bh, "Verrouiller", _toggle_lock_selected, "")
	_hide_btn = _add_btn(bh, "Masquer", _toggle_hide_selected, "")
	_add_btn(bh, "Focus (F)", _focus_selection, "")
	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 11)
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.text = ""
	rv.add_child(_stats_lbl)

	# --- Aide en bas ---
	var help_panel := PanelContainer.new()
	help_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	help_panel.offset_top = -26
	help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_c.add_child(help_panel)
	_help_lbl = Label.new()
	_help_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_lbl.add_theme_font_size_override("font_size", 11)
	_help_lbl.text = HELP_TEXT
	help_panel.add_child(_help_lbl)

	_refresh_category_options()
	_refresh_upload_category_options()
	_refresh_item_list()
	_update_stats()


func _heading(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#e6b87f"))
	return l


func _add_btn(parent: Node, text: String, cb: Callable, tip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if tip != "":
		b.tooltip_text = tip
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _props_grid_setup(parent: Node) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	parent.add_child(grid)
	var rows := [["Position", 0.0, 0.25], ["Rotation °", 0.0, 1.0], ["Echelle", 1.0, 0.05]]
	var idx := 0
	for row_v in rows:
		var row: Array = row_v
		var lbl := Label.new()
		lbl.text = str(row[0])
		lbl.add_theme_font_size_override("font_size", 11)
		grid.add_child(lbl)
		for axis in 3:
			var sb := SpinBox.new()
			sb.min_value = -99999.0
			sb.max_value = 99999.0
			sb.step = float(row[2])
			sb.value = float(row[1])
			sb.custom_minimum_size.x = 70
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sb.select_all_on_focus = true
			sb.value_changed.connect(_on_spin_changed.bind(idx))
			grid.add_child(sb)
			_spins.append(sb)
			idx += 1


func _show_status(txt: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = txt


func _set_label_text(lbl: Label, txt: String) -> void:
	if lbl != null:
		lbl.text = txt


func _update_stats() -> void:
	if _stats_lbl == null:
		return
	var tris := 0
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var path := str((o_v as Dictionary).get("path", ""))
		if _template_cache.has(path):
			var tpl: Dictionary = _template_cache[path]
			if not tpl.is_empty():
				tris += int(tpl.get("tris", 0))
	_stats_lbl.text = "%d objet(s) | ~%d tris visibles | %d calques | Undo %d / Redo %d" % [
		_objects.size(), tris, SableLayout.LAYERS.size(), _undo.size(), _redo.size(),
	]
	if _undo_btn != null:
		_undo_btn.disabled = _undo.is_empty()
		_redo_btn.disabled = _redo.is_empty()


# ===========================================================================
# Evenements UI
# ===========================================================================
func _on_search_changed(txt: String) -> void:
	_search_text = txt
	_refresh_item_list()


func _on_category_selected(idx: int) -> void:
	if idx < 0:
		return
	_current_cat = str(_cat_opt.get_item_metadata(idx))
	_refresh_item_list()


func _on_item_selected(_idx: int) -> void:
	_update_upload_controls()


func _start_placing_selected() -> void:
	var it := _selected_library_item()
	if it.is_empty():
		_show_status("Selectionnez d'abord un modele dans la bibliotheque.")
		return
	_begin_placing(it)


func _begin_placing(item: Dictionary) -> void:
	var path := str(item.get("path", ""))
	if _get_template(path).is_empty():
		_show_status("Modele introuvable : %s" % path)
		return
	_placing = item.duplicate()
	_ghost_yaw_deg = 0.0
	_ghost_parent = ""
	_ghost_valid = false
	if _ghost_model != null and is_instance_valid(_ghost_model):
		_ghost_model.queue_free()
	_ghost_model = _spawn_model(path)
	_ghost_root.add_child(_ghost_model)
	_ghost_root.visible = true
	_show_status("Placement : %s — clic gauche pour poser, molette pour pivoter, Echap pour annuler." % str(item.get("title", path)))


func _cancel_placing(show_msg: bool = true) -> void:
	_placing = {}
	_ghost_valid = false
	_ghost_parent = ""
	if _ghost_model != null and is_instance_valid(_ghost_model):
		_ghost_model.queue_free()
	_ghost_model = null
	if _ghost_root != null:
		_ghost_root.visible = false
	if _ghost_box_mesh != null:
		_ghost_box_mesh.clear_surfaces()
	if show_msg:
		_show_status("Placement annule.")


func _set_layer_visible(layer_name: String, vis: bool) -> void:
	for o_v in _objects:
		if o_v is Dictionary and str((o_v as Dictionary).get("layer", "")) == layer_name:
			_apply_node_visibility(str((o_v as Dictionary).get("id", "")))
	if _ghost_root != null and _ghost_root.visible:
		_update_ghost_visibility()


func _layer_visible(layer_name: String) -> bool:
	if _layer_boxes.has(layer_name):
		var b := _layer_boxes[layer_name] as CheckBox
		if b != null:
			return b.button_pressed
	return true


# ===========================================================================
# Layout : ids, index, noeuds de scene
# ===========================================================================
func _update_id_seq() -> void:
	_id_seq = 1
	var max_n := 0
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var id := str((o_v as Dictionary).get("id", ""))
		if id.begins_with("o") and id.substr(1).is_valid_int():
			max_n = maxi(max_n, int(id.substr(1)))
	_id_seq = max_n + 1


func _new_id() -> String:
	while true:
		var cand := "o%d" % _id_seq
		_id_seq += 1
		if not _by_id.has(cand):
			return cand
	return "o%d" % _id_seq


func _ensure_ids() -> void:
	_rebuild_by_id()
	var seen: Dictionary = {}
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		var id := str(o.get("id", ""))
		if id == "" or seen.has(id):
			id = _new_id()
			o["id"] = id
		seen[id] = true
		var par := str(o.get("parent", ""))
		if par != "" and not seen.has(par) and par == id:
			o["parent"] = ""
	_rebuild_by_id()
	# Nettoie les parents inexistants ou cycliques.
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		var par := str(o.get("parent", ""))
		if par != "" and (not _by_id.has(par) or _is_ancestor(str(o["id"]), par)):
			o["parent"] = ""
	_update_id_seq()


func _rebuild_by_id() -> void:
	_by_id.clear()
	for o_v in _objects:
		if o_v is Dictionary:
			_by_id[str((o_v as Dictionary).get("id", ""))] = o_v


func _is_ancestor(ancestor_id: String, of_id: String) -> bool:
	var cur := of_id
	var guard := 0
	while cur != "" and guard < 64:
		guard += 1
		if cur == ancestor_id:
			return true
		if not _by_id.has(cur):
			return false
		cur = str((_by_id[cur] as Dictionary).get("parent", ""))
	return false


func _obj(id: String) -> Dictionary:
	if _by_id.has(id):
		return _by_id[id] as Dictionary
	return {}


func _parent_world(id: String) -> Transform3D:
	var o := _obj(id)
	if o.is_empty():
		return Transform3D.IDENTITY
	var par := str(o.get("parent", ""))
	if par == "" or not _by_id.has(par):
		return Transform3D.IDENTITY
	return SableLayout.world_xf(par, _by_id)


func _world_xf(id: String) -> Transform3D:
	return SableLayout.world_xf(id, _by_id)


func _tpl_for(o: Dictionary) -> Dictionary:
	return _get_template(str(o.get("path", "")))


func _aabb_for(o: Dictionary) -> AABB:
	var tpl := _tpl_for(o)
	if tpl.is_empty():
		return AABB(Vector3(-0.3, 0.0, -0.3), Vector3(0.6, 0.6, 0.6))
	return tpl["aabb"] as AABB


func _r4(v: float) -> float:
	if absf(v) < 0.00005:
		return 0.0
	return snappedf(v, 0.0001)


func _write_xf(o: Dictionary, xf: Transform3D) -> void:
	var scl := xf.basis.get_scale()
	var rb := xf.basis.orthonormalized()
	if rb.determinant() < 0.0:
		rb.x = -rb.x
	var e := rb.get_euler()
	o["pos"] = [_r4(xf.origin.x), _r4(xf.origin.y), _r4(xf.origin.z)]
	o["rot"] = [_r4(rad_to_deg(e.x)), _r4(rad_to_deg(e.y)), _r4(rad_to_deg(e.z))]
	o["scale"] = [maxf(0.01, _r4(absf(scl.x))), maxf(0.01, _r4(absf(scl.y))), maxf(0.01, _r4(absf(scl.z)))]


func _set_local_xf(id: String, local: Transform3D) -> void:
	var o := _obj(id)
	if o.is_empty():
		return
	_write_xf(o, local)
	_refresh_node_transform(id)


func _set_world_xf(id: String, world: Transform3D) -> void:
	var o := _obj(id)
	if o.is_empty():
		return
	var local := _parent_world(id).affine_inverse() * world
	_write_xf(o, local)
	_refresh_node_transform(id)


func _refresh_node_transform(id: String) -> void:
	if not _node_by_id.has(id):
		return
	var n := _node_by_id[id] as Node3D
	var o := _obj(id)
	if n != null and not o.is_empty():
		n.transform = SableLayout.local_xf(o)


func _make_object_node(o: Dictionary) -> Node3D:
	var id := str(o.get("id", ""))
	var node := Node3D.new()
	node.name = "O_" + id
	node.set_meta("obj_id", id)
	node.transform = SableLayout.local_xf(o)
	var model := _spawn_model(str(o.get("path", "")))
	if model == null:
		var ph := MeshInstance3D.new()
		ph.name = "MissingModel"
		var bm := BoxMesh.new()
		bm.size = Vector3(0.6, 0.6, 0.6)
		bm.material = Sable2Generator.material_for("groundRocks")
		ph.mesh = bm
		ph.position.y = 0.3
		node.add_child(ph)
	else:
		node.add_child(model)
	# Collision (calque 2) : uniquement pour le mode marche (le rayon d'edition
	# physique utilise le masque 1 ; les objets du layout sont testes par AABB).
	var aabb := _aabb_for(o)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = LAYOUT_LAYER_BIT
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = aabb.size.max(Vector3(0.05, 0.05, 0.05))
	var cs := CollisionShape3D.new()
	cs.name = "Box"
	cs.shape = shape
	cs.position = aabb.get_center()
	body.add_child(cs)
	node.add_child(body)
	node.visible = not bool(o.get("hidden", false)) and _layer_visible(str(o.get("layer", "Divers")))
	return node


func _apply_node_visibility(id: String) -> void:
	if not _node_by_id.has(id):
		return
	var n := _node_by_id[id] as Node3D
	var o := _obj(id)
	if n == null or o.is_empty():
		return
	n.visible = not bool(o.get("hidden", false)) and _layer_visible(str(o.get("layer", "Divers")))


func _reparent_node(id: String) -> void:
	if not _node_by_id.has(id):
		return
	var node := _node_by_id[id] as Node3D
	var o := _obj(id)
	if node == null or o.is_empty():
		return
	var par := str(o.get("parent", ""))
	var target: Node3D = _vis_root
	if par != "" and par != id and _node_by_id.has(par):
		target = _node_by_id[par] as Node3D
	if node.get_parent() != target and target != null:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		target.add_child(node)
	node.transform = SableLayout.local_xf(o)


func _rebuild_all_nodes() -> void:
	if _vis_root == null:
		return
	for ch in _vis_root.get_children():
		_vis_root.remove_child(ch)
		ch.queue_free()
	_node_by_id.clear()
	_rebuild_by_id()
	_ensure_parent_cycles()
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		if _by_id.get(str(o.get("id", ""))) != o:
			continue
		var node := _make_object_node(o)
		_vis_root.add_child(node)
		_node_by_id[str(o["id"])] = node
	# Place chaque noeud sous son parent (ou la racine du layout).
	for o_v in _objects:
		if o_v is Dictionary:
			_reparent_node(str((o_v as Dictionary).get("id", "")))
	_update_gizmo_mesh()
	_update_selection_outline()
	_update_stats()


func _ensure_parent_cycles() -> void:
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		var par := str(o.get("parent", ""))
		if par != "" and (not _by_id.has(par) or _is_ancestor(str(o.get("id", "")), par)):
			o["parent"] = ""


# ===========================================================================
# Selection
# ===========================================================================
func _prune_selection() -> void:
	var kept: Array = []
	for id_v in _selected:
		var id := str(id_v)
		if _by_id.has(id):
			kept.append(id)
	_selected = kept
	if not _by_id.has(_primary):
		_primary = str(_selected[_selected.size() - 1]) if not _selected.is_empty() else ""


func _select_only(id: String) -> void:
	_selected = [] if id == "" else [id]
	_primary = id if id != "" else ""
	_after_selection_change()


func _toggle_selection(id: String) -> void:
	if _selected.has(id):
		_selected.erase(id)
		if _primary == id:
			_primary = str(_selected[_selected.size() - 1]) if not _selected.is_empty() else ""
	else:
		_selected.append(id)
		_primary = id
	_after_selection_change()


func _select_all() -> void:
	_selected.clear()
	for o_v in _objects:
		if o_v is Dictionary:
			var id := str((o_v as Dictionary).get("id", ""))
			if id != "":
				_selected.append(id)
	_primary = str(_selected[_selected.size() - 1]) if not _selected.is_empty() else ""
	_after_selection_change()


func _after_selection_change(sync_tree: bool = true) -> void:
	_prune_selection()
	if sync_tree:
		_sync_outliner_selection()
	_sync_props()
	_update_selection_outline()
	_update_gizmo_mesh()


func _top_selected(include_locked: bool = false) -> Array:
	var out: Array = []
	for id_v in _selected:
		var id := str(id_v)
		var o := _obj(id)
		if o.is_empty():
			continue
		if not include_locked and bool(o.get("locked", false)):
			continue
		var par := str(o.get("parent", ""))
		if par != "" and _selected.has(par) and _by_id.has(par):
			continue
		out.append(id)
	return out


func _descendants(id: String) -> Array:
	var out: Array = []
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var oid := str((o_v as Dictionary).get("id", ""))
		if oid != id and _is_ancestor(id, oid):
			out.append(oid)
	return out


# ===========================================================================
# Outliner
# ===========================================================================
func _refresh_outliner() -> void:
	if _outliner == null:
		return
	_outliner_sync = true
	_outliner.clear()
	var root := _outliner.create_item()
	root.set_text(0, "Sable II (%d)" % _objects.size())
	root.set_text(1, "")
	_rebuild_by_id()
	var added: Dictionary = {}
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		var par := str(o.get("parent", ""))
		if par == "" or not _by_id.has(par) or par == str(o.get("id", "")):
			_outliner_add(root, str(o["id"]), added)
	for o_v in _objects:
		if o_v is Dictionary:
			var id := str((o_v as Dictionary).get("id", ""))
			if not added.has(id):
				_outliner_add(root, id, added)
	root.collapsed = false
	_outliner_sync = false
	_update_stats()


func _outliner_add(parent: TreeItem, id: String, added: Dictionary) -> void:
	if added.has(id):
		return
	var o := _obj(id)
	if o.is_empty():
		return
	added[id] = true
	var it := parent.create_child()
	it.set_text(0, str(o.get("name", id)))
	it.set_text(1, str(o.get("layer", "Divers")))
	it.set_metadata(0, id)
	var flags := ""
	if bool(o.get("hidden", false)):
		flags += " [masque]"
	if bool(o.get("locked", false)):
		flags += " [verrou]"
	if flags != "":
		it.set_suffix(0, flags)
		it.set_custom_color(0, Color(0.62, 0.62, 0.66))
	if _selected.has(id):
		it.set_selected(0, true)
	it.collapsed = false
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var co: Dictionary = o_v
		if str(co.get("parent", "")) == id and str(co.get("id", "")) != id:
			_outliner_add(it, str(co["id"]), added)


func _collect_tree_items(item: TreeItem, out: Array) -> void:
	if item == null:
		return
	if item.get_metadata(0) is String and str(item.get_metadata(0)) != "":
		out.append(item)
	var ch := item.get_first_child()
	while ch != null:
		_collect_tree_items(ch, out)
		ch = ch.get_next()


func _sync_outliner_selection() -> void:
	if _outliner == null:
		return
	_outliner_sync = true
	var items: Array = []
	_collect_tree_items(_outliner.get_root(), items)
	for it_v in items:
		var it := it_v as TreeItem
		var id := str(it.get_metadata(0))
		it.set_selected(0, _selected.has(id))
	_outliner_sync = false


func _on_outliner_selected() -> void:
	if _outliner_sync or _outliner == null:
		return
	var items: Array = []
	_collect_tree_items(_outliner.get_root(), items)
	var new_sel: Array = []
	for it_v in items:
		var it := it_v as TreeItem
		if it.is_selected(0):
			new_sel.append(str(it.get_metadata(0)))
	_selected = new_sel
	var last := str(_selected[_selected.size() - 1]) if not _selected.is_empty() else ""
	# Conserve l'objet principal s'il fait toujours partie de la selection.
	if not _selected.has(_primary):
		_primary = last
	_after_selection_change(false)


# ===========================================================================
# Proprietes numeriques
# ===========================================================================
func _sync_props() -> void:
	if _spins.is_empty():
		return
	_syncing_ui = true
	var o := _obj(_primary)
	var has := not o.is_empty()
	_name_edit.editable = has
	_layer_opt.disabled = not has
	_lock_btn.disabled = not has
	_hide_btn.disabled = not has
	if has:
		if not _name_edit.has_focus():
			_name_edit.text = str(o.get("name", ""))
		var pos: Array = o.get("pos", [0.0, 0.0, 0.0])
		var rot: Array = o.get("rot", [0.0, 0.0, 0.0])
		var scl: Array = o.get("scale", [1.0, 1.0, 1.0])
		for i in range(3):
			(_spins[i] as SpinBox).set_value_no_signal(float(pos[i]))
			(_spins[3 + i] as SpinBox).set_value_no_signal(float(rot[i]))
			(_spins[6 + i] as SpinBox).set_value_no_signal(float(scl[i]))
		var layer := str(o.get("layer", "Divers"))
		var li := SableLayout.LAYERS.find(layer)
		_layer_opt.select(maxi(0, li))
		_lock_btn.text = "Deverrouiller" if bool(o.get("locked", false)) else "Verrouiller"
		_hide_btn.text = "Afficher" if bool(o.get("hidden", false)) else "Masquer"
		for i in range(_spins.size()):
			(_spins[i] as SpinBox).editable = not bool(o.get("locked", false))
	else:
		if not _name_edit.has_focus():
			_name_edit.text = ""
		for sb_v in _spins:
			(sb_v as SpinBox).set_value_no_signal(0.0)
		_lock_btn.text = "Verrouiller"
		_hide_btn.text = "Masquer"
	_syncing_ui = false
	# Resume de selection.
	if _sel_label != null:
		if _selected.is_empty():
			_sel_label.text = "Aucune selection"
		else:
			var o2 := _obj(_primary)
			var extra := ""
			var par := str(o2.get("parent", ""))
			if par != "" and _by_id.has(par):
				extra = " | parent: %s" % str((_by_id[par] as Dictionary).get("name", par))
			_sel_label.text = "Selection : %d objet(s) | principal: %s%s" % [_selected.size(), str(o2.get("name", _primary)), extra]
	_update_stats()


func _on_spin_changed(value: float, idx: int) -> void:
	if _syncing_ui:
		return
	var o := _obj(_primary)
	if o.is_empty() or bool(o.get("locked", false)):
		return
	var kind := idx / 3
	var axis := idx % 3
	var targets := _top_selected()
	if targets.is_empty():
		return
	var arr_key := "pos" if kind == 0 else ("rot" if kind == 1 else "scale")
	var old_arr: Array = o.get(arr_key, [0.0, 0.0, 0.0])
	var old_v := float(old_arr[axis])
	_push_undo()
	if kind == 2:
		var ratio := value / old_v if absf(old_v) > 0.0001 else 1.0
		for id_v in targets:
			var to := _obj(str(id_v))
			var sc: Array = to.get("scale", [1.0, 1.0, 1.0])
			sc[axis] = maxf(0.01, _r4(float(sc[axis]) * ratio))
			to["scale"] = sc
			_refresh_node_transform(str(id_v))
	else:
		var delta := value - old_v
		for id_v in targets:
			var to := _obj(str(id_v))
			var arr: Array = to.get(arr_key, [0.0, 0.0, 0.0])
			arr[axis] = _r4(float(arr[axis]) + delta)
			if kind == 0 and _snap_grid and axis == 1:
				arr[axis] = _r4(snappedf(float(arr[axis]), _grid_step))
			to[arr_key] = arr
			_refresh_node_transform(str(id_v))
	_dirty = true
	_sync_props()
	_update_selection_outline()
	_update_gizmo_mesh()


func _on_name_changed() -> void:
	if _syncing_ui:
		return
	var o := _obj(_primary)
	if o.is_empty():
		return
	var txt := _name_edit.text.strip_edges()
	if txt == "" or txt == str(o.get("name", "")):
		_sync_props()
		return
	_push_undo()
	o["name"] = txt
	_refresh_outliner()
	_show_status("Renomme : %s" % txt)


func _on_layer_selected(idx: int) -> void:
	if _syncing_ui or idx < 0 or idx >= SableLayout.LAYERS.size():
		return
	var layer := str(SableLayout.LAYERS[idx])
	var targets: Array = []
	for id_v in _selected:
		var o := _obj(str(id_v))
		if not o.is_empty() and not bool(o.get("locked", false)) and str(o.get("layer", "")) != layer:
			targets.append(str(id_v))
	if targets.is_empty():
		return
	_push_undo()
	for id_v in targets:
		(_by_id[str(id_v)] as Dictionary)["layer"] = layer
		_apply_node_visibility(str(id_v))
	_refresh_outliner()
	_sync_props()


func _toggle_lock_selected() -> void:
	var o := _obj(_primary)
	if o.is_empty():
		return
	var new_val := not bool(o.get("locked", false))
	_push_undo()
	for id_v in _selected:
		var to := _obj(str(id_v))
		if not to.is_empty():
			to["locked"] = new_val
	_refresh_outliner()
	_sync_props()
	_show_status("Selection %s." % ("verrouillee" if new_val else "deverrouillee"))


func _toggle_hide_selected() -> void:
	var o := _obj(_primary)
	if o.is_empty():
		return
	var new_val := not bool(o.get("hidden", false))
	_push_undo()
	for id_v in _selected:
		var to := _obj(str(id_v))
		if not to.is_empty():
			to["hidden"] = new_val
			_apply_node_visibility(str(id_v))
	_refresh_outliner()
	_sync_props()
	_update_selection_outline()


# ===========================================================================
# Undo / Redo / sauvegarde
# ===========================================================================
func _snapshot() -> String:
	return JSON.stringify(_objects)


func _push_undo() -> void:
	_undo.append(_snapshot())
	while _undo.size() > MAX_UNDO:
		_undo.pop_front()
	_redo.clear()
	_dirty = true
	_update_stats()


func _restore_snapshot(snap: String) -> void:
	var parsed: Variant = JSON.parse_string(snap)
	if not (parsed is Array):
		return
	var norm := SableLayout.normalize_layout({"objects": parsed})
	_objects = norm.get("objects", [])
	_layout["objects"] = _objects
	_rebuild_by_id()
	_rebuild_all_nodes()
	_prune_selection()
	_refresh_outliner()
	_sync_outliner_selection()
	_sync_props()
	_dirty = true


func _undo_last() -> void:
	if _undo.is_empty():
		_show_status("Rien a annuler.")
		return
	_redo.append(_snapshot())
	var snap: String = _undo.pop_back()
	_restore_snapshot(snap)
	_show_status("Annulation (%d restant)." % _undo.size())


func _redo_last() -> void:
	if _redo.is_empty():
		_show_status("Rien a retablir.")
		return
	_undo.append(_snapshot())
	var snap: String = _redo.pop_back()
	_restore_snapshot(snap)
	_show_status("Retabli (%d restant)." % _redo.size())


func _save_layout() -> void:
	var out := SableLayout.empty_layout()
	out["map"] = "sable"
	out["objects"] = _objects
	var ok := SableLayout.save_file(out, SAVE_PATH)
	if ok:
		_dirty = false
		_show_status("Sauvegarde OK : %s (%d objets, %s)" % [SAVE_PATH, _objects.size(), Time.get_time_string_from_system()])
	else:
		_show_status("ECHEC sauvegarde : %s" % SAVE_PATH)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _dirty and not OS.get_cmdline_user_args().has("--selftest"):
		_save_layout()


# ===========================================================================
# Clipboard / duplication / suppression
# ===========================================================================
func _collect_clip(roots: Array) -> Array:
	var ids: Array = []
	for r_v in roots:
		var rid := str(r_v)
		if not _by_id.has(rid):
			continue
		ids.append(rid)
		for d in _descendants(rid):
			if not ids.has(d):
				ids.append(d)
	var arr: Array = []
	for id_v in ids:
		arr.append((_by_id[str(id_v)] as Dictionary).duplicate(true))
	return arr


func _paste_clip(clip: Array, offset: Vector3) -> Array:
	if clip.is_empty():
		return []
	_push_undo()
	var mapping: Dictionary = {}
	for c_v in clip:
		if not (c_v is Dictionary):
			continue
		var old_id := str((c_v as Dictionary).get("id", ""))
		mapping[old_id] = _new_id()
	var created: Array = []
	for c_v in clip:
		if not (c_v is Dictionary):
			continue
		var src: Dictionary = c_v
		var o := src.duplicate(true)
		var old_id := str(src.get("id", ""))
		o["id"] = str(mapping[old_id])
		var old_par := str(src.get("parent", ""))
		if old_par != "" and mapping.has(old_par):
			o["parent"] = str(mapping[old_par])
		else:
			o["parent"] = ""
			var pos: Array = o.get("pos", [0.0, 0.0, 0.0])
			pos[0] = _r4(float(pos[0]) + offset.x)
			pos[1] = _r4(float(pos[1]) + offset.y)
			pos[2] = _r4(float(pos[2]) + offset.z)
			o["pos"] = pos
		_objects.append(o)
		created.append(str(o["id"]))
	_rebuild_by_id()
	_rebuild_all_nodes()
	_selected = created.duplicate()
	_primary = str(created[created.size() - 1]) if not created.is_empty() else ""
	_refresh_outliner()
	_after_selection_change()
	_show_status("%d objet(s) colle(s)/duplique(s)." % created.size())
	return created


func _copy_selected() -> void:
	if _selected.is_empty():
		_show_status("Rien a copier.")
		return
	_clipboard = _collect_clip(_top_selected(true))
	if not _clipboard.is_empty():
		_show_status("%d objet(s) copie(s)." % _clipboard.size())


func _paste_clipboard() -> void:
	if _clipboard.is_empty():
		_show_status("Presse-papier vide.")
		return
	_paste_clip(_clipboard, Vector3(1.5, 0.0, 1.5))


func _duplicate_selected() -> void:
	var roots := _top_selected()
	if roots.is_empty():
		_show_status("Aucun objet selectionne a dupliquer.")
		return
	var clip := _collect_clip(roots)
	_paste_clip(clip, Vector3(1.5, 0.0, 1.5))


func _delete_selected() -> void:
	if _selected.is_empty():
		return
	var to_del: Dictionary = {}
	for id_v in _selected:
		var id := str(id_v)
		var o := _obj(id)
		if o.is_empty() or bool(o.get("locked", false)):
			continue
		to_del[id] = true
		for d in _descendants(id):
			to_del[d] = true
	if to_del.is_empty():
		_show_status("Selection verrouillee : rien supprime.")
		return
	_push_undo()
	var kept: Array = []
	for o_v in _objects:
		if o_v is Dictionary and not to_del.has(str((o_v as Dictionary).get("id", ""))):
			kept.append(o_v)
	_objects = kept
	_layout["objects"] = _objects
	_selected.clear()
	_primary = ""
	_rebuild_by_id()
	_rebuild_all_nodes()
	_refresh_outliner()
	_after_selection_change()
	_show_status("%d objet(s) supprime(s)." % to_del.size())


# ===========================================================================
# Attacher / detacher
# ===========================================================================
func _attach_selected() -> void:
	var target := _primary
	if target == "" or not _by_id.has(target):
		_show_status("Attachement : selectionnez d'abord l'objet parent (principal), puis les enfants.")
		return
	var children: Array = []
	for id_v in _selected:
		var id := str(id_v)
		if id == target or id == "":
			continue
		var o := _obj(id)
		if o.is_empty() or bool(o.get("locked", false)):
			continue
		if _is_ancestor(id, target):
			continue
		children.append(id)
	if children.is_empty():
		_show_status("Attachement : aucun autre objet selectionne (Ctrl+clic pour multi-selection).")
		return
	_push_undo()
	var target_world := _world_xf(target)
	for id_v in children:
		var id := str(id_v)
		var o := _obj(id)
		var w := _world_xf(id)
		o["parent"] = target
		_write_xf(o, target_world.affine_inverse() * w)
		_reparent_node(id)
	_refresh_outliner()
	_after_selection_change()
	_show_status("%d objet(s) attache(s) a '%s'." % [children.size(), str(_obj(target).get("name", target))])


func _detach_selected() -> void:
	var any := false
	for id_v in _selected:
		var o := _obj(str(id_v))
		if not o.is_empty() and str(o.get("parent", "")) != "" and not bool(o.get("locked", false)):
			any = true
			break
	if not any:
		_show_status("Detachement : aucun objet selectionne n'est attache.")
		return
	_push_undo()
	var count := 0
	for id_v in _selected:
		var id := str(id_v)
		var o := _obj(id)
		if o.is_empty() or str(o.get("parent", "")) == "" or bool(o.get("locked", false)):
			continue
		var w := _world_xf(id)
		o["parent"] = ""
		_write_xf(o, w)
		_reparent_node(id)
		count += 1
	_refresh_outliner()
	_after_selection_change()
	_show_status("%d objet(s) detache(s) (position monde conservee)." % count)


func _focus_selection() -> void:
	var o := _obj(_primary)
	if o.is_empty():
		return
	var w := _world_xf(_primary)
	var aabb := _aabb_for(o)
	var center_w := w * aabb.get_center()
	var dir := _cam.global_transform.basis.z.normalized()
	_cam_pos = center_w + dir * 16.0
	_apply_camera()
	_stream_cell = Vector2i(-99, -99)
	_stream_world(true)


# ===========================================================================
# Boucle, camera libre, streaming
# ===========================================================================
func _process(dt: float) -> void:
	if _walk_active:
		_process_walk(dt)
		return
	if _cam == null:
		return
	_fly(dt)
	_apply_camera()
	_stream_timer -= dt
	if _stream_timer <= 0.0:
		_stream_timer = 0.15
		_stream_world(false)
	if not _placing.is_empty():
		_update_ghost()
	_update_gizmo_mesh()


func _fly(dt: float) -> void:
	if _text_focus():
		return
	var fwd := Vector3(-sin(_cam_yaw), 0.0, -cos(_cam_yaw))
	var right := Vector3(cos(_cam_yaw), 0.0, -sin(_cam_yaw))
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		dir += fwd
	if Input.is_physical_key_pressed(KEY_S):
		dir -= fwd
	if Input.is_physical_key_pressed(KEY_D):
		dir += right
	if Input.is_physical_key_pressed(KEY_A):
		dir -= right
	if Input.is_physical_key_pressed(KEY_E) or Input.is_physical_key_pressed(KEY_SPACE):
		dir.y += 1.0
	if Input.is_physical_key_pressed(KEY_Q) or Input.is_physical_key_pressed(KEY_C):
		dir.y -= 1.0
	if dir.length_squared() > 0.0001:
		var sp := 24.0
		if Input.is_physical_key_pressed(KEY_SHIFT):
			sp *= 3.5
		if Input.is_physical_key_pressed(KEY_CTRL):
			sp *= 0.3
		_cam_pos += dir.normalized() * sp * dt


func _stream_world(force: bool) -> void:
	if builder == null:
		return
	var pos := _walk_body.global_position if (_walk_active and _walk_body != null) else _cam_pos
	var cell := Sable2Generator.chunk_of(pos.x, pos.z)
	if force or cell != _stream_cell:
		_stream_cell = cell
		builder.stream_to(pos, true)


func _text_focus() -> bool:
	var fo := get_viewport().gui_get_focus_owner()
	return fo is LineEdit or fo is TextEdit or fo is SpinBox


func _mouse_over_ui() -> bool:
	var mp := get_viewport().get_mouse_position()
	if _left_panel != null and _left_panel.visible and _left_panel.get_global_rect().has_point(mp):
		return true
	if _right_panel != null and _right_panel.visible and _right_panel.get_global_rect().has_point(mp):
		return true
	if _top_bar != null and _top_bar.visible and _top_bar.get_global_rect().has_point(mp):
		return true
	var vs := get_viewport().get_visible_rect().size
	if mp.y >= vs.y - 28.0 or mp.x < 0.0 or mp.y < 0.0 or mp.x > vs.x:
		return true
	return false


func _mouse_ray(pos: Vector2) -> Array:
	if _cam == null:
		return [Vector3.ZERO, Vector3.FORWARD]
	return [_cam.project_ray_origin(pos), _cam.project_ray_normal(pos)]


func _ray_plane_y(ro: Vector3, rd: Vector3, y: float) -> Variant:
	if absf(rd.y) < 0.00001:
		return null
	var t := (y - ro.y) / rd.y
	if t < 0.0:
		return null
	return ro + rd * t


func _ray_plane(ro: Vector3, rd: Vector3, p: Vector3, n: Vector3) -> Variant:
	var den := rd.dot(n)
	if absf(den) < 0.00001:
		return null
	var t := (p - ro).dot(n) / den
	if t < 0.0:
		return null
	return ro + rd * t


func _ray_axis_t(ro: Vector3, rd: Vector3, p0: Vector3, axis: Vector3) -> float:
	# Parametre t du point de la droite (p0 + axis*t) le plus proche du rayon.
	var w := p0 - ro
	var b := axis.dot(rd)
	var d := axis.dot(w)
	var denom := 1.0 - b * b
	if absf(denom) < 0.00001:
		return 0.0
	return (b * rd.dot(w) - d) / denom


func _ray_aabb_local(ro_l: Vector3, d_l: Vector3, aabb: AABB) -> Dictionary:
	var tmin := -1.0e20
	var tmax := 1.0e20
	var axis := -1
	var sign_n := 0.0
	var mn := aabb.position
	var mx := aabb.position + aabb.size
	for a in range(3):
		var o := ro_l[a]
		var d := d_l[a]
		var lo := mn[a]
		var hi := mx[a]
		if absf(d) < 1.0e-9:
			if o < lo or o > hi:
				return {"hit": false}
		else:
			var inv := 1.0 / d
			var t1 := (lo - o) * inv
			var t2 := (hi - o) * inv
			var s := -1.0
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
				s = 1.0
			if t1 > tmin:
				tmin = t1
				axis = a
				sign_n = s
			if t2 < tmax:
				tmax = t2
			if tmin > tmax:
				return {"hit": false}
	if tmax < 0.0 or tmin < 0.0 or axis < 0:
		return {"hit": false}
	var n := Vector3.ZERO
	n[axis] = sign_n
	return {"hit": true, "t": tmin, "normal": n}


func _axis_basis(axis: Vector3) -> Array:
	if absf(axis.x) > 0.5:
		return [Vector3.UP, Vector3.BACK]
	if absf(axis.y) > 0.5:
		return [Vector3.BACK, Vector3.RIGHT]
	return [Vector3.RIGHT, Vector3.UP]


# ===========================================================================
# Entrees clavier / souris
# ===========================================================================
func _unhandled_input(event: InputEvent) -> void:
	if _walk_active:
		_handle_walk_input(event)
		return
	if event is InputEventMouseMotion:
		_on_mouse_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_on_mouse_button(event as InputEventMouseButton)
	elif event is InputEventKey:
		_on_key(event as InputEventKey)


func _on_mouse_motion(ev: InputEventMouseMotion) -> void:
	if _look_active:
		_cam_yaw -= ev.relative.x * MOVE_SENS
		_cam_pitch = clampf(_cam_pitch - ev.relative.y * MOVE_SENS, -1.52, 1.52)
		_apply_camera()
		return
	if _drag_mode != "":
		_on_drag_motion(ev.position)


func _on_mouse_button(ev: InputEventMouseButton) -> void:
	if ev.button_index == MOUSE_BUTTON_RIGHT:
		_look_active = ev.pressed
		if ev.pressed:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		else:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if ev.pressed and (ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if not _placing.is_empty():
			var step := 15.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -15.0
			_ghost_yaw_deg = fposmod(_ghost_yaw_deg + step, 360.0)
			_update_ghost()
			_show_status("Rotation du fantome : %d°" % int(round(_ghost_yaw_deg)))
		return
	if ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_on_left_press(ev.position)
		else:
			_on_left_release()


func _on_key(ev: InputEventKey) -> void:
	if not ev.pressed or ev.echo:
		return
	var key := ev.keycode
	var ctrl := ev.ctrl_pressed or ev.meta_pressed
	if ctrl:
		match key:
			KEY_S:
				_save_layout()
				return
			KEY_Z:
				if ev.shift_pressed:
					_redo_last()
				else:
					_undo_last()
				return
			KEY_Y:
				_redo_last()
				return
			KEY_D:
				_duplicate_selected()
				return
			KEY_C:
				_copy_selected()
				return
			KEY_V:
				_paste_clipboard()
				return
			KEY_A:
				_select_all()
				return
	if _text_focus():
		if key == KEY_ESCAPE:
			get_viewport().gui_release_focus()
		return
	match key:
		KEY_ESCAPE:
			if not _placing.is_empty():
				_cancel_placing()
			elif not _selected.is_empty():
				_select_only("")
			else:
				_show_status("Astuce : F5 = mode marche, clic droit = viser, molette en placement = pivoter.")
		KEY_DELETE, KEY_BACKSPACE:
			_delete_selected()
		KEY_P:
			_attach_selected()
		KEY_O:
			_detach_selected()
		KEY_F:
			_focus_selection()
		KEY_F5:
			_toggle_walk()
		KEY_G:
			if _snap_chk != null:
				_snap_chk.button_pressed = not _snap_chk.button_pressed
		KEY_T:
			if _chain_chk != null:
				_chain_chk.button_pressed = not _chain_chk.button_pressed
		KEY_R:
			if not _placing.is_empty():
				_ghost_yaw_deg = fposmod(_ghost_yaw_deg + 45.0, 360.0)
				_update_ghost()
			else:
				_rotate_selection_deg(45.0)
		KEY_ENTER, KEY_KP_ENTER:
			if not _placing.is_empty():
				_update_ghost()
				_place_current()
			else:
				_start_placing_selected()


func _rotate_selection_deg(deg: float) -> void:
	var targets := _top_selected()
	if targets.is_empty():
		return
	var pivot := _world_xf(_primary if targets.has(_primary) else str(targets[0])).origin
	var starts: Array = []
	for id_v in targets:
		starts.append(_world_xf(str(id_v)))
	_push_undo()
	var rot := Basis(Vector3.UP, deg_to_rad(deg))
	for i in range(targets.size()):
		var id := str(targets[i])
		var sw: Transform3D = starts[i]
		var nw := Transform3D(rot * sw.basis, pivot + rot * (sw.origin - pivot))
		_set_world_xf(id, nw)
	_after_transform_change()
	_show_status("Rotation +%d° de %d objet(s)." % [int(deg), targets.size()])


# ===========================================================================
# Clic gauche : placement, gizmo, selection + glisser
# ===========================================================================
func _on_left_press(pos: Vector2) -> void:
	if not _placing.is_empty():
		_update_ghost()
		if _ghost_valid:
			_place_current()
		return
	var gh := _gizmo_hit(pos)
	if gh != "":
		_begin_gizmo_drag(gh, pos)
		return
	var pick := _pick_layout(pos)
	if not pick.is_empty():
		var id := str(pick["id"])
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
			_toggle_selection(id)
		elif not _selected.has(id):
			_select_only(id)
		else:
			_primary = id
			_after_selection_change()
		_begin_viewport_drag(pos)
	else:
		if not (Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)):
			_select_only("")


func _on_left_release() -> void:
	var was_drag := _drag_mode != ""
	_drag_mode = ""
	_drag_start_objs.clear()
	if was_drag:
		_sync_props()
		_refresh_outliner()


func _pick_layout(pos: Vector2) -> Dictionary:
	var ray := _mouse_ray(pos)
	var ro: Vector3 = ray[0]
	var rd: Vector3 = ray[1]
	var best_t := 1.0e20
	var best: Dictionary = {}
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		if bool(o.get("hidden", false)) or bool(o.get("locked", false)):
			continue
		if not _layer_visible(str(o.get("layer", "Divers"))):
			continue
		var id := str(o.get("id", ""))
		var w := _world_xf(id)
		var inv := w.affine_inverse()
		var res := _ray_aabb_local(inv * ro, inv.basis * rd, _aabb_for(o))
		if not bool(res.get("hit", false)):
			continue
		var t := float(res["t"])
		if t < best_t:
			best_t = t
			best = {"id": id, "t": t, "normal": res["normal"]}
	return best


func _begin_viewport_drag(pos: Vector2) -> void:
	var targets := _top_selected()
	if targets.is_empty():
		return
	var anchor_id := _primary if targets.has(_primary) else str(targets[0])
	_drag_mode = "press"
	_drag_press = pos
	_drag_start_objs.clear()
	for id_v in targets:
		_drag_start_objs[str(id_v)] = _world_xf(str(id_v))
	_drag_pivot = _world_xf(anchor_id).origin
	_drag_plane_y = _drag_pivot.y
	var ray := _mouse_ray(pos)
	var pp: Variant = _ray_plane_y(ray[0], ray[1], _drag_plane_y)
	_drag_start_hit = pp if pp != null else _drag_pivot
	_drag_undo_pushed = false


# ===========================================================================
# Sonde de surface (fantome Icarus)
# ===========================================================================
func _probe_ray(ro: Vector3, rd: Vector3, skip_ids: Array = [], include_locked: bool = true) -> Dictionary:
	var best_t := 1.0e20
	var best: Dictionary = {}
	for o_v in _objects:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		if bool(o.get("hidden", false)):
			continue
		if not _layer_visible(str(o.get("layer", "Divers"))):
			continue
		if not include_locked and bool(o.get("locked", false)):
			continue
		var id := str(o.get("id", ""))
		if id == "" or skip_ids.has(id):
			continue
		var w := _world_xf(id)
		var inv := w.affine_inverse()
		var ro_l := inv * ro
		var d_l := inv.basis * rd
		var res := _ray_aabb_local(ro_l, d_l, _aabb_for(o))
		if not bool(res.get("hit", false)):
			continue
		var t := float(res["t"])
		if t < best_t:
			best_t = t
			var n_l: Vector3 = res["normal"]
			best = {
				"kind": "object", "obj_id": id, "t": t, "point": ro + rd * t,
				"normal": (w.basis.orthonormalized() * n_l).normalized(),
				"local_point": ro_l + d_l * t, "local_normal": n_l,
			}
	var phys_t := 1.0e20
	var phys: Dictionary = {}
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(ro, ro + rd * 1500.0, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var h := space.intersect_ray(q)
			if not h.is_empty():
				var hp: Vector3 = h.get("position", Vector3.ZERO)
				phys_t = ro.distance_to(hp)
				var hn: Vector3 = h.get("normal", Vector3.UP)
				phys = {"kind": "world", "obj_id": "", "t": phys_t, "point": hp, "normal": hn.normalized()}
	if not best.is_empty() and (phys.is_empty() or best_t <= phys_t + 0.05):
		return best
	if not phys.is_empty():
		return phys
	return {"kind": "none"}


func _world_height_at(x: float, z: float, fallback_y: float) -> float:
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		if space != null:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, fallback_y + 4.0, z), Vector3(x, fallback_y - 10.0, z), 1)
			var h := space.intersect_ray(q)
			if not h.is_empty():
				return (h.get("position", Vector3(0, fallback_y, 0)) as Vector3).y
	return fallback_y


func _snap_edge(v: float, lo: float, hi: float, tol: float) -> float:
	if absf(v - lo) <= tol:
		return lo
	if absf(v - hi) <= tol:
		return hi
	return v


func _compute_preview(hit: Dictionary) -> Dictionary:
	var kind := str(hit.get("kind", "none"))
	if kind == "none":
		return {"valid": false}
	var yaw_rad := deg_to_rad(_ghost_yaw_deg)
	if kind == "object" and _auto_attach:
		var pid := str(hit.get("obj_id", ""))
		var p_obj := _obj(pid)
		if not p_obj.is_empty():
			var parent_w := _world_xf(pid)
			var pa := _aabb_for(p_obj)
			var lp: Vector3 = hit["local_point"]
			var ln: Vector3 = hit["local_normal"]
			var local_xf := Transform3D.IDENTITY
			if absf(ln.y) > 0.75:
				# Dessus (ou dessous) : pose verticale, snap de grille locale + aretes.
				lp.y = pa.position.y + (pa.size.y if ln.y > 0.0 else 0.0)
				if _snap_grid:
					lp.x = snappedf(lp.x, _grid_step)
					lp.z = snappedf(lp.z, _grid_step)
				if _snap_edges:
					var tol_x := minf(0.5, pa.size.x * 0.3)
					var tol_z := minf(0.5, pa.size.z * 0.3)
					lp.x = _snap_edge(lp.x, pa.position.x, pa.position.x + pa.size.x, tol_x)
					lp.z = _snap_edge(lp.z, pa.position.z, pa.position.z + pa.size.z, tol_z)
				lp.x = clampf(lp.x, pa.position.x, pa.position.x + pa.size.x)
				lp.z = clampf(lp.z, pa.position.z, pa.position.z + pa.size.z)
				local_xf = Transform3D(Basis(Vector3.UP, yaw_rad), lp)
			else:
				# Face verticale : le fantome s'oriente sur la normale et se colle au plan.
				var n := ln.normalized()
				var align := Basis(Quaternion(Vector3.UP, n))
				local_xf = Transform3D(align * Basis(Vector3.UP, yaw_rad), lp)
			return {"valid": true, "parent": pid, "local": local_xf, "world": parent_w * local_xf}
	# Pose au monde (terrain, routes, batiments du monde, ou objet non attache).
	var pt: Vector3 = hit["point"]
	var n: Vector3 = hit["normal"]
	if _snap_grid and absf(n.y) > 0.85:
		pt.x = snappedf(pt.x, _grid_step)
		pt.z = snappedf(pt.z, _grid_step)
		if kind == "world":
			pt.y = _world_height_at(pt.x, pt.z, pt.y)
	var align2 := Basis.IDENTITY
	if kind == "world" and n.y < 0.85:
		align2 = Basis(Quaternion(Vector3.UP, n.normalized()))
	elif kind == "object" and n.y < 0.85:
		align2 = Basis(Quaternion(Vector3.UP, n.normalized()))
	var wxf := Transform3D(align2 * Basis(Vector3.UP, yaw_rad), pt)
	return {"valid": true, "parent": "", "local": wxf, "world": wxf}


func _update_ghost() -> void:
	if _placing.is_empty() or _ghost_model == null:
		return
	if _mouse_over_ui():
		_ghost_root.visible = false
		_ghost_valid = false
		return
	var mp := get_viewport().get_mouse_position()
	var ray := _mouse_ray(mp)
	var hit := _probe_ray(ray[0], ray[1])
	_ghost_hit = hit
	var prev := _compute_preview(hit)
	if not bool(prev.get("valid", false)):
		_ghost_root.visible = false
		_ghost_valid = false
		return
	_ghost_parent = str(prev["parent"])
	_ghost_local_xf = prev["local"] as Transform3D
	_ghost_preview = prev["world"] as Transform3D
	_ghost_valid = true
	_ghost_root.visible = true
	_ghost_root.transform = _ghost_preview
	_update_ghost_visibility()
	_update_ghost_box()


func _update_ghost_visibility() -> void:
	if _ghost_parent != "" and _by_id.has(_ghost_parent):
		var p := _obj(_ghost_parent)
		if bool(p.get("hidden", false)) or not _layer_visible(str(p.get("layer", "Divers"))):
			_ghost_root.visible = false
			_ghost_valid = false


func _update_ghost_box() -> void:
	if _ghost_box_mesh == null or _placing.is_empty():
		return
	_ghost_box_mesh.clear_surfaces()
	var aabb := _aabb_for(_placing)
	var col := Color(0.35, 1.0, 0.5) if _ghost_parent == "" else Color(1.0, 0.85, 0.3)
	_ghost_box_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_emit_box_lines(_ghost_box_mesh, aabb, Transform3D.IDENTITY, col)
	_ghost_box_mesh.surface_end()


func _emit_box_lines(mesh: ImmediateMesh, aabb: AABB, xf: Transform3D, col: Color) -> void:
	var mn := aabb.position
	var mx := aabb.position + aabb.size
	var c: Array = []
	for i in range(8):
		var p := Vector3(mx.x if (i & 1) != 0 else mn.x, mx.y if (i & 2) != 0 else mn.y, mx.z if (i & 4) != 0 else mn.z)
		c.append(xf * p)
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for e_v in edges:
		var e: Array = e_v
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c[int(e[0])])
		mesh.surface_set_color(col)
		mesh.surface_add_vertex(c[int(e[1])])


func _place_current() -> void:
	if _placing.is_empty() or not _ghost_valid:
		return
	_commit_placement({"parent": _ghost_parent, "local": _ghost_local_xf, "world": _ghost_preview})


func _commit_placement(prev: Dictionary) -> Dictionary:
	var path := str(_placing.get("path", ""))
	var cat := str(_placing.get("category", "uploads"))
	var title := str(_placing.get("title", path.get_file().get_basename()))
	var parent := str(prev.get("parent", ""))
	var local_xf: Transform3D = prev["local"] as Transform3D
	_push_undo()
	var o := {
		"id": _new_id(),
		"name": title,
		"path": path,
		"category": cat,
		"parent": parent,
		"layer": str(SableLayout.CATEGORY_LAYER.get(cat, "Divers")),
		"locked": false,
		"hidden": false,
		"pos": [0.0, 0.0, 0.0],
		"rot": [0.0, 0.0, 0.0],
		"scale": [1.0, 1.0, 1.0],
	}
	_write_xf(o, local_xf)
	o["scale"] = [1.0, 1.0, 1.0]
	_objects.append(o)
	_rebuild_by_id()
	var node := _make_object_node(o)
	_vis_root.add_child(node)
	_node_by_id[str(o["id"])] = node
	_reparent_node(str(o["id"]))
	_selected = [str(o["id"])]
	_primary = str(o["id"])
	_refresh_outliner()
	_after_selection_change()
	var msg := "Pose : %s" % title
	if parent != "":
		msg += " (attache a '%s')" % str(_obj(parent).get("name", parent))
	_show_status(msg)
	_dirty = true
	if not _chain:
		_cancel_placing(false)
	return o


# ===========================================================================
# Glisser-deposer dans le viewport (deplacer / pivoter / vertical)
# ===========================================================================
func _on_drag_motion(pos: Vector2) -> void:
	if _drag_start_objs.is_empty():
		return
	if _drag_mode == "press":
		if pos.distance_to(_drag_press) < 4.0:
			return
		if Input.is_key_pressed(KEY_ALT):
			_drag_mode = "vertical"
		elif Input.is_key_pressed(KEY_SHIFT):
			_drag_mode = "rotate"
			var ray := _mouse_ray(_drag_press)
			var pv: Variant = _ray_plane_y(ray[0], ray[1], _drag_pivot.y)
			_drag_rot_start = _angle_y(_drag_pivot, (pv as Vector3) if pv != null else (_drag_pivot + Vector3(1.0, 0.0, 0.0)))
			_drag_rot_prev = _drag_rot_start
		else:
			_drag_mode = "move"
		_push_undo()
		_drag_undo_pushed = true
	match _drag_mode:
		"move":
			_drag_move_to(pos)
		"vertical":
			_drag_vertical_to(pos)
		"rotate":
			_drag_rotate_to(pos)
		"gizmo_move":
			_gizmo_move_to(pos)
		"gizmo_rot":
			_gizmo_rot_to(pos)
		"gizmo_scale":
			_gizmo_scale_to(pos)


func _angle_y(pivot: Vector3, p: Vector3) -> float:
	return atan2(p.x - pivot.x, p.z - pivot.z)


func _apply_world_delta(delta: Vector3) -> void:
	for id_v in _drag_start_objs.keys():
		var sw: Transform3D = _drag_start_objs[id_v]
		_set_world_xf(str(id_v), Transform3D(sw.basis, sw.origin + delta))
	_after_transform_change()


func _drag_move_to(pos: Vector2) -> void:
	var ray := _mouse_ray(pos)
	var pp: Variant = _ray_plane_y(ray[0], ray[1], _drag_plane_y)
	if pp == null:
		return
	var delta: Vector3 = (pp as Vector3) - _drag_start_hit
	delta.y = 0.0
	if _snap_grid:
		var abs_snap := _drag_start_objs.size() == 1
		if abs_snap:
			var oid := str(_drag_start_objs.keys()[0])
			var o := _obj(oid)
			if str(o.get("parent", "")) != "":
				abs_snap = false
		if abs_snap:
			var oid2 := str(_drag_start_objs.keys()[0])
			var sw: Transform3D = _drag_start_objs[oid2]
			var target := sw.origin + delta
			target.x = snappedf(target.x, _grid_step)
			target.z = snappedf(target.z, _grid_step)
			delta = Vector3(target.x - sw.origin.x, 0.0, target.z - sw.origin.z)
		else:
			delta.x = snappedf(delta.x, _grid_step)
			delta.z = snappedf(delta.z, _grid_step)
	_apply_world_delta(delta)


func _drag_vertical_to(pos: Vector2) -> void:
	var vp_h := maxf(1.0, get_viewport().get_visible_rect().size.y)
	var dist := _cam_pos.distance_to(_drag_pivot)
	var world_per_px := 2.0 * dist * tan(deg_to_rad(_cam.fov * 0.5)) / vp_h
	var dy := -((pos.y - _drag_press.y) * world_per_px)
	if _snap_grid:
		var st := _grid_step * (0.1 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		dy = snappedf(dy, st)
	_apply_world_delta(Vector3(0.0, dy, 0.0))


func _drag_rotate_to(pos: Vector2) -> void:
	var ray := _mouse_ray(pos)
	var pp: Variant = _ray_plane_y(ray[0], ray[1], _drag_pivot.y)
	if pp == null:
		return
	var ang := _angle_y(_drag_pivot, pp as Vector3)
	var total := wrapf(ang - _drag_rot_start, -PI, PI)
	if _snap_grid:
		total = snappedf(total, deg_to_rad(15.0))
	var rot := Basis(Vector3.UP, total)
	for id_v in _drag_start_objs.keys():
		var sw: Transform3D = _drag_start_objs[id_v]
		var nw := Transform3D(rot * sw.basis, _drag_pivot + rot * (sw.origin - _drag_pivot))
		_set_world_xf(str(id_v), nw)
	_after_transform_change()


func _after_transform_change() -> void:
	_sync_props()
	_update_selection_outline()
	_update_gizmo_mesh()


# ===========================================================================
# Gizmo 3D (deplacer X/Y/Z, pivoter X/Y/Z, echelle uniforme)
# ===========================================================================
func _line(a: Vector3, b: Vector3, col: Color) -> void:
	_gizmo_mesh.surface_set_color(col)
	_gizmo_mesh.surface_add_vertex(a)
	_gizmo_mesh.surface_set_color(col)
	_gizmo_mesh.surface_add_vertex(b)


func _update_gizmo_mesh() -> void:
	if _gizmo_mesh == null or _gizmo_root == null:
		return
	var mi := _gizmo_root.get_meta("mi") as MeshInstance3D
	_gizmo_handles.clear()
	_gizmo_mesh.clear_surfaces()
	if _walk_active or _cam == null:
		if mi != null:
			mi.visible = false
		return
	var targets := _top_selected()
	if targets.is_empty():
		if mi != null:
			mi.visible = false
		return
	var anchor := _primary if targets.has(_primary) else str(targets[0])
	_gizmo_pivot = _world_xf(anchor).origin
	if _cam.is_position_behind(_gizmo_pivot):
		if mi != null:
			mi.visible = false
		return
	var dist := _cam_pos.distance_to(_gizmo_pivot)
	_gizmo_scale = clampf(dist * 0.13, 0.7, 14.0)
	var L := _gizmo_scale
	var axes: Array = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var cols: Array = [Color(1.0, 0.28, 0.22), Color(0.35, 1.0, 0.4), Color(0.32, 0.55, 1.0)]
	_gizmo_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for i in range(3):
		var ax: Vector3 = axes[i]
		var col: Color = cols[i]
		var a := _gizmo_pivot
		var b := _gizmo_pivot + ax * L
		_line(a, b, col)
		var pair := _axis_basis(ax)
		var u: Vector3 = pair[0]
		var v: Vector3 = pair[1]
		var base := b - ax * (L * 0.16)
		_line(b, base + u * (L * 0.045), col)
		_line(b, base - u * (L * 0.045), col)
		_line(b, base + v * (L * 0.045), col)
		_line(b, base - v * (L * 0.045), col)
		_gizmo_handles.append({"kind": "move", "axis": ax, "i": i})
	for i in range(3):
		var ax2: Vector3 = axes[i]
		var col2: Color = (cols[i] as Color).lightened(0.35)
		var pair2 := _axis_basis(ax2)
		var u2: Vector3 = pair2[0]
		var v2: Vector3 = pair2[1]
		var R := L * 0.82
		var prev := _gizmo_pivot + u2 * R
		for s in range(1, 49):
			var a2 := float(s) / 48.0 * TAU
			var cur := _gizmo_pivot + (u2 * cos(a2) + v2 * sin(a2)) * R
			_line(prev, cur, col2)
			prev = cur
		_gizmo_handles.append({"kind": "rot", "axis": ax2, "i": i})
	# Poignee centrale d'echelle uniforme (petit carre blanc face camera).
	var cs := L * 0.07
	var cbasis := _cam.global_transform.basis
	var cu: Vector3 = cbasis.x.normalized() * cs
	var cv: Vector3 = cbasis.y.normalized() * cs
	var white := Color(1, 1, 1)
	var c0 := _gizmo_pivot - cu - cv
	var c1 := _gizmo_pivot + cu - cv
	var c2 := _gizmo_pivot + cu + cv
	var c3 := _gizmo_pivot - cu + cv
	_line(c0, c1, white)
	_line(c1, c2, white)
	_line(c2, c3, white)
	_line(c3, c0, white)
	_gizmo_handles.append({"kind": "scale", "axis": Vector3.UP, "i": -1})
	_gizmo_mesh.surface_end()
	if mi != null:
		mi.visible = true


func _dist_point_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _gizmo_hit(pos: Vector2) -> String:
	if _gizmo_handles.is_empty() or _cam == null:
		return ""
	var pp := _cam.unproject_position(_gizmo_pivot)
	if _gizmo_pivot.distance_to(_cam_pos) < 0.2:
		return ""
	var L := _gizmo_scale
	var axes: Array = [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	if pos.distance_to(pp) <= 13.0:
		return "scale"
	for i in range(3):
		var ax: Vector3 = axes[i]
		var pe := _cam.unproject_position(_gizmo_pivot + ax * L)
		if _dist_point_segment(pos, pp, pe) <= 11.0 and pos.distance_to(pp) > 10.0:
			return "move:%d" % i
	for i in range(3):
		var ax2: Vector3 = axes[i]
		var pair := _axis_basis(ax2)
		var u: Vector3 = pair[0]
		var v: Vector3 = pair[1]
		var R := L * 0.82
		var prev := _cam.unproject_position(_gizmo_pivot + u * R)
		for s in range(1, 49):
			var a2 := float(s) / 48.0 * TAU
			var cur := _cam.unproject_position(_gizmo_pivot + (u * cos(a2) + v * sin(a2)) * R)
			if _dist_point_segment(pos, prev, cur) <= 8.0:
				return "rot:%d" % i
			prev = cur
	return ""


func _gizmo_ring_angle(pos: Vector2, axis: Vector3) -> float:
	var ray := _mouse_ray(pos)
	var hp: Variant = _ray_plane(ray[0], ray[1], _drag_pivot, axis)
	if hp == null:
		return NAN
	var pair := _axis_basis(axis)
	var u: Vector3 = pair[0]
	var v: Vector3 = pair[1]
	var d: Vector3 = (hp as Vector3) - _drag_pivot
	return atan2(d.dot(v), d.dot(u))


func _begin_gizmo_drag(hit: String, pos: Vector2) -> void:
	var targets := _top_selected()
	if targets.is_empty():
		return
	_drag_start_objs.clear()
	for id_v in targets:
		_drag_start_objs[str(id_v)] = _world_xf(str(id_v))
	_drag_pivot = _gizmo_pivot
	_drag_press = pos
	var parts := hit.split(":")
	var kind := parts[0]
	var axis := Vector3.UP
	if parts.size() > 1:
		var ai := int(parts[1])
		axis = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][clampi(ai, 0, 2)]
	_drag_axis = axis
	_push_undo()
	_drag_undo_pushed = true
	if kind == "move":
		_drag_mode = "gizmo_move"
		var ray := _mouse_ray(pos)
		_drag_axis_t0 = _ray_axis_t(ray[0], ray[1], _drag_pivot, axis)
	elif kind == "rot":
		_drag_mode = "gizmo_rot"
		_drag_rot_axis = axis
		_drag_rot_accum = 0.0
		var a0 := _gizmo_ring_angle(pos, axis)
		_drag_rot_prev = 0.0 if is_nan(a0) else a0
	else:
		_drag_mode = "gizmo_scale"
		_drag_scale_start = pos.y


func _gizmo_move_to(pos: Vector2) -> void:
	var ray := _mouse_ray(pos)
	var t := _ray_axis_t(ray[0], ray[1], _drag_pivot, _drag_axis)
	var dt := t - _drag_axis_t0
	if _snap_grid:
		var st := _grid_step * (0.1 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		dt = snappedf(dt, st)
	_apply_world_delta(_drag_axis * dt)


func _gizmo_rot_to(pos: Vector2) -> void:
	var ang := _gizmo_ring_angle(pos, _drag_rot_axis)
	if is_nan(ang):
		return
	var d := ang - _drag_rot_prev
	_drag_rot_prev = ang
	_drag_rot_accum += wrapf(d, -PI, PI)
	var total := _drag_rot_accum
	if _snap_grid:
		total = snappedf(total, deg_to_rad(15.0))
	elif Input.is_key_pressed(KEY_SHIFT):
		total = snappedf(total, deg_to_rad(1.0))
	var rot := Basis(_drag_rot_axis, total)
	for id_v in _drag_start_objs.keys():
		var sw: Transform3D = _drag_start_objs[id_v]
		var nw := Transform3D(rot * sw.basis, _drag_pivot + rot * (sw.origin - _drag_pivot))
		_set_world_xf(str(id_v), nw)
	_after_transform_change()


func _gizmo_scale_to(pos: Vector2) -> void:
	var dy := _drag_press.y - pos.y
	var factor := exp(dy * 0.008)
	if _snap_grid:
		factor = snappedf(factor, 0.05)
	factor = clampf(factor, 0.02, 100.0)
	for id_v in _drag_start_objs.keys():
		var sw: Transform3D = _drag_start_objs[id_v]
		var nw := Transform3D(sw.basis * Basis.from_scale(Vector3.ONE * factor), _drag_pivot + (sw.origin - _drag_pivot) * factor)
		_set_world_xf(str(id_v), nw)
	_after_transform_change()


# ===========================================================================
# Contour de selection
# ===========================================================================
func _update_selection_outline() -> void:
	if _sel_mesh == null:
		return
	_sel_mesh.clear_surfaces()
	if _selected.is_empty():
		return
	_sel_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for id_v in _selected:
		var id := str(id_v)
		var o := _obj(id)
		if o.is_empty() or bool(o.get("hidden", false)):
			continue
		if not _layer_visible(str(o.get("layer", "Divers"))):
			continue
		var col := Color(1.0, 0.55, 0.12) if id == _primary else Color(0.95, 0.9, 0.3)
		_emit_box_lines(_sel_mesh, _aabb_for(o), _world_xf(id), col)
	_sel_mesh.surface_end()


# ===========================================================================
# Mode marche (F5) : parcourir la carte a pied avec collisions
# ===========================================================================
func _toggle_walk() -> void:
	if _walk_active:
		_exit_walk()
	else:
		_enter_walk()


func _enter_walk() -> void:
	if _walk_active:
		return
	_cancel_placing(false)
	_drag_mode = ""
	_look_active = false
	_walk_active = true
	var gx := _cam_pos.x
	var gz := _cam_pos.z
	var gy := maxf(0.0, Sable2Generator.terrain_h(gx, gz)) + 0.2
	_walk_body = CharacterBody3D.new()
	_walk_body.name = "WalkPlayer"
	_walk_body.collision_layer = 4
	_walk_body.collision_mask = 1 | LAYOUT_LAYER_BIT
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position = Vector3(0.0, 0.92, 0.0)
	_walk_body.add_child(cs)
	add_child(_walk_body)
	_walk_body.position = Vector3(gx, gy + 0.1, gz)
	_walk_cam = Camera3D.new()
	_walk_cam.name = "WalkCamera"
	_walk_cam.fov = 75.0
	_walk_cam.near = 0.08
	_walk_cam.far = 2600.0
	_walk_cam.position = Vector3(0.0, 1.62, 0.0)
	_walk_body.add_child(_walk_cam)
	_walk_cam.current = true
	_walk_yaw = _cam_yaw
	_walk_pitch = _cam_pitch
	_walk_body.rotation.y = _walk_yaw
	_walk_cam.rotation.x = _walk_pitch
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _left_panel != null:
		_left_panel.visible = false
	if _right_panel != null:
		_right_panel.visible = false
	if _gizmo_root != null:
		var gmi := _gizmo_root.get_meta("mi") as MeshInstance3D
		if gmi != null:
			gmi.visible = false
	if _sel_mesh != null:
		_sel_mesh.clear_surfaces()
	if _ghost_root != null:
		_ghost_root.visible = false
	if _help_lbl != null:
		_help_lbl.text = WALK_HELP_TEXT
	_stream_cell = Vector2i(-99, -99)
	_stream_world(true)
	_show_status("Mode marche actif (F5 ou Echap pour revenir).")


func _process_walk(dt: float) -> void:
	if _walk_body == null:
		return
	var fwd := Vector3(-sin(_walk_yaw), 0.0, -cos(_walk_yaw))
	var right := Vector3(cos(_walk_yaw), 0.0, -sin(_walk_yaw))
	var dir := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W):
		dir += fwd
	if Input.is_physical_key_pressed(KEY_S):
		dir -= fwd
	if Input.is_physical_key_pressed(KEY_D):
		dir += right
	if Input.is_physical_key_pressed(KEY_A):
		dir -= right
	var sprint := Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := 8.5 if sprint else 5.0
	var v := _walk_body.velocity
	v.x = dir.x * speed
	v.z = dir.z * speed
	if _walk_body.is_on_floor():
		v.y = -0.5
		if Input.is_physical_key_pressed(KEY_SPACE):
			v.y = 7.2
	else:
		v.y -= 24.0 * dt
	_walk_body.velocity = v
	_walk_body.rotation.y = _walk_yaw
	if _walk_cam != null:
		_walk_cam.rotation.x = _walk_pitch
	_walk_body.move_and_slide()
	if _walk_body.position.y < -25.0:
		var gx := _walk_body.position.x
		var gz := _walk_body.position.z
		_walk_body.position = Vector3(gx, maxf(0.0, Sable2Generator.terrain_h(gx, gz)) + 1.0, gz)
		_walk_body.velocity = Vector3.ZERO
	_cam_pos = _walk_body.global_position
	_stream_timer -= dt
	if _stream_timer <= 0.0:
		_stream_timer = 0.15
		_stream_world(false)


func _handle_walk_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_walk_yaw -= mm.relative.x * MOVE_SENS
		_walk_pitch = clampf(_walk_pitch - mm.relative.y * MOVE_SENS, -1.45, 1.45)
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and (ke.keycode == KEY_F5 or ke.keycode == KEY_ESCAPE):
			_exit_walk()


func _exit_walk() -> void:
	if not _walk_active:
		return
	var pos := Vector3.ZERO
	if _walk_body != null:
		pos = _walk_body.global_position
	_walk_active = false
	if _walk_body != null:
		_walk_body.queue_free()
	_walk_body = null
	_walk_cam = null
	if _cam != null:
		_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _left_panel != null:
		_left_panel.visible = true
	if _right_panel != null:
		_right_panel.visible = true
	if _help_lbl != null:
		_help_lbl.text = HELP_TEXT
	_cam_pos = pos + Vector3(6.0, 5.0, 9.0)
	_apply_camera()
	_stream_cell = Vector2i(-99, -99)
	_stream_world(true)
	_update_selection_outline()
	_update_gizmo_mesh()
	_show_status("Retour en mode edition.")


# ===========================================================================
# Selftest headless : godot --headless --path godot res://scenes/map_editor.tscn -- --selftest
# ===========================================================================
func _run_selftest() -> void:
	var failures: Array = []
	print("[EDITOR-SELFTEST] debut")
	_load_library()
	var total := 0
	var missing: Array = []
	for c in PACK_ORDER:
		var arr: Array = _items_by_cat.get(c, [])
		total += arr.size()
		for it_v in arr:
			var p := str((it_v as Dictionary).get("path", ""))
			if not FileAccess.file_exists(p):
				missing.append(p)
	if total < 50:
		failures.append("bibliotheque Vinish incomplete (%d)" % total)
	if (_items_by_cat.get("premium-living-trees", []) as Array).size() != 2:
		failures.append("premium-living-trees != 2")
	if (_items_by_cat.get("premium-medieval-village", []) as Array).size() != 9:
		failures.append("premium-medieval-village != 9")
	if (_items_by_cat.get("premium-gardens", []) as Array).size() != 7:
		failures.append("premium-gardens != 7")
	if not missing.is_empty():
		failures.append("%d fichiers Vinish introuvables (ex. %s)" % [missing.size(), str(missing[0])])
	print("[EDITOR-SELFTEST] modeles Vinish: %d, categories: %d" % [total, PACK_ORDER.size()])

	# --- Modele normalise (pivot = base centree X/Z) ---
	var bollard_path := "res://assets/models/vinish/premium-street-machines/street-clock.glb"
	var crate_path := "res://assets/models/vinish/premium-sci-fi-base-machines/supply-crate.glb"
	var tpl := _get_template(bollard_path)
	if tpl.is_empty():
		failures.append("template street-clock introuvable")
	else:
		var aabb: AABB = tpl["aabb"]
		if int(tpl["tris"]) <= 0:
			failures.append("tris street-clock = 0")
		if absf(aabb.get_center().x) > 0.05 or absf(aabb.get_center().z) > 0.05 or absf(aabb.position.y) > 0.05:
			failures.append("AABB non normalisee : %s" % str(aabb))
		print("[EDITOR-SELFTEST] street-clock aabb=%s tris=%d" % [str(aabb), int(tpl["tris"])])
	if _get_template(crate_path).is_empty():
		failures.append("template supply-crate introuvable")

	# --- Monde Sable II ---
	builder = Sable2Builder.new()
	builder.name = "World"
	builder.prefetch_enabled = false
	builder.apply_editor_layout = false
	add_child(builder)
	var meta: Dictionary = builder.build_sable()
	_cam = Camera3D.new()
	add_child(_cam)
	_cam.current = true
	_cam_pos = Vector3(0.0, 40.0, 40.0)
	_cam_yaw = 0.0
	_cam_pitch = -1.0
	_apply_camera()
	_vis_root = Node3D.new()
	_vis_root.name = "LayoutObjects"
	add_child(_vis_root)
	_ghost_root = Node3D.new()
	_ghost_root.name = "Ghost"
	add_child(_ghost_root)
	_setup_ghost_box()
	_setup_gizmo()
	_sel_mesh = ImmediateMesh.new()
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	if builder.loaded_chunk_count() < 1:
		failures.append("aucun chunk charge (%s)" % str(meta.get("name", "?")))
	print("[EDITOR-SELFTEST] monde: %d chunks charges" % builder.loaded_chunk_count())

	# --- Pose sur le terrain (sonde physique) ---
	var spot := Vector2(99999.0, 99999.0)
	var spot_ok := false
	for cand_v in [Vector2(35, 37), Vector2(70, 75), Vector2(140, 62), Vector2(170, 170), Vector2(95, 160), Vector2(260, 90), Vector2(75, 300), Vector2(330, 75), Vector2(40, 120), Vector2(120, 190)]:
		var cand: Vector2 = cand_v
		var gh := Sable2Generator.terrain_h(cand.x, cand.y)
		var hh := _probe_ray(Vector3(cand.x, gh + 60.0, cand.y), Vector3.DOWN)
		if str(hh.get("kind", "")) == "world" and absf((hh["point"] as Vector3).y - gh) < 0.35:
			spot = cand
			spot_ok = true
			break
	if not spot_ok:
		failures.append("aucun point de terrain libre trouve pour le test de pose")
	_placing = {"title": "Street clock A", "path": bollard_path, "category": "premium-street-machines", "tris": int(tpl.get("tris", 0)), "upload": false, "uid": ""}
	var gx := spot.x
	var gz := spot.y
	var gy := Sable2Generator.terrain_h(gx, gz)
	var hit_w := _probe_ray(Vector3(gx, gy + 40.0, gz), Vector3.DOWN)
	if str(hit_w.get("kind", "")) != "world":
		failures.append("sonde terrain: %s" % str(hit_w))
	var prev_w := _compute_preview(hit_w)
	if not bool(prev_w.get("valid", false)) or str(prev_w.get("parent", "x")) != "":
		failures.append("preview terrain invalide: %s" % str(prev_w))
	var a_obj := _commit_placement(prev_w)
	var a_id := str(a_obj.get("id", ""))
	var pos_a: Array = a_obj.get("pos", [0.0, 0.0, 0.0])
	var ground_here := _world_height_at(float(pos_a[0]), float(pos_a[2]), float(pos_a[1]) + 2.0)
	if absf(float(pos_a[1]) - ground_here) > 0.3:
		failures.append("objet A pas pose sur le terrain (y=%f vs sol=%f)" % [float(pos_a[1]), ground_here])
	if str(a_obj.get("parent", "")) != "":
		failures.append("objet A ne doit pas etre attache")
	if str(a_obj.get("layer", "")) != "Props":
		failures.append("calque objet A = %s (attendu Props)" % str(a_obj.get("layer", "")))
	if _objects.size() != 1 or not _node_by_id.has(a_id):
		failures.append("noeud objet A absent")
	print("[EDITOR-SELFTEST] pose terrain: A=%s pos=%s" % [a_id, str(pos_a)])

	# --- Pose sur l'objet A : attachement automatique parent/enfant ---
	_placing = {"title": "Crate B", "path": crate_path, "category": "premium-sci-fi-base-machines", "tris": 0, "upload": false, "uid": ""}
	var aw := _world_xf(a_id)
	var a_ab := _aabb_for(_obj(a_id))
	var a_top := aw * Vector3(a_ab.get_center().x, a_ab.position.y + a_ab.size.y, a_ab.get_center().z)
	var hit_o := _probe_ray(a_top + Vector3(0.0, 6.0, 0.0), Vector3.DOWN)
	if str(hit_o.get("kind", "")) != "object" or str(hit_o.get("obj_id", "")) != a_id:
		failures.append("sonde objet A: %s" % str(hit_o))
	var prev_o := _compute_preview(hit_o)
	if str(prev_o.get("parent", "")) != a_id:
		failures.append("preview non attachee a A: %s" % str(prev_o))
	var b_obj := _commit_placement(prev_o)
	var b_id := str(b_obj.get("id", ""))
	if str(_obj(b_id).get("parent", "")) != a_id:
		failures.append("objet B non attache a A")
	var bpos: Array = _obj(b_id).get("pos", [0.0, 0.0, 0.0])
	if absf(float(bpos[1]) - (a_ab.position.y + a_ab.size.y)) > 0.01:
		failures.append("objet B pas pose sur le dessus de A (y local=%f, hauteur A=%f)" % [float(bpos[1]), a_ab.position.y + a_ab.size.y])
	if _node_by_id[b_id].get_parent() != _node_by_id[a_id]:
		failures.append("hierarchie noeud B/A incorrecte")

	# --- Pose en chaine : C sur B (petit-enfant de A) ---
	_placing = {"title": "Crate C", "path": crate_path, "category": "premium-sci-fi-base-machines", "tris": 0, "upload": false, "uid": ""}
	var bw := _world_xf(b_id)
	var b_ab := _aabb_for(_obj(b_id))
	var b_top := bw * Vector3(b_ab.get_center().x, b_ab.position.y + b_ab.size.y, b_ab.get_center().z)
	var hit_c := _probe_ray(b_top + Vector3(0.0, 6.0, 0.0), Vector3.DOWN)
	if str(hit_c.get("kind", "")) != "object" or str(hit_c.get("obj_id", "")) != b_id:
		failures.append("sonde objet B (chaine): %s" % str(hit_c))
	var prev_c := _compute_preview(hit_c)
	var c_obj := _commit_placement(prev_c)
	var c_id := str(c_obj.get("id", ""))
	if str(_obj(c_id).get("parent", "")) != b_id:
		failures.append("objet C non attache a B (chaine)")
	if _node_by_id[c_id].get_parent() != _node_by_id[b_id]:
		failures.append("hierarchie noeud C/B incorrecte")
	if _objects.size() != 3:
		failures.append("taille layout apres 3 poses = %d" % _objects.size())
	print("[EDITOR-SELFTEST] chaine: %s -> %s -> %s" % [a_id, b_id, c_id])

	# --- Deplacement du parent : les enfants suivent ---
	var c_world_before := _world_xf(c_id).origin
	var delta := Vector3(4.0, 0.0, 2.0)
	_push_undo()
	var aw2 := _world_xf(a_id)
	_set_world_xf(a_id, Transform3D(aw2.basis, aw2.origin + delta))
	if _world_xf(c_id).origin.distance_to(c_world_before + delta) > 0.01:
		failures.append("le deplacement du parent n'entraine pas les enfants")

	# --- Undo / Redo ---
	_undo_last()
	if _world_xf(a_id).origin.distance_to(aw.origin) > 0.01:
		failures.append("undo position A incorrecte")
	if _world_xf(c_id).origin.distance_to(c_world_before) > 0.01:
		failures.append("undo : l'enfant C n'est pas revenu")
	_redo_last()
	if _world_xf(a_id).origin.distance_to(aw.origin + delta) > 0.01:
		failures.append("redo position A incorrecte")
	_undo_last()
	if _objects.size() != 3 or _world_xf(a_id).origin.distance_to(aw.origin) > 0.01:
		failures.append("etat apres undo/redo incorrect")

	# --- Detach / Attach (conserve la position monde) ---
	var c_w0 := _world_xf(c_id)
	_selected = [c_id]
	_primary = c_id
	_detach_selected()
	if str(_obj(c_id).get("parent", "x")) != "":
		failures.append("detach C a echoue")
	if _world_xf(c_id).origin.distance_to(c_w0.origin) > 0.01:
		failures.append("detach C a deplace l'objet")
	_selected = [c_id, a_id]
	_primary = a_id
	_attach_selected()
	if str(_obj(c_id).get("parent", "")) != a_id:
		failures.append("attach C->A a echoue")
	if _world_xf(c_id).origin.distance_to(c_w0.origin) > 0.02:
		failures.append("attach C->A a deplace l'objet")

	# --- Duplication (sous-arbre complet) et suppression en cascade ---
	_selected = [a_id]
	_primary = a_id
	var before_dup := _objects.size()
	_duplicate_selected()
	if _objects.size() != before_dup + 3:
		failures.append("duplication: %d -> %d (attendu +3)" % [before_dup, _objects.size()])
	var copy_ids := _selected.duplicate()
	if copy_ids.size() != 3:
		failures.append("duplication: %d objets selectionnes" % copy_ids.size())
	# Copier / coller
	_selected = [a_id]
	_primary = a_id
	_copy_selected()
	_paste_clipboard()
	if _objects.size() != before_dup + 6:
		failures.append("copier/coller: %d objets (attendu %d)" % [_objects.size(), before_dup + 6])
	# Suppression de l'original A + enfants (B, C)
	_selected = [a_id]
	_primary = a_id
	_delete_selected()
	if _objects.size() != 6:
		failures.append("suppression en cascade: %d objets restants (attendu 6)" % _objects.size())
	_undo_last()
	_undo_last()
	_undo_last()
	if _objects.size() != 3:
		failures.append("undo apres dup/collage/suppression: %d objets (attendu 3)" % _objects.size())
	if not _by_id.has(a_id) or not _by_id.has(b_id) or not _by_id.has(c_id):
		failures.append("undo n'a pas restaure les ids d'origine")

	# --- Selection par raycast ecran + gizmo ---
	_selected = [b_id]
	_primary = b_id
	_after_selection_change()
	var vs := get_viewport().get_visible_rect().size
	if vs.x > 10.0:
		var target := _world_xf(b_id).origin + Vector3(0.0, 0.15, 0.0)
		_cam_pos = target + Vector3(0.0, 0.0, 10.0)
		var dirv := (target - _cam_pos).normalized()
		_cam_yaw = atan2(-dirv.x, -dirv.z)
		_cam_pitch = asin(clampf(dirv.y, -1.0, 1.0))
		_apply_camera()
		await get_tree().process_frame
		var sp := _cam.unproject_position(target)
		var picked := _pick_layout(sp)
		if str(picked.get("id", "")) != b_id:
			failures.append("pick ecran: %s (attendu %s)" % [str(picked.get("id", "")), b_id])
		_update_gizmo_mesh()
		_gizmo_pivot = _world_xf(b_id).origin
		_update_gizmo_mesh()
		var gp := _cam.unproject_position(_gizmo_pivot)
		var hit_g := _gizmo_hit(gp)
		if hit_g != "scale":
			failures.append("gizmo: centre non detecte (%s)" % hit_g)
		var axis_end := _cam.unproject_position(_gizmo_pivot + Vector3(_gizmo_scale * 0.5, 0.0, 0.0))
		var hit_gx := _gizmo_hit(axis_end)
		if not hit_gx.begins_with("move") and not hit_gx.begins_with("rot"):
			failures.append("gizmo: poignee X non detectee (%s)" % hit_gx)
		# Test glisser gizmo X : deplacement de B
		var before_x := _world_xf(b_id).origin
		_selected = [b_id]
		_primary = b_id
		var snap_prev := _snap_grid
		_snap_grid = false
		_begin_gizmo_drag("move:0", axis_end)
		var axis_end2 := _cam.unproject_position(_gizmo_pivot + Vector3(_gizmo_scale * 0.8, 0.0, 0.0))
		_gizmo_move_to(axis_end2)
		_drag_mode = ""
		_snap_grid = snap_prev
		var after_x := _world_xf(b_id).origin
		if absf(after_x.x - before_x.x) < 0.2 or absf(after_x.y - before_x.y) > 0.01 or absf(after_x.z - before_x.z) > 0.01:
			failures.append("gizmo move X: delta=%s" % str(after_x - before_x))
		_undo_last()
		print("[EDITOR-SELFTEST] selection/gizmo OK (pick=%s, gizmo=%s, moveX=%.2f)" % [b_id, hit_g, after_x.x - before_x.x])
	else:
		print("[EDITOR-SELFTEST] selection/gizmo ignores (viewport headless trop petit)")

	# --- Sauvegarde / rechargement / application au jeu ---
	var tmp_path := "user://selftest_sable_layout.json"
	var out := SableLayout.empty_layout()
	out["map"] = "sable"
	out["objects"] = _objects
	if not SableLayout.save_file(out, tmp_path):
		failures.append("save_file a echoue")
	var reloaded := SableLayout.load_file(tmp_path)
	var robjs: Array = reloaded.get("objects", [])
	if robjs.size() != _objects.size() or int(reloaded.get("version", 0)) != 1:
		failures.append("rechargement layout: %d objets, version %s" % [robjs.size(), str(reloaded.get("version", "?"))])
	var wc_before: Array = builder.get("_world_colliders") as Array
	var n_col_before := wc_before.size()
	var lroot := SableLayout.apply_to_builder(reloaded, builder)
	if lroot.get_child_count() != robjs.size():
		failures.append("apply_to_builder: %d enfants (attendu %d)" % [lroot.get_child_count(), robjs.size()])
	var wc_after: Array = builder.get("_world_colliders") as Array
	if wc_after.size() <= n_col_before:
		failures.append("apply_to_builder: aucune collision ajoutee")
	lroot.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))
	print("[EDITOR-SELFTEST] sauvegarde/rejeu OK (%d objets, %d collisions)" % [robjs.size(), wc_after.size() - n_col_before])

	# --- Upload GLB local + classement par categorie ---
	var src := ProjectSettings.globalize_path(bollard_path)
	var abs_dir := ProjectSettings.globalize_path(SableLayout.UPLOAD_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var dst_res := SableLayout.UPLOAD_DIR + "selftest-upload.glb"
	var dst_abs := ProjectSettings.globalize_path(dst_res)
	var idx_exists := FileAccess.file_exists(SableLayout.UPLOADS_INDEX)
	var backup_idx := FileAccess.get_file_as_string(SableLayout.UPLOADS_INDEX) if idx_exists else ""
	var cp := DirAccess.copy_absolute(src, dst_abs)
	if cp != OK:
		failures.append("copie upload: erreur %d" % cp)
	else:
		var tpl_u := _get_template(dst_res)
		if tpl_u.is_empty():
			failures.append("template upload introuvable via GLTFDocument")
		_uploads.append({
			"id": "up_selftest", "title": "Selftest Upload", "path": dst_res,
			"category": "premium-survival-camp", "source": src, "tris": int(tpl_u.get("tris", 0)),
			"uploaded": "selftest",
		})
		if not SableLayout.save_uploads_index(_uploads):
			failures.append("save_uploads_index a echoue")
		_uploads = SableLayout.load_uploads_index()
		_load_library()
		var found_cat := false
		for it_v in (_items_by_cat.get("premium-survival-camp", []) as Array):
			if str((it_v as Dictionary).get("path", "")) == dst_res:
				found_cat = true
		var found_unclassed := false
		for it_v in (_items_by_cat.get("uploads", []) as Array):
			if str((it_v as Dictionary).get("path", "")) == dst_res:
				found_unclassed = true
		if not found_cat or found_unclassed:
			failures.append("upload mal range (premium-survival-camp=%s, uploads=%s)" % [str(found_cat), str(found_unclassed)])
		# Nettoyage : retire l'entree, le fichier, restaure l'index.
		_uploads = []
		for up_v in SableLayout.load_uploads_index():
			if up_v is Dictionary and str((up_v as Dictionary).get("id", "")) != "up_selftest":
				_uploads.append(up_v)
		if backup_idx == "":
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SableLayout.UPLOADS_INDEX))
		else:
			var bf := FileAccess.open(SableLayout.UPLOADS_INDEX, FileAccess.WRITE)
			if bf != null:
				bf.store_string(backup_idx)
				bf.close()
		DirAccess.remove_absolute(dst_abs)
		_template_cache.erase(dst_res)
		_load_library()
		print("[EDITOR-SELFTEST] upload/classe OK (tris=%d)" % int(tpl_u.get("tris", 0)))

	# --- Nettoyage des objets de test ---
	_select_all()
	_delete_selected()
	if _objects.size() != 0:
		failures.append("nettoyage final: %d objets restants" % _objects.size())

	if failures.is_empty():
		print("[EDITOR-SELFTEST] OK — %d modeles Vinish, %d chunks, layout, undo, attachement, duplication, upload, sauvegarde." % [total, builder.loaded_chunk_count()])
		get_tree().quit(0)
	else:
		for f_v in failures:
			push_error("[EDITOR-SELFTEST] ECHEC: " + str(f_v))
		print("[EDITOR-SELFTEST] ECHEC (%d)" % failures.size())
		get_tree().quit(1)
