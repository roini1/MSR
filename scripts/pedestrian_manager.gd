extends Node3D
## Low-cost roadside crowd. Pedestrians follow the nearest Sandbox road or Suramadu deck.
## Character meshes are shared by material and kept intentionally lightweight for Android.

const CROWD_SIZE := 8
const RECYCLE_DISTANCE := 105.0
const SANDBOX_ROAD_HALF_WIDTH := 9.0
const SANDBOX_ROADS_Z: Array[float] = [800.0, 350.0, -180.0, -700.0, -1250.0, -1600.0]
const SANDBOX_ROADS_X: Array[float] = [-280.0, 0.0, 280.0]

var rng := RandomNumberGenerator.new()
var player: Node3D
var pedestrians: Array[Dictionary] = []
var sandbox_mode := false


func _ready() -> void:
	rng.randomize()
	if has_node("/root/GameState"):
		var mode := str(get_node("/root/GameState").get("selected_mode")).to_lower()
		sandbox_mode = "sandbox" in mode or "madura" in mode
	call_deferred("_spawn_crowd")


func _find_player() -> Node3D:
	# Follow the on-foot character when active; otherwise follow the car.
	for candidate in get_tree().get_nodes_in_group("player_character"):
		if candidate is Node3D and bool(candidate.get("is_active")):
			return candidate as Node3D
	var vehicle := get_tree().get_first_node_in_group("player_vehicle") as Node3D
	if vehicle != null:
		return vehicle
	return get_tree().get_first_node_in_group("player_character") as Node3D


func _spawn_crowd() -> void:
	player = _find_player()
	if player == null:
		return
	var crowd_count := CROWD_SIZE
	var traffic_manager := get_node_or_null("/root/TrafficAI")
	if traffic_manager != null and "pedestrian_count" in traffic_manager:
		crowd_count = clampi(int(traffic_manager.get("pedestrian_count")), 0, CROWD_SIZE)
	for i in range(crowd_count):
		var person := _create_person(i)
		add_child(person["root"])
		_place_person(person, true)
		pedestrians.append(person)


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	return material


