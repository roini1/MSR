extends CharacterBody3D

@export var move_speed: float = 6.5
@export var turn_speed: float = 10.0
@export var gravity: float = 20.0
@export var custom_model_path: String = "" # Opsional jika nanti pakai .glb pembalap F1

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var active_car: Node3D = null
var nearby_npc: Node = null
var near_car: bool = false

var cam_pivot: Node3D
var camera: Camera3D
var body_root: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var walk_phase: float = 0.0

func _ready() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.74
	col.shape = cap
	col.position = Vector3(0.0, 0.87, 0.0)
	add_child(col)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.5, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 2.2, 5.0)
	camera.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
	camera.fov = 68.0
	cam_pivot.add_child(camera)

	body_root = Node3D.new()
	add_child(body_root)

	if custom_model_path != "" and ResourceLoader.exists(custom_model_path):
		var packed: PackedScene = load(custom_model_path) as PackedScene
		if packed != null:
			body_root.add_child(packed.instantiate())
	else:
		_build_indonesian_f1_driver()

	visible = false
	set_physics_process(false)

func _make_mat(col: Color, rough: float = 0.45, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _cap(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var c: CapsuleMesh = CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)

func _sph(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var s: SphereMesh = SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 18
	s.rings = 12
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)

func _cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cy: CylinderMesh = CylinderMesh.new()
	cy.top_radius = top_r
	cy.bottom_radius = bot_r
	cy.height = h
	cy.radial_segments = 16
	mi.mesh = cy
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

func _box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)

func _build_indonesian_f1_driver() -> void:
	# Tema warna Pembalap F1 Indonesia (Merah Putih + Hitam Karbon + Visor Iridium)
	var suit_white: StandardMaterial3D = _make_mat(Color(0.95, 0.96, 0.98), 0.72)
	var suit_red: StandardMaterial3D = _make_mat(Color(0.86, 0.12, 0.14), 0.65)
	var suit_dark: StandardMaterial3D = _make_mat(Color(0.11, 0.12, 0.14), 0.78)
	var gold_trim: StandardMaterial3D = _make_mat(Color(0.92, 0.74, 0.22), 0.35, 0.75)
	var helmet_white: StandardMaterial3D = _make_mat(Color(0.97, 0.97, 0.99), 0.16, 0.25) # Cat helm glossy
	var helmet_red: StandardMaterial3D = _make_mat(Color(0.88, 0.10, 0.12), 0.16, 0.25)
	var visor_mat: StandardMaterial3D = _make_mat(Color(0.05, 0.08, 0.14), 0.05, 0.92) # Visor gelap reflektif
	var glove_mat: StandardMaterial3D = _make_mat(Color(0.84, 0.12, 0.12), 0.68)
	var boot_mat: StandardMaterial3D = _make_mat(Color(0.10, 0.10, 0.12), 0.48)

	# Torso racing suit (putih dengan panel dada merah & aksen emas)
	_cyl(body_root, 0.19, 0.155, 0.50, Vector3(0.0, 1.18, 0.0), suit_white)
	_box(body_root, Vector3(0.32, 0.22, 0.03), Vector3(0.0, 1.24, 0.155), suit_red)
	_box(body_root, Vector3(0.32, 0.03, 0.035), Vector3(0.0, 1.12, 0.156), gold_trim)
	_box(body_root, Vector3(0.30, 0.18, 0.03), Vector3(0.0, 1.26, -0.155), suit_red) # Punggung merah
	_cap(body_root, 0.145, 0.44, Vector3(0.0, 1.38, 0.0), suit_red, Vector3(0.0, 0.0, 90.0)) # Bahu merah

	# Sabuk pinggang racing suit + pelindung leher balaclava/HANS
	_cyl(body_root, 0.162, 0.162, 0.06, Vector3(0.0, 0.94, 0.0), suit_dark)
	_cyl(body_root, 0.095, 0.108, 0.09, Vector3(0.0, 1.46, 0.0), suit_dark)

	# Helm F1 Full-Face (glossy putih-merah + spoiler belakang kecil + visor gelap)
	var helmet_root: Node3D = Node3D.new()
	helmet_root.position = Vector3(0.0, 1.63, 0.0)
	body_root.add_child(helmet_root)

	_sph(helmet_root, 0.156, Vector3.ZERO, helmet_white, Vector3(0.95, 1.02, 1.08)) # Cangkang helm
	_sph(helmet_root, 0.159, Vector3(0.0, 0.048, -0.015), helmet_red, Vector3(0.97, 0.62, 1.05)) # Atap helm merah
	_box(helmet_root, Vector3(0.22, 0.042, 0.075), Vector3(0.0, 0.085, -0.155), helmet_red, Vector3(18.0, 0.0, 0.0)) # Aero spoiler helm
	_box(helmet_root, Vector3(0.23, 0.076, 0.078), Vector3(0.0, 0.012, 0.125), visor_mat) # Visor gelap F1
	_box(helmet_root, Vector3(0.18, 0.018, 0.02), Vector3(0.0, 0.056, 0.154), gold_trim) # Strip visor
	_box(helmet_root, Vector3(0.10, 0.028, 0.022), Vector3(0.0, -0.095, 0.145), suit_dark) # Ventilasi dagu

	# Kaki kiri & kanan (racing suit + garis samping merah + sepatu balap tipis)
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.105, 0.88, 0.0)
	body_root.add_child(left_leg)
	_cap(left_leg, 0.075, 0.72, Vector3(0.0, -0.36, 0.0), suit_white)
	_box(left_leg, Vector3(0.022, 0.60, 0.03), Vector3(-0.072, -0.34, 0.0), suit_red)
	_sph(left_leg, 0.074, Vector3(0.0, -0.78, 0.045), boot_mat, Vector3(0.90, 0.58, 1.60))

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.105, 0.88, 0.0)
	body_root.add_child(right_leg)
	_cap(right_leg, 0.075, 0.72, Vector3(0.0, -0.36, 0.0), suit_white)
	_box(right_leg, Vector3(0.022, 0.60, 0.03), Vector3(0.072, -0.34, 0.0), suit_red)
	_sph(right_leg, 0.074, Vector3(0.0, -0.78, 0.045), boot_mat, Vector3(0.90, 0.58, 1.60))

	# Lengan kiri & kanan + sarung tangan balap F1
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.24, 1.36, 0.0)
	body_root.add_child(left_arm)
	_cap(left_arm, 0.056, 0.44, Vector3(0.0, -0.22, 0.0), suit_white)
	_sph(left_arm, 0.048, Vector3(0.0, -0.48, 0.02), glove_mat, Vector3(0.88, 1.05, 0.88))

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.24, 1.36, 0.0)
	body_root.add_child(right_arm)
	_cap(right_arm, 0.056, 0.44, Vector3(0.0, -0.22, 0.0), suit_white)
	_sph(right_arm, 0.048, Vector3(0.0, -0.48, 0.02), glove_mat, Vector3(0.88, 1.05, 0.88))

