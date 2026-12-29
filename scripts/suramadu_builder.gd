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
		var box_mesh := BoxMesh
