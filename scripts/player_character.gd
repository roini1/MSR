extends CharacterBody3D

@export var move_speed: float = 6.5
@export var turn_speed: float = 10.0
@export var gravity: float = 20.0
@export var custom_model_path: String = "" # Isi jika nanti pakai .glb karakter sendiri

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var active_car: Node3D = null
var nearby_npc: Node = null
var near_car: bool = false

var cam_pivot: Node3D
var camera: Camera3D
var body_root: Node3D
var left_leg: MeshInstance3D
var right_leg: MeshInstance3D
var left_arm: MeshInstance3D
var right_arm: MeshInstance3D
var walk_phase: float = 0.0

func _ready() -> void:
	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	add_child(col)

	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.5, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 2.2, 5.2)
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
		_build_procedural_character()

	visible = false
	set_physics_process(false)

func _build_procedural_character() -> void:
	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.76, 0.56, 0.42)
	var shirt_mat: StandardMaterial3D = StandardMaterial3D.new()
	shirt_mat.albedo_color = Color(0.86, 0.16, 0.16) # Jaket merah khas pembalap Madura
	var pants_mat: StandardMaterial3D = StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.14, 0.18, 0.28)
	var hair_mat: StandardMaterial3D = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.08, 0.09)

	# Badan
	_add_box(Vector3(0.48, 0.62, 0.26), Vector3(0.0, 1.08, 0.0), shirt_mat)
	# Kepala & rambut
	_add_box(Vector3(0.32, 0.32, 0.32), Vector3(0.0, 1.58, 0.0), skin_mat)
	_add_box(Vector3(0.34, 0.12, 0.34), Vector3(0.0, 1.72, 0.0), hair_mat)

	# Kaki & tangan (untuk animasi ayun saat berjalan)
	left_leg = _add_box(Vector3(0.18, 0.72, 0.20), Vector3(-0.13, 0.38, 0.0), pants_mat)
	right_leg = _add_box(Vector3(0.18, 0.72, 0.20), Vector3(0.13, 0.38, 0.0), pants_mat)
	left_arm = _add_box(Vector3(0.14, 0.54, 0.16), Vector3(-0.33, 1.06, 0.0), shirt_mat)
	right_arm = _add_box(Vector3(0.14, 0.54, 0.16), Vector3(0.33, 1.06, 0.0), shirt_mat)

func _add_box(sz: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	body_root.add_child(mi)
	return mi

func exit_car(car_node: Node3D) -> void:
	active_car = car_node
	is_active = true
	visible = true
	global_position = car_node.global_position + car_node.global_transform.basis.x * 2.2 + Vector3(0.0, 0.2, 0.0)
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
		var target_yaw: float = atan2(-dir.x, -dir.z)
		body_root.rotation.y = lerp_angle(body_root.rotation.y, target_yaw, turn_speed * delta)

		# Animasi ayun kaki & tangan
		walk_phase += delta * 12.0
		var swing: float = sin(walk_phase) * 0.45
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

	# Cek jarak ke mobil & NPC terdekat
	near_car = active_car != null and global_position.distance_to(active_car.global_position) <= 4.2
	nearby_npc = _find_nearest_npc()

func _find_nearest_npc() -> Node:
	var best: Node = null
	var best_dist: float = 3.8
	for n in get_tree().get_nodes_in_group("npcs"):
		if n is Node3D:
			var d: float = global_position.distance_to((n as Node3D).global_position)
			if d < best_dist:
				best_dist = d
				best = n
	return best
