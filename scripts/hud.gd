extends CanvasLayer
## Android HUD using TouchScreenButton for true simultaneous multitouch.
## Supports drive controls, walking joystick, vehicle enter/exit and NPC quests.

const MAIN_MENU_PATH := "res://scenes/main_menu.tscn"

var car: Node3D
var player: Node3D
var on_foot: bool = false

var root_ui: Control
var info_label: Label
var status_label: Label
var speed_label: Label
var btn_exit_enter: Button
var btn_menu: Button
var btn_interact: Button

var joy_base: PanelContainer
var joy_knob: Panel
var joy_touch_index: int = -1
var joy_center: Vector2 = Vector2.ZERO
var joy_radius: float = 48.0

var dialogue_panel: PanelContainer
var dialogue_title: Label
var dialogue_body: Label
var dialogue_accept: Button
var dialogue_npc: Node3D
var dialogue_quest: Dictionary = {}

var touch_controls: Array[Dictionary] = []
var elapsed_time: float = 0.0


func _ready() -> void:
	layer = 30
	var scene_root := get_parent()
	if scene_root != null:
		car = scene_root.get_node_or_null("Car") as Node3D
		player = scene_root.get_node_or_null("Player") as Node3D

	if car == null:
		push_error("[HUD] Main/Car node missing.")
	if player == null:
		push_error("[HUD] Main/Player node missing.")

	_build_ui()
	_layout_ui()
	get_viewport().size_changed.connect(_layout_ui)
	_sync_mode_state(true)


func _panel_style(bg: Color, border: Color, radius: int = 14) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func _button_style(button: Button, bg: Color, border: Color, font_size: int = 13) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.add_theme_stylebox_override("normal", _panel_style(bg, border, 12))
	button.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.12), border, 12))
	button.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.15), Color.WHITE, 12))
	button.add_theme_color_override("font_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", font_size)


