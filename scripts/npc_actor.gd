extends Node3D

@export var npc_name: String = "Bang Dody"
@export var quest_id: String = "sq_antar_sate"
@export var quest_type: String = "side" # "main" atau "side"
@export var quest_title: String = "Antar pesanan ke Drift Plaza"
@export var quest_desc: String = "Antar paket suku cadang mobil ke Drift Plaza!"
@export var reward_rp: int = 50000
@export var dialogue_text: String = "Bro, tolong antarin paket sparepart ini ke Drift Plaza. Gue kasih Rp50.000!"
@export var shirt_color: Color = Color(0.16, 0.56, 0.85)
@export var npc_style: String = "auto" # "auto", "peci_batik", "casual_indo"
@export var target_pos: Vector3 = Vector3(140.0, 0.0, -320.0)
@export var custom_model_path: String = "" # Opsional jika nanti pakai .glb manusia asli

var body_root: Node3D
var head_node: Node3D
var torso_node: Node3D
var left_arm: Node3D
var right_arm: Node3D
var marker_lbl: Label3D
var name_lbl: Label3D
var quest_accepted: bool = false
var quest_done: bool = false
var anim_phase: float = 0.0

func _ready() -> void:
	add_to_group("npcs")
	anim_phase = randf() * TAU

	var npc_body := StaticBody3D.new()
	npc_body.name = "NPCPhysicsBody"
	var npc_collision := CollisionShape3D.new()
	var npc_capsule := CapsuleShape3D.new()
	npc_capsule.radius = 0.25
	npc_capsule.height = 1.72
	npc_collision.shape = npc_capsule
	npc_collision.position.y = 0.86
	npc_body.add_child(npc_collision)
	add_child(npc_body)

	body_root = Node3D.new()
	add_child(body_root)

	if custom_model_path != "" and ResourceLoader.exists(custom_model_path):
		var packed: PackedScene = load(custom_model_path) as PackedScene
		if packed != null:
			body_root.add_child(packed.instantiate())
	else:
		_build_indonesian_npc()

	_build_ground_shadow()
	_build_floating_marker()
	_build_collision_body()

func _build_collision_body() -> void:
	# The quest giver must be a physical character, not a ghost mesh.
	# Keep the capsule narrow enough for the player to approach and interact.
	var body := StaticBody3D.new()
	body.name = "NPCBodyCollision"
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.68
	shape.shape = capsule
	shape.position = Vector3(0.0,0.84,0.0)
	body.add_child(shape)
	add_child(body)


