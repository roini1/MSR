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

# Dimensi trek Jembatan Suramadu (mulai z = +120 sampai z = -2480)
const TRACK_START_Z: float = 120.0
const TRACK_LENGTH: float = 2600.0
const TRACK_WIDTH: float = 20.0
const FINISH_Z: float = -2300.0
const SEA_LEVEL_Y: float = -22.0

# Posisi 2 menara utama Suramadu (membentang di tengah selat)
const PYLON_Z_LIST: Array[float] = [-460.0, -1040.0]

var asphalt_mat: StandardMaterial3D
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
	env.ambient_light_energy = 1.05
	env.ambient_light_color = Color(0.45, 0.56, 0.78)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.16
	env.fog_enabled = true
	env.fog_light_color = Color(0.03, 0.06, 0.13)
	env.fog_density = 0.00055

	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-40.0, -32.0, 0.0)
	moon.light_color = Color(0.66, 0.76, 1.0)
	moon.light_energy = 0.9
	moon.shadow_enabled = false
	add_child(moon)

func _setup_materials() -> void:
	# Aspal PBR sedikit basah + world triplanar agar tidak melar
	asphalt_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(ASPHALT_DIFF):
		asphalt_mat.albedo_texture = load(ASPHALT_DIFF) as Texture2D
		asphalt_mat.albedo_color = Color(0.76, 0.78, 0.82)
	else:
		asphalt_mat.albedo_color = Color(0.11, 0.12, 0.14)
	if ResourceLoader.exists(ASPHALT_NOR):
		asphalt_mat.normal_enabled = true
		asphalt_mat.normal_texture = load(ASPHALT_NOR) as Texture2D
		asphalt_mat.normal_scale = 1.1
	if ResourceLoader.exists(ASPHALT_ROUGH):
		asphalt_mat.roughness_texture = load(ASPHALT_ROUGH) as Texture2D
	asphalt_mat.roughness = 0.44
	asphalt_mat.metallic = 0.08
	asphalt_mat.metallic_specular = 0.65
	asphalt_mat.uv1_triplanar = true
	asphalt_mat.uv1_world_triplanar = true
	asphalt_mat.uv1_scale = Vector3(0.18, 0.18, 0.18)

	# Beton PBR triplanar (bebas garis melar di pembatas & pylon)
	concrete_mat = StandardMaterial3D.new()
	if ResourceLoader.exists(CONCRETE_DIFF):
		concrete_mat.albedo_texture = load(CONCRETE_DIFF) as Texture2D
		concrete_mat.albedo_color = Color(0.62, 0.64, 0.68)
	else:
		concrete_mat.albedo_color = Color(0.38, 0.40, 0.43)
	if ResourceLoader.exists(CONCRETE_NOR):
		concrete_mat.normal_enabled = true
		concrete_mat.normal_texture = load(CONCRETE_NOR) as Texture2D
		concrete_mat.normal_scale = 0.9
	if ResourceLoader.exists(CONCRETE_ROUGH):
		concrete_mat.roughness_texture = load(CONCRETE_ROUGH) as Texture2D
	concrete_mat.roughness = 0.82
	concrete_mat.uv1_triplanar = true
	concrete_mat.uv1_world_triplanar = true
	concrete_mat.uv1_scale = Vector3(0.28, 0.28, 0.28)

	# Beton putih-abu terang khas menara pylon Suramadu
	pylon_mat = concrete_mat.duplicate() as StandardMaterial3D
	pylon_mat.albedo_color = Color(0.86, 0.87, 0.90)
	pylon_mat.roughness = 0.72
	pylon_mat.uv1_scale = Vector3(0.12, 0.12, 0.12)

	steel_mat = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.28, 0.30, 0.34)
	steel_mat.metallic = 0.75
	steel_mat.roughness = 0.38

	# Kabel baja merah khas Jembatan Suramadu
	cable_mat = StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.88, 0.14, 0.10)
	cable_mat.metallic = 0.25
	cable_mat.roughness = 0.35
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.75, 0.09, 0.05)
	cable_mat.emission_energy_multiplier = 0.65

	line_mat = StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.92, 0.92, 0.94)
	line_mat.roughness = 0.50

	yellow_line_mat = StandardMaterial3D.new()
	yellow_line_mat.albedo_color = Color(0.95, 0.78, 0.18)
	yellow_line_mat.roughness = 0.50

	lamp_pole_mat = StandardMaterial3D.new()
	lamp_pole_mat.albedo_color = Color(0.18, 0.20, 0.24)
	lamp_pole_mat.metallic = 0.65
	lamp_pole_mat.roughness = 0.38

	lamp_bulb_mat = StandardMaterial3D.new()
	lamp_bulb_mat.albedo_color = Color(1.0, 0.90, 0.68)
	lamp_bulb_mat.emission_enabled = true
	lamp_bulb_mat.emission = Color(1.0, 0.84, 0.54)
	lamp_bulb_mat.emission_energy_multiplier = 3.2

	beacon_red_mat = StandardMaterial3D.new()
	beacon_red_mat.albedo_color = Color(1.0, 0.15, 0.12)
	beacon_red_mat.emission_enabled = true
	beacon_red_mat.emission = Color(1.0, 0.10, 0.08)
	beacon_red_mat.emission_energy_multiplier = 5.5

	pylon_glow_mat = StandardMaterial3D.new()
	pylon_glow_mat.albedo_color = Color(0.82, 0.90, 1.0)
	pylon_glow_mat.emission_enabled = true
	pylon_glow_mat.emission = Color(0.70, 0.84, 1.0)
	pylon_glow_mat.emission_energy_multiplier = 2.4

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
	var x_mag: float = 12.8 - (y_val - 36.0) * tan(deg_to_rad(1.5))
	return side * x_mag

