extends Node3D
## MSR traffic director using the uploaded BUSSID vehicle packs.
## Each traffic instance keeps only one real vehicle model from the GLB pack,
## then normalises its measured bounds to a road-realistic length.

var max_vehicles: int = 16
var traffic_density: float = 1.0
var _base_vehicle_count: int = 13
var pedestrian_count: int = 8
const SPAWN_RANGE_AHEAD: float = 420.0
const DESPAWN_RANGE_BEHIND: float = 115.0
const SAFE_SPAWN_DIST: float = 140.0
const SANDBOX_SIGNAL_ZS: Array[float] = [800.0,350.0,-180.0,-700.0,-1250.0,-1600.0]

const PACK_1 := "res://assets/traffic/full_pack_traffic_bussid_part_1.glb"
const PACK_2 := "res://assets/traffic/pack_traffic_bussid_part_2.glb"
const BIKE_MODEL := "res://assets/traffic/low_poly_male_biker.glb"

const LANES: Array[Dictionary] = [
	{"x": -7.35, "dir": -1.0, "type": "motor"},
	{"x": -3.25, "dir": -1.0, "type": "mixed"},
	{"x":  3.25, "dir":  1.0, "type": "mixed"},
	{"x":  7.35, "dir":  1.0, "type": "motor"}
]

const SANDBOX_LANES: Array[Dictionary] = [
	{"x": -6.3, "dir": -1.0, "type": "motor"},
	{"x": -2.1, "dir": -1.0, "type": "mixed"},
	{"x":  2.1, "dir":  1.0, "type": "mixed"},
	{"x":  6.3, "dir":  1.0, "type": "motor"}
]

