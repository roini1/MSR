extends CharacterBody3D
## Madura Street Racing - Player Character (Support GLB Realistis + Fallback Proporsional)

const PLAYER_GLB_PATHS: Array[String] = [
	"res://assets/characters/player.glb",
	"res://assets/characters/racer.glb"
]

@export var walk_speed: float = 1.65
@export var run_speed: float = 4.5
@export var gravity: float = 20.0
@export var jump_velocity: float = 5.3

var move_input: Vector2 = Vector2.ZERO
var is_active: bool = false
var is_running: bool = false
var near_car: bool = true
var nearby_npc: Node = null
var active_car: Node3D = null

var visual_root: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var using_glb: bool = false
var walk_cycle: float = 0.0
var imported_anim_player: AnimationPlayer = null
var imported_anim_name: String = ""
var imported_idle_name: String = ""
var imported_walk_name: String = ""
var imported_run_name: String = ""
var imported_jump_name: String = ""
var imported_enter_name: String = ""
var imported_exit_name: String = ""
var current_anim_state: String = ""
var animation_blend: float = 0.0
var visual_transition_tween: Tween = null
var visual_home_position: Vector3 = Vector3.ZERO
var transition_lock_time: float = 0.0
var jump_buffer_time: float = 0.0
var coyote_time: float = 0.0

var cam_pivot: Node3D
var camera: Camera3D

var cam_yaw: float = 0.0
var cam_pitch: float = -14.0
var cam_distance: float = 4.4
var drag_touch_idx: int = -1


func _ready() -> void:
	name = "PlayerCharacter"
	if not is_in_group("player_character"):
		add_to_group("player_character")
	visible = false
	set_physics_process(false)
	if not has_node("CollisionShape3D"):
		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.75
		col.shape = cap
		col.position = Vector3(0.0, 0.88, 0.0)
		add_child(col)
	_build_character_visual()
	_ensure_camera()


func _ensure_camera() -> void:
	if cam_pivot == null or not is_instance_valid(cam_pivot):
		cam_pivot = Node3D.new()
		cam_pivot.name = "PlayerCamPivot"
		cam_pivot.position = Vector3(0.0, 1.50, 0.0)
		add_child(cam_pivot)
	if camera == null or not is_instance_valid(camera):
		camera = Camera3D.new()
		camera.name = "PlayerCamera"
		camera.position = Vector3(0.0, 0.38, cam_distance)
		camera.fov = 66.0
		camera.far = 5500.0
		camera.current = false
		cam_pivot.add_child(camera)


