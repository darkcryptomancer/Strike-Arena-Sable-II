class_name GameHud
extends CanvasLayer
## HUD en jeu — portage fidèle de #hud (js/ui/markup.js + css/style.css) :
## voiles plein écran (dégâts, flash, gaz, lunette), réticule dynamique vert,
## hitmarker, radar 2D + nom de zone, score mini, badge manette, killfeed,
## direction des dégâts, bannière de round, confirmation d'élimination,
## état à terre, prompt d'action, largage, badges C4, vitals (vie / armure /
## plaques / argent), barre d'armes, panneau munitions, endurance de course
## tactique, aides clavier et tableau des scores (Tab / bouton Back manette).

const COL_TEXT := Color("#eef3f8")
const COL_MUTED := Color("#98a6b5")
const COL_DANGER := Color("#ef5350")
const COL_OK := Color("#7ee787")
const COL_GOLD := Color("#e5a93c")
const COL_CT := Color("#5ca9e6")
const COL_T := Color("#e5a93c")
const COL_ARMOR := Color("#90caf9")
const COL_PLATE_LOW := Color("#ffd166")
const COL_BORDER := Color(1.0, 1.0, 1.0, 0.14)
const COL_DIM := Color(0.85, 0.87, 0.90, 0.82)
const PANEL_BG := Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.86)
const RADAR_BG := Color(12.0 / 255.0, 16.0 / 255.0, 22.0 / 255.0, 0.82)
const STAMINA_DURATION := 5.0
const SCORE_COL_WIDTHS := [0.0, 62.0, 28.0, 28.0, 56.0]


class ShieldIcon extends Control:
	func _ready() -> void:
		custom_minimum_size = Vector2(16.0, 18.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var pts := PackedVector2Array([
			Vector2(8.0, 1.0), Vector2(14.5, 3.5), Vector2(13.5, 11.5),
			Vector2(8.0, 16.5), Vector2(2.5, 11.5), Vector2(1.5, 3.5),
		])
		draw_colored_polygon(pts, Color(0.56, 0.79, 0.98, 0.88))


class Hitmarker extends Control:
	var alpha := 0.0
	var headshot := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		if alpha <= 0.0:
			return
		var c := size * 0.5
		var col := Color(1.0, 0.28, 0.28, alpha) if headshot else Color(1.0, 1.0, 1.0, alpha)
		var shadow := Color(0.0, 0.0, 0.0, 0.9 * alpha)
		var inner := 7.0
		var outer := 15.0 if headshot else 14.0
		for i in range(4):
			var ang := PI * 0.25 + float(i) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c + dir * inner, c + dir * outer, shadow, 4.0)
		for i in range(4):
			var ang := PI * 0.25 + float(i) * PI * 0.5
			var dir := Vector2(cos(ang), sin(ang))
			draw_line(c + dir * inner, c + dir * outer, col, 2.0)


class DamageDirection extends Control:
	## Demi-cercle rouge + flèche vers la source des dégâts (style Warzone).
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(120.0, 120.0)
		# Halo (approximation du drop-shadow CSS)
		draw_arc(c, 84.0, PI, TAU, 40, Color(1.0, 0.16, 0.12, 0.24), 15.0, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -117.0), c + Vector2(-19.0, -78.0), c + Vector2(19.0, -78.0),
		]), Color(1.0, 0.16, 0.12, 0.24))
		# Arc + flèche
		draw_arc(c, 84.0, PI, TAU, 40, Color(1.0, 48.0 / 255.0, 38.0 / 255.0, 0.9), 9.0, true)
		draw_colored_polygon(PackedVector2Array([
			c + Vector2(0.0, -112.0), c + Vector2(-14.0, -84.0), c + Vector2(14.0, -84.0),
		]), Color(1.0, 62.0 / 255.0, 48.0 / 255.0, 0.95))


class ScopeOverlay extends Control:
	## Lunette de visée : extérieur noir + réticule choisi (ReticleStyles, 12 styles).
	var reticle_id := "g4_il"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_reticle(id: String) -> void:
		if id == "" or id == reticle_id:
			return
		reticle_id = id
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw_ring(c: Vector2, r0: float, r1: float, col: Color, segs: int) -> void:
		for i in range(segs):
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			var d0 := Vector2(cos(a0), sin(a0))
			var d1 := Vector2(cos(a1), sin(a1))
			draw_colored_polygon(PackedVector2Array([
				c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1,
			]), col)

	func _draw() -> void:
		var s := size
		if s.x <= 1.0 or s.y <= 1.0:
			return
		var c := s * 0.5
		var r_in := s.y * 0.31
		var r_edge := s.y * 0.325
		var r_out := maxf(s.x, s.y) * 1.6
		var segs := 96
		# Bord doux entre 31 % et 32,5 % de la hauteur (comme le radial CSS)
		var bands := 6
		for b in range(bands):
			var rr0 := lerpf(r_in, r_edge, float(b) / float(bands))
			var rr1 := lerpf(r_in, r_edge, float(b + 1) / float(bands))
			var col := Color(0.0, 0.0, 0.0, float(b + 1) / float(bands))
			_draw_ring(c, rr0, rr1, col, segs)
		_draw_ring(c, r_edge, r_out, Color.BLACK, segs)
		draw_arc(c, r_edge, 0.0, TAU, segs, Color(0.0, 0.0, 0.0, 0.9), 3.0, true)
		# Réticule de lunette (style par arme : G4, MIL, Plex, LRi Pro...)
		ReticleStyles.draw_scope(self, c, r_in, reticle_id)


class RedDotOverlay extends Control:
	## Optique point rouge / holographique / prismatique : réticule (12 styles).
	var reticle_id := "moa_dot_2"

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func set_reticle(id: String) -> void:
		if id == "" or id == reticle_id:
			return
		reticle_id = id
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		var s := size
		if s.x <= 1.0 or s.y <= 1.0:
			return
		var c := s * 0.5
		var sc := maxf(1.0, minf(s.x, s.y) / 720.0)
		ReticleStyles.draw_optic(self, c, reticle_id, sc)


var player: Player = null
var sites: Array = []

# État Battle Royale (piloté par le futur système de match) : 0 bot = entraînement
var br_active := false
var br_mode := "solo"
var br_alive_bots := 0
var br_total_bots := 0
## Lignes supplémentaires du tableau des scores (bots) :
## [{ "name", "alive", "kills", "deaths", "money", "has_bomb", "ally" }]
var extra_score_rows: Array = []

var _font_regular: Font
var _font_semibold: Font
var _font_bold: Font

var _crosshair: Crosshair
var _reddot_overlay: RedDotOverlay
var _hitmarker: Hitmarker
var _radar: HudRadar
var _damage_vignette: TextureRect
var _gas_overlay: TextureRect
var _flash_overlay: ColorRect
var _scope_overlay: ScopeOverlay
var _ads_vignette: TextureRect
var _tacmap: HudTacMap
var _scoped := false
var _hud_weapon_id := ""
var _ammo_low := false
var _ammo_inf := false
var _hp_low := false
var _plate_low := false
var _gas_danger := false
var _stamina_ex := false

var _fps_panel: PanelContainer
var _fps_label: Label
var _fps_timer := 0.0

var _zone_label: Label
var _score_left_alive: Label
var _score_left: Label
var _score_right: Label
var _score_right_alive: Label
var _score_timer: Label
var _score_phase: Label
var _gas_info: Label
var _bomb_badge: Label
var _killfeed: VBoxContainer
var _pad_badge: PanelContainer
var _pad_badge_label: Label
var _tag_left_label: Label
var _tag_right_label: Label
var _downed_title_label: Label
var _alt_title_label: Label
var _spd_title_label: Label
var _hint_descs: Array = []
var _hint_desc_keys: Array = [
	"HINT_MOVE", "HINT_SPRINT", "HINT_TAC", "HINT_WALK", "HINT_AIM_SHOOT",
	"HINT_GRENADE", "HINT_RELOAD", "HINT_CROUCH", "HINT_SCORES", "HINT_PAUSE",
]
var _grenade_panel: PanelContainer
var _grenade_icon: Label
var _grenade_name: Label
var _grenade_key: Label
var _grenade_count: Label
var _grenade_was_ready := true
var _tactical_panel: PanelContainer
var _tactical_icon: Label
var _tactical_name: Label
var _tactical_key: Label
var _tactical_count: Label
var _tactical_was_ready := true
var _sb_head_labels: Array = []

var _hp_label: Label
var _armor_label: Label
var _plate_label: Label
var _money_label: Label

var _weapon_strip: HBoxContainer
var _strip_sig := ""
var _weapon_name: Label
var _ammo_type: Label
var _carry_c4: PanelContainer
var _ammo_mag: Label
var _ammo_reserve: Label

var _stamina_panel: PanelContainer
var _stamina_label: Label
var _stamina_bar: Control
var _stamina_fill: TextureRect
var _stamina_tex_normal: GradientTexture1D
var _stamina_tex_exhausted: GradientTexture1D

var _damage_dir: DamageDirection
var _damage_timer := 0.0
var _damage_source := Vector3.ZERO
var _damage_has_source := false

var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_timer := 0.0

var _downed_wrap: CenterContainer
var _downed_timer_label: Label
var _downed_hint_label: Label

var _kill_confirm_panel: PanelContainer
var _kc_skull: Label
var _kc_title: Label
var _kc_sub: Label
var _kc_xp: Label
var _kc_style_normal: StyleBoxFlat
var _kc_style_headshot: StyleBoxFlat
var _kc_timer := 0.0
var _kc_pop_t := 0.0

var _action_prompt: PanelContainer
var _action_text_label: Label
var _action_bar_wrap: Control
var _action_bar_fill: TextureRect
var _action_progress := -1.0

