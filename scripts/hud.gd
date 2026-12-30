extends CanvasLayer
## Full mobile HUD - robust vehicle / on-foot state synchronization.

const LOADING_SCENE_PATH := "res://scenes/loading_screen.tscn"
const MAIN_MENU_PATH := "res://scenes/main_menu.tscn"

var car: Node3D
var player: Node3D
var on_foot: bool = false

var info_label: Label
var speed_label: Label
var status_label: Label
var btn_exit_enter: Button
var btn_menu: Button

var btn_left: Button
var btn_right: Button
var btn_gas: Button
var btn_brake: Button
var btn_nos: Button
var btn_drift: Button

var joy_base: Panel
var joy_knob: Panel
var joy_active_idx: int = -1
var joy_center: Vector2 = Vector2.ZERO
var joy_radius: float = 48.0

var elapsed_time: float = 0.0


func _ready() -> void:
	layer = 20
	var scene_root := get_parent()
	if scene_root != null:
		car = scene_root.get_node_or_null("Car") as Node3D
		player = scene_root.get_node_or_null("Player") as Node3D

	if car == null:
		push_error("[HUD] Node Car tidak ditemukan sebagai child Main.")
	if player == null:
		push_error("[HUD] Node Player tidak ditemukan sebagai child Main.")

	_build_ui()
	_sync_mode_state(true)


func _make_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	return style