func _make_mat(col: Color, rough: float = 0.68, metal: float = 0.0) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _add_capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cap: CapsuleMesh = CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	cap.radial_segments = 16
	cap.rings = 8
	mi.mesh = cap
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _add_sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var sph: SphereMesh = SphereMesh.new()
	sph.radius = r
	sph.height = r * 2.0
	sph.radial_segments = 16
	sph.rings = 10
	mi.mesh = sph
	mi.material_override = mat
	mi.position = pos
	mi.scale = scl
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = top_r
	cyl.bottom_radius = bot_r
	cyl.height = h
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_indonesian_npc() -> void:
	var use_peci_batik: bool = (npc_style == "peci_batik") or (npc_style == "auto" and quest_type == "main")

	# Warna kulit sawo matang natural Indonesia
	var skin: StandardMaterial3D = _make_mat(Color(0.68, 0.48, 0.34), 0.56)
	var hair: StandardMaterial3D = _make_mat(Color(0.06, 0.05, 0.05), 0.72)
	var peci_mat: StandardMaterial3D = _make_mat(Color(0.07, 0.07, 0.08), 0.90) # Peci beludru hitam
	var shirt: StandardMaterial3D = _make_mat(shirt_color, 0.78)
	var accent_cloth: StandardMaterial3D = _make_mat(shirt_color.darkened(0.32), 0.78)
	var collar_mat: StandardMaterial3D = _make_mat(Color(0.92, 0.92, 0.94), 0.80)
	var pants_col: Color = Color(0.11, 0.12, 0.15) if use_peci_batik else Color(0.17, 0.24, 0.38)
	var pants: StandardMaterial3D = _make_mat(pants_col, 0.86)
	var belt_mat: StandardMaterial3D = _make_mat(Color(0.10, 0.08, 0.06), 0.42, 0.15)
	var shoe_mat: StandardMaterial3D = _make_mat(Color(0.10, 0.09, 0.09), 0.52)
	var sole_mat: StandardMaterial3D = _make_mat(Color(0.86, 0.86, 0.88), 0.75)
	var eye_mat: StandardMaterial3D = _make_mat(Color(0.05, 0.05, 0.06), 0.20)
	var lip_mat: StandardMaterial3D = _make_mat(Color(0.54, 0.33, 0.27), 0.55)

	# Tinggi proporsional 1:1 (~1.70 m)
	_add_capsule(body_root, 0.15, 0.32, Vector3(0.0, 0.84, 0.0), pants, Vector3(0.0, 0.0, 90.0))
	_add_cyl(body_root, 0.152, 0.152, 0.045, Vector3(0.0, 0.885, 0.0), belt_mat)
	_add_box(body_root, Vector3(0.055, 0.04, 0.02), Vector3(0.0, 0.885, 0.152), _make_mat(Color(0.76, 0.78, 0.80), 0.25, 0.8))

	for side in [-1.0, 1.0]:
		var lx: float = side * 0.10
		_add_capsule(body_root, 0.074, 0.42, Vector3(lx, 0.62, 0.0), pants)
		_add_capsule(body_root, 0.062, 0.40, Vector3(lx, 0.28, 0.0), pants)
		_add_sphere(body_root, 0.074, Vector3(lx, 0.058, 0.042), shoe_mat, Vector3(0.92, 0.62, 1.58))
		_add_cyl(body_root, 0.072, 0.074, 0.022, Vector3(lx, 0.012, 0.042), sole_mat)

	# Torso & kemeja batik/koko atau kaos santai
	torso_node = Node3D.new()
	torso_node.position = Vector3(0.0, 0.91, 0.0)
	body_root.add_child(torso_node)

	_add_cyl(torso_node, 0.185, 0.150, 0.49, Vector3(0.0, 0.26, 0.0), shirt)
	_add_capsule(torso_node, 0.140, 0.42, Vector3(0.0, 0.46, 0.0), shirt, Vector3(0.0, 0.0, 90.0))

	if use_peci_batik:
		# Strip motif batik vertikal di dada + kerah sanghai
		_add_box(torso_node, Vector3(0.09, 0.44, 0.025), Vector3(0.0, 0.26, 0.162), accent_cloth)
		_add_box(torso_node, Vector3(0.32, 0.05, 0.02), Vector3(0.0, 0.16, 0.152), accent_cloth)
		_add_cyl(torso_node, 0.078, 0.088, 0.065, Vector3(0.0, 0.515, 0.0), accent_cloth)
	else:
		# Kaos kerah bulat + saku dada kecil
		_add_cyl(torso_node, 0.082, 0.092, 0.09, Vector3(0.0, 0.49, 0.03), collar_mat)
		_add_box(torso_node, Vector3(0.075, 0.085, 0.018), Vector3(-0.08, 0.34, 0.155), accent_cloth)

	_add_cyl(torso_node, 0.055, 0.064, 0.13, Vector3(0.0, 0.56, 0.0), skin) # Leher

	# Lengan proporsional (lengan pendek/panjang tergantung gaya)
	var sleeve_len: float = 0.30 if use_peci_batik else 0.18
	left_arm = Node3D.new()
	left_arm.position = Vector3(-0.23, 0.44, 0.0)
	torso_node.add_child(left_arm)
	_add_capsule(left_arm, 0.054, sleeve_len, Vector3(0.0, -sleeve_len * 0.46, 0.0), shirt)
	_add_capsule(left_arm, 0.044, 0.52 - sleeve_len, Vector3(0.0, -0.34, 0.02), skin)
	_add_sphere(left_arm, 0.044, Vector3(0.0, -0.49, 0.03), skin, Vector3(0.84, 1.0, 0.84))

	right_arm = Node3D.new()
	right_arm.position = Vector3(0.23, 0.44, 0.0)
	torso_node.add_child(right_arm)
	_add_capsule(right_arm, 0.054, sleeve_len, Vector3(0.0, -sleeve_len * 0.46, 0.0), shirt)
	_add_capsule(right_arm, 0.044, 0.52 - sleeve_len, Vector3(0.0, -0.34, 0.02), skin)
	_add_sphere(right_arm, 0.044, Vector3(0.0, -0.49, 0.03), skin, Vector3(0.84, 1.0, 0.84))

	# Kepala 1:1
	head_node = Node3D.new()
	head_node.position = Vector3(0.0, 0.68, 0.0)
	torso_node.add_child(head_node)

	_add_sphere(head_node, 0.122, Vector3.ZERO, skin, Vector3(0.92, 1.08, 0.98))
	_add_sphere(head_node, 0.126, Vector3(0.0, 0.038, -0.015), hair, Vector3(0.98, 0.85, 1.02))
	_add_sphere(head_node, 0.022, Vector3(-0.114, 0.0, -0.01), skin)
	_add_sphere(head_node, 0.022, Vector3(0.114, 0.0, -0.01), skin)
	_add_sphere(head_node, 0.014, Vector3(-0.040, 0.022, 0.110), eye_mat)
	_add_sphere(head_node, 0.014, Vector3(0.040, 0.022, 0.110), eye_mat)
	_add_box(head_node, Vector3(0.038, 0.008, 0.012), Vector3(-0.040, 0.048, 0.106), hair, Vector3(0.0, 0.0, 4.0))
	_add_box(head_node, Vector3(0.038, 0.008, 0.012), Vector3(0.040, 0.048, 0.106), hair, Vector3(0.0, 0.0, -4.0))
	_add_sphere(head_node, 0.016, Vector3(0.0, -0.008, 0.120), skin, Vector3(0.85, 1.1, 1.1))
	_add_box(head_node, Vector3(0.042, 0.011, 0.012), Vector3(0.0, -0.048, 0.108), lip_mat)

	if use_peci_batik:
		# Peci / Songkok hitam khas Indonesia
		_add_box(head_node, Vector3(0.195, 0.088, 0.235), Vector3(0.0, 0.112, -0.008), peci_mat, Vector3(-5.0, 0.0, 0.0))
		# Kumis tipis khas bapak-bapak / abang Madura
		_add_box(head_node, Vector3(0.056, 0.012, 0.014), Vector3(0.0, -0.032, 0.112), hair)
	else:
		# Poni rambut rapi
		_add_sphere(head_node, 0.056, Vector3(0.0, 0.108, 0.080), hair, Vector3(1.5, 0.55, 0.85))