func _spawn_suramadu_pylon(pylon_z: float) -> void:
	var leg_h: float = 118.0 # y = -22 s/d y = +96
	var leg_mid_y: float = 37.0

	for side in [-1.0, 1.0]:
		# Kaki menara beton sedikit miring ke dalam khas Suramadu
		var leg_x: float = _get_pylon_leg_x(leg_mid_y, side)
		_make_box(Vector3(2.9, leg_h, 4.4), Vector3(leg_x, leg_mid_y, pylon_z), pylon_mat, false, Vector3(0.0, 0.0, side * 1.5))

		# Strip lampu sorot arsitektur di sisi dalam menara
		var strip_x: float = _get_pylon_leg_x(64.0, side) - side * 1.48
		_make_box(Vector3(0.18, 42.0, 0.55), Vector3(strip_x, 64.0, pylon_z), pylon_glow_mat, false, Vector3(0.0, 0.0, side * 1.5))

		# Pondasi pile cap besar di permukaan laut
		var base_x: float = _get_pylon_leg_x(SEA_LEVEL_Y, side)
		_make_box(Vector3(7.6, 5.0, 11.0), Vector3(base_x, SEA_LEVEL_Y + 1.0, pylon_z), concrete_mat, false)

		# Lampu beacon merah penerbangan di puncak menara
		var tip_x: float = _get_pylon_leg_x(96.0, side)
		var beacon: MeshInstance3D = MeshInstance3D.new()
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 0.65
		sph.height = 1.3
		beacon.mesh = sph
		beacon.material_override = beacon_red_mat
		beacon.position = Vector3(tip_x, 96.8, pylon_z)
		add_child(beacon)

	# Balok penghubung (portal beam): bawah dek, tengah, dan atas
	_make_box(Vector3(31.0, 3.6, 5.2), Vector3(0.0, -3.2, pylon_z), concrete_mat, false)
	_make_box(Vector3(26.6, 4.2, 3.8), Vector3(0.0, 44.0, pylon_z), pylon_mat, false)
	_make_box(Vector3(24.0, 4.6, 3.8), Vector3(0.0, 88.0, pylon_z), pylon_mat, false)

	# Lampu sorot uplight di atas balok tengah
	_make_box(Vector3(20.0, 0.25, 0.9), Vector3(0.0, 46.2, pylon_z), pylon_glow_mat, false)

	# Kabel baja merah membentang ke depan & belakang jembatan (semi-harp)
	var cable_count: int = 11
	for side in [-1.0, 1.0]:
		for dir_z in [-1.0, 1.0]:
			for i in range(cable_count):
				var t: float = float(i) / float(cable_count - 1)
				var y_anchor: float = lerpf(48.0, 86.0, t)
				var z_offset: float = lerpf(42.0, 218.0, t)

				var p_pylon: Vector3 = Vector3(
					_get_pylon_leg_x(y_anchor, side) - side * 0.85,
					y_anchor,
					pylon_z + dir_z * 1.65
				)
				var p_deck: Vector3 = Vector3(
					side * (TRACK_WIDTH * 0.5 + 0.72),
					1.05,
					pylon_z + dir_z * z_offset
				)
				_spawn_cable(p_pylon, p_deck, 0.13, cable_mat)

				# Blok angkur beton kecil tempat kabel menancap di pinggir dek
				_make_box(Vector3(0.85, 0.75, 1.5), Vector3(p_deck.x, 0.75, p_deck.z), concrete_mat, false)

