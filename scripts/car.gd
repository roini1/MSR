extends VehicleBody3D

# Sesuaikan nama node roda dengan hasil import .glb Porsche
@export var max_steer: float = 0.45      # Sudut belok maksimal (radian)
@export var engine_force_value: float = 350.0
@export var brake_force_value: float = 12.0

var steer_target: float = 0.0

func _physics_process(delta: float) -> void:
	# Input kemudi (A/D atau panah Kiri/Kanan)
	steer_target = Input.get_axis("ui_right", "ui_left") * max_steer
	steering = move_toward(steering, steer_target, delta * 3.0)

	# Input gas & rem (W/S atau panah Atas/Bawah)
	var throttle := Input.get_axis("ui_down", "ui_up")
	if throttle > 0.0:
		engine_force = throttle * engine_force_value
		brake = 0.0
	elif throttle < 0.0:
		engine_force = throttle * (engine_force_value * 0.6)
		brake = 0.0
	else:
		engine_force = 0.0
		brake = 1.5
