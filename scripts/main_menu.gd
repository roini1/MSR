
extends Control

# =========================================================
# MADURA STREET RACING - MAIN MENU
# =========================================================

const CAR_MODEL_PATH := "res://assets/cars/player_car.glb"
const GAME_SCENE_PATH := "res://scenes/main.tscn"

var current_mode := "suramadu"

# UI
var tab_race_btn: Button
var tab_sandbox_btn: Button
var hero_title_lbl: Label
var hero_sub_lbl: Label
var car_badge_lbl: Label
var status_lbl: Label

# Garage
var garage_overlay: PanelContainer
var car_label: Label
var car_index_label: Label
var force_bar: ProgressBar
var steer_bar: ProgressBar
var nitro_bar: ProgressBar
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

# 3D Preview
var preview_pivot: Node3D
var preview_car: Node3D
var preview_camera: Camera3D


func _ready() -> void:
	if get_node_or_null("/root/GameState") != null:
		current_mode = GameState.selected_mode

	_build_ui()
	_refresh_ui()


func _process(delta: float) -> void:
	if is_instance_valid(preview_pivot):
		preview_pivot.rotate_y(delta * 0.22)


# =========================================================
# STYLE HELPERS
# =========================================================

func _make_box(
	bg: Color,
	border: Color,
	radius := 18,
	border_w := 1
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	return s


func _make_pill_style(
	bg: Color,
	border: Color,
	radius := 22,
	border_w := 1
) -> StyleBoxFlat:
	var s := _make_box(bg, border, radius, border_w)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


func _style_tab(btn: Button, active: bool) -> void:
	if active:
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(Color(0.94, 0.95, 0.98), Color.WHITE, 20, 0)
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(Color.WHITE, Color.WHITE, 20, 0)
		)
		btn.add_theme_color_override("font_color", Color(0.05, 0.07, 0.10))
	else:
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(
				Color(0.10, 0.12, 0.17),
				Color(0.30, 0.34, 0.42),
				20, 1
			)
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(
				Color(0.18, 0.21, 0.28),
				Color(0.48, 0.54, 0.64),
				20, 1
			)
		)
		btn.add_theme_color_override(
			"font_color",
			Color(0.76, 0.80, 0.86)
		)

	btn.add_theme_font_size_override("font_size", 15)


func _style_button(
	btn: Button,
	bg: Color,
	border: Color,
	font_col: Color
) -> void:
	btn.add_theme_stylebox_override(
		"normal",
		_make_pill_style(bg, border)
	)
	btn.add_theme_stylebox_override(
		"hover",
		_make_pill_style(bg.lightened(0.12), border.lightened(0.2))
	)
	btn.add_theme_stylebox_override(
		"pressed",
		_make_pill_style(bg.darkened(0.15), border)
	)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_font_size_override("font_size", 14)


# =========================================================
# MAIN UI
# =========================================================

