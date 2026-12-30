extends Control
## Madura Street Racing - Main Menu (Desain Modern Malam + Suramadu)

const MENU_BG_PATHS: Array[String] = [
	"res://assets/ui/main_menu_bg.png",
	"res://assets/ui/main_menu_bg.jpg",
	"res://assets/main_menu_bg.png"
]
const LOADING_SCENE_PATH: String = "res://scenes/loading_screen.tscn"

var selected_mode: String = "sandbox"
var mode_btn_suramadu: Button
var mode_btn_sandbox: Button
var settings_panel: PanelContainer

func _ready() -> void:
	_build_background()
	_build_header_and_title()
	_build_menu_buttons()
	_build_footer()
	_build_settings_popup()

func _make_slanted_style(bg_col: Color, border_col: Color, skew_val: float = 0.22) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.skew = Vector2(-skew_val, 0.0)
	sb.content_margin_left = 26
	sb.content_margin_right = 20
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _build_background() -> void:
	var bg_rect: ColorRect = ColorRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.color = Color(0.03, 0.05, 0.09, 1.0)
	add_child(bg_rect)

	# Muat gambar background menu jika pengguna menaruh res://assets/ui/main_menu_bg.png
	for p in MENU_BG_PATHS:
		if ResourceLoader.exists(p):
			var tex_rect: TextureRect = TextureRect.new()
			tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
			tex_rect.texture = load(p) as Texture2D
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			add_child(tex_rect)
			break

	# Vignette gelap di sisi kiri agar tombol & logo terbaca jelas
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.02, 0.03, 0.06, 0.85))
	grad.set_color(1, Color(0.02, 0.03, 0.06, 0.12))
	var gtex: GradientTexture2D = GradientTexture2D.new()
	gtex.gradient = grad
	gtex.fill_from = Vector2(0.0, 0.5)
	gtex.fill_to = Vector2(0.65, 0.5)
	var overlay: TextureRect = TextureRect.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.texture = gtex
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

func _build_header_and_title() -> void:
	# Tagline kanan atas: "Madura Never Stops"
	var motto: Label = Label.new()
	motto.text = "Madura\nNever Stops"
	motto.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	motto.offset_left = -210.0
	motto.offset_right = -36.0
	motto.offset_top = 26.0
	motto.offset_bottom = 86.0
	motto.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	motto.add_theme_font_size_override("font_size", 20)
	motto.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98))
	add_child(motto)

	var motto_line: ColorRect = ColorRect.new()
	motto_line.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	motto_line.offset_left = -165.0
	motto_line.offset_right = -36.0
	motto_line.offset_top = 86.0
	motto_line.offset_bottom = 89.0
	motto_line.color = Color(0.92, 0.14, 0.16, 1.0)
	add_child(motto_line)

	# Blok Judul Utama Kiri Atas
	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.position = Vector2(58, 52)
	title_box.add_theme_constant_override("separation", -8)
	add_child(title_box)

	var t1: Label = Label.new()
	t1.text = "MADURA"
	t1.add_theme_font_size_override("font_size", 68)
	t1.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	t1.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	t1.add_theme_constant_override("shadow_offset_x", 4)
	t1.add_theme_constant_override("shadow_offset_y", 4)
	title_box.add_child(t1)

	var row2: HBoxContainer = HBoxContainer.new()
	row2.add_theme_constant_override("separation", 12)
	title_box.add_child(row2)

	var t2: Label = Label.new()
	t2.text = "STREET"
	t2.add_theme_font_size_override("font_size", 46)
	t2.add_theme_color_override("font_color", Color(0.90, 0.92, 0.95))
	row2.add_child(t2)

	var t3: Label = Label.new()
	t3.text = "RACING"
	t3.add_theme_font_size_override("font_size", 46)
	t3.add_theme_color_override("font_color", Color(0.95, 0.14, 0.16))
	row2.add_child(t3)

	var sub: Label = Label.new()
	sub.text = "—  DRIVE YOUR OWN STORY  —"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90))
	title_box.add_child(sub)

func _create_menu_button(label_text: String, is_primary: bool) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(270, 56)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_font_size_override("font_size", 22)
	btn.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))

	if is_primary:
		btn.add_theme_stylebox_override("normal", _make_slanted_style(Color(0.76, 0.06, 0.09, 0.95), Color(1.0, 0.28, 0.28, 1.0)))
		btn.add_theme_stylebox_override("hover", _make_slanted_style(Color(0.90, 0.10, 0.12, 1.0), Color(1.0, 0.45, 0.45, 1.0)))
		btn.add_theme_stylebox_override("pressed", _make_slanted_style(Color(0.55, 0.04, 0.06, 1.0), Color(1.0, 0.20, 0.20, 1.0)))
	else:
		btn.add_theme_stylebox_override("normal", _make_slanted_style(Color(0.06, 0.07, 0.10, 0.82), Color(0.28, 0.30, 0.36, 0.65)))
		btn.add_theme_stylebox_override("hover", _make_slanted_style(Color(0.14, 0.16, 0.22, 0.92), Color(0.90, 0.22, 0.24, 0.90)))
		btn.add_theme_stylebox_override("pressed", _make_slanted_style(Color(0.10, 0.11, 0.14, 0.95), Color(0.90, 0.16, 0.18, 1.0)))
	return btn

