extends Node3D
## Madura Street Racing - Realistic Mobile Optimized World & Suramadu 1:1 Builder (Godot 4.3)
## Fix: Hapus tanda minus pada atan2(y1 - y0, actual_len) agar jembatan tidak terbalik 180°.

const SURAMADU_LENGTH: float = 5438.0
const SURAMADU_START_Z: float = 300.0
const SURAMADU_END_Z: float = -5138.0
const SURAMADU_WIDTH: float = 30.0
# Bridge layout from Surabaya toward Madura: causeway 1458m, approach 672m,
# cable-stayed main bridge 818m (192+434+192), approach 672m, causeway 1818m.
const SURABAYA_CAUSEWAY_END_Z: float = SURAMADU_START_Z - 1458.0
const SURABAYA_APPROACH_END_Z: float = SURABAYA_CAUSEWAY_END_Z - 672.0
const MAIN_BRIDGE_START_Z: float = SURABAYA_APPROACH_END_Z
const MAIN_BRIDGE_END_Z: float = MAIN_BRIDGE_START_Z - 818.0
const MADURA_APPROACH_END_Z: float = MAIN_BRIDGE_END_Z - 672.0
const PYLON_1_Z: float = MAIN_BRIDGE_START_Z - 192.0
const PYLON_2_Z: float = PYLON_1_Z - 434.0
const MAIN_DECK_HEIGHT: float = 35.0

var is_sandbox: bool = false
var noise: FastNoiseLite
var palm_ambient: Array[Dictionary] = []
var sandbox_traffic_signals: Array[Dictionary] = []
var ambient_clock: float = 0.0
var _moon_light: DirectionalLight3D = null
var _lamp_pole_xforms: Array[Transform3D] = []
var _lamp_arm_xforms: Array[Transform3D] = []
var _lamp_bulb_xforms: Array[Transform3D] = []
var _divider_xforms: Array[Transform3D] = []


func _ready() -> void:
	rotation = Vector3.ZERO
	scale = Vector3.ONE
	is_sandbox = _detect_sandbox_mode()
	noise = FastNoiseLite.new()
	noise.seed = 42069
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0028
	noise.fractal_octaves = 4

	_setup_realistic_mobile_environment()
	# Chunked building across frames: building the whole world in one
	# _ready blocked the main thread for seconds and spiked memory on
	# Helio-class phones (force close at the loading transition).
	call_deferred("_build_staged")


func _build_staged() -> void:
	var stages: Array = [_setup_ocean_water, _setup_volumetric_clouds]
	if is_sandbox:
		stages += [_build_madura_island_terrain, _build_sandbox_road_network,
			_build_madura_landmarks, _build_city_blocks, _build_street_detail,
			_build_salt_ponds, _build_taneyan_compounds, _build_roadside_bollards,
			_build_madura_district_signs, _build_madura_vegetation]
	else:
		stages += [_build_suramadu_bridge, _build_suramadu_endpoints,
			_build_madura_shoreline_horizon]
	for stage in stages:
		var t0 := Time.get_ticks_msec()
		(stage as Callable).call()
		print("[MSR Load] stage ", (stage as Callable).get_method(), " ms=", Time.get_ticks_msec() - t0, " mem_mb=", snappedf(OS.get_static_memory_usage() / 1048576.0, 0.1))
		await get_tree().process_frame
	print("[MSR Load] world ready sandbox=", is_sandbox)


func _process(delta: float) -> void:
	ambient_clock += delta
	# Very small, phase-offset wind sway makes the coconut palms feel alive
	# without animating mesh vertices or adding per-tree physics.
	for item in palm_ambient:
		var tree := item["node"] as Node3D
		if not is_instance_valid(tree):
			continue
		var phase := float(item["phase"]) + ambient_clock * float(item["wind_speed"])
		var base_yaw := float(item["yaw"])
		tree.rotation = Vector3(sin(phase) * 0.018, base_yaw, cos(phase * 0.83) * 0.012)

	# Visual signal heads alternate green / amber / red for the two travel directions.
	for signal_data in sandbox_traffic_signals:
		var direction := float(signal_data["direction"])
		var phase := fposmod(ambient_clock + float(signal_data["phase_offset"]),24.0)
		var is_green := phase < 10.0 if direction < 0.0 else (phase >= 12.0 and phase < 22.0)
		var is_yellow := (phase >= 10.0 and phase < 12.0) if direction < 0.0 else phase >= 22.0
		var red_mat := signal_data["red"] as StandardMaterial3D
		var yellow_mat := signal_data["yellow"] as StandardMaterial3D
		var green_mat := signal_data["green"] as StandardMaterial3D
		red_mat.emission_energy_multiplier = 2.6 if not is_green and not is_yellow else 0.07
		yellow_mat.emission_energy_multiplier = 2.6 if is_yellow else 0.07
		green_mat.emission_energy_multiplier = 2.6 if is_green else 0.07


func _detect_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


# ==============================================================================
# 1. REALISTIC MOBILE ENVIRONMENT (DIKELOLA TERPUSAT OLEH GraphicsManager)
# ==============================================================================
func _setup_realistic_mobile_environment() -> void:
	var gfx: GraphicsManager = GraphicsManager.new()
	gfx.name = "GraphicsManager"
	gfx.current_quality = GraphicsManager.normalize_quality(GraphicsManager.load_saved_preset())
	add_child(gfx)
	_moon_light = gfx.moon_light


# ==============================================================================
# 2. LAUT SELAT MADURA (SHADER OMBAK + FRESNEL + KILAU BULAN)
# ==============================================================================
# ==============================================================================
# 2A. GPU CLOUD LAYER (QUALITY SCALED FOR MOBILE)
# ==============================================================================
func _setup_volumetric_clouds() -> void:
	var preset := GraphicsManager.load_saved_preset()
	if preset == "potato" or preset == "low":
		return

	var clouds := GPUParticles3D.new()
	clouds.name = "AtmosphericCloudLayer"
	clouds.amount = 18 if preset == "medium" else 34
	clouds.lifetime = 150.0
	clouds.explosiveness = 0.0
	clouds.emitting = true
	clouds.position = Vector3(0.0, 115.0 if is_sandbox else 145.0, -2400.0)
	clouds.visibility_aabb = AABB(Vector3(-2600.0, -35.0, -3000.0), Vector3(5200.0, 90.0, 6000.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(2300.0, 12.0, 2600.0)
	process.direction = Vector3(1.0, 0.0, 0.08)
	process.spread = 12.0
	process.initial_velocity_min = 0.12
	process.initial_velocity_max = 0.42
	process.gravity = Vector3.ZERO
	process.scale_min = 7.0
	process.scale_max = 17.0
	process.color = Color(0.72, 0.80, 0.92, 0.20)
	clouds.process_material = process

	var cloud_mesh := SphereMesh.new()
	cloud_mesh.radius = 5.0
	cloud_mesh.height = 3.2
	cloud_mesh.radial_segments = 12
	cloud_mesh.rings = 6
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(0.72, 0.80, 0.92, 0.20)
	cloud_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	cloud_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	cloud_mat.no_depth_test = false
	cloud_mesh.material = cloud_mat
	clouds.draw_pass_1 = cloud_mesh
	add_child(clouds)


func _setup_ocean_water() -> void:
	var ocean: MeshInstance3D = MeshInstance3D.new()
	ocean.name = "SelatMaduraOcean"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(9000.0, 9000.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	ocean.mesh = plane
	ocean.position = Vector3(0.0, -3.5 if is_sandbox else -14.0, -2400.0)

	var water_shader_path := "res://shaders/suramadu_water.gdshader"
	if ResourceLoader.exists(water_shader_path):
		var water_mat := ShaderMaterial.new()
		water_mat.shader = load(water_shader_path) as Shader
		var moon_dir := Vector3(0.32, 0.55, -0.77)
		if _moon_light != null:
			moon_dir = _moon_light.global_transform.basis.z.normalized()
		water_mat.set_shader_parameter("moon_dir", moon_dir)
		water_mat.set_shader_parameter("moon_color", Color(0.74, 0.85, 1.0))
		water_mat.set_shader_parameter("deep_color", Color(0.012, 0.032, 0.075))
		water_mat.set_shader_parameter("shallow_color", Color(0.03, 0.11, 0.21))
		water_mat.set_shader_parameter("sky_reflect_color", Color(0.18, 0.29, 0.48))
		water_mat.set_shader_parameter("wave_height_amp", 0.18)
		water_mat.set_shader_parameter("roughness", 0.06)
		ocean.material_override = water_mat
		add_child(ocean)
		return

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.11, 0.20)
	mat.metallic = 0.34
	mat.roughness = 0.22
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.55
	mat.clearcoat_roughness = 0.16
	var water_normal_path := "res://assets/textures/suramadu/water_normal.jpg"
	if ResourceLoader.exists(water_normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(water_normal_path) as Texture2D
		mat.normal_scale = 0.42
	mat.uv1_scale = Vector3(0.045, 0.045, 0.045)
	ocean.material_override = mat
	add_child(ocean)


# ==============================================================================
# 3. MATERIAL ASPAL PBR 2K & BETON (RINGAN & ANTI HITAM)
# ==============================================================================
func _create_asphalt_material() -> Material:
	var shader_path := "res://shaders/wet_asphalt.gdshader"
	if ResourceLoader.exists(shader_path):
		var shader_mat := ShaderMaterial.new()
		shader_mat.shader = load(shader_path) as Shader
		var base := "res://assets/textures/suramadu/asphalt_"
		var albedo_path := base + "albedo.jpg"
		var normal_path := base + "normal.jpg"
		var rough_path := base + "rough.jpg"
		if ResourceLoader.exists(albedo_path):
			shader_mat.set_shader_parameter("albedo_tex", load(albedo_path) as Texture2D)
			shader_mat.set_shader_parameter("use_albedo_tex", true)
		if ResourceLoader.exists(normal_path):
			shader_mat.set_shader_parameter("normal_tex", load(normal_path) as Texture2D)
			shader_mat.set_shader_parameter("use_normal_tex", true)
		if ResourceLoader.exists(rough_path):
			shader_mat.set_shader_parameter("roughness_tex", load(rough_path) as Texture2D)
			shader_mat.set_shader_parameter("use_roughness_tex", true)
		shader_mat.set_shader_parameter("uv_scale", Vector2(4.0, 30.0))
		shader_mat.set_shader_parameter("wetness", 0.58)
		shader_mat.set_shader_parameter("puddle_threshold", 0.57)
		shader_mat.set_shader_parameter("puddle_scale", 0.055)
		shader_mat.set_shader_parameter("base_roughness", 0.78)
		shader_mat.set_shader_parameter("enable_rain_ripples", GraphicsManager.load_saved_time_mode() == "hujan" and GraphicsManager.load_saved_preset() in ["high", "extreme"])
		return shader_mat

	# Safe fallback if the shader is unavailable.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.27)
	mat.roughness = 0.42
	mat.metallic = 0.06
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.38
	mat.clearcoat_roughness = 0.22
	return mat


func _create_concrete_material(col: Color = Color(0.75, 0.77, 0.80)) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	var base := "res://assets/textures/suramadu/concrete_"
	var albedo_path := base + "albedo.jpg"
	var normal_path := base + "normal.jpg"
	var rough_path := base + "rough.jpg"
	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path) as Texture2D
	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path) as Texture2D
		mat.normal_scale = 0.65
	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path) as Texture2D
	mat.roughness = 0.82
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.20, 0.20, 0.20)
	return mat


