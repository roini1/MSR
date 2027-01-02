extends Node3D
## Madura Street Racing - Main Scene Controller (Godot 4.3)
## Fix: extends huruf kecil, glassmorphism KELUAR/MASUK MOBIL, auto-switch joystick & player_controller.gd.

const HUD_SCRIPT_PATH: String = "res://scripts/hud.gd"
const BUILDER_SCRIPT_PATH: String = "res://scripts/suramadu_builder.gd"
const CAR_SCRIPT_PATH: String = "res://scripts/car_controller.gd"
const PLAYER_SCRIPT_PATH: String = "res://scripts/player_character.gd"
const MAIN_MENU_PATH: String = "res://scenes/main_menu.tscn"
const NPC_SCRIPT_PATH: String = "res://scripts/npc_actor.gd"
const QUEST_SCRIPT_PATH: String = "res://scripts/quest_manager.gd"
const PEDESTRIAN_SCRIPT_PATH: String = "res://scripts/pedestrian_manager.gd"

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
var quest_manager: Node3D = null
var nearest_npc: Node3D = null
var _adaptive_clock: float = 0.0
var _adaptive_scale_floor: float = 0.4
var quest_dialog: AcceptDialog = null


func _ready() -> void:
	_find_or_create_world()
	_find_or_create_car()
	_find_or_create_hud()
	_setup_top_system_buttons()
	_setup_npc_quests()
	Engine.max_fps = GraphicsManager.load_saved_fps()
	_apply_game_quality_preset()
	_setup_ambient_pedestrians()
	call_deferred("_connect_hud_signals")
	_setup_rain_fx()
	_apply_rain_quality_budget()
	# Start ambient traffic only after the player car and world are ready.
	call_deferred("_start_traffic_after_scene_ready")


func _start_traffic_after_scene_ready() -> void:
	var traffic := get_node_or_null("/root/TrafficAI")
	if traffic == null:
		push_error("[MSR Traffic] Autoload TrafficAI tidak ditemukan.")
		return
	if traffic.has_method("start_traffic_for_player"):
		traffic.call("start_traffic_for_player", car)
	else:
		push_error("[MSR Traffic] start_traffic_for_player() tidak tersedia.")


func _load_quality_preset() -> String:
	return GraphicsManager.load_saved_preset()


func _apply_game_quality_preset() -> void:
	var preset := _load_quality_preset()
	var traffic_manager := get_node_or_null("/root/TrafficAI")
	if traffic_manager != null and traffic_manager.has_method("set_quality_preset"):
		traffic_manager.call("set_quality_preset", preset)

	var viewport := get_viewport()
	var target_env: Environment = null
	var environments := find_children("*", "WorldEnvironment", true, false)
	for item in environments:
		var world_env := item as WorldEnvironment
		if world_env != null and world_env.environment != null:
			target_env = world_env.environment
			break

	var target_light: DirectionalLight3D = null
	var lights := find_children("*", "DirectionalLight3D", true, false)
	for item in lights:
		var light := item as DirectionalLight3D
		if light != null:
			target_light = light
			break

	GraphicsManager.apply_quality_preset(viewport, target_env, target_light, preset)
	GraphicsManager.apply_time_mode(target_env, target_light, GraphicsManager.load_saved_time_mode())
	var far_distance := GraphicsManager.render_distance_for_preset(preset)
	for cam_item in find_children("*", "Camera3D", true, false):
		(cam_item as Camera3D).far = far_distance


func _apply_rain_quality_budget() -> void:
	if rain_particles == null:
		return
	match _load_quality_preset():
		"potato":
			rain_particles.amount = 100
		"low":
			rain_particles.amount = 180
		"high":
			rain_particles.amount = 520
		"extreme":
			rain_particles.amount = 700
		_:
			rain_particles.amount = 320


func _is_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


