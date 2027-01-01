extends Node3D
## MSR traffic director: direction-aware spawning, mixed Indonesian traffic and low-cost wheel animation.

const MAX_VEHICLES: int = 18
const SPAWN_RANGE_AHEAD: float = 220.0
const DESPAWN_RANGE_BEHIND: float = 95.0
const SAFE_SPAWN_DIST: float = 48.0

const LANES: Array[Dictionary] = [
	{"x": -11.5, "dir": -1.0, "type": "motor"},
	{"x": -5.7, "dir": -1.0, "type": "heavy"},
	{"x": -2.2, "dir": -1.0, "type": "mixed"},
	{"x":  2.2, "dir":  1.0, "type": "mixed"},
	{"x":  5.7, "dir":  1.0, "type": "heavy"},
	{"x":  11.5, "dir":  1.0, "type": "motor"}
]

const PRESETS: Array[Dictionary] = [
	# These are the actual BUSSID traffic assets committed in assets/traffic.
	# The two pack GLBs are kept as separate imported vehicle variants.
	{"name":"bussid_traffic_pack_1","kind":"bus","glb":"res://assets/traffic/full_pack_traffic_bussid_part_1.glb","size":Vector3(2.55,3.35,10.8),"body":Color(0.92,0.92,0.94),"stripe":Color(0.82,0.12,0.15),"min_spd":13.0,"max_spd":21.0,"gap":18.0},
	{"name":"bussid_traffic_pack_2","kind":"truck","glb":"res://assets/traffic/pack_traffic_bussid_part_2.glb","size":Vector3(2.5,3.1,8.4),"body":Color(0.20,0.58,0.30),"stripe":Color(0.90,0.58,0.12),"min_spd":11.0,"max_spd":17.0,"gap":15.0},
	{"name":"traffic_car_2","kind":"car","glb":"res://assets/cars/car_2.glb","size":Vector3(1.75,1.65,4.4),"body":Color(0.84,0.85,0.88),"stripe":Color(0.22,0.24,0.28),"min_spd":16.0,"max_spd":26.0,"gap":10.0},
	{"name":"traffic_car_3","kind":"car","glb":"res://assets/cars/car_3.glb","size":Vector3(1.83,1.78,4.7),"body":Color(0.14,0.15,0.18),"stripe":Color(0.30,0.32,0.36),"min_spd":17.0,"max_spd":28.0,"gap":10.5},
	{"name":"biker_motorcycle","kind":"motor","glb":"res://assets/traffic/low_poly_male_biker.glb","size":Vector3(0.95,1.65,2.15),"body":Color(0.82,0.16,0.16),"stripe":Color(0.15,0.15,0.18),"min_spd":14.0,"max_spd":23.0,"gap":6.5}
]

var rng := RandomNumberGenerator.new()
var vehicles: Array[Dictionary] = []
var player_car: Node3D = null


func _ready() -> void:
	rng.randomize()
	call_deferred("_init_traffic")


func _init_traffic() -> void:
	player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
	for i in range(MAX_VEHICLES):
		vehicles.append(_spawn_vehicle(i))


func _pick_preset(lane_type: String) -> Dictionary:
	var pool: Array[Dictionary] = []
	for preset in PRESETS:
		var kind := str(preset["kind"])
		if lane_type == "motor" and kind == "motor":
			pool.append(preset)
		elif lane_type == "heavy" and (kind == "bus" or kind == "truck"):
			pool.append(preset)
		elif lane_type == "mixed" and (kind == "car" or kind == "bus" or kind == "truck"):
			# Cars dominate; buses and trucks appear occasionally, like a real arterial road.
			if kind == "car" or rng.randf() < 0.24:
				pool.append(preset)
	if pool.is_empty():
		pool = PRESETS.duplicate()
	return pool[rng.randi_range(0, pool.size() - 1)]


func _get_lane_for_index(idx: int) -> Dictionary:
	var narrow_road := false
	if has_node("/root/GameState"):
		var raw_mode = get_node("/root/GameState").get("selected_mode")
		if raw_mode != null:
			var mode_text := str(raw_mode).to_lower()
			narrow_road = ("sandbox" in mode_text) or ("madura" in mode_text)
	if narrow_road:
		var narrow_lanes: Array[Dictionary] = [
			{"x":-4.6,"dir":-1.0,"type":"motor"},
			{"x":-1.55,"dir":-1.0,"type":"mixed"},
			{"x":1.55,"dir":1.0,"type":"mixed"},
			{"x":4.6,"dir":1.0,"type":"motor"}
		]
		return narrow_lanes[idx % narrow_lanes.size()]
	return LANES[idx % LANES.size()]


