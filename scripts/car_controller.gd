extends VehicleBody3D
## Madura Street Racing - Porsche 911 controller
## Catatan: script ini mempertahankan penggerak arcade manual dari prototipe.
## Pastikan Input Map memiliki ui_up, ui_down, ui_left, dan ui_right.

@export_group("Vehicle")
@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 62.0
@export var acceleration: float = 22.0
@export var brake_deceleration: float = 34.0
@export var rolling_drag: float = 4.5
@export var max_steer_angle: float = 0.42
@export var steering_response: float = 3.5
@export var wheel_radius: float = 0.34

@export_group("Handling")
@export var low_speed_turn_rate: float = 2.8
@export var high_speed_turn_rate: float = 1.35
@export var high_speed_steer_limit: float = 0.065
@export var lateral_grip: float = 7.0
@export var reverse_speed_mps: float = 12.0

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


func _resolve_car_model_path() -> String:
	if has_node("/root/GameState"):
		var game_state: Node = get_node("/root/GameState")
		if game_state.has_method("get_selected_car"):
			var car_data: Dictionary = game_state.call("get_selected_car")
			var paths: Array = car_data.get("paths", [])
			for path_variant in paths:
				var path: String = str(path_variant)
				if not path.is_empty() and ResourceLoader.exists(path):
					return path
	return car_model_path


func _ready() -> void:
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
	if has_node("CollisionShape3D"):
		return
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.9, 1.1, 4.3)
	collision.shape = shape
	collision.position = Vector3(0.0, 0.55, 0.0)
	add_child(collision)


func _setup_wheel_rig() -> void:
	wheel_rig = Node3D.new()
	wheel_rig.name = "WheelRig"
	add_child(wheel_rig)


func _load_car_model() -> void:
	var model_path: String = _resolve_car_model_path()
	if not ResourceLoader.exists(model_path):
		push_error("[CAR] File mobil tidak ditemukan: " + model_path)
		wheels_ready = true
		return

	var packed: Resource = load(model_path)
	if not packed is PackedScene:
		push_error("[CAR] File mobil bukan PackedScene: " + model_path)
		wheels_ready = true
		return

	car_model = (packed as PackedScene).instantiate() as Node3D
	if car_model == null:
		push_error("[CAR] Root model mobil harus Node3D.")
		wheels_ready = true
		return

	car_model.name = "CarModel"
	# Model Porsche dari sumber yang dikirim menggunakan orientasi terbalik.
	car_model.rotation_degrees.y = 180.0
	add_child(car_model)
	call_deferred("_setup_wheels_now")


func _get_local_transform(node: Node) -> Transform3D:
	var result: Transform3D = Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != self:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result


func _get_mesh_aabb_in_car_space(node: Node) -> AABB:
	var merged: AABB = AABB()
	var found: bool = false
	var stack: Array[Node] = [node]

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mesh_instance: MeshInstance3D = current as MeshInstance3D
			if mesh_instance.mesh != null:
				var transformed: AABB = _transform_aabb(
					_get_local_transform(mesh_instance),
					mesh_instance.mesh.get_aabb()
				)
				merged = merged.merge(transformed) if found else transformed
				found = true
		for child in current.get_children():
			stack.append(child)
	return merged


func _transform_aabb(transform: Transform3D, aabb: AABB) -> AABB:
	var points: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size
	]
	var minimum: Vector3 = transform * points[0]
	var maximum: Vector3 = minimum
	for i in range(1, points.size()):
		var point: Vector3 = transform * points[i]
		minimum = Vector3(
			minf(minimum.x, point.x),
			minf(minimum.y, point.y),
			minf(minimum.z, point.z)
		)
		maximum = Vector3(
			maxf(maximum.x, point.x),
			maxf(maximum.y, point.y),
			maxf(maximum.z, point.z)
		)
	return AABB(minimum, maximum - minimum)


