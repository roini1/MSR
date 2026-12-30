extends CharacterBody3D
## On-foot character. Its collision is disabled while the player is seated in the car.

@export var walk_speed: float = 6.0
@export var gravity: float = 22.0
@export var exit_side_distance: float = 2.5
@export var enter_distance: float = 6.5

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var near_car: bool = false
var nearby_npc: Node = null
var active_car: Node3D = null

var visual_root: Node3D
var body_collision: CollisionShape3D
var cam_pivot: Node3D
var camera: Camera3D

var cam_yaw: float = 0.0
var cam_pitch: float = -16.0
var cam_distance: float = 4.6
var drag_touch_idx: int = -1


func _ready() -> void:
	add_to_group("player_character")
	visible = false
	_setup_collision()
	_set_collision_active(false)
	_build_racer_mesh()
	_ensure_camera()


func _setup_collision() -> void:
	body_collision = get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_collision == null:
		body_collision = CollisionShape3D.new()
		body_collision.name = "CollisionShape3D"
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.34
		capsule.height = 1.72
		body_collision.shape = capsule
		body_collision.position = Vector3(0.0, 0.86, 0.0)
		add_child(body_collision)
	body_collision.disabled = true


func _set_collision_active(active: bool) -> void:
	if body_collision != null and is_instance_valid(body_collision):
		body_collision.set_deferred("disabled", not active)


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


func _make_material(color: Color, roughness: float = 0.55, metallic: float = 0.05) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material


func _add_visual_part(mesh: Mesh, position_offset: Vector3, material: Material) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh
	mesh_instance.position = position_offset
	mesh_instance.material_override = material
	visual_root.add_child(mesh_instance)
	return mesh_instance


func _build_racer_mesh() -> void:
	if visual_root != null and is_instance_valid(visual_root):
		return

	visual_root = Node3D.new()
	visual_root.name = "RacerVisual"
	add_child(visual_root)

	var suit := _make_material(Color(0.82, 0.12, 0.10), 0.62, 0.02)
	var dark := _make_material(Color(0.075, 0.085, 0.11), 0.72, 0.0)
	var helmet := _make_material(Color(0.90, 0.92, 0.95), 0.22, 0.12)
	var visor := _make_material(Color(0.035, 0.08, 0.14), 0.12, 0.55)

	var leg := BoxMesh.new()
	leg.size = Vector3(0.22, 0.76, 0.24)
	_add_visual_part(leg, Vector3(-0.15, 0.39, 0.0), dark)
	_add_visual_part(leg, Vector3(0.15, 0.39, 0.0), dark)

	var torso := BoxMesh.new()
	torso.size = Vector3(0.54, 0.66, 0.30)
	_add_visual_part(torso, Vector3(0.0, 1.12, 0.0), suit)

	var arm := BoxMesh.new()
	arm.size = Vector3(0.17, 0.60, 0.18)
	_add_visual_part(arm, Vector3(-0.36, 1.10, 0.0), suit)
	_add_visual_part(arm, Vector3(0.36, 1.10, 0.0), suit)

	var head := SphereMesh.new()
	head.radius = 0.20
	head.height = 0.40
	_add_visual_part(head, Vector3(0.0, 1.64, 0.0), helmet)

	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.28, 0.13, 0.10)
	_add_visual_part(visor_mesh, Vector3(0.0, 1.65, -0.15), visor)


func _find_walkable_exit_position(car_node: Node3D) -> Variant:
	var world := get_world_3d()
	if world == null:
		return null

	var basis := car_node.global_transform.basis
	var right := basis.x.normalized()
	var candidates: Array[Vector3] = [
		car_node.global_position - right * exit_side_distance,
		car_node.global_position + right * exit_side_distance,
		car_node.global_position + (-basis.z).normalized() * 3.0
	]

	var space_state := world.direct_space_state
	for candidate in candidates:
		var ray_start := candidate + Vector3.UP * 4.0
		var ray_end := candidate + Vector3.DOWN * 10.0
		var query := PhysicsRayQueryParameters3D.create(ray_start, ray_end)
		query.exclude = [get_rid(), car_node.get_rid()]
		query.collision_mask = 0xFFFFFFFF
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var hit_position: Vector3 = hit["position"]
			return hit_position + Vector3.UP * 0.04

	# Fallback to the car's side if the current world has no ground collision
	# under the candidate point. This prevents the exit button becoming a no-op.
	return car_node.global_position - right * exit_side_distance + Vector3.UP * 0.1


func exit_car(car_node: Node3D) -> bool:
	if car_node == null or not is_instance_valid(car_node):
		return false

	_ensure_camera()
	_build_racer_mesh()

	var spawn_value: Variant = _find_walkable_exit_position(car_node)
	if not (spawn_value is Vector3):
		return false

	var spawn_position: Vector3 = spawn_value
	global_position = spawn_position
	global_rotation.y = car_node.global_rotation.y
	cam_yaw = rad_to_deg(car_node.global_rotation.y)
	cam_pitch = -16.0
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	active_car = car_node
	near_car = true
	is_active = true
	visible = true
	_set_collision_active(true)

	if camera != null and is_instance_valid(camera):
		camera.current = true
		camera.make_current()
	return true


func enter_car() -> bool:
	if not is_active or active_car == null or not is_instance_valid(active_car):
		return false

	var distance_to_car := global_position.distance_to(active_car.global_position)
	if distance_to_car > enter_distance:
		near_car = false
		return false

	is_active = false
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	_set_collision_active(false)

	if camera != null and is_instance_valid(camera):
		camera.current = false
	return true


func _input(event: InputEvent) -> void:
	if not is_active:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and drag_touch_idx == -1:
			var viewport_size := get_viewport().get_visible_rect().size
			if touch.position.x > viewport_size.x * 0.36 and touch.position.y < viewport_size.y * 0.78:
				drag_touch_idx = touch.index
		elif not touch.pressed and touch.index == drag_touch_idx:
			drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == drag_touch_idx:
			cam_yaw -= drag.relative.x * 0.30
			cam_pitch = clampf(cam_pitch - drag.relative.y * 0.22, -42.0, 10.0)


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
			-Input.get_axis("ui_down", "ui_up")
		)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)

	var yaw_basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	var forward := -yaw_basis.z
	var right := yaw_basis.x
	var direction := right * input_vector.x - forward * input_vector.y
	if direction.length() > 1.0:
		direction = direction.normalized()

	velocity.x = direction.x * walk_speed
	velocity.z = direction.z * walk_speed
	move_and_slide()

	if global_position.y < -2.0:
		global_position.y = 0.2
		velocity = Vector3.ZERO

	if direction.length() > 0.1 and visual_root != null:
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			atan2(-direction.x, -direction.z),
			delta * 10.0
		)

	near_car = (
		active_car != null
		and is_instance_valid(active_car)
		and global_position.distance_to(active_car.global_position) <= enter_distance
	)

	nearby_npc = null
	var best_distance := 5.0
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc is Node3D:
			var distance := global_position.distance_to((npc as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				nearby_npc = npc
