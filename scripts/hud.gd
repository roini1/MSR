extends CanvasLayer
## Madura Street Racing - HUD, Multi-Touch Controller & GTA V Style Minimap (Godot 4.3)
## Mendukung tekan bersamaan: GAS + Belok + REM + NOS + DRIFT + tombol KELUAR/MENU aman.

signal menu_requested
signal exit_requested

var car: Node3D = null
var active_touches: Dictionary = {} # { touch_index: "left" | "right" | "gas" | "brake" | "nos" | "drift" }
var elapsed_time: float = 0.0

# UI Info
var info_panel: PanelContainer
var mode_label: Label
var time_label: Label
var pos_label: Label
var btn_menu: Button
var btn_exit: Button

# Tombol Kontrol Mengemudi
var btn_left: Button
var btn_right: Button
var btn_gas: Button
var btn_brake: Button
var btn_nos: Button
var btn_drift: Button

# Speedometer
var speedo_panel: PanelContainer
var speed_label: Label
var gear_label: Label
var nos_bar: ProgressBar
var rpm_bar: ProgressBar

# Minimap GTA V
var minimap_frame: PanelContainer
var minimap: GTAMinimap


class GTAMinimap extends Control:
	var target_pos: Vector3 = Vector3.ZERO
	var target_yaw: float = 0.0 # radians
	var target_speed_kmh: float = 0.0
	var is_sandbox: bool = false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true

	func update_player(pos: Vector3, yaw: float, speed_kmh: float, sandbox_mode: bool) -> void:
		target_pos = pos
		target_yaw = yaw
		target_speed_kmh = speed_kmh
		is_sandbox = sandbox_mode
		queue_redraw()

	func _world_to_map(wx: float, wz: float, center: Vector2, map_scale: float, cos_a: float, sin_a: float) -> Vector2:
		var dx: float = wx - target_pos.x
		var dz: float = wz - target_pos.z
		# Rotasi agar arah depan mobil (-Z) selalu menghadap atas layar
		var rx: float = dx * cos_a - dz * sin_a
		var rz: float = dx * sin_a + dz * cos_a
		return center + Vector2(rx * map_scale, rz * map_scale)

	func _draw_road_segment(p1: Vector3, p2: Vector3, width_m: float, col: Color, center: Vector2, map_scale: float, cos_a: float, sin_a: float, with_dash: bool = true) -> void:
		var a: Vector2 = _world_to_map(p1.x, p1.z, center, map_scale, cos_a, sin_a)
		var b: Vector2 = _world_to_map(p2.x, p2.z, center, map_scale, cos_a, sin_a)
		var px_w: float = maxf(width_m * map_scale, 3.0)
		# Border trotoar / tepi jalan
		draw_line(a, b, Color(0.06, 0.08, 0.11, 0.95), px_w + 3.0, true)
		# Aspal utama
		draw_line(a, b, col, px_w, true)
		if with_dash:
			var diff: Vector2 = b - a
			var dist: float = diff.length()
			if dist > 4.0:
				var dir: Vector2 = diff / dist
				var step: float = maxf(18.0 * map_scale, 6.0)
				var d: float = 0.0
				while d < dist:
					var d_end: float = minf(d + step * 0.48, dist)
					draw_line(a + dir * d, a + dir * d_end, Color(0.86, 0.88, 0.92, 0.55), 1.0, true)
					d += step

	func _draw_world_rect(wx: float, wz: float, w_m: float, l_m: float, col: Color, center: Vector2, map_scale: float, cos_a: float, sin_a: float) -> void:
		var hw: float = w_m * 0.5
		var hl: float = l_m * 0.5
		var pts: PackedVector2Array = PackedVector2Array([
			_world_to_map(wx - hw, wz - hl, center, map_scale, cos_a, sin_a),
			_world_to_map(wx + hw, wz - hl, center, map_scale, cos_a, sin_a),
			_world_to_map(wx + hw, wz + hl, center, map_scale, cos_a, sin_a),
			_world_to_map(wx - hw, wz + hl, center, map_scale, cos_a, sin_a),
		])
		draw_colored_polygon(pts, col)

	func _draw() -> void:
		var sz: Vector2 = size
		var center: Vector2 = sz * 0.5
		# Zoom-out halus saat kecepatan naik (gaya GTA V)
		var base_scale: float = 0.44 if is_sandbox else 0.30
		var zoom_factor: float = lerpf(1.0, 0.58, clampf(target_speed_kmh / 180.0, 0.0, 1.0))
		var map_scale: float = base_scale * zoom_factor

		var cos_a: float = cos(target_yaw)
		var sin_a: float = sin(target_yaw)

		# 1. Background Laut / Daratan
		if is_sandbox:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.11, 0.17, 1.0))
			# Pulau daratan Madura
			_draw_world_rect(0.0, -280.0, 1450.0, 1400.0, Color(0.11, 0.17, 0.13, 1.0), center, map_scale, cos_a, sin_a)
			# Area sawah hijau gelap
			var plots: Array[Vector2] = [
				Vector2(-140.0, 40.0), Vector2(140.0, 40.0),
				Vector2(-140.0, -320.0), Vector2(140.0, -320.0),
				Vector2(-140.0, -600.0), Vector2(140.0, -600.0)
			]
			for pl in plots:
				_draw_world_rect(pl.x, pl.y, 142.0, 104.0, Color(0.10, 0.22, 0.14, 0.92), center, map_scale, cos_a, sin_a)

			# Drift Plaza
			_draw_world_rect(140.0, -320.0, 110.0, 110.0, Color(0.24, 0.27, 0.32, 1.0), center, map_scale, cos_a, sin_a)

			# Jaringan Jalan Utama Madura Sandbox
			var road_col: Color = Color(0.32, 0.35, 0.40, 1.0)
			for xr in [-280.0, 0.0, 280.0]:
				_draw_road_segment(Vector3(xr, 0.0, 110.0), Vector3(xr, 0.0, -750.0), 16.0, road_col, center, map_scale, cos_a, sin_a, true)
			for zr in [100.0, -180.0, -460.0, -740.0]:
				_draw_road_segment(Vector3(-290.0, 0.0, zr), Vector3(290.0, 0.0, zr), 16.0, road_col, center, map_scale, cos_a, sin_a, true)

			# Landmark ikon: Masjid (hijau), SPBU (merah), Warung (oranye)
			var mosque_p: Vector2 = _world_to_map(-42.0, -120.0, center, map_scale, cos_a, sin_a)
			draw_circle(mosque_p, 4.5, Color(0.15, 0.85, 0.48, 0.95))
			var spbu_p: Vector2 = _world_to_map(34.0, -240.0, center, map_scale, cos_a, sin_a)
			draw_circle(spbu_p, 4.5, Color(0.95, 0.25, 0.22, 0.95))
			for wp in [Vector2(-18.0, -35.0), Vector2(18.0, -195.0)]:
				var war_p: Vector2 = _world_to_map(wp.x, wp.y, center, map_scale, cos_a, sin_a)
				draw_circle(war_p, 3.2, Color(1.0, 0.65, 0.18, 0.95))
		else:
			# Mode Jembatan Suramadu: laut gelap + dek jembatan panjang
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.09, 0.16, 1.0))
			_draw_road_segment(Vector3(0.0, 0.0, 220.0), Vector3(0.0, 0.0, -3980.0), 30.0, Color(0.30, 0.34, 0.40, 1.0), center, map_scale, cos_a, sin_a, true)
			# Gerbang Tol
			_draw_world_rect(0.0, 120.0, 42.0, 14.0, Color(0.14, 0.56, 0.95, 0.95), center, map_scale, cos_a, sin_a)
			# 2 Menara Pylon Suramadu (titik merah)
			for pz in [-1150.0, -2150.0]:
				_draw_world_rect(0.0, pz, 40.0, 10.0, Color(0.92, 0.20, 0.16, 0.95), center, map_scale, cos_a, sin_a)
			# Garis Finish Madura
			_draw_world_rect(0.0, -3900.0, 34.0, 12.0, Color(0.18, 0.92, 0.48, 0.95), center, map_scale, cos_a, sin_a)

		# 2. Penanda Grid Radar halus
		draw_circle(center, sz.x * 0.28, Color(1.0, 1.0, 1.0, 0.04))

		# 3. Ikon Mobil Pemain (Panah Chevron putih-biru ala GTA V di tengah)
		var arrow: PackedVector2Array = PackedVector2Array([
			center + Vector2(0.0, -8.5),
			center + Vector2(6.5, 6.5),
			center + Vector2(0.0, 3.0),
			center + Vector2(-6.5, 6.5),
		])
		draw_colored_polygon(arrow, Color(0.95, 0.98, 1.0, 1.0))
		var outline: PackedVector2Array = PackedVector2Array([
			arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]
		])
		draw_polyline(outline, Color(0.05, 0.42, 0.92, 0.95), 1.6, true)

		# 4. Kompas Utara ("N") berputar mengikuti tepi minimap
		var north_dir: Vector2 = Vector2(sin_a, -cos_a)
		var radius_n: float = minf(sz.x, sz.y) * 0.43
		var n_pos: Vector2 = center + north_dir * radius_n
		draw_circle(n_pos, 8.5, Color(0.04, 0.06, 0.10, 0.92))
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, n_pos + Vector2(-4.5, 4.5), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 11, Color(1.0, 0.82, 0.28, 1.0))