func _build_ui() -> void:
	# Background
	var bg := ColorRect.new()
	bg.color = Color(0.025, 0.035, 0.055)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# TOP BAR
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 10)
	root.add_child(top_bar)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	top_bar.add_child(tabs)

	tab_race_btn = Button.new()
	tab_race_btn.text = "SURAMADU"
	tab_race_btn.pressed.connect(
		func(): _set_mode("suramadu")
	)
	tabs.add_child(tab_race_btn)

	tab_sandbox_btn = Button.new()
	tab_sandbox_btn.text = "SANDBOX"
	tab_sandbox_btn.pressed.connect(
		func(): _set_mode("sandbox")
	)
	tabs.add_child(tab_sandbox_btn)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(title_box)

	var game_title := Label.new()
	game_title.text = "MADURA STREET RACING"
	game_title.add_theme_font_size_override("font_size", 17)
	game_title.add_theme_color_override("font_color", Color.WHITE)
	title_box.add_child(game_title)

	var game_subtitle := Label.new()
	game_subtitle.text = "DRIVE YOUR OWN STORY"
	game_subtitle.add_theme_font_size_override("font_size", 10)
	game_subtitle.add_theme_color_override(
		"font_color", Color(0.55, 0.65, 0.78)
	)
	title_box.add_child(game_subtitle)

	var garage_top_btn := Button.new()
	garage_top_btn.text = "GARASI"
	garage_top_btn.custom_minimum_size = Vector2(130, 44)
	_style_button(
		garage_top_btn,
		Color(0.09, 0.11, 0.16),
		Color(0.30, 0.35, 0.44),
		Color.WHITE
	)
	garage_top_btn.pressed.connect(_toggle_garage)
	top_bar.add_child(garage_top_btn)

	# HERO CARD
	var hero := Button.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.custom_minimum_size = Vector2(0, 340)

	hero.add_theme_stylebox_override(
		"normal",
		_make_box(
			Color(0.055, 0.075, 0.11),
			Color(0.20, 0.27, 0.37),
			22, 1
		)
	)
	hero.add_theme_stylebox_override(
		"hover",
		_make_box(
			Color(0.075, 0.10, 0.15),
			Color(0.20, 0.65, 0.90),
			22, 2
		)
	)
	hero.add_theme_stylebox_override(
		"pressed",
		_make_box(
			Color(0.045, 0.06, 0.09),
			Color(0.20, 0.65, 0.90),
			22, 2
		)
	)
	hero.pressed.connect(_start_game)
	root.add_child(hero)

	# Optional background image
	if ResourceLoader.exists("res://assets/ui/hero_bg.jpg"):
		var bg_image := TextureRect.new()
		bg_image.texture = load("res://assets/ui/hero_bg.jpg")
		bg_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_image.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)
		bg_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hero.add_child(bg_image)

	# 3D CAR PREVIEW
	_build_car_preview(hero)

	# Dark text gradient overlay
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.045, 0.62)
	shade.anchor_left = 0.0
	shade.anchor_top = 0.55
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(shade)

	# Car badge
	var badge := Label.new()
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.offset_left = -260
	badge.offset_top = 20
	badge.offset_right = -24
	badge.offset_bottom = 52
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.text = "PORSCHE 911"
	badge.add_theme_font_size_override("font_size", 13)
	badge.add_theme_color_override(
		"font_color", Color(0.88, 0.93, 1.0)
	)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(badge)
	car_badge_lbl = badge

	# PLAY text
	var hero_text := VBoxContainer.new()
	hero_text.anchor_top = 1.0
	hero_text.anchor_bottom = 1.0
	hero_text.offset_left = 30
	hero_text.offset_top = -105
	hero_text.offset_right = 600
	hero_text.offset_bottom = -20
	hero_text.add_theme_constant_override("separation", 4)
	hero_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(hero_text)

	hero_title_lbl = Label.new()
	hero_title_lbl.text = "PLAY"
	hero_title_lbl.add_theme_font_size_override("font_size", 38)
	hero_title_lbl.add_theme_color_override("font_color", Color.WHITE)
	hero_text.add_child(hero_title_lbl)

	hero_sub_lbl = Label.new()
	hero_sub_lbl.text = "Madura Street Racing"
	hero_sub_lbl.add_theme_font_size_override("font_size", 15)
	hero_sub_lbl.add_theme_color_override(
		"font_color", Color(0.80, 0.87, 0.96)
	)
	hero_text.add_child(hero_sub_lbl)

	# BOTTOM BAR
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 10)
	root.add_child(bottom)

	status_lbl = Label.new()
	status_lbl.text = "GAME READY"
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.add_theme_font_size_override("font_size", 13)
	status_lbl.add_theme_color_override(
		"font_color", Color(0.65, 0.73, 0.84)
	)
	bottom.add_child(status_lbl)

	var upgrade_btn := Button.new()
	upgrade_btn.text = "GARASI / UPGRADE"
	_style_button(
		upgrade_btn,
		Color(0.08, 0.15, 0.22),
		Color(0.15, 0.60, 0.85),
		Color.WHITE
	)
	upgrade_btn.pressed.connect(_toggle_garage)
	bottom.add_child(upgrade_btn)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT"
	_style_button(
		exit_btn,
		Color(0.10, 0.12, 0.16),
		Color(0.30, 0.34, 0.42),
		Color.WHITE
	)
	exit_btn.pressed.connect(func(): get_tree().quit())
	bottom.add_child(exit_btn)

	_build_garage_overlay()


# =========================================================
# 3D PORSCHE PREVIEW
# =========================================================

