extends CanvasLayer
## Madura Street Racing - UI Download Map Mandiri (tanpa ubah main.gd)
## Menggunakan scripts/map_downloader.gd untuk unduh file .pck ke user://maps/

const DOWNLOADER_PATH: String = "res://scripts/map_downloader.gd"

# Daftar map yang bisa di-download terpisah (ganti URL sesuai GitHub Releases kamu)
const MAPS: Array[Dictionary] = [
	{
		"id": "bangkalan",
		"name": "Bangkalan",
		"desc": "Akses Suramadu - Kota Bangkalan",
		"size": "~120 MB",
		"scene": "res://maps/bangkalan.tscn",
		"url": "https://github.com/roini1/MSR/releases/download/maps-v1/bangkalan.pck"
	},
	{
		"id": "sampang",
		"name": "Sampang",
		"desc": "Jalur Pantai Selatan & Kota Sampang",
		"size": "~150 MB",
		"scene": "res://maps/sampang.tscn",
		"url": "https://github.com/roini1/MSR/releases/download/maps-v1/sampang.pck"
	},
	{
		"id": "pamekasan",
		"name": "Pamekasan",
		"desc": "Jalur Lintas Tengah Pamekasan",
		"size": "~140 MB",
		"scene": "res://maps/pamekasan.tscn",
		"url": "https://github.com/roini1/MSR/releases/download/maps-v1/pamekasan.pck"
	},
	{
		"id": "sumenep",
		"name": "Sumenep",
		"desc": "Ujung Timur Pulau Madura",
		"size": "~180 MB",
		"scene": "res://maps/sumenep.tscn",
		"url": "https://github.com/roini1/MSR/releases/download/maps-v1/sumenep.pck"
	},
]

var downloader: Node = null
var panel: PanelContainer = null
var status_labels: Dictionary = {}
var progress_bars: Dictionary = {}
var action_buttons: Dictionary = {}
var delete_buttons: Dictionary = {}


func _ready() -> void:
	layer = 40
	_setup_downloader()
	_build_toggle_button()
	_build_panel()
	_refresh_all_cards()


func _setup_downloader() -> void:
	if ResourceLoader.exists(DOWNLOADER_PATH):
		var s: GDScript = load(DOWNLOADER_PATH) as GDScript
		if s != null:
			downloader = s.new()
			downloader.name = "MapDownloader"
			add_child(downloader)
			if downloader.has_signal("download_progress"):
				downloader.connect("download_progress", _on_progress)
			if downloader.has_signal("download_finished"):
				downloader.connect("download_finished", _on_finished)


func _make_glass_style(accent: Color = Color(0.35, 0.85, 1.0, 0.65), radius: int = 16, bg_alpha: float = 0.72) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.14, bg_alpha)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	sb.shadow_size = 12
	sb.anti_aliasing = true
	return sb


func _build_toggle_button() -> void:
	var btn := Button.new()
	btn.text = "UNDUH MAP"
	btn.anchor_left = 1.0
	btn.anchor_right = 1.0
	btn.offset_left = -168
	btn.offset_top = 86
	btn.offset_right = -24
	btn.offset_bottom = 132
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.28, 0.94, 0.58, 0.75), 14, 0.62))
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.pressed.connect(func():
		panel.visible = not panel.visible
		if panel.visible:
			_refresh_all_cards()
	)
	add_child(btn)


