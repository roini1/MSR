extends VehicleBody3D

@export var max_engine_force := 2800.0
@export var max_steer_angle := 0.42
@export var brake_power := 130.0
@export var nitro_boost := 1.7

var nitro := 100.0
var throttle_input := 0.0
var steer_input := 0.0
var brake_input := 0.0
var drift_input := false
var nitro_input := false

var rear_wheels: Array[VehicleWheel3D] = []
var brake_light_mat: StandardMaterial3D

func _ready() -> void:
	mass = 1350.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.35, 0)
	_build_visual_car()
	_setup_wheels()
	_setup_lights()
	_setup_camera()

func _build_visual_car() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.68, 0.72, 0.78)
	body_mat.metallic = 0.85
	body_mat.roughness = 0.22

	var chassis := MeshInstance3D.new()
	var c_mesh := BoxMesh.new()
	c_mesh.size = Vector3(1.9, 0.65, 4.3)
	chassis.mesh = c_mesh
	chassis.material_override = body_mat
	chassis.position = Vector3(0, 0.5, 0)
	add_child(chassis)

	var cabin := MeshInstance3D.new()
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.55, 0.5, 2.0)
	cabin.mesh = cab_mesh
	cabin.material_override = body_mat
	cabin.position = Vector3(0, 1.0, -0.25)
	add_child(cabin)

	var col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.9, 1.1, 4.3)
	col.shape = c_shape
	col.position = Vector3(0, 0.65, 0)
	add_child(col)

func _setup_wheels() -> void:
	var positions := [
		Vector3(-0.98, 0.35, 1.35),  # Depan Kiri
		Vector3(0.98, 0.35, 1.35),   # Depan Kanan
		Vector3(-0.98, 0.35, -1.35), # Belakang Kiri
		Vector3(0.98, 0.35, -1.35),  # Belakang Kanan
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
	tire_mat.roughness = 0.85

	for i in range(4):
		var w := VehicleWheel3D.new()
		w.position = positions[i]
		w.wheel_radius = 0.35
		w.wheel_rest_length = 0.16
		w.suspension_stiffness = 45.0
		w.damping_compression = 0.85
		w.damping_relaxation = 1.2
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		w.wheel_friction_slip = 2.6

		var w_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.35
		cyl.bottom_radius = 0.35
		cyl.height = 0.28
		w_mesh.mesh = cyl
		w_mesh.rotation_degrees.z = 90.0
		w_mesh.material_override = tire_mat
		w.add_child(w_mesh)

		add_child(w)
		if i >= 2:
			rear_wheels.append(w)

func _setup_lights() -> void:
	# Underglow neon merah
	var underglow := OmniLight3D.new()
	underglow.light_color = Color(1.0, 0.08, 0.12)
	underglow.light_energy = 4.2
	underglow.omni_range = 6.0
	underglow.position = Vector3(0, 0.18, 0)
	add_child(underglow)

	# Lampu depan (Headlights)
	for sx in [-0.65, 0.65]:
		var head := SpotLight3D.new()
		head.light_color = Color(0.92, 0.96, 1.0)
		head.light_energy = 5.5
		head.spot_range = 42.0
		head.spot_angle = 32.0
		head.position = Vector3(sx, 0.62, 2.18)
		head.rotation_degrees.y = 180.0
		add_child(head)

	# Lampu rem
	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(0.9, 0.1, 0.1)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.05, 0.05)
	brake_light_mat.emission_energy_multiplier = 2.0
	for sx in [-0.62, 0.62]:
		var tail := MeshInstance3D.new()
		var t_mesh := BoxMesh.new()
		t_mesh.size = Vector3(0.42, 0.14, 0.08)
		tail.mesh = t_mesh
		tail.material_override = brake_light_mat
		tail.position = Vector3(sx, 0.62, -2.16)
		add_child(tail)

func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.4, -6.2)
	cam.rotation_degrees = Vector3(-11, 180, 0)
	cam.fov = 72.0
	cam.current = true
	add_child(cam)

func get_speed_kmh() -> int:
	return int(linear_velocity.length() * 3.6)

func _physics_process(delta: float) -> void:
	var steer := steer_input
	if Input.is_action_pressed("ui_left"): steer += 1.0
	if Input.is_action_pressed("ui_right"): steer -= 1.0

	var throttle := throttle_input
	if Input.is_action_pressed("ui_up"): throttle = 1.0
	if Input.is_action_pressed("ui_down"): throttle = -0.6

	var braking := brake_input
	if Input.is_key_pressed(KEY_SPACE): braking = 1.0

	var drifting := drift_input or braking > 0.5
	var target_slip := 1.15 if drifting else 2.6
	for w in rear_wheels:
		w.wheel_friction_slip = lerp(w.wheel_friction_slip, target_slip, delta * 8.0)

	var force_mult := 1.0
	if nitro_input and nitro > 0.0 and throttle > 0.0:
		force_mult = nitro_boost
		nitro = max(0.0, nitro - delta * 26.0)
	else:
		nitro = min(100.0, nitro + delta * 8.0)

	steering = lerp(steering, clamp(steer, -1.0, 1.0) * max_steer_angle, delta * 7.5)
	engine_force = throttle * max_engine_force * force_mult
	brake = braking * brake_power

	if brake_light_mat:
		brake_light_mat.emission_energy_multiplier = 7.0 if braking > 0.2 else 2.0
