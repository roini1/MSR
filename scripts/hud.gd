extends CanvasLayer

var car: Node = null
var player: Node = null
var quest_manager: Node = null
var is_sandbox: bool = false
var is_on_foot: bool = false
var race_time: float = 0.0
var is_map_expanded: bool = false
var active_npc_for_dialog: Node = null

# UI References
var info_title_lbl: Label
var info_sub_lbl: Label
var timer_lbl: Label
var dist_lbl: Label
var cash_lbl: Label
var minimap_btn: Control
var full_map_overlay: Control
var full_map_canvas: Control
var speedo_canvas: Control

var gas_btn: Button
var rem_btn: Button
var nos_btn: Button
var exit_enter_btn: Button
var talk_btn: Button

# Multi-touch tracking (agar belok sambil gas/rem/nos tidak saling memutus)
var gas_touch_idx: int = -1
var rem_touch_idx: int = -1
var nos_touch_idx: int = -1

# Joystick Kemudi Mobil (kiri bawah saat nyetir)
var steer_joy_base: Control
var steer_joy_knob: Vector2 = Vector2.ZERO
var steer_touch_idx: int = -1

# Joystick Jalan Kaki (kiri bawah saat turun dari mobil)
var joy_base: Control
var joy_knob: Vector2 = Vector2.ZERO
var joy_touch_index: int = -1

# Panel Dialog NPC
var dialog_panel: Panel
var dialog_name_lbl: Label
var dialog_text_lbl: Label

# Panel Misi Utama (kiri) & Kerja Sampingan (kanan)
var main_quest_panel: PanelContainer
var main_quest_lbl: Label
var side_quest_panel: PanelContainer
var side_quest_lbl: Label

const SURABAYA_START_Z: float = 1600.0
const BRIDGE_START_Z: float = 200.0
const BRIDGE_END_Z: float = -3400.0
const MADURA_END_Z: float = -5000.0
const FINISH_Z: float = -3350.0
const PYLON_Z_LIST: Array[float] = [-900.0, -1600.0, -2300.0]

const SANDBOX_X_ROADS: Array[float] = [-280.0, 0.0, 280.0]
const SANDBOX_Z_ROADS: Array[float] = [100.0, -180.0, -460.0, -740.0]

const PLAYER_SCRIPT_PATH: String = "res://scripts/player_character.gd"
const MENU_SCENE_PATHS: Array[String] = [
	"res://scenes/main_menu.tscn",
	"res://scenes/menu.tscn",
	"res://main_menu.tscn"
]

func _ready() -> void:
	layer = 10
	_detect_mode()
	_find_scene_refs()
	_ensure_player_character()
	_build_info_panel()
	_build_quest_panels()
	_build_minimap()
	_build_full_map_overlay()
	_build_touch_controls()
	_build_walk_controls()
	_build_dialog_panel()
	_build_speedometer()
	_refresh_quest_ui()

func _detect_mode() -> void:
	is_sandbox = false
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var m: String = str(raw_mode).to_lower().strip_edges()
			if "sandbox" in m or "madura" in m:
				is_sandbox = true

func _find_scene_refs() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	if car == null or not is_instance_valid(car):
		car = _search_car_recursive(root)
	if quest_manager == null or not is_instance_valid(quest_manager):
		quest_manager = root.find_child("QuestManager", true, false)
		if quest_manager != null and quest_manager.has_signal("quest_updated"):
			var cb: Callable = Callable(self, "_refresh_quest_ui")
			if not quest_manager.is_connected("quest_updated", cb):
				quest_manager.connect("quest_updated", cb)

func _search_car_recursive(node: Node) -> Node:
	if node is VehicleBody3D:
		return node
	for child in node.get_children():
		var found: Node = _search_car_recursive(child)
		if found != null:
			return found
	return null

func _ensure_player_character() -> void:
	var root: Node = get_tree().current_scene
	if root == null:
		return
	if player == null or not is_instance_valid(player):
		player = root.find_child("PlayerCharacter", true, false)
	if player == null and ResourceLoader.exists(PLAYER_SCRIPT_PATH):
		var ps: GDScript = load(PLAYER_SCRIPT_PATH) as GDScript
		if ps != null:
			player = ps.new()
			player.name = "PlayerCharacter"
			root.add_child(player)

func _make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_w
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = radius
	sb.corner_radius_top_right = radius
	sb.corner_radius_bottom_left = radius
	sb.corner_radius_bottom_right = radius
	return sb

func _build_info_panel() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(18, 16)
	panel.custom_minimum_size = Vector2(215, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.10, 0.18, 0.82), Color(0.28, 0.62, 0.95, 0.88), 10, 2))
	add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	margin.add_child(vbox)

	info_title_lbl = Label.new()
	info_title_lbl.text = "MODE: SANDBOX" if is_sandbox else "JEMBATAN SURAMADU"
	info_title_lbl.add_theme_font_size_override("font_size", 18)
	info_title_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	vbox.add_child(info_title_lbl)

	info_sub_lbl = Label.new()
	info_sub_lbl.text = "PULAU MADURA" if is_sandbox else "SURABAYA → MADURA"
	info_sub_lbl.add_theme_font_size_override("font_size", 14)
	info_sub_lbl.add_theme_color_override("font_color", Color(0.88, 0.93, 1.0))
	vbox.add_child(info_sub_lbl)

	timer_lbl = Label.new()
	timer_lbl.text = "TIME: 00:00.00"
	timer_lbl.add_theme_font_size_override("font_size", 14)
	timer_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	vbox.add_child(timer_lbl)

	dist_lbl = Label.new()
	dist_lbl.text = "AREA: KOTA & PLAZA" if is_sandbox else "FINIS: 3.35 km"
	dist_lbl.add_theme_font_size_override("font_size", 13)
	dist_lbl.add_theme_color_override("font_color", Color(0.50, 0.85, 1.0))
	vbox.add_child(dist_lbl)

	cash_lbl = Label.new()
	cash_lbl.text = "UANG: Rp100.000"
	cash_lbl.add_theme_font_size_override("font_size", 13)
	cash_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.58))
	vbox.add_child(cash_lbl)

	var menu_btn: Button = Button.new()
	menu_btn.text = "◀ MENU"
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.position = Vector2(18, 152)
	menu_btn.custom_minimum_size = Vector2(108, 36)
	menu_btn.add_theme_font_size_override("font_size", 14)
	menu_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.06, 0.12, 0.22, 0.86), Color(0.35, 0.68, 1.0, 0.85), 8, 2))
	menu_btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.14, 0.28, 0.48, 0.95), Color(0.55, 0.82, 1.0, 1.0), 8, 2))
	menu_btn.pressed.connect(_on_menu_pressed)
	add_child(menu_btn)

