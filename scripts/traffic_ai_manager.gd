extends Node3D
## Madura Street Racing - Smart Traffic AI Manager (Godot 4.3)
## 100% prosedural multi-part (tanpa butuh download .glb):
## Bus Sumber Selamat, Bus Eka, Bus Mira, Truk Hino Ranger, Avanza, Innova, & Motor.

const MAX_VEHICLES: int = 18
const SPAWN_RANGE_AHEAD: float = 220.0
const DESPAWN_RANGE_BEHIND: float = 95.0

# Posisi X lajur sesuai referensi Suramadu (-Z ke Madura, +Z ke Surabaya)
const LANES: Array[Dictionary] = [
	{"x": -11.5, "dir": -1.0, "type": "motor"},
	{"x": -5.7,  "dir": -1.0, "type": "heavy"},
	{"x": -2.2,  "dir": -1.0, "type": "car"},
	{"x":  2.2,  "dir":  1.0, "type": "car"},
	{"x":  5.7,  "dir":  1.0, "type": "heavy"},
	{"x":  11.5, "dir":  1.0, "type": "motor"},
]

const PRESETS: Array[Dictionary] = [
	{"name": "bus_sumber_selamat", "kind": "bus",   "len": 11.4, "w": 2.5,  "h": 3.35, "body": Color(0.95, 0.95, 0.96), "stripe1": Color(0.84, 0.12, 0.14), "stripe2": Color(0.14, 0.16, 0.20), "min_spd": 14.0, "max_spd": 22.0, "gap": 18.0},
	{"name": "bus_eka",            "kind": "bus",   "len": 11.6, "w": 2.5,  "h": 3.45, "body": Color(0.96, 0.96, 0.98), "stripe1": Color(0.10, 0.30, 0.78), "stripe2": Color(0.96, 0.78, 0.12), "min_spd": 15.0, "max_spd": 23.0, "gap": 18.0},
	{"name": "bus_mira",           "kind": "bus",   "len": 10.9, "w": 2.48, "h": 3.25, "body": Color(0.96, 0.95, 0.93), "stripe1": Color(0.96, 0.42, 0.08), "stripe2": Color(0.18, 0.18, 0.22), "min_spd": 14.0, "max_spd": 21.0, "gap": 17.0},
	{"name": "truk_hino_ranger",   "kind": "truck", "len": 8.4,  "w": 2.42, "h": 3.15, "body": Color(0.14, 0.58, 0.26), "stripe1": Color(0.92, 0.62, 0.12), "stripe2": Color(0.18, 0.38, 0.62), "min_spd": 11.0, "max_spd": 16.0, "gap": 15.0},
	{"name": "toyota_avanza",      "kind": "car",   "len": 4.4,  "w": 1.74, "h": 1.66, "body": Color(0.84, 0.86, 0.89), "stripe1": Color(0.18, 0.20, 0.24), "stripe2": Color(0.70, 0.72, 0.76), "min_spd": 16.0, "max_spd": 26.0, "gap": 10.0},
	{"name": "toyota_innova",      "kind": "car",   "len": 4.73, "w": 1.83, "h": 1.78, "body": Color(0.12, 0.13, 0.16), "stripe1": Color(0.24, 0.26, 0.30), "stripe2": Color(0.75, 0.77, 0.80), "min_spd": 17.0, "max_spd": 28.0, "gap": 10.5},
	{"name": "motor_bebek",        "kind": "motor", "len": 1.95, "w": 0.72, "h": 1.15, "body": Color(0.80, 0.14, 0.16), "stripe1": Color(0.14, 0.14, 0.16), "stripe2": Color(0.22, 0.30, 0.45), "min_spd": 14.0, "max_spd": 22.0, "gap": 6.5},
]

var rng := RandomNumberGenerator.new()
var vehicles: Array[Dictionary] = []
var player_car: Node3D = null

# Material bersama biar ringan di Android
var mat_glass: StandardMaterial3D
var mat_rubber: StandardMaterial3D
var mat_rim: StandardMaterial3D
var mat_dark: StandardMaterial3D
var mat_chrome: StandardMaterial3D
var mat_front_light: StandardMaterial3D
var mat_rear_light: StandardMaterial3D
var mat_turn_amber: StandardMaterial3D
var mat_skin: StandardMaterial3D
var mat_helmet: StandardMaterial3D