const PRESETS: Array[Dictionary] = [
	{"name":"Toyota Alphard","pack":1,"models":["Toyota Alphard"],"kind":"car","length":4.85,"min_spd":14.0,"max_spd":21.0,"gap":10.5,"weight":3.0,"wheel_radius":0.34},
	{"name":"Isuzu Trooper","pack":1,"models":["Isuzu Trooper"],"kind":"car","length":4.55,"min_spd":12.0,"max_spd":19.0,"gap":11.0,"weight":1.7,"wheel_radius":0.36},
	{"name":"Daihatsu Xenia","pack":1,"models":["Dihatsu Xenia"],"kind":"car","length":4.40,"min_spd":14.0,"max_spd":22.0,"gap":10.0,"weight":2.7,"wheel_radius":0.32},
	{"name":"Honda Civic","pack":1,"models":["Honda Civic Civillian"],"kind":"car","length":4.60,"min_spd":16.0,"max_spd":25.0,"gap":10.0,"weight":2.8,"wheel_radius":0.33},
	{"name":"Suzuki Carry Angkot","pack":1,"models":["Suzuki Carry Ankot"],"kind":"van","length":4.20,"min_spd":10.0,"max_spd":17.0,"gap":10.0,"weight":1.5,"wheel_radius":0.31},
	{"name":"Honda Civic Polisi","pack":1,"models":["Honda Civic Polisi"],"kind":"car","length":4.60,"min_spd":17.0,"max_spd":27.0,"gap":10.0,"weight":0.7,"wheel_radius":0.33},
	{"name":"Ambulans","pack":1,"models":["Ambulance"],"kind":"van","length":4.85,"min_spd":16.0,"max_spd":25.0,"gap":12.0,"weight":0.45,"wheel_radius":0.34},
	{"name":"Toyota Fortuner","pack":1,"models":["Toyota Fortuner"],"kind":"car","length":4.80,"min_spd":15.0,"max_spd":23.0,"gap":11.0,"weight":1.8,"wheel_radius":0.36},
	{"name":"Toyota Innova","pack":1,"models":["Toyota Innova"],"kind":"car","length":4.70,"min_spd":14.0,"max_spd":22.0,"gap":10.5,"weight":2.0,"wheel_radius":0.34},
	{"name":"Wuling EV","pack":1,"models":["Wuling EV"],"kind":"car","length":4.00,"min_spd":13.0,"max_spd":20.0,"gap":9.0,"weight":1.4,"wheel_radius":0.29},
	{"name":"Wuling EV Blue","pack":1,"models":["Wuling EV Bue"],"kind":"car","length":4.00,"min_spd":13.0,"max_spd":20.0,"gap":9.0,"weight":1.2,"wheel_radius":0.29},
	{"name":"Pickup","pack":1,"models":["Pickup"],"kind":"truck","length":5.20,"min_spd":11.0,"max_spd":18.0,"gap":13.0,"weight":1.0,"wheel_radius":0.37},

	{"name":"Tronton Kontainer","pack":2,"models":["Tronton","Container","banFL","banBR","banFR","banBL"],"kind":"truck","length":12.0,"min_spd":9.0,"max_spd":15.0,"gap":19.0,"weight":0.75,"wheel_radius":0.48},
	{"name":"Mitsubishi Colt Diesel Modif","pack":2,"models":["FR_002","FL_002","RR_001","RL_001","body","headLight_001","brake_001","seinL_001","seinR_001"],"kind":"truck","length":6.8,"min_spd":10.0,"max_spd":17.0,"gap":14.0,"weight":1.1,"wheel_radius":0.42},
	{"name":"Mitsubishi Colt Diesel Box","pack":2,"models":["FL_003","FR_003","RR_002","RL_002","headLight_002","brake_002","seinL_002","seinR_002","body_001"],"kind":"truck","length":6.8,"min_spd":10.0,"max_spd":17.0,"gap":14.0,"weight":1.0,"wheel_radius":0.42},
	{"name":"TransJakarta","pack":2,"models":["TransJakarta_Body","TransJakarta","TransJakarta_Wheel (1)","TransJakarta_Wheel (2)","TransJakarta_Wheel (3)","TransJakarta_Headlight","TransJakarta_TurnL","TransJakarta_TurnR","TransJakarta_Break","TransJakarta_Reverse"],"kind":"bus","length":11.5,"min_spd":10.0,"max_spd":17.0,"gap":18.0,"weight":0.75,"wheel_radius":0.45},
	{"name":"Jetbus SHD","pack":2,"models":["Body_012","banFL_008","banBR_007","banFR_008","banBL_007","HDTurnL_004","HDTurnL_005","HDTurnL_006"],"kind":"bus","length":12.0,"min_spd":11.0,"max_spd":18.0,"gap":19.0,"weight":0.75,"wheel_radius":0.47},
	{"name":"Jetbus HD","pack":2,"models":["Body_014","banFL_009","banBR_008","banFR_009","banBL_008"],"kind":"bus","length":12.0,"min_spd":11.0,"max_spd":18.0,"gap":19.0,"weight":0.6,"wheel_radius":0.47},
	{"name":"Jetbus Premium","pack":2,"models":["Body_016","banFL_010","banBR_009","banFR_010","banBL_009"],"kind":"bus","length":12.0,"min_spd":11.0,"max_spd":18.0,"gap":19.0,"weight":0.6,"wheel_radius":0.47},
	{"name":"Bus SHD Doa Mertua","pack":2,"models":["Body_018","banFL_011","banFR_011","banBL (1)_002","banBR (1)_002","banBR_010","banBL_010"],"kind":"bus","length":12.0,"min_spd":10.0,"max_spd":17.0,"gap":19.0,"weight":0.55,"wheel_radius":0.47},
	{"name":"Bus Jetbus 5","pack":2,"models":["Body_020","banFL_012","banFR_012","banBL (1)_003","banBR (1)_003","banBR_011","banBL_011"],"kind":"bus","length":12.0,"min_spd":10.0,"max_spd":17.0,"gap":19.0,"weight":0.55,"wheel_radius":0.47},
	{"name":"Motor Bebek","pack":3,"models":[],"keep_all":true,"kind":"motor","length":2.10,"min_spd":11.0,"max_spd":19.0,"gap":6.0,"weight":5.0,"wheel_radius":0.28}
]

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var vehicles: Array[Dictionary] = []
var player_car: Node3D = null
var _packed_models: Dictionary = {}
var _vehicle_templates: Dictionary = {}
var _model_cache_root: Node3D = null
var _traffic_clock: float = 0.0
var _traffic_initializing: bool = false


func _ready() -> void:
	# Traffic is a world service: keep it ticking even when a menu/UI pauses the scene tree.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	set_physics_process(false)
	rng.randomize()
	_model_cache_root = Node3D.new()
	_model_cache_root.name = "TrafficModelCache"
	add_child(_model_cache_root)


func start_traffic_for_player(target: Node3D = null) -> void:
	# Main calls this after the player car and world are ready.
	var resolved_player := target if target != null and is_instance_valid(target) else (get_tree().get_first_node_in_group("player_vehicle") as Node3D)
	if resolved_player == null:
		push_warning("[MSR Traffic] Player vehicle belum ditemukan; traffic belum dimulai.")
		return
	if not vehicles.is_empty():
		_clear_traffic()
	# _clear_traffic resets cached references, so assign the player afterwards.
	player_car = resolved_player
	_traffic_initializing = true
	set_process(true)
	call_deferred("_init_traffic")


func set_traffic_density(density: float) -> void:
	traffic_density = clampf(density, 0.3, 1.6)
	_apply_vehicle_count()


func _apply_vehicle_count() -> void:
	var desired_count := clampi(int(round(float(_base_vehicle_count) * traffic_density)), 2, 26)
	if desired_count == max_vehicles:
		return
	max_vehicles = desired_count
	if not vehicles.is_empty():
		_clear_traffic()
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if player_car != null:
			_traffic_initializing = true
			call_deferred("_init_traffic")


