extends Node3D

const SURAMADU_MODEL_PATH: String = "res://assets/env/jembatan_suramadu.glb"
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

# Skala, rotasi, dan posisi agar dek jembatan sejajar dengan mobil di y = 0
const BRIDGE_SCALE: Vector3 = Vector3(12.0, 12.0, 12.0)
const BRIDGE_ROT_Y: float = 0.0
const BRIDGE_POS_OFFSET: Vector3 = Vector3(0.0, -14.0, -180.0)

# Pengaturan panjang trek & garis finis Jembatan Suramadu
const TRACK_LENGTH: float = 2200.0
const TRACK_WIDTH: float = 18.0
const FINISH_Z: float = -2050.0

var asphalt_mat: StandardMaterial3D
var concrete_mat: StandardMaterial3D
var line_mat: StandardMaterial3D
var lamp_pole_mat: StandardMaterial3D
var lamp_bulb_mat: StandardMaterial3D

var house_1_scene: PackedScene
var house_2_scene: PackedScene
var palm_scene: PackedScene

var finish_triggered: bool = false

func _ready() -> void:
	_setup_environment()
	_setup_materials()
	_preload_models()

	var mode: String = "suramadu"
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			mode = str(raw_mode).to_lower().strip_edges()

	print("[BUILDER] Mode terpilih: ", mode)

	if "sandbox" in mode or "madura" in mode:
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
	env.ambient_light_energy = 1.15
	env.ambient_light_color = Color(0.55, 0.65, 0.85)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.14
	env.fog_enabled = true
	env.fog_light_color = Color(0.04, 0.07, 0.15)
	env.fog_density = 0.00045

	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	moon.light_color = Color(0.65, 0.76, 1.0)
	moon.light_energy = 0.95
	moon.shadow_enabled = false
	add_child(moon)

func _setup_materials() -> void:
	asphalt_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(ASPHALT_DIFF):
		asphalt_mat.albedo_texture = load(ASPHALT_DIFF) as Texture2D
	else:
		asphalt_mat.albedo_color = Color(0.12, 0.13, 0.15)
	if ResourceLoader.exists(ASPHALT_NOR):
		asphalt_mat.normal_enabled = true
		asphalt_mat.normal_texture = load(ASPHALT_NOR) as Texture2D
		asphalt_mat.normal_scale = 0.95
	if ResourceLoader.exists(ASPHALT_ROUGH):
		asphalt_mat.roughness_texture = load(ASPHALT_ROUGH) as Texture2D
	asphalt_mat.roughness = 0.62
	asphalt_mat.uv1_scale = Vector3(6.0, 140.0, 1.0)

	concrete_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(CONCRETE_DIFF):
		concrete_mat.albedo_texture = load(CONCRETE_DIFF) as Texture2D
	else:
		concrete_mat.albedo_color = Color(0.42, 0.43, 0.46)
	if ResourceLoader.exists(CONCRETE_NOR):
		concrete_mat.normal_enabled = true
		concrete_mat.normal_texture = load(CONCRETE_NOR) as Texture2D
	if ResourceLoader.exists(CONCRETE_ROUGH):
		concrete_mat.roughness_texture = load(CONCRETE_ROUGH) as Texture2D
	concrete_mat.roughness = 0.78
	concrete_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)

	line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.92, 0.92, 0.94)
	line_mat.roughness = 0.55

	lamp_pole_mat = StandardMaterial3D.new()
	lamp_pole_mat.albedo_color = Color(0.20, 0.22, 0.25)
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
	light.omni_range = 24.0
	light.shadow_enabled = false
	add_child(light)

