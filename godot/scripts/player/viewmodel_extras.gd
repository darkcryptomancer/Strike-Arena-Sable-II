class_name ViewmodelExtras
extends RefCounted
## Compléments du viewmodel — portage de WeaponModels.js (_buildGunArms,
## makeFlashTexture) et combat.js (_spawnShellCasing) : bras et mains simulés
## en primitives, éclair de bouche additif étoilé et douille en laiton.


# ===========================================================================
# Matériaux tactiques des armes : les GLB Quaternius sont en metallic = 1, ce
# qui les rendait dorés/bruns sous le ciel sable. On remplace par des finitions
# mates : M4A1 noire tactique (garde-main/polymer noir, métal gunmetal), autres
# armes avec leur teinte d'origine mais métal adouci. Cache par arme.
# ===========================================================================
static var _wm_cache: Dictionary = {}
static var _optic_glass_cache: StandardMaterial3D
static var _simple_weapon_cache: StandardMaterial3D


static func _is_optic_glass_material(mat: Material) -> bool:
	if mat == null:
		return false
	var nm := str(mat.resource_name).to_lower()
	return nm.contains("lens") or nm.contains("optic_glass") or nm == "glass"


static func _optic_glass_material() -> StandardMaterial3D:
	if _optic_glass_cache == null:
		var g := StandardMaterial3D.new()
		g.resource_name = "Optic_Glass_Clear"
		g.albedo_color = Color(0.68, 0.86, 1.0, 0.16)
		g.metallic = 0.0
		g.roughness = 0.04
		g.metallic_specular = 0.85
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.cull_mode = BaseMaterial3D.CULL_DISABLED
		g.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		g.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_optic_glass_cache = g
	return _optic_glass_cache


## Version allégée pour le lab de réglage : un seul matériau uni sans texture
## ni normal map sur toute l'arme (le premier rendu 3D compile beaucoup moins
## de shaders). Le verre d'optique reste translucide et garde un nom détectable
## par l'alignement ADS (_find_optic_lens_local).
static func apply_simplified_weapon_materials(gun: Node3D) -> void:
	if gun == null:
		return
	var flat := _simple_weapon_material()
	if gun is MeshInstance3D:
		var root_mi := gun as MeshInstance3D
		root_mi.layers = 2
		_override_surfaces_simple(root_mi, flat)
	for n in gun.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.layers = 2
		_override_surfaces_simple(mi, flat)


static func _override_surfaces_simple(mi: MeshInstance3D, flat: StandardMaterial3D) -> void:
	if mi.mesh == null:
		return
	for surf in range(mi.mesh.get_surface_count()):
		var cur: Material = mi.get_active_material(surf)
		if _is_optic_glass_material(cur):
			mi.set_surface_override_material(surf, _optic_glass_material())
		else:
			mi.set_surface_override_material(surf, flat)


static func _simple_weapon_material() -> StandardMaterial3D:
	if _simple_weapon_cache == null:
		var m := StandardMaterial3D.new()
		m.resource_name = "Lab_Simple_Weapon"
		m.albedo_color = Color(0.40, 0.43, 0.47)
		m.metallic = 0.0
		m.roughness = 0.62
		_simple_weapon_cache = m
	return _simple_weapon_cache


