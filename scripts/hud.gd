extends CanvasLayer

var car: Node3D
var pos_label: Label
var lap_label: Label
var time_label: Label
var speed_label: Label
var gear_label: Label
var nitro_bar: ProgressBar
var map_canvas: Control
var map_title: Label
var speedo_canvas: Control

var start_time := 0.0
var is_sandbox := false
var active_touches: Dictionary = {}
var touch_zones: Array[Dictionary] = []

var current_speed := 0.0
var current_rpm := 0.0 # 0.0 sampai 1.0 (0 - 8000 RPM)
var current_gear := 1

func _ready() -> void:
	car = get_parent().get_node_or_null("PlayerCar")
	if get_node_or_null("/root/GameState") != null:
		is_sandbox = get_node("/root/GameState").selected_mode == "sandbox"
	start_time = Time.get_ticks_msec() / 1000.0
	_build_ui()

func _make_panel_style(bg: Color, border: Color, radius := 16, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	return s

func _build_ui() -> void:
	_build_race_info_panel()
	_build_menu_button()
	_build_minimap()
	_build_speedometer_and_controls()
	_build_steering_controls()

func _build_race_info_panel() -> void:
	var panel := Panel.new()
	panel.offset_left = 28
	panel.offset_top = 24
	panel.offset_right = 290
	panel.offset_bottom = 160
	panel.add_theme_stylebox_override("panel", _make_panel_style(
		Color(0.05, 0.08, 0.14, 0.72),
		Color(0.20, 0.65, 0.92, 0.55),
		14, 2
	))
	add_child(panel)

	var accent := ColorRect.new()
	accent.color = Color(0.18, 0.72, 0.98, 0.95)
	accent.position = Vector2(0, 14)
	accent.size = Vector2(4, 108)
	panel.add_child(accent)

	pos_label = Label.new()
	pos_label.text = "POS: 2 / 4" if not is_sandbox else "MODE: SANDBOX"
	pos_label.add_theme_font_size_override("font_size", 24)
	pos_label.add_theme_color_override("font_color", Color(0.98, 0.80, 0.28))
	pos_label.position = Vector2(20, 14)
	panel.add_child(pos_label)

	lap_label = Label.new()
	lap_label.text = "LAP: 1 / 3" if not is_sandbox else "PULAU MADURA"
	lap_label.add_theme_font_size_override("font_size", 20)
	lap_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
	lap_label.position = Vector2(20, 52)
	panel.add_child(lap_label)

	time_label = Label.new()
	time_label.text = "TIME: 00:00.00"
	time_label.add_theme_font_size_override("font_size", 19)
	time_label.add_theme_color_override("font_color", Color(0.65, 0.80, 0.96))
	time_label.position = Vector2(20, 90)
	panel.add_child(time_label)

func _build_menu_button() -> void:
	var btn := Button.new()
	btn.text = "◀ MENU"
	btn.offset_left = 28
	btn.offset_top = 172
	btn.offset_right = 152
	btn.offset_bottom = 216
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.08, 0.12, 0.20, 0.78), Color(0.32, 0.72, 0.96, 0.65), 10, 2))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.14, 0.22, 0.34, 0.88), Color(0.45, 0.82, 1.0, 0.9), 10, 2))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.06, 0.10, 0.16, 0.9), Color(0.45, 0.82, 1.0, 1.0), 10, 2))
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
	btn.pressed.connect(func():
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	add_child(btn)

func _build_minimap() -> void:
	var panel := Panel.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -244
	panel.offset_top = 24
	panel.offset_right = -28
	panel.offset_bottom = 240
	panel.clip_contents = true
	panel.add_theme_stylebox_override("panel", _make_panel_style(
		Color(0.05, 0.08, 0.13, 0.88),
		Color(0.22, 0.74, 0.98, 0.85),
		108, 4
	))
	add_child(panel)

	map_canvas = Control.new()
	map_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	map_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(map_canvas)
	map_canvas.draw.connect(_draw_gta_minimap)

	map_title = Label.new()
	map_title.text = "Pulau Madura" if is_sandbox else "Suramadu Bridge"
	map_title.add_theme_font_size_override("font_size", 12)
	map_title.add_theme_color_override("font_color", Color(0.82, 0.92, 1.0, 0.9))
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.anchor_top = 1.0
	map_title.anchor_bottom = 1.0
	map_title.offset_top = -26
	map_title.offset_right = 216
	panel.add_child(map_title)

func _build_speedometer_and_controls() -> void:
	var speed_panel := Control.new()
	speed_panel.anchor_left = 1.0
	speed_panel.anchor_right = 1.0
	speed_panel.anchor_top = 1.0
	speed_panel.anchor_bottom = 1.0
	speed_panel.offset_left = -276
	speed_panel.offset_top = -276
	speed_panel.offset_right = -20
	speed_panel.offset_bottom = -20
	speed_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(speed_panel)

	speedo_canvas = Control.new()
	speedo_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	speedo_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_panel.add_child(speedo_canvas)
	speedo_canvas.draw.connect(_draw_racing_speedo)

	gear_label = Label.new()
	gear_label.text = "G1"
	gear_label.add_theme_font_size_override("font_size", 28)
	gear_label.add_theme_color_override("font_color", Color(0.98, 0.78, 0.22))
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_label.position = Vector2(0, 62)
	gear_label.size = Vector2(256, 36)
	speed_panel.add_child(gear_label)

	speed_label = Label.new()
	speed_label.text = "0"
	speed_label.add_theme_font_size_override("font_size", 50)
	speed_label.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.position = Vector2(0, 134)
	speed_label.size = Vector2(256, 56)
	speed_panel.add_child(speed_label)

	var kmh_lbl := Label.new()
	kmh_lbl.text = "KM/H"
	kmh_lbl.add_theme_font_size_override("font_size", 13)
	kmh_lbl.add_theme_color_override("font_color", Color(0.55, 0.80, 0.98))
	kmh_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kmh_lbl.position = Vector2(0, 184)
	kmh_lbl.size = Vector2(256, 20)
	speed_panel.add_child(kmh_lbl)

	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.show_percentage = false
	nitro_bar.size = Vector2(116, 10)
	nitro_bar.position = Vector2(70, 210)

	var n_bg := StyleBoxFlat.new()
	n_bg.bg_color = Color(0.10, 0.14, 0.22, 0.9)
	n_bg.set_corner_radius_all(5)
	nitro_bar.add_theme_stylebox_override("background", n_bg)

	var n_fill := StyleBoxFlat.new()
	n_fill.bg_color = Color(0.18, 0.78, 1.0, 1.0)
	n_fill.set_corner_radius_all(5)
	nitro_bar.add_theme_stylebox_override("fill", n_fill)
	speed_panel.add_child(nitro_bar)

	_make_touch_btn("gas", "GAS", Vector2(-406, -264), Vector2(114, 108), 1.0, 1.0, Color(0.12, 0.62, 0.36, 0.72), Color(0.32, 0.92, 0.58, 0.9))
	_make_touch_btn("brake", "REM", Vector2(-406, -140), Vector2(114, 102), 1.0, 1.0, Color(0.76, 0.18, 0.22, 0.72), Color(1.0, 0.42, 0.42, 0.9))
	_make_touch_btn("nitro", "NOS", Vector2(-536, -140), Vector2(114, 102), 1.0, 1.0, Color(0.12, 0.52, 0.88, 0.72), Color(0.40, 0.85, 1.0, 0.95))

func _build_steering_controls() -> void:
	_make_touch_btn("left", "◀", Vector2(32, -168), Vector2(132, 126), 0.0, 1.0, Color(0.12, 0.18, 0.28, 0.72), Color(0.40, 0.76, 1.0, 0.85))
	_make_touch_btn("right", "▶", Vector2(184, -168), Vector2(132, 126), 0.0, 1.0, Color(0.12, 0.18, 0.28, 0.72), Color(0.40, 0.76, 1.0, 0.85))

func _make_touch_btn(action: String, text: String, pos: Vector2, sz: Vector2, ax: float, ay: float, bg_col: Color, border_col: Color) -> void:
	var panel := Panel.new()
	panel.anchor_left = ax
	panel.anchor_right = ax
	panel.anchor_top = ay
	panel.anchor_bottom = ay
	panel.offset_left = pos.x
	panel.offset_top = pos.y
	panel.offset_right = pos.x + sz.x
	panel.offset_bottom = pos.y + sz.y
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style := _make_panel_style(bg_col, border_col, 20, 3)
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(lbl)

	add_child(panel)
	touch_zones.append({
		"action": action,
		"node": panel,
		"style": style,
		"base_color": bg_col,
		"base_border": border_col
	})

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			active_touches[event.index] = event.position
		else:
			active_touches.erase(event.index)
		_apply_touches()
	elif event is InputEventScreenDrag:
		active_touches[event.index] = event.position
		_apply_touches()

func _apply_touches() -> void:
	if not car:
		return
	var pressed := {"left": false, "right": false, "gas": false, "brake": false, "nitro": false}
	for pos in active_touches.values():
		for zone in touch_zones:
			var rect: Rect2 = zone["node"].get_global_rect()
			if rect.has_point(pos):
				pressed[zone["action"]] = true

	for zone in touch_zones:
		var is_down: bool = pressed[zone["action"]]
		var col: Color = zone["base_color"]
		var b_col: Color = zone["base_border"]
		zone["style"].bg_color = col.lightened(0.28) if is_down else col
		zone["style"].border_color = Color(1.0, 1.0, 1.0, 1.0) if is_down else b_col

	car.steer_input = (1.0 if pressed["left"] else 0.0) - (1.0 if pressed["right"] else 0.0)
	car.throttle_input = 1.0 if pressed["gas"] else 0.0
	car.brake_input = 1.0 if pressed["brake"] else 0.0
	car.drift_input = pressed["brake"]
	car.nitro_input = pressed["nitro"]

func _process(delta: float) -> void:
	var curr_time := (Time.get_ticks_msec() / 1000.0) - start_time
	var mins := int(curr_time / 60.0)
	var secs := int(curr_time) % 60
	var ms := int((curr_time - int(curr_time)) * 100.0)
	time_label.text = "TIME: %02d:%02d.%02d" % [mins, secs, ms]

	if car and car.has_method("get_speed_kmh"):
		var target_speed := float(car.get_speed_kmh())
		current_speed = lerpf(current_speed, target_speed, clampf(delta * 10.0, 0.0, 1.0))
		current_gear = clampi(int(current_speed / 45.0) + 1, 1, 6)

		var gear_min := float(current_gear - 1) * 45.0
		var target_rpm := clampf((current_speed - gear_min) / 45.0, 0.12, 1.0)
		if target_speed < 2.0:
			target_rpm = 0.08
		current_rpm = lerpf(current_rpm, target_rpm, clampf(delta * 9.0, 0.0, 1.0))

		speed_label.text = str(int(round(current_speed)))
		nitro_bar.value = car.nitro
		gear_label.text = "G%d" % current_gear

	if speedo_canvas:
		speedo_canvas.queue_redraw()
	if map_canvas:
		map_canvas.queue_redraw()

func _world_to_radar(world_xz: Vector2, car_xz: Vector2, car_yaw: float, map_scale: float, center: Vector2) -> Vector2:
	var rel := world_xz - car_xz
	# Putar koordinat dunia relatif terhadap arah hadap mobil (GTA heading-up)
	var cos_a := cos(car_yaw)
	var sin_a := sin(car_yaw)
	var rx := rel.x * cos_a - rel.y * sin_a
	var rz := rel.x * sin_a + rel.y * cos_a
	return center + Vector2(rx, -rz) * map_scale

func _draw_gta_minimap() -> void:
	if not car or not map_canvas:
		return

	var c := Vector2(108.0, 108.0)
	var r := 102.0
	var map_scale := 0.28 # 1 meter dunia = 0.28 px di radar
	var car_xz := Vector2(car.global_position.x, car.global_position.z)
	var car_yaw := car.global_transform.basis.get_euler().y

	# Latar laut/area luar radar
	map_canvas.draw_circle(c, r, Color(0.06, 0.14, 0.22, 0.96))

	if is_sandbox:
		# Grid jalan kota / Pulau Madura ala GTA yang ikut bergerak & berputar
		var step := 60.0
		var base_x := floorf(car_xz.x / step) * step
		var base_z := floorf(car_xz.y / step) * step
		for i in range(-6, 7):
			var gx := base_x + float(i) * step
			var p1 := _world_to_radar(Vector2(gx, base_z - step * 6.0), car_xz, car_yaw, map_scale, c)
			var p2 := _world_to_radar(Vector2(gx, base_z + step * 6.0), car_xz, car_yaw, map_scale, c)
			map_canvas.draw_line(p1, p2, Color(0.28, 0.36, 0.44, 0.85), 5.0)
		for j in range(-6, 7):
			var gz := base_z + float(j) * step
			var q1 := _world_to_radar(Vector2(base_x - step * 6.0, gz), car_xz, car_yaw, map_scale, c)
			var q2 := _world_to_radar(Vector2(base_x + step * 6.0, gz), car_xz, car_yaw, map_scale, c)
			map_canvas.draw_line(q1, q2, Color(0.28, 0.36, 0.44, 0.85), 5.0)
	else:
		# Jalan Jembatan Suramadu (lebar 24m, panjang 2400m dari z = -1200 sampai +1200)
		var w_half := 14.0
		var road_pts := PackedVector2Array([
			_world_to_radar(Vector2(-w_half, -1200.0), car_xz, car_yaw, map_scale, c),
			_world_to_radar(Vector2(w_half, -1200.0), car_xz, car_yaw, map_scale, c),
			_world_to_radar(Vector2(w_half, 1200.0), car_xz, car_yaw, map_scale, c),
			_world_to_radar(Vector2(-w_half, 1200.0), car_xz, car_yaw, map_scale, c),
		])
		map_canvas.draw_polygon(road_pts, PackedColorArray([
			Color(0.32, 0.36, 0.42, 0.95),
			Color(0.32, 0.36, 0.42, 0.95),
			Color(0.32, 0.36, 0.42, 0.95),
			Color(0.32, 0.36, 0.42, 0.95)
		]))

		# Garis tepi jembatan putih tipis
		var left_a := _world_to_radar(Vector2(-w_half, -1200.0), car_xz, car_yaw, map_scale, c)
		var left_b := _world_to_radar(Vector2(-w_half, 1200.0), car_xz, car_yaw, map_scale, c)
		var right_a := _world_to_radar(Vector2(w_half, -1200.0), car_xz, car_yaw, map_scale, c)
		var right_b := _world_to_radar(Vector2(w_half, 1200.0), car_xz, car_yaw, map_scale, c)
		map_canvas.draw_line(left_a, left_b, Color(0.82, 0.88, 0.94, 0.9), 2.0)
		map_canvas.draw_line(right_a, right_b, Color(0.82, 0.88, 0.94, 0.9), 2.0)

		# Titik Start (kuning) & Finish (merah) dijepit di tepi radar jika jauh
		var start_p := _world_to_radar(Vector2(0.0, -1100.0), car_xz, car_yaw, map_scale, c)
		if start_p.distance_to(c) > r - 10.0:
			start_p = c + (start_p - c).normalized() * (r - 10.0)
		map_canvas.draw_circle(start_p, 5.5, Color(0.98, 0.82, 0.22, 0.95))

		var finish_p := _world_to_radar(Vector2(0.0, 1100.0), car_xz, car_yaw, map_scale, c)
		if finish_p.distance_to(c) > r - 10.0:
			finish_p = c + (finish_p - c).normalized() * (r - 10.0)
		map_canvas.draw_circle(finish_p, 6.5, Color(1.0, 0.24, 0.22, 1.0))

	# Indikator Utara (N) berputar di tepi radar
	var north_dir := _world_to_radar(car_xz + Vector2(0.0, 100.0), car_xz, car_yaw, 1.0, Vector2.ZERO).normalized()
	var n_pos := c + north_dir * (r - 12.0)
	map_canvas.draw_circle(n_pos, 9.0, Color(0.05, 0.08, 0.14, 0.95))
	map_canvas.draw_circle(n_pos, 7.0, Color(0.96, 0.28, 0.24, 0.95))

	# Ikon panah pemain (selalu di tengah menghadap ke atas ala GTA)
	var arrow := PackedVector2Array([
		c + Vector2(0.0, -11.0),
		c + Vector2(-8.0, 9.0),
		c + Vector2(0.0, 4.0),
		c + Vector2(8.0, 9.0)
	])
	map_canvas.draw_polygon(arrow, PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.20, 0.85, 1.0, 1.0),
		Color(0.12, 0.58, 0.92, 1.0),
		Color(0.20, 0.85, 1.0, 1.0)
	]))

	# Ring bingkai radar luar
	map_canvas.draw_arc(c, r, 0.0, TAU, 64, Color(0.20, 0.72, 0.98, 0.85), 3.0)