func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -310
	panel.offset_top = -210
	panel.offset_right = 310
	panel.offset_bottom = 210
	panel.visible = false
	panel.add_theme_stylebox_override("panel", _make_glass_style(Color(1.0, 1.0, 1.0, 0.35), 20, 0.84))
	add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	margin.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title := Label.new()
	title.text = "PILIH & UNDUH MAP MADURA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color.WHITE)
	header.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "TUTUP"
	close_btn.custom_minimum_size = Vector2(86, 36)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(1.0, 0.38, 0.38, 0.75), 10, 0.65))
	close_btn.pressed.connect(func(): panel.visible = false)
	header.add_child(close_btn)

	# List Map Scroll
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(scroll)

	var list_vbox := VBoxContainer.new()
	list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(list_vbox)

	for m in MAPS:
		var id: String = m["id"]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _make_glass_style(Color(1.0, 1.0, 1.0, 0.22), 12, 0.55))
		list_vbox.add_child(card)

		var cm := MarginContainer.new()
		cm.add_theme_constant_override("margin_left", 12)
		cm.add_theme_constant_override("margin_right", 12)
		cm.add_theme_constant_override("margin_top", 10)
		cm.add_theme_constant_override("margin_bottom", 10)
		card.add_child(cm)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		cm.add_child(hbox)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(info_v)

		var name_lbl := Label.new()
		name_lbl.text = "%s (%s)" % [m["name"], m["size"]]
		name_lbl.add_theme_font_size_override("font_size", 16)
		name_lbl.add_theme_color_override("font_color", Color.WHITE)
		info_v.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = m["desc"]
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.75, 0.84, 0.94, 0.88))
		info_v.add_child(desc_lbl)

		var st_lbl := Label.new()
		st_lbl.text = "Belum diunduh"
		st_lbl.add_theme_font_size_override("font_size", 12)
		info_v.add_child(st_lbl)
		status_labels[id] = st_lbl

		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(0, 8)
		pb.show_percentage = false
		pb.visible = false
		info_v.add_child(pb)
		progress_bars[id] = pb

		var act_btn := Button.new()
		act_btn.custom_minimum_size = Vector2(118, 42)
		act_btn.focus_mode = Control.FOCUS_NONE
		act_btn.pressed.connect(func(): _on_action_pressed(m))
		hbox.add_child(act_btn)
		action_buttons[id] = act_btn

		var del_btn := Button.new()
		del_btn.text = "HAPUS"
		del_btn.custom_minimum_size = Vector2(78, 42)
		del_btn.focus_mode = Control.FOCUS_NONE
		del_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(1.0, 0.34, 0.34, 0.7), 10, 0.55))
		del_btn.pressed.connect(func():
			if downloader != null:
				downloader.call("delete_map", id)
			_refresh_all_cards()
		)
		hbox.add_child(del_btn)
		delete_buttons[id] = del_btn


func _refresh_all_cards() -> void:
	for m in MAPS:
		var id: String = m["id"]
		var downloaded: bool = downloader != null and bool(downloader.call("is_map_downloaded", id))
		var st_lbl: Label = status_labels[id]
		var act_btn: Button = action_buttons[id]
		var del_btn: Button = delete_buttons[id]
		var pb: ProgressBar = progress_bars[id]

		pb.visible = false
		if downloaded:
			st_lbl.text = "Terpasang di perangkat"
			st_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.58))
			act_btn.text = "MAIN"
			act_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.28, 0.94, 0.58, 0.8), 10, 0.65))
			del_btn.visible = true
		else:
			st_lbl.text = "Belum diunduh"
			st_lbl.add_theme_color_override("font_color", Color(0.85, 0.88, 0.92, 0.8))
			act_btn.text = "DOWNLOAD"
			act_btn.add_theme_stylebox_override("normal", _make_glass_style(Color(0.25, 0.78, 1.0, 0.8), 10, 0.65))
			del_btn.visible = false


func _on_action_pressed(map_data: Dictionary) -> void:
	if downloader == null:
		return
	var id: String = map_data["id"]
	if bool(downloader.call("is_map_downloaded", id)):
		var ok: bool = bool(downloader.call("load_and_open_map", id, map_data["scene"]))
		if not ok:
			status_labels[id].text = "Scene map tidak ditemukan di dalam .pck"
	else:
		status_labels[id].text = "Mengunduh..."
		progress_bars[id].visible = true
		progress_bars[id].value = 0.0
		action_buttons[id].disabled = true
		downloader.call("download_map", id, map_data["url"])


func _on_progress(map_id: String, percent: float) -> void:
	if progress_bars.has(map_id):
		progress_bars[map_id].visible = true
		progress_bars[map_id].value = percent
	if status_labels.has(map_id):
		status_labels[map_id].text = "Mengunduh... %d%%" % int(percent)


func _on_finished(map_id: String, success: bool, error_msg: String) -> void:
	if action_buttons.has(map_id):
		action_buttons[map_id].disabled = false
	if success:
		_refresh_all_cards()
	else:
		if progress_bars.has(map_id):
			progress_bars[map_id].visible = false
		if status_labels.has(map_id):
			status_labels[map_id].text = error_msg
			status_labels[map_id].add_theme_color_override("font_color", Color(1.0, 0.42, 0.42))
