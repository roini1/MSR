extends CanvasLayer

var car: Node3D
var speed_label: Label
var nitro_bar: ProgressBar

var touch_zones: Array[Dictionary] = []
var active_touches: Dictionary = {}

func _ready() -> void:
	car = get_parent().get_node_or_null("PlayerCar")
	_build_ui()

func _build_ui() -> void:
	# Speedometer kanan atas (tidak mengganggu tombol)
	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.add_theme_font_size_override("font_size", 42)
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.offset_left = -240
	speed_label.offset_top = 24
	speed_label.offset_right = -24
	speed_label.offset_bottom = 80
	add_child(speed_label)

	# Nitro Bar tepat di bawah speedometer
	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.show_percentage = false
	nitro_bar.anchor_left = 1.0
	nitro_bar.anchor_right = 1.0
	nitro_bar.offset_left = -220
	nitro_bar.offset_top = 82
	nitro_bar.offset_right = -24
	nitro_bar.offset_bottom = 100
	add_child(nitro_bar)

	# Tombol Kiri & Kanan (lebih besar & jelas)
	_make_touch_panel("left", "<", Vector2(28, -150), Vector2(130, 120), 0.0, 1.0, Color(0.18, 0.24, 0.36, 0.55))
	_make_touch_panel("right", ">", Vector2(174, -150), Vector2(130, 120), 0.0, 1.0, Color(0.18, 0.24, 0.36, 0.55))

	# Tombol Gas, Rem/Drift, Nitro (kanan bawah, jarak lega)
	_make_touch_panel("gas", "GAS", Vector2(-148, -260), Vector2(120, 125), 1.0, 1.0, Color(0.12, 0.55, 0.32, 0.6))
	_make_touch_panel("brake", "REM", Vector2(-280, -120), Vector2(115, 95), 1.0, 1.0, Color(0.65, 0.16, 0.18, 0.6))
	_make_touch_panel("nitro", "NOS", Vector2(-148, -120), Vector2(120, 95), 1.0, 1.0, Color(0.14, 0.42, 0.78, 0.65))

func _make_touch_panel(action: String, text: String, pos: Vector2, sz: Vector2, ax: float, ay: float, bg_col: Color) -> void:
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
	style.border_color = Color(1, 1, 1, 0.65)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", style)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 32)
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
	if not car:
		return

	var pressed := {"left": false, "right": false, "gas": false, "brake": false, "nitro": false}
	for pos in active_touches.values():
		for zone in touch_zones:
			var rect: Rect2 = zone["node"].get_global_rect()
			if rect.has_point(pos):
				pressed[zone["action"]] = true

	# Visual highlight saat ditekan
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
	if car and car.has_method("get_speed_kmh"):
		speed_label.text = "%d KM/H" % car.get_speed_kmh()
		nitro_bar.value = car.nitro
