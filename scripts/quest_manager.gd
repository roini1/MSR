extends Node3D

signal quest_updated
signal quest_completed(quest_id: String)

var cash_rp: int = 100000
var main_quests: Array[Dictionary] = []
var side_quests: Array[Dictionary] = []
var checkpoint_markers: Dictionary = {} # quest_id -> Node3D


func _ready() -> void:
	if has_node("/root/GameState"):
		cash_rp = int(get_node("/root/GameState").get("cash_rp"))

func accept_quest(q: Dictionary) -> void:
	var qid: String = str(q.get("id", ""))
	if qid == "":
		return
	for ex in main_quests + side_quests:
		if str(ex.get("id", "")) == qid:
			return

	var entry: Dictionary = q.duplicate()
	entry["done"] = false
	if str(q.get("type", "side")) == "main":
		main_quests.append(entry)
	else:
		side_quests.append(entry)

	_spawn_checkpoint(qid, q.get("target", Vector3.ZERO))
	quest_updated.emit()

func _spawn_checkpoint(qid: String, pos: Vector3) -> void:
	var beam: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 2.2
	cyl.bottom_radius = 2.2
	cyl.height = 18.0
	beam.mesh = cyl

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.90, 0.45, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 0.95, 0.45)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material_override = mat
	var marker_ground := pos.y
	var query := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 90.0, pos + Vector3.DOWN * 180.0)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var excluded: Array[RID] = []
	for vehicle in get_tree().get_nodes_in_group("player_vehicle"):
		if vehicle is CollisionObject3D:
			excluded.append((vehicle as CollisionObject3D).get_rid())
	var traffic_manager := get_node_or_null("/root/TrafficAI")
	if traffic_manager != null and "vehicles" in traffic_manager:
		for traffic_data in traffic_manager.get("vehicles"):
			var traffic_node: Node3D = traffic_data.get("node") as Node3D
			if traffic_node is CollisionObject3D and is_instance_valid(traffic_node):
				excluded.append((traffic_node as CollisionObject3D).get_rid())
	query.exclude = excluded
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		marker_ground = float(hit.position.y)
	beam.position = Vector3(pos.x, marker_ground + 9.0, pos.z)
	add_child(beam)
	checkpoint_markers[qid] = beam

func check_player_or_car_pos(world_pos: Vector3) -> void:
	for arr in [main_quests, side_quests]:
		for q in arr:
			if bool(q.get("done", false)):
				continue
			var target: Vector3 = q.get("target", Vector3.ZERO)
			if Vector2(world_pos.x, world_pos.z).distance_to(Vector2(target.x, target.z)) <= 12.0 and absf(world_pos.y - target.y) <= 8.0:
				q["done"] = true
				var reward := int(q.get("reward", 0))
				var quest_id := str(q.get("id", ""))
				var game_state := get_node_or_null("/root/GameState")
				if game_state != null and game_state.has_method("mark_quest_completed") and not bool(game_state.call("mark_quest_completed", quest_id)):
					reward = 0
				if reward > 0 and has_node("/root/GameState") and get_node("/root/GameState").has_method("add_cash"):
					get_node("/root/GameState").call("add_cash", reward)
					cash_rp = int(get_node("/root/GameState").get("cash_rp"))
				else:
					cash_rp += reward
				var qid: String = str(q.get("id", ""))
				if checkpoint_markers.has(qid):
					var m: Node3D = checkpoint_markers[qid] as Node3D
					if is_instance_valid(m):
						m.queue_free()
					checkpoint_markers.erase(qid)
				quest_completed.emit(qid)
				quest_updated.emit()
