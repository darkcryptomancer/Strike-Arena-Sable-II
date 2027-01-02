class_name ViewmodelTuner
extends CanvasLayer
## Mode réglage simple de l'arme (dev) : F6 ouvre/ferme, H bascule hip/ADS,
## F5 recharge le JSON, F7 sauvegarde, F1 masque l'aide.
## Clic gauche + glisser : déplacer l'arme (gauche/droite + haut/bas).
## Molette : avancer/reculer (z). Flèches : gauche/droite + haut/bas.
## PageUp/PageDown : avancer/reculer. Clic droit + glisser : rotation
## (Ctrl = roulis). [ ] : échelle. R : réinitialiser le placement du mode.
## Chaque mode (hip / ADS) a son propre placement sauvegardé par arme.

const MOVE_STEP := 0.01
const DEPTH_STEP := 0.01
const ROT_STEP_DEG := 0.2
const SCALE_STEP := 0.02
const OFFSET_LIMIT := 2.0

var player: Player
var arena: Node

var _overlay: TunerOverlay
var _panel: PanelContainer
var _label: Label
var _active := false
var _dragging := false
var _rotating := false
var _drag_depth := -0.35
var _drag_start_mouse := Vector2.ZERO
var _drag_start_off := Vector3.ZERO
var _last_mouse := Vector2.ZERO
var _feedback := ""
var _feedback_timer := 0.0


class TunerOverlay extends Control:
	var weapon_pos := Vector2.ZERO
	var weapon_visible := false
	var ads_preview := false
	var dragging := false
	var rotating := false
	var mouse_pos := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0 or s.y <= 1.0:
			return
		if ads_preview:
			var c := s * 0.5
			draw_line(c + Vector2(-22.0, 0.0), c + Vector2(22.0, 0.0), Color(1.0, 1.0, 1.0, 0.45), 1.0, true)
			draw_line(c + Vector2(0.0, -22.0), c + Vector2(0.0, 22.0), Color(1.0, 1.0, 1.0, 0.45), 1.0, true)
			draw_arc(c, 14.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.35), 1.0, true)
		if weapon_visible:
			var wcol := Color("#ffe066")
			var active := dragging or rotating
			if active:
				wcol = wcol.lightened(0.25)
			draw_circle(weapon_pos, 34.0, Color(wcol.r, wcol.g, wcol.b, 0.09))
			draw_arc(weapon_pos, 20.0, 0.0, TAU, 36, Color(0.0, 0.0, 0.0, 0.65), 5.0, true)
			draw_arc(weapon_pos, 20.0, 0.0, TAU, 36, wcol, 2.5, true)
			var d := 7.0
			draw_colored_polygon(PackedVector2Array([
				weapon_pos + Vector2(0.0, -d), weapon_pos + Vector2(d, 0.0),
				weapon_pos + Vector2(0.0, d), weapon_pos + Vector2(-d, 0.0),
			]), Color(wcol.r, wcol.g, wcol.b, 0.9))
			var font := get_theme_default_font()
			if font != null:
				var txt := "ARME"
				if dragging:
					txt = "DÉPLACEMENT"
				elif rotating:
					txt = "ROTATION"
				var tc := wcol
				tc.a = 0.95
				draw_string(font, weapon_pos + Vector2(-70.0, -30.0), txt,
					HORIZONTAL_ALIGNMENT_CENTER, 140.0, 12, tc)
			if active:
				draw_dashed_line(weapon_pos, mouse_pos, Color(wcol.r, wcol.g, wcol.b, 0.55), 1.5, 8.0, true)


func setup(p_player: Player, p_arena: Node) -> void:
	player = p_player
	arena = p_arena
	layer = 95
	_overlay = TunerOverlay.new()
	_overlay.name = "TunerOverlay"
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_panel()
	visible = false
	set_process(true)


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "TunerPanel"
	_panel.position = Vector2(12.0, 12.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(8.0 / 255.0, 12.0 / 255.0, 18.0 / 255.0, 0.80)
	sb.border_color = Color("#e5a93c")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 9.0
	sb.content_margin_right = 9.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", sb)
	_label = Label.new()
	_label.name = "TunerLabel"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 11)
	_label.add_theme_color_override("font_color", Color("#e8eef5"))
	_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_panel.add_child(_label)
	add_child(_panel)


