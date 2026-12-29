extends Node3D

const SURAMADU_MODEL_PATH: String = "res://assets/env/jembatan_suramadu.glb"
const HDR_PATHS: Array[String] = [
	"res://assets/textures/rogland_clear_night_2k.hdr",
	"res://assets/env/night_sky.hdr"
]
const HOUSE_1_PATH: String = "res://assets/env/house_1.glb"
const HOUSE_2_PATH: String = "res://assets/env/house_2.glb"
const PALM_PATH: String = "res://assets/env/palm_trees.glb"

func _ready() -> void:
	_setup_environment()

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
	env.ambient_light_energy = 1.05
	env.ambient_light_color = Color(0.50, 0.60, 0.80)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.06, 0.14)
	env.fog_density = 0.0008

	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	moon.light_color = Color(0.64, 0.75, 0.98)
	moon.light_energy = 0.85
	moon.shadow_enabled = false
	add_child(moon)

func _build_suramadu_bridge() -> void:
	# Air laut biru tua jernih di bawah jembatan
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.02, 0.06, 0.16)
	sea_mat.roughness = 0.18
	sea_mat.metallic = 0.5
	var sea: MeshInstance3D = MeshInstance3D.new()
	var sea_box: BoxMesh = BoxMesh.new()
	sea_box.size = Vector3(4000.0, 1.0, 4000.0)
	sea.mesh = sea_box
	sea.material_override = sea_mat
	sea.position = Vector3(0.0, -18.0, 0.0)
	add_child(sea)

	if ResourceLoader.exists(SURAMADU_MODEL_PATH):
		var packed: PackedScene = load(SURAMADU_MODEL_PATH) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			add_child(inst)
			inst.position = Vector3.ZERO
			_add_collision_recursive(inst)
			print("[BUILDER] Berhasil memuat: ", SURAMADU_MODEL_PATH)
	else:
		push_error("[BUILDER] File tidak ditemukan: " + SURAMADU_MODEL_PATH)

func _add_collision_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			mi.create_trimesh_collision()
	for child in node.get_children():
		_add_collision_recursive(child)

func _build_madura_sandbox() -> void:
	var road_len: float = 1200.0
	var ground_mat: StandardMaterial3D = StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.14, 0.18, 0.12)
	ground_mat.roughness = 0.85

	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(1600.0, 1.0, 1600.0)
	mi.mesh = box
	mi.material_override = ground_mat
	mi.position = Vector3(0.0, -0.52, -road_len * 0.3)
	add_child(mi)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.position = mi.position
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	sb.add_child(col)
	add_child(sb)
