extends CharacterBody3D
## Madura Street Racing - Vehicle Controller (Godot 4.3)
## Fix: Smart wheel spin, clearcoat car visuals, orbit camera, flat-bottom collision, lock on exit.

const CAR_MODEL_CANDIDATES: Array[String] = [
	"res://assets/cars/player_car.glb",
	"res://assets/models/player_car.glb",
	"res://assets/player_car.glb",
	"res://player_car.glb",
	"res://assets/cars/player_car.gltf",
	"res://assets/models/player_car.gltf",
	"res://assets/player_car.gltf",
]

@export var model_yaw_offset_deg: float = 180.0
@export var max_speed: float = 72.0
@export var reverse_speed: float = 18.0
@export var accel_rate: float = 28.0
@export var brake_rate: float = 42.0
@export var coast_drag: float = 10.5
@export var max_steer_deg: float = 28.0
@export var steer_speed: float = 9.0
@export var turn_rate: float = 2.15
@export var gravity: float = 26.0
@export var wheel_radius: float = 0.34

@export var cam_sensitivity: float = 0.25
@export var cam_min_pitch_deg: float = -35.0
@export var cam_max_pitch_deg: float = -4.0

var vehicle_active: bool = true
var car_model: Node3D = null
var follow_cam_pivot: Node3D = null
var follow_cam: Camera3D = null

var front_steer_pivots: Array[Node3D] = []
var front_spin_pivots: Array[Node3D] = []
var rear_spin_pivots: Array[Node3D] = []

var _current_speed: float = 0.0
var _steer_angle: float = 0.0
var _wheel_spin_angle: float = 0.0
var _auto_collision: CollisionShape3D = null

var _cam_yaw: float = 0.0
var _cam_pitch: float = -10.0
var _cam_touch_id: int = -1

var throttle_input: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var drift_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0


func _ready() -> void:
	add_to_group("player_vehicle")
	# Keep the CharacterBody grounded without tiny contact oscillations.
	floor_snap_length = 0.45
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.035
	_ensure_collision()
	_ensure_car_model()
	_ensure_camera()
	if car_model != null:
		call_deferred("_post_model_setup")


func _post_model_setup() -> void:
	if car_model == null:
		return
	_setup_wheels_from_model(car_model)
	_fit_collision_to_model()
	_upgrade_car_visuals()


func _ensure_collision() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			return
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.9, 1.15, 4.35)
	col.shape = box
	col.position = Vector3(0.0, 0.575, 0.0) # Fallback sebelum ukuran model tersedia.
	add_child(col)
	_auto_collision = col


func _find_car_glb_recursive(folder: String) -> String:
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return ""
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	var fallback_path: String = ""
	while entry != "":
		if not entry.begins_with("."):
			var full_path: String = folder.path_join(entry)
			if dir.current_is_dir():
				var nested: String = _find_car_glb_recursive(full_path)
				if nested != "":
					if nested.to_lower().contains("player_car"):
						dir.list_dir_end()
						return nested
					if fallback_path == "":
						fallback_path = nested
			else:
				var low: String = entry.to_lower()
				if low.ends_with(".glb") or low.ends_with(".gltf"):
					if "player_car" in low:
						dir.list_dir_end()
						return full_path
					if fallback_path == "" and not ("env" in low or "bridge" in low or "suramadu" in low or low == "player.glb" or low == "player.gltf"):
						fallback_path = full_path
		entry = dir.get_next()
	dir.list_dir_end()
	return fallback_path


func _ensure_car_model() -> void:
	for child in get_children():
		if child is Node3D and (child.name == "CarModel" or child.name.to_lower().contains("porsche") or child.name.to_lower().contains("player_car") or child.name.to_lower().contains("car")):
			if child.get_child_count() > 0 or child is MeshInstance3D:
				car_model = child as Node3D
				car_model.rotation_degrees.y = model_yaw_offset_deg
				return

	var model_path: String = ""
	if has_node("/root/GameState"):
		var custom_path = get_node("/root/GameState").get("selected_car_path")
		if custom_path != null and str(custom_path).strip_edges() != "" and ResourceLoader.exists(str(custom_path)):
			model_path = str(custom_path)

	if model_path == "":
		for candidate in CAR_MODEL_CANDIDATES:
			if ResourceLoader.exists(candidate):
				model_path = candidate
				break

	if model_path == "":
		model_path = _find_car_glb_recursive("res://assets/cars")
	if model_path == "":
		model_path = _find_car_glb_recursive("res://assets")

	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path) as PackedScene
		if packed != null:
			car_model = packed.instantiate() as Node3D
			car_model.name = "CarModel"
			car_model.rotation_degrees.y = model_yaw_offset_deg
			add_child(car_model)
			print("MSR: Loaded car model -> ", model_path)
			return

	push_warning("MSR: player_car.glb tidak ditemukan di res://assets/")
	car_model = Node3D.new()
	car_model.name = "CarModel"
	add_child(car_model)
	var body: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = Vector3(1.86, 0.72, 4.2)
	body.mesh = bm
	body.position = Vector3(0.0, 0.62, 0.0)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.88, 0.14, 0.14)
	body.material_override = mat
	car_model.add_child(body)