func _find_or_create_world() -> void:
	# SuramaduBuilder owns both complete environments. It detects GameState mode
	# and builds the full Madura sandbox or the Suramadu bridge.
	for child in get_children():
		if child is Node3D and child.get_script() != null:
			var s_path: String = str(child.get_script().resource_path)
			if s_path.ends_with("suramadu_builder.gd"):
				world_builder = child as Node3D
				break

	if world_builder == null:
		if not ResourceLoader.exists(BUILDER_SCRIPT_PATH):
			push_error("MSR WORLD: Builder tidak ditemukan: " + BUILDER_SCRIPT_PATH)
			return
		var builder_script: GDScript = load(BUILDER_SCRIPT_PATH) as GDScript
		if builder_script == null:
			push_error("MSR WORLD: Script builder gagal dimuat.")
			return
		world_builder = builder_script.new() as Node3D
		if world_builder == null:
			push_error("MSR WORLD: Instance builder bukan Node3D.")
			return
		world_builder.name = "SuramaduBuilder"
		add_child(world_builder)

	# A stale transform/visibility on a scene-authored builder must never hide
	# the complete map. Keep the world root at a predictable identity transform.
	world_builder.visible = true
	world_builder.position = Vector3.ZERO
	world_builder.rotation = Vector3.ZERO
	world_builder.scale = Vector3.ONE
	print("MSR WORLD: Builder aktif | mode=", GameState.selected_mode if get_node_or_null("/root/GameState") != null else "suramadu", " | path=", world_builder.get_path())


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
			car.position = Vector3(-4.0, 2.0, -19.0)
		else:
			car.position = Vector3(-3.2, 9.5, 210.0)
		call_deferred("_snap_car_to_road")


func _snap_car_to_road() -> void:
	if car == null:
		return
	var space_state := get_world_3d().direct_space_state
	var origin: Vector3 = car.global_position + Vector3(0.0, 20.0, 0.0)
	var target: Vector3 = car.global_position + Vector3(0.0, -40.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	if car is CollisionObject3D:
		query.exclude = [(car as CollisionObject3D).get_rid()]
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


func _make_glass_style(pressed: bool = false, accent: Color = Color(0.45, 0.85, 1.0, 0.65), radius: int = 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if pressed:
		sb.bg_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.62)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.98)
	else:
		sb.bg_color = Color(0.05, 0.08, 0.14, 0.54)
		sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


func _apply_glass_to_button(btn: Button, accent: Color = Color(0.45, 0.85, 1.0, 0.65), radius: int = 16) -> void:
	btn.add_theme_stylebox_override("normal", _make_glass_style(false, accent, radius))
	btn.add_theme_stylebox_override("hover", _make_glass_style(false, accent.lightened(0.18), radius))
	btn.add_theme_stylebox_override("pressed", _make_glass_style(true, accent, radius))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	btn.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.65))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", 15)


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
	btn_exit_top.offset_left = -168.0
	btn_exit_top.offset_right = -24.0
	btn_exit_top.offset_top = 24.0
	btn_exit_top.offset_bottom = 74.0
	btn_exit_top.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_exit_top.focus_mode = Control.FOCUS_NONE
	_apply_glass_to_button(btn_exit_top, Color(0.45, 0.85, 1.0, 0.68), 16)
	btn_exit_top.button_down.connect(_on_exit_car_requested)
	sys_ui_layer.add_child(btn_exit_top)

	btn_enter_car = Button.new()
	btn_enter_car.text = "MASUK MOBIL"
	btn_enter_car.anchor_left = 1.0
	btn_enter_car.anchor_right = 1.0
	btn_enter_car.anchor_top = 0.0
	btn_enter_car.anchor_bottom = 0.0
	btn_enter_car.offset_left = -204.0
	btn_enter_car.offset_right = -24.0
	btn_enter_car.offset_top = 24.0
	btn_enter_car.offset_bottom = 74.0
	btn_enter_car.mouse_filter = Control.MOUSE_FILTER_STOP
	btn_enter_car.focus_mode = Control.FOCUS_NONE
	btn_enter_car.visible = false
	_apply_glass_to_button(btn_enter_car, Color(0.28, 0.94, 0.58, 0.72), 16)
	btn_enter_car.button_down.connect(_on_enter_car_requested)
	sys_ui_layer.add_child(btn_enter_car)