func _spawn_finish_line(z_pos: float, road_width: float) -> void:
	var white_mat: StandardMaterial3D = StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.96, 0.96)
	white_mat.roughness = 0.4

	var black_mat: StandardMaterial3D = StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.08, 0.08, 0.09)
	black_mat.roughness = 0.5

	var red_glow: StandardMaterial3D = StandardMaterial3D.new()
	red_glow.albedo_color = Color(1.0, 0.18, 0.18)
	red_glow.emission_enabled = true
	red_glow.emission = Color(1.0, 0.15, 0.15)
	red_glow.emission_energy_multiplier = 2.2

	# Pola kotak-kotak finis di aspal
	var cols: int = 12
	var rows: int = 2
	var tile_w: float = road_width / float(cols)
	var tile_l: float = 1.4
	for r in range(rows):
		for c in range(cols):
			var is_white: bool = ((r + c) % 2 == 0)
			var mat: Material = white_mat if is_white else black_mat
			var x_pos: float = -road_width * 0.5 + tile_w * (float(c) + 0.5)
			var z_tile: float = z_pos + (float(r) - 0.5) * tile_l
			_make_static_box(Vector3(tile_w, 0.03, tile_l), Vector3(x_pos, 0.02, z_tile), mat, false)

	# Tiang kiri & kanan gapura finis
	var pillar_h: float = 9.5
	var half_w: float = road_width * 0.5 + 1.0
	_make_static_box(Vector3(0.8, pillar_h, 0.8), Vector3(-half_w, pillar_h * 0.5, z_pos), white_mat, true)
	_make_static_box(Vector3(0.8, pillar_h, 0.8), Vector3(half_w, pillar_h * 0.5, z_pos), white_mat, true)

	# Palang atas gapura finis
	_make_static_box(Vector3(half_w * 2.0 + 1.2, 1.5, 0.9), Vector3(0.0, pillar_h - 0.6, z_pos), red_glow, false)

	# Lampu sorot finis
	var f_light: OmniLight3D = OmniLight3D.new()
	f_light.position = Vector3(0.0, pillar_h - 1.5, z_pos + 1.5)
	f_light.light_color = Color(1.0, 0.95, 0.85)
	f_light.light_energy = 4.5
	f_light.omni_range = 30.0
	f_light.shadow_enabled = false
	add_child(f_light)

	# Area deteksi garis finis
	var area: Area3D = Area3D.new()
	area.position = Vector3(0.0, 2.0, z_pos)
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(road_width + 4.0, 5.0, 3.0)
	col.shape = shape
	area.add_child(col)
	area.body_entered.connect(_on_finish_line_entered)
	add_child(area)

func _on_finish_line_entered(body: Node3D) -> void:
	if finish_triggered:
		return
	if body is VehicleBody3D:
		finish_triggered = true
		print("[SURAMADU] FINISH! Mobil melewati garis finis.")
		if has_node("/root/GameState"):
			var gs: Node = get_node("/root/GameState")
			if gs.has_method("on_race_finished"):
				gs.call("on_race_finished")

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

func _add_collision_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			mi.create_trimesh_collision()
	for child in node.get_children():
		_add_collision_recursive(child)

