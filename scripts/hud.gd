extends CanvasLayer

var car: Node = null
var is_sandbox: bool = false
var race_time: float = 0.0
var is_map_expanded: bool = false

# UI References
var info_title_lbl: Label
var info_sub_lbl: Label
var timer_lbl: Label
var dist_lbl: Label
var minimap_btn: Control
var full_map_overlay: Control
var full_map_canvas: Control
var speedo_canvas: Control
var gas_btn: Button
var rem_btn: Button
var nos_btn: Button
var left_btn: Button
var right_btn: Button

# Koordinat dunia (sinkron dengan suramadu_builder.gd)
const SURABAYA_START_Z: float = 1600.0
const BRIDGE_START_Z: float = 200.0
const BRIDGE_END_Z: float = -3400.0
const MADURA_END_Z: float = -5000.0
const FINISH_Z: float = -3350.0
const PYLON_Z_LIST: Array[float] = [-900.0, -1600.0, -2300.0]

const SANDBOX_X_ROADS: Array[float] = [-280.0, 0.0, 280.0]
const SANDBOX_Z_ROADS: Array[float] = [100.0, -180.0, -460.0, -740.0]

const MENU_SCENE_PATHS: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/menu.tscn",
	"res://main_menu.tscn"
]

func _ready() -> void:
	layer = 10
	_detect_mode()
	_find_car()
	_build_info_panel()
	_build_minimap()
	_build_full_map_overlay()
	_build_touch_controls()
	_build_speedometer()

func _detect_mode() -> void:
	is_sandbox = false
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			if "sandbox" in m or "madura" in m:
				is_sandbox = true

func _find_car() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	car = _search_car_recursive(root)

func _search_car_recursive(node: Node) -> Node:
	if node is VehicleBody3D:
		return node
	for child in node.get_children():
		var found: Node = _search_car_recursive(child)
		if found != null:
			return found
	return null

func _make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb

func _build_info_panel() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(215, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.10, 0.18, 0.80), Color(0.28, 0.62, 0.95, 0.85), 10, 2))
	add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	info_title_lbl = Label.new()
	info_title_lbl.text = "MODE: SANDBOX" if is_sandbox else "JEMBATAN SURAMADU"
	info_title_lbl.add_theme_font_size_override("font_size", 18)
	info_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	vbox.add_child(info_title_lbl)

	info_sub_lbl = Label.new()
	info_sub_lbl.text = "PULAU MADURA" if is_sandbox else "SURABAYA → MADURA"
	info_sub_lbl.add_theme_font_size_override("font_size", 14)
	info_sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	vbox.add_child(info_sub_lbl)

	timer_lbl = Label.new()
	timer_lbl.text = "TIME: 00:00.00"
	timer_lbl.add_theme_font_size_override("font_size", 14)
	timer_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	vbox.add_child(timer_lbl)

	dist_lbl = Label.new()
	dist_lbl.text = "AREA: KOTA & PLAZA" if is_sandbox else "FINIS: 3.35 km"
	dist_lbl.add_theme_font_size_override("font_size", 13)
	dist_lbl.add_theme_color_override("font_color", Color(0.50, 0.85, 1.0))
	vbox.add_child(dist_lbl)

	var menu_btn: Button = Button.new()
	menu_btn.text = "◀ MENU"
	menu_btn.position = Vector2(18, 128)
	menu_btn.custom_minimum_size = Vector2(108, 38)
	menu_btn.add_theme_font_size_override("font_size", 14)
	menu_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.06, 0.12, 0.22, 0.85), Color(0.35, 0.68, 1.0, 0.8), 8, 2))
	menu_btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.14, 0.28, 0.48, 0.95), Color(0.55, 0.82, 1.0, 1.0), 8, 2))
	menu_btn.pressed.connect(_on_menu_pressed)
	add_child(menu_btn)

func _on_menu_pressed() -> void:
	for p in MENU_SCENE_PATHS:
		if ResourceLoader.exists(p):
			get_tree().change_scene_to_file(p)
			return
	get_tree().reload_current_scene()

