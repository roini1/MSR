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
const CAR_PAINT_SHADER_PATH: String = "res://shaders/car_paint.gdshader"
const PAINT_MAT_HINTS: Array[String] = ["paint", "carosserie", "carrosserie", "body_paint", "bodypaint"]
const NON_GLOSS_HINTS: Array[String] = [
	"tire", "tyre", "ban", "interior", "leather", "cloth", "carpet",
	"plastic", "rubber", "glass", "vitres", "light", "lumire", "lamp",
	"signal", "sticker", "badge", "plate", "display", "screen", "gauge",
	"wunderbaum", "coat"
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
var _motion_blur_rect: ColorRect = null
var _motion_blur_material: ShaderMaterial = null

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
var handbrake_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0

# Camera modes: 0 chase, 1 hood/first-person, 2 cockpit, 3 cinematic.
var camera_mode: int = 0
const CAMERA_MODE_NAMES: Array[String] = ["CHASE", "HOOD", "COCKPIT", "CINEMATIC"]
var _cinematic_clock: float = 0.0
var _prev_cam_button: bool = false

# Turn signals: -1 left, 0 off, 1 right. Hazard overrides both sides.
var turn_signal: int = 0
var hazard_lights: bool = false
var headlights_on: bool = true
var _signal_clock: float = 0.0
var _signal_left_materials: Array[StandardMaterial3D] = []
var _signal_right_materials: Array[StandardMaterial3D] = []
var _brake_materials: Array[StandardMaterial3D] = []
var _paint_materials: Array[ShaderMaterial] = []

# Visual damage accumulated from hard collisions (0-100%).
var damage_percent: float = 0.0
var _collision_cooldown: float = 0.0
var _tire_smoke: Array[GPUParticles3D] = []
var _motion_blur_enabled: bool = false
var _motion_blur_check_clock: float = 99.0


func _ready() -> void:
	add_to_group("player_vehicle")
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
	var rig_data: Dictionary = MSRCarRig.rig(car_model, {"target_length": 4.291})
	front_steer_pivots.clear()
	front_spin_pivots.clear()
	rear_spin_pivots.clear()
	for pivot in rig_data.get("steer_pivots", []):
		if pivot is Node3D:
			front_steer_pivots.append(pivot as Node3D)
	for pivot in rig_data.get("spin_pivots", []):
		if pivot is Node3D:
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
	col.position = Vector3(0.0, 0.575, 0.0)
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

	push_error("MSR BUG: model mobil pemain tidak ditemukan, fallback kotak dipakai")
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
	if car_model == null or _auto_collision == null:
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_all_meshes(car_model, meshes)
	if meshes.is_empty():
		return
	var min_p := Vector3(INF, INF, INF)
	var max_p := Vector3(-INF, -INF, -INF)
	for mi in meshes:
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

	_setup_motion_blur()
	_target_cam_yaw = _cam_yaw
	_target_cam_pitch = _cam_pitch
	_base_camera_fov = follow_cam.fov
	follow_cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)
	if vehicle_active:
		follow_cam.make_current()


func _setup_motion_blur() -> void:
	if _motion_blur_rect != null and is_instance_valid(_motion_blur_rect):
		return

	var blur_layer := CanvasLayer.new()
	blur_layer.name = "MSRMotionBlurLayer"
	blur_layer.layer = 1
	blur_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(blur_layer)

	_motion_blur_rect = ColorRect.new()
	_motion_blur_rect.name = "SpeedMotionBlur"
	_motion_blur_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_motion_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_motion_blur_rect.color = Color.WHITE
	blur_layer.add_child(_motion_blur_rect)

	var blur_shader := Shader.new()
	blur_shader.code = """
shader_type canvas_item;
render_mode unshaded, blend_mix;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear, repeat_disable;
uniform float blur_strength : hint_range(0.0, 0.008) = 0.0;
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 radial = uv - vec2(0.5, 0.5);
	float radial_len = length(radial);
	vec2 direction = radial / max(radial_len, 0.001);
	float amount = blur_strength * smoothstep(0.04, 0.72, radial_len);
	vec4 color = texture(screen_texture, uv) * 0.24;
	color += texture(screen_texture, uv + direction * amount * -2.0) * 0.12;
	color += texture(screen_texture, uv + direction * amount * -1.0) * 0.18;
	color += texture(screen_texture, uv + direction * amount * 1.0) * 0.18;
	color += texture(screen_texture, uv + direction * amount * 2.0) * 0.12;
	color += texture(screen_texture, uv + direction * amount * 3.0) * 0.08;
	color += texture(screen_texture, uv + direction * amount * -3.0) * 0.08;
	COLOR = vec4(color.rgb, 1.0);
}
"""
	_motion_blur_material = ShaderMaterial.new()
	_motion_blur_material.shader = blur_shader
	_motion_blur_material.set_shader_parameter("blur_strength", 0.0)
	_motion_blur_rect.material = _motion_blur_material


