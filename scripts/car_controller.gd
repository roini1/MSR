extends CharacterBody3D
## Madura Street Racing - stable arcade controller for Porsche 911.
## Fix: ReflectionProbe real-time, touch drag kamera aman dari tombol MENU/KELUAR,
## dan auto-grounding AABB lokal agar ban & kolisi presisi di y = 0.0 (tidak tenggelam/melayang).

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
@export var camera_distance: float = 6.2
@export var camera_height: float = 1.55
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
	if global_position.y < 0.15:
		global_position.y = 0.15
	_setup_camera()
	_setup_collision()
	_setup_wheel_rig()
	_load_car_model()
	_setup_effects()
	_setup_reflection_probe()


func _setup_reflection_probe() -> void:
	var probe := ReflectionProbe.new()
	probe.name = "CarReflectionProbe"
	probe.position = Vector3(0.0, 1.4, 0.0)
	probe.size = Vector3(18.0, 10.0, 18.0)
	probe.intensity = 1.15
	probe.max_distance = 120.0
	probe.box_projection = true
	probe.interior = false
	probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
	add_child(probe)


func _setup_camera() -> void:
	cam_pivot = Node3D.new()
	cam_pivot.name = "CameraPivot"
	cam_pivot.position = Vector3(0.0, camera_height, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.position = Vector3(0.0, 0.85, camera_distance)
	camera.fov = camera_fov
	camera.far = 5500.0
	cam_pivot.add_child(camera)
	camera.make_current()


func _setup_collision() -> void:
	var collision := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if collision == null:
		collision = CollisionShape3D.new()
		collision.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(1.9, 1.2, 4.3)
		collision.shape = shape
		add_child(collision)
	if collision.shape is BoxShape3D:
		var box := collision.shape as BoxShape3D
		collision.position = Vector3(0.0, box.size.y * 0.5, 0.0)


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
	add_child(car_model)
	call_deferred("_run_auto_rig")


func _run_auto_rig() -> void:
	if car_model == null or not is_inside_tree():
		wheels_ready = true
		return

	front_wheel_pivots.clear()
	wheel_spin_pivots.clear()

	var rig_result: Dictionary = MSRCarRig.rig(car_model, {
		"target_length": 4.60
	})

	if rig_result.get("ok", false):
		wheel_spin_pivots = rig_result["spin_pivots"]
		front_wheel_pivots = rig_result["steer_pivots"]
		wheel_radius = float(rig_result["wheel_radius"])
	else:
		push_warning("[CAR] MSRCarRig gagal: " + str(rig_result.get("log", [])))

	# Pastikan semua transform global sudah ter-update sebelum hitung AABB
	await get_tree().process_frame
	_ground_car_model_and_collision()
	wheels_ready = true


func _collect_local_aabb(node: Node, inv_root_xf: Transform3D, result: Array) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.visible:
			var local_xf: Transform3D = inv_root_xf * mi.global_transform
			var local_box: AABB = local_xf * mi.mesh.get_aabb()
			if not bool(result[1]):
				result[0] = local_box
				result[1] = true
			else:
				result[0] = (result[0] as AABB).merge(local_box)
	for child in node.get_children():
		_collect_local_aabb(child, inv_root_xf, result)


func _ground_car_model_and_collision() -> void:
	if car_model == null or not is_inside_tree():
		return

	var inv_root_xf: Transform3D = global_transform.affine_inverse()
	var res: Array = [AABB(), false]
	_collect_local_aabb(car_model, inv_root_xf, res)
	if not bool(res[1]):
		return

	var bounds: AABB = res[0]
	var min_y: float = bounds.position.y
	var shift_y: float = clampf(-min_y, -2.5, 2.5)
	car_model.position.y += shift_y

	# Sinkronkan CollisionShape3D supaya dasarnya juga tepat di lokal y = 0.0
	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col != null and col.shape is BoxShape3D:
		var box_shape := col.shape as BoxShape3D
		var car_w: float = clampf(bounds.size.x, 1.5, 2.2)
		var car_h: float = clampf(bounds.size.y, 1.0, 2.0)
		var car_l: float = clampf(bounds.size.z, 3.6, 5.2)
		box_shape.size = Vector3(car_w, car_h, car_l)
		col.position = Vector3(0.0, car_h * 0.5, 0.0)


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
		headlight.light_energy = 4.5
		headlight.spot_range = 60.0
		headlight.spot_angle = 34.0
		headlight.shadow_enabled = false
		add_child(headlight)

	var tail_light := OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.7, 2.2)
	tail_light.light_color = Color(1.0, 0.05, 0.05)
	tail_light.light_energy = 2.4
	tail_light.omni_range = 5.0
	tail_light.shadow_enabled = false
	add_child(tail_light)


func _setup_exhaust_flames() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.42, 0.10, 0.8)
	material.emission_enabled = true
	material.emission = Color(1.0, 0.22, 0.03)
	material.emission_energy_multiplier = 3.2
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
	particles.amount = 24
	particles.lifetime = 0.85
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
	process_material.color = Color(0.62, 0.64, 0.68, 0.34)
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
	if not driver_enabled:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and drag_touch_index == -1:
			var viewport_size := get_viewport().get_visible_rect().size
			var in_top_right := touch.position.x > viewport_size.x * 0.72 and touch.position.y < viewport_size.y * 0.35
			var in_top_left := touch.position.x < viewport_size.x * 0.28 and touch.position.y < viewport_size.y * 0.35
			if touch.position.y < viewport_size.y * 0.55 and not in_top_right and not in_top_left:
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
