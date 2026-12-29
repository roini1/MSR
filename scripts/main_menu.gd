extends Control

var car_label: Label
var car_index_label: Label
var force_bar: ProgressBar
var steer_bar: ProgressBar
var nitro_bar: ProgressBar
var force_val_label: Label
var steer_val_label: Label
var nitro_val_label: Label
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

func _ready() -> void:
	_build_ui()
	_refresh_ui()

func _make_panel_style(bg: Color, border: Color, radius := 16, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 16
	s.content_margin_bottom = 16
	return s

func _make_button_style(bg: Color, border: Color, radius := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s

func _apply_button_theme(btn: Button, normal_bg: Color, hover_bg: Color, border: Color, font_size := 18) -> void:
	btn.add_theme_stylebox_override("normal", _make_button_style(normal_bg, border))
	btn.add_theme_stylebox_override("hover", _make_button_style(hover_bg, border.lightened(0.2)))
	btn.add_theme_stylebox_override("pressed", _make_button_style(normal_bg.darkened(0.2), border.lightened(0.3)))
	btn.add_theme_stylebox_override("focus", _make_button_style(hover_bg, border.lightened(0.25)))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))

func _make_stat_bar(parent: VBoxContainer, title_text: String, max_val: float, fill_color: Color) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = title_text
	lbl.custom_minimum_size = Vector2(96, 0)
	lbl.add_theme_font_size_override("font_size", 16)
	lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 18)
	bar.max_value = max_val
	bar.show_percentage = false

	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.08, 0.12, 0.18)
	bg_style.set_corner_radius_all(9)
	bar.add_theme_stylebox_override("background", bg_style)

	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = fill_color
	fill_style.set_corner_radius_all(9)
	bar.add_theme_stylebox_override("fill", fill_style)
	row.add_child(bar)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(64, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 15)
	val_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	row.add_child(val_lbl)

	return [bar, val_lbl]