func _update_motion_blur(speed_ratio: float, delta: float) -> void:
	if _motion_blur_material == null:
		return
	# Full-screen radial blur is a High/Extreme effect; Potato/Low/Medium
	# must not pay a screen-texture copy every frame. A saved user toggle
	# (graphics/motion_blur) can also disable it at any preset.
	# Re-check the saved preset/toggle at most every 2 seconds; loading
	# the config file every frame would hitch the render loop.
	_motion_blur_check_clock += delta
	if _motion_blur_check_clock >= 2.0:
		_motion_blur_check_clock = 0.0
		var preset := GraphicsManager.load_saved_preset()
		_motion_blur_enabled = preset == "high" or preset == "extreme"
		if _motion_blur_enabled:
			var config := ConfigFile.new()
			if config.load(GraphicsManager.SETTINGS_PATH) == OK:
				_motion_blur_enabled = bool(config.get_value("graphics", "motion_blur", true))
	var enabled := _motion_blur_enabled
	if _motion_blur_rect != null:
		_motion_blur_rect.visible = enabled
	if not enabled:
		_motion_blur_material.set_shader_parameter("blur_strength", 0.0)
		return
	# Gradual cinematic speed blur; keep it subtle at normal speeds and stronger under NOS.
	var target_strength := 0.0
	if absf(_current_speed) > 7.0:
		target_strength = lerpf(0.00035, 0.0032, clampf(speed_ratio, 0.0, 1.0))
	if nitro_input and nitro > 0.0:
		target_strength = minf(0.0042, target_strength + 0.0010)
	if not vehicle_active:
		target_strength = 0.0
	var current_strength := float(_motion_blur_material.get_shader_parameter("blur_strength"))
	_motion_blur_material.set_shader_parameter(
		"blur_strength",
		lerpf(current_strength, target_strength, 1.0 - exp(-delta * 5.0))
	)


func cycle_camera_mode() -> String:
	camera_mode = (camera_mode + 1) % CAMERA_MODE_NAMES.size()
	return CAMERA_MODE_NAMES[camera_mode]


func set_turn_signal(side: int) -> void:
	# Pressing the same side again cancels, like a real indicator stalk.
	turn_signal = 0 if turn_signal == side else clampi(side, -1, 1)
	_signal_clock = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not vehicle_active or follow_cam_pivot == null:
		return

	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			match key.keycode:
				KEY_C, KEY_V:
					cycle_camera_mode()
				KEY_Q:
					set_turn_signal(-1)
				KEY_E:
					set_turn_signal(1)
				KEY_H:
					hazard_lights = not hazard_lights
					_signal_clock = 0.0
				KEY_F:
					headlights_on = not headlights_on
					_apply_headlight_state()
			return
	if event is InputEventJoypadButton:
		var joy := event as InputEventJoypadButton
		if joy.pressed and joy.button_index == JOY_BUTTON_Y:
			cycle_camera_mode()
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

	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		# PC free orbit: hold right/middle mouse and drag, full 360 yaw.
		var motion := event as InputEventMouseMotion
		_target_cam_yaw -= motion.relative.x * cam_sensitivity
		_target_cam_pitch = clampf(_target_cam_pitch - motion.relative.y * cam_sensitivity, cam_min_pitch_deg, cam_max_pitch_deg)
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if drag.index == _cam_touch_id:
			_target_cam_yaw -= drag.relative.x * cam_sensitivity
			_target_cam_pitch = clampf(_target_cam_pitch - drag.relative.y * cam_sensitivity, cam_min_pitch_deg, cam_max_pitch_deg)


