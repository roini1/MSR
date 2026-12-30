extends Node3D

enum GraphicsQuality { LOW = 0, MEDIUM = 1, HIGH = 2 }
@export var graphics_quality: GraphicsQuality = GraphicsQuality.MEDIUM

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
const NPC_SCRIPT_PATH: String = "res://scripts/npc_actor.gd"
const QUEST_MANAGER_SCRIPT_PATH: String = "res://scripts/quest_manager.gd"
const SHADER_WET_ASPHALT: String = "res://shaders/wet_asphalt.gdshader"
const SHADER_SEA_WATER: String = "res://shaders/sea_water.gdshader"

# Dimensi Jembatan Suramadu
const TRACK_START_Z: float = 220.0
const TRACK_LENGTH: float = 4200.0
const TRACK_WIDTH: float = 22.0
const MOTOR_LANE_W: float = 3.2
const FINISH_Z: float = -3900.0
const SEA_LEVEL_Y: float = -24.0
const PYLON_Z_LIST: Array[float] = [-1150.0, -2150.0]

var world_env_node: WorldEnvironment
var env_res: Environment
var moon_light: DirectionalLight3D

var asphalt_mat: Material
var sea_mat: Material
var concrete_mat: StandardMaterial3D
var pylon_mat: StandardMaterial3D
var steel_mat: StandardMaterial3D
var cable_mat: StandardMaterial3D
var line_mat: StandardMaterial3D
var yellow_line_mat: StandardMaterial3D
var lamp_pole_mat: StandardMaterial3D
var lamp_bulb_mat: StandardMaterial3D
var beacon_red_mat: StandardMaterial3D
var pylon_glow_mat: StandardMaterial3D
var cat_eye_mat: StandardMaterial3D
var land_mat: StandardMaterial3D
var limestone_mat: StandardMaterial3D
var trunk_mat: StandardMaterial3D
var palm_leaf_mat: StandardMaterial3D
var banana_stem_mat: StandardMaterial3D
var banana_leaf_mat: StandardMaterial3D
var bush_mat: StandardMaterial3D
var roof_tile_mat: StandardMaterial3D
var wood_mat: StandardMaterial3D
var glass_lit_mat: StandardMaterial3D
var mosque_dome_mat: StandardMaterial3D
var toll_blue_mat: StandardMaterial3D
var warung_red_mat: StandardMaterial3D
var spbu_red_mat: StandardMaterial3D

var house_1_scene: PackedScene
var house_2_scene: PackedScene
var palm_scene: PackedScene
var quest_manager: Node3D = null
var finish_triggered: bool = false


func _ready() -> void:
	_setup_environment()
	_setup_materials()
	_preload_models()
	_setup_quest_manager()
	apply_graphics_quality(graphics_quality)

	var mode: String = "suramadu"
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			mode = str(raw_mode).to_lower().strip_edges()

	if "sandbox" in mode or "madura" in mode:
		_build_madura_sandbox()
	else:
		_build_suramadu_bridge()


func _setup_quest_manager() -> void:
	if not ResourceLoader.exists(QUEST_MANAGER_SCRIPT_PATH):
		return
	var qm_script: GDScript = load(QUEST_MANAGER_SCRIPT_PATH) as GDScript
	if qm_script == null:
		return
	quest_manager = qm_script.new() as Node3D
	quest_manager.name = "QuestManager"
	add_child(quest_manager)


func _setup_environment() -> void:
	world_env_node = WorldEnvironment.new()
	world_env_node.name = "WorldEnvironment"
	env_res = Environment.new()
	var sky: Sky = Sky.new()
	var panorama: Texture2D = null
	for hdr_path in HDR_PATHS:
		if ResourceLoader.exists(hdr_path):
			panorama = load(hdr_path) as Texture2D
			if panorama != null:
				break

	if panorama != null:
		var sky_mat: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		sky_mat.panorama = panorama
		sky_mat.energy_multiplier = 0.90
		sky.sky_material = sky_mat
	else:
		var procedural_sky: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		procedural_sky.sky_top_color = Color(0.018, 0.036, 0.095)
		procedural_sky.sky_horizon_color = Color(0.085, 0.135, 0.24)
		procedural_sky.ground_bottom_color = Color(0.010, 0.020, 0.042)
		procedural_sky.ground_horizon_color = Color(0.055, 0.090, 0.16)
		procedural_sky.sky_curve = 0.22
		procedural_sky.ground_curve = 0.12
		procedural_sky.sky_energy_multiplier = 0.85
		sky.sky_material = procedural_sky

	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env_res.ambient_light_sky_contribution = 0.72
	env_res.ambient_light_energy = 0.75
	env_res.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 1.14
	env_res.tonemap_white = 6.0
	env_res.adjustment_enabled = true
	env_res.adjustment_brightness = 1.02
	env_res.adjustment_contrast = 1.14
	env_res.adjustment_saturation = 1.18

	env_res.fog_enabled = true
	env_res.fog_light_color = Color(0.07, 0.11, 0.20)
	env_res.fog_light_energy = 0.92
	env_res.fog_density = 0.0020
	env_res.fog_sky_affect = 0.42

	world_env_node.environment = env_res
	add_child(world_env_node)

	moon_light = DirectionalLight3D.new()
	moon_light.name = "MoonLight"
	moon_light.rotation_degrees = Vector3(-34.0, -28.0, 0.0)
	moon_light.light_color = Color(0.68, 0.80, 1.0)
	moon_light.light_energy = 1.2
	moon_light.shadow_bias = 0.04
	moon_light.shadow_normal_bias = 1.2
	add_child(moon_light)


func apply_graphics_quality(q: GraphicsQuality) -> void:
	graphics_quality = q
	var vp := get_viewport()
	if env_res == null or moon_light == null or vp == null:
		return

	match q:
		GraphicsQuality.LOW:
			vp.scaling_3d_scale = 0.75
			vp.msaa_3d = Viewport.MSAA_DISABLED
			moon_light.shadow_enabled = false
			env_res.glow_enabled = false
			env_res.fog_density = 0.0032
			RenderingServer.directional_shadow_atlas_set_size(512, true)
			if asphalt_mat is ShaderMaterial:
				(asphalt_mat as ShaderMaterial).set_shader_parameter("enable_rain_ripples", false)
		GraphicsQuality.MEDIUM:
			vp.scaling_3d_scale = 0.90
			vp.msaa_3d = Viewport.MSAA_DISABLED
			moon_light.shadow_enabled = true
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			moon_light.directional_shadow_max_distance = 90.0
			env_res.glow_enabled = true
			env_res.glow_intensity = 0.60
			env_res.glow_strength = 0.95
			env_res.glow_bloom = 0.14
			env_res.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			env_res.glow_hdr_threshold = 1.05
			env_res.fog_density = 0.0020
			RenderingServer.directional_shadow_atlas_set_size(1024, true)
			if asphalt_mat is ShaderMaterial:
				(asphalt_mat as ShaderMaterial).set_shader_parameter("enable_rain_ripples", false)
		GraphicsQuality.HIGH:
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
			moon_light.shadow_enabled = true
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			moon_light.directional_shadow_max_distance = 130.0
			env_res.glow_enabled = true
			env_res.glow_intensity = 0.75
			env_res.glow_strength = 1.08
			env_res.glow_bloom = 0.18
			env_res.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			env_res.glow_hdr_threshold = 0.95
			env_res.fog_density = 0.0017
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
			if asphalt_mat is ShaderMaterial:
				(asphalt_mat as ShaderMaterial).set_shader_parameter("enable_rain_ripples", true)


