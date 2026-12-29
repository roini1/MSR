extends Node3D

@export var bridge_length: float = 6000.0
@export var bridge_width: float = 28.0
@export var deck_y: float = 0.0
@export var lamp_spacing: float = 48.0

var is_sandbox: bool = false

func _ready() -> void:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if "selected_mode" in gs:
			is_sandbox = (str(gs.get("selected_mode")) == "sandbox")

	_setup_environment()

	if is_sandbox:
		_build_madura_sandbox()
	else:
		_build_suramadu_bridge()

func _setup_environment() -> void:
	# Langit malam biru gelap sinematik sesuai visual ACC
	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.04, 0.10)
	sky_mat.sky_horizon_color = Color(0.06, 0.11, 0.22)
	sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.05)
	sky_mat.ground_horizon_color = Color(0.04, 0.08, 0.16)

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.32, 0.48)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.10

	# Bloom/Glow lembut yang memantulkan kabel merah & lampu jalan
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 0.90
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Volumetric fog tipis di atas laut
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.09, 0.18)
	env.fog_density = 0.00065

	var we: WorldEnvironment = WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Pencahayaan bulan lembut
	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-45.0, 32.0, 0.0)
	moon.light_color = Color(0.65, 0.75, 1.0)
	moon.light_energy = 0.55
	moon.shadow_enabled = false
	add_child(moon)

func _make_asphalt_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.10, 0.12)
	mat.roughness = 0.28  # Wet glistening reflection
	mat.metallic = 0.15
	return mat

func _make_concrete_material(col: Color = Color(0.35, 0.38, 0.42)) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.72
	return mat

func _make_emissive_material(col: Color, energy: float = 3.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	return mat

# ==========================================================
# MODE 1: JEMBATAN SURAMADU (PANJANG 6000M - SESUAI VISUAL ACC)
# ==========================================================
func _build_suramadu_bridge() -> void:
	var half_len: float = bridge_length * 0.5
	var half_w: float = bridge_width * 0.5

	# Laut di bawah
	var sea: MeshInstance3D = MeshInstance3D.new()
	var sea_mesh: BoxMesh = BoxMesh.new()
	sea_mesh.size = Vector3(4500.0, 1.0, bridge_length + 2000.0)
	sea.mesh = sea_mesh
	sea.position = Vector3(0.0, -28.0, 0.0)
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.015, 0.04, 0.09)
	sea_mat.roughness = 0.20
	sea_mat.metallic = 0.4
	sea.material_override = sea_mat
	add_child(sea)

	# Dek aspal
	var deck: MeshInstance3D = MeshInstance3D.new()
	var dm: BoxMesh = BoxMesh.new()
	dm.size = Vector3(bridge_width, 1.0, bridge_length)
	deck.mesh = dm
	deck.position = Vector3(0.0, deck_y - 0.5, 0.0)
	deck.material_override = _make_asphalt_material()
	add_child(deck)

	# Collision dek
	var sb: StaticBody3D = StaticBody3D.new()
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(bridge_width, 1.0, bridge_length)
	col.shape = shape
	col.position = Vector3(0.0, deck_y - 0.5, 0.0)
	sb.add_child(col)
	add_child(sb)

	# Median tengah
	var barrier_mat: StandardMaterial3D = _make_concrete_material(Color(0.28, 0.31, 0.35))
	var median: MeshInstance3D = MeshInstance3D.new()
	var mm: BoxMesh = BoxMesh.new()
	mm.size = Vector3(0.8, 0.9, bridge_length)
	median.mesh = mm
	median.position = Vector3(0.0, deck_y + 0.45, 0.0)
	median.material_override = barrier_mat
	add_child(median)

	# Pagar luar pembatas kiri & kanan
	for side in [-1.0, 1.0]:
		var rail: MeshInstance3D = MeshInstance3D.new()
		var rm: BoxMesh = BoxMesh.new()
		rm.size = Vector3(0.9, 1.1, bridge_length)
		rail.mesh = rm
		rail.position = Vector3(side * (half_w - 0.45), deck_y + 0.55, 0.0)
		rail.material_override = barrier_mat
		add_child(rail)

	# Marka jalan putih putus-putus
	var line_mat: StandardMaterial3D = _make_emissive_material(Color(0.90, 0.93, 0.98), 0.35)
	var dash_z: float = -half_len + 10.0
	while dash_z < half_len - 10.0:
		for lane_x in [-7.0, 7.0]:
			var dash: MeshInstance3D = MeshInstance3D.new()
			var d_mesh: BoxMesh = BoxMesh.new()
			d_mesh.size = Vector3(0.24, 0.04, 6.0)
			dash.mesh = d_mesh
			dash.position = Vector3(lane_x, deck_y + 0.02, dash_z)
			dash.material_override = line_mat
			add_child(dash)
		dash_z += 18.0

	# Dua Menara H utama & Kabel Merah Sesuai Visual
	var cable_mat: StandardMaterial3D = _make_emissive_material(Color(1.0, 0.08, 0.12), 2.8)
	var pylon_mat: StandardMaterial3D = _make_concrete_material(Color(0.62, 0.65, 0.70))
	for pylon_z in [-450.0, 450.0]:
		_build_h_pylon(pylon_z, half_w + 1.2, pylon_mat, cable_mat)

	# Tiang lampu jalan
	var pole_mat: StandardMaterial3D = _make_concrete_material(Color(0.16, 0.20, 0.26))
	var bulb_mat: StandardMaterial3D = _make_emissive_material(Color(1.0, 0.88, 0.65), 3.0)
	var lz: float = -half_len + 40.0
	while lz <= half_len - 40.0:
		for side in [-1.0, 1.0]:
			_add_street_lamp(Vector3(side * (half_w - 0.6), deck_y, lz), side, pole_mat, bulb_mat)
		lz += lamp_spacing

	# Lampu kota di kejauhan (Surabaya & Madura)
	_build_city_lights(1500.0, -half_len - 300.0, 100)
	_build_city_lights(1500.0, half_len + 300.0, 100)