func _make_mat(color: Color, rough: float = 0.55, metal: float = 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m


func _add_capsule(radius: float, height: float, pos: Vector3, mat: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	cap.radial_segments = 16
	cap.rings = 8
	mi.mesh = cap
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_character_visual() -> void:
	if visual_root != null and is_instance_valid(visual_root):
		return
	visual_root = Node3D.new()
	visual_root.name = "RacerVisual"
	add_child(visual_root)

	# 1. Coba muat karakter .glb realistis terlebih dahulu
	for path in PLAYER_GLB_PATHS:
		if ResourceLoader.exists(path):
			var packed := load(path) as PackedScene
			if packed != null:
				var glb := packed.instantiate() as Node3D
				if glb != null:
					visual_root.add_child(glb)
					using_glb = true
					# The authored player GLB includes a Mixamo animation clip.
					# Previously it was never played, leaving the real model frozen.
					imported_anim_player = glb.find_child("AnimationPlayer",true,false) as AnimationPlayer
					if imported_anim_player == null:
						var animation_nodes := glb.find_children("*","AnimationPlayer",true,false)
						if not animation_nodes.is_empty():
							imported_anim_player = animation_nodes[0] as AnimationPlayer
					if imported_anim_player != null:
						_cache_imported_animations()
					# Never leave an unsupported rig frozen in its bind/T-pose.
					# Use the animated procedural racer if the GLB has no locomotion clips.
					if imported_idle_name != "" and imported_walk_name != "":
						return
					glb.queue_free()
					using_glb = false
					imported_anim_player = null
					imported_anim_name = ""
					imported_idle_name = ""
					imported_walk_name = ""
					imported_run_name = ""
					imported_jump_name = ""
					imported_enter_name = ""
					imported_exit_name = ""
					break

	# 2. Fallback humanoid proporsional (kapsul halus, bukan kotak kaku)
	var jacket_mat := _make_mat(Color(0.11, 0.12, 0.15), 0.65, 0.08)
	var accent_mat := _make_mat(Color(0.88, 0.14, 0.14), 0.45, 0.15)
	var pants_mat := _make_mat(Color(0.08, 0.09, 0.12), 0.78, 0.04)
	var skin_mat := _make_mat(Color(0.76, 0.56, 0.42), 0.68, 0.0)
	var shoe_mat := _make_mat(Color(0.92, 0.92, 0.94), 0.55, 0.08)
	var hair_mat := _make_mat(Color(0.08, 0.07, 0.07), 0.85, 0.0)

	# Torso / Jaket
	_add_capsule(0.21, 0.62, Vector3(0.0, 1.12, 0.0), jacket_mat, visual_root)
	# Garis aksen merah di jaket balap
	var stripe := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.06, 0.46, 0.02)
	stripe.mesh = sbox
	stripe.material_override = accent_mat
	stripe.position = Vector3(0.0, 1.13, -0.20)
	visual_root.add_child(stripe)

	# Leher & Kepala
	_add_capsule(0.07, 0.18, Vector3(0.0, 1.46, 0.0), skin_mat, visual_root)
	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.145
	sph.height = 0.31
	head.mesh = sph
	head.material_override = skin_mat
	head.position = Vector3(0.0, 1.62, 0.0)
	visual_root.add_child(head)

	# Rambut / Topi
	var hair := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.15
	hs.height = 0.20
	hair.mesh = hs
	hair.material_override = hair_mat
	hair.position = Vector3(0.0, 1.69, 0.01)
	visual_root.add_child(hair)

	# Lengan (dengan pivot di bahu untuk animasi jalan)
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.27, 1.32, 0.0)
	visual_root.add_child(left_arm)
	_add_capsule(0.068, 0.56, Vector3(0.0, -0.24, 0.0), jacket_mat, left_arm)
	_add_capsule(0.055, 0.12, Vector3(0.0, -0.52, 0.0), skin_mat, left_arm)

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.27, 1.32, 0.0)
	visual_root.add_child(right_arm)
	_add_capsule(0.068, 0.56, Vector3(0.0, -0.24, 0.0), jacket_mat, right_arm)
	_add_capsule(0.055, 0.12, Vector3(0.0, -0.52, 0.0), skin_mat, right_arm)

	# Kaki (dengan pivot di pinggul untuk animasi jalan)
	left_leg = Node3D.new()
	left_leg.position = Vector3(-0.12, 0.84, 0.0)
	visual_root.add_child(left_leg)
	_add_capsule(0.085, 0.72, Vector3(0.0, -0.36, 0.0), pants_mat, left_leg)
	var l_shoe := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(0.14, 0.10, 0.24)
	l_shoe.mesh = sb
	l_shoe.material_override = shoe_mat
	l_shoe.position = Vector3(0.0, -0.76, -0.04)
	left_leg.add_child(l_shoe)

	right_leg = Node3D.new()
	right_leg.position = Vector3(0.12, 0.84, 0.0)
	visual_root.add_child(right_leg)
	_add_capsule(0.085, 0.72, Vector3(0.0, -0.36, 0.0), pants_mat, right_leg)
	var r_shoe := MeshInstance3D.new()
	r_shoe.mesh = sb
	r_shoe.material_override = shoe_mat
	r_shoe.position = Vector3(0.0, -0.76, -0.04)
	right_leg.add_child(r_shoe)