# X pakai bbox center agar lebar ban pas, Y-Z pakai centroid vertex agar tidak oleng
func _get_exact_wheel_hub_local(node: Node, fallback: Vector3) -> Vector3:
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	var sum_yz: Vector2 = Vector2.ZERO
	var count_v: int = 0

	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xf: Transform3D = _get_local_transform(mi)
				for s in range(mi.mesh.get_surface_count()):
					var arrays: Array = mi.mesh.surface_get_arrays(s)
					if arrays.size() > Mesh.ARRAY_VERTEX:
						var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
						for i in range(verts.size()):
							var p: Vector3 = rel_xf * verts[i]
							min_v.x = minf(min_v.x, p.x)
							min_v.y = minf(min_v.y, p.y)
							min_v.z = minf(min_v.z, p.z)
							max_v.x = maxf(max_v.x, p.x)
							max_v.y = maxf(max_v.y, p.y)
							max_v.z = maxf(max_v.z, p.z)
							sum_yz += Vector2(p.y, p.z)
							count_v += 1
		for ch in cur.get_children():
			stack.append(ch)

	if count_v > 0:
		var bbox_center: Vector3 = (min_v + max_v) * 0.5
		var avg_yz: Vector2 = sum_yz / float(count_v)
		return Vector3(bbox_center.x, avg_yz.x, avg_yz.y)
	return fallback


func _is_wheel_name(node_name: String) -> bool:
	var lower_name: String = node_name.to_lower()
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
			var bounds: AABB = _get_mesh_aabb_in_car_space(current)
			if bounds.size != Vector3.ZERO:
				var largest: float = maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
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
	var wheel_nodes: Array[Node3D] = _collect_wheel_nodes(car_model)

	if wheel_nodes.size() < 4:
		push_warning("[CAR] Kurang dari 4 node roda terdeteksi. Periksa nama node roda pada file GLB.")
		wheels_ready = true
		return

	# Pastikan bodi mobil menapak di tanah sebelum menghitung titik roda
	var full_aabb: AABB = _get_mesh_aabb_in_car_space(car_model)
	if full_aabb.size != Vector3.ZERO:
		if full_aabb.position.y < -0.06 or full_aabb.position.y > 0.14:
			car_model.position.y -= full_aabb.position.y

	# Ambil posisi pusat setiap roda dalam ruang lokal kendaraan (centroid Y-Z)
	var wheel_data: Array[Dictionary] = []
	var average_z: float = 0.0
	for wheel_node in wheel_nodes:
		var bounds: AABB = _get_mesh_aabb_in_car_space(wheel_node)
		var center: Vector3 = _get_exact_wheel_hub_local(wheel_node, bounds.get_center())
		wheel_data.append({
			"node": wheel_node,
			"center": center,
			"bounds": bounds,
			"volume": bounds.size.x * bounds.size.y * bounds.size.z
		})
		average_z += center.z
	average_z /= float(wheel_data.size())

	var groups: Dictionary = {"FL": [], "FR": [], "RL": [], "RR": []}
	for item in wheel_data:
		var center: Vector3 = item["center"]
		var front_rear: String = "F" if center.z < average_z else "R"
		var left_right: String = "L" if center.x < 0.0 else "R"
		var key: String = front_rear + left_right
		(groups[key] as Array).append(item)

	var measured_radii: Array[float] = []
	for key in ["FL", "FR", "RL", "RR"]:
		var group: Array = groups[key]
		if group.is_empty():
			continue

		# Jika GLB memiliki beberapa mesh untuk satu roda, pilih node terbesar.
		var chosen: Dictionary = group[0]
		for item in group:
			if float(item["volume"]) > float(chosen["volume"]):
				chosen = item

		var pivot_position: Vector3 = chosen["center"]
		var bounds: AABB = chosen["bounds"]
		measured_radii.append(maxf(bounds.size.y, bounds.size.z) * 0.5)

		var steering_pivot: Node3D = Node3D.new()
		steering_pivot.name = "Steer_" + key
		steering_pivot.position = pivot_position
		wheel_rig.add_child(steering_pivot)

		var spin_pivot: Node3D = Node3D.new()
		spin_pivot.name = "Spin_" + key
		steering_pivot.add_child(spin_pivot)

		# Simpan transform lokal sebelum reparent agar posisi dan skala mesh tidak berubah.
		for item in group:
			var wheel_node: Node3D = item["node"]
			if not is_instance_valid(wheel_node):
				continue
			var old_transform: Transform3D = _get_local_transform(wheel_node)
			var old_parent: Node = wheel_node.get_parent()
			if old_parent != null:
				old_parent.remove_child(wheel_node)
			spin_pivot.add_child(wheel_node)
			wheel_node.transform = Transform3D(Basis.IDENTITY, -pivot_position) * old_transform

		wheel_spin_pivots.append(spin_pivot)
		if key.begins_with("F"):
			front_wheel_pivots.append(steering_pivot)

	if not measured_radii.is_empty():
		var total_radius: float = 0.0
		for radius in measured_radii:
			total_radius += radius
		wheel_radius = clampf(total_radius / float(measured_radii.size()), 0.22, 0.60)

	wheels_ready = true


