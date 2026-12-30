extends VehicleBody3D

@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 55.0
@export var accel: float = 20.0
@export var brake_decel: float = 30.0
@export var drag: float = 4.5
@export var max_steer_angle: float = 0.42
@export var turn_speed: float = 2.0
@export var wheel_radius: float = 0.34

# Variabel yang dipakai scripts/hud.gd
var steer_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var drift_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0

var current_speed: float = 0.0
var current_steer: float = 0.0

var car_model: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var underglow_light: OmniLight3D
var exhaust_flames: Array[MeshInstance3D] = []
var tire_smoke_left: GPUParticles3D
var tire_smoke_right: GPUParticles3D

var all_wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []
var wheel_spin_pivots: Array[Node3D] = []

var cam_yaw: float = 0.0
var cam_pitch: float = -10.0
var cam_distance: float = 5.8
var is_dragging_cam: bool = false
var drag_touch_index: int = -1

const PORSCHE_WHEEL_NAMES: Array = [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

func get_speed_kmh() -> float:
	return absf(current_speed) * 3.6

func _resolve_car_model_path() -> String:
	if has_node("/root/GameState"):
		var gs: Node = get_node("/root/GameState")
		if gs.has_method("get_selected_car"):
			var car_data: Dictionary = gs.call("get_selected_car")
			var paths: Array = car_data.get("paths", [])
			for p in paths:
				var p_str: String = str(p)
				if p_str != "" and ResourceLoader.exists(p_str):
					return p_str
	return car_model_path

func _ready() -> void:
	# 1. Kamera orbit 360°
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.0, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 0.8, cam_distance)
	camera.fov = 70.0
	camera.far = 4500.0
	cam_pivot.add_child(camera)
	camera.make_current()

	# 2. Collision body mobil
	if not has_node("CollisionShape3D"):
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1.9, 1.1, 4.3)
		col.shape = box
		col.position = Vector3(0.0, 0.55, 0.0)
		add_child(col)

	# 3. Muat model mobil sesuai pilihan di GameState
	var model_to_load: String = _resolve_car_model_path()
	print("[CAR] Memuat model: ", model_to_load)

	var packed: Resource = load(model_to_load)
	if packed is PackedScene:
		car_model = (packed as PackedScene).instantiate() as Node3D
		car_model.rotation_degrees.y = 180.0
		add_child(car_model)
		_auto_detect_all_wheels(car_model)
		_setup_wheel_pivots()
	else:
		push_error("[CAR] Gagal memuat: " + model_to_load)

	# 4. Pasang VFX
	_setup_underglow_and_lights()
	_setup_exhaust_flames()
	_setup_tire_smoke()

func _auto_detect_all_wheels(node: Node) -> void:
	if node is Node3D:
		var raw_name: String = node.name
		var lname: String = raw_name.to_lower()
		# Khusus Porsche: pakai nama roda eksak agar kap/bemper tidak ikut berputar
		if raw_name in PORSCHE_WHEEL_NAMES:
			all_wheels.append(node as Node3D)
			return
		# Untuk mobil lain (car_2 / car_3): cocokkan kata kunci roda
		if "wheel" in lname or "tire" in lname or "roda" in lname or "velg" in lname:
			all_wheels.append(node as Node3D)
			return
	for child in node.get_children():
		_auto_detect_all_wheels(child)

func _get_wheel_center(w: Node3D) -> Vector3:
	if w is MeshInstance3D:
		var mi: MeshInstance3D = w as MeshInstance3D
		if mi.mesh != null:
			return mi.global_transform * mi.mesh.get_aabb().get_center()
	return w.global_transform.origin

func _setup_wheel_pivots() -> void:
	front_wheel_pivots.clear()
	wheel_spin_pivots.clear()
	if all_wheels.is_empty():
		return

	var avg_z: float = 0.0
	for w in all_wheels:
		avg_z += _get_wheel_center(w).z
	avg_z /= float(all_wheels.size())

	for w in all_wheels:
		var center: Vector3 = _get_wheel_center(w)
		var parent_node: Node = w.get_parent()

		# Pivot kemudi (untuk roda depan)
		var steer_pivot: Node3D = Node3D.new()
		parent_node.add_child(steer_pivot)
		steer_pivot.global_position = center

		# Pivot putaran tepat di tengah ban (mencegah roda lepas/mengorbit)
		var spin_pivot: Node3D = Node3D.new()
		steer_pivot.add_child(spin_pivot)
		spin_pivot.global_position = center

		w.reparent(spin_pivot, true)

		wheel_spin_pivots.append(spin_pivot)
		if center.z < avg_z:
			front_wheel_pivots.append(steer_pivot)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		if t.pressed and drag_touch_index == -1:
			var vp_size: Vector2 = get_viewport().get_visible_rect().size
			if t.position.y < vp_size.y * 0.72:
				drag_touch_index = t.index
				is_dragging_cam = true
		elif not t.pressed and t.index == drag_touch_index:
			drag_touch_index = -1
			is_dragging_cam = false
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == drag_touch_index:
			cam_yaw -= d.relative.x * 0.35
			cam_pitch = clampf(cam_pitch - d.relative.y * 0.25, -38.0, 5.0)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var m: InputEventMouseMotion = event as InputEventMouseMotion
		cam_yaw -= m.relative.x * 0.3
		cam_pitch = clampf(cam_pitch - m.relative.y * 0.2, -38.0, 5.0)
		is_dragging_cam = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		is_dragging_cam = false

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
		hl.light_energy = 4.0
		hl.spot_range = 50.0
		hl.spot_angle = 35.0
		hl.shadow_enabled = false
		add_child(hl)

	var tail_light: OmniLight3D = OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.7, 2.2)
	tail_light.light_color = Color(1.0, 0.05, 0.05)
	tail_light.light_energy = 2.0
	tail_light.omni_range = 4.0
	tail_light.shadow_enabled = false
	add_child(tail_light)

