extends Node
## Otomatis mendeteksi & memasang tekstur PBR dari res://assets/textures/suramadu/
## ke jembatan Suramadu & langit tanpa mengubah scripts/main.gd.

const TEX_DIR := "res://assets/textures/suramadu/"

var mat_asphalt: Material
var mat_concrete: StandardMaterial3D
var mat_paving: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_terrain: StandardMaterial3D
var sky_tex: Texture2D = null


func _ready() -> void:
	_scan_and_build_materials()
	get_tree().node_added.connect(_on_node_added)
	call_deferred("_apply_to_scene")


func _scan_and_build_materials() -> void:
	var files: PackedStringArray = DirAccess.get_files_at(TEX_DIR)
	if files.is_empty():
		push_warning("Folder tekstur kosong atau belum ter-import: " + TEX_DIR)
		return

	mat_asphalt = _build_wet_asphalt(files)
	mat_concrete = _build_pbr(files, ["concrete", "beton", "plaster"], Vector3(0.35, 0.35, 0.35), 0.85, 0.05)
	mat_paving = _build_pbr(files, ["sidewalk", "paving", "brick", "tile", "trotoar"], Vector3(0.5, 0.5, 0.5), 0.82, 0.05)
	mat_metal = _build_pbr(files, ["metal", "steel", "iron", "kabel"], Vector3(1.0, 1.0, 1.0), 0.35, 0.88)
	mat_water = _build_pbr(files, ["water", "ocean", "sea", "laut"], Vector3(0.08, 0.08, 0.08), 0.18, 0.12)
	# Land is always opaque and matte; preserve vertex-painted grass/soil colors.
	mat_terrain = StandardMaterial3D.new()
	mat_terrain.vertex_color_use_as_albedo = true
	mat_terrain.roughness = 0.98
	mat_terrain.metallic = 0.0
	if mat_water != null:
		mat_water.albedo_color = Color(0.10, 0.27, 0.34, 1.0)
		mat_water.normal_scale = 0.28

	for f in files:
		var low := f.to_lower()
		if low.ends_with(".exr") or low.ends_with(".hdr"):
			sky_tex = _load_texture(TEX_DIR + f)
			break


func _load_texture(path: String) -> Texture2D:
	# Guard against un-imported textures (fresh clone before editor import)
	# so startup does not spam "No loader found" errors.
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _build_wet_asphalt(files: PackedStringArray) -> Material:
	var shader := load("res://shaders/wet_asphalt.gdshader") as Shader
	if shader == null:
		return _build_pbr(files, ["asphalt", "road", "aspal"], Vector3(0.25, 0.25, 0.25), 0.78, 0.05)

	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("uv_scale", Vector2(2.0, 24.0))
	material.set_shader_parameter("wetness", 0.62)
	material.set_shader_parameter("puddle_threshold", 0.52)
	material.set_shader_parameter("base_roughness", 0.82)
	# Ripples are disabled on the mobile profile to keep fragment cost predictable.
	material.set_shader_parameter("enable_rain_ripples", GraphicsManager.load_saved_time_mode() == "hujan" and GraphicsManager.load_saved_preset() in ["high", "extreme"])

	for file_name in files:
		var low := file_name.to_lower()
		var path := TEX_DIR + file_name
		var texture := _load_texture(path)
		if texture == null:
			continue
		if low == "asphalt_albedo.jpg":
			material.set_shader_parameter("albedo_tex", texture)
			material.set_shader_parameter("use_albedo_tex", true)
		elif low == "asphalt_normal.jpg":
			material.set_shader_parameter("normal_tex", texture)
			material.set_shader_parameter("use_normal_tex", true)
		elif low == "asphalt_rough.jpg":
			material.set_shader_parameter("roughness_tex", texture)
			material.set_shader_parameter("use_roughness_tex", true)
	return material


