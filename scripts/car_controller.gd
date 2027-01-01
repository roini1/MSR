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
@export var reverse_speed: float = 8.0
@export var accel_rate: float = 7.5
@export var brake_rate: float = 10.5
@export var coast_drag: float = 2.5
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
var _lateral_speed: float = 0.0
var current_gear: String = "N"
var _gear_torque_factor: float = 1.0
var _steer_angle: float = 0.0
var _wheel_spin_angle: float = 0.0
var _auto_collision: CollisionShape3D = null

var _cam_yaw: float = 0.0
var _cam_pitch: float = -10.0
var _target_cam_yaw: float = 0.0
var _target_cam_pitch: float = -10.0
var _cam_touch_id: int = -1
var _smoothed_throttle: float = 0.0
var _smoothed_brake: float = 0.0
var _smoothed_steer: float = 0.0
var _visual_roll: float = 0.0
var _visual_pitch: float = 0.0
var _base_camera_fov: float = 66.0
var brake_light_material: StandardMaterial3D = null
var reverse_light_material: StandardMaterial3D = null
var _nitro_speed_multiplier: float = 1.28
var _nitro_torque_multiplier: float = 1.45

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
	_apply_selected_car_stats()
	_ensure_collision()
	_ensure_car_model()
	_ensure_camera()
	if car_model != null:
		call_deferred("_post_model_setup")


func _post_model_setup() -> void:
	if car_model == null:
		return
	# Use the model-agnostic rig: it measures the source GLB, normalises it to
	# real-world 4.6 m length, recentres the chassis on its tyres and only rigs
	# wheel clusters it can identify confidently.
	var rig_data: Dictionary = MSRCarRig.rig(car_model, {"target_length": 4.291})
	front_steer_pivots.clear()
	front_spin_pivots.clear()
	rear_spin_pivots.clear()
	for pivot in rig_data.get("steer_pivots", []):
		if pivot is Node3D:
			front_steer_pivots.append(pivot as Node3D)
	for pivot in rig_data.get("spin_pivots", []):
		if pivot is Node3D:
			# This list contains all verified wheel spin pivots (front + rear).
			front_spin_pivots.append(pivot as Node3D)
	wheel_radius = float(rig_data.get("wheel_radius", wheel_radius))
	_fit_collision_to_model()
	_upgrade_car_visuals()


func _apply_selected_car_stats() -> void:
	if not has_node("/root/GameState"):
		return
	var state: Node = get_node("/root/GameState")
	if not state.has_method("get_selected_car"):
		return
	var selected: Dictionary = state.call("get_selected_car")
	var engine_level := clampi(int(state.get("engine_level")), 0, 5)
	var handling_level := clampi(int(state.get("handling_level")), 0, 5)
	var nitro_level := clampi(int(state.get("nitro_level")), 0, 5)

	var base_force := float(selected.get("base_force", 3200.0))
	var upgraded_force := base_force + float(engine_level) * 450.0
	var force_ratio := clampf(upgraded_force / 3200.0, 0.75, 2.0)
	accel_rate *= force_ratio
	max_speed += float(engine_level) * 1.8

	var base_steer := float(selected.get("base_steer", 0.44))
	var upgraded_steer := base_steer + float(handling_level) * 0.025
	max_steer_deg = rad_to_deg(clampf(upgraded_steer, 0.30, 0.72))
	turn_rate *= clampf(upgraded_steer / 0.44, 0.75, 1.35)

	var base_nitro := float(selected.get("base_nitro", 1.75))
	var upgraded_nitro := base_nitro + float(nitro_level) * 0.12
	_nitro_speed_multiplier = clampf(1.0 + (upgraded_nitro - 1.0) * 0.37, 1.10, 1.55)
	_nitro_torque_multiplier = clampf(1.0 + (upgraded_nitro - 1.0) * 0.60, 1.20, 1.90)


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
		var state: Node = get_node("/root/GameState")
		if state.has_method("get_selected_car"):
			var selected: Dictionary = state.call("get_selected_car")
			var paths: Array = selected.get("paths", [])
			for candidate_path in paths:
				var candidate_text := str(candidate_path)
				if candidate_text != "" and ResourceLoader.exists(candidate_text):
					model_path = candidate_text
					break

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
		# MSRCarRig can hide clearly oversized junk/import artifacts. Do not let
		# those invisible meshes inflate the collision body around the Porsche.
		if mi.mesh == null or not mi.is_visible_in_tree():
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

	_target_cam_yaw = _cam_yaw
	_target_cam_pitch = _cam_pitch
	_base_camera_fov = follow_cam.fov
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
			_target_cam_yaw -= drag.relative.x * cam_sensitivity
			_target_cam_pitch = clampf(_target_cam_pitch - drag.relative.y * cam_sensitivity, cam_min_pitch_deg, cam_max_pitch_deg)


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