func _make_grass_soil_material() -> StandardMaterial3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = 77
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.045
	noise.fractal_octaves = 4
	var grad: Gradient = Gradient.new()
	grad.set_offset(0, 0.0)
	grad.set_color(0, Color(0.18, 0.14, 0.09))
	grad.set_offset(1, 0.48)
	grad.set_color(1, Color(0.09, 0.19, 0.07))
	grad.add_point(0.82, Color(0.14, 0.26, 0.08))
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.96
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.05, 0.05, 0.05)
	return mat


func _setup_materials() -> void:
	if ResourceLoader.exists(SHADER_WET_ASPHALT) and ResourceLoader.exists(ASPHALT_DIFF) and ResourceLoader.exists(ASPHALT_NOR):
		var a_shader_mat: ShaderMaterial = ShaderMaterial.new()
		a_shader_mat.shader = load(SHADER_WET_ASPHALT) as Shader
		a_shader_mat.set_shader_parameter("albedo_tex", load(ASPHALT_DIFF) as Texture2D)
		a_shader_mat.set_shader_parameter("normal_tex", load(ASPHALT_NOR) as Texture2D)
		a_shader_mat.set_shader_parameter("use_albedo_tex", true)
		a_shader_mat.set_shader_parameter("use_normal_tex", true)
		if ResourceLoader.exists(ASPHALT_ROUGH):
			a_shader_mat.set_shader_parameter("roughness_tex", load(ASPHALT_ROUGH) as Texture2D)
			a_shader_mat.set_shader_parameter("use_roughness_tex", true)
		a_shader_mat.set_shader_parameter("uv_scale", Vector2(2.0, 24.0))
		a_shader_mat.set_shader_parameter("wetness", 0.78)
		a_shader_mat.set_shader_parameter("enable_rain_ripples", graphics_quality == GraphicsQuality.HIGH)
		asphalt_mat = a_shader_mat
	else:
		var a_fb: StandardMaterial3D = StandardMaterial3D.new()
		if ResourceLoader.exists(ASPHALT_DIFF):
			a_fb.albedo_texture = load(ASPHALT_DIFF) as Texture2D
		a_fb.albedo_color = Color(0.40, 0.42, 0.46)
		if ResourceLoader.exists(ASPHALT_NOR):
			a_fb.normal_enabled = true
			a_fb.normal_texture = load(ASPHALT_NOR) as Texture2D
		if ResourceLoader.exists(ASPHALT_ROUGH):
			a_fb.roughness_texture = load(ASPHALT_ROUGH) as Texture2D
		a_fb.roughness = 0.24
		a_fb.uv1_triplanar = true
		a_fb.uv1_world_triplanar = true
		a_fb.uv1_scale = Vector3(0.18, 0.18, 0.18)
		asphalt_mat = a_fb

	if ResourceLoader.exists(SHADER_SEA_WATER):
		var s_mat: ShaderMaterial = ShaderMaterial.new()
		s_mat.shader = load(SHADER_SEA_WATER) as Shader
		sea_mat = s_mat
	else:
		var sea_fb: StandardMaterial3D = StandardMaterial3D.new()
		sea_fb.albedo_color = Color(0.015, 0.045, 0.11)
		sea_fb.roughness = 0.14
		sea_fb.metallic = 0.65
		sea_mat = sea_fb

	concrete_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(CONCRETE_DIFF):
		concrete_mat.albedo_texture = load(CONCRETE_DIFF) as Texture2D
	if ResourceLoader.exists(CONCRETE_NOR):
		concrete_mat.normal_enabled = true
		concrete_mat.normal_texture = load(CONCRETE_NOR) as Texture2D
	if ResourceLoader.exists(CONCRETE_ROUGH):
		concrete_mat.roughness_texture = load(CONCRETE_ROUGH) as Texture2D
	concrete_mat.albedo_color = Color(0.58, 0.60, 0.63)
	concrete_mat.roughness = 0.82
	concrete_mat.uv1_triplanar = true
	concrete_mat.uv1_world_triplanar = true
	concrete_mat.uv1_scale = Vector3(0.26, 0.26, 0.26)

	land_mat = _make_grass_soil_material()
	limestone_mat = concrete_mat.duplicate() as StandardMaterial3D
	limestone_mat.albedo_color = Color(0.76, 0.72, 0.64)
	limestone_mat.roughness = 0.94

	pylon_mat = concrete_mat.duplicate() as StandardMaterial3D
	pylon_mat.albedo_color = Color(0.86, 0.88, 0.92)
	steel_mat = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.28, 0.30, 0.34)
	steel_mat.metallic = 0.78
	steel_mat.roughness = 0.34
	cable_mat = StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.90, 0.14, 0.10)
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.80, 0.10, 0.05)
	cable_mat.emission_energy_multiplier = 0.75
	line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.94, 0.94, 0.96)
	yellow_line_mat = StandardMaterial3D.new()
	yellow_line_mat.albedo_color = Color(0.96, 0.78, 0.18)
	lamp_pole_mat = StandardMaterial3D.new()
	lamp_pole_mat.albedo_color = Color(0.18, 0.20, 0.24)
	lamp_pole_mat.metallic = 0.65
	lamp_bulb_mat = StandardMaterial3D.new()
	lamp_bulb_mat.albedo_color = Color(1.0, 0.90, 0.68)
	lamp_bulb_mat.emission_enabled = true
	lamp_bulb_mat.emission = Color(1.0, 0.84, 0.54)
	lamp_bulb_mat.emission_energy_multiplier = 3.8
	beacon_red_mat = StandardMaterial3D.new()
	beacon_red_mat.albedo_color = Color(1.0, 0.14, 0.12)
	beacon_red_mat.emission_enabled = true
	beacon_red_mat.emission = Color(1.0, 0.08, 0.06)
	beacon_red_mat.emission_energy_multiplier = 6.0
	pylon_glow_mat = StandardMaterial3D.new()
	pylon_glow_mat.albedo_color = Color(0.84, 0.92, 1.0)
	pylon_glow_mat.emission_enabled = true
	pylon_glow_mat.emission = Color(0.68, 0.84, 1.0)
	pylon_glow_mat.emission_energy_multiplier = 3.0
	cat_eye_mat = StandardMaterial3D.new()
	cat_eye_mat.albedo_color = Color(1.0, 0.82, 0.22)
	cat_eye_mat.emission_enabled = true
	cat_eye_mat.emission = Color(1.0, 0.76, 0.16)
	cat_eye_mat.emission_energy_multiplier = 2.8

	trunk_mat = StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.28, 0.20, 0.12)
	palm_leaf_mat = StandardMaterial3D.new()
	palm_leaf_mat.albedo_color = Color(0.10, 0.26, 0.09)
	banana_stem_mat = StandardMaterial3D.new()
	banana_stem_mat.albedo_color = Color(0.22, 0.30, 0.14)
	banana_leaf_mat = StandardMaterial3D.new()
	banana_leaf_mat.albedo_color = Color(0.14, 0.34, 0.11)
	bush_mat = StandardMaterial3D.new()
	bush_mat.albedo_color = Color(0.08, 0.22, 0.07)
	roof_tile_mat = StandardMaterial3D.new()
	roof_tile_mat.albedo_color = Color(0.48, 0.18, 0.10)
	wood_mat = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.28, 0.16, 0.09)
	glass_lit_mat = StandardMaterial3D.new()
	glass_lit_mat.albedo_color = Color(1.0, 0.88, 0.62)
	glass_lit_mat.emission_enabled = true
	glass_lit_mat.emission = Color(1.0, 0.82, 0.48)
	glass_lit_mat.emission_energy_multiplier = 1.8
	mosque_dome_mat = StandardMaterial3D.new()
	mosque_dome_mat.albedo_color = Color(0.12, 0.56, 0.36)
	mosque_dome_mat.metallic = 0.45
	mosque_dome_mat.roughness = 0.25
	toll_blue_mat = StandardMaterial3D.new()
	toll_blue_mat.albedo_color = Color(0.06, 0.32, 0.68)
	toll_blue_mat.emission_enabled = true
	toll_blue_mat.emission = Color(0.06, 0.32, 0.68)
	toll_blue_mat.emission_energy_multiplier = 0.65
	warung_red_mat = StandardMaterial3D.new()
	warung_red_mat.albedo_color = Color(0.78, 0.14, 0.12)
	spbu_red_mat = StandardMaterial3D.new()
	spbu_red_mat.albedo_color = Color(0.86, 0.12, 0.12)
	spbu_red_mat.emission_enabled = true
	spbu_red_mat.emission = Color(0.86, 0.12, 0.12)
	spbu_red_mat.emission_energy_multiplier = 0.5


