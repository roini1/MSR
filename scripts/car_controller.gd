extends VehicleBody3D

@export var max_engine_force := 3200.0
@export var max_steer_angle := 0.44
@export var brake_power := 160.0
@export var nitro_boost := 1.75

@export var model_scale := 1.0
@export var model_rotation_y_deg := 0.0
@export var model_offset_y := 0.22

var nitro := 100.0
var throttle_input := 0.0
var steer_input := 0.0
var brake_input := 0.0
var drift_input := false
var nitro_input := false

var has_custom_model := false
var wheels: Array[VehicleWheel3D] = []
var rear_wheels: Array[VehicleWheel3D] = []
var brake_light_mat: StandardMaterial3D
var exhaust_flame_left: GPUParticles3D
var exhaust_flame_right: GPUParticles3D
var drift_smoke_left: GPUParticles3D
var drift_smoke_right: GPUParticles3D

# Kamera orbit terpisah (anti guncang saat belok)
var cam_rig: Node3D
var cam: Camera3D
var cam_yaw_offset := 0.0
var cam_pitch_deg := -10.0
var cam_distance := 6.2
var cam_drag_touch_id := -1
var cam_auto_center_timer := 0.0

func _ready() -> void:
	if Engine.has_singleton("GameState") or get_node_or_null("/root/GameState") != null:
		var gs := get_node("/root/GameState")
		max_engine_force = gs.get_engine_force()
		max_steer_angle = gs.get_steer_angle()
		nitro_boost = gs.get_nitro_boost()

	mass = 1400.0
	angular_damp = 2.5
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.85, 0.0) # Titik berat rendah agar tidak miring kayak motor

	_setup_wheels()
	_build_sports_car_mesh()
	_setup_lights()
	_setup_particles()
	_setup_camera()

func _setup_wheels() -> void:
	var positions: Array[Vector3] = [
		Vector3(-0.96, 0.32, 1.35),
		Vector3(0.96, 0.32, 1.35),
		Vector3(-0.96, 0.32, -1.35),
		Vector3(0.96, 0.32, -1.35),
	]

	for i in range(4):
		var w := VehicleWheel3D.new()
		w.name = "Wheel_%d" % i
		w.position = positions[i]
		w.wheel_radius = 0.34
		w.wheel_rest_length = 0.16
		w.suspension_stiffness = 85.0
		w.damping_compression = 1.6
		w.damping_relaxation = 2.0
		w.wheel_roll_influence = 0.05 # Kunci biar bodi nggak gampang miring
		w.use_as_steering = i < 2
		w.use_as_traction = i >= 2
		w.wheel_friction_slip = 2.6

		add_child(w)
		wheels.append(w)
		if i >= 2:
			rear_wheels.append(w)

func _build_sports_car_mesh() -> void:
	var body_node := Node3D.new()
	body_node.name = "VisualBody"
	add_child(body_node)

	var glb_candidates: Array[String] = [
		"res://assets/cars/player_car.glb",
		"res://assets/env/player_car.glb"
	]
	if get_node_or_null("/root/GameState") != null:
		var car_info: Dictionary = get_node("/root/GameState").get_selected_car()
		glb_candidates.clear()
		for p in car_info["paths"]:
			glb_candidates.append(str(p))

	for glb_path in glb_candidates:
		if ResourceLoader.exists(glb_path):
			var car_scene := load(glb_path) as PackedScene
			if car_scene != null:
				var model := car_scene.instantiate()
				model.scale = Vector3.ONE * model_scale
				model.rotation_degrees.y = model_rotation_y_deg
				model.position.y = model_offset_y
				body_node.add_child(model)
				has_custom_model = true
				_attach_glb_wheels_to_physics(model)
				break

	if not has_custom_model:
		var mat_body := StandardMaterial3D.new()
		mat_body.albedo_color = Color(0.75, 0.78, 0.82)
		mat_body.metallic = 0.82
		mat_body.roughness = 0.22

		var base := MeshInstance3D.new()
		var base_mesh := BoxMesh.new()
		base_mesh.size = Vector3(1.95, 0.48, 4.4)
		base.mesh = base_mesh
		base.material_override = mat_body
		base.position = Vector3(0.0, 0.42, 0.0)
		body_node.add_child(base)

		var cabin := MeshInstance3D.new()
		var cab_mesh := BoxMesh.new()
		cab_mesh.size = Vector3(1.5, 0.56, 2.2)
		cabin.mesh = cab_mesh
		cabin.material_override = mat_body
		cabin.position = Vector3(0.0, 0.9, -0.2)
		body_node.add_child(cabin)

		var tire_mat := StandardMaterial3D.new()
		tire_mat.albedo_color = Color(0.08, 0.08, 0.09)
		tire_mat.roughness = 0.82
		for w in wheels:
			var w_mesh := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.34
			cyl.bottom_radius = 0.34
			cyl.height = 0.28
			w_mesh.mesh = cyl
			w_mesh.rotation_degrees.z = 90.0
			w_mesh.material_override = tire_mat
			w.add_child(w_mesh)

	var col := CollisionShape3D.new()
	var c_shape := BoxShape3D.new()
	c_shape.size = Vector3(1.95, 1.2, 4.4)
	col.shape = c_shape
	col.position = Vector3(0.0, 0.65, 0.0)
	add_child(col)

