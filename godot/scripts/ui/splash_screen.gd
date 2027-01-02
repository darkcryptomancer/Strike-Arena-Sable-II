extends Control
## Première page du jeu (équivalent Godot de #splash-screen du web) :
## cover plein écran assombri, carte centrale (kicker, DUSKDROP, sous-titre,
## crédit créateur, bouton COMMENCER), et en bas à droite le copyright
## XYNTARO ARCADE + le numéro de version (GameVersion, fichier VERSION).
## Navigation : Entrée / A / clic sur COMMENCER → menu principal.

const COVER_PATH := "res://assets/images/cover.webp"
const NEXT_SCENE := "res://scenes/main_menu.tscn"
const COPYRIGHT := "BY XYNTARO ARCADE © 2026"
const COL_TEXT := Color("#f4f1e8")
const COL_ACCENT := Color("#ff8a2a")
const COL_ACCENT_LIGHT := Color("#ffb066")
const COL_MUTED := Color(0.85, 0.87, 0.90, 0.78)

var _start_button: Button
var _version_label: Label
var _copyright_label: Label
var _cover: TextureRect
var _starting := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	UserSettings.ensure_loaded()
	GameSettings.register_inputs()
	KeybindSettings.apply_all()
	UserSettings.apply_language()
	_build_background()
	_build_card()
	_build_footer()
	if _start_button != null:
		_start_button.grab_focus.call_deferred()


func _make_font(weight: int) -> SystemFont:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Segoe UI", "Segoe UI Symbol", "Segoe UI Emoji", "Noto Sans", "Arial", "sans-serif",
	])
	f.font_weight = weight
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	return f


func _label(text: String, fsize: int, col: Color, font: Font,
		align: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", fsize)
	lbl.add_theme_color_override("font_color", col)
	lbl.horizontal_alignment = align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lbl


func _build_background() -> void:
	_cover = TextureRect.new()
	_cover.name = "Cover"
	if ResourceLoader.exists(COVER_PATH):
		_cover.texture = load(COVER_PATH) as Texture2D
	_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile dégradé (clair en haut → sombre en bas), comme le linear-gradient web.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([
		Color(6.0 / 255.0, 10.0 / 255.0, 14.0 / 255.0, 0.06),
		Color(6.0 / 255.0, 10.0 / 255.0, 14.0 / 255.0, 0.36),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 8
	gtex.height = 256
	gtex.fill = GradientTexture2D.FILL_LINEAR
	gtex.fill_from = Vector2(0.0, 0.0)
	gtex.fill_to = Vector2(0.0, 1.0)
	var overlay := TextureRect.new()
	overlay.name = "GradientOverlay"
	overlay.texture = gtex
	overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	overlay.stretch_mode = TextureRect.STRETCH_SCALE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_card() -> void:
	var font_bold := _make_font(800)
	var font_black := _make_font(900)
	var font_semi := _make_font(600)

	var center := CenterContainer.new()
	center.name = "Center"
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Carte placée SOUS le logo/sous-titre du cover (dernier tiers de l'écran).
	center.anchor_top = 0.36

	var card := PanelContainer.new()
	card.name = "SplashCard"
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(10.0 / 255.0, 14.0 / 255.0, 19.0 / 255.0, 0.46)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 16.0
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 16
	sb.anti_aliasing = true
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(310.0, 0.0)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.name = "SplashBox"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	box.add_child(_label(tr("SPLASH_KICKER"), 9, COL_ACCENT_LIGHT, font_bold))
	var pitch := _label(tr("SPLASH_PITCH"), 10, Color("#f2e6d6"), font_semi)
	pitch.name = "Pitch"
	pitch.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pitch.custom_minimum_size = Vector2(270.0, 0.0)
	box.add_child(pitch)

	var creators := _label(COPYRIGHT, 9, COL_MUTED, font_semi)
	creators.name = "Creators"
	box.add_child(creators)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 8.0)
	box.add_child(gap)

	_start_button = Button.new()
	_start_button.name = "StartButton"
	_start_button.text = tr("SPLASH_START")
	_start_button.custom_minimum_size = Vector2(156.0, 34.0)
	_start_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_start_button.add_theme_font_override("font", font_bold)
	_start_button.add_theme_font_size_override("font_size", 13)
	_start_button.add_theme_color_override("font_color", COL_TEXT)
	_start_button.add_theme_color_override("font_hover_color", Color("#14161a"))
	_start_button.add_theme_color_override("font_pressed_color", Color("#14161a"))
	_start_button.add_theme_color_override("font_focus_color", Color("#14161a"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.10, 0.13, 0.92)
	normal.border_color = COL_ACCENT
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(4)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = COL_ACCENT
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#c99a5c")
	_start_button.add_theme_stylebox_override("normal", normal)
	_start_button.add_theme_stylebox_override("hover", hover)
	_start_button.add_theme_stylebox_override("pressed", pressed)
	_start_button.add_theme_stylebox_override("focus", hover)
	_start_button.pressed.connect(_on_start_pressed)
	box.add_child(_start_button)


func _build_footer() -> void:
	# Bas droite : copyright XYNTARO ARCADE + numéro de version (vX.Y.Z).
	var font_bold := _make_font(700)
	var font_semi := _make_font(600)
	var footer := VBoxContainer.new()
	footer.name = "Footer"
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override("separation", 2)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(footer)
	footer.anchor_left = 1.0
	footer.anchor_top = 1.0
	footer.anchor_right = 1.0
	footer.anchor_bottom = 1.0
	footer.offset_left = -380.0
	footer.offset_top = -86.0
	footer.offset_right = -24.0
	footer.offset_bottom = -18.0
	footer.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	footer.grow_vertical = Control.GROW_DIRECTION_BEGIN

	_copyright_label = _label("© XYNTARO ARCADE 2026", 15, COL_TEXT, font_bold, HORIZONTAL_ALIGNMENT_RIGHT)
	_copyright_label.name = "CopyrightLabel"
	_copyright_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	_copyright_label.add_theme_constant_override("outline_size", 4)
	footer.add_child(_copyright_label)

	_version_label = _label(GameVersion.label(), 13, COL_MUTED, font_semi, HORIZONTAL_ALIGNMENT_RIGHT)
	_version_label.name = "VersionLabel"
	_version_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.75))
	_version_label.add_theme_constant_override("outline_size", 3)
	footer.add_child(_version_label)


func _on_start_pressed() -> void:
	if _starting:
		return
	_starting = true
	if _start_button != null:
		_start_button.disabled = true
	# Écran de chargement noir & orange animé pendant la construction du lobby.
	ScreenFade.show_loading()
	await get_tree().process_frame
	await get_tree().process_frame
	ScreenFade.change_scene(NEXT_SCENE)
