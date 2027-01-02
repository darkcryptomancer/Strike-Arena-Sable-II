extends SceneTree
## Captures visuelles de Sable II (Ã  lancer en mode fenÃªtrÃ©) :
##   godot --path godot -s res://tests/capture_sable.gd
## Ã‰crit des PNG dans le dossier temporaire de l'utilisateur (sable_shots/).

const OUT_DIR := "user://sable_shots"

var _arena: Node
var _cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _shot(shot_name: String, cam_pos: Vector3, target: Vector3, wait_chunks: bool = true) -> void:
	if _arena == null:
		return
	var pl = _arena.get("player")
	if pl != null and wait_chunks:
		(pl as Node3D).global_position = Vector3(cam_pos.x, 0.2, cam_pos.z)
		var sb = _arena.get("builder")
		if sb != null:
			var waited := 0
			while (sb.pending_chunk_count() > 0 or sb.loaded_chunk_count() < 9) and waited < 120:
				await process_frame
				waited += 1
			# Laisse le temps aux instanciations Ã©talÃ©es + rebuild.
			for i in range(6):
				await process_frame
	_cam.current = true
	_cam.global_position = cam_pos
	_cam.look_at(target, Vector3.UP)
	for i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img == null:
		print("[SHOT] image nulle pour ", shot_name)
		return
	var path := OUT_DIR + "/" + shot_name + ".png"
	img.save_png(path)
	print("[SHOT] ", shot_name)


func _run() -> void:
	GameSettings.register_inputs()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_arena = (load("res://scenes/arena.tscn") as PackedScene).instantiate()
	_arena.set_meta("map_id", "sable")
	root.add_child(_arena)
	current_scene = _arena
	var t0 := Time.get_ticks_msec()
	while _arena.get("player") == null and Time.get_ticks_msec() - t0 < 30000:
		await process_frame
	for i in range(6):
		await process_frame
	_cam = Camera3D.new()
	_cam.name = "CaptureCam"
	_cam.fov = 72.0
	_cam.far = 1600.0
	_arena.add_child(_cam)
	_cam.current = true
	var pl = _arena.get("player")
	if pl != null:
		pl.set_physics_process(false)

	await _shot("01_hotel_street", Vector3(-72.0, 7.5, 66.0), Vector3(-104.0, 4.0, 100.0))
	await _shot("02_hotel_close", Vector3(-88.0, 2.2, 88.0), Vector3(-102.0, 3.0, 100.0))
	await _shot("16_relief", Vector3(-345.0, 6.0, 40.0), Vector3(-300.0, 1.5, -20.0))
	await _shot("17_road_east", Vector3(218.0, 2.2, 160.0), Vector3(216.0, 1.2, 120.0))
	await _shot("18_zone_boundary", Vector3(452.0, 4.0, -10.0), Vector3(478.0, 1.0, -10.0))
	await _shot("03_airfield", Vector3(-70.0, 16.0, -270.0), Vector3(-90.0, 6.0, -330.0))
	await _shot("04_runway_plane", Vector3(-60.0, 3.5, -226.0), Vector3(-72.0, 4.0, -216.0))
	await _shot("05_village_coast", Vector3(-268.0, 7.0, -282.0), Vector3(-370.0, 0.5, -300.0))
	await _shot("06_port_containers", Vector3(74.0, 8.0, -286.0), Vector3(100.0, 5.0, -374.0))
	await _shot("07_road_central", Vector3(6.0, 2.4, -60.0), Vector3(0.0, 3.0, -140.0))
	await _shot("08_crossing", Vector3(-200.0, 9.0, -200.0), Vector3(-216.0, 0.5, -216.0))
	await _shot("09_centre", Vector3(70.0, 6.5, 80.0), Vector3(100.0, 12.0, 100.0))
	await _shot("13_sky", Vector3(-100.0, 3.0, 120.0), Vector3(-160.0, 55.0, 20.0))
	await _shot("14_water_village", Vector3(-368.0, 2.2, -292.0), Vector3(-398.0, 0.2, -302.0))
	await _shot("15_water_wide", Vector3(-345.0, 6.5, -260.0), Vector3(-392.0, 0.0, -300.0))
	# Vue intÃ©rieure + escalier : bÃ¢timent du POI hÃ´tel.
	var layout: Dictionary = Sable2Generator.compute_layout(GameData.map_config("sable"))
	for p in layout.get("pois", []):
		var pd: Dictionary = p
		if str(pd.get("id", "")) != "hotel":
			continue
		var blds: Array = pd.get("buildings", [])
		for b_v in blds:
			var b: Dictionary = b_v
			if int(b.get("floors", 1)) < 2:
				continue
			var bx := float(b["x"])
			var bz := float(b["z"])
			var bw := float(b["w"])
			var bd := float(b["d"])
			var yaw := float(b["yaw"])
			var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(bx, 0.0, bz))
			var inward := xf.basis * Vector3(0.0, 0.0, 1.0)  # +Z local = faÃ§ade
			# IntÃ©rieur : depuis la faÃ§ade vers le fond de la piÃ¨ce (mobilier visible).
			var pos_in := xf * Vector3(bw * 0.30, 1.7, bd * 0.30)
			var look := xf * Vector3(-bw * 0.10, 1.05, -bd * 0.12)
			await _shot("10_interior_hotel", pos_in, look, true)
			# Escalier : cage Ã  gauche de la piÃ¨ce arriÃ¨re (marches bois/bÃ©ton).
			var sx := -bw * 0.5 + 0.3 + 2.05
			var z0 := -bd * 0.5 + 0.3 + 1.25
			var stair_pos := xf * Vector3(sx + 2.4, 1.75, z0 + 3.6)
			var stair_look := xf * Vector3(sx, 1.9, z0 + 1.6)
			await _shot("11_stairs_hotel", stair_pos, stair_look, true)
			break
		break
	# Alerte hors zone : joueur tÃ©lÃ©portÃ© hors du cercle sÃ»r.
	if pl != null:
		(pl as Node3D).global_position = Vector3(480.0, 0.3, 420.0)
		_cam.current = true
		_cam.global_position = Vector3(480.0, 3.0, 420.0)
		_cam.look_at(Vector3(430.0, 2.0, 380.0), Vector3.UP)
		for i in range(10):
			await process_frame
		await RenderingServer.frame_post_draw
		var img2 := root.get_texture().get_image()
		if img2 != null:
			img2.save_png(OUT_DIR + "/12_zone_warning.png")
			print("[SHOT] 12_zone_warning")
	var ed = _arena.get("_editor")
	if ed != null:
		ed.call("toggle")
		var ecam0 := ed.get("_cam") as Camera3D
		if ecam0 != null:
			ecam0.global_position = Vector3(-84.0, 6.5, 82.0)
			ecam0.look_at(Vector3(-100.0, 3.0, 100.0), Vector3.UP)
		for i in range(4):
			await process_frame
		# Objet en main (fantôme + curseur de taille) façon Icarus.
		ed.call("_begin_placing", "Taverne premium", "res://assets/models/vinish/premium-medieval-village/tavern.glb")
		for i in range(8):
			await process_frame
		await RenderingServer.frame_post_draw
		var img3 := root.get_texture().get_image()
		if img3 != null:
			img3.save_png(OUT_DIR + "/19_editor_mode.png")
			print("[SHOT] 19_editor_mode")
		ed.call("_cancel_placing")
		ed.call("toggle")
	print("[SHOT] TERMINE")
	quit(0)

