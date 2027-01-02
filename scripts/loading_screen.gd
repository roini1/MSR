extends Control
## MSR branded threaded loading screen. Used at startup and before entering the world.

static var target_scene_path: String = "res://scenes/main_menu.tscn"
static var target_label: String = "MENYIAPKAN MADURA STREET RACING..."

const LOGO_PATH := "res://assets/ui/icon.png"
const TIPS: Array[String] = [
	"TIP: NOS paling efektif digunakan di jalur lurus.",
	"TIP: Keluar dari mobil untuk menjelajahi area dan berbicara dengan NPC.",
	"TIP: Geser area kosong di layar untuk memutar kamera.",
	"TIP: Kurangi kecepatan sebelum tikungan agar mobil lebih stabil."
]

var progress_bar: ProgressBar
var status_label: Label
var tip_label: Label
var percent_label: Label
var progress_array: Array = []
var loading_done := false
var load_failed := false
var fake_progress := 0.0
var wait_timer := 0.0
var waiting_for_input := false

func _ready() -> void:
	print("[MSR Load] loading screen ready target=", target_scene_path)
	_build_ui()
	if not ResourceLoader.exists(target_scene_path):
		_set_error("Scene tidak ditemukan: " + target_scene_path)
		return
	var request_error := ResourceLoader.load_threaded_request(target_scene_path, "PackedScene", true)
	if request_error != OK:
		_set_error("Tidak dapat memulai pemuatan scene (%s)." % error_string(request_error))

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.018, 0.025, 0.045, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var top_line := ColorRect.new()
	top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_bottom = 5.0
	top_line.color = Color(0.92, 0.08, 0.12, 1.0)
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_line)

	var content := VBoxContainer.new()
	content.anchor_left = 0.06
	content.anchor_right = 0.94
	content.anchor_top = 0.16
	content.anchor_bottom = 0.84
	content.offset_left = 0.0
	content.offset_right = 0.0
	content.offset_top = 0.0
	content.offset_bottom = 0.0
	content.add_theme_constant_override("separation", 12)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(content)

	if ResourceLoader.exists(LOGO_PATH):
		var logo := TextureRect.new()
		logo.texture = load(LOGO_PATH) as Texture2D
		logo.custom_minimum_size = Vector2(112.0, 112.0)
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(logo)

	var title := Label.new()
	title.text = "MADURA STREET RACING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "DRIVE • EXPLORE • FEEL THE REAL MADURA"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color(0.62, 0.69, 0.80))
	content.add_child(subtitle)

	status_label = Label.new()
	status_label.text = target_label
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.96, 0.22, 0.25))
	content.add_child(status_label)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0.0, 16.0)
	progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.12, 0.14, 0.20, 0.98)
	back.set_corner_radius_all(8)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.92, 0.08, 0.12, 1.0)
	fill.set_corner_radius_all(8)
	progress_bar.add_theme_stylebox_override("background", back)
	progress_bar.add_theme_stylebox_override("fill", fill)
	content.add_child(progress_bar)

	percent_label = Label.new()
	percent_label.text = "0%"
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	percent_label.add_theme_font_size_override("font_size", 14)
	percent_label.add_theme_color_override("font_color", Color(0.82, 0.85, 0.91))
	content.add_child(percent_label)

	tip_label = Label.new()
	tip_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tip_label.offset_left = 20.0
	tip_label.offset_right = -20.0
	tip_label.offset_top = -48.0
	tip_label.offset_bottom = -18.0
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label.add_theme_font_size_override("font_size", 12)
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.add_theme_color_override("font_color", Color(0.62, 0.68, 0.78))
	tip_label.text = TIPS[randi() % TIPS.size()]
	tip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tip_label)

func _process(delta: float) -> void:
	if load_failed:
		return

	if waiting_for_input:
		# PRESS ANY KEY must not trap players who never press anything.
		wait_timer += delta
		if wait_timer >= 3.0:
			waiting_for_input = false
			var packed := ResourceLoader.load_threaded_get(target_scene_path) as PackedScene
			if packed != null:
				var change_err := get_tree().change_scene_to_packed(packed)
				if change_err != OK:
					_set_error("Gagal berpindah scene: %s" % error_string(change_err))
		return

	if loading_done:
		return

	var status := ResourceLoader.load_threaded_get_status(target_scene_path, progress_array)
	var real_progress := 0.0
	if not progress_array.is_empty():
		real_progress = clampf(float(progress_array[0]) * 100.0, 0.0, 100.0)

	if status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		_set_error("Gagal memuat scene. Periksa file dan dependensinya.")
		return

	var ceiling := 100.0 if status == ResourceLoader.THREAD_LOAD_LOADED else maxf(real_progress, 92.0)
	fake_progress = minf(fake_progress + 65.0 * delta, ceiling)
	progress_bar.value = fake_progress
	percent_label.text = "%d%%" % int(round(fake_progress))

	if status == ResourceLoader.THREAD_LOAD_LOADED and fake_progress >= 99.0:
		loading_done = true
		progress_bar.value = 100.0
		percent_label.text = "100%"
		status_label.text = "SIAP MELUNCUR!"
		tip_label.text = "PRESS ANY KEY  •  " + TIPS[randi() % TIPS.size()]
		waiting_for_input = true

func _input(event: InputEvent) -> void:
	if not waiting_for_input:
		return
	var accepted := false
	if event is InputEventKey:
		accepted = (event as InputEventKey).pressed and not (event as InputEventKey).echo
	elif event is InputEventMouseButton:
		accepted = (event as InputEventMouseButton).pressed
	elif event is InputEventScreenTouch:
		accepted = (event as InputEventScreenTouch).pressed
	elif event is InputEventJoypadButton:
		accepted = (event as InputEventJoypadButton).pressed
	if accepted:
		waiting_for_input = false
		get_viewport().set_input_as_handled()
		var packed := ResourceLoader.load_threaded_get(target_scene_path) as PackedScene
		if packed != null:
			var change_err := get_tree().change_scene_to_packed(packed)
			if change_err != OK:
				_set_error("Gagal berpindah scene: %s" % error_string(change_err))
		else:
			_set_error("Scene selesai dimuat tetapi resource tidak valid.")

func _set_error(message: String) -> void:
	load_failed = true
	waiting_for_input = false
	# Never leave the player on a dead-end error screen.
	if get_node_or_null("RetryButton") == null:
		var retry := Button.new()
		retry.name = "RetryButton"
		retry.text = "COBA LAGI"
		retry.custom_minimum_size = Vector2(220, 56)
		retry.set_anchors_preset(Control.PRESET_CENTER)
		retry.position = Vector2(-110, 90)
		retry.pressed.connect(func() -> void: get_tree().reload_current_scene())
		add_child(retry)
	if is_instance_valid(status_label):
		status_label.text = message
		status_label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.32))
	if is_instance_valid(percent_label):
		percent_label.text = "GAGAL"