func _spawn_street_lamp(pos: Vector3, facing_dir: float, add_light: bool) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.13
	cyl.height = 7.6
	cyl.radial_segments = 8
	pole.mesh = cyl
	pole.material_override = lamp_pole_mat
	pole.position = pos + Vector3(0.0, 3.8, 0.0)
	add_child(pole)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var arm_box: BoxMesh = BoxMesh.new()
	arm_box.size = Vector3(2.2, 0.11, 0.11)
	arm.mesh = arm_box
	arm.material_override = lamp_pole_mat
	arm.position = pos + Vector3(facing_dir * 1.0, 7.65, 0.0)
	arm.rotation_degrees = Vector3(0.0, 0.0, -facing_dir * 10.0)
	add_child(arm)

	var bulb: MeshInstance3D = MeshInstance3D.new()
	var b_box: BoxMesh = BoxMesh.new()
	b_box.size = Vector3(0.65, 0.14, 0.28)
	bulb.mesh = b_box
	bulb.material_override = lamp_bulb_mat
	bulb.position = pos + Vector3(facing_dir * 1.95, 7.75, 0.0)
	add_child(bulb)

	if add_light:
		var light: OmniLight3D = OmniLight3D.new()
		light.position = pos + Vector3(facing_dir * 1.95, 7.1, 0.0)
		light.light_color = Color(1.0, 0.86, 0.60)
		light.light_energy = 2.8
		light.omni_range = 36.0
		light.shadow_enabled = false
		add_child(light)