func _build_minimap() -> void:
	minimap_btn = Control.new()
	minimap_btn.anchor_left = 1.0
	minimap_btn.anchor_right = 1.0
	minimap_btn.anchor_top = 0.0
	minimap_btn.anchor_bottom = 0.0
	minimap_btn.offset_left = -182
	minimap_btn.offset_right = -18
	minimap_btn.offset_top = 16
	minimap_btn.offset_bottom = 180
	minimap_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap_btn.draw.connect(_draw_minimap)
	minimap_btn.gui_input.connect(_on_minimap_input)
	add_child(minimap_btn)

func _on_minimap_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or \
	   (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		_toggle_full_map(true)

func _build_full_map_overlay() -> void:
	full_map_overlay = Control.new()
	full_map_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	full_map_overlay.visible = false
	full_map_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(full_map_overlay)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.07, 0.80)
	dim.gui_input.connect(_on_full_map_bg_input)
	full_map_overlay.add_child(dim)

	var card: Panel = Panel.new()
	card.anchor_left = 0.12
	card.anchor_right = 0.88
	card.anchor_top = 0.08
	card.anchor_bottom = 0.92
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.08, 0.16, 0.96), Color(0.32, 0.72, 1.0, 0.95), 16, 3))
	full_map_overlay.add_child(card)

	var title: Label = Label.new()
	title.text = "PETA PULAU MADURA (SANDBOX)" if is_sandbox else "PETA SURABAYA ↔ JEMBATAN SURAMADU ↔ MADURA"
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 12
	title.offset_bottom = 44
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	card.add_child(title)

	var close_btn: Button = Button.new()
	close_btn.text = "✕ TUTUP"
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.offset_left = -124
	close_btn.offset_right = -16
	close_btn.offset_top = 10
	close_btn.offset_bottom = 48
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.68, 0.14, 0.16, 0.95), Color(1.0, 0.45, 0.45, 0.95), 8, 2))
	close_btn.pressed.connect(func(): _toggle_full_map(false))
	card.add_child(close_btn)

	full_map_canvas = Control.new()
	full_map_canvas.anchor_left = 0.03
	full_map_canvas.anchor_right = 0.97
	full_map_canvas.anchor_top = 0.13
	full_map_canvas.anchor_bottom = 0.94
	full_map_canvas.clip_contents = true
	full_map_canvas.draw.connect(_draw_full_map)
	full_map_canvas.gui_input.connect(_on_full_map_bg_input)
	card.add_child(full_map_canvas)

func _on_full_map_bg_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or \
	   (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		_toggle_full_map(false)

func _toggle_full_map(open: bool) -> void:
	is_map_expanded = open
	if full_map_overlay != null:
		full_map_overlay.visible = open
	if open and full_map_canvas != null:
		full_map_canvas.queue_redraw()

func _make_touch_btn(text_val: String, bg: Color, border: Color, font_sz: int = 20) -> Button:
	var btn: Button = Button.new()
	btn.text = text_val
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 16, 3))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.lightened(0.22), Color.WHITE, 16, 3))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.10), border, 16, 3))
	return btn