func _make_label(text_value: String, font_size: int, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _create_touch_zone(role: String, caption: String, action: String, size_value: Vector2, bg: Color, border: Color) -> void:
	# TouchScreenButton handles multiple simultaneous fingers independently.
	var touch := TouchScreenButton.new()
	touch.name = "Touch_" + role
	touch.action = action
	var hit_shape := RectangleShape2D.new()
	hit_shape.size = size_value
	touch.shape = hit_shape
	touch.passby_press = true
	touch.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
	add_child(touch)

	var visual := PanelContainer.new()
	visual.name = "Visual_" + role
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.add_theme_stylebox_override("panel", _panel_style(bg, border, 16))
	root_ui.add_child(visual)
	var label := _make_label(caption, 14, Color(0.96, 0.98, 1.0))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visual.add_child(label)

	touch_controls.append({
		"role": role,
		"touch": touch,
		"visual": visual,
		"size": size_value
	})

	if role == "NITRO":
		touch.pressed.connect(func(): _set_car_value("nitro_input", true))
		touch.released.connect(func(): _set_car_value("nitro_input", false))
	elif role == "DRIFT":
		touch.pressed.connect(func(): _set_car_value("drift_input", true))
		touch.released.connect(func(): _set_car_value("drift_input", false))


func _build_ui() -> void:
	root_ui = Control.new()
	root_ui.name = "HUDRoot"
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root_ui)

	var info_panel := PanelContainer.new()
	info_panel.position = Vector2(14.0, 12.0)
	info_panel.size = Vector2(230.0, 88.0)
	info_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.035, 0.065, 0.88), Color(0.22, 0.48, 0.78, 0.9), 12))
	root_ui.add_child(info_panel)
	var info_column := VBoxContainer.new()
	info_column.add_theme_constant_override("separation", 1)
	info_panel.add_child(info_column)
	info_label = _make_label("MODE: MENGEMUDI\nTIME: 00:00.00\nPOS: (0, 0)", 11, Color(0.91, 0.95, 1.0))
	info_column.add_child(info_label)
	status_label = _make_label("SYSTEM READY", 9, Color(0.48, 0.86, 0.67))
	info_column.add_child(status_label)

	btn_menu = Button.new()
	btn_menu.text = "◀ MENU"
	btn_menu.size = Vector2(102.0, 38.0)
	_button_style(btn_menu, Color(0.055, 0.085, 0.14, 0.94), Color(0.30, 0.52, 0.80), 11)
	btn_menu.pressed.connect(_on_menu_pressed)
	root_ui.add_child(btn_menu)

	speed_label = _make_label("0 KM/H", 27, Color(1.0, 0.95, 0.80))
	speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root_ui.add_child(speed_label)

	btn_exit_enter = Button.new()
	btn_exit_enter.text = "KELUAR"
	btn_exit_enter.size = Vector2(126.0, 54.0)
	_button_style(btn_exit_enter, Color(0.68, 0.30, 0.055, 0.96), Color(1.0, 0.70, 0.24), 14)
	btn_exit_enter.pressed.connect(_on_toggle_vehicle)
	root_ui.add_child(btn_exit_enter)

	btn_interact = Button.new()
	btn_interact.text = "INTERAKSI"
	btn_interact.size = Vector2(142.0, 50.0)
	btn_interact.visible = false
	_button_style(btn_interact, Color(0.08, 0.34, 0.63, 0.96), Color(0.42, 0.76, 1.0), 13)
	btn_interact.pressed.connect(_on_interact_pressed)
	root_ui.add_child(btn_interact)

	# Four independent driving actions. TouchScreenButton is essential here:
	# ordinary Control/Button touch emulation commonly collapses to one pointer.
	_create_touch_zone("LEFT", "◀", "ui_left", Vector2(74, 74), Color(0.035, 0.075, 0.13, 0.88), Color(0.32, 0.60, 0.92))
	_create_touch_zone("RIGHT", "▶", "ui_right", Vector2(74, 74), Color(0.035, 0.075, 0.13, 0.88), Color(0.32, 0.60, 0.92))
	_create_touch_zone("GAS", "GAS", "ui_up", Vector2(88, 98), Color(0.055, 0.37, 0.16, 0.94), Color(0.35, 0.91, 0.48))
	_create_touch_zone("BRAKE", "REM", "ui_down", Vector2(76, 72), Color(0.52, 0.075, 0.085, 0.94), Color(1.0, 0.36, 0.36))
	_create_touch_zone("NITRO", "NOS", "", Vector2(72, 48), Color(0.045, 0.22, 0.55, 0.94), Color(0.34, 0.69, 1.0))
	_create_touch_zone("DRIFT", "DRIFT", "", Vector2(76, 48), Color(0.28, 0.085, 0.40, 0.94), Color(0.76, 0.39, 0.98))

	# On-foot joystick; manual touch-index tracking keeps its drag independent.
	joy_base = PanelContainer.new()
	joy_base.size = Vector2(142.0, 142.0)
	joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_base.visible = false
	joy_base.add_theme_stylebox_override("panel", _panel_style(Color(0.035, 0.075, 0.13, 0.42), Color(0.34, 0.67, 0.98, 0.82), 72))
	root_ui.add_child(joy_base)
	joy_knob = Panel.new()
	joy_knob.position = Vector2(48.0, 48.0)
	joy_knob.size = Vector2(46.0, 46.0)
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_theme_stylebox_override("panel", _panel_style(Color(0.13, 0.48, 0.82, 0.9), Color(0.85, 0.94, 1.0), 30))
	joy_base.add_child(joy_knob)

	_build_dialogue_panel()


