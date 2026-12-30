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

const NPC_SCRIPT_PATH: String = "res://scripts/npc_actor.gd"
const QUEST_MANAGER_SCRIPT_PATH: String = "res://scripts/quest_manager.gd"

# Dimensi Suramadu panjang: Surabaya (+200) -> Jembatan -> Madura (-3400)
const TRACK_START_Z: float = 200.0
const TRACK_LENGTH: float = 3600.0
const TRACK_WIDTH: float = 20.0
const FINISH_Z: float = -3350.0
const SEA_LEVEL_Y: float = -22.0
const PYLON_Z_LIST: Array[float] = [-900.0, -1600.0, -2300.0]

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
var land_mat: StandardMaterial3D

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
	env.fog_density = 0.0004
	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-40.0, -32.0, 0.0)
	moon.light_color = Color(0.66, 0.76, 1.0)
	moon.light_energy = 0.9
	moon.shadow_enabled = false
	add_child(moon)

func _setup_materials() -> void:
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

	land_mat = concrete_mat.duplicate() as StandardMaterial3D
	land_mat.albedo_color = Color(0.15, 0.21, 0.13)
	land_mat.uv1_scale = Vector3(0.12, 0.12, 0.12)

	pylon_mat = concrete_mat.duplicate() as StandardMaterial3D
	pylon_mat.albedo_color = Color(0.86, 0.87, 0.90)
	pylon_mat.roughness = 0.72
	pylon_mat.uv1_scale = Vector3(0.12, 0.12, 0.12)

	steel_mat = StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.28, 0.30, 0.34)
	steel_mat.metallic = 0.75
	steel_mat.roughness = 0.38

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
	return side * (12.8 - (y_val - 36.0) * tan(deg_to_rad(1.5)))

func _spawn_suramadu_pylon(pylon_z: float) -> void:
	for side in [-1.0, 1.0]:
		var leg_x: float = _get_pylon_leg_x(37.0, side)
		_make_box(Vector3(2.9, 118.0, 4.4), Vector3(leg_x, 37.0, pylon_z), pylon_mat, false, Vector3(0.0, 0.0, side * 1.5))
		var strip_x: float = _get_pylon_leg_x(64.0, side) - side * 1.48
		_make_box(Vector3(0.18, 42.0, 0.55), Vector3(strip_x, 64.0, pylon_z), pylon_glow_mat, false, Vector3(0.0, 0.0, side * 1.5))
		var base_x: float = _get_pylon_leg_x(SEA_LEVEL_Y, side)
		_make_box(Vector3(7.6, 5.0, 11.0), Vector3(base_x, SEA_LEVEL_Y + 1.0, pylon_z), concrete_mat, false)

		var beacon: MeshInstance3D = MeshInstance3D.new()
		var sph: SphereMesh = SphereMesh.new()
		sph.radius = 0.65
		sph.height = 1.3
		beacon.mesh = sph
		beacon.material_override = beacon_red_mat
		beacon.position = Vector3(_get_pylon_leg_x(96.0, side), 96.8, pylon_z)
		add_child(beacon)

	_make_box(Vector3(31.0, 3.6, 5.2), Vector3(0.0, -3.2, pylon_z), concrete_mat, false)
	_make_box(Vector3(26.6, 4.2, 3.8), Vector3(0.0, 44.0, pylon_z), pylon_mat, false)
	_make_box(Vector3(24.0, 4.6, 3.8), Vector3(0.0, 88.0, pylon_z), pylon_mat, false)
	_make_box(Vector3(20.0, 0.25, 0.9), Vector3(0.0, 46.2, pylon_z), pylon_glow_mat, false)

	var cable_count: int = 11
	for side in [-1.0, 1.0]:
		for dir_z in [-1.0, 1.0]:
			for i in range(cable_count):
				var t: float = float(i) / float(cable_count - 1)
				var y_anchor: float = lerpf(48.0, 86.0, t)
				var z_offset: float = lerpf(42.0, 218.0, t)
				var p_pylon: Vector3 = Vector3(_get_pylon_leg_x(y_anchor, side) - side * 0.85, y_anchor, pylon_z + dir_z * 1.65)
				var p_deck: Vector3 = Vector3(side * (TRACK_WIDTH * 0.5 + 0.72), 1.05, pylon_z + dir_z * z_offset)
				_spawn_cable(p_pylon, p_deck, 0.13, cable_mat)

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
	var line_positions: Array[Vector3] = []
	var lane_xs: Array[float] = [-road_width * 0.25, 0.0, road_width * 0.25]
	var z_l: float = z_start - 10.0
	while z_l > z_end + 20.0:
		for lx in lane_xs:
			line_positions.append(Vector3(lx, 0.015, z_l))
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