func _build_quest_panels() -> void:
	main_quest_panel = PanelContainer.new()
	main_quest_panel.position = Vector2(18, 198)
	main_quest_panel.custom_minimum_size = Vector2(215, 0)
	main_quest_panel.visible = false
	main_quest_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.09, 0.16, 0.80), Color(1.0, 0.80, 0.28, 0.90), 10, 2))
	add_child(main_quest_panel)

	var m_margin: MarginContainer = MarginContainer.new()
	m_margin.add_theme_constant_override("margin_left", 10)
	m_margin.add_theme_constant_override("margin_right", 10)
	m_margin.add_theme_constant_override("margin_top", 8)
	m_margin.add_theme_constant_override("margin_bottom", 8)
	main_quest_panel.add_child(m_margin)

	main_quest_lbl = Label.new()
	main_quest_lbl.add_theme_font_size_override("font_size", 12)
	main_quest_lbl.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	main_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m_margin.add_child(main_quest_lbl)

	side_quest_panel = PanelContainer.new()
	side_quest_panel.anchor_left = 1.0
	side_quest_panel.anchor_right = 1.0
	side_quest_panel.anchor_top = 0.0
	side_quest_panel.anchor_bottom = 0.0
	side_quest_panel.offset_left = -226
	side_quest_panel.offset_right = -18
	side_quest_panel.offset_top = 190
	side_quest_panel.visible = false
	side_quest_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.10, 0.18, 0.80), Color(0.35, 0.80, 1.0, 0.88), 10, 2))
	add_child(side_quest_panel)

	var s_margin: MarginContainer = MarginContainer.new()
	s_margin.add_theme_constant_override("margin_left", 10)
	s_margin.add_theme_constant_override("margin_right", 10)
	s_margin.add_theme_constant_override("margin_top", 8)
	s_margin.add_theme_constant_override("margin_bottom", 8)
	side_quest_panel.add_child(s_margin)

	side_quest_lbl = Label.new()
	side_quest_lbl.add_theme_font_size_override("font_size", 12)
	side_quest_lbl.add_theme_color_override("font_color", Color(0.84, 0.95, 1.0))
	side_quest_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s_margin.add_child(side_quest_lbl)

func _format_rp(val: int) -> String:
	var s: String = str(absi(val))
	var out: String = ""
	var count: int = 0
	for i in range(s.length() - 1, -1, -1):
		if count > 0 and count % 3 == 0:
			out = "." + out
		out = s[i] + out
		count += 1
	return ("-" if val < 0 else "") + "Rp" + out

func _refresh_quest_ui() -> void:
	if quest_manager == null or not is_instance_valid(quest_manager):
		return
	var cash_val = quest_manager.get("cash_rp")
	if cash_val != null and cash_lbl != null:
		cash_lbl.text = "UANG: " + _format_rp(int(cash_val))

	var mq: Array = quest_manager.get("main_quests") if quest_manager.get("main_quests") != null else []
	var sq: Array = quest_manager.get("side_quests") if quest_manager.get("side_quests") != null else []

	var m_lines: Array[String] = []
	for q in mq:
		var st: String = "✓ " if bool(q.get("done", false)) else "• "
		m_lines.append(st + str(q.get("title", "")))
	main_quest_panel.visible = not m_lines.is_empty()
	if main_quest_panel.visible:
		main_quest_lbl.text = "MISI UTAMA\n" + "\n".join(m_lines)

	var s_lines: Array[String] = []
	for q in sq:
		var st: String = "✓ " if bool(q.get("done", false)) else "• "
		s_lines.append(st + str(q.get("title", "")))
	side_quest_panel.visible = not s_lines.is_empty()
	if side_quest_panel.visible:
		side_quest_lbl.text = "KERJA SAMPINGAN\n" + "\n".join(s_lines)

func _on_menu_pressed() -> void:
	for p in MENU_SCENE_PATHS:
		if ResourceLoader.exists(p):
			get_tree().change_scene_to_file(p)
			return
	get_tree().reload_current_scene()

func _build_minimap() -> void:
	minimap_btn = Control.new()
	minimap_btn.anchor_left = 1.0
	minimap_btn.anchor_right = 1.0
	minimap_btn.anchor_top = 0.0
	minimap_btn.anchor_bottom = 0.0
	minimap_btn.offset_left = -182
	minimap_btn.offset_right = -18
	minimap_btn.offset_top = 16
	minimap_btn.offset_bottom = 180
	minimap_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap_btn.draw.connect(_draw_minimap)
	minimap_btn.gui_input.connect(_on_minimap_input)
	add_child(minimap_btn)