func exit_car(car_node: Node3D) -> void:
	active_car = car_node
	is_active = true
	visible = true
	var spawn_pos: Vector3 = car_node.global_position + car_node.global_transform.basis.x * 2.4 + Vector3(0.0, 0.3, 0.0)
	global_position = spawn_pos
	rotation.y = car_node.rotation.y
	set_physics_process(true)
	camera.make_current()
	car_node.set_physics_process(false)

func enter_car() -> void:
	if active_car == null:
		return
	is_active = false
	visible = false
	set_physics_process(false)
	active_car.set_physics_process(true)
	var car_cam: Camera3D = active_car.get("camera") as Camera3D
	if car_cam != null:
		car_cam.make_current()

func _physics_process(delta: float) -> void:
	if not is_active:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var dir: Vector3 = Vector3(move_input.x, 0.0, move_input.y)
	if dir.length() > 0.05:
		dir = dir.normalized()
		velocity.x = dir.x * move_speed
		velocity.z = dir.z * move_speed
		var target_yaw: float = atan2(dir.x, dir.z)
		body_root.rotation.y = lerp_angle(body_root.rotation.y, target_yaw, turn_speed * delta)

		walk_phase += delta * 12.0
		var swing: float = sin(walk_phase) * 0.48
		if left_leg: left_leg.rotation.x = swing
		if right_leg: right_leg.rotation.x = -swing
		if left_arm: left_arm.rotation.x = -swing * 0.8
		if right_arm: right_arm.rotation.x = swing * 0.8
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 6.0 * delta)
		if left_leg: left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.0, delta * 10.0)
		if right_leg: right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.0, delta * 10.0)
		if left_arm: left_arm.rotation.x = lerpf(left_arm.rotation.x, 0.0, delta * 10.0)
		if right_arm: right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.0, delta * 10.0)

	move_and_slide()
	near_car = active_car != null and global_position.distance_to(active_car.global_position) <= 4.5
	nearby_npc = _find_nearest_npc()

func _find_nearest_npc() -> Node:
	var best: Node = null
	var best_dist: float = 4.2
	for n in get_tree().get_nodes_in_group("npcs"):
		if n is Node3D:
			var d: float = global_position.distance_to((n as Node3D).global_position)
			if d < best_dist:
				best_dist = d
				best = n
	return best
