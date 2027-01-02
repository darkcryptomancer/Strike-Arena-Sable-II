extends SceneTree
## Test headless du lobby (menu principal, style Warzone) :
##   godot --headless --path godot -s res://tests/smoke_menu.gd
## Vérifie la barre supérieure (marque, 9 onglets, crédits/joueur), l'onglet LOBBY
## (DAILY, quête, carte en rotation, loadout, opérations), la carte ENTRAÎNEMENT
## (vignette + focus + A → page de chargement), les vignettes des 4 cartes, les
## cartes d'équipe, les sous-menus PROFIL (profils isolés) et RÉGLAGES
## (SettingsPanel réutilisé), puis le lancement de l'entraînement.

const BASE := "user://test_smoke_lobby_profiles"
var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)


func _silence_audio(n: Node) -> void:
	if n is AudioStreamPlayer:
		(n as AudioStreamPlayer).stop()
		(n as AudioStreamPlayer).stream = null
	elif n is AudioStreamPlayer3D:
		(n as AudioStreamPlayer3D).stop()
		(n as AudioStreamPlayer3D).stream = null
	for ch in n.get_children():
		_silence_audio(ch)


func _send_button(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _press_button(button: int) -> void:
	_send_button(button, true)
	await process_frame
	_send_button(button, false)
	for i in range(2):
		await process_frame


func _send_axis(axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _press_trigger(axis: int, value: float = 1.0) -> void:
	_send_axis(axis, value)
	for i in range(2):
		await process_frame
	_send_axis(axis, 0.0)
	for i in range(2):
		await process_frame


func _remove_tree(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir := DirAccess.open(abs_path)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if fname != "." and fname != "..":
				var child := path.path_join(fname)
				if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(child)):
					_remove_tree(child)
				else:
					DirAccess.remove_absolute(ProjectSettings.globalize_path(child))
			fname = dir.get_next()
		dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)


func _run() -> void:
	# Profils isolés pour le test (aucune écriture dans les profils réels).
	_remove_tree(BASE)
	ProfileStore.configure(BASE.path_join("profiles.json"), BASE.path_join("profiles"), BASE.path_join("profile.json"))
	ProfileStore.load_profiles()
	TranslationServer.set_locale("en")

	GameSettings.register_inputs()
	var menu: Control = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	for i in range(3):
		await process_frame

	# 1) Barre supérieure et onglet LOBBY
	var nav_ok: bool = menu._nav_buttons.size() == 9 and menu._nav_buttons.has("play")
	nav_ok = nav_ok and menu._nav_buttons.has("settings") and menu._nav_buttons.has("profile")
	for id in ["loadout", "operators", "customize", "pass", "challenges", "shop"]:
		if not menu._nav_buttons.has(id):
			nav_ok = false
	_check(nav_ok, "barre supérieure : 9 onglets attendus")
	_check(menu._play_root.visible and not menu._sub_root.visible and not menu._settings_host.visible,
		"onglet LOBBY non visible au démarrage")
	_check(menu._player_name_label.text != "" and menu._player_name_label.text == ProfileStore.active_name().to_upper(),
		"pseudo joueur non affiché (%s)" % menu._player_name_label.text)
	_check(menu._credits_label.text == "%d" % int(ProfileStore.get_value("credits", 0)),
		"portefeuille incohérent : %s" % menu._credits_label.text)
	_check(menu._level_label.text == (str(TranslationServer.translate("LOBBY_LVL")) % int(ProfileStore.get_value("level", 1))),
		"niveau joueur incohérent : %s" % menu._level_label.text)
	_check(menu._daily_list.get_child_count() == 3, "DAILY : 3 lignes attendues (%d)" % menu._daily_list.get_child_count())
	# Lobby façon web : modes + niveau, loadout actif 2×2, opérateur 3D
	_check(menu._mode_buttons.size() == 5 and menu._mode_desc_label != null and menu._mode_desc_label.text != ""
		and menu._level_buttons.size() == 3,
		"lobby : cartes OPÉRATIONS (modes/description/niveau) incomplètes")
	menu._on_mode_pressed("duo")
	_check(menu._selected_mode == "duo" and menu._mode_desc_label.text == str(TranslationServer.translate("LOBBY_MODE_DUO_DESC")),
		"lobby : changement de mode non répercuté")
	menu._on_mode_pressed("br")
	_check(menu._loadout_chip_labels.has("LOBBY_EQUIPMENT") and menu._loadout_chip_labels.has("LOBBY_PERK")
		and (menu._loadout_chip_labels["LOBBY_EQUIPMENT"] as Label).text != ""
		and (menu._loadout_chip_labels["LOBBY_PRIMARY"] as Label).text != "",
		"lobby : loadout actif 2×2 (équipement/perk/arme) incomplet")
	_check(menu._lobby_op_pivot != null and menu._play_root.get_node_or_null("Outer") == null,
		"lobby : aperçu 3D de l'opérateur absent")
	_check(menu._rotation_map_label.text == str(TranslationServer.translate("MAP_SABLE")),
		"bandeau de rotation : carte initiale incorrecte (%s)" % menu._rotation_map_label.text)
	_check(menu._map_card_name.text == str(TranslationServer.translate("MAP_SABLE"))
		and menu._map_card_desc.text != "",
		"carte de rotation (nom/description) incorrecte")
	var rot_txt: String = str(menu._rotation_count_label.text)
	var rot_ok: bool = rot_txt.length() == 5 and rot_txt.substr(2, 1) == ":"
	_check(rot_ok, "compte à rebours de rotation incorrect : '%s'" % rot_txt)

	# 2) Carte ENTRAÎNEMENT (vignette) + focus initial + vignettes des 4 cartes
	var training := menu._training_button as Button
	var thumb: TextureRect = null
	if training != null:
		thumb = training.get_node_or_null("Thumb") as TextureRect
	_check(training != null and thumb != null and thumb.texture != null
		and thumb.texture.resource_path.ends_with("assets/images/duskdrop_training_ground_background.webp"),
		"carte entraînement : vignette (fond dédié) absente")
	_check(root.gui_get_focus_owner() == training, "focus initial absent de la carte ENTRAÎNEMENT")
	var focus_sb := training.get_theme_stylebox("focus") as StyleBoxFlat
	_check(focus_sb != null and focus_sb.border_width_left >= 3 and focus_sb.shadow_size > 0
		and focus_sb.expand_margin_left > 0.0,
		"focus manette peu visible : contour 3 px + halo attendu sur la carte ENTRAÎNEMENT")
	_check(menu._map_thumb_buttons.size() == 4, "4 vignettes de cartes attendues (%d)" % menu._map_thumb_buttons.size())
	var thumbs_ok := true
	for mid in ["sable", "alpes", "metropole", "atoll"]:
		var tb := menu._map_thumb_buttons.get(mid) as Button
		if tb == null:
			thumbs_ok = false
			continue
		var tr_tex: TextureRect = null
		if tb.get_child_count() > 0:
			tr_tex = tb.get_child(0) as TextureRect
		if tr_tex == null or tr_tex.texture == null:
			thumbs_ok = false
	_check(thumbs_ok, "vignettes des 4 cartes : textures manquantes")
	# Sélection d'une vignette de carte (aperçu, non jouable)
	(menu._map_thumb_buttons["alpes"] as Button).pressed.emit()
	await process_frame
	_check(menu._maps_selected == "alpes" and menu._map_card_name.text == str(TranslationServer.translate("MAP_ALPS")),
		"sélection de la vignette Alpes non répercutée sur la carte de rotation")
	_check(menu._rotation_map_label.text == str(TranslationServer.translate("MAP_ALPS")),
		"bandeau de rotation non mis à jour après sélection")
	(menu._map_thumb_buttons["sable"] as Button).pressed.emit()
	await process_frame
	# Cartes d'équipe : SOLOS/DUOS actives, TRIOS/QUADS verrouillées
	_check(menu._team_buttons.size() == 4
		and not (menu._team_buttons["br"] as Button).disabled
		and not (menu._team_buttons["duo"] as Button).disabled
		and (menu._team_buttons["trios"] as Button).disabled
		and (menu._team_buttons["quads"] as Button).disabled,
		"cartes d'équipe (SOLOS/DUOS actives, TRIOS/QUADS verrouillées) incorrectes")

	# 2b) Focus souris : un clic souris ne laisse pas le focus « collé » ; la manette le reprend
	_check(root.gui_get_focus_owner() == training, "focus initial perdu avant test souris")
	var mclick := InputEventMouseButton.new()
	mclick.button_index = MOUSE_BUTTON_LEFT
	mclick.pressed = true
	mclick.position = Vector2(40.0, 300.0)
	menu._input(mclick)
	for i in range(2):
		await process_frame
	_check(menu._mouse_mode and not menu._pending_mouse_release
		and root.gui_get_focus_owner() == training,
		"mode souris : le focus ne doit pas être libéré pendant l'appui (clic en cours)")
	var mrelease := InputEventMouseButton.new()
	mrelease.button_index = MOUSE_BUTTON_LEFT
	mrelease.pressed = false
	mrelease.position = Vector2(40.0, 300.0)
	menu._input(mrelease)
	for i in range(2):
		await process_frame
	_check(menu._mouse_mode and root.gui_get_focus_owner() == null,
		"mode souris : le focus devrait être libéré après le relâchement du clic (focus=%s)" % str(root.gui_get_focus_owner()))
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	_check(not menu._mouse_mode and root.gui_get_focus_owner() != null,
		"retour manette après souris : focus non repris")
	var focus_after_pad := root.gui_get_focus_owner()
	_check(focus_after_pad == training or focus_after_pad == menu._nav_buttons["play"],
		"retour manette : focus attendu sur l'onglet LOBBY ou la carte ENTRAÎNEMENT (%s)" % str(focus_after_pad))
	# Un clic sur un onglet en mode souris change l'onglet sans laisser de focus collé
	mclick = InputEventMouseButton.new()
	mclick.button_index = MOUSE_BUTTON_LEFT
	mclick.pressed = true
	mclick.position = Vector2(40.0, 300.0)
	menu._input(mclick)
	(menu._nav_buttons["shop"] as Button).pressed.emit()
	mrelease = InputEventMouseButton.new()
	mrelease.button_index = MOUSE_BUTTON_LEFT
	mrelease.pressed = false
	mrelease.position = Vector2(40.0, 300.0)
	menu._input(mrelease)
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "shop" and menu._sub_root.visible
		and menu._mouse_mode and root.gui_get_focus_owner() == null,
		"clic souris sur BOUTIQUE : onglet/focus incorrects (focus=%s)" % str(root.gui_get_focus_owner()))
	(menu._nav_buttons["play"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible,
		"retour LOBBY après test souris incorrect")
	menu._enter_pad_mode()
	for i in range(2):
		await process_frame

	# 2c) Changement d'onglet à la manette avec LT / RT (les flèches déplacent
	# seulement le focus sur la barre, A ouvre l'onglet focalisé).
	var play_nav := menu._nav_buttons["play"] as Button
	play_nav.grab_focus()
	await process_frame
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var rt_next_ok: bool = menu._active_tab == "loadout" and menu._sub_root.visible
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var rt_next2_ok: bool = menu._active_tab == "operators"
	# LT à valeur analogique partielle (0.35) : doit fonctionner aussi (seuil bas)
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT, 0.35)
	var lt_prev_ok: bool = menu._active_tab == "loadout"
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT, 0.35)
	var lt_back_ok: bool = menu._active_tab == "play" and menu._play_root.visible
	# Retour arrière B (Xbox) depuis un sous-menu → lobby
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var sub_for_b: bool = menu._active_tab == "loadout" and menu._sub_root.visible
	await _press_button(JOY_BUTTON_B)
	var b_back_ok: bool = sub_for_b and menu._active_tab == "play" and menu._play_root.visible
	_check(b_back_ok, "bouton B (retour) depuis un sous-menu ne revient pas au lobby")
	# Flèche droite sur la barre : déplace le focus (PLAY→ARMES) sans changer d'onglet
	play_nav.grab_focus()
	await process_frame
	await _press_button(JOY_BUTTON_DPAD_RIGHT)
	var nav_lr_ok: bool = menu._active_tab == "play" \
		and root.gui_get_focus_owner() == menu._nav_buttons["loadout"]
	_check(rt_next_ok and rt_next2_ok and lt_prev_ok and lt_back_ok,
		"changement d'onglet manette LT/RT incorrect (RT→%s, RT→%s, LT→%s, LT→%s)" % [
			"loadout" if rt_next_ok else "?", "operators" if rt_next2_ok else "?",
			"loadout" if lt_prev_ok else "?", "play" if lt_back_ok else "?"])
	_check(nav_lr_ok, "gauche/droite sur la barre d'onglets ne doit déplacer que le focus (sans changer d'onglet)")

	# Badge manette : indique l'état et le nom de la manette connectée
	_check(menu._gamepad_badge_text([]) == "🎮 " + str(TranslationServer.translate("LOBBY_GP_NONE")),
		"badge manette : texte sans manette incorrect")
	var one_pad: String = str(menu._gamepad_badge_text(["Xbox Wireless Controller"]))
	_check(one_pad == "🎮 " + (str(TranslationServer.translate("LOBBY_GP_CONNECTED")) % "Xbox Wireless Controller"),
		"badge manette : nom de la manette connectée non affiché (%s)" % one_pad)
	_check(menu._gamepad_badge_text(["Pad A", "Pad B"]).contains("(+1)"),
		"badge manette : compteur de manettes multiples absent")

	# 2d) RT parcourt les onglets principaux et atteint RÉGLAGES : depuis LOBBY,
	# RT×7 → PROFIL, RT×8 → RÉGLAGES (panneau ouvert sur CONTRÔLES).
	for i in range(7):
		await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var cycle_profile_ok: bool = menu._active_tab == "profile" and menu._sub_root.visible
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var opened_settings_ok: bool = menu._active_tab == "settings" \
		and menu._settings_host.visible and menu._settings_panel._active_section == "controls"
	_check(cycle_profile_ok, "RT×7 depuis LOBBY : PROFIL attendu")
	_check(opened_settings_ok, "RT×8 depuis LOBBY : RÉGLAGES attendu (panneau ouvert)")
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT)
	var in_settings_lt_ok: bool = menu._active_tab == "settings" and menu._settings_host.visible \
		and menu._settings_panel._active_section == "keybinds"
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var in_settings_rt_ok: bool = menu._active_tab == "settings" and menu._settings_host.visible \
		and menu._settings_panel._active_section == "controls"
	_check(in_settings_lt_ok, "dans RÉGLAGES : LT doit rester dans Paramètres (CONTRÔLES → TOUCHES)")
	_check(in_settings_rt_ok, "dans RÉGLAGES : RT doit rester dans Paramètres (TOUCHES → CONTRÔLES)")
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible and not menu._settings_host.visible,
		"B depuis RÉGLAGES ne revient pas au LOBBY")
	# Après B, LT/RT ne rouvrent plus RÉGLAGES : LT → PROFIL (bouclage arrière
	# saute RÉGLAGES), puis B referme PROFIL → LOBBY et RT → ARMES.
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT)
	var after_b_lt_ok: bool = menu._active_tab == "profile" and not menu._settings_host.visible
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	var after_b_rt_ok: bool = menu._active_tab == "loadout" and not menu._settings_host.visible
	_check(after_b_lt_ok and after_b_rt_ok,
		"après B : LT → PROFIL et RT → ARMES attendus sans rouvrir RÉGLAGES")
	# Retour LOBBY pour la suite
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(menu._active_tab == "play", "retour LOBBY après test LT/RT")

	# 3) Onglet RÉGLAGES : SettingsPanel réutilisé, Échap/RETOUR revient au lobby
	(menu._nav_buttons["settings"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "settings" and menu._settings_host.visible
		and not menu._play_root.visible and menu._settings_panel.visible,
		"onglet RÉGLAGES : SettingsPanel non affiché")
	_check(root.gui_get_focus_owner() != null, "onglet RÉGLAGES : aucun focus dans SettingsPanel")
	# LT / RT dans les Paramètres : changent les onglets INTERNES du panneau
	# (CONTRÔLES → AFFICHAGE → ... → TOUCHES) sans quitter l'onglet RÉGLAGES du lobby.
	var section0: String = str(menu._settings_panel._active_section)
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT)
	_check(menu._active_tab == "settings" and menu._settings_host.visible
		and str(menu._settings_panel._active_section) != section0
		and menu._settings_panel._active_section == "display",
		"RT dans les Paramètres ne passe pas à l'onglet AFFICHAGE (section=%s)" % str(menu._settings_panel._active_section))
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT)
	_check(menu._settings_panel._active_section == "controls",
		"LT dans les Paramètres ne revient pas à CONTRÔLES")
	await _press_trigger(JOY_AXIS_TRIGGER_LEFT, 0.35)
	_check(menu._settings_panel._active_section == "keybinds" and menu._active_tab == "settings",
		"LT (analogique 0.35) dans les Paramètres ne boucle pas vers TOUCHES")
	await _press_trigger(JOY_AXIS_TRIGGER_RIGHT, 0.35)
	_check(menu._settings_panel._active_section == "controls" and menu._settings_host.visible,
		"RT dans les Paramètres ne revient pas à CONTRÔLES par bouclage")
	# Retour arrière B (Xbox) ferme les Paramètres → lobby
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible and not menu._settings_host.visible,
		"bouton B : retour des RÉGLAGES vers le lobby incorrect")
	_check(root.gui_get_focus_owner() == menu._nav_buttons["settings"],
		"focus non rendu à l'onglet RÉGLAGES après fermeture")
	# Réouverture puis fermeture par le bouton RETOUR du panneau
	(menu._nav_buttons["settings"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	menu._settings_panel._back_button.pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible and not menu._settings_host.visible,
		"retour des RÉGLAGES vers le lobby incorrect (bouton RETOUR)")

	# 4) Onglet PROFIL : liste, sélection, création (stockage de test isolé)
	(menu._nav_buttons["profile"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "profile" and menu._sub_root.visible, "onglet PROFIL non affiché")
	var new_btn := menu._sub_content.get_node_or_null("NewProfileButton") as Button
	_check(new_btn != null, "bouton NOUVEAU PROFIL absent")
	var before_count := ProfileStore.count()
	if new_btn != null:
		new_btn.pressed.emit()
		for i in range(2):
			await process_frame
	_check(ProfileStore.count() == before_count + 1, "création de profil depuis le lobby échouée")
	_check(menu._player_name_label.text == ProfileStore.active_name().to_upper(),
		"pseudo du joueur non mis à jour après création/sélection de profil")
	menu._on_sub_back()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible, "retour du PROFIL vers le lobby incorrect")

	# 4b) Chip Profil cliquable : ouvre le menu (profils + QUIT GAME), B referme
	menu._profile_button.pressed.emit()
	for i in range(2):
		await process_frame
	var chip_ok: bool = menu._profile_menu_open and menu._profile_menu_layer.visible \
		and menu._profile_menu_buttons.size() >= 2 \
		and menu._quit_game_button != null and not menu._quit_game_button.disabled \
		and menu._quit_game_button.text == str(TranslationServer.translate("LOBBY_PROFILE_QUIT"))
	_check(chip_ok, "chip Profil : menu (profils + QUIT GAME) non ouvert")
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	_check(not menu._profile_menu_open and not menu._profile_menu_layer.visible,
		"menu Profil : B ne referme pas le menu")

	# 4c) Onglet ARMES : pages séparées loadout / sélecteur / fiche arme (3D + stats + description)
	(menu._nav_buttons["loadout"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "loadout" and menu._sub_root.visible
		and menu._loadout_slot_buttons.size() == 5 and menu._loadout_card_buttons.size() == 6,
		"onglet ARMES : 5 loadouts et 6 emplacements attendus")
	_check(menu._sub_back.text != "", "bouton RETOUR vide dans l'onglet ARMES")
	# Navigation manette : barre → loadout actif → carte principale → A ouvre la fiche arme, B revient
	(menu._nav_buttons["loadout"] as Button).grab_focus()
	await process_frame
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	var loadout_down_ok: bool = root.gui_get_focus_owner() == menu._loadout_slot_buttons[0]
	await _press_button(JOY_BUTTON_DPAD_RIGHT)
	var loadout_right_ok: bool = root.gui_get_focus_owner() == menu._loadout_card_buttons.get("primary")
	await _press_button(JOY_BUTTON_A)
	for i in range(2):
		await process_frame
	var weapon_page_ok: bool = menu._loadout_view_weapon == "ak47" \
		and menu._loadout_view_back_btn != null \
		and root.gui_get_focus_owner() == menu._loadout_view_back_btn \
		and menu._preview_viewport != null and menu._preview_root != null \
		and menu._preview_camera != null
	_check(loadout_down_ok and loadout_right_ok and weapon_page_ok,
		"navigation manette ARMES : barre→loadout→carte→fiche arme 3D incorrecte (down=%s right=%s weapon=%s)" % [str(loadout_down_ok), str(loadout_right_ok), str(weapon_page_ok)])
	_check(menu._loadout_card_buttons.is_empty(), "fiche arme : les cartes du loadout ne doivent pas rester affichées")
	# Fiche arme manette : Bas → onglet COMPOSANTS, Droite → CAMOS, A bascule, Haut → CHANGER D'ARME
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	var tab_down_ok: bool = root.gui_get_focus_owner() == menu._loadout_view_tab_buttons.get("attachments")
	await _press_button(JOY_BUTTON_DPAD_RIGHT)
	await _press_button(JOY_BUTTON_A)
	for i in range(2):
		await process_frame
	var tab_camos_ok: bool = menu._loadout_view_tab == "camos" and root.gui_get_focus_owner() == menu._loadout_view_tab_buttons.get("camos")
	await _press_button(JOY_BUTTON_DPAD_UP)
	var tab_up_ok: bool = root.gui_get_focus_owner() == menu._loadout_view_change_btn
	_check(tab_down_ok and tab_camos_ok and tab_up_ok,
		"navigation manette fiche arme : actions→onglets→CAMOS→Haut incorrecte (down=%s tab=%s up=%s)" % [str(tab_down_ok), str(tab_camos_ok), str(tab_up_ok)])
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	_check(menu._loadout_view_weapon == "" and menu._loadout_card_buttons.size() == 6 and menu._active_tab == "loadout",
		"B : retour de la fiche arme vers la page loadout incorrect")
	# Manette : Haut depuis la carte → CHANGER, Droite → CHANGER secondaire, A → sélecteur, B → retour
	await _press_button(JOY_BUTTON_DPAD_UP)
	var change_up_ok: bool = root.gui_get_focus_owner() == menu._loadout_card_change_buttons.get("primary")
	await _press_button(JOY_BUTTON_DPAD_RIGHT)
	var change_right_ok: bool = root.gui_get_focus_owner() == menu._loadout_card_change_buttons.get("secondary")
	await _press_button(JOY_BUTTON_A)
	for i in range(2):
		await process_frame
	var change_picker_ok: bool = menu._loadout_edit_slot == "secondary" and not menu._loadout_option_buttons.is_empty()
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	var change_back_ok: bool = menu._loadout_edit_slot == "" and menu._loadout_card_buttons.size() == 6 \
		and root.gui_get_focus_owner() == menu._loadout_card_buttons.get("secondary")
	_check(change_up_ok and change_right_ok and change_picker_ok and change_back_ok,
		"manette CHANGER : Haut/Droite/A/B incorrect (up=%s right=%s picker=%s back=%s)" % [str(change_up_ok), str(change_right_ok), str(change_picker_ok), str(change_back_ok)])
	# Fiche AK-47 puis CHANGER D'ARME → sélecteur (page dédiée, sans cartes)
	(menu._loadout_card_buttons["primary"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._loadout_view_weapon == "ak47" and menu._loadout_edit_slot == ""
		and menu._loadout_card_buttons.is_empty() and menu._preview_viewport != null,
		"fiche arme AK-47 non isolée sur sa page")
	menu._loadout_view_change_btn.pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._loadout_edit_slot == "primary" and menu._loadout_view_weapon == ""
		and menu._loadout_card_buttons.is_empty() and not menu._loadout_option_buttons.is_empty(),
		"sélecteur d'arme : page dédiée attendue sans cartes loadout")
	# Sélecteur manette : focus initial sur l'arme équipée, Bas saute les verrous, Haut → FERMER
	_check(root.gui_get_focus_owner() == menu._loadout_option_buttons.get("ak47"),
		"sélecteur manette : focus initial attendu sur l'arme actuellement équipée")
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	var pdown := root.gui_get_focus_owner()
	var picker_down_ok: bool = pdown != null and pdown != menu._loadout_option_buttons.get("ak47") and pdown != menu._loadout_picker_close_btn
	await _press_button(JOY_BUTTON_DPAD_UP)
	await _press_button(JOY_BUTTON_DPAD_UP)
	var picker_close_ok: bool = root.gui_get_focus_owner() == menu._loadout_picker_close_btn
	_check(picker_down_ok and picker_close_ok, "sélecteur manette : navigation Bas/Haut/FERMER incorrecte")
	_check(menu._loadout_option_buttons.has("ar_m4a1")
		and (menu._loadout_option_buttons["ar_m4a1"] as Button).disabled,
		"arme verrouillée (M4A1, niveau 2) devrait être désactivée au niveau 1")
	ProfileStore.set_value("level", 5)
	menu._build_sub_tab("loadout")
	for i in range(2):
		await process_frame
	var m4_opt := menu._loadout_option_buttons.get("ar_m4a1") as Button
	_check(m4_opt != null and not m4_opt.disabled, "M4A1 devrait être débloquée au niveau 5")
	if m4_opt != null:
		m4_opt.pressed.emit()
	for i in range(2):
		await process_frame
	_check(ProfileStore.loadout_weapon(ProfileStore.get_loadout(0), "primary") == "ar_m4a1"
		and menu._loadout_edit_slot == ""
		and menu._loadout_view_weapon == "ar_m4a1"
		and menu._preview_root != null
		and (menu._loadout_chip_labels["LOBBY_PRIMARY"] as Label).text == "M4A1",
		"sélection d'arme principale non appliquée/sauvegardée ou fiche/lobby non rafraîchi")
	menu._loadout_view_back_btn.pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._loadout_card_buttons.size() == 6 and menu._loadout_view_weapon == "",
		"RETOUR de la fiche arme vers la page loadout incorrect")
	(menu._loadout_card_buttons["plates"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._loadout_card_buttons.is_empty(), "sélecteur plaques : cartes loadout encore affichées")
	var p3_opt := menu._loadout_option_buttons.get("3") as Button
	if p3_opt != null:
		p3_opt.pressed.emit()
	for i in range(2):
		await process_frame
	_check(int(ProfileStore.get_loadout(0).get("plates", -1)) == 3 and menu._loadout_card_buttons.size() == 6,
		"plaques non enregistrées depuis l'onglet ARMES")
	(menu._loadout_card_buttons["lethal"] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	var lethal_page_ok: bool = menu._loadout_edit_slot == "lethal" and menu._loadout_card_buttons.is_empty()
	await _press_button(JOY_BUTTON_B)
	for i in range(2):
		await process_frame
	_check(lethal_page_ok and menu._loadout_edit_slot == "" and menu._loadout_card_buttons.size() == 6 and menu._active_tab == "loadout",
		"B : le sélecteur doit revenir à la page loadout avant de quitter l'onglet ARMES")
	(menu._loadout_slot_buttons[1] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	_check(ProfileStore.active_loadout_index() == 1 and ProfileStore.get_loadout(1).get("primary") == null,
		"sélection du loadout 2 non persistée")
	(menu._loadout_slot_buttons[0] as Button).pressed.emit()
	for i in range(2):
		await process_frame
	ProfileStore.set_value("level", 1)
	menu._sub_back.pressed.emit()
	for i in range(2):
		await process_frame
	_check(menu._active_tab == "play" and menu._play_root.visible
		and (menu._loadout_chip_labels["LOBBY_PRIMARY"] as Label).text == "M4A1",
		"retour ARMES → LOBBY : loadout actif du profil non reflété")

	# 5) Retour à l'onglet LOBBY (navigation croix) puis A sur la carte ENTRAÎNEMENT
	var keep_name: String = str(menu._player_name_label.text)
	(menu._nav_buttons["play"] as Button).grab_focus()
	await _press_button(JOY_BUTTON_DPAD_DOWN)
	var focus_down := root.gui_get_focus_owner()
	_check(focus_down == training, "croix bas depuis l'onglet LOBBY : carte ENTRAÎNEMENT attendue")
	training.grab_focus()
	await process_frame
	_send_button(JOY_BUTTON_A, true)
	for i in range(2):
		await process_frame
	_send_button(JOY_BUTTON_A, false)
	# Fondu sortant (~0.22 s) avant chargement.tscn : attendre la page de chargement.
	var reached_loading := false
	var t_load := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_load < 5000:
		await process_frame
		var cs_load := current_scene
		if cs_load != null and cs_load.name == "LoadingScreen":
			reached_loading = true
			break
	_check(reached_loading, "A sur la carte ENTRAÎNEMENT : page de chargement attendue (scène=%s)" % (
		str(current_scene.name) if current_scene != null else "null"))

	# Laisse la page de chargement terminer (Arena) pour libérer proprement.
	var saw_arena := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000:
		await process_frame
		var cs := current_scene
		if cs != null and cs.name == "Arena":
			saw_arena = true
			break
	_check(saw_arena, "la page de chargement n'a pas abouti à l'arène")

	print("[SMOKE MENU] lobby: onglets=%s joueur=%s daily=%d vignettes=%s entrainement=%s focus=%s reglages=%s profil=%s A→chargement=%s→arène=%s" % [
		str(nav_ok), keep_name, 3, str(thumbs_ok), "ok", "ok", "ok",
		str(ProfileStore.count() == before_count + 1), str(reached_loading), str(saw_arena)])

	# Nettoyage
	var arena := current_scene
	if arena != null and arena.name == "Arena":
		_silence_audio(arena)
		arena.queue_free()
		current_scene = null
		for i in range(3):
			await process_frame
	for child in root.get_children():
		child.queue_free()
	await process_frame
	await process_frame
	await create_timer(0.3).timeout
	_remove_tree(BASE)
	ProfileStore.configure()
	if _fails.is_empty():
		print("[SMOKE MENU] OK")
		quit(0)
	else:
		for f in _fails:
			printerr("[SMOKE MENU] ÉCHEC : ", f)
		quit(1)