func set_quality_preset(preset: String) -> void:
	traffic_density = GraphicsManager.load_saved_traffic_density()
	var desired_count := 13
	match preset:
		"potato":
			desired_count = 6
			pedestrian_count = 3
		"low":
			desired_count = 9
			pedestrian_count = 5
		"high":
			desired_count = 16
			pedestrian_count = 8
		"extreme":
			desired_count = 18
			pedestrian_count = 8
		_:
			desired_count = 13
			pedestrian_count = 7
	_base_vehicle_count = desired_count
	_apply_vehicle_count()


func start_for_player(player: Node3D) -> void:
	# Single idempotent entry point; Main may call this from multiple startup paths.
	if player == null or not is_instance_valid(player):
		push_warning("[MSR Traffic] player vehicle belum tersedia.")
		return
	player_car = player
	if _traffic_initializing or not vehicles.is_empty():
		return
	_traffic_initializing = true
	call_deferred("_init_traffic")


func _init_traffic() -> void:
	_traffic_clock = 0.0
	# Keep the explicitly supplied player reference. Group lookup can race scene startup.
	if player_car == null or not is_instance_valid(player_car) or not player_car.is_inside_tree():
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
	if player_car == null:
		_traffic_initializing = false
		push_warning("[MSR Traffic] init dibatalkan: player vehicle tidak ditemukan.")
		return
	# Never discard the tracking array while leaving old spawned nodes in the scene.
	_clear_spawned_vehicle_nodes()
	vehicles.clear()
	for i in range(max_vehicles):
		var vehicle := _spawn_vehicle(i)
		vehicles.append(vehicle)
	_traffic_initializing = false
	set_physics_process(true)
	var variety: Array[String] = []
	for v in vehicles:
		var label := "%s(pack%d)" % [str(v.get("preset_name", "?")), int(v.get("pack", 0))]
		if not variety.has(label):
			variety.append(label)
	print("[MSR Traffic] initialized ", vehicles.size(), " vehicles; player=", player_car.name, "; BUSSID variety: ", ", ".join(variety))


func _clear_spawned_vehicle_nodes() -> void:
	for child in get_children():
		if child is Node3D and str(child.name).begins_with("Traffic_"):
			# Free synchronously: queue_free() left same-named orphans that the
			# next clear could no longer match by name.
			remove_child(child)
			child.free()


func _clear_traffic() -> void:
	_clear_spawned_vehicle_nodes()
	vehicles.clear()

	if _model_cache_root != null and is_instance_valid(_model_cache_root):
		for cached_node in _model_cache_root.get_children():
			cached_node.queue_free()
	_vehicle_templates.clear()
	_packed_models.clear()
	player_car = null
	_traffic_initializing = false


func _get_pack_path(pack_id: int) -> String:
	match pack_id:
		1:
			return PACK_1
		2:
			return PACK_2
		3:
			return BIKE_MODEL
	return ""


