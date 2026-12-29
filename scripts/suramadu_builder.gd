extends Node3D

@export var deck_length: float = 1200.0
@export var deck_width: float = 24.0
@export var deck_thickness: float = 2.0
@export var pylon_height: float = 95.0
@export var pylon_offset_z: float = 180.0
@export var cable_count_per_side: int = 12
@export var light_spacing: float = 28.0

# Opsional: seret file tekstur Poly Haven ke sini lewat Inspector
@export var asphalt_albedo: Texture2D
@export var asphalt_normal: Texture2D
@export var asphalt_roughness: Texture2D

var mat_concrete: StandardMaterial3D
var mat_asphalt: StandardMaterial3D
var mat_cable: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_lamp: StandardMaterial3D

func _ready() -> void:
	_setup_environment_and_lighting()
	_init_pbr_materials()
	_build_water()
	_build_deck()
	_build_median_and_rails()
	_build_pylon(Vector3(0, 0, -pylon_offset_z))
	_build_pylon(Vector3(0, 0, pylon_offset_z))
	_build_lights()

func _setup_environment_and_lighting() -> void:
	var env := Environment.new()

	# Langit cerah / golden hour tipis khas CarX Street
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.18, 0.42, 0.78)
	sky_mat.sky_horizon_color = Color(0.76, 0.85, 0.94)
	sky_mat.ground_bottom_color = Color(0.08, 0.16, 0.24)
	sky_mat.ground_horizon_color = Color(0.55, 0.68, 0.80)
	sky_mat.sun_angle_max = 32.0

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	# Color Grading & Tonemapping (ACES bikin kontras mobil & aspal jauh lebih sinematik)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.18

	# Emissive Bloom / Glow (untuk lampu jalan & lampu mobil)
	env.glow_enabled = true
	env.glow_intensity = 0.85
	env.glow_strength = 1.05
	env.glow_bloom = 0.22
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.1

	# Volumetric Light / Fog (catatan: di renderer Mobile/Compatibility, volumetric_fog otomatis diabaikan; fog tipis di bawah jadi fallback)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0045
	env.volumetric_fog_albedo = Color(0.84, 0.90, 0.98)
	env.volumetric_fog_anisotropy = 0.65
	env.volumetric_fog_length = 260.0

	# Fog jarak jauh (tipis supaya menara Suramadu tetap tegas)
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.83, 0.94)
	env.fog_density = 0.0011
	env.fog_aerial_perspective = 0.45

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Matahari utama dengan bayangan tajam
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)

func _init_pbr_materials() -> void:
	# Aspal PBR
	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.22, 0.23, 0.25)
	mat_asphalt.roughness = 0.62
	mat_asphalt.metallic = 0.08
	mat_asphalt.uv1_scale = Vector3(6.0, 120.0, 1.0)
	if asphalt_albedo:
		mat_asphalt.albedo_texture = asphalt_albedo
	if asphalt_normal:
		mat_asphalt.normal_enabled = true
		mat_asphalt.normal_texture = asphalt_normal
		mat_asphalt.normal_scale = 1.1
	if asphalt_roughness:
		mat_asphalt.roughness_texture = asphalt_roughness

	# Beton Menara PBR (pakai noise halus biar tidak polos)
	var concrete_noise := FastNoiseLite.new()
	concrete_noise.frequency = 0.04
	var concrete_tex := NoiseTexture2D.new()
	concrete_tex.noise = concrete_noise
	concrete_tex.seamless = true

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.84, 0.86, 0.88)
	mat_concrete.albedo_texture = concrete_tex
	mat_concrete.roughness = 0.82
	mat_concrete.uv1_triplanar = true

	# Kabel Baja PBR
	mat_cable = StandardMaterial3D.new()
	mat_cable.albedo_color = Color(0.92, 0.94, 0.97)
	mat_cable.metallic = 0.72
	mat_cable.roughness = 0.28

	# Besi Railing & Tiang Lampu PBR
	mat_metal = StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.58, 0.62, 0.68)
	mat_metal.metallic = 0.85
	mat_metal.roughness = 0.32

	# Air Laut PBR
	mat_water = StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.04, 0.24, 0.42)
	mat_water.roughness = 0.14
	mat_water.metallic = 0.35

	# Lampu Jalan Emissive (memicu Glow/Bloom)
	mat_lamp = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.84)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.88, 0.62)
	mat_lamp.emission_energy_multiplier = 4.2

