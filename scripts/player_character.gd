extends CharacterBody3D
## Madura Street Racing - Player Character (Support GLB Realistis + Fallback Proporsional)

const PLAYER_GLB_PATHS: Array[String] = [
	"res://assets/characters/player.glb",
	"res://assets/characters/racer.glb"
]

@export var walk_speed: float = 6.8
@export var run_speed: float = 10.5
@export var gravity: float = 22.0
@export var jump_velocity: float = 6.8

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var is_running: bool = false
var near_car: bool = true
var nearby_npc: Node = null
var active_car: Node3D = null

var visual_root: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var using_glb: bool = false
var walk_cycle: float = 0.0

var cam_pivot: Node3D
var camera: Camera3D

var cam_yaw: float = 0.0
var cam_pitch: float = -14.0
var cam_distance: float = 4.4
var drag_touch_idx: int = -1


func _ready() -> void:
	name = "PlayerCharacter"
	visible = false
	if not has_node("CollisionShape3D"):
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.75
		col.shape = cap
		col.position = Vector3(0.0, 0.88, 0.0)
		add_child(col)
	_build_character_visual()
	_ensure_camera()


func _ensure_camera() -> void:
	if cam_pivot == null or not is_instance_valid(cam_pivot):
		cam_pivot = Node3D.new()
		cam_pivot.name = "PlayerCamPivot"
		cam_pivot.position = Vector3(0.0, 1.50, 0.0)
		add_child(cam_pivot)
	if camera == null or not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "PlayerCamera"
		camera.position = Vector3(0.0, 0.38, cam_distance)
		camera.fov = 66.0
		camera.far = 5500.0
		camera.current = false
		cam_pivot.add_child(camera)


func _make_mat(color: Color, rough: float = 0.55, metal: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _add_capsule(radius: float, height: float, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	cap.radial_segments = 16
	cap.rings = 8
	mi.mesh = cap
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_character_visual() -> void:
	if visual_root != null and is_instance_valid(visual_root):
		return
	visual_root = Node3D.new()
	visual_root.name = "RacerVisual"
	add_child(visual_root)

	# 1. Coba muat karakter .glb realistis terlebih dahulu
	for path in PLAYER_GLB_PATHS:
		if ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed != null:
				var glb := packed.instantiate() as Node3D
				if glb != null:
					visual_root.add_child(glb)
					using_glb = true
					return

	# 2. Fallback humanoid proporsional (kapsul halus, bukan kotak kaku)
	var jacket_mat := _make_mat(Color(0.11, 0.12, 0.15), 0.65, 0.08)
	var accent_mat := _make_mat(Color(0.88, 0.14, 0.14), 0.45, 0.15)
	var pants_mat := _make_mat(Color(0.08, 0.09, 0.12), 0.78, 0.04)
	var skin_mat := _make_mat(Color(0.76, 0.56, 0.42), 0.68, 0.0)
	var shoe_mat := _make_mat(Color(0.92, 0.92, 0.94), 0.55, 0.08)
	var hair_mat := _make_mat(Color(0.08, 0.07, 0.07), 0.85, 0.0)

	# Torso / Jaket
	_add_capsule(0.21, 0.62, Vector3(0.0, 1.12, 0.0), jacket_mat, visual_root)
	# Garis aksen merah di jaket balap
	var stripe := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.06, 0.46, 0.02)
	stripe.mesh = sbox
	stripe.material_override = accent_mat
	stripe.position = Vector3(0.0, 1.13, -0.20)
	visual_root.add_child(stripe)

	# Leher & Kepala
	_add_capsule(0.07, 0.18, Vector3(0.0, 1.46, 0.0), skin_mat, visual_root)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.145
	sph.height = 0.31
	head.mesh = sph
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.62, 0.0)
	visual_root.add_child(head)

	# Rambut / Topi
	var hair := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.20
	hair.mesh = hs
	hair.material_override = hair_mat
	hair.position = Vector3(0.0, 1.69, 0.01)
	visual_root.add_child(hair)

	# Lengan (dengan pivot di bahu untuk animasi jalan)
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.27, 1.32, 0.0)
	visual_root.add_child(left_arm)
	_add_capsule(0.068, 0.56, Vector3(0.0, -0.24, 0.0), jacket_mat, left_arm)
	_add_capsule(0.055, 0.12, Vector3(0.0, -0.52, 0.0), skin_mat, left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.27, 1.32, 0.0)
	visual_root.add_child(right_arm)
	_add_capsule(0.068, 0.56, Vector3(0.0, -0.24, 0.0), jacket_mat, right_arm)
	_add_capsule(0.055, 0.12, Vector3(0.0, -0.52, 0.0), skin_mat, right_arm)

	# Kaki (dengan pivot di pinggul untuk animasi jalan)
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.12, 0.84, 0.0)
	visual_root.add_child(left_leg)
	_add_capsule(0.085, 0.72, Vector3(0.0, -0.36, 0.0), pants_mat, left_leg)
	var l_shoe := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.14, 0.10, 0.24)
	l_shoe.mesh = sb
	l_shoe.material_override = shoe_mat
	l_shoe.position = Vector3(0.0, -0.76, -0.04)
	left_leg.add_child(l_shoe)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.12, 0.84, 0.0)
	visual_root.add_child(right_leg)
	_add_capsule(0.085, 0.72, Vector3(0.0, -0.36, 0.0), pants_mat, right_leg)
	var r_shoe := MeshInstance3D.new()
	r_shoe.mesh = sb
	r_shoe.material_override = shoe_mat
	r_shoe.position = Vector3(0.0, -0.76, -0.04)
	right_leg.add_child(r_shoe)



