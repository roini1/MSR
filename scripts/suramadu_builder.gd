extends Node3D

@export var road_length := 2400.0
@export var road_width := 22.0
@export var is_sandbox := false

func _ready() -> void:
	if get_node_or_null("/root/GameState") != null:
		is_sandbox = get_node("/root/GameState").selected_mode == "sandbox"

	_setup_environment()
	_setup_sunlight()
	_setup_reflection_probe()
	_build_sea()

	if is_sandbox:
		_build_madura_sandbox()
	else:
		_build_suramadu_bridge()

func _setup_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()

	var sky := Sky.new()
	var hdr_path := "res://assets/env/night_sky.hdr"
	if ResourceLoader.exists(hdr_path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(hdr_path)
		sky.sky_material = pano
	else:
		var proc_sky := ProceduralSkyMaterial.new()
		proc_sky.sky_top_color = Color(0.24, 0.56, 0.92)
		proc_sky.sky_horizon_color = Color(0.76, 0.86, 0.96)
		proc_sky.ground_horizon_color = Color(0.55, 0.72, 0.88)
		proc_sky.ground_bottom_color = Color(0.18, 0.34, 0.52)
		sky.sky_material = proc_sky

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.12

	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.84, 0.95)
	env.fog_density = 0.00075
	env.fog_sky_affect = 0.18

	world_env.environment = env
	add_child(world_env)

func _setup_sunlight() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	# Datang dari belakang-samping kamera agar bodi belakang mobil terang
	sun.rotation_degrees = Vector3(-38.0, 145.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.light_energy = 1.75
	sun.shadow_enabled = true
	sun.shadow_bias = 0.05
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)

func _setup_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(240.0, 60.0, road_length + 200.0)
	probe.position = Vector3(0.0, 12.0, 0.0)
	probe.intensity = 0.85
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)

func _make_asphalt_material(uv_scale: Vector3) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var albedo_path := "res://assets/textures/asphalt_diff_1k.jpg"
	var normal_path := "res://assets/textures/asphalt_nor_gl_1k.jpg"
	var rough_path := "res://assets/textures/asphalt_rough_1k.jpg"

	if ResourceLoader.exists(albedo_path):
		mat.albedo_texture = load(albedo_path)
	else:
		mat.albedo_color = Color(0.18, 0.19, 0.21)

	if ResourceLoader.exists(normal_path):
		mat.normal_enabled = true
		mat.normal_texture = load(normal_path)
		mat.normal_scale = 0.8

	if ResourceLoader.exists(rough_path):
		mat.roughness_texture = load(rough_path)
	mat.roughness = 0.88

	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = false
	return mat

func _build_sea() -> void:
	var sea := MeshInstance3D.new()
	var sea_mesh := PlaneMesh.new()
	sea_mesh.size = Vector2(6000.0, 6000.0)
	sea.mesh = sea_mesh
	sea.position = Vector3(0.0, -14.0, 0.0)

	var sea_mat := StandardMaterial3D.new()
	sea_mat.albedo_color = Color(0.07, 0.28, 0.46)
	sea_mat.roughness = 0.18
	sea_mat.metallic = 0.15
	sea.material_override = sea_mat
	add_child(sea)

func _build_suramadu_bridge() -> void:
	var road_mat := _make_asphalt_material(Vector3(road_width / 4.0, road_length / 8.0, 1.0))

	# Dek jalan utama
	var road_body := StaticBody3D.new()
	road_body.name = "SuramaduRoad"
	add_child(road_body)

	var road_mesh_inst := MeshInstance3D.new()
	var road_box := BoxMesh.new()
	road_box.size = Vector3(road_width, 1.2, road_length)
	road_mesh_inst.mesh = road_box
	road_mesh_inst.position = Vector3(0.0, -0.6, 0.0)
	road_mesh_inst.material_override = road_mat
	road_body.add_child(road_mesh_inst)

	var road_col := CollisionShape3D.new()
	var col_shape := BoxShape3D.new()
	col_shape.size = road_box.size
	road_col.shape = col_shape
	road_col.position = road_mesh_inst.position
	road_body.add_child(road_col)

	# Pembatas beton kiri & kanan
	var barrier_mat := StandardMaterial3D.new()
	barrier_mat.albedo_color = Color(0.72, 0.74, 0.76)
	barrier_mat.roughness = 0.9

	for side in [-1.0, 1.0]:
		var b_body := StaticBody3D.new()
		var b_mesh := MeshInstance3D.new()
		var b_box := BoxMesh.new()
		b_box.size = Vector3(0.8, 1.35, road_length)
		b_mesh.mesh = b_box
		b_mesh.material_override = barrier_mat
		b_body.position = Vector3(side * (road_width * 0.5 + 0.4), 0.675, 0.0)
		b_body.add_child(b_mesh)

		var b_col := CollisionShape3D.new()
		var b_shape := BoxShape3D.new()
		b_shape.size = b_box.size
		b_col.shape = b_shape
		b_body.add_child(b_col)
		add_child(b_body)

	# Pembatas ujung jalan + gerbang finish
	_build_end_barriers(barrier_mat)

	# Marka jalan pakai MultiMesh (ringan)
	_build_lane_markings()

	# Tiang pilon jembatan Suramadu
	_build_suramadu_pylons(barrier_mat)

