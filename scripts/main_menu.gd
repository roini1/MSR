extends Control

# MADURA STREET RACING - MAIN MENU REDESIGN
# Godot 4.x. Attach to the main menu Control node.
# Keeps the existing GameState API and project scene/model paths.

const CAR_MODEL_PATH := "res://assets/cars/player_car.glb"
const GAME_SCENE_PATH := "res://scenes/main.tscn"

const BG := Color(0.018, 0.025, 0.040)
const PANEL := Color(0.045, 0.060, 0.085, 0.97)
const SOFT := Color(0.075, 0.095, 0.125, 0.97)
const LINE := Color(0.20, 0.29, 0.39)
const BLUE := Color(0.18, 0.62, 0.95)
const GOLD := Color(1.0, 0.72, 0.22)
const MUTED := Color(0.62, 0.70, 0.80)
const WHITE := Color(0.94, 0.97, 1.0)

var current_mode := "suramadu"
var mode_race_btn: Button
var mode_sandbox_btn: Button
var play_btn: Button
var status_label: Label
var car_name_label: Label
var mode_name_label: Label

var garage_overlay: PanelContainer
var garage_car_label: Label
var garage_index_label: Label
var engine_bar: ProgressBar
var handling_bar: ProgressBar
var nitro_bar: ProgressBar
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

var preview_pivot: Node3D
var preview_car: Node3D
var preview_camera: Camera3D


func _ready() -> void:
	if get_node_or_null("/root/GameState") != null:
		current_mode = str(GameState.selected_mode)
	_build_interface()
	_refresh_interface()


func _process(delta: float) -> void:
	if is_instance_valid(preview_pivot):
		preview_pivot.rotate_y(delta * 0.18)


# ------------------------- STYLE -------------------------

