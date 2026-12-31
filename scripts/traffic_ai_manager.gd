extends Node3D
## Madura Street Racing - Smart Traffic AI Manager (Godot 4.3)
## Spawn truk, bus, mobil, dan motor lalu lalang dua arah dengan sensor jarak & lajur.

const MAX_VEHICLES: int = 18
const SPAWN_RANGE_AHEAD: float = 220.0
const DESPAWN_RANGE_BEHIND: float = 95.0

# Posisi X lajur mengikuti referensi Suramadu (arah -Z ke Madura, +Z ke Surabaya)
const LANES: Array[Dictionary] = [
	{"x": -11.5, "dir": -1.0, "type": "motor"}, # Lajur motor kiri (ke Madura)
	{"x": -5.7,  "dir": -1.0, "type": "heavy"}, # Lajur lambat kiri (truk/bus/mobil)
	{"x": -2.2,  "dir": -1.0, "type": "car"},   # Lajur cepat kiri (mobil)
	{"x":  2.2,  "dir":  1.0, "type": "car"},   # Lajur cepat kanan (mobil)
	{"x":  5.7,  "dir":  1.0, "type": "heavy"}, # Lajur lambat kanan (truk/bus/mobil)
	{"x":  11.5, "dir":  1.0, "type": "motor"}, # Lajur motor kanan (ke Surabaya)
]

const VEHICLE_SPECS: Dictionary = {
	"car":   {"size": Vector3(1.9, 1.4, 4.3),  "min_spd": 16.0, "max_spd": 26.0, "gap": 10.0},
	"truck": {"size": Vector3(2.4, 3.1, 7.8),  "min_spd": 11.0, "max_spd": 16.0, "gap": 15.0},
	"bus":   {"size": Vector3(2.5, 3.3, 10.8), "min_spd": 13.0, "max_spd": 19.0, "gap": 17.0},
	"motor": {"size": Vector3(0.7, 1.4, 2.0),  "min_spd": 14.0, "max_spd": 22.0, "gap": 6.5},
}

const COLORS: Array[Color] = [
	Color(0.88, 0.88, 0.90), Color(0.18, 0.20, 0.24), Color(0.78, 0.16, 0.16),
	Color(0.16, 0.36, 0.68), Color(0.92, 0.72, 0.16), Color(0.22, 0.56, 0.34),
]

var rng := RandomNumberGenerator.new()
var vehicles: Array[Dictionary] = []
var player_car: Node3D = null


func _ready() -> void:
	rng.randomize()
	call_deferred("_init_traffic")


func _init_traffic() -> void:
	for i in range(MAX_VEHICLES):
		var v := _spawn_vehicle_data(i)
		vehicles.append(v)