func _connect_hud_signals() -> void:
	if hud == null:
		return

	if hud.has_signal("exit_requested") and not hud.is_connected("exit_requested", _on_exit_car_requested):
		hud.connect("exit_requested", _on_exit_car_requested)
	if hud.has_signal("exit_enter_pressed") and not hud.is_connected("exit_enter_pressed", _on_toggle_exit_enter):
		hud.connect("exit_enter_pressed", _on_toggle_exit_enter)
	if hud.has_signal("menu_requested") and not hud.is_connected("menu_requested", _on_menu_requested):
		hud.connect("menu_requested", _on_menu_requested)
	if hud.has_signal("menu_pressed") and not hud.is_connected("menu_pressed", _on_menu_requested):
		hud.connect("menu_pressed", _on_menu_requested)
	if hud.has_signal("interact_pressed") and not hud.is_connected("interact_pressed", _on_interact_pressed):
		hud.connect("interact_pressed", _on_interact_pressed)

	# Sembunyikan tombol KELUAR bawaan HUD supaya tidak tumpuk dengan tombol Layer 50
	for node in hud.find_children("*", "Button", true, false):
		var btn: Button = node as Button
		if btn == null:
			continue
		var label_txt: String = btn.text.to_upper().strip_edges()
		var n_low: String = btn.name.to_lower()
		if label_txt == "KELUAR" or label_txt == "MASUK MOBIL" or "exit" in n_low or "keluar" in n_low:
			btn.visible = false
		elif "MENU" in label_txt or "menu" in n_low:
			btn.mouse_filter = Control.MOUSE_FILTER_STOP
			btn.z_index = 100
			if not btn.button_down.is_connected(_on_menu_requested):
				btn.button_down.connect(_on_menu_requested)


func _connect_player_hud_signals() -> void:
	if hud == null or player_on_foot == null:
		return
	if hud.has_signal("player_move_changed") and player_on_foot.has_method("set_move_input"):
		var cb := Callable(player_on_foot, "set_move_input")
		if not hud.is_connected("player_move_changed", cb):
			hud.connect("player_move_changed", cb)
	if hud.has_signal("player_sprint_changed") and player_on_foot.has_method("set_sprint"):
		var cb := Callable(player_on_foot, "set_sprint")
		if not hud.is_connected("player_sprint_changed", cb):
			hud.connect("player_sprint_changed", cb)
	if hud.has_signal("player_jump_pressed") and player_on_foot.has_method("jump"):
		var cb := Callable(player_on_foot, "jump")
		if not hud.is_connected("player_jump_pressed", cb):
			hud.connect("player_jump_pressed", cb)


func _on_toggle_exit_enter() -> void:
	if is_driving:
		_on_exit_car_requested()
	else:
		_on_enter_car_requested()


func _setup_rain_fx() -> void:
	rain_particles = GPUParticles3D.new()
	rain_particles.name = "NightRain"
	rain_particles.amount = 520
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
	# Rain is weather, not a permanent night effect: only in Hujan mode.
	rain_particles.emitting = GraphicsManager.load_saved_time_mode() == "hujan"
	rain_particles.visible = rain_particles.emitting


func _find_existing_player() -> CharacterBody3D:
	var found: Node = get_tree().get_first_node_in_group("player_character")
	if found is CharacterBody3D:
		return found as CharacterBody3D
	var by_name: Node = find_child("Player", true, false)
	if by_name is CharacterBody3D:
		return by_name as CharacterBody3D
	return null


func _attach_player_controller(body: CharacterBody3D) -> void:
	if body.get_script() == null and ResourceLoader.exists(PLAYER_SCRIPT_PATH):
		var script: GDScript = load(PLAYER_SCRIPT_PATH) as GDScript
		if script != null:
			body.set_script(script)


