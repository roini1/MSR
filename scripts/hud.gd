extends CanvasLayer

signal steer_changed(val: float)
signal gas_changed(pressed: bool)
signal brake_changed(pressed: bool)
signal drift_changed(pressed: bool)
signal nos_changed(pressed: bool)
signal exit_enter_pressed()
signal menu_pressed()
signal player_move_changed(dir: Vector2)
signal player_sprint_changed(pressed: bool)
signal player_jump_pressed()

var is_on_foot: bool = false

# Container mode mobil & mode jalan kaki
var driving_group: Control
var foot_group: Control
var speedo_panel: PanelContainer
var exit_btn: Button
var menu_btn: Button
var speed_label: Label
var gear_label: Label
var nos_bar: ProgressBar

# State sentuh mobil
var steer_left: bool = false
var steer_right: bool = false

# State Virtual Joystick
var joy_base: Control
var joy_knob: Panel
var joy_touch_idx: int = -1
var joy_radius: float = 68.0
var joy_vector: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 10
	_build_top_bar()
	_build_driving_controls()
	_build_foot_controls()
	set_on_foot_mode(false)


# ==============================================================================
# GLASSMORPHISM STYLE HELPERS
# ==============================================================================
func _make_glass_style(pressed: bool = false, accent: Color = Color(1.0, 1.0, 1.0, 0.42), radius: int = 44, bg_alpha: float = 0.48) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if pressed:
		sb.bg_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.62)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.98)
	else:
		sb.bg_color = Color(0.05, 0.08, 0.14, bg_alpha)
		sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


func _create_glass_button(text: String, btn_size: Vector2, accent: Color, radius: int, font_size: int = 18) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = btn_size
	btn.size = btn_size
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _make_glass_style(false, accent, radius))
	btn.add_theme_stylebox_override("hover", _make_glass_style(false, accent.lightened(0.18), radius))
	btn.add_theme_stylebox_override("pressed", _make_glass_style(true, accent, radius))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	btn.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.65))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", font_size)
	return btn


# ==============================================================================
# HELPER PENGIRIM INPUT MOBIL (CAR CONTROLLER + INPUTMAP)
# ==============================================================================
func _send_car_input(prop_names: Array[String], method_names: Array[String], actions: Array[String], value: Variant) -> void:
	var pressed: bool = bool(value) if value is bool else absf(float(value)) > 0.01

	# 1. Coba panggil fungsi / ubah variabel langsung di car_controller
	var car_node: Node = get_tree().get_first_node_in_group("player_vehicle")
	if car_node != null:
		for m in method_names:
			if car_node.has_method(m):
				car_node.call(m, value)
				break
		for p in prop_names:
			if p in car_node:
				car_node.set(p, value)

	# 2. Fallback ke InputMap action (kalau car_controller pakai Input.is_action_pressed)
	for act in actions:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


# ==============================================================================
# TOP BAR (MENU & KELUAR / MASUK MOBIL)
# ==============================================================================
func _build_top_bar() -> void:
	menu_btn = _create_glass_button("‹ MENU", Vector2(118, 46), Color(1.0, 1.0, 1.0, 0.38), 23, 15)
	menu_btn.position = Vector2(24, 178)
	menu_btn.pressed.connect(func(): menu_pressed.emit())
	add_child(menu_btn)

	exit_btn = _create_glass_button("KELUAR", Vector2(158, 52), Color(0.45, 0.85, 1.0, 0.65), 16, 15)
	exit_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	exit_btn.offset_left = -182
	exit_btn.offset_top = 24
	exit_btn.offset_right = -24
	exit_btn.offset_bottom = 76
	exit_btn.pressed.connect(func(): exit_enter_pressed.emit())
	add_child(exit_btn)