func _make_pbr_mat(col: Color, rough: float = 0.78, metal: float = 0.0, emit: Color = Color.BLACK, emit_power: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_power > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_power
	return m


# ==============================================================================
# 4. TERRAIN PULAU MADURA (SANDBOX)
# ==============================================================================
func _sandbox_land_half_width(wz: float) -> float:
	var along := clampf(absf(wz + 320.0) / 1400.0,0.0,1.0)
	var taper := sqrt(maxf(0.0,1.0 - along * along))
	var coast_variation := noise.get_noise_2d(0.0,wz * 0.018) * 18.0
	return 330.0 + 150.0 * taper + coast_variation


func _is_sandbox_road(wx: float, wz: float) -> bool:
	for xr in [-280.0,0.0,280.0]:
		if absf(wx - xr) < 11.0 and wz <= 1000.0 and wz >= -1640.0:
			return true
	for zr in [800.0,350.0,-180.0,-700.0,-1250.0,-1600.0]:
		if absf(wz - zr) < 11.0 and absf(wx) < 320.0:
			return true
	return absf(wx - 140.0) < 72.0 and absf(wz + 320.0) < 72.0


func _sandbox_terrain_height(wx: float, wz: float) -> float:
	if _is_sandbox_road(wx,wz):
		return -0.15
	var half_width := _sandbox_land_half_width(wz)
	var inland_distance := half_width - absf(wx)
	var coast_blend := smoothstep(-42.0,38.0,inland_distance)
	var raw_n := noise.get_noise_2d(wx,wz)
	# Madura layout (compressed): limestone hill spine inland on the -X side,
	# flat southern coastal plain on +X where the towns and salt ponds sit.
	# Hills grow taller toward Sumenep (-Z), like the real island.
	var hill_zone := smoothstep(70.0, 300.0, -wx)
	var east_factor := clampf((500.0 - wz) / 2200.0, 0.45, 1.25)
	var inland_height := -0.12 + maxf(0.0, raw_n + 0.20) * 38.0 * hill_zone * east_factor
	return lerpf(-5.5,inland_height,coast_blend)


func _build_madura_island_terrain() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_w: int = 80
	var grid_l: int = 160
	var world_w: float = 1000.0
	var world_l: float = 2800.0
	var center_z: float = -320.0
	var heights: Array[float] = []
	heights.resize((grid_w + 1) * (grid_l + 1))

	for iz in range(grid_l + 1):
		for ix in range(grid_w + 1):
			var wx: float = -world_w * 0.5 + (float(ix) / float(grid_w)) * world_w
			var wz: float = center_z - world_l * 0.5 + (float(iz) / float(grid_l)) * world_l
			heights[iz * (grid_w + 1) + ix] = _sandbox_terrain_height(wx,wz)

	for iz in range(grid_l):
		for ix in range(grid_w):
			var x0: float = -world_w * 0.5 + (float(ix) / float(grid_w)) * world_w
			var x1: float = -world_w * 0.5 + (float(ix + 1) / float(grid_w)) * world_w
			var z0: float = center_z - world_l * 0.5 + (float(iz) / float(grid_l)) * world_l
			var z1: float = center_z - world_l * 0.5 + (float(iz + 1) / float(grid_l)) * world_l
			var h00: float = heights[iz * (grid_w + 1) + ix]
			var h10: float = heights[iz * (grid_w + 1) + ix + 1]
			var h01: float = heights[(iz + 1) * (grid_w + 1) + ix]
			var h11: float = heights[(iz + 1) * (grid_w + 1) + ix + 1]
			var p00 := Vector3(x0,h00,z0)
			var p10 := Vector3(x1,h10,z0)
			var p01 := Vector3(x0,h01,z1)
			var p11 := Vector3(x1,h11,z1)

			# Urutan clockwise dilihat dari +Y (front face Godot & normal mengarah ke atas)
			st.set_color(_terrain_vertex_color(h00,x0,z0)); st.add_vertex(p00)
			st.set_color(_terrain_vertex_color(h10,x1,z0)); st.add_vertex(p10)
			st.set_color(_terrain_vertex_color(h11,x1,z1)); st.add_vertex(p11)
			st.set_color(_terrain_vertex_color(h00,x0,z0)); st.add_vertex(p00)
			st.set_color(_terrain_vertex_color(h11,x1,z1)); st.add_vertex(p11)
			st.set_color(_terrain_vertex_color(h01,x0,z1)); st.add_vertex(p01)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "MaduraIslandTerrain"
	mi.mesh = st.commit()
	var t_mat := StandardMaterial3D.new()
	t_mat.vertex_color_use_as_albedo = true
	t_mat.roughness = 0.98
	t_mat.metallic = 0.0
	t_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = t_mat
	add_child(mi)

	var ground_body := StaticBody3D.new()
	ground_body.name = "IslandGroundCollision"
	ground_body.collision_layer = 1
	ground_body.collision_mask = 1
	var heightmap := HeightMapShape3D.new()
	heightmap.map_width = grid_w + 1
	heightmap.map_depth = grid_l + 1
	var height_data := PackedFloat32Array()
	for h in heights:
		height_data.append(float(h))
	heightmap.map_data = height_data
	var ground_shape := CollisionShape3D.new()
	ground_shape.name = "IslandHeightMap"
	ground_shape.shape = heightmap
	ground_shape.scale = Vector3(world_w / float(grid_w),1.0,world_l / float(grid_l))
	ground_shape.position = Vector3(0.0,0.0,center_z)
	ground_body.add_child(ground_shape)
	add_child(ground_body)


func _sandbox_ground_height(wx: float, wz: float) -> float:
	return _sandbox_terrain_height(wx,wz)

func _terrain_vertex_color(h: float, wx: float, wz: float) -> Color:
	if h < -1.2:
		return Color(0.42, 0.36, 0.25)
	elif h > 14.0:
		return Color(0.62, 0.58, 0.48)
	elif absf(wx) > 55.0 and absf(wx) < 225.0 and (absf(wz - 40.0) < 55.0 or absf(wz + 600.0) < 55.0):
		return Color(0.09, 0.22, 0.10)
	else:
		var n: float = clampf(noise.get_noise_2d(wx * 2.0, wz * 2.0) * 0.5 + 0.5, 0.0, 1.0)
		return Color(0.11, 0.19, 0.09).lerp(Color(0.20, 0.22, 0.12), n)


# ==============================================================================
# 5. JARINGAN JALAN SANDBOX
# ==============================================================================
func _build_sandbox_road_network() -> void:
	var asphalt: Material = _create_asphalt_material()
	if asphalt is ShaderMaterial:
		(asphalt as ShaderMaterial).set_shader_parameter("uv_scale", Vector2(4.0, 90.0))
	var line_mat: StandardMaterial3D = _make_pbr_mat(Color(0.92, 0.90, 0.82), 0.55)
	var curb_mat: StandardMaterial3D = _make_pbr_mat(Color(0.46, 0.47, 0.49), 0.82)

	_lamp_pole_xforms.clear()
	_lamp_arm_xforms.clear()
	_lamp_bulb_xforms.clear()
	_divider_xforms.clear()

	for xr in [-280.0, 0.0, 280.0]:
		_add_road_strip(Vector3(xr, 0.01, -320.0), Vector2(18.0, 2600.0), asphalt, line_mat, curb_mat, true)
		var l_idx: int = 0
		for lz in range(980, -1640, -128):
			_add_street_lamp(Vector3(xr - 10.2, 0.0, float(lz)), 0.0, l_idx % 6 == 0)
			_add_street_lamp(Vector3(xr + 10.2, 0.0, float(lz)), PI, l_idx % 6 == 3)
			l_idx += 1

	for zr in [800.0, 350.0, -180.0, -700.0, -1250.0, -1600.0]:
		_add_road_strip(Vector3(0.0, 0.015, zr), Vector2(620.0, 18.0), asphalt, line_mat, curb_mat, false)

	var pole_mat: StandardMaterial3D = _make_pbr_mat(Color(0.20, 0.22, 0.25), 0.45, 0.85)
	var bulb_mat: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.90, 0.72), 0.2, 0.0, Color(1.0, 0.82, 0.52), 5.0)
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.15
	pm.height = 8.4
	_create_multimesh("SandboxLampPoles", pm, _lamp_pole_xforms, pole_mat)
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(2.2, 0.12, 0.14)
	_create_multimesh("SandboxLampArms", am, _lamp_arm_xforms, pole_mat)
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.65, 0.14, 0.34)
	_create_multimesh("SandboxLampBulbs", bm, _lamp_bulb_xforms, bulb_mat)

	var divider_mesh := BoxMesh.new()
	divider_mesh.size = Vector3(0.11, 0.035, 7.0)
	var divider_mat := _make_pbr_mat(Color(0.92, 0.93, 0.90), 0.62)
	_create_multimesh("SandboxLaneDividers", divider_mesh, _divider_xforms, divider_mat)

	for crossing_z in [800.0,350.0,-180.0,-700.0,-1250.0,-1600.0]:
		_add_sandbox_traffic_signal(Vector3(-10.8,0.0,crossing_z+7.0),-1.0)
		_add_sandbox_traffic_signal(Vector3(10.8,0.0,crossing_z-7.0),1.0)

	for crossing_z in [-180.0, -700.0, -1250.0]:
		_add_zebra_crossing(Vector3(0.0,0.055,crossing_z-15.0),true,line_mat)
		_add_zebra_crossing(Vector3(15.0,0.055,crossing_z),false,line_mat)

	var plaza: MeshInstance3D = MeshInstance3D.new()
	var p_mesh: BoxMesh = BoxMesh.new()
	p_mesh.size = Vector3(114.0, 0.08, 114.0)
	plaza.mesh = p_mesh
	plaza.position = Vector3(140.0, 0.0, -320.0)
	plaza.material_override = asphalt
	add_child(plaza)
	var plaza_body := StaticBody3D.new()
	plaza_body.name = "DriftPlazaCollision"
	plaza_body.position = plaza.position
	var plaza_col := CollisionShape3D.new()
	var plaza_shape := BoxShape3D.new()
	plaza_shape.size = p_mesh.size
	plaza_col.shape = plaza_shape
	plaza_body.add_child(plaza_col)
	add_child(plaza_body)

	for side in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_add_floodlight_tower(Vector3(140.0 + side * 52.0, 0.0, -320.0 + sz * 52.0))


