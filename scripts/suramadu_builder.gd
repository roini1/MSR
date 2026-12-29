extends Node3D

@export var deck_length: float = 1200.0
@export var deck_width: float = 24.0
@export var deck_thickness: float = 2.0
@export var pylon_height: float = 95.0
@export var pylon_offset_z: float = 180.0
@export var cable_count_per_side: int = 12
@export var light_spacing: float = 28.0

@export var asphalt_albedo: Texture2D
@export var asphalt_normal: Texture2D
@export var asphalt_roughness: Texture2D

var mat_concrete: StandardMaterial3D
var mat_asphalt: StandardMaterial3D
var mat_cable: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_lamp: StandardMaterial3D
var mat_city_light: StandardMaterial3D

func _ready() -> void:
	_setup_night_environment()
	_init_pbr_materials()
	_build_water()
	_build_deck()
	_build_median_and_rails()
	_build_pylon(Vector3(0.0, 0.0, -pylon_offset_z))
	_build_pylon(Vector3(0.0, 0.0, pylon_offset_z))
	_build_lights()
	_build_distant_city_lights()

func _setup_night_environment() -> void:
	var env: Environment = Environment.new()

	var sky_mat: ProceduralSkyMaterial = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.02, 0.04, 0.09)
	sky_mat.sky_horizon_color = Color(0.09, 0.14, 0.24)
	sky_mat.ground_bottom_color = Color(0.01, 0.02, 0.05)
	sky_mat.ground_horizon_color = Color(0.06, 0.10, 0.18)

	var sky: Sky = Sky.new()
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.26, 0.42)
	env.ambient_light_energy = 0.75

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.15
	env.adjustment_saturation = 1.22

	env.glow_enabled = true
	env.glow_intensity = 1.0
	env.glow_strength = 1.1
	env.glow_bloom = 0.25
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 0.9

	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.11, 0.20)
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.5

	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var moon: DirectionalLight3D = DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	moon.light_color = Color(0.58, 0.72, 1.0)
	moon.light_energy = 0.65
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 140.0
	add_child(moon)

func _init_pbr_materials() -> void:
	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.09, 0.10, 0.12)
	mat_asphalt.roughness = 0.20
	mat_asphalt.metallic = 0.35
	mat_asphalt.uv1_scale = Vector3(6.0, 120.0, 1.0)
	if asphalt_albedo:
		mat_asphalt.albedo_texture = asphalt_albedo
	if asphalt_normal:
		mat_asphalt.normal_enabled = true
		mat_asphalt.normal_texture = asphalt_normal
		mat_asphalt.normal_scale = 0.8
	if asphalt_roughness:
		mat_asphalt.roughness_texture = asphalt_roughness

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.38, 0.42, 0.48)
	mat_concrete.roughness = 0.75

	mat_cable = StandardMaterial3D.new()
	mat_cable.albedo_color = Color(0.65, 0.22, 0.24)
	mat_cable.metallic = 0.55
	mat_cable.roughness = 0.35
	mat_cable.emission_enabled = true
	mat_cable.emission = Color(0.55, 0.14, 0.16)
	mat_cable.emission_energy_multiplier = 0.45

	mat_metal = StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.32, 0.36, 0.42)
	mat_metal.metallic = 0.8
	mat_metal.roughness = 0.3

	mat_water = StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.02, 0.06, 0.14)
	mat_water.roughness = 0.12
	mat_water.metallic = 0.5

	mat_lamp = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.90, 0.65)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.78, 0.42)
	mat_lamp.emission_energy_multiplier = 5.5

	mat_city_light = StandardMaterial3D.new()
	mat_city_light.albedo_color = Color(1.0, 0.85, 0.55)
	mat_city_light.emission_enabled = true
	mat_city_light.emission = Color(1.0, 0.78, 0.40)
	mat_city_light.emission_energy_multiplier = 4.0

func _build_water() -> void:
	var water: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(3000.0, 3000.0)
	water.mesh = plane
	water.material_override = mat_water
	water.position = Vector3(0.0, -18.0, 0.0)
	add_child(water)

func _build_deck() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	add_child(body)

	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(deck_width, deck_thickness, deck_length)
	mesh_inst.mesh = box
	mesh_inst.material_override = mat_asphalt
	mesh_inst.position = Vector3(0.0, -deck_thickness * 0.5, 0.0)
	body.add_child(mesh_inst)

	var col: CollisionShape3D = CollisionShape3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = mesh_inst.position
	body.add_child(col)