func _on_minimap_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or \
	   (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		_toggle_full_map(true)

func _build_full_map_overlay() -> void:
	full_map_overlay = Control.new()
	full_map_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	full_map_overlay.visible = false
	full_map_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(full_map_overlay)

	var dim: ColorRect = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.01, 0.03, 0.07, 0.80)
	dim.gui_input.connect(_on_full_map_bg_input)
	full_map_overlay.add_child(dim)

	var card: Panel = Panel.new()
	card.anchor_left = 0.10
	card.anchor_right = 0.90
	card.anchor_top = 0.08
	card.anchor_bottom = 0.92
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.04, 0.08, 0.16, 0.96), Color(0.32, 0.72, 1.0, 0.95), 16, 3))
	full_map_overlay.add_child(card)

	var title: Label = Label.new()
	title.text = "PETA PULAU MADURA (SANDBOX)" if is_sandbox else "PETA SURABAYA ↔ JEMBATAN SURAMADU ↔ MADURA"
	title.anchor_left = 0.0
	title.anchor_right = 1.0
	title.offset_top = 12
	title.offset_bottom = 44
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	card.add_child(title)

	var close_btn: Button = Button.new()
	close_btn.text = "✕ TUTUP"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.offset_left = -124
	close_btn.offset_right = -16
	close_btn.offset_top = 10
	close_btn.offset_bottom = 48
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.68, 0.14, 0.16, 0.95), Color(1.0, 0.45, 0.45, 0.95), 8, 2))
	close_btn.pressed.connect(func(): _toggle_full_map(false))
	card.add_child(close_btn)

	full_map_canvas = Control.new()
	full_map_canvas.anchor_left = 0.03
	full_map_canvas.anchor_right = 0.97
	full_map_canvas.anchor_top = 0.13
	full_map_canvas.anchor_bottom = 0.94
	full_map_canvas.clip_contents = true
	full_map_canvas.draw.connect(_draw_full_map)
	full_map_canvas.gui_input.connect(_on_full_map_bg_input)
	card.add_child(full_map_canvas)

func _on_full_map_bg_input(event: InputEvent) -> void:
	if (event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed) or \
	   (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT):
		_toggle_full_map(false)

func _toggle_full_map(open: bool) -> void:
	is_map_expanded = open
	if full_map_overlay != null:
		full_map_overlay.visible = open
	if open and full_map_canvas != null:
		full_map_canvas.queue_redraw()

func _make_touch_btn(text_val: String, bg: Color, border: Color, font_sz: int = 20) -> Button:
	var btn: Button = Button.new()
	btn.text = text_val
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 16, 3))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(bg.lightened(0.22), Color.WHITE, 16, 3))
	btn.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.10), border, 16, 3))
	return btn

func _build_touch_controls() -> void:
	steer_joy_base = Control.new()
	steer_joy_base.anchor_top = 1.0
	steer_joy_base.anchor_bottom = 1.0
	steer_joy_base.offset_left = 30
	steer_joy_base.offset_right = 200
	steer_joy_base.offset_top = -196
	steer_joy_base.offset_bottom = -26
	steer_joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	steer_joy_base.draw.connect(_draw_steer_joystick)
	add_child(steer_joy_base)

	gas_btn = _make_touch_btn("GAS", Color(0.12, 0.62, 0.36, 0.86), Color(0.45, 0.96, 0.66, 0.95), 20)
	gas_btn.anchor_left = 1.0
	gas_btn.anchor_right = 1.0
	gas_btn.anchor_top = 1.0
	gas_btn.anchor_bottom = 1.0
	gas_btn.offset_left = -310
	gas_btn.offset_right = -214
	gas_btn.offset_top = -224
	gas_btn.offset_bottom = -132
	gas_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gas_btn)

	rem_btn = _make_touch_btn("REM", Color(0.76, 0.18, 0.20, 0.86), Color(1.0, 0.48, 0.48, 0.95), 20)
	rem_btn.anchor_left = 1.0
	rem_btn.anchor_right = 1.0
	rem_btn.anchor_top = 1.0
	rem_btn.anchor_bottom = 1.0
	rem_btn.offset_left = -310
	rem_btn.offset_right = -214
	rem_btn.offset_top = -118
	rem_btn.offset_bottom = -26
	rem_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rem_btn)

	nos_btn = _make_touch_btn("NOS", Color(0.12, 0.44, 0.82, 0.88), Color(0.45, 0.82, 1.0, 0.95), 20)
	nos_btn.anchor_left = 1.0
	nos_btn.anchor_right = 1.0
	nos_btn.anchor_top = 1.0
	nos_btn.anchor_bottom = 1.0
	nos_btn.offset_left = -418
	nos_btn.offset_right = -324
	nos_btn.offset_top = -118
	nos_btn.offset_bottom = -26
	nos_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(nos_btn)

	exit_enter_btn = _make_touch_btn("KELUAR", Color(0.78, 0.50, 0.10, 0.92), Color(1.0, 0.82, 0.35, 0.98), 16)
	exit_enter_btn.anchor_left = 1.0
	exit_enter_btn.anchor_right = 1.0
	exit_enter_btn.anchor_top = 1.0
	exit_enter_btn.anchor_bottom = 1.0
	exit_enter_btn.offset_left = -418
	exit_enter_btn.offset_right = -324
	exit_enter_btn.offset_top = -224
	exit_enter_btn.offset_bottom = -132
	exit_enter_btn.pressed.connect(_on_exit_enter_pressed)
	add_child(exit_enter_btn)

	talk_btn = _make_touch_btn("SAPA", Color(0.14, 0.58, 0.72, 0.94), Color(0.55, 0.92, 1.0, 1.0), 15)
	talk_btn.anchor_left = 1.0
	talk_btn.anchor_right = 1.0
	talk_btn.anchor_top = 1.0
	talk_btn.anchor_bottom = 1.0
	talk_btn.offset_left = -220
	talk_btn.offset_right = -24
	talk_btn.offset_top = -110
	talk_btn.offset_bottom = -50
	talk_btn.visible = false
	talk_btn.pressed.connect(_on_talk_pressed)
	add_child(talk_btn)