func _spawn_z_for_player(player_z: float, direction: float, ahead_distance: float) -> float:
	# A vehicle travelling toward -Z must spawn at a smaller Z; +Z traffic at a larger Z.
	return player_z + direction * ahead_distance


func _fit_imported_vehicle(imported_root: Node3D, target_size: Vector3) -> void:
	# Normalize imported GLB scale from its real mesh bounds. BUSSID assets often
	# use different authoring units; never stretch X/Y/Z independently.
	var bounds := AABB()
	var has_bounds := false
	for mesh_node in imported_root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var relative_transform := imported_root.global_transform.affine_inverse() * mesh_instance.global_transform
		var mesh_bounds: AABB = mesh_instance.get_aabb().transformed(relative_transform)
		if not has_bounds:
			bounds = mesh_bounds
			has_bounds = true
		else:
			bounds = bounds.merge(mesh_bounds)

	if not has_bounds or bounds.size.x <= 0.001 or bounds.size.y <= 0.001 or bounds.size.z <= 0.001:
		push_warning("MSR traffic: model tidak memiliki MeshInstance3D yang dapat diukur: " + imported_root.name)
		return

	var fit_x := target_size.x / bounds.size.x
	var fit_y := target_size.y / bounds.size.y
	var fit_z := target_size.z / bounds.size.z
	var uniform_fit := minf(fit_x, minf(fit_y, fit_z))
	imported_root.scale = Vector3.ONE * uniform_fit
	imported_root.position = Vector3(
		-bounds.get_center().x * uniform_fit,
		-bounds.position.y * uniform_fit,
		-bounds.get_center().z * uniform_fit
	)


func _prepare_traffic_visual(node: Node) -> void:
	# Imported BUSSID packs can contain many mesh/material nodes. Keep their
	# visual detail, but disable per-mesh shadow casting on ambient traffic to
	# reduce the cost of 18 moving vehicles on Helio G99-class GPUs.
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		mesh_node.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for child in node.get_children():
		_prepare_traffic_visual(child)


func _spawn_vehicle(idx: int) -> Dictionary:
	var lane: Dictionary = _get_lane_for_index(idx)
	var preset: Dictionary = _pick_preset(str(lane["type"]))
	var size: Vector3 = preset["size"]
	var root := Node3D.new()
	root.name = "Traffic_%s_%d" % [preset["name"], idx]
	var wheel_nodes: Array[MeshInstance3D] = []

	var glb_path := str(preset["glb"])
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var imported_vehicle := packed.instantiate()
			root.add_child(imported_vehicle)
			_fit_imported_vehicle(imported_vehicle, size)
			_prepare_traffic_visual(imported_vehicle)
		else:
			push_warning("MSR traffic: gagal memuat model " + glb_path + ", memakai model fallback.")
			_build_fallback(root, preset, size, wheel_nodes)
	else:
		push_warning("MSR traffic: aset tidak ditemukan " + glb_path + ", memakai model fallback.")
		_build_fallback(root, preset, size, wheel_nodes)

	root.add_to_group("traffic_vehicle")
	var direction := float(lane["dir"])
	var player_z := player_car.global_position.z if player_car != null and is_instance_valid(player_car) else 0.0
	root.position = Vector3(float(lane["x"]), 0.0, _spawn_z_for_player(player_z, direction, rng.randf_range(58.0, SPAWN_RANGE_AHEAD)))
	root.rotation.y = 0.0 if direction < 0.0 else PI
	add_child(root)

	var cruise := rng.randf_range(float(preset["min_spd"]), float(preset["max_spd"]))
	return {
		"node":root,"kind":preset["kind"],"lane_x":float(lane["x"]),
		"dir":direction,"cruise_speed":cruise,"speed":cruise,
		"gap":float(preset["gap"]),"length":size.z,"min_speed":float(preset["min_spd"]),
		"max_speed":float(preset["max_spd"]),"wheels":wheel_nodes,
		"wheel_angle":0.0,"wheel_radius":0.34 if preset["kind"] == "car" else (0.28 if preset["kind"] == "motor" else 0.48)
	}


