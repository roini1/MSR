extends Node3D

@export var npc_name: String = "Bang Dody"
@export var quest_id: String = "sq_antar_sate"
@export var quest_type: String = "side" # "main" atau "side"
@export var quest_title: String = "Antar pesanan ke Drift Plaza"
@export var quest_desc: String = "Antar paket suku cadang mobil ke Drift Plaza sebelum waktu habis!"
@export var reward_rp: int = 50000
@export var dialogue_text: String = "Bro, tolong antarin paket sparepart ini ke Drift Plaza. Gue kasih Rp50.000!"
@export var shirt_color: Color = Color(0.16, 0.56, 0.85)
@export var target_pos: Vector3 = Vector3(140.0, 0.0, -320.0)

var marker_lbl: Label3D
var quest_accepted: bool = false
var quest_done: bool = false

func _ready() -> void:
	add_to_group("npcs")
	_build_npc_mesh()
	_build_floating_marker()

func _build_npc_mesh() -> void:
	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.74, 0.54, 0.40)
	var shirt_mat: StandardMaterial3D = StandardMaterial3D.new()
	shirt_mat.albedo_color = shirt_color
	var pants_mat: StandardMaterial3D = StandardMaterial3D.new()
	pants_mat.albedo_color = Color(0.16, 0.16, 0.18)

	_part(Vector3(0.46, 0.62, 0.25), Vector3(0.0, 1.08, 0.0), shirt_mat)
	_part(Vector3(0.32, 0.32, 0.32), Vector3(0.0, 1.58, 0.0), skin_mat)
	_part(Vector3(0.18, 0.72, 0.20), Vector3(-0.12, 0.38, 0.0), pants_mat)
	_part(Vector3(0.18, 0.72, 0.20), Vector3(0.12, 0.38, 0.0), pants_mat)

func _part(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)

func _build_floating_marker() -> void:
	marker_lbl = Label3D.new()
	marker_lbl.text = "!"
	marker_lbl.font_size = 96
	marker_lbl.pixel_size = 0.015
	marker_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_lbl.modulate = Color(1.0, 0.82, 0.18) if quest_type == "main" else Color(1.0, 0.28, 0.24)
	marker_lbl.position = Vector3(0.0, 2.35, 0.0)
	add_child(marker_lbl)

func get_quest_info() -> Dictionary:
	return {
		"id": quest_id,
		"type": quest_type,
		"title": quest_title,
		"desc": quest_desc,
		"reward": reward_rp,
		"npc": npc_name,
		"dialogue": dialogue_text,
		"target": target_pos
	}

func mark_accepted() -> void:
	quest_accepted = true
	if marker_lbl != null:
		marker_lbl.text = "?"
		marker_lbl.modulate = Color(0.35, 0.82, 1.0)

func mark_completed() -> void:
	quest_done = true
	if marker_lbl != null:
		marker_lbl.visible = false

func _process(_delta: float) -> void:
	if marker_lbl != null and marker_lbl.visible:
		marker_lbl.position.y = 2.35 + sin(Time.get_ticks_msec() * 0.005) * 0.12