func _get_pack_resource(path: String) -> PackedScene:
	if _packed_models.has(path):
		return _packed_models[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed != null:
		_packed_models[path] = packed
	return packed


func _find_named_node(parent: Node, wanted_name: String) -> Node:
	if parent.name == wanted_name:
		return parent
	for child in parent.get_children():
		var found := _find_named_node(child, wanted_name)
		if found != null:
			return found
	return null


func _prune_to_named_parts(node: Node, keep_names: Array) -> bool:
	if keep_names.has(str(node.name)):
		return true

	var contains_requested_part := false
	for child in node.get_children():
		if _prune_to_named_parts(child, keep_names):
			contains_requested_part = true
		else:
			node.remove_child(child)
			child.free()
	return contains_requested_part


func _collect_vehicle_meshes(node: Node, output: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		output.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_vehicle_meshes(child, output)


func _collect_wheel_nodes(node: Node, output: Array[Node3D]) -> void:
	for child in node.get_children():
		if child is Node3D:
			var low := str(child.name).to_lower()
			if "ban" in low or "wheel" in low or "tire" in low or "tyre" in low or low.begins_with("fr_") or low.begins_with("fl_") or low.begins_with("rr_") or low.begins_with("rl_"):
				output.append(child as Node3D)
			else:
				_collect_wheel_nodes(child, output)


func _normalise_vehicle_model(model_root: Node3D, target_length: float, front_yaw_offset: float = 0.0) -> float:
	var meshes: Array[MeshInstance3D] = []
	_collect_vehicle_meshes(model_root, meshes)
	if meshes.is_empty():
		return 1.0

	var inverse := model_root.global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	for mi in meshes:
		var local_bounds: AABB = (inverse * mi.global_transform) * mi.mesh.get_aabb()
		bounds = local_bounds if first else bounds.merge(local_bounds)
		first = false
	if first:
		return 1.0

	var horizontal_length := maxf(bounds.size.x, bounds.size.z)
	if horizontal_length <= 0.001:
		return 1.0
	var model_scale := clampf(target_length / horizontal_length, 0.005, 100.0)

	var yaw := PI if bounds.size.z >= bounds.size.x else PI * 0.5
	yaw += front_yaw_offset
	var centre := bounds.get_center()
	var rotated_center := Basis(Vector3.UP, yaw) * Vector3(centre.x * model_scale, 0.0, centre.z * model_scale)
	model_root.rotation = Vector3(0.0, yaw, 0.0)
	model_root.scale = Vector3.ONE * model_scale
	model_root.position = Vector3(-rotated_center.x, -bounds.position.y * model_scale, -rotated_center.z)
	return model_scale


func _get_vehicle_template(preset: Dictionary) -> Node3D:
	var template_key := str(preset["name"])
	if _vehicle_templates.has(template_key):
		var cached := _vehicle_templates[template_key] as Node3D
		return cached if is_instance_valid(cached) else null

	var pack_path := _get_pack_path(int(preset["pack"]))
	var packed := _get_pack_resource(pack_path)
	if packed == null or _model_cache_root == null:
		return null

	var template := packed.instantiate() as Node3D
	if template == null:
		return null
	_model_cache_root.add_child(template)

	if not bool(preset.get("keep_all", false)):
		var model_root := _find_named_node(template, "RootNode")
		if model_root == null:
			model_root = _find_named_node(template, "GLTF_SceneRootNode")
		if model_root == null:
			model_root = template
		var keep_names: Array = preset.get("models", [])
		if not _prune_to_named_parts(model_root, keep_names):
			_model_cache_root.remove_child(template)
			template.free()
			return null

	_normalise_vehicle_model(template, float(preset["length"]))
	template.visible = false
	_vehicle_templates[template_key] = template
	return template


func _load_preset_model(vehicle_root: Node3D, preset: Dictionary) -> Array[Node3D]:
	var template := _get_vehicle_template(preset)
	if template == null:
		return []

	# The template is a pruned GLB scene instance. duplicate() with the default
	# DUPLICATE_USE_INSTANTIATION flag re-instantiates the original scene and
	# resurrects every pruned vehicle, so copy the pruned tree as-is instead.
	var instance := template.duplicate(Node.DUPLICATE_SIGNALS | Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS) as Node3D
	if instance == null:
		return []
	vehicle_root.add_child(instance)
	instance.visible = true
	var wheels: Array[Node3D] = []
	_collect_wheel_nodes(instance, wheels)
	return wheels


func _pick_preset(lane_type: String, slot: int = 0) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var total_weight := 0.0
	for preset in PRESETS:
		var kind := str(preset["kind"])
		if lane_type == "motor" and kind != "motor":
			continue
		if lane_type == "heavy" and kind != "bus" and kind != "truck":
			continue
		# Guarantee BUSSID pack-2 variety: every third mixed-lane slot is
		# a bus/truck, otherwise weighted random almost never shows them
		# next to the dominant cars and motorcycles.
		if lane_type == "mixed" and slot % 3 == 2 and kind != "bus" and kind != "truck":
			continue
		if lane_type == "mixed" and slot % 3 != 2 and kind == "motor":
			continue
		var weight := float(preset.get("weight", 1.0))
		total_weight += weight
		candidates.append({"preset":preset,"weight":weight})
	if candidates.is_empty():
		return PRESETS[rng.randi_range(0, PRESETS.size()-1)]

	var roll := rng.randf() * total_weight
	for candidate in candidates:
		roll -= float(candidate["weight"])
		if roll <= 0.0:
			return candidate["preset"]
	return candidates.back()["preset"]


func _get_lane_for_index(idx: int) -> Dictionary:
	var sandbox := false
	if has_node("/root/GameState"):
		var mode := str(get_node("/root/GameState").get("selected_mode")).to_lower()
		sandbox = "sandbox" in mode or "madura" in mode
	if sandbox:
		return SANDBOX_LANES[idx % SANDBOX_LANES.size()]
	return LANES[idx % LANES.size()]


func _is_lane_clear(lane_x: float, test_z: float, ignore_node: Node3D, min_gap: float = 28.0) -> bool:
	for other in vehicles:
		var n: Node3D = other["node"]
		if n == ignore_node or not is_instance_valid(n) or not n.is_inside_tree():
			continue
		if absf(n.global_position.x - lane_x) < 2.2 and absf(n.global_position.z - test_z) < min_gap:
			return false
	return true


func _spawn_vehicle(idx: int) -> Dictionary:
	var lane: Dictionary = _get_lane_for_index(idx)
	var lane_count_early := SANDBOX_LANES.size() if _is_sandbox_mode() else LANES.size()
	var preset: Dictionary = _pick_preset(str(lane["type"]), int(idx / max(1, lane_count_early)))
	var root := AnimatableBody3D.new()
	root.name = "Traffic_%s_%02d" % [str(preset["name"]).replace(" ","_"),idx]
	# Traffic is driven from _process. With sync_to_physics enabled the physics
	# body stays at the origin and overwrites every _process transform, which
	# left all traffic frozen at (0,0,0); keep the body following the node.
	root.sync_to_physics = false
	add_child(root)

	var wheels := _load_preset_model(root,preset)
	var loaded_meshes: Array[MeshInstance3D] = []
	_collect_vehicle_meshes(root,loaded_meshes)
	if loaded_meshes.is_empty():
		_build_fallback(root,preset)
	_add_traffic_collision(root,preset)
	_add_traffic_lamps(root,preset)
	if str(preset["kind"]) == "motor":
		# Biker GLB tires are tiny/dark and read as missing; add clearly
		# visible wheels that touch the road and spin with traffic.
		var tire_mat := StandardMaterial3D.new()
		tire_mat.albedo_color = Color(0.05, 0.05, 0.06)
		tire_mat.roughness = 0.92
		for wheel_z in [-0.72, 0.72]:
			var wheel := MeshInstance3D.new()
			wheel.name = "MotorWheel"
			var torus := TorusMesh.new()
			torus.inner_radius = 0.19
			torus.outer_radius = 0.30
			torus.rings = 12
			torus.ring_segments = 8
			wheel.mesh = torus
			wheel.material_override = tire_mat
			wheel.position = Vector3(0.0, 0.30, wheel_z)
			wheel.rotation_degrees.y = 90.0
			root.add_child(wheel)
			wheels.append(wheel)

	var direction := float(lane["dir"])
	var player_z := player_car.global_position.z if player_car != null and is_instance_valid(player_car) else 0.0
	# Distribute initial traffic evenly along each lane. Random distances caused
	# several long buses to overlap at spawn and form a permanent-looking queue.
	var lane_count := SANDBOX_LANES.size() if _is_sandbox_mode() else LANES.size()
	var lane_slot := int(idx / max(1,lane_count))
	# Initial distribution starts inside visible range so BUSSID traffic
	# is alive from the first seconds; recycle still spawns far ahead.
	var spawn_dist := clampf(52.0 + float(lane_slot) * 52.0 + rng.randf_range(-6.0,6.0), 45.0, SPAWN_RANGE_AHEAD)
	var spawn_z := _spawn_z_for_player(player_z,direction,spawn_dist)
	# Never spawn on top of a vehicle that is already tracked in this lane.
	var spawn_tries := 0
	while not _is_lane_clear(float(lane["x"]), spawn_z, root, maxf(30.0, float(preset["length"]) + 18.0)) and spawn_tries < 8:
		spawn_z += _player_forward_sign() * 34.0
		spawn_tries += 1
	var road_y := _get_road_surface_y(spawn_z)
	root.position = Vector3(float(lane["x"]),road_y,spawn_z)
	root.rotation.y = 0.0 if direction < 0.0 else PI

	var cruise := rng.randf_range(float(preset["min_spd"]),float(preset["max_spd"]))
	return {
		"node":root,"kind":preset["kind"],"preset_name":str(preset["name"]),"pack":int(preset["pack"]),"lane_x":float(lane["x"]),
		"dir":direction,"cruise_speed":cruise,"speed":cruise,
		"gap":float(preset["gap"]),"length":float(preset["length"]),
		"min_speed":float(preset["min_spd"]),"max_speed":float(preset["max_spd"]),
		"wheels":wheels,"wheel_radius":float(preset["wheel_radius"]),
		"wheel_angle":0.0,
		"speed_phase":rng.randf_range(0.0,TAU),
		"speed_variation":rng.randf_range(0.025,0.065),
		"ride_phase":rng.randf_range(0.0,TAU),
		"target_lane_x":float(lane["x"]),
		"road_y":road_y,
		"lane_change_cooldown":rng.randf_range(4.0,10.0),
		"stuck_timer":0.0
	}


func _try_lane_change(vehicle: Dictionary, current_node: Node3D, player_pos: Vector3) -> bool:
	var direction := float(vehicle["dir"])
	var current_lane_x := float(vehicle["lane_x"])
	var candidate_lanes: Array = SANDBOX_LANES if _is_sandbox_mode() else LANES
	for lane in candidate_lanes:
		if absf(float(lane["dir"]) - direction) > 0.01:
			continue
		var candidate_x := float(lane["x"])
		if absf(candidate_x - current_lane_x) < 2.0:
			continue
		# Cars/trucks never enter the dedicated motorcycle lane.
		if str(lane.get("type", "mixed")) == "motor" and str(vehicle["kind"]) != "motor":
			continue
		var safe := true
		if absf(player_pos.x-candidate_x) < 1.8 and absf(player_pos.z-current_node.global_position.z) < 34.0:
			safe = false
		for other in vehicles:
			var other_node: Node3D = other["node"]
			if other_node == current_node or not is_instance_valid(other_node) or not other_node.is_inside_tree():
				continue
			var other_current_x := other_node.global_position.x
			var other_target_x := float(other.get("target_lane_x",other["lane_x"]))
			var occupies_candidate := absf(other_current_x-candidate_x) < 1.65 or absf(other_target_x-candidate_x) < 1.65
			if occupies_candidate and absf(other_node.global_position.z-current_node.global_position.z) < 38.0:
				safe = false
				break
		if safe:
			vehicle["target_lane_x"] = candidate_x
			vehicle["lane_change_cooldown"] = rng.randf_range(8.0, 13.0)
			return true
	return false


func _is_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var mode := str(get_node("/root/GameState").get("selected_mode")).to_lower()
		return "sandbox" in mode or "madura" in mode
	return false


func _has_authored_lamps(root: Node3D) -> bool:
	for child in root.find_children("*", "MeshInstance3D", true, false):
		var low := str(child.name).to_lower()
		if "headlight" in low or "trafficlight" in low or "lamp" in low or "brake" in low or "break" in low:
			return true
	return false


func _add_traffic_lamps(root: Node3D, preset: Dictionary) -> void:
	# Authored BUSSID lamps + procedural emissive boxes read as four
	# headlights; only add boxes when the model has no lamps of its own.
	if _has_authored_lamps(root):
		return
	# Night traffic needs visible head/tail lamps. Emissive boxes give the
	# glow/bloom read without paying for a SpotLight per vehicle on mobile.
	# Local front is -Z (spawn yaw flips the root for +Z travel).
	var kind := str(preset["kind"])
	var length := float(preset["length"])
	var half_width := 0.42 if kind == "motor" else (0.95 if kind == "bus" or kind == "truck" else 0.68)
	var lamp_y := 0.95 if kind == "bus" or kind == "truck" else 0.68
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.92, 0.72)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.86, 0.55)
	head_mat.emission_energy_multiplier = 4.5
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(0.72, 0.05, 0.05)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.06, 0.04)
	tail_mat.emission_energy_multiplier = 3.2
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.34, 0.16, 0.07)
	for side in [-1.0, 1.0]:
		var head := MeshInstance3D.new()
		head.name = "TrafficHeadlamp"
		head.mesh = lamp_mesh
		head.material_override = head_mat
		head.position = Vector3(side * half_width, lamp_y, -length * 0.5 - 0.02)
		head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(head)
		var tail := MeshInstance3D.new()
		tail.name = "TrafficTaillamp"
		tail.mesh = lamp_mesh
		tail.material_override = tail_mat
		tail.position = Vector3(side * half_width, lamp_y + 0.08, length * 0.5 + 0.02)
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(tail)


