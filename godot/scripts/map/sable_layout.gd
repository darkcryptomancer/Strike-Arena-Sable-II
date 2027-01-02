class_name SableLayout
extends RefCounted
## Format partage editeur de carte / jeu : res://data/sable_layout.json (version 1).
## Chaque objet stocke un transform LOCAL (pos / rot en degres / scale) par rapport a
## son parent d'attachement eventuel ("parent": id ou ""). Les objets sans parent sont
## en coordonnees monde. Les modeles sont normalises (pivot = centre de l'emprise au sol,
## base a y = 0) pour que le depot au sol et l'attachement sur un autre objet soient exacts.

const LAYOUT_PATH := "res://data/sable_layout.json"
const LAYOUT_VERSION := 1
const UPLOADS_INDEX := "res://data/sable_uploads.json"
const UPLOAD_DIR := "res://assets/models/vinish/uploads/"

const LAYERS := ["Batiments", "Props", "Vehicules", "Nature", "Lumiere", "Divers"]

const CATEGORY_LABELS := {
	"premium-living-trees": "Arbres premium",
	"premium-blooming-flowers": "Fleurs premium",
	"premium-gardens": "Plantes du desert",
	"premium-natural-wonders": "Rochers premium",
	"premium-vehicles": "Vehicules premium",
	"premium-work-vehicles": "Vehicules pro",
	"premium-buses": "Bus premium",
	"premium-aircraft": "Avions premium",
	"premium-boats": "Bateaux premium",
	"premium-farm-machines": "Engins agricoles",
	"premium-street-machines": "Mobilier urbain",
	"premium-survival-camp": "Campement",
	"premium-medieval-village": "Village & boutiques",
	"premium-sci-fi-base-machines": "Tech & caisses",
	"premium-lab-machines": "Observatoire",
	"premium-mining-giants": "Grues & chantier",
	"premium-garage-and-fuel": "Station service",
	"premium-pirate-island": "Paillotes",
	"premium-trains": "Trains",
	"premium-factory-machines": "Machines d'usine",
	"uploads": "Importes",
}

const CATEGORY_LAYER := {
	"premium-living-trees": "Nature",
	"premium-blooming-flowers": "Nature",
	"premium-gardens": "Nature",
	"premium-natural-wonders": "Nature",
	"premium-vehicles": "Vehicules",
	"premium-work-vehicles": "Vehicules",
	"premium-buses": "Vehicules",
	"premium-aircraft": "Vehicules",
	"premium-boats": "Vehicules",
	"premium-farm-machines": "Vehicules",
	"premium-street-machines": "Props",
	"premium-survival-camp": "Props",
	"premium-medieval-village": "Batiments",
	"premium-sci-fi-base-machines": "Props",
	"premium-lab-machines": "Props",
	"premium-mining-giants": "Props",
	"premium-garage-and-fuel": "Props",
	"premium-pirate-island": "Props",
	"premium-trains": "Vehicules",
	"premium-factory-machines": "Props",
	"uploads": "Divers",
}


static func empty_layout() -> Dictionary:
	return {
		"version": LAYOUT_VERSION,
		"map": "sable",
		"updated": "",
		"objects": [],
	}


