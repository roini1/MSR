extends SceneTree
## Headless Godot 4.8 smoke test for both MSR world modes.
## Run after asset import: godot --headless --path . --script res://tests/world_smoke_test.gd

func _initialize() -> void:
	call_deferred("_run_world_tests")


func _run_world_tests() -> void:
	var game_state := root.get_node_or_null("GameState")
	if game_state == null:
		push_error("MSR TEST: GameState autoload is missing.")
		quit(1)
		return

	var builder_script := load("res://scripts/suramadu_builder.gd") as GDScript
	if builder_script == null:
		push_error("MSR TEST: SuramaduBuilder script could not be loaded.")
		quit(1)
		return

	var failures: Array[String] = []
	for mode in ["suramadu", "sandbox"]:
		game_state.set("selected_mode", mode)
		var builder := builder_script.new() as Node3D
		if builder == null:
			failures.append("%s: builder instance is not Node3D" % mode)
			continue
		builder.name = "SmokeTestWorld_%s" % mode
		root.add_child(builder)
		await process_frame

		var meshes := builder.find_children("*", "MeshInstance3D", true, false)
		var environments := builder.find_children("*", "WorldEnvironment", true, false)
		if meshes.size() < 50:
			failures.append("%s: expected visible world geometry, found %d meshes" % [mode, meshes.size()])
		if environments.is_empty():
			failures.append("%s: WorldEnvironment was not created" % mode)
		if not builder.visible:
			failures.append("%s: world root is hidden" % mode)

		if mode == "sandbox":
			if builder.find_child("MaduraIslandTerrain", true, false) == null:
				failures.append("sandbox: island terrain is missing")
			if builder.find_child("IslandGroundCollision", true, false) == null:
				failures.append("sandbox: terrain collision is missing")
			if builder.find_child("SandboxRoadCollision", true, false) == null:
				failures.append("sandbox: road collision is missing")
			if not bool(builder.get("is_sandbox")):
				failures.append("sandbox: selected mode was not detected")
			if builder.find_child("CityBlock_00", true, false) == null:
				failures.append("sandbox: city blocks are missing")
			if builder.find_child("RoadsideBollards", true, false) == null:
				failures.append("sandbox: roadside bollards are missing")
		else:
			if builder.find_child("SuramaduDeckCollision", true, false) == null:
				failures.append("suramadu: bridge collision is missing")
			if builder.find_child("SuramaduPylon_2022", true, false) == null:
				failures.append("suramadu: first main pylon is missing")
			if bool(builder.get("is_sandbox")):
				failures.append("suramadu: selected mode was detected as sandbox")

		print("MSR TEST: %s built %d meshes and %d environments" % [mode, meshes.size(), environments.size()])
		builder.queue_free()
		await process_frame

	# Regression test: traffic vehicles must actually move (they once stayed
	# frozen at the origin while only pedestrians moved).
	game_state.set("selected_mode", "suramadu")
	var main_scene := load("res://scenes/main.tscn") as PackedScene
	if main_scene == null:
		failures.append("traffic: main scene could not be loaded")
	else:
		var main_instance := main_scene.instantiate()
		root.add_child(main_instance)
		for i in range(20):
			await process_frame
		var traffic := root.get_node_or_null("TrafficAI")
		var vehicles: Array = traffic.get("vehicles") if traffic != null else []
		if vehicles.is_empty():
			failures.append("traffic: no vehicles were spawned")
		else:
			var start_positions: Array[Vector3] = []
			for vehicle in vehicles:
				start_positions.append((vehicle["node"] as Node3D).global_position)
			await create_timer(2.0).timeout
			var moved := 0
			for index in range(mini(vehicles.size(), start_positions.size())):
				var node := vehicles[index]["node"] as Node3D
				if is_instance_valid(node) and node.global_position.distance_to(start_positions[index]) > 3.0:
					moved += 1
			print("MSR TEST: traffic moved %d/%d vehicles" % [moved, vehicles.size()])
			if moved < maxi(1, vehicles.size() / 2):
				failures.append("traffic: only %d/%d vehicles moved" % [moved, vehicles.size()])
		main_instance.queue_free()
		await process_frame

	if not failures.is_empty():
		for failure in failures:
			push_error("MSR TEST FAILED: " + failure)
		quit(1)
		return

	print("MSR TEST: PASS - Suramadu, Sandbox and moving-traffic smoke tests completed.")
	quit(0)