func _build_water() -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	water.mesh = plane
	water.material_override = mat_water
	water.position = Vector3(0, -18.0, 0)
	add_child(water)

func _build_deck() -> void:
	var body := StaticBody3D.new()
	add_child(body)

	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(deck_width, deck_thickness, deck_length)
	mesh_inst.mesh = box
	mesh_inst.material_override = mat_asphalt
	mesh_inst.position = Vector3(0, -deck_thickness * 0.5, 0)
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = mesh_inst.position
	body.add_child(col)

func _build_median_and_rails() -> void:
	_add_box(Vector3(0.6, 0.7, deck_length), Vector3(0, 0.35, 0), mat_concrete)
	var edge_x := deck_width * 0.5
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.9, 1.0, deck_length), Vector3(side * (edge_x - 0.45), 0.5, 0), mat_concrete)
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.45, 0), mat_metal)
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.18, 0), mat_metal)

func _build_pylon(center: Vector3) -> void:
	var pylon := Node3D.new()
	pylon.position = center
	add_child(pylon)

	var half_span := deck_width * 0.5 + 1.4
	var base_y := -18.0
	var top_y := pylon_height

	for side in [-1.0, 1.0]:
		var leg_x: float = side * half_span
		var leg_h: float = top_y - base_y
		var leg := MeshInstance3D.new()
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(3.4, leg_h, 4.2)
		leg.mesh = leg_mesh
		leg.material_override = mat_concrete
		leg.position = Vector3(leg_x, base_y + leg_h * 0.5, 0)
		pylon.add_child(leg)

		var pier := MeshInstance3D.new()
		var pier_mesh := BoxMesh.new()
		pier_mesh.size = Vector3(7.0, 10.0, 12.0)
		pier.mesh = pier_mesh
		pier.material_override = mat_concrete
		pier.position = Vector3(leg_x, base_y + 4.0, 0)
		pylon.add_child(pier)

	var span_w := half_span * 2.0 + 3.0
	for beam_y in [-4.0, top_y * 0.52, top_y - 6.0]:
		var beam := MeshInstance3D.new()
		var b_mesh := BoxMesh.new()
		b_mesh.size = Vector3(span_w, 3.2, 3.0)
		beam.mesh = b_mesh
		beam.material_override = mat_concrete
		beam.position = Vector3(0, beam_y, 0)
		pylon.add_child(beam)

	var edge_x := deck_width * 0.5 - 0.5
	for side in [-1.0, 1.0]:
		var tower_x: float = side * half_span
		var deck_x: float = side * edge_x
		for dir in [-1.0, 1.0]:
			for i in range(cable_count_per_side):
				var t := float(i) / float(max(1, cable_count_per_side - 1))
				var anchor_top := Vector3(tower_x, lerp(top_y * 0.56, top_y - 4.0, t), 0)
				var anchor_bot := Vector3(deck_x, 0.8, dir * lerp(22.0, 145.0, t))
				_add_cable(pylon, anchor_top, anchor_bot, 0.12)

func _add_cable(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var diff := b - a
	var length := diff.length()
	if length < 0.01:
		return
	var mesh_inst := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 6
	mesh_inst.mesh = cyl
	mesh_inst.material_override = mat_cable
	var mid := (a + b) * 0.5
	mesh_inst.position = mid
	mesh_inst.look_at_from_position(mid, b, Vector3.UP)
	mesh_inst.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	parent.add_child(mesh_inst)

func _build_lights() -> void:
	var half_len := deck_length * 0.5 - 20.0
	var edge_x := deck_width * 0.5 - 0.5
	var z := -half_len
	while z <= half_len:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.18, 6.5, 0.18), Vector3(side * edge_x, 3.25, z), mat_metal)
			_add_box(Vector3(1.8, 0.14, 0.14), Vector3(side * (edge_x - 0.9), 6.45, z), mat_metal)
			_add_box(Vector3(0.6, 0.16, 0.28), Vector3(side * (edge_x - 1.6), 6.32, z), mat_lamp)
		z += light_spacing

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