func _build_touch_controls() -> void:
	# Tombol kemudi kiri & kanan (bawah kiri)
	left_btn = _make_touch_btn("◀", Color(0.10, 0.22, 0.36, 0.72), Color(0.38, 0.72, 1.0, 0.85), 28)
	left_btn.anchor_left = 0.0
	left_btn.anchor_top = 1.0
	left_btn.anchor_bottom = 1.0
	left_btn.offset_left = 24
	left_btn.offset_right = 122
	left_btn.offset_top = -124
	left_btn.offset_bottom = -28
	add_child(left_btn)

	right_btn = _make_touch_btn("▶", Color(0.10, 0.22, 0.36, 0.72), Color(0.38, 0.72, 1.0, 0.85), 28)
	right_btn.anchor_left = 0.0
	right_btn.anchor_top = 1.0
	right_btn.anchor_bottom = 1.0
	right_btn.offset_left = 138
	right_btn.offset_right = 236
	right_btn.offset_top = -124
	right_btn.offset_bottom = -28
	add_child(right_btn)

	# Tombol GAS, REM, NOS (bawah kanan, sebelah kiri speedometer)
	gas_btn = _make_touch_btn("GAS", Color(0.12, 0.62, 0.36, 0.84), Color(0.45, 0.96, 0.66, 0.92), 20)
	gas_btn.anchor_left = 1.0
	gas_btn.anchor_right = 1.0
	gas_btn.anchor_top = 1.0
	gas_btn.anchor_bottom = 1.0
	gas_btn.offset_left = -310
	gas_btn.offset_right = -214
	gas_btn.offset_top = -224
	gas_btn.offset_bottom = -132
	add_child(gas_btn)

	rem_btn = _make_touch_btn("REM", Color(0.76, 0.18, 0.20, 0.84), Color(1.0, 0.48, 0.48, 0.92), 20)
	rem_btn.anchor_left = 1.0
	rem_btn.anchor_right = 1.0
	rem_btn.anchor_top = 1.0
	rem_btn.anchor_bottom = 1.0
	rem_btn.offset_left = -310
	rem_btn.offset_right = -214
	rem_btn.offset_top = -118
	rem_btn.offset_bottom = -26
	add_child(rem_btn)

	nos_btn = _make_touch_btn("NOS", Color(0.12, 0.44, 0.82, 0.86), Color(0.45, 0.82, 1.0, 0.95), 20)
	nos_btn.anchor_left = 1.0
	nos_btn.anchor_right = 1.0
	nos_btn.anchor_top = 1.0
	nos_btn.anchor_bottom = 1.0
	nos_btn.offset_left = -418
	nos_btn.offset_right = -324
	nos_btn.offset_top = -118
	nos_btn.offset_bottom = -26
	add_child(nos_btn)

	left_btn.button_down.connect(func(): _set_car_prop("steer_input", 1.0))
	left_btn.button_up.connect(func(): _set_car_prop("steer_input", 0.0))
	right_btn.button_down.connect(func(): _set_car_prop("steer_input", -1.0))
	right_btn.button_up.connect(func(): _set_car_prop("steer_input", 0.0))

	gas_btn.button_down.connect(func(): _set_car_prop("throttle_input", 1.0))
	gas_btn.button_up.connect(func(): _set_car_prop("throttle_input", 0.0))
	rem_btn.button_down.connect(func(): _set_car_prop("brake_input", 1.0))
	rem_btn.button_up.connect(func(): _set_car_prop("brake_input", 0.0))
	nos_btn.button_down.connect(func(): _set_car_prop("nitro_input", true))
	nos_btn.button_up.connect(func(): _set_car_prop("nitro_input", false))

func _set_car_prop(prop: String, val) -> void:
	if car != null and is_instance_valid(car):
		car.set(prop, val)

func _build_speedometer() -> void:
	speedo_canvas = Control.new()
	speedo_canvas.anchor_left = 1.0
	speedo_canvas.anchor_right = 1.0
	speedo_canvas.anchor_top = 1.0
	speedo_canvas.anchor_bottom = 1.0
	speedo_canvas.offset_left = -196
	speedo_canvas.offset_right = -16
	speedo_canvas.offset_top = -196
	speedo_canvas.offset_bottom = -16
	speedo_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_canvas.draw.connect(_draw_speedometer)
	add_child(speedo_canvas)

func _process(delta: float) -> void:
	if car == null or not is_instance_valid(car):
		_find_car()

	race_time += delta
	var mins: int = int(race_time / 60.0)
	var secs: float = fmod(race_time, 60.0)
	if timer_lbl != null:
		timer_lbl.text = "TIME: %02d:%05.2f" % [mins, secs]

	if car != null and is_instance_valid(car) and dist_lbl != null:
		if is_sandbox:
			var p: Vector3 = (car as Node3D).global_position
			if p.x > 80.0 and p.z < -260.0 and p.z > -380.0:
				dist_lbl.text = "AREA: DRIFT PLAZA"
			else:
				dist_lbl.text = "POS: (%d, %d)" % [int(p.x), int(p.z)]
		else:
			var d_finish: float = maxf(0.0, (car as Node3D).global_position.z - FINISH_Z)
			if d_finish >= 1000.0:
				dist_lbl.text = "FINIS: %.2f km" % (d_finish / 1000.0)
			else:
				dist_lbl.text = "FINIS: %d m" % int(d_finish)

	if minimap_btn != null:
		minimap_btn.queue_redraw()
	if is_map_expanded and full_map_canvas != null:
		full_map_canvas.queue_redraw()
	if speedo_canvas != null:
		speedo_canvas.queue_redraw()