func _build_walk_controls() -> void:
	joy_base = Control.new()
	joy_base.anchor_top = 1.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 30
	joy_base.offset_right = 200
	joy_base.offset_top = -196
	joy_base.offset_bottom = -26
	joy_base.visible = false
	joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
	joy_base.draw.connect(_draw_joystick)
	add_child(joy_base)

# Multi-touch terpusat: tiap jari dilacak via index -> BELOK + GAS + REM + NOS jalan bersamaan
func _input(event: InputEvent) -> void:
	if is_map_expanded or dialog_panel.visible:
		return

	if event is InputEventScreenTouch:
		var t: InputEventScreenTouch = event as InputEventScreenTouch
		var p: Vector2 = t.position
		if t.pressed:
			if not is_on_foot:
				if steer_joy_base.visible and steer_joy_base.get_global_rect().grow(24.0).has_point(p) and steer_touch_idx == -1:
					steer_touch_idx = t.index
					_update_steer_joystick(p)
				elif gas_btn.visible and gas_btn.get_global_rect().grow(10.0).has_point(p) and gas_touch_idx == -1:
					gas_touch_idx = t.index
					_set_car_prop("throttle_input", 1.0)
				elif rem_btn.visible and rem_btn.get_global_rect().grow(10.0).has_point(p) and rem_touch_idx == -1:
					rem_touch_idx = t.index
					_set_car_prop("brake_input", 1.0)
				elif nos_btn.visible and nos_btn.get_global_rect().grow(10.0).has_point(p) and nos_touch_idx == -1:
					nos_touch_idx = t.index
					_set_car_prop("nitro_input", true)
			else:
				if joy_base.visible and joy_base.get_global_rect().grow(24.0).has_point(p) and joy_touch_index == -1:
					joy_touch_index = t.index
					_update_walk_joystick(p)
		else:
			if t.index == steer_touch_idx:
				steer_touch_idx = -1
				steer_joy_knob = Vector2.ZERO
				_set_car_prop("steer_input", 0.0)
				steer_joy_base.queue_redraw()
			if t.index == gas_touch_idx:
				gas_touch_idx = -1
				_set_car_prop("throttle_input", 0.0)
			if t.index == rem_touch_idx:
				rem_touch_idx = -1
				_set_car_prop("brake_input", 0.0)
			if t.index == nos_touch_idx:
				nos_touch_idx = -1
				_set_car_prop("nitro_input", false)
			if t.index == joy_touch_index:
				joy_touch_index = -1
				joy_knob = Vector2.ZERO
				if player != null and is_instance_valid(player):
					player.set("move_input", Vector2.ZERO)
				joy_base.queue_redraw()

	elif event is InputEventScreenDrag:
		var d: InputEventScreenDrag = event as InputEventScreenDrag
		if d.index == steer_touch_idx and not is_on_foot:
			_update_steer_joystick(d.position)
		elif d.index == joy_touch_index and is_on_foot:
			_update_walk_joystick(d.position)

func _update_steer_joystick(global_pos: Vector2) -> void:
	var r_rect: Rect2 = steer_joy_base.get_global_rect()
	var c: Vector2 = r_rect.position + r_rect.size * 0.5
	var max_r: float = minf(r_rect.size.x, r_rect.size.y) * 0.42
	steer_joy_knob = ((global_pos - c) / max_r).limit_length(1.0)
	_set_car_prop("steer_input", -steer_joy_knob.x)
	steer_joy_base.queue_redraw()

func _update_walk_joystick(global_pos: Vector2) -> void:
	var r_rect: Rect2 = joy_base.get_global_rect()
	var c: Vector2 = r_rect.position + r_rect.size * 0.5
	var max_r: float = minf(r_rect.size.x, r_rect.size.y) * 0.42
	joy_knob = ((global_pos - c) / max_r).limit_length(1.0)
	if player != null and is_instance_valid(player):
		player.set("move_input", joy_knob)
	joy_base.queue_redraw()

func _draw_steer_joystick() -> void:
	var c: Vector2 = steer_joy_base.size * 0.5
	var r: float = minf(c.x, c.y) - 6.0
	steer_joy_base.draw_circle(c, r, Color(0.06, 0.12, 0.22, 0.62))
	steer_joy_base.draw_arc(c, r, 0.0, TAU, 44, Color(0.38, 0.76, 1.0, 0.90), 3.0)
	steer_joy_base.draw_circle(c + steer_joy_knob * (r * 0.52), 28.0, Color(0.28, 0.78, 1.0, 0.88))

	var font: Font = ThemeDB.fallback_font
	if font != null:
		steer_joy_base.draw_string(font, Vector2(c.x - 24, c.y + r - 10), "BELOK", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(0.85, 0.94, 1.0, 0.85))

func _draw_joystick() -> void:
	var c: Vector2 = joy_base.size * 0.5
	var r: float = minf(c.x, c.y) - 6.0
	joy_base.draw_circle(c, r, Color(0.08, 0.14, 0.24, 0.58))
	joy_base.draw_arc(c, r, 0.0, TAU, 40, Color(0.45, 0.78, 1.0, 0.88), 3.0)
	joy_base.draw_circle(c + joy_knob * (r * 0.52), 28.0, Color(0.32, 0.78, 1.0, 0.88))

	var font: Font = ThemeDB.fallback_font
	if font != null:
		joy_base.draw_string(font, Vector2(c.x - 24, c.y + r - 10), "JALAN", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(0.85, 0.94, 1.0, 0.85))