func _build_h_pylon(pz: float, x_offset: float, pylon_mat: Material, cable_mat: Material) -> void:
	var tower_h: float = 140.0
	for side in [-1.0, 1.0]:
		var leg: MeshInstance3D = MeshInstance3D.new()
		var lm: BoxMesh = BoxMesh.new()
		lm.size = Vector3(3.6, tower_h + 28.0, 4.4)
		leg.mesh = lm
		leg.position = Vector3(side * x_offset, tower_h * 0.5 - 14.0, pz)
		leg.material_override = pylon_mat
		add_child(leg)

		for i in range(1, 14):
			var anchor_y: float = 52.0 + float(i) * 6.5
			var deck_dist: float = 24.0 + float(i) * 26.0
			for dir in [-1.0, 1.0]:
				var start_p: Vector3 = Vector3(side * x_offset, anchor_y, pz)
				var end_p: Vector3 = Vector3(side * (x_offset - 0.8), deck_y + 1.0, pz + dir * deck_dist)
				_add_cable(start_p, end_p, cable_mat)

	for beam_y in [44.0, 102.0, 134.0]:
		var beam: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(x_offset * 2.0 + 3.6, 3.8, 3.8)
		beam.mesh = bm
		beam.position = Vector3(0.0, beam_y, pz)
		beam.material_override = pylon_mat
		add_child(beam)

func _add_cable(p1: Vector3, p2: Vector3, mat: Material) -> void:
	var length: float = p1.distance_to(p2)
	var mid: Vector3 = (p1 + p2) * 0.5
	var c: MeshInstance3D = MeshInstance3D.new()
	var cm: CylinderMesh = CylinderMesh.new()
	cm.top_radius = 0.15
	cm.bottom_radius = 0.15
	cm.height = length
	cm.radial_segments = 6
	c.mesh = cm
	c.material_override = mat
	c.position = mid
	add_child(c)
	c.look_at(p2, Vector3.UP)
	c.rotate_object_local(Vector3.RIGHT, PI * 0.5)

