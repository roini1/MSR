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
signal interact_pressed()

var is_on_foot: bool = false

var driving_group: Control
var foot_group: Control
var speedo_panel: PanelContainer
var exit_btn: Button
var menu_btn: Button
var speed_label: Label
var gear_label: Label
var nos_bar: ProgressBar
var rpm_bar: ProgressBar
var indicator_label: Label
var camera_btn: Button

var touch_buttons: Dictionary = {}
var active_touches: Dictionary = {}
var steer_left: bool = false
var steer_right: bool = false
var gas_active: bool = false
var brake_active: bool = false
var drift_active: bool = false
var nos_active: bool = false
var _prev_signal_left: bool = false
var _prev_signal_right: bool = false

var joy_base: Control
var joy_knob: Panel
var joy_touch_idx: int = -1
var joy_radius: float = 68.0
var joy_vector: Vector2 = Vector2.ZERO
var run_touch_idx: int = -1
var run_panel: Panel
var jump_panel: Panel
var interact_btn: Button

var _car_ref: Node3D = null
var _prev_car_pos: Vector3 = Vector3.ZERO
var _has_prev_pos: bool = false
var _smoothed_kmh: float = 0.0
var _sim_nos: float = 100.0


func _ready() -> void:
	layer = 10
	_build_top_bar()
	_build_driving_controls()
	_build_foot_controls()
	set_on_foot_mode(false)


func _process(delta: float) -> void:
	if is_on_foot:
		return
	_auto_update_speedometer(delta)


# ==============================================================================
# AUTO-UPDATE SPEEDOMETER, GEAR & NOS (BACA LANGSUNG DARI MOBIL)
# ==============================================================================
func _auto_update_speedometer(delta: float) -> void:
	if _car_ref == null or not is_instance_valid(_car_ref):
		_car_ref = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		_has_prev_pos = false
		if _car_ref == null:
			return

	var kmh: float = -1.0

	# Use the controller's actual longitudinal speed before falling back to
	# CharacterBody3D.velocity (which can include vertical landing velocity).
	if _car_ref.has_method("get_speed_kmh"):
		kmh = absf(float(_car_ref.call("get_speed_kmh")))

	# 1. Coba baca properti kecepatan langsung dari script car_controller
	if kmh < 0.0:
		for p in ["speed_kmh", "current_speed_kmh", "kmh"]:
			if p in _car_ref:
				kmh = absf(float(_car_ref.get(p)))
				break

	# 2. Jika belum ketemu, hitung dari RigidBody3D / VehicleBody3D linear_velocity
	if kmh < 0.0 and "linear_velocity" in _car_ref:
		var vel: Vector3 = _car_ref.get("linear_velocity")
		kmh = vel.length() * 3.6
	elif kmh < 0.0 and "velocity" in _car_ref:
		var vel2: Vector3 = _car_ref.get("velocity")
		kmh = vel2.length() * 3.6

	# 3. Fallback terakhir: hitung dari selisih posisi per frame
	if kmh < 0.0:
		var cur_pos: Vector3 = _car_ref.global_position
		if _has_prev_pos and delta > 0.0001:
			var d := cur_pos - _prev_car_pos
			d.y = 0.0
			kmh = (d.length() / delta) * 3.6
		_prev_car_pos = cur_pos
		_has_prev_pos = true

	_smoothed_kmh = lerpf(_smoothed_kmh, kmh, clampf(delta * 10.0, 0.0, 1.0))

	# Baca gigi (gear) dari mobil, atau hitung otomatis dari km/h
	var gear_str: String = "N"
	var got_gear: bool = false
	for gp in ["current_gear", "gear_str", "gear"]:
		if gp in _car_ref:
			gear_str = str(_car_ref.get(gp))
			got_gear = true
			break

	if not got_gear:
		if brake_active and _smoothed_kmh < 25.0:
			gear_str = "R"
		elif _smoothed_kmh < 1.5:
			gear_str = "N"
		elif _smoothed_kmh < 35.0:
			gear_str = "1"
		elif _smoothed_kmh < 68.0:
			gear_str = "2"
		elif _smoothed_kmh < 105.0:
			gear_str = "3"
		elif _smoothed_kmh < 145.0:
			gear_str = "4"
		elif _smoothed_kmh < 190.0:
			gear_str = "5"
		else:
			gear_str = "6"

	# Baca NOS dari mobil, atau simulasi halus
	var nos_pct: float = _sim_nos
	var got_nos: bool = false
	for np in ["nos_amount", "nos_pct", "nitro_amount", "nitro", "nos"]:
		if np in _car_ref:
			var val: float = float(_car_ref.get(np))
			# Car nitro is already a 0-100 scale; do not rescale near-empty values.
			nos_pct = clampf(val, 0.0, 100.0)
			got_nos = true
			break
	if not got_nos:
		if nos_active and gas_active:
			_sim_nos = maxf(0.0, _sim_nos - delta * 28.0)
		else:
			_sim_nos = minf(100.0, _sim_nos + delta * 12.0)
		nos_pct = _sim_nos

	update_speedo(_smoothed_kmh, gear_str, nos_pct)
	if rpm_bar != null and _car_ref.has_method("get_rpm"):
		rpm_bar.value = clampf(float(_car_ref.call("get_rpm")), 0.0, 7500.0)
	if indicator_label != null:
		var signal_side := int(_car_ref.get("turn_signal")) if "turn_signal" in _car_ref else 0
		var hazard := bool(_car_ref.get("hazard_lights")) if "hazard_lights" in _car_ref else false
		var lamps := bool(_car_ref.get("headlights_on")) if "headlights_on" in _car_ref else true
		var dmg := float(_car_ref.call("get_damage_percent")) if _car_ref.has_method("get_damage_percent") else 0.0
		var blink := fposmod(Time.get_ticks_msec() / 1000.0, 0.9) < 0.5
		var left := "◀" if blink and (hazard or signal_side < 0) else "·"
		var right := "▶" if blink and (hazard or signal_side > 0) else "·"
		indicator_label.text = "%s  %s  %s   RUSAK %d%%" % [left, "LAMPU" if lamps else "lampu mati", right, int(dmg)]
		indicator_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35) if dmg >= 60.0 else Color(0.82, 0.88, 0.96))


