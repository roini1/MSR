extends Control

var tab_race_btn: Button
var tab_sandbox_btn: Button
var hero_title_lbl: Label
var hero_sub_lbl: Label
var car_badge_lbl: Label
var status_lbl: Label

var garage_overlay: PanelContainer
var car_label: Label
var car_index_label: Label
var force_bar: ProgressBar
var steer_bar: ProgressBar
var nitro_bar: ProgressBar
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

var current_mode := "suramadu"

func _ready() -> void:
	if get_node_or_null("/root/GameState") != null:
		current_mode = get_node("/root/GameState").selected_mode
	_build_ui()
	_refresh_ui()

func _make_box(bg: Color, border: Color, radius := 18, border_w := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	return s

func _make_pill_style(bg: Color, border: Color, radius := 22, border_w := 1) -> StyleBoxFlat:
	var s := _make_box(bg, border, radius, border_w)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func _style_tab(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", _make_pill_style(Color(0.95, 0.96, 0.98, 1.0), Color(1, 1, 1, 1), 20, 0))
		btn.add_theme_stylebox_override("hover", _make_pill_style(Color(1.0, 1.0, 1.0, 1.0), Color(1, 1, 1, 1), 20, 0))
		btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.86, 0.88, 0.92, 1.0), Color(1, 1, 1, 1), 20, 0))
		btn.add_theme_color_override("font_color", Color(0.06, 0.08, 0.12))
	else:
		btn.add_theme_stylebox_override("normal", _make_pill_style(Color(0.10, 0.12, 0.16, 0.65), Color(0.30, 0.34, 0.42, 0.55), 20, 1))
		btn.add_theme_stylebox_override("hover", _make_pill_style(Color(0.18, 0.21, 0.28, 0.85), Color(0.48, 0.54, 0.64, 0.75), 20, 1))
		btn.add_theme_stylebox_override("pressed", _make_pill_style(Color(0.12, 0.14, 0.19, 0.9), Color(0.48, 0.54, 0.64, 0.75), 20, 1))
		btn.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	btn.add_theme_font_size_override("font_size", 15)