# ==============================================================================
# KONTROL MOBIL (GLASSMORPHISM)
# ==============================================================================
func _build_driving_controls() -> void:
	driving_group = Control.new()
	driving_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	driving_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(driving_group)

	# Kiri: Steer < >
	var btn_left := _create_glass_button("‹", Vector2(112, 112), Color(1.0, 1.0, 1.0, 0.45), 56, 48)
	btn_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_left.offset_left = 30
	btn_left.offset_top = -148
	btn_left.offset_right = 142
	btn_left.offset_bottom = -36
	btn_left.button_down.connect(func():
		steer_left = true
		_emit_steer()
	)
	btn_left.button_up.connect(func():
		steer_left = false
		_emit_steer()
	)
	driving_group.add_child(btn_left)

	var btn_right := _create_glass_button("›", Vector2(112, 112), Color(1.0, 1.0, 1.0, 0.45), 56, 48)
	btn_right.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	btn_right.offset_left = 160
	btn_right.offset_top = -148
	btn_right.offset_right = 272
	btn_right.offset_bottom = -36
	btn_right.button_down.connect(func():
		steer_right = true
		_emit_steer()
	)
	btn_right.button_up.connect(func():
		steer_right = false
		_emit_steer()
	)
	driving_group.add_child(btn_right)

	# Kanan: GAS, REM, DRIFT, NOS
	var btn_gas := _create_glass_button("GAS", Vector2(124, 124), Color(0.24, 0.96, 0.56, 0.72), 62, 20)
	btn_gas.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_gas.offset_left = -152
	btn_gas.offset_top = -156
	btn_gas.offset_right = -28
	btn_gas.offset_bottom = -32
	btn_gas.button_down.connect(func():
		gas_changed.emit(true)
		_send_car_input(["gas_input", "throttle_input", "is_gas"], ["set_gas", "set_throttle"], ["gas", "accelerate", "ui_up"], true)
	)
	btn_gas.button_up.connect(func():
		gas_changed.emit(false)
		_send_car_input(["gas_input", "throttle_input", "is_gas"], ["set_gas", "set_throttle"], ["gas", "accelerate", "ui_up"], false)
	)
	driving_group.add_child(btn_gas)

	var btn_rem := _create_glass_button("REM", Vector2(96, 96), Color(1.0, 0.34, 0.34, 0.72), 48, 17)
	btn_rem.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_rem.offset_left = -268
	btn_rem.offset_top = -132
	btn_rem.offset_right = -172
	btn_rem.offset_bottom = -36
	btn_rem.button_down.connect(func():
		brake_changed.emit(true)
		_send_car_input(["brake_input", "is_braking"], ["set_brake"], ["brake", "ui_down"], true)
	)
	btn_rem.button_up.connect(func():
		brake_changed.emit(false)
		_send_car_input(["brake_input", "is_braking"], ["set_brake"], ["brake", "ui_down"], false)
	)
	driving_group.add_child(btn_rem)

	var btn_nos := _create_glass_button("NOS", Vector2(98, 98), Color(0.22, 0.80, 1.0, 0.76), 49, 17)
	btn_nos.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_nos.offset_left = -138
	btn_nos.offset_top = -274
	btn_nos.offset_right = -40
	btn_nos.offset_bottom = -176
	btn_nos.button_down.connect(func():
		nos_changed.emit(true)
		_send_car_input(["nos_input", "is_nos"], ["set_nos", "set_nitro"], ["nos", "nitro"], true)
	)
	btn_nos.button_up.connect(func():
		nos_changed.emit(false)
		_send_car_input(["nos_input", "is_nos"], ["set_nos", "set_nitro"], ["nos", "nitro"], false)
	)
	driving_group.add_child(btn_nos)

	var btn_drift := _create_glass_button("DRIFT", Vector2(92, 92), Color(1.0, 0.78, 0.24, 0.72), 46, 14)
	btn_drift.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_drift.offset_left = -318
	btn_drift.offset_top = -236
	btn_drift.offset_right = -226
	btn_drift.offset_bottom = -144
	btn_drift.button_down.connect(func():
		drift_changed.emit(true)
		_send_car_input(["drift_input", "is_drifting"], ["set_drift", "set_handbrake"], ["drift", "handbrake"], true)
	)
	btn_drift.button_up.connect(func():
		drift_changed.emit(false)
		_send_car_input(["drift_input", "is_drifting"], ["set_drift", "set_handbrake"], ["drift", "handbrake"], false)
	)
	driving_group.add_child(btn_drift)

	# Speedometer Tengah Bawah (Glassmorphism)
	speedo_panel = PanelContainer.new()
	speedo_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speedo_panel.offset_left = -150
	speedo_panel.offset_top = -94
	speedo_panel.offset_right = 150
	speedo_panel.offset_bottom = -26
	speedo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 1.0, 1.0, 0.32), 20, 0.56))
	driving_group.add_child(speedo_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_child(vbox)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 14)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hbox)

	gear_label = Label.new()
	gear_label.text = "N"
	gear_label.add_theme_font_size_override("font_size", 24)
	gear_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.35))
	hbox.add_child(gear_label)

	speed_label = Label.new()
	speed_label.text = "000"
	speed_label.add_theme_font_size_override("font_size", 32)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	hbox.add_child(speed_label)

	var kmh := Label.new()
	kmh.text = "KM/H"
	kmh.add_theme_font_size_override("font_size", 14)
	kmh.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96, 0.85))
	hbox.add_child(kmh)

	nos_bar = ProgressBar.new()
	nos_bar.custom_minimum_size = Vector2(240, 6)
	nos_bar.show_percentage = false
	nos_bar.value = 100.0
	nos_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.20, 0.85, 1.0, 0.95)
	fill_sb.set_corner_radius_all(3)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	bg_sb.set_corner_radius_all(3)
	nos_bar.add_theme_stylebox_override("fill", fill_sb)
	nos_bar.add_theme_stylebox_override("background", bg_sb)
	vbox.add_child(nos_bar)


func _emit_steer() -> void:
	var val: float = 0.0
	if steer_left:
		val -= 1.0
	if steer_right:
		val += 1.0
	steer_changed.emit(val)
	_send_car_input(["steer_input"], ["set_steer"], [], val)


