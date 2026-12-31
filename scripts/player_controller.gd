extends CharacterBody3D

@export var walk_speed: float = 5.5
@export var run_speed: float = 9.5
@export var jump_velocity: float = 6.8
@export var turn_speed: float = 11.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var is_active: bool = false
var move_input: Vector2 = Vector2.ZERO
var is_running: bool = false
var anim_player: AnimationPlayer = null


func _ready() -> void:
	anim_player = _find_animation_player(self)


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func set_active(active: bool) -> void:
	is_active = active
	visible = active
	set_physics_process(active)
	if not active:
		velocity = Vector3.ZERO
		move_input = Vector2.ZERO
		is_running = false


func set_move_input(dir: Vector2) -> void:
	move_input = dir


func set_sprint(pressed: bool) -> void:
	is_running = pressed


func jump() -> void:
	if is_active and is_on_floor():
		velocity.y = jump_velocity


func _physics_process(delta: float) -> void:
	if not is_active:
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var inp: Vector2 = move_input
	if inp.length_squared() < 0.01:
		inp = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")

	var cam: Camera3D = get_viewport().get_camera_3d()
	var dir: Vector3 = Vector3.ZERO
	if cam != null:
		var fwd: Vector3 = -cam.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		var right: Vector3 = cam.global_transform.basis.x
		right.y = 0.0
		right = right.normalized()
		dir = (right * inp.x + fwd * -inp.y).normalized()
	else:
		dir = Vector3(inp.x, 0.0, inp.y).normalized()

	var spd: float = run_speed if is_running else walk_speed
	if dir.length() > 0.05:
		velocity.x = dir.x * spd
		velocity.z = dir.z * spd
		var target_yaw: float = atan2(dir.x, dir.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))
		_play_anim_safe(["run", "walk"] if is_running else ["walk", "run"])
	else:
		velocity.x = move_toward(velocity.x, 0.0, spd * 6.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, spd * 6.0 * delta)
		_play_anim_safe(["idle"])

	move_and_slide()


func _play_anim_safe(candidates: Array[String]) -> void:
	if anim_player == null:
		return
	var anim_list: PackedStringArray = anim_player.get_animation_list()
	for target in candidates:
		for anim_name in anim_list:
			if target in anim_name.to_lower():
				if anim_player.current_animation != anim_name:
					anim_player.play(anim_name)
				return