func _build_dialogue_panel() -> void:
	dialogue_panel = PanelContainer.new()
	dialogue_panel.visible = false
	dialogue_panel.size = Vector2(440.0, 230.0)
	dialogue_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	dialogue_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.018, 0.032, 0.055, 0.98), Color(0.30, 0.65, 0.95), 18))
	root_ui.add_child(dialogue_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 9)
	dialogue_panel.add_child(column)
	dialogue_title = _make_label("NPC", 18, Color(1.0, 0.78, 0.28))
	column.add_child(dialogue_title)
	dialogue_body = _make_label("Dialog NPC", 13, Color(0.88, 0.92, 0.98))
	dialogue_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialogue_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(dialogue_body)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 8)
	column.add_child(buttons)
	dialogue_accept = Button.new()
	dialogue_accept.text = "AMBIL QUEST"
	dialogue_accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button_style(dialogue_accept, Color(0.08, 0.40, 0.18), Color(0.38, 0.88, 0.48), 12)
	dialogue_accept.pressed.connect(_accept_current_quest)
	buttons.add_child(dialogue_accept)
	var close_button := Button.new()
	close_button.text = "TUTUP"
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button_style(close_button, Color(0.12, 0.15, 0.21), Color(0.36, 0.44, 0.57), 12)
	close_button.pressed.connect(func(): dialogue_panel.hide())
	buttons.add_child(close_button)


func _layout_ui() -> void:
	if root_ui == null:
		return
	var view_size := get_viewport().get_visible_rect().size
	var w := view_size.x
	var h := view_size.y

	btn_menu.position = Vector2(14.0, 108.0)
	speed_label.position = Vector2(w - 190.0, 16.0)
	speed_label.size = Vector2(174.0, 42.0)
	btn_exit_enter.position = Vector2(w - 146.0, 68.0)
	btn_interact.position = Vector2(w - 164.0, h - 190.0)
	joy_base.position = Vector2(24.0, h - 166.0)
	dialogue_panel.position = Vector2((w - dialogue_panel.size.x) * 0.5, (h - dialogue_panel.size.y) * 0.5)

	var rects := {
		"LEFT": Rect2(Vector2(24.0, h - 100.0), Vector2(74.0, 74.0)),
		"RIGHT": Rect2(Vector2(108.0, h - 100.0), Vector2(74.0, 74.0)),
		"GAS": Rect2(Vector2(w - 112.0, h - 126.0), Vector2(88.0, 98.0)),
		"BRAKE": Rect2(Vector2(w - 204.0, h - 103.0), Vector2(76.0, 72.0)),
		"NITRO": Rect2(Vector2(w - 202.0, h - 160.0), Vector2(72.0, 48.0)),
		"DRIFT": Rect2(Vector2(w - 294.0, h - 103.0), Vector2(76.0, 48.0))
	}
	for entry in touch_controls:
		var rect: Rect2 = rects[str(entry["role"])]
		var touch := entry["touch"] as TouchScreenButton
		var visual := entry["visual"] as PanelContainer
		touch.position = rect.position + rect.size * 0.5
		var hit_shape := touch.shape as RectangleShape2D
		hit_shape.size = rect.size
		visual.position = rect.position
		visual.size = rect.size


func _set_car_value(property_name: String, value: Variant) -> void:
	if car != null and is_instance_valid(car):
		car.set(property_name, value)


func _clear_vehicle_inputs() -> void:
	_set_car_value("steer_input", 0.0)
	_set_car_value("throttle_input", 0.0)
	_set_car_value("brake_input", 0.0)
	_set_car_value("nitro_input", false)
	_set_car_value("drift_input", false)


func _set_vehicle_driver_enabled(enabled: bool) -> void:
	if car == null or not is_instance_valid(car):
		return
	if car.has_method("set_vehicle_active"):
		car.call("set_vehicle_active", enabled)
	else:
		car.set("driver_enabled", enabled)


func _set_camera_current(target: Node) -> void:
	if target == null or not is_instance_valid(target):
		return
	var target_camera: Variant = target.get("camera")
	if target_camera is Camera3D:
		(target_camera as Camera3D).make_current()