var _drop_wrap: CenterContainer
var _drop_altitude: Label
var _drop_speed: Label
var _drop_hint: Label

var _scoreboard_overlay: CenterContainer
var _sb_header_left: Label
var _sb_header_mid: Label
var _sb_header_right: Label
var _sb_rows_left: VBoxContainer
var _sb_rows_right: VBoxContainer
var _sb_refresh_timer := 0.0

var _zone: Dictionary = {}
var _bomb_planted := false
var _bomb_pulse := 0.0

var _hit_timer := 0.0
var _damage_amount := 0.0
var _flash_amount := 0.0
var _pad_visible := false


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font_regular = _make_system_font(400)
	_font_semibold = _make_system_font(600)
	_font_bold = _make_system_font(800)

	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_build_overlays(root)
	_build_crosshair(root)
	_build_top(root)
	_build_bottom(root)
	_build_stamina(root)
	_build_grenade_hud(root)
	_build_tactical_hud(root)
	_build_hints(root)
	_build_center(root)
	_build_scoreboard(root)

	# Carte tactique plein écran (M / R3), ajoutée en dernier pour passer au-dessus
	_tacmap = HudTacMap.new()
	_tacmap.name = "TacMap"
	root.add_child(_tacmap)
	_tacmap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


# ===========================================================================
# Polices & boîtes à outils
# ===========================================================================
func _make_system_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji", "Noto Sans", "Arial", "sans-serif",
	])
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


func _stylebox(bg: Color, border: Color, border_w: int, radius: int,
		mh: float, mv: float) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = mh
	sb.content_margin_right = mh
	sb.content_margin_top = mv
	sb.content_margin_bottom = mv
	sb.anti_aliasing = true
	return sb