func _build_fallback(root: Node3D, preset: Dictionary, size: Vector3, wheel_nodes: Array[MeshInstance3D]) -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = preset["body"]
	body_mat.roughness = 0.32
	body_mat.metallic = 0.28
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = preset["stripe"]
	stripe_mat.roughness = 0.4
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.08,0.12,0.18)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.55
	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.10,0.10,0.11)
	wheel_mat.roughness = 0.85

	var kind := str(preset["kind"])
	if kind == "truck":
		_box(root,Vector3(size.x,size.y*0.75,2.2),Vector3(0,size.y*0.38+0.35,-size.z*0.5+1.1),body_mat)
		_box(root,Vector3(size.x*0.96,size.y*0.82,size.z-2.3),Vector3(0,size.y*0.42+0.35,1.1),stripe_mat)
		_box(root,Vector3(size.x*0.9,size.y*0.32,0.12),Vector3(0,size.y*0.58+0.35,-size.z*0.5-0.01),glass_mat)
	else:
		_box(root,size,Vector3(0,size.y*0.5+0.35,0),body_mat)
		_box(root,Vector3(size.x+0.04,size.y*0.22,size.z*0.98),Vector3(0,size.y*0.36+0.35,0),stripe_mat)
		_box(root,Vector3(size.x*0.92,size.y*0.32,size.z*0.88),Vector3(0,size.y*0.76+0.35,0),glass_mat)

	var radius := 0.34 if kind == "car" else (0.28 if kind == "motor" else 0.48)
	var axle_z_positions: Array[float] = [-size.z*0.33,size.z*0.33]
	if kind == "truck":
		axle_z_positions = [-size.z*0.36,0.0,size.z*0.36]
	for wheel_z in axle_z_positions:
		for side in [-1.0,1.0]:
			var wheel := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = radius
			cylinder.bottom_radius = radius
			cylinder.height = 0.24 if kind != "motor" else 0.16
			wheel.mesh = cylinder
			wheel.material_override = wheel_mat
			wheel.rotation.z = PI*0.5
			wheel.position = Vector3(side*(size.x*0.48),radius,wheel_z)
			root.add_child(wheel)
			wheel_nodes.append(wheel)


func _box(parent: Node3D, dimensions: Vector3, pos: Vector3, material: Material) -> void:
	var mesh_instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	mesh_instance.mesh = box
	mesh_instance.position = pos
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)


func _physics_process(delta: float) -> void:
	if player_car == null or not is_instance_valid(player_car):
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if player_car == null:
			return

	var player_pos := player_car.global_position
	for vehicle in vehicles:
		var node: Node3D = vehicle["node"]
		if not is_instance_valid(node):
			continue
		var direction := float(vehicle["dir"])
		var lane_x := float(vehicle["lane_x"])
		var target_speed := float(vehicle["cruise_speed"])
		var safe_gap := float(vehicle["gap"])

		for other in vehicles:
			if other["node"] == node or absf(float(other["lane_x"])-lane_x) > 1.2:
				continue
			var other_node: Node3D = other["node"]
			if not is_instance_valid(other_node) or float(other["dir"]) != direction:
				continue
			var forward_gap := (other_node.global_position.z-node.global_position.z)*direction
			if forward_gap > 0.0 and forward_gap < safe_gap+float(other["length"]):
				target_speed = minf(target_speed,float(other["speed"])*0.85)
				if forward_gap < safe_gap*0.55:
					target_speed = 0.0

		if absf(player_pos.x-lane_x) < 2.2:
			var player_gap := (player_pos.z-node.global_position.z)*direction
			if player_gap > 0.0 and player_gap < safe_gap+5.0:
				target_speed = 0.0

		var current_speed := move_toward(float(vehicle["speed"]),target_speed,(9.0 if target_speed > float(vehicle["speed"]) else 16.0)*delta)
		vehicle["speed"] = current_speed
		node.position.z += direction*current_speed*delta

		var relative_distance := (node.global_position.z-player_pos.z)*direction
		if relative_distance < -DESPAWN_RANGE_BEHIND:
			var ahead_distance := rng.randf_range(SAFE_SPAWN_DIST,SPAWN_RANGE_AHEAD)
			node.global_position.z = _spawn_z_for_player(player_pos.z,direction,ahead_distance)
			vehicle["speed"] = rng.randf_range(float(vehicle["min_speed"]),float(vehicle["max_speed"]))
		elif relative_distance > SPAWN_RANGE_AHEAD+40.0:
			# Recycle far-ahead traffic behind the player, on the correct side for its lane direction.
			node.global_position.z = player_pos.z - direction*rng.randf_range(DESPAWN_RANGE_BEHIND*0.55,DESPAWN_RANGE_BEHIND)

		var wheel_angle := float(vehicle["wheel_angle"])+current_speed/maxf(float(vehicle["wheel_radius"]),0.1)*delta
		vehicle["wheel_angle"] = wheel_angle
		for wheel in vehicle["wheels"]:
			if is_instance_valid(wheel):
				(wheel as Node3D).rotation.x = -wheel_angle