# ==============================================================================
# KONTROL JALAN KAKI (VIRTUAL JOYSTICK GLASSMORPHISM)
# ==============================================================================
func _build_foot_controls() -> void:
	foot_group = Control.new()
	foot_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	foot_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot_group)

	# Base Joystick Kiri Bawah
	joy_base = Control.new()
	joy_base.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_base.offset_left = 48
	joy_base.offset_top = -236
	joy_base.offset_right = 236
	joy_base.offset_bottom = -48
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot_group.add_child(joy_base)

	var joy_ring := Panel.new()
	joy_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	joy_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_ring.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 1.0, 1.0, 0.48), 94, 0.42))
	joy_base.add_child(joy_ring)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(76, 76)
	joy_knob.position = (Vector2(188, 188) - joy_knob.size) * 0.5
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _make_glass_style(false, Color(0.35, 0.85, 1.0, 0.85), 38, 0.65))
	joy_base.add_child(joy_knob)

	# Kanan Bawah: Tombol LARI & LOMPAT
	var btn_run := _create_glass_button("LARI", Vector2(106, 106), Color(1.0, 0.78, 0.24, 0.75), 53, 18)
	btn_run.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_run.offset_left = -258
	btn_run.offset_top = -146
	btn_run.offset_right = -152
	btn_run.offset_bottom = -40
	btn_run.button_down.connect(func(): player_sprint_changed.emit(true))
	btn_run.button_up.connect(func(): player_sprint_changed.emit(false))
	foot_group.add_child(btn_run)

	var btn_jump := _create_glass_button("LOMPAT", Vector2(114, 114), Color(0.28, 0.94, 0.58, 0.75), 57, 16)
	btn_jump.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	btn_jump.offset_left = -144
	btn_jump.offset_top = -154
	btn_jump.offset_right = -30
	btn_jump.offset_bottom = -40
	btn_jump.pressed.connect(func(): player_jump_pressed.emit())
	foot_group.add_child(btn_jump)


# ==============================================================================
# AUTO-SWITCH MODE MOBIL <-> JALAN KAKI
# ==============================================================================
func set_on_foot_mode(on_foot: bool) -> void:
	is_on_foot = on_foot
	driving_group.visible = not on_foot
	foot_group.visible = on_foot
	exit_btn.text = "MASUK MOBIL" if on_foot else "KELUAR"

	# Reset semua input saat ganti mode agar tidak nyangkut
	steer_left = false
	steer_right = false
	steer_changed.emit(0.0)
	gas_changed.emit(false)
	brake_changed.emit(false)
	drift_changed.emit(false)
	nos_changed.emit(false)
	_send_car_input(["gas_input", "throttle_input", "is_gas"], ["set_gas", "set_throttle"], ["gas", "accelerate", "ui_up"], false)
	_send_car_input(["brake_input", "is_braking"], ["set_brake"], ["brake", "ui_down"], false)
	_send_car_input(["nos_input", "is_nos"], ["set_nos", "set_nitro"], ["nos", "nitro"], false)
	_send_car_input(["drift_input", "is_drifting"], ["set_drift", "set_handbrake"], ["drift", "handbrake"], false)
	_send_car_input(["steer_input"], ["set_steer"], [], 0.0)
	_reset_joystick()


func update_speedo(speed_kmh: float, gear: String, nos_pct: float = 100.0) -> void:
	if speed_label != null:
		speed_label.text = "%03d" % int(clampf(absf(speed_kmh), 0.0, 999.0))
	if gear_label != null:
		gear_label.text = gear
	if nos_bar != null:
		nos_bar.value = clampf(nos_pct, 0.0, 100.0)


# ==============================================================================
# MULTI-TOUCH INPUT VIRTUAL JOYSTICK
# ==============================================================================
func _input(event: InputEvent) -> void:
	if not is_on_foot or joy_base == null:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		var center: Vector2 = joy_base.global_position + joy_base.size * 0.5
		if touch.pressed and joy_touch_idx == -1:
			if touch.position.distance_to(center) <= joy_radius * 1.45:
				joy_touch_idx = touch.index
				_update_joystick(touch.position, center)
		elif not touch.pressed and touch.index == joy_touch_idx:
			_reset_joystick()

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == joy_touch_idx:
			var center: Vector2 = joy_base.global_position + joy_base.size * 0.5
			_update_joystick(drag.position, center)


func _update_joystick(touch_pos: Vector2, center: Vector2) -> void:
	var offset: Vector2 = touch_pos - center
	if offset.length() > joy_radius:
		offset = offset.normalized() * joy_radius
	joy_knob.position = (joy_base.size - joy_knob.size) * 0.5 + offset
	joy_vector = offset / joy_radius
	player_move_changed.emit(joy_vector)


func _reset_joystick() -> void:
	joy_touch_idx = -1
	joy_vector = Vector2.ZERO
	if joy_base != null and joy_knob != null:
		joy_knob.position = (joy_base.size - joy_knob.size) * 0.5
	player_move_changed.emit(Vector2.ZERO)