func _setup_effects() -> void:
	_setup_underglow_and_lights()
	_setup_exhaust_flames()
	_setup_tire_smoke()
	_setup_blob_shadow()


func _setup_underglow_and_lights() -> void:
	underglow_light = OmniLight3D.new()
	underglow_light.position = Vector3(0.0, 0.22, 0.0)
	underglow_light.light_color = Color(1.0, 0.06, 0.1)
	underglow_light.light_energy = 3.2
	underglow_light.omni_range = 6.0
	underglow_light.shadow_enabled = false
	add_child(underglow_light)

	for side in [-1.0, 1.0]:
		var hl: SpotLight3D = SpotLight3D.new()
		hl.position = Vector3(side * 0.65, 0.65, -2.0)
		hl.light_color = Color(0.95, 0.97, 1.0)
		hl.light_energy = 5.5
		hl.spot_range = 65.0
		hl.spot_angle = 36.0
		hl.shadow_enabled = false
		add_child(hl)

	var tail_light: OmniLight3D = OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.7, 2.2)
	tail_light.light_color = Color(1.0, 0.05, 0.05)
	tail_light.light_energy = 2.6
	tail_light.omni_range = 5.0
	tail_light.shadow_enabled = false
	add_child(tail_light)


func _setup_exhaust_flames() -> void:
	var flame_material: StandardMaterial3D = StandardMaterial3D.new()
	flame_material.albedo_color = Color(1.0, 0.45, 0.12, 0.8)
	flame_material.emission_enabled = true
	flame_material.emission = Color(1.0, 0.28, 0.04)
	flame_material.emission_energy_multiplier = 4.0
	flame_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for side in [-1.0, 1.0]:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.07
		cone.height = 0.45
		flame.mesh = cone
		flame.material_override = flame_material
		flame.position = Vector3(side * 0.42, 0.35, 2.3)
		flame.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		flame.visible = false
		add_child(flame)
		exhaust_flames.append(flame)


func _make_smoke_texture() -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, Color(0.7, 0.72, 0.76, 0.4))
	gradient.set_color(1, Color(0.4, 0.42, 0.46, 0.0))
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	return texture


func _create_smoke_emitter(position_offset: Vector3, texture: Texture2D) -> GPUParticles3D:
	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.position = position_offset
	particles.amount = 20
	particles.lifetime = 0.8
	particles.emitting = false
	particles.local_coords = false

	var process_material: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, 0.5, 1.0)
	process_material.spread = 30.0
	process_material.initial_velocity_min = 0.8
	process_material.initial_velocity_max = 1.8
	process_material.gravity = Vector3(0.0, 0.8, 0.0)
	process_material.scale_min = 0.8
	process_material.scale_max = 2.2
	process_material.color = Color(0.62, 0.64, 0.68, 0.35)
	particles.process_material = process_material

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.albedo_texture = texture
	material.albedo_color = Color(0.68, 0.70, 0.74, 0.4)
	quad.material = material
	particles.draw_pass_1 = quad
	return particles


func _setup_tire_smoke() -> void:
	var smoke_texture: GradientTexture2D = _make_smoke_texture()
	tire_smoke_left = _create_smoke_emitter(Vector3(-0.8, 0.12, 1.3), smoke_texture)
	tire_smoke_right = _create_smoke_emitter(Vector3(0.8, 0.12, 1.3), smoke_texture)
	add_child(tire_smoke_left)
	add_child(tire_smoke_right)


func _setup_blob_shadow() -> void:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0, 0.72))
	grad.set_color(1, Color(0.0, 0.0, 0.0, 0.0))

	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.6, 5.1)
	quad.material = mat

	var shadow_mi: MeshInstance3D = MeshInstance3D.new()
	shadow_mi.name = "BlobShadow"
	shadow_mi.mesh = quad
	shadow_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	shadow_mi.position = Vector3(0.0, 0.03, 0.0)
	add_child(shadow_mi)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed and drag_touch_index == -1:
			var viewport_size: Vector2 = get_viewport().get_visible_rect().size
			if touch.position.y < viewport_size.y * 0.72:
				drag_touch_index = touch.index
				is_dragging_cam = true
		elif not touch.pressed and touch.index == drag_touch_index:
			drag_touch_index = -1
			is_dragging_cam = false
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == drag_touch_index:
			cam_yaw -= drag.relative.x * 0.35
			cam_pitch = clampf(cam_pitch - drag.relative.y * 0.25, -38.0, 5.0)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		cam_yaw -= motion.relative.x * 0.3
		cam_pitch = clampf(cam_pitch - motion.relative.y * 0.2, -38.0, 5.0)
		is_dragging_cam = true
	elif event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_LEFT and not mouse_button.pressed:
			is_dragging_cam = false