static func normalize_layout(raw: Variant) -> Dictionary:
	var out := empty_layout()
	if not (raw is Dictionary):
		return out
	var d: Dictionary = raw
	out["version"] = int(d.get("version", LAYOUT_VERSION))
	out["map"] = str(d.get("map", "sable"))
	out["updated"] = str(d.get("updated", ""))
	var objs: Array = []
	if d.get("objects") is Array:
		for o_v in (d["objects"] as Array):
			if not (o_v is Dictionary):
				continue
			var o: Dictionary = o_v
			var path := str(o.get("path", ""))
			if path == "":
				continue
			var pos: Array = o.get("pos", [0.0, 0.0, 0.0])
			var rot: Array = o.get("rot", [0.0, 0.0, 0.0])
			var sc: Array = o.get("scale", [1.0, 1.0, 1.0])
			objs.append({
				"id": str(o.get("id", "")),
				"name": str(o.get("name", path.get_file().get_basename())),
				"path": path,
				"category": str(o.get("category", "uploads")),
				"parent": str(o.get("parent", "")),
				"layer": str(o.get("layer", "Divers")),
				"locked": bool(o.get("locked", false)),
				"hidden": bool(o.get("hidden", false)),
				"pos": [float(pos[0]) if pos.size() > 0 else 0.0, float(pos[1]) if pos.size() > 1 else 0.0, float(pos[2]) if pos.size() > 2 else 0.0],
				"rot": [float(rot[0]) if rot.size() > 0 else 0.0, float(rot[1]) if rot.size() > 1 else 0.0, float(rot[2]) if rot.size() > 2 else 0.0],
				"scale": [maxf(0.01, float(sc[0])) if sc.size() > 0 else 1.0, maxf(0.01, float(sc[1])) if sc.size() > 1 else 1.0, maxf(0.01, float(sc[2])) if sc.size() > 2 else 1.0],
			})
	out["objects"] = objs
	return out


static func load_file(path: String = LAYOUT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return empty_layout()
	var txt := FileAccess.get_file_as_string(path)
	if txt.strip_edges() == "":
		return empty_layout()
	var parsed: Variant = JSON.parse_string(txt)
	if parsed == null:
		push_warning("SableLayout: JSON invalide (%s)" % path)
		return empty_layout()
	return normalize_layout(parsed)


static func save_file(layout: Dictionary, path: String = LAYOUT_PATH) -> bool:
	var clean := normalize_layout(layout)
	clean["updated"] = Time.get_datetime_string_from_system(true)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(clean, "\t"))
	f.close()
	return true


static func local_xf(o: Dictionary) -> Transform3D:
	var p: Array = o.get("pos", [0.0, 0.0, 0.0])
	var r: Array = o.get("rot", [0.0, 0.0, 0.0])
	var s: Array = o.get("scale", [1.0, 1.0, 1.0])
	var e := Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2])))
	var basis := Basis.from_euler(e) * Basis.from_scale(Vector3(maxf(0.01, float(s[0])), maxf(0.01, float(s[1])), maxf(0.01, float(s[2]))))
	return Transform3D(basis, Vector3(float(p[0]), float(p[1]), float(p[2])))


static func index_by_id(objects: Array) -> Dictionary:
	var map: Dictionary = {}
	for o_v in objects:
		if o_v is Dictionary:
			map[str((o_v as Dictionary).get("id", ""))] = o_v
	return map


static func world_xf(obj_id: String, by_id: Dictionary, guard: int = 0) -> Transform3D:
	if guard > 48 or not by_id.has(obj_id):
		return Transform3D.IDENTITY
	var o: Dictionary = by_id[obj_id]
	var pid := str(o.get("parent", ""))
	if pid == "" or pid == obj_id or not by_id.has(pid):
		return local_xf(o)
	return world_xf(pid, by_id, guard + 1) * local_xf(o)


static func _collect_meshes(n: Node, out: Array, xf: Transform3D) -> void:
	var cur := xf
	if n is Node3D:
		cur = xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append([(n as MeshInstance3D).mesh, cur])
	for c in n.get_children():
		_collect_meshes(c, out, cur)


static func mesh_aabb(n: Node3D) -> AABB:
	var items: Array = []
	_collect_meshes(n, items, Transform3D.IDENTITY)
	var out := AABB()
	var has := false
	for it in items:
		var mesh: Mesh = it[0]
		var xf: Transform3D = it[1]
		var a: AABB = xf * mesh.get_aabb()
		if not has:
			out = a
			has = true
		else:
			out = out.merge(a)
	return out