func _collect_all_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			out.append(mi)
	for child in node.get_children():
		_collect_all_meshes(child, out)


func _has_authored_front_lamps(node: Node) -> bool:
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
	# Matikan box lampu rem prosedural agar tidak memicu batang merah-putih di luar bodi.
	return


func _update_dynamic_rear_lights(brake_strength: float) -> void:
	var energy := 3.4 if brake_strength > 0.08 else 0.55
	for mat in _brake_materials:
		if is_instance_valid(mat):
			mat.emission_energy_multiplier = energy
	if brake_light_material != null and _brake_materials.is_empty():
		brake_light_material.emission_energy_multiplier = energy
	if reverse_light_material != null:
		reverse_light_material.emission_energy_multiplier = 1.35 if _current_speed < -0.35 else 0.05


func _apply_headlight_state() -> void:
	for lamp_name in ["Headlight_L", "Headlight_R"]:
		var lamp := find_child(lamp_name, true, false) as SpotLight3D
		if lamp != null:
			lamp.visible = headlights_on


func _update_turn_signals(delta: float) -> void:
	_signal_clock += delta
	var blink_on := fposmod(_signal_clock, 0.9) < 0.5
	var left_on := blink_on and (hazard_lights or turn_signal < 0)
	var right_on := blink_on and (hazard_lights or turn_signal > 0)
	for mat in _signal_left_materials:
		if is_instance_valid(mat):
			mat.emission_energy_multiplier = 3.2 if left_on else 0.08
	for mat in _signal_right_materials:
		if is_instance_valid(mat):
			mat.emission_energy_multiplier = 3.2 if right_on else 0.08


func get_rpm() -> float:
	# RPM derived from gear band + throttle so HUD/audio agree with the
	# transmission state instead of being a decorative number.
	if current_gear == "N":
		return 900.0 + _smoothed_throttle * 2600.0
	var kmh := absf(_current_speed) * 3.6
	var band := Vector2(0.0, 59.0)
	match current_gear:
		"2": band = Vector2(48.0, 108.0)
		"3": band = Vector2(94.0, 166.0)
		"4": band = Vector2(150.0, 259.0)
		"R": band = Vector2(0.0, 29.0)
	var ratio := clampf(inverse_lerp(band.x, band.y, kmh), 0.0, 1.0)
	return lerpf(1400.0, 6800.0, ratio) + _smoothed_throttle * 250.0


func get_damage_percent() -> float:
	return damage_percent


func repair_damage() -> void:
	damage_percent = 0.0


func _upgrade_car_visuals() -> void:
	if car_model == null:
		return
	var paint_shader: Shader = null
	if ResourceLoader.exists(CAR_PAINT_SHADER_PATH):
		paint_shader = load(CAR_PAINT_SHADER_PATH) as Shader
	_apply_clearcoat_recursive(car_model, paint_shader)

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
	_create_tire_smoke()
	_apply_headlight_state()


func _create_tire_smoke() -> void:
	if not _tire_smoke.is_empty():
		return
	# Particle budget follows the saved graphics preset; Potato/Low get a
	# token amount so drift feedback exists without GPU cost.
	var preset := GraphicsManager.load_saved_preset()
	var amount := 10
	match preset:
		"low": amount = 18
		"medium": amount = 32
		"high": amount = 48
		"extreme": amount = 64
	for side in [-0.78, 0.78]:
		var smoke := GPUParticles3D.new()
		smoke.name = "TireSmoke_%s" % ("L" if side < 0.0 else "R")
		smoke.amount = amount
		smoke.lifetime = 0.9
		smoke.emitting = false
		smoke.local_coords = false
		smoke.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 6, 12))
		smoke.position = Vector3(side, 0.18, 1.45)
		var process := ParticleProcessMaterial.new()
		process.direction = Vector3(0.0, 1.0, 0.6)
		process.spread = 28.0
		process.initial_velocity_min = 1.2
		process.initial_velocity_max = 3.2
		process.gravity = Vector3(0.0, 1.4, 0.0)
		process.scale_min = 0.35
		process.scale_max = 0.9
		process.color = Color(0.82, 0.84, 0.88, 0.34)
		smoke.process_material = process
		var puff := SphereMesh.new()
		puff.radius = 0.32
		puff.height = 0.5
		puff.radial_segments = 8
		puff.rings = 4
		var puff_mat := StandardMaterial3D.new()
		puff_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		puff_mat.albedo_color = Color(0.82, 0.84, 0.88, 0.30)
		puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		puff_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		puff.material = puff_mat
		smoke.draw_pass_1 = puff
		add_child(smoke)
		_tire_smoke.append(smoke)


