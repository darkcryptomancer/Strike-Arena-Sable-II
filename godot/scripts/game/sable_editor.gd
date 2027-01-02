class_name SableEditor
extends Node
## Mode Création / construction kit en direct pour Sable II (F8).
## - vol libre (WASD + Q/E, clic droit pour regarder), curseur visible ;
## - palette d'objets (bâtiments, véhicules, nature, props) : clic pour poser ;
## - sélection / glisser-déposer au sol, rotation, échelle, copie, suppression,
##   déplacement fin au clavier, annulation (Ctrl+Z) ;
## - sauvegarde automatique de la couche d'objets dans user://sable_editor_layout.json
##   (rechargée au démarrage et réutilisable pour intégrer les retouches au bake).

const SAVE_PATH := "user://sable_editor_layout.json"
const LIB_DIR := "user://sable_library"
const LIB_INDEX := "user://sable_library/library.json"
const SNAP := 1.0
const MAX_UNDO := 40

const CATALOG := []

var _arena: Node
var _player: Node
var _builder: Node
var _active := false
var _cam: Camera3D
var _ui_layer: CanvasLayer
var _ui_root: Control
var _panel_left: PanelContainer
var _panel_help: PanelContainer
var _cat_opt: OptionButton
var _item_list: ItemList
var _continuous: CheckBox
var _status_lbl: Label
var _help_lbl: Label
var _objects_root: Node3D
var _objects: Array = []          # [{node, path, name, aabb, body}]
var _selected_idx := -1
var _ghost: Node3D
var _ghost_path := ""
var _placing_path := ""
var _placing_name := ""
var _placing_rot := 0.0
var _placing_scale := 1.0
var _scale_slider: HSlider
var _scale_val_lbl: Label
var _syncing_scale_ui := false
var _sel_box: MeshInstance3D
var _ground_pos := Vector3.ZERO
var _has_ground := false
var _looking := false
var _dragging := false
var _drag_y_off := 0.0
var _drag_idx := -1
var _yaw := 0.0
var _pitch := 0.0
var _fly_speed := 18.0
var _stream_timer := 0.0
var _undo: Array[String] = []
var _ui_panels: Array[Control] = []
var _saved_cursor_mode := Input.MOUSE_MODE_VISIBLE
var _catalog: Array = []
var _library: Array = []          # [{name, file, source}]
var _current_cat_name := ""
var _panel_lib: PanelContainer
var _lib_url_edit: LineEdit
var _lib_status: Label
var _http: HTTPRequest
var _current_url := ""


func setup(arena: Node) -> void:
	_arena = arena
	_player = arena.get("player") as Node
	_builder = arena.get("builder") as Node
	_objects_root = Node3D.new()
	_objects_root.name = "EditedObjects"
	add_child(_objects_root)
	_http = HTTPRequest.new()
	_http.name = "LibraryDownloader"
	_http.timeout = 45.0
	add_child(_http)
	_http.request_completed.connect(_on_download_completed)
	_load_library()
	_init_catalog()
	_build_ui()
	_build_camera()
	_build_selection_box()
	_load_layout()
	set_process(true)
	_apply_active()


func is_active() -> bool:
	return _active


func toggle() -> void:
	if _active:
		_leave()
	else:
		_enter()


func _enter() -> void:
	_active = true
	_cancel_placing()
	_cancel_drag()
	if _player != null:
		_saved_cursor_mode = Input.mouse_mode
		_player.set_process(false)
		_player.set_physics_process(false)
		_player.set_process_unhandled_input(false)
		var pcam := _player.get("camera") as Camera3D
		if pcam != null:
			_cam.global_transform = pcam.global_transform
			_cam.fov = pcam.fov
			_yaw = pcam.global_rotation.y
			_pitch = pcam.global_rotation.x
			pcam.current = false
	_cam.current = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_apply_cam_rotation()
	_apply_active()
	_update_scale_ui()


func _leave() -> void:
	_active = false
	_cancel_placing()
	_cancel_drag()
	_cam.current = false
	if _player != null:
		_player.set_process(true)
		_player.set_physics_process(true)
		_player.set_process_unhandled_input(true)
		var pcam2 := _player.get("camera") as Camera3D
		if pcam2 != null:
			pcam2.current = true
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_apply_active()
	_save_layout()


func _apply_active() -> void:
	if _ui_root != null:
		_ui_root.visible = _active
	if _sel_box != null:
		_sel_box.visible = _active and _selected_idx >= 0
	if _ghost != null:
		_ghost.visible = _active and _placing_path != ""