func _spawn_island_approach(center_z: float, length_z: float, island_name: String, is_madura: bool) -> void:
	_make_box(Vector3(2800.0, 26.0, length_z), Vector3(0.0, -13.02, center_z), land_mat, true)
	_make_box(Vector3(TRACK_WIDTH + 6.0, 0.16, length_z), Vector3(0.0, -0.06, center_z), asphalt_mat, true)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99 if is_madura else 42
	var bldg_mat: StandardMaterial3D = concrete_mat.duplicate() as StandardMaterial3D
	bldg_mat.albedo_color = Color(0.22, 0.24, 0.28)
	for i in range(28):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var bx: float = side * rng.randf_range(36.0, 220.0)
		var bz: float = center_z + rng.randf_range(-length_z * 0.42, length_z * 0.42)
		var bh: float = rng.randf_range(10.0, 32.0 if not is_madura else 12.0)
		var bw: float = rng.randf_range(14.0, 32.0)
		_make_box(Vector3(bw, bh, bw), Vector3(bx, bh * 0.5, bz), bldg_mat, false)

	if is_madura and palm_scene != null:
		var z_p: float = center_z + length_z * 0.42
		var idx: int = 0
		while z_p > center_z - length_z * 0.42:
			_spawn_scaled_model(palm_scene, Vector3(-20.0, 0.0, z_p), float(idx * 45), 9.0)
			_spawn_scaled_model(palm_scene, Vector3(20.0, 0.0, z_p - 15.0), float(idx * 80), 9.0)
			if house_1_scene != null:
				_spawn_scaled_model(house_1_scene, Vector3(-30.0, 0.0, z_p - 8.0), 90.0, 6.2)
			if house_2_scene != null:
				_spawn_scaled_model(house_2_scene, Vector3(30.0, 0.0, z_p + 6.0), -90.0, 6.2)
			z_p -= 65.0
			idx += 1

	_spawn_overhead_sign(center_z + (length_z * 0.35 if is_madura else -length_z * 0.35), TRACK_WIDTH, island_name, Color(0.08, 0.25, 0.48))

func _spawn_overhead_sign(z_pos: float, road_width: float, text_label: String, panel_color: Color) -> void:
	var half_w: float = road_width * 0.5 + 1.2
	_make_box(Vector3(0.55, 10.0, 0.55), Vector3(-half_w, 5.0, z_pos), steel_mat, true)
	_make_box(Vector3(0.55, 10.0, 0.55), Vector3(half_w, 5.0, z_pos), steel_mat, true)
	_make_box(Vector3(half_w * 2.0 + 0.8, 0.55, 0.55), Vector3(0.0, 9.8, z_pos), steel_mat, false)
	var panel_mat: StandardMaterial3D = StandardMaterial3D.new()
	panel_mat.albedo_color = panel_color
	panel_mat.emission_enabled = true
	panel_mat.emission = panel_color
	panel_mat.emission_energy_multiplier = 0.55
	_make_box(Vector3(12.5, 2.0, 0.35), Vector3(0.0, 9.8, z_pos + 0.25), panel_mat, false)
	var lbl: Label3D = Label3D.new()
	lbl.text = text_label
	lbl.font_size = 72
	lbl.pixel_size = 0.012
	lbl.modulate = Color(1.0, 1.0, 1.0)
	lbl.position = Vector3(0.0, 9.8, z_pos + 0.48)
	add_child(lbl)

