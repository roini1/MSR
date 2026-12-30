extends CanvasLayer

var car: Node3D
var player: Node3D
var on_foot: bool = false

var info_label: Label
var speed_label: Label
var btn_exit_enter: Button
var joy_base: Panel
var joy_knob: Panel
var joy_active_idx: int = -1
var joy_center: Vector2 = Vector2.ZERO
var joy_radius: float = 58.0

var elapsed_time: float = 0.0

func _ready() -> void:
	var root: Node = get_parent()
	if root != null:
		car = root.get_node_or_null("Car") as Node3D
		player = root.get_node_or_null("Player") as Node3D
	_build_ui()

func _build_ui() -> void:
	# Panel info kiri atas
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(18, 16)
	add_child(panel)

	info_label = Label.new()
	info_label.text = "MODE: SANDBOX\nTIME: 00:00.00\nPOS: (0, 0)"
	panel.add_child(info_label)

	# Speedometer kanan bawah
	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.position = Vector2(20, 140)
	add_child(speed_label)

	# Tombol KELUAR / MASUK mobil
	btn_exit_enter = Button.new()
	btn_exit_enter.text = "KELUAR"
	btn_exit_enter.custom_minimum_size = Vector2(110, 56)
	btn_exit_enter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_exit_enter.position = Vector2(-140, -160)
	btn_exit_enter.pressed.connect(_on_toggle_vehicle)
	add_child(btn_exit_enter)

	# Joystick virtual (kiri bawah)
	joy_base = Panel.new()
	joy_base.custom_minimum_size = Vector2(120, 120)
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.position = Vector2(36, -156)
	add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.custom_minimum_size = Vector2(44, 44)
	joy_knob.position = Vector2(38, 38)
	joy_base.add_child(joy_knob)

func _on_toggle_vehicle() -> void:
	if car == null or player == null:
		return
	if not on_foot:
		on_foot = true
		btn_exit_enter.text = "MASUK"
		if player.has_method("exit_car"):
			player.call("exit_car", car)
		var p_cam = player.get("camera")
		if p_cam is Camera3D:
			(p_cam as Camera3D).make_current()
	else:
		on_foot = false
		btn_exit_enter.text = "KELUAR"
		if player.has_method("enter_car"):
			player.call("enter_car")
		var c_cam = car.get("camera")
		if c_cam is Camera3D:
			(c_cam as Camera3D).make_current()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		var rect: Rect2 = joy_base.get_global_rect()
		if t.pressed and joy_active_idx == -1 and rect.grow(24.0).has_point(t.position):
			joy_active_idx = t.index
			joy_center = rect.get_center()
			_update_joystick(t.position)
		elif not t.pressed and t.index == joy_active_idx:
			joy_active_idx = -1
			joy_knob.position = Vector2(38, 38)
			_apply_input(Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == joy_active_idx:
			_update_joystick(d.position)

func _update_joystick(pos: Vector2) -> void:
	var diff: Vector2 = pos - joy_center
	var clamped: Vector2 = diff.limit_length(joy_radius)
	joy_knob.position = Vector2(38, 38) + clamped
	_apply_input(clamped / joy_radius)

func _apply_input(vec: Vector2) -> void:
	if on_foot and player != null:
		player.set("move_input", vec)
	elif car != null:
		car.set("steer_input", -vec.x)
		car.set("throttle_input", maxf(0.0, -vec.y))
		car.set("brake_input", maxf(0.0, vec.y))

func _process(delta: float) -> void:
	elapsed_time += delta
	var mins: int = int(elapsed_time) / 60
	var secs: float = fmod(elapsed_time, 60.0)
	var active_node: Node3D = player if (on_foot and player != null) else car
	var px: int = int(active_node.global_position.x) if active_node != null else 0
	var pz: int = int(active_node.global_position.z) if active_node != null else 0
	var mode_txt: String = "JALAN KAKI" if on_foot else "MENGEMUDI"
	info_label.text = "MODE: %s\nTIME: %02d:%05.2f\nPOS: (%d, %d)" % [mode_txt, mins, secs, px, pz]

	if car != null and car.has_method("get_speed_kmh"):
		var spd: float = float(car.call("get_speed_kmh"))
		speed_label.text = "%d KM/H" % int(round(spd))