func set_active(active: bool) -> void:
	is_active = active
	visible = active
	set_physics_process(true)
	if not active:
		velocity = Vector3.ZERO
		move_input = Vector2.ZERO
		is_running = false
	elif camera != null and is_instance_valid(camera):
		camera.make_current()


func set_move_input(direction: Vector2) -> void:
	move_input = direction.limit_length(1.0)


func set_sprint(pressed: bool) -> void:
	is_running = pressed


func jump() -> void:
	if is_active and is_on_floor():
		velocity.y = jump_velocity


func exit_car(car_node: Node3D) -> void:
	_ensure_camera()
	_build_character_visual()
	active_car = car_node
	is_active = true
	visible = true
	near_car = true

	if car_node.has_method("stop_for_exit"):
		car_node.call("stop_for_exit")
	if car_node.has_method("set_vehicle_active"):
		car_node.call("set_vehicle_active", false)

	var side_offset: Vector3 = car_node.global_transform.basis.x * -2.2
	global_position = Vector3(
		car_node.global_position.x + side_offset.x,
		maxf(car_node.global_position.y, 0.15),
		car_node.global_position.z + side_offset.z
	)
	cam_yaw = rad_to_deg(car_node.rotation.y)
	cam_pitch = -14.0
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	camera.current = true
	camera.make_current()


func enter_car() -> void:
	is_active = false
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	if active_car != null and is_instance_valid(active_car) and active_car.has_method("set_vehicle_active"):
		active_car.call("set_vehicle_active", true)
	if camera != null and is_instance_valid(camera):
		camera.current = false


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and drag_touch_idx == -1:
			var vp_size := get_viewport().get_visible_rect().size
			if t.position.x > vp_size.x * 0.38 and t.position.y < vp_size.y * 0.78:
				drag_touch_idx = t.index
		elif not t.pressed and t.index == drag_touch_idx:
			drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == drag_touch_idx:
			cam_yaw -= d.relative.x * 0.32
			cam_pitch = clampf(cam_pitch - d.relative.y * 0.22, -42.0, 12.0)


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
	var yaw_basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward: Vector3 = -yaw_basis.z
	var right: Vector3 = yaw_basis.x
	var dir: Vector3 = (right * input_vec.x - forward * input_vec.y)
	var move_strength: float = clampf(dir.length(), 0.0, 1.0)
	if move_strength > 0.01:
		dir = dir.normalized()

	var spd: float = run_speed if is_running else walk_speed
	velocity.x = dir.x * spd * move_strength
	velocity.z = dir.z * spd * move_strength
	move_and_slide()

	# Cegah karakter jatuh ke ruang gelap di luar map
	if global_position.y < -1.0:
		if active_car != null and is_instance_valid(active_car):
			global_position = active_car.global_position + Vector3(-2.0, 0.4, 0.0)
		else:
			global_position.y = 0.2
		velocity.y = 0.0

	# Rotasi arah hadap karakter & animasi ayunan tangan/kaki
	if move_strength > 0.1 and visual_root != null:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(-dir.x, -dir.z), delta * 12.0)

	if not using_glb and left_arm != null and right_arm != null and left_leg != null and right_leg != null:
		if move_strength > 0.1:
			walk_cycle += delta * (8.5 + move_strength * 4.5)
			var swing: float = sin(walk_cycle) * 0.55 * move_strength
			left_leg.rotation.x = swing
			right_leg.rotation.x = -swing
			left_arm.rotation.x = -swing * 0.8
			right_arm.rotation.x = swing * 0.8
		else:
			left_leg.rotation.x = move_toward(left_leg.rotation.x, 0.0, delta * 5.0)
			right_leg.rotation.x = move_toward(right_leg.rotation.x, 0.0, delta * 5.0)
			left_arm.rotation.x = move_toward(left_arm.rotation.x, 0.0, delta * 5.0)
			right_arm.rotation.x = move_toward(right_arm.rotation.x, 0.0, delta * 5.0)

	near_car = active_car != null and is_instance_valid(active_car) and global_position.distance_to(active_car.global_position) < 8.5
