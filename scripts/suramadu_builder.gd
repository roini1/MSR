extends Node3D

@export var deck_length: float = 1200.0
@export var deck_width: float = 24.0
@export var deck_thickness: float = 2.0
@export var pylon_height: float = 95.0
@export var pylon_offset_z: float = 180.0 # Jarak 2 menara utama dari titik tengah (0)
@export var cable_count_per_side: int = 12
@export var light_spacing: float = 28.0

var mat_concrete: StandardMaterial3D
var mat_asphalt: StandardMaterial3D
var mat_cable: StandardMaterial3D
var mat_metal: StandardMaterial3D
var mat_water: StandardMaterial3D
var mat_lamp: StandardMaterial3D

func _ready() -> void:
	_init_materials()
	_build_water()
	_build_deck()
	_build_median_and_rails()
	_build_pylon(Vector3(0, 0, -pylon_offset_z))
	_build_pylon(Vector3(0, 0, pylon_offset_z))
	_build_lights()

func _init_materials() -> void:
	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.82, 0.84, 0.86)
	mat_concrete.roughness = 0.85

	mat_asphalt = StandardMaterial3D.new()
	mat_asphalt.albedo_color = Color(0.16, 0.17, 0.19)
	mat_asphalt.roughness = 0.72

	mat_cable = StandardMaterial3D.new()
	mat_cable.albedo_color = Color(0.92, 0.93, 0.95)
	mat_cable.metallic = 0.4
	mat_cable.roughness = 0.35

	mat_metal = StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.65, 0.68, 0.72)
	mat_metal.metallic = 0.6
	mat_metal.roughness = 0.4

	mat_water = StandardMaterial3D.new()
	mat_water.albedo_color = Color(0.05, 0.28, 0.46)
	mat_water.roughness = 0.18
	mat_water.metallic = 0.2

	mat_lamp = StandardMaterial3D.new()
	mat_lamp.albedo_color = Color(1.0, 0.96, 0.82)
	mat_lamp.emission_enabled = true
	mat_lamp.emission = Color(1.0, 0.92, 0.72)
	mat_lamp.emission_energy_multiplier = 2.0

func _build_water() -> void:
	var water = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	water.mesh = plane
	water.material_override = mat_water
	water.position = Vector3(0, -18.0, 0)
	add_child(water)

func _build_deck() -> void:
	# Aspal utama
	var body = StaticBody3D.new()
	add_child(body)

	var mesh_inst = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(deck_width, deck_thickness, deck_length)
	mesh_inst.mesh = box
	mesh_inst.material_override = mat_asphalt
	mesh_inst.position = Vector3(0, -deck_thickness * 0.5, 0)
	body.add_child(mesh_inst)

	var col = CollisionShape3D.new()
	var shape = BoxShape3D.new()
	shape.size = box.size
	col.shape = shape
	col.position = mesh_inst.position
	body.add_child(col)

func _build_median_and_rails() -> void:
	# Median tengah (pemisah jalur)
	_add_box(Vector3(0.6, 0.7, deck_length), Vector3(0, 0.35, 0), mat_concrete)

	# Pembatas beton kiri & kanan
	var edge_x = deck_width * 0.5
	for side in [-1.0, 1.0]:
		_add_box(Vector3(0.9, 1.0, deck_length), Vector3(side * (edge_x - 0.45), 0.5, 0), mat_concrete)
		# Pagar besi atas
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.45, 0), mat_metal)
		_add_box(Vector3(0.12, 0.12, deck_length), Vector3(side * (edge_x - 0.45), 1.18, 0), mat_metal)

func _build_pylon(center: Vector3) -> void:
	var pylon = Node3D.new()
	pylon.position = center
	add_child(pylon)

	var half_span = deck_width * 0.5 + 1.4
	var base_y = -18.0
	var top_y = pylon_height

	# Kaki tiang kiri & kanan (sedikit meruncing di bagian atas)
	for side in [-1.0, 1.0]:
		var leg_x = side * half_span
		var leg_h = top_y - base_y
		var leg = MeshInstance3D.new()
		var leg_mesh = BoxMesh.new()
		leg_mesh.size = Vector3(3.4, leg_h, 4.2)
		leg.mesh = leg_mesh
		leg.material_override = mat_concrete
		leg.position = Vector3(leg_x, base_y + leg_h * 0.5, 0)
		pylon.add_child(leg)

		# Pondasi di laut
		var pier = MeshInstance3D.new()
		var pier_mesh = BoxMesh.new()
		pier_mesh.size = Vector3(7.0, 10.0, 12.0)
		pier.mesh = pier_mesh
		pier.material_override = mat_concrete
		pier.position = Vector3(leg_x, base_y + 4.0, 0)
		pylon.add_child(pier)

	# 3 Palang penghubung (khas menara H Suramadu)
	var span_w = half_span * 2.0 + 3.0
	for beam_y in [-4.0, top_y * 0.52, top_y - 6.0]:
		var beam = MeshInstance3D.new()
		var b_mesh = BoxMesh.new()
		b_mesh.size = Vector3(span_w, 3.2, 3.0)
		beam.mesh = b_mesh
		beam.material_override = mat_concrete
		beam.position = Vector3(0, beam_y, 0)
		pylon.add_child(beam)

	# Kabel baja kipas (cable-stayed) depan & belakang
	var edge_x = deck_width * 0.5 - 0.5
	for side in [-1.0, 1.0]:
		var tower_x = side * half_span
		var deck_x = side * edge_x
		for dir in [-1.0, 1.0]:
			for i in range(cable_count_per_side):
				var t = float(i) / float(max(1, cable_count_per_side - 1))
				var anchor_top = Vector3(tower_x, lerp(top_y * 0.56, top_y - 4.0, t), 0)
				var anchor_bot = Vector3(deck_x, 0.8, dir * lerp(22.0, 145.0, t))
				_add_cable(pylon, anchor_top, anchor_bot, 0.12)

func _add_cable(parent: Node3D, a: Vector3, b: Vector3, radius: float) -> void:
	var diff = b - a
	var length = diff.length()
	if length < 0.01:
		return

	var mesh_inst = MeshInstance3D.new()
	var cyl = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = length
	cyl.radial_segments = 6
	mesh_inst.mesh = cyl
	mesh_inst.material_override = mat_cable

	var mid = (a + b) * 0.5
	mesh_inst.position = mid
	mesh_inst.look_at_from_position(mid, b, Vector3.UP)
	mesh_inst.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	parent.add_child(mesh_inst)

func _build_lights() -> void:
	var half_len = deck_length * 0.5 - 20.0
	var edge_x = deck_width * 0.5 - 0.5
	var z = -half_len
	while z <= half_len:
		for side in [-1.0, 1.0]:
			# Tiang
			_add_box(Vector3(0.18, 6.5, 0.18), Vector3(side * edge_x, 3.25, z), mat_metal)
			# Lengan lampu
			_add_box(Vector3(1.8, 0.14, 0.14), Vector3(side * (edge_x - 0.9), 6.45, z), mat_metal)
			# Bohlam
			_add_box(Vector3(0.6, 0.16, 0.28), Vector3(side * (edge_x - 1.6), 6.32, z), mat_lamp)
		z += light_spacing

func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