func _matches_any(text: String, hints: Array[String]) -> bool:
	for hint in hints:
		if hint in text:
			return true
	return false


func _build_car_paint_material(source: StandardMaterial3D, shader: Shader) -> ShaderMaterial:
	var base: Color = source.albedo_color
	# Garage paint selection (GameState.car_tint) overrides the authored
	# colour only when the player explicitly picked a custom paint.
	var state := get_node_or_null("/root/GameState")
	if state != null and bool(state.get("paint_custom")):
		base = state.get("car_tint") as Color
	if base.v < 0.35:
		# Authored near-black paint reads as a silhouette at night,
		# especially without Forward+ reflections; lift to graphite.
		base = base.lerp(Color(0.30, 0.33, 0.38), 0.55)
	var edge: Color = base.lightened(0.32).lerp(Color(0.68, 0.78, 0.96), 0.35)
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.set_shader_parameter("base_color", base)
	sm.set_shader_parameter("edge_tint", edge)
	sm.set_shader_parameter("flake_color", Color(0.88, 0.93, 1.0))
	sm.set_shader_parameter("metallic", 0.86)
	sm.set_shader_parameter("roughness", 0.20)
	sm.set_shader_parameter("clearcoat", 1.0)
	sm.set_shader_parameter("clearcoat_roughness", 0.04)
	sm.set_shader_parameter("flake_intensity", 0.28)
	return sm


func _apply_clearcoat_recursive(node: Node, paint_shader: Shader = null) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			var n_low: String = mi.name.to_lower()
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var src: StandardMaterial3D = mat as StandardMaterial3D
					var m_low: String = src.resource_name.to_lower()
					var is_transparent := src.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
					var is_paint := (
						paint_shader != null
						and not is_transparent
						and src.albedo_texture == null
						and _matches_any(m_low, PAINT_MAT_HINTS)
					)
					if is_paint:
						var paint_mat := _build_car_paint_material(src, paint_shader)
						mi.set_surface_override_material(s, paint_mat)
						_paint_materials.append(paint_mat)
						continue
					var sm: StandardMaterial3D = src.duplicate() as StandardMaterial3D
					# Glass: dark, mirror-like and semi-transparent so the HDRI sky
					# reflects in the windows instead of flat opaque plastic.
					var is_glass := is_transparent or _matches_any(m_low, ["glass", "vitres", "kaca", "window", "windshield"]) or _matches_any(n_low, ["glass", "vitres", "kaca", "windshield"])
					if is_glass:
						sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
						sm.albedo_color = Color(0.05, 0.09, 0.14, clampf(sm.albedo_color.a, 0.42, 0.62))
						sm.metallic = 0.92
						sm.roughness = 0.06
						sm.clearcoat_enabled = true
						sm.clearcoat = 1.0
						sm.clearcoat_roughness = 0.03
					# Authored lamp lenses glow at night (warm front, red rear).
					var lamp_hint := m_low + " " + n_low
					if _matches_any(lamp_hint, ["headlight", "head_light", "headlamp", "front_light", "lampu_depan"]):
						sm.emission_enabled = true
						sm.emission = Color(1.0, 0.88, 0.62)
						sm.emission_energy_multiplier = 3.2
					elif _matches_any(lamp_hint, ["taillight", "tail_light", "tail_lamp", "rear_light", "brake", "lampu_belakang", "lumire_rouge", "lumiere_rouge"]):
						sm.emission_enabled = true
						sm.emission = Color(1.0, 0.07, 0.05)
						sm.emission_energy_multiplier = 0.55
						# Keep a live reference so braking actually brightens
						# the authored lenses (previously never assigned).
						_brake_materials.append(sm)
						if brake_light_material == null:
							brake_light_material = sm
					if _matches_any(lamp_hint, ["signal", "sein", "indicator", "lumire_orange", "lumiere_orange", "turn_l", "turn_r", "turnl", "turnr"]):
						sm.emission_enabled = true
						sm.emission = Color(1.0, 0.55, 0.05)
						sm.emission_energy_multiplier = 0.08
						if _matches_any(lamp_hint, ["signal_l", "seinl", "turn_l", "turnl", "left", "_l_", "_l."]):
							_signal_left_materials.append(sm)
						elif _matches_any(lamp_hint, ["signal_r", "seinr", "turn_r", "turnr", "right", "_r_", "_r."]):
							_signal_right_materials.append(sm)
						else:
							_signal_left_materials.append(sm)
							_signal_right_materials.append(sm)
					if not is_transparent and not is_glass and not _matches_any(n_low, NON_GLOSS_HINTS) and not _matches_any(m_low, NON_GLOSS_HINTS):
						if sm.albedo_color.v < 0.25 and sm.metallic > 0.35:
							sm.albedo_color = sm.albedo_color.lightened(0.18)
						sm.clearcoat_enabled = true
						sm.clearcoat = 1.0
						sm.clearcoat_roughness = 0.08
						sm.roughness = minf(sm.roughness, 0.28)
					mi.set_surface_override_material(s, sm)
	for child in node.get_children():
		_apply_clearcoat_recursive(child, paint_shader)


