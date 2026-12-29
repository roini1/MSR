extends VehicleBody3D

@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 55.0
@export var accel: float = 20.0
@export var brake_decel: float = 30.0
@export var drag: float = 4.5
@export var max_steer_angle: float = 0.42
@export var turn_speed: float = 2.0
@export var wheel_radius: float = 0.34

# Variabel input sentuh dari HUD (hud.gd)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0

var current_speed: float = 0.0
var current_steer: float = 0.0

var car_model: Node3D
var camera: Camera3D
var all_wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []

const WHEEL_NAMES := [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

func _ready() -> void:
	# 1. Collision supaya mobil menempel di aspal
	if not has_node("CollisionShape3D"):
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.9, 1.2, 4.3)
		col.shape = box
		col.position = Vector3(0, 0.65, 0)
		add_child(col)

	# 2. Muat model 3D Porsche dari assets/cars/player_car.glb
	var packed := load(car_model_path) as PackedScene
	if packed:
		car_model = packed.instantiate() as Node3D
		add_child(car_model)
		# Jika posisi depan mobil kebalik, aktifkan baris di bawah:
		# car_model.rotation_degrees.y = 180.0
	else:
		push_error("[CAR] Gagal memuat: " + car_model_path)

	# 3. Kamera kejar (chase camera) supaya layar tidak abu-abu
	camera = Camera3D.new()
	camera.position = Vector3(0, 2.5, 6.2)
	camera.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	camera.current = true
	camera.far = 2500.0
	add_child(camera)

	# 4. Cari & siapkan pivot 4 roda
	if car_model:
		_find_wheels(car_model)
		_setup_front_pivots()
	print("[CAR] Roda ditemukan: ", all_wheels.size())

func _find_wheels(node: Node) -> void:
	if node is Node3D and node.name in WHEEL_NAMES:
		all_wheels.append(node)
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
			var pivot := Node3D.new()
			var p := w.get_parent()
			p.add_child(pivot)
			pivot.global_transform.origin = w.global_transform.origin
			w.reparent(pivot, true)
			front_wheel_pivots.append(pivot)

func _physics_process(delta: float) -> void:
	var throttle := clamp(Input.get_action_strength("ui_up") + touch_throttle, 0.0, 1.0)
	var brake_in := clamp(Input.get_action_strength("ui_down") + touch_brake, 0.0, 1.0)
	var steer_in := clamp(Input.get_axis("ui_right", "ui_left") + touch_steer, -1.0, 1.0)

	# Gas & Rem
	if throttle > 0.01:
		current_speed = move_toward(current_speed, max_speed_mps, accel * throttle * delta)
	elif brake_in > 0.01:
		if current_speed > 0.5:
			current_speed = move_toward(current_speed, 0.0, brake_decel * brake_in * delta)
		else:
			current_speed = move_toward(current_speed, -12.0, accel * 0.6 * brake_in * delta)
	else:
		current_speed = move_toward(current_speed, 0.0, drag * delta)

	# Kemudi
	current_steer = move_toward(current_steer, steer_in * max_steer_angle, delta * 4.5)
	if abs(current_speed) > 0.2:
		var dir_sign := 1.0 if current_speed >= 0.0 else -1.0
		var speed_factor := clamp(abs(current_speed) / 10.0, 0.2, 1.0)
		rotate_y(current_steer * turn_speed * speed_factor * dir_sign * delta)

	# Gerakkan VehicleBody3D maju/mundur sesuai arah bodi
	var forward := -global_transform.basis.z
	linear_velocity.x = forward.x * current_speed
	linear_velocity.z = forward.z * current_speed

	# Belokkan roda depan & putar semua roda
	for pv in front_wheel_pivots:
		pv.rotation.y = current_steer

	var spin := (current_speed / wheel_radius) * delta
	for w in all_wheels:
		w.rotate_x(-spin)