func update_speedo(speed_kmh: float, gear: String, nos_pct: float = 100.0) -> void:
	if speed_label != null:
		speed_label.text = "%03d" % int(clampf(absf(speed_kmh), 0.0, 999.0))
	if gear_label != null:
		gear_label.text = gear
	if nos_bar != null:
		nos_bar.value = clampf(nos_pct, 0.0, 100.0)


# ==============================================================================
# GLASSMORPHISM STYLE HELPERS
# ==============================================================================
func _make_glass_style(pressed: bool, accent: Color, radius: int, bg_alpha: float = 0.50) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	if pressed:
		sb.bg_color = Color(accent.r * 0.55, accent.g * 0.55, accent.b * 0.55, 0.72)
		sb.border_color = accent.lightened(0.28)
		sb.set_border_width_all(3)
	else:
		sb.bg_color = Color(0.04, 0.06, 0.11, bg_alpha)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.68)
		sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.28) if pressed else Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 14 if pressed else 10
	sb.shadow_offset = Vector2(0, 3)
	sb.anti_aliasing = true
	return sb


func _create_sys_button(text: String, btn_size: Vector2, accent: Color, radius: int, font_size: int = 15) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = btn_size
	btn.size = btn_size
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_STOP
	btn.add_theme_stylebox_override("normal", _make_glass_style(false, accent, radius, 0.56))
	btn.add_theme_stylebox_override("hover", _make_glass_style(false, accent.lightened(0.18), radius, 0.62))
	btn.add_theme_stylebox_override("pressed", _make_glass_style(true, accent, radius, 0.72))
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	btn.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.7))
	btn.add_theme_constant_override("outline_size", 3)
	btn.add_theme_font_size_override("font_size", font_size)
	return btn


