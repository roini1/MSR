extends Node3D
## Madura Street Racing - Realistic Mobile Optimized World & Suramadu 1:1 Builder (Godot 4.3)
## Fix: Hapus tanda minus pada atan2(y1 - y0, actual_len) agar jembatan tidak terbalik 180°.

const SURAMADU_LENGTH: float = 5438.0
const SURAMADU_START_Z: float = 300.0
const SURAMADU_END_Z: float = -5138.0
const SURAMADU_WIDTH: float = 30.0
const PYLON_1_Z: float = -2202.0   # Jarak antar pylon = 434m (bentang utama asli)
const PYLON_2_Z: float = -2636.0
const MAIN_DECK_HEIGHT: float = 35.0

var is_sandbox: bool = false
var noise: FastNoiseLite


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
	_setup_ocean_water()

	if is_sandbox:
		_build_madura_island_terrain()
		_build_sandbox_road_network()
		_build_madura_landmarks()
		_build_madura_vegetation()
	else:
		_build_suramadu_bridge()
		_build_madura_shoreline_horizon()


func _detect_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


# ==============================================================================
# 1. REALISTIC MOBILE ENVIRONMENT (HDRI + ACES + GLOW + SOFT SHADOWS)
# ==============================================================================
func _setup_realistic_mobile_environment() -> void:
	var env: Environment = Environment.new()

	var sky: Sky = Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	if ResourceLoader.exists("res://assets/textures/rogland_clear_night_2k.hdr"):
		var pano: PanoramaSkyMaterial = PanoramaSkyMaterial.new()
		pano.panorama = load("res://assets/textures/rogland_clear_night_2k.hdr")
		pano.energy_multiplier = 1.45
		sky.sky_material = pano
	else:
		var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.03, 0.055, 0.13)
		sky_mat.sky_horizon_color = Color(0.14, 0.22, 0.38)
		sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.05)
		sky_mat.ground_horizon_color = Color(0.10, 0.16, 0.28)
		sky.sky_material = sky_mat

	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.ambient_light_energy = 1.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.28
	env.tonemap_white = 1.2
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.05
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.16

	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_strength = 1.0
	env.glow_bloom = 0.20
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 0.85

	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.16, 0.29)
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.25

	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "RealisticWorldEnvironment"
	we.environment = env
	add_child(we)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-36.0, 28.0, 0.0)
	moon.light_color = Color(0.76, 0.86, 1.0)
	moon.light_energy = 1.85
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 260.0
	moon.directional_shadow_split_1 = 0.08
	moon.directional_shadow_split_2 = 0.22
	moon.directional_shadow_split_3 = 0.50
	moon.directional_shadow_blend_splits = true
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.shadow_blur = 1.0
	add_child(moon)


# ==============================================================================
# 2. LAUT SELAT MADURA (OPTIMIZED 48x48 + OMBAK REALISTIS)
# ==============================================================================
func _setup_ocean_water() -> void:
	var ocean: MeshInstance3D = MeshInstance3D.new()
	ocean.name = "SelatMaduraOcean"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(9000.0, 9000.0)
	plane.subdivide_width = 48
	plane.subdivide_depth = 48
	ocean.mesh = plane
	ocean.position = Vector3(0.0, -3.5 if is_sandbox else -14.0, -2400.0)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.03, 0.11, 0.20)
	mat.metallic = 0.55
	mat.roughness = 0.14
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.7
	mat.clearcoat_roughness = 0.12
	ocean.material_override = mat
	add_child(ocean)