# ==============================================================================
# FISIKA & UPDATE BAN
# ==============================================================================
func _update_transmission_state() -> void:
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

	# Keyboard, touch (via *_input vars) and gamepad (triggers + left
	# stick, A/B as fallback) all feed the same smoothed inputs.
	var pad_throttle := 0.0
	var pad_brake := 0.0
	var pad_steer := 0.0
	if Input.get_connected_joypads().size() > 0:
		pad_throttle = maxf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT), 1.0 if Input.is_joy_button_pressed(0, JOY_BUTTON_A) else 0.0)
		pad_brake = maxf(Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT), 1.0 if Input.is_joy_button_pressed(0, JOY_BUTTON_B) else 0.0)
		var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
		if absf(stick) > 0.14:
			pad_steer = -stick
	var raw_throttle: float = maxf(throttle_input, maxf(pad_throttle, 1.0 if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W) else 0.0))
	var raw_brake: float = maxf(brake_input, maxf(pad_brake, 1.0 if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S) else 0.0))
	var raw_steer: float = clampf(steer_input + pad_steer + Input.get_axis("ui_right", "ui_left") + (1.0 if Input.is_key_pressed(KEY_A) else 0.0) - (1.0 if Input.is_key_pressed(KEY_D) else 0.0), -1.0, 1.0)
	var drift: bool = drift_input or handbrake_input or Input.is_key_pressed(KEY_SPACE) or (Input.get_connected_joypads().size() > 0 and Input.is_joy_button_pressed(0, JOY_BUTTON_X))
	var nos: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 1.0
	_update_transmission_state()
	var audio_director := get_node_or_null("/root/MSRAudio")
	if audio_director != null and audio_director.has_method("update_vehicle_audio"):
		audio_director.call("update_vehicle_audio", _current_speed, raw_throttle, nos, drift, current_gear)

	_smoothed_throttle = lerpf(_smoothed_throttle, raw_throttle, 1.0 - exp(-delta * 13.0))
	_smoothed_brake = lerpf(_smoothed_brake, raw_brake, 1.0 - exp(-delta * 19.0))
	_smoothed_steer = lerpf(_smoothed_steer, raw_steer, 1.0 - exp(-delta * 10.5))
	var throttle := _smoothed_throttle
	var brake := _smoothed_brake
	var steer_in := _smoothed_steer
	_update_dynamic_rear_lights(brake)
	if brake > 0.75 and absf(_current_speed) > 14.0 and audio_director != null and audio_director.has_method("play_brake_screech"):
		audio_director.call("play_brake_screech", clampf(absf(_current_speed) / 40.0, 0.2, 1.0))

	if nos:
		nitro = maxf(0.0, nitro - 32.0 * delta)
	else:
		nitro = minf(100.0, nitro + (18.0 if drift else 8.0) * delta)

	var target_max: float = max_speed * (_nitro_speed_multiplier if nos else 1.0)
	var boost_mul: float = _nitro_torque_multiplier if nos else 1.0
	if brake > 0.05 and _current_speed > 0.6:
		# Brake wins over throttle (left-foot braking must slow the car,
		# not keep accelerating); burnout still works from standstill.
		_current_speed -= brake_rate * brake * delta
	elif throttle > 0.01:
		var torque_speed_ratio := clampf(absf(_current_speed) / maxf(target_max,1.0),0.0,1.0)
		var torque_factor := lerpf(1.0,0.48,torque_speed_ratio)
		_current_speed += accel_rate * throttle * boost_mul * torque_factor * _gear_torque_factor * delta
	elif brake > 0.01:
		if _current_speed > 0.6:
			_current_speed -= brake_rate * brake * delta
		elif _current_speed < -0.6:
			_current_speed += brake_rate * brake * delta
		else:
			_current_speed -= accel_rate * 0.65 * brake * delta
	else:
		var coast_ratio := clampf(absf(_current_speed) / maxf(max_speed,1.0),0.0,1.0)
		var drag_strength := coast_drag * (0.15 + coast_ratio * coast_ratio)
		# Engine braking: lifting off in gear decelerates noticeably
		# harder than aerodynamic drag alone, strongest in low gears.
		if current_gear != "N" and absf(_current_speed) > 2.0:
			drag_strength += 1.6 * _gear_torque_factor
		_current_speed = move_toward(_current_speed, 0.0, drag_strength * delta)
	if drift and absf(_current_speed) > 3.0:
		# Tire scrub: drifting costs longitudinal speed.
		_current_speed = move_toward(_current_speed, 0.0, 3.0 * delta)
	_current_speed = clampf(_current_speed, -reverse_speed, target_max)
	_update_transmission_state()

	var speed_ratio := clampf(absf(_current_speed) / maxf(max_speed,1.0),0.0,1.0)
	var speed_factor := clampf(absf(_current_speed) / 8.0, 0.0, 1.0)
	var dir_sign := 1.0 if _current_speed >= -0.05 else -1.0
	var drift_mul := 1.32 if drift else 1.0
	var requested_yaw_rate := turn_rate * speed_factor * lerpf(1.0,0.68,speed_ratio)
	var lateral_grip_limit := 9.81 * (0.95 if drift else 1.0)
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
	# Sync the simulated speed with what physics actually achieved, so
	# hitting a wall/traffic does not leave speedometer/gear/audio at
	# full speed while the car is stopped.
	_collision_cooldown = maxf(0.0, _collision_cooldown - delta)
	if get_slide_collision_count() > 0:
		var achieved := velocity.x * forward_dir.x + velocity.z * forward_dir.z
		if absf(achieved) < absf(_current_speed):
			var impact := absf(_current_speed) - absf(achieved)
			_current_speed = achieved
			# Hard impacts accumulate visual damage and a collision thud;
			# gentle scrapes below ~14 km/h of speed loss are ignored.
			if impact > 4.0 and _collision_cooldown <= 0.0:
				damage_percent = clampf(damage_percent + (impact - 3.0) * 1.6, 0.0, 100.0)
				_collision_cooldown = 0.6
				var audio := get_node_or_null("/root/MSRAudio")
				if audio != null and audio.has_method("play_collision"):
					audio.call("play_collision", clampf(impact / 18.0, 0.15, 1.0))
	# Tire smoke while drifting, handbraking at speed, or doing a burnout.
	var smoking := vehicle_active and ((drift and absf(_current_speed) > 6.0) or (throttle > 0.7 and brake > 0.3 and absf(_current_speed) < 3.0))
	for smoke in _tire_smoke:
		if is_instance_valid(smoke):
			smoke.emitting = smoking
	if is_on_floor() and absf(velocity.y) < 0.08:
		velocity.y = 0.0

	var steering_ratio := lerpf(1.0,0.24,speed_ratio)
	var target_steer_rad: float = deg_to_rad(max_steer_deg) * steer_in * steering_ratio
	_update_wheel_visuals(delta, _current_speed, target_steer_rad)