func _cache_imported_animations() -> void:
	if imported_anim_player == null:
		return
	for animation_name in imported_anim_player.get_animation_list():
		var clip := str(animation_name)
		var low := clip.to_lower()
		if low == "reset":
			continue
		if imported_anim_name == "":
			imported_anim_name = clip
		if imported_idle_name == "" and (low.contains("idle") or low.contains("stand")):
			imported_idle_name = clip
		elif imported_walk_name == "" and (low.contains("walk") or low.contains("jog")):
			imported_walk_name = clip
		elif imported_run_name == "" and (low.contains("run") or low.contains("sprint")):
			imported_run_name = clip
		elif imported_jump_name == "" and (low.contains("jump") or low.contains("fall")):
			imported_jump_name = clip
		elif imported_enter_name == "" and (low.contains("enter") or low.contains("getin") or low.contains("get_in")):
			imported_enter_name = clip
		elif imported_exit_name == "" and (low.contains("exit") or low.contains("getout") or low.contains("get_out")):
			imported_exit_name = clip

func set_active(active: bool) -> void:
	is_active = active
	visible = active
	set_physics_process(active)
	if not active:
		velocity = Vector3.ZERO
		move_input = Vector2.ZERO
		drag_touch_idx = -1
		is_running = false
		jump_buffer_time = 0.0
		coyote_time = 0.0
		current_anim_state = ""
		if imported_anim_player != null and is_instance_valid(imported_anim_player):
			imported_anim_player.stop()
	else:
		if camera != null and is_instance_valid(camera):
			camera.make_current()
		_update_imported_animation(0.0)


func play_transition_animation(kind: String) -> void:
	if visual_root == null or not is_instance_valid(visual_root):
		return
	if visual_transition_tween != null and visual_transition_tween.is_running():
		visual_transition_tween.kill()
	visual_home_position = visual_root.position
	move_input = Vector2.ZERO
	is_running = false
	velocity.x = 0.0
	velocity.z = 0.0
	transition_lock_time = get_transition_duration(kind)
	var clip := imported_exit_name if kind == "exit" else imported_enter_name
	if imported_anim_player != null and clip != "":
		imported_anim_player.play(clip, 0.16)
		current_anim_state = kind
		return
	# Lightweight fallback transition for rigs without dedicated enter/exit clips.
	# It is intentionally short and never moves the physics capsule.
	visual_transition_tween = create_tween()
	visual_transition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if kind == "exit":
		visual_transition_tween.tween_property(visual_root, "position:y", visual_home_position.y - 0.10, 0.12)
		visual_transition_tween.parallel().tween_property(visual_root, "rotation:x", deg_to_rad(-7.0), 0.12)
		visual_transition_tween.tween_property(visual_root, "position:y", visual_home_position.y, 0.20)
		visual_transition_tween.parallel().tween_property(visual_root, "rotation:x", 0.0, 0.20)
	else:
		visual_transition_tween.tween_property(visual_root, "position:y", visual_home_position.y - 0.08, 0.12)
		visual_transition_tween.parallel().tween_property(visual_root, "rotation:x", deg_to_rad(5.0), 0.12)
		visual_transition_tween.tween_property(visual_root, "position:y", visual_home_position.y, 0.18)
		visual_transition_tween.parallel().tween_property(visual_root, "rotation:x", 0.0, 0.18)


func get_transition_duration(kind: String) -> float:
	var clip := imported_exit_name if kind == "exit" else imported_enter_name
	if imported_anim_player != null and clip != "":
		var animation := imported_anim_player.get_animation(clip)
		if animation != null:
			return clampf(animation.length, 0.30, 1.35)
	return 0.34


func set_heading_yaw(yaw_radians: float) -> void:
	# Keep the CharacterBody world-aligned; camera and visual heading share one yaw.
	rotation.y = 0.0
	cam_yaw = rad_to_deg(yaw_radians)
	if cam_pivot != null:
		cam_pivot.rotation_degrees = Vector3(cam_pitch,cam_yaw,0.0)
	if visual_root != null:
		visual_root.rotation.y = yaw_radians


func set_move_input(direction: Vector2) -> void:
	move_input = direction.limit_length(1.0)


func set_sprint(pressed: bool) -> void:
	is_running = pressed


func jump() -> void:
	if is_active:
		# Buffer a brief tap so a jump just before landing still triggers.
		jump_buffer_time = 0.14