func _ready() -> void:
	layer = 10
	_build_ui()
	_setup_multitouch_buttons()
	call_deferred("_find_player_car")


func _find_player_car() -> void:
	car = get_tree().get_first_node_in_group("player_vehicle") as Node3D


func _is_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


func _setup_multitouch_buttons() -> void:
	# Matikan mouse_filter HANYA pada tombol kontrol mengemudi agar multi-touch jalan
	for btn in [btn_left, btn_right, btn_gas, btn_brake, btn_nos, btn_drift]:
		if btn != null:
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.focus_mode = Control.FOCUS_NONE

	# Pastikan MENU dan KELUAR tetap aktif menerima klik/touch
	for sys_btn in [btn_menu, btn_exit]:
		if sys_btn != null:
			sys_btn.mouse_filter = Control.MOUSE_FILTER_STOP
			sys_btn.focus_mode = Control.FOCUS_NONE


func _make_stylebox(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func _create_drive_button(text_val: String, base_color: Color, size_vec: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = text_val
	b.custom_minimum_size = size_vec
	b.size = size_vec
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override("normal", _make_stylebox(Color(base_color.r, base_color.g, base_color.b, 0.42), base_color, 14, 2))
	b.add_theme_stylebox_override("pressed", _make_stylebox(Color(base_color.r, base_color.g, base_color.b, 0.85), Color.WHITE, 14, 3))
	b.add_theme_stylebox_override("hover", _make_stylebox(Color(base_color.r, base_color.g, base_color.b, 0.52), base_color, 14, 2))
	return b


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- PANEL INFO KIRI ATAS ---
	info_panel = PanelContainer.new()
	info_panel.position = Vector2(20, 16)
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_theme_stylebox_override("panel", _make_stylebox(Color(0.05, 0.08, 0.14, 0.65), Color(0.35, 0.55, 0.85, 0.55), 10, 1))
	root.add_child(info_panel)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 2)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_child(info_vbox)

	mode_label = Label.new()
	mode_label.text = "MODE: MENGEMUDI"
	mode_label.add_theme_font_size_override("font_size", 16)
	info_vbox.add_child(mode_label)

	time_label = Label.new()
	time_label.text = "TIME: 00:00.00"
	time_label.add_theme_font_size_override("font_size", 15)
	info_vbox.add_child(time_label)

	pos_label = Label.new()
	pos_label.text = "POS: (0, 0)"
	pos_label.add_theme_font_size_override("font_size", 15)
	info_vbox.add_child(pos_label)

	# --- TOMBOL MENU (KIRI ATAS DI BAWAH INFO) ---
	btn_menu = Button.new()
	btn_menu.text = "◀ MENU"
	btn_menu.position = Vector2(20, 108)
	btn_menu.custom_minimum_size = Vector2(118, 42)
	btn_menu.size = Vector2(118, 42)
	btn_menu.add_theme_font_size_override("font_size", 16)
	btn_menu.add_theme_stylebox_override("normal", _make_stylebox(Color(0.08, 0.12, 0.20, 0.78), Color(0.55, 0.72, 0.95, 0.7), 10, 1))
	btn_menu.pressed.connect(_on_menu_pressed)
	root.add_child(btn_menu)

	# --- TOMBOL KELUAR (KANAN ATAS) ---
	btn_exit = Button.new()
	btn_exit.text = "KELUAR"
	btn_exit.anchor_left = 1.0
	btn_exit.anchor_right = 1.0
	btn_exit.anchor_top = 0.0
	btn_exit.anchor_bottom = 0.0
	btn_exit.offset_left = -150.0
	btn_exit.offset_right = -20.0
	btn_exit.offset_top = 18.0
	btn_exit.offset_bottom = 66.0
	btn_exit.add_theme_font_size_override("font_size", 18)
	btn_exit.add_theme_stylebox_override("normal", _make_stylebox(Color(0.85, 0.45, 0.10, 0.85), Color(1.0, 0.78, 0.42), 12, 2))
	btn_exit.add_theme_stylebox_override("pressed", _make_stylebox(Color(1.0, 0.58, 0.18, 0.98), Color.WHITE, 12, 3))
	btn_exit.pressed.connect(_on_exit_pressed)
	root.add_child(btn_exit)

	# --- MINIMAP GTA V (KIRI BAWAH DI ATAS TOMBOL SETIR) ---
	minimap_frame = PanelContainer.new()
	minimap_frame.anchor_left = 0.0
	minimap_frame.anchor_right = 0.0
	minimap_frame.anchor_top = 1.0
	minimap_frame.anchor_bottom = 1.0
	minimap_frame.offset_left = 24.0
	minimap_frame.offset_right = 196.0
	minimap_frame.offset_top = -312.0
	minimap_frame.offset_bottom = -140.0
	minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_frame.add_theme_stylebox_override("panel", _make_stylebox(Color(0.03, 0.05, 0.09, 0.88), Color(0.58, 0.76, 0.98, 0.85), 14, 2))
	root.add_child(minimap_frame)

	minimap = GTAMinimap.new()
	minimap.custom_minimum_size = Vector2(164, 164)
	minimap_frame.add_child(minimap)

	# --- TOMBOL KIRI & KANAN (BAWAH KIRI) ---
	var steer_hbox: HBoxContainer = HBoxContainer.new()
	steer_hbox.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	steer_hbox.position = Vector2(26, -124)
	steer_hbox.add_theme_constant_override("separation", 16)
	steer_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(steer_hbox)

	btn_left = _create_drive_button("◀", Color(0.32, 0.56, 0.96), Vector2(100, 92))
	btn_right = _create_drive_button("▶", Color(0.32, 0.56, 0.96), Vector2(100, 92))
	steer_hbox.add_child(btn_left)
	steer_hbox.add_child(btn_right)

	# --- TOMBOL KANAN (GAS, REM, NOS, DRIFT) ---
	var right_container: Control = Control.new()
	right_container.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	right_container.position = Vector2(-360, -210)
	right_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_container)

	btn_gas = _create_drive_button("GAS", Color(0.18, 0.82, 0.36), Vector2(108, 162))
	btn_gas.position = Vector2(228, 18)
	right_container.add_child(btn_gas)

	btn_brake = _create_drive_button("REM", Color(0.90, 0.22, 0.22), Vector2(96, 86))
	btn_brake.position = Vector2(118, 94)
	right_container.add_child(btn_brake)

	btn_nos = _create_drive_button("NOS", Color(0.18, 0.68, 0.98), Vector2(96, 62))
	btn_nos.position = Vector2(118, 18)
	right_container.add_child(btn_nos)

	btn_drift = _create_drive_button("DRIFT", Color(0.72, 0.28, 0.92), Vector2(100, 86))
	btn_drift.position = Vector2(4, 94)
	right_container.add_child(btn_drift)

	# --- SPEEDOMETER BAWAH TENGAH ---
	speedo_panel = PanelContainer.new()
	speedo_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	speedo_panel.position = Vector2(-105, -138)
	speedo_panel.custom_minimum_size = Vector2(210, 122)
	speedo_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_theme_stylebox_override("panel", _make_stylebox(Color(0.04, 0.06, 0.11, 0.78), Color(0.95, 0.68, 0.18, 0.85), 18, 2))
	root.add_child(speedo_panel)

	var s_vbox: VBoxContainer = VBoxContainer.new()
	s_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	s_vbox.add_theme_constant_override("separation", 4)
	s_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_panel.add_child(s_vbox)

	rpm_bar = ProgressBar.new()
	rpm_bar.min_value = 0.0
	rpm_bar.max_value = 100.0
	rpm_bar.show_percentage = false
	rpm_bar.custom_minimum_size = Vector2(170, 8)
	rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rpm_bar.add_theme_stylebox_override("fill", _make_stylebox(Color(0.98, 0.36, 0.14), Color.TRANSPARENT, 4, 0))
	s_vbox.add_child(rpm_bar)

	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.add_theme_font_size_override("font_size", 32)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	s_vbox.add_child(speed_label)

	gear_label = Label.new()
	gear_label.text = "GEAR N"
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_label.add_theme_font_size_override("font_size", 16)
	gear_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32))
	s_vbox.add_child(gear_label)

	nos_bar = ProgressBar.new()
	nos_bar.min_value = 0.0
	nos_bar.max_value = 100.0
	nos_bar.value = 100.0
	nos_bar.show_percentage = false
	nos_bar.custom_minimum_size = Vector2(170, 10)
	nos_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nos_bar.add_theme_stylebox_override("fill", _make_stylebox(Color(0.18, 0.78, 1.0), Color.TRANSPARENT, 4, 0))
	s_vbox.add_child(nos_bar)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			# Tangkap sentuhan tombol KELUAR & MENU secara langsung agar 100% responsif
			if btn_exit != null and btn_exit.visible and btn_exit.get_global_rect().grow(8.0).has_point(touch.position):
				_on_exit_pressed()
				get_viewport().set_input_as_handled()
				return
			if btn_menu != null and btn_menu.visible and btn_menu.get_global_rect().grow(8.0).has_point(touch.position):
				_on_menu_pressed()
				get_viewport().set_input_as_handled()
				return

			var action: String = _get_button_action_at(touch.position)
			if action != "":
				active_touches[touch.index] = action
		else:
			active_touches.erase(touch.index)
		_apply_touch_inputs()

	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if active_touches.has(drag.index):
			var action: String = _get_button_action_at(drag.position)
			if action != "":
				active_touches[drag.index] = action
			else:
				active_touches.erase(drag.index)
			_apply_touch_inputs()


