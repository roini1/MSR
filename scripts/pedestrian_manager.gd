extends Node3D
## Small, low-poly roadside crowd. Four animated pedestrians are streamed around the player.

const CROWD_SIZE := 4
const RECYCLE_DISTANCE := 95.0

var rng := RandomNumberGenerator.new()
var player: Node3D
var pedestrians: Array[Dictionary] = []


func _ready() -> void:
	rng.randomize()
	call_deferred("_spawn_crowd")


func _find_player() -> Node3D:
	var vehicle := get_tree().get_first_node_in_group("player_vehicle") as Node3D
	if vehicle != null:
		return vehicle
	return get_tree().get_first_node_in_group("player_character") as Node3D


func _spawn_crowd() -> void:
	player = _find_player()
	if player == null:
		return
	for i in range(CROWD_SIZE):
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
	var palette := [Color(0.12,0.24,0.52),Color(0.68,0.18,0.12),Color(0.16,0.38,0.22),Color(0.68,0.48,0.18)]
	var shirt := _make_material(palette[index % palette.size()])
	var pants := _make_material(Color(0.10,0.12,0.16))
	var skin := _make_material(Color(0.62,0.43,0.31))
	var hair := _make_material(Color(0.07,0.055,0.045))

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

	return {"root":root,"arms":arms,"legs":legs,"phase":rng.randf_range(0.0,TAU),
		"speed":rng.randf_range(0.65,1.25),"direction":-1.0 if rng.randf()<0.5 else 1.0,
		"side":-1.0 if index%2==0 else 1.0}


func _ground_height(x: float, z: float) -> float:
	var origin := Vector3(x,player.global_position.y+20.0,z)
	var query := PhysicsRayQueryParameters3D.create(origin,origin+Vector3.DOWN*100.0)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		return float(hit.position.y)
	return player.global_position.y


func _place_person(person: Dictionary, initial: bool) -> void:
	var root: Node3D = person["root"]
	var side := float(person["side"])
	var road_edge := 8.3
	if has_node("/root/GameState"):
		var mode := str(get_node("/root/GameState").get("selected_mode")).to_lower()
		if not ("sandbox" in mode or "madura" in mode):
			road_edge = 14.75
	var x := side*(road_edge+rng.randf_range(0.0,0.65))
	var z := player.global_position.z+rng.randf_range(-72.0,72.0) if initial else player.global_position.z+float(person["direction"])*rng.randf_range(48.0,82.0)
	root.global_position = Vector3(x,_ground_height(x,z)+0.02,z)
	root.rotation.y = 0.0 if float(person["direction"]) < 0.0 else PI


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		player = _find_player()
		if player == null:
			return
	for person in pedestrians:
		var root: Node3D = person["root"]
		if not is_instance_valid(root):
			continue
		var direction := float(person["direction"])
		root.position.z += direction*float(person["speed"])*delta
		var relative := root.global_position.z-player.global_position.z
		if absf(relative)>RECYCLE_DISTANCE:
			_place_person(person,false)
		person["phase"] = float(person["phase"])+delta*float(person["speed"])*5.0
		var swing := sin(float(person["phase"]))*0.38
		for i in range(2):
			(person["legs"][i] as Node3D).rotation.x = swing if i==0 else -swing
			(person["arms"][i] as Node3D).rotation.x = -swing*0.72 if i==0 else swing*0.72
