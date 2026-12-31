extends Node3D
## Madura Street Racing - Main Scene Controller (Godot 4.3)
## Fix: Guaranteed KELUAR / MASUK MOBIL on CanvasLayer 50, road raycast snap, anti-tenggelam.

const HUD_SCRIPT_PATH: String = "res://scripts/hud.gd"
const BUILDER_SCRIPT_PATH: String = "res://scripts/suramadu_builder.gd"
const CAR_SCRIPT_PATH: String = "res://scripts/car_controller.gd"
const PLAYER_MODEL_PATH: String = "res://assets/characters/player.glb"
const MAIN_MENU_PATH: String = "res://scenes/main_menu.tscn"

var world_builder: Node3D = null
var car: Node3D = null
var hud: CanvasLayer = null
var player_on_foot: CharacterBody3D = null
var is_driving: bool = true

var player_cam_pivot: Node3D = null
var player_cam: Camera3D = null
var sys_ui_layer: CanvasLayer = null
var btn_exit_top: Button = null
var btn_enter_car: Button = null
var rain_particles: GPUParticles3D = null
var walk_speed: float = 6.5


func _ready() -> void:
	_find_or_create_world()
	_find_or_create_car()
	_find_or_create_hud()
	_setup_top_system_buttons()
	call_deferred("_connect_hud_signals")
	_setup_rain_fx()


func _is_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


func _find_or_create_world() -> void:
	for child in get_children():
		if child is Node3D and child.get_script() != null:
			var s_path: String = str(child.get_script().resource_path)
			if s_path.ends_with("suramadu_builder.gd"):
				world_builder = child as Node3D
				return

	if ResourceLoader.exists(BUILDER_SCRIPT_PATH):
		var script: GDScript = load(BUILDER_SCRIPT_PATH) as GDScript
		if script != null:
			world_builder = script.new() as Node3D
			world_builder.name = "SuramaduBuilder"
			add_child(world_builder)


func _find_or_create_car() -> void:
	car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
	if car == null:
		for child in get_children():
			if child is Node3D and child.get_script() != null:
				var s_path: String = str(child.get_script().resource_path)
				if s_path.ends_with("car_controller.gd"):
					car = child as Node3D
					break

	if car == null and ResourceLoader.exists(CAR_SCRIPT_PATH):
		var script: GDScript = load(CAR_SCRIPT_PATH) as GDScript
		if script != null:
			car = script.new() as Node3D
			car.name = "PlayerCar"
			add_child(car)

	if car != null:
		if _is_sandbox_mode():
			car.position = Vector3(4.0, 2.0, -19.0)
		else:
			car.position = Vector3(3.2, 9.5, 210.0)
		call_deferred("_snap_car_to_road")