func _panel(bg: Color, border: Color, border_w: int, radius: int,
		mh: float, mv: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _stylebox(bg, border, border_w, radius, mh, mv))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _label(text: String, font_size: int, color: Color, font: Font = null,
		align: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", font if font != null else _font_semibold)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return lbl


func _radial_texture(edge: Color, inner_stop: float) -> GradientTexture2D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, inner_stop, 1.0])
	grad.colors = PackedColorArray([
		Color(edge.r, edge.g, edge.b, 0.0),
		Color(edge.r, edge.g, edge.b, 0.0),
		edge,
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 512
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 1.0)
	return tex


func _make_bar_gradient(a: Color, b: Color) -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	return t


# ===========================================================================
# Construction — voiles, réticule, hitmarker
# ===========================================================================
func _build_overlays(root: Control) -> void:
	# Vignette de dégâts (rouge sur les bords)
	_damage_vignette = TextureRect.new()
	_damage_vignette.name = "DamageVignette"
	_damage_vignette.texture = _radial_texture(Color(0.86, 0.11, 0.11, 0.78), 0.48)
	_damage_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_damage_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_vignette.visible = false
	root.add_child(_damage_vignette)
	_damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile blanc (flashbang)
	_flash_overlay = ColorRect.new()
	_flash_overlay.name = "FlashOverlay"
	_flash_overlay.color = Color("#fffdf5")
	_flash_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_overlay.modulate.a = 0.0
	_flash_overlay.visible = false
	root.add_child(_flash_overlay)
	_flash_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile de gaz toxique (vert sur les bords)
	_gas_overlay = TextureRect.new()
	_gas_overlay.name = "GasOverlay"
	_gas_overlay.texture = _radial_texture(Color(70.0 / 255.0, 170.0 / 255.0, 80.0 / 255.0, 0.70), 0.40)
	_gas_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gas_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_gas_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gas_overlay.visible = false
	root.add_child(_gas_overlay)
	_gas_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Vignette de visée (bords légèrement assombris quand on vise en ADS)
	_ads_vignette = TextureRect.new()
	_ads_vignette.name = "AdsVignette"
	_ads_vignette.texture = _radial_texture(Color(0.0, 0.0, 0.0, 0.62), 0.52)
	_ads_vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ads_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_ads_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ads_vignette.visible = false
	root.add_child(_ads_vignette)
	_ads_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lunette de visée (masque circulaire + réticule rouge)
	_scope_overlay = ScopeOverlay.new()
	_scope_overlay.name = "ScopeOverlay"
	root.add_child(_scope_overlay)
	_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Optique point rouge / holographique (UMP-45, PDW, fusil d'assaut, bullpup, pistolet compétition)
	_reddot_overlay = RedDotOverlay.new()
	_reddot_overlay.name = "RedDotOverlay"
	root.add_child(_reddot_overlay)
	_reddot_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_crosshair(root: Control) -> void:
	_crosshair = Crosshair.new()
	_crosshair.name = "Crosshair"
	root.add_child(_crosshair)
	_crosshair.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_hitmarker = Hitmarker.new()
	_hitmarker.name = "Hitmarker"
	root.add_child(_hitmarker)


# ===========================================================================
# Construction — partie haute (radar, score mini, manette, killfeed)
# ===========================================================================
func _build_top(root: Control) -> void:
	# --- Radar + nom de zone (haut gauche) --------------------------------
	var radar_panel := _panel(RADAR_BG, Color(1.0, 1.0, 1.0, 0.18), 1, 6, 3.0, 3.0)
	radar_panel.name = "RadarPanel"
	root.add_child(radar_panel)
	radar_panel.set_anchors_preset(Control.PRESET_TOP_LEFT, false)
	radar_panel.offset_left = 18.0
	radar_panel.offset_top = 14.0
	radar_panel.offset_right = 18.0 + 174.0
	radar_panel.offset_bottom = 14.0 + 196.0

	var radar_box := VBoxContainer.new()
	radar_box.add_theme_constant_override("separation", 0)
	radar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar_panel.add_child(radar_box)

	_radar = HudRadar.new()
	_radar.name = "Radar"
	radar_box.add_child(_radar)

	var zone_wrap := _panel(Color(0.0, 0.0, 0.0, 0.35), Color.TRANSPARENT, 0, 0, 4.0, 3.0)
	zone_wrap.custom_minimum_size = Vector2(0.0, 21.0)
	radar_box.add_child(zone_wrap)
	_zone_label = _label(tr("HUD_ZONE_ARENA"), 11, Color("#e5d8b8"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	zone_wrap.add_child(_zone_label)

	# --- Score mini (haut centre) -----------------------------------------
	var top_mid := CenterContainer.new()
	top_mid.name = "TopCenter"
	top_mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_mid)
	top_mid.set_anchors_preset(Control.PRESET_TOP_WIDE, false)
	top_mid.offset_left = 215.0
	top_mid.offset_right = -320.0
	top_mid.offset_top = 14.0
	top_mid.offset_bottom = 92.0

	var score := HBoxContainer.new()
	score.name = "ScoreMini"
	score.add_theme_constant_override("separation", 0)
	score.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_mid.add_child(score)

	# Côté gauche (bleu CT) : vivant, éliminations, tag
	var left_sb := StyleBoxFlat.new()
	left_sb.bg_color = PANEL_BG.lerp(COL_CT, 0.13)
	left_sb.border_color = COL_CT
	left_sb.border_width_left = 1
	left_sb.border_width_top = 1
	left_sb.border_width_bottom = 3
	left_sb.border_width_right = 0
	left_sb.corner_radius_top_left = 6
	left_sb.corner_radius_bottom_left = 6
	left_sb.content_margin_left = 14.0
	left_sb.content_margin_right = 14.0
	left_sb.content_margin_top = 6.0
	left_sb.content_margin_bottom = 6.0
	left_sb.anti_aliasing = true
	var left_panel := PanelContainer.new()
	left_panel.add_theme_stylebox_override("panel", left_sb)
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.add_child(left_panel)
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 8)
	left_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_child(left_row)
	var alive_badge_l := _panel(Color(1.0, 1.0, 1.0, 0.09), Color.TRANSPARENT, 0, 3, 6.0, 2.0)
	_score_left_alive = _label("1", 12, Color("#dce4ec"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	alive_badge_l.add_child(_score_left_alive)
	left_row.add_child(alive_badge_l)
	_score_left = _label("0", 24, COL_CT, _font_bold)
	left_row.add_child(_score_left)
	_tag_left_label = _label(tr("HUD_YOU"), 12, Color(0.92, 0.94, 0.96, 0.8), _font_bold)
	left_row.add_child(_tag_left_label)

	# Centre : chrono / survivants + phase + gaz + badge C4
	var center_sb := _stylebox(Color(8.0 / 255.0, 11.0 / 255.0, 15.0 / 255.0, 0.92), COL_BORDER, 1, 0, 14.0, 5.0)
	center_sb.border_width_top = 1
	center_sb.border_width_bottom = 1
	center_sb.border_width_left = 1
	center_sb.border_width_right = 1
	var center_panel := PanelContainer.new()
	center_panel.add_theme_stylebox_override("panel", center_sb)
	center_panel.custom_minimum_size = Vector2(168.0, 0.0)
	center_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.add_child(center_panel)
	var center_box := VBoxContainer.new()
	center_box.add_theme_constant_override("separation", 0)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_panel.add_child(center_box)
	_score_timer = _label(tr("HUD_ALIVE") % 1, 20, COL_TEXT, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	center_box.add_child(_score_timer)
	_score_phase = _label(tr("HUD_TRAINING_GROUND"), 10, COL_MUTED, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	center_box.add_child(_score_phase)
	_gas_info = _label(tr("HUD_ZONE"), 10, Color("#8fe08f"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	_gas_info.visible = false
	center_box.add_child(_gas_info)
	_bomb_badge = _label(tr("HUD_BOMB_PLANTED"), 10, Color("#ff5b5b"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	_bomb_badge.visible = false
	center_box.add_child(_bomb_badge)

	# Côté droit (orange T) : éliminés, score, tag
	var right_sb := StyleBoxFlat.new()
	right_sb.bg_color = PANEL_BG.lerp(COL_T, 0.13)
	right_sb.border_color = COL_T
	right_sb.border_width_right = 1
	right_sb.border_width_top = 1
	right_sb.border_width_bottom = 3
	right_sb.border_width_left = 0
	right_sb.corner_radius_top_right = 6
	right_sb.corner_radius_bottom_right = 6
	right_sb.content_margin_left = 14.0
	right_sb.content_margin_right = 14.0
	right_sb.content_margin_top = 6.0
	right_sb.content_margin_bottom = 6.0
	right_sb.anti_aliasing = true
	var right_panel := PanelContainer.new()
	right_panel.add_theme_stylebox_override("panel", right_sb)
	right_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score.add_child(right_panel)
	var right_row := HBoxContainer.new()
	right_row.add_theme_constant_override("separation", 8)
	right_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_panel.add_child(right_row)
	_tag_right_label = _label(tr("HUD_ELIMINATED"), 12, Color(0.92, 0.94, 0.96, 0.8), _font_bold)
	right_row.add_child(_tag_right_label)
	_score_right = _label("0", 24, COL_T, _font_bold)
	right_row.add_child(_score_right)
	var alive_badge_r := _panel(Color(1.0, 1.0, 1.0, 0.09), Color.TRANSPARENT, 0, 3, 6.0, 2.0)
	_score_right_alive = _label("0", 12, Color("#dce4ec"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	alive_badge_r.add_child(_score_right_alive)
	right_row.add_child(alive_badge_r)

	# --- Colonne droite (badge manette + killfeed) ------------------------
	var top_right := VBoxContainer.new()
	top_right.name = "TopRight"
	top_right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_right)
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT, false)
	top_right.offset_left = -320.0
	top_right.offset_right = -18.0
	top_right.offset_top = 14.0
	top_right.offset_bottom = 240.0
	top_right.add_theme_constant_override("separation", 6)

	# Compteur FPS (toujours visible, sous le badge manette)
	_fps_panel = _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.78),
		Color(1.0, 1.0, 1.0, 0.14), 1, 4, 8.0, 2.0)
	_fps_panel.name = "FpsPanel"
	_fps_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	_fps_label = _label("FPS 60", 11, COL_OK, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	_fps_label.custom_minimum_size = Vector2(62.0, 0.0)
	_fps_panel.add_child(_fps_label)
	top_right.add_child(_fps_panel)

	_pad_badge = _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.78),
		Color(126.0 / 255.0, 231.0 / 255.0, 135.0 / 255.0, 0.45), 1, 4, 8.0, 3.0)
	_pad_badge.size_flags_horizontal = Control.SIZE_SHRINK_END
	_pad_badge.visible = false
	_pad_badge_label = _label(tr("HUD_GAMEPAD"), 11, COL_OK, _font_bold)
	_pad_badge.add_child(_pad_badge_label)
	top_right.add_child(_pad_badge)

	_killfeed = VBoxContainer.new()
	_killfeed.name = "Killfeed"
	_killfeed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_killfeed.add_theme_constant_override("separation", 5)
	top_right.add_child(_killfeed)


# ===========================================================================
# Construction — partie basse (vitals, armes, munitions)
# ===========================================================================
func _build_bottom(root: Control) -> void:
	# --- Vitals (bas gauche) : vie / armure + plaques / argent -------------
	var vitals := _panel(PANEL_BG, COL_BORDER, 1, 6, 18.0, 10.0)
	vitals.name = "Vitals"
	root.add_child(vitals)
	vitals.set_anchors_preset(Control.PRESET_BOTTOM_LEFT, false)
	vitals.offset_left = 18.0
	vitals.offset_top = -90.0
	vitals.offset_right = 18.0 + 344.0
	vitals.offset_bottom = -26.0

	var vitals_row := HBoxContainer.new()
	vitals_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vitals_row.add_theme_constant_override("separation", 14)
	vitals_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals.add_child(vitals_row)

	var hp_block := HBoxContainer.new()
	hp_block.add_theme_constant_override("separation", 6)
	hp_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_row.add_child(hp_block)
	var plus := _label("+", 24, Color(1.0, 1.0, 1.0, 0.85), _font_bold)
	hp_block.add_child(plus)
	_hp_label = _label("100", 32, COL_TEXT, _font_bold)
	hp_block.add_child(_hp_label)

	var sep1 := ColorRect.new()
	sep1.color = Color(1.0, 1.0, 1.0, 0.16)
	sep1.custom_minimum_size = Vector2(1.0, 28.0)
	sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_row.add_child(sep1)

	var armor_block := HBoxContainer.new()
	armor_block.add_theme_constant_override("separation", 6)
	armor_block.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_row.add_child(armor_block)
	var shield := ShieldIcon.new()
	shield.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	armor_block.add_child(shield)
	_armor_label = _label("0", 26, COL_ARMOR, _font_bold)
	armor_block.add_child(_armor_label)
	_plate_label = _label("×0", 14, Color(COL_ARMOR.r, COL_ARMOR.g, COL_ARMOR.b, 0.8), _font_bold)
	armor_block.add_child(_plate_label)

	var sep2 := ColorRect.new()
	sep2.color = Color(1.0, 1.0, 1.0, 0.16)
	sep2.custom_minimum_size = Vector2(1.0, 28.0)
	sep2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sep2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vitals_row.add_child(sep2)

	_money_label = _label("$3000", 24, COL_OK, _font_bold)
	vitals_row.add_child(_money_label)

	# --- Barre d'armes (bas centre) ---------------------------------------
	_weapon_strip = HBoxContainer.new()
	_weapon_strip.name = "WeaponStrip"
	_weapon_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	_weapon_strip.add_theme_constant_override("separation", 6)
	_weapon_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_weapon_strip)
	_weapon_strip.set_anchors_preset(Control.PRESET_CENTER_BOTTOM, false)
	_weapon_strip.offset_left = -200.0
	_weapon_strip.offset_right = 200.0
	_weapon_strip.offset_top = -58.0
	_weapon_strip.offset_bottom = -26.0

	# --- Panneau munitions (bas droite) -----------------------------------
	var ammo := _panel(PANEL_BG, COL_BORDER, 1, 6, 18.0, 10.0)
	ammo.name = "AmmoPanel"
	root.add_child(ammo)
	ammo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT, false)
	ammo.offset_left = -18.0 - 300.0
	ammo.offset_top = -88.0
	ammo.offset_right = -18.0
	ammo.offset_bottom = -26.0

	var ammo_row := HBoxContainer.new()
	ammo_row.add_theme_constant_override("separation", 18)
	ammo_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo.add_child(ammo_row)

	var ammo_left := VBoxContainer.new()
	ammo_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ammo_left.alignment = BoxContainer.ALIGNMENT_CENTER
	ammo_left.add_theme_constant_override("separation", 3)
	ammo_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(ammo_left)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_left.add_child(name_row)
	_weapon_name = _label("M4A1", 13, Color("#dce4ec"), _font_bold)
	name_row.add_child(_weapon_name)
	_carry_c4 = _panel(Color("#d32f2f"), Color.TRANSPARENT, 0, 3, 6.0, 1.0)
	_carry_c4.name = "CarryC4"
	_carry_c4.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_carry_c4.visible = false
	_carry_c4.add_child(_label("C4", 10, Color.WHITE, _font_bold))
	name_row.add_child(_carry_c4)
	_ammo_type = _label("5.56 / 7.62", 11, Color("#c98a4a"), _font_semibold)
	ammo_left.add_child(_ammo_type)

	var ammo_nums := HBoxContainer.new()
	ammo_nums.alignment = BoxContainer.ALIGNMENT_END
	ammo_nums.add_theme_constant_override("separation", 4)
	ammo_nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ammo_row.add_child(ammo_nums)
	_ammo_mag = _label("30", 34, COL_TEXT, _font_bold)
	_ammo_mag.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_nums.add_child(_ammo_mag)
	var slash := _label("/", 20, COL_MUTED, _font_semibold)
	slash.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_nums.add_child(slash)
	_ammo_reserve = _label("90", 20, COL_MUTED, _font_bold)
	_ammo_reserve.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	ammo_nums.add_child(_ammo_reserve)


# ===========================================================================
# Construction — endurance course tactique + aides
# ===========================================================================
func _build_stamina(root: Control) -> void:
	_stamina_panel = _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.72),
		Color(1.0, 1.0, 1.0, 0.12), 1, 4, 8.0, 4.0)
	_stamina_panel.name = "TacStamina"
	_stamina_panel.visible = false
	root.add_child(_stamina_panel)
	_stamina_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM, false)
	_stamina_panel.offset_left = -105.0
	_stamina_panel.offset_right = 105.0
	_stamina_panel.offset_top = -118.0 - 34.0
	_stamina_panel.offset_bottom = -118.0

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_panel.add_child(box)
	_stamina_label = _label(tr("HUD_TACTICAL_SPRINT"), 9, Color("#9fb0a6"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(_stamina_label)

	_stamina_tex_normal = _make_bar_gradient(Color("#5ca9e6"), Color("#c3d94e"))
	_stamina_tex_exhausted = _make_bar_gradient(Color("#b23a32"), Color("#ff7a5a"))

	_stamina_bar = Control.new()
	_stamina_bar.custom_minimum_size = Vector2(0.0, 5.0)
	_stamina_bar.clip_contents = true
	_stamina_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_stamina_bar)
	var bar_bg := Panel.new()
	bar_bg.add_theme_stylebox_override("panel", _stylebox(Color(1.0, 1.0, 1.0, 0.14), Color.TRANSPARENT, 0, 3, 0.0, 0.0))
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_child(bar_bg)
	bar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stamina_fill = TextureRect.new()
	_stamina_fill.texture = _stamina_tex_normal
	_stamina_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stamina_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_stamina_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamina_bar.add_child(_stamina_fill)


## Badge grenade (au-dessus du panneau munitions) : icône, nom, touche, réserve.
func _build_grenade_hud(root: Control) -> void:
	_grenade_panel = _panel(PANEL_BG, COL_BORDER, 1, 6, 10.0, 6.0)
	_grenade_panel.name = "GrenadePanel"
	root.add_child(_grenade_panel)
	_grenade_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT, false)
	_grenade_panel.offset_left = -178.0
	_grenade_panel.offset_top = -136.0
	_grenade_panel.offset_right = -18.0
	_grenade_panel.offset_bottom = -94.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grenade_panel.add_child(row)
	_grenade_icon = _label("◉", 18, Color("#ff8a2a"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	_grenade_icon.custom_minimum_size = Vector2(22.0, 0.0)
	row.add_child(_grenade_icon)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)
	_grenade_name = _label(tr("HUD_GRENADE_NAME"), 9, Color("#e5edf4"), _font_bold)
	_grenade_name.clip_text = true
	vb.add_child(_grenade_name)
	_grenade_key = _label(str(KeybindSettings.binding_text("throw_grenade")), 8, Color("#9fb0c1"), _font_semibold)
	_grenade_key.clip_text = true
	vb.add_child(_grenade_key)
	_grenade_count = _label("∞", 20, Color("#ffd0a1"), _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_grenade_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_grenade_count)


## Badge équipement tactique (au-dessus du badge létal).
func _build_tactical_hud(root: Control) -> void:
	_tactical_panel = _panel(PANEL_BG, COL_BORDER, 1, 6, 10.0, 6.0)
	_tactical_panel.name = "TacticalPanel"
	root.add_child(_tactical_panel)
	_tactical_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT, false)
	_tactical_panel.offset_left = -178.0
	_tactical_panel.offset_top = -180.0
	_tactical_panel.offset_right = -18.0
	_tactical_panel.offset_bottom = -138.0
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 7)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tactical_panel.add_child(row)
	_tactical_icon = _label("☀", 18, Color("#7fd4ff"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	_tactical_icon.custom_minimum_size = Vector2(22.0, 0.0)
	row.add_child(_tactical_icon)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(vb)
	_tactical_name = _label(tr("LOADOUT_TACTICAL_FLASH"), 9, Color("#e5edf4"), _font_bold)
	_tactical_name.clip_text = true
	vb.add_child(_tactical_name)
	_tactical_key = _label(str(KeybindSettings.binding_text("throw_tactical")), 8, Color("#9fb0c1"), _font_semibold)
	_tactical_key.clip_text = true
	vb.add_child(_tactical_key)
	_tactical_count = _label("∞", 20, Color("#bfe9ff"), _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_tactical_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_tactical_count)


## Met à jour les noms / icônes / touches des deux badges d'équipement.
func set_equipment_ids(lethal_id: String, tactical_id: String) -> void:
	var ld := ExplosivesData.def(lethal_id)
	if _grenade_panel != null and not ld.is_empty():
		_grenade_icon.text = str(ld.get("icon", "◉"))
		_grenade_name.text = tr(str(ld.get("label_key", "HUD_GRENADE_NAME")))
		_grenade_key.text = str(KeybindSettings.binding_text("throw_grenade"))
	var td := ExplosivesData.def(tactical_id)
	if _tactical_panel != null and not td.is_empty():
		_tactical_icon.text = str(td.get("icon", "☀"))
		_tactical_name.text = tr(str(td.get("label_key", "LOADOUT_TACTICAL_FLASH")))
		_tactical_key.text = str(KeybindSettings.binding_text("throw_tactical"))


## État de la grenade : prête (couleur pleine) ou en recharge (grisée).
func set_grenade_state(cooldown: float) -> void:
	if _grenade_panel == null:
		return
	var ready := cooldown <= 0.001
	if ready == _grenade_was_ready:
		return
	_grenade_was_ready = ready
	_grenade_icon.add_theme_color_override("font_color", Color("#ff8a2a") if ready else Color("#66727e"))
	_grenade_name.add_theme_color_override("font_color", Color("#e5edf4") if ready else Color("#7f8c9b"))
	_grenade_count.modulate.a = 1.0 if ready else 0.4


## État de l'équipement tactique : prêt (couleur pleine) ou en recharge (grisé).
func set_tactical_state(cooldown: float) -> void:
	if _tactical_panel == null:
		return
	var ready := cooldown <= 0.001
	if ready == _tactical_was_ready:
		return
	_tactical_was_ready = ready
	_tactical_icon.add_theme_color_override("font_color", Color("#7fd4ff") if ready else Color("#66727e"))
	_tactical_name.add_theme_color_override("font_color", Color("#e5edf4") if ready else Color("#7f8c9b"))
	_tactical_count.modulate.a = 1.0 if ready else 0.4


func _build_hints(root: Control) -> void:
	var wrap := CenterContainer.new()
	wrap.name = "Hints"
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wrap)
	wrap.set_anchors_preset(Control.PRESET_BOTTOM_WIDE, false)
	wrap.offset_left = 120.0
	wrap.offset_right = -120.0
	wrap.offset_top = -27.0
	wrap.offset_bottom = -5.0

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(row)

	var hint_keys := ["ZQSD/WASD", "Shift", "2×Shift", "Alt", tr("HINT_KEY_MOUSE"), "G", "R", "C", "Tab", tr("HINT_KEY_ESC")]
	for i in range(_hint_desc_keys.size()):
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 4)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pair)
		var chip := _panel(Color(0.0, 0.0, 0.0, 0.55), Color(1.0, 1.0, 1.0, 0.16), 1, 3, 5.0, 1.0)
		chip.add_child(_label(str(hint_keys[i]), 10, Color("#e6edf3"), _font_bold))
		pair.add_child(chip)
		var desc := _label(tr(str(_hint_desc_keys[i])), 10, Color(1.0, 1.0, 1.0, 0.62), _font_semibold)
		desc.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
		desc.add_theme_constant_override("outline_size", 2)
		pair.add_child(desc)
		_hint_descs.append(desc)