func _build_bridge_multimesh_details(z_start: float, z_end: float, road_width: float) -> void:
	# 1. Marka putus-putus 4 lajur (1 draw call via MultiMesh)
	var line_positions: Array[Vector3] = []
	var lane_xs: Array[float] = [-road_width * 0.25, 0.0, road_width * 0.25]
	var z_l: float = z_start - 10.0
	while z_l > z_end + 20.0:
		for lx in lane_xs:
			line_positions.append(Vector3(lx, 0.015, z_l))
		z_l -= 14.0

	if not line_positions.is_empty():
		var mm_lines: MultiMesh = MultiMesh.new()
		mm_lines.transform_format = MultiMesh.TRANSFORM_3D
		var bm_line: BoxMesh = BoxMesh.new()
		bm_line.size = Vector3(0.20, 0.02, 5.2)
		mm_lines.mesh = bm_line
		mm_lines.instance_count = line_positions.size()
		for i in range(line_positions.size()):
			mm_lines.set_instance_transform(i, Transform3D(Basis.IDENTITY, line_positions[i]))
		var mmi_lines: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_lines.multimesh = mm_lines
		mmi_lines.material_override = line_mat
		add_child(mmi_lines)

	# 2. Tiang pagar besi di atas pembatas beton kiri & kanan (1 draw call)
	var post_positions: Array[Vector3] = []
	var z_p: float = z_start
	while z_p > z_end:
		post_positions.append(Vector3(-road_width * 0.5 - 0.55, 1.38, z_p))
		post_positions.append(Vector3(road_width * 0.5 + 0.55, 1.38, z_p))
		z_p -= 6.5

	if not post_positions.is_empty():
		var mm_posts: MultiMesh = MultiMesh.new()
		mm_posts.transform_format = MultiMesh.TRANSFORM_3D
		var bm_post: BoxMesh = BoxMesh.new()
		bm_post.size = Vector3(0.10, 0.72, 0.10)
		mm_posts.mesh = bm_post
		mm_posts.instance_count = post_positions.size()
		for i in range(post_positions.size()):
			mm_posts.set_instance_transform(i, Transform3D(Basis.IDENTITY, post_positions[i]))
		var mmi_posts: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_posts.multimesh = mm_posts
		mmi_posts.material_override = steel_mat
		add_child(mmi_posts)

	# 3. Mata kucing / reflektor kuning di pinggir jalur (1 draw call)
	var stud_positions: Array[Vector3] = []
	var z_s: float = z_start - 8.0
	while z_s > z_end + 20.0:
		stud_positions.append(Vector3(-road_width * 0.5 + 0.75, 0.03, z_s))
		stud_positions.append(Vector3(road_width * 0.5 - 0.75, 0.03, z_s))
		stud_positions.append(Vector3(0.0, 0.03, z_s))
		z_s -= 20.0

	if not stud_positions.is_empty():
		var stud_mat: StandardMaterial3D = StandardMaterial3D.new()
		stud_mat.albedo_color = Color(1.0, 0.75, 0.20)
		stud_mat.emission_enabled = true
		stud_mat.emission = Color(1.0, 0.68, 0.15)
		stud_mat.emission_energy_multiplier = 2.6

		var mm_studs: MultiMesh = MultiMesh.new()
		mm_studs.transform_format = MultiMesh.TRANSFORM_3D
		var bm_stud: BoxMesh = BoxMesh.new()
		bm_stud.size = Vector3(0.16, 0.04, 0.22)
		mm_studs.mesh = bm_stud
		mm_studs.instance_count = stud_positions.size()
		for i in range(stud_positions.size()):
			mm_studs.set_instance_transform(i, Transform3D(Basis.IDENTITY, stud_positions[i]))
		var mmi_studs: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi_studs.multimesh = mm_studs
		mmi_studs.material_override = stud_mat
		add_child(mmi_studs)

func _spawn_under_deck_piers(z_start: float, z_end: float) -> void:
	var pier_h: float = 22.0
	var z: float = z_start - 40.0
	while z > z_end + 40.0:
		# Hindari tumpang tindih dengan menara utama Suramadu
		var skip: bool = false
		for pz in PYLON_Z_LIST:
			if absf(z - pz) < 35.0:
				skip = true
				break
		if not skip:
			_make_box(Vector3(1.8, pier_h, 2.2), Vector3(-7.0, -pier_h * 0.5 - 1.2, z), concrete_mat, false)
			_make_box(Vector3(1.8, pier_h, 2.2), Vector3(7.0, -pier_h * 0.5 - 1.2, z), concrete_mat, false)
			_make_box(Vector3(17.5, 1.8, 3.0), Vector3(0.0, -2.0, z), concrete_mat, false)
			_make_box(Vector3(18.5, 2.2, 4.6), Vector3(0.0, SEA_LEVEL_Y + 0.5, z), concrete_mat, false)
		z -= 95.0

func _spawn_distant_city_lights() -> void:
	var light_pts: Array[Vector3] = []
	var light_cols: Array[Color] = []
	var palette: Array[Color] = [
		Color(1.0, 0.82, 0.45),
		Color(1.0, 0.94, 0.80),
		Color(0.55, 0.85, 1.0),
		Color(1.0, 0.45, 0.30)
	]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026

	# Garis pantai Madura (Bangkalan) di depan ujung jembatan
	for i in range(110):
		var px: float = rng.randf_range(-1400.0, 1400.0)
		var pz: float = rng.randf_range(-2750.0, -2520.0)
		var py: float = rng.randf_range(SEA_LEVEL_Y + 2.0, SEA_LEVEL_Y + 28.0)
		light_pts.append(Vector3(px, py, pz))
		light_cols.append(palette[rng.randi() % palette.size()])

	# Lampu kota pesisir Surabaya (belakang) dan siluet pantai kiri/kanan
	for i in range(140):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var px: float = side * rng.randf_range(620.0, 1450.0)
		var pz: float = rng.randf_range(-2400.0, 200.0)
		var py: float = rng.randf_range(SEA_LEVEL_Y + 2.0, SEA_LEVEL_Y + 22.0)
		light_pts.append(Vector3(px, py, pz))
		light_cols.append(palette[rng.randi() % palette.size()])

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(5.5, 5.5, 5.5)
	mm.mesh = bm
	mm.instance_count = light_pts.size()
	for i in range(light_pts.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, light_pts[i]))
		mm.set_instance_color(i, light_cols[i])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)