func _build_menu_buttons() -> void:
	var btn_box: VBoxContainer = VBoxContainer.new()
	btn_box.position = Vector2(68, 252)
	btn_box.add_theme_constant_override("separation", 12)
	add_child(btn_box)

	# Tombol PLAY (merah menyala sesuai mockup)
	var btn_play: Button = _create_menu_button("▶   PLAY", true)
	btn_play.pressed.connect(_on_play_pressed)
	btn_box.add_child(btn_play)

	# Tombol GARAGE
	var btn_garage: Button = _create_menu_button("⌂   GARAGE", false)
	btn_garage.pressed.connect(_on_garage_pressed)
	btn_box.add_child(btn_garage)

	# Tombol SETTINGS
	var btn_settings: Button = _create_menu_button("⚙   SETTINGS", false)
	btn_settings.pressed.connect(_on_settings_pressed)
	btn_box.add_child(btn_settings)

	# Tombol EXIT
	var btn_exit: Button = _create_menu_button("↪   EXIT", false)
	btn_exit.pressed.connect(_on_exit_pressed)
	btn_box.add_child(btn_exit)

	# Pemilih Mode (kecil rapi di bawah tombol)
	var mode_row: HBoxContainer = HBoxContainer.new()
	mode_row.add_theme_constant_override("separation", 10)
	btn_box.add_child(mode_row)

	mode_btn_sandbox = Button.new()
	mode_btn_sandbox.text = "SANDBOX"
	mode_btn_sandbox.custom_minimum_size = Vector2(128, 34)
	mode_btn_sandbox.pressed.connect(func(): _select_mode("sandbox"))
	mode_row.add_child(mode_btn_sandbox)

	mode_btn_suramadu = Button.new()
	mode_btn_suramadu.text = "SURAMADU"
	mode_btn_suramadu.custom_minimum_size = Vector2(128, 34)
	mode_btn_suramadu.pressed.connect(func(): _select_mode("suramadu"))
	mode_row.add_child(mode_btn_suramadu)

	_select_mode("sandbox")

func _select_mode(mode: String) -> void:
	selected_mode = mode
	if has_node("/root/GameState"):
		get_node("/root/GameState").set("selected_mode", mode)
	var active_col: Color = Color(0.95, 0.22, 0.22)
	var inactive_col: Color = Color(0.75, 0.78, 0.84)
	mode_btn_sandbox.add_theme_color_override("font_color", active_col if mode == "sandbox" else inactive_col)
	mode_btn_suramadu.add_theme_color_override("font_color", active_col if mode == "suramadu" else inactive_col)

func _build_footer() -> void:
	var footer: Label = Label.new()
	footer.text = "SURAMADU BRIDGE\nMADURA - INDONESIA"
	footer.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	footer.offset_left = 48.0
	footer.offset_top = -62.0
	footer.offset_right = 320.0
	footer.offset_bottom = -16.0
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.75, 0.78, 0.84, 0.9))
	add_child(footer)

func _build_settings_popup() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.offset_left = -200.0
	settings_panel.offset_right = 200.0
	settings_panel.offset_top = -120.0
	settings_panel.offset_bottom = 120.0
	add_child(settings_panel)

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	settings_panel.add_child(vb)

	var lbl: Label = Label.new()
	lbl.text = "PENGATURAN"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 20)
	vb.add_child(lbl)

	var q_lbl: Label = Label.new()
	q_lbl.text = "Grafis: Mobile High (Wet Asphalt + Glow)"
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(q_lbl)

	var close_btn: Button = Button.new()
	close_btn.text = "TUTUP"
	close_btn.pressed.connect(func(): settings_panel.visible = false)
	vb.add_child(close_btn)

func _on_play_pressed() -> void:
	var loading_script: GDScript = load("res://scripts/loading_screen.gd") as GDScript
	if loading_script != null:
		loading_script.target_scene_path = "res://scenes/main.tscn"
		loading_script.target_label = "MEMUAT " + selected_mode.to_upper() + "..."
	if ResourceLoader.exists(LOADING_SCENE_PATH):
		get_tree().change_scene_to_file(LOADING_SCENE_PATH)
	else:
		get_tree().change_scene_to_file("res://scenes/main.tscn")

func _on_garage_pressed() -> void:
	settings_panel.visible = true

func _on_settings_pressed() -> void:
	settings_panel.visible = not settings_panel.visible

func _on_exit_pressed() -> void:
	get_tree().quit()