func _preload_models() -> void:
	if ResourceLoader.exists(HOUSE_1_PATH):
		house_1_scene = load(HOUSE_1_PATH) as PackedScene
	if ResourceLoader.exists(HOUSE_2_PATH):
		house_2_scene = load(HOUSE_2_PATH) as PackedScene
	if ResourceLoader.exists(PALM_PATH):
		palm_scene = load(PALM_PATH) as PackedScene


func _make_box(size: Vector3, pos: Vector3, mat: Material, with_collision: bool = true, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	add_child(mi)
	if with_collision:
		var sb: StaticBody3D = StaticBody3D.new()
		sb.position = pos
		sb.rotation_degrees = rot_deg
		var col: CollisionShape3D = CollisionShape3D.new()
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = size
		col.shape = shape
		sb.add_child(col)
		add_child(sb)
	return mi


func _spawn_cable(p1: Vector3, p2: Vector3, radius: float, mat: Material) -> void:
	var diff: Vector3 = p2 - p1
	var length: float = diff.length()
	if length < 0.05:
		return
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 6
	mi.mesh = cyl
	mi.material_override = mat
	var mid: Vector3 = (p1 + p2) * 0.5
	var up: Vector3 = diff.normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.99 else Vector3.FORWARD
	var z_axis: Vector3 = ref.cross(up).normalized()
	var x_axis: Vector3 = up.cross(z_axis).normalized()
	mi.transform = Transform3D(Basis(x_axis, up, z_axis), mid)
	add_child(mi)


func _get_pylon_leg_x(y_val: float, side: float) -> float:
	return side * (16.5 - (y_val - 40.0) * tan(deg_to_rad(1.6)))


func _spawn_suramadu_pylon(pylon_z: float) -> void:
	for side in [-1.0, 1.0]:
		var leg_x: float = _get_pylon_leg_x(50.0, side)
		_make_box(Vector3(3.4, 146.0, 5.2), Vector3(leg_x, 49.0, pylon_z), pylon_mat, false, Vector3(0.0, 0.0, side * 1.6))
		var strip_x: float = _get_pylon_leg_x(76.0, side) - side * 1.72
		_make_box(Vector3(0.22, 62.0, 0.72), Vector3(strip_x, 76.0, pylon_z), pylon_glow_mat, false, Vector3(0.0, 0.0, side * 1.6))
		# Pondasi beton raksasa (pile cap) di permukaan laut
		_make_box(Vector3(10.5, 6.2, 14.5), Vector3(_get_pylon_leg_x(SEA_LEVEL_Y, side), SEA_LEVEL_Y + 1.5, pylon_z), concrete_mat, false)
		# Lampu beacon merah penerbangan
		var beacon: MeshInstance3D = MeshInstance3D.new()
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 0.78
		sph.height = 1.56
		beacon.mesh = sph
		beacon.material_override = beacon_red_mat
		beacon.position = Vector3(_get_pylon_leg_x(122.0, side), 123.0, pylon_z)
		add_child(beacon)

	# Crossbeam bawah, tengah, atas khas Suramadu
	_make_box(Vector3(38.0, 4.4, 6.2), Vector3(0.0, -3.5, pylon_z), concrete_mat, false)
	_make_box(Vector3(33.0, 4.8, 4.4), Vector3(0.0, 52.0, pylon_z), pylon_mat, false)
	_make_box(Vector3(29.5, 5.4, 4.4), Vector3(0.0, 112.0, pylon_z), pylon_mat, false)
	_make_box(Vector3(26.0, 0.35, 1.1), Vector3(0.0, 54.6, pylon_z), pylon_glow_mat, false)
	_make_box(Vector3(22.0, 0.35, 1.1), Vector3(0.0, 114.8, pylon_z), pylon_glow_mat, false)

	# 24 kabel cable-stayed per sisi (kipas penuh)
	var cable_count: int = 12
	for side in [-1.0, 1.0]:
		for dir_z in [-1.0, 1.0]:
			for i in range(cable_count):
				var t: float = float(i) / float(cable_count - 1)
				var y_anchor: float = lerpf(56.0, 108.0, t)
				var z_offset: float = lerpf(46.0, 268.0, t)
				var p_pylon: Vector3 = Vector3(_get_pylon_leg_x(y_anchor, side) - side * 1.1, y_anchor, pylon_z + dir_z * 2.0)
				var p_deck: Vector3 = Vector3(side * (TRACK_WIDTH * 0.5 + MOTOR_LANE_W + 0.9), 1.1, pylon_z + dir_z * z_offset)
				_spawn_cable(p_pylon, p_deck, 0.14, cable_mat)


func _spawn_toll_gate(z_pos: float, total_w: float) -> void:
	# Kanopi Gerbang Tol Suramadu
	_make_box(Vector3(total_w + 8.0, 1.4, 12.0), Vector3(0.0, 9.2, z_pos), toll_blue_mat, false)
	_make_box(Vector3(total_w + 8.4, 0.45, 12.4), Vector3(0.0, 10.1, z_pos), pylon_glow_mat, false)

	# 6 gardu tol + tiang penyangga
	var lane_count: int = 6
	for i in range(lane_count + 1):
		var x: float = lerpf(-total_w * 0.5 - 1.5, total_w * 0.5 + 1.5, float(i) / float(lane_count))
		_make_box(Vector3(1.1, 8.6, 5.2), Vector3(x, 4.3, z_pos), concrete_mat, true)
		_make_box(Vector3(1.2, 2.2, 2.8), Vector3(x, 1.4, z_pos + 1.2), glass_lit_mat, false)

	var lbl: Label3D = Label3D.new()
	lbl.text = "GERBANG TOL SURAMADU"
	lbl.font_size = 78
	lbl.pixel_size = 0.015
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.position = Vector3(0.0, 9.2, z_pos + 6.15)
	add_child(lbl)


func _spawn_street_lamp(pos: Vector3, facing_dir: float, add_light: bool) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.13
	cyl.height = 8.0
	cyl.radial_segments = 8
	pole.mesh = cyl
	pole.material_override = lamp_pole_mat
	pole.position = pos + Vector3(0.0, 4.0, 0.0)
	add_child(pole)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(2.4, 0.11, 0.11)
	arm.mesh = arm_box
	arm.material_override = lamp_pole_mat
	arm.position = pos + Vector3(facing_dir * 1.1, 8.05, 0.0)
	arm.rotation_degrees = Vector3(0.0, 0.0, -facing_dir * 10.0)
	add_child(arm)

	var bulb: MeshInstance3D = MeshInstance3D.new()
	var b_box: BoxMesh = BoxMesh.new()
	b_box.size = Vector3(0.7, 0.14, 0.30)
	bulb.mesh = b_box
	bulb.material_override = lamp_bulb_mat
	bulb.position = pos + Vector3(facing_dir * 2.15, 8.15, 0.0)
	add_child(bulb)

	if add_light:
		var light: OmniLight3D = OmniLight3D.new()
		light.position = pos + Vector3(facing_dir * 2.15, 7.4, 0.0)
		light.light_color = Color(1.0, 0.86, 0.60)
		light.light_energy = 4.4
		light.omni_range = 44.0
		light.shadow_enabled = false
		add_child(light)


func _build_bridge_multimesh_details(z_start: float, z_end: float, road_width: float) -> void:
	var line_positions: Array[Vector3] = []
	var eye_positions: Array[Vector3] = []
	var lane_xs: Array[float] = [-road_width * 0.25, 0.0, road_width * 0.25]
	var z_l: float = z_start - 10.0
	while z_l > z_end + 20.0:
		for lx in lane_xs:
			line_positions.append(Vector3(lx, 0.015, z_l))
		eye_positions.append(Vector3(0.0, 0.03, z_l))
		z_l -= 14.0

	if not line_positions.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.20, 0.02, 5.2)
		mm.mesh = bm
		mm.instance_count = line_positions.size()
		for i in range(line_positions.size()):
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, line_positions[i]))
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = line_mat
		add_child(mmi)

	if not eye_positions.is_empty():
		var emm: MultiMesh = MultiMesh.new()
		emm.transform_format = MultiMesh.TRANSFORM_3D
		var ebm: BoxMesh = BoxMesh.new()
		ebm.size = Vector3(0.16, 0.04, 0.16)
		emm.mesh = ebm
		emm.instance_count = eye_positions.size()
		for i in range(eye_positions.size()):
			emm.set_instance_transform(i, Transform3D(Basis.IDENTITY, eye_positions[i]))
		var emmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		emmi.multimesh = emm
		emmi.material_override = cat_eye_mat
		add_child(emmi)