func _physics_process(delta: float) -> void:
	if not wheels_ready:
		return

	var throttle: float = clampf(Input.get_action_strength("ui_up") + throttle_input, 0.0, 1.0)
	var brake: float = clampf(Input.get_action_strength("ui_down") + brake_input, 0.0, 1.0)
	var steering: float = clampf(Input.get_axis("ui_right", "ui_left") + steer_input, -1.0, 1.0)
	var nitro_active: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 0.5

	if nitro_active:
		nitro = maxf(0.0, nitro - 22.0 * delta)
	else:
		nitro = minf(100.0, nitro + 8.0 * delta)

	var speed_limit: float = max_speed_mps * (1.35 if nitro_active else 1.0)
	var engine_power: float = acceleration * (1.75 if nitro_active else 1.0)

	if throttle > 0.01 or nitro_active:
		var drive_power: float = 1.0 if nitro_active else throttle
		current_speed = move_toward(current_speed, speed_limit, engine_power * drive_power * delta)
	elif brake > 0.01:
		if current_speed > 0.5:
			current_speed = move_toward(current_speed, 0.0, brake_deceleration * brake * delta)
		else:
			current_speed = move_toward(current_speed, -reverse_speed_mps, acceleration * 0.6 * brake * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, rolling_drag * delta)

	# Kurangi sudut kemudi secara progresif saat kecepatan tinggi.
	var speed_ratio: float = clampf(absf(current_speed) / maxf(max_speed_mps, 0.1), 0.0, 1.0)
	var steer_limit: float = lerpf(max_steer_angle, high_speed_steer_limit, speed_ratio)
	var target_steer: float = steering * steer_limit
	current_steer = move_toward(current_steer, target_steer, steering_response * delta)

	# Putar badan mobil lebih lembut; kecepatan tinggi memakai yaw rate lebih rendah.
	if absf(current_speed) > 0.2:
		var direction_sign: float = 1.0 if current_speed >= 0.0 else -1.0
		var turn_rate: float = lerpf(low_speed_turn_rate, high_speed_turn_rate, speed_ratio)
		rotate_y(current_steer * turn_rate * direction_sign * delta)

	sleeping = false
	# Gerak arcade tetap digunakan agar kompatibel dengan controller prototipe.
	var forward: Vector3 = -global_transform.basis.z
	global_position += forward * current_speed * delta
	global_position.x = clampf(global_position.x, -4500.0, 4500.0)
	global_position.z = clampf(global_position.z, -5500.0, 2000.0)

	# Sedikit redam selip samping agar mobil tidak terasa melayang.
	var local_velocity: Vector3 = global_transform.basis.inverse() * linear_velocity
	local_velocity.x = move_toward(local_velocity.x, 0.0, lateral_grip * delta)
	linear_velocity = global_transform.basis * local_velocity

	if global_position.y < -2.0:
		global_position.y = 0.4
		linear_velocity = Vector3.ZERO

	# Roda depan mengikuti kemudi (Y), seluruh roda berputar pada sumbu X.
	for pivot in front_wheel_pivots:
		pivot.rotation.y = current_steer

	var safe_radius: float = maxf(wheel_radius, 0.05)
	var spin_delta: float = (current_speed / safe_radius) * delta
	wheel_spin_angle = fposmod(wheel_spin_angle - spin_delta, TAU)
	for pivot in wheel_spin_pivots:
		pivot.rotation.x = wheel_spin_angle

	var drifting: bool = (
		(absf(current_speed) > 10.0 and absf(steering) > 0.55)
		or (drift_input and absf(current_speed) > 8.0)
	)
	tire_smoke_left.emitting = drifting
	tire_smoke_right.emitting = drifting

	for flame in exhaust_flames:
		flame.visible = nitro_active
		if nitro_active:
			flame.scale = Vector3(1.0, randf_range(0.75, 1.4), 1.0)

	if not is_dragging_cam and absf(current_speed) > 3.0:
		cam_yaw = lerpf(cam_yaw, -steering * 18.0, delta * 2.0)
		cam_pitch = lerpf(cam_pitch, -10.0, delta * 2.0)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var target_fov: float = camera_fov + clampf(absf(current_speed) / maxf(max_speed_mps, 0.1), 0.0, 1.2) * 12.0
	camera.fov = lerpf(camera.fov, target_fov, delta * 4.0)
