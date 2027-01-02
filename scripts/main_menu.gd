extends Control
## Madura Street Racing - Main Menu
## Uses the full-screen Suramadu/Porsche illustration as the background.
## Transparent hit areas make the illustrated PLAY / GARAGE / SETTINGS / EXIT buttons functional.

const MENU_ART_PATH := "res://assets/ui/main_menu_bg.png"
const LOADING_SCENE_PATH := "res://scenes/loading_screen.tscn"
const GAME_SCENE_PATH := "res://scenes/main.tscn"
const ART_SIZE := Vector2(1672.0, 941.0)

var selected_mode: String = "suramadu"

var background_rect: TextureRect
var mode_label: Label
var mode_suramadu_btn: Button
var mode_sandbox_btn: Button
var garage_panel: PanelContainer
var settings_panel: PanelContainer

var garage_car_label: Label
var garage_index_label: Label
var dealer_action_btn: Button
var dealer_browse_index: int = 0
var dealer_preview_index: int = -1
var dealer_preview_spin: Node3D
var dealer_preview_viewport: SubViewport
var cash_balance_label: Label
var upgrade_notice_label: Label
var engine_bar: ProgressBar
var handling_bar: ProgressBar
var nitro_bar: ProgressBar
var engine_btn: Button
var handling_btn: Button
var nitro_btn: Button

var play_hotspot: Button
var garage_hotspot: Button
var settings_hotspot: Button
var exit_hotspot: Button
var settings_config := ConfigFile.new()
var settings_controls: Dictionary = {}
const SETTINGS_PATH := "user://msr_settings.cfg"


func _ready() -> void:
	if get_node_or_null("/root/GameState") != null:
		selected_mode = str(GameState.selected_mode)
	_build_background()
	_build_hotspots()
	_build_mode_selector()
	_build_garage_panel()
	_load_settings()
	_build_settings_panel()
	_layout_hotspots()
	resized.connect(_layout_hotspots)
	_refresh_ui()


func _make_panel_style(bg: Color, border: Color, radius: int = 16) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	return style


func _make_label(value: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _build_background() -> void:
	var fallback := ColorRect.new()
	fallback.color = Color(0.018, 0.026, 0.045, 1.0)
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fallback)

	if ResourceLoader.exists(MENU_ART_PATH):
		background_rect = TextureRect.new()
		background_rect.texture = load(MENU_ART_PATH) as Texture2D
		background_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		background_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		background_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(background_rect)
	else:
		_build_fallback_branding()


func _build_fallback_branding() -> void:
	var title := _make_label("MADURA", 58, Color(0.96, 0.97, 1.0))
	title.position = Vector2(48, 38)
	add_child(title)

	var subtitle := _make_label("STREET RACING", 34, Color(0.94, 0.16, 0.19))
	subtitle.position = Vector2(52, 102)
	add_child(subtitle)

	var tagline := _make_label("DRIVE YOUR OWN STORY", 14, Color(0.78, 0.83, 0.91))
	tagline.position = Vector2(56, 154)
	add_child(tagline)


