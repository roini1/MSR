extends Node3D

@export var road_length := 800.0
@export var road_width := 19.0
@export var lamp_spacing := 32.0

func _ready() -> void:
	_setup_environment()
	_setup_sunlight()
	_build_road()
	_build_lane_markings()
	_build_guardrails()
	_build_streetlamps()
	_build_suramadu_pylons_with_cables()
	_spawn_ai_rivals()
	_build_water()
	_setup_reflection_probe()

func _load_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D

func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()

	# Tetap baca night_sky.hdr agar file HDRI yang sudah di-upload tidak perlu di-rename
	var hdri_tex := _load_texture("res://assets/env/night_sky.hdr")
	if hdri_tex != null:
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = hdri_tex
		pano.energy_multiplier = 0.85
		sky.sky_material = pano
	else:
		var sky_mat := ProceduralSkyMaterial.new()
		sky_mat.sky_top_color = Color(0.24, 0.48, 0.85)
		sky_mat.sky_horizon_color = Color(0.68, 0.8, 0.94)
		sky_mat.ground_bottom_color = Color(0.18, 0.28, 0.4)
		sky_mat.ground_horizon_color = Color(0.62, 0.74, 0.86)
		sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.65

	# Kabut cakrawala tipis supaya ujung jembatan dan laut menyatu ke langit
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.8, 0.92)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.25

	# Ambang HDR dinaikkan agar langit terang dan beton putih tidak silau (white-out)
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.5
	env.glow_intensity = 0.25
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_sunlight() -> void:
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.rotation_degrees = Vector3(-40.0, -35.0, 0.0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)

func _build_road() -> void:
	var body := StaticBody3D.new()
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(road_width, road_length)
	plane.subdivide_depth = 40
	mesh_inst.mesh = plane

	var albedo_tex := _load_texture("res://assets/textures/asphalt_albedo.jpg")
	if albedo_tex != null:
		var pbr := StandardMaterial3D.new()
		pbr.albedo_texture = albedo_tex
		pbr.albedo_color = Color(0.85, 0.85, 0.85)
		var normal_tex := _load_texture("res://assets/textures/asphalt_normal.jpg")
		if normal_tex != null:
			pbr.normal_enabled = true
			pbr.normal_texture = normal_tex
			pbr.normal_scale = 0.85
		var rough_tex := _load_texture("res://assets/textures/asphalt_roughness.jpg")
		if rough_tex != null:
			pbr.roughness_texture = rough_tex
			pbr.roughness = 0.95
		else:
			pbr.roughness = 0.78
		pbr.uv1_scale = Vector3(road_width / 6.0, road_length / 6.0, 1.0)
		mesh_inst.material_override = pbr
	else:
		# Fallback abu-abu matte jika tekstur aspal belum ter-import
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.24, 0.25, 0.27)
		fallback.roughness = 0.88
		fallback.metallic = 0.05
		mesh_inst.material_override = fallback

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(road_width, 0.5, road_length)
	col.shape = box
	col.position.y = -0.25

	body.add_child(mesh_inst)
	body.add_child(col)
	add_child(body)

func _build_lane_markings() -> void:
	var line_mat := StandardMaterial3D.new()
	line_mat.albedo_color = Color(0.92, 0.92, 0.9)
	line_mat.roughness = 0.7

	# Garis tepi putih solid
	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var edge := MeshInstance3D.new()
		var edge_mesh := BoxMesh.new()
		edge_mesh.size = Vector3(0.18, 0.01, road_length)
		edge.mesh = edge_mesh
		edge.material_override = line_mat
		edge.position = Vector3(side * (road_width * 0.5 - 0.8), 0.02, 0.0)
		add_child(edge)

	# Garis putus-putus pembagi 4 lajur (1 draw call lewat MultiMesh)
	var dash_mesh := BoxMesh.new()
	dash_mesh.size = Vector3(0.15, 0.01, 4.5)

	var divider_xs: Array[float] = [-4.35, 0.0, 4.35]
	var step := 12.0
	var z_list: Array[float] = []
	var z := -road_length * 0.5 + 8.0
	while z < road_length * 0.5 - 8.0:
		z_list.append(z)
		z += step

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dash_mesh
	mm.instance_count = z_list.size() * divider_xs.size()

	var idx := 0
	for dx in divider_xs:
		for dz in z_list:
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, Vector3(dx, 0.02, dz)))
			idx += 1

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = line_mat
	add_child(mmi)

func _build_guardrails() -> void:
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.66, 0.68, 0.71)
	rail_mat.metallic = 0.35
	rail_mat.roughness = 0.6

	var sides: Array[float] = [-1.0, 1.0]
	for side in sides:
		var body := StaticBody3D.new()
		var mesh_inst := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3(0.45, 1.15, road_length)
		mesh_inst.mesh = box_mesh
		mesh_inst.material_override = rail_mat

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = box_mesh.size
		col.shape = box

		body.position = Vector3(side * (road_width * 0.5 + 0.25), 0.55, 0.0)
		body.add_child(mesh_inst)
		body.add_child(col)
		add_child(body)

