extends CharacterBody3D
## Madura Street Racing - stable arcade controller for Porsche 911.
## The scene root must also be CharacterBody3D (see scenes/main.tscn).
## This avoids moving a dynamic VehicleBody3D by manually teleporting its transform.

@export_group("Vehicle")
@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 62.0
@export var acceleration: float = 18.0
@export var brake_deceleration: float = 32.0
@export var rolling_drag: float = 3.0
@export var max_steer_angle: float = 0.38
@export var steering_response: float = 3.8
@export var wheel_radius: float = 0.34
@export var reverse_speed_mps: float = 10.0

@export_group("Handling")
@export var low_speed_turn_rate: float = 2.25
@export var high_speed_turn_rate: float = 0.95
@export var high_speed_steer_limit: float = 0.075
@export var gravity: float = 24.0
@export var floor_snap: float = 0.35

@export_group("Camera")
@export var camera_distance: float = 5.8
@export var camera_height: float = 1.8
@export var camera_fov: float = 70.0

var steer_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var drift_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0
var driver_enabled: bool = true

var current_speed: float = 0.0
var current_steer: float = 0.0
var wheel_spin_angle: float = 0.0
var wheels_ready: bool = false

var car_model: Node3D
var wheel_rig: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var underglow_light: OmniLight3D
var tire_smoke_left: GPUParticles3D
var tire_smoke_right: GPUParticles3D
var exhaust_flames: Array[MeshInstance3D] = []
var front_wheel_pivots: Array[Node3D] = []
var wheel_spin_pivots: Array[Node3D] = []

var cam_yaw: float = 0.0
var cam_pitch: float = -10.0
var is_dragging_cam: bool = false
var drag_touch_index: int = -1

const PORSCHE_WHEEL_NAMES: Array[String] = [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

const WHEEL_KEYWORDS: Array[String] = [
	"wheel", "tire", "tyre", "rim", "velg", "roda", "ban",
	"wheelfl", "wheelfr", "wheelrl", "wheelrr", "w_fl", "w_fr", "w_rl", "w_rr"
]

const WHEEL_EXCLUDE_KEYWORDS: Array[String] = [
	"steering", "setir", "caliper", "brake", "disc", "rotor",
	"interior", "dash", "seat", "body", "door", "hood", "bumper",
	"wing", "spoiler", "glass", "window", "light", "lamp", "mirror",
	"fender", "arch", "well", "exhaust", "logo", "badge", "chassis", "floor"
]


func get_speed_kmh() -> float:
	return absf(current_speed) * 3.6


func set_vehicle_active(active: bool) -> void:
	driver_enabled = active
	if not active:
		steer_input = 0.0
		throttle_input = 0.0
		brake_input = 0.0
		nitro_input = false
		drift_input = false


func stop_for_exit() -> void:
	current_speed = 0.0
	velocity.x = 0.0
	velocity.z = 0.0
	steer_input = 0.0
	throttle_input = 0.0
	brake_input = 0.0
	nitro_input = false
	drift_input = false


func _resolve_car_model_path() -> String:
	if get_node_or_null("/root/GameState") != null:
		var game_state: Node = get_node("/root/GameState")
		if game_state.has_method("get_selected_car"):
			var car_data: Dictionary = game_state.call("get_selected_car")
			var paths: Array = car_data.get("paths", [])
			for path_variant in paths:
				var path := str(path_variant)
				if not path.is_empty() and ResourceLoader.exists(path):
					return path
	return car_model_path


func _ready() -> void:
	add_to_group("player_vehicle")
	floor_snap_length = floor_snap
	safe_margin = 0.04
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	_setup_camera()
	_setup_collision()
	_setup_wheel_rig()
	_load_car_model()
	_setup_effects()


func _setup_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0.0, camera_height - 0.8, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.position = Vector3(0.0, 0.8, camera_distance)
	camera.fov = camera_fov
	camera.far = 5500.0
	cam_pivot.add_child(camera)
	camera.make_current()


func _setup_collision() -> void:
	if get_node_or_null("CollisionShape3D") != null:
		return
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.1, 4.3)
	collision.shape = shape
	collision.position = Vector3(0.0, 0.55, 0.0)
	add_child(collision)