func _make_hotspot(tooltip: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = ""
	button.tooltip_text = tooltip
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_stylebox_override("normal", _transparent_style(Color(0.0, 0.0, 0.0, 0.0)))
	button.add_theme_stylebox_override("hover", _transparent_style(Color(0.92, 0.08, 0.12, 0.20)))
	button.add_theme_stylebox_override("pressed", _transparent_style(Color(0.92, 0.08, 0.12, 0.32)))
	button.pressed.connect(callback)
	add_child(button)
	return button


func _transparent_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(1.0, 0.15, 0.17, 0.0)
	style.set_border_width_all(0)
	style.set_corner_radius_all(10)
	return style


func _build_hotspots() -> void:
	# The positions are measured against the supplied 1672x941 menu illustration.
	play_hotspot = _make_hotspot("PLAY", _on_play_pressed)
	garage_hotspot = _make_hotspot("GARAGE", _on_garage_pressed)
	settings_hotspot = _make_hotspot("SETTINGS", _on_settings_pressed)
	exit_hotspot = _make_hotspot("EXIT", _on_exit_pressed)


func _layout_hotspots() -> void:
	if not is_instance_valid(play_hotspot):
		return

	var view_size := size
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return

	# Match TextureRect KEEP_ASPECT_COVERED so the transparent click areas stay
	# exactly above the labels in the illustration on both 16:9 and ultrawide screens.
	var scale_factor := maxf(view_size.x / ART_SIZE.x, view_size.y / ART_SIZE.y)
	var rendered_size := ART_SIZE * scale_factor
	var crop := (rendered_size - view_size) * 0.5

	_set_image_rect(play_hotspot, Rect2(82.0, 405.0, 378.0, 80.0), scale_factor, crop, view_size)
	_set_image_rect(garage_hotspot, Rect2(72.0, 491.0, 366.0, 72.0), scale_factor, crop, view_size)
	_set_image_rect(settings_hotspot, Rect2(65.0, 564.0, 354.0, 70.0), scale_factor, crop, view_size)
	_set_image_rect(exit_hotspot, Rect2(62.0, 637.0, 352.0, 72.0), scale_factor, crop, view_size)


func _set_image_rect(control: Control, image_rect: Rect2, factor: float, crop: Vector2, view_size: Vector2) -> void:
	var top_left := (image_rect.position * factor - crop) / view_size
	var bottom_right := ((image_rect.position + image_rect.size) * factor - crop) / view_size
	control.anchor_left = clampf(top_left.x, 0.0, 1.0)
	control.anchor_top = clampf(top_left.y, 0.0, 1.0)
	control.anchor_right = clampf(bottom_right.x, 0.0, 1.0)
	control.anchor_bottom = clampf(bottom_right.y, 0.0, 1.0)
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


func _build_mode_selector() -> void:
	var mode_box := PanelContainer.new()
	mode_box.anchor_left = 0.76
	mode_box.anchor_top = 0.16
	mode_box.anchor_right = 0.98
	mode_box.anchor_bottom = 0.25
	mode_box.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.015, 0.025, 0.045, 0.78), Color(0.45, 0.54, 0.68, 0.60), 12)
	)
	add_child(mode_box)

	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	mode_box.add_child(row)

	mode_label = _make_label("SELECT MODE", 9, Color(0.70, 0.78, 0.89))
	row.add_child(mode_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	row.add_child(buttons)

	mode_suramadu_btn = Button.new()
	mode_suramadu_btn.text = "SURAMADU"
	mode_suramadu_btn.custom_minimum_size = Vector2(100, 30)
	mode_suramadu_btn.pressed.connect(func(): _select_mode("suramadu"))
	buttons.add_child(mode_suramadu_btn)

	mode_sandbox_btn = Button.new()
	mode_sandbox_btn.text = "SANDBOX"
	mode_sandbox_btn.custom_minimum_size = Vector2(92, 30)
	mode_sandbox_btn.pressed.connect(func(): _select_mode("sandbox"))
	buttons.add_child(mode_sandbox_btn)


func _style_mode_button(button: Button, active: bool) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.82, 0.07, 0.10, 0.92) if active else Color(0.05, 0.08, 0.13, 0.86)
	style.border_color = Color(1.0, 0.30, 0.32, 0.9) if active else Color(0.35, 0.43, 0.55, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 10)


func _select_mode(mode: String) -> void:
	selected_mode = mode
	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = mode
		GameState.save_progress()
	_refresh_ui()