func _build_dialog_panel() -> void:
	dialog_panel = Panel.new()
	dialog_panel.anchor_left = 0.14
	dialog_panel.anchor_right = 0.86
	dialog_panel.anchor_top = 1.0
	dialog_panel.anchor_bottom = 1.0
	dialog_panel.offset_top = -182
	dialog_panel.offset_bottom = -20
	dialog_panel.visible = false
	dialog_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.09, 0.16, 0.95), Color(1.0, 0.82, 0.30, 0.95), 14, 3))
	add_child(dialog_panel)

	dialog_name_lbl = Label.new()
	dialog_name_lbl.anchor_left = 0.0
	dialog_name_lbl.anchor_right = 1.0
	dialog_name_lbl.offset_left = 20
	dialog_name_lbl.offset_right = -20
	dialog_name_lbl.offset_top = 12
	dialog_name_lbl.offset_bottom = 40
	dialog_name_lbl.add_theme_font_size_override("font_size", 18)
	dialog_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.84, 0.30))
	dialog_panel.add_child(dialog_name_lbl)

	dialog_text_lbl = Label.new()
	dialog_text_lbl.anchor_left = 0.0
	dialog_text_lbl.anchor_right = 1.0
	dialog_text_lbl.offset_left = 20
	dialog_text_lbl.offset_right = -20
	dialog_text_lbl.offset_top = 42
	dialog_text_lbl.offset_bottom = 104
	dialog_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dialog_text_lbl.add_theme_font_size_override("font_size", 15)
	dialog_text_lbl.add_theme_color_override("font_color", Color.WHITE)
	dialog_panel.add_child(dialog_text_lbl)

	var accept_btn: Button = _make_touch_btn("TERIMA", Color(0.12, 0.62, 0.34, 0.95), Color(0.45, 0.96, 0.64, 1.0), 15)
	accept_btn.anchor_left = 1.0
	accept_btn.anchor_right = 1.0
	accept_btn.anchor_top = 1.0
	accept_btn.anchor_bottom = 1.0
	accept_btn.offset_left = -224
	accept_btn.offset_right = -120
	accept_btn.offset_top = -50
	accept_btn.offset_bottom = -12
	accept_btn.pressed.connect(_on_accept_quest_pressed)
	dialog_panel.add_child(accept_btn)

	var close_btn: Button = _make_touch_btn("TUTUP", Color(0.68, 0.18, 0.20, 0.95), Color(1.0, 0.45, 0.45, 1.0), 15)
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.anchor_top = 1.0
	close_btn.anchor_bottom = 1.0
	close_btn.offset_left = -110
	close_btn.offset_right = -16
	close_btn.offset_top = -50
	close_btn.offset_bottom = -12
	close_btn.pressed.connect(func(): dialog_panel.visible = false)
	dialog_panel.add_child(close_btn)

func _on_exit_enter_pressed() -> void:
	_find_scene_refs()
	_ensure_player_character()
	if player == null or car == null:
		if info_sub_lbl != null:
			info_sub_lbl.text = "ERROR: player_character.gd!"
		return

	if not is_on_foot:
		is_on_foot = true
		steer_touch_idx = -1
		gas_touch_idx = -1
		rem_touch_idx = -1
		nos_touch_idx = -1
		steer_joy_knob = Vector2.ZERO
		steer_joy_base.queue_redraw()
		car.set("throttle_input", 0.0)
		car.set("brake_input", 0.0)
		car.set("steer_input", 0.0)
		car.set("nitro_input", false)
		car.set_process_input(false)

		player.call("exit_car", car)
		(player as Node3D).visible = true

		# Pastikan player punya kamera aktif dulu sebelum mematikan kamera mobil
		var p_cam: Camera3D = player.get("camera") as Camera3D
		if p_cam == null:
			p_cam = player.find_child("*", true, false) as Camera3D
		var car_cam: Camera3D = car.get("camera") as Camera3D
		if p_cam != null and p_cam.is_inside_tree():
			if car_cam != null:
				car_cam.current = false
			p_cam.current = true
			p_cam.make_current()
		elif car_cam != null:
			car_cam.current = true
			if info_sub_lbl != null:
				info_sub_lbl.text = "WARN: Cam karakter null"

		exit_enter_btn.text = "MASUK"
		exit_enter_btn.visible = true
		_set_driving_ui_visible(false)
	else:
		is_on_foot = false
		dialog_panel.visible = false
		joy_knob = Vector2.ZERO
		joy_touch_index = -1
		player.set("move_input", Vector2.ZERO)

		var p_cam: Camera3D = player.get("camera") as Camera3D
		if p_cam != null:
			p_cam.current = false
		player.call("enter_car")
		car.set_process_input(true)
		var car_cam: Camera3D = car.get("camera") as Camera3D
		if car_cam != null:
			car_cam.current = true
			car_cam.make_current()

		exit_enter_btn.text = "KELUAR"
		exit_enter_btn.visible = true
		_set_driving_ui_visible(true)

func _set_driving_ui_visible(show_drive: bool) -> void:
	steer_joy_base.visible = show_drive
	gas_btn.visible = show_drive
	rem_btn.visible = show_drive
	nos_btn.visible = show_drive
	speedo_canvas.visible = show_drive
	joy_base.visible = not show_drive
	if show_drive:
		talk_btn.visible = false