func _create_touch_button(text_value: String, bg: Color, border: Color, size_value: Vector2, font_size: int = 17) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = size_value
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_stylebox_override("normal", _make_button_style(bg, border))
	button.add_theme_stylebox_override("hover", _make_button_style(bg.lightened(0.12), border))
	button.add_theme_stylebox_override("pressed", _make_button_style(bg.lightened(0.22), Color.WHITE))
	return button


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-left status panel.
	var info_panel := PanelContainer.new()
	info_panel.anchor_left = 0.0
	info_panel.anchor_top = 0.0
	info_panel.anchor_right = 0.0
	info_panel.anchor_bottom = 0.0
	info_panel.offset_left = 16.0
	info_panel.offset_top = 14.0
	info_panel.offset_right = 244.0
	info_panel.offset_bottom = 106.0
	info_panel.add_theme_stylebox_override(
		"panel",
		_make_button_style(Color(0.025, 0.045, 0.085, 0.90), Color(0.25, 0.55, 0.88, 0.95))
	)
	root.add_child(info_panel)

	var info_column := VBoxContainer.new()
	info_column.add_theme_constant_override("separation", 2)
	info_panel.add_child(info_column)

	info_label = Label.new()
	info_label.text = "MODE: MENGEMUDI\nTIME: 00:00.00\nPOS: (0, 0)"
	info_label.add_theme_font_size_override("font_size", 12)
	info_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	info_column.add_child(info_label)

	status_label = Label.new()
	status_label.text = "SYSTEM READY"
	status_label.add_theme_font_size_override("font_size", 9)
	status_label.add_theme_color_override("font_color", Color(0.48, 0.86, 0.67))
	info_column.add_child(status_label)

	btn_menu = _create_touch_button("◀ MENU", Color(0.07, 0.10, 0.16, 0.92), Color(0.32, 0.49, 0.72), Vector2(104, 38), 12)
	btn_menu.anchor_left = 0.0
	btn_menu.anchor_top = 0.0
	btn_menu.offset_left = 16.0
	btn_menu.offset_top = 114.0
	btn_menu.offset_right = 120.0
	btn_menu.offset_bottom = 152.0
	btn_menu.pressed.connect(_on_menu_pressed)
	root.add_child(btn_menu)

	# Speedometer top right.
	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.anchor_left = 1.0
	speed_label.anchor_top = 0.0
	speed_label.anchor_right = 1.0
	speed_label.anchor_bottom = 0.0
	speed_label.offset_left = -190.0
	speed_label.offset_top = 22.0
	speed_label.offset_right = -20.0
	speed_label.offset_bottom = 64.0
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_size_override("font_size", 27)
	speed_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.86))
	root.add_child(speed_label)

	# Vehicle exit / enter.
	btn_exit_enter = _create_touch_button("KELUAR", Color(0.72, 0.38, 0.08, 0.96), Color(1.0, 0.72, 0.25), Vector2(132, 58), 15)
	btn_exit_enter.anchor_left = 1.0
	btn_exit_enter.anchor_top = 0.63
	btn_exit_enter.anchor_right = 1.0
	btn_exit_enter.anchor_bottom = 0.63
	btn_exit_enter.offset_left = -154.0
	btn_exit_enter.offset_top = 0.0
	btn_exit_enter.offset_right = -22.0
	btn_exit_enter.offset_bottom = 58.0
	btn_exit_enter.pressed.connect(_on_toggle_vehicle)
	root.add_child(btn_exit_enter)

	# Steering cluster bottom left.
	btn_left = _create_touch_button("◀", Color(0.045, 0.08, 0.14, 0.88), Color(0.35, 0.62, 0.94), Vector2(78, 76), 25)
	btn_left.anchor_left = 0.0
	btn_left.anchor_top = 1.0
	btn_left.anchor_right = 0.0
	btn_left.anchor_bottom = 1.0
	btn_left.offset_left = 24.0
	btn_left.offset_top = -104.0
	btn_left.offset_right = 102.0
	btn_left.offset_bottom = -28.0
	btn_left.button_down.connect(func(): _set_car_value("steer_input", 1.0))
	btn_left.button_up.connect(func(): _set_car_value("steer_input", 0.0))
	root.add_child(btn_left)

	btn_right = _create_touch_button("▶", Color(0.045, 0.08, 0.14, 0.88), Color(0.35, 0.62, 0.94), Vector2(78, 76), 25)
	btn_right.anchor_left = 0.0
	btn_right.anchor_top = 1.0
	btn_right.anchor_right = 0.0
	btn_right.anchor_bottom = 1.0
	btn_right.offset_left = 112.0
	btn_right.offset_top = -104.0
	btn_right.offset_right = 190.0
	btn_right.offset_bottom = -28.0
	btn_right.button_down.connect(func(): _set_car_value("steer_input", -1.0))
	btn_right.button_up.connect(func(): _set_car_value("steer_input", 0.0))
	root.add_child(btn_right)

	# Acceleration / braking cluster bottom right.
	btn_gas = _create_touch_button("GAS", Color(0.08, 0.46, 0.20, 0.94), Color(0.34, 0.92, 0.52), Vector2(92, 100), 17)
	btn_gas.anchor_left = 1.0
	btn_gas.anchor_top = 1.0
	btn_gas.anchor_right = 1.0
	btn_gas.anchor_bottom = 1.0
	btn_gas.offset_left = -116.0
	btn_gas.offset_top = -128.0
	btn_gas.offset_right = -24.0
	btn_gas.offset_bottom = -28.0
	btn_gas.button_down.connect(func(): _set_car_value("throttle_input", 1.0))
	btn_gas.button_up.connect(func(): _set_car_value("throttle_input", 0.0))
	root.add_child(btn_gas)

	btn_brake = _create_touch_button("REM", Color(0.58, 0.09, 0.10, 0.94), Color(1.0, 0.34, 0.34), Vector2(82, 76), 15)
	btn_brake.anchor_left = 1.0
	btn_brake.anchor_top = 1.0
	btn_brake.anchor_right = 1.0
	btn_brake.anchor_bottom = 1.0
	btn_brake.offset_left = -208.0
	btn_brake.offset_top = -104.0
	btn_brake.offset_right = -126.0
	btn_brake.offset_bottom = -28.0
	btn_brake.button_down.connect(func(): _set_car_value("brake_input", 1.0))
	btn_brake.button_up.connect(func(): _set_car_value("brake_input", 0.0))
	root.add_child(btn_brake)

	btn_nos = _create_touch_button("NOS", Color(0.055, 0.27, 0.63, 0.92), Color(0.32, 0.68, 1.0), Vector2(78, 48), 13)
	btn_nos.anchor_left = 1.0
	btn_nos.anchor_top = 1.0
	btn_nos.anchor_right = 1.0
	btn_nos.anchor_bottom = 1.0
	btn_nos.offset_left = -208.0
	btn_nos.offset_top = -160.0
	btn_nos.offset_right = -130.0
	btn_nos.offset_bottom = -112.0
	btn_nos.button_down.connect(func(): _set_car_value("nitro_input", true))
	btn_nos.button_up.connect(func(): _set_car_value("nitro_input", false))
	root.add_child(btn_nos)

	btn_drift = _create_touch_button("DRIFT", Color(0.34, 0.12, 0.48, 0.92), Color(0.78, 0.42, 0.98), Vector2(78, 48), 12)
	btn_drift.anchor_left = 1.0
	btn_drift.anchor_top = 1.0
	btn_drift.anchor_right = 1.0
	btn_drift.anchor_bottom = 1.0
	btn_drift.offset_left = -300.0
	btn_drift.offset_top = -104.0
	btn_drift.offset_right = -222.0
	btn_drift.offset_bottom = -56.0
	btn_drift.button_down.connect(func(): _set_car_value("drift_input", true))
	btn_drift.button_up.connect(func(): _set_car_value("drift_input", false))
	root.add_child(btn_drift)

	# On-foot joystick. Hidden while driving.
	joy_base = Panel.new()
	joy_base.anchor_left = 0.0
	joy_base.anchor_top = 1.0
	joy_base.anchor_right = 0.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 26.0
	joy_base.offset_top = -164.0
	joy_base.offset_right = 154.0
	joy_base.offset_bottom = -36.0
	joy_base.add_theme_stylebox_override(
		"panel",
		_make_button_style(Color(0.045, 0.08, 0.14, 0.58), Color(0.30, 0.65, 0.98, 0.96))
	)
	joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	joy_base.visible = false
	root.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(46, 46)
	joy_knob.position = Vector2(41, 41)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override(
		"panel",
		_make_button_style(Color(0.20, 0.62, 0.98, 0.95), Color(0.90, 0.96, 1.0, 0.92))
	)
	joy_base.add_child(joy_knob)