func _build_pbr(files: PackedStringArray, keywords: Array[String], uv_scale: Vector3, rough: float, metal: float) -> StandardMaterial3D:
	var albedo_path := ""
	var normal_path := ""
	var rough_path := ""

	for f in files:
		if f.ends_with(".import"):
			continue
		var low := f.to_lower()
		var matched := false
		for kw in keywords:
			if kw in low:
				matched = true
				break
		if not matched:
			continue

		if "color" in low or "albedo" in low or "diff" in low:
			albedo_path = TEX_DIR + f
		elif "normal" in low or "nrm" in low:
			normal_path = TEX_DIR + f
		elif "rough" in low:
			rough_path = TEX_DIR + f
		elif albedo_path == "" and (low.ends_with(".jpg") or low.ends_with(".png") or low.ends_with(".webp")):
			albedo_path = TEX_DIR + f

	if albedo_path == "" and normal_path == "" and rough_path == "":
		return null

	var mat := StandardMaterial3D.new()
	if albedo_path != "":
		mat.albedo_texture = _load_texture(albedo_path)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	mat.roughness = rough
	mat.metallic = metal

	if normal_path != "":
		mat.normal_enabled = true
		mat.normal_texture = _load_texture(normal_path)
		mat.normal_scale = 1.0
	if rough_path != "":
		mat.roughness_texture = _load_texture(rough_path)

	return mat


func _on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		_apply_to_mesh(node as MeshInstance3D)
	elif node is WorldEnvironment:
		_apply_sky(node as WorldEnvironment)


func _apply_to_scene() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	_walk_tree(root)


func _walk_tree(n: Node) -> void:
	if n is MeshInstance3D:
		_apply_to_mesh(n as MeshInstance3D)
	elif n is WorldEnvironment:
		_apply_sky(n as WorldEnvironment)
	for child in n.get_children():
		_walk_tree(child)


func _apply_to_mesh(mi: MeshInstance3D) -> void:
	# Jangan timpa mesh yang sudah diberi material/shader khusus (wet_asphalt, suramadu_water, car_paint, dll).
	if mi.material_override != null:
		return
	var n := mi.name.to_lower()
	# Never classify land as water or reflective bridge material. Terrain keeps
	# its vertex-painted grass/soil palette and uses an opaque matte material.
	if "terrain" in n or "ground" in n or "grass" in n or "soil" in n or "land" in n:
		if mat_terrain != null:
			mi.material_override = mat_terrain
		return
	# Jangan timpa mobil pemain, lalu lintas, atau laut utama yang memakai shader khusus.
	if "porsche" in n or "car" in n or "wheel" in n or "traffic" in n or "selatmaduraocean" in n:
		return

	if ("road" in n or "asphalt" in n or "aspal" in n or "deck" in n or "jalan" in n) and mat_asphalt != null:
		mi.material_override = mat_asphalt
	elif ("cable" in n or "wire" in n or "stay" in n or "kabel" in n or "lamp" in n or "pole" in n) and mat_metal != null:
		mi.material_override = mat_metal
	elif ("sidewalk" in n or "walk" in n or "trotoar" in n or "paving" in n) and mat_paving != null:
		mi.material_override = mat_paving
	elif ("water" in n or "sea" in n or "ocean" in n or "laut" in n) and mat_water != null:
		mi.material_override = mat_water
	elif ("pylon" in n or "pillar" in n or "tower" in n or "barrier" in n or "concrete" in n or "beton" in n or "bridge" in n) and mat_concrete != null:
		mi.material_override = mat_concrete


func _apply_sky(we: WorldEnvironment) -> void:
	# Jangan timpa skybox/exposure jika scene sudah memiliki konfigurasi Environment dari GraphicsManager.
	if we.environment != null and we.environment.sky != null:
		return
	if sky_tex == null:
		return
	if we.environment == null:
		we.environment = Environment.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = sky_tex
	var sky := Sky.new()
	sky.sky_material = sky_mat
	we.environment.background_mode = Environment.BG_SKY
	we.environment.sky = sky
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	we.environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	we.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment.tonemap_exposure = 1.18
