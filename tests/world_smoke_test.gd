extends SceneTree
## Headless Godot 4.3 smoke test for both MSR world modes.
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
		else:
			if builder.find_child("SuramaduDeckCollision", true, false) == null:
				failures.append("suramadu: bridge collision is missing")
			var first_pylon_z := int(absf(float(builder.get("PYLON_1_Z"))))
			if builder.find_child("SuramaduPylon_" + str(first_pylon_z), true, false) == null:
				failures.append("suramadu: first main pylon is missing (expected Z=%d)" % first_pylon_z)
			if bool(builder.get("is_sandbox")):
				failures.append("suramadu: selected mode was detected as sandbox")

		print("MSR TEST: %s built %d meshes and %d environments" % [mode, meshes.size(), environments.size()])
		builder.queue_free()
		await process_frame

	if not failures.is_empty():
		for failure in failures:
			push_error("MSR TEST FAILED: " + failure)
		quit(1)
		return

	print("MSR TEST: PASS - Suramadu and Sandbox world smoke tests completed.")
	quit(0)