func _on_toggle_vehicle() -> void:
	if car == null or player == null or not is_instance_valid(car) or not is_instance_valid(player):
		status_label.text = "ERROR: CAR / PLAYER NOT FOUND"
		return

	if not on_foot:
		_clear_vehicle_inputs()
		if car.has_method("stop_for_exit"):
			car.call("stop_for_exit")
		_set_vehicle_driver_enabled(false)
		if not player.has_method("exit_car"):
			_set_vehicle_driver_enabled(true)
			status_label.text = "ERROR: exit_car() NOT FOUND"
			return
		var exited: Variant = player.call("exit_car", car)
		if typeof(exited) == TYPE_BOOL and bool(exited) and bool(player.get("is_active")):
			on_foot = true
			_set_camera_current(player)
			status_label.text = "KARAKTER KELUAR"
		else:
			_set_vehicle_driver_enabled(true)
			status_label.text = "GAGAL KELUAR: PERIKSA POSISI TANAH"
	else:
		if not player.has_method("enter_car"):
			status_label.text = "ERROR: enter_car() NOT FOUND"
			return
		var entered: Variant = player.call("enter_car")
		if typeof(entered) == TYPE_BOOL and bool(entered):
			on_foot = false
			_set_vehicle_driver_enabled(true)
			_set_camera_current(car)
			status_label.text = "KEMBALI MENGEMUDI"
		else:
			status_label.text = "DEKATI MOBIL UNTUK MASUK"

	_update_mode_visibility()


func _update_mode_visibility() -> void:
	for entry in touch_controls:
		var touch := entry["touch"] as TouchScreenButton
		var visual := entry["visual"] as Control
		touch.visible = not on_foot
		visual.visible = not on_foot
	joy_base.visible = on_foot
	speed_label.visible = not on_foot
	btn_exit_enter.text = "MASUK" if on_foot else "KELUAR"
	btn_exit_enter.disabled = on_foot and (player == null or not is_instance_valid(player) or not bool(player.get("near_car")))


func _sync_mode_state(force_update: bool = false) -> void:
	var actual_on_foot := false
	if player != null and is_instance_valid(player):
		actual_on_foot = bool(player.get("is_active"))	
	if force_update or actual_on_foot != on_foot:
		on_foot = actual_on_foot
		_update_mode_visibility()


func _on_interact_pressed() -> void:
	if not on_foot or player == null or not is_instance_valid(player):
		return
	var npc_value: Variant = player.get("nearby_npc")
	if not (npc_value is Node3D) or not is_instance_valid(npc_value):
		status_label.text = "TIDAK ADA NPC DI DEKATMU"
		return
	dialogue_npc = npc_value as Node3D
	if not dialogue_npc.has_method("get_quest_info"):
		status_label.text = "NPC INI BELUM MEMILIKI DIALOG"
		return
	var quest_value: Variant = dialogue_npc.call("get_quest_info")
	if not (quest_value is Dictionary):
		status_label.text = "DATA QUEST NPC TIDAK VALID"
		return
	dialogue_quest = quest_value
	dialogue_title.text = str(dialogue_quest.get("npc", "NPC")) + "  /  " + str(dialogue_quest.get("title", "QUEST"))
	var description := str(dialogue_quest.get("dialogue", dialogue_quest.get("desc", "")))
	var reward: int = int(dialogue_quest.get("reward", 0))
	dialogue_body.text = description + "\n\nHadiah: Rp " + str(reward)
	dialogue_accept.disabled = bool(dialogue_npc.get("quest_accepted")) or bool(dialogue_npc.get("quest_done"))
	dialogue_accept.text = "QUEST SUDAH DIAMBIL" if dialogue_accept.disabled else "AMBIL QUEST"
	dialogue_panel.show()


func _accept_current_quest() -> void:
	if dialogue_npc == null or not is_instance_valid(dialogue_npc):
		dialogue_panel.hide()
		return
	var main_root := get_parent()
	var world_node := main_root.get_node_or_null("World") if main_root != null else null
	var quest_manager := world_node.get_node_or_null("QuestManager") if world_node != null else null
	if quest_manager == null or not quest_manager.has_method("accept_quest"):
		status_label.text = "QUEST MANAGER TIDAK DITEMUKAN"
		return
	quest_manager.call("accept_quest", dialogue_quest)
	if dialogue_npc.has_method("mark_accepted"):
		dialogue_npc.call("mark_accepted")
	dialogue_accept.disabled = true
	dialogue_accept.text = "QUEST DIAMBIL"
	status_label.text = "QUEST DITERIMA"
	dialogue_panel.hide()