# Cari mesh roda di dalam model .glb lalu reparent ke VehicleWheel3D dengan posisi presisi
func _attach_glb_wheels_to_physics(root_node: Node) -> void:
	var wheel_nodes: Array[Node3D] = []
	_collect_wheel_nodes(root_node, wheel_nodes)

	for wn in wheel_nodes:
		if not is_instance_valid(wn):
			continue
		var global_xform := wn.global_transform
		var best_wheel: VehicleWheel3D = null
		var best_dist := 9999.0

		for w in wheels:
			var d := w.global_position.distance_to(global_xform.origin)
			if d < best_dist:
				best_dist = d
				best_wheel = w

		if best_wheel != null and best_dist < 2.2:
			wn.reparent(best_wheel, true)
			wn.position = Vector3.ZERO

func _collect_wheel_nodes(node: Node, out_list: Array[Node3D]) -> void:
	if node is Node3D:
		var lower_name := node.name.to_lower()
		var is_wheel_name := (
			lower_name.contains("wheel")
			or lower_name.contains("tire")
			or lower_name.contains("tyre")
			or lower_name.contains("rim")
			or lower_name.contains("roue")
			or lower_name.contains("velg")
			or lower_name.contains("ban")
			or lower_name.contains("hub")
			or lower_name in ["fl", "fr", "rl", "rr"]
		)
		if is_wheel_name and not lower_name.contains("steer"):
			out_list.append(node)
			return
	for child in node.get_children():
		_collect_wheel_nodes(child, out_list)

func _setup_lights() -> void:
	if has_custom_model:
		return

	brake_light_mat = StandardMaterial3D.new()
	brake_light_mat.albedo_color = Color(1.0, 0.08, 0.08)
	brake_light_mat.emission_enabled = true
	brake_light_mat.emission = Color(1.0, 0.04, 0.04)
	brake_light_mat.emission_energy_multiplier = 1.2

	var xs: Array[float] = [-0.62, 0.62]
	for sx in xs:
		var tail := MeshInstance3D.new()
		var t_mesh := BoxMesh.new()
		t_mesh.size = Vector3(0.32, 0.1, 0.05)
		tail.mesh = t_mesh
		tail.material_override = brake_light_mat
		tail.position = Vector3(sx, 0.72, -2.18)
		add_child(tail)

func _make_soft_smoke_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.55),
		Color(0.92, 0.92, 0.94, 0.22),
		Color(0.88, 0.88, 0.9, 0.0)
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex

func _setup_particles() -> void:
	exhaust_flame_left = GPUParticles3D.new()
	exhaust_flame_right = GPUParticles3D.new()
	_configure_exhaust_particles(exhaust_flame_left, Vector3(-0.55, 0.34, -2.2))
	_configure_exhaust_particles(exhaust_flame_right, Vector3(0.55, 0.34, -2.2))
	add_child(exhaust_flame_left)
	add_child(exhaust_flame_right)

	drift_smoke_left = GPUParticles3D.new()
	drift_smoke_right = GPUParticles3D.new()
	var smoke_tex := _make_soft_smoke_texture()
	_configure_smoke_particles(drift_smoke_left, Vector3(-0.92, 0.14, -1.35), smoke_tex)
	_configure_smoke_particles(drift_smoke_right, Vector3(0.92, 0.14, -1.35), smoke_tex)
	add_child(drift_smoke_left)
	add_child(drift_smoke_right)

func _configure_exhaust_particles(p: GPUParticles3D, pos: Vector3) -> void:
	p.position = pos
	p.emitting = false
	p.amount = 20
	p.lifetime = 0.14

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.05, -1.0)
	mat.spread = 12.0
	mat.initial_velocity_min = 10.0
	mat.initial_velocity_max = 16.0
	mat.color = Color(0.18, 0.58, 1.0, 0.9)
	p.process_material = mat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.28, 0.28)
	var pass_mat := StandardMaterial3D.new()
	pass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pass_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pass_mat.albedo_texture = _make_soft_smoke_texture()
	pass_mat.vertex_color_use_as_albedo = true
	quad.material = pass_mat
	p.draw_pass_1 = quad