func _add_street_lamp(base_pos: Vector3, side: float, pole_mat: Material, bulb_mat: Material) -> void:
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pm: CylinderMesh = CylinderMesh.new()
	pm.top_radius = 0.10
	pm.bottom_radius = 0.16
	pm.height = 9.5
	pm.radial_segments = 6
	pole.mesh = pm
	pole.position = base_pos + Vector3(0.0, 4.75, 0.0)
	pole.material_override = pole_mat
	add_child(pole)

	var arm: MeshInstance3D = MeshInstance3D.new()
	var am: BoxMesh = BoxMesh.new()
	am.size = Vector3(2.4, 0.16, 0.16)
	arm.mesh = am
	arm.position = base_pos + Vector3(-side * 1.1, 9.4, 0.0)
	arm.material_override = pole_mat
	add_child(arm)

	var bulb: MeshInstance3D = MeshInstance3D.new()
	var bm: SphereMesh = SphereMesh.new()
	bm.radius = 0.35
	bm.height = 0.45
	bm.radial_segments = 6
	bm.rings = 4
	bulb.mesh = bm
	bulb.position = base_pos + Vector3(-side * 2.2, 9.25, 0.0)
	bulb.material_override = bulb_mat
	add_child(bulb)

	# Point light halus untuk visual aspal di sekitar tiang
	if int(absf(base_pos.z / lamp_spacing)) % 2 == 0:
		var omni: OmniLight3D = OmniLight3D.new()
		omni.position = base_pos + Vector3(-side * 2.2, 8.5, 0.0)
		omni.light_color = Color(1.0, 0.85, 0.60)
		omni.light_energy = 2.4
		omni.omni_range = 22.0
		omni.shadow_enabled = false
		add_child(omni)

func _build_city_lights(spread_x: float, center_z: float, count: int) -> void:
	var colors: Array[Color] = [
		Color(1.0, 0.82, 0.45),
		Color(1.0, 0.65, 0.35),
		Color(0.85, 0.92, 1.0)
	]
	for i in range(count):
		var dot: MeshInstance3D = MeshInstance3D.new()
		var sm: SphereMesh = SphereMesh.new()
		sm.radius = randf_range(1.6, 3.8)
		sm.height = sm.radius * 2.0
		sm.radial_segments = 4
		sm.rings = 3
		dot.mesh = sm
		var col: Color = colors[i % colors.size()]
		dot.material_override = _make_emissive_material(col, 2.5)
		dot.position = Vector3(
			randf_range(-spread_x, spread_x),
			randf_range(-16.0, 26.0),
			center_z + randf_range(-180.0, 180.0)
		)
		add_child(dot)

