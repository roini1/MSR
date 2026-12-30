extends CanvasLayer
## Madura Street Racing - Full Touch HUD (Anti-Hilang & Anchor Rapi)

const LOADING_SCENE_PATH: String = "res://scenes/loading_screen.tscn"

var car: Node3D
var player: Node3D
var on_foot: bool = false

var info_label: Label
var speed_label: Label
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
var joy_radius: float = 52.0

var elapsed_time: float = 0.0

func _ready() -> void:
	var root: Node = get_parent()
	if root != null:
		car = root.get_node_or_null("Car") as Node3D
		player = root.get_node_or_null("Player") as Node3D
	_build_ui()
	_update_mode_visibility()

func _make_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	return sb

func _create_touch_btn(txt: String, bg: Color, border: Color, sz: Vector2) -> Button:
	var b: Button = Button.new()
	b.text = txt
	b.custom_minimum_size = sz
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	b.add_theme_stylebox_override("normal", _make_btn_style(bg, border))
	b.add_theme_stylebox_override("pressed", _make_btn_style(bg.lightened(0.25), border))
	b.add_theme_stylebox_override("hover", _make_btn_style(bg.lightened(0.12), border))
	return b

func _build_ui() -> void:
	# Panel info kiri atas
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.0
	panel.anchor_top = 0.0
	panel.offset_left = 18.0
	panel.offset_top = 14.0
	panel.offset_right = 240.0
	panel.offset_bottom = 110.0
	panel.add_theme_stylebox_override("panel", _make_btn_style(Color(0.05, 0.07, 0.12, 0.78), Color(0.28, 0.45, 0.75, 0.85)))
	add_child(panel)

	info_label = Label.new()
	info_label.text = "MODE: SANDBOX\nTIME: 00:00.00\nPOS: (0, 0)"
	info_label.add_theme_font_size_override("font_size", 13)
	panel.add_child(info_label)

	# Tombol MENU kiri atas di bawah panel
	btn_menu = _create_touch_btn("◀ MENU", Color(0.10, 0.12, 0.18, 0.85), Color(0.40, 0.50, 0.68, 0.85), Vector2(100, 38))
	btn_menu.anchor_left = 0.0
	btn_menu.anchor_top = 0.0
	btn_menu.offset_left = 18.0
	btn_menu.offset_top = 118.0
	btn_menu.offset_right = 118.0
	btn_menu.offset_bottom = 156.0
	btn_menu.pressed.connect(_on_menu_pressed)
	add_child(btn_menu)

	# Speedometer kanan atas
	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.anchor_left = 1.0
	speed_label.anchor_top = 0.0
	speed_label.offset_left = -165.0
	speed_label.offset_right = -24.0
	speed_label.offset_top = 20.0
	speed_label.offset_bottom = 64.0
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.add_theme_font_size_override("font_size", 28)
	speed_label.add_theme_color_override("font_color", Color(1.0, 0.96, 0.88))
	add_child(speed_label)

	# Tombol KELUAR / MASUK mobil (kanan tengah bawah)
	btn_exit_enter = _create_touch_btn("KELUAR", Color(0.78, 0.52, 0.10, 0.90), Color(1.0, 0.78, 0.30, 1.0), Vector2(118, 52))
	btn_exit_enter.anchor_left = 1.0
	btn_exit_enter.anchor_top = 1.0
	btn_exit_enter.offset_left = -142.0
	btn_exit_enter.offset_right = -24.0
	btn_exit_enter.offset_top = -238.0
	btn_exit_enter.offset_bottom = -186.0
	btn_exit_enter.pressed.connect(_on_toggle_vehicle)
	add_child(btn_exit_enter)

	# === TOMBOL MENGEMUDI KIRI BAWAH (BELOK) ===
	btn_left = _create_touch_btn("◀", Color(0.08, 0.11, 0.16, 0.82), Color(0.45, 0.65, 0.95, 0.90), Vector2(92, 82))
	btn_left.anchor_left = 0.0
	btn_left.anchor_top = 1.0
	btn_left.offset_left = 26.0
	btn_left.offset_right = 118.0
	btn_left.offset_top = -114.0
	btn_left.offset_bottom = -32.0
	btn_left.button_down.connect(func(): _set_car_val("steer_input", 1.0))
	btn_left.button_up.connect(func(): _set_car_val("steer_input", 0.0))
	add_child(btn_left)

	btn_right = _create_touch_btn("▶", Color(0.08, 0.11, 0.16, 0.82), Color(0.45, 0.65, 0.95, 0.90), Vector2(92, 82))
	btn_right.anchor_left = 0.0
	btn_right.anchor_top = 1.0
	btn_right.offset_left = 132.0
	btn_right.offset_right = 224.0
	btn_right.offset_top = -114.0
	btn_right.offset_bottom = -32.0
	btn_right.button_down.connect(func(): _set_car_val("steer_input", -1.0))
	btn_right.button_up.connect(func(): _set_car_val("steer_input", 0.0))
	add_child(btn_right)

	# === TOMBOL MENGEMUDI KANAN BAWAH (GAS / REM / NOS / DRIFT) ===
	btn_gas = _create_touch_btn("GAS", Color(0.10, 0.56, 0.24, 0.88), Color(0.35, 0.92, 0.52, 1.0), Vector2(102, 108))
	btn_gas.anchor_left = 1.0
	btn_gas.anchor_top = 1.0
	btn_gas.offset_left = -126.0
	btn_gas.offset_right = -24.0
	btn_gas.offset_top = -138.0
	btn_gas.offset_bottom = -30.0
	btn_gas.button_down.connect(func(): _set_car_val("throttle_input", 1.0))
	btn_gas.button_up.connect(func(): _set_car_val("throttle_input", 0.0))
	add_child(btn_gas)

	btn_brake = _create_touch_btn("REM", Color(0.68, 0.12, 0.12, 0.88), Color(1.0, 0.35, 0.35, 1.0), Vector2(92, 82))
	btn_brake.anchor_left = 1.0
	btn_brake.anchor_top = 1.0
	btn_brake.offset_left = -232.0
	btn_brake.offset_right = -140.0
	btn_brake.offset_top = -114.0
	btn_brake.offset_bottom = -32.0
	btn_brake.button_down.connect(func(): _set_car_val("brake_input", 1.0))
	btn_brake.button_up.connect(func(): _set_car_val("brake_input", 0.0))
	add_child(btn_brake)

	btn_nos = _create_touch_btn("NOS", Color(0.08, 0.42, 0.86, 0.88), Color(0.35, 0.78, 1.0, 1.0), Vector2(88, 52))
	btn_nos.anchor_left = 1.0
	btn_nos.anchor_top = 1.0
	btn_nos.offset_left = -232.0
	btn_nos.offset_right = -144.0
	btn_nos.offset_top = -178.0
	btn_nos.offset_bottom = -126.0
	btn_nos.button_down.connect(func(): _set_car_val("nitro_input", true))
	btn_nos.button_up.connect(func(): _set_car_val("nitro_input", false))
	add_child(btn_nos)

	btn_drift = _create_touch_btn("DRIFT", Color(0.56, 0.22, 0.72, 0.86), Color(0.84, 0.48, 1.0, 1.0), Vector2(88, 52))
	btn_drift.anchor_left = 1.0
	btn_drift.anchor_top = 1.0
	btn_drift.offset_left = -332.0
	btn_drift.offset_right = -244.0
	btn_drift.offset_top = -114.0
	btn_drift.offset_bottom = -62.0
	btn_drift.button_down.connect(func(): _set_car_val("drift_input", true))
	btn_drift.button_up.connect(func(): _set_car_val("drift_input", false))
	add_child(btn_drift)

	# === JOYSTICK JALAN KAKI (KIRI BAWAH, MUNCUL SAAT ON FOOT) ===
	joy_base = Panel.new()
	joy_base.anchor_left = 0.0
	joy_base.anchor_top = 1.0
	joy_base.offset_left = 34.0
	joy_base.offset_right = 158.0
	joy_base.offset_top = -154.0
	joy_base.offset_bottom = -30.0
	joy_base.add_theme_stylebox_override("panel", _make_btn_style(Color(0.08, 0.11, 0.18, 0.65), Color(0.42, 0.68, 0.96, 0.90)))
	add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(46, 46)
	joy_knob.position = Vector2(39, 39)
	joy_knob.add_theme_stylebox_override("panel", _make_btn_style(Color(0.28, 0.68, 1.0, 0.95), Color(1.0, 1.0, 1.0, 0.85)))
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
	speed_label.visible = not on_foot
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
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		var rect: Rect2 = joy_base.get_global_rect()
		if t.pressed and joy_active_idx == -1 and rect.grow(28.0).has_point(t.position):
			joy_active_idx = t.index
			joy_center = rect.get_center()
			_update_joystick(t.position)
		elif not t.pressed and t.index == joy_active_idx:
			joy_active_idx = -1
			joy_knob.position = Vector2(39, 39)
			if player != null:
				player.set("move_input", Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == joy_active_idx:
			_update_joystick(d.position)

func _update_joystick(pos: Vector2) -> void:
	var diff: Vector2 = pos - joy_center
	var clamped: Vector2 = diff.limit_length(joy_radius)
	joy_knob.position = Vector2(39, 39) + clamped
	if player != null:
		player.set("move_input", clamped / joy_radius)

func _process(delta: float) -> void:
	elapsed_time += delta
	var mins: int = int(elapsed_time) / 60
	var secs: float = fmod(elapsed_time, 60.0)
	var active_node: Node3D = player if (on_foot and player != null) else car
	var px: int = int(active_node.global_position.x) if active_node != null else 0
	var pz: int = int(active_node.global_position.z) if active_node != null else 0
	var mode_txt: String = "JALAN KAKI" if on_foot else "MENGEMUDI"
	info_label.text = "MODE: %s\nTIME: %02d:%05.2f\nPOS: (%d, %d)" % [mode_txt, mins, secs, px, pz]

	if not on_foot and car != null and car.has_method("get_speed_kmh"):
		var spd: float = float(car.call("get_speed_kmh"))
		speed_label.text = "%d KM/H" % int(round(spd))