func _spawn_finish_line(z_pos: float, road_width: float) -> void:
	var white_mat: StandardMaterial3D = StandardMaterial3D.new()
	white_mat.albedo_color = Color(0.96, 0.96, 0.96)
	var black_mat: StandardMaterial3D = StandardMaterial3D.new()
	black_mat.albedo_color = Color(0.07, 0.07, 0.08)
	var tile_w: float = road_width / 12.0
	for r in range(2):
		for c in range(12):
			var mat: Material = white_mat if ((r + c) % 2 == 0) else black_mat
			_make_box(Vector3(tile_w, 0.03, 1.5), Vector3(-road_width * 0.5 + tile_w * (float(c) + 0.5), 0.02, z_pos + (float(r) - 0.5) * 1.5), mat, false)
	_spawn_overhead_sign(z_pos, road_width, "FINISH", Color(0.85, 0.12, 0.12))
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
		if has_node("/root/GameState"):
			var gs: Node = get_node("/root/GameState")
			if gs.has_method("on_race_finished"):
				gs.call("on_race_finished")

func _build_suramadu_bridge() -> void:
	var z_end: float = TRACK_START_Z - TRACK_LENGTH
	var deck_center_z: float = TRACK_START_Z - TRACK_LENGTH * 0.5

	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.015, 0.045, 0.11)
	sea_mat.roughness = 0.18
	sea_mat.metallic = 0.65
	_make_box(Vector3(9000.0, 1.0, 9000.0), Vector3(0.0, SEA_LEVEL_Y, deck_center_z), sea_mat, false)

	_make_box(Vector3(TRACK_WIDTH, 0.4, TRACK_LENGTH), Vector3(0.0, -0.2, deck_center_z), asphalt_mat, true)
	_make_box(Vector3(TRACK_WIDTH + 2.8, 1.4, TRACK_LENGTH), Vector3(0.0, -1.1, deck_center_z), concrete_mat, false)
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(-TRACK_WIDTH * 0.5 + 0.75, 0.015, deck_center_z), yellow_line_mat, false)
	_make_box(Vector3(0.24, 0.02, TRACK_LENGTH), Vector3(TRACK_WIDTH * 0.5 - 0.75, 0.015, deck_center_z), yellow_line_mat, false)

	for side in [-1.0, 1.0]:
		var bx: float = side * (TRACK_WIDTH * 0.5 + 0.55)
		_make_box(Vector3(1.1, 0.45, TRACK_LENGTH), Vector3(bx, 0.225, deck_center_z), concrete_mat, true)
		_make_box(Vector3(0.65, 0.65, TRACK_LENGTH), Vector3(bx, 0.72, deck_center_z), concrete_mat, true)
		_make_box(Vector3(0.09, 0.09, TRACK_LENGTH), Vector3(bx, 1.42, deck_center_z), steel_mat, false)
		_make_box(Vector3(0.09, 0.09, TRACK_LENGTH), Vector3(bx, 1.72, deck_center_z), steel_mat, false)

	_build_bridge_multimesh_details(TRACK_START_Z, z_end, TRACK_WIDTH)

	for pz in PYLON_Z_LIST:
		_spawn_suramadu_pylon(pz)

	var z_lamp: float = TRACK_START_Z - 35.0
	var lamp_idx: int = 0
	while z_lamp > z_end + 35.0:
		_spawn_street_lamp(Vector3(-TRACK_WIDTH * 0.5 - 0.55, 0.0, z_lamp), 1.0, (lamp_idx % 3 == 0))
		_spawn_street_lamp(Vector3(TRACK_WIDTH * 0.5 + 0.55, 0.0, z_lamp), -1.0, false)
		z_lamp -= 68.0
		lamp_idx += 1

	_spawn_island_approach(TRACK_START_Z + 700.0, 1400.0, "SURABAYA", false)
	_spawn_island_approach(z_end - 800.0, 1600.0, "PULAU MADURA", true)

	_spawn_overhead_sign(-24.0, TRACK_WIDTH, "JEMBATAN SURAMADU", Color(0.06, 0.36, 0.22))
	_spawn_finish_line(FINISH_Z, TRACK_WIDTH)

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
			result = _transform_aabb(root_inv * mi.global_transform, mi.mesh.get_aabb())
			has_aabb = true
	for child in node.get_children():
		var child_aabb: AABB = _get_combined_aabb(child, root_inv)
		if child_aabb.size != Vector3.ZERO:
			result = result.merge(child_aabb) if has_aabb else child_aabb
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
	var aabb: AABB = _get_combined_aabb(inst, inst.global_transform.affine_inverse())
	if aabb.size.y > 0.01:
		var s: float = target_height / aabb.size.y
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(pos.x, pos.y - aabb.position.y * s, pos.z)
	else:
		inst.position = pos