func _spawn_overhead_sign(z_pos: float, road_width: float, text_label: String, panel_color: Color) -> void:
	var half_w: float = road_width * 0.5 + 1.2
	_make_box(Vector3(0.55, 10.0, 0.55), Vector3(-half_w, 5.0, z_pos), steel_mat, true)
	_make_box(Vector3(0.55, 10.0, 0.55), Vector3(half_w, 5.0, z_pos), steel_mat, true)
	_make_box(Vector3(half_w * 2.0 + 0.8, 0.55, 0.55), Vector3(0.0, 9.8, z_pos), steel_mat, false)

	var panel_mat: StandardMaterial3D = StandardMaterial3D.new()
	panel_mat.albedo_color = panel_color
	panel_mat.roughness = 0.35
	panel_mat.emission_enabled = true
	panel_mat.emission = panel_color
	panel_mat.emission_energy_multiplier = 0.55
	_make_box(Vector3(11.5, 2.0, 0.35), Vector3(0.0, 9.8, z_pos + 0.25), panel_mat, false)

	var lbl: Label3D = Label3D.new()
	lbl.text = text_label
	lbl.font_size = 76
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.position = Vector3(0.0, 9.8, z_pos + 0.48)
	add_child(lbl)

func _spawn_finish_line(z_pos: float, road_width: float) -> void:
	var white_mat: StandardMaterial3D = StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.96, 0.96)
	white_mat.roughness = 0.4

	var black_mat: StandardMaterial3D = StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.07, 0.07, 0.08)
	black_mat.roughness = 0.5

	# Pola kotak-kotak finis di aspal
	var cols: int = 12
	var rows: int = 2
	var tile_w: float = road_width / float(cols)
	var tile_l: float = 1.5
	for r in range(rows):
		for c in range(cols):
			var is_white: bool = ((r + c) % 2 == 0)
			var mat: Material = white_mat if is_white else black_mat
			var x_pos: float = -road_width * 0.5 + tile_w * (float(c) + 0.5)
			var z_tile: float = z_pos + (float(r) - 0.5) * tile_l
			_make_box(Vector3(tile_w, 0.03, tile_l), Vector3(x_pos, 0.02, z_tile), mat, false)

	# Gapura & papan FINISH
	_spawn_overhead_sign(z_pos, road_width, "FINISH", Color(0.85, 0.12, 0.12))

	# Lampu sorot finis
	var f_light: OmniLight3D = OmniLight3D.new()
	f_light.position = Vector3(0.0, 8.2, z_pos + 2.0)
	f_light.light_color = Color(1.0, 0.95, 0.85)
	f_light.light_energy = 5.0
	f_light.omni_range = 34.0
	f_light.shadow_enabled = false
	add_child(f_light)

	# Trigger deteksi garis finis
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