func _create_touch_pad(id: String, label_txt: String, accent: Color, radius: int, font_size: int, parent: Control, rect_offsets: Vector4, anchor_preset: int) -> Panel:
	var panel := Panel.new()
	panel.set_anchors_preset(anchor_preset)
	panel.offset_left = rect_offsets.x
	panel.offset_top = rect_offsets.y
	panel.offset_right = rect_offsets.z
	panel.offset_bottom = rect_offsets.w
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _make_glass_style(false, accent, radius, 0.52))
	parent.add_child(panel)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0, 0.96))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.72))
	lbl.add_theme_constant_override("outline_size", 3)
	panel.add_child(lbl)

	touch_buttons[id] = {
		"panel": panel,
		"accent": accent,
		"radius": radius,
		"pressed": false
	}
	return panel


func _send_car_input(prop_names: Array[String], method_names: Array[String], actions: Array[String], value: Variant) -> void:
	var pressed: bool = bool(value) if value is bool else absf(float(value)) > 0.01
	var car_node: Node = get_tree().get_first_node_in_group("player_vehicle")
	if car_node != null:
		for m in method_names:
			if car_node.has_method(m):
				car_node.call(m, value)
				break
		for p in prop_names:
			if p in car_node:
				var current_value: Variant = car_node.get(p)
				var property_value: Variant = value
				# Driving buttons emit bools, while the vehicle controller stores
				# throttle/brake/steer as floats. Convert explicitly to avoid a
				# Variant type mismatch on Android touch input.
				if current_value is float and value is bool:
					property_value = 1.0 if value else 0.0
				car_node.set(p, property_value)

	for act in actions:
		if InputMap.has_action(act):
			if pressed:
				Input.action_press(act)
			else:
				Input.action_release(act)


func _build_top_bar() -> void:
	menu_btn = _create_sys_button("‹ MENU", Vector2(118, 44), Color(1.0, 1.0, 1.0, 0.75), 22, 15)
	menu_btn.position = Vector2(22, 24)
	menu_btn.pressed.connect(func(): menu_pressed.emit())
	add_child(menu_btn)

	exit_btn = _create_sys_button("KELUAR", Vector2(154, 48), Color(0.35, 0.85, 1.0, 0.90), 14, 15)
	exit_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	exit_btn.offset_left = -176
	exit_btn.offset_top = 24
	exit_btn.offset_right = -22
	exit_btn.offset_bottom = 72
	exit_btn.pressed.connect(func(): exit_enter_pressed.emit())
	add_child(exit_btn)


