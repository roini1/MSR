extends Node3D

@export var road_length := 600.0
@export var road_width := 18.0
@export var lamp_spacing := 28.0

func _ready() -> void:
	_setup_environment()
	_build_road()
	_build_guardrails()
	_build_streetlamps()
	_build_suramadu_pylons()
	_build_water()
	_setup_reflection_probe()

func _setup_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.025, 0.07)
	sky_mat.sky_horizon_color = Color(0.06, 0.08, 0.16)
	sky_mat.ground_bottom_color = Color(0.01, 0.015, 0.03)
	sky_mat.ground_horizon_color = Color(0.04, 0.06, 0.12)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.35

	# Bloom / Glow agar lampu jembatan, lampu rem, & underglow berpendar
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_bloom = 0.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _build_road() -> void:
	var body := StaticBody3D.new()
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(road_width, road_length)
	mesh_inst.mesh = plane

	var shader := load("res://shaders/wet_asphalt.gdshader")
	if shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("uv_scale", road_length / 10.0)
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
	rail_mat.albedo_color = Color(0.28, 0.3, 0.35)
	rail_mat.metallic = 0.7
	rail_mat.roughness = 0.35

	for side in [-1.0, 1.0]:
		var body := StaticBody3D.new()
		var mesh_inst := MeshInstance3D.new()
		var box_mesh := BoxMesh.new()
		box_mesh.size = Vector3(0.4, 1.1, road_length)
		mesh_inst.mesh = box_mesh
		mesh_inst.material_override = rail_mat

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = box_mesh.size
		col.shape = box

		body.position = Vector3(side * (road_width * 0.5 + 0.2), 0.55, 0.0)
		body.add_child(mesh_inst)
		body.add_child(col)
		add_child(body)

func _build_streetlamps() -> void:
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.15, 0.16, 0.2)
	pole_mat.metallic = 0.8

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.82, 0.55)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.75, 0.4)
	bulb_mat.emission_energy_multiplier = 4.5

	var z := -road_length * 0.5 + 15.0
	while z < road_length * 0.5 - 15.0:
		for side in [-1.0, 1.0]:
			var pole := MeshInstance3D.new()
			var p_mesh := CylinderMesh.new()
			p_mesh.top_radius = 0.09
			p_mesh.bottom_radius = 0.13
			p_mesh.height = 7.5
			pole.mesh = p_mesh
			pole.material_override = pole_mat
			pole.position = Vector3(side * (road_width * 0.5 + 0.5), 3.75, z)
			add_child(pole)

			var bulb := MeshInstance3D.new()
			var b_mesh := BoxMesh.new()
			b_mesh.size = Vector3(1.2, 0.15, 0.35)
			bulb.mesh = b_mesh
			bulb.material_override = bulb_mat
			bulb.position = Vector3(side * (road_width * 0.5 - 0.6), 7.5, z)
			add_child(bulb)

			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.78, 0.48)
			light.light_energy = 2.6
			light.omni_range = 24.0
			light.position = bulb.position + Vector3(0.0, -0.3, 0.0)
			add_child(light)
		z += lamp_spacing

func _build_suramadu_pylons() -> void:
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.85, 0.88, 0.92)
	pylon_mat.roughness = 0.5

	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = Color(1.0, 0.2, 0.25)
	neon_mat.emission_enabled = true
	neon_mat.emission = Color(1.0, 0.15, 0.2)
	neon_mat.emission_energy_multiplier = 3.5

	for pz in [-120.0, 120.0]:
		for side in [-1.0, 1.0]:
			var tower := MeshInstance3D.new()
			var t_mesh := BoxMesh.new()
			t_mesh.size = Vector3(2.2, 48.0, 2.8)
			tower.mesh = t_mesh
			tower.material_override = pylon_mat
			tower.position = Vector3(side * (road_width * 0.5 + 2.2), 20.0, pz)
			add_child(tower)

		# Palang atas khas Suramadu + lampu aksen merah
		var beam := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(road_width + 6.6, 2.5, 2.4)
		beam.mesh = b_mesh
		beam.material_override = neon_mat
		beam.position = Vector3(0.0, 36.0, pz)
		add_child(beam)

func _build_water() -> void:
	var water := MeshInstance3D.new()
	var w_mesh := PlaneMesh.new()
	w_mesh.size = Vector2(900.0, 900.0)
	water.mesh = w_mesh
	water.position.y = -12.0

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.015, 0.03, 0.06)
	mat.roughness = 0.12
	mat.metallic = 0.65
	water.material_override = mat
	add_child(water)

func _setup_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.size = Vector3(road_width + 16.0, 24.0, road_length)
	probe.position = Vector3(0.0, 6.0, 0.0)
	probe.intensity = 1.15
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)