# ===========================================================================
# UI
# ===========================================================================
func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "EditorUI"
	_ui_layer.layer = 82
	add_child(_ui_layer)
	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_ui_root)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.07, 0.09, 0.9)
	style.border_color = Color(1.0, 0.72, 0.22, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)

	var panel := PanelContainer.new()
	panel.name = "EditorPanel"
	panel.add_theme_stylebox_override("panel", style)
	panel.position = Vector2(12, 12)
	panel.custom_minimum_size = Vector2(285, 0)
	_ui_root.add_child(panel)
	_panel_left = panel
	_ui_panels.append(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)

	var title := Label.new()
	title.text = "MODE CRÉATION — SABLE II"
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color("#ffd24a"))
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Choisis un objet puis clique sur le sol pour le poser."
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color("#cfd8e3"))
	vb.add_child(sub)

	_cat_opt = OptionButton.new()
	for ci in range(_catalog.size()):
		_cat_opt.add_item(str((_catalog[ci] as Dictionary)["cat"]), ci)
	_cat_opt.item_selected.connect(_on_cat_selected)
	if _catalog.size() > 0:
		_current_cat_name = str((_catalog[0] as Dictionary)["cat"])
	vb.add_child(_cat_opt)

	_item_list = ItemList.new()
	_item_list.custom_minimum_size = Vector2(260, 160)
	_item_list.add_theme_font_size_override("font_size", 12)
	_item_list.item_selected.connect(_on_item_selected)
	vb.add_child(_item_list)
	_fill_items(0)

	_continuous = CheckBox.new()
	_continuous.text = "Pose en série (enchaîner les clics)"
	_continuous.add_theme_font_size_override("font_size", 11)
	vb.add_child(_continuous)

	# Curseur de taille (objet en main ou objet sélectionné).
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 6)
	vb.add_child(srow)
	var slbl := Label.new()
	slbl.text = "Taille"
	slbl.add_theme_font_size_override("font_size", 11)
	srow.add_child(slbl)
	_scale_slider = HSlider.new()
	_scale_slider.min_value = 0.1
	_scale_slider.max_value = 8.0
	_scale_slider.step = 0.05
	_scale_slider.value = 1.0
	_scale_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scale_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(_scale_slider)
	_scale_val_lbl = Label.new()
	_scale_val_lbl.text = "1.00×"
	_scale_val_lbl.custom_minimum_size = Vector2(46, 0)
	_scale_val_lbl.add_theme_font_size_override("font_size", 11)
	srow.add_child(_scale_val_lbl)
	_scale_slider.drag_started.connect(_on_scale_drag_started)
	_scale_slider.value_changed.connect(_on_scale_slider_changed)
	_scale_slider.drag_ended.connect(_on_scale_drag_ended)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 4)
	vb.add_child(row1)
	_add_btn(row1, "Pivoter", _rotate_selected)
	_add_btn(row1, "Copier", _duplicate_selected)
	_add_btn(row1, "Suppr.", _delete_selected)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 4)
	vb.add_child(row2)
	_add_btn(row2, "Sauver", _save_layout)
	_add_btn(row2, "Recharger", _reload_layout)
	_add_btn(row2, "Vider", _clear_all)
	_add_btn(row2, "Quitter", _on_quit_pressed)

	_status_lbl = Label.new()
	_status_lbl.text = "Aucun objet sélectionné."
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 11)
	_status_lbl.add_theme_color_override("font_color", Color("#ffe6a0"))
	vb.add_child(_status_lbl)

	_help_lbl = Label.new()
	_help_lbl.text = "F8 : quitter le mode création\nOBJET EN MAIN : souris = viser, WASD/Q/E = voler avec l'objet, molette = TAILLE, R = pivoter, clic gauche = poser, clic droit/Échap = reposer\nSans objet en main : clic gauche = sélectionner/glisser\nClic droit (maintenu) : regarder\nMolette : taille si objet en main/sélectionné, sinon vitesse\nT/G : échelle ±10 % · curseur Taille dans le panneau\nC ou Ctrl+D : copier · Suppr : supprimer\nFlèches : décaler 1 m · PgUp/PgDn : ±0,5 m\nCtrl+Z : annuler\nAuto-sauvegarde : user://sable_editor_layout.json"
	_help_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_help_lbl.add_theme_font_size_override("font_size", 9)
	_help_lbl.add_theme_color_override("font_color", Color("#b9c4d0"))
	vb.add_child(_help_lbl)

	# Panneau Bibliothèque GLB (téléchargement / import local / packs Vinish premium).
	var lib_panel := PanelContainer.new()
	lib_panel.name = "LibraryPanel"
	lib_panel.add_theme_stylebox_override("panel", style)
	lib_panel.anchor_left = 1.0
	lib_panel.anchor_right = 1.0
	lib_panel.offset_left = -336.0
	lib_panel.offset_right = -12.0
	lib_panel.offset_top = 12.0
	lib_panel.offset_bottom = 316.0
	lib_panel.custom_minimum_size = Vector2(324, 0)
	_ui_root.add_child(lib_panel)
	_panel_lib = lib_panel
	_ui_panels.append(lib_panel)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 6)
	lib_panel.add_child(lvb)
	var ltitle := Label.new()
	ltitle.text = "BIBLIOTHÈQUE GLB"
	ltitle.add_theme_font_size_override("font_size", 14)
	ltitle.add_theme_color_override("font_color", Color("#ffd24a"))
	lvb.add_child(ltitle)
	var lsub := Label.new()
	lsub.text = "Les modèles premium Vinish.dev vendorisés sont dans les catégories « Vinish — Premium … ». Colle une URL directe de fichier .glb (Vinish, Poly Pizza, Kenney…) ou un chemin local pour l'ajouter à ta bibliothèque (user://sable_library/)."
	lsub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lsub.add_theme_font_size_override("font_size", 10)
	lsub.add_theme_color_override("font_color", Color("#cfd8e3"))
	lvb.add_child(lsub)
	_lib_url_edit = LineEdit.new()
	_lib_url_edit.placeholder_text = "https://.../mon_modele.glb  ou  C:/chemin/modele.glb"
	_lib_url_edit.add_theme_font_size_override("font_size", 11)
	lvb.add_child(_lib_url_edit)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 4)
	lvb.add_child(lrow)
	_add_btn(lrow, "Télécharger", _on_download_pressed)
	_add_btn(lrow, "Importer", _on_import_path_pressed)
	var lrow2 := HBoxContainer.new()
	lrow2.add_theme_constant_override("separation", 4)
	lvb.add_child(lrow2)
	_add_btn(lrow2, "Dossier", _open_lib_folder)
	_add_btn(lrow2, "Actualiser", _refresh_library)
	_lib_status = Label.new()
	_lib_status.text = "Bibliothèque prête."
	_lib_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lib_status.add_theme_font_size_override("font_size", 10)
	_lib_status.add_theme_color_override("font_color", Color("#9fe6a8"))
	lvb.add_child(_lib_status)
	var v_support := LinkButton.new()
	v_support.name = "VinishSupportLink"
	v_support.text = "Soutenir Vinish.dev — modèles 3D CC BY 4.0"
	v_support.add_theme_font_size_override("font_size", 10)
	v_support.pressed.connect(func(): OS.shell_open("https://vinish.dev/free-3d-models/"))
	lvb.add_child(v_support)