func is_active() -> bool:
	return _active


func open() -> void:
	if _active or player == null or not is_instance_valid(player):
		return
	_active = true
	visible = true
	_dragging = false
	_rotating = false
	_feedback = ""
	_feedback_timer = 0.0
	_last_mouse = get_viewport().get_mouse_position()
	player.set_tuning_mode(true)
	_update_overlay()
	_update_label()


func close() -> void:
	if not _active:
		return
	_active = false
	_dragging = false
	_rotating = false
	visible = false
	if player != null and is_instance_valid(player):
		player.set_tuning_mode(false)


func _process(dt: float) -> void:
	if not _active or player == null or not is_instance_valid(player):
		return
	if _feedback_timer > 0.0:
		_feedback_timer -= dt
		if _feedback_timer <= 0.0:
			_feedback = ""
	_poll_gamepad(dt)
	_update_overlay()
	_update_label()


func _vec3(v: Variant) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if v is Vector3:
		return v as Vector3
	return Vector3.ZERO


func _num(key: String, fallback: float) -> float:
	if player == null:
		return fallback
	var v: Variant = player.get_viewmodel_tuning_value(key, null)
	if v is float or v is int:
		return float(v)
	return fallback


func _add_num(key: String, delta: float) -> void:
	if player == null:
		return
	var nv := _num(key, 0.0) + delta
	if key == "weapon_scale":
		nv = clampf(nv, 0.25, 3.0)
	player.set_viewmodel_tuning_value(key, nv)


func _weapon_offset() -> Vector3:
	if player == null:
		return Vector3.ZERO
	return _vec3(player.get_viewmodel_tuning_value("weapon_offset", null))


func _clamp_offset(off: Vector3) -> Vector3:
	return Vector3(
		clampf(off.x, -OFFSET_LIMIT, OFFSET_LIMIT),
		clampf(off.y, -OFFSET_LIMIT, OFFSET_LIMIT),
		clampf(off.z, -OFFSET_LIMIT, OFFSET_LIMIT))


func _set_weapon_offset(off: Vector3) -> void:
	if player == null:
		return
	off = _clamp_offset(off)
	player.set_viewmodel_tuning_value("weapon_offset", [off.x, off.y, off.z])


func _nudge_offset(delta: Vector3) -> void:
	_set_weapon_offset(_weapon_offset() + delta)


func _reset_placement() -> void:
	if player == null:
		return
	player.set_viewmodel_tuning_value("weapon_offset", [0.0, 0.0, 0.0])
	player.set_viewmodel_tuning_value("weapon_pitch_deg", 0.0)
	player.set_viewmodel_tuning_value("weapon_yaw_deg", 0.0)
	player.set_viewmodel_tuning_value("weapon_roll_deg", 0.0)
	player.set_viewmodel_tuning_value("weapon_scale", 1.0)
	_feedback = "Placement réinitialisé (%s)" % ("ADS" if player.tuning_preview_ads else "hip")
	_feedback_timer = 1.8


func _toggle_ads() -> void:
	if player == null:
		return
	player.tuning_preview_ads = not player.tuning_preview_ads
	_dragging = false
	_rotating = false
	_feedback = "Aperçu ADS" if player.tuning_preview_ads else "Aperçu hip"
	_feedback_timer = 1.4


func _update_overlay() -> void:
	if _overlay == null or player == null:
		return
	var spos := Vector2(-1e9, -1e9)
	if player.has_method("viewmodel_to_screen"):
		var anchor: Vector3 = player.call("get_viewmodel_anchor_local")
		spos = player.call("viewmodel_to_screen", anchor)
	var visible := spos.x > -5000.0 and spos.y > -5000.0
	if visible:
		var vs := get_viewport().get_visible_rect().size
		visible = spos.x > -40.0 and spos.y > -40.0 and spos.x < vs.x + 40.0 and spos.y < vs.y + 40.0
	_overlay.weapon_pos = spos
	_overlay.weapon_visible = visible
	_overlay.ads_preview = player.tuning_preview_ads
	_overlay.dragging = _dragging
	_overlay.rotating = _rotating
	_overlay.mouse_pos = _last_mouse
	_overlay.queue_redraw()