func _add_road_strip(center: Vector3, sz: Vector2, asphalt: Material, line_mat: Material, curb_mat: Material, along_z: bool) -> void:
	var road: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(sz.x, 0.06, sz.y)
	road.mesh = box
	road.position = center
	road.material_override = asphalt
	add_child(road)

	var road_body := StaticBody3D.new()
	road_body.name = "SandboxRoadCollision"
	road_body.position = center
	var road_col := CollisionShape3D.new()
	var road_shape := BoxShape3D.new()
	road_shape.size = box.size
	road_col.shape = road_shape
	road_body.add_child(road_col)
	add_child(road_body)

	var length: float = sz.y if along_z else sz.x
	var yellow_mat := _make_pbr_mat(Color(0.98,0.78,0.12),0.48,0.0,Color(0.98,0.68,0.08),0.12)
	var white_edge_mat := _make_pbr_mat(Color(0.92,0.93,0.90),0.62)
	var double_yellow_mesh := BoxMesh.new()
	double_yellow_mesh.size = Vector3(0.13,0.035,length) if along_z else Vector3(length,0.035,0.13)
	for offset in [-0.18,0.18]:
		var center_mark := MeshInstance3D.new()
		center_mark.mesh = double_yellow_mesh
		center_mark.material_override = yellow_mat
		center_mark.position = center + (Vector3(offset,0.048,0.0) if along_z else Vector3(0.0,0.048,offset))
		add_child(center_mark)

	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(0.12,0.032,length) if along_z else Vector3(length,0.032,0.12)
	var road_half_width: float = (sz.x if along_z else sz.y) * 0.5
	if along_z and road_half_width >= 8.5:
		for side in [-1.0,1.0]:
			for mark_z in range(-int(length * 0.5) + 12, int(length * 0.5) - 6, 24):
				_divider_xforms.append(Transform3D(Basis.IDENTITY, center + Vector3(side * 4.5, 0.052, float(mark_z))))
	for side in [-1.0,1.0]:
		var edge_mark := MeshInstance3D.new()
		edge_mark.mesh = edge_mesh
		edge_mark.material_override = white_edge_mat
		edge_mark.position = center + (Vector3(side*(road_half_width-0.55),0.047,0.0) if along_z else Vector3(0.0,0.047,side*(road_half_width-0.55)))
		add_child(edge_mark)

	# Trotoar hanya dipasang di sisi jalan utama yang memanjang.
	# Jalan silang tidak boleh membuat balok kerb melintang dan menutup
	# jalur kendaraan pada persimpangan.
	if along_z:
		var half_w: float = road_half_width + 0.72
		var curb_mesh: BoxMesh = BoxMesh.new()
		curb_mesh.size = Vector3(0.48,0.16,length)
		for side in [-1.0,1.0]:
			var curb_pos := center + Vector3(side * half_w,0.08,0.0)
			var curb: MeshInstance3D = MeshInstance3D.new()
			curb.mesh = curb_mesh
			curb.material_override = curb_mat
			curb.position = curb_pos
			add_child(curb)

			var curb_body := StaticBody3D.new()
			curb_body.name = "SandboxCurbCollision"
			curb_body.position = curb_pos
			var curb_col := CollisionShape3D.new()
			var curb_shape := BoxShape3D.new()
			curb_shape.size = curb_mesh.size
			curb_col.shape = curb_shape
			curb_body.add_child(curb_col)
			add_child(curb_body)


func _add_sandbox_traffic_signal(world_pos: Vector3, direction: float) -> void:
	var root := Node3D.new()
	root.name = "SandboxTrafficSignal"
	root.position = Vector3(world_pos.x,_sandbox_ground_height(world_pos.x,world_pos.z),world_pos.z)
	root.rotation.y = 0.0 if direction < 0.0 else PI
	add_child(root)

	var pole_mat := _make_pbr_mat(Color(0.16,0.18,0.20),0.48,0.78)
	var housing_mat := _make_pbr_mat(Color(0.035,0.045,0.055),0.42,0.12)
	var pole := MeshInstance3D.new()
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.075
	pole_mesh.bottom_radius = 0.11
	pole_mesh.height = 4.25
	pole.mesh = pole_mesh
	pole.position.y = 2.125
	pole.material_override = pole_mat
	root.add_child(pole)

	var housing := MeshInstance3D.new()
	var housing_mesh := BoxMesh.new()
	housing_mesh.size = Vector3(0.42,1.16,0.34)
	housing.mesh = housing_mesh
	housing.position = Vector3(0.0,3.85,0.0)
	housing.material_override = housing_mat
	root.add_child(housing)

	var red_mat := _make_pbr_mat(Color(0.36,0.025,0.02),0.25,0.0,Color(1.0,0.025,0.01),0.07)
	var yellow_mat := _make_pbr_mat(Color(0.38,0.24,0.015),0.25,0.0,Color(1.0,0.55,0.02),0.07)
	var green_mat := _make_pbr_mat(Color(0.02,0.30,0.08),0.25,0.0,Color(0.02,1.0,0.12),0.07)
	var mats: Array[StandardMaterial3D] = [red_mat,yellow_mat,green_mat]
	for i in range(3):
		var lamp := MeshInstance3D.new()
		var lamp_mesh := SphereMesh.new()
		lamp_mesh.radius = 0.13
		lamp_mesh.height = 0.26
		lamp_mesh.radial_segments = 8
		lamp_mesh.rings = 4
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(0.0,4.22-float(i)*0.36,0.18)
		lamp.material_override = mats[i]
		root.add_child(lamp)

	sandbox_traffic_signals.append({
		"direction":direction,
		"phase_offset":0.0,
		"red":red_mat,
		"yellow":yellow_mat,
		"green":green_mat
	})


func _add_zebra_crossing(center: Vector3, across_x: bool, material: Material) -> void:
	var stripe_size := Vector3(12.0,0.035,0.48) if across_x else Vector3(0.48,0.035,12.0)
	for i in range(6):
		var offset := -4.5 + float(i) * 1.8
		var stripe := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = stripe_size
		stripe.mesh = mesh
		stripe.material_override = material
		stripe.position = center + (Vector3(0.0,0.0,offset) if across_x else Vector3(offset,0.0,0.0))
		add_child(stripe)


func _add_street_lamp(pos: Vector3, yaw: float, add_light: bool) -> void:
	var lamp_xform := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), pos)
	_lamp_pole_xforms.append(lamp_xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 4.2, 0.0)))
	_lamp_arm_xforms.append(lamp_xform * Transform3D(Basis.IDENTITY, Vector3(1.0, 8.2, 0.0)))
	_lamp_bulb_xforms.append(lamp_xform * Transform3D(Basis.IDENTITY, Vector3(1.85, 8.05, 0.0)))

	if add_light:
		var spot: SpotLight3D = SpotLight3D.new()
		spot.transform = lamp_xform * Transform3D(Basis.from_euler(Vector3(deg_to_rad(-90.0), 0.0, 0.0)), Vector3(1.85, 7.85, 0.0))
		spot.light_color = Color(1.0, 0.84, 0.58)
		spot.light_energy = 4.8
		spot.spot_range = 24.0
		spot.spot_angle = 54.0
		spot.shadow_enabled = false
		add_child(spot)


func _add_floodlight_tower(pos: Vector3) -> void:
	var tower: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.38
	cm.height = 18.0
	tower.mesh = cm
	tower.position = pos + Vector3(0.0, 9.0, 0.0)
	tower.material_override = _make_pbr_mat(Color(0.28, 0.30, 0.33), 0.4, 0.85)
	add_child(tower)

	var head: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(3.2, 1.2, 0.5)
	head.mesh = hm
	head.position = pos + Vector3(0.0, 18.2, 0.0)
	head.material_override = _make_pbr_mat(Color(0.95, 0.97, 1.0), 0.2, 0.0, Color(0.88, 0.94, 1.0), 6.0)
	add_child(head)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = pos + Vector3(0.0, 17.5, 0.0)
	light.light_color = Color(0.92, 0.95, 1.0)
	light.light_energy = 12.0
	light.omni_range = 65.0
	light.shadow_enabled = false
	add_child(light)


# ==============================================================================
# 6. LANDMARK & VEGETASI MADURA
# ==============================================================================
func _build_madura_landmarks() -> void:
	_build_mosque(Vector3(-42.0, 0.0, -120.0))
	_build_spbu(Vector3(34.0, 0.0, -240.0))

	var house_positions: Array[Vector3] = [
		Vector3(-24.0, 0.0, -22.0), Vector3(-24.0, 0.0, -56.0), Vector3(-24.0, 0.0, -90.0),
		Vector3(24.0, 0.0, -28.0), Vector3(24.0, 0.0, -68.0), Vector3(24.0, 0.0, -110.0),
		Vector3(-24.0, 0.0, -215.0), Vector3(-24.0, 0.0, -265.0),
		Vector3(24.0, 0.0, -395.0), Vector3(-24.0, 0.0, -395.0),
		Vector3(-306.0, 0.0, -120.0), Vector3(306.0, 0.0, -260.0),
		Vector3(-26.0, 0.0, -150.0), Vector3(26.0, 0.0, -320.0),
		Vector3(-26.0, 0.0, -520.0), Vector3(26.0, 0.0, -590.0),
		Vector3(-306.0, 0.0, -360.0), Vector3(306.0, 0.0, -520.0),
		Vector3(-34.0,0.0,820.0), Vector3(34.0,0.0,850.0),
		Vector3(-34.0,0.0,260.0), Vector3(34.0,0.0,290.0),
		Vector3(-34.0,0.0,-760.0), Vector3(34.0,0.0,-790.0),
		Vector3(-34.0,0.0,-1450.0), Vector3(34.0,0.0,-1480.0),
	]
	for i in range(house_positions.size()):
		var hp: Vector3 = house_positions[i]
		_build_madura_house(hp, 0.0 if hp.x < 0.0 else PI, i)

	_build_warung(Vector3(-18.0, 0.0, -35.0), 0.0)
	_build_warung(Vector3(18.0, 0.0, -195.0), PI)
	_build_warung(Vector3(-18.0,0.0,820.0),0.0)
	_build_warung(Vector3(18.0,0.0,-700.0),PI)
	_build_warung(Vector3(-18.0,0.0,-1450.0),0.0)


func _make_building_material(seed_value: int, facade: Color) -> StandardMaterial3D:
	# Original procedural facade: generated window grid for albedo plus a
	# separate emission map where only lit windows glow, so blocks read as
	# lived-in at night without any external texture.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create(160, 320, false, Image.FORMAT_RGB8)
	img.fill(facade)
	var glow := Image.create(160, 320, false, Image.FORMAT_RGB8)
	glow.fill(Color(0.0, 0.0, 0.0))
	for row in range(24):
		for col in range(10):
			var lit := rng.randf()
			var rect := Rect2i(7 + col * 15, 7 + row * 13, 7, 6)
			if lit > 0.68:
				img.fill_rect(rect, Color(1.0, 0.78, 0.42))
				glow.fill_rect(rect, Color(1.0, 0.72, 0.34))
			elif lit > 0.58:
				img.fill_rect(rect, Color(0.55, 0.72, 0.92))
				glow.fill_rect(rect, Color(0.30, 0.45, 0.70))
			else:
				img.fill_rect(rect, Color(0.04, 0.06, 0.10))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.albedo_color = Color(0.32, 0.36, 0.44)
	mat.roughness = 0.74
	mat.metallic = 0.08
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.55)
	mat.emission_texture = ImageTexture.create_from_image(glow)
	mat.emission_energy_multiplier = 0.95
	return mat