func _on_talk_pressed() -> void:
	if player == null or not is_instance_valid(player):
		return
	var npc: Node = player.get("nearby_npc")
	if npc == null or not is_instance_valid(npc):
		return
	active_npc_for_dialog = npc
	var info: Dictionary = npc.call("get_quest_info")
	dialog_name_lbl.text = str(info.get("npc", "NPC"))
	dialog_text_lbl.text = str(info.get("dialogue", "..."))
	dialog_panel.visible = true

func _on_accept_quest_pressed() -> void:
	if active_npc_for_dialog != null and is_instance_valid(active_npc_for_dialog):
		var info: Dictionary = active_npc_for_dialog.call("get_quest_info")
		active_npc_for_dialog.call("mark_accepted")
		if quest_manager != null and is_instance_valid(quest_manager):
			quest_manager.call("accept_quest", info)
	dialog_panel.visible = false

func _set_car_prop(prop: String, val) -> void:
	if car != null and is_instance_valid(car):
		car.set(prop, val)

func _build_speedometer() -> void:
	speedo_canvas = Control.new()
	speedo_canvas.anchor_left = 1.0
	speedo_canvas.anchor_right = 1.0
	speedo_canvas.anchor_top = 1.0
	speedo_canvas.anchor_bottom = 1.0
	speedo_canvas.offset_left = -196
	speedo_canvas.offset_right = -16
	speedo_canvas.offset_top = -196
	speedo_canvas.offset_bottom = -16
	speedo_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speedo_canvas.draw.connect(_draw_speedometer)
	add_child(speedo_canvas)

func _get_active_actor() -> Node3D:
	if is_on_foot and player != null and is_instance_valid(player):
		return player as Node3D
	if car != null and is_instance_valid(car):
		return car as Node3D
	return null

func _process(delta: float) -> void:
	if car == null or not is_instance_valid(car) or quest_manager == null or not is_instance_valid(quest_manager):
		_find_scene_refs()
	if player == null or not is_instance_valid(player):
		_ensure_player_character()

	race_time += delta
	var mins: int = int(race_time / 60.0)
	var secs: float = fmod(race_time, 60.0)
	if timer_lbl != null:
		timer_lbl.text = "TIME: %02d:%05.2f" % [mins, secs]

	var actor: Node3D = _get_active_actor()
	if actor != null:
		if quest_manager != null and is_instance_valid(quest_manager):
			quest_manager.call("check_player_or_car_pos", actor.global_position)
		if dist_lbl != null:
			if is_sandbox:
				var p: Vector3 = actor.global_position
				dist_lbl.text = "AREA: DRIFT PLAZA" if (p.x > 80.0 and p.z < -260.0 and p.z > -380.0) else "POS: (%d, %d)" % [int(p.x), int(p.z)]
			else:
				var d_finish: float = maxf(0.0, actor.global_position.z - FINISH_Z)
				dist_lbl.text = ("FINIS: %.2f km" % (d_finish / 1000.0)) if d_finish >= 1000.0 else ("FINIS: %d m" % int(d_finish))

	if is_on_foot and player != null and is_instance_valid(player):
		exit_enter_btn.visible = true
		var npc: Node = player.get("nearby_npc")
		if npc != null and is_instance_valid(npc):
			talk_btn.visible = true
			talk_btn.text = "SAPA " + str(npc.get("npc_name")).to_upper()
		else:
			talk_btn.visible = false
	else:
		exit_enter_btn.visible = true

	if minimap_btn != null:
		minimap_btn.queue_redraw()
	if is_map_expanded and full_map_canvas != null:
		full_map_canvas.queue_redraw()
	if speedo_canvas != null and speedo_canvas.visible:
		speedo_canvas.queue_redraw()

func _draw_player_arrow(canvas: Control, center: Vector2, angle: float, size_f: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		center + Vector2(0.0, -size_f * 1.25).rotated(angle),
		center + Vector2(size_f * 0.85, size_f * 0.95).rotated(angle),
		center + Vector2(0.0, size_f * 0.42).rotated(angle),
		center + Vector2(-size_f * 0.85, size_f * 0.95).rotated(angle)
	])
	canvas.draw_colored_polygon(pts, Color(0.28, 0.86, 1.0))

func _get_active_quest_targets() -> Array[Vector3]:
	var targets: Array[Vector3] = []
	if quest_manager == null or not is_instance_valid(quest_manager):
		return targets
	for key in ["main_quests", "side_quests"]:
		var arr = quest_manager.get(key)
		if arr is Array:
			for q in arr:
				if not bool(q.get("done", false)):
					var t = q.get("target")
					if t is Vector3:
						targets.append(t as Vector3)
	return targets