func _fit_collision_to_model() -> void:
	# Fit the physics body to the imported vehicle's actual mesh bounds instead
	# of assuming every selectable car has the same dimensions as the Porsche.
	if car_model == null or _auto_collision == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_all_meshes(car_model, meshes)
	if meshes.is_empty():
		return
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for mi in meshes:
		if mi.mesh == null:
			continue
		var mesh_transform: Transform3D = global_transform.affine_inverse() * mi.global_transform
		var bounds: AABB = mesh_transform * mi.mesh.get_aabb()
		min_p = min_p.min(bounds.position)
		max_p = max_p.max(bounds.position + bounds.size)
	if min_p.x >= max_p.x or min_p.y >= max_p.y or min_p.z >= max_p.z:
		return
	var dimensions := max_p - min_p
	var fitted := Vector3(
		clampf(dimensions.x * 0.94, 1.35, 3.2),
		clampf(dimensions.y * 0.82, 0.75, 2.8),
		clampf(dimensions.z * 0.94, 2.8, 8.0)
	)
	var box := _auto_collision.shape as BoxShape3D
	if box == null:
		box = BoxShape3D.new()
		_auto_collision.shape = box
	box.size = fitted
	_auto_collision.position = (min_p + max_p) * 0.5
	print("MSR: Collision disesuaikan dengan model kendaraan: ", fitted)


func _ensure_camera() -> void:
	follow_cam_pivot = find_child("FollowCamPivot", true, false) as Node3D
	follow_cam = find_child("FollowCamera", true, false) as Camera3D
	if follow_cam == null:
		follow_cam = find_child("Camera3D", true, false) as Camera3D

	if follow_cam_pivot == null:
		follow_cam_pivot = Node3D.new()
		follow_cam_pivot.name = "FollowCamPivot"
		follow_cam_pivot.position = Vector3(0.0, 1.55, 0.0)
		add_child(follow_cam_pivot)

	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		follow_cam.position = Vector3(0.0, 0.85, 5.8)
		follow_cam.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
		follow_cam.fov = 66.0
		follow_cam.far = 6500.0
		follow_cam_pivot.add_child(follow_cam)

	follow_cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)
	if vehicle_active:
		follow_cam.make_current()


func _unhandled_input(event: InputEvent) -> void:
	if not vehicle_active or follow_cam_pivot == null:
		return

	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			var in_bottom_controls: bool = touch.position.y > vp_size.y * 0.62
			var in_top_buttons: bool = touch.position.y < vp_size.y * 0.22 and (touch.position.x < vp_size.x * 0.25 or touch.position.x > vp_size.x * 0.78)
			if not in_bottom_controls and not in_top_buttons and _cam_touch_id == -1:
				_cam_touch_id = touch.index
		elif touch.index == _cam_touch_id:
			_cam_touch_id = -1

	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _cam_touch_id:
			_cam_yaw -= drag.relative.x * cam_sensitivity
			_cam_pitch = clampf(_cam_pitch - drag.relative.y * cam_sensitivity, cam_min_pitch_deg, cam_max_pitch_deg)
			follow_cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)


# ==============================================================================
# DETEKSI BAN GANDA: KEYWORD (3 LEVEL PARENT) + FALLBACK POSISI 3D (SKETCHFAB)
# ==============================================================================
func _collect_all_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			out.append(mi)
	for child in node.get_children():
		_collect_all_meshes(child, out)


func _has_wheel_keyword(mi: MeshInstance3D, root: Node) -> bool:
	var cur: Node = mi
	for _depth in range(4):
		if cur == null or cur == root:
			break
		var k: String = cur.name.to_lower()
		if (
			"wheel" in k or "tire" in k or "tyre" in k or "rim" in k or
			"ban" in k or "roda" in k or "velg" in k or "hub" in k
		):
			if not ("steer" in k and "wheel" in k):
				return true
		cur = cur.get_parent()
	return false