func _create_fallback_player() -> CharacterBody3D:
	# Use the same player_character.gd controller as scenes/main.tscn.
	# The script owns its visual model and camera; do not build a second copy here.
	var body := CharacterBody3D.new()
	body.name = "Player"
	body.add_to_group("player_character")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.75
	col.shape = cap
	col.position = Vector3(0.0, 0.88, 0.0)
	body.add_child(col)

	_attach_player_controller(body)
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
	else:
		_attach_player_controller(player_on_foot)

	_connect_player_hud_signals()

	# Put the driver on the actual roadside, not in the traffic lane.
	# Sandbox roads are 18 m wide; the Suramadu deck is 30 m wide.
	var road_side: Vector3 = -car.global_transform.basis.x
	var side_offset: float = 10.4 if _is_sandbox_mode() else 10.8
	var exit_pos: Vector3 = car.global_position + road_side * side_offset
	var exit_query := PhysicsRayQueryParameters3D.create(
		exit_pos + Vector3.UP * 14.0,
		exit_pos + Vector3.DOWN * 60.0
	)
	exit_query.exclude = []
	if car is CollisionObject3D:
		exit_query.exclude.append((car as CollisionObject3D).get_rid())
	if player_on_foot is CollisionObject3D:
		exit_query.exclude.append((player_on_foot as CollisionObject3D).get_rid())
	exit_query.collide_with_areas = false
	var exit_hit := get_world_3d().direct_space_state.intersect_ray(exit_query)
	if not exit_hit.is_empty():
		exit_pos.y = float(exit_hit.position.y) + 0.04
	else:
		exit_pos.y = car.global_position.y
	player_on_foot.global_position = exit_pos
	if player_on_foot.has_method("set_active_car"):
		player_on_foot.call("set_active_car", car)
	elif "active_car" in player_on_foot:
		player_on_foot.set("active_car", car)
	if player_on_foot.has_method("set_heading_yaw"):
		player_on_foot.call("set_heading_yaw", car.global_rotation.y)
	else:
		player_on_foot.rotation = Vector3.ZERO
	if player_on_foot.has_method("set_active"):
		player_on_foot.call("set_active", true)
	else:
		player_on_foot.visible = true
		player_on_foot.set_physics_process(true)
	if player_on_foot.has_method("play_transition_animation"):
		player_on_foot.call("play_transition_animation", "exit")

	var p_cam: Camera3D = player_on_foot.find_child("PlayerCamera", true, false) as Camera3D
	if p_cam == null:
		p_cam = player_on_foot.find_child("Camera3D", true, false) as Camera3D
	if p_cam != null:
		p_cam.make_current()

	if hud != null and hud.has_method("set_on_foot_mode"):
		hud.call("set_on_foot_mode", true)

	if btn_exit_top != null:
		btn_exit_top.visible = false
	if btn_enter_car != null:
		btn_enter_car.visible = true


func _on_enter_car_requested() -> void:
	if car == null or is_driving:
		return
	if player_on_foot != null and "near_car" in player_on_foot and not bool(player_on_foot.get("near_car")):
		return

	# Play the enter animation while the character is still visible, then hand
	# control and camera back to the car. The guard prevents duplicate taps.
	is_driving = true
	if player_on_foot != null and player_on_foot.has_method("play_transition_animation"):
		var transition_duration := 0.34
		if player_on_foot.has_method("get_transition_duration"):
			transition_duration = float(player_on_foot.call("get_transition_duration", "enter"))
		player_on_foot.call("play_transition_animation", "enter")
		await get_tree().create_timer(transition_duration).timeout
	if player_on_foot != null:
		if player_on_foot.has_method("set_active"):
			player_on_foot.call("set_active", false)
		else:
			player_on_foot.visible = false
			player_on_foot.set_physics_process(false)

	if car.has_method("set_vehicle_active"):
		car.call("set_vehicle_active", true)

	var c_cam: Camera3D = car.find_child("FollowCamera", true, false) as Camera3D
	if c_cam == null:
		c_cam = car.find_child("Camera3D", true, false) as Camera3D
	if c_cam != null:
		c_cam.make_current()

	if hud != null and hud.has_method("set_on_foot_mode"):
		hud.call("set_on_foot_mode", false)

	if btn_exit_top != null:
		btn_exit_top.visible = true
	if btn_enter_car != null:
		btn_enter_car.visible = false