func _draw_minimap() -> void:
	var size_v: Vector2 = minimap_btn.size
	var center: Vector2 = size_v * 0.5
	var radius: float = minf(size_v.x, size_v.y) * 0.5 - 3.0

	minimap_btn.draw_circle(center, radius, Color(0.03, 0.08, 0.16, 0.90))
	minimap_btn.draw_arc(center, radius, 0.0, TAU, 56, Color(0.32, 0.72, 1.0, 0.95), 3.0)

	var actor: Node3D = _get_active_actor()
	if actor == null:
		return

	var actor_pos: Vector3 = actor.global_position
	var actor_yaw: float = actor.rotation.y
	var scale_px: float = 0.22 if is_sandbox else 0.06

	var to_map = func(w: Vector3) -> Vector2:
		var rel: Vector2 = Vector2(w.x - actor_pos.x, w.z - actor_pos.z) * scale_px
		return center + rel.rotated(actor_yaw)

	var clamp_in = func(pt: Vector2, pad: float) -> Vector2:
		var d: Vector2 = pt - center
		var max_r: float = radius - pad
		return center + d.normalized() * max_r if d.length() > max_r else pt

	if is_sandbox:
		for xr in SANDBOX_X_ROADS:
			minimap_btn.draw_line(clamp_in.call(to_map.call(Vector3(xr, 0.0, 110.0)), 6.0), clamp_in.call(to_map.call(Vector3(xr, 0.0, -750.0)), 6.0), Color(0.72, 0.78, 0.86, 0.85), 4.0)
		for zr in SANDBOX_Z_ROADS:
			minimap_btn.draw_line(clamp_in.call(to_map.call(Vector3(-290.0, 0.0, zr)), 6.0), clamp_in.call(to_map.call(Vector3(290.0, 0.0, zr)), 6.0), Color(0.72, 0.78, 0.86, 0.85), 4.0)

		for n in get_tree().get_nodes_in_group("npcs"):
			if n is Node3D:
				var qtype: String = str(n.get("quest_type"))
				var ncol: Color = Color(1.0, 0.84, 0.20) if qtype == "main" else Color(1.0, 0.34, 0.28)
				minimap_btn.draw_circle(clamp_in.call(to_map.call((n as Node3D).global_position), 8.0), 4.0, ncol)
	else:
		minimap_btn.draw_line(clamp_in.call(to_map.call(Vector3(0.0, 0.0, SURABAYA_START_Z)), 6.0), clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_START_Z)), 6.0), Color(0.24, 0.58, 0.34, 0.90), 9.0)
		minimap_btn.draw_line(clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_START_Z)), 6.0), clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_END_Z)), 6.0), Color(0.88, 0.90, 0.95, 0.95), 5.0)
		minimap_btn.draw_line(clamp_in.call(to_map.call(Vector3(0.0, 0.0, BRIDGE_END_Z)), 6.0), clamp_in.call(to_map.call(Vector3(0.0, 0.0, MADURA_END_Z)), 6.0), Color(0.24, 0.58, 0.34, 0.90), 9.0)
		minimap_btn.draw_circle(clamp_in.call(to_map.call(Vector3(0.0, 0.0, FINISH_Z)), 8.0), 5.5, Color(1.0, 0.22, 0.22))

	for tpos in _get_active_quest_targets():
		minimap_btn.draw_circle(clamp_in.call(to_map.call(tpos), 8.0), 5.0, Color(0.25, 0.96, 0.48))

	_draw_player_arrow(minimap_btn, center, 0.0, 7.5)
	var font: Font = ThemeDB.fallback_font
	if font != null:
		minimap_btn.draw_string(font, Vector2(center.x - 42, size_v.y - 12), "TAP: PETA", HORIZONTAL_ALIGNMENT_CENTER, 84, 11, Color(0.75, 0.90, 1.0, 0.9))

func _draw_full_map() -> void:
	var sz: Vector2 = full_map_canvas.size
	var font: Font = ThemeDB.fallback_font
	full_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.02, 0.06, 0.13, 1.0))
	var actor: Node3D = _get_active_actor()

	if is_sandbox:
		var margin: float = 42.0
		var map_rect: Rect2 = Rect2(margin, margin, sz.x - margin * 2.0, sz.y - margin * 2.0)
		full_map_canvas.draw_rect(map_rect, Color(0.11, 0.18, 0.12, 0.95))
		var to_full_sb = func(wx: float, wz: float) -> Vector2:
			return Vector2(map_rect.position.x + ((wx + 360.0) / 720.0) * map_rect.size.x, map_rect.position.y + ((wz - 180.0) / -1000.0) * map_rect.size.y)

		var dp1: Vector2 = to_full_sb.call(85.0, -265.0)
		var dp2: Vector2 = to_full_sb.call(195.0, -375.0)
		full_map_canvas.draw_rect(Rect2(dp1, dp2 - dp1), Color(0.28, 0.34, 0.42, 0.95))
		if font != null:
			full_map_canvas.draw_string(font, Vector2(dp1.x, dp1.y - 6), "DRIFT PLAZA", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.85, 0.35))
		for xr in SANDBOX_X_ROADS:
			full_map_canvas.draw_line(to_full_sb.call(xr, 110.0), to_full_sb.call(xr, -750.0), Color(0.80, 0.84, 0.90), 8.0)
		for zr in SANDBOX_Z_ROADS:
			full_map_canvas.draw_line(to_full_sb.call(-290.0, zr), to_full_sb.call(290.0, zr), Color(0.80, 0.84, 0.90), 8.0)

		for n in get_tree().get_nodes_in_group("npcs"):
			if n is Node3D:
				var np: Vector2 = to_full_sb.call((n as Node3D).global_position.x, (n as Node3D).global_position.z)
				var qtype: String = str(n.get("quest_type"))
				var ncol: Color = Color(1.0, 0.84, 0.20) if qtype == "main" else Color(1.0, 0.34, 0.28)
				full_map_canvas.draw_circle(np, 6.5, ncol)
				if font != null:
					full_map_canvas.draw_string(font, np + Vector2(9, 4), str(n.get("npc_name")), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

		for tpos in _get_active_quest_targets():
			var tp: Vector2 = to_full_sb.call(tpos.x, tpos.z)
			full_map_canvas.draw_circle(tp, 8.5, Color(0.25, 0.96, 0.48))
			if font != null:
				full_map_canvas.draw_string(font, tp + Vector2(10, 4), "TUJUAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.45, 1.0, 0.62))

		if actor != null:
			_draw_player_arrow(full_map_canvas, to_full_sb.call(actor.global_position.x, actor.global_position.z), -actor.rotation.y, 11.0)
	else:
		var mid_y: float = sz.y * 0.52
		var pad_x: float = 44.0
		var usable_w: float = sz.x - pad_x * 2.0
		var z_to_x = func(wz: float) -> float:
			return pad_x + clampf((SURABAYA_START_Z - wz) / (SURABAYA_START_Z - MADURA_END_Z), 0.0, 1.0) * usable_w

		var s_x0: float = z_to_x.call(SURABAYA_START_Z)
		var b_x0: float = z_to_x.call(BRIDGE_START_Z)
		var b_x1: float = z_to_x.call(BRIDGE_END_Z)
		var m_x1: float = z_to_x.call(MADURA_END_Z)

		full_map_canvas.draw_rect(Rect2(s_x0, mid_y - 95.0, b_x0 - s_x0, 190.0), Color(0.16, 0.38, 0.22, 0.95))
		full_map_canvas.draw_rect(Rect2(b_x1, mid_y - 95.0, m_x1 - b_x1, 190.0), Color(0.16, 0.38, 0.22, 0.95))
		full_map_canvas.draw_line(Vector2(s_x0, mid_y), Vector2(m_x1, mid_y), Color(0.88, 0.92, 0.98), 10.0)
		full_map_canvas.draw_line(Vector2(b_x0, mid_y), Vector2(b_x1, mid_y), Color(0.95, 0.30, 0.25), 4.0)
		for pz in PYLON_Z_LIST:
			var px: float = z_to_x.call(pz)
			full_map_canvas.draw_line(Vector2(px, mid_y - 26.0), Vector2(px, mid_y + 26.0), Color(1.0, 0.85, 0.35), 4.0)
		var fx: float = z_to_x.call(FINISH_Z)
		full_map_canvas.draw_circle(Vector2(fx, mid_y), 9.0, Color(1.0, 0.20, 0.20))

		if font != null:
			full_map_canvas.draw_string(font, Vector2((s_x0 + b_x0) * 0.5 - 46, mid_y - 106), "SURABAYA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.70, 1.0, 0.78))
			full_map_canvas.draw_string(font, Vector2((b_x0 + b_x1) * 0.5 - 78, mid_y - 42), "JEMBATAN SURAMADU", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1.0, 0.88, 0.42))
			full_map_canvas.draw_string(font, Vector2((b_x1 + m_x1) * 0.5 - 56, mid_y - 106), "PULAU MADURA", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.70, 1.0, 0.78))
			full_map_canvas.draw_string(font, Vector2(fx - 26, mid_y + 34), "FINISH", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.42, 0.42))
		if actor != null:
			_draw_player_arrow(full_map_canvas, Vector2(z_to_x.call(actor.global_position.z), mid_y + clampf(actor.global_position.x * 0.08, -70.0, 70.0)), PI * 0.5 - actor.rotation.y, 11.0)