func _style_bottom_pill(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	btn.add_theme_stylebox_override("normal", _make_pill_style(bg, border, 20, 1))
	btn.add_theme_stylebox_override("hover", _make_pill_style(bg.lightened(0.12), border.lightened(0.2), 20, 1))
	btn.add_theme_stylebox_override("pressed", _make_pill_style(bg.darkened(0.15), border, 20, 1))
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_font_size_override("font_size", 14)

func _build_ui() -> void:
	# Latar belakang hitam kebiruan pekat ala launcher konsol
	var bg := ColorRect.new()
	bg.color = Color(0.04, 0.05, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# === TOP BAR ===
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 14)
	root.add_child(top_bar)

	# Grup tab kiri (L1 / BALAP / SANDBOX / R1)
	var tabs_wrap := HBoxContainer.new()
	tabs_wrap.add_theme_constant_override("separation", 8)
	tabs_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(tabs_wrap)

	var l1_lbl := Label.new()
	l1_lbl.text = " L1 "
	l1_lbl.add_theme_font_size_override("font_size", 12)
	l1_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))
	tabs_wrap.add_child(l1_lbl)

	tab_race_btn = Button.new()
	tab_race_btn.text = "SURAMADU"
	tab_race_btn.pressed.connect(func(): _set_mode("suramadu"))
	tabs_wrap.add_child(tab_race_btn)

	tab_sandbox_btn = Button.new()
	tab_sandbox_btn.text = "SANDBOX"
	tab_sandbox_btn.pressed.connect(func(): _set_mode("sandbox"))
	tabs_wrap.add_child(tab_sandbox_btn)

	var r1_lbl := Label.new()
	r1_lbl.text = " R1 "
	r1_lbl.add_theme_font_size_override("font_size", 12)
	r1_lbl.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))
	tabs_wrap.add_child(r1_lbl)

	# Kartu info tengah (gaya banner pill)
	var news_card := PanelContainer.new()
	news_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var news_style := _make_box(Color(0.08, 0.10, 0.15, 0.92), Color(0.22, 0.27, 0.36, 0.7), 22, 1)
	news_style.content_margin_left = 18
	news_style.content_margin_right = 18
	news_style.content_margin_top = 8
	news_style.content_margin_bottom = 8
	news_card.add_theme_stylebox_override("panel", news_style)
	top_bar.add_child(news_card)

	var news_vb := VBoxContainer.new()
	news_vb.add_theme_constant_override("separation", 0)
	news_card.add_child(news_vb)

	var n_title := Label.new()
	n_title.text = "Madura Street Racing"
	n_title.add_theme_font_size_override("font_size", 14)
	n_title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	news_vb.add_child(n_title)

	var n_sub := Label.new()
	n_sub.text = "Tap kartu utama untuk langsung melaju"
	n_sub.add_theme_font_size_override("font_size", 11)
	n_sub.add_theme_color_override("font_color", Color(0.55, 0.65, 0.78))
	news_vb.add_child(n_sub)

	# Kartu kanan (info mobil aktif / tombol buka garasi)
	var profile_btn := Button.new()
	profile_btn.text = "GARASI • MOBIL"
	profile_btn.custom_minimum_size = Vector2(180, 44)
	_style_bottom_pill(profile_btn, Color(0.09, 0.11, 0.16, 0.95), Color(0.26, 0.32, 0.42, 0.8), Color(0.94, 0.96, 1.0))
	profile_btn.pressed.connect(_toggle_garage)
	top_bar.add_child(profile_btn)

	# === CENTER HERO CARD ===
	var hero := Button.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_normal := _make_box(Color(0.08, 0.12, 0.20, 1.0), Color(0.24, 0.32, 0.44, 0.8), 22, 1)
	var hero_hover := _make_box(Color(0.11, 0.16, 0.26, 1.0), Color(0.32, 0.72, 0.98, 0.95), 22, 2)
	hero.add_theme_stylebox_override("normal", hero_normal)
	hero.add_theme_stylebox_override("hover", hero_hover)
	hero.add_theme_stylebox_override("pressed", hero_hover)
	hero.add_theme_stylebox_override("focus", hero_hover)
	hero.pressed.connect(_start_game)
	root.add_child(hero)

	# Gambar background opsional jika user menambahkan res://assets/ui/hero_bg.jpg
	if ResourceLoader.exists("res://assets/ui/hero_bg.jpg"):
		var tex_rect := TextureRect.new()
		tex_rect.texture = load("res://assets/ui/hero_bg.jpg")
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(tex_rect)

	# Lapisan gradasi gelap di kiri bawah agar teks PLAY tetap tajam
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.05, 0.09, 0.58)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(shade)

	# Aksen glow garis atas kiri di dalam hero
	var glow_bar := ColorRect.new()
	glow_bar.color = Color(0.20, 0.78, 0.98, 0.9)
	glow_bar.anchor_top = 1.0
	glow_bar.anchor_bottom = 1.0
	glow_bar.offset_left = 34
	glow_bar.offset_top = -114
	glow_bar.offset_right = 66
	glow_bar.offset_bottom = -109
	glow_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(glow_bar)

	# Badge kecil kanan atas (App v1.0 • Car)
	var badge := PanelContainer.new()
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.offset_left = -230
	badge.offset_top = 20
	badge.offset_right = -24
	badge.offset_bottom = 52
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_stylebox_override("panel", _make_pill_style(Color(0.04, 0.06, 0.10, 0.78), Color(0.32, 0.44, 0.58, 0.65), 14, 1))
	hero.add_child(badge)

	car_badge_lbl = Label.new()
	car_badge_lbl.text = "MSR v1.0 • Data: Ready"
	car_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_badge_lbl.add_theme_font_size_override("font_size", 12)
	car_badge_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	badge.add_child(car_badge_lbl)

	# Teks PLAY & Subjudul di kiri bawah Hero Card
	var hero_text := VBoxContainer.new()
	hero_text.anchor_top = 1.0
	hero_text.anchor_bottom = 1.0
	hero_text.offset_left = 34
	hero_text.offset_top = -102
	hero_text.offset_right = 620
	hero_text.offset_bottom = -26
	hero_text.add_theme_constant_override("separation", 4)
	hero_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(hero_text)

	hero_title_lbl = Label.new()
	hero_title_lbl.text = "PLAY"
	hero_title_lbl.add_theme_font_size_override("font_size", 36)
	hero_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0))
	hero_text.add_child(hero_title_lbl)

	hero_sub_lbl = Label.new()
	hero_sub_lbl.text = "Madura Street Racing • Suramadu Bridge"
	hero_sub_lbl.add_theme_font_size_override("font_size", 16)
	hero_sub_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.95))
	hero_text.add_child(hero_sub_lbl)

	# === BOTTOM BAR ===
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 10)
	root.add_child(bottom_bar)

	status_lbl = Label.new()
	status_lbl.text = "Game ready."
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.add_theme_font_size_override("font_size", 15)
	status_lbl.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	bottom_bar.add_child(status_lbl)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT GAME"
	_style_bottom_pill(exit_btn, Color(0.10, 0.12, 0.16, 0.9), Color(0.28, 0.32, 0.40, 0.8), Color(0.92, 0.94, 0.98))
	exit_btn.pressed.connect(func(): get_tree().quit())
	bottom_bar.add_child(exit_btn)

	var upgrade_btn := Button.new()
	upgrade_btn.text = "GARASI / UPGRADE"
	_style_bottom_pill(upgrade_btn, Color(0.09, 0.16, 0.24, 0.95), Color(0.20, 0.68, 0.88, 0.9), Color(0.88, 0.96, 1.0))
	upgrade_btn.pressed.connect(_toggle_garage)
	bottom_bar.add_child(upgrade_btn)

	var select_btn := Button.new()
	select_btn.text = "▶  PLAY"
	_style_bottom_pill(select_btn, Color(0.94, 0.96, 0.99, 1.0), Color(1.0, 1.0, 1.0, 1.0), Color(0.05, 0.08, 0.12))
	select_btn.pressed.connect(_start_game)
	bottom_bar.add_child(select_btn)

	_build_garage_overlay()

