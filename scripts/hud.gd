extends CanvasLayer

var car: Node3D
var pos_label: Label
var lap_label: Label
var time_label: Label
var speed_label: Label
var gear_label: Label
var nitro_bar: ProgressBar
var map_canvas: Control

var start_time := 0.0
var active_touches: Dictionary = {}
var touch_zones: Array[Dictionary] = []

func _ready() -> void:
	car = get_parent().get_node_or_null("PlayerCar")
	start_time = Time.get_ticks_msec() / 1000.0
	_build_ui()

func _build_ui() -> void:
	# Top-Left Race Stats
	_build_race_info_panel()

	# Top-Right Minimap
	_build_minimap()

	# Bottom-Right Speedometer & Controls
	_build_speedometer_and_controls()

	# Bottom-Left Touch Controls
	_build_steering_controls()

func _build_race_info_panel() -> void:
	var panel := Panel.new()
	panel.offset_left = 32
	panel.offset_top = 32
	panel.offset_right = 320
	panel.offset_bottom = 180
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.6)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	pos_label = Label.new()
	pos_label.text = "POS: 2 / 4"
	pos_label.add_theme_font_size_override("font_size", 28)
	pos_label.position = Vector2(20, 16)
	panel.add_child(pos_label)

	lap_label = Label.new()
	lap_label.text = "LAP: 1 / 3"
	lap_label.add_theme_font_size_override("font_size", 24)
	lap_label.position = Vector2(20, 60)
	panel.add_child(lap_label)

	time_label = Label.new()
	time_label.text = "TIME: 00:00.00"
	time_label.add_theme_font_size_override("font_size", 22)
	time_label.position = Vector2(20, 100)
	panel.add_child(time_label)

func _build_minimap() -> void:
	var panel := Panel.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -260
	panel.offset_top = 32
	panel.offset_right = -32
	panel.offset_bottom = 260
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.6)
	style.set_corner_radius_all(114)
	style.border_color = Color(0.15, 0.65, 0.85, 0.6)
	style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	map_canvas = Control.new()
	map_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(map_canvas)

	var title := Label.new()
	title.text = "Suramadu Bridge"
	title.add_theme_font_size_override("font_size", 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.anchor_top = 1.0
	title.anchor_bottom = 1.0
	title.offset_top = -32
	title.offset_right = 228
	panel.add_child(title)

func _build_speedometer_and_controls() -> void:
	# Circular Speedometer Container
	var speed_panel := Panel.new()
	speed_panel.anchor_left = 1.0
	speed_panel.anchor_right = 1.0
	speed_panel.anchor_top = 1.0
	speed_panel.anchor_bottom = 1.0
	speed_panel.offset_left = -290
	speed_panel.offset_top = -290
	speed_panel.offset_right = -32
	speed_panel.offset_bottom = -32
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.12, 0.55)
	style.set_corner_radius_all(130)
	style.border_color = Color(0.2, 0.7, 0.9, 0.4)
	style.set_border_width_all(2)
	speed_panel.add_theme_stylebox_override("panel", style)
	add_child(speed_panel)

	speed_label = Label.new()
	speed_label.text = "0"
	speed_label.add_theme_font_size_override("font_size", 48)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_label.position = Vector2(50, 80)
	speed_panel.add_child(speed_label)

	var kmh_lbl := Label.new()
	kmh_lbl.text = "KM/H"
	kmh_lbl.add_theme_font_size_override("font_size", 16)
	kmh_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kmh_lbl.position = Vector2(85, 136)
	speed_panel.add_child(kmh_lbl)

	gear_label = Label.new()
	gear_label.text = "4"
	gear_label.add_theme_font_size_override("font_size", 22)
	gear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gear_label.position = Vector2(110, 52)
	speed_panel.add_child(gear_label)

	# Nitro Progress Bar
	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.show_percentage = false
	nitro_bar.size = Vector2(140, 12)
	nitro_bar.position = Vector2(58, 175)
	speed_panel.add_child(nitro_bar)

	# Touch Action Buttons (GAS, REM, NOS)
	_make_touch_btn("gas", "GAS", Vector2(-360, -260), Vector2(105, 95), 1.0, 1.0, Color(0.15, 0.65, 0.35, 0.6))
	_make_touch_btn("brake", "REM", Vector2(-360, -145), Vector2(105, 95), 1.0, 1.0, Color(0.75, 0.15, 0.2, 0.6))
	_make_touch_btn("nitro", "NOS", Vector2(-485, -145), Vector2(105, 95), 1.0, 1.0, Color(0.15, 0.55, 0.85, 0.6))