# Finitions par arme pour coller aux vraies références : [couleur, metallic, roughness]
# pour chaque matériau du GLB (wood = mobilier/crosse, black = polymère, darkmetal, metal).
# Couleurs assez claires et métal modéré pour rester lisibles sous l'éclairage sable.
const WEAPON_FINISHES := {
	"ar_m4a1": {
		"wood": [Color("#2b3037"), 0.06, 0.82], "black": [Color("#262a30"), 0.14, 0.70],
		"darkmetal": [Color("#343941"), 0.28, 0.52], "metal": [Color("#4a515b"), 0.36, 0.42],
	},
	"ak47": {
		"wood": [Color("#6d4424"), 0.03, 0.76], "black": [Color("#2a2c30"), 0.18, 0.62],
		"darkmetal": [Color("#3b3e44"), 0.32, 0.50], "metal": [Color("#565b64"), 0.40, 0.40],
	},
	"ar_g3a3": {
		"wood": [Color("#454e35"), 0.04, 0.82], "black": [Color("#2b2f34"), 0.14, 0.68],
		"darkmetal": [Color("#3a3f46"), 0.28, 0.52], "metal": [Color("#545a63"), 0.36, 0.42],
	},
	"uzi": {
		"wood": [Color("#34383e"), 0.10, 0.72], "black": [Color("#272b30"), 0.18, 0.64],
		"darkmetal": [Color("#383d44"), 0.30, 0.50], "metal": [Color("#555c66"), 0.38, 0.40],
	},
	"mp5": {
		"wood": [Color("#2f333a"), 0.08, 0.78], "black": [Color("#262a2f"), 0.16, 0.68],
		"darkmetal": [Color("#363b42"), 0.28, 0.52], "metal": [Color("#515861"), 0.36, 0.42],
	},
	"smg_ump45": {
		"wood": [Color("#3a3f44"), 0.06, 0.78], "black": [Color("#2c3035"), 0.12, 0.72],
		"darkmetal": [Color("#3b4047"), 0.24, 0.56], "metal": [Color("#525861"), 0.32, 0.46],
	},
	"shotgun": {
		"wood": [Color("#5f3d22"), 0.04, 0.78], "black": [Color("#272b30"), 0.16, 0.68],
		"darkmetal": [Color("#373c43"), 0.30, 0.50], "metal": [Color("#555c65"), 0.38, 0.40],
	},
	"awp": {
		"wood": [Color("#5f7044"), 0.04, 0.74], "black": [Color("#272b30"), 0.16, 0.66],
		"darkmetal": [Color("#363b42"), 0.30, 0.50], "metal": [Color("#525960"), 0.38, 0.40],
	},
	"sn_svd": {
		"wood": [Color("#6b4222"), 0.03, 0.76], "black": [Color("#2a2c30"), 0.18, 0.60],
		"darkmetal": [Color("#393d43"), 0.32, 0.48], "metal": [Color("#5a5f67"), 0.40, 0.38],
	},
	"usp": {
		"wood": [Color("#30343a"), 0.08, 0.74], "black": [Color("#26292e"), 0.14, 0.68],
		"darkmetal": [Color("#3c4149"), 0.42, 0.44], "metal": [Color("#5d646e"), 0.50, 0.36],
	},
	"glock": {
		"wood": [Color("#33363b"), 0.06, 0.78], "black": [Color("#26292d"), 0.12, 0.72],
		"darkmetal": [Color("#444a52"), 0.38, 0.46], "metal": [Color("#5f666f"), 0.46, 0.38],
	},
	"pistol_m1911": {
		"wood": [Color("#6f4526"), 0.03, 0.68], "black": [Color("#2a2c30"), 0.20, 0.60],
		"darkmetal": [Color("#4a4f57"), 0.42, 0.42], "metal": [Color("#70767f"), 0.50, 0.32],
	},
	"deagle": {
		"wood": [Color("#222428"), 0.06, 0.72], "black": [Color("#282b30"), 0.14, 0.60],
		"darkmetal": [Color("#5a6068"), 0.42, 0.38], "metal": [Color("#7c838c"), 0.48, 0.32],
	},
	"rev_python": {
		"wood": [Color("#5c3b1f"), 0.03, 0.68], "black": [Color("#1e2430"), 0.24, 0.50],
		"darkmetal": [Color("#223040"), 0.36, 0.42], "metal": [Color("#2f4159"), 0.42, 0.36],
	},
	"rev_m629": {
		"wood": [Color("#5c3d22"), 0.03, 0.70], "black": [Color("#2a2d31"), 0.18, 0.62],
		"darkmetal": [Color("#5e666e"), 0.50, 0.40], "metal": [Color("#8a9199"), 0.58, 0.34],
	},
}

# Les autres armes du catalogue web réutilisent la palette d'une arme proche
# (même famille / même style) : évite 26 palettes redondantes.
const WEAPON_FINISH_ALIASES := {
	"ar_aks74u": "ak47",
	"ar_fal": "ar_m4a1", "ar_m16a1": "ar_m4a1", "ar_m16a4": "ar_m4a1",
	"ar_mk18": "ar_m4a1", "ar_xm177": "ar_m4a1",
	"bp_aug_a1": "ar_g3a3", "bp_aug_a3": "ar_m4a1", "bp_tavor": "ar_g3a3",
	"smg_mp9": "mp5", "smg_mat49": "mp5",
	"pistol_g19": "glock", "pistol_p226": "usp", "pistol_g18": "glock",
	"rev_anaconda": "deagle", "rev_detective": "rev_python", "rev_peacemaker": "rev_python",
	"sg_870": "shotgun", "sg_1897": "shotgun", "sg_ithaca": "shotgun",
	"sg_sawedoff": "shotgun", "sg_shortstock": "shotgun",
	"sn_700": "sn_svd", "sn_awm": "awp", "sn_m24": "awp", "sn_m82": "ar_m4a1",
}


static func _finish_key(mesh_name: String, src: StandardMaterial3D) -> String:
	var nm := (mesh_name + " " + src.resource_name).to_lower()
	if nm.contains("wood"):
		return "wood"
	if nm.contains("black"):
		return "black"
	if nm.contains("darkmetal"):
		return "darkmetal"
	if nm.contains("metal"):
		return "metal"
	# Repli par couleur d'origine : brun => bois, très sombre => black, etc.
	var c := src.albedo_color
	if c.r > c.g * 1.10 and c.g > c.b * 1.05:
		return "wood"
	var lum := c.get_luminance()
	if lum < 0.23:
		return "black"
	if lum < 0.30:
		return "darkmetal"
	return "metal"


