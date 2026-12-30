extends CanvasLayer
## Madura Street Racing - Responsive Touch HUD v5
## Speedometer realistis (busur, jarum, gigi, digital km/h, NOS) di bawah tengah.

const LOADING_SCENE_PATH: String = "res://scenes/loading_screen.tscn"

class RacingGauge extends Control:
	var speed_kmh: float = 0.0
	var max_speed_kmh: float = 280.0
	var gear_text: String = "N"
	var nitro_pct: float = 100.0
	var font_ref: Font

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		font_ref = ThemeDB.fallback_font

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var center := Vector2(w * 0.5, h * 0.70)
		var r := minf(w * 0.43, h * 0.62)

		var start_ang := deg_to_rad(145.0)
		var end_ang := deg_to_rad(395.0)
		var total_ang := end_ang - start_ang
		var ratio := clampf(speed_kmh / max_speed_kmh, 0.0, 1.0)
		var curr_ang := start_ang + total_ang * ratio

		# Latar piringan gelap semi-transparan
		draw_circle(center, r + 10.0, Color(0.03, 0.05, 0.09, 0.80))
		draw_arc(center, r + 10.0, start_ang - 0.12, end_ang + 0.12, 48, Color(0.28, 0.45, 0.72, 0.75), 2.5, true)

		# Track busur abu-abu
		draw_arc(center, r - 6.0, start_ang, end_ang, 48, Color(0.16, 0.20, 0.28, 0.92), 11.0, true)

		# Redline zona tinggi (220-280)
		var red_start := start_ang + total_ang * 0.78
		draw_arc(center, r - 6.0, red_start, end_ang, 18, Color(0.92, 0.16, 0.18, 0.55), 11.0, true)

		# Busur aktif sesuai kecepatan (biru -> kuning -> merah)
		var active_col := Color(0.18, 0.74, 1.0, 0.95)
		if ratio > 0.78:
			active_col = Color(1.0, 0.20, 0.22, 0.98)
		elif ratio > 0.52:
			active_col = Color(1.0, 0.76, 0.18, 0.96)
		if ratio > 0.005:
			draw_arc(center, r - 6.0, start_ang, curr_ang, max(4, int(48.0 * ratio)), active_col, 11.0, true)

		# Garis skala (ticks)
		for i in range(15):
			var t := float(i) / 14.0
			var ang := start_ang + total_ang * t
			var dir := Vector2(cos(ang), sin(ang))
			var inner := r - (22.0 if i % 2 == 0 else 16.0)
			var outer := r - 12.0
			var col := Color(1.0, 0.30, 0.30, 0.95) if t >= 0.78 else Color(0.86, 0.92, 1.0, 0.85)
			draw_line(center + dir * inner, center + dir * outer, col, 2.5 if i % 2 == 0 else 1.5, true)

		# Jarum (needle)
		var ndir := Vector2(cos(curr_ang), sin(curr_ang))
		var tip := center + ndir * (r - 16.0)
		var tail := center - ndir * 14.0
		draw_line(tail, tip, Color(1.0, 0.22, 0.20, 1.0), 3.5, true)
		draw_circle(center, 7.0, Color(0.85, 0.88, 0.94, 1.0))
		draw_circle(center, 3.5, Color(0.10, 0.12, 0.16, 1.0))

		# Angka kecepatan digital + KM/H + Gear
		if font_ref != null:
			var spd_str := "%d" % int(round(speed_kmh))
			draw_string(font_ref, center + Vector2(-34.0, -14.0), spd_str, HORIZONTAL_ALIGNMENT_CENTER, 68.0, 34, Color(1.0, 1.0, 1.0))
			draw_string(font_ref, center + Vector2(-28.0, 2.0), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 56.0, 11, Color(0.75, 0.84, 0.98))
			draw_string(font_ref, center + Vector2(-18.0, 31.0), gear_text, HORIZONTAL_ALIGNMENT_CENTER, 36.0, 18, Color(1.0, 0.82, 0.26))

		# Bar NOS di bagian bawah gauge
		var bar_w := r * 1.30
		var bar_h := 7.0
		var bar_pos := Vector2(center.x - bar_w * 0.5, h - 14.0)
		draw_rect(Rect2(bar_pos, Vector2(bar_w, bar_h)), Color(0.12, 0.16, 0.24, 0.92), true)
		draw_rect(Rect2(bar_pos, Vector2(bar_w * clampf(nitro_pct / 100.0, 0.0, 1.0), bar_h)), Color(0.16, 0.72, 1.0, 1.0), true)