func _build_city_blocks() -> void:
	# Structured open-world city districts flanking the main sandbox avenue:
	# deterministic mid-rise blocks with lit windows, roofs and collision,
	# kept clear of roads, the drift plaza and the spawn area.
	var materials: Array[StandardMaterial3D] = [
		_make_building_material(101, Color(0.07, 0.08, 0.11)),
		_make_building_material(202, Color(0.10, 0.08, 0.07)),
		_make_building_material(303, Color(0.05, 0.09, 0.10)),
		_make_building_material(404, Color(0.11, 0.10, 0.09)),
	]
	var roof_mat := _make_pbr_mat(Color(0.08, 0.09, 0.11), 0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var placed := 0
	for side in [-1.0, 1.0]:
		for row in range(26):
			var bz := 760.0 - float(row) * 92.0 + rng.randf_range(-16.0, 16.0)
			for depth in range(2):
				var bx: float = side * (52.0 + float(depth) * 58.0 + rng.randf_range(-7.0, 7.0))
				if _is_sandbox_road(bx, bz):
					continue
				if absf(bx - 140.0) < 82.0 and absf(bz + 320.0) < 82.0:
					continue
				if Vector2(bx, bz).distance_to(Vector2(-4.0, -19.0)) < 70.0:
					continue
				var ground_y := _sandbox_ground_height(bx, bz)
				if ground_y < -1.0 or ground_y > 6.0:
					continue
				var width := rng.randf_range(18.0, 30.0)
				var depth_size := rng.randf_range(18.0, 30.0)
				var height := rng.randf_range(16.0, 46.0) * (1.0 - float(depth) * 0.18)
				var building := MeshInstance3D.new()
				building.name = "CityBlock_%02d" % placed
				var mesh := BoxMesh.new()
				mesh.size = Vector3(width, height, depth_size)
				building.mesh = mesh
				building.position = Vector3(bx, ground_y + height * 0.5 - 0.4, bz)
				building.material_override = materials[placed % materials.size()]
				building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(building)
				var roof := MeshInstance3D.new()
				var roof_mesh := BoxMesh.new()
				roof_mesh.size = Vector3(width + 0.7, 0.7, depth_size + 0.7)
				roof.mesh = roof_mesh
				roof.position = Vector3(bx, ground_y + height - 0.05, bz)
				roof.material_override = roof_mat
				add_child(roof)
				var body := StaticBody3D.new()
				body.name = "CityBlockCollision"
				body.position = building.position
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = mesh.size
				shape.shape = box
				body.add_child(shape)
				add_child(body)
				placed += 1


func _detail_box(parent_name: String, pos: Vector3, size: Vector3, mat: Material, yaw: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = parent_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation.y = yaw
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Distance LOD: small props vanish far away with a fade margin
	# instead of costing draw calls across the whole map.
	mi.visibility_range_end = 420.0 if parent_name in ["Ruko", "PapanNama"] else 260.0
	mi.visibility_range_end_margin = 40.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	add_child(mi)
	return mi


func _build_street_detail() -> void:
	# Dense roadside detail along the main avenue so the city reads as a
	# lived-in Indonesian street, not empty boxes: ruko shopfronts with
	# sign boards and awnings, AC units, utility poles with cables,
	# fences, bushes, warung stalls and parked-motor silhouettes.
	# Shared materials and simple meshes keep the Android cost bounded.
	var sign_mats: Array[StandardMaterial3D] = [
		_make_pbr_mat(Color(0.85, 0.15, 0.12), 0.5, 0.0, Color(0.85, 0.15, 0.12), 0.7),
		_make_pbr_mat(Color(0.10, 0.45, 0.85), 0.5, 0.0, Color(0.10, 0.45, 0.85), 0.7),
		_make_pbr_mat(Color(0.95, 0.72, 0.10), 0.5, 0.0, Color(0.95, 0.72, 0.10), 0.6),
		_make_pbr_mat(Color(0.12, 0.65, 0.35), 0.5, 0.0, Color(0.12, 0.65, 0.35), 0.6),
	]
	var wall_mats: Array[StandardMaterial3D] = [
		_make_pbr_mat(Color(0.82, 0.78, 0.70), 0.9),
		_make_pbr_mat(Color(0.70, 0.62, 0.52), 0.9),
		_make_pbr_mat(Color(0.62, 0.70, 0.74), 0.9),
		_make_pbr_mat(Color(0.78, 0.66, 0.55), 0.9),
	]
	var dark := _make_pbr_mat(Color(0.08, 0.09, 0.11), 0.85)
	var pole_mat := _make_pbr_mat(Color(0.32, 0.30, 0.28), 0.9)
	var leaf_mat := _make_pbr_mat(Color(0.13, 0.34, 0.16), 0.95)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	# Blender-authored Madura props (siwalan palm, warung, road sign),
	# duplicated along the avenue; see blender/make_madura_props.py.
	var props_scene := load("res://assets/env/msr_props.glb") as PackedScene
	var props_root: Node3D = props_scene.instantiate() as Node3D if props_scene != null else null
	var detail := Node3D.new()
	detail.name = "StreetDetail"
	add_child(detail)
	for side in [-1.0, 1.0]:
		for row in range(30):
			var bz := 720.0 - float(row) * 78.0 + rng.randf_range(-9.0, 9.0)
			if absf(bz + 19.0) < 46.0:
				continue
			var bx: float = side * rng.randf_range(19.0, 25.0)
			if _is_sandbox_road(bx, bz):
				continue
			var gy := _sandbox_ground_height(bx, bz)
			if gy < -1.0 or gy > 6.0:
				continue
			var w := rng.randf_range(10.0, 16.0)
			var h := rng.randf_range(5.5, 10.5)
			var shop := _detail_box("Ruko", Vector3(bx, gy + h * 0.5, bz), Vector3(9.0, h, w), wall_mats[row % wall_mats.size()])
			shop.reparent(detail)
			# Sign board facing the road + awning + AC unit.
			var face_x: float = bx - side * 4.65
			var sign := _detail_box("PapanNama", Vector3(face_x, gy + h - 0.9, bz), Vector3(0.25, 1.15, w * 0.82), sign_mats[row % sign_mats.size()])
			sign.reparent(detail)
			var awning := _detail_box("Kanopi", Vector3(bx - side * 5.6, gy + 3.1, bz), Vector3(2.2, 0.14, w * 0.9), sign_mats[(row + 1) % sign_mats.size()])
			awning.rotation.z = side * 0.18
			awning.reparent(detail)
			var ac := _detail_box("AC", Vector3(face_x, gy + h * 0.62, bz + w * 0.28), Vector3(0.5, 0.65, 0.9), _make_pbr_mat(Color(0.78, 0.80, 0.82), 0.7))
			ac.reparent(detail)
			# Parked motor silhouette + bush in front of some shops.
			if row % 2 == 0:
				var motor := _detail_box("MotorParkir", Vector3(bx - side * 6.4, gy + 0.55, bz - w * 0.3), Vector3(0.45, 1.05, 1.9), dark, rng.randf_range(-0.25, 0.25))
				motor.reparent(detail)
			var bush := MeshInstance3D.new()
			bush.name = "Semak"
			var bush_mesh := SphereMesh.new()
			bush_mesh.radius = rng.randf_range(0.55, 0.95)
			bush_mesh.height = bush_mesh.radius * 1.5
			bush_mesh.radial_segments = 8
			bush_mesh.rings = 5
			bush.mesh = bush_mesh
			bush.position = Vector3(bx - side * 6.9, gy + 0.45, bz + w * 0.38)
			bush.material_override = leaf_mat
			detail.add_child(bush)
		# Utility poles with sagging cable segments along the avenue.
		var prev_top := Vector3.ZERO
		for row in range(26):
			var pz := 740.0 - float(row) * 92.0
			var px: float = side * 13.5
			var gy := _sandbox_ground_height(px, pz)
			var pole := _detail_box("TiangListrik", Vector3(px, gy + 4.6, pz), Vector3(0.28, 9.2, 0.28), pole_mat)
			pole.reparent(detail)
			var cross := _detail_box("PalangTiang", Vector3(px, gy + 8.7, pz), Vector3(2.4, 0.16, 0.16), pole_mat)
			cross.reparent(detail)
			var top := Vector3(px, gy + 8.9, pz)
			if prev_top != Vector3.ZERO:
				var mid := (prev_top + top) * 0.5 + Vector3(0, -1.1, 0)
				for seg in [[prev_top, mid], [mid, top]]:
					var a: Vector3 = seg[0]
					var b: Vector3 = seg[1]
					var cable := _detail_box("Kabel", (a + b) * 0.5, Vector3(0.045, 0.045, a.distance_to(b)), dark)
					cable.look_at_from_position((a + b) * 0.5, b, Vector3.UP)
					cable.reparent(detail)
			prev_top = top
		# Place Blender props between shopfronts.
		if props_root != null:
			for row in range(16):
				var pz2 := 680.0 - float(row) * 118.0
				var px2: float = side * 15.5
				var gy2 := _sandbox_ground_height(px2, pz2)
				if gy2 < -1.0 or gy2 > 6.0:
					continue
				var prop_name: String = ["Siwalan", "Warung", "Rambu"][row % 3]
				var template := props_root.find_child(prop_name, true, false) as Node3D
				if template == null:
					continue
				var prop := template.duplicate() as Node3D
				prop.position = Vector3(px2, gy2, pz2)
				prop.rotation.y = -side * PI * 0.5 + rng.randf_range(-0.15, 0.15)
				detail.add_child(prop)


func _build_salt_ponds() -> void:
	# Geometric salt ponds (tambak garam) on the southern coastal plain
	# between Sampang-Pamekasan and near Kalianget/Sumenep: shallow reflective
	# rectangles with earthen bunds and white salt piles.
	var water_mat := _make_pbr_mat(Color(0.16, 0.34, 0.46), 0.08, 0.55)
	var bund_mat := _make_pbr_mat(Color(0.42, 0.36, 0.27), 0.95)
	var salt_mat := _make_pbr_mat(Color(0.96, 0.97, 0.98), 0.55)
	var pond_mesh := BoxMesh.new()
	pond_mesh.size = Vector3(38.0, 0.12, 26.0)
	var bund_mesh := BoxMesh.new()
	bund_mesh.size = Vector3(40.0, 0.35, 28.0)
	var pile_mesh := CylinderMesh.new()
	pile_mesh.top_radius = 0.05
	pile_mesh.bottom_radius = 1.5
	pile_mesh.height = 1.3
	pile_mesh.radial_segments = 10
	var zones := [Vector2(-60.0, -520.0), Vector2(-1150.0, -1420.0)]
	var index := 0
	for zone in zones:
		var pz: float = zone.x
		while pz > zone.y:
			for px in [340.0, 386.0]:
				var bund := MeshInstance3D.new()
				bund.name = "SaltPondBund_%02d" % index
				bund.mesh = bund_mesh
				bund.position = Vector3(px, 0.02, pz)
				bund.material_override = bund_mat
				add_child(bund)
				var pond := MeshInstance3D.new()
				pond.name = "SaltPond_%02d" % index
				pond.mesh = pond_mesh
				pond.position = Vector3(px, 0.16, pz)
				pond.material_override = water_mat
				add_child(pond)
				if index % 3 == 0:
					var pile := MeshInstance3D.new()
					pile.name = "SaltPile"
					pile.mesh = pile_mesh
					pile.position = Vector3(px + 14.0, 0.75, pz + 8.0)
					pile.material_override = salt_mat
					add_child(pile)
				index += 1
			pz -= 34.0


func _build_taneyan_compounds() -> void:
	# Taneyan lanjhang family compounds: a row of houses around a long yard
	# with a small langgar (prayer house) at one end, set back from the road.
	var wall_mat := _make_pbr_mat(Color(0.82, 0.76, 0.64), 0.88)
	var roof_mat := _make_pbr_mat(Color(0.52, 0.24, 0.15), 0.85)
	var langgar_mat := _make_pbr_mat(Color(0.88, 0.89, 0.85), 0.8)
	var dome_mat := _make_pbr_mat(Color(0.10, 0.45, 0.30), 0.45, 0.35)
	for origin in [Vector3(-175.0, 0.0, 620.0), Vector3(-185.0, 0.0, -60.0), Vector3(-175.0, 0.0, -980.0), Vector3(185.0, 0.0, -1350.0)]:
		for i in range(4):
			var house_pos: Vector3 = origin + Vector3(float(i) * 13.0, 0.0, 0.0)
			var gy := _sandbox_ground_height(house_pos.x, house_pos.z)
			var house := MeshInstance3D.new()
			house.name = "TaneyanHouse"
			var hm := BoxMesh.new()
			hm.size = Vector3(10.0, 3.6, 7.0)
			house.mesh = hm
			house.position = Vector3(house_pos.x, gy + 2.0, house_pos.z)
			house.material_override = wall_mat
			add_child(house)
			var roof := MeshInstance3D.new()
			var rm := PrismMesh.new()
			rm.size = Vector3(11.4, 2.6, 8.4)
			roof.mesh = rm
			roof.position = Vector3(house_pos.x, gy + 5.1, house_pos.z)
			roof.material_override = roof_mat
			add_child(roof)
		var langgar_pos: Vector3 = origin + Vector3(-16.0, 0.0, 0.0)
		var lgy := _sandbox_ground_height(langgar_pos.x, langgar_pos.z)
		var langgar := MeshInstance3D.new()
		langgar.name = "TaneyanLanggar"
		var lm := BoxMesh.new()
		lm.size = Vector3(6.0, 3.4, 6.0)
		langgar.mesh = lm
		langgar.position = Vector3(langgar_pos.x, lgy + 1.9, langgar_pos.z)
		langgar.material_override = langgar_mat
		add_child(langgar)
		var dome := MeshInstance3D.new()
		var dm := SphereMesh.new()
		dm.radius = 2.4
		dm.height = 3.2
		dome.mesh = dm
		dome.position = Vector3(langgar_pos.x, lgy + 4.6, langgar_pos.z)
		dome.material_override = dome_mat
		add_child(dome)


func _build_roadside_bollards() -> void:
	# Reflective delineator bollards along the main avenue, batched as one
	# MultiMesh draw call.
	var xforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var bz := 940.0
		while bz > -1580.0:
			var bx: float = side * 10.05
			var at_crossing := false
			for crossing_z in [800.0, 350.0, -180.0, -700.0, -1250.0, -1600.0]:
				if absf(bz - crossing_z) < 13.0:
					at_crossing = true
			if not at_crossing:
				xforms.append(Transform3D(Basis.IDENTITY, Vector3(bx, 0.42, bz)))
			bz -= 36.0
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.09
	mesh.bottom_radius = 0.13
	mesh.height = 0.84
	mesh.radial_segments = 8
	var mat := _make_pbr_mat(Color(0.92, 0.94, 0.96), 0.35, 0.1, Color(1.0, 0.55, 0.18), 1.4)
	_create_multimesh("RoadsideBollards", mesh, xforms, mat)


func _build_madura_district_signs() -> void:
	var districts: Array[Dictionary] = [
		{"name":"KABUPATEN BANGKALAN","z":820.0},
		{"name":"KABUPATEN SAMPANG","z":260.0},
		{"name":"KABUPATEN PAMEKASAN","z":-700.0},
		{"name":"KABUPATEN SUMENEP","z":-1450.0}
	]
	var pole_mat := _make_pbr_mat(Color(0.18,0.20,0.22),0.58,0.72)
	var board_mat := _make_pbr_mat(Color(0.025,0.22,0.16),0.72)
	for district in districts:
		for side in [-1.0,1.0]:
			var sign_root := Node3D.new()
			sign_root.name = "DistrictSign_" + str(district["name"]).replace(" ","_")
			var sign_x: float = float(side) * 19.0
			sign_root.position = Vector3(sign_x,_sandbox_ground_height(sign_x,float(district["z"])),float(district["z"]))
			sign_root.rotation.y = 0.0 if side < 0.0 else PI
			add_child(sign_root)
			for post_x in [-2.55,2.55]:
				var post := MeshInstance3D.new()
				var post_mesh := CylinderMesh.new()
				post_mesh.top_radius = 0.055
				post_mesh.bottom_radius = 0.075
				post_mesh.height = 3.2
				post.mesh = post_mesh
				post.position = Vector3(post_x,1.6,0.0)
				post.material_override = pole_mat
				sign_root.add_child(post)
			var board := MeshInstance3D.new()
			var board_mesh := BoxMesh.new()
			board_mesh.size = Vector3(5.6,1.25,0.16)
			board.mesh = board_mesh
			board.position = Vector3(0.0,2.65,0.0)
			board.material_override = board_mat
			sign_root.add_child(board)
			var label := Label3D.new()
			label.text = str(district["name"])
			label.font_size = 30
			label.pixel_size = 0.012
			label.position = Vector3(0.0,2.65,0.095)
			label.modulate = Color(0.98,0.95,0.78)
			sign_root.add_child(label)


func _collect_prop_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_prop_meshes(child, output)


func _get_prop_bounds(prop: Node3D) -> AABB:
	var meshes: Array[MeshInstance3D] = []
	_collect_prop_meshes(prop, meshes)
	var bounds := AABB()
	var first := true
	var inverse := prop.global_transform.affine_inverse()
	for mi in meshes:
		var local_box: AABB = (inverse * mi.global_transform) * mi.mesh.get_aabb()
		bounds = local_box if first else bounds.merge(local_box)
		first = false
	return bounds


func _fit_prop_to_height(prop: Node3D, target_height: float) -> void:
	var bounds := _get_prop_bounds(prop)
	if bounds.size.y <= 0.001:
		return
	var factor := target_height / bounds.size.y
	var centre := bounds.get_center()
	prop.scale = Vector3.ONE * factor
	prop.position = Vector3(-centre.x * factor, -bounds.position.y * factor, -centre.z * factor)


func _fit_prop_to_width(prop: Node3D, target_width: float) -> void:
	var bounds := _get_prop_bounds(prop)
	var horizontal := maxf(bounds.size.x, bounds.size.z)
	if horizontal <= 0.001:
		return
	var factor := target_width / horizontal
	var centre := bounds.get_center()
	prop.scale = Vector3.ONE * factor
	prop.position = Vector3(-centre.x * factor, -bounds.position.y * factor, -centre.z * factor)


func _build_madura_house(pos: Vector3, yaw: float, idx: int) -> void:
	var house_path := "res://assets/env/house_1.glb" if idx % 2 == 0 else "res://assets/env/house_2.glb"
	if ResourceLoader.exists(house_path):
		var packed := load(house_path) as PackedScene
		if packed != null:
			var holder := Node3D.new()
			holder.name = "MaduraHouse_%02d" % idx
			holder.position = Vector3(pos.x, _sandbox_ground_height(pos.x, pos.z), pos.z)
			holder.rotation.y = yaw
			add_child(holder)
			var model := packed.instantiate() as Node3D
			if model != null:
				holder.add_child(model)
				var house_width := 6.8 if idx % 2 == 0 else 8.2
				_fit_prop_to_width(model, house_width)
				var collision := StaticBody3D.new()
				collision.name = "HouseCollision"
				var shape := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = Vector3(house_width * 0.88, 7.8 if idx % 2 == 0 else 7.2, house_width * 0.82)
				shape.shape = box
				shape.position.y = box.size.y * 0.5
				collision.add_child(shape)
				holder.add_child(collision)
				return
			holder.queue_free()

	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var wall_colors: Array[Color] = [
		Color(0.84, 0.78, 0.66), Color(0.76, 0.80, 0.74), Color(0.82, 0.72, 0.64), Color(0.85, 0.83, 0.78)
	]
	var wall_mat: StandardMaterial3D = _make_pbr_mat(wall_colors[idx % wall_colors.size()], 0.88)
	var roof_mat: StandardMaterial3D = _make_pbr_mat(Color(0.56, 0.22, 0.14), 0.82)
	var wood_mat: StandardMaterial3D = _make_pbr_mat(Color(0.28, 0.16, 0.09), 0.85)
	var win_mat: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.82, 0.48), 0.2, 0.0, Color(1.0, 0.76, 0.36), 3.6)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(11.0, 4.4, 9.0)
	body.mesh = bm
	body.position = Vector3(0.0, 2.2, 0.0)
	body.material_override = wall_mat
	root.add_child(body)

	var roof: MeshInstance3D = MeshInstance3D.new()
	var rm: PrismMesh = PrismMesh.new()
	rm.size = Vector3(12.8, 3.2, 10.6)
	roof.mesh = rm
	roof.position = Vector3(0.0, 5.9, 0.0)
	roof.material_override = roof_mat
	root.add_child(roof)

	var door: MeshInstance3D = MeshInstance3D.new()
	var dm: BoxMesh = BoxMesh.new()
	dm.size = Vector3(0.18, 2.4, 1.3)
	door.mesh = dm
	door.position = Vector3(5.52, 1.2, 0.0)
	door.material_override = wood_mat
	root.add_child(door)

	for wz in [-2.6, 2.6]:
		var win: MeshInstance3D = MeshInstance3D.new()
		var wm: BoxMesh = BoxMesh.new()
		wm.size = Vector3(0.16, 1.4, 1.8)
		win.mesh = wm
		win.position = Vector3(5.52, 2.2, wz)
		win.material_override = win_mat
		root.add_child(win)


