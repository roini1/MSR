extends CanvasLayer
## Madura Street Racing - HUD & Multi-Touch Controls (NFS Mobile Style - Godot 4.3)
## Mendukung tekan bersamaan: GAS + Belok + REM + NOS + DRIFT + tombol KELUAR/MENU aman.

signal menu_requested
signal exit_requested

var car: Node3D = null
var active_touches: Dictionary = {} # { touch_index: "left" | "right" | "gas" | "brake" | "nos" | "drift" }
var elapsed_time: float = 0.0
var _last_sys_tap_ms: int = 0

# UI Info
var info_panel: PanelContainer
var mode_label: Label
var time_label: Label
var pos_label: Label
var btn_menu: Button
var btn_exit: Button

# Tombol Kontrol Mengemudi (Lingkaran Kaca Transparan ala NFS Mobile)
var btn_left: Button
var btn_right: Button
var btn_gas: Button
var btn_brake: Button
var btn_nos: Button
var btn_drift: Button

# Speedometer Bar Bawah Tengah (Ala NFS Mobile)
var speedo_root: Control
var speed_label: Label
var gear_label: Label
var nos_bar: ProgressBar
var rpm_bar: ProgressBar

# Minimap GTA V (Kompak)
var minimap_frame: PanelContainer
var minimap: GTAMinimap


class GTAMinimap extends Control:
	var target_pos: Vector3 = Vector3.ZERO
	var target_yaw: float = 0.0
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
		var rx: float = dx * cos_a - dz * sin_a
		var rz: float = dx * sin_a + dz * cos_a
		return center + Vector2(rx * map_scale, rz * map_scale)

	func _draw_road_segment(p1: Vector3, p2: Vector3, width_m: float, col: Color, center: Vector2, map_scale: float, cos_a: float, sin_a: float, with_dash: bool = true) -> void:
		var a: Vector2 = _world_to_map(p1.x, p1.z, center, map_scale, cos_a, sin_a)
		var b: Vector2 = _world_to_map(p2.x, p2.z, center, map_scale, cos_a, sin_a)
		var px_w: float = maxf(width_m * map_scale, 3.0)
		draw_line(a, b, Color(0.06, 0.08, 0.11, 0.95), px_w + 3.0, true)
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
		var base_scale: float = 0.42 if is_sandbox else 0.28
		var zoom_factor: float = lerpf(1.0, 0.58, clampf(target_speed_kmh / 180.0, 0.0, 1.0))
		var map_scale: float = base_scale * zoom_factor
		var cos_a: float = cos(target_yaw)
		var sin_a: float = sin(target_yaw)

		if is_sandbox:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.05, 0.11, 0.17, 1.0))
			_draw_world_rect(0.0, -280.0, 1450.0, 1400.0, Color(0.11, 0.17, 0.13, 1.0), center, map_scale, cos_a, sin_a)
			var road_col: Color = Color(0.32, 0.35, 0.40, 1.0)
			for xr in [-280.0, 0.0, 280.0]:
				_draw_road_segment(Vector3(xr, 0.0, 110.0), Vector3(xr, 0.0, -750.0), 16.0, road_col, center, map_scale, cos_a, sin_a, true)
			for zr in [100.0, -180.0, -460.0, -740.0]:
				_draw_road_segment(Vector3(-290.0, 0.0, zr), Vector3(290.0, 0.0, zr), 16.0, road_col, center, map_scale, cos_a, sin_a, true)
			_draw_world_rect(140.0, -320.0, 110.0, 110.0, Color(0.24, 0.27, 0.32, 1.0), center, map_scale, cos_a, sin_a)
			draw_circle(_world_to_map(-42.0, -120.0, center, map_scale, cos_a, sin_a), 4.0, Color(0.15, 0.85, 0.48, 0.95))
			draw_circle(_world_to_map(34.0, -240.0, center, map_scale, cos_a, sin_a), 4.0, Color(0.95, 0.25, 0.22, 0.95))
		else:
			draw_rect(Rect2(Vector2.ZERO, sz), Color(0.04, 0.09, 0.16, 1.0))
			_draw_road_segment(Vector3(0.0, 0.0, 300.0), Vector3(0.0, 0.0, -5138.0), 30.0, Color(0.30, 0.34, 0.40, 1.0), center, map_scale, cos_a, sin_a, true)
			_draw_world_rect(0.0, 240.0, 42.0, 14.0, Color(0.14, 0.56, 0.95, 0.95), center, map_scale, cos_a, sin_a)
			for pz in [-2202.0, -2636.0]:
				_draw_world_rect(0.0, pz, 40.0, 10.0, Color(0.92, 0.20, 0.16, 0.95), center, map_scale, cos_a, sin_a)
			_draw_world_rect(0.0, -5048.0, 34.0, 12.0, Color(0.18, 0.92, 0.48, 0.95), center, map_scale, cos_a, sin_a)

		draw_circle(center, sz.x * 0.28, Color(1.0, 1.0, 1.0, 0.04))
		var arrow: PackedVector2Array = PackedVector2Array([
			center + Vector2(0.0, -7.5),
			center + Vector2(5.5, 5.5),
			center + Vector2(0.0, 2.5),
			center + Vector2(-5.5, 5.5),
		])
		draw_colored_polygon(arrow, Color(0.95, 0.98, 1.0, 1.0))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[3], arrow[0]]), Color(0.05, 0.45, 0.95, 0.95), 1.5, true)

		var north_dir: Vector2 = Vector2(sin_a, -cos_a)
		var n_pos: Vector2 = center + north_dir * (minf(sz.x, sz.y) * 0.42)
		draw_circle(n_pos, 7.5, Color(0.04, 0.06, 0.10, 0.9))
		var font: Font = ThemeDB.fallback_font
		if font != null:
			draw_string(font, n_pos + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 10, Color(1.0, 0.82, 0.28, 1.0))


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
	for btn in [btn_left, btn_right, btn_gas, btn_brake, btn_nos, btn_drift]:
		if btn != null:
			btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			btn.focus_mode = Control.FOCUS_NONE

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


