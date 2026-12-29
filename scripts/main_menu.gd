extends Control

var car_label: Label
var stats_label: Label
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

func _ready() -> void:
	_build_ui()
	_refresh_labels()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.09, 0.14, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	var title := Label.new()
	title.text = "MADURA STREET RACING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	root.add_child(title)

	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 28)
	root.add_child(content)

	# Panel kiri: Pilih Mobil & Modifikasi
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 12)
	content.add_child(left)

	var car_header := Label.new()
	car_header.text = "PILIH MOBIL & UPGRADE"
	car_header.add_theme_font_size_override("font_size", 24)
	left.add_child(car_header)

	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 12)
	left.add_child(car_row)

	var prev_btn := Button.new()
	prev_btn.text = "<"
	prev_btn.custom_minimum_size = Vector2(64, 52)
	prev_btn.pressed.connect(func(): _change_car(-1))
	car_row.add_child(prev_btn)

	car_label = Label.new()
	car_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_label.add_theme_font_size_override("font_size", 22)
	car_row.add_child(car_label)

	var next_btn := Button.new()
	next_btn.text = ">"
	next_btn.custom_minimum_size = Vector2(64, 52)
	next_btn.pressed.connect(func(): _change_car(1))
	car_row.add_child(next_btn)

	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 18)
	left.add_child(stats_label)

	engine_btn = Button.new()
	engine_btn.custom_minimum_size = Vector2(0, 50)
	engine_btn.pressed.connect(func():
		GameState.engine_level = (GameState.engine_level + 1) % 6
		_refresh_labels()
	)
	left.add_child(engine_btn)

	handling_btn = Button.new()
	handling_btn.custom_minimum_size = Vector2(0, 50)
	handling_btn.pressed.connect(func():
		GameState.handling_level = (GameState.handling_level + 1) % 6
		_refresh_labels()
	)
	left.add_child(handling_btn)

	nitro_btn = Button.new()
	nitro_btn.custom_minimum_size = Vector2(0, 50)
	nitro_btn.pressed.connect(func():
		GameState.nitro_level = (GameState.nitro_level + 1) % 6
		_refresh_labels()
	)
	left.add_child(nitro_btn)

	# Panel kanan: Pilih Lintasan & Mode
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	content.add_child(right)

	var mode_header := Label.new()
	mode_header.text = "PILIH LINTASAN / MODE"
	mode_header.add_theme_font_size_override("font_size", 24)
	right.add_child(mode_header)

	var race_btn := Button.new()
	race_btn.text = "BALAP: JEMBATAN SURAMADU"
	race_btn.custom_minimum_size = Vector2(0, 82)
	race_btn.pressed.connect(func(): _start_game("suramadu"))
	right.add_child(race_btn)

	var sandbox_btn := Button.new()
	sandbox_btn.text = "SANDBOX: JELAJAH PULAU MADURA"
	sandbox_btn.custom_minimum_size = Vector2(0, 82)
	sandbox_btn.pressed.connect(func(): _start_game("sandbox"))
	right.add_child(sandbox_btn)

func _change_car(dir: int) -> void:
	var count := GameState.car_catalog.size()
	GameState.selected_car_index = (GameState.selected_car_index + dir + count) % count
	_refresh_labels()

func _refresh_labels() -> void:
	var car := GameState.get_selected_car()
	car_label.text = str(car["name"])
	stats_label.text = "Force: %.0f | Steer: %.2f | Nitro: x%.2f" % [
		GameState.get_engine_force(),
		GameState.get_steer_angle(),
		GameState.get_nitro_boost()
	]
	engine_btn.text = "Upgrade Mesin (Lv %d / 5)" % GameState.engine_level
	handling_btn.text = "Upgrade Handling (Lv %d / 5)" % GameState.handling_level
	nitro_btn.text = "Upgrade Nitro (Lv %d / 5)" % GameState.nitro_level

func _start_game(mode: String) -> void:
	GameState.selected_mode = mode
	get_tree().change_scene_to_file("res://scenes/main.tscn")