func _draw_racing_speedo() -> void:
	var c := Vector2(128.0, 128.0)
	var r := 112.0

	speedo_canvas.draw_circle(c, r + 8.0, Color(0.03, 0.05, 0.09, 0.88))
	speedo_canvas.draw_arc(c, r + 8.0, 0.0, TAU, 64, Color(0.20, 0.65, 0.92, 0.65), 3.0)

	var start_ang := deg_to_rad(135.0)
	var sweep := deg_to_rad(270.0)
	var redline_ratio := 0.78

	speedo_canvas.draw_arc(c, r - 6.0, start_ang, start_ang + sweep * redline_ratio, 48, Color(0.18, 0.25, 0.36, 0.9), 10.0)
	speedo_canvas.draw_arc(c, r - 6.0, start_ang + sweep * redline_ratio, start_ang + sweep, 18, Color(0.95, 0.18, 0.18, 0.85), 10.0)

	var active_ang := start_ang + sweep * current_rpm
	var active_col := Color(0.18, 0.82, 1.0, 1.0) if current_rpm < redline_ratio else Color(1.0, 0.22, 0.18, 1.0)
	speedo_canvas.draw_arc(c, r - 6.0, start_ang, active_ang, 48, active_col, 10.0)

	for i in range(17):
		var t := float(i) / 16.0
		var ang := start_ang + sweep * t
		var dir := Vector2(cos(ang), sin(ang))
		var is_major := (i % 2 == 0)
		var inner_r := r - (22.0 if is_major else 15.0)
		var tick_col := Color(1.0, 0.25, 0.25, 0.95) if t >= redline_ratio else Color(0.88, 0.94, 1.0, 0.85 if is_major else 0.45)
		speedo_canvas.draw_line(c + dir * inner_r, c + dir * (r - 1.0), tick_col, 3.0 if is_major else 1.5)

	var shift_on := current_rpm > 0.85 and (Time.get_ticks_msec() / 80) % 2 == 0
	var shift_col := Color(1.0, 0.18, 0.14, 1.0) if shift_on else Color(0.25, 0.08, 0.08, 0.7)
	speedo_canvas.draw_circle(Vector2(c.x, 38.0), 6.0, shift_col)

	var needle_dir := Vector2(cos(active_ang), sin(active_ang))
	var needle_perp := Vector2(-needle_dir.y, needle_dir.x)
	var tip := c + needle_dir * (r - 18.0)
	var base1 := c - needle_dir * 16.0 + needle_perp * 4.5
	var base2 := c - needle_dir * 16.0 - needle_perp * 4.5
	speedo_canvas.draw_polygon(PackedVector2Array([tip, base1, base2]), PackedColorArray([
		Color(1.0, 0.24, 0.18, 1.0),
		Color(0.85, 0.12, 0.12, 0.95),
		Color(0.85, 0.12, 0.12, 0.95)
	]))
	speedo_canvas.draw_circle(c, 11.0, Color(0.14, 0.18, 0.26, 1.0))
	speedo_canvas.draw_circle(c, 6.0, Color(0.98, 0.80, 0.24, 1.0))