func _create_round_button(text_val: String, diameter: float, font_sz: int, accent: Color) -> Button:
	var b: Button = Button.new()
	b.text = text_val
	b.custom_minimum_size = Vector2(diameter, diameter)
	b.size = Vector2(diameter, diameter)
	var r: int = int(diameter * 0.5)
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	b.add_theme_stylebox_override("normal", _make_stylebox(Color(1.0, 1.0, 1.0, 0.08), Color(accent.r, accent.g, accent.b, 0.48), r, 2))
	b.add_theme_stylebox_override("pressed", _make_stylebox(Color(accent.r, accent.g, accent.b, 0.42), Color(1.0, 1.0, 1.0, 0.95), r, 3))
	b.add_theme_stylebox_override("hover", _make_stylebox(Color(1.0, 1.0, 1.0, 0.14), Color(accent.r, accent.g, accent.b, 0.65), r, 2))
	return b


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# --- MINIMAP KIRI ATAS (Rapi & Tidak Menghalangi Tombol Setir) ---
	minimap_frame = PanelContainer.new()
	minimap_frame.anchor_left = 0.0
	minimap_frame.anchor_right = 0.0
	minimap_frame.anchor_top = 0.0
	minimap_frame.anchor_bottom = 0.0
	minimap_frame.offset_left = 20.0
	minimap_frame.offset_top = 16.0
	minimap_frame.offset_right = 152.0
	minimap_frame.offset_bottom = 148.0
	minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap_frame.add_theme_stylebox_override("panel", _make_stylebox(Color(0.03, 0.05, 0.09, 0.78), Color(1.0, 1.0, 1.0, 0.35), 14, 1))
	root.add_child(minimap_frame)

	minimap = GTAMinimap.new()
	minimap.custom_minimum_size = Vector2(124, 124)
	minimap_frame.add_child(minimap)

	# --- PANEL INFO RINGKAS DI SEBELAH MINIMAP ---
	info_panel = PanelContainer.new()
	info_panel.offset_left = 162.0
	info_panel.offset_top = 16.0
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_theme_stylebox_override("panel", _make_stylebox(Color(0.03, 0.05, 0.09, 0.50), Color(1.0, 1.0, 1.0, 0.22), 10, 1))
	root.add_child(info_panel)

	var info_vbox: VBoxContainer = VBoxContainer.new()
	info_vbox.add_theme_constant_override("separation", 1)
	info_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_child(info_vbox)

	mode_label = Label.new()
	mode_label.text = "SURAMADU"
	mode_label.add_theme_font_size_override("font_size", 14)
	info_vbox.add_child(mode_label)

	time_label = Label.new()
	time_label.text = "00:00.00"
	time_label.add_theme_font_size_override("font_size", 14)
	info_vbox.add_child(time_label)

	pos_label = Label.new()
	pos_label.text = "(0, 0)"
	pos_label.add_theme_font_size_override("font_size", 12)
	pos_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96, 0.85))
	info_vbox.add_child(pos_label)

	# --- TOMBOL MENU (KIRI ATAS DI BAWAH MINIMAP) ---
	btn_menu = Button.new()
	btn_menu.text = "‹ MENU"
	btn_menu.offset_left = 20.0
	btn_menu.offset_top = 158.0
	btn_menu.offset_right = 114.0
	btn_menu.offset_bottom = 194.0
	btn_menu.add_theme_font_size_override("font_size", 14)
	btn_menu.add_theme_stylebox_override("normal", _make_stylebox(Color(0.05, 0.08, 0.14, 0.60), Color(1.0, 1.0, 1.0, 0.35), 18, 1))
	btn_menu.pressed.connect(_on_menu_pressed)
	root.add_child(btn_menu)

	# --- TOMBOL KELUAR (KANAN ATAS) ---
	btn_exit = Button.new()
	btn_exit.text = "KELUAR"
	btn_exit.anchor_left = 1.0
	btn_exit.anchor_right = 1.0
	btn_exit.anchor_top = 0.0
	btn_exit.anchor_bottom = 0.0
	btn_exit.offset_left = -134.0
	btn_exit.offset_right = -20.0
	btn_exit.offset_top = 16.0
	btn_exit.offset_bottom = 58.0
	btn_exit.add_theme_font_size_override("font_size", 15)
	btn_exit.add_theme_stylebox_override("normal", _make_stylebox(Color(0.05, 0.08, 0.14, 0.62), Color(1.0, 1.0, 1.0, 0.45), 21, 1))
	btn_exit.add_theme_stylebox_override("pressed", _make_stylebox(Color(0.95, 0.45, 0.12, 0.85), Color.WHITE, 21, 2))
	btn_exit.pressed.connect(_on_exit_pressed)
	root.add_child(btn_exit)

	# --- KONTROL KIRI: 2 LINGKARAN KACA TRANSPARAN (<  >) ---
	var steer_root: Control = Control.new()
	steer_root.anchor_left = 0.0
	steer_root.anchor_right = 0.0
	steer_root.anchor_top = 1.0
	steer_root.anchor_bottom = 1.0
	steer_root.offset_left = 26.0
	steer_root.offset_top = -170.0
	steer_root.offset_right = 310.0
	steer_root.offset_bottom = -20.0
	steer_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(steer_root)

	btn_left = _create_round_button("‹", 126.0, 64, Color(1.0, 1.0, 1.0))
	btn_left.position = Vector2(0.0, 12.0)
	steer_root.add_child(btn_left)

	btn_right = _create_round_button("›", 126.0, 64, Color(1.0, 1.0, 1.0))
	btn_right.position = Vector2(146.0, 12.0)
	steer_root.add_child(btn_right)

	# --- KONTROL KANAN: LINGKARAN KACA TRANSPARAN (GAS, REM, DRIFT, NOS) ---
	var right_root: Control = Control.new()
	right_root.anchor_left = 1.0
	right_root.anchor_right = 1.0
	right_root.anchor_top = 1.0
	right_root.anchor_bottom = 1.0
	right_root.offset_left = -332.0
	right_root.offset_top = -258.0
	right_root.offset_right = -24.0
	right_root.offset_bottom = -18.0
	right_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(right_root)

	btn_gas = _create_round_button("GAS", 118.0, 20, Color(0.28, 0.92, 0.48))
	btn_gas.position = Vector2(186.0, 114.0)
	right_root.add_child(btn_gas)

	btn_nos = _create_round_button("NOS", 94.0, 18, Color(0.18, 0.85, 1.0))
	btn_nos.position = Vector2(198.0, 6.0)
	right_root.add_child(btn_nos)

	btn_brake = _create_round_button("REM", 92.0, 17, Color(1.0, 0.30, 0.28))
	btn_brake.position = Vector2(78.0, 134.0)
	right_root.add_child(btn_brake)

	btn_drift = _create_round_button("DRIFT", 82.0, 14, Color(0.88, 0.92, 1.0))
	btn_drift.position = Vector2(8.0, 48.0)
	right_root.add_child(btn_drift)

	# --- SPEEDOMETER BAR TIPIS ALA NFS MOBILE (TENGAH BAWAH) ---
	speedo_root = Control.new()
	speedo_root.anchor_left = 0.5
	speedo_root.anchor_right = 0.5
	speedo_root.anchor_top = 1.0
	speedo_root.anchor_bottom = 1.0
	speedo_root.offset_left = -165.0
	speedo_root.offset_right = 165.0
	speedo_root.offset_top = -78.0
	speedo_root.offset_bottom = -14.0
	speedo_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(speedo_root)

	var strip: Panel = Panel.new()
	strip.set_anchors_preset(Control.PRESET_FULL_RECT)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", _make_stylebox(Color(0.05, 0.08, 0.14, 0.52), Color(1.0, 1.0, 1.0, 0.24), 10, 1))
	speedo_root.add_child(strip)

	# Garis RPM tipis di atas strip
	rpm_bar = ProgressBar.new()
	rpm_bar.offset_left = 10.0
	rpm_bar.offset_right = 320.0
	rpm_bar.offset_top = 3.0
	rpm_bar.offset_bottom = 7.0
	rpm_bar.min_value = 0.0
	rpm_bar.max_value = 100.0
	rpm_bar.show_percentage = false
	rpm_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rpm_bar.add_theme_stylebox_override("background", _make_stylebox(Color(1.0, 1.0, 1.0, 0.10), Color.TRANSPARENT, 2, 0))
	rpm_bar.add_theme_stylebox_override("fill", _make_stylebox(Color(1.0, 0.28, 0.20, 0.92), Color.TRANSPARENT, 2, 0))
	speedo_root.add_child(rpm_bar)

	# Angka Gigi (kiri angka kecepatan)
	gear_label = Label.new()
	gear_label.text = "N"
	gear_label.offset_left = 86.0
	gear_label.offset_right = 122.0
	gear_label.offset_top = 12.0
	gear_label.offset_bottom = 48.0
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gear_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gear_label.add_theme_font_size_override("font_size", 26)
	gear_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95, 0.82))
	speedo_root.add_child(gear_label)

	# Angka Kecepatan Besar 3 Digit (072)
	speed_label = Label.new()
	speed_label.text = "000"
	speed_label.offset_left = 128.0
	speed_label.offset_right = 232.0
	speed_label.offset_top = 8.0
	speed_label.offset_bottom = 50.0
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	speed_label.add_theme_font_size_override("font_size", 36)
	speed_label.add_theme_color_override("font_color", Color.WHITE)
	speedo_root.add_child(speed_label)

	# Satuan kecil di kanan angka
	var unit_lbl: Label = Label.new()
	unit_lbl.text = "KM/H"
	unit_lbl.offset_left = 234.0
	unit_lbl.offset_right = 286.0
	unit_lbl.offset_top = 24.0
	unit_lbl.offset_bottom = 46.0
	unit_lbl.add_theme_font_size_override("font_size", 11)
	unit_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96, 0.72))
	speedo_root.add_child(unit_lbl)

	# Bar NOS Cyan di bagian bawah strip
	nos_bar = ProgressBar.new()
	nos_bar.offset_left = 10.0
	nos_bar.offset_right = 320.0
	nos_bar.offset_top = 51.0
	nos_bar.offset_bottom = 60.0
	nos_bar.min_value = 0.0
	nos_bar.max_value = 100.0
	nos_bar.value = 100.0
	nos_bar.show_percentage = false
	nos_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nos_bar.add_theme_stylebox_override("background", _make_stylebox(Color(1.0, 1.0, 1.0, 0.14), Color.TRANSPARENT, 4, 0))
	nos_bar.add_theme_stylebox_override("fill", _make_stylebox(Color(0.10, 0.86, 1.0, 0.95), Color.TRANSPARENT, 4, 0))
	speedo_root.add_child(nos_bar)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			if btn_exit != null and btn_exit.visible and btn_exit.get_global_rect().grow(10.0).has_point(touch.position):
				_on_exit_pressed()
				get_viewport().set_input_as_handled()
				return
			if btn_menu != null and btn_menu.visible and btn_menu.get_global_rect().grow(10.0).has_point(touch.position):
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
	_set_btn_highlight(btn_left, "left" in vals, 126.0, Color(1.0, 1.0, 1.0))
	_set_btn_highlight(btn_right, "right" in vals, 126.0, Color(1.0, 1.0, 1.0))
	_set_btn_highlight(btn_gas, "gas" in vals, 118.0, Color(0.28, 0.92, 0.48))
	_set_btn_highlight(btn_nos, "nos" in vals, 94.0, Color(0.18, 0.85, 1.0))
	_set_btn_highlight(btn_brake, "brake" in vals, 92.0, Color(1.0, 0.30, 0.28))
	_set_btn_highlight(btn_drift, "drift" in vals, 82.0, Color(0.88, 0.92, 1.0))


