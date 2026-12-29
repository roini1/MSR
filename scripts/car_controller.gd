extends VehicleBody3D

@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 55.0   # ~198 KM/H
@export var accel: float = 20.0
@export var brake_decel: float = 30.0
@export var drag: float = 4.5
@export var max_steer_angle: float = 0.42
@export var turn_speed: float = 2.0
@export var wheel_radius: float = 0.34

# Variabel yang langsung dipakai oleh scripts/hud.gd
var steer_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var drift_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0

var current_speed: float = 0.0
var current_steer: float = 0.0

var car_model: Node3D
var camera: Camera3D
var underglow_light: OmniLight3D
var exhaust_flames: Array[MeshInstance3D] = []
var tire_smoke_left: GPUParticles3D
var tire_smoke_right: GPUParticles3D

var all_wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []

const WHEEL_NAMES: Array = [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

func get_speed_kmh() -> float:
	return absf(current_speed) * 3.6

func _ready() -> void:
	# 1. Buat kamera dinamis duluan supaya layar tidak pernah abu-abu
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 2.0, 5.8)
	camera.rotation_degrees = Vector3(-8.0, 0.0, 0.0)
	camera.fov = 72.0
	camera.far = 2500.0
	add_child(camera)
	camera.make_current()

	# 2. Collision mobil
	if not has_node("CollisionShape3D"):
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1.9, 1.2, 4.3)
		col.shape = box
		col.position = Vector3(0.0, 0.65, 0.0)
		add_child(col)

	# 3. Muat model 3D Porsche (diputar 180 derajat agar menghadap depan -Z)
	var packed: Resource = load(car_model_path)
	if packed is PackedScene:
		car_model = (packed as PackedScene).instantiate() as Node3D
		car_model.rotation_degrees.y = 180.0
		add_child(car_model)
		_find_wheels(car_model)
		_setup_front_pivots()
	else:
		push_error("[CAR] Gagal memuat: " + car_model_path)

	# 4. Pasang VFX: Underglow merah, lampu depan/belakang, api knalpot, asap ban
	_setup_underglow_and_lights()
	_setup_exhaust_flames()
	_setup_tire_smoke()

func _setup_underglow_and_lights() -> void:
	underglow_light = OmniLight3D.new()
	underglow_light.position = Vector3(0.0, 0.28, 0.0)
	underglow_light.light_color = Color(1.0, 0.08, 0.12)
	underglow_light.light_energy = 4.2
	underglow_light.omni_range = 6.5
	underglow_light.shadow_enabled = false
	add_child(underglow_light)

	var glow_mat: StandardMaterial3D = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.1, 0.15)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.05, 0.1)
	glow_mat.emission_energy_multiplier = 4.0

	for side in [-1.0, 1.0]:
		var strip: MeshInstance3D = MeshInstance3D.new()
		var bm: BoxMesh = BoxMesh.new()
		bm.size = Vector3(0.06, 0.04, 2.4)
		strip.mesh = bm
		strip.material_override = glow_mat
		strip.position = Vector3(side * 0.78, 0.22, 0.0)
		add_child(strip)

	for side in [-1.0, 1.0]:
		var hl: SpotLight3D = SpotLight3D.new()
		hl.position = Vector3(side * 0.65, 0.68, -2.05)
		hl.light_color = Color(0.92, 0.96, 1.0)
		hl.light_energy = 4.5
		hl.spot_range = 38.0
		hl.spot_angle = 36.0
		hl.shadow_enabled = false
		add_child(hl)

	var tail_light: OmniLight3D = OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.72, 2.35)
	tail_light.light_color = Color(1.0, 0.08, 0.08)
	tail_light.light_energy = 2.0
	tail_light.omni_range = 4.5
	tail_light.shadow_enabled = false
	add_child(tail_light)

func _setup_exhaust_flames() -> void:
	var flame_mat: StandardMaterial3D = StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.45, 0.15, 0.85)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.3, 0.05)
	flame_mat.emission_energy_multiplier = 6.0
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for side in [-1.0, 1.0]:
		var flame: MeshInstance3D = MeshInstance3D.new()
		var cone: CylinderMesh = CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = 0.085
		cone.height = 0.55
		flame.mesh = cone
		flame.material_override = flame_mat
		flame.position = Vector3(side * 0.42, 0.36, 2.38)
		flame.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		flame.visible = false
		add_child(flame)
		exhaust_flames.append(flame)

func _setup_tire_smoke() -> void:
	tire_smoke_left = _create_smoke_emitter(Vector3(-0.82, 0.12, 1.32))
	tire_smoke_right = _create_smoke_emitter(Vector3(0.82, 0.12, 1.32))
	add_child(tire_smoke_left)
	add_child(tire_smoke_right)