var car: Node3D
var player: Node3D
var on_foot: bool = false

var info_label: Label
var speed_gauge: RacingGauge

var btn_exit_enter: Button
var btn_menu: Button
var btn_gas: Button
var btn_brake: Button
var btn_left: Button
var btn_right: Button
var btn_nos: Button
var btn_drift: Button

var joy_base: Panel
var joy_knob: Panel
var joy_active_idx: int = -1
var joy_center: Vector2 = Vector2.ZERO
const JOY_SIZE: float = 170.0
const KNOB_SIZE: float = 66.0
const JOY_RADIUS: float = 54.0

var elapsed_time: float = 0.0


func _ready() -> void:
	var root: Node = get_parent()
	if root != null:
		car = root.get_node_or_null("Car") as Node3D
		player = root.get_node_or_null("Player") as Node3D
	_build_ui()
	_update_mode_visibility()


func _make_style(bg: Color, border: Color, radius: int = 16, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb


func _create_touch_btn(txt: String, bg: Color, border: Color, font_sz: int = 22) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override("normal", _make_style(bg, border, 16, 2))
	b.add_theme_stylebox_override("hover", _make_style(bg.lightened(0.10), border, 16, 2))
	b.add_theme_stylebox_override("pressed", _make_style(bg.lightened(0.28), Color(1.0, 1.0, 1.0), 16, 3))
	return b


func _build_ui() -> void:
	# === PANEL INFO KIRI ATAS ===
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.offset_left = 20.0
	panel.offset_top = 16.0
	panel.offset_right = 250.0
	panel.offset_bottom = 112.0
	panel.add_theme_stylebox_override("panel", _make_style(Color(0.04, 0.06, 0.11, 0.80), Color(0.28, 0.50, 0.82, 0.85), 12, 2))
	add_child(panel)

	info_label = Label.new()
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_label.text = "MODE: MENGEMUDI\nTIME: 00:00.00\nPOS: (0, 0)"
	info_label.add_theme_font_size_override("font_size", 14)
	info_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	panel.add_child(info_label)

	# === TOMBOL MENU ===
	btn_menu = _create_touch_btn("◀ MENU", Color(0.08, 0.10, 0.16, 0.88), Color(0.45, 0.58, 0.78, 0.90), 16)
	btn_menu.anchor_left = 0.0
	btn_menu.anchor_top = 0.0
	btn_menu.offset_left = 20.0
	btn_menu.offset_top = 122.0
	btn_menu.offset_right = 136.0
	btn_menu.offset_bottom = 166.0
	btn_menu.pressed.connect(_on_menu_pressed)
	add_child(btn_menu)

	# === TOMBOL KELUAR / MASUK (KANAN ATAS, BEBAS HALANGAN) ===
	btn_exit_enter = _create_touch_btn("KELUAR", Color(0.84, 0.54, 0.08, 0.94), Color(1.0, 0.82, 0.34, 1.0), 18)
	btn_exit_enter.anchor_left = 1.0
	btn_exit_enter.anchor_top = 0.0
	btn_exit_enter.offset_left = -168.0
	btn_exit_enter.offset_right = -24.0
	btn_exit_enter.offset_top = 20.0
	btn_exit_enter.offset_bottom = 74.0
	btn_exit_enter.pressed.connect(_on_toggle_vehicle)
	add_child(btn_exit_enter)

	# === SPEEDOMETER ANALOG + DIGITAL (BAWAH TENGAH) ===
	speed_gauge = RacingGauge.new()
	speed_gauge.anchor_left = 0.5
	speed_gauge.anchor_right = 0.5
	speed_gauge.anchor_top = 1.0
	speed_gauge.anchor_bottom = 1.0
	speed_gauge.offset_left = -115.0
	speed_gauge.offset_right = 115.0
	speed_gauge.offset_top = -170.0
	speed_gauge.offset_bottom = -10.0
	add_child(speed_gauge)

	# === TOMBOL BELOK KIRI/KANAN ===
	btn_left = _create_touch_btn("◀", Color(0.08, 0.12, 0.20, 0.84), Color(0.42, 0.68, 1.0, 0.95), 34)
	btn_left.anchor_left = 0.0
	btn_left.anchor_top = 1.0
	btn_left.offset_left = 28.0
	btn_left.offset_right = 152.0
	btn_left.offset_top = -142.0
	btn_left.offset_bottom = -28.0
	btn_left.button_down.connect(func(): _set_car_val("steer_input", 1.0))
	btn_left.button_up.connect(func(): _set_car_val("steer_input", 0.0))
	add_child(btn_left)

	btn_right = _create_touch_btn("▶", Color(0.08, 0.12, 0.20, 0.84), Color(0.42, 0.68, 1.0, 0.95), 34)
	btn_right.anchor_left = 0.0
	btn_right.anchor_top = 1.0
	btn_right.offset_left = 168.0
	btn_right.offset_right = 292.0
	btn_right.offset_top = -142.0
	btn_right.offset_bottom = -28.0
	btn_right.button_down.connect(func(): _set_car_val("steer_input", -1.0))
	btn_right.button_up.connect(func(): _set_car_val("steer_input", 0.0))
	add_child(btn_right)

	# === TOMBOL GAS, REM, NOS, DRIFT ===
	btn_gas = _create_touch_btn("GAS", Color(0.08, 0.58, 0.24, 0.90), Color(0.35, 0.96, 0.54, 1.0), 24)
	btn_gas.anchor_left = 1.0
	btn_gas.anchor_top = 1.0
	btn_gas.offset_left = -158.0
	btn_gas.offset_right = -26.0
	btn_gas.offset_top = -174.0
	btn_gas.offset_bottom = -28.0
	btn_gas.button_down.connect(func(): _set_car_val("throttle_input", 1.0))
	btn_gas.button_up.connect(func(): _set_car_val("throttle_input", 0.0))
	add_child(btn_gas)

	btn_brake = _create_touch_btn("REM", Color(0.72, 0.12, 0.14, 0.90), Color(1.0, 0.36, 0.38, 1.0), 22)
	btn_brake.anchor_left = 1.0
	btn_brake.anchor_top = 1.0
	btn_brake.offset_left = -296.0
	btn_brake.offset_right = -174.0
	btn_brake.offset_top = -138.0
	btn_brake.offset_bottom = -28.0
	btn_brake.button_down.connect(func(): _set_car_val("brake_input", 1.0))
	btn_brake.button_up.connect(func(): _set_car_val("brake_input", 0.0))
	add_child(btn_brake)

	btn_nos = _create_touch_btn("NOS", Color(0.08, 0.44, 0.92, 0.92), Color(0.42, 0.84, 1.0, 1.0), 20)
	btn_nos.anchor_left = 1.0
	btn_nos.anchor_top = 1.0
	btn_nos.offset_left = -296.0
	btn_nos.offset_right = -174.0
	btn_nos.offset_top = -222.0
	btn_nos.offset_bottom = -154.0
	btn_nos.button_down.connect(func(): _set_car_val("nitro_input", true))
	btn_nos.button_up.connect(func(): _set_car_val("nitro_input", false))
	add_child(btn_nos)

	btn_drift = _create_touch_btn("DRIFT", Color(0.56, 0.18, 0.78, 0.88), Color(0.86, 0.50, 1.0, 1.0), 18)
	btn_drift.anchor_left = 1.0
	btn_drift.anchor_top = 1.0
	btn_drift.offset_left = -426.0
	btn_drift.offset_right = -312.0
	btn_drift.offset_top = -114.0
	btn_drift.offset_bottom = -28.0
	btn_drift.button_down.connect(func(): _set_car_val("drift_input", true))
	btn_drift.button_up.connect(func(): _set_car_val("drift_input", false))
	add_child(btn_drift)

	# === JOYSTICK JALAN KAKI (BULAT SEMPURNA) ===
	joy_base = Panel.new()
	joy_base.anchor_left = 0.0
	joy_base.anchor_top = 1.0
	joy_base.offset_left = 36.0
	joy_base.offset_right = 36.0 + JOY_SIZE
	joy_base.offset_top = -36.0 - JOY_SIZE
	joy_base.offset_bottom = -36.0
	joy_base.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.10, 0.18, 0.62), Color(0.45, 0.72, 1.0, 0.88), int(JOY_SIZE * 0.5), 3))
	add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(KNOB_SIZE, KNOB_SIZE)
	joy_knob.custom_minimum_size = Vector2(KNOB_SIZE, KNOB_SIZE)
	joy_knob.position = Vector2((JOY_SIZE - KNOB_SIZE) * 0.5, (JOY_SIZE - KNOB_SIZE) * 0.5)
	joy_knob.add_theme_stylebox_override("panel", _make_style(Color(0.24, 0.64, 1.0, 0.92), Color(1.0, 1.0, 1.0, 0.90), int(KNOB_SIZE * 0.5), 2))
	joy_base.add_child(joy_knob)