func _update_label() -> void:
	if _label == null or player == null:
		return
	var wid := str(player.weapon.get("id", ""))
	var ads := player.tuning_preview_ads
	var mode := "ADS" if ads else "HIP"
	var off := _weapon_offset()
	var s := "RÉGLAGE ARME — %s · %s · H=hip/ADS · F6=quitter\n" % [wid, mode]
	s += "Clic G glisser : gauche/droite + haut/bas (Maj = fin) · Molette : avant/arrière\n"
	s += "Flèches : gauche/droite + haut/bas · PgUp/PgDn : avant/arrière\n"
	s += "Clic D glisser : rotation (Ctrl = roulis) · [ ] : échelle · R : réinitialiser\n"
	s += "F5 recharger · F7 sauvegarder · F1 masquer/afficher l'aide\n"
	s += "Arme : X %+.3f  Y %+.3f  Z %+.3f\n" % [off.x, off.y, off.z]
	s += "Rotation : P %.1f°  Y %.1f°  R %.1f° · Échelle %.2f" % [
		_num("weapon_pitch_deg", 0.0), _num("weapon_yaw_deg", 0.0),
		_num("weapon_roll_deg", 0.0), _num("weapon_scale", 1.0)]
	if _feedback != "":
		s += "\n" + _feedback
	_label.text = s


func _begin_drag(mouse_pos: Vector2) -> void:
	if player == null:
		return
	_dragging = true
	_rotating = false
	_drag_start_mouse = mouse_pos
	_drag_start_off = _weapon_offset()
	var depth := -0.35
	if player.has_method("get_viewmodel_anchor_cam_z"):
		depth = float(player.call("get_viewmodel_anchor_cam_z"))
	_drag_depth = minf(-0.05, depth)
	_feedback = "Arme : glisser = gauche/droite + haut/bas · molette = avant/arrière"
	_feedback_timer = 2.0


func _update_drag(mouse_pos: Vector2) -> void:
	if not _dragging or player == null:
		return
	var d := mouse_pos - _drag_start_mouse
	var focal := 1.0
	if player.has_method("viewmodel_focal_px"):
		focal = float(player.call("viewmodel_focal_px"))
	var dist := -_drag_depth
	var off := _drag_start_off + Vector3(d.x * dist / focal, -d.y * dist / focal, 0.0)
	_set_weapon_offset(off)


func _apply_rotation_motion(mm: InputEventMouseMotion) -> void:
	if not _rotating or player == null:
		return
	var fine := ROT_STEP_DEG * (0.2 if mm.shift_pressed else 1.0)
	if mm.ctrl_pressed:
		_add_num("weapon_roll_deg", mm.relative.x * fine)
	else:
		_add_num("weapon_yaw_deg", mm.relative.x * fine)
		_add_num("weapon_pitch_deg", mm.relative.y * fine)


func _do_reload() -> void:
	var ok: bool = bool(player.call("reload_viewmodel_tuning"))
	_feedback = "JSON rechargé" if ok else "JSON introuvable/invalide — valeurs par défaut"
	_feedback_timer = 2.5


func _do_save() -> void:
	var ok: bool = bool(player.call("save_viewmodel_tuning"))
	_feedback = "Sauvegardé dans data/viewmodel_tuning.json" if ok else "Échec sauvegarde"
	_feedback_timer = 2.5


func _pad_dead(v: float) -> float:
	return 0.0 if absf(v) < 0.22 else v