## Couleur d'un matériau Guns50 pré-Vinish : palette d'origine des maquettes
## (bois brun sombre + aciers noirs/gris, comme le rendu web styleGun50),
## sans les finitions tactiques recolorées qui « bavaient ».
static func _gun50_style_color(part_name: String, src: Color) -> Color:
	var nm := part_name.to_lower()
	if nm.contains("darkwood"):
		return Color("#5f4334")
	if nm.contains("wood"):
		return Color("#7d5944")
	# Métaux/polymères : on garde la teinte GLB d'origine (acier noir/gris),
	# en neutralisant seulement les reflets bleutés trop marqués.
	var lin := src.srgb_to_linear()
	var r := lin.r
	var g := lin.g
	var b := lin.b
	var mx := maxf(r, maxf(g, b))
	var mn := minf(r, minf(g, b))
	if mx != mn:
		var l := (mn + mx) * 0.5
		var d := mx - mn
		var s := d / (2.0 - mx - mn) if l > 0.5 else d / (mx + mn)
		var h := 0.0
		if mx == r:
			h = ((g - b) / d) + (6.0 if g < b else 0.0)
		elif mx == g:
			h = ((b - r) / d) + 2.0
		else:
			h = ((r - g) / d) + 4.0
		h /= 6.0
		if h > 0.5 and h < 0.75 and s > 0.05:
			# Désature le bleu (métaux bleutés) sans changer la luminosité.
			var gray := lerpf(r, g, 0.35) * 0.5 + b * 0.5
			var out_lin := Color(lerpf(r, gray, 0.75), lerpf(g, gray, 0.75), lerpf(b, gray, 0.75), src.a)
			return out_lin.linear_to_srgb()
	return src


static func apply_weapon_materials(gun: Node3D, weapon_id: String, keep_textures: bool = false,
		force_layer2: bool = true) -> void:
	if gun == null:
		return
	if keep_textures:
		# Modèles Vinish : on conserve les textures/PBR d'origine (acier, polymère,
		# bois, lunettes...), on force juste le calque 2 et le filtrage anisotrope.
		if gun is MeshInstance3D and force_layer2:
			(gun as MeshInstance3D).layers = 2
		for n in gun.find_children("*", "MeshInstance3D", true, false):
			var vmi := n as MeshInstance3D
			if force_layer2:
				vmi.layers = 2
			if vmi.mesh == null:
				continue
			for s in range(vmi.mesh.get_surface_count()):
				var vm: Material = vmi.get_active_material(s)
				# Verre des optiques (Lens / Optic_Glass) : matière noire opaque
				# d'origine remplacée par un verre translucide teinté, pour voir
				# à travers la lunette / le point rouge (UMP-45, PDW, M4A1, etc.).
				if _is_optic_glass_material(vm):
					vmi.set_surface_override_material(s, _optic_glass_material())
					continue
				if vm is BaseMaterial3D:
					var bm := vm as BaseMaterial3D
					bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					# Les materiaux Vinish sont tres metalliques (metal=1) : sans
					# reflets d'environnement ils sortent noirs en ADS dans la passe
					# viewmodel. On garde les textures mais on rend l'eclairage diffus.
					bm.metallic = minf(bm.metallic, 0.35)
					bm.roughness = maxf(bm.roughness, 0.42)
					# Le viewmodel est eclaire dans sa passe dediee sans reflections
					# d'environnement : un leger auto-eclairage garde les textures
					# lisibles (boitier, bois, polymere) au lieu d'une silhouette noire.
					if not bm.emission_enabled:
						bm.emission_enabled = true
						if bm.albedo_texture != null:
							bm.emission = Color(1.0, 1.0, 1.0)
							bm.emission_texture = bm.albedo_texture
						else:
							bm.emission = bm.albedo_color
						bm.emission_energy_multiplier = 0.18
		return
	# Armes Guns50 pré-Vinish : rendu identique au styleGun50 de WeaponModels.js
	# (teinte d'origine, bois brun sombre / acier noir mat, métal 0,08, rugosité 0,55).
	var stack: Array = [gun]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if force_layer2:
			mi.layers = 2
		for surf in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(surf)
			if not (mat is StandardMaterial3D):
				continue
			var src := mat as StandardMaterial3D
			var key := "g50|%s|%d|%s" % [str(mi.name), src.get_instance_id(), str(src.albedo_color)]
			var repl: StandardMaterial3D = _wm_cache.get(key)
			if repl == null:
				var styled := _gun50_style_color(str(mi.name), src.albedo_color)
				repl = StandardMaterial3D.new()
				repl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				repl.albedo_color = styled
				repl.metallic = 0.12
				repl.roughness = 0.46
				repl.metallic_specular = 0.45
				repl.emission_enabled = true
				repl.emission = styled
				repl.emission_energy_multiplier = 0.025
				_wm_cache[key] = repl
			mi.set_surface_override_material(surf, repl)