func _has_authored_front_lamps(node: Node) -> bool:
	# Imported GLBs use many naming conventions (headLight.001, Head_L,
	# lampu_depan, front_lamp, etc.). Detect the authored lamp meshes/lights
	# before adding the procedural pair, otherwise the same vehicle shows
	# two sets of lenses and overlapping beams.
	for child in node.get_children():
		var low := str(child.name).to_lower().replace(" ", "_").replace("-", "_")
		var is_front_lamp := (
			"headlight" in low or "head_light" in low or "headlamp" in low or
			"head_lamp" in low or "front_light" in low or "front_lamp" in low or
			"lampu_depan" in low or low.begins_with("head")
		)
		if is_front_lamp and (child is MeshInstance3D or child is Light3D):
			return true
		if _has_authored_front_lamps(child):
			return true
	return false


func _create_dynamic_front_lights() -> void:
	# Keep one lighting source: use the GLB's authored front lamps when present.
	if _has_authored_front_lamps(car_model):
		return
	if find_child("Headlight_L",true,false) != null or find_child("Headlight_R",true,false) != null:
		return
	if find_child("MSRDynamicFrontLights",true,false) != null:
		return
	var light_root := Node3D.new()
	light_root.name = "MSRDynamicFrontLights"
	add_child(light_root)
	for side in [-1.0,1.0]:
		var headlight := SpotLight3D.new()
		headlight.name = "Headlight_%s" % ("L" if side < 0.0 else "R")
		headlight.position = Vector3(side * 0.52, 0.78, -1.92)
		headlight.rotation_degrees.x = -3.0
		headlight.light_color = Color(1.0, 0.88, 0.68)
		headlight.light_energy = 1.65
		headlight.spot_range = 52.0
		headlight.spot_angle = 32.0
		headlight.shadow_enabled = false
		light_root.add_child(headlight)


func _has_authored_rear_lamps(node: Node) -> bool:
	for child in node.get_children():
		var low := str(child.name).to_lower()
		if (child is MeshInstance3D or child is Light3D) and (
			"brake" in low or "break" in low or "tail" in low or "stop" in low or
			"rear_light" in low or "rearlight" in low or "rear_lamp" in low or
			"taillight" in low or "tail_light" in low or "tail_lamp" in low or
			"back_light" in low or "backlight" in low or
			"lampu_belakang" in low or "lamp_belakang" in low
		):
			return true
		if _has_authored_rear_lamps(child):
			return true
	return false