func _setup_wheel_rig() -> void:
	wheel_rig = Node3D.new()
	wheel_rig.name = "WheelRig"
	add_child(wheel_rig)


func _load_car_model() -> void:
	var model_path := _resolve_car_model_path()
	if not ResourceLoader.exists(model_path):
		push_error("[CAR] Model tidak ditemukan: " + model_path)
		wheels_ready = true
		return

	var packed := load(model_path) as PackedScene
	if packed == null:
		push_error("[CAR] Resource bukan PackedScene: " + model_path)
		wheels_ready = true
		return

	car_model = packed.instantiate() as Node3D
	if car_model == null:
		push_error("[CAR] Root model harus Node3D.")
		wheels_ready = true
		return

	car_model.name = "CarModel"
	car_model.rotation_degrees.y = 180.0
	add_child(car_model)
	call_deferred("_setup_wheels_now")


func _get_local_transform(node: Node) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != self:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


func _transform_aabb(transform: Transform3D, aabb: AABB) -> AABB:
	var corners: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size
	]
	var minimum: Vector3 = transform * corners[0]
	var maximum: Vector3 = minimum
	for i in range(1, corners.size()):
		var point: Vector3 = transform * corners[i]
		minimum = Vector3(minf(minimum.x, point.x), minf(minimum.y, point.y), minf(minimum.z, point.z))
		maximum = Vector3(maxf(maximum.x, point.x), maxf(maximum.y, point.y), maxf(maximum.z, point.z))
	return AABB(minimum, maximum - minimum)


func _get_mesh_aabb_in_car_space(node: Node) -> AABB:
	var merged := AABB()
	var found := false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_instance := current as MeshInstance3D
			if mesh_instance.mesh != null:
				var bounds := _transform_aabb(
					_get_local_transform(mesh_instance),
					mesh_instance.mesh.get_aabb()
				)
				merged = merged.merge(bounds) if found else bounds
				found = true
		for child in current.get_children():
			stack.append(child)
	return merged


func _get_exact_wheel_hub_local(node: Node, fallback: Vector3) -> Vector3:
	# X is the wheel-width bounding-box center. Y/Z use vertex centroid;
	# this is less sensitive to off-center spokes or an asymmetric tire mesh.
	var min_v := Vector3(INF, INF, INF)
	var max_v := Vector3(-INF, -INF, -INF)
	var sum_y := 0.0
	var sum_z := 0.0
	var vertex_count := 0
	var stack: Array[Node] = [node]

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_instance := current as MeshInstance3D
			if mesh_instance.mesh != null:
				var relative := _get_local_transform(mesh_instance)
				for surface_index in range(mesh_instance.mesh.get_surface_count()):
					var arrays := mesh_instance.mesh.surface_get_arrays(surface_index)
					if arrays.size() > Mesh.ARRAY_VERTEX:
						var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
						for vertex in vertices:
							var point: Vector3 = relative * vertex
							min_v.x = minf(min_v.x, point.x)
							min_v.y = minf(min_v.y, point.y)
							min_v.z = minf(min_v.z, point.z)
							max_v.x = maxf(max_v.x, point.x)
							max_v.y = maxf(max_v.y, point.y)
							max_v.z = maxf(max_v.z, point.z)
							sum_y += point.y
							sum_z += point.z
							vertex_count += 1
		for child in current.get_children():
			stack.append(child)

	if vertex_count > 0:
		var center_x := (min_v.x + max_v.x) * 0.5
		return Vector3(center_x, sum_y / float(vertex_count), sum_z / float(vertex_count))
	return fallback