# ==========================================================
# MODE 2: PULAU MADURA (SANDBOX)
# ==========================================================
func _build_madura_sandbox() -> void:
	var ground_size: float = 6000.0

	var sea: MeshInstance3D = MeshInstance3D.new()
	var s_mesh: BoxMesh = BoxMesh.new()
	s_mesh.size = Vector3(ground_size + 3000.0, 1.0, ground_size + 3000.0)
	sea.mesh = s_mesh
	sea.position = Vector3(0.0, -4.0, 0.0)
	var sea_mat: StandardMaterial3D = StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.02, 0.06, 0.14)
	sea_mat.roughness = 0.22
	sea_mat.metallic = 0.45
	sea.material_override = sea_mat
	add_child(sea)

	var ground: MeshInstance3D = MeshInstance3D.new()
	var g_mesh: BoxMesh = BoxMesh.new()
	g_mesh.size = Vector3(ground_size, 1.0, ground_size)
	ground.mesh = g_mesh
	ground.position = Vector3(0.0, -0.5, 0.0)
	ground.material_override = _make_concrete_material(Color(0.09, 0.14, 0.10))
	add_child(ground)

	var sb: StaticBody3D = StaticBody3D.new()
	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(ground_size, 1.0, ground_size)
	col.shape = shape
	col.position = Vector3(0.0, -0.5, 0.0)
	sb.add_child(col)
	add_child(sb)

	var road_mat: StandardMaterial3D = _make_asphalt_material()
	var line_mat: StandardMaterial3D = _make_emissive_material(Color(0.95, 0.92, 0.78), 0.35)
	var step: float = 200.0
	var road_w: float = 18.0

	for i in range(-8, 9):
		var offset: float = float(i) * step

		var rz: MeshInstance3D = MeshInstance3D.new()
		var bmz: BoxMesh = BoxMesh.new()
		bmz.size = Vector3(road_w, 0.08, ground_size)
		rz.mesh = bmz
		rz.position = Vector3(offset, 0.04, 0.0)
		rz.material_override = road_mat
		add_child(rz)

		var rx: MeshInstance3D = MeshInstance3D.new()
		var bmx: BoxMesh = BoxMesh.new()
		bmx.size = Vector3(ground_size, 0.08, road_w)
		rx.mesh = bmx
		rx.position = Vector3(0.0, 0.04, offset)
		rx.material_override = road_mat
		add_child(rx)

		var lz: MeshInstance3D = MeshInstance3D.new()
		var lmz: BoxMesh = BoxMesh.new()
		lmz.size = Vector3(0.28, 0.1, ground_size)
		lz.mesh = lmz
		lz.position = Vector3(offset, 0.05, 0.0)
		lz.material_override = line_mat
		add_child(lz)

	var pole_mat: StandardMaterial3D = _make_concrete_material(Color(0.18, 0.20, 0.24))
	var bulb_mat: StandardMaterial3D = _make_emissive_material(Color(1.0, 0.88, 0.62), 2.8)
	var bldg_mat: StandardMaterial3D = _make_concrete_material(Color(0.18, 0.20, 0.24))
	var win_mat: StandardMaterial3D = _make_emissive_material(Color(1.0, 0.84, 0.52), 1.8)
	var trunk_mat: StandardMaterial3D = _make_concrete_material(Color(0.22, 0.15, 0.10))
	var leaf_mat: StandardMaterial3D = _make_concrete_material(Color(0.07, 0.22, 0.10))

	var z: float = -1200.0
	while z <= 1200.0:
		for side in [-1.0, 1.0]:
			_add_street_lamp(Vector3(side * 10.5, 0.0, z), side, pole_mat, bulb_mat)

			if int(absf(z)) % 160 == 0:
				var h: float = randf_range(6.0, 14.0)
				var bldg: MeshInstance3D = MeshInstance3D.new()
				var bm: BoxMesh = BoxMesh.new()
				bm.size = Vector3(14.0, h, 24.0)
				bldg.mesh = bm
				bldg.position = Vector3(side * 28.0, h * 0.5, z)
				bldg.material_override = bldg_mat
				add_child(bldg)

				var win: MeshInstance3D = MeshInstance3D.new()
				var wm: BoxMesh = BoxMesh.new()
				wm.size = Vector3(0.4, 2.2, 16.0)
				win.mesh = wm
				win.position = Vector3(side * 20.9, 3.2, z)
				win.material_override = win_mat
				add_child(win)
			else:
				var trunk: MeshInstance3D = MeshInstance3D.new()
				var tm: CylinderMesh = CylinderMesh.new()
				tm.top_radius = 0.22
				tm.bottom_radius = 0.35
				tm.height = 5.0
				tm.radial_segments = 6
				trunk.mesh = tm
				trunk.position = Vector3(side * 15.5, 2.5, z + 20.0)
				trunk.material_override = trunk_mat
				add_child(trunk)

				var leaf: MeshInstance3D = MeshInstance3D.new()
				var lm: SphereMesh = SphereMesh.new()
				lm.radius = 2.4
				lm.height = 4.2
				lm.radial_segments = 6
				lm.rings = 4
				leaf.mesh = lm
				leaf.position = Vector3(side * 15.5, 6.2, z + 20.0)
				leaf.material_override = leaf_mat
				add_child(leaf)
		z += 80.0

	_build_city_lights(1400.0, 40.0, 140)
