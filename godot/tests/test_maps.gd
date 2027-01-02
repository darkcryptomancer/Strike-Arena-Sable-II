extends SceneTree
## Test C5 (TODO-PLAN.md) — carte Sable II (item 46) :
##   godot --headless --path godot -s res://tests/test_maps.gd
## Vérifie : données maps.json/gameplay.json (dimensions, POI, écarts, zone,
## trajectoires), layout déterministe, chunks pré-cuits (budgets nœuds/triangles/
## GLB/lumières, collisions, navigation connexe, POI reliés), streaming 3 × 3
## threadé + déchargement, portes/vitres/échelles/coffres/stations, spawn au sol.

var _fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fails.append(msg)


func _run() -> void:
	GameData.reset_cache()
	var cfg: Dictionary = GameData.map_config("sable")
	_check(not cfg.is_empty(), "maps.json : carte 'sable' absente")
	if cfg.is_empty():
		_finish()
		return
	_check_data(cfg)
	var layout := _check_layout(cfg)
	_check_baked_chunks(cfg, layout)
	await _check_builder(cfg, layout)
	_finish()


# ---------------------------------------------------------------------------
# 1) Données : maps.json + gameplay.json
# ---------------------------------------------------------------------------
func _check_data(cfg: Dictionary) -> void:
	var dims: Dictionary = cfg.get("dimensions", {})
	var size := float(dims.get("size", 0.0))
	_check(size >= 1000.0 and size <= 1200.0, "maps.json : taille carte %.0f m hors 1000–1200 m" % size)
	_check(float(dims.get("playable_half", 0.0)) >= 460.0, "maps.json : zone utile trop petite")
	var cs := float(dims.get("chunk_size", 0.0))
	_check(cs >= 128.0 and cs <= 200.0, "maps.json : chunk_size %.0f m hors 128–200 m" % cs)
	var budget: Dictionary = cfg.get("chunk_budget", {})
	for key in ["nodes", "triangles", "glb_props", "lights"]:
		_check(int(budget.get(key, 0)) > 0, "maps.json : chunk_budget.%s manquant" % key)

	var pois: Array = cfg.get("pois", [])
	_check(pois.size() >= 14 and pois.size() <= 16, "maps.json : %d POI (14–16 attendu)" % pois.size())
	var ids := {}
	var hot_count := 0
	var rich := 0
	for p_v in pois:
		var p: Dictionary = p_v
		var pid := str(p.get("id", ""))
		_check(pid != "" and not ids.has(pid), "maps.json : id de POI vide ou en double '%s'" % pid)
		ids[pid] = p
		var radius := float(p.get("radius", 0.0))
		_check(radius >= 50.0 and radius <= 70.0, "POI '%s' : diamètre %.0f m hors 100–140 m" % [pid, radius * 2.0])
		var nb := int(p.get("buildings", 0))
		_check(nb >= 8 and nb <= 12, "POI '%s' : %d bâtiments (8–12 attendu)" % [pid, nb])
		_check(str(p.get("theme", "")) != "", "POI '%s' : thème manquant" % pid)
		var w := float(p.get("weight", 0.0))
		_check(w >= 1.0 and w <= 2.0, "POI '%s' : poids de butin %.2f hors 1–2" % [pid, w])
		if bool(p.get("hot", false)):
			hot_count += 1
			_check(w >= 1.4, "POI chaud '%s' : poids %.2f trop faible" % [pid, w])
		if w >= 1.3:
			rich += 1
	_check(hot_count >= 1 and hot_count <= 2, "maps.json : %d POI chauds (1–2 attendu)" % hot_count)
	_check(rich >= 2, "maps.json : moins de 2 POI riches")

	# Écarts bord à bord : voisins ≤ 120 m d'écart, aucun chevauchement.
	var min_gap := 1e9
	var max_gap_near := 0.0
	var spawns_by_poi := {}
	for sp in cfg.get("spawns", []):
		if sp is Dictionary:
			spawns_by_poi[str((sp as Dictionary).get("poi", ""))] = sp
	for i in range(pois.size()):
		var a: Dictionary = pois[i]
		var ac: Dictionary = a.get("center", {})
		var ax := float(ac.get("x", 0.0))
		var az := float(ac.get("z", 0.0))
		var ar := float(a.get("radius", 0.0))
		_check(spawns_by_poi.has(str(a.get("id", ""))), "POI '%s' : point de spawn manquant" % str(a.get("id", "")))
		for j in range(i + 1, pois.size()):
			var b: Dictionary = pois[j]
			var bc: Dictionary = b.get("center", {})
			var bx := float(bc.get("x", 0.0))
			var bz := float(bc.get("z", 0.0))
			var br := float(b.get("radius", 0.0))
			var gap := sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz)) - ar - br
			min_gap = minf(min_gap, gap)
			if sqrt((ax - bx) * (ax - bx) + (az - bz) * (az - bz)) < 230.0:
				max_gap_near = maxf(max_gap_near, gap)
		_check(absf(ax) <= float(dims.get("playable_half", 500.0)) - ar and absf(az) <= float(dims.get("playable_half", 500.0)) - ar,
			"POI '%s' : disque hors zone utile" % str(a.get("id", "")))
	_check(min_gap >= 60.0, "maps.json : écart bord à bord minimal %.1f m < 60 m" % min_gap)
	_check(max_gap_near <= 120.0, "maps.json : écart bord à bord voisin %.1f m > 120 m" % max_gap_near)

	# Boutiques : au moins les POI chauds, dans le disque du POI.
	var buy_pois := {}
	for bs in cfg.get("buy_stations", []):
		if bs is Dictionary:
			buy_pois[str((bs as Dictionary).get("poi", ""))] = bs
	_check(buy_pois.size() >= 2, "maps.json : moins de 2 stations d'achat")
	for p_v in pois:
		var p: Dictionary = p_v
		if bool(p.get("hot", false)):
			_check(buy_pois.has(str(p.get("id", ""))), "POI chaud '%s' sans station d'achat" % str(p.get("id", "")))

	# Zone de gaz : 60–70 % de la zone utile, centre biaisé vers les POI riches,
	# 4–5 phases, fermeture croissante.
	var zone: Dictionary = cfg.get("zone", {})
	var start_r := float(zone.get("start_radius", 0.0))
	var playable := float(dims.get("playable_half", 500.0)) * 2.0
	var ratio := PI * start_r * start_r / (playable * playable)
	_check(ratio >= 0.60 and ratio <= 0.70, "zone : %.1f %% de la zone utile (60–70 %% attendu)" % (ratio * 100.0))
	_check(absf(ratio - float(zone.get("area_ratio", -1.0))) <= 0.02, "zone : area_ratio incohérent avec start_radius")
	var zc: Dictionary = zone.get("center", {})
	var zx := float(zc.get("x", 0.0))
	var zz := float(zc.get("z", 0.0))
	var wsum := 0.0
	var wx := 0.0
	var wz := 0.0
	for p_v in pois:
		var p: Dictionary = p_v
		var c: Dictionary = p.get("center", {})
		var w := float(p.get("weight", 1.0))
		wsum += w
		wx += float(c.get("x", 0.0)) * w
		wz += float(c.get("z", 0.0)) * w
	var bias_dist := sqrt((zx - wx / wsum) * (zx - wx / wsum) + (zz - wz / wsum) * (zz - wz / wsum))
	_check(bias_dist <= 80.0, "zone : centre (%.0f, %.0f) non biaisé vers les POI riches (%.0f m)" % [zx, zz, bias_dist])
	var phases: Array = zone.get("phases", [])
	_check(phases.size() >= 4 and phases.size() <= 5, "zone : %d phases (4–5 attendu)" % phases.size())
	var prev_r := start_r
	var prev_dps := 0.0
	for ph_v in phases:
		var ph: Dictionary = ph_v
		var r := float(ph.get("radius", 0.0))
		var dps := float(ph.get("dps", 0.0))
		var wait := float(ph.get("wait", 0.0))
		var shrink := float(ph.get("shrink", 0.0))
		_check(r < prev_r and r >= 0.0, "zone : rayon de phase non décroissant")
		_check(dps > prev_dps, "zone : dégâts de phase non croissants")
		_check(wait > 0.0 and shrink > 0.0, "zone : phase sans attente/fermeture")
		prev_r = r
		prev_dps = dps
	_check(prev_r <= 25.0, "zone : rayon final %.0f m trop grand" % prev_r)
	_check(prev_dps >= 12.0, "zone : dégâts finaux trop faibles")

	# Trajectoires d'avion : 7–9 POI survolés, entrée/sortie hors zone utile.
	var flights: Array = cfg.get("flight_paths", [])
	_check(flights.size() >= 1, "maps.json : aucune trajectoire d'avion")
	for f_v in flights:
		var fl: Dictionary = f_v
		var pts: Array = fl.get("points", [])
		_check(pts.size() >= 3, "trajectoire '%s' : trop peu de points" % str(fl.get("id", "")))
		var fpois: Array = fl.get("pois", [])
		_check(fpois.size() >= 7 and fpois.size() <= 9, "trajectoire '%s' : %d POI (7–9 attendu)" % [str(fl.get("id", "")), fpois.size()])
		for pid_v in fpois:
			var pid := str(pid_v)
			_check(ids.has(pid), "trajectoire : POI inconnu '%s'" % pid)
			if not ids.has(pid) or pts.size() < 2:
				continue
			var pc: Dictionary = (ids[pid] as Dictionary).get("center", {})
			var target := Vector2(float(pc.get("x", 0.0)), float(pc.get("z", 0.0)))
			var best := 1e9
			for i in range(pts.size() - 1):
				var a := Vector2(float((pts[i] as Array)[0]), float((pts[i] as Array)[1]))
				var b := Vector2(float((pts[i + 1] as Array)[0]), float((pts[i + 1] as Array)[1]))
				best = minf(best, _seg_dist(target, a, b))
			_check(best <= 80.0, "trajectoire '%s' : POI '%s' à %.0f m du tracé" % [str(fl.get("id", "")), pid, best])
		if pts.size() >= 2:
			var p0: Array = pts[0]
			var p1: Array = pts[pts.size() - 1]
			_check(maxf(absf(float(p0[0])), absf(float(p0[1]))) > playable * 0.5, "trajectoire : départ dans la zone utile")
			_check(maxf(absf(float(p1[0])), absf(float(p1[1]))) > playable * 0.5, "trajectoire : arrivée dans la zone utile")
			for i in range(pts.size()):
				var pi: Array = pts[i]
				_check(absf(float(pi[0])) <= float(dims.get("size", 1200.0)) * 0.5 and absf(float(pi[1])) <= float(dims.get("size", 1200.0)) * 0.5,
					"trajectoire : point hors carte")

	# gameplay.json : 60 bots / 25 binômes, drop, zone 5 phases identique à maps.json.
	var gp: Dictionary = GameData.gameplay()
	var game: Dictionary = gp.get("game", {})
	_check(int(game.get("br_bot_count", 0)) == 60, "gameplay : br_bot_count != 60")
	_check(int(game.get("duo_teams", 0)) == 25, "gameplay : duo_teams != 25")
	var gdrop: Dictionary = gp.get("drop", {})
	for key in ["start_altitude", "plane_speed", "plane_half_span", "plane_max_offset", "auto_deploy_altitude", "chute_fall_speed", "bot_descent_speed"]:
		_check(gdrop.has(key), "gameplay : drop.%s manquant" % key)
	_check(float(gdrop.get("start_altitude", 0.0)) >= 200.0, "gameplay : altitude d'avion trop basse")
	var gzone: Dictionary = gp.get("zone", {})
	_check((gzone.get("phases", []) as Array).size() == phases.size(), "gameplay : phases de zone != maps.json")
	_check(is_equal_approx(float(gzone.get("start_radius", 0.0)), start_r), "gameplay : start_radius != maps.json")
	# GLB déclarés : chaque chemin existe.
	var glbs: Dictionary = cfg.get("glb_props", {})
	_check(glbs.size() >= 6, "maps.json : glb_props trop petit (%d)" % glbs.size())
	for key in glbs:
		var path := str(glbs[key])
		_check(path.begins_with("res://assets/models/vinish/premium-") and ResourceLoader.exists(path),
			"maps.json : GLB Vinish introuvable pour '%s' (%s)" % [str(key), path])


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