func _on_menu_pressed() -> void:
	_clear_vehicle_inputs()
	if player != null and is_instance_valid(player):
		player.set("move_input", Vector2.ZERO)
	if ResourceLoader.exists(MAIN_MENU_PATH):
		get_tree().change_scene_to_file(MAIN_MENU_PATH)
	else:
		push_error("Main menu scene missing: " + MAIN_MENU_PATH)


func _input(event: InputEvent) -> void:
	if not on_foot or not joy_base.visible:
		return
	var joystick_rect := Rect2(joy_base.position, joy_base.size)
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and joy_touch_index == -1 and joystick_rect.grow(18.0).has_point(touch.position):
			joy_touch_index = touch.index
			joy_center = joystick_rect.get_center()
			_update_joystick(touch.position)
		elif not touch.pressed and touch.index == joy_touch_index:
			joy_touch_index = -1
			joy_knob.position = Vector2(48.0, 48.0)
			if player != null and is_instance_valid(player):
				player.set("move_input", Vector2.ZERO)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == joy_touch_index:
			_update_joystick(drag.position)


func _update_joystick(screen_position: Vector2) -> void:
	var difference := screen_position - joy_center
	var clamped_difference := difference.limit_length(joy_radius)
	joy_knob.position = Vector2(48.0, 48.0) + clamped_difference
	if player != null and is_instance_valid(player):
		# Screen Y grows downward; invert it so dragging up walks forward.
		player.set("move_input", Vector2(clamped_difference.x / joy_radius, -clamped_difference.y / joy_radius))


func _process(delta: float) -> void:
	elapsed_time += delta
	_sync_mode_state()

	var minutes := int(elapsed_time) / 60
	var seconds := fmod(elapsed_time, 60.0)
	var active_node: Node3D = player if on_foot else car
	var x_pos := 0
	var z_pos := 0
	if active_node != null and is_instance_valid(active_node):
		x_pos = int(active_node.global_position.x)
		z_pos = int(active_node.global_position.z)
	info_label.text = "MODE: %s\nTIME: %02d:%05.2f\nPOS: (%d, %d)" % ["JALAN KAKI" if on_foot else "MENGEMUDI", minutes, seconds, x_pos, z_pos]

	if not on_foot and car != null and is_instance_valid(car) and car.has_method("get_speed_kmh"):
		speed_label.text = "%d KM/H" % int(round(float(car.call("get_speed_kmh"))))

	var npc_nearby := false
	if on_foot and player != null and is_instance_valid(player):
		var nearby_value: Variant = player.get("nearby_npc")
		npc_nearby = nearby_value is Node3D and is_instance_valid(nearby_value)
	btn_interact.visible = on_foot and npc_nearby and not dialogue_panel.visible
	if on_foot and player != null and is_instance_valid(player):
		btn_exit_enter.disabled = not bool(player.get("near_car"))

	# Driving over a quest checkpoint also counts; the player script checks this
	# while on foot, and HUD forwards the vehicle position while seated.
	if not on_foot and car != null and is_instance_valid(car):
		var main_root := get_parent()
		var world_node := main_root.get_node_or_null("World") if main_root != null else null
		var quest_manager := world_node.get_node_or_null("QuestManager") if world_node != null else null
		if quest_manager != null and quest_manager.has_method("check_player_or_car_pos"):
			quest_manager.call("check_player_or_car_pos", car.global_position)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_vehicle_inputs()
		joy_touch_index = -1
		if player != null and is_instance_valid(player):
			player.set("move_input", Vector2.ZERO)