func _spawn_sandbox_npcs() -> void:
	if not ResourceLoader.exists(NPC_SCRIPT_PATH):
		return
	var npc_script: GDScript = load(NPC_SCRIPT_PATH) as GDScript
	if npc_script == null:
		return

	# NPC Main Quest: Balapan
	var npc_main: Node3D = npc_script.new() as Node3D
	npc_main.position = Vector3(-12.0, 0.0, -25.0)
	npc_main.set("npc_name", "Bang Raka")
	npc_main.set("quest_id", "mq_balap_suramadu")
	npc_main.set("quest_type", "main")
	npc_main.set("quest_title", "Raja Jalanan Madura")
	npc_main.set("quest_desc", "Kebut mobilmu sampai ujung simpang utara!")
	npc_main.set("dialogue_text", "Berani buktiin mobilmu? Kebut sampai ujung simpang utara! Hadiah Rp150.000!")
	npc_main.set("reward_rp", 150000)
	npc_main.set("target_pos", Vector3(0.0, 0.0, -720.0))
	npc_main.set("shirt_color", Color(0.92, 0.65, 0.12))
	add_child(npc_main)

	# NPC Side Quest: Antar barang
	var npc_side: Node3D = npc_script.new() as Node3D
	npc_side.position = Vector3(12.0, 0.0, -60.0)
	npc_side.set("npc_name", "Cak Asep")
	npc_side.set("quest_id", "sq_antar_paket")
	npc_side.set("quest_type", "side")
	npc_side.set("quest_title", "Antar sparepart ke Drift Plaza")
	npc_side.set("quest_desc", "Antar paket ban & busi ke Drift Plaza.")
	npc_side.set("dialogue_text", "Tolong antar paket ban & busi ini ke Drift Plaza ya, upahnya Rp45.000.")
	npc_side.set("reward_rp", 45000)
	npc_side.set("target_pos", Vector3(140.0, 0.0, -320.0))
	npc_side.set("shirt_color", Color(0.18, 0.58, 0.88))
	add_child(npc_side)

func _build_madura_sandbox() -> void:
	# Daratan Madura luas 2.4km x 2.4km
	_make_box(Vector3(2400.0, 1.0, 2400.0), Vector3(0.0, -0.52, -250.0), land_mat, true)

	var w: float = 16.0
	var z_roads: Array[float] = [100.0, -180.0, -460.0, -740.0]
	var x_roads: Array[float] = [-280.0, 0.0, 280.0]

	# Jalan Utara-Selatan
	for xr in x_roads:
		_make_box(Vector3(w, 0.12, 860.0), Vector3(xr, -0.04, -320.0), asphalt_mat, true)
	# Jalan Timur-Barat (simpang & belokan)
	for zr in z_roads:
		_make_box(Vector3(580.0, 0.12, w), Vector3(0.0, -0.035, zr), asphalt_mat, true)

	# Area Drift Plaza luas di simpang tengah
	_make_box(Vector3(110.0, 0.10, 110.0), Vector3(140.0, -0.045, -320.0), asphalt_mat, true)

	# Tata rumah & pohon kelapa di blok-blok kota (tidak menimpa jalan)
	var idx: int = 0
	for zr in [-40.0, -320.0, -600.0]:
		for xr in [-140.0, -40.0, 40.0, 240.0]:
			var h_sc: PackedScene = house_1_scene if (idx % 2 == 0) else house_2_scene
			if h_sc != null:
				_spawn_scaled_model(h_sc, Vector3(xr, 0.0, zr), float((idx % 4) * 90), 6.5)
			if palm_scene != null:
				_spawn_scaled_model(palm_scene, Vector3(xr + 12.0, 0.0, zr + 10.0), float((idx * 47) % 360), 8.5)
			idx += 1

	# Lampu jalan di sepanjang jalan utama tengah
	var zl: float = 80.0
	var li: int = 0
	while zl >= -720.0:
		_spawn_street_lamp(Vector3(-10.0, 0.0, zl), 1.0, (li % 3 == 0))
		_spawn_street_lamp(Vector3(10.0, 0.0, zl - 20.0), -1.0, false)
		zl -= 65.0
		li += 1

	# Munculkan NPC Main Quest & Side Quest
	_spawn_sandbox_npcs()