func _build_garage_panel() -> void:
	garage_panel = PanelContainer.new()
	garage_panel.visible = false
	garage_panel.z_index = 30
	garage_panel.anchor_left = 0.5
	garage_panel.anchor_top = 0.04
	garage_panel.anchor_right = 0.5
	garage_panel.anchor_bottom = 0.96
	garage_panel.offset_left = -245
	garage_panel.offset_top = 0.0
	garage_panel.offset_right = 245
	garage_panel.offset_bottom = 0.0
	garage_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.025, 0.04, 0.065, 0.98), Color(0.90, 0.18, 0.20, 0.90), 18)
	)
	add_child(garage_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	garage_panel.add_child(column)

	var heading := HBoxContainer.new()
	column.add_child(heading)

	var title := _make_label("MSR AUTO DEALER", 18, Color(1.0, 0.77, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)

	var close := Button.new()
	close.text = "CLOSE"
	close.pressed.connect(func(): garage_panel.hide())
	heading.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)

	_build_dealer_preview(content)
	garage_car_label = _make_label("PORSCHE 911 (930)", 18)
	garage_car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(garage_car_label)

	cash_balance_label = _make_label("SALDO RP  •  Rp100.000", 12, Color(0.32, 0.96, 0.58))
	cash_balance_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(cash_balance_label)

	upgrade_notice_label = _make_label("MISI UNTUK MENDAPATKAN RP", 10, Color(0.68,0.78,0.90))
	upgrade_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(upgrade_notice_label)

	garage_index_label = _make_label("CAR 1 / 1", 10, Color(0.65, 0.74, 0.86))
	garage_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(garage_index_label)

	var selector := HBoxContainer.new()
	selector.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(selector)

	var previous := Button.new()
	previous.text = "◀"
	previous.custom_minimum_size = Vector2(54, 38)
	previous.pressed.connect(func(): _change_car(-1))
	selector.add_child(previous)

	var next := Button.new()
	next.text = "▶"
	next.custom_minimum_size = Vector2(54, 38)
	next.pressed.connect(func(): _change_car(1))
	selector.add_child(next)

	dealer_action_btn = Button.new()
	dealer_action_btn.custom_minimum_size.y = 38
	dealer_action_btn.pressed.connect(_on_dealer_action_pressed)
	content.add_child(dealer_action_btn)

	engine_bar = _create_stat_bar(content, "ENGINE", 6200.0, Color(0.95, 0.30, 0.24))
	handling_bar = _create_stat_bar(content, "HANDLING", 0.70, Color(0.20, 0.65, 0.96))
	nitro_bar = _create_stat_bar(content, "NITRO", 2.6, Color(1.0, 0.72, 0.22))

	engine_btn = Button.new()
	engine_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			var purchased: bool = GameState.upgrade_engine()
			upgrade_notice_label.text = "UPGRADE MESIN BERHASIL" if purchased else "RP TIDAK CUKUP ATAU LEVEL MAKSIMUM"
			_refresh_ui()
	)
	content.add_child(engine_btn)

	handling_btn = Button.new()
	handling_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			var purchased: bool = GameState.upgrade_handling()
			upgrade_notice_label.text = "UPGRADE HANDLING BERHASIL" if purchased else "RP TIDAK CUKUP ATAU LEVEL MAKSIMUM"
			_refresh_ui()
	)
	content.add_child(handling_btn)

	nitro_btn = Button.new()
	nitro_btn.pressed.connect(func():
		if get_node_or_null("/root/GameState") != null:
			var purchased: bool = GameState.upgrade_nitro()
			upgrade_notice_label.text = "UPGRADE NITRO BERHASIL" if purchased else "RP TIDAK CUKUP ATAU LEVEL MAKSIMUM"
			_refresh_ui()
	)
	content.add_child(nitro_btn)

	var paint_row := HBoxContainer.new()
	paint_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(paint_row)
	var paint_prev := Button.new()
	paint_prev.text = "◀ CAT"
	paint_prev.pressed.connect(func():
		var paint: Dictionary = GameState.cycle_paint(-1)
		upgrade_notice_label.text = "CAT: %s" % str(paint["name"]).to_upper()
		_apply_preview_paint()
	)
	paint_row.add_child(paint_prev)
	var paint_apply := Button.new()
	paint_apply.text = "PAKAI CAT"
	paint_apply.pressed.connect(func():
		if GameState.apply_paint():
			upgrade_notice_label.text = "CAT %s TERPASANG (berlaku di game)" % str(GameState.PAINT_COLORS[GameState.paint_index]["name"]).to_upper()
		else:
			upgrade_notice_label.text = "RP TIDAK CUKUP UNTUK CAT INI"
		_refresh_ui()
	)
	paint_row.add_child(paint_apply)
	var paint_next := Button.new()
	paint_next.text = "CAT ▶"
	paint_next.pressed.connect(func():
		var paint: Dictionary = GameState.cycle_paint(1)
		upgrade_notice_label.text = "CAT: %s" % str(paint["name"]).to_upper()
		_apply_preview_paint()
	)
	paint_row.add_child(paint_next)

	var repair_btn := Button.new()
	repair_btn.text = "PERBAIKI KERUSAKAN (Rp15.000)"
	repair_btn.pressed.connect(func():
		var car := get_tree().get_first_node_in_group("player_vehicle")
		if GameState.cash_rp >= 15000:
			GameState.cash_rp -= 15000
			GameState.save_progress()
			if car != null and car.has_method("repair_damage"):
				car.call("repair_damage")
			upgrade_notice_label.text = "KENDARAAN DIPERBAIKI"
		else:
			upgrade_notice_label.text = "RP TIDAK CUKUP UNTUK PERBAIKAN"
		_refresh_ui()
	)
	content.add_child(repair_btn)


