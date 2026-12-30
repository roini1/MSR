extends VehicleBody3D

@export var car_model_path: String = "res://assets/cars/player_car.glb"
@export var max_speed_mps: float = 62.0
@export var accel: float = 22.0
@export var brake_decel: float = 34.0
@export var drag: float = 4.5
@export var max_steer_angle: float = 0.42
@export var turn_speed: float = 2.0
@export var wheel_radius: float = 0.34

var steer_input: float = 0.0
var throttle_input: float = 0.0
var brake_input: float = 0.0
var drift_input: bool = false
var nitro_input: bool = false
var nitro: float = 100.0

var current_speed: float = 0.0
var current_steer: float = 0.0
var wheel_spin_angle: float = 0.0
var wheels_ready: bool = false

var car_model: Node3D
var wheel_rig: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var underglow_light: OmniLight3D
var exhaust_flames: Array[MeshInstance3D] = []
var tire_smoke_left: GPUParticles3D
var tire_smoke_right: GPUParticles3D

var candidate_wheels: Array[Dictionary] = []
var front_wheel_pivots: Array[Node3D] = []
var wheel_spin_pivots: Array[Node3D] = []

var cam_yaw: float = 0.0
var cam_pitch: float = -10.0
var cam_distance: float = 5.8
var is_dragging_cam: bool = false
var drag_touch_index: int = -1

const PORSCHE_WHEEL_NAMES: Array[String] = [
	"Circle.038_1", "Circle_038_1",
	"Circle.037_2", "Circle_037_2",
	"Circle.051_37", "Circle_051_37",
	"Circle.050_51", "Circle_050_51"
]

const WHEEL_KEYWORDS: Array[String] = [
	"wheel", "tire", "tyre", "rim", "velg", "roda", "ban",
	"wheelfl", "wheelfr", "wheelrl", "wheelrr", "w_fl", "w_fr", "w_rl", "w_rr"
]

