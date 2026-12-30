extends CharacterBody3D

@export var walk_speed: float = 6.5
@export var gravity: float = 20.0

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var near_car: bool = true
var nearby_npc: Node = null
var active_car: Node3D = null

var visual_root: Node3D
var cam_pivot: Node3D
var camera: Camera3D

var cam_yaw: float = 0.0
var cam_pitch: float = -16.0
var cam_distance: float = 4.6
var drag_touch_idx: int = -1

func _ready() -> void:
	name = "PlayerCharacter"
	visible = false

	if not has_node("CollisionShape3D"):
		var col: CollisionShape3D = CollisionShape3D.new()
		var cap: CapsuleShape3D = CapsuleShape3D.new()
		cap.radius = 0.35
		cap.height = 1.75
		col.shape = cap
		col.position = Vector3(0.0, 0.88, 0.0)
		add_child(col)

	_build_racer_mesh()
	_ensure_camera()

func _ensure_camera() -> void:
	if cam_pivot == null or not is_instance_valid(cam_pivot):
		cam_pivot = Node3D.new()
		cam_pivot.name = "PlayerCamPivot"
		cam_pivot.position = Vector3(0.0, 1.55, 0.0)
		add_child(cam_pivot)

	if camera == null or not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "PlayerCamera"
		camera.position = Vector3(0.0, 0.45, cam_distance)
		camera.fov = 68.0
		camera.far = 5500.0
		camera.current = false
		cam_pivot.add_child(camera)

func _make_mat(color: Color, rough: float = 0.5, metal: float = 0.1) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

func _add_part(mesh: Mesh, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi

func _build_racer_mesh() -> void:
	if visual_root != null and is_instance_valid(visual_root):
		return
	visual_root = Node3D.new()
	visual_root.name = "RacerVisual"
	add_child(visual_root)

	var suit_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.16, 0.14), 0.55, 0.1)
	var dark_mat: StandardMaterial3D = _make_mat(Color(0.12, 0.13, 0.16), 0.7, 0.1)
	var helmet_mat: StandardMaterial3D = _make_mat(Color(0.96, 0.96, 0.98), 0.18, 0.25)
	var visor_mat: StandardMaterial3D = _make_mat(Color(0.06, 0.10, 0.18), 0.08, 0.8)

	# Kaki
	var leg_mesh: BoxMesh = BoxMesh.new()
	leg_mesh.size = Vector3(0.22, 0.78, 0.24)
	_add_part(leg_mesh, Vector3(-0.16, 0.39, 0.0), dark_mat, visual_root)
	_add_part(leg_mesh, Vector3(0.16, 0.39, 0.0), dark_mat, visual_root)

	# Badan / jaket balap
	var torso_mesh: BoxMesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.56, 0.68, 0.30)
	_add_part(torso_mesh, Vector3(0.0, 1.12, 0.0), suit_mat, visual_root)

	# Tangan
	var arm_mesh: BoxMesh = BoxMesh.new()
	arm_mesh.size = Vector3(0.18, 0.62, 0.18)
	_add_part(arm_mesh, Vector3(-0.39, 1.10, 0.0), suit_mat, visual_root)
	_add_part(arm_mesh, Vector3(0.39, 1.10, 0.0), suit_mat, visual_root)

	# Helm & visor
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.21
	head_mesh.height = 0.42
	_add_part(head_mesh, Vector3(0.0, 1.66, 0.0), helmet_mat, visual_root)

	var visor_mesh: BoxMesh = BoxMesh.new()
	visor_mesh.size = Vector3(0.30, 0.14, 0.12)
	_add_part(visor_mesh, Vector3(0.0, 1.66, -0.16), visor_mat, visual_root)

func exit_car(car_node: Node3D) -> void:
	_ensure_camera()
	_build_racer_mesh()
	active_car = car_node
	is_active = true
	visible = true
	near_car = true

	# Taruh karakter tepat di samping kiri pintu mobil
	var side_offset: Vector3 = car_node.global_transform.basis.x * -2.2
	global_position = Vector3(
		car_node.global_position.x + side_offset.x,
		maxf(car_node.global_position.y, 0.15),
		car_node.global_position.z + side_offset.z
	)
	cam_yaw = rad_to_deg(car_node.rotation.y)
	cam_pitch = -16.0
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO

	# Aktifkan kamera karakter
	camera.current = true
	camera.make_current()

func enter_car() -> void:
	is_active = false
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	if camera != null and is_instance_valid(camera):
		camera.current = false

func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		if t.pressed and drag_touch_idx == -1:
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			if t.position.x > vp_size.x * 0.35 and t.position.y < vp_size.y * 0.78:
				drag_touch_idx = t.index
		elif not t.pressed and t.index == drag_touch_idx:
			drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == drag_touch_idx:
			cam_yaw -= d.relative.x * 0.35
			cam_pitch = clampf(cam_pitch - d.relative.y * 0.25, -45.0, 12.0)

func _physics_process(delta: float) -> void:
	if not is_active:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	var input_vec: Vector2 = move_input
	if input_vec.length() < 0.05:
		input_vec = Vector2(
			Input.get_axis("ui_left", "ui_right"),
			Input.get_axis("ui_up", "ui_down")
		)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var yaw_basis: Basis = Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward: Vector3 = -yaw_basis.z
	var right: Vector3 = yaw_basis.x
	var dir: Vector3 = (right * input_vec.x - forward * input_vec.y)
	if dir.length() > 1.0:
		dir = dir.normalized()

	velocity.x = dir.x * walk_speed
	velocity.z = dir.z * walk_speed
	move_and_slide()

	if global_position.y < -1.0:
		global_position.y = 0.2
		velocity.y = 0.0

	if dir.length() > 0.1 and visual_root != null:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-dir.x, -dir.z), delta * 10.0)

	# Cek jarak ke mobil & NPC terdekat
	near_car = active_car != null and is_instance_valid(active_car) and global_position.distance_to(active_car.global_position) < 8.0
	nearby_npc = null
	var best_d: float = 5.0
	for n in get_tree().get_nodes_in_group("npcs"):
		if n is Node3D:
			var d: float = global_position.distance_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				nearby_npc = n