func _build_car_preview(hero: Button) -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.z_index = 0
	hero.add_child(container)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)

	# Environment
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.62, 0.78)
	environment.ambient_light_energy = 0.8
	world_environment.environment = environment
	world.add_child(world_environment)

	# Main light
	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-40, -35, 0)
	key_light.light_energy = 1.7
	world.add_child(key_light)

	# Fill light
	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-4, 2, 3)
	fill_light.light_color = Color(0.35, 0.65, 1.0)
	fill_light.light_energy = 1.3
	fill_light.omni_range = 10.0
	world.add_child(fill_light)

	# Camera
	preview_camera = Camera3D.new()
	preview_camera.position = Vector3(0, 2.0, 7.5)
	preview_camera.fov = 45
	preview_camera.look_at(Vector3.ZERO)
	world.add_child(preview_camera)
	preview_camera.current = true

	# Rotating pivot
	preview_pivot = Node3D.new()
	world.add_child(preview_pivot)

	# Load Porsche
	if not ResourceLoader.exists(CAR_MODEL_PATH):
		push_warning("Porsche model tidak ditemukan: " + CAR_MODEL_PATH)
		return

	var packed_car := load(CAR_MODEL_PATH) as PackedScene

	if packed_car == null:
		push_warning("Gagal memuat PackedScene Porsche.")
		return

	preview_car = packed_car.instantiate() as Node3D

	if preview_car == null:
		push_warning("Root model Porsche bukan Node3D.")
		return

	preview_pivot.add_child(preview_car)

	# Fit model to preview camera
	call_deferred("_fit_preview_car")


func _fit_preview_car() -> void:
	if not is_instance_valid(preview_car):
		return

	preview_pivot.force_update_transform()
	preview_car.force_update_transform()

	var found_mesh := false
	var bounds := AABB()

	var meshes := []
	_collect_meshes(preview_car, meshes)

	for mesh_instance in meshes:
		var local_transform: Transform3D = (
			preview_pivot.global_transform.affine_inverse()
			* mesh_instance.global_transform
		)

		var mesh_bounds: AABB = (
			mesh_instance.get_aabb() * local_transform
		)

		if not found_mesh:
			bounds = mesh_bounds
			found_mesh = true
		else:
			bounds = bounds.merge(mesh_bounds)

	if not found_mesh:
		push_warning("Model Porsche tidak memiliki MeshInstance3D.")
		return

	var largest := maxf(
		bounds.size.x,
		maxf(bounds.size.y, bounds.size.z)
	)

	if largest <= 0.001:
		return

	var scale_factor := 4.0 / largest
	preview_car.scale = Vector3.ONE * scale_factor
	preview_car.position = -bounds.get_center() * scale_factor

	preview_camera.position = Vector3(0, 1.5, 7.5)
	preview_camera.look_at(Vector3(0, 0, 0))


func _collect_meshes(node: Node, result: Array) -> void:
	if node is MeshInstance3D:
		result.append(node)

	for child in node.get_children():
		_collect_meshes(child, result)