func _setup_npc_quests() -> void:
	if ResourceLoader.exists(QUEST_SCRIPT_PATH):
		var quest_script: GDScript = load(QUEST_SCRIPT_PATH) as GDScript
		if quest_script != null:
			quest_manager = quest_script.new() as Node3D
			quest_manager.name = "QuestManager"
			add_child(quest_manager)
			if quest_manager.has_signal("quest_completed"):
				quest_manager.quest_completed.connect(_on_quest_completed)

	if not ResourceLoader.exists(NPC_SCRIPT_PATH):
		return
	var npc_script: GDScript = load(NPC_SCRIPT_PATH) as GDScript
	if npc_script == null:
		return
	var npc: Node3D = npc_script.new() as Node3D
	if npc == null:
		return
	npc.name = "QuestNPC_BangAsep"
	# Configure exported properties BEFORE adding the NPC to the scene tree.
	# Node._ready() builds its name label and appearance immediately on add_child;
	# setting these afterwards left the visible label stuck on the default name.
	npc.set("npc_name", "Bang Asep")
	npc.set("quest_id", "sq_antar_sate")
	npc.set("quest_type", "side")
	npc.set("quest_title", "Antar pesanan ke Drift Plaza")
	npc.set("quest_desc", "Antarkan paket suku cadang ke titik tujuan.")
	npc.set("reward_rp", 50000)
	npc.set("dialogue_text", "Bro, bisa bantu antar paket sparepart ke Drift Plaza? Hadiahnya Rp50.000.")
	# Place the quest giver beside the starting road, then add it so _ready()
	# creates the correct Bang Asep visuals and labels on its first frame.
	var base_pos: Vector3 = car.global_position if car != null else Vector3.ZERO
	var road_forward: Vector3 = -car.global_transform.basis.z if car != null else Vector3(0.0,0.0,-1.0)
	var road_side: Vector3 = -car.global_transform.basis.x if car != null else Vector3(-1.0,0.0,0.0)
	# Put the quest giver beside the driver's exit point so the interaction radius is reachable.
	var npc_side_offset: float = 10.4 if _is_sandbox_mode() else 10.8
	npc.position = base_pos + road_side * npc_side_offset + road_forward * 3.0 + Vector3.UP * 0.5
	var target_pos: Vector3 = base_pos + road_forward * 220.0
	npc.set("target_pos", target_pos)
	add_child(npc)
	# The world collision was built this same frame and is not in the physics
	# space yet, so a ground ray here always misses and left the NPC floating
	# at the car's spawn height. Snap on the next physics frame instead.
	call_deferred("_snap_npc_to_ground", npc)


func _snap_npc_to_ground(npc: Node3D) -> void:
	if npc == null or not is_instance_valid(npc) or not npc.is_inside_tree():
		return
	await get_tree().physics_frame
	if not is_instance_valid(npc) or not npc.is_inside_tree():
		return
	# Suramadu deck can be far above sea level; cast from well above the bridge
	# all the way below it so the NPC always stands on the actual road/terrain.
	var origin := Vector3(npc.global_position.x, 420.0, npc.global_position.z)
	var destination := Vector3(npc.global_position.x, -180.0, npc.global_position.z)
	var query := PhysicsRayQueryParameters3D.create(origin, destination)
	# Exclude the quest-giver's own capsule; otherwise the vertical ray can
	# hit the NPC before the road and incorrectly lift him into the air.
	var npc_body := npc.find_child("NPCBodyCollision",true,false) as CollisionObject3D
	query.exclude = [npc_body.get_rid()] if npc_body != null else []
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		npc.global_position = Vector3(hit.position.x, hit.position.y + 0.03, hit.position.z)
	else:
		push_warning("MSR: NPC spawn ground not found; keeping fallback position.")


func _setup_ambient_pedestrians() -> void:
	if not ResourceLoader.exists(PEDESTRIAN_SCRIPT_PATH):
		return
	var pedestrian_script := load(PEDESTRIAN_SCRIPT_PATH) as GDScript
	if pedestrian_script == null:
		return
	var manager := pedestrian_script.new() as Node3D
	if manager == null:
		return
	manager.name = "AmbientPedestrianManager"
	add_child(manager)