func _build_streetlamps() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.55, 0.58, 0.62)
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.45

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(0.88, 0.9, 0.92)
	bulb_mat.roughness = 0.25

	var sides: Array[float] = [-1.0, 1.0]
	var z := -road_length * 0.5 + 15.0
	while z < road_length * 0.5 - 15.0:
		for side in sides:
			var pole := MeshInstance3D.new()
			var p_mesh := CylinderMesh.new()
			p_mesh.top_radius = 0.1
			p_mesh.bottom_radius = 0.15
			p_mesh.height = 8.0
			pole.mesh = p_mesh
			pole.material_override = pole_mat
			pole.position = Vector3(side * (road_width * 0.5 + 0.6), 4.0, z)
			add_child(pole)

			var bulb := MeshInstance3D.new()
			var b_mesh := BoxMesh.new()
			b_mesh.size = Vector3(1.3, 0.15, 0.35)
			bulb.mesh = b_mesh
			bulb.material_override = bulb_mat
			bulb.position = Vector3(side * (road_width * 0.5 - 0.5), 8.0, z)
			add_child(bulb)
		z += lamp_spacing

func _build_suramadu_pylons_with_cables() -> void:
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.84, 0.85, 0.86)
	pylon_mat.roughness = 0.78

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.75, 0.77, 0.8)
	cable_mat.metallic = 0.5
	cable_mat.roughness = 0.42

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.8, 0.82, 0.84)
	beam_mat.roughness = 0.75

	var z_positions: Array[float] = [-160.0, 160.0]
	var sides: Array[float] = [-1.0, 1.0]
	var dirs: Array[float] = [-1.0, 1.0]

	for pz in z_positions:
		for side in sides:
			var tower := MeshInstance3D.new()
			var t_mesh := BoxMesh.new()
			t_mesh.size = Vector3(2.5, 52.0, 3.2)
			tower.mesh = t_mesh
			tower.material_override = pylon_mat
			tower.position = Vector3(side * (road_width * 0.5 + 2.5), 23.0, pz)
			add_child(tower)

			for i in range(8):
				var cable_z_offset := (i + 1) * 12.0
				var top_y := 22.0 + i * 3.5
				var x_pos := side * (road_width * 0.5 + 1.2)
				for dir in dirs:
					var start_pt := Vector3(x_pos, 0.5, pz + dir * cable_z_offset)
					var end_pt := Vector3(x_pos, top_y, pz)
					var mid_pt := (start_pt + end_pt) * 0.5

					var cable := MeshInstance3D.new()
					var c_mesh := CylinderMesh.new()
					c_mesh.top_radius = 0.06
					c_mesh.bottom_radius = 0.06
					c_mesh.height = start_pt.distance_to(end_pt)
					cable.mesh = c_mesh
					cable.material_override = cable_mat
					cable.position = mid_pt
					add_child(cable)
					cable.look_at(end_pt, Vector3.UP)
					cable.rotate_object_local(Vector3.RIGHT, PI * 0.5)

		var beam := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(road_width + 7.0, 2.8, 2.5)
		beam.mesh = b_mesh
		beam.material_override = beam_mat
		beam.position = Vector3(0.0, 38.0, pz)
		add_child(beam)

func _spawn_ai_rivals() -> void:
	var ai_colors: Array[Color] = [
		Color(0.85, 0.12, 0.15),
		Color(0.12, 0.3, 0.8),
		Color(0.9, 0.5, 0.08)
	]
	var positions: Array[Vector3] = [
		Vector3(-4.5, 0.5, -200.0),
		Vector3(0.0, 0.5, -185.0),
		Vector3(4.5, 0.5, -170.0)
	]
	var tail_xs: Array[float] = [-0.65, 0.65]

	for i in range(3):
		var ai_car := Node3D.new()
		ai_car.name = "RivalAI_" + str(i + 1)
		ai_car.position = positions[i]

		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = ai_colors[i]
		body_mat.metallic = 0.78
		body_mat.roughness = 0.22

		var mesh := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(1.95, 0.95, 4.3)
		mesh.mesh = b_mesh
		mesh.material_override = body_mat
		ai_car.add_child(mesh)

		var tail_mat := StandardMaterial3D.new()
		tail_mat.albedo_color = Color(0.85, 0.08, 0.08)
		tail_mat.emission_enabled = true
		tail_mat.emission = Color(0.9, 0.05, 0.05)
		tail_mat.emission_energy_multiplier = 0.8
		for sx in tail_xs:
			var tail := MeshInstance3D.new()
			var t_mesh := BoxMesh.new()
			t_mesh.size = Vector3(0.35, 0.12, 0.06)
			tail.mesh = t_mesh
			tail.material_override = tail_mat
			tail.position = Vector3(sx, 0.15, -2.16)
			ai_car.add_child(tail)

		add_child(ai_car)

func _build_water() -> void:
	var water := MeshInstance3D.new()
	var w_mesh := PlaneMesh.new()
	w_mesh.size = Vector2(1400.0, 1400.0)
	water.mesh = w_mesh
	water.position.y = -12.0

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.24, 0.36)
	mat.roughness = 0.18
	mat.metallic = 0.25
	water.material_override = mat
	add_child(water)

func _setup_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(road_width + 16.0, 24.0, road_length)
	probe.position = Vector3(0.0, 6.0, 0.0)
	probe.intensity = 0.4
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