func _attempt_garage_upgrade(upgrade_type: String) -> void:
	if get_node_or_null("/root/GameState") == null:
		return
	var success := false
	match upgrade_type:
		"engine":
			success = GameState.upgrade_engine()
		"handling":
			success = GameState.upgrade_handling()
		"nitro":
			success = GameState.upgrade_nitro()
	_refresh_ui()
	if not success and is_instance_valid(cash_balance_label):
		cash_balance_label.text = "RP TIDAK CUKUP ATAU LEVEL SUDAH MAKS"
		cash_balance_label.add_theme_color_override("font_color", Color(1.0, 0.40, 0.36))


func _create_stat_bar(parent: VBoxContainer, title: String, max_value: float, color: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var label := _make_label(title, 10, Color(0.70, 0.78, 0.88))
	label.custom_minimum_size.x = 90
	row.add_child(label)

	var bar := ProgressBar.new()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = max_value
	bar.show_percentage = false
	bar.custom_minimum_size.y = 12
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.10, 0.13, 0.19)
	back.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(6)
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", fill)
	row.add_child(bar)
	return bar


func _load_settings() -> void:
	settings_config.load(SETTINGS_PATH)
	_apply_audio_setting("Master", float(settings_config.get_value("audio", "master", 1.0)))
	_apply_audio_setting("Music", float(settings_config.get_value("audio", "music", 0.8)))
	_apply_audio_setting("SFX", float(settings_config.get_value("audio", "sfx", 1.0)))
	var language := str(settings_config.get_value("general", "language", "id"))
	TranslationServer.set_locale(language)
	_apply_graphics_preset(GraphicsManager.load_saved_preset())
	Engine.max_fps = int(settings_config.get_value("graphics", "fps", 60))


func _save_settings() -> void:
	settings_config.save(SETTINGS_PATH)


func _ensure_audio_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")
	return index


func _apply_audio_setting(bus_name: String, linear_value: float) -> void:
	var index := _ensure_audio_bus(bus_name)
	var volume := clampf(linear_value, 0.0, 1.0)
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


func _apply_graphics_preset(preset: String) -> void:
	var normalized := preset.to_lower().strip_edges()
	if normalized not in ["potato", "low", "medium", "high", "extreme"]:
		normalized = "medium"

	# Use the same central preset logic as gameplay so menu and race settings match.
	GraphicsManager.apply_quality_preset(get_viewport(), null, null, normalized)
	settings_config.set_value("graphics", "quality", normalized)

	var traffic_manager := get_node_or_null("/root/TrafficAI")
	if traffic_manager != null and traffic_manager.has_method("set_quality_preset"):
		traffic_manager.call("set_quality_preset", normalized)
	_save_settings()


func _add_setting_label(parent: VBoxContainer, caption: String) -> void:
	var label := _make_label(caption, 11, Color(0.72, 0.80, 0.91))
	parent.add_child(label)


func _add_volume_setting(parent: VBoxContainer, caption: String, bus_name: String, default_value: float) -> void:
	_add_setting_label(parent, caption)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = float(settings_config.get_value("audio", bus_name.to_lower(), default_value))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var value_label := _make_label("%d%%" % int(slider.value * 100.0), 10)
	value_label.custom_minimum_size.x = 42
	row.add_child(value_label)
	slider.value_changed.connect(func(value: float):
		_apply_audio_setting(bus_name, value)
		value_label.text = "%d%%" % int(value * 100.0)
		settings_config.set_value("audio", bus_name.to_lower(), value)
		_save_settings()
	)