func exit_car(car_node: Node3D) -> void:
	_ensure_camera()
	_build_character_visual()
	active_car = car_node
	is_active = true
	visible = true
	near_car = true
	set_physics_process(true)

	if car_node.has_method("stop_for_exit"):
		car_node.call("stop_for_exit")
	if car_node.has_method("set_vehicle_active"):
		car_node.call("set_vehicle_active", false)

	var side_offset: Vector3 = car_node.global_transform.basis.x * -2.2
	global_position = Vector3(
		car_node.global_position.x + side_offset.x,
		maxf(car_node.global_position.y, 0.15),
		car_node.global_position.z + side_offset.z
	)
	cam_yaw = rad_to_deg(car_node.rotation.y)
	cam_pitch = -14.0
	velocity = Vector3.ZERO
	move_input = Vector2.ZERO
	camera.current = true
	camera.make_current()


func enter_car() -> void:
	is_active = false
	visible = false
	move_input = Vector2.ZERO
	velocity = Vector3.ZERO
	if active_car != null and is_instance_valid(active_car) and active_car.has_method("set_vehicle_active"):
		active_car.call("set_vehicle_active", true)
	if camera != null and is_instance_valid(camera):
		camera.current = false


func _input(event: InputEvent) -> void:
	if not is_active:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and drag_touch_idx == -1:
			var vp_size := get_viewport().get_visible_rect().size
			# Camera orbit is reserved for the open upper-middle screen.
			# Bottom-right sprint/jump/interact buttons must not rotate the camera.
			var in_camera_area: bool = (
				t.position.x > vp_size.x * 0.38
				and t.position.x < vp_size.x * 0.88
				and t.position.y < vp_size.y * 0.56
			)
			if in_camera_area:
				drag_touch_idx = t.index
		elif not t.pressed and t.index == drag_touch_idx:
			drag_touch_idx = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == drag_touch_idx:
			cam_yaw -= d.relative.x * 0.32
			cam_pitch = clampf(cam_pitch - d.relative.y * 0.22, -42.0, 12.0)


func _update_imported_animation(move_strength: float) -> void:
	if imported_anim_player == null or not is_instance_valid(imported_anim_player):
		return
	var next_state := "idle"
	var clip := imported_idle_name
	if not is_on_floor():
		if imported_jump_name != "":
			next_state = "jump"
			clip = imported_jump_name
	elif move_strength > 0.12:
		if is_running and imported_run_name != "":
			next_state = "run"
			clip = imported_run_name
		elif imported_walk_name != "":
			next_state = "walk"
			clip = imported_walk_name
	if clip == "":
		clip = imported_anim_name
	if clip == "":
		return
	if current_anim_state != next_state or imported_anim_player.current_animation != clip:
		imported_anim_player.play(clip, 0.18)
		current_anim_state = next_state
	imported_anim_player.speed_scale = 1.22 if is_running and (next_state == "run" or next_state == "walk") else 1.0


