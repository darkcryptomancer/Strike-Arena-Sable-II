extends SceneTree
## Test headless des données JSON (checks C2/C3/C4 de TODO-PLAN.md) :
##   godot --headless --path godot -s res://tests/test_data.gd
## Vérifie la lecture de audio.json / weapons.json / gameplay.json par GameData,
## les types, l'unicité des identifiants et la cohérence croisée armes/audio.

const AUDIO_FILE := "res://data/audio.json"
const WEAPONS_FILE := "res://data/weapons.json"
const GAMEPLAY_FILE := "res://data/gameplay.json"
const EXPECTED_WEAPONS := 31

var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)


func _find_duplicate_audio_ids(text: String) -> Array[String]:
	var re := RegEx.new()
	re.compile("^    \"([a-z0-9_]+)\": \\{ \"path\"")
	var seen := {}
	var dups: Array[String] = []
	for line in text.split("\n"):
		var m := re.search(line)
		if m == null:
			continue
		var key := m.get_string(1)
		if seen.has(key):
			dups.append(key)
		seen[key] = true
	return dups


func _run() -> void:
	GameData.reset_cache()

	# 1) Les trois fichiers existent, sont du JSON valide et versionné.
	for fname in ["audio.json", "weapons.json", "gameplay.json", "maps.json"]:
		var raw: Variant = GameData.read_json(fname)
		_check(raw is Dictionary, "%s illisible ou JSON invalide" % fname)
		if raw is Dictionary:
			_check(int((raw as Dictionary).get("schema", 0)) == 1, "%s : schema != 1" % fname)

	# 2) Doublons d'identifiants audio dans le texte source (JSON.parse écrase sinon).
	var audio_text := FileAccess.get_file_as_string(AUDIO_FILE)
	_check(audio_text != "", "audio.json introuvable sous res://data")
	for dup in _find_duplicate_audio_ids(audio_text):
		_fails.append("audio.json : identifiant en double '%s'" % dup)

	# 3) Registre audio chargé par GameData.
	var entries: Dictionary = GameData.audio_entries()
	_check(entries.size() >= 160, "audio.json : registre trop petit (%d entrées)" % entries.size())
	for id in entries:
		var e: Dictionary = entries[id]
		var path := str(e.get("path", ""))
		_check(path.begins_with("res://"), "audio '%s' : chemin invalide" % str(id))
		_check(path.ends_with(".ogg"), "audio '%s' : pas un .ogg (%s)" % [str(id), path])
		_check(str(e.get("bus", "")) in GameData.REQUIRED_BUSES,
			"audio '%s' : bus inconnu '%s'" % [str(id), str(e.get("bus", ""))])
		_check(str(e.get("category", "")) != "", "audio '%s' : catégorie vide" % str(id))

	# 4) Armes : lecture, unicité, types et valeurs de référence.
	var ws: Dictionary = GameSettings.weapons()
	var ids: Array[String] = GameSettings.weapon_ids()
	_check(ws.size() == EXPECTED_WEAPONS, "weapons : %d armes au lieu de %d" % [ws.size(), EXPECTED_WEAPONS])
	_check(ids.size() == ws.size(), "weapons : weapon_ids (%d) != weapons (%d)" % [ids.size(), ws.size()])
	var seen := {}
	var seen_models := {}
	var families := {}
	for wid in ids:
		_check(not seen.has(wid), "weapons : identifiant en double '%s'" % wid)
		seen[wid] = true
		if not ws.has(wid):
			_fails.append("weapons : id '%s' absent du dictionnaire" % wid)
			continue
		var w: Dictionary = ws[wid]
		var mp_w := str(w.get("model", ""))
		# Les modèles pré-Vinish (Guns50) peuvent être partagés par plusieurs
		# armes (ex. Glock 18 / 19) ; l'unicité n'est exigée que pour les GLB Vinish.
		if mp_w.contains("/vinish/"):
			_check(not seen_models.has(mp_w), "weapons : GLB en doublon '%s' (%s et %s)" % [mp_w, str(seen_models.get(mp_w, "")), wid])
		seen_models[mp_w] = wid
		var fam := str(w.get("family", ""))
		families[fam] = int(families.get(fam, 0)) + 1
		_check(str(w.get("id", "")) == wid, "weapons '%s' : champ id incohérent" % wid)
		_check(str(w.get("name", "")) != "", "weapons '%s' : nom vide" % wid)
		_check(str(w.get("desc", "")) != "", "weapons '%s' : description vide" % wid)
		var model_path := str(w.get("model", ""))
		_check(model_path.begins_with("res://assets/models/weapons/") or model_path.begins_with("res://assets/models/vinish/"),
			"weapons '%s' : modèle hors assets/models/weapons ou vinish" % wid)
		_check(ResourceLoader.exists(model_path),
			"weapons '%s' : modèle introuvable %s" % [wid, model_path])
		_check(typeof(w.get("price")) == TYPE_INT, "weapons '%s' : price non entier" % wid)
		_check(typeof(w.get("mag_size")) == TYPE_INT, "weapons '%s' : mag_size non entier" % wid)
		_check(typeof(w.get("reserve_ammo")) == TYPE_INT, "weapons '%s' : reserve_ammo non entier" % wid)
		_check(typeof(w.get("slot")) == TYPE_INT, "weapons '%s' : slot non entier" % wid)
		_check(typeof(w.get("pellets")) == TYPE_INT, "weapons '%s' : pellets non entier" % wid)
		_check(w.get("ammo_color") is Color, "weapons '%s' : ammo_color n'est pas une Color" % wid)
		_check(typeof(w.get("auto")) == TYPE_BOOL, "weapons '%s' : auto non booléen" % wid)
		_check(typeof(w.get("has_scope")) == TYPE_BOOL, "weapons '%s' : has_scope non booléen" % wid)
		for key in ["damage", "fire_rate", "range", "headshot_mult", "recoil_pitch", "recoil_yaw",
				"base_spread", "move_spread", "ads_fov", "move_speed_mult", "reload_time", "shot_db"]:
			_check(typeof(w.get(key)) == TYPE_FLOAT, "weapons '%s' : %s non flottant" % [wid, key])
		var shot_sound := str(w.get("shot_sound", ""))
		var reload_sound := str(w.get("reload_sound", ""))
		_check(shot_sound.begins_with("res://assets/sfx/") and ResourceLoader.exists(shot_sound),
			"weapons '%s' : shot_sound introuvable (%s)" % [wid, shot_sound])
		_check(reload_sound.begins_with("res://assets/sfx/") and ResourceLoader.exists(reload_sound),
			"weapons '%s' : reload_sound introuvable (%s)" % [wid, reload_sound])
		_check(GameData.has_audio(str(w.get("shot_audio", ""))),
			"weapons '%s' : shot_audio absent de audio.json" % wid)
		_check(GameData.has_audio(str(w.get("reload_audio", ""))),
			"weapons '%s' : reload_audio absent de audio.json" % wid)
		var desc_fr := str(w.get("desc", ""))
		var desc_ens := str(w.get("desc_en", ""))
		_check(desc_fr.length() > 40 and desc_ens.length() > 40 and desc_fr != desc_ens,
			"weapons '%s' : descriptions FR/EN manquantes ou identiques" % wid)
		_check(not desc_fr.to_lower().contains("modèle 3d") and not desc_ens.to_lower().contains("3d model"),
			"weapons '%s' : description encore rédigée comme une fiche de modèle 3D" % wid)
		var sil := GameSettings.silenced_sound_for(w)
		_check(sil != "" and ResourceLoader.exists(sil),
			"weapons '%s' : son silencieux introuvable (%s)" % [wid, sil])

	# Chaque arme doit avoir un recul explicite dans ses propres stats (pas
	# seulement hérité de la base) : recoil_pitch et recoil_yaw > 0.
	var raw_w: Variant = GameData.read_json("weapons.json")
	if raw_w is Dictionary:
		for rw_v in (raw_w as Dictionary).get("weapons", []):
			var rw: Dictionary = rw_v
			var rs: Dictionary = rw.get("stats", {})
			_check(typeof(rs.get("recoil_pitch")) == TYPE_FLOAT and float(rs.get("recoil_pitch", 0.0)) > 0.0
				and typeof(rs.get("recoil_yaw")) == TYPE_FLOAT and float(rs.get("recoil_yaw", 0.0)) > 0.0,
				"weapons '%s' : recul explicite (recoil_pitch/recoil_yaw) manquant dans stats" % str(rw.get("id", "")))
	_check(int(families.get("shotgun", 0)) == 6, "weapons : 6 fusils à pompe attendus (%d)" % int(families.get("shotgun", 0)))
	_check(int(families.get("sniper", 0)) == 5, "weapons : 5 snipers attendus (%d)" % int(families.get("sniper", 0)))
	_check(int(families.get("revolver", 0)) == 3, "weapons : 3 revolvers attendus")

	# Valeurs de référence (fidélité du portage).
	if ws.has("ar_m4a1"):
		var m4: Dictionary = ws["ar_m4a1"]
		_check(str(m4.get("model", "")).ends_with("models/weapons/q-guns50-assaultrifle2-1.glb"), "ar_m4a1 : GLB pré-Vinish restauré attendu (q-guns50-assaultrifle2-1.glb)")
		_check(str(m4.get("shot_sound", "")).ends_with("weapons/m4a1_shot.ogg"), "ar_m4a1 : son attendu weapons/m4a1_shot.ogg")
		_check(int(m4.get("price", 0)) == 3100, "ar_m4a1 : prix attendu 3100")
		_check(int(m4.get("mag_size", 0)) == 30, "ar_m4a1 : chargeur attendu 30")
		_check(is_equal_approx(float(m4.get("damage", 0.0)), 33.0), "ar_m4a1 : dégâts attendus 33")
		_check((m4.get("ammo_color") as Color).is_equal_approx(Color("#c98a4a")), "ar_m4a1 : ammo_color attendue #c98a4a")
	if ws.has("awp"):
		var awp: Dictionary = ws["awp"]
		_check(bool(awp.get("has_scope", false)), "awp : has_scope attendu vrai")
		if ws.has("sn_700"):
			_check(bool(ws["sn_700"].get("has_scope", false)), "sn_700 : lunette (has_scope) attendue comme avant Vinish")
		_check(int(awp.get("mag_size", 0)) == 5, "awp : chargeur attendu 5")
		_check(str(GameSettings.silenced_sound_for(awp)).ends_with("sniper_silenced.ogg"), "awp : silencieux sniper attendu")
	if ws.has("glock"):
		_check(str(ws["glock"].get("shot_sound", "")).ends_with("pistol_shot.ogg"), "glock : son attendu pistol_shot.ogg")
	if ws.has("uzi"):
		_check(str(ws["uzi"].get("shot_sound", "")).ends_with("9mm_shot.ogg"), "MP9 : son attendu 9mm_shot.ogg")
		_check(str(ws["uzi"].get("reload_sound", "")).ends_with("9mm_reload.ogg"), "MP9 : rechargement attendu 9mm_reload.ogg")
	for wid in ws:
		var w2: Dictionary = ws[wid]
		if str(w2.get("family", "")) == "revolver":
			_check(str(w2.get("reload_sound", "")).ends_with("revolver_reload.ogg"),
				"weapons '%s' : revolver rechargement revolver_reload attendu" % str(wid))
		if str(w2.get("family", "")) == "shotgun":
			if str(w2.get("reload_mode", "")) == "break":
				_check(str(w2.get("reload_sound", "")).ends_with("shotgun_pump.ogg"),
					"weapons '%s' : fusil à bascule rechargement shotgun_pump attendu" % str(wid))
			else:
				_check(str(w2.get("reload_sound", "")).ends_with("pump_shotgun_reload.ogg"),
					"weapons '%s' : fusil à pompe rechargement pump_shotgun_reload attendu" % str(wid))
		if str(w2.get("family", "")) == "pistol" or str(w2.get("family", "")) == "revolver":
			if str(w2.get("family", "")) == "revolver":
				_check(str(w2.get("shot_sound", "")).ends_with("revolver_shot.ogg"),
					"weapons '%s' : tir revolver_shot attendu" % str(wid))
				_check(str(w2.get("reload_sound", "")).ends_with("revolver_reload.ogg"),
					"weapons '%s' : rechargement revolver_reload attendu" % str(wid))
			else:
				_check(str(w2.get("shot_sound", "")).ends_with("pistol_shot.ogg"),
					"weapons '%s' : tir pistol_shot attendu" % str(wid))
				_check(str(w2.get("reload_sound", "")).ends_with("9mm_reload.ogg"),
					"weapons '%s' : rechargement 9mm_reload attendu" % str(wid))

	# Descriptions localisées FR/EN selon la langue active
	TranslationServer.set_locale("fr")
	var desc_fr_ak := GameData.localized_weapon_desc(ws["ak47"])
	TranslationServer.set_locale("en")
	var desc_en_ak := GameData.localized_weapon_desc(ws["ak47"])
	_check(desc_fr_ak.begins_with("Fusil") and desc_en_ak.begins_with("Semi-automatic battle rifle"),
		"weapons : localized_weapon_desc FR/EN incorrect")
	if ws.has("ak47"):
		_check(not bool(ws["ak47"].get("auto", true)), "ak47 (fusil de bataille) : semi-auto attendu")
	if ws.has("ar_m4a1"):
		_check(bool(ws["ar_m4a1"].get("auto", false)), "ar_m4a1 (fusil d'assaut) : automatique attendu")
		_check(str(ws["ar_m4a1"].get("optic", "")) == "red_dot", "ar_m4a1 : optique red_dot attendue")
	if ws.has("smg_ump45"):
		_check(str(ws["smg_ump45"].get("optic", "")) == "red_dot", "smg_ump45 : optique red_dot attendue")
		_check(ReticleStyles.OPTIC_RETICLES.has(str(ws["smg_ump45"].get("reticle", ""))), "smg_ump45 : réticule d'optique valide attendu")
	if ws.has("awp"):
		_check(ReticleStyles.SCOPE_RETICLES.has(str(ws["awp"].get("reticle", ""))), "awp : réticule de lunette valide attendu")
	if ws.has("rev_m629"):
		_check(bool(ws["rev_m629"].get("has_scope", false)), "rev_m629 : lunette (has_scope) attendue")

	# 5) Loadout de départ.
	var loadout: Dictionary = GameData.starting_loadout()
	_check(str(loadout.get("primary", "")) == "ar_m4a1" and str(loadout.get("secondary", "")) == "usp",
		"weapons : starting_loadout inattendu %s" % str(loadout))
	for slot_name in loadout:
		_check(ws.has(str(loadout[slot_name])), "weapons : starting_loadout.%s inconnu" % str(slot_name))

	# 6) Gameplay : clés BR/Duo présentes, legacy 4v4 retiré.
	var gp: Dictionary = GameData.gameplay()
	var game: Dictionary = gp.get("game", {})
	_check(not game.is_empty(), "gameplay : bloc game vide")
	for key in ["br_start_money", "loadout_drop_cost", "buyback_cost", "max_money", "br_bot_count",
			"duo_teams", "br_calm_time", "kill_cam_time", "player_eye_height", "player_crouch_eye_height",
			"player_radius", "player_height", "gravity", "jump_velocity", "fall_safe_speed",
			"fall_lethal_speed", "fall_damage_per_speed", "run_speed", "tactical_walk_speed",
			"sprint_speed", "tactical_sprint_speed", "slide_duration", "slide_speed_mult",
			"slide_min_speed", "slide_cooldown", "slide_bot_cooldown", "slide_camera_roll",
			"tac_sprint_duration", "tac_sprint_recharge", "tac_sprint_min",
			"tac_sprint_player_restart", "tac_sprint_bot_restart", "tac_sprint_bot_speed_mult",
			"crouch_speed", "ladder_speed", "health_regen_delay", "health_regen_rate"]:
		_check(game.has(key), "gameplay : clé game.%s manquante" % key)
	_check(int(game.get("br_bot_count", 0)) == 60, "gameplay : br_bot_count attendu 60 (item 38)")
	_check(int(game.get("duo_teams", 0)) == 25, "gameplay : duo_teams attendu 25 (item 38)")
	_check(int(game.get("br_start_money", 0)) == 3000, "gameplay : br_start_money attendu 3000")
	_check(typeof(game.get("br_start_money")) == TYPE_INT, "gameplay : br_start_money non entier")
	_check(typeof(game.get("run_speed")) == TYPE_FLOAT, "gameplay : run_speed non flottant")
	for legacy in ["max_rounds", "rounds_to_win", "buy_time", "round_time", "bomb_timer",
			"plant_time", "defuse_time", "plate_time", "post_round_time", "start_money",
			"win_reward", "loss_reward_base", "loss_reward_step", "plant_reward",
			"defuse_reward", "team_size"]:
		_check(not game.has(legacy), "gameplay : clé 4v4 legacy encore présente (%s)" % legacy)
	var drop: Dictionary = gp.get("drop", {})
	for key in ["start_altitude", "plane_speed", "auto_deploy_altitude", "chute_fall_speed", "bot_descent_speed"]:
		_check(drop.has(key), "gameplay : clé drop.%s manquante" % key)
	var zone: Dictionary = gp.get("zone", {})
	_check(zone.has("start_radius") and zone.has("bounds"), "gameplay : zone incomplète")
	var phases: Array = zone.get("phases", [])
	_check(phases.size() == 5, "gameplay : zone.phases = %d (5 attendu)" % phases.size())
	_check(is_equal_approx(float(gp.get("player_max_health", 0.0)), 100.0), "gameplay : player_max_health attendu 100")
	_check(is_equal_approx(float(gp.get("view_fov", 0.0)), 72.0), "gameplay : view_fov attendu 72")

	# 7) API GameSettings adossée aux JSON (aucun appelant cassé).
	_check(GameSettings.GAME.get("run_speed") == game.get("run_speed"), "GameSettings.GAME ne lit pas gameplay.json")
	_check(GameSettings.DROP_CONFIG.get("start_altitude") == drop.get("start_altitude"), "GameSettings.DROP_CONFIG ne lit pas gameplay.json")
	_check(is_equal_approx(GameSettings.VIEW_FOV, float(gp.get("view_fov", 0.0))), "GameSettings.VIEW_FOV incohérent")
	_check(is_equal_approx(GameSettings.PLAYER_MAX_HEALTH, float(gp.get("player_max_health", 0.0))), "GameSettings.PLAYER_MAX_HEALTH incohérent")

	# 8) Cartes (maps.json) : lecture GameData, identifiants uniques, budget Sable II.
	var maps: Dictionary = GameData.maps()
	_check(not maps.is_empty(), "maps.json : aucune carte chargée")
	var sable: Dictionary = GameData.map_config("sable")
	_check(not sable.is_empty(), "maps.json : carte 'sable' absente")
	_check(str(sable.get("id", "")) == "sable" and str(sable.get("name", "")) == "Sable II",
		"maps.json : id/nom de Sable II incohérents")
	var mdim: Dictionary = sable.get("dimensions", {})
	_check(is_equal_approx(float(mdim.get("size", 0.0)), 1200.0), "maps.json : taille Sable II attendue 1200 m")
	_check(float(mdim.get("playable_half", 0.0)) >= 500.0, "maps.json : zone utile Sable II < 1000 m")
	var budget: Dictionary = sable.get("chunk_budget", {})
	for key in ["nodes", "triangles", "glb_props", "lights"]:
		_check(int(budget.get(key, 0)) > 0, "maps.json : chunk_budget.%s manquant" % key)
	var gp_phases: Array = zone.get("phases", [])
	_check(gp_phases.size() == 5, "gameplay : zone.phases = %d (5 attendu)" % gp_phases.size())
	_check(float(zone.get("start_radius", 0.0)) <= 500.0 and float(zone.get("start_radius", 0.0)) >= 380.0,
		"gameplay : start_radius hors zone utile")
	_check(is_equal_approx(float(zone.get("start_radius", 0.0)), float((sable.get("zone", {}) as Dictionary).get("start_radius", -1.0))),
		"maps.json / gameplay.json : start_radius de zone incohérent")
	_check(int(game.get("br_bot_count", 0)) == 60 and int(game.get("duo_teams", 0)) == 25,
		"gameplay : cible 60 bots / 25 binômes attendue")

	if _fails.is_empty():
		print("[TEST DATA] OK — %d sons, %d armes, %d phases de zone, %d cartes" % [entries.size(), ws.size(), phases.size(), maps.size()])
		quit(0)
	else:
		for f in _fails:
			printerr("[TEST DATA] ÉCHEC : ", f)
		quit(1)