# ===========================================================================
# Construction — widgets centraux (direction dégâts, bannière, agonie,
# confirmation d'élimination, prompt d'action, largage)
# ===========================================================================
func _build_center(root: Control) -> void:
	# --- Direction des dégâts (240 × 240 centré) -------------------------
	_damage_dir = DamageDirection.new()
	_damage_dir.name = "DamageDirection"
	root.add_child(_damage_dir)
	_damage_dir.anchor_left = 0.5
	_damage_dir.anchor_top = 0.5
	_damage_dir.anchor_right = 0.5
	_damage_dir.anchor_bottom = 0.5
	_damage_dir.offset_left = -120.0
	_damage_dir.offset_top = -120.0
	_damage_dir.offset_right = 120.0
	_damage_dir.offset_bottom = 120.0
	_damage_dir.pivot_offset = Vector2(120.0, 120.0)
	_damage_dir.visible = false

	# --- Bannière de round / notification (24 % haut) ---------------------
	var banner_wrap := CenterContainer.new()
	banner_wrap.name = "RoundBannerWrap"
	banner_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_wrap)
	banner_wrap.anchor_left = 0.0
	banner_wrap.anchor_right = 1.0
	banner_wrap.anchor_top = 0.24
	banner_wrap.anchor_bottom = 0.24
	banner_wrap.offset_left = 0.0
	banner_wrap.offset_right = 0.0
	banner_wrap.offset_top = 0.0
	banner_wrap.offset_bottom = 0.0

	_banner_panel = PanelContainer.new()
	_banner_panel.name = "RoundBanner"
	var banner_sb := _stylebox(Color(10.0 / 255.0, 14.0 / 255.0, 20.0 / 255.0, 0.88),
		Color(1.0, 1.0, 1.0, 0.2), 0, 0, 36.0, 14.0)
	banner_sb.border_width_top = 2
	banner_sb.border_width_bottom = 2
	_banner_panel.add_theme_stylebox_override("panel", banner_sb)
	_banner_panel.custom_minimum_size = Vector2(380.0, 0.0)
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.visible = false
	banner_wrap.add_child(_banner_panel)
	var banner_box := VBoxContainer.new()
	banner_box.add_theme_constant_override("separation", 4)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(banner_box)
	_banner_title = _label("", 28, COL_TEXT, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	banner_box.add_child(_banner_title)
	_banner_sub = _label("", 13, Color("#cbd5e1"), _font_regular, HORIZONTAL_ALIGNMENT_CENTER)
	banner_box.add_child(_banner_sub)

	# --- État à terre (58 % haut) -----------------------------------------
	var downed_wrap := CenterContainer.new()
	downed_wrap.name = "DownedWrap"
	downed_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(downed_wrap)
	downed_wrap.anchor_left = 0.0
	downed_wrap.anchor_right = 1.0
	downed_wrap.anchor_top = 0.58
	downed_wrap.anchor_bottom = 0.58
	downed_wrap.offset_left = 0.0
	downed_wrap.offset_right = 0.0
	downed_wrap.offset_top = 0.0
	downed_wrap.offset_bottom = 0.0
	downed_wrap.visible = false
	_downed_wrap = downed_wrap

	var downed_panel := _panel(Color(40.0 / 255.0, 8.0 / 255.0, 8.0 / 255.0, 0.82),
		Color(1.0, 90.0 / 255.0, 70.0 / 255.0, 0.7), 1, 6, 28.0, 12.0)
	downed_wrap.add_child(downed_panel)
	var downed_box := VBoxContainer.new()
	downed_box.add_theme_constant_override("separation", 4)
	downed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	downed_panel.add_child(downed_box)
	_downed_title_label = _label(tr("HUD_DOWNED"), 22, Color("#ff6b5a"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	downed_box.add_child(_downed_title_label)
	_downed_timer_label = _label(tr("HUD_DOWNED_TIMER") % 10.0, 14, Color("#ffd7d0"), _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	downed_box.add_child(_downed_timer_label)
	_downed_hint_label = _label(tr("HUD_DOWNED_HINT"), 12, Color("#cbd5e1"), _font_regular, HORIZONTAL_ALIGNMENT_CENTER)
	_downed_hint_label.name = "DownedHint"
	downed_box.add_child(_downed_hint_label)

	# --- Confirmation d'élimination (38 % haut) ---------------------------
	var kc_wrap := CenterContainer.new()
	kc_wrap.name = "KillConfirmWrap"
	kc_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(kc_wrap)
	kc_wrap.anchor_left = 0.0
	kc_wrap.anchor_right = 1.0
	kc_wrap.anchor_top = 0.38
	kc_wrap.anchor_bottom = 0.38
	kc_wrap.offset_left = 0.0
	kc_wrap.offset_right = 0.0
	kc_wrap.offset_top = 0.0
	kc_wrap.offset_bottom = 0.0

	_kc_style_normal = _stylebox(Color(74.0 / 255.0, 16.0 / 255.0, 16.0 / 255.0, 0.93),
		Color(1.0, 110.0 / 255.0, 90.0 / 255.0, 0.75), 1, 6, 54.0, 10.0)
	_kc_style_normal.border_width_left = 5
	_kc_style_normal.content_margin_left = 18.0
	_kc_style_headshot = _stylebox(Color(96.0 / 255.0, 52.0 / 255.0, 10.0 / 255.0, 0.94),
		Color(1.0, 205.0 / 255.0, 80.0 / 255.0, 0.9), 1, 6, 54.0, 10.0)
	_kc_style_headshot.border_width_left = 5
	_kc_style_headshot.content_margin_left = 18.0

	_kill_confirm_panel = PanelContainer.new()
	_kill_confirm_panel.name = "KillConfirm"
	_kill_confirm_panel.add_theme_stylebox_override("panel", _kc_style_normal)
	_kill_confirm_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_confirm_panel.visible = false
	kc_wrap.add_child(_kill_confirm_panel)
	var kc_row := HBoxContainer.new()
	kc_row.add_theme_constant_override("separation", 14)
	kc_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_kill_confirm_panel.add_child(kc_row)
	_kc_skull = _label("☠", 34, Color("#ffd7d0"), _font_bold)
	kc_row.add_child(_kc_skull)
	var kc_main := VBoxContainer.new()
	kc_main.add_theme_constant_override("separation", 2)
	kc_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kc_row.add_child(kc_main)
	_kc_title = _label(tr("HUD_KILL"), 18, Color.WHITE, _font_bold)
	kc_main.add_child(_kc_title)
	_kc_sub = _label("", 12, Color("#e6d7d2"), _font_regular)
	kc_main.add_child(_kc_sub)
	_kc_xp = _label("", 16, Color("#ffd75e"), _font_bold)
	_kc_xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	kc_row.add_child(_kc_xp)

	# --- Prompt d'action contextuelle (bas centre, 135 px) ----------------
	var ap_wrap := CenterContainer.new()
	ap_wrap.name = "ActionPromptWrap"
	ap_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ap_wrap)
	ap_wrap.anchor_left = 0.0
	ap_wrap.anchor_right = 1.0
	ap_wrap.anchor_top = 1.0
	ap_wrap.anchor_bottom = 1.0
	ap_wrap.offset_left = 0.0
	ap_wrap.offset_right = 0.0
	ap_wrap.offset_top = -135.0
	ap_wrap.offset_bottom = -135.0

	_action_prompt = _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.85),
		COL_BORDER, 1, 5, 18.0, 8.0)
	_action_prompt.name = "ActionPrompt"
	_action_prompt.custom_minimum_size = Vector2(240.0, 0.0)
	_action_prompt.visible = false
	ap_wrap.add_child(_action_prompt)
	var ap_box := VBoxContainer.new()
	ap_box.add_theme_constant_override("separation", 6)
	ap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_prompt.add_child(ap_box)
	_action_text_label = _label("", 13, COL_TEXT, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	ap_box.add_child(_action_text_label)

	_action_bar_wrap = Control.new()
	_action_bar_wrap.custom_minimum_size = Vector2(220.0, 7.0)
	_action_bar_wrap.clip_contents = true
	_action_bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar_wrap.visible = false
	ap_box.add_child(_action_bar_wrap)
	var bar_bg := Panel.new()
	bar_bg.add_theme_stylebox_override("panel",
		_stylebox(Color(1.0, 1.0, 1.0, 0.15), Color.TRANSPARENT, 0, 4, 0.0, 0.0))
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar_wrap.add_child(bar_bg)
	bar_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_action_bar_fill = TextureRect.new()
	_action_bar_fill.texture = _make_bar_gradient(Color("#f5b041"), Color("#ff5722"))
	_action_bar_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_action_bar_fill.stretch_mode = TextureRect.STRETCH_SCALE
	_action_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_action_bar_fill.size = Vector2(0.0, 7.0)
	_action_bar_wrap.add_child(_action_bar_fill)

	# --- Largage en parachute (bas centre, 150 px) ------------------------
	var drop_wrap := CenterContainer.new()
	drop_wrap.name = "DropHudWrap"
	drop_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(drop_wrap)
	drop_wrap.anchor_left = 0.0
	drop_wrap.anchor_right = 1.0
	drop_wrap.anchor_top = 1.0
	drop_wrap.anchor_bottom = 1.0
	drop_wrap.offset_left = 0.0
	drop_wrap.offset_right = 0.0
	drop_wrap.offset_top = -150.0
	drop_wrap.offset_bottom = -150.0
	drop_wrap.visible = false
	_drop_wrap = drop_wrap

	var drop_box := VBoxContainer.new()
	drop_box.alignment = BoxContainer.ALIGNMENT_CENTER
	drop_box.add_theme_constant_override("separation", 6)
	drop_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_wrap.add_child(drop_box)
	var drop_stats := HBoxContainer.new()
	drop_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	drop_stats.add_theme_constant_override("separation", 10)
	drop_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drop_box.add_child(drop_stats)

	var alt_panel := _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.82),
		COL_BORDER, 1, 5, 14.0, 6.0)
	drop_stats.add_child(alt_panel)
	var alt_row := HBoxContainer.new()
	alt_row.add_theme_constant_override("separation", 8)
	alt_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	alt_panel.add_child(alt_row)
	_alt_title_label = _label(tr("HUD_ALTITUDE"), 10, Color("#94a3b8"), _font_bold)
	_alt_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	alt_row.add_child(_alt_title_label)
	_drop_altitude = _label("0 m", 18, Color("#f1e6c8"), _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_drop_altitude.custom_minimum_size = Vector2(62.0, 0.0)
	alt_row.add_child(_drop_altitude)

	var spd_panel := _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.82),
		COL_BORDER, 1, 5, 14.0, 6.0)
	drop_stats.add_child(spd_panel)
	var spd_row := HBoxContainer.new()
	spd_row.add_theme_constant_override("separation", 8)
	spd_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spd_panel.add_child(spd_row)
	_spd_title_label = _label(tr("HUD_SPEED"), 10, Color("#94a3b8"), _font_bold)
	_spd_title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	spd_row.add_child(_spd_title_label)
	_drop_speed = _label("0 m/s", 18, Color("#f1e6c8"), _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_drop_speed.custom_minimum_size = Vector2(76.0, 0.0)
	spd_row.add_child(_drop_speed)

	var drop_hint_panel := _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.72),
		Color.TRANSPARENT, 0, 4, 12.0, 4.0)
	drop_hint_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	drop_box.add_child(drop_hint_panel)
	_drop_hint = _label(tr("HUD_DROP_HINT"), 12, Color("#e5d8b8"), _font_bold,
		HORIZONTAL_ALIGNMENT_CENTER)
	drop_hint_panel.add_child(_drop_hint)