func _build_driving_controls() -> void:
	driving_group = Control.new()
	driving_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	driving_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(driving_group)

	_create_touch_pad("left", "‹", Color(0.88, 0.94, 1.0), 28, 52, driving_group, Vector4(28, -148, 150, -34), Control.PRESET_BOTTOM_LEFT)
	_create_touch_pad("right", "›", Color(0.88, 0.94, 1.0), 28, 52, driving_group, Vector4(166, -148, 288, -34), Control.PRESET_BOTTOM_LEFT)

	_create_touch_pad("gas", "GAS", Color(0.22, 0.96, 0.56), 24, 22, driving_group, Vector4(-140, -214, -26, -34), Control.PRESET_BOTTOM_RIGHT)
	_create_touch_pad("brake", "REM", Color(1.0, 0.34, 0.34), 22, 18, driving_group, Vector4(-268, -148, -156, -34), Control.PRESET_BOTTOM_RIGHT)
	_create_touch_pad("nos", "NOS", Color(0.22, 0.80, 1.0), 46, 17, driving_group, Vector4(-268, -260, -172, -164), Control.PRESET_BOTTOM_RIGHT)
	_create_touch_pad("drift", "DRIFT", Color(1.0, 0.78, 0.24), 46, 14, driving_group, Vector4(-384, -140, -286, -42), Control.PRESET_BOTTOM_RIGHT)

	speedo_panel = PanelContainer.new()
	speedo_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speedo_panel.offset_left = -138
	speedo_panel.offset_top = -132
	speedo_panel.offset_right = 138
	speedo_panel.offset_bottom = -26
	speedo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 1.0, 1.0, 0.50), 18, 0.60))
	driving_group.add_child(speedo_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_child(vbox)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 12)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hbox)

	gear_label = Label.new()
	gear_label.text = "N"
	gear_label.add_theme_font_size_override("font_size", 24)
	gear_label.add_theme_color_override("font_color", Color(1.0, 0.84, 0.28))
	hbox.add_child(gear_label)

	speed_label = Label.new()
	speed_label.text = "000"
	speed_label.add_theme_font_size_override("font_size", 32)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	hbox.add_child(speed_label)

	var kmh := Label.new()
	kmh.text = "KM/H"
	kmh.add_theme_font_size_override("font_size", 13)
	kmh.add_theme_color_override("font_color", Color(0.78, 0.86, 0.96, 0.85))
	hbox.add_child(kmh)

	nos_bar = ProgressBar.new()
	nos_bar.custom_minimum_size = Vector2(226, 6)
	nos_bar.show_percentage = false
	nos_bar.value = 100.0
	nos_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.20, 0.85, 1.0, 0.96)
	fill_sb.set_corner_radius_all(3)
	var bg_sb := StyleBoxFlat.new()
	bg_sb.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	bg_sb.set_corner_radius_all(3)
	nos_bar.add_theme_stylebox_override("fill", fill_sb)
	nos_bar.add_theme_stylebox_override("background", bg_sb)
	vbox.add_child(nos_bar)

	rpm_bar = ProgressBar.new()
	rpm_bar.custom_minimum_size = Vector2(226, 5)
	rpm_bar.max_value = 7500.0
	rpm_bar.show_percentage = false
	rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rpm_fill := StyleBoxFlat.new()
	rpm_fill.bg_color = Color(1.0, 0.42, 0.22, 0.96)
	rpm_fill.set_corner_radius_all(3)
	var rpm_bg := StyleBoxFlat.new()
	rpm_bg.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	rpm_bg.set_corner_radius_all(3)
	rpm_bar.add_theme_stylebox_override("fill", rpm_fill)
	rpm_bar.add_theme_stylebox_override("background", rpm_bg)
	vbox.add_child(rpm_bar)

	indicator_label = Label.new()
	indicator_label.text = "·  LAMPU  ·   RUSAK 0%"
	indicator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	indicator_label.add_theme_font_size_override("font_size", 11)
	indicator_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
	vbox.add_child(indicator_label)

	# Camera + turn-signal touch controls (keyboard: C / Q / E / H / F).
	camera_btn = _create_sys_button("KAMERA", Vector2(104, 44), Color(0.72, 0.82, 1.0, 0.85), 16, 13)
	camera_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	camera_btn.offset_left = -176
	camera_btn.offset_top = 84
	camera_btn.offset_right = -22
	camera_btn.offset_bottom = 128
	camera_btn.pressed.connect(func():
		var car := get_tree().get_first_node_in_group("player_vehicle")
		if car != null and car.has_method("cycle_camera_mode"):
			camera_btn.text = "KAMERA: " + str(car.call("cycle_camera_mode"))
	)
	driving_group.add_child(camera_btn)
	_create_touch_pad("signal_left", "◀ SEIN", Color(1.0, 0.72, 0.24), 18, 12, driving_group, Vector4(28, -214, 150, -162), Control.PRESET_BOTTOM_LEFT)
	_create_touch_pad("signal_right", "SEIN ▶", Color(1.0, 0.72, 0.24), 18, 12, driving_group, Vector4(166, -214, 288, -162), Control.PRESET_BOTTOM_LEFT)


