extends VehicleBody3D

@export var max_engine_force := 3200.0
@export var max_steer_angle := 0.44
@export var brake_power := 160.0
@export var nitro_boost := 1.75

var nitro := 100.0
var throttle_input := 0.0
var steer_input := 0.0
var brake_input := 0.0
var drift_input := false
var nitro_input := false

var rear_wheels: Array[VehicleWheel3D] = []
var brake_light_mat: StandardMaterial3D
var exhaust_flame_left: GPUParticles3D
var exhaust_flame_right: GPUParticles3D
var drift_smoke_left: GPUParticles3D
var drift_smoke_right: GPUParticles3D

func _ready() -> void:
	mass = 1400.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.42, 0)
	_build_sports_car_mesh()
	_setup_wheels()
	_setup_lights()
	_setup_particles()
	_setup_camera()

func _build_sports_car_mesh() -> void:
	# Bodi Utama (Widebody Tuner Coupe)
	var body_node := Node3D.new()
	body_node.name = "VisualBody"
	add_child(body_node)

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.65, 0.68, 0.72)
	mat_body.metallic = 0.9
	mat_body.roughness = 0.18

	var mat_carbon := StandardMaterial3D.new()
	mat_carbon.albedo_color = Color(0.12, 0.12, 0.13)
	mat_carbon.metallic = 0.8
	mat_carbon.roughness = 0.35

	# Sasis bawah
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(1.95, 0.45, 4.4)
	base.mesh = base_mesh
	base.material_override = mat_body
	base.position = Vector3(0, 0.4, 0)
	body_node.add_child(base)

	# Kap & Atap (Cabin)
	var cabin := MeshInstance3D.new()
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.5, 0.6, 2.3)
	cabin.mesh = cab_mesh
	cabin.material_override = mat_body
	cabin.position = Vector3(0, 0.9, -0.2)
	body_node.add_child(cabin)

	# Wing / Spoiler GT Carbon di belakang
	var spoiler_strut := MeshInstance3D.new()
	var s_strut_mesh := BoxMesh.new()
	s_strut_mesh.size = Vector3(1.5, 0.35, 0.1)
	spoiler_strut.mesh = s_strut_mesh
	spoiler_strut.material_override = mat_carbon
	spoiler_strut.position = Vector3(0, 0.8, -2.0)
	body_node.add_child(spoiler_strut)

	var spoiler_wing := MeshInstance3D.new()
	var s_wing_mesh := BoxMesh.new()
	s_wing_mesh.size = Vector3(1.85, 0.05, 0.35)
	spoiler_wing.mesh = s_wing_mesh
	spoiler_wing.material_override = mat_carbon
	spoiler_wing.position = Vector3(0, 0.98, -2.0)
	body_node.add_child(spoiler_wing)

	# Collider
	var col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.95, 1.2, 4.4)
	col.shape = c_shape
	col.position = Vector3(0, 0.65, 0)
	add_child(col)

func _setup_wheels() -> void:
	var positions := [
		Vector3(-0.96, 0.32, 1.35),
		Vector3(0.96, 0.32, 1.35),
		Vector3(-0.96, 0.32, -1.35),
		Vector3(0.96, 0.32, -1.35),
	]
	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.06, 0.06, 0.07)
	tire_mat.roughness = 0.8

	for i in range(4):
		var w := VehicleWheel3D.new()
		w.position = positions[i]
		w.wheel_radius = 0.34
		w.wheel_rest_length = 0.15
		w.suspension_stiffness = 50.0
		w.damping_compression = 0.9
		w.damping_relaxation = 1.3
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		w.wheel_friction_slip = 2.6

		var w_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.34
		cyl.bottom_radius = 0.34
		cyl.height = 0.28
		w_mesh.mesh = cyl
		w_mesh.rotation_degrees.z = 90.0
		w_mesh.material_override = tire_mat
		w.add_child(w_mesh)

		add_child(w)
		if i >= 2:
			rear_wheels.append(w)

