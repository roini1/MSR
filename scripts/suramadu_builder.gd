extends Node3D
## Madura Street Racing - Ultra Realistic World & Madura Island Builder (Godot 4.3)
## Mode: MAX VISUAL (SDFGI + SSR + SSAO + SSIL + Volumetric Fog + Shader Laut & Aspal Basah)
## Termasuk: Jembatan Suramadu 1:1 (5.438m, 30m lebar, tanjakan 35m, pylon 146m, jalur motor terpisah)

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
	is_sandbox = _detect_sandbox_mode()
	noise = FastNoiseLite.new()
	noise.seed = 42069
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.0028
	noise.fractal_octaves = 5

	_setup_ultra_environment()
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
# 1. ULTRA RENDERING, SKY, GI & POST-PROCESSING
# ==============================================================================
func _setup_ultra_environment() -> void:
	var env: Environment = Environment.new()

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.025, 0.065)
	sky_mat.sky_horizon_color = Color(0.08, 0.13, 0.24)
	sky_mat.ground_bottom_color = Color(0.015, 0.02, 0.03)
	sky_mat.ground_horizon_color = Color(0.06, 0.10, 0.18)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_512
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.55

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.tonemap_white = 6.0

	env.ssr_enabled = true
	env.ssr_max_steps = 128
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 1.8
	env.ssr_depth_tolerance = 0.22

	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6

	env.ssil_enabled = true
	env.ssil_radius = 4.5
	env.ssil_intensity = 1.25

	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.65
	env.sdfgi_cascades = 6
	env.sdfgi_min_cell_size = 0.45
	env.sdfgi_max_distance = 600.0
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT

	env.glow_enabled = true
	env.glow_normalized = true
	env.glow_intensity = 0.68
	env.glow_strength = 0.92
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 0.85

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0042
	env.volumetric_fog_albedo = Color(0.18, 0.24, 0.36)
	env.volumetric_fog_emission = Color(0.02, 0.03, 0.06)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 260.0

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.14

	var we: WorldEnvironment = WorldEnvironment.new()
	we.name = "UltraWorldEnvironment"
	we.environment = env
	add_child(we)

    var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.rotation_degrees = Vector3(-38.0, 28.0, 0.0)
	moon.light_color = Color(0.75, 0.85, 1.0)
	moon.light_energy = 1.85
	moon.shadow_enabled = true
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	moon.directional_shadow_max_distance = 750.0
	moon.directional_shadow_split_1 = 0.08
	moon.directional_shadow_split_2 = 0.22
	moon.directional_shadow_split_3 = 0.50
	moon.directional_shadow_blend_splits = true
	moon.shadow_bias = 0.04
	moon.shadow_normal_bias = 1.2
	moon.shadow_blur = 1.0
	add_child(moon)

# ==============================================================================
# 2. SHADER LAUT SELAT MADURA (OMBAK + FRESNEL + REFLEKSI)
# ==============================================================================
func _setup_ocean_water() -> void:
	var ocean: MeshInstance3D = MeshInstance3D.new()
	ocean.name = "SelatMaduraOcean"
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(9000.0, 9000.0)
	plane.subdivide_width = 180
	plane.subdivide_depth = 180
	ocean.mesh = plane
	ocean.position = Vector3(0.0, -3.5 if is_sandbox else -14.0, -2400.0)

	var shader: Shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 deep_color : source_color = vec3(0.012, 0.04, 0.08);
uniform vec3 shallow_color : source_color = vec3(0.03, 0.14, 0.20);
uniform float wave_speed = 1.1;
uniform float wave_height = 0.42;

varying float v_wave;

void vertex() {
	float t = TIME * wave_speed;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float w1 = sin(wp.x * 0.085 + t * 1.15) * cos(wp.z * 0.065 + t * 0.85);
	float w2 = sin((wp.x * 0.19 - wp.z * 0.14) + t * 1.75) * 0.45;
	float w3 = cos((wp.x * 0.31 + wp.z * 0.27) - t * 2.1) * 0.22;
	float h = (w1 + w2 + w3) * wave_height;
	VERTEX.y += h;
	v_wave = h;
	float dx = cos(wp.x * 0.085 + t * 1.15) * 0.085 + cos((wp.x * 0.19 - wp.z * 0.14) + t * 1.75) * 0.085;
	float dz = -sin(wp.z * 0.065 + t * 0.85) * 0.065 - cos((wp.x * 0.19 - wp.z * 0.14) + t * 1.75) * 0.063;
	NORMAL = normalize(vec3(-dx * wave_height, 1.0, -dz * wave_height));
}

