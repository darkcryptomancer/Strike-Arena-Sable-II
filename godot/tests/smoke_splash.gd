extends SceneTree
## Test headless de la première page (splash) et du système de version :
##   godot --headless --path godot -s res://tests/smoke_splash.gd
## Vérifie le cover, le copyright XYNTARO ARCADE et la version en bas à droite,
## la cohérence VERSION / project.godot, le focus du bouton et la transition
## manette (A) vers le menu principal.

var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)


func _send_button(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _run() -> void:
	GameSettings.register_inputs()
	var version := GameVersion.read_version()
	_check(version.split("-")[0].split(".").size() == 3, "VERSION devrait être SemVer (major.minor.patch) : '%s'" % version)
	_check(GameVersion.label() == "v" + version, "GameVersion.label() incohérent : %s" % GameVersion.label())
	_check(GameVersion.parse_components(version).size() == 3, "parse_components invalide")
	_check(str(ProjectSettings.get_setting("application/config/version", "")) == version,
		"project.godot config/version != VERSION (%s vs %s)" % [
			str(ProjectSettings.get_setting("application/config/version", "")), version])

	var splash: Control = (load("res://scenes/splash.tscn") as PackedScene).instantiate()
	root.add_child(splash)
	current_scene = splash
	for i in range(3):
		await process_frame

	_check(splash.name == "SplashScreen", "scène splash inattendue : %s" % splash.name)
	var cover := splash._cover as TextureRect
	_check(cover != null and cover.texture != null
		and cover.texture.resource_path.ends_with("assets/images/cover.webp"),
		"cover webp absent du splash")
	var copyright_lbl := splash._copyright_label as Label
	var version_lbl := splash._version_label as Label
	_check(copyright_lbl != null and copyright_lbl.text == "© XYNTARO ARCADE 2026",
		"copyright © XYNTARO ARCADE 2026 absent/incorrect (bas droite)")
	_check(version_lbl != null and version_lbl.text == "v" + version,
		"numéro de version absent/incorrect en bas droite : '%s'" % (version_lbl.text if version_lbl != null else "null"))
	var footer := splash.get_node_or_null("Footer") as Control
	_check(footer != null and footer.anchor_left == 1.0 and footer.anchor_top == 1.0
		and footer.anchor_right == 1.0 and footer.anchor_bottom == 1.0
		and footer.offset_right <= 0.0 and footer.offset_bottom <= 0.0,
		"copyright/version pas ancrés en bas à droite")
	var start_btn := splash._start_button as Button
	_check(start_btn != null and start_btn.text == TranslationServer.translate("SPLASH_START"),
		"bouton COMMENCER/START du splash incorrect")
	_check(root.gui_get_focus_owner() == start_btn, "focus initial absent du bouton du splash")
	_check(splash.get_node_or_null("Center/SplashCard/SplashBox/Title") == null,
		"le titre DUSKDROP ne doit plus être dans la carte du splash (déjà dans le cover)")

	var report_cover := cover != null and cover.texture != null
	var report_copyright := copyright_lbl != null and copyright_lbl.text.contains("XYNTARO ARCADE")
	var report_version := version_lbl.text if version_lbl != null else "?"
	var report_footer := footer != null
	var report_focus := root.gui_get_focus_owner() == start_btn
	# A manette → passage au menu principal (lobby)
	_send_button(JOY_BUTTON_A, true)
	for i in range(2):
		await process_frame
	_send_button(JOY_BUTTON_A, false)
	# Fondu sortant (~0.22 s) avant le changement de scène : attendre l'apparition du menu.
	var reached_menu := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		await process_frame
		var cs := current_scene
		if cs != null and cs.name == "MainMenu":
			reached_menu = true
			break
	var now_scene := current_scene
	_check(reached_menu, "le splash n'a pas basculé vers MainMenu après A (scène=%s)" % (str(now_scene.name) if now_scene != null else "null"))
	_check(root.get_node_or_null("ScreenFade") != null, "autoload ScreenFade absent")
	for i in range(3):
		await process_frame

	print("[SMOKE SPLASH] cover=%s copyright=%s version=%s bas-droite=%s focus=%s A→menu=%s" % [
		str(report_cover), str(report_copyright), report_version, str(report_footer),
		str(report_focus), str(reached_menu)])

	# Libère le flux musique du menu avant la sortie
	for child in root.get_children():
		var player := child.get_node_or_null("MenuMusic") as AudioStreamPlayer
		if player != null:
			player.stop()
			player.stream = null
		child.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.25).timeout
	if _fails.is_empty():
		print("[SMOKE SPLASH] OK")
		quit(0)
	else:
		for f in _fails:
			printerr("[SMOKE SPLASH] ÉCHEC : ", f)
		quit(1)