func _is_wheel_name(node_name: String) -> bool:
	var lower_name := node_name.to_lower()
	for excluded in WHEEL_EXCLUDE_KEYWORDS:
		if excluded in lower_name:
			return false
	if node_name in PORSCHE_WHEEL_NAMES:
		return true
	for keyword in WHEEL_KEYWORDS:
		if keyword in lower_name:
			return true
	return false


func _collect_wheel_nodes(root: Node) -> Array[Node3D]:
	var result: Array[Node3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current != root and current is Node3D and _is_wheel_name(str(current.name)):
			var bounds := _get_mesh_aabb_in_car_space(current)
			if bounds.size != Vector3.ZERO:
				var largest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
				if largest >= 0.20 and largest <= 1.5:
					result.append(current as Node3D)
					continue
		for child in current.get_children():
			stack.append(child)
	return result


func _setup_wheels_now() -> void:
	if car_model == null or not is_inside_tree():
		wheels_ready = true
		return

	front_wheel_pivots.clear()
	wheel_spin_pivots.clear()

	var candidates := _collect_wheel_nodes(car_model)
	if candidates.size() < 4:
		push_warning("[CAR] Hanya %d kandidat roda terdeteksi; model akan ditampilkan tanpa animasi pivot roda." % candidates.size())
		wheels_ready = true
		return

	var whole_bounds := _get_mesh_aabb_in_car_space(car_model)
	if whole_bounds.size != Vector3.ZERO and (whole_bounds.position.y < -0.06 or whole_bounds.position.y > 0.14):
		car_model.position.y -= whole_bounds.position.y

	var wheel_data: Array[Dictionary] = []
	var average_z := 0.0
	for wheel_node in candidates:
		var bounds := _get_mesh_aabb_in_car_space(wheel_node)
		var hub := _get_exact_wheel_hub_local(wheel_node, bounds.get_center())
		wheel_data.append({
			"node": wheel_node,
			"center": hub,
			"bounds": bounds,
			"volume": bounds.size.x * bounds.size.y * bounds.size.z
		})
		average_z += hub.z

	average_z /= float(wheel_data.size())

	var groups: Dictionary = {"FL": [], "FR": [], "RL": [], "RR": []}
	for item in wheel_data:
		var hub: Vector3 = item["center"]
		var key := ("F" if hub.z < average_z else "R") + ("L" if hub.x < 0.0 else "R")
		(groups[key] as Array).append(item)

	var measured_radii: Array[float] = []
	for key in ["FL", "FR", "RL", "RR"]:
		var group: Array = groups[key]
		if group.is_empty():
			push_warning("[CAR] Wheel group kosong: " + key)
			continue

		# Average all wheel-part centers in this corner, rather than choosing
		# one largest mesh whose center may be offset from the wheel hub.
		var pivot_position := Vector3.ZERO
		for item in group:
			pivot_position += item["center"] as Vector3
		pivot_position /= float(group.size())

		var radius_total := 0.0
		for item in group:
			var bounds: AABB = item["bounds"]
			radius_total += maxf(bounds.size.y, bounds.size.z) * 0.5
		measured_radii.append(radius_total / float(group.size()))

		var steering_pivot := Node3D.new()
		steering_pivot.name = "Steer_" + key
		steering_pivot.position = pivot_position
		wheel_rig.add_child(steering_pivot)

		var spin_pivot := Node3D.new()
		spin_pivot.name = "Spin_" + key
		steering_pivot.add_child(spin_pivot)

		for item in group:
			var wheel_node: Node3D = item["node"]
			if not is_instance_valid(wheel_node):
				continue
			var old_transform := _get_local_transform(wheel_node)
			var old_parent := wheel_node.get_parent()
			if old_parent != null:
				old_parent.remove_child(wheel_node)
			spin_pivot.add_child(wheel_node)
			wheel_node.transform = Transform3D(Basis.IDENTITY, -pivot_position) * old_transform

		wheel_spin_pivots.append(spin_pivot)
		if key.begins_with("F"):
			front_wheel_pivots.append(steering_pivot)

	if not measured_radii.is_empty():
		var radius_sum := 0.0
		for radius in measured_radii:
			radius_sum += radius
		wheel_radius = clampf(radius_sum / float(measured_radii.size()), 0.24, 0.60)

	wheels_ready = true


func _setup_effects() -> void:
	_setup_underglow_and_lights()
	_setup_exhaust_flames()
	_setup_tire_smoke()


func _setup_underglow_and_lights() -> void:
	underglow_light = OmniLight3D.new()
	underglow_light.position = Vector3(0.0, 0.22, 0.0)
	underglow_light.light_color = Color(1.0, 0.06, 0.1)
	underglow_light.light_energy = 2.6
	underglow_light.omni_range = 5.5
	underglow_light.shadow_enabled = false
	add_child(underglow_light)

	for side in [-1.0, 1.0]:
		var headlight := SpotLight3D.new()
		headlight.position = Vector3(side * 0.65, 0.65, -2.0)
		headlight.light_color = Color(0.95, 0.97, 1.0)
		headlight.light_energy = 4.0
		headlight.spot_range = 55.0
		headlight.spot_angle = 34.0
		headlight.shadow_enabled = false
		add_child(headlight)

	var tail_light := OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.7, 2.2)
	tail_light.light_color = Color(1.0, 0.05, 0.05)
	tail_light.light_energy = 2.0
	tail_light.omni_range = 4.5
	tail_light.shadow_enabled = false
	add_child(tail_light)