func _build_foot_controls() -> void:
	foot_group = Control.new()
	foot_group.set_anchors_preset(Control.PRESET_FULL_RECT)
	foot_group.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot_group)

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
	joy_ring.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 1.0, 1.0, 0.58), 94, 0.44))
	joy_base.add_child(joy_ring)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(74, 74)
	joy_knob.position = (Vector2(188, 188) - joy_knob.size) * 0.5
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _make_glass_style(false, Color(0.35, 0.85, 1.0), 37, 0.68))
	joy_base.add_child(joy_knob)

	run_panel = Panel.new()
	run_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	run_panel.offset_left = -258
	run_panel.offset_top = -146
	run_panel.offset_right = -152
	run_panel.offset_bottom = -40
	run_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	run_panel.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 0.78, 0.24), 53, 0.54))
	foot_group.add_child(run_panel)

	var run_lbl := Label.new()
	run_lbl.text = "LARI"
	run_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	run_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	run_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	run_lbl.add_theme_font_size_override("font_size", 18)
	run_panel.add_child(run_lbl)

	jump_panel = Panel.new()
	jump_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_panel.offset_left = -144
	jump_panel.offset_top = -154
	jump_panel.offset_right = -30
	jump_panel.offset_bottom = -40
	jump_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	jump_panel.add_theme_stylebox_override("panel", _make_glass_style(false, Color(0.28, 0.94, 0.58), 57, 0.54))
	foot_group.add_child(jump_panel)

	var jump_lbl := Label.new()
	jump_lbl.text = "LOMPAT"
	jump_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	jump_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	jump_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	jump_lbl.add_theme_font_size_override("font_size", 16)
	jump_panel.add_child(jump_lbl)


	interact_btn = _create_sys_button("INTERAKSI", Vector2(132, 48), Color(1.0, 0.78, 0.24), 18, 15)
	interact_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	interact_btn.offset_left = -286
	interact_btn.offset_top = -218
	interact_btn.offset_right = -154
	interact_btn.offset_bottom = -170
	interact_btn.visible = false
	interact_btn.pressed.connect(func(): interact_pressed.emit())
	foot_group.add_child(interact_btn)


func set_on_foot_mode(on_foot: bool) -> void:
	is_on_foot = on_foot
	driving_group.visible = not on_foot
	foot_group.visible = on_foot
	exit_btn.text = "MASUK MOBIL" if on_foot else "KELUAR"

	active_touches.clear()
	_recompute_driving_state()
	_reset_joystick()
	run_touch_idx = -1
	player_sprint_changed.emit(false)


func set_interact_available(available: bool) -> void:
	if interact_btn != null:
		interact_btn.visible = is_on_foot and available


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			active_touches[t.index] = t.position
		else:
			active_touches.erase(t.index)

		if is_on_foot:
			_handle_foot_touch(t)
		else:
			_recompute_driving_state()

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		active_touches[d.index] = d.position
		if is_on_foot:
			_handle_foot_drag(d)
		else:
			_recompute_driving_state()