func _process(_delta: float) -> void:
	# Adaptive resolution: if FPS stays well below target on a weak GPU,
	# step the 3D scale down (never below the floor); recover slowly.
	_adaptive_clock += _delta
	if _adaptive_clock >= 2.5:
		_adaptive_clock = 0.0
		var fps := Engine.get_frames_per_second()
		var viewport := get_viewport()
		if viewport != null and fps > 0:
			if fps < 24 and viewport.scaling_3d_scale > _adaptive_scale_floor:
				viewport.scaling_3d_scale = maxf(_adaptive_scale_floor, viewport.scaling_3d_scale - 0.1)
			elif fps >= 55 and viewport.scaling_3d_scale < 0.9:
				viewport.scaling_3d_scale = minf(0.9, viewport.scaling_3d_scale + 0.05)
	if not is_driving and btn_enter_car != null:
		var can_reenter := player_on_foot != null and is_instance_valid(player_on_foot)
		if can_reenter and "near_car" in player_on_foot:
			can_reenter = bool(player_on_foot.get("near_car"))
		btn_enter_car.visible = can_reenter
	if quest_manager != null:
		var quest_position: Vector3 = player_on_foot.global_position if not is_driving and player_on_foot != null else (car.global_position if car != null else Vector3.ZERO)
		quest_manager.call("check_player_or_car_pos", quest_position)
	nearest_npc = null
	if not is_driving and player_on_foot != null and is_instance_valid(player_on_foot):
		var best_distance: float = 4.0
		for candidate in get_tree().get_nodes_in_group("npcs"):
			if not candidate is Node3D:
				continue
			if "quest_done" in candidate and bool(candidate.get("quest_done")):
				continue
			var distance: float = player_on_foot.global_position.distance_to((candidate as Node3D).global_position)
			if distance < best_distance:
				best_distance = distance
				nearest_npc = candidate as Node3D
	if hud != null and hud.has_method("set_interact_available"):
		hud.call("set_interact_available", nearest_npc != null)


func _show_quest_message(message: String) -> void:
	if quest_dialog == null or not is_instance_valid(quest_dialog):
		quest_dialog = AcceptDialog.new()
		quest_dialog.name = "QuestMessageDialog"
		quest_dialog.title = "MADURA STREET RACING"
		quest_dialog.ok_button_text = "LANJUT"
		add_child(quest_dialog)
	quest_dialog.dialog_text = message
	quest_dialog.popup_centered(Vector2i(520, 260))


func _on_quest_completed(completed_id: String) -> void:
	for candidate in get_tree().get_nodes_in_group("npcs"):
		if str(candidate.get("quest_id")) == completed_id and candidate.has_method("mark_completed"):
			candidate.call("mark_completed")
	var balance := 0
	if has_node("/root/GameState"):
		balance = int(GameState.cash_rp)
	_show_quest_message("MISI SELESAI!\nHadiah berhasil ditambahkan.\nSaldo RP: Rp%d" % balance)


func _on_interact_pressed() -> void:
	if nearest_npc == null or not is_instance_valid(nearest_npc):
		return
	if "quest_done" in nearest_npc and bool(nearest_npc.get("quest_done")):
		return
	if quest_manager == null or not nearest_npc.has_method("get_quest_info"):
		return
	var info: Dictionary = nearest_npc.call("get_quest_info")
	if not bool(nearest_npc.get("quest_accepted")):
		quest_manager.call("accept_quest", info)
		nearest_npc.call("mark_accepted")
		_show_quest_message(
			str(info.get("npc", "NPC")) + "\n" +
			str(info.get("dialogue", "Misi baru tersedia.")) + "\n\n" +
			"MISI DITERIMA: " + str(info.get("title", "Quest")) + "\n" +
			str(info.get("desc", "")) + "\nHadiah: Rp" + str(info.get("reward", 0))
		)
		print("MSR Quest accepted: ", info.get("title", "Quest"))
	else:
		_show_quest_message("Misi sedang berlangsung. Ikuti penanda hijau untuk menyelesaikannya.")


func _on_menu_requested() -> void:
	if not ResourceLoader.exists(MAIN_MENU_PATH):
		push_error("Main menu tidak ditemukan: " + MAIN_MENU_PATH)
		return
	if ResourceLoader.exists("res://scenes/loading_screen.tscn"):
		var loading_script := load("res://scripts/loading_screen.gd") as GDScript
		if loading_script != null:
			loading_script.target_scene_path = MAIN_MENU_PATH
			loading_script.target_label = "KEMBALI KE MENU UTAMA..."
		get_tree().change_scene_to_file("res://scenes/loading_screen.tscn")
	else:
		get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _physics_process(_delta: float) -> void:
	if rain_particles != null and car != null:
		var target: Node3D = car if is_driving or player_on_foot == null else player_on_foot
		rain_particles.global_position = target.global_position + Vector3(0.0, 14.0, 0.0)