func _physics_process(delta: float) -> void:
	if not is_active:
		return
	if is_on_floor():
		coyote_time = 0.12
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		coyote_time = maxf(0.0, coyote_time - delta)
		velocity.y -= gravity * delta

	if jump_buffer_time > 0.0:
		jump_buffer_time = maxf(0.0, jump_buffer_time - delta)
		if coyote_time > 0.0:
			velocity.y = jump_velocity
			jump_buffer_time = 0.0
			coyote_time = 0.0

	var input_vec: Vector2 = move_input
	if input_vec.length() < 0.05:
		input_vec = Vector2(
			Input.get_axis("ui_left", "ui_right") + (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0),
			Input.get_axis("ui_up", "ui_down") + (1.0 if Input.is_key_pressed(KEY_S) else 0.0) - (1.0 if Input.is_key_pressed(KEY_W) else 0.0)
		).limit_length(1.0)

	cam_pivot.rotation_degrees = Vector3(cam_pitch, cam_yaw, 0.0)
	var yaw_basis := Basis(Vector3.UP, deg_to_rad(cam_yaw))
	# Convert joystick X/Y to camera-relative ground movement. The joystick's
	# negative Y is forward, matching Godot's -Z forward convention.
	var dir: Vector3 = yaw_basis * Vector3(input_vec.x, 0.0, input_vec.y)
	dir.y = 0.0
	var move_strength: float = clampf(dir.length(), 0.0, 1.0)
	if move_strength > 0.08:
		dir = dir.normalized()
	else:
		dir = Vector3.ZERO
		move_strength = 0.0

	if transition_lock_time > 0.0:
		transition_lock_time = maxf(0.0, transition_lock_time - delta)
		if transition_lock_time <= 0.0:
			current_anim_state = ""
	else:
		_update_imported_animation(move_strength)
	var spd: float = run_speed if is_running else walk_speed
	var target_x: float = dir.x * spd
	var target_z: float = dir.z * spd
	var move_acceleration := 10.0 if not is_running else 16.0
	velocity.x = move_toward(velocity.x, target_x, move_acceleration * delta)
	velocity.z = move_toward(velocity.z, target_z, move_acceleration * delta)
	move_and_slide()

	# Cegah karakter jatuh ke ruang gelap di luar map
	if global_position.y < -1.0:
		if active_car != null and is_instance_valid(active_car):
			global_position = active_car.global_position + Vector3(-2.0, 0.4, 0.0)
		else:
			global_position.y = 0.2
		velocity.y = 0.0

	# Rotate only the visual, and only when there is a stable movement direction.
	if move_strength > 0.08 and visual_root != null:
		# Godot's character forward axis is local -Z. Convert the world-space
		# travel direction into the matching visual yaw without reversing it.
		var target_yaw: float = atan2(-dir.x, -dir.z)
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, target_yaw, clampf(delta * 9.0, 0.0, 1.0))

	if not using_glb and left_arm != null and right_arm != null and left_leg != null and right_leg != null:
		var airborne := not is_on_floor()
		var target_blend := move_strength if not airborne else 0.0
		animation_blend = lerpf(animation_blend, target_blend, 1.0 - exp(-delta * 9.0))
		if animation_blend > 0.025:
			var gait_speed := 6.2 if not is_running else 9.5
			walk_cycle += delta * gait_speed * maxf(animation_blend, 0.2)
			var swing: float = sin(walk_cycle) * (0.48 if not is_running else 0.68) * animation_blend
			left_leg.rotation.x = swing
			right_leg.rotation.x = -swing
			left_arm.rotation.x = -swing * 0.82
			right_arm.rotation.x = swing * 0.82
		else:
			left_leg.rotation.x = move_toward(left_leg.rotation.x, 0.0, delta * 7.0)
			right_leg.rotation.x = move_toward(right_leg.rotation.x, 0.0, delta * 7.0)
			left_arm.rotation.x = move_toward(left_arm.rotation.x, 0.0, delta * 7.0)
			right_arm.rotation.x = move_toward(right_arm.rotation.x, 0.0, delta * 7.0)
		if airborne:
			var jump_pose := clampf(velocity.y / maxf(jump_velocity, 0.1), -1.0, 1.0)
			left_arm.rotation.x = lerpf(left_arm.rotation.x, -1.05, 1.0 - exp(-delta * 10.0))
			right_arm.rotation.x = lerpf(right_arm.rotation.x, -1.05, 1.0 - exp(-delta * 10.0))
			left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.38 - jump_pose * 0.12, 1.0 - exp(-delta * 8.0))
			right_leg.rotation.x = lerpf(right_leg.rotation.x, 0.38 - jump_pose * 0.12, 1.0 - exp(-delta * 8.0))
		else:
			var idle_breath := sin(Time.get_ticks_msec() * 0.0018) * 0.012
			visual_root.position.y = lerpf(visual_root.position.y, idle_breath, 1.0 - exp(-delta * 5.0))
			visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.0, 1.0 - exp(-delta * 7.0))

	if active_car != null and is_instance_valid(active_car):
		var car_delta := global_position - active_car.global_position
		car_delta.y = 0.0
		near_car = car_delta.length() < 8.5
	else:
		near_car = false