func _build_steering_controls() -> void:
	_make_touch_btn("left", "<", Vector2(36, -165), Vector2(125, 120), 0.0, 1.0, Color(0.2, 0.25, 0.35, 0.6))
	_make_touch_btn("right", ">", Vector2(185, -165), Vector2(125, 120), 0.0, 1.0, Color(0.2, 0.25, 0.35, 0.6))

func _make_touch_btn(action: String, text: String, pos: Vector2, sz: Vector2, ax: float, ay: float, bg_col: Color) -> void:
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

	var style := StyleBoxFlat.new()
	style.bg_color = bg_col
	style.border_color = Color(1, 1, 1, 0.75)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.add_child(lbl)

	add_child(panel)
	touch_zones.append({"action": action, "node": panel, "style": style, "base_color": bg_col})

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
	if not car: return
	var pressed := {"left": false, "right": false, "gas": false, "brake": false, "nitro": false}
	for pos in active_touches.values():
		for zone in touch_zones:
			var rect: Rect2 = zone["node"].get_global_rect()
			if rect.has_point(pos):
				pressed[zone["action"]] = true

	for zone in touch_zones:
		var is_down: bool = pressed[zone["action"]]
		var col: Color = zone["base_color"]
		zone["style"].bg_color = col.lightened(0.28) if is_down else col

	car.steer_input = (1.0 if pressed["left"] else 0.0) - (1.0 if pressed["right"] else 0.0)
	car.throttle_input = 1.0 if pressed["gas"] else 0.0
	car.brake_input = 1.0 if pressed["brake"] else 0.0
	car.drift_input = pressed["brake"]
	car.nitro_input = pressed["nitro"]

func _process(_delta: float) -> void:
	var curr_time = (Time.get_ticks_msec() / 1000.0) - start_time
	var mins = int(curr_time / 60)
	var secs = int(curr_time) % 60
	var ms = int((curr_time - int(curr_time)) * 100)
	time_label.text = "TIME: %02d:%02d.%02d" % [mins, secs, ms]

	if car and car.has_method("get_speed_kmh"):
		var speed = car.get_speed_kmh()
		speed_label.text = str(speed)
		nitro_bar.value = car.nitro
		gear_label.text = str(clamp(int(speed / 45) + 1, 1, 6))

	# Update Minimap
	map_canvas.queue_redraw()

func _draw_minimap_pips() -> void:
	if not car or not map_canvas: return
	var center = Vector2(114, 114)
	# Garis rute
	map_canvas.draw_line(Vector2(114, 30), Vector2(114, 190), Color(0.2, 0.7, 0.9, 0.6), 4.0)

	# Posisi 1 (Rival 1 di depan)
	map_canvas.draw_circle(Vector2(114, 55), 7, Color(1, 0.2, 0.2))
	# Posisi 2 (Player)
	map_canvas.draw_circle(Vector2(114, 90), 9, Color(0.1, 0.8, 1.0))
	# Posisi 3, 4, 5 (Trailing rivals)
	map_canvas.draw_circle(Vector2(114, 125), 6, Color(0.85, 0.45, 0.1))
	map_canvas.draw_circle(Vector2(114, 145), 6, Color(0.85, 0.45, 0.1))
	map_canvas.draw_circle(Vector2(114, 165), 6, Color(0.85, 0.45, 0.1))