# ===========================================================================
# Construction — tableau des scores (Tab / bouton Back manette)
# ===========================================================================
func _build_scoreboard(root: Control) -> void:
	_scoreboard_overlay = CenterContainer.new()
	_scoreboard_overlay.name = "ScoreboardOverlay"
	_scoreboard_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_scoreboard_overlay)
	_scoreboard_overlay.anchor_left = 0.0
	_scoreboard_overlay.anchor_top = 0.0
	_scoreboard_overlay.anchor_right = 1.0
	_scoreboard_overlay.anchor_bottom = 1.0
	_scoreboard_overlay.offset_left = 0.0
	_scoreboard_overlay.offset_top = 0.0
	_scoreboard_overlay.offset_right = 0.0
	_scoreboard_overlay.offset_bottom = 0.0
	_scoreboard_overlay.visible = false

	var modal := PanelContainer.new()
	modal.name = "ScoreModal"
	modal.add_theme_stylebox_override("panel",
		_stylebox(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.92),
			Color(1.0, 1.0, 1.0, 0.2), 1, 8, 22.0, 18.0))
	modal.custom_minimum_size = Vector2(780.0, 0.0)
	modal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_overlay.add_child(modal)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(vbox)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(header)
	_sb_header_left = _label(tr("HUD_SB_BR_ALIVE") % 1, 15, COL_CT, _font_bold)
	_sb_header_left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_sb_header_left)
	_sb_header_mid = _label(tr("HUD_SB_TRAINING"), 12, COL_MUTED, _font_bold, HORIZONTAL_ALIGNMENT_CENTER)
	header.add_child(_sb_header_mid)
	_sb_header_right = _label(tr("HUD_SB_KILLS") % 0, 15, COL_T, _font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_sb_header_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_sb_header_right)

	var sep := ColorRect.new()
	sep.color = COL_BORDER
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sep)

	var tables := HBoxContainer.new()
	tables.add_theme_constant_override("separation", 16)
	tables.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tables.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(tables)
	_sb_rows_left = _make_score_table(tables)
	_sb_rows_right = _make_score_table(tables)