func _build_suramadu_bridge() -> void:
	var z_end: float = TRACK_START_Z - TRACK_LENGTH
	var deck_center_z: float = TRACK_START_Z - TRACK_LENGTH * 0.5

	# 1. Laut Selat Madura luas di bawah jembatan
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.015, 0.045, 0.11)
	sea_mat.roughness = 0.18
	sea_mat.metallic = 0.65
	_make_box(Vector3(6000.0, 1.0, 6000.0), Vector3(0.0, SEA_LEVEL_Y, deck_center_z), sea_mat, false)

	# 2. Dek aspal utama (permukaan tepat di y = 0.0) & struktur beton bawah dek
	_make_box(Vector3(TRACK_WIDTH, 0.4, TRACK_LENGTH), Vector3(0.0, -0.2, deck_center_z), asphalt_mat, true)
	_make_box(Vector3(TRACK_WIDTH + 2.8, 1.4, TRACK_LENGTH), Vector3(0.0, -1.1, deck_center_z), concrete_mat, false)

	# 3. Garis tepi bahu jalan kiri & kanan (solid kuning)
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(-TRACK_WIDTH * 0.5 + 0.75, 0.015, deck_center_z), yellow_line_mat, false)
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(TRACK_WIDTH * 0.5 - 0.75, 0.015, deck_center_z), yellow_line_mat, false)

	# 4. Pembatas beton New Jersey kiri & kanan + rel besi atas
	for side in [-1.0, 1.0]:
		var bx: float = side * (TRACK_WIDTH * 0.5 + 0.55)
		# Dasar tebal & dinding atas beton (triplanar -> anti melar)
		_make_box(Vector3(1.1, 0.45, TRACK_LENGTH), Vector3(bx, 0.225, deck_center_z), concrete_mat, true)
		_make_box(Vector3(0.65, 0.65, TRACK_LENGTH), Vector3(bx, 0.72, deck_center_z), concrete_mat, true)
		# Dua batang rel pagar besi memanjang di atas pembatas beton
		_make_box(Vector3(0.09, 0.09, TRACK_LENGTH), Vector3(bx, 1.42, deck_center_z), steel_mat, false)
		_make_box(Vector3(0.09, 0.09, TRACK_LENGTH), Vector3(bx, 1.72, deck_center_z), steel_mat, false)

	# 5. Detail hemat FPS via MultiMesh (marka lajur, tiang pagar, mata kucing)
	_build_bridge_multimesh_details(TRACK_START_Z, z_end, TRACK_WIDTH)

	# 6. Tiang pancang bawah dek & gemerlap lampu kota pesisir Surabaya/Madura
	_spawn_under_deck_piers(TRACK_START_Z, z_end)
	_spawn_distant_city_lights()

	# 7. Dua menara utama Jembatan Suramadu + kabel merah baja
	for pz in PYLON_Z_LIST:
		_spawn_suramadu_pylon(pz)

	# 8. Lampu jalan berpasangan sepanjang jembatan (OmniLight hemat tiap 2 pasangan)
	var z_lamp: float = TRACK_START_Z - 30.0
	var lamp_idx: int = 0
	while z_lamp > z_end + 30.0:
		var use_light: bool = (lamp_idx % 3 == 0)
		_spawn_street_lamp(Vector3(-TRACK_WIDTH * 0.5 - 0.55, 0.0, z_lamp), 1.0, use_light)
		_spawn_street_lamp(Vector3(TRACK_WIDTH * 0.5 + 0.55, 0.0, z_lamp), -1.0, false)
		z_lamp -= 58.0
		lamp_idx += 1

	# 9. Papan start Jembatan Suramadu & Gapura Garis Finis
	_spawn_overhead_sign(-24.0, TRACK_WIDTH, "JEMBATAN SURAMADU", Color(0.06, 0.36, 0.22))
	_spawn_finish_line(FINISH_Z, TRACK_WIDTH)
	print("[BUILDER] Jembatan Suramadu manual realistis siap. Finis Z=", FINISH_Z)

func _transform_aabb(xf: Transform3D, aabb: AABB) -> AABB:
	var corners: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size
	]
	var min_v: Vector3 = xf * corners[0]
	var max_v: Vector3 = min_v
	for i in range(1, corners.size()):
		var pt: Vector3 = xf * corners[i]
		min_v = Vector3(minf(min_v.x, pt.x), minf(min_v.y, pt.y), minf(min_v.z, pt.z))
		max_v = Vector3(maxf(max_v.x, pt.x), maxf(max_v.y, pt.y), maxf(max_v.z, pt.z))
	return AABB(min_v, max_v - min_v)

