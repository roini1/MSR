extends CharacterBody3D
## Madura Street Racing - Vehicle Controller (Godot 4.3)
## Prioritizes player_car.glb, Anti-wobble wheel pivots, Direct HUD button binding.

const CAR_MODEL_CANDIDATES: Array[String] = [
	"res://assets/cars/player_car.glb",
	"res://assets/models/player_car.glb",
	"res://assets/player_car.glb",
	"res://player_car.glb",
	"res://assets/cars/player_car.gltf",
	"res://assets/models/player_car.gltf",
	"res://assets/player_car.gltf",
]

@export var max_speed: float = 72.0         # ~280 km/h
@export var reverse_speed: float = 18.0
@export var accel_rate: float = 28.0
@export var brake_rate: float = 42.0
@export var coast_drag: float = 10.5
@export var max_steer_deg: float = 28.0
@export var steer_speed: float = 9.0
@export var turn_rate: float = 2.15
@export var gravity: float = 26.0
@export var wheel_radius: float = 0.34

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

# Input dari HUD (dipakai oleh direct binding & alias)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer_left: float = 0.0
var touch_steer_right: float = 0.0
var touch_steer: float = 0.0
var touch_drift: bool = false
var touch_nos: bool = false

# Alias kompatibilitas dengan hud.gd versi lama
var throttle_input: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var is_drifting: bool = false
var is_nos: bool = false


func _ready() -> void:
	add_to_group("player_vehicle")
	_ensure_collision()
	_ensure_car_model()
	_ensure_camera()
	if car_model != null:
		_setup_wheels_from_model(car_model)
		_upgrade_car_visuals()
	call_deferred("_bind_hud_buttons_direct")


func _ensure_collision() -> void:
	for child in get_children():
		if child is CollisionShape3D:
			return
	var col: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(1.9, 1.15, 4.35)
	col.shape = box
	col.position = Vector3(0.0, 0.72, 0.0)
	add_child(col)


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
	# 1. Pakai model kalau sudah ada di dalam scene
	for child in get_children():
		if child is Node3D and (child.name == "CarModel" or child.name.to_lower().contains("porsche") or child.name.to_lower().contains("player_car") or child.name.to_lower().contains("car")):
			if child.get_child_count() > 0 or child is MeshInstance3D:
				car_model = child as Node3D
				return

	var model_path: String = ""

	# 2. Cek pilihan dari GameState jika ada
	if has_node("/root/GameState"):
		var custom_path = get_node("/root/GameState").get("selected_car_path")
		if custom_path != null and str(custom_path).strip_edges() != "" and ResourceLoader.exists(str(custom_path)):
			model_path = str(custom_path)

	# 3. Cek path langsung player_car.glb
	if model_path == "":
		for candidate in CAR_MODEL_CANDIDATES:
			if ResourceLoader.exists(candidate):
				model_path = candidate
				break

	# 4. Auto-scan folder aset (prioritas player_car)
	if model_path == "":
		model_path = _find_car_glb_recursive("res://assets/cars")
	if model_path == "":
		model_path = _find_car_glb_recursive("res://assets")

	if model_path != "" and ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path) as PackedScene
		if packed != null:
			car_model = packed.instantiate() as Node3D
			car_model.name = "CarModel"
			add_child(car_model)
			print("MSR: Loaded car model -> ", model_path)
			return

	# Fallback kotak merah kalau benar-benar tidak ditemukan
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
	mat.albedo_color = Color(0.85, 0.12, 0.12)
	mat.metallic = 0.75
	mat.roughness = 0.18
	body.material_override = mat
	car_model.add_child(body)