func _setup_exhaust_flames() -> void:
	var flame_mat: StandardMaterial3D = StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.45, 0.12, 0.8)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.28, 0.04)
	flame_mat.emission_energy_multiplier = 4.0
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for side in [-1.0, 1.0]:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.07
		cone.height = 0.45
		flame.mesh = cone
		flame.material_override = flame_mat
		flame.position = Vector3(side * 0.42, 0.35, 2.3)
		flame.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		flame.visible = false
		add_child(flame)
		exhaust_flames.append(flame)

func _make_soft_smoke_texture() -> GradientTexture2D:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.7, 0.72, 0.76, 0.4))
	grad.set_color(1, Color(0.4, 0.42, 0.46, 0.0))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex

func _setup_tire_smoke() -> void:
	var smoke_tex: GradientTexture2D = _make_soft_smoke_texture()
	tire_smoke_left = _create_smoke_emitter(Vector3(-0.8, 0.12, 1.3), smoke_tex)
	tire_smoke_right = _create_smoke_emitter(Vector3(0.8, 0.12, 1.3), smoke_tex)
	add_child(tire_smoke_left)
	add_child(tire_smoke_right)

func _create_smoke_emitter(pos: Vector3, smoke_tex: Texture2D) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.position = pos
	p.amount = 20
	p.lifetime = 0.8
	p.emitting = false
	p.local_coords = false

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.5, 1.0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 1.8
	pm.gravity = Vector3(0.0, 0.8, 0.0)
	pm.scale_min = 0.8
	pm.scale_max = 2.2
	pm.color = Color(0.62, 0.64, 0.68, 0.35)
	p.process_material = pm

	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.85, 0.85)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_texture = smoke_tex
	mat.albedo_color = Color(0.68, 0.70, 0.74, 0.4)
	quad.material = mat
	p.draw_pass_1 = quad
	return p

func _physics_process(delta: float) -> void:
	var throttle: float = clampf(Input.get_action_strength("ui_up") + throttle_input, 0.0, 1.0)
	var brake_in: float = clampf(Input.get_action_strength("ui_down") + brake_input, 0.0, 1.0)
	var steer_in: float = clampf(Input.get_axis("ui_right", "ui_left") + steer_input, -1.0, 1.0)
	var nos_active: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 0.5

	if nos_active:
		nitro = maxf(0.0, nitro - 22.0 * delta)
	else:
		nitro = minf(100.0, nitro + 8.0 * delta)

	var target_max: float = max_speed_mps * (1.35 if nos_active else 1.0)
	var current_accel: float = accel * (1.75 if nos_active else 1.0)

	if throttle > 0.01 or nos_active:
		var drive_power: float = 1.0 if nos_active else throttle
		current_speed = move_toward(current_speed, target_max, current_accel * drive_power * delta)
	elif brake_in > 0.01:
		if current_speed > 0.5:
			current_speed = move_toward(current_speed, 0.0, brake_decel * brake_in * delta)
		else:
			current_speed = move_toward(current_speed, -12.0, accel * 0.6 * brake_in * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, drag * delta)

	current_steer = move_toward(current_steer, steer_in * max_steer_angle, delta * 4.5)
	if absf(current_speed) > 0.2:
		var dir_sign: float = 1.0 if current_speed >= 0.0 else -1.0
		var speed_factor: float = clampf(absf(current_speed) / 10.0, 0.2, 1.0)
		rotate_y(current_steer * turn_speed * speed_factor * dir_sign * delta)

	sleeping = false
	var forward: Vector3 = -global_transform.basis.z
	global_position += forward * current_speed * delta

	# Batas map diperluas agar bisa mencapai garis finis trek panjang
	global_position.x = clampf(global_position.x, -4000.0, 4000.0)
	global_position.z = clampf(global_position.z, -4000.0, 4000.0)

	# Safety net: jangan biarkan mobil jatuh ke void
	if global_position.y < -3.0:
		global_position.y = 0.5
		linear_velocity = Vector3.ZERO

	# Belokkan pivot roda depan
	for pv in front_wheel_pivots:
		pv.rotation = Vector3(0.0, current_steer, 0.0)

	# Putar spin pivot roda (tepat di tengah ban)
	var spin: float = (current_speed / wheel_radius) * delta
	for sp in wheel_spin_pivots:
		sp.rotate_object_local(Vector3.RIGHT, -spin)

	# Asap drift
	var drifting: bool = (absf(current_speed) > 10.0 and absf(current_steer) > 0.14) or (drift_input and absf(current_speed) > 8.0)
	tire_smoke_left.emitting = drifting
	tire_smoke_right.emitting = drifting

	for f in exhaust_flames:
		f.visible = nos_active
		if nos_active:
			f.scale = Vector3(1.0, randf_range(0.75, 1.4), 1.0)

	if not is_dragging_cam and absf(current_speed) > 3.0:
		cam_yaw = lerpf(cam_yaw, -current_steer * 18.0, delta * 2.0)
		cam_pitch = lerpf(cam_pitch, -10.0, delta * 2.0)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var target_fov: float = 70.0 + clampf(absf(current_speed) / max_speed_mps, 0.0, 1.2) * 12.0
	camera.fov = lerpf(camera.fov, target_fov, delta * 4.0)