func _snap_car_to_road() -> void:
	if car == null:
		return
	var space_state := get_world_3d().direct_space_state
	var origin: Vector3 = car.global_position + Vector3(0.0, 20.0, 0.0)
	var target: Vector3 = car.global_position + Vector3(0.0, -40.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [car]
	var hit := space_state.intersect_ray(query)
	if not hit.is_empty():
		car.global_position.y = hit.position.y + 0.15
		if car is CharacterBody3D:
			(car as CharacterBody3D).velocity = Vector3.ZERO


func _find_or_create_hud() -> void:
	for child in get_children():
		if child is CanvasLayer and child.get_script() != null:
			var s_path: String = str(child.get_script().resource_path)
			if s_path.ends_with("hud.gd"):
				hud = child as CanvasLayer
				return

	if ResourceLoader.exists(HUD_SCRIPT_PATH):
		var script: GDScript = load(HUD_SCRIPT_PATH) as GDScript
		if script != null:
			hud = script.new() as CanvasLayer
			hud.name = "HUD"
			add_child(hud)


func _setup_top_system_buttons() -> void:
	sys_ui_layer = CanvasLayer.new()
	sys_ui_layer.name = "SystemOverlayLayer"
	sys_ui_layer.layer = 50
	add_child(sys_ui_layer)

	btn_exit_top = Button.new()
	btn_exit_top.text = "KELUAR"
	btn_exit_top.anchor_left = 1.0
	btn_exit_top.anchor_right = 1.0
	btn_exit_top.anchor_top = 0.0
	btn_exit_top.anchor_bottom = 0.0
	btn_exit_top.offset_left = -150.0
	btn_exit_top.offset_right = -20.0
	btn_exit_top.offset_top = 20.0
	btn_exit_top.offset_bottom = 66.0
	btn_exit_top.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_exit_top.focus_mode = Control.FOCUS_NONE
	btn_exit_top.button_down.connect(_on_exit_car_requested)
	sys_ui_layer.add_child(btn_exit_top)

	btn_enter_car = Button.new()
	btn_enter_car.text = "MASUK MOBIL"
	btn_enter_car.anchor_left = 1.0
	btn_enter_car.anchor_right = 1.0
	btn_enter_car.anchor_top = 0.0
	btn_enter_car.anchor_bottom = 0.0
	btn_enter_car.offset_left = -190.0
	btn_enter_car.offset_right = -20.0
	btn_enter_car.offset_top = 20.0
	btn_enter_car.offset_bottom = 66.0
	btn_enter_car.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_enter_car.focus_mode = Control.FOCUS_NONE
	btn_enter_car.visible = false
	btn_enter_car.button_down.connect(_on_enter_car_requested)
	sys_ui_layer.add_child(btn_enter_car)


func _connect_hud_signals() -> void:
	if hud == null:
		return

	if hud.has_signal("exit_requested") and not hud.is_connected("exit_requested", _on_exit_car_requested):
		hud.connect("exit_requested", _on_exit_car_requested)
	if hud.has_signal("menu_requested") and not hud.is_connected("menu_requested", _on_menu_requested):
		hud.connect("menu_requested", _on_menu_requested)

	# Sembunyikan tombol KELUAR bawaan HUD supaya tidak tumpuk dengan tombol Layer 50
	for node in hud.find_children("*", "Button", true, false):
		var btn: Button = node as Button
		if btn == null:
			continue
		var label_txt: String = btn.text.to_upper().strip_edges()
		var n_low: String = btn.name.to_lower()
		if label_txt == "KELUAR" or "exit" in n_low or "keluar" in n_low:
			btn.visible = false
		elif "MENU" in label_txt or "menu" in n_low:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.z_index = 100
			if not btn.button_down.is_connected(_on_menu_requested):
				btn.button_down.connect(_on_menu_requested)


func _setup_rain_fx() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "NightRain"
	rain_particles.amount = 1100
	rain_particles.lifetime = 0.85
	rain_particles.preprocess = 0.5
	rain_particles.visibility_aabb = AABB(Vector3(-35, -15, -35), Vector3(70, 35, 70))

	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(26.0, 1.0, 26.0)
	pmat.direction = Vector3(0.0, -1.0, 0.12)
	pmat.spread = 3.0
	pmat.initial_velocity_min = 24.0
	pmat.initial_velocity_max = 30.0
	pmat.gravity = Vector3(0.0, -12.0, 0.0)
	rain_particles.process_material = pmat

	var drop: BoxMesh = BoxMesh.new()
	drop.size = Vector3(0.015, 0.72, 0.015)
	var dmat: StandardMaterial3D = StandardMaterial3D.new()
	dmat.albedo_color = Color(0.75, 0.85, 1.0, 0.34)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = dmat
	rain_particles.draw_pass_1 = drop

	add_child(rain_particles)


func _find_existing_player() -> CharacterBody3D:
	var found: Node = get_tree().get_first_node_in_group("player_character")
	if found is CharacterBody3D:
		return found as CharacterBody3D
	var by_name: Node = find_child("Player", true, false)
	if by_name is CharacterBody3D:
		return by_name as CharacterBody3D
	return null


func _create_fallback_player() -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.name = "Player"
	body.add_to_group("player_character")

	var col: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.825, 0.0)
	body.add_child(col)

	if ResourceLoader.exists(PLAYER_MODEL_PATH):
		var packed: PackedScene = load(PLAYER_MODEL_PATH) as PackedScene
		if packed != null:
			var model: Node3D = packed.instantiate() as Node3D
			if model != null:
				model.name = "PlayerModel"
				body.add_child(model)
				var anim: AnimationPlayer = model.find_child("*", true, false) as AnimationPlayer
				if anim != null and anim.get_animation_list().size() > 0:
					anim.play(anim.get_animation_list()[0])
	else:
		var mesh_inst: MeshInstance3D = MeshInstance3D.new()
		var mesh_cap: CapsuleMesh = CapsuleMesh.new()
		mesh_cap.radius = 0.30
		mesh_cap.height = 1.60
		mesh_inst.mesh = mesh_cap
		mesh_inst.position = Vector3(0.0, 0.80, 0.0)
		var p_mat: StandardMaterial3D = StandardMaterial3D.new()
		p_mat.albedo_color = Color(0.22, 0.56, 0.96)
		mesh_inst.material_override = p_mat
		body.add_child(mesh_inst)

	player_cam_pivot = Node3D.new()
	player_cam_pivot.name = "PlayerCamPivot"
	player_cam_pivot.position = Vector3(0.0, 1.55, 0.0)
	body.add_child(player_cam_pivot)

	player_cam = Camera3D.new()
	player_cam.name = "PlayerCamera"
	player_cam.position = Vector3(0.0, 0.55, 3.8)
	player_cam.fov = 68.0
	player_cam.far = 6500.0
	player_cam_pivot.add_child(player_cam)

	add_child(body)
	return body