const WHEEL_EXCLUDE_KEYWORDS: Array[String] = [
	"steering", "setir", "caliper", "brake", "disc", "rotor",
	"interior", "dash", "seat", "body", "door", "hood", "bumper",
	"wing", "spoiler", "glass", "window", "light", "lamp", "mirror",
	"fender", "arch", "well", "exhaust", "logo", "badge", "chassis", "floor"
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
	cam_pivot = Node3D.new()
	cam_pivot.position = Vector3(0.0, 1.0, 0.0)
	add_child(cam_pivot)

	camera = Camera3D.new()
	camera.position = Vector3(0.0, 0.8, cam_distance)
	camera.fov = 70.0
	camera.far = 5500.0
	cam_pivot.add_child(camera)
	camera.make_current()

	if not has_node("CollisionShape3D"):
		var col: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(1.9, 1.1, 4.3)
		col.shape = box
		col.position = Vector3(0.0, 0.55, 0.0)
		add_child(col)

	wheel_rig = Node3D.new()
	wheel_rig.name = "WheelRig"
	add_child(wheel_rig)

	var model_to_load: String = _resolve_car_model_path()
	var packed: Resource = load(model_to_load)
	if packed is PackedScene:
		car_model = (packed as PackedScene).instantiate() as Node3D
		car_model.rotation_degrees.y = 180.0
		add_child(car_model)
		# Ukur roda segera di ruang lokal (tanpa terganggu pergerakan fisika)
		call_deferred("_setup_wheels_now")
	else:
		push_error("[CAR] Gagal memuat: " + model_to_load)
		wheels_ready = true

	_setup_underglow_and_lights()
	_setup_exhaust_flames()
	_setup_tire_smoke()

# Transformasi murni dari node ke ruang lokal `self` (anti drift global_transform)
func _get_local_xf(node: Node) -> Transform3D:
	var xf: Transform3D = Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != self:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

func _transform_aabb(xf: Transform3D, aabb: AABB) -> AABB:
	var corners: Array[Vector3] = [
		aabb.position,
		aabb.position + Vector3(aabb.size.x, 0.0, 0.0),
		aabb.position + Vector3(0.0, aabb.size.y, 0.0),
		aabb.position + Vector3(0.0, 0.0, aabb.size.z),
		aabb.position + Vector3(aabb.size.x, aabb.size.y, 0.0),
		aabb.position + Vector3(aabb.size.x, 0.0, aabb.size.z),
		aabb.position + Vector3(0.0, aabb.size.y, aabb.size.z),
		aabb.position + aabb.size
	]
	var min_v: Vector3 = xf * corners[0]
	var max_v: Vector3 = min_v
	for i in range(1, corners.size()):
		var pt: Vector3 = xf * corners[i]
		min_v = Vector3(minf(min_v.x, pt.x), minf(min_v.y, pt.y), minf(min_v.z, pt.z))
		max_v = Vector3(maxf(max_v.x, pt.x), maxf(max_v.y, pt.y), maxf(max_v.z, pt.z))
	return AABB(min_v, max_v - min_v)

func _get_aabb_in_car_space(node: Node) -> AABB:
	var result: AABB = AABB()
	var has_aabb: bool = false
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = _transform_aabb(_get_local_xf(mi), mi.mesh.get_aabb())
				result = result.merge(aabb) if has_aabb else aabb
				has_aabb = true
		for ch in cur.get_children():
			stack.append(ch)
	return result

# Hitung pusat lingkaran ban eksak di ruang lokal dari SEMUA vertex mesh roda terbesar
func _get_exact_wheel_hub_local(node: Node, fallback: Vector3) -> Vector3:
	var min_v: Vector3 = Vector3(INF, INF, INF)
	var max_v: Vector3 = Vector3(-INF, -INF, -INF)
	var found_any: bool = false

	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var rel_xf: Transform3D = _get_local_xf(mi)
				for s in range(mi.mesh.get_surface_count()):
					var arrays: Array = mi.mesh.surface_get_arrays(s)
					if arrays.size() > Mesh.ARRAY_VERTEX:
						var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
						for i in range(verts.size()):
							var p: Vector3 = rel_xf * verts[i]
							min_v.x = minf(min_v.x, p.x)
							min_v.y = minf(min_v.y, p.y)
							min_v.z = minf(min_v.z, p.z)
							max_v.x = maxf(max_v.x, p.x)
							max_v.y = maxf(max_v.y, p.y)
							max_v.z = maxf(max_v.z, p.z)
							found_any = true
		for ch in cur.get_children():
			stack.append(ch)

	if found_any:
		return (min_v + max_v) * 0.5
	return fallback

func _has_porsche_wheels(node: Node) -> bool:
	if str(node.name) in PORSCHE_WHEEL_NAMES:
		return true
	for child in node.get_children():
		if _has_porsche_wheels(child):
			return true
	return false

func _is_excluded_name(raw_name: String) -> bool:
	var lname: String = raw_name.to_lower()
	for ex in WHEEL_EXCLUDE_KEYWORDS:
		if ex in lname:
			return true
	return false

func _matches_wheel_keyword(raw_name: String) -> bool:
	if _is_excluded_name(raw_name):
		return false
	var lname: String = raw_name.to_lower()
	for kw in WHEEL_KEYWORDS:
		if kw in lname:
			return true
	return false

func _collect_wheel_candidates(node: Node, is_porsche: bool) -> void:
	if node != car_model and node is Node3D:
		var raw_name: String = str(node.name)
		if is_porsche:
			if raw_name in PORSCHE_WHEEL_NAMES:
				var paabb: AABB = _get_aabb_in_car_space(node)
				if paabb.size != Vector3.ZERO:
					candidate_wheels.append({
						"node": node as Node3D,
						"aabb": paabb,
						"center": _get_exact_wheel_hub_local(node, paabb.get_center()),
						"volume": paabb.size.x * paabb.size.y * paabb.size.z
					})
				return
		else:
			if _matches_wheel_keyword(raw_name):
				var waabb: AABB = _get_aabb_in_car_space(node)
				if waabb.size != Vector3.ZERO:
					var max_dim: float = maxf(waabb.size.x, maxf(waabb.size.y, waabb.size.z))
					var c: Vector3 = _get_exact_wheel_hub_local(node, waabb.get_center())
					if max_dim >= 0.20 and max_dim <= 1.20 and c.y >= -0.35 and c.y <= 0.95:
						candidate_wheels.append({
							"node": node as Node3D,
							"aabb": waabb,
							"center": c,
							"volume": waabb.size.x * waabb.size.y * waabb.size.z
						})
						return
	for child in node.get_children():
		_collect_wheel_candidates(child, is_porsche)

func _collect_wheels_by_geometry(node: Node, full_aabb: AABB) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and not _is_excluded_name(str(mi.name)):
			var aabb: AABB = _get_aabb_in_car_space(mi)
			if aabb.size != Vector3.ZERO:
				var c: Vector3 = _get_exact_wheel_hub_local(mi, aabb.get_center())
				var h_ratio: float = (c.y - full_aabb.position.y) / maxf(full_aabb.size.y, 0.01)
				var x_ratio: float = absf(c.x) / maxf(full_aabb.size.x * 0.5, 0.01)
				var yz_ratio: float = aabb.size.y / maxf(aabb.size.z, 0.01)
				var is_wheel_sized: bool = aabb.size.y >= 0.25 and aabb.size.y <= 1.05 and aabb.size.z >= 0.25 and aabb.size.z <= 1.05
				var is_round_yz: bool = yz_ratio >= 0.72 and yz_ratio <= 1.38
				var is_at_corner: bool = h_ratio <= 0.45 and x_ratio >= 0.42
				if is_wheel_sized and is_round_yz and is_at_corner:
					candidate_wheels.append({
						"node": mi,
						"aabb": aabb,
						"center": c,
						"volume": aabb.size.x * aabb.size.y * aabb.size.z
					})
	for child in node.get_children():
		_collect_wheels_by_geometry(child, full_aabb)

func _setup_wheels_now() -> void:
	if car_model == null or not is_inside_tree():
		wheels_ready = true
		return

	candidate_wheels.clear()
	front_wheel_pivots.clear()
	wheel_spin_pivots.clear()
	wheel_rig.transform = Transform3D.IDENTITY

	var full_aabb: AABB = _get_aabb_in_car_space(car_model)
	if full_aabb.size != Vector3.ZERO:
		if full_aabb.position.y < -0.06 or full_aabb.position.y > 0.14:
			car_model.position.y -= full_aabb.position.y
			full_aabb = _get_aabb_in_car_space(car_model)

	var is_porsche: bool = _has_porsche_wheels(car_model)
	_collect_wheel_candidates(car_model, is_porsche)

	if candidate_wheels.size() < 4 and full_aabb.size != Vector3.ZERO:
		candidate_wheels.clear()
		_collect_wheels_by_geometry(car_model, full_aabb)

	if candidate_wheels.is_empty():
		wheels_ready = true
		return

	var avg_z: float = 0.0
	for item in candidate_wheels:
		avg_z += (item["center"] as Vector3).z
	avg_z /= float(candidate_wheels.size())

	var clusters: Dictionary = { "FL": [], "FR": [], "RL": [], "RR": [] }
	for item in candidate_wheels:
		var c: Vector3 = item["center"] as Vector3
		var key: String = ("F" if c.z < avg_z else "R") + ("L" if c.x < 0.0 else "R")
		(clusters[key] as Array).append(item)

	var radius_sum: float = 0.0
	var radius_count: int = 0

	for key in ["FL", "FR", "RL", "RR"]:
		var group: Array = clusters[key] as Array
		if group.is_empty():
			continue

		# Ambil titik poros HANYA dari mesh ban paling besar (mengabaikan baut/kaliper)
		var best_item: Dictionary = group[0] as Dictionary
		for item in group:
			var d: Dictionary = item as Dictionary
			if float(d["volume"]) > float(best_item["volume"]):
				best_item = d

		var pivot_pos: Vector3 = best_item["center"] as Vector3
		var best_aabb: AABB = best_item["aabb"] as AABB
		radius_sum += best_aabb.size.y * 0.5
		radius_count += 1

		var steer_pivot: Node3D = Node3D.new()
		steer_pivot.name = "Steer_" + key
		steer_pivot.transform = Transform3D(Basis.IDENTITY, pivot_pos)
		wheel_rig.add_child(steer_pivot)

		var spin_pivot: Node3D = Node3D.new()
		spin_pivot.name = "Spin_" + key
		spin_pivot.transform = Transform3D.IDENTITY
		steer_pivot.add_child(spin_pivot)

		# Hitung ulang transform lokal secara eksak (tanpa reparent global_transform)
		for item in group:
			var n: Node3D = (item as Dictionary)["node"] as Node3D
			if not is_instance_valid(n):
				continue
			var local_in_car: Transform3D = _get_local_xf(n)
			var old_parent: Node = n.get_parent()
			if old_parent != null:
				old_parent.remove_child(n)
			spin_pivot.add_child(n)
			n.transform = Transform3D(Basis.IDENTITY, -pivot_pos) * local_in_car

		wheel_spin_pivots.append(spin_pivot)
		if key.begins_with("F"):
			front_wheel_pivots.append(steer_pivot)

	if radius_count > 0:
		wheel_radius = clampf(radius_sum / float(radius_count), 0.26, 0.45)

	wheels_ready = true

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
		hl.light_energy = 4.5
		hl.spot_range = 60.0
		hl.spot_angle = 35.0
		hl.shadow_enabled = false
		add_child(hl)

	var tail_light: OmniLight3D = OmniLight3D.new()
	tail_light.position = Vector3(0.0, 0.7, 2.2)
	tail_light.light_color = Color(1.0, 0.05, 0.05)
	tail_light.light_energy = 2.2
	tail_light.omni_range = 4.5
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
	if not wheels_ready:
		return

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

	global_position.x = clampf(global_position.x, -4500.0, 4500.0)
	global_position.z = clampf(global_position.z, -5500.0, 2000.0)

	if global_position.y < -2.0:
		global_position.y = 0.4
		linear_velocity = Vector3.ZERO

	# Steer murni di sumbu Y
	for pv in front_wheel_pivots:
		pv.rotation = Vector3(0.0, current_steer, 0.0)

	# Spin murni di sumbu X
	var spin: float = (current_speed / wheel_radius) * delta
	wheel_spin_angle = fposmod(wheel_spin_angle - spin, TAU)
	for sp in wheel_spin_pivots:
		sp.rotation = Vector3(wheel_spin_angle, 0.0, 0.0)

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