# ===========================================================================
# Viseur holographique (holographic-sight.glb) monté sur toutes les armes
# sans lunette ; l'ADS s'aligne sur le centre du réticule du viseur.
# ===========================================================================
const HOLO_SIGHT_PATH := "res://assets/models/vinish/ammo-scopes-and-attachments/holographic-sight.glb"
## Centre du réticule rouge dans le repère local de la racine holographic-sight.glb.
const HOLO_RETICLE_LOCAL := Vector3(-0.0049, 0.044226, -0.005)
## Taille physique du viseur dans le viewmodel (1.0 = dimensions GLB ~9 cm).
const HOLO_WORLD_SCALE := 1.0
const VIEW_PRESET_LENGTHS := {
	"pistol": 0.42, "smg": 0.52, "shotgun": 0.82, "sniper": 0.98, "rifle": 0.86,
}
static var _holo_reticle_mat: StandardMaterial3D


static func preset_length_for_category(category: String) -> float:
	return float(VIEW_PRESET_LENGTHS.get(category, 0.86))


## Couleur/diamètre réticule rouge émissif (toujours lisible, même en ADS).
static func _holo_reticle_material() -> StandardMaterial3D:
	if _holo_reticle_mat == null:
		var m := StandardMaterial3D.new()
		m.resource_name = "Holo_Reticle_Red"
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.10, 0.06)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.no_depth_test = false
		_holo_reticle_mat = m
	return _holo_reticle_mat


static func _prepare_holo_sight(sight: Node3D, force_layer2: bool) -> void:
	var stack: Array = [sight]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if force_layer2:
			mi.layers = 2
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			var nm := str(mat.resource_name).to_lower() if mat != null else ""
			if nm.contains("glass"):
				mi.set_surface_override_material(s, _optic_glass_material())
				continue
			if nm.contains("reticle"):
				mi.set_surface_override_material(s, _holo_reticle_material())
				continue
			if mat is BaseMaterial3D:
				var bm := mat as BaseMaterial3D
				bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				bm.metallic = minf(bm.metallic, 0.35)
				bm.roughness = maxf(bm.roughness, 0.45)
				if not bm.emission_enabled:
					bm.emission_enabled = true
					bm.emission = bm.albedo_color
					bm.emission_energy_multiplier = 0.12