func _create_person(index: int) -> Dictionary:
	var root := Node3D.new()
	root.name = "AmbientPedestrian_%02d" % index
	root.add_to_group("ambient_pedestrians")
	var palette := [
		Color(0.12,0.24,0.52), Color(0.68,0.18,0.12),
		Color(0.16,0.38,0.22), Color(0.68,0.48,0.18),
		Color(0.16,0.42,0.48), Color(0.42,0.20,0.48),
		Color(0.72,0.70,0.62), Color(0.12,0.14,0.18)
	]
	var shirt := _make_material(palette[index % palette.size()])
	var pants_palette := [Color(0.10,0.12,0.16), Color(0.23,0.18,0.13), Color(0.16,0.22,0.30), Color(0.32,0.26,0.20)]
	var pants := _make_material(pants_palette[index % pants_palette.size()])
	# Diverse Indonesian skin tones; generic reference, no real identity.
	var skin_tones := [Color(0.72,0.52,0.38), Color(0.62,0.43,0.31), Color(0.52,0.35,0.25), Color(0.42,0.28,0.20), Color(0.78,0.58,0.44)]
	var skin := _make_material(skin_tones[index % skin_tones.size()])
	var hair := _make_material(Color(0.07,0.055,0.045))
	# Realistic adult proportion variation.
	root.scale = Vector3(rng.randf_range(0.92, 1.08), rng.randf_range(0.93, 1.05), rng.randf_range(0.92, 1.08))

	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.19
	torso_mesh.height = 0.62
	torso_mesh.radial_segments = 8
	torso_mesh.rings = 4
	torso.mesh = torso_mesh
	torso.position.y = 1.12
	torso.material_override = shirt
	root.add_child(torso)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.135
	head_mesh.height = 0.27
	head_mesh.radial_segments = 8
	head_mesh.rings = 5
	head.mesh = head_mesh
	head.position.y = 1.57
	head.material_override = skin
	root.add_child(head)

	var hair_mesh := MeshInstance3D.new()
	var hair_shape := SphereMesh.new()
	hair_shape.radius = 0.139
	hair_shape.height = 0.15
	hair_shape.radial_segments = 8
	hair_shape.rings = 4
	hair_mesh.mesh = hair_shape
	hair_mesh.position = Vector3(0,1.64,0)
	hair_mesh.material_override = hair
	root.add_child(hair_mesh)
	# Head-covering variety: hijab, peci, or plain hair.
	var covering := index % 4
	if covering == 1:
		var hijab := MeshInstance3D.new()
		var hijab_shape := SphereMesh.new()
		hijab_shape.radius = 0.165
		hijab_shape.height = 0.42
		hijab_shape.radial_segments = 10
		hijab_shape.rings = 6
		hijab.mesh = hijab_shape
		hijab.position = Vector3(0, 1.52, 0.015)
		hijab.material_override = _make_material([Color(0.55,0.20,0.28), Color(0.20,0.32,0.55), Color(0.75,0.68,0.58), Color(0.25,0.45,0.35)][index % 4])
		root.add_child(hijab)
	elif covering == 2:
		var peci := MeshInstance3D.new()
		var peci_shape := CylinderMesh.new()
		peci_shape.top_radius = 0.125
		peci_shape.bottom_radius = 0.135
		peci_shape.height = 0.09
		peci_shape.radial_segments = 12
		peci.mesh = peci_shape
		peci.position = Vector3(0, 1.70, 0)
		peci.material_override = _make_material(Color(0.05,0.05,0.06))
		root.add_child(peci)

	var arms: Array[Node3D] = []
	for side in [-1.0,1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side*0.23,1.32,0)
		root.add_child(arm)
		var arm_mesh := MeshInstance3D.new()
		var arm_shape := CapsuleMesh.new()
		arm_shape.radius = 0.055
		arm_shape.height = 0.48
		arm_shape.radial_segments = 6
		arm_mesh.mesh = arm_shape
		arm_mesh.position.y = -0.22
		arm_mesh.material_override = shirt
		arm.add_child(arm_mesh)
		arms.append(arm)

	var legs: Array[Node3D] = []
	for side in [-1.0,1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side*0.105,0.82,0)
		root.add_child(leg)
		var leg_mesh := MeshInstance3D.new()
		var leg_shape := CapsuleMesh.new()
		leg_shape.radius = 0.075
		leg_shape.height = 0.68
		leg_shape.radial_segments = 6
		leg_mesh.mesh = leg_shape
		leg_mesh.position.y = -0.34
		leg_mesh.material_override = pants
		leg.add_child(leg_mesh)
		legs.append(leg)

	# Sarung / long skirt on some walkers, batik band on the torso.
	if index % 3 == 0:
		var sarung := MeshInstance3D.new()
		var sarung_shape := CylinderMesh.new()
		sarung_shape.top_radius = 0.20
		sarung_shape.bottom_radius = 0.27
		sarung_shape.height = 0.78
		sarung_shape.radial_segments = 10
		sarung.mesh = sarung_shape
		sarung.position.y = 0.48
		sarung.material_override = _make_material([Color(0.45,0.16,0.20), Color(0.14,0.30,0.42), Color(0.30,0.42,0.22)][index % 3])
		root.add_child(sarung)
	if index % 2 == 0:
		var band := MeshInstance3D.new()
		var band_shape := CylinderMesh.new()
		band_shape.top_radius = 0.205
		band_shape.bottom_radius = 0.215
		band_shape.height = 0.16
		band_shape.radial_segments = 10
		band.mesh = band_shape
		band.position.y = 1.02
		band.material_override = _make_material(Color(0.55,0.36,0.16))
		root.add_child(band)
	# Sandals/shoes at the feet.
	for side in [-1.0, 1.0]:
		var foot := MeshInstance3D.new()
		var foot_shape := BoxMesh.new()
		foot_shape.size = Vector3(0.09, 0.035, 0.24)
		foot.mesh = foot_shape
		foot.position = Vector3(side * 0.105, 0.025, -0.04)
		foot.material_override = _make_material(Color(0.16,0.12,0.09) if index % 2 == 0 else Color(0.75,0.75,0.78))
		root.add_child(foot)

	var idle := rng.randf() < 0.30
	var activity := "walk"
	if idle:
		var activities := ["look","phone","chat"]
		activity = activities[rng.randi_range(0,activities.size()-1)]
	return {
		"root":root,"torso":torso,"head":head,"arms":arms,"legs":legs,
		"phase":rng.randf_range(0.0,TAU),
		"gait_rate":rng.randf_range(4.2,6.2),
		"stride":rng.randf_range(0.30,0.43),
		"sway_phase":rng.randf_range(0.0,TAU),
		"look_phase":rng.randf_range(0.0,TAU),
		"speed":0.0 if idle else rng.randf_range(0.65,1.25),
		"direction":-1.0 if rng.randf()<0.5 else 1.0,
		"side":-1.0 if index%2==0 else 1.0,
		"axis":"z","idle":idle,"activity":activity
	}