func _build_fallback(root: Node3D, preset: Dictionary) -> void:
	var body := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	var kind := str(preset["kind"])
	mesh.size = Vector3(1.8,1.55,float(preset["length"])*0.92)
	body.mesh = mesh
	body.position.y = 0.9
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.46,0.48,0.52)
	material.roughness = 0.4
	body.material_override = material
	root.add_child(body)


func _get_sandbox_signal_green(direction: float) -> bool:
	var phase := fposmod(_traffic_clock,24.0)
	if direction < 0.0:
		return phase < 10.0
	return phase >= 12.0 and phase < 22.0


func _is_approaching_red_sandbox_signal(node: Node3D, direction: float) -> bool:
	if not _is_sandbox_mode() or absf(float(node.position.x)) > 6.0:
		return false
	if _get_sandbox_signal_green(direction):
		return false
	for crossing_z in SANDBOX_SIGNAL_ZS:
		var distance_ahead := (crossing_z - node.global_position.z) * direction
		if distance_ahead > 0.0 and distance_ahead < 18.0:
			return true
	return false


func _get_sandbox_signal_speed_cap(node: Node3D, direction: float) -> float:
	if not _is_sandbox_mode() or absf(float(node.position.x)) > 6.0:
		return INF
	var speed_cap := INF
	for crossing_z in SANDBOX_SIGNAL_ZS:
		var distance_ahead := (crossing_z - node.global_position.z) * direction
		if distance_ahead > 0.0 and distance_ahead < 18.0:
			if not _get_sandbox_signal_green(direction):
				var remaining := clampf((distance_ahead - 2.5) / 15.5,0.0,1.0)
				speed_cap = minf(speed_cap,float(remaining)*18.0)
	return speed_cap