func _build_settings_panel() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.z_index = 31
	settings_panel.anchor_left = 0.5
	settings_panel.anchor_top = 0.5
	settings_panel.anchor_right = 0.5
	settings_panel.anchor_bottom = 0.5
	settings_panel.offset_left = -245
	settings_panel.offset_top = -300
	settings_panel.offset_right = 245
	settings_panel.offset_bottom = 300
	settings_panel.add_theme_stylebox_override(
		"panel",
		_make_panel_style(Color(0.025, 0.04, 0.065, 0.98), Color(0.90, 0.18, 0.20, 0.90), 18)
	)
	add_child(settings_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	settings_panel.add_child(outer)

	var heading := HBoxContainer.new()
	outer.add_child(heading)
	var title := _make_label("PENGATURAN", 20, Color(1.0, 0.77, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var close := Button.new()
	close.text = "TUTUP"
	close.pressed.connect(func(): settings_panel.hide())
	heading.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	scroll.add_child(column)

	_add_setting_label(column, "GRAFIK")
	var quality := OptionButton.new()
	quality.add_item("Potato • 50% (Performa Maksimal)", 0)
	quality.add_item("Rendah • 78%", 1)
	quality.add_item("Sedang • 90%", 2)
	quality.add_item("Tinggi • 100%", 3)
	quality.add_item("EXTREME • ULTRA (125%)", 4)
	var quality_presets := ["potato", "low", "medium", "high", "extreme"]
	var current_quality := str(settings_config.get_value("graphics", "quality", "medium")).to_lower()
	var quality_index := quality_presets.find(current_quality)
	quality.select(quality_index if quality_index >= 0 else 2)
	quality.item_selected.connect(func(index: int):
		_apply_graphics_preset(quality_presets[index])
	)
	column.add_child(quality)

	_add_setting_label(column, "BATAS FRAME RATE")
	var fps := OptionButton.new()
	for cap in [30, 60, 90, 120]:
		fps.add_item("%d FPS" % cap, cap)
	var current_fps := int(settings_config.get_value("graphics", "fps", 60))
	fps.select([30, 60, 90, 120].find(current_fps) if [30, 60, 90, 120].has(current_fps) else 1)
	fps.item_selected.connect(func(index: int):
		var cap: int = [30, 60, 90, 120][index]
		Engine.max_fps = cap
		settings_config.set_value("graphics", "fps", cap)
		_save_settings()
	)
	column.add_child(fps)

	_add_setting_label(column, "WAKTU & CUACA (berlaku saat masuk game)")
	var time_mode := OptionButton.new()
	var time_modes := ["siang", "sore", "malam", "hujan"]
	for label in ["Siang Terang", "Sore Emas", "Malam Neon", "Hujan"]:
		time_mode.add_item(label)
	var current_time := str(settings_config.get_value("graphics", "time_mode", "malam")).to_lower()
	time_mode.select(maxi(time_modes.find(current_time), 0) if time_modes.has(current_time) else 2)
	time_mode.item_selected.connect(func(index: int):
		settings_config.set_value("graphics", "time_mode", time_modes[index])
		_save_settings()
	)
	column.add_child(time_mode)

	_add_setting_label(column, "KEPADATAN TRAFFIC")
	var density := OptionButton.new()
	var density_values := [0.4, 0.7, 1.0, 1.3, 1.6]
	for label in ["Sepi", "Ringan", "Normal", "Padat", "Macet"]:
		density.add_item(label)
	var current_density := float(settings_config.get_value("gameplay", "traffic_density", 1.0))
	var density_index := 2
	for i in range(density_values.size()):
		if absf(density_values[i] - current_density) < 0.16:
			density_index = i
	density.select(density_index)
	density.item_selected.connect(func(index: int):
		settings_config.set_value("gameplay", "traffic_density", density_values[index])
		_save_settings()
		var traffic_manager := get_node_or_null("/root/TrafficAI")
		if traffic_manager != null and traffic_manager.has_method("set_traffic_density"):
			traffic_manager.call("set_traffic_density", density_values[index])
	)
	column.add_child(density)

	for toggle_data in [
		["Bayangan Dinamis", "shadows", true],
		["Ambient Occlusion (Forward+)", "ao", true],
		["Motion Blur (High/Extreme)", "motion_blur", true],
	]:
		var toggle := CheckButton.new()
		toggle.text = str(toggle_data[0])
		toggle.button_pressed = bool(settings_config.get_value("graphics", str(toggle_data[1]), bool(toggle_data[2])))
		var key := str(toggle_data[1])
		toggle.toggled.connect(func(pressed: bool):
			settings_config.set_value("graphics", key, pressed)
			_save_settings()
			_apply_graphics_preset(GraphicsManager.load_saved_preset())
		)
		column.add_child(toggle)

	_add_setting_label(column, "SKALA RESOLUSI (override preset)")
	var scale_slider := HSlider.new()
	scale_slider.min_value = 0.4
	scale_slider.max_value = 1.5
	scale_slider.step = 0.05
	scale_slider.value = float(settings_config.get_value("graphics", "resolution_scale", 0.9))
	scale_slider.value_changed.connect(func(value: float):
		settings_config.set_value("graphics", "resolution_scale", value)
		_save_settings()
		get_viewport().scaling_3d_scale = value
	)
	column.add_child(scale_slider)

	_add_setting_label(column, "BAHASA")
	var language := OptionButton.new()
	language.add_item("Bahasa Indonesia", 0)
	# English is hidden until real translation resources exist; offering
	# it before changed nothing visible (no tr() strings in the project).
	language.select(0)
	language.item_selected.connect(func(index: int):
		var locale := "en" if index == 1 else "id"
		TranslationServer.set_locale(locale)
		settings_config.set_value("general", "language", locale)
		_save_settings()
	)
	column.add_child(language)

	_add_setting_label(column, "AUDIO")
	_add_volume_setting(column, "Volume Utama", "Master", 1.0)
	_add_volume_setting(column, "Musik", "Music", 0.8)
	_add_volume_setting(column, "Efek Suara", "SFX", 1.0)

	var note := _make_label("Pengaturan tersimpan otomatis.", 10, Color(0.62, 0.71, 0.83))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)


func _on_play_pressed() -> void:
	if get_node_or_null("/root/GameState") != null:
		GameState.selected_mode = selected_mode
		GameState.save_progress()

	if ResourceLoader.exists(LOADING_SCENE_PATH):
		var loading_script := load("res://scripts/loading_screen.gd") as GDScript
		if loading_script != null:
			loading_script.target_scene_path = GAME_SCENE_PATH
			loading_script.target_label = "MEMUAT " + selected_mode.to_upper() + "..."
		get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	elif ResourceLoader.exists(GAME_SCENE_PATH):
		get_tree().change_scene_to_file(GAME_SCENE_PATH)
	else:
		push_error("Main scene tidak ditemukan: " + GAME_SCENE_PATH)


func _on_garage_pressed() -> void:
	garage_panel.visible = not garage_panel.visible
	if garage_panel.visible:
		settings_panel.hide()
		dealer_browse_index = int(GameState.selected_car_index)
		upgrade_notice_label.text = "PILIH KENDARAAN DI SHOWROOM"
	_refresh_ui()


func _on_settings_pressed() -> void:
	settings_panel.visible = not settings_panel.visible
	if settings_panel.visible:
		garage_panel.hide()


func _on_exit_pressed() -> void:
	get_tree().quit()


func _change_car(direction: int) -> void:
	if get_node_or_null("/root/GameState") == null:
		return
	var count: int = GameState.car_catalog.size()
	if count <= 0:
		return
	dealer_browse_index = posmod(dealer_browse_index + direction, count)
	_refresh_ui()


func _build_dealer_preview(parent: VBoxContainer) -> void:
	var preview_container := SubViewportContainer.new()
	preview_container.name = "DealerCarPreview"
	preview_container.custom_minimum_size = Vector2(0.0, 88.0)
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.stretch = true
	parent.add_child(preview_container)

	dealer_preview_viewport = SubViewport.new()
	dealer_preview_viewport.size = Vector2i(640, 220)
	dealer_preview_viewport.own_world_3d = true
	dealer_preview_viewport.transparent_bg = false
	dealer_preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	preview_container.add_child(dealer_preview_viewport)

	var world_root := Node3D.new()
	world_root.name = "DealerPreviewWorld"
	dealer_preview_viewport.add_child(world_root)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025, 0.045, 0.075)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.60, 0.66, 0.78)
	environment.ambient_light_energy = 0.75
	environment_node.environment = environment
	world_root.add_child(environment_node)

	dealer_preview_spin = Node3D.new()
	dealer_preview_spin.name = "DealerPreviewSpin"
	world_root.add_child(dealer_preview_spin)

	var camera := Camera3D.new()
	camera.position = Vector3(0.0, 1.65, 7.0)
	camera.fov = 42.0
	world_root.add_child(camera)
	# look_at() needs the camera inside the active scene tree (the old
	# main_menu.gd:643 error). The preview is built from _ready() after
	# the panel enters the tree, but guard explicitly so a future
	# refactor cannot reintroduce the crash.
	if camera.is_inside_tree():
		camera.look_at(Vector3(0.0, 0.60, 0.0), Vector3.UP)
	else:
		camera.rotation_degrees = Vector3(-8.5, 0.0, 0.0)
	camera.current = true

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-35.0, -25.0, 0.0)
	key_light.light_energy = 1.5
	key_light.shadow_enabled = false
	world_root.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(-3.0, 2.5, 3.0)
	fill_light.light_energy = 1.0
	fill_light.omni_range = 8.0
	fill_light.shadow_enabled = false
	world_root.add_child(fill_light)