func _build_end_barriers(barrier_mat: StandardMaterial3D) -> void:
	var half_len := road_length * 0.5
	for end_dir in [-1.0, 1.0]:
		var z_pos := end_dir * (half_len - 1.0)
		var wall := StaticBody3D.new()
		wall.position = Vector3(0.0, 1.5, z_pos)

		var w_mesh := MeshInstance3D.new()
		var w_box := BoxMesh.new()
		w_box.size = Vector3(road_width + 1.6, 3.0, 1.5)
		w_mesh.mesh = w_box
		w_mesh.material_override = barrier_mat
		wall.add_child(w_mesh)

		var w_col := CollisionShape3D.new()
		var w_shape := BoxShape3D.new()
		w_shape.size = w_box.size
		w_col.shape = w_shape
		wall.add_child(w_col)
		add_child(wall)

	# Gerbang finish di ujung +Z
	var gate_z := half_len - 25.0
	var gate_mat := StandardMaterial3D.new()
	gate_mat.albedo_color = Color(0.95, 0.25, 0.15)
	gate_mat.roughness = 0.5

	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.9, 9.0, 0.9)
		post.mesh = p_box
		post.position = Vector3(side * (road_width * 0.5 + 0.4), 4.5, gate_z)
		post.material_override = gate_mat
		add_child(post)

	var arch := MeshInstance3D.new()
	var a_box := BoxMesh.new()
	a_box.size = Vector3(road_width + 1.8, 1.6, 1.0)
	arch.mesh = a_box
	arch.position = Vector3(0.0, 8.5, gate_z)
	arch.material_override = gate_mat
	add_child(arch)

func _build_lane_markings() -> void:
	var dash_spacing := 12.0
	var count_per_lane := int(road_length / dash_spacing)
	var lane_offsets: Array[float] = [-road_width * 0.25, 0.0, road_width * 0.25]

	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = count_per_lane * lane_offsets.size()

	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.24, 0.04, 4.2)
	var dash_mat := StandardMaterial3D.new()
	dash_mat.albedo_color = Color(0.95, 0.95, 0.95)
	dash_mat.roughness = 0.75
	dash_mesh.material = dash_mat
	mm.mesh = dash_mesh

	var idx := 0
	var start_z := -road_length * 0.5 + 6.0
	for lx in lane_offsets:
		for i in range(count_per_lane):
			var t := Transform3D(Basis.IDENTITY, Vector3(lx, 0.02, start_z + i * dash_spacing))
			mm.set_instance_transform(idx, t)
			idx += 1

	mmi.multimesh = mm
	add_child(mmi)

func _build_suramadu_pylons(mat: StandardMaterial3D) -> void:
	var pylon_zs: Array[float] = [-360.0, 0.0, 360.0]
	for pz in pylon_zs:
		for side in [-1.0, 1.0]:
			var tower := MeshInstance3D.new()
			var t_box := BoxMesh.new()
			t_box.size = Vector3(2.4, 72.0, 3.2)
			tower.mesh = t_box
			tower.position = Vector3(side * (road_width * 0.5 + 2.0), 22.0, pz)
			tower.material_override = mat
			add_child(tower)

		var beam := MeshInstance3D.new()
		var beam_box := BoxMesh.new()
		beam_box.size = Vector3(road_width + 6.4, 2.2, 2.8)
		beam.mesh = beam_box
		beam.position = Vector3(0.0, 48.0, pz)
		beam.material_override = mat
		add_child(beam)

func _build_madura_sandbox() -> void:
	# Area dataran luas Pulau Madura untuk mode sandbox
	var island_size := Vector2(1200.0, 1200.0)
	var ground := StaticBody3D.new()
	ground.name = "MaduraIslandGround"
	add_child(ground)

	var g_mesh := MeshInstance3D.new()
	var g_box := BoxMesh.new()
	g_box.size = Vector3(island_size.x, 1.0, island_size.y)
	g_mesh.mesh = g_box
	g_mesh.position = Vector3(0.0, -0.5, 0.0)
	g_mesh.material_override = _make_asphalt_material(Vector3(120.0, 120.0, 1.0))
	ground.add_child(g_mesh)

	var g_col := CollisionShape3D.new()
	var g_shape := BoxShape3D.new()
	g_shape.size = g_box.size
	g_col.shape = g_shape
	g_col.position = g_mesh.position
	ground.add_child(g_col)

	# Area rumput / bukit sederhana di tepi pulau
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.22, 0.42, 0.2)
	grass_mat.roughness = 0.95

	var ring_offsets: Array[Vector3] = [
		Vector3(0.0, 0.2, 480.0),
		Vector3(0.0, 0.2, -480.0),
		Vector3(480.0, 0.2, 0.0),
		Vector3(-480.0, 0.2, 0.0),
	]
	for pos in ring_offsets:
		var patch := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(240.0, 2.0, 240.0)
		patch.mesh = p_box
		patch.position = pos
		patch.material_override = grass_mat
		add_child(patch)