func _set_car_val(prop: String, val: Variant) -> void:
	if car != null and is_instance_valid(car):
		car.set(prop, val)


func _update_mode_visibility() -> void:
	btn_left.visible = not on_foot
	btn_right.visible = not on_foot
	btn_gas.visible = not on_foot
	btn_brake.visible = not on_foot
	btn_nos.visible = not on_foot
	btn_drift.visible = not on_foot
	speed_gauge.visible = not on_foot
	joy_base.visible = on_foot
	btn_exit_enter.text = "MASUK" if on_foot else "KELUAR"


func _on_toggle_vehicle() -> void:
	if car == null or player == null:
		return
	if not on_foot:
		on_foot = true
		if player.has_method("exit_car"):
			player.call("exit_car", car)
		var p_cam = player.get("camera")
		if p_cam is Camera3D:
			(p_cam as Camera3D).current = true
			(p_cam as Camera3D).make_current()
	else:
		on_foot = false
		if player.has_method("enter_car"):
			player.call("enter_car")
		var c_cam = car.get("camera")
		if c_cam is Camera3D:
			(c_cam as Camera3D).current = true
			(c_cam as Camera3D).make_current()
	_update_mode_visibility()


func _on_menu_pressed() -> void:
	var loading_script: GDScript = load("res://scripts/loading_screen.gd") as GDScript
	if loading_script != null:
		loading_script.target_scene_path = "res://scenes/main_menu.tscn"
		loading_script.target_label = "KEMBALI KE MENU..."
	if ResourceLoader.exists(LOADING_SCENE_PATH):
		get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _input(event: InputEvent) -> void:
	if not on_foot:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var rect: Rect2 = joy_base.get_global_rect()
		if t.pressed and joy_active_idx == -1 and rect.grow(36.0).has_point(t.position):
			joy_active_idx = t.index
			joy_center = rect.get_center()
			_update_joystick(t.position)
		elif not t.pressed and t.index == joy_active_idx:
			joy_active_idx = -1
			joy_knob.position = Vector2((JOY_SIZE - KNOB_SIZE) * 0.5, (JOY_SIZE - KNOB_SIZE) * 0.5)
			if player != null:
				player.set("move_input", Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_active_idx:
			_update_joystick(d.position)


func _update_joystick(pos: Vector2) -> void:
	var diff: Vector2 = pos - joy_center
	var clamped: Vector2 = diff.limit_length(JOY_RADIUS)
	var rest := Vector2((JOY_SIZE - KNOB_SIZE) * 0.5, (JOY_SIZE - KNOB_SIZE) * 0.5)
	joy_knob.position = rest + clamped
	if player != null:
		player.set("move_input", clamped / JOY_RADIUS)


func _compute_gear(spd_mps: float) -> String:
	if spd_mps < -0.5:
		return "R"
	var kmh := absf(spd_mps) * 3.6
	if kmh < 2.0:
		return "N"
	if kmh < 42.0:
		return "1"
	if kmh < 82.0:
		return "2"
	if kmh < 125.0:
		return "3"
	if kmh < 170.0:
		return "4"
	if kmh < 215.0:
		return "5"
	return "6"


func _process(delta: float) -> void:
	elapsed_time += delta
	var mins: int = int(elapsed_time) / 60
	var secs: float = fmod(elapsed_time, 60.0)
	var active_node: Node3D = player if (on_foot and player != null) else car
	var px: int = int(active_node.global_position.x) if active_node != null else 0
	var pz: int = int(active_node.global_position.z) if active_node != null else 0
	var mode_txt: String = "JALAN KAKI" if on_foot else "MENGEMUDI"
	info_label.text = "MODE: %s\nTIME: %02d:%05.2f\nPOS: (%d, %d)" % [mode_txt, mins, secs, px, pz]

	if car != null and is_instance_valid(car) and speed_gauge != null:
		var spd_mps: float = float(car.get("current_speed")) if car.get("current_speed") != null else 0.0
		speed_gauge.speed_kmh = absf(spd_mps) * 3.6
		speed_gauge.gear_text = _compute_gear(spd_mps)
		var nitro_val = car.get("nitro")
		if nitro_val != null:
			speed_gauge.nitro_pct = float(nitro_val)
		speed_gauge.queue_redraw()