func _apply_camera_mode(delta: float, speed_ratio: float) -> void:
	if follow_cam_pivot == null or follow_cam == null:
		return
	_cinematic_clock += delta
	var blend := 1.0 - exp(-delta * 7.0)
	match camera_mode:
		1: # Hood / first-person: fixed to the body, no orbit.
			follow_cam_pivot.rotation_degrees = Vector3.ZERO
			follow_cam.position = follow_cam.position.lerp(Vector3(0.0, -0.42, -1.55), blend)
			follow_cam.rotation_degrees = Vector3(-2.0, 0.0, 0.0)
			follow_cam.near = 0.05
		2: # Cockpit: driver eye point; interior stays visible.
			follow_cam_pivot.rotation_degrees = Vector3.ZERO
			follow_cam.position = follow_cam.position.lerp(Vector3(-0.38, -0.28, 0.25), blend)
			follow_cam.rotation_degrees = Vector3(-3.0, 0.0, 0.0)
			follow_cam.near = 0.03
		3: # Cinematic: slow low orbit that keeps the car framed.
			var yaw := sin(_cinematic_clock * 0.16) * 55.0
			follow_cam_pivot.rotation_degrees = Vector3(-6.0, yaw, 0.0)
			follow_cam.position = follow_cam.position.lerp(Vector3(0.0, -0.75, 6.8), blend)
			follow_cam.rotation_degrees = Vector3(-2.0, 0.0, 0.0)
			follow_cam.near = 0.1
		_: # Chase with touch/mouse orbit + wall clipping guard.
			_cam_yaw = lerp_angle(_cam_yaw, _target_cam_yaw, 1.0 - exp(-delta * 12.0))
			_cam_pitch = lerpf(_cam_pitch, _target_cam_pitch, 1.0 - exp(-delta * 12.0))
			follow_cam_pivot.rotation_degrees = Vector3(_cam_pitch, _cam_yaw, 0.0)
			var desired := Vector3(0.0, 0.85, 5.8)
			# Pull the camera in when geometry blocks the pivot->camera ray
			# so it does not clip through walls/barriers.
			var space := get_world_3d().direct_space_state
			if space != null and is_inside_tree():
				var from := follow_cam_pivot.global_position
				var to := follow_cam_pivot.to_global(desired)
				var query := PhysicsRayQueryParameters3D.create(from, to)
				query.exclude = [get_rid()]
				var hit := space.intersect_ray(query)
				if not hit.is_empty():
					var dist := from.distance_to(hit.position as Vector3)
					desired = desired.normalized() * maxf(dist - 0.35, 1.2)
			follow_cam.position = follow_cam.position.lerp(desired, blend)
			follow_cam.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
			follow_cam.near = 0.1
	var target_fov := _base_camera_fov + speed_ratio * 5.0
	if camera_mode == 3:
		target_fov = 52.0
	follow_cam.fov = lerpf(follow_cam.fov, target_fov, 1.0 - exp(-delta * 3.5))


func _process(delta: float) -> void:
	var speed_ratio := clampf(absf(_current_speed) / maxf(max_speed, 1.0), 0.0, 1.0)
	_apply_camera_mode(delta, speed_ratio)
	_update_turn_signals(delta)
	_update_motion_blur(speed_ratio, delta)
	if car_model != null:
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
		var audio_director := get_node_or_null("/root/MSRAudio")
		if audio_director != null and audio_director.has_method("stop_engine_audio"):
			audio_director.call("stop_engine_audio")
	elif follow_cam != null:
		follow_cam.make_current()


func get_speed_kmh() -> float:
	return absf(_current_speed) * 3.6