func _build_mosque(pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(pos.x, _sandbox_ground_height(pos.x, pos.z), pos.z)
	add_child(root)

	var white_mat: StandardMaterial3D = _make_pbr_mat(Color(0.90, 0.91, 0.88), 0.72)
	var gold_mat: StandardMaterial3D = _make_pbr_mat(Color(0.92, 0.74, 0.24), 0.22, 0.92, Color(0.85, 0.65, 0.16), 0.65)
	var green_mat: StandardMaterial3D = _make_pbr_mat(Color(0.08, 0.42, 0.24), 0.65)

	var hall: MeshInstance3D = MeshInstance3D.new()
	var hm: BoxMesh = BoxMesh.new()
	hm.size = Vector3(22.0, 9.0, 22.0)
	hall.mesh = hm
	hall.position = Vector3(0.0, 4.5, 0.0)
	hall.material_override = white_mat
	root.add_child(hall)

	var mosque_body := StaticBody3D.new()
	mosque_body.name = "MosqueHallCollision"
	var mosque_shape := CollisionShape3D.new()
	var mosque_box := BoxShape3D.new()
	mosque_box.size = Vector3(22.0,9.0,22.0)
	mosque_shape.shape = mosque_box
	mosque_shape.position = Vector3(0.0,4.5,0.0)
	mosque_body.add_child(mosque_shape)
	root.add_child(mosque_body)

	var dome: MeshInstance3D = MeshInstance3D.new()
	var dm: SphereMesh = SphereMesh.new()
	dm.radius = 7.2
	dm.height = 11.5
	dome.mesh = dm
	dome.position = Vector3(0.0, 10.6, 0.0)
	dome.material_override = gold_mat
	root.add_child(dome)

	var minaret: MeshInstance3D = MeshInstance3D.new()
	var mm: CylinderMesh = CylinderMesh.new()
	mm.top_radius = 1.15
	mm.bottom_radius = 1.75
	mm.height = 28.0
	minaret.mesh = mm
	minaret.position = Vector3(13.0, 14.0, 11.0)
	minaret.material_override = white_mat
	root.add_child(minaret)

	var top_bulb: MeshInstance3D = MeshInstance3D.new()
	var tm: SphereMesh = SphereMesh.new()
	tm.radius = 1.35
	tm.height = 2.4
	top_bulb.mesh = tm
	top_bulb.position = Vector3(13.0, 28.8, 11.0)
	top_bulb.material_override = green_mat
	root.add_child(top_bulb)

	var glow: OmniLight3D = OmniLight3D.new()
	glow.position = Vector3(0.0, 16.0, 0.0)
	glow.light_color = Color(0.95, 0.88, 0.58)
	glow.light_energy = 10.0
	glow.omni_range = 42.0
	root.add_child(glow)


func _build_spbu(pos: Vector3) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(pos.x, _sandbox_ground_height(pos.x, pos.z), pos.z)
	add_child(root)

	var red_mat: StandardMaterial3D = _make_pbr_mat(Color(0.86, 0.14, 0.14), 0.35, 0.25, Color(0.92, 0.14, 0.14), 1.4)
	var white_mat: StandardMaterial3D = _make_pbr_mat(Color(0.94, 0.96, 0.98), 0.45)

	var canopy: MeshInstance3D = MeshInstance3D.new()
	var cm: BoxMesh = BoxMesh.new()
	cm.size = Vector3(20.0, 1.4, 24.0)
	canopy.mesh = cm
	canopy.position = Vector3(0.0, 6.2, 0.0)
	canopy.material_override = red_mat
	root.add_child(canopy)

	var spbu_collision := StaticBody3D.new()
	spbu_collision.name = "SPBUCollision"
	root.add_child(spbu_collision)
	for px in [-7.0, 7.0]:
		for pz in [-8.0, 8.0]:
			var pillar: MeshInstance3D = MeshInstance3D.new()
			var pm: BoxMesh = BoxMesh.new()
			pm.size = Vector3(0.9, 6.0, 0.9)
			pillar.mesh = pm
			pillar.position = Vector3(px, 3.0, pz)
			pillar.material_override = white_mat
			root.add_child(pillar)

			var pillar_collision := CollisionShape3D.new()
			var pillar_shape := BoxShape3D.new()
			pillar_shape.size = pm.size
			pillar_collision.shape = pillar_shape
			pillar_collision.position = pillar.position
			spbu_collision.add_child(pillar_collision)

	var canopy_collision := CollisionShape3D.new()
	var canopy_shape := BoxShape3D.new()
	canopy_shape.size = cm.size
	canopy_collision.shape = canopy_shape
	canopy_collision.position = canopy.position
	spbu_collision.add_child(canopy_collision)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, 5.2, 0.0)
	light.light_color = Color(0.96, 0.98, 1.0)
	light.light_energy = 14.0
	light.omni_range = 38.0
	light.shadow_enabled = false
	root.add_child(light)