func _get_combined_aabb(node: Node, root_inv: Transform3D) -> AABB:
	var result: AABB = AABB()
	var has_aabb: bool = false
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var rel_xf: Transform3D = root_inv * mi.global_transform
			result = _transform_aabb(rel_xf, mi.mesh.get_aabb())
			has_aabb = true
	for child in node.get_children():
		var child_aabb: AABB = _get_combined_aabb(child, root_inv)
		if child_aabb.size != Vector3.ZERO:
			if has_aabb:
				result = result.merge(child_aabb)
			else:
				result = child_aabb
				has_aabb = true
	return result

func _spawn_scaled_model(scene: PackedScene, pos: Vector3, rot_y_deg: float, target_height: float) -> void:
	if scene == null:
		return
	var inst: Node3D = scene.instantiate() as Node3D
	add_child(inst)
	inst.position = Vector3.ZERO
	inst.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	inst.scale = Vector3.ONE

	var root_inv: Transform3D = inst.global_transform.affine_inverse()
	var aabb: AABB = _get_combined_aabb(inst, root_inv)
	if aabb.size.y > 0.01:
		var s: float = target_height / aabb.size.y
		inst.scale = Vector3.ONE * s
		# Tempelkan tepat bagian paling bawah rumah/pohon ke pos.y
		inst.position = Vector3(pos.x, pos.y - aabb.position.y * s, pos.z)
	else:
		inst.position = pos

func _build_madura_sandbox() -> void:
	var road_len: float = 1200.0
	var road_width: float = 16.0

	# Daratan Madura (triplanar agar rumput/tanah tidak melar)
	var ground_mat: StandardMaterial3D = concrete_mat.duplicate() as StandardMaterial3D
	ground_mat.albedo_color = Color(0.16, 0.22, 0.14)
	ground_mat.uv1_scale = Vector3(0.15, 0.15, 0.15)
	_make_box(Vector3(1600.0, 1.0, 1600.0), Vector3(0.0, -0.52, -road_len * 0.3), ground_mat, true)

	# Jalan aspal PBR
	_make_box(Vector3(road_width, 0.1, road_len), Vector3(0.0, -0.05, -road_len * 0.45), asphalt_mat, true)

	# Trotoar kiri & kanan
	_make_box(Vector3(2.8, 0.2, road_len), Vector3(-road_width * 0.5 - 1.4, 0.05, -road_len * 0.45), concrete_mat, true)
	_make_box(Vector3(2.8, 0.2, road_len), Vector3(road_width * 0.5 + 1.4, 0.05, -road_len * 0.45), concrete_mat, true)

	# Marka tengah putus-putus
	var z_line: float = 20.0
	while z_line > -road_len + 20.0:
		_make_box(Vector3(0.22, 0.02, 4.5), Vector3(0.0, 0.01, z_line), line_mat, false)
		z_line -= 11.0

	# Lampu jalan, rumah rata tanah, dan pohon kelapa
	var z: float = 0.0
	var idx: int = 0
	while z > -road_len + 80.0:
		var use_light: bool = (idx % 2 == 0)
		_spawn_street_lamp(Vector3(-road_width * 0.5 - 0.85, 0.0, z), 1.0, use_light)
		_spawn_street_lamp(Vector3(road_width * 0.5 + 0.85, 0.0, z - 18.0), -1.0, false)

		var h_scene_left: PackedScene = house_1_scene if (idx % 2 == 0) else house_2_scene
		var h_scene_right: PackedScene = house_2_scene if (idx % 2 == 0) else house_1_scene

		if h_scene_left != null:
			_spawn_scaled_model(h_scene_left, Vector3(-17.8, 0.0, z), 90.0, 6.2)
		if h_scene_right != null:
			_spawn_scaled_model(h_scene_right, Vector3(17.8, 0.0, z - 12.0), -90.0, 6.2)

		if palm_scene != null:
			_spawn_scaled_model(palm_scene, Vector3(-10.2, 0.0, z - 16.0), float((idx * 47) % 360), 8.5)
			_spawn_scaled_model(palm_scene, Vector3(10.2, 0.0, z - 4.0), float((idx * 73) % 360), 8.5)

		z -= 38.0
		idx += 1