func _get_button_action_at(pos: Vector2) -> String:
	if btn_left != null and btn_left.visible and btn_left.get_global_rect().grow(10.0).has_point(pos):
		return "left"
	if btn_right != null and btn_right.visible and btn_right.get_global_rect().grow(10.0).has_point(pos):
		return "right"
	if btn_gas != null and btn_gas.visible and btn_gas.get_global_rect().grow(10.0).has_point(pos):
		return "gas"
	if btn_brake != null and btn_brake.visible and btn_brake.get_global_rect().grow(10.0).has_point(pos):
		return "brake"
	if btn_nos != null and btn_nos.visible and btn_nos.get_global_rect().grow(10.0).has_point(pos):
		return "nos"
	if btn_drift != null and btn_drift.visible and btn_drift.get_global_rect().grow(10.0).has_point(pos):
		return "drift"
	return ""


func _update_button_visuals(vals: Array) -> void:
	_set_btn_highlight(btn_left, "left" in vals, Color(0.32, 0.56, 0.96))
	_set_btn_highlight(btn_right, "right" in vals, Color(0.32, 0.56, 0.96))
	_set_btn_highlight(btn_gas, "gas" in vals, Color(0.18, 0.82, 0.36))
	_set_btn_highlight(btn_brake, "brake" in vals, Color(0.90, 0.22, 0.22))
	_set_btn_highlight(btn_nos, "nos" in vals, Color(0.18, 0.68, 0.98))
	_set_btn_highlight(btn_drift, "drift" in vals, Color(0.72, 0.28, 0.92))