func _build_warung(pos: Vector3, yaw: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(pos.x, _sandbox_ground_height(pos.x, pos.z), pos.z)
	root.rotation.y = yaw
	add_child(root)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(6.2, 3.2, 5.0)
	body.mesh = bm
	body.position = Vector3(0.0, 1.6, 0.0)
	body.material_override = _make_pbr_mat(Color(0.26, 0.20, 0.16), 0.85)
	root.add_child(body)

	var shop_collision := StaticBody3D.new()
	shop_collision.name = "WarungCollision"
	var shop_shape := CollisionShape3D.new()
	var shop_box := BoxShape3D.new()
	shop_box.size = bm.size
	shop_shape.shape = shop_box
	shop_shape.position = body.position
	shop_collision.add_child(shop_shape)
	root.add_child(shop_collision)

	var counter := MeshInstance3D.new()
	var counter_mesh := BoxMesh.new()
	counter_mesh.size = Vector3(0.68,0.78,2.9)
	counter.mesh = counter_mesh
	counter.position = Vector3(2.55,0.48,0.0)
	counter.material_override = _make_pbr_mat(Color(0.30,0.18,0.10),0.72)
	root.add_child(counter)

	var awning := MeshInstance3D.new()
	var awning_mesh := BoxMesh.new()
	awning_mesh.size = Vector3(1.85,0.18,5.7)
	awning.mesh = awning_mesh
	awning.position = Vector3(2.55,3.0,0.0)
	awning.material_override = _make_pbr_mat(Color(0.72,0.09,0.07),0.56,0.0,Color(0.34,0.025,0.018),0.38)
	root.add_child(awning)

	var shop_label := Label3D.new()
	shop_label.text = "WARUNG MADURA"
	shop_label.font_size = 30
	shop_label.pixel_size = 0.008
	shop_label.position = Vector3(3.18,2.55,0.0)
	shop_label.rotation.y = -PI*0.5
	shop_label.modulate = Color(1.0,0.88,0.58)
	shop_label.outline_size = 8
	shop_label.outline_modulate = Color(0.12,0.055,0.025)
	root.add_child(shop_label)

	var table_mat := _make_pbr_mat(Color(0.30,0.18,0.10),0.76)
	for table_z in [-1.55,1.55]:
		var table := MeshInstance3D.new()
		var table_mesh := CylinderMesh.new()
		table_mesh.top_radius = 0.48
		table_mesh.bottom_radius = 0.42
		table_mesh.height = 0.12
		table.mesh = table_mesh
		table.position = Vector3(4.1,0.78,table_z)
		table.material_override = table_mat
		root.add_child(table)
		var table_leg := MeshInstance3D.new()
		var leg_mesh := CylinderMesh.new()
		leg_mesh.top_radius = 0.055
		leg_mesh.bottom_radius = 0.07
		leg_mesh.height = 0.72
		table_leg.mesh = leg_mesh
		table_leg.position = Vector3(4.1,0.36,table_z)
		table_leg.material_override = table_mat
		root.add_child(table_leg)

	var banner: MeshInstance3D = MeshInstance3D.new()
	var bnm: BoxMesh = BoxMesh.new()
	bnm.size = Vector3(0.2, 1.0, 5.4)
	banner.mesh = bnm
	banner.position = Vector3(3.15, 2.8, 0.0)
	banner.material_override = _make_pbr_mat(Color(1.0, 0.58, 0.12), 0.3, 0.0, Color(1.0, 0.54, 0.10), 4.0)
	root.add_child(banner)

	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = Vector3(3.8, 2.5, 0.0)
	lamp.light_color = Color(1.0, 0.72, 0.36)
	lamp.light_energy = 5.5
	lamp.omni_range = 18.0
	root.add_child(lamp)


func _collect_prop_mesh_entries(node: Node, parent_xform: Transform3D, out: Array[Dictionary]) -> void:
	var current_xform := parent_xform
	if node is Node3D:
		current_xform = parent_xform * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			out.append({
				"mesh": mi.mesh,
				"transform": current_xform,
				"material": mi.get_active_material(0),
			})
	for child in node.get_children():
		_collect_prop_mesh_entries(child, current_xform, out)


func _build_madura_vegetation() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	var palm_scene: PackedScene = null
	if ResourceLoader.exists("res://assets/env/palm_trees.glb"):
		palm_scene = load("res://assets/env/palm_trees.glb") as PackedScene

	var palm_tree_xforms: Array[Transform3D] = []
	var palm_scales: Array[float] = []
	for i in range(520):
		if palm_tree_xforms.size() >= 56:
			break
		var tz: float = rng.randf_range(-1660.0, 1020.0)
		var tx: float = rng.randf_range(-500.0, 500.0)
		if absf(tx) > _sandbox_land_half_width(tz) - 24.0:
			continue
		if _is_sandbox_road(tx, tz):
			continue
		if absf(tx - 140.0) < 66.0 and absf(tz + 320.0) < 66.0:
			continue
		var gy: float = _sandbox_ground_height(tx, tz)
		var yaw: float = rng.randf_range(0.0, TAU)
		var target_h: float = rng.randf_range(8.0, 11.0)
		palm_tree_xforms.append(Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)), Vector3(tx, gy, tz)))
		palm_scales.append(target_h)

	if palm_tree_xforms.is_empty():
		return

	if palm_scene != null:
		var sample := palm_scene.instantiate() as Node3D
		if sample != null:
			var entries: Array[Dictionary] = []
			_collect_prop_mesh_entries(sample, Transform3D.IDENTITY, entries)
			var bounds := AABB()
			var first := true
			for entry in entries:
				var local_box: AABB = (entry["transform"] as Transform3D) * (entry["mesh"] as Mesh).get_aabb()
				bounds = local_box if first else bounds.merge(local_box)
				first = false
			sample.free()

			if not entries.is_empty() and bounds.size.y > 0.001:
				var factor: float = 1.0 / bounds.size.y
				var centre: Vector3 = bounds.get_center()
				var norm_xform := Transform3D(
					Basis.IDENTITY.scaled(Vector3.ONE * factor),
					Vector3(-centre.x * factor, -bounds.position.y * factor, -centre.z * factor)
				)
				for entry_idx in range(entries.size()):
					var entry: Dictionary = entries[entry_idx]
					var entry_xform: Transform3D = norm_xform * (entry["transform"] as Transform3D)
					var inst_xforms: Array[Transform3D] = []
					for t_idx in range(palm_tree_xforms.size()):
						var scaled_root := Transform3D(
							palm_tree_xforms[t_idx].basis.scaled(Vector3.ONE * palm_scales[t_idx]),
							palm_tree_xforms[t_idx].origin
						)
						inst_xforms.append(scaled_root * entry_xform)
					_create_multimesh(
						"CoconutPalms_%02d" % entry_idx,
						entry["mesh"] as Mesh,
						inst_xforms,
						entry["material"] as Material
					)
				return

	# Fallback prosedural tetap di-batch ke MultiMesh (2 draw call total).
	var trunk_mat: StandardMaterial3D = _make_pbr_mat(Color(0.32, 0.24, 0.16), 0.92)
	var leaf_mat: StandardMaterial3D = _make_pbr_mat(Color(0.11, 0.28, 0.10), 0.78)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 10.5
	var frond_mesh := BoxMesh.new()
	frond_mesh.size = Vector3(0.55, 0.12, 4.4)

	var trunk_xforms: Array[Transform3D] = []
	var frond_xforms: Array[Transform3D] = []
	var trunk_local := Transform3D(Basis.from_euler(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(3.0))), Vector3(0.0, 5.25, 0.0))
	for t_idx in range(palm_tree_xforms.size()):
		var s: float = palm_scales[t_idx] / 10.0
		var scaled_root := Transform3D(palm_tree_xforms[t_idx].basis.scaled(Vector3.ONE * s), palm_tree_xforms[t_idx].origin)
		trunk_xforms.append(scaled_root * trunk_local)
		for f in range(6):
			var angle: float = (TAU / 6.0) * float(f)
			var frond_local := Transform3D(Basis.from_euler(Vector3(0.35, angle, 0.0)), Vector3(sin(angle) * 1.9, 9.8, cos(angle) * 1.9))
			frond_xforms.append(scaled_root * frond_local)

	_create_multimesh("CoconutPalmTrunks", trunk_mesh, trunk_xforms, trunk_mat)
	_create_multimesh("CoconutPalmFronds", frond_mesh, frond_xforms, leaf_mat)