func _on_exit_car_requested() -> void:
	if car == null or not is_driving:
		return

	is_driving = false
	if car.has_method("stop_for_exit"):
		car.call("stop_for_exit")
	if car.has_method("set_vehicle_active"):
		car.call("set_vehicle_active", false)

	if player_on_foot == null:
		player_on_foot = _find_existing_player()
	if player_on_foot == null:
		player_on_foot = _create_fallback_player()

	var exit_pos: Vector3 = car.global_position + (-car.global_transform.basis.x * 2.4)
	exit_pos.y = car.global_position.y + 0.85
	player_on_foot.global_position = exit_pos
	player_on_foot.rotation = Vector3(0.0, car.rotation.y, 0.0)
	player_on_foot.visible = true
	player_on_foot.set_physics_process(true)

	var p_cam: Camera3D = player_on_foot.find_child("PlayerCamera", true, false) as Camera3D
	if p_cam == null:
		p_cam = player_on_foot.find_child("Camera3D", true, false) as Camera3D
	if p_cam != null:
		p_cam.make_current()

	if btn_exit_top != null:
		btn_exit_top.visible = false
	if btn_enter_car != null:
		btn_enter_car.visible = true


func _on_enter_car_requested() -> void:
	if car == null or is_driving:
		return

	is_driving = true
	if player_on_foot != null:
		player_on_foot.visible = false
		player_on_foot.set_physics_process(false)

	if car.has_method("set_vehicle_active"):
		car.call("set_vehicle_active", true)

	var c_cam: Camera3D = car.find_child("FollowCamera", true, false) as Camera3D
	if c_cam == null:
		c_cam = car.find_child("Camera3D", true, false) as Camera3D
	if c_cam != null:
		c_cam.make_current()

	if btn_exit_top != null:
		btn_exit_top.visible = true
	if btn_enter_car != null:
		btn_enter_car.visible = false


func _on_menu_requested() -> void:
	if ResourceLoader.exists(MAIN_MENU_PATH):
		get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _physics_process(delta: float) -> void:
	if rain_particles != null and car != null:
		var target: Node3D = car if is_driving or player_on_foot == null else player_on_foot
		rain_particles.global_position = target.global_position + Vector3(0.0, 14.0, 0.0)

	if is_driving or player_on_foot == null or not player_on_foot.visible:
		return

	var input_dir: Vector2 = Vector2.ZERO
	input_dir.x = Input.get_axis("ui_left", "ui_right")
	input_dir.y = Input.get_axis("ui_up", "ui_down")

	if input_dir.length() > 0.01:
		var dir: Vector3 = (player_on_foot.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
		player_on_foot.velocity.x = dir.x * walk_speed
		player_on_foot.velocity.z = dir.z * walk_speed
	else:
		player_on_foot.velocity.x = move_toward(player_on_foot.velocity.x, 0.0, walk_speed * 6.0 * delta)
		player_on_foot.velocity.z = move_toward(player_on_foot.velocity.z, 0.0, walk_speed * 6.0 * delta)

	if not player_on_foot.is_on_floor():
		player_on_foot.velocity.y -= 24.0 * delta
	else:
		player_on_foot.velocity.y = 0.0

	player_on_foot.move_and_slide()