func _refresh_dealer_preview() -> void:
	if dealer_preview_spin == null or dealer_preview_index == dealer_browse_index:
		return
	for child in dealer_preview_spin.get_children():
		child.queue_free()
	var car: Dictionary = GameState.car_catalog[dealer_browse_index]
	var paths: Array = car.get("paths", [])
	var packed: PackedScene = null
	for path_variant in paths:
		var path := str(path_variant)
		if ResourceLoader.exists(path):
			packed = load(path) as PackedScene
			if packed != null:
				break
	if packed != null:
		var model := packed.instantiate() as Node3D
		if model != null:
			model.name = "DealerPreviewModel"
			model.rotation_degrees.y = 180.0
			dealer_preview_spin.add_child(model)
			call_deferred("_fit_dealer_preview_model", model)
	else:
		var fallback := MeshInstance3D.new()
		var body := BoxMesh.new()
		body.size = Vector3(1.9, 0.75, 4.0)
		fallback.mesh = body
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(0.75, 0.12, 0.10)
		paint.metallic = 0.65
		paint.roughness = 0.25
		fallback.material_override = paint
		fallback.position.y = 0.38
		dealer_preview_spin.add_child(fallback)
	dealer_preview_index = dealer_browse_index


func _fit_dealer_preview_model(model: Node3D) -> void:
	if not is_instance_valid(model):
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_dealer_preview_meshes(model, meshes)
	if meshes.is_empty():
		return
	var min_bound := Vector3(INF, INF, INF)
	var max_bound := Vector3(-INF, -INF, -INF)
	for mesh_instance in meshes:
		if mesh_instance.mesh == null:
			continue
		var relative := model.global_transform.affine_inverse() * mesh_instance.global_transform
		var bounds: AABB = relative * mesh_instance.mesh.get_aabb()
		min_bound = min_bound.min(bounds.position)
		max_bound = max_bound.max(bounds.position + bounds.size)
	var dimensions := max_bound - min_bound
	var longest := maxf(dimensions.x, dimensions.z)
	if longest <= 0.01:
		return
	var fit_scale := 4.0 / longest
	model.scale = Vector3.ONE * fit_scale
	var center := (min_bound + max_bound) * 0.5
	# Model yaw is 180 degrees, so the horizontal centre offset flips sign.
	model.position = Vector3(center.x, -min_bound.y, center.z) * fit_scale