func _add_btn(parent: Node, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 11)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)


func _on_cat_selected(idx: int) -> void:
	if idx >= 0 and idx < _catalog.size():
		_current_cat_name = str((_catalog[idx] as Dictionary)["cat"])
	_fill_items(idx)


func _fill_items(cat_idx: int) -> void:
	_item_list.clear()
	if cat_idx < 0 or cat_idx >= _catalog.size():
		return
	for it_v in (_catalog[cat_idx] as Dictionary)["items"]:
		var it: Array = it_v
		var path := str(it[1])
		if ResourceLoader.exists(path):
			var id := _item_list.add_item(str(it[0]))
			_item_list.set_item_metadata(id, [str(it[0]), path])


func _on_item_selected(idx: int) -> void:
	var meta: Variant = _item_list.get_item_metadata(idx)
	if not (meta is Array):
		return
	var arr: Array = meta
	_begin_placing(str(arr[0]), str(arr[1]))


func _set_status(txt: String) -> void:
	if _status_lbl != null:
		_status_lbl.text = txt


func _on_quit_pressed() -> void:
	if _active:
		if _placing_path != "":
			_cancel_placing()
		_leave()


# ===========================================================================
# Caméra & boîte de sélection
# ===========================================================================
func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.name = "EditorCamera"
	_cam.fov = 70.0
	_cam.near = 0.08
	_cam.far = 1800.0
	add_child(_cam)


func _apply_cam_rotation() -> void:
	if _cam != null:
		_cam.rotation = Vector3(_pitch, _yaw, 0.0)


func _build_selection_box() -> void:
	_sel_box = MeshInstance3D.new()
	_sel_box.name = "SelectBox"
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	_sel_box.mesh = bm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.85, 0.25, 0.22)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	_sel_box.material_override = m
	_sel_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sel_box.visible = false
	add_child(_sel_box)


# ===========================================================================
# Boucle éditeur
# ===========================================================================
func _process(dt: float) -> void:
	if not _active:
		return
	_fly(dt)
	_update_ground_pos()
	_update_drag()
	_update_ghost()
	_update_selection_box()
	_stream_timer -= dt
	if _stream_timer <= 0.0 and _builder != null:
		_stream_timer = 0.4
		if _builder.has_method("stream_to"):
			_builder.call("stream_to", _cam.global_position)