# ---------------------------------------------------------------------------
# 2) Layout déterministe
# ---------------------------------------------------------------------------
func _check_layout(cfg: Dictionary) -> Dictionary:
	var layout := Sable2Generator.compute_layout(cfg)
	var layout2 := Sable2Generator.compute_layout(cfg)
	_check(JSON.stringify(layout["pois"]) == JSON.stringify(layout2["pois"]), "layout non déterministe")
	var pois: Array = layout.get("pois", [])
	_check(pois.size() == (cfg.get("pois", []) as Array).size(), "layout : nombre de POI incohérent")
	var dims: Dictionary = cfg.get("dimensions", {})
	var world_half := float(dims.get("size", 1200.0)) * 0.5
	var chunk := float(dims.get("chunk_size", 200.0))
	var total_b := 0
	var chunk_buildings := {}
	for p_v in pois:
		var p: Dictionary = p_v
		var pid := str(p.get("id", ""))
		var cx := int((p.get("chunk", [0, 0]) as Array)[0])
		var cz := int((p.get("chunk", [0, 0]) as Array)[1])
		var cc := Sable2Generator.chunk_center(cx, cz, world_half, chunk)
		_check(absf(cc.x - float(p["x"])) <= 0.01 and absf(cc.y - float(p["z"])) <= 0.01,
			"POI '%s' : chunk non centré sur le POI" % pid)
		var blds: Array = p.get("buildings", [])
		total_b += blds.size()
		for b_v in blds:
			var b: Dictionary = b_v
			var half := float(b["half"])
			var dx := float(b["x"]) - float(p["x"])
			var dz := float(b["z"]) - float(p["z"])
			_check(sqrt(dx * dx + dz * dz) + half <= float(p["radius"]) + 0.01,
				"bâtiment '%s' hors du disque POI" % str(b["id"]))
			# Le bâtiment (et son échelle) tient dans le chunk centré sur le POI.
			_check(absf(float(b["x"]) - cc.x) + half <= chunk * 0.5 - 0.5 and absf(float(b["z"]) - cc.y) + half <= chunk * 0.5 - 0.5,
				"bâtiment '%s' déborde de son chunk" % str(b["id"]))
			# Pas de chevauchement entre bâtiments.
			for b2_v in blds:
				var b2: Dictionary = b2_v
				if str(b2["id"]) == str(b["id"]):
					continue
				var ddx := float(b["x"]) - float(b2["x"])
				var ddz := float(b["z"]) - float(b2["z"])
				_check(sqrt(ddx * ddx + ddz * ddz) >= half + float(b2["half"]) + 1.0,
					"bâtiments '%s'/'%s' qui se chevauchent" % [str(b["id"]), str(b2["id"])])
			_check(int(b["floors"]) >= 1 and int(b["floors"]) <= 4, "bâtiment '%s' : étages hors 1–4" % str(b["id"]))
			# Le point de spawn du POI n'est dans aucun bâtiment.
			var sp: Variant = p.get("spawn", null)
			if sp is Dictionary:
				var sx := float((sp as Dictionary).get("x", 0.0))
				var sz := float((sp as Dictionary).get("z", 0.0))
				_check(sqrt((sx - float(b["x"])) * (sx - float(b["x"])) + (sz - float(b["z"])) * (sz - float(b["z"]))) > half + 1.0,
					"bâtiment '%s' sur le spawn du POI" % str(b["id"]))
	# Chaque POI config annonce le même nombre de bâtiments que le layout.
	var cfg_pois: Array = cfg.get("pois", [])
	for i in range(mini(cfg_pois.size(), pois.size())):
		var want := int((cfg_pois[i] as Dictionary).get("buildings", 0))
		var got := (pois[i].get("buildings", []) as Array).size()
		_check(want >= 8 and want <= 12 and want == got, "POI '%s' : %d bâtiments générés pour %d annoncés" % [str(pois[i].get("id", "")), got, want])
	_check(total_b >= 15 * 8, "layout : trop peu de bâtiments (%d)" % total_b)

	# Graphe POI connexe (tous les POI reliés).
	var graph: Array = layout.get("poi_graph", [])
	var adj := {}
	for e_v in graph:
		var e: Dictionary = e_v
		if not adj.has(e["a"]):
			adj[e["a"]] = []
		if not adj.has(e["b"]):
			adj[e["b"]] = []
		(adj[e["a"]] as Array).append(e["b"])
		(adj[e["b"]] as Array).append(e["a"])
	var start_id := str(pois[0]["id"])
	var seen := {start_id: true}
	var queue: Array = [start_id]
	while not queue.is_empty():
		var cur := str(queue.pop_back())
		for nb in (adj.get(cur, []) as Array):
			if not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	_check(seen.size() == pois.size(), "graphe POI non connexe (%d/%d reliés)" % [seen.size(), pois.size()])
	return layout