## Charge un GLB (importe via ResourceLoader, ou brut via GLTFDocument pour les uploads
## non encore importes) et renvoie un pivot normalise : emprise centree en X/Z, base a Y=0.
static func build_visual(path: String) -> Node3D:
	var inst: Node3D = null
	if ResourceLoader.exists(path):
		var packed := ResourceLoader.load(path) as PackedScene
		if packed != null:
			inst = packed.instantiate() as Node3D
	if inst == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			var err := doc.append_from_file(abs_path, state)
			if err == OK:
				inst = doc.generate_scene(state) as Node3D
	if inst == null:
		return null
	var aabb := mesh_aabb(inst)
	var pivot := Node3D.new()
	pivot.name = path.get_file().get_basename()
	inst.name = "Model"
	pivot.add_child(inst)
	inst.transform = Transform3D(Basis.IDENTITY, Vector3(-aabb.get_center().x, -aabb.position.y, -aabb.get_center().z))
	pivot.set_meta("model_path", path)
	pivot.set_meta("model_size", aabb.size)
	return pivot


static func count_tris(root: Node) -> int:
	var items: Array = []
	_collect_meshes(root, items, Transform3D.IDENTITY)
	var tris := 0
	for it in items:
		var mesh: Mesh = it[0]
		for s in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(s)
			if arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] != null:
				tris += int((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()) / 3
			elif arrays.size() > Mesh.ARRAY_VERTEX and arrays[Mesh.ARRAY_VERTEX] != null:
				tris += int((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return tris


static func load_uploads_index() -> Array:
	if not FileAccess.file_exists(UPLOADS_INDEX):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UPLOADS_INDEX))
	if parsed is Dictionary and (parsed as Dictionary).get("items") is Array:
		var out: Array = []
		for it in ((parsed as Dictionary)["items"] as Array):
			if it is Dictionary:
				out.append(it)
		return out
	if parsed is Array:
		return parsed
	return []


static func save_uploads_index(items: Array) -> bool:
	var f := FileAccess.open(UPLOADS_INDEX, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify({"version": 1, "items": items}, "\t"))
	f.close()
	return true


## Pose les objets du layout dans le jeu (visuel + collisions) au-dessus du terrain.
static func apply_to_builder(layout: Dictionary, builder: Node3D, root_name: String = "LayoutObjects") -> Node3D:
	var root := Node3D.new()
	root.name = root_name
	builder.add_child(root)
	var objs: Array = layout.get("objects", [])
	var by_id := index_by_id(objs)
	for o_v in objs:
		if not (o_v is Dictionary):
			continue
		var o: Dictionary = o_v
		var id := str(o.get("id", ""))
		if id == "":
			continue
		var pivot := build_visual(str(o.get("path", "")))
		if pivot == null:
			continue
		var xf := world_xf(id, by_id)
		pivot.name = "Layout_" + id
		pivot.transform = xf
		pivot.visible = not bool(o.get("hidden", false))
		root.add_child(pivot)
		if bool(o.get("hidden", false)):
			continue
		if builder.has_method("add_layout_collider"):
			var aabb := mesh_aabb(pivot)
			if aabb.size.length() > 0.05:
				var basis := xf.basis.orthonormalized()
				var scl := xf.basis.get_scale().abs()
				var center := xf * aabb.get_center()
				var size := Vector3(aabb.size.x * scl.x, aabb.size.y * scl.y, aabb.size.z * scl.z)
				var cat := str(o.get("category", "uploads"))
				var surface := "concrete"
				if cat in ["premium-vehicles", "premium-work-vehicles", "premium-buses", "premium-aircraft", "premium-boats",
						"premium-farm-machines", "premium-trains", "premium-street-machines", "premium-sci-fi-base-machines",
						"premium-lab-machines", "premium-mining-giants", "premium-garage-and-fuel", "premium-factory-machines"]:
					surface = "metal"
				elif cat in ["premium-living-trees", "premium-blooming-flowers", "premium-gardens", "premium-survival-camp",
						"premium-pirate-island", "premium-medieval-village"]:
					surface = "wood"
				builder.call("add_layout_collider", surface, center, size, basis)
				if builder.get("radar_walls") != null:
					var half_x := size.x * 0.5
					var half_z := size.z * 0.5
					(builder.get("radar_walls") as Array).append({
						"x": center.x - half_x, "z": center.z - half_z,
						"w": size.x, "d": size.z, "kind": "wall",
					})
	return root
