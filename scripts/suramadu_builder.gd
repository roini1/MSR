extends Node3D

const HDR_PATHS: Array[String] = [
	"res://assets/textures/rogland_clear_night_2k.hdr",
	"res://assets/env/night_sky.hdr"
]
const ASPHALT_DIFF: String = "res://assets/textures/asphalt_02_diff_2k.jpg"
const ASPHALT_NOR: String = "res://assets/textures/asphalt_02_nor_gl_2k.jpg"
const ASPHALT_ROUGH: String = "res://assets/textures/asphalt_02_rough_2k.jpg"

const CONCRETE_DIFF: String = "res://assets/textures/t_concrete_wall_002_diffuse_2k.jpg"
const CONCRETE_NOR: String = "res://assets/textures/t_concrete_wall_002_nor_gl_2k.jpg"
const CONCRETE_ROUGH: String = "res://assets/textures/t_concrete_wall_002_rough_2k.jpg"

const HOUSE_1_PATH: String = "res://assets/env/house_1.glb"
const HOUSE_2_PATH: String = "res://assets/env/house_2.glb"
const PALM_PATH: String = "res://assets/env/palm_trees.glb"

var asphalt_mat: StandardMaterial3D
var concrete_mat: StandardMaterial3D
var line_mat: StandardMaterial3D
var lamp_pole_mat: StandardMaterial3D
var lamp_bulb_mat: StandardMaterial3D

var house_1_scene: PackedScene
var house_2_scene: PackedScene
var palm_scene: PackedScene

func _ready() -> void:
	_setup_environment()
	_setup_materials()
	_preload_models()

	var mode: String = "suramadu"
	if has_node("/root/GameState"):
		mode = str(get_node("/root/GameState").get("selected_mode"))

	if mode == "sandbox":
		_build_madura_sandbox()
	else:
		_build_suramadu_bridge()

func _setup_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()

	var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
	for p in HDR_PATHS:
		if ResourceLoader.exists(p):
			sky_mat.panorama = load(p) as Texture2D
			break

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 1.0
	env.ambient_light_color = Color(0.48, 0.58, 0.78)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.08, 0.16)
	env.fog_density = 0.001

	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	moon.light_color = Color(0.62, 0.72, 0.95)
	moon.light_energy = 0.75
	moon.shadow_enabled = false
	add_child(moon)

func _setup_materials() -> void:
	# Aspal PBR
	asphalt_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(ASPHALT_DIFF):
		asphalt_mat.albedo_texture = load(ASPHALT_DIFF) as Texture2D
	else:
		asphalt_mat.albedo_color = Color(0.12, 0.13, 0.15)

	if ResourceLoader.exists(ASPHALT_NOR):
		asphalt_mat.normal_enabled = true
		asphalt_mat.normal_texture = load(ASPHALT_NOR) as Texture2D
		asphalt_mat.normal_scale = 1.0

	if ResourceLoader.exists(ASPHALT_ROUGH):
		asphalt_mat.roughness_texture = load(ASPHALT_ROUGH) as Texture2D
	asphalt_mat.roughness = 0.65
	asphalt_mat.uv1_scale = Vector3(6.0, 90.0, 1.0)

	# Beton PBR
	concrete_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(CONCRETE_DIFF):
		concrete_mat.albedo_texture = load(CONCRETE_DIFF) as Texture2D
	else:
		concrete_mat.albedo_color = Color(0.38, 0.39, 0.42)

	if ResourceLoader.exists(CONCRETE_NOR):
		concrete_mat.normal_enabled = true
		concrete_mat.normal_texture = load(CONCRETE_NOR) as Texture2D

	if ResourceLoader.exists(CONCRETE_ROUGH):
		concrete_mat.roughness_texture = load(CONCRETE_ROUGH) as Texture2D
	concrete_mat.roughness = 0.75
	concrete_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)

	line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.92, 0.92, 0.94)
	line_mat.roughness = 0.55

	lamp_pole_mat = StandardMaterial3D.new()
	lamp_pole_mat.albedo_color = Color(0.2, 0.22, 0.25)
	lamp_pole_mat.metallic = 0.5
	lamp_pole_mat.roughness = 0.4

	lamp_bulb_mat = StandardMaterial3D.new()
	lamp_bulb_mat.albedo_color = Color(1.0, 0.92, 0.75)
	lamp_bulb_mat.emission_enabled = true
	lamp_bulb_mat.emission = Color(1.0, 0.88, 0.65)
	lamp_bulb_mat.emission_energy_multiplier = 2.6

