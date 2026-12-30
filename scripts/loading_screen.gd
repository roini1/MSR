extends Control
## Madura Street Racing - Threaded Loading Screen (Startup & Map Transition)

static var target_scene_path: String = "res://scenes/main.tscn"
static var target_label: String = "MEMUAT MADURA STREET RACING..."

var progress_bar: ProgressBar
var status_label: Label
var tip_label: Label
var percent_label: Label
var progress_array: Array = []
var loading_done: bool = false
var fake_progress: float = 0.0
var wait_timer: float = 0.0

const TIPS: Array[String] = [
	"TIP: Gunakan NOS di jalur lurus Jembatan Suramadu untuk top speed maksimal.",
	"TIP: Tekan tombol KELUAR untuk berjalan kaki dan bicara dengan NPC.",
	"TIP: Geser layar bagian kanan untuk memutar kamera bebas.",
	"TIP: Kurangi kecepatan sebelum berbelok tajam agar mobil tidak slip."
]

func _ready() -> void:
	_build_ui()
	if ResourceLoader.exists(target_scene_path):
		ResourceLoader.load_threaded_request(target_scene_path)
	else:
		status_label.text = "Scene tidak ditemukan: " + target_scene_path

func _build_ui() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.04, 0.08, 1.0)
	add_child(bg)

	# Accent garis merah atas
	var top_line: ColorRect = ColorRect.new()
	top_line.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_line.offset_bottom = 4.0
	top_line.color = Color(0.92, 0.14, 0.16, 1.0)
	add_child(top_line)

	var center_box: VBoxContainer = VBoxContainer.new()
	center_box.set_anchors_preset(Control.PRESET_CENTER)
	center_box.offset_left = -280.0
	center_box.offset_right = 280.0
	center_box.offset_top = -90.0
	center_box.offset_bottom = 90.0
	center_box.add_theme_constant_override("separation", 14)
	add_child(center_box)

	var title: Label = Label.new()
	title.text = "MADURA STREET RACING"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99))
	center_box.add_child(title)

	status_label = Label.new()
	status_label.text = target_label
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", Color(0.92, 0.25, 0.25))
	center_box.add_child(status_label)

	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0.0
	progress_bar.max_value = 100.0
	progress_bar.value = 0.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(520, 14)
	var bg_style: StyleBoxFlat = StyleBoxFlat.new()
	bg_style.bg_color = Color(0.12, 0.14, 0.20, 0.95)
	bg_style.set_corner_radius_all(7)
	var fill_style: StyleBoxFlat = StyleBoxFlat.new()
	fill_style.bg_color = Color(0.92, 0.14, 0.16, 1.0)
	fill_style.set_corner_radius_all(7)
	progress_bar.add_theme_stylebox_override("background", bg_style)
	progress_bar.add_theme_stylebox_override("fill", fill_style)
	center_box.add_child(progress_bar)

	percent_label = Label.new()
	percent_label.text = "0%"
	percent_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	percent_label.add_theme_font_size_override("font_size", 14)
	percent_label.add_theme_color_override("font_color", Color(0.78, 0.82, 0.90))
	center_box.add_child(percent_label)

	tip_label = Label.new()
	tip_label.text = TIPS[randi() % TIPS.size()]
	tip_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tip_label.offset_top = -52.0
	tip_label.offset_bottom = -20.0
	tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip_label.add_theme_font_size_override("font_size", 13)
	tip_label.add_theme_color_override("font_color", Color(0.62, 0.68, 0.78))
	add_child(tip_label)

func _process(delta: float) -> void:
	if loading_done:
		wait_timer += delta
		if wait_timer >= 0.25:
			var packed: PackedScene = ResourceLoader.load_threaded_get(target_scene_path) as PackedScene
			if packed != null:
				get_tree().change_scene_to_packed(packed)
		return

	var status: int = ResourceLoader.load_threaded_get_status(target_scene_path, progress_array)
	var real_p: float = 0.0
	if progress_array.size() > 0:
		real_p = float(progress_array[0]) * 100.0

	fake_progress = minf(fake_progress + 90.0 * delta, maxf(real_p, 92.0 if status != ResourceLoader.THREAD_LOAD_LOADED else 100.0))
	progress_bar.value = fake_progress
	percent_label.text = "%d%%" % int(round(fake_progress))

	if status == ResourceLoader.THREAD_LOAD_LOADED and fake_progress >= 99.0:
		loading_done = true
		progress_bar.value = 100.0
		percent_label.text = "100%"
		status_label.text = "SIAP MELUNCUR!"
	elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		status_label.text = "Gagal memuat scene. Periksa file project."