# ==============================================================================
# 3. MATERIAL ASPAL PBR 2K & BETON (RINGAN & ANTI HITAM)
# ==============================================================================
func _create_asphalt_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.84, 0.88)
	if ResourceLoader.exists("res://assets/textures/asphalt_02_diff_2k.jpg"):
		mat.albedo_texture = load("res://assets/textures/asphalt_02_diff_2k.jpg")
	if ResourceLoader.exists("res://assets/textures/asphalt_02_nor_gl_2k.jpg"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/textures/asphalt_02_nor_gl_2k.jpg")
		mat.normal_scale = 1.3
	if ResourceLoader.exists("res://assets/textures/asphalt_02_rough_2k.jpg"):
		mat.roughness_texture = load("res://assets/textures/asphalt_02_rough_2k.jpg")
	mat.roughness = 0.45
	mat.metallic = 0.20
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.45
	mat.clearcoat_roughness = 0.20
	mat.uv1_scale = Vector3(4.0, 5.0, 1.0)
	return mat


func _create_concrete_material(col: Color = Color(0.75, 0.77, 0.80)) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	if ResourceLoader.exists("res://assets/textures/t_concrete_wall_002_diffuse_2k.jpg"):
		mat.albedo_texture = load("res://assets/textures/t_concrete_wall_002_diffuse_2k.jpg")
	if ResourceLoader.exists("res://assets/textures/t_concrete_wall_002_nor_gl_2k.jpg"):
		mat.normal_enabled = true
		mat.normal_texture = load("res://assets/textures/t_concrete_wall_002_nor_gl_2k.jpg")
		mat.normal_scale = 1.0
	if ResourceLoader.exists("res://assets/textures/t_concrete_wall_002_rough_2k.jpg"):
		mat.roughness_texture = load("res://assets/textures/t_concrete_wall_002_rough_2k.jpg")
	mat.roughness = 0.85
	mat.uv1_scale = Vector3(2.0, 3.0, 1.0)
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
func _build_madura_island_terrain() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_w: int = 100
	var grid_l: int = 100
	var world_w: float = 1800.0
	var world_l: float = 1800.0
	var center_z: float = -320.0

	var heights: Array[float] = []
	heights.resize((grid_w + 1) * (grid_l + 1))

	for iz in range(grid_l + 1):
		for ix in range(grid_w + 1):
			var wx: float = -world_w * 0.5 + (float(ix) / float(grid_w)) * world_w
			var wz: float = center_z - world_l * 0.5 + (float(iz) / float(grid_l)) * world_l

			var on_road: bool = false
			for xr in [-280.0, 0.0, 280.0]:
				if absf(wx - xr) < 22.0 and wz <= 140.0 and wz >= -780.0:
					on_road = true
			for zr in [100.0, -180.0, -460.0, -740.0]:
				if absf(wz - zr) < 22.0 and absf(wx) < 320.0:
					on_road = true
			if absf(wx - 140.0) < 72.0 and absf(wz + 320.0) < 72.0:
				on_road = true

			var h: float = -0.15
			if not on_road:
				var dist_center: float = Vector2(wx, wz - center_z).length()
				var edge_fade: float = clampf(1.0 - smoothstep(620.0, 880.0, dist_center), 0.0, 1.0)
				var raw_n: float = noise.get_noise_2d(wx, wz)
				var road_zone: float = smoothstep(320.0, 560.0, maxf(absf(wx), absf(wz - center_z)))
				h = -0.12 + maxf(0.0, raw_n + 0.25) * 42.0 * road_zone * edge_fade
				if edge_fade < 0.35:
					h = lerpf(-5.5, h, edge_fade / 0.35)

			heights[iz * (grid_w + 1) + ix] = h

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

			var p00: Vector3 = Vector3(x0, h00, z0)
			var p10: Vector3 = Vector3(x1, h10, z0)
			var p01: Vector3 = Vector3(x0, h01, z1)
			var p11: Vector3 = Vector3(x1, h11, z1)

			st.set_color(_terrain_vertex_color(h00, x0, z0)); st.add_vertex(p00)
			st.set_color(_terrain_vertex_color(h10, x1, z0)); st.add_vertex(p10)
			st.set_color(_terrain_vertex_color(h11, x1, z1)); st.add_vertex(p11)

			st.set_color(_terrain_vertex_color(h00, x0, z0)); st.add_vertex(p00)
			st.set_color(_terrain_vertex_color(h11, x1, z1)); st.add_vertex(p11)
			st.set_color(_terrain_vertex_color(h01, x0, z1)); st.add_vertex(p01)

	st.generate_normals()
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "MaduraIslandTerrain"
	mi.mesh = st.commit()

	var t_mat: StandardMaterial3D = StandardMaterial3D.new()
	t_mat.vertex_color_use_as_albedo = true
	t_mat.roughness = 0.92
	t_mat.metallic = 0.02
	mi.material_override = t_mat
	add_child(mi)

	var sb: StaticBody3D = StaticBody3D.new()
	sb.name = "IslandGroundCollision"
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1600.0, 1.0, 1600.0)
	col.shape = box
	col.position = Vector3(0.0, -0.5, center_z)
	sb.add_child(col)
	add_child(sb)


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
	var asphalt: StandardMaterial3D = _create_asphalt_material()
	asphalt.uv1_scale = Vector3(4.0, 90.0, 1.0)
	var line_mat: StandardMaterial3D = _make_pbr_mat(Color(0.92, 0.90, 0.82), 0.55)
	var curb_mat: StandardMaterial3D = _make_pbr_mat(Color(0.46, 0.47, 0.49), 0.82)

	for xr in [-280.0, 0.0, 280.0]:
		_add_road_strip(Vector3(xr, 0.01, -320.0), Vector2(18.0, 900.0), asphalt, line_mat, curb_mat, true)
		var l_idx: int = 0
		for lz in range(80, -740, -64):
			_add_street_lamp(Vector3(xr - 10.2, 0.0, float(lz)), 0.0, l_idx % 2 == 0)
			_add_street_lamp(Vector3(xr + 10.2, 0.0, float(lz)), PI, false)
			l_idx += 1

	for zr in [100.0, -180.0, -460.0, -740.0]:
		_add_road_strip(Vector3(0.0, 0.015, zr), Vector2(580.0, 18.0), asphalt, line_mat, curb_mat, false)

	var plaza: MeshInstance3D = MeshInstance3D.new()
	var p_mesh: BoxMesh = BoxMesh.new()
	p_mesh.size = Vector3(114.0, 0.08, 114.0)
	plaza.mesh = p_mesh
	plaza.position = Vector3(140.0, 0.0, -320.0)
	plaza.material_override = asphalt
	add_child(plaza)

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

	var length: float = sz.y if along_z else sz.x
	var steps: int = int(length / 18.0)
	var dash_mesh: BoxMesh = BoxMesh.new()
	dash_mesh.size = Vector3(0.28, 0.08, 6.5) if along_z else Vector3(6.5, 0.08, 0.28)
	for i in range(steps):
		var offset: float = -length * 0.5 + float(i) * 18.0 + 9.0
		var dash: MeshInstance3D = MeshInstance3D.new()
		dash.mesh = dash_mesh
		dash.material_override = line_mat
		dash.position = center + (Vector3(0.0, 0.01, offset) if along_z else Vector3(offset, 0.01, 0.0))
		add_child(dash)

	var half_w: float = (sz.x if along_z else sz.y) * 0.5 + 0.65
	var curb_mesh: BoxMesh = BoxMesh.new()
	curb_mesh.size = Vector3(1.1, 0.28, length) if along_z else Vector3(length, 0.28, 1.1)
	for side in [-1.0, 1.0]:
		var curb: MeshInstance3D = MeshInstance3D.new()
		curb.mesh = curb_mesh
		curb.material_override = curb_mat
		curb.position = center + (Vector3(side * half_w, 0.12, 0.0) if along_z else Vector3(0.0, 0.12, side * half_w))
		add_child(curb)