func _ready() -> void:
	rng.randomize()
	_init_shared_materials()
	call_deferred("_init_traffic")


func _init_shared_materials() -> void:
	mat_glass = _make_mat(Color(0.06, 0.10, 0.15), 0.10, 0.75)
	mat_rubber = _make_mat(Color(0.08, 0.08, 0.09), 0.88, 0.05)
	mat_rim = _make_mat(Color(0.76, 0.78, 0.82), 0.32, 0.82)
	mat_dark = _make_mat(Color(0.14, 0.15, 0.17), 0.72, 0.25)
	mat_chrome = _make_mat(Color(0.88, 0.90, 0.94), 0.20, 0.92)
	mat_skin = _make_mat(Color(0.78, 0.58, 0.44), 0.80, 0.0)
	mat_helmet = _make_mat(Color(0.12, 0.14, 0.18), 0.25, 0.35)

	mat_front_light = _make_mat(Color(1.0, 0.96, 0.82), 0.15, 0.2, true, Color(1.0, 0.94, 0.74), 2.2)
	mat_rear_light = _make_mat(Color(1.0, 0.12, 0.12), 0.20, 0.1, true, Color(1.0, 0.10, 0.10), 2.0)
	mat_turn_amber = _make_mat(Color(1.0, 0.65, 0.10), 0.25, 0.1, true, Color(1.0, 0.60, 0.08), 1.4)


func _make_mat(col: Color, rough: float, metal: float, emissive: bool = false, em_col: Color = Color.BLACK, em_energy: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emissive:
		m.emission_enabled = true
		m.emission = em_col
		m.emission_energy_multiplier = em_energy
	return m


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


func _spawn_vehicle(idx: int) -> Dictionary:
	var lane: Dictionary = LANES[idx % LANES.size()]
	var p: Dictionary = _pick_preset(lane["type"])
	var root := Node3D.new()
	root.name = "Traffic_%s_%d" % [p["name"], idx]

	var wheels: Array[Node3D] = []
	var wheel_radius: float = 0.34
	match p["kind"]:
		"bus":
			wheel_radius = 0.50
			_build_bus(root, p, wheels)
		"truck":
			wheel_radius = 0.48
			_build_truck(root, p, wheels)
		"car":
			wheel_radius = 0.33
			_build_mpv(root, p, wheels)
		"motor":
			wheel_radius = 0.28
			_build_motor(root, p, wheels)

	var z_pos: float = -rng.randf_range(25.0, SPAWN_RANGE_AHEAD)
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
		"length": float(p["len"]),
		"wheels": wheels,
		"wheel_r": wheel_radius,
	}