func _get_road_surface_y(world_z: float) -> float:
	if _is_sandbox_mode():
		return 0.045
	# Keep traffic height in sync with SuramaduBuilder's actual 5,438m profile.
	# Previous pylon/deck coordinates were stale, putting bridge traffic at the
	# wrong elevation on both approaches and near the cable-stayed span.
	const START_Z := 300.0
	const SURABAYA_CAUSEWAY_END := -1158.0
	const SURABAYA_APPROACH_END := -1830.0
	const MAIN_BRIDGE_END := -2648.0
	const MADURA_APPROACH_END := -3320.0
	if world_z >= SURABAYA_CAUSEWAY_END:
		return 6.045
	if world_z >= SURABAYA_APPROACH_END:
		return lerpf(6.045, 35.045, inverse_lerp(SURABAYA_CAUSEWAY_END, SURABAYA_APPROACH_END, world_z))
	if world_z >= MAIN_BRIDGE_END:
		return 35.045
	if world_z >= MADURA_APPROACH_END:
		return lerpf(35.045, 6.045, inverse_lerp(MAIN_BRIDGE_END, MADURA_APPROACH_END, world_z))
	return 6.045


func _add_traffic_collision(root: AnimatableBody3D, preset: Dictionary) -> void:
	var kind := str(preset["kind"])
	var vehicle_length := float(preset["length"])
	var width := 1.9
	var height := 1.55
	match kind:
		"motor":
			width = 0.86
			height = 1.55
		"van":
			width = 1.92
			height = 2.05
		"truck":
			width = 2.55 if vehicle_length > 8.0 else 2.05
			height = 3.75 if vehicle_length > 8.0 else 2.15
		"bus":
			width = 2.55
			height = 3.55

	var collision := CollisionShape3D.new()
	collision.name = "TrafficCollision"
	var box := BoxShape3D.new()
	box.size = Vector3(width, height, vehicle_length * 0.92)
	collision.shape = box
	collision.position.y = height * 0.5
	root.add_child(collision)