func _build_ui() -> void:
	# Latar belakang gradasi gelap racing
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.06, 0.11, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Aksen garis atas
	var top_accent := ColorRect.new()
	top_accent.color = Color(0.12, 0.62, 0.95, 1.0)
	top_accent.anchor_right = 1.0
	top_accent.offset_bottom = 5.0
	add_child(top_accent)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 18)
	margin.add_child(root)

	# Header Judul
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	root.add_child(header)

	var title := Label.new()
	title.text = "MADURA STREET RACING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	header.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "SURAMADU HIGHWAY & MADURA SANDBOX"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color(0.32, 0.74, 0.98))
	header.add_child(subtitle)

	# Konten 2 kolom
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 24)
	root.add_child(content)

	# === PANEL KIRI: GARASI & UPGRADE ===
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.18, 0.96), Color(0.18, 0.30, 0.46)))
	content.add_child(left_panel)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left_panel.add_child(left)

	var car_header := Label.new()
	car_header.text = "GARASI & UPGRADE"
	car_header.add_theme_font_size_override("font_size", 20)
	car_header.add_theme_color_override("font_color", Color(0.98, 0.78, 0.24))
	left.add_child(car_header)

	# Selector Mobil
	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 10)
	left.add_child(car_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(58, 54)
	_apply_button_theme(prev_btn, Color(0.12, 0.18, 0.28), Color(0.18, 0.28, 0.44), Color(0.28, 0.56, 0.85), 20)
	prev_btn.pressed.connect(func(): _change_car(-1))
	car_row.add_child(prev_btn)

	var car_name_box := VBoxContainer.new()
	car_name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_name_box.alignment = BoxContainer.ALIGNMENT_CENTER
	car_row.add_child(car_name_box)

	car_label = Label.new()
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_label.add_theme_font_size_override("font_size", 22)
	car_label.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	car_name_box.add_child(car_label)

	car_index_label = Label.new()
	car_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_index_label.add_theme_font_size_override("font_size", 13)
	car_index_label.add_theme_color_override("font_color", Color(0.58, 0.68, 0.80))
	car_name_box.add_child(car_index_label)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(58, 54)
	_apply_button_theme(next_btn, Color(0.12, 0.18, 0.28), Color(0.18, 0.28, 0.44), Color(0.28, 0.56, 0.85), 20)
	next_btn.pressed.connect(func(): _change_car(1))
	car_row.add_child(next_btn)

	# Bar Statistik
	var stats_box := VBoxContainer.new()
	stats_box.add_theme_constant_override("separation", 8)
	left.add_child(stats_box)

	var f_res := _make_stat_bar(stats_box, "MESIN", 6200.0, Color(0.95, 0.34, 0.24))
	force_bar = f_res[0]
	force_val_label = f_res[1]

	var s_res := _make_stat_bar(stats_box, "HANDLING", 0.65, Color(0.20, 0.78, 0.96))
	steer_bar = s_res[0]
	steer_val_label = s_res[1]

	var n_res := _make_stat_bar(stats_box, "NITRO", 2.6, Color(0.98, 0.72, 0.18))
	nitro_bar = n_res[0]
	nitro_val_label = n_res[1]

	# Tombol Upgrade
	engine_btn = Button.new()
	engine_btn.custom_minimum_size = Vector2(0, 48)
	_apply_button_theme(engine_btn, Color(0.14, 0.18, 0.26), Color(0.22, 0.28, 0.40), Color(0.88, 0.34, 0.24), 17)
	engine_btn.pressed.connect(func():
		GameState.engine_level = (GameState.engine_level + 1) % 6
		_refresh_ui()
	)
	left.add_child(engine_btn)

	handling_btn = Button.new()
	handling_btn.custom_minimum_size = Vector2(0, 48)
	_apply_button_theme(handling_btn, Color(0.14, 0.18, 0.26), Color(0.22, 0.28, 0.40), Color(0.22, 0.74, 0.94), 17)
	handling_btn.pressed.connect(func():
		GameState.handling_level = (GameState.handling_level + 1) % 6
		_refresh_ui()
	)
	left.add_child(handling_btn)

	nitro_btn = Button.new()
	nitro_btn.custom_minimum_size = Vector2(0, 48)
	_apply_button_theme(nitro_btn, Color(0.14, 0.18, 0.26), Color(0.22, 0.28, 0.40), Color(0.96, 0.70, 0.18), 17)
	nitro_btn.pressed.connect(func():
		GameState.nitro_level = (GameState.nitro_level + 1) % 6
		_refresh_ui()
	)
	left.add_child(nitro_btn)

	# === PANEL KANAN: PILIH LINTASAN & MODE ===
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.11, 0.18, 0.96), Color(0.18, 0.30, 0.46)))
	content.add_child(right_panel)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 18)
	right_panel.add_child(right)

	var mode_header := Label.new()
	mode_header.text = "PILIH LINTASAN & MODE"
	mode_header.add_theme_font_size_override("font_size", 20)
	mode_header.add_theme_color_override("font_color", Color(0.32, 0.78, 0.98))
	right.add_child(mode_header)

	var race_btn := Button.new()
	race_btn.text = "🏁  BALAP: JEMBATAN SURAMADU\nLintasan lurus 2.4 KM + gerbang finish"
	race_btn.custom_minimum_size = Vector2(0, 110)
	_apply_button_theme(race_btn, Color(0.08, 0.34, 0.56), Color(0.12, 0.46, 0.74), Color(0.26, 0.76, 1.0), 20)
	race_btn.pressed.connect(func(): _start_game("suramadu"))
	right.add_child(race_btn)

	var sandbox_btn := Button.new()
	sandbox_btn.text = "🗺️  SANDBOX: PULAU MADURA\nJelajah bebas dataran luas tanpa batas"
	sandbox_btn.custom_minimum_size = Vector2(0, 110)
	_apply_button_theme(sandbox_btn, Color(0.10, 0.38, 0.24), Color(0.14, 0.50, 0.32), Color(0.28, 0.88, 0.54), 20)
	sandbox_btn.pressed.connect(func(): _start_game("sandbox"))
	right.add_child(sandbox_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)

	var tip := Label.new()
	tip.text = "Tips: Geser layar kosong saat bermain untuk memutar kamera"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size", 14)
	tip.add_theme_color_override("font_color", Color(0.58, 0.68, 0.80))
	right.add_child(tip)

func _change_car(dir: int) -> void:
	var count: int = GameState.car_catalog.size()
	GameState.selected_car_index = (GameState.selected_car_index + dir + count) % count
	_refresh_ui()

func _refresh_ui() -> void:
	var car: Dictionary = GameState.get_selected_car()
	var total: int = GameState.car_catalog.size()
	car_label.text = str(car["name"])
	car_index_label.text = "Mobil %d / %d" % [GameState.selected_car_index + 1, total]

	var force_val: float = GameState.get_engine_force()
	var steer_val: float = GameState.get_steer_angle()
	var nitro_val: float = GameState.get_nitro_boost()

	force_bar.value = force_val
	force_val_label.text = "%.0f" % force_val

	steer_bar.value = steer_val
	steer_val_label.text = "%.2f" % steer_val

	nitro_bar.value = nitro_val
	nitro_val_label.text = "x%.2f" % nitro_val

	engine_btn.text = "UPGRADE MESIN   [ Lv %d / 5 ]" % GameState.engine_level
	handling_btn.text = "UPGRADE HANDLING   [ Lv %d / 5 ]" % GameState.handling_level
	nitro_btn.text = "UPGRADE NITRO   [ Lv %d / 5 ]" % GameState.nitro_level

func _start_game(mode: String) -> void:
	GameState.selected_mode = mode
	get_tree().change_scene_to_file("res://scenes/main.tscn")