func _configure_smoke_particles(p: GPUParticles3D, pos: Vector3, smoke_tex: Texture2D) -> void:
	p.position = pos
	p.emitting = false
	p.amount = 38
	p.lifetime = 0.85

	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.85, -0.4)
	mat.spread = 28.0
	mat.initial_velocity_min = 0.9
	mat.initial_velocity_max = 2.4
	mat.gravity = Vector3(0.0, 0.6, 0.0)
	mat.damping_min = 1.2
	mat.damping_max = 2.2
	mat.scale_min = 0.7
	mat.scale_max = 1.35

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.45))
	scale_curve.add_point(Vector2(0.4, 1.15))
	scale_curve.add_point(Vector2(1.0, 1.85))
	var scale_tex := CurveTexture.new()
	scale_tex.curve = scale_curve
	mat.scale_curve = scale_tex

	var alpha_grad := Gradient.new()
	alpha_grad.colors = PackedColorArray([
		Color(0.95, 0.95, 0.96, 0.0),
		Color(0.92, 0.92, 0.94, 0.55),
		Color(0.9, 0.9, 0.92, 0.0)
	])
	alpha_grad.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	var color_ramp := GradientTexture1D.new()
	color_ramp.gradient = alpha_grad
	mat.color_ramp = color_ramp
	p.process_material = mat

	var quad := QuadMesh.new()
	quad.size = Vector2(1.15, 1.15)
	var pass_mat := StandardMaterial3D.new()
	pass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pass_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	pass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pass_mat.albedo_texture = smoke_tex
	pass_mat.vertex_color_use_as_albedo = true
	pass_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	quad.material = pass_mat
	p.draw_pass_1 = quad

func _setup_camera() -> void:
	cam_rig = Node3D.new()
	cam_rig.top_level = true
	add_child(cam_rig)

	cam = Camera3D.new()
	cam.fov = 68.0
	cam_rig.add_child(cam)
	cam.make_current()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and cam_drag_touch_id == -1:
			cam_drag_touch_id = event.index
		elif not event.pressed and event.index == cam_drag_touch_id:
			cam_drag_touch_id = -1
			cam_auto_center_timer = 1.8
	elif event is InputEventScreenDrag and event.index == cam_drag_touch_id:
		cam_yaw_offset -= event.relative.x * 0.0065
		cam_pitch_deg = clampf(cam_pitch_deg - event.relative.y * 0.15, -35.0, -4.0)
		cam_auto_center_timer = 2.0
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		cam_yaw_offset -= event.relative.x * 0.0065
		cam_pitch_deg = clampf(cam_pitch_deg - event.relative.y * 0.15, -35.0, -4.0)
		cam_auto_center_timer = 2.0

func _process(delta: float) -> void:
	if cam_rig == null:
		return

	if cam_drag_touch_id == -1:
		if cam_auto_center_timer > 0.0:
			cam_auto_center_timer -= delta
		elif linear_velocity.length() > 4.0:
			cam_yaw_offset = lerpf(cam_yaw_offset, 0.0, delta * 1.8)

	var car_yaw := global_transform.basis.get_euler().y
	var desired_yaw := car_yaw + cam_yaw_offset
	var target_pivot := global_position + Vector3(0.0, 1.35, 0.0)

	cam_rig.global_position = cam_rig.global_position.lerp(target_pivot, clampf(delta * 10.0, 0.0, 1.0))
	var current_yaw := cam_rig.rotation.y
	cam_rig.rotation.y = lerp_angle(current_yaw, desired_yaw, clampf(delta * 8.0, 0.0, 1.0))
	cam_rig.rotation.x = 0.0
	cam_rig.rotation.z = 0.0

	var pitch_rad := deg_to_rad(cam_pitch_deg)
	cam.position = Vector3(0.0, -sin(pitch_rad) * cam_distance * 0.85, -cos(pitch_rad) * cam_distance)
	cam.look_at(cam_rig.global_position + Vector3(0.0, 0.2, 0.0), Vector3.UP)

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

	var drifting := drift_input or (braking > 0.5 and absf(steering) > 0.1)
	var target_slip := 1.25 if drifting else 2.6
	for w in rear_wheels:
		w.wheel_friction_slip = lerpf(w.wheel_friction_slip, target_slip, delta * 9.0)

	var is_moving_fast := linear_velocity.length() > 4.5
	drift_smoke_left.emitting = (drifting or braking > 0.35) and is_moving_fast
	drift_smoke_right.emitting = (drifting or braking > 0.35) and is_moving_fast

	var force_mult := 1.0
	if nitro_input and nitro > 0.0 and throttle > 0.0:
		force_mult = nitro_boost
		nitro = maxf(0.0, nitro - delta * 25.0)
		exhaust_flame_left.emitting = true
		exhaust_flame_right.emitting = true
	else:
		nitro = minf(100.0, nitro + delta * 8.0)
		exhaust_flame_left.emitting = false
		exhaust_flame_right.emitting = false

	steering = lerpf(steering, clampf(steer, -1.0, 1.0) * max_steer_angle, delta * 8.0)
	engine_force = throttle * max_engine_force * force_mult
	brake = braking * brake_power

	# Batasi kemiringan bodi (anti rebah kayak motor)
	var e := rotation
	e.z = clampf(e.z, -0.06, 0.06)
	e.x = clampf(e.x, -0.10, 0.10)
	rotation = e

	if brake_light_mat != null:
		brake_light_mat.emission_energy_multiplier = 4.5 if braking > 0.2 else 1.2