func _make_button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(64)
	return style


func _set_car_value(property_name: String, value: Variant) -> void:
	if car != null and is_instance_valid(car):
		car.set(property_name, value)


func _clear_vehicle_inputs() -> void:
	_set_car_value("steer_input", 0.0)
	_set_car_value("throttle_input", 0.0)
	_set_car_value("brake_input", 0.0)
	_set_car_value("nitro_input", false)
	_set_car_value("drift_input", false)


func _set_vehicle_driver_enabled(enabled: bool) -> void:
	if car == null or not is_instance_valid(car):
		return
	if car.has_method("set_vehicle_active"):
		car.call("set_vehicle_active", enabled)
	else:
		car.set("driver_enabled", enabled)


func _set_camera_current(target: Node) -> void:
	if target == null or not is_instance_valid(target):
		return
	var target_camera: Variant = target.get("camera")
	if target_camera is Camera3D:
		(target_camera as Camera3D).make_current()


func _on_toggle_vehicle() -> void:
	if car == null or player == null or not is_instance_valid(car) or not is_instance_valid(player):
		status_label.text = "ERROR: CAR / PLAYER NOT FOUND"
		return

	if not on_foot:
		# Stop the car before placing the walking character beside it.
		_clear_vehicle_inputs()
		if car.has_method("stop_for_exit"):
			car.call("stop_for_exit")
		_set_vehicle_driver_enabled(false)

		if not player.has_method("exit_car"):
			_set_vehicle_driver_enabled(true)
			status_label.text = "ERROR: exit_car() NOT FOUND"
			return

		var exited: Variant = player.call("exit_car", car)
		if typeof(exited) == TYPE_BOOL and bool(exited) and bool(player.get("is_active")):
			on_foot = true
			_set_camera_current(player)
			status_label.text = "YOU ARE ON FOOT"
		else:
			_set_vehicle_driver_enabled(true)
			status_label.text = "CANNOT EXIT: CHECK GROUND / PLAYER"
	else:
		if not player.has_method("enter_car"):
			status_label.text = "ERROR: enter_car() NOT FOUND"
			return

		var entered: Variant = player.call("enter_car")
		if typeof(entered) == TYPE_BOOL and bool(entered):
			on_foot = false
			_set_vehicle_driver_enabled(true)
			_set_camera_current(car)
			status_label.text = "DRIVE SAFE"
		else:
			status_label.text = "GET CLOSER TO THE CAR"

	_update_mode_visibility()