# ==============================================================================
# BUILDER BUS (SUMBER SELAMAT / EKA / MIRA)
# ==============================================================================
func _build_bus(root: Node3D, p: Dictionary, wheels: Array[Node3D]) -> void:
	var L: float = p["len"]
	var W: float = p["w"]
	var H: float = p["h"]
	var mat_body := _make_mat(p["body"], 0.28, 0.25)
	var mat_s1 := _make_mat(p["stripe1"], 0.30, 0.22)
	var mat_s2 := _make_mat(p["stripe2"], 0.32, 0.20)

	# Sasis bawah & bumper depan-belakang
	_box(root, Vector3(W * 0.94, 0.45, L * 0.96), Vector3(0, 0.65, 0), mat_dark)
	_box(root, Vector3(W + 0.04, 0.48, 0.28), Vector3(0, 0.72, -L * 0.5), mat_s1)
	_box(root, Vector3(W + 0.04, 0.48, 0.26), Vector3(0, 0.72, L * 0.5), mat_s1)

	# Bodi utama & atap
	_box(root, Vector3(W, H - 0.75, L - 0.15), Vector3(0, 0.62 + (H - 0.75) * 0.5, 0), mat_body)
	_box(root, Vector3(W * 0.96, 0.18, L * 0.96), Vector3(0, H - 0.12, 0), mat_body)

	# Livery strip khas samping & depan (Sumber Selamat merah, Eka biru-kuning, Mira oranye)
	_box(root, Vector3(W + 0.05, 0.48, L - 0.3), Vector3(0, 1.32, 0), mat_s1)
	_box(root, Vector3(W + 0.06, 0.16, L - 0.6), Vector3(0, 1.02, 0), mat_s2)

	# Kaca depan lebar (double-glass ala Jetbus) + sekat tengah
	_box(root, Vector3(W - 0.18, 1.25, 0.12), Vector3(0, 2.28, -L * 0.5 - 0.02), mat_glass)
	_box(root, Vector3(W + 0.04, 0.14, 0.20), Vector3(0, 2.26, -L * 0.5 - 0.04), mat_body)

	# Kaca samping kiri & kanan + pilar jendela
	_box(root, Vector3(W + 0.04, 0.96, L - 1.1), Vector3(0, 2.28, 0.15), mat_glass)
	for i in range(-3, 4):
		_box(root, Vector3(W + 0.06, 1.0, 0.14), Vector3(0, 2.28, i * 1.45), mat_dark)

	# AC atap bus + grill depan
	_box(root, Vector3(1.55, 0.36, 3.6), Vector3(0, H + 0.14, -0.4), mat_body)
	_box(root, Vector3(1.4, 0.18, 0.12), Vector3(0, 1.15, -L * 0.5 - 0.06), mat_dark)

	# Spion tanduk kiri & kanan
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.32, 0.08, 0.18), Vector3(sx * (W * 0.5 + 0.16), 2.38, -L * 0.48), mat_dark)
		_box(root, Vector3(0.10, 0.42, 0.16), Vector3(sx * (W * 0.5 + 0.28), 2.18, -L * 0.49), mat_dark)

	# Lampu depan, sein & belakang
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.46, 0.20, 0.10), Vector3(sx * (W * 0.34), 0.96, -L * 0.5 - 0.06), mat_front_light)
		_box(root, Vector3(0.18, 0.14, 0.10), Vector3(sx * (W * 0.42), 1.20, -L * 0.5 - 0.06), mat_turn_amber)
		_box(root, Vector3(0.44, 0.22, 0.10), Vector3(sx * (W * 0.34), 1.02, L * 0.5 + 0.06), mat_rear_light)
		_box(root, Vector3(0.22, 0.14, 0.10), Vector3(sx * (W * 0.36), H - 0.22, L * 0.5 + 0.05), mat_rear_light)

	# 4 Roda (depan + belakang ganda)
	for wz in [-L * 0.30, L * 0.28]:
		for sx in [-1.0, 1.0]:
			wheels.append(_add_wheel(root, Vector3(sx * (W * 0.46), 0.50, wz), 0.50, 0.32))