# =========================================================
# GARAGE
# =========================================================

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

	var panel_style := _make_box(
		Color(0.055, 0.075, 0.12, 0.98),
		Color(0.20, 0.60, 0.85),
		20, 2
	)
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 18
	panel_style.content_margin_bottom = 18

	garage_overlay.add_theme_stylebox_override(
		"panel", panel_style
	)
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
	title.add_theme_color_override(
		"font_color", Color(0.98, 0.80, 0.24)
	)
	head.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	_style_button(
		close_btn,
		Color(0.16, 0.19, 0.26),
		Color(0.4, 0.46, 0.56),
		Color.WHITE
	)
	close_btn.pressed.connect(
		func(): garage_overlay.visible = false
	)
	head.add_child(close_btn)

	# Car selector
	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 10)
	vb.add_child(car_row)

	var prev_btn := Button.new()
	prev_btn.text = "<"
	_style_button(
		prev_btn,
		Color(0.12, 0.18, 0.28),
		Color(0.28, 0.58, 0.86),
		Color.WHITE
	)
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
	car_index_label.add_theme_color_override(
		"font_color", Color(0.62, 0.72, 0.84)
	)
	name_box.add_child(car_index_label)

	var next_btn := Button.new()
	next_btn.text = ">"
	_style_button(
		next_btn,
		Color(0.12, 0.18, 0.28),
		Color(0.28, 0.58, 0.86),
		Color.WHITE
	)
	next_btn.pressed.connect(func(): _change_car(1))
	car_row.add_child(next_btn)

	force_bar = _make_stat_bar(
		vb, "MESIN", 6200.0, Color(0.95, 0.34, 0.24)
	)
	steer_bar = _make_stat_bar(
		vb, "HANDLING", 0.65, Color(0.20, 0.78, 0.96)
	)
	nitro_bar = _make_stat_bar(
		vb, "NITRO", 2.6, Color(0.98, 0.72, 0.18)
	)

	engine_btn = Button.new()
	_style_button(
		engine_btn,
		Color(0.14, 0.18, 0.26),
		Color(0.88, 0.34, 0.24),
		Color.WHITE
	)
	engine_btn.pressed.connect(func():
		GameState.engine_level = (GameState.engine_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(engine_btn)

	handling_btn = Button.new()
	_style_button(
		handling_btn,
		Color(0.14, 0.18, 0.26),
		Color(0.22, 0.74, 0.94),
		Color.WHITE
	)
	handling_btn.pressed.connect(func():
		GameState.handling_level = (GameState.handling_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(handling_btn)

	nitro_btn = Button.new()
	_style_button(
		nitro_btn,
		Color(0.14, 0.18, 0.26),
		Color(0.96, 0.70, 0.18),
		Color.WHITE
	)
	nitro_btn.pressed.connect(func():
		GameState.nitro_level = (GameState.nitro_level + 1) % 6
		_refresh_ui()
	)
	vb.add_child(nitro_btn)


func _make_stat_bar(
	parent: VBoxContainer,
	label_txt: String,
	max_val: float,
	fill_col: Color
) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(82, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override(
		"font_color", Color(0.76, 0.84, 0.94)
	)
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(0, 14)
	bar.max_value = max_val
	bar.show_percentage = false

	bar.add_theme_stylebox_override(
		"background",
		_make_box(Color(0.10, 0.13, 0.20), Color.TRANSPARENT, 7, 0)
	)
	bar.add_theme_stylebox_override(
		"fill",
		_make_box(fill_col, Color.TRANSPARENT, 7, 0)
	)
	row.add_child(bar)

	return bar


# =========================================================
# GAME FUNCTIONS
# =========================================================

func _set_mode(mode: String) -> void:
	current_mode = mode

	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = mode

	_refresh_ui()


func _toggle_garage() -> void:
	garage_overlay.visible = not garage_overlay.visible


func _change_car(dir: int) -> void:
	var count: int = GameState.car_catalog.size()

	if count <= 0:
		return

	GameState.selected_car_index = (
		GameState.selected_car_index + dir + count
	) % count

	_refresh_ui()


func _refresh_ui() -> void:
	if not is_instance_valid(tab_race_btn):
		return

	_style_tab(tab_race_btn, current_mode == "suramadu")
	_style_tab(tab_sandbox_btn, current_mode == "sandbox")

	var car: Dictionary = GameState.get_selected_car()
	var total: int = GameState.car_catalog.size()

	var mode_txt := (
		"Suramadu Bridge"
		if current_mode == "suramadu"
		else "Pulau Madura Sandbox"
	)

	var car_name := str(car.get("name", "Unknown Car"))

	hero_sub_lbl.text = (
		"Madura Street Racing • %s • %s"
		% [mode_txt, car_name]
	)

	car_badge_lbl.text = car_name

	car_label.text = car_name
	car_index_label.text = (
		"Mobil %d / %d"
		% [GameState.selected_car_index + 1, total]
	)

	force_bar.value = GameState.get_engine_force()
	steer_bar.value = GameState.get_steer_angle()
	nitro_bar.value = GameState.get_nitro_boost()

	engine_btn.text = (
		"UPGRADE MESIN  [ Lv %d / 5 ]"
		% GameState.engine_level
	)

	handling_btn.text = (
		"UPGRADE HANDLING  [ Lv %d / 5 ]"
		% GameState.handling_level
	)

	nitro_btn.text = (
		"UPGRADE NITRO  [ Lv %d / 5 ]"
		% GameState.nitro_level
	)


func _start_game() -> void:
	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = current_mode

	if not ResourceLoader.exists(GAME_SCENE_PATH):
		status_lbl.text = "ERROR: Main scene tidak ditemukan."
		return

	get_tree().change_scene_to_file(GAME_SCENE_PATH)