func _apply_preview_paint() -> void:
	# Tint authored paint materials in the 3D preview to the browsed colour.
	if dealer_preview_spin == null or get_node_or_null("/root/GameState") == null:
		return
	if GameState.paint_index == 0:
		dealer_preview_index = -1
		_refresh_dealer_preview()
		return
	var tint: Color = GameState.PAINT_COLORS[GameState.paint_index]["color"]
	var meshes: Array[MeshInstance3D] = []
	_collect_dealer_preview_meshes(dealer_preview_spin, meshes)
	for mi in meshes:
		if mi.mesh == null:
			continue
		for surf in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(surf)
			if mat is StandardMaterial3D:
				var low := mat.resource_name.to_lower()
				if "paint" in low or "carosserie" in low or "carrosserie" in low:
					var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = tint
					dup.albedo_texture = null
					mi.set_surface_override_material(surf, dup)


func _collect_dealer_preview_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_dealer_preview_meshes(child, output)


func _process(delta: float) -> void:
	if is_instance_valid(dealer_preview_spin):
		dealer_preview_spin.rotate_y(delta * 0.22)


func _on_dealer_action_pressed() -> void:
	if get_node_or_null("/root/GameState") == null:
		return
	if GameState.is_car_owned(dealer_browse_index):
		if GameState.select_car(dealer_browse_index):
			upgrade_notice_label.text = "MOBIL BERHASIL DIPILIH"
	else:
		if GameState.buy_car(dealer_browse_index):
			upgrade_notice_label.text = "PEMBELIAN BERHASIL! MOBIL MASUK GARASI"
		else:
			upgrade_notice_label.text = "RP BELUM CUKUP UNTUK MEMBELI MOBIL"
	_refresh_ui()