# ==============================================================================
# BUILDER TRUK HINO RANGER (Kabin Hijau + Bak Kayu / Terpal)
# ==============================================================================
func _build_truck(root: Node3D, p: Dictionary, wheels: Array[Node3D]) -> void:
	var L: float = p["len"]
	var W: float = p["w"]
	var mat_cab := _make_mat(p["body"], 0.30, 0.28)
	var mat_bed := _make_mat(p["stripe1"], 0.65, 0.12)
	var mat_tarp := _make_mat(p["stripe2"], 0.85, 0.05)

	# Sasis panjang
	_box(root, Vector3(W * 0.72, 0.36, L * 0.94), Vector3(0, 0.62, 0), mat_dark)

	# Kabin depan Hino hijau
	var cab_z: float = -L * 0.5 + 1.15
	_box(root, Vector3(W * 0.94, 2.05, 2.15), Vector3(0, 1.72, cab_z), mat_cab)
	_box(root, Vector3(W * 0.98, 0.38, 0.28), Vector3(0, 0.78, -L * 0.5 + 0.05), mat_dark)
	_box(root, Vector3(W * 0.84, 0.78, 0.10), Vector3(0, 2.08, cab_z - 1.06), mat_glass)
	_box(root, Vector3(W * 0.96, 0.66, 1.05), Vector3(0, 2.06, cab_z - 0.12), mat_glass)
	# Grill hitam & topi kabin
	_box(root, Vector3(1.55, 0.42, 0.10), Vector3(0, 1.24, cab_z - 1.08), mat_dark)
	_box(root, Vector3(W * 0.90, 0.18, 0.42), Vector3(0, 2.82, cab_z - 0.85), mat_cab)

	# Bak kargo belakang + terpal biru melengkung di atas
	var bed_len: float = L - 2.45
	var bed_z: float = 1.15
	_box(root, Vector3(W, 1.38, bed_len), Vector3(0, 1.48, bed_z), mat_bed)
	_box(root, Vector3(W * 0.98, 0.88, bed_len - 0.08), Vector3(0, 2.60, bed_z), mat_tarp)
	# Rusuk besi samping bak
	for rz in [-2.2, -1.0, 0.2, 1.4, 2.6]:
		if bed_z + rz < L * 0.48:
			_box(root, Vector3(W + 0.06, 1.40, 0.10), Vector3(0, 1.48, bed_z + rz), mat_dark)

	# Spion truk
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.32, 0.08, 0.14), Vector3(sx * (W * 0.52), 2.18, cab_z - 0.72), mat_dark)
		_box(root, Vector3(0.42, 0.20, 0.10), Vector3(sx * 0.78, 1.00, cab_z - 1.08), mat_front_light)
		_box(root, Vector3(0.42, 0.18, 0.10), Vector3(sx * 0.78, 0.96, L * 0.5 + 0.02), mat_rear_light)

	# 6 roda visual (1 pasang depan, 2 pasang belakang tronton)
	for wz in [-L * 0.34, L * 0.14, L * 0.32]:
		for sx in [-1.0, 1.0]:
			wheels.append(_add_wheel(root, Vector3(sx * (W * 0.45), 0.48, wz), 0.48, 0.32))


# ==============================================================================
# BUILDER MOBIL MPV (TOYOTA AVANZA / INNOVA)
# ==============================================================================
func _build_mpv(root: Node3D, p: Dictionary, wheels: Array[Node3D]) -> void:
	var L: float = p["len"]
	var W: float = p["w"]
	var H: float = p["h"]
	var col: Color = p["body"]
	if rng.randf() < 0.45:
		col = [Color(0.88, 0.89, 0.91), Color(0.14, 0.15, 0.18), Color(0.68, 0.16, 0.18), Color(0.24, 0.26, 0.30)][rng.randi() % 4]
	var mat_body := _make_mat(col, 0.24, 0.52)

	# Bodi bawah + kap mesin
	_box(root, Vector3(W, 0.68, L), Vector3(0, 0.66, 0), mat_body)
	# Kabin penumpang atas
	_box(root, Vector3(W * 0.86, H - 0.96, L * 0.66), Vector3(0, 0.98 + (H - 0.96) * 0.5, L * 0.08), mat_body)
	# Kaca depan, samping & belakang
	_box(root, Vector3(W * 0.80, H - 1.10, L * 0.68), Vector3(0, 0.96 + (H - 1.08) * 0.5, L * 0.08), mat_glass)
	# Grill depan krom & plat nomor
	_box(root, Vector3(W * 0.52, 0.24, 0.08), Vector3(0, 0.62, -L * 0.5 - 0.02), mat_chrome)
	_box(root, Vector3(0.46, 0.14, 0.08), Vector3(0, 0.42, -L * 0.5 - 0.03), mat_dark)
	_box(root, Vector3(0.46, 0.14, 0.08), Vector3(0, 0.62, L * 0.5 + 0.02), mat_dark)

	# Spion & lampu
	for sx in [-1.0, 1.0]:
		_box(root, Vector3(0.20, 0.12, 0.14), Vector3(sx * (W * 0.52), 1.06, -L * 0.18), mat_body)
		_box(root, Vector3(0.36, 0.16, 0.08), Vector3(sx * (W * 0.34), 0.72, -L * 0.5 - 0.03), mat_front_light)
		_box(root, Vector3(0.34, 0.18, 0.08), Vector3(sx * (W * 0.35), 0.80, L * 0.5 + 0.03), mat_rear_light)

	for wz in [-L * 0.32, L * 0.31]:
		for sx in [-1.0, 1.0]:
			wheels.append(_add_wheel(root, Vector3(sx * (W * 0.47), 0.33, wz), 0.33, 0.22))


