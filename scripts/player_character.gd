extends CharacterBody3D
## Smooth procedural player character for Madura Street Racing.
## Uses capsule/sphere anatomy (no box-shaped limbs), mobile joystick movement,
## proximity to the car, NPC proximity, and quest progress reporting.

@export var walk_speed: float = 5.2
@export var acceleration: float = 18.0
@export var gravity: float = 22.0
@export var exit_side_distance: float = 2.25
@export var enter_distance: float = 6.0
@export var npc_interaction_distance: float = 4.2

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var near_car: bool = false
var nearby_npc: Node3D = null
var active_car: Node3D = null

var visual_root: Node3D
var torso_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var body_collision: CollisionShape3D
var cam_pivot: Node3D
var camera: Camera3D

var cam_yaw: float = 0.0
var cam_pitch: float = -12.0
var drag_touch_idx: int = -1
var walk_phase: float = 0.0


func _ready() -> void:
	add_to_group("player_character")
	visible = false
	_setup_collision()
	_set_collision_active(false)
	_build_human_visual()
	_ensure_camera()


func _make_material(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _add_capsule(parent: Node3D, radius: float, height: float, position_offset: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	mesh.rings = 10
	mesh_instance.mesh = mesh
	mesh_instance.position = position_offset
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _add_sphere(parent: Node3D, radius: float, position_offset: Vector3, material: Material, scale_value: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	mesh_instance.mesh = mesh
	mesh_instance.position = position_offset
	mesh_instance.scale = scale_value
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _setup_collision() -> void:
	body_collision = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_collision == null:
		body_collision = CollisionShape3D.new()
		body_collision.name = "CollisionShape3D"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.32
		capsule.height = 1.78
		body_collision.shape = capsule
		body_collision.position = Vector3(0.0, 0.89, 0.0)
		add_child(body_collision)
	body_collision.disabled = true
	floor_snap_length = 0.28


func _set_collision_active(active: bool) -> void:
	if body_collision != null and is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", not active)


func _ensure_camera() -> void:
	if cam_pivot == null or not is_instance_valid(cam_pivot):
		cam_pivot = Node3D.new()
		cam_pivot.name = "PlayerCamPivot"
		cam_pivot.position = Vector3(0.0, 1.48, 0.0)
		add_child(cam_pivot)
	if camera == null or not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "PlayerCamera"
		camera.position = Vector3(0.0, 0.35, 4.4)
		camera.fov = 66.0
		camera.far = 3000.0
		camera.current = false
		cam_pivot.add_child(camera)


func _build_human_visual() -> void:
	if visual_root != null and is_instance_valid(visual_root):
		return

	visual_root = Node3D.new()
	visual_root.name = "RacerVisual"
	add_child(visual_root)

	var jacket := _make_material(Color(0.075, 0.105, 0.16), 0.66)
	var jacket_dark := _make_material(Color(0.035, 0.05, 0.075), 0.78)
	var red_trim := _make_material(Color(0.78, 0.075, 0.09), 0.56)
	var skin := _make_material(Color(0.62, 0.40, 0.28), 0.82)
	var hair := _make_material(Color(0.025, 0.022, 0.024), 0.86)
	var pants := _make_material(Color(0.075, 0.09, 0.12), 0.88)
	var shoe := _make_material(Color(0.025, 0.03, 0.04), 0.58)
	var sole := _make_material(Color(0.38, 0.40, 0.42), 0.85)
	var eye := _make_material(Color(0.018, 0.016, 0.014), 0.32)
	var shirt_light := _make_material(Color(0.82, 0.84, 0.88), 0.72)

	# Torso and hip use rounded meshes rather than cuboids.
	torso_pivot = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 0.96, 0.0)
	visual_root.add_child(torso_pivot)
	_add_capsule(torso_pivot, 0.235, 0.76, Vector3(0.0, 0.30, 0.0), jacket)
	_add_capsule(torso_pivot, 0.17, 0.30, Vector3(0.0, -0.13, 0.0), jacket_dark)
	_add_sphere(torso_pivot, 0.075, Vector3(0.0, 0.70, 0.0), skin, Vector3(0.82, 0.88, 0.82))

	# Narrow racing stripe and zipper detail on the front of the jacket.
	_add_capsule(torso_pivot, 0.018, 0.48, Vector3(0.0, 0.32, -0.222), red_trim)
	_add_capsule(torso_pivot, 0.012, 0.34, Vector3(0.06, 0.29, -0.228), shirt_light)

	# Head, hair, ears, eyes and nose; forward direction is local -Z.
	var head_root := Node3D.new()
	head_root.name = "Head"
	head_root.position = Vector3(0.0, 0.82, -0.005)
	torso_pivot.add_child(head_root)
	_add_sphere(head_root, 0.145, Vector3.ZERO, skin, Vector3(0.92, 1.08, 0.94))
	_add_sphere(head_root, 0.142, Vector3(0.0, 0.075, 0.016), hair, Vector3(1.0, 0.52, 1.0))
	_add_sphere(head_root, 0.028, Vector3(-0.14, -0.005, 0.0), skin)
	_add_sphere(head_root, 0.028, Vector3(0.14, -0.005, 0.0), skin)
	_add_sphere(head_root, 0.012, Vector3(-0.052, 0.012, -0.132), eye, Vector3(0.8, 1.0, 0.65))
	_add_sphere(head_root, 0.012, Vector3(0.052, 0.012, -0.132), eye, Vector3(0.8, 1.0, 0.65))
	_add_sphere(head_root, 0.018, Vector3(0.0, -0.025, -0.145), skin, Vector3(0.85, 1.1, 0.75))

	# Shoulder/arm pivots with two rounded segments and hands.
	left_arm_pivot = Node3D.new()
	left_arm_pivot.name = "LeftArm"
	left_arm_pivot.position = Vector3(-0.255, 0.61, 0.0)
	torso_pivot.add_child(left_arm_pivot)
	_add_capsule(left_arm_pivot, 0.078, 0.39, Vector3(0.0, -0.19, 0.0), jacket)
	var left_forearm := Node3D.new()
	left_forearm.position = Vector3(0.0, -0.34, -0.005)
	left_arm_pivot.add_child(left_forearm)
	_add_capsule(left_forearm, 0.061, 0.36, Vector3(0.0, -0.17, 0.0), jacket_dark)
	_add_sphere(left_forearm, 0.061, Vector3(0.0, -0.355, -0.015), skin)

	right_arm_pivot = Node3D.new()
	right_arm_pivot.name = "RightArm"
	right_arm_pivot.position = Vector3(0.255, 0.61, 0.0)
	torso_pivot.add_child(right_arm_pivot)
	_add_capsule(right_arm_pivot, 0.078, 0.39, Vector3(0.0, -0.19, 0.0), jacket)
	var right_forearm := Node3D.new()
	right_forearm.position = Vector3(0.0, -0.34, -0.005)
	right_arm_pivot.add_child(right_forearm)
	_add_capsule(right_forearm, 0.061, 0.36, Vector3(0.0, -0.17, 0.0), jacket_dark)
	_add_sphere(right_forearm, 0.061, Vector3(0.0, -0.355, -0.015), skin)

	# Articulated legs and shoes.
	left_leg_pivot = Node3D.new()
	left_leg_pivot.name = "LeftLeg"
	left_leg_pivot.position = Vector3(-0.125, 0.82, 0.0)
	visual_root.add_child(left_leg_pivot)
	_add_capsule(left_leg_pivot, 0.102, 0.48, Vector3(0.0, -0.24, 0.0), pants)
	var left_lower_leg := Node3D.new()
	left_lower_leg.position = Vector3(0.0, -0.42, 0.0)
	left_leg_pivot.add_child(left_lower_leg)
	_add_capsule(left_lower_leg, 0.078, 0.43, Vector3(0.0, -0.20, 0.0), pants)
	_add_sphere(left_lower_leg, 0.092, Vector3(0.0, -0.405, -0.075), shoe, Vector3(1.0, 0.62, 1.65))
	_add_sphere(left_lower_leg, 0.085, Vector3(0.0, -0.445, -0.075), sole, Vector3(1.0, 0.25, 1.7))

	right_leg_pivot = Node3D.new()
	right_leg_pivot.name = "RightLeg"
	right_leg_pivot.position = Vector3(0.125, 0.82, 0.0)
	visual_root.add_child(right_leg_pivot)
	_add_capsule(right_leg_pivot, 0.102, 0.48, Vector3(0.0, -0.24, 0.0), pants)
	var right_lower_leg := Node3D.new()
	right_lower_leg.position = Vector3(0.0, -0.42, 0.0)
	right_leg_pivot.add_child(right_lower_leg)
	_add_capsule(right_lower_leg, 0.078, 0.43, Vector3(0.0, -0.20, 0.0), pants)
	_add_sphere(right_lower_leg, 0.092, Vector3(0.0, -0.405, -0.075), shoe, Vector3(1.0, 0.62, 1.65))
	_add_sphere(right_lower_leg, 0.085, Vector3(0.0, -0.445, -0.075), sole, Vector3(1.0, 0.25, 1.7))


func _find_walkable_exit_position(car_node: Node3D) -> Vector3:
	var right := car_node.global_transform.basis.x.normalized()
	var forward := -car_node.global_transform.basis.z.normalized()
	var candidates: Array[Vector3] = [
		car_node.global_position - right * exit_side_distance,
		car_node.global_position + right * exit_side_distance,
		car_node.global_position + forward * 3.1
	]

	var space_state := get_world_3d().direct_space_state
	for candidate in candidates:
		var query := PhysicsRayQueryParameters3D.create(
			candidate + Vector3.UP * 4.0,
			candidate + Vector3.DOWN * 8.0
		)
		query.exclude = [get_rid(), car_node.get_rid()]
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_position: Vector3 = hit["position"]
			return hit_position + Vector3.UP * 0.035

	# Safe fallback for a ground section without a collision body.
	var fallback: Vector3 = candidates[0]
	return Vector3(fallback.x, maxf(0.05, car_node.global_position.y - 0.45), fallback.z)


func exit_car(car_node: Node3D) -> bool:
	if car_node == null or not is_instance_valid(car_node):
		return false
	_ensure_camera()
	global_position = _find_walkable_exit_position(car_node)
	global_rotation.y = car_node.global_rotation.y
	cam_yaw = rad_to_deg(car_node.global_rotation.y)
	cam_pitch = -12.0
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	active_car = car_node
	near_car = true
	is_active = true
	visible = true
	_set_collision_active(true)
	if camera != null and is_instance_valid(camera):
		camera.make_current()
	return true


func enter_car() -> bool:
	if not is_active or active_car == null or not is_instance_valid(active_car):
		return false
	if global_position.distance_to(active_car.global_position) > enter_distance:
		near_car = false
		return false
	is_active = false
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	_set_collision_active(false)
	return true


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and drag_touch_idx == -1:
			var viewport_size := get_viewport().get_visible_rect().size
			if touch.position.x > viewport_size.x * 0.28 and touch.position.x < viewport_size.x * 0.78 and touch.position.y < viewport_size.y * 0.70:
				drag_touch_idx = touch.index
		elif not touch.pressed and touch.index == drag_touch_idx:
			drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == drag_touch_idx:
			cam_yaw -= drag.relative.x * 0.28
			cam_pitch = clampf(cam_pitch - drag.relative.y * 0.20, -38.0, 8.0)


func _update_nearby_targets() -> void:
	near_car = active_car != null and is_instance_valid(active_car)
	if near_car:
		near_car = global_position.distance_to(active_car.global_position) <= enter_distance

	nearby_npc = null
	var best_distance := npc_interaction_distance
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc is Node3D and is_instance_valid(npc):
			var distance := global_position.distance_to((npc as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				nearby_npc = npc as Node3D


func _animate_character(delta: float, moving: bool) -> void:
	var target_rate := 9.0 if moving else 2.0
	walk_phase += delta * target_rate
	var swing := sin(walk_phase) * (0.48 if moving else 0.025)
	if left_leg_pivot != null:
		left_leg_pivot.rotation.x = swing
	if right_leg_pivot != null:
		right_leg_pivot.rotation.x = -swing
	if left_arm_pivot != null:
		left_arm_pivot.rotation.x = -swing * 0.75
	if right_arm_pivot != null:
		right_arm_pivot.rotation.x = swing * 0.75
	if torso_pivot != null:
		torso_pivot.position.y = 0.96 + sin(walk_phase * 2.0) * (0.025 if moving else 0.008)


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = minf(velocity.y, 0.0)

	var input_vector := move_input
	if input_vector.length() < 0.05:
		input_vector = Vector2(
			Input.get_axis("ui_left", "ui_right"),
			Input.get_axis("ui_down", "ui_up")
		)
	input_vector = input_vector.limit_length(1.0)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var yaw_basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward := -yaw_basis.z
	var right := yaw_basis.x
	var direction := right * input_vector.x + forward * input_vector.y
	if direction.length() > 1.0:
		direction = direction.normalized()

	var target_velocity := direction * walk_speed
	velocity.x = move_toward(velocity.x, target_velocity.x, acceleration * delta)
	velocity.z = move_toward(velocity.z, target_velocity.z, acceleration * delta)
	move_and_slide()

	var moving := Vector2(velocity.x, velocity.z).length() > 0.35
	if moving:
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			atan2(-direction.x, -direction.z),
			delta * 9.0
		)
	_animate_character(delta, moving)

	if global_position.y < -3.0:
		global_position = Vector3(global_position.x, 0.2, global_position.z)
		velocity = Vector3.ZERO

	_update_nearby_targets()

	var world_node := get_parent().get_node_or_null("World") if get_parent() != null else null
	if world_node != null:
		var quest_manager := world_node.get_node_or_null("QuestManager")
		if quest_manager != null and quest_manager.has_method("check_player_or_car_pos"):
			quest_manager.call("check_player_or_car_pos", global_position)
