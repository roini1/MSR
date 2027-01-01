extends Node3D
## Madura Street Racing - Chunk Streaming Sandbox Builder (Godot 4.3)
## Menghasilkan koridor jalan nasional Madura secara streaming mengikuti mobil:
## Aspal gelap + marka + trotoar + tanah/rumput tropis + pohon MultiMesh.

const CHUNK_LENGTH: float = 120.0
const ROAD_WIDTH: float = 14.0
const SIDEWALK_WIDTH: float = 2.6
const TERRAIN_HALF_WIDTH: float = 180.0
const VIEW_CHUNKS_AHEAD: int = 5
const VIEW_CHUNKS_BEHIND: int = 2

# Referensi jarak koridor skala nyata (meter sepanjang sumbu -Z)
const LANDMARKS: Array[Dictionary] = [
	{"name": "Akses Suramadu", "z": 0.0},
	{"name": "Bangkalan", "z": -16000.0},
	{"name": "Sampang", "z": -52000.0},
	{"name": "Pamekasan", "z": -86000.0},
	{"name": "Sumenep", "z": -142000.0},
]

var loaded_chunks: Dictionary = {}
var asphalt_mat: StandardMaterial3D
var sidewalk_mat: StandardMaterial3D
var line_white_mat: StandardMaterial3D
var line_yellow_mat: StandardMaterial3D
var grass_mat: StandardMaterial3D
var trunk_mat: StandardMaterial3D
var leaf_mat: StandardMaterial3D
var pole_mat: StandardMaterial3D

var target_node: Node3D = null


func _ready() -> void:
	_build_materials()
	_update_chunks(0)


func _build_materials() -> void:
	# Tekstur aspal procedural kasar (noise)
	var asphalt_noise := FastNoiseLite.new()
	asphalt_noise.seed = 42
	asphalt_noise.frequency = 0.09
	asphalt_noise.fractal_octaves = 4
	var a_tex := NoiseTexture2D.new()
	a_tex.noise = asphalt_noise
	a_tex.seamless = true
	a_tex.width = 256
	a_tex.height = 256

	asphalt_mat = StandardMaterial3D.new()
	asphalt_mat.albedo_color = Color(0.18, 0.19, 0.21)
	asphalt_mat.albedo_texture = a_tex
	asphalt_mat.roughness = 0.78
	asphalt_mat.uv1_scale = Vector3(4.0, 24.0, 1.0)

	sidewalk_mat = StandardMaterial3D.new()
	sidewalk_mat.albedo_color = Color(0.56, 0.56, 0.58)
	sidewalk_mat.roughness = 0.88

	line_white_mat = StandardMaterial3D.new()
	line_white_mat.albedo_color = Color(0.92, 0.92, 0.90)
	line_white_mat.roughness = 0.6

	line_yellow_mat = StandardMaterial3D.new()
	line_yellow_mat.albedo_color = Color(0.96, 0.78, 0.16)
	line_yellow_mat.roughness = 0.55

	# Tekstur rumput tropis hijau tua (tidak pucat)
	var grass_noise := FastNoiseLite.new()
	grass_noise.seed = 108
	grass_noise.frequency = 0.05
	grass_noise.fractal_octaves = 4
	var g_tex := NoiseTexture2D.new()
	g_tex.noise = grass_noise
	g_tex.seamless = true
	g_tex.width = 256
	g_tex.height = 256

	grass_mat = StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.24, 0.42, 0.18)
	grass_mat.albedo_texture = g_tex
	grass_mat.roughness = 0.95
	grass_mat.uv1_scale = Vector3(18.0, 12.0, 1.0)

	trunk_mat = StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.32, 0.22, 0.14)
	trunk_mat.roughness = 0.95

	leaf_mat = StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.14, 0.36, 0.12)
	leaf_mat.roughness = 0.85

	pole_mat = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.38, 0.40, 0.44)
	pole_mat.metallic = 0.5
	pole_mat.roughness = 0.45