func _set_btn_highlight(btn: Button, active: bool, col: Color) -> void:
	if btn == null:
		return
	var alpha: float = 0.86 if active else 0.42
	var border_col: Color = Color.WHITE if active else col
	btn.add_theme_stylebox_override("normal", _make_stylebox(Color(col.r, col.g, col.b, alpha), border_col, 14, 3 if active else 2))


func _apply_touch_inputs() -> void:
	if car == null:
		_find_player_car()
	var vals: Array = active_touches.values()
	_update_button_visuals(vals)

	if car == null:
		return

	var steer: float = 0.0
	if "left" in vals:
		steer += 1.0
	if "right" in vals:
		steer -= 1.0

	car.set("steer_input", steer)
	car.set("throttle_input", 1.0 if "gas" in vals else 0.0)
	car.set("brake_input", 1.0 if "brake" in vals else 0.0)
	car.set("nitro_input", "nos" in vals)
	car.set("drift_input", "drift" in vals)


func _process(delta: float) -> void:
	elapsed_time += delta
	var mins: int = int(elapsed_time) / 60
	var secs: float = fmod(elapsed_time, 60.0)
	time_label.text = "TIME: %02d:%05.2f" % [mins, secs]

	if car == null:
		_find_player_car()
		return

	var p: Vector3 = car.global_position
	pos_label.text = "POS: (%d, %d)" % [int(p.x), int(p.z)]

	var kmh: float = 0.0
	if car.has_method("get_speed_kmh"):
		kmh = float(car.call("get_speed_kmh"))
	speed_label.text = "%d KM/H" % int(round(kmh))

	var gear: String = "N"
	if kmh > 1.0:
		if kmh < 45.0:
			gear = "1"
		elif kmh < 85.0:
			gear = "2"
		elif kmh < 130.0:
			gear = "3"
		elif kmh < 175.0:
			gear = "4"
		else:
			gear = "5"
	gear_label.text = "GEAR " + gear

	var rpm_pct: float = clampf(fmod(kmh, 45.0) / 45.0 * 100.0, 12.0, 100.0) if kmh > 2.0 else 8.0
	rpm_bar.value = rpm_pct

	var nitro_val = car.get("nitro")
	if nitro_val != null:
		nos_bar.value = float(nitro_val)

	if minimap != null:
		minimap.update_player(p, car.rotation.y, kmh, _is_sandbox_mode())


func _on_menu_pressed() -> void:
	active_touches.clear()
	_apply_touch_inputs()
	emit_signal("menu_requested")
	if ResourceLoader.exists("res://scenes/main_menu.tscn"):
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_exit_pressed() -> void:
	active_touches.clear()
	_apply_touch_inputs()
	if car != null and car.has_method("stop_for_exit"):
		car.call("stop_for_exit")
	emit_signal("exit_requested")
