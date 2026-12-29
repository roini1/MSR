extends Node3D

@export var road_length := 600.0
@export var road_width := 18.0
@export var lamp_spacing := 36.0

func _ready() -> void:
	_setup_environment()
	_setup_moonlight()
	_build_road()
	_build_guardrails()
	_build_streetlamps()
	_build_suramadu_pylons()
	_build_water()
	_setup_reflection_probe()

func _setup_environment() -> void:
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.06, 0.1, 0.24)
	sky_mat.sky_horizon_color = Color(0.22, 0.28, 0.45)
	sky_mat.ground_bottom_color = Color(0.04, 0.06, 0.12)
	sky_mat.ground_horizon_color = Color(0.14, 0.18, 0.32)

	var sky := Sky.new()
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.35
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.45, 0.65)
	env.ambient_light_energy = 0.9

	# Glow secukupnya agar tidak silau
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

func _setup_moonlight() -> void:
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.72, 0.82, 1.0)
	moon.light_energy = 1.45
	moon.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	moon.shadow_enabled = false
	add_child(moon)

func _build_road() -> void:
	var body := StaticBody3D.new()
	var mesh_inst := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(road_width, road_length)
	plane.subdivide_depth = 30
	mesh_inst.mesh = plane

	var shader := load("res://shaders/wet_asphalt.gdshader")
	if shader:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("uv_scale", road_length / 10.0)
		mat.set_shader_parameter("asphalt_color", Color(0.16, 0.17, 0.2, 1.0))
		mat.set_shader_parameter("wetness", 0.72)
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
	rail_mat.albedo_color = Color(0.55, 0.58, 0.65)
	rail_mat.metallic = 0.5
	rail_mat.roughness = 0.4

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
	pole_mat.albedo_color = Color(0.35, 0.38, 0.45)
	pole_mat.metallic = 0.6

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(1.0, 0.88, 0.62)
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color(1.0, 0.82, 0.48)
	bulb_mat.emission_energy_multiplier = 3.2

	var z := -road_length * 0.5 + 20.0
	var idx := 0
	while z < road_length * 0.5 - 20.0:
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

			if idx % 2 == 0:
				var light := OmniLight3D.new()
				light.light_color = Color(1.0, 0.82, 0.52)
				light.light_energy = 3.0
				light.omni_range = 30.0
				light.position = bulb.position + Vector3(0.0, -0.3, 0.0)
				add_child(light)
		z += lamp_spacing
		idx += 1

func _build_suramadu_pylons() -> void:
	var pylon_mat := StandardMaterial3D.new()
	pylon_mat.albedo_color = Color(0.88, 0.9, 0.95)
	pylon_mat.roughness = 0.5

	var neon_mat := StandardMaterial3D.new()
	neon_mat.albedo_color = Color(1.0, 0.2, 0.25)
	neon_mat.emission_enabled = true
	neon_mat.emission = Color(1.0, 0.15, 0.2)
	neon_mat.emission_energy_multiplier = 2.8

	for pz in [-120.0, 120.0]:
		for side in [-1.0, 1.0]:
			var tower := MeshInstance3D.new()
			var t_mesh := BoxMesh.new()
			t_mesh.size = Vector3(2.2, 48.0, 2.8)
			tower.mesh = t_mesh
			tower.material_override = pylon_mat
			tower.position = Vector3(side * (road_width * 0.5 + 2.2), 20.0, pz)
			add_child(tower)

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
	mat.albedo_color = Color(0.04, 0.08, 0.18)
	mat.roughness = 0.15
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