func _ensure_camera() -> void:
	follow_cam_pivot = find_child("FollowCamPivot", true, false) as Node3D
	follow_cam = find_child("FollowCamera", true, false) as Camera3D
	if follow_cam == null:
		follow_cam = find_child("Camera3D", true, false) as Camera3D

	if follow_cam_pivot == null:
		follow_cam_pivot = Node3D.new()
		follow_cam_pivot.name = "FollowCamPivot"
		follow_cam_pivot.position = Vector3(0.0, 1.85, 0.0)
		add_child(follow_cam_pivot)

	if follow_cam == null:
		follow_cam = Camera3D.new()
		follow_cam.name = "FollowCamera"
		follow_cam.position = Vector3(0.0, 1.45, 5.8)
		follow_cam.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
		follow_cam.fov = 66.0
		follow_cam.far = 5500.0
		follow_cam_pivot.add_child(follow_cam)
	follow_cam.make_current()


# ==============================================================================
# BINDING LANGSUNG TOMBOL HUD (GAS, REM, DRIFT, NOS, KIRI/KANAN)
# ==============================================================================
func _bind_hud_buttons_direct() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return

	for node in root.find_children("*", "BaseButton", true, false):
		var btn: BaseButton = node as BaseButton
		if btn == null:
			continue
		var txt: String = ""
		if btn is Button:
			txt = (btn as Button).text.to_upper().strip_edges()
		var nm: String = btn.name.to_lower()

		if txt == "GAS" or "gas" in nm or "throttle" in nm or "accel" in nm:
			btn.button_down.connect(func(): touch_throttle = 1.0)
			btn.button_up.connect(func(): touch_throttle = 0.0)
		elif txt == "REM" or "rem" in nm or "brake" in nm:
			btn.button_down.connect(func(): touch_brake = 1.0)
			btn.button_up.connect(func(): touch_brake = 0.0)
		elif txt == "DRIFT" or "drift" in nm:
			btn.button_down.connect(func(): touch_drift = true)
			btn.button_up.connect(func(): touch_drift = false)
		elif txt == "NOS" or "nos" in nm or "nitro" in nm or "boost" in nm:
			btn.button_down.connect(func(): touch_nos = true)
			btn.button_up.connect(func(): touch_nos = false)
		elif txt == "◀" or txt == "<" or "left" in nm or "kiri" in nm:
			btn.button_down.connect(func(): touch_steer_left = 1.0)
			btn.button_up.connect(func(): touch_steer_left = 0.0)
		elif txt == "▶" or txt == ">" or "right" in nm or "kanan" in nm:
			btn.button_down.connect(func(): touch_steer_right = 1.0)
			btn.button_up.connect(func(): touch_steer_right = 0.0)


func set_throttle(v: float) -> void: touch_throttle = v
func set_brake(v: float) -> void: touch_brake = v
func set_steer(v: float) -> void: touch_steer = v
func set_drift(v: bool) -> void: touch_drift = v
func set_nos(v: bool) -> void: touch_nos = v


# ==============================================================================
# SETUP BAN ANTI-OLENG (AABB CENTER) & DETEKSI DEPAN/BELAKANG PAKAI Z
# ==============================================================================
func _setup_wheels_from_model(model_root: Node3D) -> void:
	front_steer_pivots.clear()
	front_spin_pivots.clear()
	rear_spin_pivots.clear()

	var wheel_meshes: Array[MeshInstance3D] = []
	_find_wheel_meshes(model_root, wheel_meshes)
	if wheel_meshes.is_empty():
		return

	var avg_z: float = 0.0
	var centers: Array[Vector3] = []
	for mi in wheel_meshes:
		var local_box: AABB = mi.mesh.get_aabb()
		var center_world: Vector3 = mi.global_transform * local_box.get_center()
		centers.append(center_world)
		avg_z += center_world.z
	avg_z /= float(wheel_meshes.size())

	for i in range(wheel_meshes.size()):
		var mi: MeshInstance3D = wheel_meshes[i]
		var center_world: Vector3 = centers[i]
		var is_front: bool = center_world.z < avg_z

		var orig_global: Transform3D = mi.global_transform
		var orig_parent: Node = mi.get_parent()

		var steer_pivot: Node3D = Node3D.new()
		steer_pivot.name = ("WheelF_Steer_" if is_front else "WheelR_Steer_") + str(i)
		add_child(steer_pivot)
		steer_pivot.global_position = center_world
		steer_pivot.global_basis = global_basis

		var spin_pivot: Node3D = Node3D.new()
		spin_pivot.name = ("WheelF_Spin_" if is_front else "WheelR_Spin_") + str(i)
		steer_pivot.add_child(spin_pivot)

		if orig_parent != null:
			orig_parent.remove_child(mi)
		spin_pivot.add_child(mi)
		mi.global_transform = orig_global

		if is_front:
			front_steer_pivots.append(steer_pivot)
			front_spin_pivots.append(spin_pivot)
		else:
			rear_spin_pivots.append(spin_pivot)


