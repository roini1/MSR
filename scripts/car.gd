extends Node3D

@export var max_speed_mps: float = 55.0   # ~198 KM/H
@export var accel: float = 18.0
@export var brake_decel: float = 28.0
@export var drag: float = 5.0
@export var max_steer_angle: float = 0.42 # radian
@export var turn_speed: float = 1.9
@export var wheel_radius: float = 0.34

# Isi dari tombol sentuh HUD kalau ada (opsional)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0

var current_speed: float = 0.0
var current_steer: float = 0.0

var all_wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []

const WHEEL_NAMES := [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

func _ready() -> void:
	_find_wheels(self)
	_setup_front_pivots()
	print("[CAR] Total roda ditemukan: ", all_wheels.size())

func _find_wheels(node: Node) -> void:
	if node is Node3D and node.name in WHEEL_NAMES:
		all_wheels.append(node)
		return
	for child in node.get_children():
		_find_wheels(child)

func _setup_front_pivots() -> void:
	if all_wheels.is_empty():
		return

	# Cari posisi rata-rata Z untuk memisahkan roda depan dan belakang
	var avg_z: float = 0.0
	for w in all_wheels:
		avg_z += w.global_position.z
	avg_z /= float(all_wheels.size())

	for w in all_wheels:
		var is_front = w.global_position.z < avg_z # Asumsi depan mobil menghadap -Z
		if is_front:
			var pivot = Node3D.new()
			var p = w.get_parent()
			p.add_child(pivot)
			pivot.global_transform.origin = w.global_transform.origin
			w.reparent(pivot, true)
			front_wheel_pivots.append(pivot)

func _physics_process(delta: float) -> void:
	# Input keyboard + sentuh
	var throttle = Input.get_action_strength("ui_up") + touch_throttle
	var brake_in = Input.get_action_strength("ui_down") + touch_brake
	var steer_in = Input.get_axis("ui_right", "ui_left") + touch_steer
	steer_in = clamp(steer_in, -1.0, 1.0)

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

	# Belok bodi mobil (baru belok kalau mobil sedang jalan)
	current_steer = move_toward(current_steer, steer_in * max_steer_angle, delta * 5.0)
	if abs(current_speed) > 0.2:
		var dir_sign = 1.0 if current_speed >= 0.0 else -1.0
		var speed_factor = clamp(abs(current_speed) / 10.0, 0.2, 1.0)
		rotate_y(current_steer * turn_speed * speed_factor * dir_sign * delta)

	# Gerakkan mobil maju ke arah -Z lokal
	translate_object_local(Vector3(0, 0, -current_speed * delta))

	# Belokkan pivot roda depan
	for pv in front_wheel_pivots:
		pv.rotation.y = current_steer

	# Putar keempat roda sesuai kecepatan
	var spin = (current_speed / wheel_radius) * delta
	for w in all_wheels:
		w.rotate_x(-spin)