func _draw_player_arrow(canvas: Control, center: Vector2, angle: float, size_f: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -size_f * 1.25).rotated(angle),
		center + Vector2(size_f * 0.85, size_f * 0.95).rotated(angle),
		center + Vector2(0.0, size_f * 0.42).rotated(angle),
		center + Vector2(-size_f * 0.85, size_f * 0.95).rotated(angle)
	])
	canvas.draw_colored_polygon(pts, Color(0.28, 0.86, 1.0))

func _draw_minimap() -> void:
	var size_v: Vector2 = minimap_btn.size
	var center: Vector2 = size_v * 0.5
	var radius: float = minf(size_v.x, size_v.y) * 0.5 - 3.0

	minimap_btn.draw_circle(center, radius, Color(0.03, 0.08, 0.16, 0.90))
	minimap_btn.draw_arc(center, radius, 0.0, TAU, 56, Color(0.32, 0.72, 1.0, 0.95), 3.0)

	if car == null or not is_instance_valid(car):
		return

	var car_pos: Vector3 = (car as Node3D).global_position
	var car_yaw: float = (car as Node3D).rotation.y
	var scale_px: float = 0.22 if is_sandbox else 0.06

	var to_map = func(w: Vector3) -> Vector2:
		var rel: Vector2 = Vector2(w.x - car_pos.x, w.z - car_pos.z) * scale_px
		return center + rel.rotated(car_yaw)

	var clamp_in = func(pt: Vector2, pad: float) -> Vector2:
		var d: Vector2 = pt - center
		var max_r: float = radius - pad
		if d.length() > max_r:
			return center + d.normalized() * max_r
		return pt

	if is_sandbox:
		for xr in SANDBOX_X_ROADS:
			var p1: Vector2 = clamp_in.call(to_map.call(Vector3(xr, 0.0, 110.0)), 6.0)
			var p2: Vector2 = clamp_in.call(to_map.call(Vector3(xr, 0.0, -750.0)), 6.0)
			minimap_btn.draw_line(p1, p2, Color(0.72, 0.78, 0.86, 0.85), 4.0)
		for zr in SANDBOX_Z_ROADS:
			var p1: Vector2 = clamp_in.call(to_map.call(Vector3(-290.0, 0.0, zr)), 6.0)
			var p2: Vector2 = clamp_in.call(to_map.call(Vector3(290.0, 0.0, zr)), 6.0)
			minimap_btn.draw_line(p1, p2, Color(0.72, 0.78, 0.86, 0.85), 4.0)
	else:
		# Pulau Surabaya -> Jembatan Suramadu -> Pulau Madura
		var s_a: Vector2 = clamp_in.call(to_map.call(Vector3(0.0, 0.0, SURABAYA_START_Z)), 6.0)
		var b_a: Vector2 = clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_START_Z)), 6.0)
		var b_b: Vector2 = clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_END_Z)), 6.0)
		var m_b: Vector2 = clamp_in.call(to_map.call(Vector3(0.0, 0.0, MADURA_END_Z)), 6.0)

		minimap_btn.draw_line(s_a, b_a, Color(0.24, 0.58, 0.34, 0.90), 9.0)
		minimap_btn.draw_line(b_a, b_b, Color(0.88, 0.90, 0.95, 0.95), 5.0)
		minimap_btn.draw_line(b_b, m_b, Color(0.24, 0.58, 0.34, 0.90), 9.0)

		# Pin titik merah FINISH (selalu terlihat di tepi lingkaran jika jauh)
		var f_pt: Vector2 = clamp_in.call(to_map.call(Vector3(0.0, 0.0, FINISH_Z)), 8.0)
		minimap_btn.draw_circle(f_pt, 5.5, Color(1.0, 0.22, 0.22))

	_draw_player_arrow(minimap_btn, center, 0.0, 7.5)

	# Hint kecil untuk buka peta besar
	var font: Font = ThemeDB.fallback_font
	if font != null:
		minimap_btn.draw_string(font, Vector2(center.x - 42, size_v.y - 12), "TAP: PETA", HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Color(0.75, 0.90, 1.0, 0.9))

