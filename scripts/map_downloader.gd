extends Node
## Madura Street Racing - Modular Map Downloader (.pck)
## Download map terpisah seperti BUSSID ke user://maps/

signal download_progress(map_id: String, percent: float)
signal download_finished(map_id: String, success: bool, error_msg: String)

const MAPS_DIR: String = "user://maps/"

var http: HTTPRequest = null
var active_map_id: String = ""
var is_downloading: bool = false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MAPS_DIR))
	http = HTTPRequest.new()
	http.use_threads = true
	http.request_completed.connect(_on_request_completed)
	add_child(http)


func get_map_path(map_id: String) -> String:
	return MAPS_DIR + map_id + ".pck"


func is_map_downloaded(map_id: String) -> bool:
	return FileAccess.file_exists(get_map_path(map_id))


func download_map(map_id: String, pck_url: String) -> void:
	if is_downloading:
		return
	active_map_id = map_id
	is_downloading = true
	http.download_file = get_map_path(map_id)

	var err := http.request(pck_url)
	if err != OK:
		is_downloading = false
		download_finished.emit(map_id, false, "Gagal memulai download (kode %d)" % err)


func _process(_delta: float) -> void:
	if not is_downloading or http == null:
		return
	var total: int = http.get_body_size()
	var downloaded: int = http.get_downloaded_bytes()
	if total > 0:
		var pct: float = (float(downloaded) / float(total)) * 100.0
		download_progress.emit(active_map_id, clampf(pct, 0.0, 100.0))


func _on_request_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	is_downloading = false
	var id: String = active_map_id
	active_map_id = ""

	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 300:
		download_finished.emit(id, true, "")
	else:
		# Hapus file rusak jika download gagal
		var path := get_map_path(id)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		download_finished.emit(id, false, "Download gagal (HTTP %d)" % response_code)


func load_and_open_map(map_id: String, scene_path: String) -> bool:
	var path: String = get_map_path(map_id)
	if not FileAccess.file_exists(path):
		return false

	# Muat isi .pck ke virtual filesystem res://
	var ok: bool = ProjectSettings.load_resource_pack(path, true)
	if not ok:
		return false

	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)
		return true
	return false


func delete_map(map_id: String) -> void:
	var path := get_map_path(map_id)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