func _add_street_lamp(pos: Vector3, yaw: float, use_shadow: bool) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var pole_mat: StandardMaterial3D = _make_pbr_mat(Color(0.20, 0.22, 0.25), 0.45, 0.85)
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.15
	pm.height = 8.4
	pole.mesh = pm
	pole.position = Vector3(0.0, 4.2, 0.0)
	pole.material_override = pole_mat
	root.add_child(pole)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(2.2, 0.12, 0.14)
	arm.mesh = am
	arm.position = Vector3(1.0, 8.2, 0.0)
	arm.material_override = pole_mat
	root.add_child(arm)

	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(0.65, 0.14, 0.34)
	bulb.mesh = bm
	bulb.position = Vector3(1.85, 8.05, 0.0)
	bulb.material_override = _make_pbr_mat(Color(1.0, 0.90, 0.72), 0.2, 0.0, Color(1.0, 0.82, 0.52), 5.0)
	root.add_child(bulb)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.position = Vector3(1.85, 7.85, 0.0)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.84, 0.58)
	spot.light_energy = 7.0
	spot.spot_range = 32.0
	spot.spot_angle = 58.0
	spot.shadow_enabled = use_shadow
	root.add_child(spot)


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
	]
	for i in range(house_positions.size()):
		var hp: Vector3 = house_positions[i]
		_build_madura_house(hp, 0.0 if hp.x < 0.0 else PI, i)

	_build_warung(Vector3(-18.0, 0.0, -35.0), 0.0)
	_build_warung(Vector3(18.0, 0.0, -195.0), PI)


func _build_madura_house(pos: Vector3, yaw: float, idx: int) -> void:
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
	root.position = pos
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
	root.position = pos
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

	for px in [-7.0, 7.0]:
		for pz in [-8.0, 8.0]:
			var pillar: MeshInstance3D = MeshInstance3D.new()
			var pm: BoxMesh = BoxMesh.new()
			pm.size = Vector3(0.9, 6.0, 0.9)
			pillar.mesh = pm
			pillar.position = Vector3(px, 3.0, pz)
			pillar.material_override = white_mat
			root.add_child(pillar)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = Vector3(0.0, 5.2, 0.0)
	light.light_color = Color(0.96, 0.98, 1.0)
	light.light_energy = 14.0
	light.omni_range = 38.0
	light.shadow_enabled = true
	root.add_child(light)


func _build_warung(pos: Vector3, yaw: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(6.2, 3.2, 5.0)
	body.mesh = bm
	body.position = Vector3(0.0, 1.6, 0.0)