void fragment() {
	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	float foam = smoothstep(wave_height * 0.82, wave_height * 1.25, v_wave);
	vec3 col = mix(deep_color, shallow_color, fresnel * 0.75 + 0.15);
	col = mix(col, vec3(0.75, 0.85, 0.95), foam * 0.28);
	ALBEDO = col;
	METALLIC = 0.28;
	ROUGHNESS = mix(0.06, 0.28, foam);
	SPECULAR = 0.85;
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	ocean.material_override = mat
	add_child(ocean)


# ==============================================================================
# 3. MATERIAL ASPAL BASAH & BETON PBR
# ==============================================================================
func _create_wet_asphalt_material() -> ShaderMaterial:
	var shader: Shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
	           mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p *= 2.04;
		a *= 0.5;
	}
	return v;
}

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float puddle_noise = fbm(world_pos.xz * 0.085);
	float puddle = smoothstep(0.52, 0.68, puddle_noise);

	float grain = fbm(world_pos.xz * 6.5);
	float micro = vnoise(world_pos.xz * 24.0);

	float ripple_t = TIME * 4.5;
	vec2 cell = floor(world_pos.xz * 1.4);
	vec2 local = fract(world_pos.xz * 1.4) - 0.5;
	float phase = fract(hash(cell) + ripple_t * 0.18);
	float ring = smoothstep(0.03, 0.0, abs(length(local) - phase * 0.42)) * (1.0 - phase);

	float wear = exp(-pow(abs(fract(world_pos.x * 0.16) - 0.5) * 4.0, 2.0)) * 0.25;

	vec3 dry_col = vec3(0.11, 0.115, 0.125) * (0.82 + grain * 0.30 + micro * 0.12);
	vec3 wet_col = vec3(0.035, 0.04, 0.05);

	ALBEDO = mix(dry_col, wet_col, puddle + wear * 0.5);
	ROUGHNESS = mix(0.72 - wear * 0.22, 0.035, puddle);
	METALLIC = mix(0.04, 0.38, puddle);
	SPECULAR = mix(0.45, 0.98, puddle);

	float bump = (grain - 0.5) * (1.0 - puddle) * 0.18 + ring * puddle * 0.35;
	NORMAL_MAP = normalize(vec3(
		dFdx(bump) * 2.5 + 0.5,
		dFdy(bump) * 2.5 + 0.5,
		1.0
	));
	NORMAL_MAP_DEPTH = 0.85;
}
"""
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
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
# 4. TERRAIN PULAU MADURA
# ==============================================================================
func _build_madura_island_terrain() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid_w: int = 160
	var grid_l: int = 160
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

			var c00: Color = _terrain_vertex_color(h00, x0, z0)
			var c10: Color = _terrain_vertex_color(h10, x1, z0)
			var c01: Color = _terrain_vertex_color(h01, x0, z1)
			var c11: Color = _terrain_vertex_color(h11, x1, z1)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c10); st.add_vertex(p10)
			st.set_color(c11); st.add_vertex(p11)

			st.set_color(c00); st.add_vertex(p00)
			st.set_color(c11); st.add_vertex(p11)
			st.set_color(c01); st.add_vertex(p01)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()

	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "MaduraIslandTerrain"
	mi.mesh = terrain_mesh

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
# 5. JARINGAN JALAN ASPAL BASAH + LAMPU JALAN SPOTLIGHT ASLI
# ==============================================================================
func _build_sandbox_road_network() -> void:
	var asphalt: ShaderMaterial = _create_wet_asphalt_material()
	var line_mat: StandardMaterial3D = _make_pbr_mat(Color(0.92, 0.90, 0.82), 0.55)
	var curb_mat: StandardMaterial3D = _make_pbr_mat(Color(0.46, 0.47, 0.49), 0.82)

	for xr in [-280.0, 0.0, 280.0]:
		_add_road_strip(Vector3(xr, 0.01, -320.0), Vector2(18.0, 900.0), asphalt, line_mat, curb_mat, true)
		for lz in range(80, -740, -64):
			_add_street_lamp(Vector3(xr - 10.2, 0.0, float(lz)), 0.0)
			_add_street_lamp(Vector3(xr + 10.2, 0.0, float(lz)), PI)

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


func _add_street_lamp(pos: Vector3, yaw: float) -> void:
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
	bulb.material_override = _make_pbr_mat(Color(1.0, 0.90, 0.72), 0.2, 0.0, Color(1.0, 0.82, 0.52), 6.5)
	root.add_child(bulb)

	var spot: SpotLight3D = SpotLight3D.new()
	spot.position = Vector3(1.85, 7.85, 0.0)
	spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	spot.light_color = Color(1.0, 0.84, 0.58)
	spot.light_energy = 7.5
	spot.spot_range = 32.0
	spot.spot_angle = 58.0
	spot.shadow_enabled = true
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
	head.material_override = _make_pbr_mat(Color(0.95, 0.97, 1.0), 0.2, 0.0, Color(0.88, 0.94, 1.0), 8.0)
	add_child(head)

	var light: OmniLight3D = OmniLight3D.new()
	light.position = pos + Vector3(0.0, 17.5, 0.0)
	light.light_color = Color(0.92, 0.95, 1.0)
	light.light_energy = 14.0
	light.omni_range = 65.0
	light.shadow_enabled = true
	add_child(light)


# ==============================================================================
# 6. LANDMARK KHAS PULAU MADURA (MASJID, SPBU, RUMAH, WARUNG)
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
	light.light_energy = 16.0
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
	body.material_override = _make_pbr_mat(Color(0.26, 0.20, 0.16), 0.85)
	root.add_child(body)

	var banner: MeshInstance3D = MeshInstance3D.new()
	var bnm: BoxMesh = BoxMesh.new()
	bnm.size = Vector3(0.2, 1.0, 5.4)
	banner.mesh = bnm
	banner.position = Vector3(3.15, 2.8, 0.0)
	banner.material_override = _make_pbr_mat(Color(1.0, 0.58, 0.12), 0.3, 0.0, Color(1.0, 0.54, 0.10), 4.2)
	root.add_child(banner)

	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.position = Vector3(3.8, 2.5, 0.0)
	lamp.light_color = Color(1.0, 0.72, 0.36)
	lamp.light_energy = 5.5
	lamp.omni_range = 18.0
	root.add_child(lamp)


# ==============================================================================
# 7. VEGETASI POHON KELAPA & TROPIS MADURA
# ==============================================================================
func _build_madura_vegetation() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(140):
		var tx: float = rng.randf_range(-520.0, 520.0)
		var tz: float = rng.randf_range(-880.0, 180.0)
		if absf(tx) < 18.0 or absf(tx - 280.0) < 18.0 or absf(tx + 280.0) < 18.0:
			continue
		if absf(tz - 100.0) < 18.0 or absf(tz + 180.0) < 18.0 or absf(tz + 460.0) < 18.0 or absf(tz + 740.0) < 18.0:
			continue
		if absf(tx - 140.0) < 66.0 and absf(tz + 320.0) < 66.0:
			continue
		_build_coconut_tree(Vector3(tx, 0.0, tz), rng.randf_range(0.85, 1.35))


func _build_coconut_tree(pos: Vector3, s: float) -> void:
	var root: Node3D = Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * s
	add_child(root)

	var trunk_mat: StandardMaterial3D = _make_pbr_mat(Color(0.32, 0.24, 0.16), 0.92)
	var leaf_mat: StandardMaterial3D = _make_pbr_mat(Color(0.11, 0.28, 0.10), 0.78)

	var trunk: MeshInstance3D = MeshInstance3D.new()
	var tm: CylinderMesh = CylinderMesh.new()
	tm.top_radius = 0.16
	tm.bottom_radius = 0.34
	tm.height = 10.5
	trunk.mesh = tm
	trunk.position = Vector3(0.0, 5.25, 0.0)
	trunk.rotation_degrees = Vector3(4.0, 0.0, 3.0)
	trunk.material_override = trunk_mat
	root.add_child(trunk)

	for i in range(7):
		var frond: MeshInstance3D = MeshInstance3D.new()
		var fm: BoxMesh = BoxMesh.new()
		fm.size = Vector3(0.55, 0.12, 4.4)
		frond.mesh = fm
		var angle: float = (TAU / 7.0) * float(i)
		frond.position = Vector3(sin(angle) * 1.9, 9.8, cos(angle) * 1.9)
		frond.rotation = Vector3(0.35, angle, 0.0)
		frond.material_override = leaf_mat
		root.add_child(frond)


# ==============================================================================
# 8. MODE JEMBATAN SURAMADU 1:1 (5.438m, 30m LEBAR, PYLON 146m, JALUR MOTOR)
# ==============================================================================
func _get_bridge_height(z: float) -> float:
	# Kurva tanjakan halus: 6m di tepi laut -> 35m di bentang tengah
	var center_z: float = (PYLON_1_Z + PYLON_2_Z) * 0.5
	var dist_from_center: float = absf(z - center_z)
	if dist_from_center <= 260.0:
		return MAIN_DECK_HEIGHT
	var t: float = clampf((dist_from_center - 260.0) / 1450.0, 0.0, 1.0)
	var smooth: float = t * t * (3.0 - 2.0 * t)
	return lerpf(MAIN_DECK_HEIGHT, 6.0, smooth)


func _build_suramadu_bridge() -> void:
	var asphalt: ShaderMaterial = _create_wet_asphalt_material()
	var concrete: StandardMaterial3D = _make_pbr_mat(Color(0.60, 0.61, 0.63), 0.80)
	var dark_concrete: StandardMaterial3D = _make_pbr_mat(Color(0.40, 0.42, 0.45), 0.86)
	var steel_rail: StandardMaterial3D = _make_pbr_mat(Color(0.72, 0.75, 0.78), 0.35, 0.85)
	var cable_mat: StandardMaterial3D = _make_pbr_mat(Color(0.86, 0.89, 0.94), 0.28, 0.80)
	var white_mat: StandardMaterial3D = _make_pbr_mat(Color(0.95, 0.96, 0.98), 0.45)
	var yellow_mat: StandardMaterial3D = _make_pbr_mat(Color(0.98, 0.78, 0.14), 0.40, 0.0, Color(0.98, 0.78, 0.14), 0.25)
	var red_mat: StandardMaterial3D = _make_pbr_mat(Color(0.88, 0.14, 0.14), 0.45)
	var lamp_glow: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.88, 0.60), 0.2, 0.0, Color(1.0, 0.80, 0.45), 6.5)
	var beacon_mat: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.08, 0.08), 0.2, 0.0, Color(1.0, 0.08, 0.06), 10.0)
	var led_blue: StandardMaterial3D = _make_pbr_mat(Color(0.18, 0.65, 1.0), 0.2, 0.0, Color(0.18, 0.65, 1.0), 5.0)
	var led_red: StandardMaterial3D = _make_pbr_mat(Color(1.0, 0.18, 0.16), 0.2, 0.0, Color(1.0, 0.18, 0.16), 5.0)

	# 1. Bangun dek jembatan per segmen 40m mengikuti kontur tanjakan asli
	var seg_len: float = 40.0
	var z: float = SURAMADU_START_Z
	var seg_idx: int = 0
	var sea_y: float = -14.0

	var seg_col_body: StaticBody3D = StaticBody3D.new()
	seg_col_body.name = "SuramaduDeckCollision"
	add_child(seg_col_body)

	while z > SURAMADU_END_Z:
		var z_next: float = maxf(z - seg_len, SURAMADU_END_Z)
		var actual_len: float = z - z_next
		var z_mid: float = (z + z_next) * 0.5
		var y0: float = _get_bridge_height(z)
		var y1: float = _get_bridge_height(z_next)
		var y_mid: float = (y0 + y1) * 0.5
		var slope_rad: float = atan2(y1 - y0, -actual_len)

		var seg_root: Node3D = Node3D.new()
		seg_root.position = Vector3(0.0, y_mid, z_mid)
		seg_root.rotation.x = slope_rad
		add_child(seg_root)

		# Dek aspal + girder beton bawah
		_add_box_local(seg_root, Vector3(SURAMADU_WIDTH, 0.4, actual_len + 0.15), Vector3(0.0, -0.2, 0.0), asphalt)
		_add_box_local(seg_root, Vector3(SURAMADU_WIDTH + 0.8, 2.2, actual_len + 0.15), Vector3(0.0, -1.5, 0.0), dark_concrete)

		# Collision segmen mengikuti kemiringan tanjakan
		var col: CollisionShape3D = CollisionShape3D.new()
		var box_shape: BoxShape3D = BoxShape3D.new()
		box_shape.size = Vector3(SURAMADU_WIDTH, 1.0, actual_len + 0.4)
		col.shape = box_shape
		col.position = Vector3(0.0, y_mid - 0.5, z_mid)
		col.rotation.x = slope_rad
		seg_col_body.add_child(col)

		# Median beton tengah
		_add_box_local(seg_root, Vector3(0.85, 0.95, actual_len), Vector3(0.0, 0.47, 0.0), concrete)

		# Pembatas antara jalur mobil (tengah) dan jalur khusus motor (sisi luar)
		for side in [-1.0, 1.0]:
			_add_box_local(seg_root, Vector3(0.45, 0.85, actual_len), Vector3(side * 10.6, 0.42, 0.0), concrete)
			_add_box_local(seg_root, Vector3(0.22, 0.06, actual_len), Vector3(side * 1.15, 0.03, 0.0), yellow_mat)
			_add_box_local(seg_root, Vector3(0.22, 0.06, actual_len), Vector3(side * 9.95, 0.03, 0.0), yellow_mat)
			_add_box_local(seg_root, Vector3(0.55, 0.75, actual_len), Vector3(side * 14.75, 0.37, 0.0), concrete)
			_add_box_local(seg_root, Vector3(0.18, 0.55, actual_len), Vector3(side * 14.75, 1.02, 0.0), steel_rail)

		# Marka garis putus-putus jalur mobil (2 lajur kiri, 2 lajur kanan)
		if seg_idx % 2 == 0:
			for lane_x in [-5.55, 5.55]:
				_add_box_local(seg_root, Vector3(0.22, 0.06, 9.0), Vector3(lane_x, 0.03, 0.0), white_mat)

		# Strip merah-putih khas tepi jembatan
		var curb_col_mat: StandardMaterial3D = red_mat if (seg_idx % 2 == 0) else white_mat
		for side in [-1.0, 1.0]:
			_add_box_local(seg_root, Vector3(0.18, 0.24, actual_len * 0.48), Vector3(side * 14.42, 0.18, 0.0), curb_col_mat)

		# Lampu jalan DUA LENGAN di tengah median (khas Suramadu asli) setiap 40m
		_add_median_double_lamp(seg_root, steel_rail, lamp_glow, seg_idx % 3 == 0)

		# Tiang pancang beton (pier) ke dalam laut setiap 80m
		if seg_idx % 2 == 0 and absf(z_mid - PYLON_1_Z) > 55.0 and absf(z_mid - PYLON_2_Z) > 55.0:
			var pier_h: float = (y_mid - 2.2) - sea_y
			if pier_h > 1.0:
				for side in [-1.0, 1.0]:
					_add_box_local(self, Vector3(2.8, pier_h, 3.6), Vector3(side * 9.5, sea_y + pier_h * 0.5, z_mid), dark_concrete)

		z = z_next
		seg_idx += 1

	# 2. Dua Menara Pylon Utama Suramadu (146m tinggi dari laut, 4 palang melintang)
	_build_suramadu_pylon_1to1(PYLON_1_Z, concrete, dark_concrete, cable_mat, led_red, led_blue, beacon_mat, sea_y)
	_build_suramadu_pylon_1to1(PYLON_2_Z, concrete, dark_concrete, cable_mat, led_red, led_blue, beacon_mat, sea_y)

	# 3. Gerbang Tol Suramadu (sisi Surabaya)
	_build_suramadu_toll_gate(SURAMADU_START_Z - 60.0, _get_bridge_height(SURAMADU_START_Z - 60.0), concrete, led_blue, lamp_glow)

	# 4. Garis Finish di sisi Madura
	var fin_z: float = SURAMADU_END_Z + 90.0
	_build_finish_gate(fin_z, _get_bridge_height(fin_z), concrete, _make_pbr_mat(Color(0.16, 0.94, 0.48), 0.2, 0.0, Color(0.16, 0.94, 0.48), 5.0))


func _add_box_local(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_median_double_lamp(parent: Node3D, pole_mat: Material, glow_mat: Material, add_light: bool) -> void:
	_add_box_local(parent, Vector3(0.24, 9.5, 0.24), Vector3(0.0, 5.2, 0.0), pole_mat)
	for side in [-1.0, 1.0]:
		_add_box_local(parent, Vector3(3.4, 0.16, 0.18), Vector3(side * 1.7, 9.8, 0.0), pole_mat)
		_add_box_local(parent, Vector3(0.95, 0.16, 0.42), Vector3(side * 3.1, 9.68, 0.0), glow_mat)

	if add_light:
		var l: OmniLight3D = OmniLight3D.new()
		l.position = Vector3(0.0, 9.2, 0.0)
		l.light_color = Color(1.0, 0.84, 0.56)
		l.light_energy = 9.0
		l.omni_range = 46.0
		l.shadow_enabled = false
		parent.add_child(l)


func _build_suramadu_pylon_1to1(pz: float, concrete: Material, dark_concrete: Material, cable_mat: Material, led_red: Material, led_blue: Material, beacon_mat: Material, sea_y: float) -> void:
	var pylon_root: Node3D = Node3D.new()
	pylon_root.name = "SuramaduPylon_" + str(int(absf(pz)))
	add_child(pylon_root)

	var total_h: float = 146.0
	var top_y: float = sea_y + total_h
	var base_half_x: float = 18.2
	var top_half_x: float = 14.8

	_add_box_local(pylon_root, Vector3(46.0, 6.0, 18.0), Vector3(0.0, sea_y + 1.5, pz), dark_concrete)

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
				var diff: Vector3 = anchor_deck - anchor_top

				var cable: MeshInstance3D = MeshInstance3D.new()
				var cm: CylinderMesh = CylinderMesh.new()
				cm.top_radius = 0.14
				cm.bottom_radius = 0.14
				cm.height = diff.length()
				cm.radial_segments = 6
				cable.mesh = cm
				cable.position = (anchor_deck + anchor_top) * 0.5
				cable.look_at_from_position(cable.position, anchor_deck, Vector3.UP)
				cable.rotate_object_local(Vector3.RIGHT, PI * 0.5)
				cable.material_override = cable_mat
				pylon_root.add_child(cable)

	for beam_h in [MAIN_DECK_HEIGHT - 4.0, MAIN_DECK_HEIGHT + 30.0, MAIN_DECK_HEIGHT + 64.0, top_y - 12.0]:
		var span_x: float = lerpf(base_half_x, top_half_x, clampf((beam_h - sea_y) / total_h, 0.0, 1.0)) * 2.0 + 3.0
		_add_box_local(pylon_root, Vector3(span_x, 4.8, 6.8), Vector3(0.0, beam_h, pz), concrete)
		_add_box_local(pylon_root, Vector3(span_x - 3.0, 0.55, 0.55), Vector3(0.0, beam_h + 2.6, pz + 3.6), led_blue)

	var p_light: OmniLight3D = OmniLight3D.new()
	p_light.position = Vector3(0.0, MAIN_DECK_HEIGHT + 28.0, pz)
	p_light.light_color = Color(1.0, 0.45, 0.35)
	p_light.light_energy = 14.0
	p_light.omni_range = 120.0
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