func _preload_models() -> void:
	if ResourceLoader.exists(HOUSE_1_PATH):
		house_1_scene = load(HOUSE_1_PATH) as PackedScene
	if ResourceLoader.exists(HOUSE_2_PATH):
		house_2_scene = load(HOUSE_2_PATH) as PackedScene
	if ResourceLoader.exists(PALM_PATH):
		palm_scene = load(PALM_PATH) as PackedScene

func _make_static_box(size: Vector3, pos: Vector3, mat: Material, with_collision: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

	if with_collision:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = pos
		var col: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		col.shape = shape
		sb.add_child(col)
		add_child(sb)
	return mi

func _spawn_street_lamp(pos: Vector3, facing_dir: float) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.12
	cyl.height = 7.2
	pole.mesh = cyl
	pole.material_override = lamp_pole_mat
	pole.position = pos + Vector3(0.0, 3.6, 0.0)
	add_child(pole)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(1.8, 0.1, 0.1)
	arm.mesh = arm_box
	arm.material_override = lamp_pole_mat
	arm.position = pos + Vector3(facing_dir * 0.9, 7.1, 0.0)
	add_child(arm)

	var bulb: MeshInstance3D = MeshInstance3D.new()
	var b_box: BoxMesh = BoxMesh.new()
	b_box.size = Vector3(0.55, 0.12, 0.25)
	bulb.mesh = b_box
	bulb.material_override = lamp_bulb_mat
	bulb.position = pos + Vector3(facing_dir * 1.65, 6.98, 0.0)
	add_child(bulb)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = pos + Vector3(facing_dir * 1.65, 6.5, 0.0)
	light.light_color = Color(1.0, 0.88, 0.68)
	light.light_energy = 2.4
	light.omni_range = 22.0
	light.shadow_enabled = false
	add_child(light)

func _spawn_scaled_model(scene: PackedScene, pos: Vector3, rot_y_deg: float, target_height: float) -> void:
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	add_child(inst)
	inst.position = pos
	inst.rotation_degrees.y = rot_y_deg

	var aabb: AABB = _get_combined_aabb(inst)
	if aabb.size.y > 0.01:
		var s: float = target_height / aabb.size.y
		inst.scale = Vector3.ONE * s
		# Menempelkan model pas di atas permukaan tanah (Y = 0.0)
		inst.position.y = -aabb.position.y * s

func _get_combined_aabb(node: Node) -> AABB:
	var result: AABB = AABB()
	var has_aabb: bool = false
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			result = mi.mesh.get_aabb()
			has_aabb = true
	for child in node.get_children():
		var child_aabb: AABB = _get_combined_aabb(child)
		if child_aabb.size != Vector3.ZERO:
			if has_aabb:
				result = result.merge(child_aabb)
			else:
				result = child_aabb
				has_aabb = true
	return result

func _build_madura_sandbox() -> void:
	var road_len: float = 1200.0
	var road_width: float = 16.0

	# Daratan Madura - warna tanah tropis gelap natural menyatu dengan pepohonan
	var ground_mat: StandardMaterial3D = concrete_mat.duplicate() as StandardMaterial3D
	ground_mat.albedo_color = Color(0.14, 0.18, 0.12)
	ground_mat.uv1_scale = Vector3(120.0, 120.0, 1.0)
	_make_static_box(Vector3(1600.0, 1.0, 1600.0), Vector3(0.0, -0.52, -road_len * 0.3), ground_mat, true)

	# Jalan Utama PBR (tidak melayang, sejajar tanah)
	_make_static_box(Vector3(road_width, 0.1, road_len), Vector3(0.0, -0.05, -road_len * 0.45), asphalt_mat, true)

	# Trotoar pinggir jalan rapi
	_make_static_box(Vector3(2.5, 0.2, road_len), Vector3(-road_width * 0.5 - 1.25, 0.05, -road_len * 0.45), concrete_mat, true)
	_make_static_box(Vector3(2.5, 0.2, road_len), Vector3(road_width * 0.5 + 1.25, 0.05, -road_len * 0.45), concrete_mat, true)

	var z_line: float = 20.0
	while z_line > -road_len + 20.0:
		_make_static_box(Vector3(0.22, 0.02, 4.5), Vector3(0.0, 0.01, z_line), line_mat, false)
		z_line -= 11.0

	var z: float = 0.0
	var idx: int = 0
	while z > -road_len + 80.0:
		_spawn_street_lamp(Vector3(-road_width * 0.5 - 0.8, 0.0, z), 1.0)
		_spawn_street_lamp(Vector3(road_width * 0.5 + 0.8, 0.0, z - 18.0), -1.0)

		var h_scene_left: PackedScene = house_1_scene if (idx % 2 == 0) else house_2_scene
		var h_scene_right: PackedScene = house_2_scene if (idx % 2 == 0) else house_1_scene

		# Menempatkan rumah grounded di trotoar (Y = 0.0)
		if h_scene_left != null:
			_spawn_scaled_model(h_scene_left, Vector3(-16.5, 0.0, z), 90.0, 6.2)
		if h_scene_right != null:
			_spawn_scaled_model(h_scene_right, Vector3(16.5, 0.0, z - 12.0), -90.0, 6.2)

		# Menempatkan pohon kelapa grounded di trotoar
		if palm_scene != null:
			_spawn_scaled_model(palm_scene, Vector3(-9.8, 0.0, z - 16.0), float((idx * 47) % 360), 8.5)
			_spawn_scaled_model(palm_scene, Vector3(9.8, 0.0, z - 4.0), float((idx * 73) % 360), 8.5)

		z -= 38.0
		idx += 1

func _build_suramadu_bridge() -> void:
	var bridge_len: float = 1600.0
	var deck_width: float = 18.0

	# Dek aspal PBR
	_make_static_box(Vector3(deck_width, 1.0, bridge_len), Vector3(0.0, -0.5, -bridge_len * 0.45), asphalt_mat, true)

	_make_static_box(Vector3(0.7, 1.1, bridge_len), Vector3(-deck_width * 0.5 - 0.35, 0.55, -bridge_len * 0.45), concrete_mat, true)
	_make_static_box(Vector3(0.7, 1.1, bridge_len), Vector3(deck_width * 0.5 + 0.35, 0.55, -bridge_len * 0.45), concrete_mat, true)

	var z_line: float = 20.0
	while z_line > -bridge_len + 20.0:
		_make_static_box(Vector3(0.22, 0.02, 4.5), Vector3(0.0, 0.01, z_line), line_mat, false)
		z_line -= 11.0

	# Air Laut Biru Tua Jernih (Bukan Coklat)
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.02, 0.06, 0.16) # Biru laut malam jernih
	sea_mat.roughness = 0.18
	sea_mat.metallic = 0.5
	_make_static_box(Vector3(2400.0, 1.0, 2600.0), Vector3(0.0, -18.0, -bridge_len * 0.45), sea_mat, false)

	var z: float = 0.0
	while z > -bridge_len + 80.0:
		_spawn_street_lamp(Vector3(-deck_width * 0.5 + 0.3, 0.0, z), 1.0)
		_spawn_street_lamp(Vector3(deck_width * 0.5 - 0.3, 0.0, z), -1.0)
		z -= 42.0

	for tower_z in [-420.0, -820.0]:
		for side in [-1.0, 1.0]:
			_make_static_box(Vector3(2.8, 72.0, 3.2), Vector3(side * (deck_width * 0.5 + 1.8), 28.0, tower_z), concrete_mat, false)
		_make_static_box(Vector3(deck_width + 6.4, 3.0, 2.8), Vector3(0.0, 56.0, tower_z), concrete_mat, false)
		_make_static_box(Vector3(deck_width + 6.4, 2.4, 2.4), Vector3(0.0, 38.0, tower_z), concrete_mat, false)