func _build_median_and_rails() -> void:
	_add_box(Vector3(0.6, 0.7, deck_length), Vector3(0.0, 0.35, 0.0), mat_concrete)
	var edge_x: float = deck_width * 0.5
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.9, 1.0, deck_length), Vector3(side * (edge_x - 0.45), 0.5, 0.0), mat_concrete)
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.45, 0.0), mat_metal)
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.18, 0.0), mat_metal)

func _build_pylon(center: Vector3) -> void:
	var pylon: Node3D = Node3D.new()
	pylon.position = center
	add_child(pylon)

	var half_span: float = deck_width * 0.5 + 1.4
	var base_y: float = -18.0
	var top_y: float = pylon_height

	for side in [-1.0, 1.0]:
		var leg_x: float = side * half_span
		var leg_h: float = top_y - base_y
		var leg: MeshInstance3D = MeshInstance3D.new()
		var leg_mesh: BoxMesh = BoxMesh.new()
		leg_mesh.size = Vector3(3.4, leg_h, 4.2)
		leg.mesh = leg_mesh
		leg.material_override = mat_concrete
		leg.position = Vector3(leg_x, base_y + leg_h * 0.5, 0.0)
		pylon.add_child(leg)

		var pier: MeshInstance3D = MeshInstance3D.new()
		var pier_mesh: BoxMesh = BoxMesh.new()
		pier_mesh.size = Vector3(7.0, 10.0, 12.0)
		pier.mesh = pier_mesh
		pier.material_override = mat_concrete
		pier.position = Vector3(leg_x, base_y + 4.0, 0.0)
		pylon.add_child(pier)

	var span_w: float = half_span * 2.0 + 3.0
	for beam_y in [-4.0, top_y * 0.52, top_y - 6.0]:
		var beam: MeshInstance3D = MeshInstance3D.new()
		var b_mesh: BoxMesh = BoxMesh.new()
		b_mesh.size = Vector3(span_w, 3.2, 3.0)
		beam.mesh = b_mesh
		beam.material_override = mat_concrete
		beam.position = Vector3(0.0, beam_y, 0.0)
		pylon.add_child(beam)

	var edge_x: float = deck_width * 0.5 - 0.5
	for side in [-1.0, 1.0]:
		var tower_x: float = side * half_span
		var deck_x: float = side * edge_x
		for dir in [-1.0, 1.0]:
			for i in range(cable_count_per_side):
				var t: float = float(i) / float(maxi(1, cable_count_per_side - 1))
				var anchor_top: Vector3 = Vector3(tower_x, lerpf(top_y * 0.56, top_y - 4.0, t), 0.0)
				var anchor_bot: Vector3 = Vector3(deck_x, 0.8, dir * lerpf(22.0, 145.0, t))
				_add_cable(pylon, anchor_top, anchor_bot, 0.12)

func _add_cable(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var diff: Vector3 = b - a
	var length: float = diff.length()
	if length < 0.01:
		return
	var mesh_inst: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 6
	mesh_inst.mesh = cyl
	mesh_inst.material_override = mat_cable
	var mid: Vector3 = (a + b) * 0.5
	mesh_inst.position = mid
	mesh_inst.look_at_from_position(mid, b, Vector3.UP)
	mesh_inst.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	parent.add_child(mesh_inst)

func _build_lights() -> void:
	var half_len: float = deck_length * 0.5 - 20.0
	var edge_x: float = deck_width * 0.5 - 0.5
	var z: float = -half_len
	while z <= half_len:
		for side in [-1.0, 1.0]:
			_add_box(Vector3(0.18, 6.5, 0.18), Vector3(side * edge_x, 3.25, z), mat_metal)
			_add_box(Vector3(1.8, 0.14, 0.14), Vector3(side * (edge_x - 0.9), 6.45, z), mat_metal)
			_add_box(Vector3(0.65, 0.18, 0.30), Vector3(side * (edge_x - 1.6), 6.32, z), mat_lamp)

			if int(absf(z / light_spacing)) % 2 == 0:
				var omni: OmniLight3D = OmniLight3D.new()
				omni.position = Vector3(side * (edge_x - 1.6), 5.6, z)
				omni.light_color = Color(1.0, 0.78, 0.42)
				omni.light_energy = 2.6
				omni.omni_range = 24.0
				omni.shadow_enabled = false
				add_child(omni)
		z += light_spacing

func _build_distant_city_lights() -> void:
	for i in range(40):
		var lx: float = lerpf(-380.0, 380.0, float(i) / 39.0)
		var lz: float = -780.0 + sin(float(i) * 1.7) * 60.0
		var ly: float = -12.0 + absf(cos(float(i) * 2.3)) * 10.0
		_add_box(Vector3(2.8, 2.8, 2.8), Vector3(lx, ly, lz), mat_city_light)

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