func _nearest_sandbox_road(pos: Vector3) -> Dictionary:
	var nearest_x := 0.0
	var vertical_distance := INF
	for road_x in SANDBOX_ROADS_X:
		var d := absf(pos.x - road_x)
		if d < vertical_distance:
			vertical_distance = d
			nearest_x = road_x

	var nearest_z := SANDBOX_ROADS_Z[0]
	var horizontal_distance := INF
	for road_z in SANDBOX_ROADS_Z:
		var d := absf(pos.z - road_z)
		if d < horizontal_distance:
			horizontal_distance = d
			nearest_z = road_z

	# Ignore roads that are outside their actual intersection/corridor extents.
	if pos.z < -1740.0 or pos.z > 1080.0:
		vertical_distance = INF
	if absf(pos.x) > 330.0:
		horizontal_distance = INF

	if horizontal_distance < vertical_distance:
		return {"axis":"x","center":nearest_z}
	return {"axis":"z","center":nearest_x}


func _ground_height(x: float, z: float) -> float:
	var top_y := maxf(player.global_position.y + 45.0, 90.0)
	var origin := Vector3(x, top_y, z)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 150.0)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	# Do not let the ray hit the player capsule/car and use its roof as the
	# pedestrian's ground height (that produces floating roadside NPCs).
	if player is CollisionObject3D:
		query.exclude = [(player as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return float(hit.position.y)
	return player.global_position.y


func _place_person(person: Dictionary, initial: bool) -> void:
	var root: Node3D = person["root"]
	var side := float(person["side"])
	var direction := float(person["direction"])
	var axis := "z"
	var x := 0.0
	var z := 0.0

	if sandbox_mode:
		var road := _nearest_sandbox_road(player.global_position)
		axis = str(road["axis"])
		if axis == "z":
			x = float(road["center"]) + side * (SANDBOX_ROAD_HALF_WIDTH + rng.randf_range(1.2, 2.0))
			z = player.global_position.z + (rng.randf_range(-82.0,82.0) if initial else direction*rng.randf_range(50.0,88.0))
		else:
			z = float(road["center"]) + side * (SANDBOX_ROAD_HALF_WIDTH + rng.randf_range(1.2, 2.0))
			x = player.global_position.x + (rng.randf_range(-82.0,82.0) if initial else direction*rng.randf_range(50.0,88.0))
	else:
		axis = "z"
		x = side * (12.8 + rng.randf_range(0.0,0.5))
		z = player.global_position.z + (rng.randf_range(-82.0,82.0) if initial else direction*rng.randf_range(50.0,88.0))

	person["axis"] = axis
	root.global_position = Vector3(x, _ground_height(x,z) + 0.02, z)
	if axis == "z":
		root.rotation.y = 0.0 if direction < 0.0 else PI
	else:
		root.rotation.y = PI * 0.5 if direction < 0.0 else -PI * 0.5
	person["base_yaw"] = root.rotation.y


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = _find_player()
		if player == null:
			return
	else:
		var current_player := _find_player()
		if current_player != null and current_player != player:
			player = current_player

	for person in pedestrians:
		var root: Node3D = person["root"]
		if not is_instance_valid(root):
			continue
		# Distance culling with hysteresis: far NPCs are not rendered and
		# their gait update is skipped until the player comes back.
		var dist_to_player := root.global_position.distance_to(player.global_position)
		if dist_to_player > 95.0:
			root.visible = false
			continue
		root.visible = true
		var direction := float(person["direction"])
		var axis := str(person["axis"])
		# Idle pedestrians used to be left behind forever once the player drove
		# away; recycle anyone far from the player, walking or not.
		if root.global_position.distance_to(player.global_position) > RECYCLE_DISTANCE + 25.0:
			_place_person(person, false)
		# Simple avoidance: step sideways away from the player's car.
		if player != null and root.global_position.distance_to(player.global_position) < 3.2:
			var away := root.global_position - player.global_position
			away.y = 0.0
			if away.length() > 0.05:
				root.global_position += away.normalized() * delta * 1.6
		if not bool(person["idle"]):
			if axis == "x":
				root.position.x += direction * float(person["speed"]) * delta
			else:
				root.position.z += direction * float(person["speed"]) * delta
			# Follow slopes/bridge ramps instead of keeping spawn height.
			person["ground_timer"] = float(person.get("ground_timer", 0.0)) - delta
			if float(person["ground_timer"]) <= 0.0:
				person["ground_timer"] = 0.25
				root.position.y = _ground_height(root.global_position.x, root.global_position.z) + 0.02
			var relative := (root.global_position.x - player.global_position.x) if axis == "x" else (root.global_position.z - player.global_position.z)
			if absf(relative) > RECYCLE_DISTANCE:
				_place_person(person, false)

		var idle_person := bool(person["idle"])
		var gait_rate := 1.8 if idle_person else float(person["gait_rate"]) * clampf(float(person["speed"]), 0.65, 1.25)
		person["phase"] = float(person["phase"]) + delta * gait_rate
		person["sway_phase"] = float(person["sway_phase"]) + delta * (0.7 + float(person["speed"]) * 0.35)
		person["look_phase"] = float(person["look_phase"]) + delta * 0.31
		var phase := float(person["phase"])
		var sway_phase := float(person["sway_phase"])
		var look_phase := float(person["look_phase"])
		var swing := sin(phase) * (0.12 if idle_person else float(person["stride"]))
		var torso := person["torso"] as Node3D
		var head := person["head"] as Node3D
		if idle_person:
			# Small independent behaviours make the roadside crowd feel less cloned:
			# looking around, checking a phone, or gesturing during a conversation.
			if str(person["activity"]) == "phone":
				head.rotation.x = lerpf(head.rotation.x,-0.18,delta*2.0)
				head.rotation.y = sin(phase*0.45)*0.08
				(person["arms"][0] as Node3D).rotation.x = -0.38 + swing*0.25
				(person["arms"][1] as Node3D).rotation.x = -0.08
			elif str(person["activity"]) == "chat":
				head.rotation.x = sin(phase*0.7)*0.04
				head.rotation.y = sin(phase*0.5)*0.32
				(person["arms"][0] as Node3D).rotation.z = sin(phase)*0.30
				(person["arms"][1] as Node3D).rotation.z = -sin(phase)*0.30
			else:
				head.rotation.x = 0.0
				head.rotation.y = sin(phase*0.55)*0.38
				(person["arms"][0] as Node3D).rotation.z = sin(phase)*0.10
				(person["arms"][1] as Node3D).rotation.z = -sin(phase)*0.10
			torso.position.y = 1.12 + sin(phase*1.4)*0.012
			for i in range(2):
				var leg := person["legs"][i] as Node3D
				leg.rotation.x = move_toward(leg.rotation.x,0.0,delta*4.0)
		else:
			# Independent weight shift and head glances keep walkers from looking synchronised.
			torso.position.y = 1.12 + absf(sin(phase))*0.025
			torso.rotation.z = sin(sway_phase) * 0.018
			head.rotation.x = 0.0
			head.rotation.y = sin(look_phase) * 0.09
			root.rotation.y = float(person["base_yaw"]) + sin(sway_phase * 0.5) * 0.012
			for i in range(2):
				var arm := person["arms"][i] as Node3D
				var leg := person["legs"][i] as Node3D
				leg.rotation.x = swing if i == 0 else -swing
				arm.rotation.x = -swing*0.72 if i == 0 else swing*0.72
				arm.rotation.z = sin(phase * 0.5 + float(i) * PI) * 0.025