func _setup_wheels_from_model(model_root: Node3D) -> void:
	front_steer_pivots.clear()
	front_spin_pivots.clear()
	rear_spin_pivots.clear()

	var all_meshes: Array[MeshInstance3D] = []
	_collect_all_meshes(model_root, all_meshes)
	if all_meshes.is_empty():
		return

	var min_p: Vector3 = Vector3(1e9, 1e9, 1e9)
	var max_p: Vector3 = Vector3(-1e9, -1e9, -1e9)
	for mi in all_meshes:
		var aabb_world: AABB = (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
		min_p = min_p.min(aabb_world.position)
		max_p = max_p.max(aabb_world.position + aabb_world.size)

	var car_size: Vector3 = max_p - min_p
	var car_center: Vector3 = (min_p + max_p) * 0.5

	var wheel_meshes: Array[MeshInstance3D] = []
	for mi in all_meshes:
		if _has_wheel_keyword(mi, model_root):
			wheel_meshes.append(mi)

	if wheel_meshes.size() < 4:
		wheel_meshes.clear()
		for mi in all_meshes:
			var local_box: AABB = (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
			var c: Vector3 = local_box.get_center()
			var s: Vector3 = local_box.size
			var near_bottom: bool = c.y < min_p.y + car_size.y * 0.45
			var near_side: bool = absf(c.x - car_center.x) > car_size.x * 0.24
			var near_ends: bool = absf(c.z - car_center.z) > car_size.z * 0.18
			var wheel_like_size: bool = s.y > 0.25 and s.y < 1.05 and s.z > 0.25 and s.z < 1.05 and s.x < 0.65
			if near_bottom and near_side and near_ends and wheel_like_size:
				wheel_meshes.append(mi)

	if wheel_meshes.is_empty():
		print("MSR: Tidak ada mesh ban terdeteksi; wheel rig dilewati agar model tetap stabil.")
		return

	var buckets: Dictionary = {
		"FL": [], "FR": [], "RL": [], "RR": []
	}
	for mi in wheel_meshes:
		var local_box: AABB = (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
		var c: Vector3 = local_box.get_center()
		var is_front: bool = c.z < car_center.z
		var is_left: bool = c.x < car_center.x
		var key: String = ("F" if is_front else "R") + ("L" if is_left else "R")
		(buckets[key] as Array).append(mi)

	# Do not build partial pivots: a missing/misclassified wheel can pull
	# the model around its origin and make the car look unstable.
	for key in ["FL", "FR", "RL", "RR"]:
		if (buckets[key] as Array).is_empty():
			print("MSR: Wheel rig dilewati; posisi ", key, " tidak terdeteksi dengan aman.")
			return

	for key in ["FL", "FR", "RL", "RR"]:
		var group: Array = buckets[key]
		if group.is_empty():
			continue

		var avg_world: Vector3 = Vector3.ZERO
		for m_obj in group:
			var mi: MeshInstance3D = m_obj as MeshInstance3D
			avg_world += mi.global_transform * mi.mesh.get_aabb().get_center()
		avg_world /= float(group.size())

		var is_front: bool = key.begins_with("F")
		var steer_pivot: Node3D = Node3D.new()
		steer_pivot.name = "WheelPivot_Steer_" + key
		add_child(steer_pivot)
		steer_pivot.global_position = avg_world
		steer_pivot.global_basis = global_basis

		var spin_pivot: Node3D = Node3D.new()
		spin_pivot.name = "WheelPivot_Spin_" + key
		steer_pivot.add_child(spin_pivot)

		for m_obj in group:
			var mi: MeshInstance3D = m_obj as MeshInstance3D
			var orig_global: Transform3D = mi.global_transform
			var orig_parent: Node = mi.get_parent()
			if orig_parent != null:
				orig_parent.remove_child(mi)
			spin_pivot.add_child(mi)
			mi.global_transform = orig_global

		if is_front:
			front_steer_pivots.append(steer_pivot)
			front_spin_pivots.append(spin_pivot)
		else:
			rear_spin_pivots.append(spin_pivot)

	print("MSR: Wheel pivots siap -> depan: ", front_spin_pivots.size(), ", belakang: ", rear_spin_pivots.size())


func _upgrade_car_visuals() -> void:
	if car_model == null:
		return
	_apply_clearcoat_recursive(car_model)

	if find_child("CarRimLight", true, false) == null:
		var rim: OmniLight3D = OmniLight3D.new()
		rim.name = "CarRimLight"
		rim.position = Vector3(0.0, 2.8, 2.2)
		rim.light_color = Color(0.75, 0.88, 1.0)
		rim.light_energy = 3.2
		rim.omni_range = 8.5
		rim.shadow_enabled = false
		add_child(rim)

	if find_child("Headlight_L", true, false) == null:
		for side in [-0.68, 0.68]:
			var head: SpotLight3D = SpotLight3D.new()
			head.name = "Headlight_" + ("L" if side < 0.0 else "R")
			head.position = Vector3(side, 0.68, -2.05)
			head.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
			head.light_color = Color(1.0, 0.94, 0.82)
			head.light_energy = 16.0
			head.spot_range = 70.0
			head.spot_angle = 38.0
			head.spot_attenuation = 1.1
			head.shadow_enabled = false
			add_child(head)

	if find_child("TailLightBounce", true, false) == null:
		var tail_glow: OmniLight3D = OmniLight3D.new()
		tail_glow.name = "TailLightBounce"
		tail_glow.position = Vector3(0.0, 0.58, 2.45)
		tail_glow.light_color = Color(1.0, 0.08, 0.06)
		tail_glow.light_energy = 5.0
		tail_glow.omni_range = 10.0
		add_child(tail_glow)


func _apply_clearcoat_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var n_low: String = mi.name.to_lower()
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var sm: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
					if not (
						n_low.contains("tire") or n_low.contains("tyre") or
						n_low.contains("ban") or n_low.contains("interior")
					):
						if sm.albedo_color.v < 0.25 and sm.metallic > 0.35:
							sm.albedo_color = sm.albedo_color.lightened(0.18)
						sm.clearcoat_enabled = true
						sm.clearcoat = 1.0
						sm.clearcoat_roughness = 0.08
						sm.roughness = minf(sm.roughness, 0.28)
					mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_apply_clearcoat_recursive(child)


# ==============================================================================
# FISIKA & UPDATE BAN
# ==============================================================================
func _physics_process(delta: float) -> void:
	if not vehicle_active:
		velocity = Vector3.ZERO
		return

	var throttle: float = maxf(throttle_input, 1.0 if Input.is_action_pressed("ui_up") else 0.0)
	var brake: float = maxf(brake_input, 1.0 if Input.is_action_pressed("ui_down") else 0.0)
	var steer_in: float = clampf(steer_input + Input.get_axis("ui_right", "ui_left"), -1.0, 1.0)
	var drift: bool = drift_input or Input.is_key_pressed(KEY_SPACE)
	var nos: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 1.0

	if nos:
		nitro = maxf(0.0, nitro - 32.0 * delta)
	else:
		nitro = minf(100.0, nitro + (18.0 if drift else 8.0) * delta)

	var target_max: float = max_speed * (1.28 if nos else 1.0)
	var boost_mul: float = 1.45 if nos else 1.0

	if throttle > 0.01:
		_current_speed += accel_rate * throttle * boost_mul * delta
	elif brake > 0.01:
		if _current_speed > 0.6:
			_current_speed -= brake_rate * brake * delta
		else:
			_current_speed -= accel_rate * 0.65 * brake * delta
	else:
		_current_speed = move_toward(_current_speed, 0.0, coast_drag * delta)

	_current_speed = clampf(_current_speed, -reverse_speed, target_max)

	var speed_factor: float = clampf(absf(_current_speed) / 8.0, 0.0, 1.0)
	var dir_sign: float = 1.0 if _current_speed >= -0.05 else -1.0
	var drift_mul: float = 1.38 if drift else 1.0
	rotate_y(steer_in * turn_rate * drift_mul * speed_factor * dir_sign * delta)

	var forward_dir: Vector3 = -global_transform.basis.z
	velocity.x = forward_dir.x * _current_speed
	velocity.z = forward_dir.z * _current_speed

	if is_on_floor():
		# Remove residual vertical velocity while resting on the road.
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()
	if is_on_floor() and absf(velocity.y) < 0.08:
		velocity.y = 0.0

	var target_steer_rad: float = deg_to_rad(max_steer_deg) * steer_in
	_update_wheel_visuals(delta, _current_speed, target_steer_rad)


func _update_wheel_visuals(delta: float, forward_speed: float, target_steer_rad: float) -> void:
	_steer_angle = lerpf(_steer_angle, target_steer_rad, clampf(delta * steer_speed, 0.0, 1.0))
	_wheel_spin_angle += (forward_speed / maxf(wheel_radius, 0.1)) * delta

	for sp in front_steer_pivots:
		sp.rotation = Vector3(0.0, _steer_angle, 0.0)
	for spin in front_spin_pivots:
		spin.rotation = Vector3(-_wheel_spin_angle, 0.0, 0.0)
	for spin in rear_spin_pivots:
		spin.rotation = Vector3(-_wheel_spin_angle, 0.0, 0.0)


func stop_for_exit() -> void:
	_current_speed = 0.0
	velocity = Vector3.ZERO
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	drift_input = false
	nitro_input = false
	_cam_touch_id = -1


func set_vehicle_active(active: bool) -> void:
	vehicle_active = active
	if not active:
		stop_for_exit()
	elif follow_cam != null:
		follow_cam.make_current()


func get_speed_kmh() -> float:
	return absf(_current_speed) * 3.6