func _fly(dt: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W):
		dir -= _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_S):
		dir += _cam.global_transform.basis.z
	if Input.is_key_pressed(KEY_A):
		dir -= _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_D):
		dir += _cam.global_transform.basis.x
	if Input.is_key_pressed(KEY_E):
		dir += Vector3.UP
	if Input.is_key_pressed(KEY_Q):
		dir -= Vector3.UP
	if dir.length_squared() > 0.001:
		var spd := _fly_speed * (2.6 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		_cam.global_position += dir.normalized() * spd * dt


func _mouse_over_ui() -> bool:
	var mp := get_viewport().get_mouse_position()
	for p in _ui_panels:
		if p != null and p.visible and p.get_global_rect().has_point(mp):
			return true
	return false


func _update_ground_pos() -> void:
	var placing := _placing_path != ""
	if not placing and _mouse_over_ui():
		return
	# Objet en main (façon Icarus) : on vise au centre de l'écran, la souris
	# pivote la caméra et l'objet reste devant nous pendant qu'on se déplace.
	var mp := get_viewport().get_visible_rect().size * 0.5 if placing else get_viewport().get_mouse_position()
	var ro := _cam.project_ray_origin(mp)
	var rd := _cam.project_ray_normal(mp)
	var space := _cam.get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(ro, ro + rd * 420.0)
		q.collision_mask = 1
		q.collide_with_areas = false
		var excl: Array[RID] = []
		if _drag_idx >= 0 and _drag_idx < _objects.size():
			var b := (_objects[_drag_idx] as Dictionary).get("body") as StaticBody3D
			if b != null and is_instance_valid(b):
				excl.append(b.get_rid())
		q.exclude = excl
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			_ground_pos = hit["position"] as Vector3
			_has_ground = true
			return
	_has_ground = false
	# Repli : intersection avec le plan y=0 puis hauteur du relief.
	if absf(rd.y) > 0.0001:
		var t := -ro.y / rd.y
		if t > 0.0 and t < 420.0:
			var px := ro.x + rd.x * t
			var pz := ro.z + rd.z * t
			_ground_pos = Vector3(px, Sable2Generator.terrain_h(px, pz), pz)
			_has_ground = true


func _snapped_ground() -> Vector3:
	var p := _ground_pos
	return Vector3(snappedf(p.x, SNAP), p.y, snappedf(p.z, SNAP))


func _update_drag() -> void:
	if not _dragging or _drag_idx < 0 or _drag_idx >= _objects.size() or not _has_ground:
		return
	var obj: Dictionary = _objects[_drag_idx]
	var node := obj["node"] as Node3D
	var p := _snapped_ground()
	node.global_position = Vector3(p.x, p.y + _drag_y_off, p.z)


func _update_ghost() -> void:
	if _ghost == null or _placing_path == "":
		return
	_ghost.visible = _active and _has_ground
	if not _has_ground:
		return
	var p := _snapped_ground()
	_ghost.position = p
	_ghost.rotation.y = _placing_rot
	_ghost.scale = Vector3.ONE * _placing_scale


func _update_selection_box() -> void:
	if _sel_box == null:
		return
	if not _active or _selected_idx < 0 or _selected_idx >= _objects.size():
		_sel_box.visible = false
		return
	var obj: Dictionary = _objects[_selected_idx]
	var wa := _world_aabb(obj)
	_sel_box.visible = true
	_sel_box.global_position = wa.get_center()
	_sel_box.scale = Vector3(maxf(wa.size.x, 0.4), maxf(wa.size.y, 0.4), maxf(wa.size.z, 0.4))


# ===========================================================================
# Entrées
# ===========================================================================
func _input(event: InputEvent) -> void:
	if not _active:
		return
	# F8 quitte le mode Création même si la souris est capturée ou qu'un champ
	# texte a le focus (l'éditeur reçoit _input avant arena : il doit traiter F8
	# lui-même, sinon il marquerait l'événement handled et arena ne le verrait pas).
	if event is InputEventKey and event.pressed and not event.echo:
		var kf := event as InputEventKey
		if kf.keycode == KEY_F8 or kf.physical_keycode == KEY_F8:
			toggle()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if _placing_path != "":
				if mb.pressed:
					_cancel_placing()
				return
			_looking = mb.pressed
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _placing_path != "" or _selected_idx >= 0:
				_scale_selected(1.1)
			else:
				_fly_speed = clampf(_fly_speed * 1.15, 2.0, 160.0)
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _placing_path != "" or _selected_idx >= 0:
				_scale_selected(0.9)
			else:
				_fly_speed = clampf(_fly_speed * 0.87, 2.0, 160.0)
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _placing_path == "" and _mouse_over_ui():
					return
				_on_left_press()
			else:
				_on_left_release()
			return
		return
	if event is InputEventMouseMotion:
		if _placing_path != "" or _looking:
			var mm := event as InputEventMouseMotion
			_yaw -= mm.relative.x * 0.0026
			_pitch = clampf(_pitch - mm.relative.y * 0.0026, -1.45, 1.45)
			_apply_cam_rotation()
			return
	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed or kev.echo:
			return
		var fo := get_viewport().gui_get_focus_owner()
		if fo is LineEdit or fo is TextEdit:
			return
		if kev.ctrl_pressed and kev.keycode == KEY_Z:
			_undo_last()
			get_viewport().set_input_as_handled()
			return
		if kev.ctrl_pressed and kev.keycode == KEY_D:
			_duplicate_selected()
			get_viewport().set_input_as_handled()
			return
		match kev.keycode:
			KEY_ESCAPE:
				if _placing_path != "":
					_cancel_placing()
				elif _selected_idx >= 0:
					_select(-1)
				else:
					toggle()
			KEY_R:
				_rotate_selected()
			KEY_T:
				_scale_selected(1.1)
			KEY_G:
				_scale_selected(0.9)
			KEY_C:
				_duplicate_selected()
			KEY_DELETE, KEY_BACKSPACE:
				_delete_selected()
			KEY_LEFT:
				_nudge_selected(Vector3(-1.0, 0.0, 0.0))
			KEY_RIGHT:
				_nudge_selected(Vector3(1.0, 0.0, 0.0))
			KEY_UP:
				_nudge_selected(Vector3(0.0, 0.0, -1.0))
			KEY_DOWN:
				_nudge_selected(Vector3(0.0, 0.0, 1.0))
			KEY_PAGEUP:
				_nudge_selected(Vector3(0.0, 0.5, 0.0))
			KEY_PAGEDOWN:
				_nudge_selected(Vector3(0.0, -0.5, 0.0))
		get_viewport().set_input_as_handled()


func _on_left_press() -> void:
	if _placing_path != "":
		_place_from_palette()
		return
	var hit_idx := _pick_object_at_mouse()
	if hit_idx >= 0:
		_select(hit_idx)
		_dragging = true
		_drag_idx = hit_idx
		# L'objet suit le sol sous le curseur ; PgUp/PgDn pour ajuster la hauteur.
		_drag_y_off = 0.0
	else:
		_select(-1)


func _on_left_release() -> void:
	if _dragging:
		_dragging = false
		_drag_idx = -1
		_save_layout()
	elif _selected_idx >= 0:
		# Glisser l'objet déjà sélectionné.
		pass


func _pick_object_at_mouse() -> int:
	var mp := get_viewport().get_mouse_position()
	var ro := _cam.project_ray_origin(mp)
	var rd := _cam.project_ray_normal(mp)
	var best := -1
	var best_t := 350.0
	for i in range(_objects.size()):
		var obj: Dictionary = _objects[i]
		var wa := _world_aabb(obj)
		var t := _ray_aabb(ro, rd, wa)
		if t >= 0.0 and t < best_t:
			best_t = t
			best = i
	return best


func _ray_aabb(ro: Vector3, rd: Vector3, box: AABB) -> float:
	var tmin := 0.0
	var tmax := 500.0
	for axis in range(3):
		var o := ro.x if axis == 0 else (ro.y if axis == 1 else ro.z)
		var d := rd.x if axis == 0 else (rd.y if axis == 1 else rd.z)
		var lo := box.position.x if axis == 0 else (box.position.y if axis == 1 else box.position.z)
		var hi := lo + (box.size.x if axis == 0 else (box.size.y if axis == 1 else box.size.z))
		if absf(d) < 0.00001:
			if o < lo or o > hi:
				return -1.0
			continue
		var inv := 1.0 / d
		var t1 := (lo - o) * inv
		var t2 := (hi - o) * inv
		if t1 > t2:
			var tmp := t1
			t1 = t2
			t2 = tmp
		if t1 > tmin:
			tmin = t1
		if t2 < tmax:
			tmax = t2
		if tmin > tmax:
			return -1.0
	return tmin


# ===========================================================================
# Placement / édition
# ===========================================================================
func _begin_placing(label: String, path: String) -> void:
	_placing_name = label
	_placing_path = path
	_placing_rot = 0.0
	_set_ghost(path)
	var raw_size := Vector3.ONE * 1.4
	if _ghost != null and _ghost.has_meta("raw_size"):
		raw_size = _ghost.get_meta("raw_size") as Vector3
	_placing_scale = _default_scale(path, raw_size)
	if _ghost != null:
		_ghost.visible = true
	_set_hand_mode(true)
	_select(-1)
	_update_scale_ui()
	_update_hand_status()


func _set_hand_mode(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on and _active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _update_hand_status() -> void:
	if _placing_path == "":
		return
	_set_status("OBJET EN MAIN : %s\nTaille %.2f× · rot %.0f° (molette = taille · R = pivoter)\nClic gauche : poser · clic droit/Échap : reposer\nSouris : viser · WASD + Q/E : voler avec l'objet" % [
		_placing_name, _placing_scale, rad_to_deg(_placing_rot)])


func _default_scale(path: String, size: Vector3) -> float:
	# Les modèles n'ont pas tous la même échelle d'origine (les maisons
	# "classic" font ~1,4 m, certaines tables ~0,3 m…) : on les ramène à une
	# taille de jeu crédible quand on les prend en main.
	var fn := path.get_file().to_lower()
	var low := path.to_lower()
	var h := maxf(size.y, 0.05)
	if low.contains("/buildings/classic/"):
		return clampf(8.5 / h, 1.0, 14.0)
	if low.contains("/nature/"):
		if fn.begins_with("palm"):
			return clampf(6.8 / h, 1.0, 6.0)
		if fn.contains("tree") or fn.begins_with("willow") or fn.begins_with("birch") or fn.begins_with("pine"):
			return clampf(6.5 / h, 1.0, 8.0)
		if fn.begins_with("bush"):
			return clampf(1.4 / h, 1.0, 3.0)
		if fn.begins_with("cactus"):
			return clampf(1.8 / h, 1.0, 3.0)
		if fn.begins_with("rock") or fn.contains("rock_moss"):
			return clampf(1.5 / maxf(maxf(size.x, size.z), 0.1), 1.0, 4.0)
		if fn.begins_with("grass") or fn == "flowers.glb" or fn == "lilypad.glb":
			return clampf(0.7 / h, 1.0, 3.0)
	if fn == "grass_tuft.glb":
		return 1.3
	if fn == "city_palm.glb":
		return clampf(8.0 / h, 1.0, 4.0)
	if fn == "city_tree.glb":
		return clampf(6.5 / h, 1.0, 4.0)
	if fn == "table.glb":
		return 2.4
	if fn == "potted_plant.glb":
		return 1.25
	if fn == "bus.glb":
		return 1.65
	if fn == "school_bus.glb":
		return 1.55
	if fn == "ambulance.glb":
		return 0.9
	if fn == "gantry_crane.glb":
		return 1.45
	return 1.0


func _instantiate_any(path: String) -> Node3D:
	if path.begins_with("res://"):
		var ps := load(path) as PackedScene
		if ps != null:
			return ps.instantiate() as Node3D
		return null
	# GLB externe (bibliothèque user://) chargé à la volée via GLTFDocument.
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(path, state)
	if err != OK:
		err = doc.append_from_file(ProjectSettings.globalize_path(path), state)
	if err != OK:
		return null
	return doc.generate_scene(state) as Node3D


func _set_ghost(path: String) -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_ghost_path = path
	var inst := _instantiate_any(path)
	if inst == null:
		return
	for n in inst.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.transparency = 0.55
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var raw := _measure_aabb(inst)
	var wrapper := Node3D.new()
	wrapper.name = "Ghost"
	inst.position = Vector3(-raw.get_center().x, -raw.position.y, -raw.get_center().z)
	wrapper.add_child(inst)
	wrapper.set_meta("raw_size", raw.size)
	_ghost = wrapper
	add_child(_ghost)
	_ghost.visible = _active and _placing_path != ""


func _cancel_placing() -> void:
	var was_placing := _placing_path != ""
	_placing_path = ""
	_placing_name = ""
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	_ghost_path = ""
	if was_placing:
		_set_hand_mode(false)
		if _sel_box != null and _selected_idx < 0:
			_sel_box.visible = false
		_update_scale_ui()
		if _active and _selected_idx < 0:
			_set_status("Objet reposé. Choisis un objet dans la palette ou sélectionne un objet existant.")


func _place_from_palette() -> void:
	if _placing_path == "" or not _has_ground:
		return
	_push_undo()
	var p := _snapped_ground()
	var obj := _create_object(_placing_name, _placing_path, p, _placing_rot, _placing_scale)
	if obj.is_empty():
		return
	_select(_objects.size() - 1)
	_save_layout()
	_set_status("Placé : %s en (%.1f, %.1f, %.1f)." % [_placing_name, p.x, p.y, p.z])
	if not bool(_continuous.button_pressed):
		var keep_name := _placing_name
		_cancel_placing()
		_set_status("Sélection : %s — glisse pour déplacer, R pivoter, molette taille, C copier, Suppr supprimer." % keep_name)
	else:
		_set_ghost(_placing_path)
		_update_scale_ui()
		_update_hand_status()


func _create_object(label: String, path: String, pos: Vector3, rot: float, sc: float) -> Dictionary:
	var inst := _instantiate_any(path)
	if inst == null:
		return {}
	var raw := _measure_aabb(inst)
	# Recentre le modèle sur son empreinte et pose son pied à y=0 (certains GLB
	# comme le bus ont leur origine au milieu ou décalée verticalement).
	inst.position = Vector3(-raw.get_center().x, -raw.position.y, -raw.get_center().z)
	var wrapper := Node3D.new()
	wrapper.name = "Ed_" + label.replace(" ", "_").replace("é", "e").replace("è", "e")
	_objects_root.add_child(wrapper)
	wrapper.add_child(inst)
	var aabb := AABB(Vector3(-raw.size.x * 0.5, 0.0, -raw.size.z * 0.5), raw.size)
	wrapper.position = pos
	wrapper.rotation.y = rot
	wrapper.scale = Vector3.ONE * sc
	var body: StaticBody3D = null
	if maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z)) * sc >= 0.9:
		body = StaticBody3D.new()
		body.name = "Col"
		body.collision_layer = 1
		body.collision_mask = 0
		body.set_meta("surface", "concrete")
		var shape := BoxShape3D.new()
		shape.size = Vector3(maxf(aabb.size.x * 0.92, 0.3), maxf(aabb.size.y * 0.96, 0.3), maxf(aabb.size.z * 0.92, 0.3))
		var cs := CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = shape
		cs.position = aabb.get_center()
		body.add_child(cs)
		wrapper.add_child(body)
	var obj := {"node": wrapper, "path": path, "name": label, "aabb": aabb, "body": body, "rot": rot, "scale": sc}
	_objects.append(obj)
	return obj