## Hauteur du dessus de l'arme en (x_target, z_center) par lancer vertical sur
## les triangles (fiable sur les maillages low-poly à grands triangles qui
## n'ont aucun sommet sous la mire).
static func _scan_top_y(gun: Node3D, x_target: float, _half_x: float,
		z_center: float, _half_z: float) -> float:
	var best := -1e9
	var stack: Array = [[gun, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var n: Node = item[0]
		var px: Transform3D = item[1]
		var local := px
		if n is Node3D:
			local = px * (n as Node3D).transform
		for c in n.get_children():
			stack.append([c, local])
		if not (n is MeshInstance3D):
			continue
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for surf in range(mi.mesh.get_surface_count()):
			var arr: Array = mi.mesh.surface_get_arrays(surf)
			if arr.size() <= Mesh.ARRAY_VERTEX or arr[Mesh.ARRAY_VERTEX] == null:
				continue
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx := PackedInt32Array()
			if arr.size() > Mesh.ARRAY_INDEX and arr[Mesh.ARRAY_INDEX] is PackedInt32Array:
				idx = arr[Mesh.ARRAY_INDEX] as PackedInt32Array
			var tri_count := (idx.size() / 3) if idx.size() > 0 else (verts.size() / 3)
			for t in range(tri_count):
				var i0: int = idx[t * 3] if idx.size() > 0 else t * 3
				var i1: int = idx[t * 3 + 1] if idx.size() > 0 else t * 3 + 1
				var i2: int = idx[t * 3 + 2] if idx.size() > 0 else t * 3 + 2
				var a: Vector3 = local * verts[i0]
				var b: Vector3 = local * verts[i1]
				var c: Vector3 = local * verts[i2]
				var x0 := a.x
				var z0 := a.z
				var x1 := b.x
				var z1 := b.z
				var x2 := c.x
				var z2 := c.z
				var den := (z1 - z2) * (x0 - x2) + (x2 - x1) * (z0 - z2)
				if absf(den) < 1e-9:
					continue
				var w0 := ((z1 - z2) * (x_target - x2) + (x2 - x1) * (z_center - z2)) / den
				var w1 := ((z2 - z0) * (x_target - x2) + (x0 - x2) * (z_center - z2)) / den
				var w2 := 1.0 - w0 - w1
				if w0 >= -0.001 and w1 >= -0.001 and w2 >= -0.001:
					var y := w0 * a.y + w1 * b.y + w2 * c.y
					if y > best:
						best = y
	return best


## Monte le viseur holographique sur une arme Guns50 (repère brut centré :
## canon +X, haut +Y). `centered` contient déjà `gun` (recentré sur raw_center).
## Retourne le nœud du viseur ou null.
static func attach_holographic_sight(centered: Node3D, gun: Node3D, raw: AABB,
		category: String, force_layer2: bool) -> Node3D:
	if centered == null or gun == null or not ResourceLoader.exists(HOLO_SIGHT_PATH):
		return null
	var packed := load(HOLO_SIGHT_PATH) as PackedScene
	if packed == null:
		return null
	var sight := packed.instantiate() as Node3D
	if sight == null:
		return null
	sight.name = "HolographicSight"
	# Même échelle relative que le viewmodel : taille GLB ~9 cm pour une arme
	# mise à l'échelle preset_len / max_dim dans le repère gun_root.
	var max_dim := maxf(raw.size.x, maxf(raw.size.y, raw.size.z))
	var preset_len := preset_length_for_category(category)
	var local_scale := HOLO_WORLD_SCALE * max_dim / maxf(0.05, preset_len)
	# Repère brut de l'arme : canon +X, crosse -X, largeur Z. Le viseur GLB a
	# la même orientation (visée +X, réticule face -X) : aucune rotation.
	var length := maxf(0.05, raw.size.x)
	var target_x := raw.position.x + raw.size.x * 0.42
	var z_center := raw.position.z + raw.size.z * 0.5
	var sight_len_raw := 0.088 * local_scale
	var top_y := _scan_top_y(gun, target_x, maxf(0.5 * sight_len_raw, 0.03 * length),
		z_center, maxf(0.5 * raw.size.z, 0.02 * max_dim))
	if top_y < -1e8:
		top_y = raw.end.y
	sight.scale = Vector3.ONE * local_scale
	sight.position = Vector3(target_x, top_y, z_center)
	centered.add_child(sight)
	_prepare_holo_sight(sight, force_layer2)
	return sight


# ===========================================================================
# Bras et mains simulés (_buildGunArms)
# ===========================================================================
static func _material(hex: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = roughness
	m.metallic = metallic
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _no_shadow(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _add_limb(parent: Node3D, from: Vector3, to: Vector3, r0: float, r1: float,
		material: Material) -> MeshInstance3D:
	var dir := to - from
	var length := dir.length()
	if length < 0.0001:
		return null
	var mesh := CylinderMesh.new()
	mesh.top_radius = r1
	mesh.bottom_radius = r0
	mesh.height = length
	mesh.radial_segments = 10
	mesh.rings = 1
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	var q := Quaternion(Vector3.UP, dir.normalized())
	mi.transform = Transform3D(Basis(q), from + dir * 0.5)
	parent.add_child(mi)
	return mi


## Tube organique lissé le long d'une polyligne (rayons variables, bouchons
## arrondis, normales lissées) : avant-bras, doigts, pouce sans cassures.
static func _add_tube(parent: Node3D, points: Array, radii: Array, material: Material,
		radial: int = 10) -> MeshInstance3D:
	var rings := points.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for i in range(rings):
		var p: Vector3 = points[i]
		var dir: Vector3
		if i == 0:
			dir = (points[1] as Vector3) - p
		elif i == rings - 1:
			dir = p - (points[i - 1] as Vector3)
		else:
			dir = ((points[i + 1] as Vector3) - p).normalized() + (p - (points[i - 1] as Vector3)).normalized()
		if dir.length() < 0.0001:
			dir = Vector3(0.0, 0.0, -1.0)
		dir = dir.normalized()
		var ref := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
		var sx := dir.cross(ref).normalized()
		var sy := sx.cross(dir).normalized()
		for j in range(radial):
			var a := TAU * float(j) / float(radial)
			var n := sx * cos(a) + sy * sin(a)
			verts.append(p + n * float(radii[i]))
			norms.append(n)
	for i in range(rings - 1):
		for j in range(radial):
			var j2 := (j + 1) % radial
			var a := i * radial + j
			var b := i * radial + j2
			var c := (i + 1) * radial + j
			var d := (i + 1) * radial + j2
			idx.append_array(PackedInt32Array([a, c, b, b, c, d]))
	# Bouchons arrondis aux deux extrémités
	for ei in [0, rings - 1]:
		var end_i: int = int(ei)
		var p: Vector3 = points[end_i]
		var d2: Vector3
		if end_i == 0:
			d2 = (points[0] as Vector3) - (points[1] as Vector3)
		else:
			d2 = (points[rings - 1] as Vector3) - (points[rings - 2] as Vector3)
		d2 = d2.normalized()
		var tip := p + d2 * float(radii[end_i]) * 0.6
		var ci := verts.size()
		verts.append(tip)
		norms.append(d2)
		for j in range(radial):
			var j2 := (j + 1) % radial
			var a2: int = end_i * radial + j
			var b2: int = end_i * radial + j2
			if end_i == 0:
				idx.append_array(PackedInt32Array([ci, a2, b2]))
			else:
				idx.append_array(PackedInt32Array([ci, b2, a2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _add_sphere(parent: Node3D, radius: float, material: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _add_box(parent: Node3D, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _add_capsule(parent: Node3D, radius: float, length: float, material: Material) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length + radius * 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _add_cylinder(parent: Node3D, r_top: float, r_bottom: float, height: float,
		material: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r_top
	mesh.bottom_radius = r_bottom
	mesh.height = height
	mesh.radial_segments = 10
	mesh.rings = 1
	var mi := _no_shadow(MeshInstance3D.new())
	mi.mesh = mesh
	mi.material_override = material
	parent.add_child(mi)
	return mi


static func _make_materials() -> Dictionary:
	return {
		"glove": _material("#23272c", 0.84, 0.04),
		"glove2": _material("#30353c", 0.78, 0.05),
		"pad": _material("#131619", 0.9, 0.06),
		"skin": _material("#c49474", 0.74, 0.02),
		"sleeve": _material("#535a40", 0.93, 0.02),
		"sleeve_dark": _material("#474d38", 0.93, 0.02),
		"cuff": _material("#1a1e22", 0.9, 0.03),
		"strap": _material("#6a7059", 0.86, 0.06),
		"buckle": _material("#8a8f96", 0.4, 0.7),
	}


## Main gantée organique : paume galbée, doigts enroulés en tubes courbes
## continus autour de la poignée, pouce en opposition, poignet raccordé à la
## manche sans rupture (fini les capsules éparpillées et les blocs déformés).
static func _make_hand(mats: Dictionary, side: float) -> Node3D:
	var hand := Node3D.new()
	hand.rotation_order = EULER_ORDER_XYZ
	hand.rotation = Vector3(-0.14, side * 0.18, side * -0.08)

	# Paume souple + dos de main renforcé + protège-phalanges
	var palm := _add_sphere(hand, 0.036, mats["glove"])
	palm.scale = Vector3(0.72, 0.92, 1.15)
	palm.position = Vector3(side * -0.006, 0.002, -0.006)
	var back := _add_sphere(hand, 0.028, mats["glove2"])
	back.scale = Vector3(0.55, 0.95, 1.05)
	back.position = Vector3(side * 0.018, 0.006, -0.004)
	var knuckle := _add_sphere(hand, 0.022, mats["pad"])
	knuckle.scale = Vector3(0.5, 0.95, 0.9)
	knuckle.position = Vector3(side * 0.024, 0.004, -0.026)

	# Quatre doigts : tubes courbes continus enroulés autour de la poignée
	for i in range(4):
		var y := -0.027 + float(i) * 0.016
		var fl := 0.012 if i == 3 else 0.0
		_add_tube(hand, [
			Vector3(side * 0.012, y + 0.004, -0.022),
			Vector3(side * -0.010, y + 0.002, -0.030),
			Vector3(side * -0.030, y, -0.034 + fl * 0.2),
			Vector3(side * -0.040, y - 0.003, -0.024 + fl),
			Vector3(side * -0.036, y - 0.005, -0.014 + fl),
		], [0.0105, 0.0102, 0.0095, 0.0086, 0.0072], mats["glove"], 8)

	# Pouce en opposition, enroulé au-dessus de la poignée
	_add_tube(hand, [
		Vector3(side * -0.008, 0.026, -0.002),
		Vector3(side * -0.024, 0.026, -0.012),
		Vector3(side * -0.036, 0.014, -0.022),
		Vector3(side * -0.038, 0.002, -0.028),
	], [0.0125, 0.012, 0.0105, 0.0085], mats["glove"], 8)

	# Poignet ganté puis manchette, raccord lisse avec la peau de l'avant-bras
	_add_tube(hand, [
		Vector3(side * 0.004, -0.004, 0.010),
		Vector3(side * 0.008, -0.010, 0.052),
		Vector3(side * 0.010, -0.014, 0.080),
	], [0.037, 0.036, 0.038], mats["cuff"], 12)
	var band := _add_cylinder(hand, 0.040, 0.042, 0.018, mats["strap"])
	band.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	band.position = Vector3(side * 0.010, -0.014, 0.074)
	var buckle := _add_box(hand, Vector3(0.012, 0.016, 0.009), mats["buckle"])
	buckle.position = Vector3(side * 0.038, 0.008, 0.074)
	return hand


## Bras complet : poignet en peau, manche olive lissée d'un seul tenant jusqu'à
## l'épaule (hors champ), manchette roulée et boucle — bien visible à l'écran.
static func _make_arm(mats: Dictionary, hand_pos: Vector3, side: float, long: bool) -> Node3D:
	var arm := Node3D.new()
	arm.position = hand_pos
	arm.add_child(_make_hand(mats, side))

	var wrist_start := Vector3(side * 0.010, -0.014, 0.078)
	var skin_start := Vector3(side * 0.012, -0.018, 0.104)
	var sleeve_start := Vector3(side * 0.016, -0.024, 0.15)
	var mid := Vector3(side * (0.07 if long else 0.055), -0.16 if long else -0.13,
		0.21 if long else 0.16)
	var elbow := Vector3(side * (0.14 if long else 0.11), -0.33 if long else -0.27,
		0.30 if long else 0.23)
	var upper_end := elbow + Vector3(side * 0.05, -0.12, 0.14)
	var sleeve_mat: Material = mats["sleeve"] if side > 0.0 else mats["sleeve_dark"]
	var dark_mat: Material = mats["sleeve_dark"] if side > 0.0 else mats["sleeve"]

	# Poignet / début d'avant-bras à découvert (peau)
	_add_tube(arm, [wrist_start, skin_start], [0.029, 0.036], mats["skin"], 12)
	# Manche olive en un seul tube fuselé, sans cassure ni joint visible
	_add_tube(arm, [sleeve_start, sleeve_start.lerp(mid, 0.6), mid, elbow, upper_end],
		[0.045, 0.050, 0.055, 0.062, 0.068], sleeve_mat, 12)
	var d0 := (mid - sleeve_start).normalized()
	var q := Basis(Quaternion(Vector3.UP, d0))
	# Manchette roulée + liseré + boucle + poche de manche
	var roll := _add_cylinder(arm, 0.052, 0.056, 0.036, mats["strap"])
	roll.transform = Transform3D(q, sleeve_start.lerp(mid, 0.25))
	var edge := _add_cylinder(arm, 0.047, 0.050, 0.016, mats["cuff"])
	edge.transform = Transform3D(q, sleeve_start.lerp(mid, 0.08))
	var buckle := _add_box(arm, Vector3(0.014, 0.022, 0.018), mats["buckle"])
	buckle.transform = Transform3D(q, sleeve_start.lerp(mid, 0.45) + Vector3(side * 0.05, 0.012, 0.0))
	var patch := _add_capsule(arm, 0.012, 0.075, dark_mat)
	patch.transform = Transform3D(q, mid.lerp(elbow, 0.35) + Vector3(side * 0.03, 0.0, 0.0))
	return arm


const HAND_LAYOUT := {
	"melee": {"right": Vector3(0.0, -0.04, 0.07), "left": Vector3(-0.025, -0.055, 0.01), "long": false},
	"pistol": {"right": Vector3(0.0, -0.045, 0.06), "left": Vector3(-0.035, -0.055, 0.02), "long": false},
	"smg": {"right": Vector3(0.0, -0.04, 0.08), "left": Vector3(-0.01, -0.035, -0.14), "long": true},
	"rifle": {"right": Vector3(0.0, -0.04, 0.10), "left": Vector3(-0.01, -0.035, -0.18), "long": true},
	"shotgun": {"right": Vector3(0.0, -0.04, 0.10), "left": Vector3(-0.01, -0.035, -0.18), "long": true},
	"sniper": {"right": Vector3(0.0, -0.04, 0.12), "left": Vector3(-0.01, -0.035, -0.22), "long": true},
}


static func build_arms(parent: Node3D, preset_pos: Vector3, category: String = "rifle") -> Node3D:
	var mats := _make_materials()
	var layout: Dictionary = HAND_LAYOUT.get(category, HAND_LAYOUT["rifle"])
	var arms := Node3D.new()
	arms.name = "GunArms"
	arms.add_child(_make_arm(mats, preset_pos + (layout["right"] as Vector3), 1.0, bool(layout["long"])))
	arms.add_child(_make_arm(mats, preset_pos + (layout["left"] as Vector3), -1.0, bool(layout["long"])))
	parent.add_child(arms)
	return arms


# ===========================================================================
# Éclair de bouche (makeFlashTexture de WeaponViewModel.js)
# ===========================================================================
static func make_flash_texture(with_spikes: bool) -> ImageTexture:
	const S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var spikes: Array = []
	if with_spikes:
		for i in range(7):
			var a := (float(i) / 7.0) * TAU + 0.35
			spikes.append({
				"c": cos(a),
				"s": sin(a),
				"len": 62.0 if i % 2 == 0 else 34.0,
			})
	for y in range(S):
		var dy := float(y) + 0.5 - 64.0
		for x in range(S):
			var dx := float(x) + 0.5 - 64.0
			var r := sqrt(dx * dx + dy * dy) / 62.0
			var br := 0.0
			var bg := 0.0
			var bb := 0.0
			var ba := 0.0
			if r <= 0.22:
				var t := clampf(r / 0.22, 0.0, 1.0)
				br = 255.0
				bg = lerpf(255.0, 232.0, t)
				bb = lerpf(240.0, 160.0, t)
				ba = lerpf(1.0, 0.95, t)
			elif r <= 0.5:
				var t := (r - 0.22) / 0.28
				br = 255.0
				bg = lerpf(232.0, 176.0, t)
				bb = lerpf(160.0, 64.0, t)
				ba = lerpf(0.95, 0.42, t)
			elif r <= 1.0:
				var t := (r - 0.5) / 0.5
				br = 255.0
				bg = lerpf(176.0, 120.0, t)
				bb = lerpf(64.0, 20.0, t)
				ba = lerpf(0.42, 0.0, t)
			# Émission additive : E = couleur * alpha
			var er := br * ba
			var eg := bg * ba
			var eb := bb * ba
			var total_a := ba
			for sp in spikes:
				var proj := dx * float(sp["c"]) + dy * float(sp["s"])
				var slen: float = float(sp["len"])
				if proj < 0.0 or proj > slen:
					continue
				var perp := absf(-dx * float(sp["s"]) + dy * float(sp["c"]))
				var halfw := 4.5 * (1.0 - proj / slen)
				if perp > halfw:
					continue
				var st := clampf(proj / slen, 0.0, 1.0)
				var sa := 0.95 * (1.0 - st)
				er += 255.0 * sa
				eg += lerpf(246.0, 150.0, st) * sa
				eb += lerpf(214.0, 32.0, st) * sa
				total_a = minf(1.0, total_a + sa)
			if total_a > 0.001:
				img.set_pixel(x, y, Color(
					clampf(er / total_a / 255.0, 0.0, 1.0),
					clampf(eg / total_a / 255.0, 0.0, 1.0),
					clampf(eb / total_a / 255.0, 0.0, 1.0),
					total_a
				))
	return ImageTexture.create_from_image(img)


static func make_flash_material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	return m


# ===========================================================================
# Impacts de balle : impact réaliste (trou irrégulier + éclat clair + fissures)
# ===========================================================================
static func make_impact_texture() -> ImageTexture:
	const S := 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var col_hole := Color(0.065, 0.058, 0.050, 0.97)
	var col_rim := Color(0.80, 0.74, 0.64, 0.55)
	var col_crack := Color(0.11, 0.095, 0.08, 0.62)
	for y in range(S):
		var dy := (float(y) + 0.5 - 48.0) / 48.0
		for x in range(S):
			var dx := (float(x) + 0.5 - 48.0) / 48.0
			var r := sqrt(dx * dx + dy * dy)
			if r > 1.0:
				continue
			var ang := atan2(dy, dx)
			# Contour irrégulier du trou (bruit angulaire déterministe)
			var edge := 0.23 + 0.035 * sin(ang * 5.0 + 0.8) + 0.022 * sin(ang * 9.0 + 2.1) \
				+ 0.016 * sin(ang * 13.0 + 0.3)
			var in_hole := 1.0 - smoothstep(edge - 0.035, edge + 0.015, r)
			# Éclat clair (poussière de mur / peinture) juste autour du trou
			var rim := (1.0 - smoothstep(edge + 0.08, edge + 0.34, r)) * (1.0 - in_hole)
			rim *= 0.65 + 0.35 * sin(ang * 7.0 + 1.1)
			# Fissures radiales
			var crack := 0.0
			for k in range(5):
				var ca := float(k) * 1.2566 + 0.4
				var da := absf(wrapf(ang - ca, -PI, PI))
				if da < 0.085:
					var reach := 0.58 + 0.12 * sin(ang * 17.0 + float(k) * 2.3)
					if r < reach:
						crack = maxf(crack, (1.0 - r / reach) * 0.6 * (1.0 - da / 0.085))
			crack *= (1.0 - in_hole)
			# Halo de frottement sombre très diffus
			var halo := (1.0 - smoothstep(edge * 0.5, 0.95, r)) * 0.16 * (1.0 - in_hole)
			var col := Color(0, 0, 0, 0)
			var a := 0.0
			if halo > 0.001:
				col = Color(0.16, 0.14, 0.12)
				a = halo
			if rim > 0.001:
				col = col_rim
				a = maxf(a, rim * 0.55)
			if crack > 0.001:
				col = col.lerp(col_crack, clampf(crack * 2.2, 0.0, 1.0))
				a = maxf(a, crack)
			if in_hole > 0.001:
				col = col.lerp(col_hole, in_hole)
				a = maxf(a, in_hole * 0.97)
			if a > 0.001:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, clampf(a, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


static var _impact_tex_shared: ImageTexture
static var _impact_mat_shared: StandardMaterial3D


## Matériau d'impact partagé (joueur + cibles) : créé une seule fois et
## précompilé au chargement pour éviter tout freeze au premier tir.
static func shared_impact_material() -> StandardMaterial3D:
	if _impact_mat_shared == null:
		_impact_tex_shared = make_impact_texture()
		_impact_mat_shared = make_impact_material(_impact_tex_shared)
	return _impact_mat_shared


static func make_impact_material(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = tex
	m.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return m


# ===========================================================================
# Douille en laiton (_spawnShellCasing de combat.js)
# ===========================================================================
static func make_shell_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.011
	mesh.bottom_radius = 0.013
	mesh.height = 0.034
	mesh.radial_segments = 6
	mesh.rings = 1
	return mesh


static func make_shell_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#c9a227")
	m.roughness = 0.35
	m.metallic = 0.85
	return m
