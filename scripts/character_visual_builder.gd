extends RefCounted
class_name MSRCharacterVisualBuilder
## Shared procedural character builder for MSR.
## Uses smooth primitive meshes and layered materials; no external assets required.

static func _mat(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	return m

static func _ellipsoid(parent: Node3D, pos: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 16
	mi.mesh = mesh
	mi.scale = size
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi

static func _capsule_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var delta := b - a
	var length := delta.length()
	var mi := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = length + radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	mi.mesh = mesh
	mi.position = (a + b) * 0.5
	if length > 0.001:
		mi.quaternion = Quaternion(Vector3.UP, delta.normalized())
	mi.material_override = material
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, pos: Vector3, size: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rotation
	mi.material_override = material
	parent.add_child(mi)
	return mi

static func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.92
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = material
	parent.add_child(mi)
	return mi

static func build_indonesian_npc(parent: Node3D, style: String, shirt_color: Color, quest_type: String) -> Node3D:
	var root := Node3D.new()
	root.name = "HumanVisual"
	parent.add_child(root)

	var skin := _mat(Color(0.48, 0.30, 0.20), 0.82)
	var skin_light := _mat(Color(0.58, 0.38, 0.27), 0.78)
	var hair := _mat(Color(0.035, 0.028, 0.025), 0.88)
	var shirt := _mat(shirt_color, 0.88)
	var shirt_dark := _mat(shirt_color.darkened(0.22), 0.9)
	var pants := _mat(Color(0.075, 0.09, 0.12) if style == "peci_batik" else Color(0.13, 0.17, 0.23), 0.94)
	var shoe := _mat(Color(0.035, 0.032, 0.03), 0.48)
	var sole := _mat(Color(0.22, 0.22, 0.21), 0.85)
	var white := _mat(Color(0.91, 0.88, 0.81), 0.38)
	var iris := _mat(Color(0.12, 0.075, 0.045), 0.25)
	var pupil := _mat(Color(0.012, 0.01, 0.009), 0.18)
	var metal := _mat(Color(0.66, 0.61, 0.43), 0.25, 0.72)
	var use_peci := style == "peci_batik" or (style == "auto" and quest_type == "main")

	# Lower body: hips, thighs, knees, calves and shoes are separate volumes.
	_ellipsoid(root, Vector3(0, 0.91, 0), Vector3(0.39, 0.30, 0.23), pants)
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 0.105
		_capsule_between(root, Vector3(x, 0.88, 0), Vector3(x * 1.05, 0.52, 0.01), 0.105, pants)
		_ellipsoid(root, Vector3(x * 1.05, 0.50, 0.01), Vector3(0.205, 0.19, 0.20), pants)
		_capsule_between(root, Vector3(x * 1.05, 0.47, 0.01), Vector3(x * 1.08, 0.13, 0.015), 0.073, pants)
		_ellipsoid(root, Vector3(x * 1.08, 0.075, 0.075), Vector3(0.19, 0.12, 0.30), shoe)
		_box(root, Vector3(x * 1.08, 0.025, 0.075), Vector3(0.18, 0.035, 0.27), sole)

	# Torso silhouette, waist and shoulders.
	_ellipsoid(root, Vector3(0, 1.20, 0), Vector3(0.52, 0.62, 0.31), shirt)
	_ellipsoid(root, Vector3(0, 1.47, 0), Vector3(0.62, 0.27, 0.32), shirt)
	_ellipsoid(root, Vector3(0, 0.99, 0), Vector3(0.39, 0.20, 0.25), shirt_dark)
	_cylinder(root, Vector3(0, 1.00, 0.0), 0.205, 0.045, metal)

	# Neck and arms with visible elbows, forearms and hands.
	_capsule_between(root, Vector3(0, 1.48, 0), Vector3(0, 1.62, 0), 0.075, skin)
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.29, 1.43, 0)
		var elbow := Vector3(side * 0.37, 1.13, 0.015)
		var wrist := Vector3(side * 0.39, 0.91, 0.055)
		_ellipsoid(root, shoulder, Vector3(0.23, 0.24, 0.25), shirt)
		_capsule_between(root, shoulder, elbow, 0.095, shirt)
		_ellipsoid(root, elbow, Vector3(0.17, 0.17, 0.17), shirt_dark)
		_capsule_between(root, elbow, wrist, 0.067, skin_light)
		_ellipsoid(root, wrist, Vector3(0.105, 0.13, 0.085), skin)
		_ellipsoid(root, wrist + Vector3(0, -0.065, 0.025), Vector3(0.09, 0.07, 0.08), skin)

	# Head: jaw, cheeks, ears, nose and layered facial features. Front is +Z.
	_ellipsoid(root, Vector3(0, 1.78, 0), Vector3(0.30, 0.37, 0.29), skin)
	_ellipsoid(root, Vector3(0, 1.66, 0.055), Vector3(0.23, 0.16, 0.23), skin_light)
	for side in [-1.0, 1.0]:
		_ellipsoid(root, Vector3(side * 0.155, 1.78, 0), Vector3(0.075, 0.13, 0.09), skin)
		_ellipsoid(root, Vector3(side * 0.068, 1.82, 0.133), Vector3(0.061, 0.042, 0.025), white)
		_ellipsoid(root, Vector3(side * 0.068, 1.82, 0.155), Vector3(0.027, 0.031, 0.014), iris)
		_ellipsoid(root, Vector3(side * 0.068, 1.82, 0.166), Vector3(0.014, 0.020, 0.008), pupil)
		_box(root, Vector3(side * 0.068, 1.875, 0.135), Vector3(0.09, 0.022, 0.025), hair, Vector3(0, 0, side * -5.0))
	_ellipsoid(root, Vector3(0, 1.77, 0.157), Vector3(0.055, 0.075, 0.065), skin_light)
	_ellipsoid(root, Vector3(0, 1.685, 0.139), Vector3(0.095, 0.025, 0.025), _mat(Color(0.31, 0.12, 0.10), 0.65))
	_ellipsoid(root, Vector3(0, 1.91, -0.005), Vector3(0.28, 0.16, 0.28), hair)

	if use_peci:
		var peci := _mat(Color(0.025, 0.024, 0.023), 0.94)
		_box(root, Vector3(0, 2.015, -0.005), Vector3(0.30, 0.16, 0.28), peci)
		_box(root, Vector3(0, 1.94, 0.12), Vector3(0.25, 0.025, 0.035), peci)
		# Subtle batik-inspired chest placket, not a flat oversized stripe.
		for i in range(4):
			_box(root, Vector3(0.0, 1.35 - i * 0.065, 0.158), Vector3(0.035, 0.025, 0.012), metal, Vector3(0, 0, 45.0))
	else:
		# Casual polo collar and chest pocket.
		_box(root, Vector3(-0.12, 1.39, 0.158), Vector3(0.12, 0.11, 0.025), shirt_dark)
		_box(root, Vector3(0, 1.48, 0.16), Vector3(0.13, 0.045, 0.025), white)

	return root

static func build_racer(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "RacerHumanVisual"
	parent.add_child(root)
	var suit := _mat(Color(0.68, 0.055, 0.045), 0.58)
	var suit_dark := _mat(Color(0.075, 0.085, 0.105), 0.72)
	var seam := _mat(Color(0.90, 0.72, 0.28), 0.38, 0.18)
	var helmet := _mat(Color(0.88, 0.90, 0.92), 0.2, 0.12)
	var visor := _mat(Color(0.018, 0.055, 0.085), 0.12, 0.62)
	var glove := _mat(Color(0.035, 0.04, 0.05), 0.5)

	# Rider's suit follows a human silhouette rather than rectangular blocks.
	_ellipsoid(root, Vector3(0, 0.91, 0), Vector3(0.40, 0.27, 0.25), suit_dark)
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 0.11
		_capsule_between(root, Vector3(x, 0.86, 0), Vector3(x, 0.48, 0), 0.105, suit_dark)
		_ellipsoid(root, Vector3(x, 0.47, 0), Vector3(0.20, 0.18, 0.20), suit)
		_capsule_between(root, Vector3(x, 0.43, 0), Vector3(x, 0.12, 0.01), 0.075, suit_dark)
		_ellipsoid(root, Vector3(x, 0.07, 0.06), Vector3(0.19, 0.12, 0.29), suit_dark)
		_box(root, Vector3(x, 0.025, 0.07), Vector3(0.18, 0.035, 0.25), glove)
	_ellipsoid(root, Vector3(0, 1.20, 0), Vector3(0.53, 0.61, 0.31), suit)
	_ellipsoid(root, Vector3(0, 1.45, 0), Vector3(0.61, 0.25, 0.31), suit)
	_ellipsoid(root, Vector3(0, 1.02, 0.02), Vector3(0.40, 0.18, 0.25), suit_dark)
	_box(root, Vector3(0, 1.20, 0.163), Vector3(0.035, 0.42, 0.018), seam)
	_capsule_between(root, Vector3(0, 1.48, 0), Vector3(0, 1.62, 0), 0.075, suit_dark)
	for side in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.29, 1.43, 0)
		var elbow := Vector3(side * 0.38, 1.14, -0.015)
		var wrist := Vector3(side * 0.40, 0.98, -0.06)
		_ellipsoid(root, shoulder, Vector3(0.23, 0.23, 0.24), suit)
		_capsule_between(root, shoulder, elbow, 0.095, suit)
		_ellipsoid(root, elbow, Vector3(0.16, 0.15, 0.16), suit_dark)
		_capsule_between(root, elbow, wrist, 0.065, suit_dark)
		_ellipsoid(root, wrist, Vector3(0.11, 0.10, 0.12), glove)

	# Helmet shell and broad curved-looking visor are layered over a head volume.
	_ellipsoid(root, Vector3(0, 1.77, 0), Vector3(0.32, 0.39, 0.31), suit_dark)
	_ellipsoid(root, Vector3(0, 1.79, 0), Vector3(0.40, 0.46, 0.39), helmet)
	_ellipsoid(root, Vector3(0, 1.78, -0.205), Vector3(0.34, 0.22, 0.13), visor)
	_box(root, Vector3(0, 1.58, -0.12), Vector3(0.26, 0.035, 0.035), suit_dark)
	_box(root, Vector3(0, 2.00, -0.12), Vector3(0.22, 0.018, 0.025), seam)
	return root