func _build_bridge_piers(z_start: float, z_end: float) -> void:
	var pier_xfs: Array[Transform3D] = []
	var z: float = z_start - 80.0
	while z > z_end + 80.0:
		var near_pylon := false
		for pz in PYLON_Z_LIST:
			if absf(z - pz) < 160.0:
				near_pylon = true
				break
		if not near_pylon:
			for side in [-1.0, 1.0]:
				pier_xfs.append(Transform3D(Basis.IDENTITY, Vector3(side * 9.5, SEA_LEVEL_Y * 0.5 - 0.6, z)))
		z -= 110.0

	if not pier_xfs.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(2.8, absf(SEA_LEVEL_Y) + 2.0, 4.2)
		mm.mesh = bm
		mm.instance_count = pier_xfs.size()
		for i in range(pier_xfs.size()):
			mm.set_instance_transform(i, pier_xfs[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = concrete_mat
		add_child(mmi)


func _spawn_overhead_sign(z_pos: float, road_width: float, text_label: String, panel_color: Color) -> void:
	var half_w: float = road_width * 0.5 + 1.4
	_make_box(Vector3(0.60, 10.5, 0.60), Vector3(-half_w, 5.25, z_pos), steel_mat, true)
	_make_box(Vector3(0.60, 10.5, 0.60), Vector3(half_w, 5.25, z_pos), steel_mat, true)
	_make_box(Vector3(half_w * 2.0 + 0.9, 0.60, 0.60), Vector3(0.0, 10.2, z_pos), steel_mat, false)
	var panel_mat: StandardMaterial3D = StandardMaterial3D.new()
	panel_mat.albedo_color = panel_color
	panel_mat.emission_enabled = true
	panel_mat.emission = panel_color
	panel_mat.emission_energy_multiplier = 0.60
	_make_box(Vector3(13.5, 2.2, 0.35), Vector3(0.0, 10.2, z_pos + 0.25), panel_mat, false)
	var lbl: Label3D = Label3D.new()
	lbl.text = text_label
	lbl.font_size = 76
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.position = Vector3(0.0, 10.2, z_pos + 0.48)
	add_child(lbl)


func _build_bridge_guardrail_details(deck_center_z: float, z_start: float, z_end: float, edge_x: float) -> void:
	var rail_material: StandardMaterial3D = steel_mat.duplicate() as StandardMaterial3D
	rail_material.albedo_color = Color(0.36, 0.40, 0.46)
	rail_material.metallic = 0.85
	rail_material.roughness = 0.26

	var post_mesh: CylinderMesh = CylinderMesh.new()
	post_mesh.top_radius = 0.04
	post_mesh.bottom_radius = 0.06
	post_mesh.height = 0.96
	post_mesh.radial_segments = 8

	var post_positions: Array[Vector3] = []
	var z: float = z_start - 8.0
	while z > z_end + 8.0:
		post_positions.append(Vector3(0.0, 1.25, z))
		z -= 12.0

	for side in [-1.0, 1.0]:
		var x: float = side * edge_x
		var rail: MeshInstance3D = MeshInstance3D.new()
		var rail_mesh: CylinderMesh = CylinderMesh.new()
		rail_mesh.top_radius = 0.07
		rail_mesh.bottom_radius = 0.07
		rail_mesh.height = TRACK_LENGTH
		rail_mesh.radial_segments = 10
		rail.mesh = rail_mesh
		rail.material_override = rail_material
		rail.position = Vector3(x, 1.62, deck_center_z)
		rail.rotation_degrees.x = 90.0
		add_child(rail)

		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = post_mesh
		mm.instance_count = post_positions.size()
		for i in range(post_positions.size()):
			var post_position: Vector3 = post_positions[i]
			post_position.x = x
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, post_position))
		var posts: MultiMeshInstance3D = MultiMeshInstance3D.new()
		posts.multimesh = mm
		posts.material_override = rail_material
		add_child(posts)