func _draw_full_map() -> void:
	var sz: Vector2 = full_map_canvas.size
	var font: Font = ThemeDB.fallback_font
	full_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.06, 0.13, 1.0))

	if is_sandbox:
		# Peta penuh jaringan jalan Pulau Madura Sandbox
		var margin: float = 42.0
		var map_rect: Rect2 = Rect2(margin, margin, sz.x - margin * 2.0, sz.y - margin * 2.0)
		full_map_canvas.draw_rect(map_rect, Color(0.11, 0.18, 0.12, 0.95))

		var to_full_sb = func(wx: float, wz: float) -> Vector2:
			var nx: float = (wx - (-360.0)) / 720.0
			var nz: float = (wz - 180.0) / (-1000.0)
			return Vector2(map_rect.position.x + nx * map_rect.size.x, map_rect.position.y + nz * map_rect.size.y)

		# Drift Plaza
		var dp1: Vector2 = to_full_sb.call(85.0, -265.0)
		var dp2: Vector2 = to_full_sb.call(195.0, -375.0)
		full_map_canvas.draw_rect(Rect2(dp1, dp2 - dp1), Color(0.28, 0.34, 0.42, 0.95))
		if font != null:
			full_map_canvas.draw_string(font, Vector2(dp1.x, dp1.y - 6), "DRIFT PLAZA", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.35))

		for xr in SANDBOX_X_ROADS:
			full_map_canvas.draw_line(to_full_sb.call(xr, 110.0), to_full_sb.call(xr, -750.0), Color(0.80, 0.84, 0.90), 8.0)
		for zr in SANDBOX_Z_ROADS:
			full_map_canvas.draw_line(to_full_sb.call(-290.0, zr), to_full_sb.call(290.0, zr), Color(0.80, 0.84, 0.90), 8.0)

		if car != null and is_instance_valid(car):
			var p: Vector3 = (car as Node3D).global_position
			_draw_player_arrow(full_map_canvas, to_full_sb.call(p.x, p.z), -(car as Node3D).rotation.y, 11.0)
	else:
		# Peta horizontal seluruh koridor Surabaya -> Suramadu -> Madura
		var mid_y: float = sz.y * 0.52
		var pad_x: float = 44.0
		var usable_w: float = sz.x - pad_x * 2.0

		var z_to_x = func(wz: float) -> float:
			var t: float = (SURABAYA_START_Z - wz) / (SURABAYA_START_Z - MADURA_END_Z)
			return pad_x + clampf(t, 0.0, 1.0) * usable_w

		var s_x0: float = z_to_x.call(SURABAYA_START_Z)
		var b_x0: float = z_to_x.call(BRIDGE_START_Z)
		var b_x1: float = z_to_x.call(BRIDGE_END_Z)
		var m_x1: float = z_to_x.call(MADURA_END_Z)

		# Daratan Pulau Surabaya (kiri) & Pulau Madura (kanan)
		full_map_canvas.draw_rect(Rect2(s_x0, mid_y - 95.0, b_x0 - s_x0, 190.0), Color(0.16, 0.38, 0.22, 0.95))
		full_map_canvas.draw_rect(Rect2(b_x1, mid_y - 95.0, m_x1 - b_x1, 190.0), Color(0.16, 0.38, 0.22, 0.95))

		# Garis jalan & bentang jembatan
		full_map_canvas.draw_line(Vector2(s_x0, mid_y), Vector2(m_x1, mid_y), Color(0.88, 0.92, 0.98), 10.0)
		full_map_canvas.draw_line(Vector2(b_x0, mid_y), Vector2(b_x1, mid_y), Color(0.95, 0.30, 0.25), 4.0)

		# Tanda 3 menara pylon Suramadu
		for pz in PYLON_Z_LIST:
			var px: float = z_to_x.call(pz)
			full_map_canvas.draw_line(Vector2(px, mid_y - 26.0), Vector2(px, mid_y + 26.0), Color(1.0, 0.85, 0.35), 4.0)

		# Pin titik FINISH
		var fx: float = z_to_x.call(FINISH_Z)
		full_map_canvas.draw_circle(Vector2(fx, mid_y), 9.0, Color(1.0, 0.20, 0.20))

		if font != null:
			full_map_canvas.draw_string(font, Vector2((s_x0 + b_x0) * 0.5 - 46, mid_y - 106), "SURABAYA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.70, 1.0, 0.78))
			full_map_canvas.draw_string(font, Vector2((b_x0 + b_x1) * 0.5 - 78, mid_y - 42), "JEMBATAN SURAMADU", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.88, 0.42))
			full_map_canvas.draw_string(font, Vector2((b_x1 + m_x1) * 0.5 - 56, mid_y - 106), "PULAU MADURA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.70, 1.0, 0.78))
			full_map_canvas.draw_string(font, Vector2(fx - 26, mid_y + 34), "FINISH", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.42, 0.42))

		if car != null and is_instance_valid(car):
			var p: Vector3 = (car as Node3D).global_position
			var cx: float = z_to_x.call(p.z)
			var cy: float = mid_y + clampf(p.x * 0.08, -70.0, 70.0)
			_draw_player_arrow(full_map_canvas, Vector2(cx, cy), PI * 0.5 - (car as Node3D).rotation.y, 11.0)