func _set_btn_highlight(btn: Button, active: bool, diameter: float, col: Color) -> void:
	if btn == null:
		return
	var r: int = int(diameter * 0.5)
	var bg: Color = Color(col.r, col.g, col.b, 0.42) if active else Color(1.0, 1.0, 1.0, 0.08)
	var border_col: Color = Color(1.0, 1.0, 1.0, 0.95) if active else Color(col.r, col.g, col.b, 0.48)
	btn.add_theme_stylebox_override("normal", _make_stylebox(bg, border_col, r, 3 if active else 2))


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
	time_label.text = "%02d:%05.2f" % [mins, secs]
	mode_label.text = "MADURA" if _is_sandbox_mode() else "SURAMADU"

	if car == null:
		_find_player_car()
		return

	var p: Vector3 = car.global_position
	pos_label.text = "(%d, %d)" % [int(p.x), int(p.z)]

	var kmh: float = 0.0
	if car.has_method("get_speed_kmh"):
		kmh = float(car.call("get_speed_kmh"))
	speed_label.text = "%03d" % int(round(kmh))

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
	gear_label.text = gear

	var rpm_pct: float = clampf(fmod(kmh, 45.0) / 45.0 * 100.0, 12.0, 100.0) if kmh > 2.0 else 8.0
	rpm_bar.value = rpm_pct

	var nitro_val = car.get("nitro")
	if nitro_val != null:
		nos_bar.value = float(nitro_val)

	if minimap != null:
		minimap.update_player(p, car.rotation.y, kmh, _is_sandbox_mode())


func _can_trigger_sys_btn() -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _last_sys_tap_ms < 250:
		return false
	_last_sys_tap_ms = now
	return true


func _on_menu_pressed() -> void:
	if not _can_trigger_sys_btn():
		return
	active_touches.clear()
	_apply_touch_inputs()
	emit_signal("menu_requested")
	if ResourceLoader.exists("res://scenes/main_menu.tscn"):
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_exit_pressed() -> void:
	if not _can_trigger_sys_btn():
		return
	active_touches.clear()
	_apply_touch_inputs()
	if car != null and car.has_method("stop_for_exit"):
		car.call("stop_for_exit")
	emit_signal("exit_requested")