func _panel_style(color: Color = PANEL, radius: int = 18, border: Color = LINE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	return style


func _style_button(button: Button, active: bool = false, accent: Color = BLUE) -> void:
	var base := accent if active else SOFT
	var edge := accent if active else LINE
	button.add_theme_stylebox_override("normal", _panel_style(base, 14, edge))
	button.add_theme_stylebox_override("hover", _panel_style(base.lightened(0.12), 14, accent))
	button.add_theme_stylebox_override("pressed", _panel_style(base.darkened(0.15), 14, accent))
	button.add_theme_stylebox_override("focus", _panel_style(base, 14, accent))
	button.add_theme_color_override("font_color", WHITE)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_font_size_override("font_size", 14)


func _label(text_value: String, font_size: int, color: Color = WHITE) -> Label:
	var result := Label.new()
	result.text = text_value
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", color)
	result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return result


# ------------------------- LAYOUT -------------------------

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var accent := ColorRect.new()
	accent.color = Color(0.12, 0.48, 0.78, 0.55)
	accent.anchor_right = 0.0
	accent.anchor_bottom = 1.0
	accent.offset_right = 4
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(accent)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	_build_header(column)
	_build_hero(column)
	_build_footer(column)
	_build_garage_overlay()


func _build_header(parent: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.custom_minimum_size.y = 54
	header.add_theme_constant_override("separation", 10)
	parent.add_child(header)

	var brand_box := VBoxContainer.new()
	brand_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	brand_box.add_theme_constant_override("separation", 0)
	header.add_child(brand_box)
	brand_box.add_child(_label("MADURA  /  STREET RACING", 17))
	brand_box.add_child(_label("DRIVE YOUR OWN STORY     •     INDONESIA", 9, MUTED))

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 7)
	header.add_child(modes)

	mode_race_btn = Button.new()
	mode_race_btn.text = "SURAMADU"
	mode_race_btn.custom_minimum_size = Vector2(112, 42)
	mode_race_btn.pressed.connect(func(): _set_mode("suramadu"))
	modes.add_child(mode_race_btn)

	mode_sandbox_btn = Button.new()
	mode_sandbox_btn.text = "SANDBOX"
	mode_sandbox_btn.custom_minimum_size = Vector2(104, 42)
	mode_sandbox_btn.pressed.connect(func(): _set_mode("sandbox"))
	modes.add_child(mode_sandbox_btn)

	var garage_button := Button.new()
	garage_button.text = "GARASI"
	garage_button.custom_minimum_size = Vector2(112, 42)
	_style_button(garage_button, false, GOLD)
	garage_button.pressed.connect(_toggle_garage)
	header.add_child(garage_button)


func _build_hero(parent: VBoxContainer) -> void:
	var hero := PanelContainer.new()
	hero.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.custom_minimum_size = Vector2(0, 300)
	hero.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.035, 0.055), 20, LINE))
	parent.add_child(hero)

	var content := Control.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_child(content)

	_build_car_preview(content)

	var shade := ColorRect.new()
	shade.color = Color(0.012, 0.020, 0.035, 0.84)
	shade.anchor_top = 0.68
	shade.anchor_right = 1.0
	shade.anchor_bottom = 1.0
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(shade)

	var section := _label("01   /   YOUR MACHINE", 11, GOLD)
	section.position = Vector2(22, 18)
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(section)

	car_name_label = _label("PORSCHE 911", 13)
	car_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	car_name_label.anchor_left = 1.0
	car_name_label.anchor_right = 1.0
	car_name_label.offset_left = -290
	car_name_label.offset_right = -22
	car_name_label.offset_top = 18
	car_name_label.offset_bottom = 42
	car_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(car_name_label)

	var title_box := VBoxContainer.new()
	title_box.anchor_top = 1.0
	title_box.anchor_right = 0.68
	title_box.anchor_bottom = 1.0
	title_box.offset_left = 24
	title_box.offset_top = -100
	title_box.offset_bottom = -18
	title_box.add_theme_constant_override("separation", 2)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(title_box)
	title_box.add_child(_label("MAKE THE ROAD YOURS.", 30))
	mode_name_label = _label("SURAMADU BRIDGE  •  STREET RACE", 12, MUTED)
	title_box.add_child(mode_name_label)

	play_btn = Button.new()
	play_btn.text = "▶   START DRIVE"
	play_btn.anchor_left = 1.0
	play_btn.anchor_top = 1.0
	play_btn.anchor_right = 1.0
	play_btn.anchor_bottom = 1.0
	play_btn.offset_left = -218
	play_btn.offset_top = -76
	play_btn.offset_right = -22
	play_btn.offset_bottom = -20
	play_btn.custom_minimum_size = Vector2(196, 56)
	_style_button(play_btn, true, BLUE)
	play_btn.add_theme_font_size_override("font_size", 16)
	play_btn.pressed.connect(_start_game)
	content.add_child(play_btn)


func _build_footer(parent: VBoxContainer) -> void:
	var footer := HBoxContainer.new()
	footer.custom_minimum_size.y = 34
	footer.add_theme_constant_override("separation", 10)
	parent.add_child(footer)

	status_label = _label("●  SYSTEM READY", 11, Color(0.42, 0.82, 0.62))
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status_label)

	var signature := _label("MADURA STREET RACING", 10, MUTED)
	signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	footer.add_child(signature)

	var exit_button := Button.new()
	exit_button.text = "EXIT"
	exit_button.custom_minimum_size = Vector2(72, 32)
	_style_button(exit_button, false, Color(0.55, 0.30, 0.30))
	exit_button.pressed.connect(func(): get_tree().quit())
	footer.add_child(exit_button)


# ------------------------- 3D PREVIEW -------------------------