func _draw_speedometer() -> void:
	var sz: Vector2 = speedo_canvas.size
	var center: Vector2 = sz * 0.5
	var radius: float = minf(sz.x, sz.y) * 0.5 - 4.0

	var speed_kmh: float = 0.0
	var nitro_pct: float = 1.0
	if car != null and is_instance_valid(car):
		if car.has_method("get_speed_kmh"):
			speed_kmh = float(car.call("get_speed_kmh"))
		var n_val = car.get("nitro")
		if n_val != null:
			nitro_pct = clampf(float(n_val) / 100.0, 0.0, 1.0)

	# Gear otomatis G1..G6
	var gear: int = clampi(int(speed_kmh / 45.0) + 1, 1, 6)

	speedo_canvas.draw_circle(center, radius, Color(0.05, 0.08, 0.13, 0.90))
	speedo_canvas.draw_arc(center, radius, 0.0, TAU, 56, Color(0.45, 0.52, 0.62, 0.9), 3.0)

	# Busur redline (220 - 300 km/h)
	var start_ang: float = deg_to_rad(135.0)
	var end_ang: float = deg_to_rad(405.0)
	speedo_canvas.draw_arc(center, radius - 9.0, lerpf(start_ang, end_ang, 0.72), end_ang, 20, Color(0.95, 0.22, 0.22, 0.9), 6.0)

	# Ticks speedometer
	for i in range(13):
		var t: float = float(i) / 12.0
		var ang: float = lerpf(start_ang, end_ang, t)
		var p1: Vector2 = center + Vector2.from_angle(ang) * (radius - 16.0)
		var p2: Vector2 = center + Vector2.from_angle(ang) * (radius - 6.0)
		var col: Color = Color(1.0, 0.30, 0.30) if t >= 0.75 else Color(0.88, 0.92, 0.98)
		speedo_canvas.draw_line(p1, p2, col, 2.5 if i % 2 == 0 else 1.5)

	# Jarum kecepatan
	var speed_t: float = clampf(speed_kmh / 300.0, 0.0, 1.0)
	var needle_ang: float = lerpf(start_ang, end_ang, speed_t)
	var needle_tip: Vector2 = center + Vector2.from_angle(needle_ang) * (radius - 20.0)
	speedo_canvas.draw_line(center, needle_tip, Color(1.0, 0.28, 0.16), 3.5)
	speedo_canvas.draw_circle(center, 6.0, Color(1.0, 0.78, 0.20))

	# Bar Nitro di bawah angka KM/H
	var bar_w: float = 68.0
	var bar_pos: Vector2 = Vector2(center.x - bar_w * 0.5, center.y + 42.0)
	speedo_canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w, 7.0)), Color(0.15, 0.22, 0.32, 0.9))
	speedo_canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w * nitro_pct, 7.0)), Color(0.22, 0.78, 1.0))

	var font: Font = ThemeDB.fallback_font
	if font != null:
		speedo_canvas.draw_string(font, Vector2(center.x - 16, center.y - 26), "G%d" % gear, HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Color(1.0, 0.80, 0.25))
		speedo_canvas.draw_string(font, Vector2(center.x - 36, center.y + 28), "%d" % int(round(speed_kmh)), HORIZONTAL_ALIGNMENT_CENTER, 72, 28, Color.WHITE)
		speedo_canvas.draw_string(font, Vector2(center.x - 24, center.y + 39), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(0.75, 0.84, 0.95))