func _create_dynamic_rear_lights() -> void:
	if car_model == null or not is_instance_valid(car_model):
		return
	if car_model.find_child("MSRDynamicRearLights",true,false) != null:
		return
	# Many imported GLBs already contain their own brake/tail-light meshes.
	# Adding a second fixed-position pair made lamps double and float outside
	# cars with different scales. Only create a pair when the model has none.
	if _has_authored_rear_lamps(car_model):
		return

	var meshes: Array[MeshInstance3D] = []
	_collect_all_meshes(car_model,meshes)
	var bounds := AABB()
	var first := true
	var inverse := car_model.global_transform.affine_inverse()
	for mi in meshes:
		if mi.mesh == null:
			continue
		var local_bounds: AABB = (inverse * mi.global_transform) * mi.mesh.get_aabb()
		bounds = local_bounds if first else bounds.merge(local_bounds)
		first = false
	if first or bounds.size.x < 0.5 or bounds.size.z < 1.0:
		return

	var light_root := Node3D.new()
	light_root.name = "MSRDynamicRearLights"
	car_model.add_child(light_root)
	brake_light_material = StandardMaterial3D.new()
	brake_light_material.albedo_color = Color(0.72,0.025,0.018)
	brake_light_material.emission_enabled = true
	brake_light_material.emission = Color(1.0,0.025,0.008)
	brake_light_material.emission_energy_multiplier = 0.42
	brake_light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	# Car forward is local -Z; the rear fascia is therefore at the +Z bound.
	var rear_z := bounds.position.z + bounds.size.z * 0.485
	var lamp_y := bounds.position.y + bounds.size.y * 0.56
	var lamp_x := bounds.size.x * 0.32
	var lamp_size := Vector3(
		clampf(bounds.size.x * 0.22,0.24,0.58),
		clampf(bounds.size.y * 0.075,0.055,0.13),
		0.035
	)
	for side in [-1.0,1.0]:
		var brake_lamp := MeshInstance3D.new()
		brake_lamp.name = "BrakeLamp_%s" % ("L" if side < 0.0 else "R")
		var brake_mesh := BoxMesh.new()
		brake_mesh.size = lamp_size
		brake_lamp.mesh = brake_mesh
		brake_lamp.position = Vector3(side * lamp_x,lamp_y,rear_z)
		brake_lamp.material_override = brake_light_material
		light_root.add_child(brake_lamp)


func _update_dynamic_rear_lights(brake_strength: float) -> void:
	if brake_light_material != null:
		brake_light_material.emission_energy_multiplier = 2.6 if brake_strength > 0.08 else 0.42
	if reverse_light_material != null:
		reverse_light_material.emission_energy_multiplier = 1.35 if _current_speed < -0.35 else 0.05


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

	_create_dynamic_rear_lights()
	_create_dynamic_front_lights()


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
func _update_transmission_state() -> void:
	# The 1978-era 930 uses a four-speed manual gearbox. The mobile build
	# emulates its four ratios automatically until dedicated shift controls exist.
	if _current_speed < -0.55:
		current_gear = "R"
		_gear_torque_factor = 0.55
		return
	if absf(_current_speed) < 0.55:
		current_gear = "N"
		_gear_torque_factor = 1.0
		return

	var kmh := absf(_current_speed) * 3.6
	match current_gear:
		"1":
			if kmh >= 59.0:
				current_gear = "2"
		"2":
			if kmh < 48.0:
				current_gear = "1"
			elif kmh >= 108.0:
				current_gear = "3"
		"3":
			if kmh < 94.0:
				current_gear = "2"
			elif kmh >= 166.0:
				current_gear = "4"
		"4":
			if kmh < 150.0:
				current_gear = "3"
		_:
			current_gear = "1" if kmh < 59.0 else ("2" if kmh < 108.0 else ("3" if kmh < 166.0 else "4"))

	match current_gear:
		"1":
			_gear_torque_factor = 1.0
		"2":
			_gear_torque_factor = 0.80
		"3":
			_gear_torque_factor = 0.64
		"4":
			_gear_torque_factor = 0.52
		_:
			_gear_torque_factor = 1.0