func _build_car_preview(parent: Control) -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(container)

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	key_light.light_energy = 1.65
	key_light.shadow_enabled = true
	world.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-3.5, 2.2, 3.0)
	fill_light.light_color = Color(0.35, 0.62, 1.0)
	fill_light.light_energy = 1.2
	fill_light.omni_range = 9.0
	world.add_child(fill_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(3.0, 2.5, -2.5)
	rim_light.light_color = Color(1.0, 0.58, 0.24)
	rim_light.light_energy = 1.4
	rim_light.omni_range = 8.0
	world.add_child(rim_light)

	preview_camera = Camera3D.new()
	preview_camera.position = Vector3(5.4, 2.0, 7.2)
	preview_camera.fov = 38.0
	preview_camera.current = true
	world.add_child(preview_camera)

	preview_pivot = Node3D.new()
	world.add_child(preview_pivot)

	if not ResourceLoader.exists(CAR_MODEL_PATH):
		push_warning("Model preview tidak ditemukan: " + CAR_MODEL_PATH)
		return

	var resource := load(CAR_MODEL_PATH)
	if not (resource is PackedScene):
		push_warning("Resource mobil bukan PackedScene: " + CAR_MODEL_PATH)
		return

	preview_car = (resource as PackedScene).instantiate() as Node3D
	if preview_car == null:
		push_warning("Root model mobil harus Node3D.")
		return

	preview_pivot.add_child(preview_car)
	call_deferred("_fit_preview_car")


func _fit_preview_car() -> void:
	if not is_instance_valid(preview_car) or not is_instance_valid(preview_pivot):
		return

	preview_pivot.force_update_transform()
	preview_car.force_update_transform()

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(preview_car, meshes)

	var found := false
	var bounds := AABB()
	for mesh_node in meshes:
		if mesh_node.mesh == null:
			continue
		var relative_transform := preview_pivot.global_transform.affine_inverse() * mesh_node.global_transform
		var mesh_bounds: AABB = mesh_node.get_aabb() * relative_transform
		if not found:
			bounds = mesh_bounds
			found = true
		else:
			bounds = bounds.merge(mesh_bounds)

	if not found:
		push_warning("Model mobil tidak memiliki MeshInstance3D.")
		return

	var largest := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	if largest <= 0.001:
		return

	var factor := 5.2 / largest
	preview_car.scale = Vector3.ONE * factor
	preview_car.position = -bounds.get_center() * factor
	preview_camera.position = Vector3(5.4, 2.0, 7.2)
	preview_camera.look_at(Vector3(0.0, 0.55, 0.0), Vector3.UP)


func _collect_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, result)


# ------------------------- GARAGE -------------------------

func _build_garage_overlay() -> void:
	garage_overlay = PanelContainer.new()
	garage_overlay.visible = false
	garage_overlay.z_index = 20
	garage_overlay.anchor_left = 0.5
	garage_overlay.anchor_top = 0.5
	garage_overlay.anchor_right = 0.5
	garage_overlay.anchor_bottom = 0.5
	garage_overlay.offset_left = -245
	garage_overlay.offset_top = -190
	garage_overlay.offset_right = 245
	garage_overlay.offset_bottom = 190
	garage_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.050, 0.075, 0.99), 20, BLUE))
	add_child(garage_overlay)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	garage_overlay.add_child(content)

	var heading := HBoxContainer.new()
	content.add_child(heading)
	var heading_label := _label("GARAGE  /  PERFORMANCE", 17, GOLD)
	heading_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(heading_label)

	var close_button := Button.new()
	close_button.text = "✕"
	close_button.custom_minimum_size = Vector2(42, 36)
	_style_button(close_button, false, Color(0.55, 0.30, 0.30))
	close_button.pressed.connect(func(): garage_overlay.hide())
	heading.add_child(close_button)

	garage_car_label = _label("PORSCHE 911", 17)
	garage_car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(garage_car_label)
	garage_index_label = _label("CAR 1 / 1", 10, MUTED)
	garage_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(garage_index_label)

	var selector := HBoxContainer.new()
	selector.add_theme_constant_override("separation", 8)
	content.add_child(selector)

	var previous_button := Button.new()
	previous_button.text = "◀"
	previous_button.custom_minimum_size = Vector2(56, 36)
	_style_button(previous_button)
	previous_button.pressed.connect(func(): _change_car(-1))
	selector.add_child(previous_button)

	var hint := _label("SELECT YOUR CAR", 10, MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selector.add_child(hint)

	var next_button := Button.new()
	next_button.text = "▶"
	next_button.custom_minimum_size = Vector2(56, 36)
	_style_button(next_button)
	next_button.pressed.connect(func(): _change_car(1))
	selector.add_child(next_button)

	engine_bar = _create_stat_row(content, "ENGINE", Color(0.95, 0.34, 0.26), 6200.0)
	handling_bar = _create_stat_row(content, "HANDLING", Color(0.20, 0.68, 0.96), 0.65)
	nitro_bar = _create_stat_row(content, "NITRO", GOLD, 2.6)

	engine_btn = Button.new()
	_style_button(engine_btn, false, Color(0.95, 0.34, 0.26))
	engine_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			GameState.engine_level = (GameState.engine_level + 1) % 6
			_refresh_interface()
	)
	content.add_child(engine_btn)

	handling_btn = Button.new()
	_style_button(handling_btn, false, BLUE)
	handling_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			GameState.handling_level = (GameState.handling_level + 1) % 6
			_refresh_interface()
	)
	content.add_child(handling_btn)

	nitro_btn = Button.new()
	_style_button(nitro_btn, false, GOLD)
	nitro_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			GameState.nitro_level = (GameState.nitro_level + 1) % 6
			_refresh_interface()
	)
	content.add_child(nitro_btn)