func _recompute_driving_state() -> void:
	var new_states: Dictionary = {
		"left": false, "right": false, "gas": false,
		"brake": false, "nos": false, "drift": false,
		"signal_left": false, "signal_right": false
	}

	for pos in active_touches.values():
		# Grown touch rects overlap at the borders; one touch activates only
		# the nearest control instead of e.g. NOS+brake together.
		var best_id := ""
		var best_dist := INF
		for id in touch_buttons.keys():
			var p: Panel = touch_buttons[id]["panel"]
			var rect := p.get_global_rect()
			if rect.grow(14.0).has_point(pos):
				var dist := rect.get_center().distance_squared_to(pos)
				if dist < best_dist:
					best_dist = dist
					best_id = id
		if best_id != "":
			new_states[best_id] = true

	for id in touch_buttons.keys():
		var data: Dictionary = touch_buttons[id]
		var now_p: bool = new_states[id]
		if data["pressed"] != now_p:
			data["pressed"] = now_p
			var p: Panel = data["panel"]
			p.add_theme_stylebox_override("panel", _make_glass_style(now_p, data["accent"], data["radius"], 0.52))

	# FIX SETIR: Godot 3D belok KIRI = +1.0, belok KANAN = -1.0
	if steer_left != new_states["left"] or steer_right != new_states["right"]:
		steer_left = new_states["left"]
		steer_right = new_states["right"]
		var sv: float = 0.0
		if steer_left: sv += 1.0
		if steer_right: sv -= 1.0
		steer_changed.emit(sv)
		_send_car_input(["steer_input"], ["set_steer"], [], sv)

	if gas_active != new_states["gas"]:
		gas_active = new_states["gas"]
		gas_changed.emit(gas_active)
		_send_car_input(["gas_input", "throttle_input", "is_gas"], ["set_gas", "set_throttle"], ["gas", "accelerate", "ui_up"], gas_active)

	if brake_active != new_states["brake"]:
		brake_active = new_states["brake"]
		brake_changed.emit(brake_active)
		_send_car_input(["brake_input", "is_braking"], ["set_brake"], ["brake", "ui_down"], brake_active)

	if nos_active != new_states["nos"]:
		nos_active = new_states["nos"]
		nos_changed.emit(nos_active)
		_send_car_input(["nos_input", "nitro_input", "is_nos"], ["set_nos", "set_nitro"], ["nos", "nitro"], nos_active)

	# Turn signals toggle on press edge, not while held.
	for sig_id in ["signal_left", "signal_right"]:
		var was: bool = _prev_signal_left if sig_id == "signal_left" else _prev_signal_right
		if new_states[sig_id] and not was:
			var car := get_tree().get_first_node_in_group("player_vehicle")
			if car != null and car.has_method("set_turn_signal"):
				car.call("set_turn_signal", -1 if sig_id == "signal_left" else 1)

	_prev_signal_left = new_states["signal_left"]
	_prev_signal_right = new_states["signal_right"]

	if drift_active != new_states["drift"]:
		drift_active = new_states["drift"]
		drift_changed.emit(drift_active)
		_send_car_input(["drift_input", "is_drifting"], ["set_drift", "set_handbrake"], ["drift", "handbrake"], drift_active)


func _handle_foot_touch(t: InputEventScreenTouch) -> void:
	if joy_base != null:
		var center: Vector2 = joy_base.global_position + joy_base.size * 0.5
		if t.pressed and joy_touch_idx == -1 and t.position.distance_to(center) <= joy_radius * 1.45:
			joy_touch_idx = t.index
			_update_joystick(t.position, center)
		elif not t.pressed and t.index == joy_touch_idx:
			_reset_joystick()

	if run_panel != null:
		if t.pressed and run_panel.get_global_rect().grow(10.0).has_point(t.position):
			run_touch_idx = t.index
			run_panel.add_theme_stylebox_override("panel", _make_glass_style(true, Color(1.0, 0.78, 0.24), 53, 0.54))
			player_sprint_changed.emit(true)
		elif not t.pressed and t.index == run_touch_idx:
			run_touch_idx = -1
			run_panel.add_theme_stylebox_override("panel", _make_glass_style(false, Color(1.0, 0.78, 0.24), 53, 0.54))
			player_sprint_changed.emit(false)

	if jump_panel != null and t.pressed and jump_panel.get_global_rect().grow(10.0).has_point(t.position):
		player_jump_pressed.emit()


func _handle_foot_drag(d: InputEventScreenDrag) -> void:
	if d.index == joy_touch_idx and joy_base != null:
		var center: Vector2 = joy_base.global_position + joy_base.size * 0.5
		_update_joystick(d.position, center)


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