func _physics_process(delta: float) -> void:
	if not vehicle_active:
		velocity = Vector3.ZERO
		return

	var raw_throttle: float = maxf(throttle_input, 1.0 if Input.is_action_pressed("ui_up") else 0.0)
	var raw_brake: float = maxf(brake_input, 1.0 if Input.is_action_pressed("ui_down") else 0.0)
	var raw_steer: float = clampf(steer_input + Input.get_axis("ui_right", "ui_left"), -1.0, 1.0)
	var drift: bool = drift_input or Input.is_key_pressed(KEY_SPACE)
	var nos: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 1.0
	_update_transmission_state()

	# Filter touch input so steering and pedals ease in naturally instead of
	# snapping between 0 and 100 percent on mobile.
	_smoothed_throttle = lerpf(_smoothed_throttle, raw_throttle, 1.0 - exp(-delta * 13.0))
	_smoothed_brake = lerpf(_smoothed_brake, raw_brake, 1.0 - exp(-delta * 19.0))
	_smoothed_steer = lerpf(_smoothed_steer, raw_steer, 1.0 - exp(-delta * 10.5))
	var throttle := _smoothed_throttle
	var brake := _smoothed_brake
	var steer_in := _smoothed_steer
	_update_dynamic_rear_lights(brake)

	if nos:
		nitro = maxf(0.0, nitro - 32.0 * delta)
	else:
		nitro = minf(100.0, nitro + (18.0 if drift else 8.0) * delta)

	var target_max: float = max_speed * (_nitro_speed_multiplier if nos else 1.0)
	var boost_mul: float = _nitro_torque_multiplier if nos else 1.0
	if throttle > 0.01:
		# A mild torque falloff keeps the Porsche quick off the line without
		# allowing unrealistic acceleration all the way to terminal speed.
		var torque_speed_ratio := clampf(absf(_current_speed) / maxf(target_max,1.0),0.0,1.0)
		var torque_factor := lerpf(1.0,0.48,torque_speed_ratio)
		_current_speed += accel_rate * throttle * boost_mul * torque_factor * _gear_torque_factor * delta
	elif brake > 0.01:
		if _current_speed > 0.6:
			_current_speed -= brake_rate * brake * delta
		elif _current_speed < -0.6:
			# Brake must reduce reverse speed toward zero, not accelerate backward.
			_current_speed += brake_rate * brake * delta
		else:
			_current_speed -= accel_rate * 0.65 * brake * delta
	else:
		# Aero drag grows with speed, while low-speed rolling resistance remains mild.
		var coast_ratio := clampf(absf(_current_speed) / maxf(max_speed,1.0),0.0,1.0)
		var drag_strength := coast_drag * (0.15 + coast_ratio * coast_ratio)
		_current_speed = move_toward(_current_speed, 0.0, drag_strength * delta)
	_current_speed = clampf(_current_speed, -reverse_speed, target_max)
	_update_transmission_state()

	var speed_ratio := clampf(absf(_current_speed) / maxf(max_speed,1.0),0.0,1.0)
	var speed_factor := clampf(absf(_current_speed) / 8.0, 0.0, 1.0)
	var dir_sign := 1.0 if _current_speed >= -0.05 else -1.0
	var drift_mul := 1.32 if drift else 1.0
	# Limit yaw by approximate tyre grip: maximum lateral acceleration is
	# around 1 g normally and slightly higher in drift, so steering calms down
	# naturally as road speed rises.
	var requested_yaw_rate := turn_rate * speed_factor * lerpf(1.0,0.68,speed_ratio)
	var lateral_grip_limit := 9.81 * (1.35 if drift else 1.0)
	var yaw_grip_limit := lateral_grip_limit / maxf(absf(_current_speed),6.0)
	var yaw_rate := minf(requested_yaw_rate,yaw_grip_limit)
	rotate_y(steer_in * yaw_rate * drift_mul * dir_sign * delta)

	var forward_dir: Vector3 = -global_transform.basis.z
	var right_dir: Vector3 = global_transform.basis.x
	var lateral_target := -steer_in * absf(_current_speed) * (0.015 if not drift else 0.075)
	_lateral_speed = move_toward(_lateral_speed,lateral_target,(13.0 if not drift else 4.2)*delta)
	velocity.x = forward_dir.x * _current_speed + right_dir.x * _lateral_speed
	velocity.z = forward_dir.z * _current_speed + right_dir.z * _lateral_speed
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= gravity * delta

	move_and_slide()
	if is_on_floor() and absf(velocity.y) < 0.08:
		velocity.y = 0.0

	var steering_ratio := lerpf(1.0,0.24,speed_ratio)
	var target_steer_rad: float = deg_to_rad(max_steer_deg) * steer_in * steering_ratio
	_update_wheel_visuals(delta, _current_speed, target_steer_rad)