func _build_suramadu_bridge() -> void:
	var z_end: float = TRACK_START_Z - TRACK_LENGTH
	var deck_center_z: float = TRACK_START_Z - TRACK_LENGTH * 0.5
	var full_deck_w: float = TRACK_WIDTH + MOTOR_LANE_W * 2.0 + 2.4

	# Laut Selat Madura
	_make_box(Vector3(11000.0, 1.0, 11000.0), Vector3(0.0, SEA_LEVEL_Y, deck_center_z), sea_mat, false)

	# Jalan utama mobil + jalur motor kiri-kanan (persis Suramadu asli)
	_make_box(Vector3(full_deck_w, 0.4, TRACK_LENGTH), Vector3(0.0, -0.2, deck_center_z), asphalt_mat, true)
	_make_box(Vector3(full_deck_w + 2.4, 1.6, TRACK_LENGTH), Vector3(0.0, -1.2, deck_center_z), concrete_mat, false)

	# Garis kuning tepi jalur mobil
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(-TRACK_WIDTH * 0.5 + 0.65, 0.015, deck_center_z), yellow_line_mat, false)
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(TRACK_WIDTH * 0.5 - 0.65, 0.015, deck_center_z), yellow_line_mat, false)

	# Separator beton pemisah jalur mobil & motor
	for side in [-1.0, 1.0]:
		var sep_x: float = side * (TRACK_WIDTH * 0.5 + 0.45)
		_make_box(Vector3(0.62, 0.72, TRACK_LENGTH), Vector3(sep_x, 0.36, deck_center_z), concrete_mat, true)
		var out_x: float = side * (full_deck_w * 0.5 - 0.35)
		_make_box(Vector3(0.75, 0.85, TRACK_LENGTH), Vector3(out_x, 0.425, deck_center_z), concrete_mat, true)

	_build_bridge_guardrail_details(deck_center_z, TRACK_START_Z, z_end, full_deck_w * 0.5 - 0.35)
	_build_bridge_multimesh_details(TRACK_START_Z, z_end, TRACK_WIDTH)
	_build_bridge_piers(TRACK_START_Z, z_end)

	for pz in PYLON_Z_LIST:
		_spawn_suramadu_pylon(pz)

	var z_lamp: float = TRACK_START_Z - 40.0
	var lamp_idx: int = 0
	while z_lamp > z_end + 40.0:
		_spawn_street_lamp(Vector3(-TRACK_WIDTH * 0.5 - 0.45, 0.0, z_lamp), 1.0, (lamp_idx % 3 == 0))
		_spawn_street_lamp(Vector3(TRACK_WIDTH * 0.5 + 0.45, 0.0, z_lamp), -1.0, false)
		z_lamp -= 68.0
		lamp_idx += 1

	_spawn_toll_gate(120.0, TRACK_WIDTH)
	_spawn_overhead_sign(-35.0, TRACK_WIDTH, "JEMBATAN SURAMADU", Color(0.06, 0.36, 0.22))
	_spawn_overhead_sign(-3850.0, TRACK_WIDTH, "SELAMAT DATANG DI MADURA", Color(0.06, 0.36, 0.22))


# ==================== MADURA SANDBOX (FULL ISLAND) ====================