func _build_garage_overlay() -> void:
	garage_overlay = PanelContainer.new()
	garage_overlay.visible = false
	garage_overlay.anchor_left = 0.5
	garage_overlay.anchor_right = 0.5
	garage_overlay.anchor_top = 0.5
	garage_overlay.anchor_bottom = 0.5
	garage_overlay.offset_left = -260
	garage_overlay.offset_right = 260
	garage_overlay.offset_top = -185
	garage_overlay.offset_bottom = 185

	var p_style := _make_box(Color(0.07, 0.09, 0.14, 0.97), Color(0.24, 0.68, 0.94, 0.85), 20, 2)
	p_style.content_margin_left = 22
	p_style.content_margin_right = 22
	p_style.content_margin_top = 18
	p_style.content_margin_bottom = 18
	garage_overlay.add_theme_stylebox_override("panel", p_style)
	add_child(garage_overlay)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	garage_overlay.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)

	var title := Label.new()
	title.text = "GARASI & UPGRADE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.98, 0.80, 0.24))
	head.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "✕"
	_style_bottom_pill(close_btn, Color(0.16, 0.19, 0.26), Color(0.4, 0.46, 0.56), Color(1, 1, 1))
	close_btn.pressed.connect(func(): garage_overlay.visible = false)
	head.add_child(close_btn)

	# Selector mobil
	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 10)
	vb.add_child(car_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	_style_bottom_pill(prev_btn, Color(0.12, 0.18, 0.28), Color(0.28, 0.58, 0.86), Color(1, 1, 1))
	prev_btn.pressed.connect(func(): _change_car(-1))
	car_row.add_child(prev_btn)

	var name_box := VBoxContainer.new()
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	car_row.add_child(name_box)

	car_label = Label.new()
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_label.add_theme_font_size_override("font_size", 19)
	name_box.add_child(car_label)

	car_index_label = Label.new()
	car_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	car_index_label.add_theme_font_size_override("font_size", 12)
	car_index_label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.84))
	name_box.add_child(car_index_label)

	var next_btn := Button.new()
	next_btn.text = "▶"
	_style_bottom_pill(next_btn, Color(0.12, 0.18, 0.28), Color(0.28, 0.58, 0.86), Color(1, 1, 1))
	next_btn.pressed.connect(func(): _change_car(1))
	car_row.add_child(next_btn)

	force_bar = _make_stat_bar(vb, "MESIN", 6200.0, Color(0.95, 0.34, 0.24))
	steer_bar = _make_stat_bar(vb, "HANDLING", 0.65, Color(0.20, 0.78, 0.96))
	nitro_bar = _make_stat_bar(vb, "NITRO", 2.6, Color(0.98, 0.72, 0.18))

	engine_btn = Button.new()
	_style_bottom_pill(engine_btn, Color(0.14, 0.18, 0.26), Color(0.88, 0.34, 0.24), Color(1, 1, 1))
	engine_btn.pressed.connect(func():
		GameState.engine_level = (GameState.engine_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(engine_btn)

	handling_btn = Button.new()
	_style_bottom_pill(handling_btn, Color(0.14, 0.18, 0.26), Color(0.22, 0.74, 0.94), Color(1, 1, 1))
	handling_btn.pressed.connect(func():
		GameState.handling_level = (GameState.handling_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(handling_btn)

	nitro_btn = Button.new()
	_style_bottom_pill(nitro_btn, Color(0.14, 0.18, 0.26), Color(0.96, 0.70, 0.18), Color(1, 1, 1))
	nitro_btn.pressed.connect(func():
		GameState.nitro_level = (GameState.nitro_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(nitro_btn)

func _make_stat_bar(parent: VBoxContainer, label_txt: String, max_val: float, fill_col: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(82, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.94))
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = max_val
	bar.show_percentage = false

	var bg_s := _make_box(Color(0.10, 0.13, 0.20), Color(0, 0, 0, 0), 7, 0)
	var fl_s := _make_box(fill_col, Color(0, 0, 0, 0), 7, 0)
	bar.add_theme_stylebox_override("background", bg_s)
	bar.add_theme_stylebox_override("fill", fl_s)
	row.add_child(bar)
	return bar

func _set_mode(mode: String) -> void:
	current_mode = mode
	if get_node_or_null("/root/GameState") != null:
		get_node("/root/GameState").selected_mode = mode
	_refresh_ui()

func _toggle_garage() -> void:
	garage_overlay.visible = not garage_overlay.visible

func _change_car(dir: int) -> void:
	var count: int = GameState.car_catalog.size()
	GameState.selected_car_index = (GameState.selected_car_index + dir + count) % count
	_refresh_ui()

func _refresh_ui() -> void:
	_style_tab(tab_race_btn, current_mode == "suramadu")
	_style_tab(tab_sandbox_btn, current_mode == "sandbox")

	var car: Dictionary = GameState.get_selected_car()
	var total: int = GameState.car_catalog.size()
	var mode_txt := "Suramadu Bridge" if current_mode == "suramadu" else "Pulau Madura Sandbox"

	hero_sub_lbl.text = "Madura Street Racing • %s • %s" % [mode_txt, str(car["name"])]
	car_badge_lbl.text = "MSR v1.0 • %s" % str(car["name"])

	car_label.text = str(car["name"])
	car_index_label.text = "Mobil %d / %d" % [GameState.selected_car_index + 1, total]
	force_bar.value = GameState.get_engine_force()
	steer_bar.value = GameState.get_steer_angle()
	nitro_bar.value = GameState.get_nitro_boost()

	engine_btn.text = "UPGRADE MESIN  [ Lv %d / 5 ]" % GameState.engine_level
	handling_btn.text = "UPGRADE HANDLING  [ Lv %d / 5 ]" % GameState.handling_level
	nitro_btn.text = "UPGRADE NITRO  [ Lv %d / 5 ]" % GameState.nitro_level

func _start_game() -> void:
	if get_node_or_null("/root/GameState") != null:
		get_node("/root/GameState").selected_mode = current_mode
	get_tree().change_scene_to_file("res://scenes/main.tscn")