func _build_suramadu_bridge() -> void:
	# Laut biru tua di bawah jembatan
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.02, 0.05, 0.14)
	sea_mat.roughness = 0.2
	sea_mat.metallic = 0.5
	_make_static_box(Vector3(6000.0, 1.0, 6000.0), Vector3(0.0, -22.0, -TRACK_LENGTH * 0.45), sea_mat, false)

	# Trek jalan aspal panjang ber-collision dari belakang start sampai lewat garis finis
	var deck_center_z: float = -TRACK_LENGTH * 0.45
	_make_static_box(Vector3(TRACK_WIDTH, 0.2, TRACK_LENGTH), Vector3(0.0, -0.1, deck_center_z), asphalt_mat, true)

	# Pembatas beton kiri & kanan sepanjang trek
	_make_static_box(Vector3(0.8, 1.2, TRACK_LENGTH), Vector3(-TRACK_WIDTH * 0.5 - 0.4, 0.55, deck_center_z), concrete_mat, true)
	_make_static_box(Vector3(0.8, 1.2, TRACK_LENGTH), Vector3(TRACK_WIDTH * 0.5 + 0.4, 0.55, deck_center_z), concrete_mat, true)

	# Marka tengah putus-putus
	var z_line: float = 40.0
	while z_line > FINISH_Z - 100.0:
		_make_static_box(Vector3(0.24, 0.02, 5.0), Vector3(0.0, 0.015, z_line), line_mat, false)
		z_line -= 13.0

	# Lampu jalan di sepanjang trek Suramadu
	var z_lamp: float = 0.0
	while z_lamp > FINISH_Z - 60.0:
		_spawn_street_lamp(Vector3(-TRACK_WIDTH * 0.5 - 0.5, 0.0, z_lamp), 1.0)
		_spawn_street_lamp(Vector3(TRACK_WIDTH * 0.5 + 0.5, 0.0, z_lamp - 24.0), -1.0)
		z_lamp -= 55.0

	# Muat model 3D Jembatan Suramadu
	if ResourceLoader.exists(SURAMADU_MODEL_PATH):
		var packed: PackedScene = load(SURAMADU_MODEL_PATH) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			inst.scale = BRIDGE_SCALE
			inst.rotation_degrees.y = BRIDGE_ROT_Y
			inst.position = BRIDGE_POS_OFFSET
			add_child(inst)
			_add_collision_recursive(inst)
			print("[BUILDER] Jembatan Suramadu 3D + trek panjang dimuat.")
	else:
		push_error("[BUILDER] File tidak ditemukan: " + SURAMADU_MODEL_PATH)

	# Gapura & garis finis di ujung trek
	_spawn_finish_line(FINISH_Z, TRACK_WIDTH)

func _build_madura_sandbox() -> void:
	var road_len: float = 1200.0
	var road_width: float = 16.0

	# Daratan Madura
	var ground_mat: StandardMaterial3D = concrete_mat.duplicate() as StandardMaterial3D
	ground_mat.albedo_color = Color(0.13, 0.17, 0.11)
	ground_mat.uv1_scale = Vector3(120.0, 120.0, 1.0)
	_make_static_box(Vector3(1600.0, 1.0, 1600.0), Vector3(0.0, -0.52, -road_len * 0.3), ground_mat, true)

	# Jalan aspal PBR
	_make_static_box(Vector3(road_width, 0.1, road_len), Vector3(0.0, -0.05, -road_len * 0.45), asphalt_mat, true)

	# Trotoar kiri & kanan
	_make_static_box(Vector3(2.5, 0.2, road_len), Vector3(-road_width * 0.5 - 1.25, 0.05, -road_len * 0.45), concrete_mat, true)
	_make_static_box(Vector3(2.5, 0.2, road_len), Vector3(road_width * 0.5 + 1.25, 0.05, -road_len * 0.45), concrete_mat, true)

	# Marka tengah
	var z_line: float = 20.0
	while z_line > -road_len + 20.0:
		_make_static_box(Vector3(0.22, 0.02, 4.5), Vector3(0.0, 0.01, z_line), line_mat, false)
		z_line -= 11.0

	# Lampu jalan, rumah, dan pohon kelapa
	var z: float = 0.0
	var idx: int = 0
	while z > -road_len + 80.0:
		_spawn_street_lamp(Vector3(-road_width * 0.5 - 0.8, 0.0, z), 1.0)
		_spawn_street_lamp(Vector3(road_width * 0.5 + 0.8, 0.0, z - 18.0), -1.0)

		var h_scene_left: PackedScene = house_1_scene if (idx % 2 == 0) else house_2_scene
		var h_scene_right: PackedScene = house_2_scene if (idx % 2 == 0) else house_1_scene

		if h_scene_left != null:
			_spawn_scaled_model(h_scene_left, Vector3(-16.5, 0.0, z), 90.0, 6.2)
		if h_scene_right != null:
			_spawn_scaled_model(h_scene_right, Vector3(16.5, 0.0, z - 12.0), -90.0, 6.2)

		if palm_scene != null:
			_spawn_scaled_model(palm_scene, Vector3(-9.8, 0.0, z - 16.0), float((idx * 47) % 360), 8.5)
			_spawn_scaled_model(palm_scene, Vector3(9.8, 0.0, z - 4.0), float((idx * 73) % 360), 8.5)

		z -= 38.0
		idx += 1