# ---------------------------------------------------------------------------
# 3) Chunks pré-cuits : budgets, collisions, navigation, contenu
# ---------------------------------------------------------------------------
func _check_baked_chunks(cfg: Dictionary, layout: Dictionary) -> void:
	var manifest_path := Sable2Generator.manifest_path(cfg)
	_check(FileAccess.file_exists(manifest_path), "bake Sable II absent : %s (lancer tools/bake_map.gd)" % manifest_path)
	if not FileAccess.file_exists(manifest_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	_check(parsed is Dictionary, "manifest.json illisible")
	if not (parsed is Dictionary):
		return
	var manifest: Dictionary = parsed
	_check(str(manifest.get("source_hash", "")) == Sable2Generator.compute_source_hash(cfg),
		"bake Sable II obsolète (hash sources différent) : relancer tools/bake_map.gd")
	var budget: Dictionary = cfg.get("chunk_budget", {})
	var chunks_meta: Dictionary = manifest.get("chunks", {})
	var dims: Dictionary = cfg.get("dimensions", {})
	var grid := int(dims.get("chunks_x", 6))
	_check(chunks_meta.size() == grid * grid, "manifest : %d chunks (36 attendu)" % chunks_meta.size())
	var poi_keys := {}
	for p_v in layout["pois"]:
		var p: Dictionary = p_v
		poi_keys[Sable2Generator.chunk_key(int((p["chunk"] as Array)[0]), int((p["chunk"] as Array)[1]))] = p
	var world_half := float(dims.get("size", 1200.0)) * 0.5
	var chunk_size := float(dims.get("chunk_size", 200.0))
	var poi_buy := {}
	for bs in cfg.get("buy_stations", []):
		if bs is Dictionary:
			var bd: Dictionary = bs
			var c := Vector2(float(bd.get("x", 0.0)), float(bd.get("z", 0.0)))
			var cell := Sable2Generator.chunk_of(c.x, c.y, world_half, chunk_size)
			poi_buy[Sable2Generator.chunk_key(cell.x, cell.y)] = true
	var nav_checked := 0
	var poi_chunks_ok := 0
	for cz in range(grid):
		for cx in range(grid):
			var key := Sable2Generator.chunk_key(cx, cz)
			var path := Sable2Generator.chunk_scene_path(cfg, cx, cz)
			_check(ResourceLoader.exists(path), "chunk pré-cuit absent : %s" % path)
			if not ResourceLoader.exists(path):
				continue
			var packed := ResourceLoader.load(path) as PackedScene
			_check(packed != null, "chunk illisible : %s" % path)
			if packed == null:
				continue
			var chunk := packed.instantiate() as Node3D
			var stats := _scene_stats(chunk)
			var data: Dictionary = chunk.get_meta("chunk_data", {})
			_check(not data.is_empty(), "chunk %s : méta chunk_data absente" % key)
			if data.is_empty():
				chunk.free()
				continue
			stats["glb_props"] = int(data.get("glb_props", 0))
			_check(int(stats["nodes"]) <= int(budget.get("nodes", 160)),
				"chunk %s : %d nœuds > budget %d" % [key, int(stats["nodes"]), int(budget.get("nodes", 160))])
			_check(int(stats["triangles"]) <= int(budget.get("triangles", 120000)),
				"chunk %s : %d triangles > budget %d" % [key, int(stats["triangles"]), int(budget.get("triangles", 120000))])
			_check(int(stats["glb_props"]) <= int(budget.get("glb_props", 10)),
				"chunk %s : %d GLB > budget %d" % [key, int(stats["glb_props"]), int(budget.get("glb_props", 10))])
			_check(int(stats["lights"]) <= int(budget.get("lights", 10)),
				"chunk %s : %d lumières > budget %d" % [key, int(stats["lights"]), int(budget.get("lights", 10))])
			_check(int(data.get("stats", {}).get("surfaces", 0)) <= 140,
				"chunk %s : %d surfaces rendues (draw calls) > 140" % [key, int(data.get("stats", {}).get("surfaces", 0))])
			# Collliders : StaticBody3D + formes trimesh par surface.
			var cb := chunk.get_node_or_null("WorldCollision") as StaticBody3D
			_check(cb != null, "chunk %s : WorldCollision absent" % key)
			var col_shapes := 0
			if cb != null:
				for c in cb.get_children():
					if c is CollisionShape3D and (c as CollisionShape3D).shape is ConcavePolygonShape3D:
						col_shapes += 1
						_check(c.has_meta("surface"), "chunk %s : collider sans méta surface" % key)
			# Navigation : connexe sur les chunks POI / landmark.
			var nav := chunk.get_node_or_null("Nav") as NavigationRegion3D
			if poi_keys.has(key) or str(data.get("landmark", "")) != "":
				_check(cb != null and col_shapes >= 1, "chunk %s : aucun collider" % key)
				_check(nav != null and nav.navigation_mesh != null, "chunk %s : NavigationRegion3D absente" % key)
				if nav != null and nav.navigation_mesh != null:
					var nres := _nav_stats(nav.navigation_mesh)
					_check(int(nres["polys"]) >= 6, "chunk %s : navigation trop pauvre (%d polys)" % [key, int(nres["polys"])])
					_check(bool(nres["connected"]), "chunk %s : navigation non connexe" % key)
					nav_checked += 1
			if poi_keys.has(key):
				poi_chunks_ok += 1
				# Contenu de bâtiments : portes, vitres, destructibles, coffres, lumières.
				_check((data.get("doors", []) as Array).size() >= 8, "chunk %s : moins de 8 portes" % key)
				_check((data.get("glass", []) as Array).size() >= 1, "chunk %s : aucune vitre" % key)
				_check((data.get("breakables", []) as Array).size() >= 1, "chunk %s : aucun destructible" % key)
				_check((data.get("loot", []) as Array).size() >= 1, "chunk %s : aucun coffre" % key)
				_check((data.get("lamps", []) as Array).size() >= 1, "chunk %s : aucune lampe" % key)
				_check((data.get("radar_walls", []) as Array).size() >= 20, "chunk %s : radar_walls trop pauvres" % key)
				_check(str(data.get("poi_id", "")) == str((poi_keys[key] as Dictionary).get("id", "")),
					"chunk %s : poi_id incohérent" % key)
				# Chaque chemin de nœud du chunk_data résout bien un nœud.
				var paths_ok := true
				for d_v in data.get("doors", []):
					if chunk.get_node_or_null(NodePath(str((d_v as Dictionary).get("pivot_path", "")))) == null:
						paths_ok = false
				for l_v in data.get("loot", []):
					if chunk.get_node_or_null(NodePath(str(l_v))) == null:
						paths_ok = false
				for l2 in data.get("lamps", []):
					if chunk.get_node_or_null(NodePath(str(l2))) == null:
						paths_ok = false
				_check(paths_ok, "chunk %s : chemin de nœud invalide dans chunk_data" % key)
				if poi_buy.has(key):
					_check((data.get("buy_stations", []) as Array).size() == 1, "chunk %s : station d'achat manquante" % key)
				# Cohérence manifeste.
				if chunks_meta.has(key):
					var cm: Dictionary = chunks_meta[key]
					_check(int(cm.get("nodes", -1)) == int(stats["nodes"]), "chunk %s : nœuds manifeste != scène" % key)
					_check(int(cm.get("triangles", -1)) == int(stats["triangles"]), "chunk %s : triangles manifeste != scène" % key)
			chunk.free()
	_check(poi_chunks_ok == layout["pois"].size(), "chunks POI contrôlés = %d (15 attendu)" % poi_chunks_ok)
	_check(nav_checked >= layout["pois"].size(), "navigation non contrôlée sur tous les POI")

	# Parité générateur / bake sur un chunk POI complet (chunk central 3_3).
	var gen_chunk := Sable2Generator.build_chunk(cfg, layout, 3, 3)
	var gen_stats := _scene_stats(gen_chunk)
	var baked_path := Sable2Generator.chunk_scene_path(cfg, 3, 3)
	if ResourceLoader.exists(baked_path):
		var bp := (ResourceLoader.load(baked_path) as PackedScene).instantiate() as Node3D
		var bstats := _scene_stats(bp)
		_check(int(gen_stats["nodes"]) == int(bstats["nodes"]), "parité chunk 3_3 : nœuds %d != %d" % [int(gen_stats["nodes"]), int(bstats["nodes"])])
		_check(int(gen_stats["triangles"]) == int(bstats["triangles"]), "parité chunk 3_3 : triangles %d != %d" % [int(gen_stats["triangles"]), int(bstats["triangles"])])
		_check(int(gen_stats["glb_props"]) == int(bstats["glb_props"]), "parité chunk 3_3 : GLB")
		_check(int(gen_stats["lights"]) == int(bstats["lights"]), "parité chunk 3_3 : lumières")
		bp.free()
	gen_chunk.free()


func _scene_stats(root: Node3D) -> Dictionary:
	var acc := {"nodes": 1, "triangles": 0, "glb_props": 0, "lights": 0}
	_walk_stats(root, false, acc)
	var lights_node := root.get_node_or_null("Lights")
	if lights_node != null:
		for ch in lights_node.get_children():
			if ch is OmniLight3D:
				acc["lights"] = int(acc["lights"]) + 1
	return acc


func _walk_stats(n: Node, inside_glb: bool, acc: Dictionary) -> void:
	for ch in n.get_children():
		var ch_glb := ch.scene_file_path != ""
		if ch_glb:
			acc["glb_props"] = int(acc["glb_props"]) + 1
		if not inside_glb:
			acc["nodes"] = int(acc["nodes"]) + 1
		if ch is MeshInstance3D:
			var mi := ch as MeshInstance3D
			if mi.mesh != null:
				acc["triangles"] = int(acc["triangles"]) + _mesh_tris(mi.mesh)
		elif ch is MultiMeshInstance3D:
			var mmi := ch as MultiMeshInstance3D
			if mmi.multimesh != null and mmi.multimesh.mesh != null:
				acc["triangles"] = int(acc["triangles"]) + _mesh_tris(mmi.multimesh.mesh) * mmi.multimesh.visible_instance_count
		_walk_stats(ch, inside_glb or ch_glb, acc)


func _mesh_tris(mesh: Mesh) -> int:
	var total := 0
	for s in range(mesh.get_surface_count()):
		var arr := mesh.surface_get_arrays(s)
		if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] != null:
			total += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		elif arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
			total += (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func _nav_stats(nm: NavigationMesh) -> Dictionary:
	var count := nm.get_polygon_count()
	if count == 0:
		return {"polys": 0, "connected": false}
	var edge_map := {}
	for i in range(count):
		var poly := nm.get_polygon(i)
		for k in range(poly.size()):
			var a := int(poly[k])
			var b := int(poly[(k + 1) % poly.size()])
			var key := "%d_%d" % [mini(a, b), maxi(a, b)]
			if not edge_map.has(key):
				edge_map[key] = []
			(edge_map[key] as Array).append(i)
	var adj: Array = []
	adj.resize(count)
	for i in range(count):
		adj[i] = []
	for key in edge_map:
		var lst: Array = edge_map[key]
		for a_i in range(lst.size()):
			for b_i in range(a_i + 1, lst.size()):
				var pa := int(lst[a_i])
				var pb := int(lst[b_i])
				if not (adj[pa] as Array).has(pb):
					(adj[pa] as Array).append(pb)
					(adj[pb] as Array).append(pa)
	var seen := {0: true}
	var queue: Array = [0]
	while not queue.is_empty():
		var cur := int(queue.pop_back())
		for nb in (adj[cur] as Array):
			if not seen.has(nb):
				seen[nb] = true
				queue.append(nb)
	return {"polys": count, "connected": seen.size() == count}


# ---------------------------------------------------------------------------
# 4) Runtime : Sable2Builder, streaming 3 × 3, portes/vitres/coffres, spawn
# ---------------------------------------------------------------------------
func _check_builder(cfg: Dictionary, _layout: Dictionary) -> void:
	if not FileAccess.file_exists(Sable2Generator.manifest_path(cfg)):
		return
	var builder := Sable2Builder.new()
	builder.name = "Sable2"
	root.add_child(builder)
	var meta: Dictionary = builder.build_sable()
	await process_frame
	_check(bool(builder.has_baked_chunks()), "builder : bake par chunks non détecté")
	_check(str(meta.get("id", "")) == "sable" and str(meta.get("name", "")) == "Sable II", "builder : méta id/nom")
	var bounds: Dictionary = meta.get("bounds", {})
	_check(is_equal_approx(float(bounds.get("max_x", 0.0)), 500.0) and is_equal_approx(float(bounds.get("min_z", 0.0)), -500.0),
		"builder : bounds attendus ±500")
	_check(meta.has("player_spawn") and meta["player_spawn"] is Vector3, "builder : player_spawn absent")
	_check((meta.get("spawns", {}) as Dictionary).get("CT", []).size() >= 15, "builder : spawns CT incomplets")
	_check(meta.get("radar_walls") is Array and (meta.get("radar_walls") as Array) == builder.radar_walls,
		"builder : meta.radar_walls n'est pas le tableau vivant")
	_check(meta.get("buy_stations") is Array and (meta.get("buy_stations") as Array) == builder.buy_stations,
		"builder : meta.buy_stations n'est pas le tableau vivant")
	_check(builder.loaded_chunk_count() == 9, "builder : %d chunks chargés au départ (9 attendu)" % builder.loaded_chunk_count())
	# Anti-pop : aucune portée de visibilité < 900 m sur les meshes de chunk et
	# AABB des MultiMesh (vitres/herbe/buissons/rochers) centrée sur le chunk.
	var chk23 := builder.get_node_or_null("Chunk_2_3") as Node3D
	var vis_ok := true
	var mm_ok := true
	if chk23 != null:
		var cc23 := Sable2Generator.chunk_center(2, 3)
		for n in chk23.find_children("*", "MeshInstance3D", true, false):
			var m23 := n as MeshInstance3D
			if m23.visibility_range_end > 0.0 and m23.visibility_range_end < 900.0:
				vis_ok = false
		for n in chk23.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi23 := n as MultiMeshInstance3D
			if mmi23.multimesh == null:
				continue
			var ab := mmi23.custom_aabb
			if ab.size == Vector3.ZERO:
				ab = mmi23.multimesh.custom_aabb
			if ab.size.x <= 0.0 or not ab.grow(1.0).has_point(Vector3(cc23.x, 0.0, cc23.y)):
				mm_ok = false
	_check(vis_ok, "builder : portée de visibilité < 900 m sur un mesh de chunk (pop)")
	_check(mm_ok, "builder : AABB MultiMesh incorrecte (pop vitres/végétation)")
	# Frontière de zone (pointillés rouges) + grille de repérage F9.
	var zbound := builder.get_node_or_null("ZoneBoundary") as MeshInstance3D
	_check(zbound != null and zbound.mesh != null and zbound.mesh.get_surface_count() > 0,
		"builder : frontière de zone (pointillés rouges) absente")
	if builder.has_method("toggle_debug_grid"):
		var g_on: bool = builder.call("toggle_debug_grid")
		var g_off: bool = builder.call("toggle_debug_grid")
		_check(g_on and not g_off and builder.get_node_or_null("DebugGrid") != null,
			"builder : grille de repérage F9 invalide")

	# Contenu runtime des chunks chargés.
	_check(builder.doors.size() >= 20, "builder : %d portes chargées" % builder.doors.size())
	_check(builder.glass_panes.size() >= 4, "builder : %d vitres chargées" % builder.glass_panes.size())
	_check(builder.breakables.size() >= 6, "builder : %d destructibles chargés" % builder.breakables.size())
	_check(builder.loot_chests.size() >= 4, "builder : %d coffres chargés" % builder.loot_chests.size())
	_check(builder.ladders.size() >= 2, "builder : %d échelles chargées" % builder.ladders.size())
	_check(builder.lamp_lights.size() >= 20, "builder : %d lampes chargées" % builder.lamp_lights.size())
	_check(builder.radar_walls.size() >= 100, "builder : radar_walls trop pauvres (%d)" % builder.radar_walls.size())
	_check(builder.buy_stations.size() >= 1, "builder : aucune station d'achat chargée")
	_check(builder.chunk_collider_count() >= 9, "builder : colliders de chunks absents")
	# Surfaces de collision : trimesh des chunks (meta surface) + sol du monde.
	var body_node := builder.get_node_or_null("Chunk_3_3/WorldCollision") as StaticBody3D
	_check(body_node != null, "builder : Chunk_3_3/WorldCollision absent")
	if body_node != null:
		_check(body_node.get_child_count() > 0 and body_node.get_child(0).has_meta("surface"),
			"builder : collider de chunk sans méta surface")
		_check(builder.get_collider_surface(0, body_node) in ["concrete", "metal", "wood"],
			"builder : get_collider_surface(chunk body) invalide")
	_check(builder.get_collider_surface(-1) == "concrete", "builder : get_collider_surface(-1) != concrete")
	# Portes : pivot valide + animation ouverture / fermeture.
	var door_ok := true
	for d in builder.doors:
		if d.get("pivot") == null or not is_instance_valid(d.get("pivot") as Node3D):
			door_ok = false
	_check(door_ok, "builder : pivot de porte invalide")
	if not builder.doors.is_empty():
		var d0: Dictionary = builder.doors[0]
		var before := (d0["pivot"] as Node3D).rotation.y
		builder.update_doors(Vector3(float(d0["cx"]), float(d0["base_y"]) + 0.5, float(d0["cz"])), 0.1)
		_check(int(d0["want"]) == 1 and float(d0["open"]) > 0.0, "builder : update_doors n'ouvre pas")
		_check(not is_equal_approx((d0["pivot"] as Node3D).rotation.y, before), "builder : pivot de porte non animé")
		builder.update_doors(Vector3(9999.0, 0.0, 9999.0), 0.5)
		builder.update_doors(Vector3(9999.0, 0.0, 9999.0), 0.5)
		_check(int(d0["want"]) == 0 and float(d0["open"]) <= 0.01, "builder : porte ne se referme pas")
	# Vitres : couche 2, meta glass_index, casse.
	var glass_ok := true
	var mm_glass := 0
	for i in range(builder.glass_panes.size()):
		var g: Dictionary = builder.glass_panes[i]
		var gb := g.get("body") as StaticBody3D
		if gb != null:
			if g.get("mesh") == null or g.get("shape") == null or gb.collision_layer != 2 \
					or int(gb.get_meta("glass_index", -1)) != i:
				glass_ok = false
		else:
			var gmm := g.get("mm") as MultiMeshInstance3D
			var gsz: Vector3 = g.get("size", Vector3.ZERO)
			if gmm == null or not g.has("mm_index") or gsz.x <= 0.0 or gsz.y <= 0.0:
				glass_ok = false
			else:
				mm_glass += 1
	_check(glass_ok, "builder : rebranchement des vitres incomplet (%d vitres MultiMesh)" % mm_glass)
	_check(builder.glass_panes.size() >= 30 and mm_glass >= 20,
		"builder : trop peu de vitres cassables (%d dont %d MultiMesh)" % [builder.glass_panes.size(), mm_glass])
	if not builder.glass_panes.is_empty():
		_check(builder.break_glass(0, builder.glass_panes[0]["center"], Vector3(1, 0, 0))
			and bool(builder.glass_panes[0]["broken"]), "builder : break_glass(0) échoue")
	# Destructibles : caisse cassable.
	var b_ok := true
	for i in range(builder.breakables.size()):
		var b: Dictionary = builder.breakables[i]
		if b.get("body") == null or int((b["body"] as StaticBody3D).get_meta("breakable_index", -1)) != i:
			b_ok = false
	_check(b_ok, "builder : rebranchement des destructibles incomplet")
	if not builder.breakables.is_empty():
		_check(builder.break_breakable(0, builder.breakables[0]["center"]) and bool(builder.breakables[0]["down"]),
			"builder : break_breakable(0) échoue")
	# Coffres : script LootChest + couvercle animé + lueur.
	var chests_ok := true
	for c in builder.loot_chests:
		if not (c is LootChest):
			chests_ok = false
			continue
		var lc := c as LootChest
		if lc.lids.is_empty() or lc.glow == null:
			chests_ok = false
	_check(chests_ok, "builder : coffres non rebranchés")
	if not builder.loot_chests.is_empty() and builder.loot_chests[0] is LootChest:
		var chest := builder.loot_chests[0] as LootChest
		var lid := chest.lids[0]
		var base_xf := lid.transform
		chest.open_chest()
		chest._apply(1.0)
		_check(not lid.transform.is_equal_approx(base_xf), "builder : couvercle de coffre inanimé")
		chest.close_chest()
		chest._apply(0.0)
		_check(lid.transform.is_equal_approx(base_xf), "builder : couvercle de coffre non refermé")
	# Échelles : entrée complète (montée/descente).
	if not builder.ladders.is_empty():
		var l0: Dictionary = builder.ladders[0]
		for key in ["x", "z", "min_x", "max_x", "min_z", "max_z", "min_y", "max_y", "roof_y", "top_y", "exit_x", "exit_z", "exit_y"]:
			_check(l0.has(key), "builder : échelle sans clé %s" % key)
		_check(float(l0["roof_y"]) > 5.0, "builder : toit d'échelle trop bas")
	# Navigation d'un chunk chargé.
	var nav_node := builder.get_node_or_null("Chunk_3_3/Nav") as NavigationRegion3D
	_check(nav_node != null and nav_node.navigation_mesh != null, "builder : Nav absente du chunk 3_3")

	# Streaming 3 × 3 : déplacement vers l'observatoire (300, 300), déchargement
	# des anciens chunks et chargement threadé des nouveaux.
	var spawn_pos: Vector3 = meta["player_spawn"]
	var old_keys: Array = builder.loaded_chunk_keys()
	builder.stream_to(Vector3(295.0, 0.06, 295.0))
	var waited := 0
	while (builder.loaded_chunk_count() < 9 or builder.pending_chunk_count() > 0) and waited < 600:
		await process_frame
		waited += 1
	_check(builder.loaded_chunk_count() == 9 and builder.pending_chunk_count() == 0,
		"streaming : %d chunks chargés / %d en attente après déplacement" % [builder.loaded_chunk_count(), builder.pending_chunk_count()])
	var new_keys: Array = builder.loaded_chunk_keys()
	_check(new_keys.has("4_4") and new_keys.has("3_4") and new_keys.has("4_3"), "streaming : chunks autour de l'observatoire absents (%s)" % str(new_keys))
	var stale := 0
	for k in old_keys:
		if not new_keys.has(k):
			stale += 1
	_check(stale >= 6, "streaming : anciens chunks non déchargés (%d / %d)" % [stale, old_keys.size()])
	_check(builder.get_node_or_null("Chunk_1_3") == null and builder.get_node_or_null("Chunk_4_4") != null,
		"streaming : arbre de scène incohérent après déplacement")
	# Les tableaux runtime ne référencent plus que les chunks chargés.
	var fresh_door_ok := true
	for d in builder.doors:
		var pv := d.get("pivot") as Node3D
		if pv == null or not is_instance_valid(pv) or not builder.is_ancestor_of(pv):
			fresh_door_ok = false
	_check(fresh_door_ok and builder.doors.size() >= 20, "streaming : portes non reconstruites (%d)" % builder.doors.size())
	_check(builder.loot_chests.size() >= 4 and builder.buy_stations.size() >= 1, "streaming : coffres/stations perdus au déplacement")
	# La porte du chunk déchargé ne doit plus être suivie.
	var any_old := false
	for d in builder.doors:
		var c := Vector2(float(d["cx"]), float(d["cz"]))
		if Sable2Generator.chunk_of(c.x, c.y) == Vector2i(1, 3):
			any_old = true
	_check(not any_old, "streaming : porte d'un chunk déchargé encore présente")

	# Spawn au sol : le joueur tombe sur le collider de sol, sans traverser.
	var p := Player.new()
	p.name = "SableTestPlayer"
	p.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(p)
	p.setup_arena(Vector3(spawn_pos.x, spawn_pos.y + 0.5, spawn_pos.z), float(meta.get("player_yaw", 0.0)), [])
	for _i in range(30):
		await physics_frame
	var py := p.global_position.y
	_check(py >= -0.2 and py <= 0.45, "spawn : joueur hors sol (y=%.2f)" % py)
	var flat_dist := Vector2(p.global_position.x - spawn_pos.x, p.global_position.z - spawn_pos.z).length()
	_check(flat_dist < 1.5, "spawn : joueur déplacé de %.2f m (collision au spawn ?)" % flat_dist)
	p.queue_free()
	await process_frame

	# Chargement de tous les chunks (bake complet) + comptage.
	builder.load_all_chunks_sync()
	await process_frame
	_check(builder.loaded_chunk_count() == builder.chunk_total(), "builder : %d chunks sur %d" % [builder.loaded_chunk_count(), builder.chunk_total()])
	_check(builder.buy_stations.size() == 5, "builder : %d stations d'achat (5 attendu)" % builder.buy_stations.size())
	_check(builder.ladders.size() >= 25, "builder : %d échelles (>= 25 attendu)" % builder.ladders.size())
	_check(builder.loot_chests.size() >= 20, "builder : %d coffres (>= 20 attendu)" % builder.loot_chests.size())
	builder.unload_all_chunks()
	await process_frame
	await process_frame
	root.remove_child(builder)
	builder.free()
	await process_frame
	MapMaterials.clear_cache()
	Sable2Generator.clear_cache()
	GameData.reset_cache()
	await process_frame
	await create_timer(0.1).timeout


func _finish() -> void:
	if _fails.is_empty():
		print("[TEST MAPS] OK — Sable II : données 15 POI/zone/trajectoires, 36 chunks dans les budgets, navigation connexe, streaming 3×3 et spawn au sol")
		quit(0)
	else:
		for f in _fails:
			printerr("[TEST MAPS] ÉCHEC : ", f)
		quit(1)