func _process(_delta: float) -> void:
	if target_node == null:
		target_node = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if target_node == null:
			return
	var current_idx: int = int(floor(-target_node.global_position.z / CHUNK_LENGTH))
	_update_chunks(current_idx)


func _update_chunks(center_idx: int) -> void:
	var min_idx: int = center_idx - VIEW_CHUNKS_BEHIND
	var max_idx: int = center_idx + VIEW_CHUNKS_AHEAD

	# Hapus chunk yang sudah jauh
	var to_remove: Array[int] = []
	for idx in loaded_chunks.keys():
		if idx < min_idx or idx > max_idx:
			to_remove.append(idx)
	for idx in to_remove:
		loaded_chunks[idx].queue_free()
		loaded_chunks.erase(idx)

	# Buat chunk baru di depan/belakang
	for idx in range(min_idx, max_idx + 1):
		if not loaded_chunks.has(idx):
			var chunk := _build_chunk(idx)
			add_child(chunk)
			loaded_chunks[idx] = chunk


func _build_chunk(idx: int) -> Node3D:
	var root := Node3D.new()
	root.name = "MaduraChunk_%d" % idx
	var center_z: float = -(idx * CHUNK_LENGTH + CHUNK_LENGTH * 0.5)
	root.position = Vector3(0.0, 0.0, center_z)

	# 1. Badan Jalan Aspal + Collision
	_add_static_box(root, Vector3(ROAD_WIDTH, 0.4, CHUNK_LENGTH), Vector3(0.0, -0.2, 0.0), asphalt_mat)

	# 2. Marka Tengah Kuning & Marka Tepi Putih
	_add_visual_box(root, Vector3(0.24, 0.03, CHUNK_LENGTH), Vector3(0.0, 0.015, 0.0), line_yellow_mat)
	for side in [-1.0, 1.0]:
		_add_visual_box(root, Vector3(0.18, 0.03, CHUNK_LENGTH), Vector3(side * (ROAD_WIDTH * 0.5 - 0.35), 0.015, 0.0), line_white_mat)

	# 3. Trotoar / Kerb Kiri & Kanan
	for side in [-1.0, 1.0]:
		var sw_x: float = side * (ROAD_WIDTH * 0.5 + SIDEWALK_WIDTH * 0.5)
		_add_static_box(root, Vector3(SIDEWALK_WIDTH, 0.55, CHUNK_LENGTH), Vector3(sw_x, -0.05, 0.0), sidewalk_mat)

	# 4. Hamparan Rumput & Tanah Tropis Kiri & Kanan
	var grass_w: float = TERRAIN_HALF_WIDTH - (ROAD_WIDTH * 0.5 + SIDEWALK_WIDTH)
	for side in [-1.0, 1.0]:
		var gx: float = side * (ROAD_WIDTH * 0.5 + SIDEWALK_WIDTH + grass_w * 0.5)
		_add_static_box(root, Vector3(grass_w, 0.4, CHUNK_LENGTH), Vector3(gx, -0.22, 0.0), grass_mat)

	# 5. Tiang Lampu Jalan setiap 30m
	for lz in [-45.0, -15.0, 15.0, 45.0]:
		for side in [-1.0, 1.0]:
			var px: float = side * (ROAD_WIDTH * 0.5 + 1.2)
			_add_visual_box(root, Vector3(0.16, 6.2, 0.16), Vector3(px, 3.1, lz), pole_mat)

	# 6. Pohon Rindang & Tropis via MultiMesh (hemat FPS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(idx * 7919)
	var tree_count: int = 28

	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22
	trunk_mesh.bottom_radius = 0.34
	trunk_mesh.height = 5.2
	trunk_mesh.material = trunk_mat

	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 2.6
	crown_mesh.height = 3.8
	crown_mesh.radial_segments = 10
	crown_mesh.rings = 6
	crown_mesh.material = leaf_mat

	var mm_trunk := MultiMesh.new()
	mm_trunk.transform_format = MultiMesh.TRANSFORM_3D
	mm_trunk.mesh = trunk_mesh
	mm_trunk.instance_count = tree_count

	var mm_crown := MultiMesh.new()
	mm_crown.transform_format = MultiMesh.TRANSFORM_3D
	mm_crown.mesh = crown_mesh
	mm_crown.instance_count = tree_count

	for i in range(tree_count):
		var side: float = -1.0 if (i % 2 == 0) else 1.0
		var tx: float = side * rng.randf_range(ROAD_WIDTH * 0.5 + SIDEWALK_WIDTH + 3.0, 72.0)
		var tz: float = rng.randf_range(-CHUNK_LENGTH * 0.48, CHUNK_LENGTH * 0.48)
		var sc: float = rng.randf_range(0.85, 1.55)

		var t_trunk := Transform3D(Basis().scaled(Vector3(sc, sc, sc)), Vector3(tx, 2.6 * sc, tz))
		var t_crown := Transform3D(Basis().scaled(Vector3(sc * 1.15, sc * 0.85, sc * 1.15)), Vector3(tx, 5.4 * sc, tz))
		mm_trunk.set_instance_transform(i, t_trunk)
		mm_crown.set_instance_transform(i, t_crown)

	var mmi_trunk := MultiMeshInstance3D.new()
	mmi_trunk.multimesh = mm_trunk
	root.add_child(mmi_trunk)

	var mmi_crown := MultiMeshInstance3D.new()
	mmi_crown.multimesh = mm_crown
	root.add_child(mmi_crown)

	# 7. Permukiman ringan di tepi koridor: rumah, warung, dan bengkel kecil.
	_add_roadside_settlement(root, rng)

	return root