func _make_score_table(parent: Control) -> VBoxContainer:
	var table := VBoxContainer.new()
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.add_theme_constant_override("separation", 0)
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(table)

	var head := PanelContainer.new()
	var hsb := StyleBoxFlat.new()
	hsb.bg_color = Color.TRANSPARENT
	hsb.border_color = COL_BORDER
	hsb.border_width_bottom = 1
	hsb.content_margin_left = 6.0
	hsb.content_margin_right = 6.0
	hsb.content_margin_top = 4.0
	hsb.content_margin_bottom = 4.0
	head.add_theme_stylebox_override("panel", hsb)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(head)
	head.add_child(_score_cells([tr("HUD_SB_PLAYER"), tr("HUD_SB_STATUS"), "K", "D", "$"],
		10, COL_MUTED, _font_bold, true))

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	table.add_child(rows)
	return rows


func _score_cells(texts: Array, fsize: int, color: Color, font: Font,
		collect_headers: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(5):
		var txt := str(texts[i]) if i < texts.size() else ""
		var lbl := _label(txt, fsize, color, font)
		if collect_headers:
			_sb_head_labels.append(lbl)
		lbl.clip_text = true
		var w: float = float(SCORE_COL_WIDTHS[i])
		if w <= 0.0:
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			lbl.custom_minimum_size.x = w
		row.add_child(lbl)
	return row


func _add_score_row(parent: VBoxContainer, cells: Array, is_player: bool, alive: bool) -> void:
	var rp := PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(1.0, 1.0, 1.0, 0.08) if is_player else Color.TRANSPARENT
	rsb.content_margin_left = 6.0
	rsb.content_margin_right = 6.0
	rsb.content_margin_top = 6.0
	rsb.content_margin_bottom = 6.0
	rp.add_theme_stylebox_override("panel", rsb)
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not alive:
		rp.modulate.a = 0.45
	parent.add_child(rp)
	rp.add_child(_score_cells(cells, 13, COL_TEXT, _font_bold if is_player else _font_regular))


# ===========================================================================
# API & mise à jour
# ===========================================================================
func setup(p: Player, arena_meta: Dictionary) -> void:
	player = p
	sites = arena_meta.get("sites", [])
	_radar.player = player
	_radar.walls = arena_meta.get("radar_walls", [])
	_radar.sites = sites
	_radar.buy_stations = arena_meta.get("buy_stations", [])
	if _tacmap != null:
		_tacmap.setup(arena_meta, player)
		_tacmap.set_zone(_zone)
		_tacmap.set_bots(_radar.bots)
		_tacmap.set_loadout_drops(_radar.loadout_drops)
		_tacmap.set_bomb_state(_radar.bomb_state)
	if player != null and player.weapon.size() > 0:
		_weapon_name.text = str(player.weapon.get("name", "M4A1")).to_upper()
		_ammo_type.text = str(player.weapon.get("ammo_type", "5.56 / 7.62"))
		var acol: Variant = player.weapon.get("ammo_color", Color("#c98a4a"))
		if acol is Color:
			_ammo_type.add_theme_color_override("font_color", acol as Color)
	_rebuild_weapon_strip()
	_sync_values()


func set_br_state(active: bool, alive_bots: int = 0, total_bots: int = 0, mode: String = "solo") -> void:
	br_active = active
	br_alive_bots = maxi(0, alive_bots)
	br_total_bots = maxi(br_alive_bots, total_bots)
	br_mode = mode


func set_zone(zone: Dictionary) -> void:
	_zone = zone
	_radar.zone = zone
	if _tacmap != null:
		_tacmap.set_zone(zone)


func set_gas_intensity(value: float) -> void:
	var v := clampf(value, 0.0, 1.0)
	_gas_overlay.visible = v > 0.005
	_gas_overlay.modulate.a = v


func set_scoped(scoped: bool) -> void:
	_scoped = scoped
	_scope_overlay.visible = scoped
	if scoped and _reddot_overlay != null:
		_reddot_overlay.visible = false
	_crosshair.visible = not scoped and not _crosshair_hidden_by_ads()


func _crosshair_hidden_by_ads() -> bool:
	# Pointeur vert masqué en ADS pour toutes les armes à feu (le viseur du
	# modèle — holographique ou lunette — prend le relais).
	return player != null and is_instance_valid(player) and (player.is_scoped() or (player.ads and player._aim_t > 0.55))


func set_radar_bots(bot_list: Array) -> void:
	_radar.bots = bot_list
	if _tacmap != null:
		_tacmap.set_bots(bot_list)


func set_loadout_drops(drops: Array) -> void:
	_radar.loadout_drops = drops
	if _tacmap != null:
		_tacmap.set_loadout_drops(drops)


func set_bomb_state(state: Dictionary) -> void:
	_radar.bomb_state = state
	if _tacmap != null:
		_tacmap.set_bomb_state(state)
	set_bomb_planted(bool(state.get("planted", false)))


# --- Carte tactique plein écran (M / R3) -----------------------------------
func toggle_tacmap() -> void:
	if _tacmap != null:
		_tacmap.toggle()


func set_tacmap_open(open: bool) -> void:
	if _tacmap != null:
		_tacmap.set_open(open)


func is_tacmap_open() -> bool:
	return _tacmap != null and _tacmap.visible


func set_bomb_planted(active: bool) -> void:
	_bomb_planted = active
	if _bomb_badge != null:
		_bomb_badge.visible = active


func set_carry_c4(active: bool) -> void:
	if _carry_c4 != null:
		_carry_c4.visible = active


func flash_hitmarker(headshot: bool = false) -> void:
	_hit_timer = 0.18
	_hitmarker.headshot = headshot
	_hitmarker.alpha = 1.0
	_hitmarker.queue_redraw()


func show_damage(amount: float = 1.0, source_pos: Variant = null) -> void:
	_damage_amount = clampf(_damage_amount + amount, 0.0, 1.0)
	_damage_vignette.visible = _damage_amount > 0.01
	_damage_vignette.modulate.a = _damage_amount
	if source_pos is Vector3:
		show_damage_direction(source_pos as Vector3)


func show_damage_direction(source_pos: Vector3) -> void:
	_damage_source = source_pos
	_damage_has_source = true
	_damage_timer = 1.15
	_damage_dir.visible = true
	_damage_dir.modulate.a = 1.0


func flash_screen(strength: float = 1.0) -> void:
	_flash_amount = clampf(strength, 0.0, 1.0)
	_flash_overlay.visible = _flash_amount > 0.01
	_flash_overlay.modulate.a = _flash_amount


## Efface les effets transitoires (hitmarker, dégâts, bannière, kill confirm…).
func clear_transients() -> void:
	_hit_timer = 0.0
	_hitmarker.alpha = 0.0
	_hitmarker.queue_redraw()
	_damage_amount = 0.0
	_damage_vignette.visible = false
	_damage_timer = 0.0
	_damage_has_source = false
	_damage_dir.visible = false
	_banner_timer = 0.0
	_banner_panel.visible = false
	_kc_timer = 0.0
	_kill_confirm_panel.visible = false
	_flash_amount = 0.0
	_flash_overlay.visible = false


func show_banner(title: String, sub: String = "", duration: float = 2.6) -> void:
	if _banner_panel == null:
		return
	_banner_title.text = title.to_upper()
	_banner_sub.text = sub
	_banner_sub.visible = sub != ""
	_banner_panel.modulate.a = 1.0
	_banner_panel.visible = true
	_banner_timer = duration


func show_kill_confirm(victim: String, weapon_name: String, headshot: bool = false,
		xp: int = 0) -> void:
	if _kill_confirm_panel == null:
		return
	_kc_title.text = tr("HUD_KILL_HEADSHOT") if headshot else tr("HUD_KILL")
	_kc_sub.text = "%s • %s" % [victim, weapon_name]
	_kc_xp.text = "+%d XP" % xp if xp > 0 else ""
	_kill_confirm_panel.add_theme_stylebox_override("panel",
		_kc_style_headshot if headshot else _kc_style_normal)
	_kc_skull.add_theme_color_override("font_color",
		Color("#ffe9a8") if headshot else Color("#ffd7d0"))
	_kc_pop_t = 0.0
	_kc_timer = 2.1
	_kill_confirm_panel.reset_size()
	_kill_confirm_panel.pivot_offset = _kill_confirm_panel.size * 0.5
	_kill_confirm_panel.scale = Vector2(0.72, 0.72)
	_kill_confirm_panel.modulate.a = 0.0
	_kill_confirm_panel.visible = true


func set_downed(remaining: float, hint: String = "") -> void:
	if _downed_wrap == null:
		return
	_downed_timer_label.text = tr("HUD_DOWNED_TIMER") % maxf(0.0, remaining)
	if hint != "":
		_downed_hint_label.text = hint
	_downed_wrap.visible = true


func hide_downed() -> void:
	if _downed_wrap != null:
		_downed_wrap.visible = false


func show_action_prompt(text: String, progress: float = -1.0) -> void:
	if _action_prompt == null:
		return
	_action_text_label.text = text
	_action_progress = progress
	_action_bar_wrap.visible = progress >= 0.0
	_action_prompt.visible = true
	_update_action_bar()


func hide_action_prompt() -> void:
	if _action_prompt != null:
		_action_prompt.visible = false


func set_drop_hud(active: bool, altitude: float = 0.0, speed: float = 0.0,
		hint: String = "") -> void:
	if _drop_wrap == null:
		return
	_drop_wrap.visible = active
	if not active:
		return
	_drop_altitude.text = "%d m" % int(round(altitude))
	_drop_speed.text = "%d m/s" % int(round(speed))
	if hint != "":
		_drop_hint.text = hint


func set_scoreboard_visible(show: bool) -> void:
	if _scoreboard_overlay == null:
		return
	if _scoreboard_overlay.visible == show:
		return
	_scoreboard_overlay.visible = show
	if show:
		_sb_refresh_timer = 0.0
		_refresh_scoreboard()


func push_kill(killer: String, victim: String, weapon: String, headshot: bool = false,
		player_kill: bool = false) -> void:
	if _killfeed == null:
		return
	var item := _panel(Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.78),
		Color(1.0, 1.0, 1.0, 0.25), 0, 3, 10.0, 4.0)
	var sb := item.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_width_right = 3
	sb.corner_radius_top_left = 3
	sb.corner_radius_bottom_left = 3
	if player_kill:
		sb.bg_color = Color(36.0 / 255.0, 12.0 / 255.0, 12.0 / 255.0, 0.86)
		sb.border_color = Color(1.0, 110.0 / 255.0, 110.0 / 255.0, 0.7)
		sb.set_border_width_all(1)
	item.size_flags_horizontal = Control.SIZE_SHRINK_END
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(row)
	row.add_child(_label(killer, 12, COL_CT, _font_bold))
	row.add_child(_label(weapon, 11, Color("#d0d7df"), _font_semibold))
	if headshot:
		row.add_child(_label("HS", 11, Color("#ff5252"), _font_bold))
	row.add_child(_label(victim, 12, COL_T, _font_bold))
	_killfeed.add_child(item)
	while _killfeed.get_child_count() > 5:
		var old := _killfeed.get_child(0)
		_killfeed.remove_child(old)
		old.queue_free()
	get_tree().create_timer(5.0).timeout.connect(func() -> void:
		if is_instance_valid(item):
			item.queue_free()
	)