func _measure_aabb(root: Node3D) -> AABB:
	var stack: Array = [[root, Transform3D.IDENTITY]]
	var out := AABB()
	var has := false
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
			var b: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
			if not has:
				out = b
				has = true
			else:
				out = out.merge(b)
	if not has:
		out = AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))
	return out


func _world_aabb(obj: Dictionary) -> AABB:
	var wrapper := obj["node"] as Node3D
	var base: AABB = obj["aabb"]
	var xf := wrapper.transform
	var mn := Vector3(1e9, 1e9, 1e9)
	var mx := Vector3(-1e9, -1e9, -1e9)
	for ix in [0, 1]:
		for iy in [0, 1]:
			for iz in [0, 1]:
				var c := base.position + Vector3(base.size.x * ix, base.size.y * iy, base.size.z * iz)
				var w := xf * c
				mn = mn.min(w)
				mx = mx.max(w)
	return AABB(mn, mx - mn)


func _select(idx: int) -> void:
	_selected_idx = idx
	if idx >= 0 and idx < _objects.size():
		var obj: Dictionary = _objects[idx]
		var node := obj["node"] as Node3D
		var p := node.global_position
		_set_status("Sélection : %s\nPosition (%.1f, %.1f, %.1f) · rot %.0f° · échelle %.2f\nGlisse pour déplacer · R pivoter · C copier · Suppr supprimer." % [
			str(obj["name"]), p.x, p.y, p.z, rad_to_deg(float(obj.get("rot", 0.0))), float(obj.get("scale", 1.0))])
	else:
		_selected_idx = -1
		_set_status("Aucun objet sélectionné.")
	if _sel_box != null:
		_sel_box.visible = _active and _selected_idx >= 0
	_update_scale_ui()