func _setup_exhaust_flames() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.42, 0.10, 0.8)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.22, 0.03)
	material.emission_energy_multiplier = 3.0
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for side in [-1.0, 1.0]:
		var flame := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.06
		cone.height = 0.38
		flame.mesh = cone
		flame.material_override = material
		flame.position = Vector3(side * 0.42, 0.35, 2.3)
		flame.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		flame.visible = false
		add_child(flame)
		exhaust_flames.append(flame)


func _make_smoke_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.72, 0.74, 0.78, 0.38))
	gradient.set_color(1, Color(0.42, 0.44, 0.48, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	return texture


func _create_smoke_emitter(position_offset: Vector3, texture: Texture2D) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.position = position_offset
	particles.amount = 20
	particles.lifetime = 0.8
	particles.emitting = false
	particles.local_coords = false

	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, 0.5, 1.0)
	process_material.spread = 30.0
	process_material.initial_velocity_min = 0.8
	process_material.initial_velocity_max = 1.8
	process_material.gravity = Vector3(0.0, 0.8, 0.0)
	process_material.scale_min = 0.8
	process_material.scale_max = 2.0
	process_material.color = Color(0.62, 0.64, 0.68, 0.32)
	particles.process_material = process_material

	var quad := QuadMesh.new()
	quad.size = Vector2(0.8, 0.8)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = texture
	material.albedo_color = Color(0.68, 0.70, 0.74, 0.38)
	quad.material = material
	particles.draw_pass_1 = quad
	return particles


func _setup_tire_smoke() -> void:
	var texture := _make_smoke_texture()
	tire_smoke_left = _create_smoke_emitter(Vector3(-0.8, 0.12, 1.3), texture)
	tire_smoke_right = _create_smoke_emitter(Vector3(0.8, 0.12, 1.3), texture)
	add_child(tire_smoke_left)
	add_child(tire_smoke_right)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and drag_touch_index == -1:
			var viewport_size := get_viewport().get_visible_rect().size
			# HUD controls live at the bottom; drag in the upper half rotates camera.
			if touch.position.y < viewport_size.y * 0.55:
				drag_touch_index = touch.index
				is_dragging_cam = true
		elif not touch.pressed and touch.index == drag_touch_index:
			drag_touch_index = -1
			is_dragging_cam = false
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == drag_touch_index:
			cam_yaw -= drag.relative.x * 0.30
			cam_pitch = clampf(cam_pitch - drag.relative.y * 0.20, -38.0, 5.0)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var motion := event as InputEventMouseMotion
		cam_yaw -= motion.relative.x * 0.30
		cam_pitch = clampf(cam_pitch - motion.relative.y * 0.20, -38.0, 5.0)
		is_dragging_cam = true
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed:
			is_dragging_cam = false


func _physics_process(delta: float) -> void:
	if not wheels_ready:
		return

	var throttle := 0.0
	var brake := 0.0
	var steering := 0.0
	var nitro_active := false

	if driver_enabled:
		throttle = clampf(Input.get_action_strength("ui_up") + throttle_input, 0.0, 1.0)
		brake = clampf(Input.get_action_strength("ui_down") + brake_input, 0.0, 1.0)
		steering = clampf(Input.get_axis("ui_right", "ui_left") + steer_input, -1.0, 1.0)
		nitro_active = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 0.5 and throttle > 0.05

	if nitro_active:
		nitro = maxf(0.0, nitro - 22.0 * delta)
	else:
		nitro = minf(100.0, nitro + 8.0 * delta)

	if not driver_enabled:
		current_speed = move_toward(current_speed, 0.0, brake_deceleration * 1.5 * delta)
	elif throttle > 0.01:
		var speed_limit := max_speed_mps * (1.30 if nitro_active else 1.0)
		var engine_power := acceleration * (1.55 if nitro_active else 1.0)
		current_speed = move_toward(current_speed, speed_limit, engine_power * throttle * delta)
	elif brake > 0.01:
		if current_speed > 0.5:
			current_speed = move_toward(current_speed, 0.0, brake_deceleration * brake * delta)
		else:
			current_speed = move_toward(current_speed, -reverse_speed_mps, acceleration * 0.55 * brake * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, rolling_drag * delta)

	var speed_ratio := clampf(absf(current_speed) / maxf(max_speed_mps, 0.1), 0.0, 1.0)
	var steering_limit := lerpf(max_steer_angle, high_speed_steer_limit, speed_ratio)
	var target_steering := steering * steering_limit
	current_steer = move_toward(current_steer, target_steering, steering_response * delta)

	if absf(current_speed) > 0.15:
		var direction_sign := 1.0 if current_speed >= 0.0 else -1.0
		var turn_rate := lerpf(low_speed_turn_rate, high_speed_turn_rate, speed_ratio)
		rotate_y(current_steer * turn_rate * direction_sign * delta)

	# Kinematic movement: no direct global_position teleports on a dynamic body.
	if is_on_floor():
		velocity.y = minf(velocity.y, 0.0)
	else:
		velocity.y -= gravity * delta

	var forward := -global_transform.basis.z
	var horizontal_velocity := forward * current_speed
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	move_and_slide()

	for pivot in front_wheel_pivots:
		pivot.rotation.y = current_steer

	var radius := maxf(wheel_radius, 0.05)
	wheel_spin_angle = fposmod(wheel_spin_angle - (current_speed / radius) * delta, TAU)
	for pivot in wheel_spin_pivots:
		pivot.rotation.x = wheel_spin_angle

	var drifting := (absf(current_speed) > 9.0 and absf(steering) > 0.62) or (drift_input and absf(current_speed) > 7.0)
	if tire_smoke_left != null:
		tire_smoke_left.emitting = drifting
	if tire_smoke_right != null:
		tire_smoke_right.emitting = drifting

	for flame in exhaust_flames:
		flame.visible = nitro_active
		if nitro_active:
			flame.scale = Vector3(1.0, randf_range(0.75, 1.3), 1.0)

	if not is_dragging_cam and driver_enabled and absf(current_speed) > 3.0:
		cam_yaw = lerpf(cam_yaw, -steering * 12.0, delta * 1.8)
		cam_pitch = lerpf(cam_pitch, -10.0, delta * 1.8)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var target_fov := camera_fov + clampf(absf(current_speed) / maxf(max_speed_mps, 0.1), 0.0, 1.15) * 9.0
	camera.fov = lerpf(camera.fov, target_fov, delta * 4.0)