func _process(dt: float) -> void:
	_sync_values()

	# Hitmarker
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - dt)
		_hitmarker.alpha = clampf(_hit_timer / 0.18, 0.0, 1.0)
		_hitmarker.queue_redraw()

	# Voiles qui s'estompent
	if _damage_amount > 0.0:
		_damage_amount = maxf(0.0, _damage_amount - dt * 1.6)
		_damage_vignette.visible = _damage_amount > 0.01
		_damage_vignette.modulate.a = _damage_amount
	if _flash_amount > 0.0:
		_flash_amount = maxf(0.0, _flash_amount - dt * 0.8)
		_flash_overlay.visible = _flash_amount > 0.01
		_flash_overlay.modulate.a = _flash_amount

	# Indicateur de direction des dégâts (source mémorisée en monde, recalculée avec la visée)
	if _damage_timer > 0.0 and _damage_has_source:
		_damage_timer = maxf(0.0, _damage_timer - dt)
		if player != null and is_instance_valid(player):
			var dx := _damage_source.x - player.global_position.x
			var dz := _damage_source.z - player.global_position.z
			var fwd := -dx * sin(player.yaw) - dz * cos(player.yaw)
			var right := dx * cos(player.yaw) - dz * sin(player.yaw)
			_damage_dir.rotation = atan2(right, fwd)
		_damage_dir.modulate.a = minf(1.0, _damage_timer / 0.7)
		if _damage_timer <= 0.0:
			_damage_dir.visible = false
			_damage_has_source = false

	# Bannière de round
	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - dt)
		if _banner_timer < 0.25:
			_banner_panel.modulate.a = clampf(_banner_timer / 0.25, 0.0, 1.0)
		if _banner_timer <= 0.0:
			_banner_panel.visible = false

	# Confirmation d'élimination (pop 0,22 s puis disparition à 2,1 s)
	if _kc_timer > 0.0:
		_kc_timer = maxf(0.0, _kc_timer - dt)
		_kc_pop_t = minf(0.22, _kc_pop_t + dt)
		var k := _kc_pop_t / 0.22
		var sc := 1.0
		if k < 0.7:
			sc = lerpf(0.72, 1.06, k / 0.7)
		else:
			sc = lerpf(1.06, 1.0, (k - 0.7) / 0.3)
		_kill_confirm_panel.scale = Vector2(sc, sc)
		_kill_confirm_panel.modulate.a = clampf(_kc_pop_t / 0.12, 0.0, 1.0)
		if _kc_timer <= 0.0:
			_kill_confirm_panel.visible = false

	# Prompt d'action : largeur de la barre de progression
	if _action_prompt.visible and _action_bar_wrap.visible:
		_update_action_bar()

	# Badge C4 amorcée : pulsation (0,8 s en alternance)
	if _bomb_planted and _bomb_badge != null:
		_bomb_pulse += dt
		var ph := fmod(_bomb_pulse / 0.8, 2.0)
		var tri := 1.0 - absf(ph - 1.0)
		_bomb_badge.modulate.a = lerpf(0.55, 1.0, tri)

	# Compteur FPS (4 rafraîchissements par seconde)
	_fps_timer += dt
	if _fps_timer >= 0.25:
		_fps_timer = 0.0
		var fps := int(round(Engine.get_frames_per_second()))
		_fps_label.text = "FPS %d" % fps
		if fps >= 50:
			_fps_label.add_theme_color_override("font_color", COL_OK)
		elif fps >= 30:
			_fps_label.add_theme_color_override("font_color", COL_GOLD)
		else:
			_fps_label.add_theme_color_override("font_color", COL_DANGER)

	# Tableau des scores : maintenu avec Tab / bouton Back manette, masqué en pause
	var sb_wanted := false
	if player != null and is_instance_valid(player) and not get_tree().paused \
			and not is_tacmap_open():
		sb_wanted = Input.is_action_pressed("scoreboard")
	if _scoreboard_overlay.visible != sb_wanted:
		set_scoreboard_visible(sb_wanted)
	if sb_wanted:
		_sb_refresh_timer += dt
		if _sb_refresh_timer >= 0.25:
			_sb_refresh_timer = 0.0
			_refresh_scoreboard()

	# Badge manette selon la connexion
	if _pad_badge != null:
		var connected := not Input.get_connected_joypads().is_empty()
		if connected != _pad_visible:
			_pad_visible = connected
			_pad_badge.visible = connected


func _update_action_bar() -> void:
	var w := _action_bar_wrap.size.x
	if w <= 0.0:
		w = 220.0
	_action_bar_fill.size = Vector2(w * clampf(_action_progress, 0.0, 1.0), 7.0)


func _refresh_scoreboard() -> void:
	if _sb_rows_left == null or player == null or not is_instance_valid(player):
		return
	var alive_total := (1 if player.alive else 0) + (br_alive_bots if br_active else 0)
	_sb_header_left.text = tr("HUD_SB_BR_ALIVE") % alive_total
	if br_active:
		_sb_header_mid.text = tr("HUD_SB_DUOS") if br_mode == "duo" else tr("HUD_SB_FFA")
	else:
		_sb_header_mid.text = tr("HUD_SB_TRAINING")
	_sb_header_right.text = tr("HUD_SB_KILLS") % player.kills

	var rows: Array = []
	for r in extra_score_rows:
		if r is Dictionary:
			rows.append(r)
	rows.append({
		"name": tr("HUD_YOU"), "alive": player.alive, "kills": player.kills,
		"deaths": player.deaths, "money": player.money,
		"is_player": true, "has_bomb": false,
	})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ak := int(a.get("kills", 0))
		var bk := int(b.get("kills", 0))
		if ak != bk:
			return ak > bk
		return int(a.get("deaths", 0)) < int(b.get("deaths", 0))
	)
	for c in _sb_rows_left.get_children():
		c.queue_free()
	for c in _sb_rows_right.get_children():
		c.queue_free()
	for r in rows:
		var nm := str(r.get("name", tr("HUD_PLAYER_NAME")))
		if bool(r.get("has_bomb", false)):
			nm += " [C4]"
		var alive := bool(r.get("alive", true))
		_add_score_row(_sb_rows_left,
			[nm, tr("HUD_SB_ALIVE") if alive else tr("HUD_SB_DEAD"), str(int(r.get("kills", 0))),
				str(int(r.get("deaths", 0))), "$%d" % int(r.get("money", 0))],
			bool(r.get("is_player", false)), alive)


## Réapplique les libellés traduits après un changement de langue en pause.
func retranslate() -> void:
	if _zone_label == null:
		return
	_zone_label.text = tr("HUD_ZONE_ARENA") if sites.is_empty() else _zone_label.text
	if _tag_left_label != null:
		_tag_left_label.text = tr("HUD_YOU")
	if _tag_right_label != null:
		_tag_right_label.text = tr("HUD_ELIMINATED")
	if _pad_badge_label != null:
		_pad_badge_label.text = tr("HUD_GAMEPAD")
	if _stamina_label != null:
		_stamina_label.text = tr("HUD_TACTICAL_SPRINT")
	if player != null and is_instance_valid(player):
		set_equipment_ids(player.lethal_id, player.tactical_id)
	if _downed_title_label != null:
		_downed_title_label.text = tr("HUD_DOWNED")
	if _downed_timer_label != null:
		_downed_timer_label.text = tr("HUD_DOWNED_TIMER") % 10.0
	if _downed_hint_label != null:
		_downed_hint_label.text = tr("HUD_DOWNED_HINT")
	if _kc_title != null:
		_kc_title.text = tr("HUD_KILL")
	if _bomb_badge != null:
		_bomb_badge.text = tr("HUD_BOMB_PLANTED")
	if _alt_title_label != null:
		_alt_title_label.text = tr("HUD_ALTITUDE")
	if _spd_title_label != null:
		_spd_title_label.text = tr("HUD_SPEED")
	if _drop_hint != null:
		_drop_hint.text = tr("HUD_DROP_HINT")
	for i in range(_hint_descs.size()):
		var desc := _hint_descs[i] as Label
		if desc != null and i < _hint_desc_keys.size():
			desc.text = tr(str(_hint_desc_keys[i]))
	var header_texts := [tr("HUD_SB_PLAYER"), tr("HUD_SB_STATUS"), "K", "D", "$"]
	for i in range(_sb_head_labels.size()):
		var hl := _sb_head_labels[i] as Label
		if hl != null:
			hl.text = str(header_texts[i % header_texts.size()])
	if _tacmap != null:
		_tacmap.retranslate()
	if player != null and is_instance_valid(player):
		_sync_values()
		if _scoreboard_overlay != null and _scoreboard_overlay.visible:
			_refresh_scoreboard()