func _cancel_drag() -> void:
	_dragging = false
	_drag_idx = -1


func _rotate_selected() -> void:
	if _placing_path != "":
		_placing_rot = fposmod(_placing_rot + PI / 12.0, TAU)
		_update_hand_status()
		return
	if _selected_idx < 0 or _selected_idx >= _objects.size():
		return
	_push_undo()
	var obj: Dictionary = _objects[_selected_idx]
	var node := obj["node"] as Node3D
	obj["rot"] = float(obj.get("rot", 0.0)) + PI / 12.0
	node.rotation.y = float(obj["rot"])
	_save_layout()
	_select(_selected_idx)


func _scale_selected(factor: float) -> void:
	if _placing_path != "":
		_placing_scale = clampf(_placing_scale * factor, 0.1, 8.0)
		_update_scale_ui()
		_update_hand_status()
		return
	if _selected_idx < 0 or _selected_idx >= _objects.size():
		return
	_push_undo()
	var obj: Dictionary = _objects[_selected_idx]
	var node := obj["node"] as Node3D
	var sc := clampf(float(obj.get("scale", 1.0)) * factor, 0.1, 8.0)
	obj["scale"] = sc
	node.scale = Vector3.ONE * sc
	_save_layout()
	_select(_selected_idx)


func _update_scale_ui() -> void:
	if _scale_slider == null:
		return
	var cur := 1.0
	var enabled := false
	if _placing_path != "":
		cur = _placing_scale
		enabled = true
	elif _selected_idx >= 0 and _selected_idx < _objects.size():
		cur = float((_objects[_selected_idx] as Dictionary).get("scale", 1.0))
		enabled = true
	_syncing_scale_ui = true
	_scale_slider.editable = enabled
	_scale_slider.value = clampf(cur, _scale_slider.min_value, _scale_slider.max_value)
	_scale_val_lbl.text = "%.2f×" % cur
	_scale_val_lbl.modulate = Color(1, 1, 1, 1.0 if enabled else 0.5)
	_syncing_scale_ui = false


func _on_scale_drag_started() -> void:
	if _placing_path == "" and _selected_idx >= 0:
		_push_undo()


func _on_scale_slider_changed(value: float) -> void:
	if _syncing_scale_ui:
		return
	var v := clampf(float(value), 0.1, 8.0)
	if _scale_val_lbl != null:
		_scale_val_lbl.text = "%.2f×" % v
	if _placing_path != "":
		_placing_scale = v
		_update_hand_status()
	elif _selected_idx >= 0 and _selected_idx < _objects.size():
		var obj: Dictionary = _objects[_selected_idx]
		obj["scale"] = v
		var node := obj["node"] as Node3D
		node.scale = Vector3.ONE * v
		_set_status("Sélection : %s · taille %.2f× · position (%.1f, %.1f, %.1f)" % [str(obj["name"]), v, node.position.x, node.position.y, node.position.z])


func _on_scale_drag_ended(_value_changed: bool) -> void:
	if _placing_path == "" and _selected_idx >= 0:
		_save_layout()


func _duplicate_selected() -> void:
	if _selected_idx < 0 or _selected_idx >= _objects.size():
		return
	_push_undo()
	var src: Dictionary = _objects[_selected_idx]
	var node := src["node"] as Node3D
	var p := node.global_position + Vector3(2.0, 0.0, 0.0)
	var obj := _create_object(str(src["name"]), str(src["path"]), p, float(src.get("rot", 0.0)), float(src.get("scale", 1.0)))
	if obj.is_empty():
		return
	_select(_objects.size() - 1)
	_save_layout()