func _find_wheel_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var n: String = mi.name.to_lower()
			var pn: String = mi.get_parent().name.to_lower() if mi.get_parent() != null else ""
			var key: String = n + " " + pn
			if (
				"wheel" in key or "tire" in key or "tyre" in key or "rim" in key or
				"ban" in key or "roda" in key or "velg" in key
			):
				if not ("steer" in key and "wheel" in key):
					out.append(mi)
	for child in node.get_children():
		_find_wheel_meshes(child, out)


func _upgrade_car_visuals() -> void:
	if car_model == null:
		return
	_apply_clearcoat_recursive(car_model)

	if find_child("Headlight_L", true, false) == null:
		for side in [-0.68, 0.68]:
			var head: SpotLight3D = SpotLight3D.new()
			head.name = "Headlight_" + ("L" if side < 0.0 else "R")
			head.position = Vector3(side, 0.68, -2.05)
			head.rotation_degrees = Vector3(-7.0, 0.0, 0.0)
			head.light_color = Color(1.0, 0.94, 0.82)
			head.light_energy = 14.0
			head.spot_range = 65.0
			head.spot_angle = 36.0
			head.spot_attenuation = 1.15
			head.shadow_enabled = true
			add_child(head)

	if find_child("TailLightBounce", true, false) == null:
		var tail_glow: OmniLight3D = OmniLight3D.new()
		tail_glow.name = "TailLightBounce"
		tail_glow.position = Vector3(0.0, 0.58, 2.45)
		tail_glow.light_color = Color(1.0, 0.08, 0.06)
		tail_glow.light_energy = 4.2
		tail_glow.omni_range = 9.0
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
						sm.clearcoat_enabled = true
						sm.clearcoat = 1.0
						sm.clearcoat_roughness = 0.06
						if sm.metallic > 0.25 or n_low.contains("body") or n_low.contains("paint") or n_low.contains("car"):
							sm.roughness = minf(sm.roughness, 0.22)
					mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_apply_clearcoat_recursive(child)


# ==============================================================================
# FISIKA & UPDATE BAN
# ==============================================================================
func _physics_process(delta: float) -> void:
	var throttle: float = 0.0
	var brake: float = 0.0
	var steer_in: float = 0.0
	var drift: bool = touch_drift or is_drifting
	var nos: bool = touch_nos or is_nos

	if vehicle_active:
		throttle = maxf(maxf(touch_throttle, throttle_input), 1.0 if Input.is_action_pressed("ui_up") else 0.0)
		brake = maxf(maxf(touch_brake, brake_input), 1.0 if Input.is_action_pressed("ui_down") else 0.0)
		var btn_steer: float = touch_steer_left - touch_steer_right
		steer_in = clampf(touch_steer + steer_input + btn_steer + Input.get_axis("ui_right", "ui_left"), -1.0, 1.0)
		if Input.is_key_pressed(KEY_SPACE):
			drift = true
		if Input.is_key_pressed(KEY_SHIFT):
			nos = true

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

	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	move_and_slide()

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
	touch_throttle = 0.0
	touch_brake = 0.0
	touch_steer = 0.0
	touch_steer_left = 0.0
	touch_steer_right = 0.0
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	touch_drift = false
	touch_nos = false


func set_vehicle_active(active: bool) -> void:
	vehicle_active = active


func get_speed_kmh() -> float:
	return absf(_current_speed) * 3.6