func _set_text(lbl: Label, t: String) -> void:
	if lbl != null and lbl.text != t:
		lbl.text = t


func _sync_values() -> void:
	if player == null or not is_instance_valid(player):
		return
	# Changement d'arme (loadout) : nom, type de munition, barre d'armes
	var wid := str(player.weapon.get("id", ""))
	if wid != _hud_weapon_id:
		_hud_weapon_id = wid
		_weapon_name.text = str(player.weapon.get("name", "")).to_upper()
		_ammo_type.text = str(player.weapon.get("ammo_type", ""))
		var acol: Variant = player.weapon.get("ammo_color", Color("#c98a4a"))
		if acol is Color:
			_ammo_type.add_theme_color_override("font_color", acol as Color)
		_rebuild_weapon_strip()

	# Munitions (cache : aucune réécriture Label / override si inchangé)
	_set_text(_ammo_mag, str(player.mag))
	_set_text(_ammo_reserve, "∞" if player.infinite_ammo else str(player.reserve))
	var mag_low := player.mag <= 5
	if mag_low != _ammo_low:
		_ammo_low = mag_low
		_ammo_mag.add_theme_color_override("font_color", COL_DANGER if mag_low else COL_TEXT)
	if player.infinite_ammo != _ammo_inf:
		_ammo_inf = player.infinite_ammo
		_ammo_reserve.add_theme_color_override("font_color", COL_OK if _ammo_inf else COL_MUTED)

	# Réticule : écartement web (base 5 px + vitesse + dispersion, ×0,45 en ADS)
	var gap := player.get_crosshair_gap()
	if _crosshair.gap != gap:
		_crosshair.gap = gap
		_crosshair.queue_redraw()
	# Visée ADS : pointeur vert masqué pour toutes les armes à feu (le viseur
	# holographique ou la lunette du modèle prend le relais).
	var aim: float = clampf(player._aim_t, 0.0, 1.0)
	var scoped_now: bool = _scoped or player.is_scoped()
	if _scope_overlay.visible != scoped_now:
		_scope_overlay.visible = scoped_now
	var show_ads_vig := aim > 0.01 and not scoped_now
	if _ads_vignette.visible != show_ads_vig:
		_ads_vignette.visible = show_ads_vig
	if show_ads_vig:
		_ads_vignette.modulate.a = aim
	# Optique point rouge / holographique : réticule choisi au centre pendant l'ADS
	var optic := str(player.weapon.get("optic", ""))
	var rid := str(player.weapon.get("reticle", ""))
	if scoped_now:
		_scope_overlay.set_reticle(rid if rid != "" else "g4_il")
	if optic == "red_dot":
		_reddot_overlay.set_reticle(rid if rid != "" else "moa_dot_2")
	var reddot_now := not scoped_now and optic == "red_dot" and player.ads and aim > 0.55
	if _reddot_overlay.visible != reddot_now:
		_reddot_overlay.visible = reddot_now
	if reddot_now:
		_reddot_overlay.modulate.a = clampf((aim - 0.55) / 0.25, 0.35, 1.0)
	var ads_cross_hidden := player.ads and aim > 0.55
	var show_ch := not scoped_now and not reddot_now and not ads_cross_hidden
	if _crosshair.visible != show_ch:
		_crosshair.visible = show_ch

	# Vitals (cache)
	var hp := int(ceil(player.health))
	_set_text(_hp_label, str(hp))
	var hp_low := hp <= 25
	if hp_low != _hp_low:
		_hp_low = hp_low
		_hp_label.add_theme_color_override("font_color", COL_DANGER if hp_low else COL_TEXT)
	_set_text(_armor_label, str(int(round(player.armor))))
	_set_text(_plate_label, "×%d" % player.plates)
	var plate_low := player.armor < 50.0 and player.plates > 0
	if plate_low != _plate_low:
		_plate_low = plate_low
		_plate_label.add_theme_color_override("font_color",
			COL_PLATE_LOW if plate_low else Color(COL_ARMOR.r, COL_ARMOR.g, COL_ARMOR.b, 0.8))
	_set_text(_money_label, "$%d" % player.money)

	# Score mini (disposition Battle Royale du web ; 0 bot en entraînement)
	if br_active:
		_set_text(_score_right, str(br_total_bots - br_alive_bots))
		_set_text(_score_right_alive, str(br_alive_bots))
		_set_text(_score_timer, "👥 %d" % ((1 if player.alive else 0) + br_alive_bots))
		_set_text(_score_phase, tr("HUD_BR_DUO") if br_mode == "duo" else tr("HUD_BR"))
	else:
		_set_text(_score_right, "0")
		_set_text(_score_right_alive, "0")
		_set_text(_score_timer, tr("HUD_ALIVE") % (1 if player.alive else 0))
		_set_text(_score_phase, tr("HUD_TRAINING_GROUND"))
	_set_text(_score_left, str(player.kills))
	_set_text(_score_left_alive, "1" if player.alive else "0")

	# Info gaz (zone Battle Royale)
	var gas_show := not (_zone.is_empty() or str(_zone.get("mode", "final")) == "final")
	if _gas_info.visible != gas_show:
		_gas_info.visible = gas_show
	if gas_show:
		var sec := int(ceil(maxf(0.0, float(_zone.get("timer", 0.0)))))
		var shrinking := str(_zone.get("mode", "idle")) == "shrink"
		_set_text(_gas_info, tr("HUD_GAS_SHRINK") if shrinking else tr("HUD_GAS_TIMER") % [sec / 60, sec % 60])
		if shrinking != _gas_danger:
			_gas_danger = shrinking
			_gas_info.add_theme_color_override("font_color",
				Color("#ff6b6b") if shrinking else Color("#8fe08f"))

	# Endurance de course tactique
	var dur := float(GameSettings.GAME.get("tac_sprint_duration", STAMINA_DURATION))
	var ratio := clampf(player.tac_sprint_stamina / dur, 0.0, 1.0)
	var show_stamina := player.tac_sprint_active or player.tac_sprint_exhausted or ratio < 0.999
	if _stamina_panel.visible != show_stamina:
		_stamina_panel.visible = show_stamina
	if show_stamina:
		var bar_w := _stamina_bar.size.x
		if bar_w <= 0.0:
			bar_w = 192.0
		var want_fill := Vector2(bar_w * ratio, 5.0)
		if _stamina_fill.size != want_fill:
			_stamina_fill.size = want_fill
		var ex := player.tac_sprint_exhausted
		if ex != _stamina_ex:
			_stamina_ex = ex
			_stamina_fill.texture = _stamina_tex_exhausted if ex else _stamina_tex_normal
			_stamina_label.add_theme_color_override("font_color",
				Color("#ffb199") if ex else Color("#9fb0a6"))

	# Zone courante (Site A / Site B / arène) — écrite seulement si elle change
	var zone_text := tr("HUD_ZONE_ARENA")
	for s in sites:
		var c: Vector3 = s["center"]
		var r: float = float(s["radius"]) + 0.8
		if Vector2(player.global_position.x - c.x, player.global_position.z - c.z).length() <= r:
			var raw_site := str(s["label"])
			if raw_site.begins_with("Site A"):
				zone_text = tr("SITE_A")
			elif raw_site.begins_with("Site B"):
				zone_text = tr("SITE_B")
			else:
				zone_text = raw_site.to_upper()
			break
	_set_text(_zone_label, zone_text)


func _rebuild_weapon_strip() -> void:
	if _weapon_strip == null or player == null:
		return
	var ws: Dictionary = GameSettings.weapons()
	var p_id := str(player.slots.get("primary", ""))
	var s_id := str(player.slots.get("secondary", ""))
	var cur_id := str(player.weapon.get("id", ""))
	var sig := "%s|%s|%s" % [p_id, s_id, cur_id]
	if sig == _strip_sig:
		return
	_strip_sig = sig
	for child in _weapon_strip.get_children():
		child.queue_free()
	var entries := [
		["1", str(ws.get(p_id, {}).get("name", "")), p_id == cur_id],
		["2", str(ws.get(s_id, {}).get("name", "")), s_id == cur_id],
	]
	for e in entries:
		var label := str(e[1])
		if label == "":
			continue
		var active: bool = bool(e[2])
		var sb := _stylebox(
			Color(229.0 / 255.0, 169.0 / 255.0, 60.0 / 255.0, 0.20) if active else Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.65),
			COL_GOLD if active else Color(1.0, 1.0, 1.0, 0.12), 1, 4, 10.0, 5.0)
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", sb)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_strip_panel_add(chip, str(e[0]), label, active)

func _strip_panel_add(chip: PanelContainer, key: String, label: String, active: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	var key_panel := _panel(Color(1.0, 1.0, 1.0, 0.14), Color.TRANSPARENT, 0, 2, 4.0, 1.0)
	key_panel.add_child(_label(key, 10, Color("#eef3f8") if active else COL_MUTED, _font_semibold))
	row.add_child(key_panel)
	row.add_child(_label(label, 11, Color.WHITE if active else COL_MUTED,
		_font_bold if active else _font_regular))
	_weapon_strip.add_child(chip)