func _spawn_madura_mosque(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	# Bangunan utama
	var base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(24.0, 9.0, 22.0)
	base.mesh = bb
	base.material_override = pylon_mat
	base.position = Vector3(0.0, 4.5, 0.0)
	root.add_child(base)
	# Kubah hijau emas
	var dome := MeshInstance3D.new()
	var ds := SphereMesh.new()
	ds.radius = 7.5
	ds.height = 11.0
	dome.mesh = ds
	dome.material_override = mosque_dome_mat
	dome.position = Vector3(0.0, 12.2, 0.0)
	root.add_child(dome)
	# Menara kembar
	for side in [-1.0, 1.0]:
		var m := MeshInstance3D.new()
		var mc := CylinderMesh.new()
		mc.top_radius = 1.2
		mc.bottom_radius = 1.7
		mc.height = 24.0
		m.mesh = mc
		m.material_override = pylon_mat
		m.position = Vector3(side * 15.0, 12.0, -9.0)
		root.add_child(m)


func _spawn_warung_sate(pos: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = rot_y
	add_child(root)
	# Tenda merah khas sate Madura
	var tent := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(7.0, 0.4, 4.2)
	tent.mesh = tb
	tent.material_override = warung_red_mat
	tent.position = Vector3(0.0, 3.2, 0.0)
	root.add_child(tent)
	# Gerobak + lampu hangat
	var cart := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(2.2, 1.8, 1.1)
	cart.mesh = cb
	cart.material_override = wood_mat
	cart.position = Vector3(0.0, 1.0, 0.6)
	root.add_child(cart)
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(0.0, 2.7, 0.3)
	bulb.light_color = Color(1.0, 0.78, 0.42)
	bulb.light_energy = 2.6
	bulb.omni_range = 16.0
	bulb.shadow_enabled = false
	root.add_child(bulb)


func _spawn_spbu(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var roof := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(22.0, 1.2, 12.0)
	roof.mesh = rb
	roof.material_override = spbu_red_mat
	roof.position = Vector3(0.0, 6.2, 0.0)
	root.add_child(roof)
	for sx in [-8.0, 0.0, 8.0]:
		var p := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(1.1, 6.0, 1.1)
		p.mesh = pb
		p.material_override = pylon_mat
		p.position = Vector3(sx, 3.0, 0.0)
		root.add_child(p)


func _spawn_limestone_hills() -> void:
	# Bukit Kapur khas Madura (Bukit Jaddih / Arosbaya) di sisi utara
	var hills := [
		Vector3(-420.0, 0.0, -680.0),
		Vector3(-560.0, 0.0, -760.0),
		Vector3(-320.0, 0.0, -820.0),
		Vector3(440.0, 0.0, -740.0),
		Vector3(560.0, 0.0, -640.0),
	]
	for i in range(hills.size()):
		var h_pos: Vector3 = hills[i]
		var r := 48.0 + float(i % 3) * 18.0
		var mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = r
		sph.height = r * 1.1
		mi.mesh = sph
		mi.material_override = limestone_mat
		mi.position = h_pos + Vector3(0.0, r * 0.18, 0.0)
		mi.scale = Vector3(1.4, 0.58, 1.15)
		add_child(mi)


func _spawn_custom_indo_house(pos: Vector3, rot_y_deg: float, wall_color: Color) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	add_child(root)
	var wall_mat: StandardMaterial3D = StandardMaterial3D.new()
	wall_mat.albedo_color = wall_color
	wall_mat.roughness = 0.90
	var base: MeshInstance3D = MeshInstance3D.new()
	var base_b: BoxMesh = BoxMesh.new()
	base_b.size = Vector3(9.6, 0.35, 10.6)
	base.mesh = base_b
	base.material_override = concrete_mat
	base.position = Vector3(0.0, 0.175, 0.5)
	root.add_child(base)
	var body: MeshInstance3D = MeshInstance3D.new()
	var body_b: BoxMesh = BoxMesh.new()
	body_b.size = Vector3(8.8, 3.8, 7.6)
	body.mesh = body_b
	body.material_override = wall_mat
	body.position = Vector3(0.0, 2.25, -0.5)
	root.add_child(body)
	var roof: MeshInstance3D = MeshInstance3D.new()
	var roof_p: PrismMesh = PrismMesh.new()
	roof_p.size = Vector3(10.6, 2.6, 9.6)
	roof.mesh = roof_p
	roof.material_override = roof_tile_mat
	roof.position = Vector3(0.0, 5.45, -0.5)
	root.add_child(roof)
	var door: MeshInstance3D = MeshInstance3D.new()
	var door_b: BoxMesh = BoxMesh.new()
	door_b.size = Vector3(1.15, 2.35, 0.12)
	door.mesh = door_b
	door.material_override = wood_mat
	door.position = Vector3(0.0, 1.5, 3.35)
	root.add_child(door)
	for side in [-1.0, 1.0]:
		var win: MeshInstance3D = MeshInstance3D.new()
		var win_b: BoxMesh = BoxMesh.new()
		win_b.size = Vector3(1.4, 1.3, 0.10)
		win.mesh = win_b
		win.material_override = glass_lit_mat
		win.position = Vector3(side * 2.55, 2.05, 3.34)
		root.add_child(win)


func _spawn_procedural_coconut(pos: Vector3, scale_f: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	add_child(root)
	var trunk: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.28
	cyl.height = 7.2
	cyl.radial_segments = 7
	trunk.mesh = cyl
	trunk.material_override = trunk_mat
	trunk.position = Vector3(0.0, 3.6, 0.0)
	root.add_child(trunk)
	var top: Vector3 = Vector3(0.0, 7.1, 0.0)
	for i in range(6):
		var ang: float = float(i) * (TAU / 6.0)
		var leaf: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.55, 0.08, 3.6)
		leaf.mesh = lm
		leaf.material_override = palm_leaf_mat
		leaf.position = top + Vector3(sin(ang) * 1.55, -0.35, cos(ang) * 1.55)
		leaf.rotation = Vector3(-0.38, ang, 0.0)
		root.add_child(leaf)


func _spawn_banana_tree(pos: Vector3, scale_f: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	add_child(root)
	var stem: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.20
	cyl.height = 3.2
	cyl.radial_segments = 7
	stem.mesh = cyl
	stem.material_override = banana_stem_mat
	stem.position = Vector3(0.0, 1.6, 0.0)
	root.add_child(stem)
	for i in range(5):
		var ang: float = float(i) * (TAU / 5.0) + 0.3
		var leaf: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(0.62, 0.05, 2.35)
		leaf.mesh = lm
		leaf.material_override = banana_leaf_mat
		leaf.position = Vector3(sin(ang) * 1.05, 3.05, cos(ang) * 1.05)
		leaf.rotation = Vector3(-0.32, ang, 0.0)
		root.add_child(leaf)


func _is_on_sandbox_road(x: float, z: float) -> bool:
	for xr in [-280.0, 0.0, 280.0]:
		if absf(x - xr) < 15.0 and z >= -770.0 and z <= 130.0:
			return true
	for zr in [100.0, -180.0, -460.0, -740.0]:
		if absf(z - zr) < 15.0 and x >= -300.0 and x <= 300.0:
			return true
	if x > 78.0 and x < 202.0 and z > -382.0 and z < -258.0:
		return true
	return false


func _populate_dense_foliage() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var bush_xfs: Array[Transform3D] = []
	var placed_trees: int = 0
	var z: float = 160.0
	while z >= -820.0:
		var x: float = -360.0
		while x <= 360.0:
			var jx: float = x + rng.randf_range(-8.0, 8.0)
			var jz: float = z + rng.randf_range(-8.0, 8.0)
			if not _is_on_sandbox_road(jx, jz):
				var roll: float = rng.randf()
				if roll < 0.58:
					var bs: float = rng.randf_range(0.48, 1.05)
					bush_xfs.append(Transform3D(Basis.IDENTITY.scaled(Vector3(bs * 1.35, bs * 0.72, bs * 1.15)), Vector3(jx, bs * 0.20, jz)))
				if placed_trees < 140 and roll > 0.66:
					if roll > 0.84:
						_spawn_procedural_coconut(Vector3(jx, 0.0, jz), rng.randf_range(0.85, 1.22))
					else:
						_spawn_banana_tree(Vector3(jx, 0.0, jz), rng.randf_range(0.85, 1.28))
					placed_trees += 1
			x += 24.0
		z -= 24.0
	if not bush_xfs.is_empty():
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 0.72
		sph.height = 1.12
		sph.radial_segments = 9
		sph.rings = 5
		mm.mesh = sph
		mm.instance_count = bush_xfs.size()
		for i in range(bush_xfs.size()):
			mm.set_instance_transform(i, bush_xfs[i])
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = bush_mat
		add_child(mmi)


func _spawn_sandbox_npcs() -> void:
	if not ResourceLoader.exists(NPC_SCRIPT_PATH):
		return
	var npc_script: GDScript = load(NPC_SCRIPT_PATH) as GDScript
	if npc_script == null:
		return
	var npc_main: Node3D = npc_script.new() as Node3D
	npc_main.position = Vector3(-11.0, 0.0, -25.0)
	npc_main.set("npc_name", "Bang Raka")
	npc_main.set("quest_id", "mq_balap_suramadu")
	npc_main.set("quest_type", "main")
	npc_main.set("npc_style", "peci_batik")
	npc_main.set("quest_title", "Raja Jalanan Madura")
	npc_main.set("reward_rp", 150000)
	npc_main.set("target_pos", Vector3(0.0, 0.0, -720.0))
	npc_main.set("shirt_color", Color(0.84, 0.56, 0.14))
	add_child(npc_main)

	var npc_side: Node3D = npc_script.new() as Node3D
	npc_side.position = Vector3(11.0, 0.0, -60.0)
	npc_side.set("npc_name", "Cak Asep")
	npc_side.set("quest_id", "sq_antar_paket")
	npc_side.set("quest_type", "side")
	npc_side.set("npc_style", "casual_indo")
	npc_side.set("quest_title", "Antar sparepart ke Drift Plaza")
	npc_side.set("reward_rp", 45000)
	npc_side.set("target_pos", Vector3(140.0, 0.0, -320.0))
	npc_side.set("shirt_color", Color(0.18, 0.56, 0.84))
	add_child(npc_side)


func _build_sandbox_road_details() -> void:
	var edge_transforms: Array[Transform3D] = []
	var dash_transforms: Array[Transform3D] = []
	for road_x in [-280.0, 0.0, 280.0]:
		for edge_x in [-7.35, 7.35]:
			edge_transforms.append(Transform3D(Basis.IDENTITY, Vector3(road_x + edge_x, 0.035, -320.0)))
		var dash_z: float = 105.0
		while dash_z >= -745.0:
			dash_transforms.append(Transform3D(Basis.IDENTITY, Vector3(road_x, 0.04, dash_z)))
			dash_z -= 18.0
	for road_z in [100.0, -180.0, -460.0, -740.0]:
		for edge_z in [-7.35, 7.35]:
			var horizontal_basis := Basis(Vector3.UP, PI * 0.5).scaled(Vector3(1.0, 1.0, 580.0 / 860.0))
			edge_transforms.append(Transform3D(horizontal_basis, Vector3(0.0, 0.035, road_z + edge_z)))
		var dash_x: float = -285.0
		while dash_x <= 285.0:
			dash_transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(dash_x, 0.04, road_z)))
			dash_x += 18.0
	if not edge_transforms.is_empty():
		var edge_mm: MultiMesh = MultiMesh.new()
		edge_mm.transform_format = MultiMesh.TRANSFORM_3D
		var edge_mesh: BoxMesh = BoxMesh.new()
		edge_mesh.size = Vector3(0.12, 0.025, 860.0)
		edge_mm.mesh = edge_mesh
		edge_mm.instance_count = edge_transforms.size()
		for i in range(edge_transforms.size()):
			edge_mm.set_instance_transform(i, edge_transforms[i])
		var edge_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		edge_node.multimesh = edge_mm
		edge_node.material_override = line_mat
		add_child(edge_node)
	if not dash_transforms.is_empty():
		var dash_mm: MultiMesh = MultiMesh.new()
		dash_mm.transform_format = MultiMesh.TRANSFORM_3D
		var dash_mesh: BoxMesh = BoxMesh.new()
		dash_mesh.size = Vector3(0.16, 0.03, 5.0)
		dash_mm.mesh = dash_mesh
		dash_mm.instance_count = dash_transforms.size()
		for i in range(dash_transforms.size()):
			dash_mm.set_instance_transform(i, dash_transforms[i])
		var dash_node: MultiMeshInstance3D = MultiMeshInstance3D.new()
		dash_node.multimesh = dash_mm
		dash_node.material_override = line_mat
		add_child(dash_node)


func _collect_environment_mesh_bounds(node: Node, parent_transform: Transform3D, result: Array) -> void:
	var current_transform := parent_transform
	if node is Node3D:
		current_transform = parent_transform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var mesh_bounds: AABB = mesh_instance.mesh.get_aabb() * current_transform
			if not bool(result[1]):
				result[0] = mesh_bounds
				result[1] = true
			else:
				result[0] = (result[0] as AABB).merge(mesh_bounds)
	for child in node.get_children():
		_collect_environment_mesh_bounds(child, current_transform, result)


func _spawn_fitted_environment_model(scene: PackedScene, world_position: Vector3, yaw_degrees: float, target_width: float, target_height: float) -> Node3D:
	if scene == null:
		return null
	var instance := scene.instantiate() as Node3D
	if instance == null:
		return null
	var bounds_result: Array = [AABB(), false]
	_collect_environment_mesh_bounds(instance, Transform3D.IDENTITY, bounds_result)
	if bool(bounds_result[1]):
		var bounds: AABB = bounds_result[0]
		var horizontal_size := maxf(bounds.size.x, bounds.size.z)
		if horizontal_size > 0.001 and bounds.size.y > 0.001:
			var scale_factor := minf(target_width / horizontal_size, target_height / bounds.size.y)
			instance.scale = Vector3.ONE * scale_factor
			var center_x := bounds.position.x + bounds.size.x * 0.5
			var center_z := bounds.position.z + bounds.size.z * 0.5
			instance.position = world_position - Vector3(center_x * scale_factor, bounds.position.y * scale_factor, center_z * scale_factor)
		else:
			instance.position = world_position
	else:
		instance.position = world_position
	instance.rotation_degrees.y = yaw_degrees
	add_child(instance)
	return instance


func _spawn_sandbox_rice_field(center: Vector2, dimensions: Vector2, seed_value: int) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var water_mesh: PlaneMesh = PlaneMesh.new()
	water_mesh.size = dimensions
	var water_material: StandardMaterial3D = StandardMaterial3D.new()
	water_material.albedo_color = Color(0.045, 0.095, 0.085)
	water_material.roughness = 0.14
	water_material.metallic = 0.10
	water_material.metallic_specular = 0.92
	var water: MeshInstance3D = MeshInstance3D.new()
	water.mesh = water_mesh
	water.material_override = water_material
	water.position = Vector3(center.x, -0.006, center.y)
	add_child(water)

	var berm_material: StandardMaterial3D = land_mat.duplicate() as StandardMaterial3D
	for side in [-1.0, 1.0]:
		_make_box(Vector3(dimensions.x + 1.0, 0.13, 0.72), Vector3(center.x, 0.035, center.y + side * (dimensions.y * 0.5)), berm_material, false)
		_make_box(Vector3(0.72, 0.13, dimensions.y), Vector3(center.x + side * (dimensions.x * 0.5), 0.035, center.y), berm_material, false)

	var stalk: CylinderMesh = CylinderMesh.new()
	stalk.top_radius = 0.012
	stalk.bottom_radius = 0.026
	stalk.height = 0.46
	stalk.radial_segments = 4
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var x: float = -dimensions.x * 0.43
	while x <= dimensions.x * 0.43:
		var z: float = -dimensions.y * 0.42
		while z <= dimensions.y * 0.42:
			if rng.randf() > 0.12:
				var scale_y: float = rng.randf_range(0.68, 1.18)
				var basis: Basis = Basis(Vector3.UP, rng.randf_range(-0.18, 0.18)).scaled(Vector3(1.0, scale_y, 1.0))
				transforms.append(Transform3D(basis, Vector3(center.x + x, 0.20, center.y + z)))
				var tint: float = rng.randf_range(0.84, 1.14)
				colors.append(Color(0.58 * tint, 0.78 * tint, 0.36 * tint))
			z += 4.8
		x += 4.8
	if not transforms.is_empty():
		var multi: MultiMesh = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.mesh = stalk
		multi.instance_count = transforms.size()
		for i in range(transforms.size()):
			multi.set_instance_transform(i, transforms[i])
			multi.set_instance_color(i, colors[i])
		var crop_material: StandardMaterial3D = StandardMaterial3D.new()
		crop_material.albedo_color = Color(0.55, 0.75, 0.32)
		crop_material.roughness = 0.94
		crop_material.vertex_color_use_as_albedo = true
		var crop: MultiMeshInstance3D = MultiMeshInstance3D.new()
		crop.multimesh = multi
		crop.material_override = crop_material
		add_child(crop)


func _build_madura_sandbox() -> void:
	# Laut di sekeliling Pulau Madura
	_make_box(Vector3(5200.0, 1.0, 5200.0), Vector3(0.0, -4.5, -250.0), sea_mat, false)
	# Daratan utama Pulau Madura
	_make_box(Vector3(1450.0, 4.0, 1400.0), Vector3(0.0, -2.02, -280.0), land_mat, true)

	# Jalan Nasional Lintas Madura (Bangkalan - Sampang - Pamekasan - Sumenep)
	var w: float = 16.0
	for xr in [-280.0, 0.0, 280.0]:
		_make_box(Vector3(w, 0.12, 860.0), Vector3(xr, -0.04, -320.0), asphalt_mat, true)
	for zr in [100.0, -180.0, -460.0, -740.0]:
		_make_box(Vector3(580.0, 0.12, w), Vector3(0.0, -0.035, zr), asphalt_mat, true)
	# Drift Plaza / Alun-Alun
	_make_box(Vector3(110.0, 0.10, 110.0), Vector3(140.0, -0.045, -320.0), asphalt_mat, true)

	_build_sandbox_road_details()

	# Sawah berair khas Madura
	var plots: Array[Vector2] = [
		Vector2(-140.0, 40.0), Vector2(140.0, 40.0),
		Vector2(-140.0, -320.0), Vector2(140.0, -320.0),
		Vector2(-140.0, -600.0), Vector2(140.0, -600.0)
	]
	for i in range(plots.size()):
		_spawn_sandbox_rice_field(plots[i], Vector2(142.0, 104.0), 7300 + i * 19)

	# Landmark Pulau Madura
	_spawn_overhead_sign(60.0, 16.0, "KOTA BANGKALAN", Color(0.06, 0.36, 0.22))
	_spawn_overhead_sign(-420.0, 16.0, "SAMPANG - PAMEKASAN - SUMENEP", Color(0.06, 0.36, 0.22))
	_spawn_madura_mosque(Vector3(-42.0, 0.0, -120.0))
	_spawn_spbu(Vector3(34.0, 0.0, -240.0))
	_spawn_warung_sate(Vector3(-18.0, 0.0, -35.0), 90.0)
	_spawn_warung_sate(Vector3(18.0, 0.0, -195.0), -90.0)
	_spawn_limestone_hills()

	# Perumahan warga Madura
	var indo_colors: Array[Color] = [
		Color(0.88, 0.83, 0.72),
		Color(0.72, 0.82, 0.74),
		Color(0.76, 0.84, 0.90),
		Color(0.90, 0.76, 0.68)
	]
	var idx: int = 0
	var z_row: float = 65.0
	var house_rng := RandomNumberGenerator.new()
	house_rng.seed = 90210
	while z_row >= -705.0:
		if absf(z_row - (-180.0)) > 24.0 and absf(z_row - (-460.0)) > 24.0 and absf(z_row - (-120.0)) > 28.0:
			for side in [-1.0, 1.0]:
				var hx: float = side * house_rng.randf_range(27.0, 34.0)
				var rot_y: float = 90.0 if side < 0.0 else -90.0
				var chosen_house: PackedScene = house_1_scene if idx % 2 == 0 else house_2_scene
				if chosen_house != null:
					_spawn_fitted_environment_model(chosen_house, Vector3(hx, 0.0, z_row), rot_y, 12.0, 8.2)
				else:
					_spawn_custom_indo_house(Vector3(hx, 0.0, z_row), rot_y, indo_colors[idx % indo_colors.size()])

				var tree_x: float = float(side) * house_rng.randf_range(17.5, 22.0)
				if palm_scene != null and idx % 3 == 0:
					_spawn_fitted_environment_model(palm_scene, Vector3(tree_x, 0.0, z_row - 11.0), house_rng.randf_range(0.0, 360.0), 6.0, 9.5)
				else:
					_spawn_banana_tree(Vector3(tree_x, 0.0, z_row - 11.0), house_rng.randf_range(0.85, 1.15))
				idx += 1
		z_row -= house_rng.randf_range(39.0, 47.0)

	_populate_dense_foliage()

	var zl: float = 80.0
	var li: int = 0
	while zl >= -720.0:
		_spawn_street_lamp(Vector3(-10.0, 0.0, zl), 1.0, (li % 3 == 0))
		_spawn_street_lamp(Vector3(10.0, 0.0, zl - 20.0), -1.0, false)
		zl -= 65.0
		li += 1

	_spawn_sandbox_npcs()