func _delete_selected() -> void:
	if _selected_idx < 0 or _selected_idx >= _objects.size():
		return
	_push_undo()
	var obj: Dictionary = _objects[_selected_idx]
	var node := obj["node"] as Node3D
	if is_instance_valid(node):
		node.queue_free()
	_objects.remove_at(_selected_idx)
	_select(-1)
	_save_layout()


func _nudge_selected(delta: Vector3) -> void:
	if _selected_idx < 0 or _selected_idx >= _objects.size():
		return
	_push_undo()
	var obj: Dictionary = _objects[_selected_idx]
	var node := obj["node"] as Node3D
	node.position += delta
	if _selected_idx >= 0:
		_set_status("Déplacé : %s → (%.1f, %.1f, %.1f)" % [str(obj["name"]), node.position.x, node.position.y, node.position.z])
	_save_layout()


# ===========================================================================
# Sauvegarde / chargement / undo
# ===========================================================================
func _entries() -> Array:
	var out: Array = []
	for obj_v in _objects:
		var obj: Dictionary = obj_v
		var node := obj["node"] as Node3D
		if not is_instance_valid(node):
			continue
		out.append({
			"path": str(obj["path"]), "name": str(obj["name"]),
			"x": node.position.x, "y": node.position.y, "z": node.position.z,
			"rot": float(obj.get("rot", node.rotation.y)), "scale": float(obj.get("scale", node.scale.x)),
		})
	return out


func _serialize() -> String:
	return JSON.stringify({"version": 1, "map": "sable", "objects": _entries()}, "\t")


func _push_undo() -> void:
	if not _active:
		return
	_undo.append(_serialize())
	if _undo.size() > MAX_UNDO:
		_undo.pop_front()


func _undo_last() -> void:
	if _undo.is_empty():
		return
	var snap: String = _undo.pop_back()
	_rebuild_from_json(snap)
	_save_layout()


func _save_layout() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(_serialize())
	f.close()


func _load_layout() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var raw := FileAccess.get_file_as_string(SAVE_PATH)
	_rebuild_from_json(raw)


func _reload_layout() -> void:
	_cancel_placing()
	_select(-1)
	_rebuild_from_json(FileAccess.get_file_as_string(SAVE_PATH) if FileAccess.file_exists(SAVE_PATH) else "{\"objects\":[]}")
	_save_layout()


func _clear_all() -> void:
	if _objects.is_empty():
		return
	_push_undo()
	for obj_v in _objects:
		var obj: Dictionary = obj_v
		var node := obj["node"] as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_objects.clear()
	_select(-1)
	_save_layout()


func _rebuild_from_json(raw: String) -> void:
	var parsed: Variant = JSON.parse_string(raw)
	var entries: Array = []
	if parsed is Dictionary:
		var arr: Variant = (parsed as Dictionary).get("objects", [])
		if arr is Array:
			entries = arr as Array
	for obj_v in _objects:
		var obj: Dictionary = obj_v
		var node := obj["node"] as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_objects.clear()
	_select(-1)
	for e_v in entries:
		if not (e_v is Dictionary):
			continue
		var e: Dictionary = e_v
		var path := str(e.get("path", ""))
		if path == "" or not ResourceLoader.exists(path):
			continue
		var pos := Vector3(float(e.get("x", 0.0)), float(e.get("y", 0.0)), float(e.get("z", 0.0)))
		var obj := _create_object(str(e.get("name", path.get_file())), path, pos, float(e.get("rot", 0.0)), float(e.get("scale", 1.0)))
		if obj.is_empty():
			continue
	_set_status("%d objet(s) chargé(s) depuis la sauvegarde." % _objects.size())


# ===========================================================================
# Bibliothèque GLB : packs Vinish premium + téléchargement / import local
# ===========================================================================
func _pretty_name(key: String) -> String:
	var s := key.replace("_", " ").strip_edges()
	if s.is_empty():
		return "GLB"
	return s.substr(0, 1).to_upper() + s.substr(1)


func _init_catalog() -> void:
	_catalog = []
	for c_v in CATALOG:
		var c: Dictionary = c_v
		_catalog.append({"cat": str(c["cat"]), "items": (c["items"] as Array).duplicate(true)})
	# Vinish.dev : packs 3D vendorisés (manifeste res://data/vinish_assets.json).
	var vmanifest := "res://data/vinish_assets.json"
	if FileAccess.file_exists(vmanifest):
		var vparsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(vmanifest))
		if vparsed is Dictionary:
			var vpacks: Dictionary = (vparsed as Dictionary).get("packs", {})
			var vkeys: Array = vpacks.keys()
			vkeys.sort()
			for vk_v in vkeys:
				var vk := str(vk_v)
				var vpd: Dictionary = vpacks[vk_v]
				var vitems: Array = []
				for vi_v in (vpd.get("items", []) as Array):
					if not (vi_v is Dictionary):
						continue
					var vid: Dictionary = vi_v
					if str(vid.get("kind", "model")) != "model":
						continue
					var vf := str(vid.get("file", ""))
					if vf != "" and ResourceLoader.exists(vf):
						vitems.append([str(vid.get("title", vk)), vf])
				if not vitems.is_empty():
					_catalog.append({"cat": "Vinish — %s (%d)" % [str(vpd.get("title", vk)), vitems.size()], "items": vitems})
	# Bibliothèque utilisateur (GLB téléchargés / importés).
	var lib_items: Array = []
	for e_v in _library:
		var e: Dictionary = e_v
		var f := str(e.get("file", ""))
		if FileAccess.file_exists(f):
			lib_items.append([str(e.get("name", "GLB")), f])
	_catalog.append({"cat": "Bibliothèque GLB (téléchargés)", "items": lib_items})


func _rebuild_catalog_ui(prefer_cat: String = "") -> void:
	_init_catalog()
	if _cat_opt == null:
		return
	var target := 0
	_cat_opt.clear()
	for ci in range(_catalog.size()):
		var nm := str((_catalog[ci] as Dictionary)["cat"])
		_cat_opt.add_item(nm, ci)
		if nm == prefer_cat or nm == _current_cat_name:
			target = ci
	_cat_opt.select(target)
	_current_cat_name = str((_catalog[target] as Dictionary)["cat"])
	_fill_items(target)