func _process(delta: float) -> void:
	# Smooth chase-camera orbit and subtle speed-linked FOV create a more
	# connected sense of acceleration without expensive post-processing.
	if follow_cam_pivot != null:
		_cam_yaw = lerp_angle(_cam_yaw, _target_cam_yaw, 1.0 - exp(-delta * 12.0))
		_cam_pitch = lerpf(_cam_pitch, _target_cam_pitch, 1.0 - exp(-delta * 12.0))
		follow_cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)
	if follow_cam != null:
		var speed_ratio := clampf(absf(_current_speed) / maxf(max_speed, 1.0), 0.0, 1.0)
		var target_fov := _base_camera_fov + speed_ratio * 5.0
		follow_cam.fov = lerpf(follow_cam.fov, target_fov, 1.0 - exp(-delta * 3.5))
	if car_model != null:
		var speed_ratio := clampf(absf(_current_speed) / maxf(max_speed, 1.0), 0.0, 1.0)
		var target_roll := -_smoothed_steer * speed_ratio * (0.045 if not drift_input else 0.075)
		_visual_roll = lerpf(_visual_roll, target_roll, 1.0 - exp(-delta * 5.5))
		_visual_pitch = lerpf(_visual_pitch, -_smoothed_throttle * speed_ratio * 0.012 + _smoothed_brake * speed_ratio * 0.018, 1.0 - exp(-delta * 4.0))
		car_model.rotation.z = _visual_roll
		car_model.rotation.x = _visual_pitch


func _update_wheel_visuals(delta: float, forward_speed: float, target_steer_rad: float) -> void:
	_steer_angle = lerpf(_steer_angle, target_steer_rad, clampf(delta * steer_speed, 0.0, 1.0))
	var spin_delta: float = (forward_speed / maxf(wheel_radius, 0.1)) * delta
	_wheel_spin_angle = fposmod(_wheel_spin_angle + spin_delta, TAU)

	for sp in front_steer_pivots:
		if is_instance_valid(sp):
			sp.rotation.y = _steer_angle

	# MSRCarRig aligns each spin pivot's local X axis to the measured tyre axle.
	# Apply a local incremental rotation so the authored axle basis is preserved.
	# Assigning Euler rotation here would erase that basis and make the wheels wobble.
	for spin in front_spin_pivots:
		if is_instance_valid(spin):
			spin.rotate_object_local(Vector3.RIGHT, -spin_delta)
	for spin in rear_spin_pivots:
		if is_instance_valid(spin):
			spin.rotate_object_local(Vector3.RIGHT, -spin_delta)


func stop_for_exit() -> void:
	_current_speed = 0.0
	current_gear = "N"
	_gear_torque_factor = 1.0
	_lateral_speed = 0.0
	velocity = Vector3.ZERO
	throttle_input = 0.0
	brake_input = 0.0
	steer_input = 0.0
	drift_input = false
	nitro_input = false
	_cam_touch_id = -1
	_smoothed_throttle = 0.0
	_smoothed_brake = 0.0
	_smoothed_steer = 0.0


func set_vehicle_active(active: bool) -> void:
	vehicle_active = active
	if not active:
		stop_for_exit()
	elif follow_cam != null:
		follow_cam.make_current()


func get_speed_kmh() -> float:
	return absf(_current_speed) * 3.6
