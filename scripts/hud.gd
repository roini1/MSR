car = get_parent().get_node_or_null("PlayerCar")
extends CanvasLayer

var car: Node3D
var speed_label: Label
var nitro_bar: ProgressBar

func _ready() -> void:
	_build_ui()

func _build_ui() -> void:
	# Speedometer kanan bawah
	speed_label = Label.new()
	speed_label.text = "0 KM/H"
	speed_label.add_theme_font_size_override("font_size", 42)
	speed_label.anchor_left = 1.0
	speed_label.anchor_right = 1.0
	speed_label.anchor_top = 1.0
	speed_label.anchor_bottom = 1.0
	speed_label.offset_left = -220
	speed_label.offset_top = -170
	speed_label.offset_right = -24
	speed_label.offset_bottom = -110
	add_child(speed_label)

	# Nitro Bar
	nitro_bar = ProgressBar.new()
	nitro_bar.min_value = 0
	nitro_bar.max_value = 100
	nitro_bar.value = 100
	nitro_bar.show_percentage = false
	nitro_bar.anchor_left = 1.0
	nitro_bar.anchor_right = 1.0
	nitro_bar.anchor_top = 1.0
	nitro_bar.anchor_bottom = 1.0
	nitro_bar.offset_left = -220
	nitro_bar.offset_top = -110
	nitro_bar.offset_right = -24
	nitro_bar.offset_bottom = -92
	add_child(nitro_bar)

	# Tombol Kiri & Kanan
	_make_btn("<", Vector2(30, -130), Vector2(110, 95), 0.0, 1.0,
		func(): if car: car.steer_input = 1.0,
		func(): if car: car.steer_input = 0.0)
	_make_btn(">", Vector2(155, -130), Vector2(110, 95), 0.0, 1.0,
		func(): if car: car.steer_input = -1.0,
		func(): if car: car.steer_input = 0.0)

	# Tombol Gas, Drift/Rem, Nitro
	_make_btn("GAS", Vector2(-120, -230), Vector2(95, 95), 1.0, 1.0,
		func(): if car: car.throttle_input = 1.0,
		func(): if car: car.throttle_input = 0.0)
	_make_btn("REM", Vector2(-230, -80), Vector2(95, 65), 1.0, 1.0,
		func(): if car: car.brake_input = 1.0; car.drift_input = true,
		func(): if car: car.brake_input = 0.0; car.drift_input = false)
	_make_btn("NOS", Vector2(-120, -80), Vector2(95, 65), 1.0, 1.0,
		func(): if car: car.nitro_input = true,
		func(): if car: car.nitro_input = false)

func _make_btn(text: String, pos: Vector2, sz: Vector2, ax: float, ay: float, on_down: Callable, on_up: Callable) -> void:
	var btn := Button.new()
	btn.text = text
	btn.anchor_left = ax
	btn.anchor_right = ax
	btn.anchor_top = ay
	btn.anchor_bottom = ay
	btn.offset_left = pos.x
	btn.offset_top = pos.y
	btn.offset_right = pos.x + sz.x
	btn.offset_bottom = pos.y + sz.y
	btn.button_down.connect(on_down)
	btn.button_up.connect(on_up)
	add_child(btn)

func _process(_delta: float) -> void:
	if car and car.has_method("get_speed_kmh"):
		speed_label.text = "%d KM/H" % car.get_speed_kmh()
		nitro_bar.value = car.nitro
