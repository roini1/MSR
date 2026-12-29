extends Node3D

@export var road_length := 800.0
@export var road_width := 19.0
@export var lamp_spacing := 32.0

func _ready() -> void:
	_setup_environment()
	_setup_moonlight()
	_build_road()
	_build_guardrails()
	_build_streetlamps()
	_build_suramadu_pylons_with_cables()
	_spawn_ai_rivals()
	_build_water()
	_setup_reflection_probe()

func _setup_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.07, 0.18)
	sky_mat.sky_horizon_color = Color(0.14, 0.18, 0.32)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.08)
	sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.22)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.32, 0.52)
	env.ambient_light_energy = 0.85

	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.22
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_moonlight() -> void:
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.68, 0.78, 1.0)
	moon.light_energy = 1.2
	moon.rotation_degrees = Vector3(-45.0, -40.0, 0.0)
	add_child(moon)

func _build_road() -> void:
	var body := StaticBody3D.new()
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(road_width, road_length)
	plane.subdivide_depth = 40
	mesh_inst.mesh = plane

	var shader := load("res://shaders/wet_asphalt.gdshader")
	if shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("uv_scale", road_length / 10.0)
		mat.set_shader_parameter("asphalt_color", Color(0.14, 0.15, 0.18, 1.0))
		mat.set_shader_parameter("wetness", 0.75)
		mesh_inst.material_override = mat

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(road_width, 0.5, road_length)
	col.shape = box
	col.position.y = -0.25

	body.add_child(mesh_inst)
	body.add_child(col)
	add_child(body)

func _build_guardrails() -> void:
	var rail_mat := StandardMaterial3D.new()
	rail_mat.albedo_color = Color(0.5, 0.52, 0.58)
	rail_mat.metallic = 0.6
	rail_mat.roughness = 0.35

	for side in [-1.0, 1.0]:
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
	pole_mat.albedo_color = Color(0.3, 0.32, 0.38)
	pole_mat.metallic = 0.7

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.85, 0.58)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.8, 0.45)
	bulb_mat.emission_energy_multiplier = 3.5

	var z := -road_length * 0.5 + 15.0
	while z < road_length * 0.5 - 15.0:
		for side in [-1.0, 1.0]:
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

			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.82, 0.55)
			light.light_energy = 2.8
			light.omni_range = 28.0
			light.position = bulb.position + Vector3(0.0, -0.3, 0.0)
			add_child(light)
		z += lamp_spacing

func _build_suramadu_pylons_with_cables() -> void:
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.85, 0.88, 0.92)
	pylon_mat.roughness = 0.45

	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.95, 0.4, 0.1) # Glowing stayed cables
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.85, 0.35, 0.1)
	cable_mat.emission_energy_multiplier = 2.0

	var neon_beam_mat := StandardMaterial3D.new()
	neon_beam_mat.albedo_color = Color(1.0, 0.15, 0.22)
	neon_beam_mat.emission_enabled = true
	neon_beam_mat.emission = Color(1.0, 0.1, 0.15)
	neon_beam_mat.emission_energy_multiplier = 3.2

	# Dua menara Suramadu
	for pz in [-160.0, 160.0]:
		for side in [-1.0, 1.0]:
			var tower := MeshInstance3D.new()
			var t_mesh := BoxMesh.new()
			t_mesh.size = Vector3(2.5, 52.0, 3.2)
			tower.mesh = t_mesh
			tower.material_override = pylon_mat
			tower.position = Vector3(side * (road_width * 0.5 + 2.5), 23.0, pz)
			add_child(tower)

			# Kabel gantung diagonal (stayed cables)
			for i in range(8):
				var cable_z_offset := (i + 1) * 12.0
				for dir in [-1.0, 1.0]:
					var cable := MeshInstance3D.new()
					var c_mesh := CylinderMesh.new()
					c_mesh.top_radius = 0.06
					c_mesh.bottom_radius = 0.06
					c_mesh.height = sqrt(pow(22.0 + i * 3.5, 2) + pow(cable_z_offset, 2))
					cable.mesh = c_mesh
					cable.material_override = cable_mat

					var cable_anchor_z = pz + dir * cable_z_offset
					cable.position = Vector3(side * (road_width * 0.4), (20.0 + i * 3.0) / 2.0, (pz + cable_anchor_z) / 2.0)
					cable.look_at(Vector3(side * (road_width * 0.4), 22.0 + i * 3.5, pz))
					add_child(cable)

		# Balok silang khas Suramadu
		var beam := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(road_width + 7.0, 2.8, 2.5)
		beam.mesh = b_mesh
		beam.material_override = neon_beam_mat
		beam.position = Vector3(0.0, 38.0, pz)
		add_child(beam)

func _spawn_ai_rivals() -> void:
	var ai_colors := [
		Color(0.85, 0.1, 0.15),  # Rival Merah
		Color(0.1, 0.25, 0.75),  # Rival Biru
		Color(0.88, 0.45, 0.05)  # Rival Oranye
	]
	var positions := [
		Vector3(-4.5, 0.5, -200.0),
		Vector3(0.0, 0.5, -185.0),
		Vector3(4.5, 0.5, -170.0)
	]

	for i in range(3):
		var ai_car := Node3D.new()
		ai_car.name = "RivalAI_" + str(i + 1)
		ai_car.position = positions[i]

		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = ai_colors[i]
		body_mat.metallic = 0.85
		body_mat.roughness = 0.2

		var mesh := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(1.95, 0.95, 4.3)
		mesh.mesh = b_mesh
		mesh.material_override = body_mat
		ai_car.add_child(mesh)

		# Lampu belakang AI
		var tail_mat := StandardMaterial3D.new()
		tail_mat.albedo_color = Color(1, 0, 0)
		tail_mat.emission_enabled = true
		tail_mat.emission = Color(1, 0, 0)
		tail_mat.emission_energy_multiplier = 3.0
		for sx in [-0.65, 0.65]:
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
	mat.albedo_color = Color(0.03, 0.06, 0.15)
	mat.roughness = 0.16
	mat.metallic = 0.6
	water.material_override = mat
	add_child(water)

func _setup_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(road_width + 16.0, 24.0, road_length)
	probe.position = Vector3(0.0, 6.0, 0.0)
	probe.intensity = 1.25
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