func _update_mode_visibility() -> void:
	var driving_visible := not on_foot
	btn_left.visible = driving_visible
	btn_right.visible = driving_visible
	btn_gas.visible = driving_visible
	btn_brake.visible = driving_visible
	btn_nos.visible = driving_visible
	btn_drift.visible = driving_visible
	speed_label.visible = driving_visible
	joy_base.visible = on_foot
	btn_exit_enter.text = "MASUK" if on_foot else "KELUAR"

	if on_foot and player != null and is_instance_valid(player):
		btn_exit_enter.disabled = not bool(player.get("near_car"))
	else:
		btn_exit_enter.disabled = false


func _sync_mode_state(force_update: bool = false) -> void:
	var actual_on_foot := false
	if player != null and is_instance_valid(player):
		actual_on_foot = bool(player.get("is_active"))
	if force_update or actual_on_foot != on_foot:
		on_foot = actual_on_foot
		_update_mode_visibility()


func _on_menu_pressed() -> void:
	_clear_vehicle_inputs()
	if ResourceLoader.exists(LOADING_SCENE_PATH):
		var loading_script := load("res://scripts/loading_screen.gd") as GDScript
		if loading_script != null:
			loading_script.target_scene_path = MAIN_MENU_PATH
			loading_script.target_label = "KEMBALI KE MADURA..."
		get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	elif ResourceLoader.exists(MAIN_MENU_PATH):
		get_tree().change_scene_to_file(MAIN_MENU_PATH)
	else:
		push_error("Main menu scene tidak ditemukan: " + MAIN_MENU_PATH)


func _input(event: InputEvent) -> void:
	if not on_foot or not joy_base.visible:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var rect := joy_base.get_global_rect()
		if touch.pressed and joy_active_idx == -1 and rect.grow(24.0).has_point(touch.position):
			joy_active_idx = touch.index
			joy_center = rect.get_center()
			_update_joystick(touch.position)
		elif not touch.pressed and touch.index == joy_active_idx:
			joy_active_idx = -1
			joy_knob.position = Vector2(41, 41)
			if player != null and is_instance_valid(player):
				player.set("move_input", Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == joy_active_idx:
			_update_joystick(drag.position)


func _update_joystick(screen_position: Vector2) -> void:
	var difference := screen_position - joy_center
	var clamped_difference := difference.limit_length(joy_radius)
	joy_knob.position = Vector2(41, 41) + clamped_difference
	if player != null and is_instance_valid(player):
		player.set("move_input", clamped_difference / joy_radius)


func _process(delta: float) -> void:
	elapsed_time += delta
	_sync_mode_state()

	var minutes := int(elapsed_time) / 60
	var seconds := fmod(elapsed_time, 60.0)
	var active_node: Node3D = player if (on_foot and player != null) else car
	var x_pos := 0
	var z_pos := 0
	if active_node != null and is_instance_valid(active_node):
		x_pos = int(active_node.global_position.x)
		z_pos = int(active_node.global_position.z)

	var mode_text := "JALAN KAKI" if on_foot else "MENGEMUDI"
	info_label.text = "MODE: %s\nTIME: %02d:%05.2f\nPOS: (%d, %d)" % [
		mode_text, minutes, seconds, x_pos, z_pos
	]

	if not on_foot and car != null and is_instance_valid(car) and car.has_method("get_speed_kmh"):
		speed_label.text = "%d KM/H" % int(round(float(car.call("get_speed_kmh"))))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_vehicle_inputs()
		if player != null and is_instance_valid(player):
			player.set("move_input", Vector2.ZERO)
		joy_active_idx = -1