func _create_stat_row(parent: VBoxContainer, title: String, fill_color: Color, max_value: float) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var name_label := _label(title, 10, MUTED)
	name_label.custom_minimum_size.x = 82
	row.add_child(name_label)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = 13
	bar.max_value = max_value
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _panel_style(Color(0.10, 0.13, 0.18), 7, Color.TRANSPARENT))
	bar.add_theme_stylebox_override("fill", _panel_style(fill_color, 7, Color.TRANSPARENT))
	row.add_child(bar)
	return bar


func _toggle_garage() -> void:
	garage_overlay.visible = not garage_overlay.visible


func _change_car(direction: int) -> void:
	if get_node_or_null("/root/GameState") == null:
		return
	var count: int = GameState.car_catalog.size()
	if count <= 0:
		return
	GameState.selected_car_index = posmod(GameState.selected_car_index + direction, count)
	_refresh_interface()


# ------------------------- GAME STATE -------------------------

func _set_mode(mode: String) -> void:
	current_mode = mode
	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = mode
	_refresh_interface()


func _refresh_interface() -> void:
	if not is_instance_valid(mode_race_btn):
		return

	_style_button(mode_race_btn, current_mode == "suramadu", BLUE)
	_style_button(mode_sandbox_btn, current_mode == "sandbox", BLUE)
	mode_name_label.text = "MADURA ISLAND  •  FREE ROAM" if current_mode == "sandbox" else "SURAMADU BRIDGE  •  STREET RACE"

	if get_node_or_null("/root/GameState") == null:
		car_name_label.text = "PORSCHE 911"
		status_label.text = "●  PREVIEW MODE  /  GAMESTATE NOT FOUND"
		return

	var car: Dictionary = GameState.get_selected_car()
	var car_name := str(car.get("name", "UNKNOWN CAR"))
	car_name_label.text = car_name
	garage_car_label.text = car_name

	var count: int = GameState.car_catalog.size()
	var index: int = int(GameState.selected_car_index)
	garage_index_label.text = "CAR %d / %d" % [index + 1, maxi(count, 1)]

	engine_bar.value = GameState.get_engine_force()
	handling_bar.value = GameState.get_steer_angle()
	nitro_bar.value = GameState.get_nitro_boost()

	engine_btn.text = "UPGRADE ENGINE   •   LV %d / 5" % int(GameState.engine_level)
	handling_btn.text = "UPGRADE HANDLING   •   LV %d / 5" % int(GameState.handling_level)
	nitro_btn.text = "UPGRADE NITRO   •   LV %d / 5" % int(GameState.nitro_level)
	status_label.text = "●  SYSTEM READY"


func _start_game() -> void:
	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = current_mode

	if not ResourceLoader.exists(GAME_SCENE_PATH):
		status_label.text = "ERROR  /  MAIN SCENE NOT FOUND"
		push_error("Main scene tidak ditemukan: " + GAME_SCENE_PATH)
		return

	get_tree().change_scene_to_file(GAME_SCENE_PATH)
