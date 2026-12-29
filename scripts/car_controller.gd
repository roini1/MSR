extends VehicleBody3D

@export var max_steer_angle: float = 0.42
@export var engine_force_value: float = 420.0
@export var brake_force_value: float = 14.0
@export var wheel_radius: float = 0.34

# Variabel input untuk dihubungkan dengan tombol sentuh HUD (hud.gd)
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer: float = 0.0

var all_wheels: Array[Node3D] = []
var front_wheel_pivots: Array[Node3D] = []
var current_steer: float = 0.0

const WHEEL_NAMES := [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

func _ready() -> void:
	_find_wheels(self)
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

	# Kemudi
	current_steer = move_toward(current_steer, steer_in * max_steer_angle, delta * 3.5)
	steering = current_steer

	# Gas & Rem
	if throttle > 0.01:
		engine_force = throttle * engine_force_value
		brake = 0.0
	elif brake_in > 0.01:
		engine_force = 0.0
		brake = brake_in * brake_force_value
	else:
		engine_force = 0.0
		brake = 1.2

	# Putar 4 mesh roda berdasarkan kecepatan aktual VehicleBody3D
	var forward_dir := -global_transform.basis.z
	var forward_speed := linear_velocity.dot(forward_dir)
	var spin := (forward_speed / wheel_radius) * delta

	for pv in front_wheel_pivots:
		pv.rotation.y = current_steer
	for w in all_wheels:
		w.rotate_x(-spin)