func _create_smoke_emitter(pos: Vector3) -> GPUParticles3D:
	var p: GPUParticles3D = GPUParticles3D.new()
	p.position = pos
	p.amount = 28
	p.lifetime = 0.75
	p.emitting = false
	p.local_coords = false

	var pm: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pm.direction = Vector3(0.0, 0.6, 1.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 1.2
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3(0.0, 1.4, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.8
	pm.color = Color(0.85, 0.88, 0.92, 0.38)
	p.process_material = pm

	var sphere: SphereMesh = SphereMesh.new()
	sphere.radius = 0.28
	sphere.height = 0.56
	sphere.radial_segments = 6
	sphere.rings = 4

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.85, 0.90, 0.32)
	sphere.material = mat
	p.draw_pass_1 = sphere
	return p

func _find_wheels(node: Node) -> void:
	if node is Node3D and node.name in WHEEL_NAMES:
		all_wheels.append(node as Node3D)
		return
	for child in node.get_children():
		_find_wheels(child)

func _setup_front_pivots() -> void:
	if all_wheels.is_empty():
		return

	var avg_z: float = 0.0
	for w in all_wheels:
		avg_z += w.global_position.z
	avg_z /= float(all_wheels.size())

	for w in all_wheels:
		if w.global_position.z < avg_z:
			var pivot: Node3D = Node3D.new()
			var p: Node = w.get_parent()
			p.add_child(pivot)
			pivot.global_transform.origin = w.global_transform.origin
			w.reparent(pivot, true)
			front_wheel_pivots.append(pivot)

func _physics_process(delta: float) -> void:
	var throttle: float = clampf(Input.get_action_strength("ui_up") + throttle_input, 0.0, 1.0)
	var brake_in: float = clampf(Input.get_action_strength("ui_down") + brake_input, 0.0, 1.0)
	var steer_in: float = clampf(Input.get_axis("ui_right", "ui_left") + steer_input, -1.0, 1.0)
	var nos_active: bool = (nitro_input or Input.is_key_pressed(KEY_SHIFT)) and nitro > 0.5

	# Kelola isi bar Nitro
	if nos_active:
		nitro = maxf(0.0, nitro - 22.0 * delta)
	else:
		nitro = minf(100.0, nitro + 8.0 * delta)

	# Gas, NOS & Rem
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

	# Kemudi
	current_steer = move_toward(current_steer, steer_in * max_steer_angle, delta * 4.5)
	if absf(current_speed) > 0.2:
		var dir_sign: float = 1.0 if current_speed >= 0.0 else -1.0
		var speed_factor: float = clampf(absf(current_speed) / 10.0, 0.2, 1.0)
		rotate_y(current_steer * turn_speed * speed_factor * dir_sign * delta)

	# Gerakkan mobil langsung agar tidak tertahan gesekan fisik VehicleBody3D
	sleeping = false
	var forward: Vector3 = -global_transform.basis.z
	global_position += forward * current_speed * delta

	# Belokkan roda depan & putar keempat roda
	for pv in front_wheel_pivots:
		pv.rotation.y = current_steer

	var spin: float = (current_speed / wheel_radius) * delta
	for w in all_wheels:
		w.rotate_x(-spin)

	# Efek asap ban saat belok kencang / drift / rem
	var drifting: bool = (absf(current_speed) > 10.0 and absf(current_steer) > 0.14) or (drift_input and absf(current_speed) > 8.0)
	tire_smoke_left.emitting = drifting
	tire_smoke_right.emitting = drifting

	# Efek api knalpot saat NOS aktif
	for f in exhaust_flames:
		f.visible = nos_active
		if nos_active:
			f.scale = Vector3(1.0, randf_range(0.75, 1.45), 1.0)

	# Kamera dinamis (drift offset + FOV speed effect)
	var target_cam_x: float = -current_steer * 2.2
	var target_cam_z: float = 5.6 + clampf(absf(current_speed) / max_speed_mps, 0.0, 1.0) * 1.1
	var target_fov: float = 72.0 + clampf(absf(current_speed) / max_speed_mps, 0.0, 1.2) * 14.0
	camera.position.x = lerpf(camera.position.x, target_cam_x, delta * 5.0)
	camera.position.z = lerpf(camera.position.z, target_cam_z, delta * 5.0)
	camera.fov = lerpf(camera.fov, target_fov, delta * 4.0)
	camera.rotation_degrees.z = lerpf(camera.rotation_degrees.z, -current_steer * 4.5, delta * 5.0)