func _player_forward_sign() -> float:
	if player_car != null and is_instance_valid(player_car):
		var forward_z := -player_car.global_transform.basis.z.z
		if absf(forward_z) > 0.2:
			return signf(forward_z)
	return -1.0


func _spawn_z_for_player(player_z: float, _direction: float, ahead_distance: float) -> float:
	# Always spawn ahead of the player (in the direction they face), for both
	# same-direction and oncoming traffic. Spawning oncoming vehicles behind
	# the player made them teleport into view in front of the car.
	return player_z + _player_forward_sign() * ahead_distance


# Traffic visuals are transform-driven. Run on the render process so every
# frame updates AnimatableBody3D transforms consistently on mobile.
func _process(delta: float) -> void:
	if player_car == null or not is_instance_valid(player_car):
		player_car = get_tree().get_first_node_in_group("player_vehicle") as Node3D
		if player_car == null:
			if not vehicles.is_empty():
				_clear_traffic()
			return
		if vehicles.is_empty():
			if not _traffic_initializing:
				_traffic_initializing = true
				call_deferred("_init_traffic")
			return
	if vehicles.is_empty():
		return

	_traffic_clock += delta
	if not is_instance_valid(player_car) or not player_car.is_inside_tree():
		return
	var player_pos := player_car.global_position
	var recycles_this_frame := 0
	for vehicle in vehicles:
		var node: Node3D = vehicle["node"]
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var direction := float(vehicle["dir"])
		var lane_x := float(vehicle["lane_x"])
		var phase := float(vehicle["speed_phase"])
		var variation := float(vehicle["speed_variation"])
		var target_speed := float(vehicle["cruise_speed"]) * (1.0 + sin(_traffic_clock * 0.42 + phase) * variation)
		var safe_gap := float(vehicle["gap"])
		var blocked := false

		for other in vehicles:
			if other["node"] == node:
				continue
			if float(other["dir"]) != direction:
				continue
			var other_node: Node3D = other["node"]
			if not is_instance_valid(other_node) or not other_node.is_inside_tree():
				continue
			if absf(other_node.global_position.x-node.global_position.x) > 2.6:
				continue
			var forward_gap := (other_node.global_position.z-node.global_position.z)*direction
			# Bumper-to-bumper gap, not centre-to-centre: with centre
			# distance a 12 m bus follower overlapped its leader by metres.
			var bumper_gap := forward_gap - (float(vehicle["length"]) + float(other["length"])) * 0.5
			var desired_gap := maxf(2.5, float(vehicle["speed"]) * 0.55)
			if bumper_gap > -1.0 and bumper_gap < desired_gap + safe_gap:
				blocked = true
				var gap_factor := clampf((bumper_gap - desired_gap) / maxf(safe_gap, 1.0), 0.0, 1.0)
				var following_speed := float(other["speed"]) * 0.92
				target_speed = minf(target_speed, lerpf(following_speed, target_speed, gap_factor))
				if bumper_gap < desired_gap:
					target_speed = minf(target_speed, following_speed)

		# Keep ambient traffic flowing. The sandbox signal props remain visual;
		# their old stop logic could freeze every spawned car at the same crossing.
		var red_signal_ahead := false

		if absf(player_pos.x-node.global_position.x) < 2.0:
			var player_gap := (player_pos.z-node.global_position.z)*direction
			if player_gap > 0.0 and player_gap < safe_gap+5.0:
				target_speed = 0.0
				blocked = true

		vehicle["lane_change_cooldown"] = maxf(0.0,float(vehicle["lane_change_cooldown"])-delta)
		if not red_signal_ahead and target_speed < float(vehicle["cruise_speed"])*0.72 and float(vehicle["lane_change_cooldown"]) <= 0.0:
			_try_lane_change(vehicle,node,player_pos)

		var target_lane_x := float(vehicle["target_lane_x"])
		if absf(target_lane_x-lane_x) > 0.1:
			# Never override a full stop for the player/queue ahead.
			if target_speed > 0.0:
				target_speed = maxf(target_speed,float(vehicle["cruise_speed"])*0.92)
			node.position.x = move_toward(node.position.x,target_lane_x,2.2*delta)
			if absf(node.position.x-target_lane_x) < 0.08:
				vehicle["lane_x"] = target_lane_x

		# Ambient traffic must not settle at zero speed. A blocked vehicle first
		# attempts a safe lane change; otherwise it keeps a crawl to avoid deadlock.
		if target_speed > 0.0 and not blocked:
			# Anti-deadlock crawl only when nothing is actually ahead;
			# crawling into a stopped leader caused queue collisions.
			target_speed = maxf(target_speed, minf(4.0, float(vehicle["min_speed"]) * 0.45))
		var current_speed := move_toward(float(vehicle["speed"]),target_speed,(8.0 if target_speed>float(vehicle["speed"]) else 15.0)*delta)
		vehicle["speed"] = current_speed
		var previous_z := node.global_position.z
		node.global_position.z += direction*current_speed*delta

		var stuck_timer := float(vehicle.get("stuck_timer",0.0))
		if current_speed < 0.45 and absf(node.global_position.z-previous_z) < 0.025:
			stuck_timer += delta
		else:
			stuck_timer = 0.0
		if stuck_timer >= 6.0:
			var recovery_z := node.global_position.z + direction * 8.0
			var blocked_ahead := false
			for other in vehicles:
				if other["node"] == node or float(other["dir"]) != direction:
					continue
				var other_node := other["node"] as Node3D
				if not is_instance_valid(other_node) or not other_node.is_inside_tree() or absf(other_node.global_position.x-node.global_position.x) > 1.8:
					continue
				var gap_to_other := (other_node.global_position.z-recovery_z)*direction
				if gap_to_other > -2.0 and gap_to_other < 16.0:
					blocked_ahead = true
					break
			if absf(player_pos.x-node.global_position.x) < 2.0 and absf(player_pos.z-recovery_z) < 6.0:
				blocked_ahead = true
			if not blocked_ahead:
				node.global_position.z = recovery_z
				vehicle["speed"] = maxf(float(vehicle["speed"]),4.0)
				stuck_timer = 0.0
			else:
				stuck_timer = 3.0
		vehicle["stuck_timer"] = stuck_timer

		# Despawn is measured along the PLAYER's facing, matching spawn.
		# Using the vehicle's own direction recycled oncoming traffic
		# every frame until it rolled a short spawn distance.
		var ahead_distance := (node.global_position.z-player_pos.z) * _player_forward_sign()
		if (ahead_distance < -DESPAWN_RANGE_BEHIND or ahead_distance > SPAWN_RANGE_AHEAD+45.0) and recycles_this_frame < 2:
			recycles_this_frame += 1
			# Recycle far ahead of the player with a lane-clear check; never
			# pop in close in front of the car.
			var distance := rng.randf_range(SAFE_SPAWN_DIST, SPAWN_RANGE_AHEAD)
			var new_z := _spawn_z_for_player(player_pos.z, direction, distance)
			var tries := 0
			while not _is_lane_clear(lane_x, new_z, node, maxf(28.0, float(vehicle["length"]) + 16.0)) and tries < 8:
				new_z += _player_forward_sign() * 30.0
				tries += 1
			node.global_position.z = new_z
			vehicle["speed"] = rng.randf_range(float(vehicle["min_speed"]), float(vehicle["max_speed"]))

		var ride_phase := _traffic_clock * (1.8 + current_speed * 0.035) + float(vehicle["ride_phase"])
		# Deck height changes along the bridge approaches; recompute every
		# frame or traffic floats/sinks by metres on the ramps.
		vehicle["road_y"] = _get_road_surface_y(node.global_position.z)
		node.position.y = float(vehicle["road_y"]) + sin(ride_phase) * 0.008
		node.rotation.z = sin(ride_phase * 0.72) * 0.0018
		var wheel_delta := current_speed/maxf(float(vehicle["wheel_radius"]),0.1)*delta
		vehicle["wheel_angle"] = fposmod(float(vehicle["wheel_angle"])+wheel_delta,TAU)
		for wheel in vehicle["wheels"]:
			if is_instance_valid(wheel):
				(wheel as Node3D).rotate_object_local(Vector3.RIGHT,-wheel_delta)