func _draw_speedometer() -> void:
	var sz: Vector2 = speedo_canvas.size
	var center: Vector2 = sz * 0.5
	var radius: float = minf(sz.x, sz.y) * 0.5 - 4.0

	var speed_kmh: float = 0.0
	var nitro_pct: float = 1.0
	if car != null and is_instance_valid(car):
		if car.has_method("get_speed_kmh"):
			speed_kmh = float(car.call("get_speed_kmh"))
		var n_val = car.get("nitro")
		if n_val != null:
			nitro_pct = clampf(float(n_val) / 100.0, 0.0, 1.0)

	var gear: int = clampi(int(speed_kmh / 45.0) + 1, 1, 6)
	speedo_canvas.draw_circle(center, radius, Color(0.05, 0.08, 0.13, 0.90))
	speedo_canvas.draw_arc(center, radius, 0.0, TAU, 56, Color(0.45, 0.52, 0.62, 0.9), 3.0)

	var start_ang: float = deg_to_rad(135.0)
	var end_ang: float = deg_to_rad(405.0)
	speedo_canvas.draw_arc(center, radius - 9.0, lerpf(start_ang, end_ang, 0.72), end_ang, 20, Color(0.95, 0.22, 0.22, 0.9), 6.0)
	for i in range(13):
		var t: float = float(i) / 12.0
		var ang: float = lerpf(start_ang, end_ang, t)
		speedo_canvas.draw_line(center + Vector2.from_angle(ang) * (radius - 16.0), center + Vector2.from_angle(ang) * (radius - 6.0), Color(1.0, 0.30, 0.30) if t >= 0.75 else Color(0.88, 0.92, 0.98), 2.5 if i % 2 == 0 else 1.5)

	var needle_ang: float = lerpf(start_ang, end_ang, clampf(speed_kmh / 300.0, 0.0, 1.0))
	speedo_canvas.draw_line(center, center + Vector2.from_angle(needle_ang) * (radius - 20.0), Color(1.0, 0.28, 0.16), 3.5)
	speedo_canvas.draw_circle(center, 6.0, Color(1.0, 0.78, 0.20))

	var bar_w: float = 68.0
	var bar_pos: Vector2 = Vector2(center.x - bar_w * 0.5, center.y + 42.0)
	speedo_canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w, 7.0)), Color(0.15, 0.22, 0.32, 0.9))
	speedo_canvas.draw_rect(Rect2(bar_pos, Vector2(bar_w * nitro_pct, 7.0)), Color(0.22, 0.78, 1.0))

	var font: Font = ThemeDB.fallback_font
	if font != null:
		speedo_canvas.draw_string(font, Vector2(center.x - 16, center.y - 26), "G%d" % gear, HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Color(1.0, 0.80, 0.25))
		speedo_canvas.draw_string(font, Vector2(center.x - 36, center.y + 28), "%d" % int(round(speed_kmh)), HORIZONTAL_ALIGNMENT_CENTER, 72, 28, Color.WHITE)
		speedo_canvas.draw_string(font, Vector2(center.x - 24, center.y + 39), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color(0.75, 0.84, 0.95))