# ==============================================================================
# 7. MODE JEMBATAN SURAMADU 1:1 (5.438m, 30m LEBAR, PYLON 146m, JALUR MOTOR)
# ==============================================================================
func _get_bridge_height(z: float) -> float:
	# Profile follows the real bridge sections instead of one generic curve.
	# Causeways sit low; approach bridges rise to the 35m ship-clearance deck.
	if z >= SURABAYA_CAUSEWAY_END_Z:
		return 6.0
	if z >= SURABAYA_APPROACH_END_Z:
		var t := inverse_lerp(SURABAYA_CAUSEWAY_END_Z, SURABAYA_APPROACH_END_Z, z)
		return lerpf(6.0, MAIN_DECK_HEIGHT, t)
	if z >= MAIN_BRIDGE_END_Z:
		return MAIN_DECK_HEIGHT
	if z >= MADURA_APPROACH_END_Z:
		var t := inverse_lerp(MAIN_BRIDGE_END_Z, MADURA_APPROACH_END_Z, z)
		return lerpf(MAIN_DECK_HEIGHT, 6.0, t)
	return 6.0


func _build_suramadu_bridge() -> void:
	var asphalt: Material = _create_asphalt_material()
	var concrete: StandardMaterial3D = _create_concrete_material(Color(0.76, 0.78, 0.82))
	var dark_concrete: StandardMaterial3D = _make_pbr_mat(Color(0.42, 0.44, 0.48), 0.86)
	var steel_rail: StandardMaterial3D = _make_pbr_mat(Color(0.72, 0.75, 0.78), 0.35, 0.85)
	var cable_mat: StandardMaterial3D = _make_pbr_mat(Color(0.86, 0.89, 0.94), 0.28, 0.80)
	var white_mat: StandardMaterial3D = _make_pbr_mat(Color(0.95, 0.96, 0.98), 0.45)
	var yellow_mat: StandardMaterial3D = _make_pbr_mat(Color(0.98, 0.78, 0.14), 0.40, 0.0, Color(0.98, 0.78, 0.14), 0.25)
	var red_mat: StandardMaterial3D = _make_pbr_mat(Color(0.88, 0.14, 0.14), 0.45)
	var lamp_glow: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.88, 0.60), 0.2, 0.0, Color(1.0, 0.80, 0.45), 5.0)
	var beacon_mat: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.08, 0.08), 0.2, 0.0, Color(1.0, 0.08, 0.06), 8.0)
	var led_blue: StandardMaterial3D = _make_pbr_mat(Color(0.18, 0.65, 1.0), 0.2, 0.0, Color(0.18, 0.65, 1.0), 4.2)
	var led_red: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.18, 0.16), 0.2, 0.0, Color(1.0, 0.18, 0.16), 4.2)

	var seg_len: float = 40.0
	var z: float = SURAMADU_START_Z
	var seg_idx: int = 0
	var sea_y: float = -14.0

	var seg_col_body: StaticBody3D = StaticBody3D.new()
	seg_col_body.name = "SuramaduDeckCollision"
	add_child(seg_col_body)

	var bridge_lamp_poles: Array[Transform3D] = []
	var bridge_lamp_arms: Array[Transform3D] = []
	var bridge_lamp_bulbs: Array[Transform3D] = []
	var bridge_dash_xforms: Array[Transform3D] = []
	var bridge_pier_xforms: Array[Transform3D] = []

	while z > SURAMADU_END_Z:
		var z_next: float = maxf(z - seg_len, SURAMADU_END_Z)
		var actual_len: float = z - z_next
		var z_mid: float = (z + z_next) * 0.5
		var y0: float = _get_bridge_height(z)
		var y1: float = _get_bridge_height(z_next)
		var y_mid: float = (y0 + y1) * 0.5
		var slope_rad: float = atan2(y1 - y0, actual_len)
		var seg_xform := Transform3D(Basis(Vector3.RIGHT, slope_rad), Vector3(0.0, y_mid, z_mid))

		var seg_root: Node3D = Node3D.new()
		seg_root.transform = seg_xform
		add_child(seg_root)

		_add_box_local(seg_root, Vector3(SURAMADU_WIDTH, 0.4, actual_len + 0.15), Vector3(0.0, -0.2, 0.0), asphalt)
		_add_box_local(seg_root, Vector3(SURAMADU_WIDTH + 0.8, 2.2, actual_len + 0.15), Vector3(0.0, -1.5, 0.0), dark_concrete)

		var col: CollisionShape3D = CollisionShape3D.new()
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = Vector3(SURAMADU_WIDTH, 1.0, actual_len + 0.4)
		col.shape = box_shape
		col.position = Vector3(0.0, y_mid - 0.5, z_mid)
		col.rotation.x = slope_rad
		seg_col_body.add_child(col)

		# Collision pembatas kiri, kanan, dan median tengah (tebal 1.0m agar tidak tembus saat ngebut)
		for bx in [-14.75, 0.0, 14.75]:
			var rail_col := CollisionShape3D.new()
			var rail_shape := BoxShape3D.new()
			rail_shape.size = Vector3(1.0, 1.8, actual_len + 0.4)
			rail_col.shape = rail_shape
			rail_col.position = Vector3(bx, y_mid + 0.9, z_mid)
			rail_col.rotation.x = slope_rad
			seg_col_body.add_child(rail_col)

		_add_box_local(seg_root, Vector3(0.85, 0.95, actual_len), Vector3(0.0, 0.47, 0.0), concrete)

		for side in [-1.0, 1.0]:
			_add_box_local(seg_root, Vector3(0.45, 0.85, actual_len), Vector3(side * 10.6, 0.42, 0.0), concrete)
			_add_box_local(seg_root, Vector3(0.22, 0.06, actual_len), Vector3(side * 1.15, 0.03, 0.0), yellow_mat)
			_add_box_local(seg_root, Vector3(0.22, 0.06, actual_len), Vector3(side * 9.95, 0.03, 0.0), yellow_mat)
			_add_box_local(seg_root, Vector3(0.55, 0.75, actual_len), Vector3(side * 14.75, 0.37, 0.0), concrete)
			_add_box_local(seg_root, Vector3(0.18, 0.55, actual_len), Vector3(side * 14.75, 1.02, 0.0), steel_rail)

		if seg_idx % 2 == 0:
			for lane_x in [-5.55, 5.55]:
				bridge_dash_xforms.append(seg_xform * Transform3D(Basis.IDENTITY, Vector3(lane_x, 0.03, 0.0)))

		var curb_col_mat: StandardMaterial3D = red_mat if (seg_idx % 2 == 0) else white_mat
		for side in [-1.0, 1.0]:
			_add_box_local(seg_root, Vector3(0.18, 0.24, actual_len * 0.48), Vector3(side * 14.42, 0.18, 0.0), curb_col_mat)

		_collect_median_double_lamp(seg_xform, bridge_lamp_poles, bridge_lamp_arms, bridge_lamp_bulbs, seg_root, seg_idx % 8 == 0)

		if seg_idx % 2 == 0 and absf(z_mid - PYLON_1_Z) > 55.0 and absf(z_mid - PYLON_2_Z) > 55.0:
			var pier_h: float = (y_mid - 2.2) - sea_y
			if pier_h > 1.0:
				for side in [-1.0, 1.0]:
					bridge_pier_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(2.8, pier_h, 3.6)), Vector3(side * 9.5, sea_y + pier_h * 0.5, z_mid)))

		z = z_next
		seg_idx += 1

	var b_pole_mesh := BoxMesh.new()
	b_pole_mesh.size = Vector3(0.24, 9.5, 0.24)
	_create_multimesh("SuramaduLampPoles", b_pole_mesh, bridge_lamp_poles, steel_rail)

	var b_arm_mesh := BoxMesh.new()
	b_arm_mesh.size = Vector3(3.4, 0.16, 0.18)
	_create_multimesh("SuramaduLampArms", b_arm_mesh, bridge_lamp_arms, steel_rail)

	var b_bulb_mesh := BoxMesh.new()
	b_bulb_mesh.size = Vector3(0.95, 0.16, 0.42)
	_create_multimesh("SuramaduLampBulbs", b_bulb_mesh, bridge_lamp_bulbs, lamp_glow)

	var b_dash_mesh := BoxMesh.new()
	b_dash_mesh.size = Vector3(0.22, 0.06, 9.0)
	_create_multimesh("SuramaduLaneDashes", b_dash_mesh, bridge_dash_xforms, white_mat)

	var unit_pier_mesh := BoxMesh.new()
	unit_pier_mesh.size = Vector3.ONE
	_create_multimesh("SuramaduPiers", unit_pier_mesh, bridge_pier_xforms, dark_concrete)

	_build_suramadu_pylon_1to1(PYLON_1_Z, concrete, dark_concrete, cable_mat, led_red, led_blue, beacon_mat, sea_y)
	_build_suramadu_pylon_1to1(PYLON_2_Z, concrete, dark_concrete, cable_mat, led_red, led_blue, beacon_mat, sea_y)
	_build_suramadu_toll_gate(SURAMADU_START_Z - 60.0, _get_bridge_height(SURAMADU_START_Z - 60.0), concrete, led_blue, lamp_glow)

	# Decorative arch is moved beyond the Madura bridgehead, not across the exit.
	var fin_z: float = SURAMADU_END_Z - 420.0
	_build_finish_gate(fin_z, 0.25, concrete, _make_pbr_mat(Color(0.16, 0.94, 0.48), 0.2, 0.0, Color(0.16, 0.94, 0.48), 5.0))



# Real-world bridgeheads: the Surabaya end is Tambak Wedi/Kenjeran;
# the Madura end is Sukolilo Barat/Labang, Bangkalan.
func _build_suramadu_endpoints() -> void:
	var land_mat := _make_pbr_mat(Color(0.30, 0.34, 0.24), 0.98)
	var road_mat := _create_asphalt_material()
	var curb_mat := _create_concrete_material(Color(0.62, 0.64, 0.66))
	# Bridge deck and access roads meet at Y=6m. Raise both bridgehead
	# platforms so the road does not end above the ground and drop into the sea.
	_build_bridgehead_land(Vector3(0.0, -1.0, SURAMADU_START_Z + 210.0), Vector3(760.0, 14.0, 420.0), land_mat)
	# Madura-side terrain must cover the complete 1.3km access road, not stop
	# 230m after the deck and leave the remaining road hanging over the sea.
	_build_bridgehead_land(Vector3(0.0, -1.0, SURAMADU_END_Z - 650.0), Vector3(1800.0, 14.0, 1300.0), land_mat)
	_build_bridgehead_access_road(SURAMADU_START_Z + 110.0, 220.0, road_mat, curb_mat)
	_build_bridgehead_access_road(SURAMADU_END_Z - 650.0, 1300.0, road_mat, curb_mat)
	_build_bridgehead_sign(Vector3(-24.0, 0.0, SURAMADU_START_Z + 150.0), "SURABAYA", "TAMBAK WEDI • KENJERAN", Color(0.12, 0.34, 0.58))
	_build_bridgehead_sign(Vector3(24.0, 0.0, SURAMADU_END_Z - 165.0), "MADURA", "BANGKALAN • LABANG", Color(0.12, 0.42, 0.28))