func _add_roadside_settlement(parent: Node3D, rng: RandomNumberGenerator) -> void:
	var wall_colors: Array[Color] = [
		Color(0.78,0.68,0.52), Color(0.70,0.74,0.68),
		Color(0.82,0.78,0.66), Color(0.68,0.72,0.78)
	]
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.24,0.12,0.09)
	roof_mat.roughness = 0.88
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.10,0.20,0.25)
	glass_mat.roughness = 0.28
	var sign_mat := StandardMaterial3D.new()
	sign_mat.albedo_color = Color(0.92,0.58,0.12)
	sign_mat.emission_enabled = true
	sign_mat.emission = Color(0.55,0.22,0.03)
	sign_mat.emission_energy_multiplier = 0.45

	for side in [-1.0,1.0]:
		for i in range(2):
			var width := rng.randf_range(6.0,8.5)
			var depth := rng.randf_range(5.0,7.0)
			var height := rng.randf_range(3.2,4.2)
			var x: float = float(side) * rng.randf_range(22.0,48.0)
			var z := rng.randf_range(-CHUNK_LENGTH*0.42,CHUNK_LENGTH*0.42)
			var building := Node3D.new()
			building.name = "RoadsideWarung" if i==0 else "RoadsideHouse"
			building.position = Vector3(x,0.0,z)
			parent.add_child(building)

			var wall_mat := StandardMaterial3D.new()
			wall_mat.albedo_color = wall_colors[rng.randi_range(0,wall_colors.size()-1)]
			wall_mat.roughness = 0.9
			_add_visual_box(building,Vector3(width,height,depth),Vector3(0.0,height*0.5,0.0),wall_mat)
			_add_visual_box(building,Vector3(width+0.5,0.22,depth+0.5),Vector3(0.0,height+0.11,0.0),roof_mat)
			_add_visual_box(building,Vector3(width*0.42,0.75,0.10),Vector3(0.0,1.65,-depth*0.5-0.06),glass_mat)
			if i==0:
				_add_visual_box(building,Vector3(width*0.72,0.42,0.12),Vector3(0.0,height-0.45,-depth*0.5-0.08),sign_mat)


func _add_static_box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	sb.add_child(col)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)

	parent.add_child(sb)


func _add_visual_box(parent: Node3D, box_size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