func _build_ground_shadow() -> void:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, Color(0.0, 0.0, 0.0, 0.55))
	grad.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64

	var mi: MeshInstance3D = MeshInstance3D.new()
	var pm: PlaneMesh = PlaneMesh.new()
	pm.size = Vector2(0.95, 0.95)
	mi.mesh = pm
	var sm: StandardMaterial3D = StandardMaterial3D.new()
	sm.albedo_texture = tex
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = sm
	mi.position = Vector3(0.0, 0.02, 0.0)
	add_child(mi)

func _build_floating_marker() -> void:
	marker_lbl = Label3D.new()
	marker_lbl.text = "!"
	marker_lbl.font_size = 86
	marker_lbl.pixel_size = 0.012
	marker_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_lbl.modulate = Color(1.0, 0.82, 0.18) if quest_type == "main" else Color(1.0, 0.30, 0.24)
	marker_lbl.position = Vector3(0.0, 2.28, 0.0)
	add_child(marker_lbl)

	name_lbl = Label3D.new()
	name_lbl.text = npc_name
	name_lbl.font_size = 42
	name_lbl.pixel_size = 0.008
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.modulate = Color(0.95, 0.97, 1.0)
	name_lbl.position = Vector3(0.0, 1.98, 0.0)
	add_child(name_lbl)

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

func _process(delta: float) -> void:
	anim_phase += delta * 2.2
	if torso_node != null:
		torso_node.position.y = 0.91 + sin(anim_phase) * 0.012
	if left_arm != null:
		left_arm.rotation.z = 0.06 + sin(anim_phase) * 0.025
	if right_arm != null:
		right_arm.rotation.z = -0.06 - sin(anim_phase) * 0.025
	if head_node != null:
		head_node.rotation.y = sin(anim_phase * 0.6) * 0.14
	if marker_lbl != null and marker_lbl.visible:
		marker_lbl.position.y = 2.28 + sin(Time.get_ticks_msec() * 0.005) * 0.10