func _format_currency(amount: int) -> String:
	var digits := str(maxi(0, amount))
	var grouped := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			grouped += "."
		grouped += digits[i]
	return grouped


func _refresh_ui() -> void:
	if get_node_or_null("/root/GameState") == null:
		return

	if is_instance_valid(mode_suramadu_btn):
		_style_mode_button(mode_suramadu_btn, selected_mode == "suramadu")
		_style_mode_button(mode_sandbox_btn, selected_mode == "sandbox")

	if dealer_browse_index < 0 or dealer_browse_index >= GameState.car_catalog.size():
		dealer_browse_index = clampi(GameState.selected_car_index, 0, GameState.car_catalog.size() - 1)
	var car: Dictionary = GameState.car_catalog[dealer_browse_index]
	var car_name := str(car.get("name", "UNKNOWN CAR"))
	var is_owned: bool = GameState.is_car_owned(dealer_browse_index)
	var is_selected: bool = dealer_browse_index == GameState.selected_car_index
	_refresh_dealer_preview()

	if is_instance_valid(garage_car_label):
		garage_car_label.text = car_name
		cash_balance_label.text = "SALDO RP  •  Rp%s" % _format_currency(int(GameState.cash_rp))
		cash_balance_label.add_theme_color_override("font_color", Color(0.32, 0.96, 0.58))
		garage_index_label.text = ("MOBIL DIMILIKI" if is_owned else "BELUM DIMILIKI") + "  •  %d / %d" % [dealer_browse_index + 1, GameState.car_catalog.size()]
		if is_owned:
			dealer_action_btn.text = "MOBIL SEDANG DIPAKAI" if is_selected else "PILIH MOBIL INI"
			dealer_action_btn.disabled = is_selected
			upgrade_notice_label.text = "TINGKATKAN PERFORMA MOBIL" if upgrade_notice_label.text == "" else upgrade_notice_label.text
		else:
			dealer_action_btn.text = "BELI MOBIL  •  Rp%s" % _format_currency(int(car.get("price", 0)))
			dealer_action_btn.disabled = int(GameState.cash_rp) < int(car.get("price", 0))
			upgrade_notice_label.text = "MOBIL SHOWROOM  •  BELUM DIMILIKI"
		for control in [engine_bar.get_parent(), handling_bar.get_parent(), nitro_bar.get_parent(), engine_btn, handling_btn, nitro_btn]:
			control.visible = is_owned
		# Bars describe the car being browsed in the dealer, not whichever car
		# happens to be selected in the garage.
		engine_bar.value = float(car.get("base_force", 3200.0)) + float(GameState.engine_level) * 450.0
		handling_bar.value = float(car.get("base_steer", 0.44)) + float(GameState.handling_level) * 0.025
		nitro_bar.value = float(car.get("base_nitro", 1.75)) + float(GameState.nitro_level) * 0.12
		var engine_cost := GameState.get_upgrade_cost("engine")
		var handling_cost := GameState.get_upgrade_cost("handling")
		var nitro_cost := GameState.get_upgrade_cost("nitro")
		engine_btn.text = "UPGRADE ENGINE   •   LV %d / 5   •   Rp%s" % [int(GameState.engine_level),_format_currency(engine_cost)]
		handling_btn.text = "UPGRADE HANDLING   •   LV %d / 5   •   Rp%s" % [int(GameState.handling_level),_format_currency(handling_cost)]
		nitro_btn.text = "UPGRADE NITRO   •   LV %d / 5   •   Rp%s" % [int(GameState.nitro_level),_format_currency(nitro_cost)]
		engine_btn.disabled = int(GameState.engine_level) >= 5
		handling_btn.disabled = int(GameState.handling_level) >= 5
		nitro_btn.disabled = int(GameState.nitro_level) >= 5