# ==============================================================================
# BUILDER MOTOR + PENGENDARA
# ==============================================================================
func _build_motor(root: Node3D, p: Dictionary, wheels: Array[Node3D]) -> void:
	var mat_body := _make_mat(p["body"], 0.32, 0.35)
	var mat_jacket := _make_mat(p["stripe2"], 0.75, 0.05)

	# Rangka/bodi motor
	_box(root, Vector3(0.34, 0.46, 1.38), Vector3(0, 0.62, 0.02), mat_body)
	_box(root, Vector3(0.72, 0.08, 0.08), Vector3(0, 0.96, -0.46), mat_dark)
	_box(root, Vector3(0.22, 0.16, 0.08), Vector3(0, 0.86, -0.68), mat_front_light)
	_box(root, Vector3(0.20, 0.12, 0.08), Vector3(0, 0.76, 0.72), mat_rear_light)

	# Pengendara (torso jaket + kepala helm)
	_box(root, Vector3(0.38, 0.58, 0.26), Vector3(0, 1.18, 0.12), mat_jacket)
	var helm := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.16
	sph.height = 0.32
	helm.mesh = sph
	helm.material_override = mat_helmet
	helm.position = Vector3(0, 1.62, 0.08)
	root.add_child(helm)

	# Roda depan & belakang
	for wz in [-0.66, 0.66]:
		wheels.append(_add_wheel(root, Vector3(0, 0.28, wz), 0.28, 0.12))


func _add_wheel(parent: Node3D, pos: Vector3, radius: float, width: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = pos
	parent.add_child(pivot)

	var tire := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = width
	cyl.radial_segments = 14
	tire.mesh = cyl
	tire.material_override = mat_rubber
	tire.rotation.z = PI * 0.5
	pivot.add_child(tire)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = radius * 0.58
	rcyl.bottom_radius = radius * 0.58
	rcyl.height = width + 0.02
	rcyl.radial_segments = 10
	rim.mesh = rcyl
	rim.material_override = mat_rim
	rim.rotation.z = PI * 0.5
	pivot.add_child(rim)

	return pivot


func _box(parent: Node3D, s: Vector3, p: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.position = p
	mi.material_override = mat
	parent.add_child(mi)


# ==============================================================================
# AI PERGERAKAN, SENSOR JARAK & PUTARAN RODA
# ==============================================================================
func _physics_process(delta: float) -> void:
	if player_car == null:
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

		# Sensor kendaraan AI lain di depan lajur yang sama
		for other in vehicles:
			if other["node"] == node or absf(float(other["lane_x"]) - lane_x) > 1.2:
				continue
			var dz: float = (other["node"].position.z - node.position.z) * dir
			if dz > 0.0 and dz < safe_gap + float(other["length"]):
				target_spd = minf(target_spd, float(other["speed"]) * 0.85)
				if dz < safe_gap * 0.55:
					target_spd = 0.0

		# Sensor mobil pemain di depan lajur yang sama
		if absf(p_pos.x - lane_x) < 2.2:
			var pdz: float = (p_pos.z - node.position.z) * dir
			if pdz > 0.0 and pdz < safe_gap + 5.0:
				target_spd = 0.0

		var cur_spd: float = move_toward(v["speed"], target_spd, (9.0 if target_spd > v["speed"] else 16.0) * delta)
		v["speed"] = cur_spd
		node.position.z += dir * cur_spd * delta

		# Putar semua roda sesuai kecepatan
		var wheel_r: float = v["wheel_r"]
		var rot_step: float = -(cur_spd / wheel_r) * delta
		for w in v["wheels"]:
			w.rotation.x += rot_step

		# Recycle kendaraan jauh
		var dist: float = node.position.z - p_pos.z
		if dist > DESPAWN_RANGE_BEHIND:
			node.position.z = p_pos.z - rng.randf_range(SPAWN_RANGE_AHEAD * 0.7, SPAWN_RANGE_AHEAD)
		elif dist < -SPAWN_RANGE_AHEAD - 40.0:
			node.position.z = p_pos.z + rng.randf_range(DESPAWN_RANGE_BEHIND * 0.5, DESPAWN_RANGE_BEHIND)