func _poll_gamepad(dt: float) -> void:
	var pads := Input.get_connected_joypads()
	if pads.is_empty() or player == null:
		return
	var dev: int = pads[0]
	var lx := _pad_dead(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X))
	var ly := _pad_dead(Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
	var rx := _pad_dead(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_X))
	var ry := _pad_dead(Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y))
	var lt := maxf(0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) - 0.15)
	var rt := maxf(0.0, Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) - 0.15)
	var dpad_y := 0.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
		dpad_y += 1.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
		dpad_y -= 1.0
	var dpad_x := 0.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
		dpad_x -= 1.0
	if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
		dpad_x += 1.0
	if lx == 0.0 and ly == 0.0 and rx == 0.0 and ry == 0.0 and lt <= 0.0 and rt <= 0.0 and dpad_x == 0.0 and dpad_y == 0.0:
		return
	var off := _weapon_offset()
	off.x += lx * 0.35 * dt
	off.y -= ly * 0.35 * dt
	off.z -= dpad_y * 0.25 * dt
	_set_weapon_offset(off)
	_add_num("weapon_yaw_deg", rx * 75.0 * dt)
	_add_num("weapon_pitch_deg", ry * 75.0 * dt)
	_add_num("weapon_roll_deg", dpad_x * 60.0 * dt)
	if rt > 0.0 or lt > 0.0:
		_add_num("weapon_scale", (rt - lt) * 0.6 * dt)


func handle_input(event: InputEvent) -> bool:
	if not _active:
		return false
	if event is InputEventKey:
		var kev := event as InputEventKey
		if not kev.pressed:
			return true
		var kc := kev.keycode if kev.keycode != 0 else kev.physical_keycode
		var fine := 0.1 if kev.shift_pressed else 1.0
		match kc:
			KEY_F6, KEY_ESCAPE:
				if not kev.echo:
					close()
				return true
			KEY_F1:
				if not kev.echo:
					_panel.visible = not _panel.visible
				return true
			KEY_F5:
				if not kev.echo:
					_do_reload()
				return true
			KEY_F7:
				if not kev.echo:
					_do_save()
				return true
			KEY_H:
				if not kev.echo:
					_toggle_ads()
				return true
			KEY_R:
				if not kev.echo:
					_reset_placement()
				return true
			KEY_BRACKETLEFT:
				if not kev.echo:
					_add_num("weapon_scale", -SCALE_STEP * fine)
				return true
			KEY_BRACKETRIGHT:
				if not kev.echo:
					_add_num("weapon_scale", SCALE_STEP * fine)
				return true
			KEY_LEFT:
				_nudge_offset(Vector3(-MOVE_STEP * fine, 0.0, 0.0))
				return true
			KEY_RIGHT:
				_nudge_offset(Vector3(MOVE_STEP * fine, 0.0, 0.0))
				return true
			KEY_UP:
				_nudge_offset(Vector3(0.0, MOVE_STEP * fine, 0.0))
				return true
			KEY_DOWN:
				_nudge_offset(Vector3(0.0, -MOVE_STEP * fine, 0.0))
				return true
			KEY_PAGEUP:
				_nudge_offset(Vector3(0.0, 0.0, -MOVE_STEP * fine))
				return true
			KEY_PAGEDOWN:
				_nudge_offset(Vector3(0.0, 0.0, MOVE_STEP * fine))
				return true
		return true
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			match jb.button_index:
				JOY_BUTTON_Y:
					_toggle_ads()
				JOY_BUTTON_X:
					_do_save()
				JOY_BUTTON_BACK:
					_do_reload()
				JOY_BUTTON_START:
					close()
		return true
	if event is InputEventJoypadMotion:
		return true
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_last_mouse = mb.position
			if mb.pressed:
				_begin_drag(mb.position)
			else:
				_dragging = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_last_mouse = mb.position
			if mb.pressed:
				_rotating = true
				_dragging = false
				_feedback = "Rotation : horizontal = lacet · vertical = tangage · Ctrl = roulis"
				_feedback_timer = 2.0
			else:
				_rotating = false
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_last_mouse = mb.position
			var dir := -1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0
			var fine_w := 0.25 if mb.shift_pressed else 1.0
			var off := _weapon_offset()
			off.z += dir * DEPTH_STEP * fine_w
			_set_weapon_offset(off)
		return true
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_last_mouse = mm.position
		if _dragging:
			_update_drag(mm.position)
		elif _rotating:
			_apply_rotation_motion(mm)
		return true
	return true