func _load_library() -> void:
	_library.clear()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB_DIR))
	if FileAccess.file_exists(LIB_INDEX):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LIB_INDEX))
		if parsed is Dictionary:
			var arr: Variant = (parsed as Dictionary).get("items", [])
			if arr is Array:
				for e_v in (arr as Array):
					if e_v is Dictionary:
						var e: Dictionary = e_v
						var f := str(e.get("file", ""))
						if f != "" and FileAccess.file_exists(f):
							_library.append({"name": str(e.get("name", f.get_file())), "file": f, "source": str(e.get("source", ""))})
	# Ajoute les .glb déposés manuellement dans le dossier.
	var da := DirAccess.open(LIB_DIR)
	if da != null:
		for f in da.get_files():
			if f.to_lower().ends_with(".glb"):
				var full := LIB_DIR + "/" + f
				if not _library_has(full):
					_library.append({"name": _pretty_name(f.get_basename()), "file": full, "source": "local"})
	_save_library_index()


func _library_has(file_path: String) -> bool:
	for e_v in _library:
		if str((e_v as Dictionary).get("file", "")) == file_path:
			return true
	return false


func _save_library_index() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB_DIR))
	var f := FileAccess.open(LIB_INDEX, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"version": 1, "items": _library}, "	"))
	f.close()


func _refresh_library() -> void:
	_load_library()
	_rebuild_catalog_ui("Bibliothèque GLB (téléchargés)")
	_refresh_library_ui()
	_lib_status.text = "%d GLB dans la bibliothèque." % _library.size()


func _refresh_library_ui() -> void:
	# Rien de plus : le catalogue est reconstruit par _rebuild_catalog_ui.
	pass


func _open_lib_folder() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB_DIR))
	OS.shell_open(ProjectSettings.globalize_path(LIB_DIR))


func _sanitize_fname(raw: String) -> String:
	var s := raw.strip_edges().get_file().get_basename().to_lower()
	if s.is_empty():
		s = "modele_" + str(int(Time.get_unix_time_from_system()))
	var out := ""
	for i in range(s.length()):
		var ch := s[i]
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
		elif ch == " " or ch == ".":
			out += "_"
	if out.is_empty():
		out = "modele"
	return out


func _add_library_glb(dst: String, display_name: String, source: String) -> void:
	if not _library_has(dst):
		_library.append({"name": display_name, "file": dst, "source": source})
	_save_library_index()
	_rebuild_catalog_ui("Bibliothèque GLB (téléchargés)")
	_lib_status.text = "Ajouté : %s (%d objets dans la bibliothèque)." % [display_name, _library.size()]


func _is_valid_glb(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var head := f.get_buffer(4)
	f.close()
	if head.size() < 4:
		return false
	return head[0] == 0x67 and head[1] == 0x6C and head[2] == 0x54 and head[3] == 0x46


func _on_download_pressed() -> void:
	if _lib_url_edit == null:
		return
	var raw := _lib_url_edit.text.strip_edges()
	if raw == "":
		_lib_status.text = "Colle une URL .glb ou un chemin local."
		return
	if raw.begins_with("http://") or raw.begins_with("https://"):
		_current_url = raw
		_lib_status.text = "Téléchargement en cours…"
		var err := _http.request(raw)
		if err != OK:
			_lib_status.text = "Erreur de requête HTTP (%d)." % err
	else:
		_import_local_glb(raw)


func _on_import_path_pressed() -> void:
	if _lib_url_edit == null:
		return
	var raw := _lib_url_edit.text.strip_edges()
	if raw == "":
		_lib_status.text = "Indique un chemin local vers un fichier .glb."
		return
	_import_local_glb(raw)


func _import_local_glb(src: String) -> void:
	var src_path := src
	if not FileAccess.file_exists(src_path) and not src_path.begins_with("user://") and not src_path.begins_with("res://"):
		src_path = ProjectSettings.globalize_path("user://" + src)
	if not FileAccess.file_exists(src_path):
		_lib_status.text = "Fichier introuvable : " + src
		return
	if not _is_valid_glb(src_path):
		_lib_status.text = "Ce fichier n'est pas un GLB valide (.glb binaire)."
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB_DIR))
	var base := _sanitize_fname(src)
	var dst := LIB_DIR + "/" + base + ".glb"
	if ProjectSettings.globalize_path(src_path) != ProjectSettings.globalize_path(dst):
		var err := DirAccess.copy_absolute(ProjectSettings.globalize_path(src_path), ProjectSettings.globalize_path(dst))
		if err != OK:
			_lib_status.text = "Copie impossible dans la bibliothèque (%d)." % err
			return
	_add_library_glb(dst, _pretty_name(base), "local:" + src)
	_lib_url_edit.text = ""


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 300:
		_lib_status.text = "Échec du téléchargement (HTTP %d, code %d)." % [response_code, result]
		return
	if body.size() < 12 or body[0] != 0x67 or body[1] != 0x6C or body[2] != 0x54 or body[3] != 0x46:
		_lib_status.text = "Fichier reçu invalide : ce n'est pas un .glb binaire."
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LIB_DIR))
	var base := _sanitize_fname(_current_url if _current_url != "" else "modele")
	var dst := LIB_DIR + "/" + base + ".glb"
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		_lib_status.text = "Écriture impossible dans la bibliothèque."
		return
	f.store_buffer(body)
	f.close()
	_add_library_glb(dst, _pretty_name(base), _current_url)
	_lib_status.text = "Téléchargé : %s (%d Ko)." % [_pretty_name(base), body.size() / 1024]
	if _lib_url_edit != null:
		_lib_url_edit.text = ""


func object_count() -> int:
	return _objects.size()


func dump_layout_json() -> String:
	return _serialize()