func _build_bridgehead_land(center: Vector3, size: Vector3, material: Material) -> void:
	var ground := _add_box_local(self, size, center, material)
	ground.name = "SuramaduBridgeheadLand"
	var body := StaticBody3D.new()
	body.name = "SuramaduBridgeheadLandCollision"
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)


func _build_bridgehead_access_road(center_z: float, length: float, asphalt: Material, concrete: Material) -> void:
	var road_y := _get_bridge_height(clampf(center_z, SURAMADU_END_Z, SURAMADU_START_Z))
	var road := _add_box_local(self, Vector3(SURAMADU_WIDTH, 0.35, length), Vector3(0.0, road_y - 0.12, center_z), asphalt)
	road.name = "SuramaduAccessRoad"
	var body := StaticBody3D.new()
	body.name = "SuramaduAccessRoadCollision"
	body.position = Vector3(0.0, road_y - 0.12, center_z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(SURAMADU_WIDTH, 1.0, length)
	col.shape = shape
	body.add_child(col)
	add_child(body)
	for side in [-1.0, 1.0]:
		_add_box_local(self, Vector3(0.65, 0.35, length), Vector3(side * 15.1, road_y - 0.08, center_z), concrete)


func _build_bridgehead_sign(pos: Vector3, heading: String, subheading: String, board_color: Color) -> void:
	var root := Node3D.new()
	root.name = "Bridgehead_" + heading.replace(" ", "")
	root.position = pos
	add_child(root)
	var post_mat := _make_pbr_mat(Color(0.52, 0.55, 0.58), 0.55, 0.65)
	var board_mat := _make_pbr_mat(board_color, 0.62)
	for side in [-1.0, 1.0]:
		_add_box_local(root, Vector3(0.55, 5.0, 0.55), Vector3(side * 5.8, 2.5, 0.0), post_mat)
	_add_box_local(root, Vector3(13.0, 3.2, 0.45), Vector3(0.0, 5.1, 0.0), board_mat)
	var label := Label3D.new()
	label.text = heading + "\n" + subheading
	label.position = Vector3(0.0, 5.1, 0.25)
	label.font_size = 64
	label.outline_size = 12
	label.modulate = Color.WHITE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.012
	root.add_child(label)


func _add_box_local(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _create_multimesh(node_name: String, mesh: Mesh, transforms: Array[Transform3D], mat: Material = null, cast_shadow: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF) -> MultiMeshInstance3D:
	if mesh == null or transforms.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = cast_shadow
	if mat != null:
		mmi.material_override = mat
	add_child(mmi)
	return mmi


func _build_cable_transform(a: Vector3, b: Vector3) -> Transform3D:
	var diff: Vector3 = b - a
	var length: float = maxf(diff.length(), 0.001)
	var y_axis: Vector3 = diff / length
	var ref: Vector3 = Vector3.UP if absf(y_axis.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var basis := Basis(x_axis, y_axis * length, z_axis)
	return Transform3D(basis, (a + b) * 0.5)


func _collect_median_double_lamp(seg_xform: Transform3D, pole_xforms: Array[Transform3D], arm_xforms: Array[Transform3D], bulb_xforms: Array[Transform3D], light_parent: Node3D, add_light: bool) -> void:
	pole_xforms.append(seg_xform * Transform3D(Basis.IDENTITY, Vector3(0.0, 5.2, 0.0)))
	for side in [-1.0, 1.0]:
		arm_xforms.append(seg_xform * Transform3D(Basis.IDENTITY, Vector3(side * 1.7, 9.8, 0.0)))
		bulb_xforms.append(seg_xform * Transform3D(Basis.IDENTITY, Vector3(side * 3.1, 9.68, 0.0)))

	if add_light:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = Vector3(0.0, 9.2, 0.0)
		l.light_color = Color(1.0, 0.84, 0.56)
		l.light_energy = 7.5
		l.omni_range = 44.0
		l.shadow_enabled = false
		l.shadow_bias = 0.08
		l.shadow_normal_bias = 1.2
		light_parent.add_child(l)


func _build_suramadu_pylon_1to1(pz: float, concrete: Material, dark_concrete: Material, cable_mat: Material, led_red: Material, led_blue: Material, beacon_mat: Material, sea_y: float) -> void:
	var pylon_root: Node3D = Node3D.new()
	pylon_root.name = "SuramaduPylon_" + str(int(absf(pz)))
	add_child(pylon_root)

	var total_h: float = 146.0
	var top_y: float = sea_y + total_h
	var base_half_x: float = 18.2
	var top_half_x: float = 14.8

	_add_box_local(pylon_root, Vector3(46.0, 6.0, 18.0), Vector3(0.0, sea_y + 1.5, pz), dark_concrete)

	var cable_xforms: Array[Transform3D] = []
	for side in [-1.0, 1.0]:
		var leg: MeshInstance3D = _add_box_local(pylon_root, Vector3(4.8, total_h, 7.6), Vector3(side * lerpf(base_half_x, top_half_x, 0.5), sea_y + total_h * 0.5, pz), concrete)
		leg.rotation_degrees.z = side * 1.4

		var led: MeshInstance3D = _add_box_local(pylon_root, Vector3(0.65, total_h - 14.0, 0.65), Vector3(side * (lerpf(base_half_x, top_half_x, 0.5) - 2.6), sea_y + total_h * 0.5 + 4.0, pz + 4.1), led_red)
		led.rotation_degrees.z = side * 1.4
		var led_back: MeshInstance3D = _add_box_local(pylon_root, Vector3(0.65, total_h - 14.0, 0.65), Vector3(side * (lerpf(base_half_x, top_half_x, 0.5) - 2.6), sea_y + total_h * 0.5 + 4.0, pz - 4.1), led_blue)
		led_back.rotation_degrees.z = side * 1.4

		var beacon: MeshInstance3D = MeshInstance3D.new()
		var bm: SphereMesh = SphereMesh.new()
		bm.radius = 1.6
		beacon.mesh = bm
		beacon.position = Vector3(side * top_half_x, top_y + 2.0, pz)
		beacon.material_override = beacon_mat
		pylon_root.add_child(beacon)

		var cable_count: int = 14
		for c in range(cable_count):
			var t: float = float(c + 1) / float(cable_count)
			var anchor_y: float = lerpf(MAIN_DECK_HEIGHT + 24.0, top_y - 6.0, t)
			var anchor_x: float = side * lerpf(base_half_x - 1.2, top_half_x, lerpf(0.45, 0.96, t))
			var deck_dist: float = lerpf(24.0, 206.0, t)
			for dir in [-1.0, 1.0]:
				var deck_z: float = pz + dir * deck_dist
				var anchor_deck: Vector3 = Vector3(side * 14.8, _get_bridge_height(deck_z) + 0.6, deck_z)
				var anchor_top: Vector3 = Vector3(anchor_x, anchor_y, pz)
				cable_xforms.append(_build_cable_transform(anchor_top, anchor_deck))

	var unit_cable := CylinderMesh.new()
	unit_cable.top_radius = 0.14
	unit_cable.bottom_radius = 0.14
	unit_cable.height = 1.0
	unit_cable.radial_segments = 6
	var cable_mmi := _create_multimesh("SuramaduCables_" + str(int(absf(pz))), unit_cable, cable_xforms, cable_mat)
	if cable_mmi != null:
		cable_mmi.reparent(pylon_root, false)

	for beam_h in [MAIN_DECK_HEIGHT - 4.0, MAIN_DECK_HEIGHT + 30.0, MAIN_DECK_HEIGHT + 64.0, top_y - 12.0]:
		var span_x: float = lerpf(base_half_x, top_half_x, clampf((beam_h - sea_y) / total_h, 0.0, 1.0)) * 2.0 + 3.0
		_add_box_local(pylon_root, Vector3(span_x, 4.8, 6.8), Vector3(0.0, beam_h, pz), concrete)
		_add_box_local(pylon_root, Vector3(span_x - 3.0, 0.55, 0.55), Vector3(0.0, beam_h + 2.6, pz + 3.6), led_blue)

	var p_light: OmniLight3D = OmniLight3D.new()
	p_light.position = Vector3(0.0, MAIN_DECK_HEIGHT + 28.0, pz)
	p_light.light_color = Color(1.0, 0.45, 0.35)
	p_light.light_energy = 12.0
	p_light.omni_range = 110.0
	p_light.shadow_enabled = false
	pylon_root.add_child(p_light)


func _build_suramadu_toll_gate(gz: float, gy: float, concrete: Material, led_blue: Material, lamp_glow: Material) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(0.0, gy, gz)
	add_child(root)

	_add_box_local(root, Vector3(38.0, 2.4, 14.0), Vector3(0.0, 9.2, 0.0), concrete)
	for oz in [-7.2, 7.2]:
		_add_box_local(root, Vector3(37.6, 0.85, 0.5), Vector3(0.0, 9.6, oz), led_blue)
	for px in [-15.0, -7.5, 0.0, 7.5, 15.0]:
		_add_box_local(root, Vector3(1.1, 8.8, 2.6), Vector3(px, 4.4, 0.0), concrete)
		_add_box_local(root, Vector3(2.2, 0.25, 2.8), Vector3(px, 8.6, 0.0), lamp_glow)

	var t_light: OmniLight3D = OmniLight3D.new()
	t_light.position = Vector3(0.0, 7.5, 0.0)
	t_light.light_color = Color(0.75, 0.90, 1.0)
	t_light.light_energy = 12.0
	t_light.omni_range = 42.0
	t_light.shadow_enabled = false
	root.add_child(t_light)


func _build_finish_gate(fz: float, fy: float, concrete: Material, glow_green: Material) -> void:
	var root: Node3D = Node3D.new()
	root.position = Vector3(0.0, fy, fz)
	add_child(root)

	for side in [-1.0, 1.0]:
		_add_box_local(root, Vector3(1.5, 10.5, 1.5), Vector3(side * 14.5, 5.25, 0.0), concrete)
	_add_box_local(root, Vector3(31.0, 1.8, 2.2), Vector3(0.0, 10.0, 0.0), concrete)
	_add_box_local(root, Vector3(29.0, 0.65, 2.4), Vector3(0.0, 9.1, 0.0), glow_green)


func _build_madura_shoreline_horizon() -> void:
	var island_mat: StandardMaterial3D = _make_pbr_mat(Color(0.10, 0.15, 0.11), 0.95)
	_add_box_local(self, Vector3(4200.0, 28.0, 900.0), Vector3(0.0, -10.0, SURAMADU_END_Z - 420.0), island_mat)
