extends Node3D

const MAX_VEHICLES: int = 18
const SPAWN_RANGE_AHEAD: float = 220.0
const DESPAWN_RANGE_BEHIND: float = 95.0
const SAFE_SPAWN_DIST: float = 48.0

const LANES: Array[Dictionary] = [
	{"x": -11.5, "dir": -1.0, "type": "motor"},
	{"x": -5.7,  "dir": -1.0, "type": "heavy"},
	{"x": -2.2,  "dir": -1.0, "type": "car"},
	{"x":  2.2,  "dir":  1.0, "type": "car"},
	{"x":  5.7,  "dir":  1.0, "type": "heavy"},
	{"x":  11.5, "dir":  1.0, "type": "motor"},
]

const PRESETS: Array[Dictionary] = [
	{"name": "bus_sumber_selamat", "kind": "bus",   "glb": "res://assets/traffic/bus_sumber_selamat.glb", "size": Vector3(2.5, 3.3, 11.2), "body": Color(0.95, 0.95, 0.96), "stripe": Color(0.85, 0.14, 0.16), "min_spd": 14.0, "max_spd": 21.0, "gap": 18.0},
	{"name": "bus_eka",            "kind": "bus",   "glb": "res://assets/traffic/bus_eka.glb",            "size": Vector3(2.5, 3.4, 11.5), "body": Color(0.96, 0.96, 0.97), "stripe": Color(0.12, 0.32, 0.78), "min_spd": 15.0, "max_spd": 22.0, "gap": 18.0},
	{"name": "bus_mira",           "kind": "bus",   "glb": "res://assets/traffic/bus_mira.glb",           "size": Vector3(2.5, 3.2, 10.8), "body": Color(0.96, 0.96, 0.95), "stripe": Color(0.96, 0.42, 0.10), "min_spd": 14.0, "max_spd": 20.0, "gap": 17.0},
	{"name": "truk_hino_ranger",   "kind": "truck", "glb": "res://assets/traffic/hino_truck.glb",         "size": Vector3(2.45, 3.1, 8.2), "body": Color(0.16, 0.62, 0.28), "stripe": Color(0.90, 0.58, 0.12), "min_spd": 11.0, "max_spd": 16.0, "gap": 15.0},
	{"name": "toyota_avanza",      "kind": "car",   "glb": "res://assets/traffic/avanza.glb",             "size": Vector3(1.75, 1.65, 4.4),"body": Color(0.84, 0.85, 0.88), "stripe": Color(0.22, 0.24, 0.28), "min_spd": 16.0, "max_spd": 26.0, "gap": 10.0},
	{"name": "toyota_innova",      "kind": "car",   "glb": "res://assets/traffic/innova.glb",             "size": Vector3(1.83, 1.78, 4.7),"body": Color(0.14, 0.15, 0.18), "stripe": Color(0.30, 0.32, 0.36), "min_spd": 17.0, "max_spd": 28.0, "gap": 10.5},
	{"name": "motor_bebek",        "kind": "motor", "glb": "res://assets/traffic/motor.glb",              "size": Vector3(0.72, 1.45, 1.95),"body": Color(0.82, 0.16, 0.16), "stripe": Color(0.15, 0.15, 0.18), "min_spd": 14.0, "max_spd": 22.0, "gap": 6.5},
]

var rng := RandomNumberGenerator.new()
var vehicles: Array[Dictionary] = []
var player_car: Node3D = null


func _ready() -> void:
	rng.randomize()
	call_deferred("_init_traffic")


func _init_traffic() -> void:
	for i in range(MAX_VEHICLES):
		vehicles.append(_spawn_vehicle(i))


func _pick_preset(lane_type: String) -> Dictionary:
	var pool: Array[Dictionary] = []
	for p in PRESETS:
		if lane_type == "motor" and p["kind"] == "motor":
			pool.append(p)
		elif lane_type == "heavy" and (p["kind"] == "bus" or p["kind"] == "truck"):
			pool.append(p)
		elif lane_type == "car" and p["kind"] == "car":
			pool.append(p)
	return pool[rng.randi() % pool.size()]


func _get_lane_for_index(idx: int) -> Dictionary:
	# Jalan Sandbox/Madura hanya selebar 14 m; enam lajur Suramadu
	# akan menempatkan kendaraan di luar aspal. Gunakan empat lajur
	# yang seluruhnya berada di dalam badan jalan untuk mode tersebut.
	var narrow_road: bool = false
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var mode_text: String = str(raw_mode).to_lower()
			narrow_road = ("sandbox" in mode_text) or ("madura" in mode_text)
	if narrow_road:
		var narrow_lanes: Array[Dictionary] = [
			{"x": -4.6, "dir": -1.0, "type": "motor"},
			{"x": -1.55, "dir": -1.0, "type": "car"},
			{"x": 1.55, "dir": 1.0, "type": "car"},
			{"x": 4.6, "dir": 1.0, "type": "motor"}
		]
		return narrow_lanes[idx % narrow_lanes.size()]
	return LANES[idx % LANES.size()]