func _setup_lights() -> void:
	# Underglow Neon Merah (NFS Style)
	var underglow := OmniLight3D.new()
	underglow.light_color = Color(1.0, 0.05, 0.1)
	underglow.light_energy = 5.0
	underglow.omni_range = 7.0
	underglow.position = Vector3(0, 0.15, 0)
	add_child(underglow)

	# Headlights
	for sx in [-0.65, 0.65]:
		var head := SpotLight3D.new()
		head.light_color = Color(0.9, 0.95, 1.0)
		head.light_energy = 6.0
		head.spot_range = 45.0
		head.spot_angle = 35.0
		head.position = Vector3(sx, 0.6, 2.15)
		head.rotation_degrees.y = 180.0
		add_child(head)

	# Brake lights
	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(1.0, 0.05, 0.05)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.02, 0.02)
	brake_light_mat.emission_energy_multiplier = 2.5
	for sx in [-0.65, 0.65]:
		var tail := MeshInstance3D.new()
		var t_mesh := BoxMesh.new()
		t_mesh.size = Vector3(0.35, 0.12, 0.06)
		tail.mesh = t_mesh
		tail.material_override = brake_light_mat
		tail.position = Vector3(sx, 0.6, -2.18)
		add_child(tail)

func _setup_particles() -> void:
	# Api Knalpot (Nitro Exhaust Flames)
	exhaust_flame_left = GPUParticles3D.new()
	exhaust_flame_right = GPUParticles3D.new()
	_configure_exhaust_particles(exhaust_flame_left, Vector3(-0.55, 0.32, -2.22))
	_configure_exhaust_particles(exhaust_flame_right, Vector3(0.55, 0.32, -2.22))
	add_child(exhaust_flame_left)
	add_child(exhaust_flame_right)

	# Asap Ban Drift
	drift_smoke_left = GPUParticles3D.new()
	drift_smoke_right = GPUParticles3D.new()
	_configure_smoke_particles(drift_smoke_left, Vector3(-0.96, 0.15, -1.35))
	_configure_smoke_particles(drift_smoke_right, Vector3(0.96, 0.15, -1.35))
	add_child(drift_smoke_left)
	add_child(drift_smoke_right)

func _configure_exhaust_particles(p: GPUParticles3D, pos: Vector3) -> void:
	p.position = pos
	p.emitting = false
	p.amount = 25
	p.lifetime = 0.15
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 0.1, -1)
	mat.spread = 15.0
	mat.initial_velocity_min = 12.0
	mat.initial_velocity_max = 18.0
	mat.color = Color(0.1, 0.5, 1.0) # Blue nitrous flame
	p.process_material = mat
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.12, 0.12, 0.12)
	p.draw_pass_1 = mesh

func _configure_smoke_particles(p: GPUParticles3D, pos: Vector3) -> void:
	p.position = pos
	p.emitting = false
	p.amount = 40
	p.lifetime = 0.6
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0, 1, -0.5)
	mat.spread = 35.0
	mat.initial_velocity_min = 2.0
	mat.initial_velocity_max = 5.0
	mat.color = Color(0.85, 0.85, 0.88, 0.45)
	p.process_material = mat
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.3, 0.3, 0.3)
	p.draw_pass_1 = mesh

func _setup_camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.2, -5.6)
	cam.rotation_degrees = Vector3(-10, 180, 0)
	cam.fov = 74.0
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

	var drifting := drift_input or (braking > 0.5 and abs(steering) > 0.1)
	var target_slip := 1.1 if drifting else 2.6
	for w in rear_wheels:
		w.wheel_friction_slip = lerp(w.wheel_friction_slip, target_slip, delta * 9.0)

	# Drift smoke
	var is_moving_fast = linear_velocity.length() > 6.0
	drift_smoke_left.emitting = drifting and is_moving_fast
	drift_smoke_right.emitting = drifting and is_moving_fast

	# Nitro logic & exhaust flames
	var force_mult := 1.0
	if nitro_input and nitro > 0.0 and throttle > 0.0:
		force_mult = nitro_boost
		nitro = max(0.0, nitro - delta * 25.0)
		exhaust_flame_left.emitting = true
		exhaust_flame_right.emitting = true
	else:
		nitro = min(100.0, nitro + delta * 8.0)
		exhaust_flame_left.emitting = false
		exhaust_flame_right.emitting = false

	steering = lerp(steering, clamp(steer, -1.0, 1.0) * max_steer_angle, delta * 8.0)
	engine_force = throttle * max_engine_force * force_mult
	brake = braking * brake_power

	if brake_light_mat:
		brake_light_mat.emission_energy_multiplier = 7.5 if braking > 0.2 else 2.5