func _spawn_vehicle_data(seed_idx: int) -> Dictionary:
	var lane: Dictionary = LANES[seed_idx % LANES.size()]
	var v_kind: String = _pick_kind(lane["type"])
	var spec: Dictionary = VEHICLE_SPECS[v_kind]
	var sz: Vector3 = spec["size"]

	var node := Node3D.new()
	node.name = "Traffic_%s_%d" % [v_kind, seed_idx]

	var body_color: Color = COLORS[rng.randi() % COLORS.size()]
	if v_kind == "truck":
		body_color = Color(0.90, 0.55, 0.12) if rng.randf() < 0.5 else Color(0.20, 0.45, 0.72)
	elif v_kind == "bus":
		body_color = Color(0.12, 0.58, 0.42) if rng.randf() < 0.5 else Color(0.82, 0.18, 0.22)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.roughness = 0.45
	body_mat.metallic = 0.35

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.10, 0.14, 0.20)
	glass_mat.roughness = 0.15
	glass_mat.metallic = 0.6

	var light_front := StandardMaterial3D.new()
	light_front.albedo_color = Color(1.0, 0.96, 0.80)
	light_front.emission_enabled = true
	light_front.emission = Color(1.0, 0.94, 0.75)
	light_front.emission_energy_multiplier = 2.0

	var light_rear := StandardMaterial3D.new()
	light_rear.albedo_color = Color(1.0, 0.15, 0.15)
	light_rear.emission_enabled = true
	light_rear.emission = Color(1.0, 0.12, 0.12)
	light_rear.emission_energy_multiplier = 1.8

	# Bodi utama
	var mesh_mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mesh_mi.mesh = bm
	mesh_mi.position = Vector3(0.0, sz.y * 0.5 + 0.2, 0.0)
	mesh_mi.material_override = body_mat
	node.add_child(mesh_mi)

	# Kaca kabin sederhana
	var cab_mi := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(sz.x * 0.92, sz.y * 0.32, sz.z * 0.45)
	cab_mi.mesh = cm
	cab_mi.position = Vector3(0.0, sz.y * 0.78 + 0.15, -sz.z * 0.18 if v_kind == "truck" else 0.0)
	cab_mi.material_override = glass_mat
	node.add_child(cab_mi)

	# Lampu depan & belakang (arah hadap lokal = -Z)
	var fl := MeshInstance3D.new()
	var flm := BoxMesh.new()
	flm.size = Vector3(sz.x * 0.72, 0.18, 0.1)
	fl.mesh = flm
	fl.position = Vector3(0.0, 0.72, -sz.z * 0.5 - 0.04)
	fl.material_override = light_front
	node.add_child(fl)

	var rl := MeshInstance3D.new()
	var rlm := BoxMesh.new()
	rlm.size = Vector3(sz.x * 0.72, 0.18, 0.1)
	rl.mesh = rlm
	rl.position = Vector3(0.0, 0.75, sz.z * 0.5 + 0.04)
	rl.material_override = light_rear
	node.add_child(rl)

	var z_pos: float = -rng.randf_range(25.0, SPAWN_RANGE_AHEAD)
	node.position = Vector3(float(lane["x"]), 0.0, z_pos)
	node.rotation.y = 0.0 if float(lane["dir"]) < 0.0 else PI
	add_child(node)

	var cruise: float = rng.randf_range(float(spec["min_spd"]), float(spec["max_spd"]))
	return {
		"node": node,
		"kind": v_kind,
		"lane_x": float(lane["x"]),
		"dir": float(lane["dir"]),
		"cruise_speed": cruise,
		"speed": cruise,
		"gap": float(spec["gap"]),
		"length": sz.z,
	}


func _pick_kind(lane_type: String) -> String:
	if lane_type == "motor":
		return "motor"
	elif lane_type == "heavy":
		var r := rng.randf()
		if r < 0.42:
			return "truck"
		elif r < 0.76:
			return "bus"
		return "car"
	return "car"


func _physics_process(delta: float) -> void:
	if player_car == null:
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if player_car == null:
			return

	var p_pos: Vector3 = player_car.global_position

	for v in vehicles:
		var node: Node3D = v["node"]
		var dir: float = v["dir"]
		var lane_x: float = v["lane_x"]
		var cruise: float = v["cruise_speed"]
		var cur_spd: float = v["speed"]
		var target_spd: float = cruise
		var safe_gap: float = v["gap"]

		# 1. Sensor jarak ke kendaraan AI lain di lajur yang sama
		for other in vehicles:
			if other["node"] == node:
				continue
			if absf(float(other["lane_x"]) - lane_x) > 1.2:
				continue
			var o_pos: Vector3 = other["node"].position
			var dz: float = (o_pos.z - node.position.z) * dir
			if dz > 0.0 and dz < safe_gap + float(other["length"]):
				target_spd = minf(target_spd, float(other["speed"]) * 0.85)
				if dz < safe_gap * 0.55:
					target_spd = 0.0

		# 2. Sensor jarak ke mobil pemain
		if absf(p_pos.x - lane_x) < 2.2:
			var pdz: float = (p_pos.z - node.position.z) * dir
			if pdz > 0.0 and pdz < safe_gap + 5.0:
				target_spd = 0.0

		# 3. Akselerasi / pengereman halus
		var accel: float = 9.0 if target_spd > cur_spd else 16.0
		cur_spd = move_toward(cur_spd, target_spd, accel * delta)
		v["speed"] = cur_spd
		node.position.z += dir * cur_spd * delta

		# 4. Recycle posisi kendaraan yang sudah jauh dari pemain
		var dist_from_player: float = node.position.z - p_pos.z
		if dist_from_player > DESPAWN_RANGE_BEHIND:
			node.position.z = p_pos.z - rng.randf_range(SPAWN_RANGE_AHEAD * 0.7, SPAWN_RANGE_AHEAD)
		elif dist_from_player < -SPAWN_RANGE_AHEAD - 40.0:
			node.position.z = p_pos.z + rng.randf_range(DESPAWN_RANGE_BEHIND * 0.5, DESPAWN_RANGE_BEHIND)