func _spawn_vehicle(idx: int) -> Dictionary:
	var lane: Dictionary = _get_lane_for_index(idx)
	var p: Dictionary = _pick_preset(lane["type"])
	var sz: Vector3 = p["size"]

	var root := Node3D.new()
	root.name = "Traffic_%s_%d" % [p["name"], idx]

	var glb_path: String = p["glb"]
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			root.add_child(packed.instantiate())
	else:
		_build_fallback(root, p, sz)

	# Mulai di jarak aman di depan pemain supaya tidak pernah nembus saat spawn
	var z_pos: float = -rng.randf_range(58.0, SPAWN_RANGE_AHEAD)
	root.position = Vector3(float(lane["x"]), 0.0, z_pos)
	root.rotation.y = 0.0 if float(lane["dir"]) < 0.0 else PI
	add_child(root)

	var cruise: float = rng.randf_range(float(p["min_spd"]), float(p["max_spd"]))
	return {
		"node": root,
		"kind": p["kind"],
		"lane_x": float(lane["x"]),
		"dir": float(lane["dir"]),
		"cruise_speed": cruise,
		"speed": cruise,
		"gap": float(p["gap"]),
		"length": sz.z,
	}


func _build_fallback(root: Node3D, p: Dictionary, sz: Vector3) -> void:
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = p["body"]
	b_mat.roughness = 0.32
	b_mat.metallic = 0.35

	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = p["stripe"]
	s_mat.roughness = 0.40

	var g_mat := StandardMaterial3D.new()
	g_mat.albedo_color = Color(0.08, 0.12, 0.18)
	g_mat.roughness = 0.12
	g_mat.metallic = 0.72

	var w_mat := StandardMaterial3D.new()
	w_mat.albedo_color = Color(0.10, 0.10, 0.11)
	w_mat.roughness = 0.85

	var kind: String = p["kind"]
	if kind == "truck":
		_box(root, Vector3(sz.x, sz.y * 0.75, 2.2), Vector3(0, sz.y * 0.38 + 0.35, -sz.z * 0.5 + 1.1), b_mat)
		_box(root, Vector3(sz.x * 0.96, sz.y * 0.82, sz.z - 2.3), Vector3(0, sz.y * 0.42 + 0.35, 1.1), s_mat)
		_box(root, Vector3(sz.x * 0.9, sz.y * 0.32, 0.12), Vector3(0, sz.y * 0.58 + 0.35, -sz.z * 0.5 - 0.01), g_mat)
	else:
		_box(root, sz, Vector3(0, sz.y * 0.5 + 0.35, 0), b_mat)
		_box(root, Vector3(sz.x + 0.04, sz.y * 0.22, sz.z * 0.98), Vector3(0, sz.y * 0.36 + 0.35, 0), s_mat)
		_box(root, Vector3(sz.x * 0.92, sz.y * 0.32, sz.z * 0.88), Vector3(0, sz.y * 0.76 + 0.35, 0), g_mat)

	var r: float = 0.34 if kind == "car" else (0.28 if kind == "motor" else 0.48)
	for wz in [-sz.z * 0.33, sz.z * 0.33]:
		for sx in [-1.0, 1.0]:
			var w := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = r
			cyl.bottom_radius = r
			cyl.height = 0.24
			w.mesh = cyl
			w.material_override = w_mat
			w.rotation.z = PI * 0.5
			w.position = Vector3(sx * (sz.x * 0.48), r, wz)
			root.add_child(w)


func _box(parent: Node3D, s: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)


func _physics_process(delta: float) -> void:
	if player_car == null or not is_instance_valid(player_car):
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if player_car == null:
			return

	var p_pos := player_car.global_position
	for v in vehicles:
		var node: Node3D = v["node"]
		var dir: float = v["dir"]
		var lane_x: float = v["lane_x"]
		var target_spd: float = v["cruise_speed"]
		var safe_gap: float = v["gap"]

		for other in vehicles:
			if other["node"] == node or absf(float(other["lane_x"]) - lane_x) > 1.2:
				continue
			var dz: float = (other["node"].position.z - node.position.z) * dir
			if dz > 0.0 and dz < safe_gap + float(other["length"]):
				target_spd = minf(target_spd, float(other["speed"]) * 0.85)
				if dz < safe_gap * 0.55:
					target_spd = 0.0

		if absf(p_pos.x - lane_x) < 2.2:
			var pdz: float = (p_pos.z - node.position.z) * dir
			if pdz > 0.0 and pdz < safe_gap + 5.0:
				target_spd = 0.0

		var cur_spd: float = move_toward(v["speed"], target_spd, (9.0 if target_spd > v["speed"] else 16.0) * delta)
		v["speed"] = cur_spd
		node.position.z += dir * cur_spd * delta

		# Recycle dengan jarak aman dari mobil pemain
		var dist: float = node.position.z - p_pos.z
		if dist > DESPAWN_RANGE_BEHIND:
			var new_z: float = p_pos.z - rng.randf_range(SPAWN_RANGE_AHEAD * 0.75, SPAWN_RANGE_AHEAD)
			if absf(new_z - p_pos.z) > SAFE_SPAWN_DIST:
				node.position.z = new_z
		elif dist < -SPAWN_RANGE_AHEAD - 40.0:
			var new_z: float = p_pos.z + rng.randf_range(DESPAWN_RANGE_BEHIND * 0.55, DESPAWN_RANGE_BEHIND)
			if absf(new_z - p_pos.z) > SAFE_SPAWN_DIST:
				node.position.z = new_z
