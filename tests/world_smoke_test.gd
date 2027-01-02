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
		for wait_i in range(40):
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
			var player_car := get_first_node_in_group("player_vehicle")
			if player_car != null:
				var car_meshes := player_car.find_children("*", "MeshInstance3D", true, false)
				print("MSR TEST: player car meshes=", car_meshes.size())
				if car_meshes.size() < 10:
					failures.append("player car: fallback box active (%d meshes)" % car_meshes.size())
			var distinct: Array[String] = []
			var packs_seen: Array[int] = []
			for vehicle in vehicles:
				var pname := str(vehicle.get("preset_name", ""))
				if pname != "" and not distinct.has(pname):
					distinct.append(pname)
				var pack_id := int(vehicle.get("pack", 0))
				if pack_id > 0 and not packs_seen.has(pack_id):
					packs_seen.append(pack_id)
			print("MSR TEST: BUSSID variety %d models, packs %s: %s" % [distinct.size(), str(packs_seen), ", ".join(distinct)])
			if distinct.size() < 4:
				failures.append("traffic: BUSSID variety too low (%d models)" % distinct.size())
			if not packs_seen.has(1) or not packs_seen.has(2):
				failures.append("traffic: both BUSSID packs must spawn, saw packs %s" % str(packs_seen))
			if moved < maxi(1, vehicles.size() / 2):
				failures.append("traffic: only %d/%d vehicles moved" % [moved, vehicles.size()])
		main_instance.queue_free()
		await process_frame

	# --- Graphics preset / time-mode / vehicle feature checks ---
	var env := Environment.new()
	var light := DirectionalLight3D.new()
	root.add_child(light)
	for preset in ["potato", "low", "medium", "high", "extreme"]:
		GraphicsManager.apply_quality_preset(root, env, light, preset)
		if not GraphicsManager.is_forward_plus() and (env.ssao_enabled or env.ssil_enabled or env.volumetric_fog_enabled):
			failures.append("graphics: Forward+-only effect enabled on Mobile renderer (%s)" % preset)
	GraphicsManager.apply_quality_preset(root, env, light, "extreme")
	if root.msaa_3d != Viewport.MSAA_4X or root.screen_space_aa != Viewport.SCREEN_SPACE_AA_DISABLED:
		failures.append("graphics: Extreme AA combination is incoherent")
	GraphicsManager.apply_quality_preset(root, env, light, "medium")
	if root.msaa_3d != Viewport.MSAA_DISABLED or root.screen_space_aa != Viewport.SCREEN_SPACE_AA_FXAA:
		failures.append("graphics: Medium should use FXAA without MSAA")
	for mode in ["siang", "sore", "malam", "hujan"]:
		GraphicsManager.apply_time_mode(env, light, mode)
		if env.sky == null or env.sky.sky_material == null and mode != "malam":
			failures.append("graphics: time mode %s has no sky material" % mode)
	if GraphicsManager.load_saved_fps() not in [30, 60, 90, 120]:
		failures.append("graphics: saved FPS is not a supported cap")
	if GraphicsManager.render_distance_for_preset("potato") >= GraphicsManager.render_distance_for_preset("extreme"):
		failures.append("graphics: render distance does not scale with preset")
	light.queue_free()

	# Vehicle feature surface: RPM, camera modes, signals, damage, paint.
	var car_script := load("res://scripts/car_controller.gd") as GDScript
	if car_script == null:
		failures.append("vehicle: car_controller script could not be loaded")
	else:
		var car := car_script.new() as Node3D
		root.add_child(car)
		await process_frame
		if not car.has_method("get_rpm") or float(car.call("get_rpm")) < 500.0:
			failures.append("vehicle: RPM is missing or implausible at idle")
		var modes_seen: Array[String] = []
		for i in range(4):
			modes_seen.append(str(car.call("cycle_camera_mode")))
		if modes_seen != ["HOOD", "COCKPIT", "CINEMATIC", "CHASE"]:
			failures.append("vehicle: camera modes cycle incorrectly: %s" % str(modes_seen))
		car.call("set_turn_signal", -1)
		if int(car.get("turn_signal")) != -1:
			failures.append("vehicle: left turn signal did not engage")
		car.call("set_turn_signal", -1)
		if int(car.get("turn_signal")) != 0:
			failures.append("vehicle: turn signal did not cancel on second press")
		car.set("damage_percent", 42.0)
		car.call("repair_damage")
		if float(car.call("get_damage_percent")) != 0.0:
			failures.append("vehicle: repair did not clear damage")
		car.queue_free()
		await process_frame

	if game_state.has_method("cycle_paint"):
		var before := int(game_state.get("paint_index"))
		game_state.call("cycle_paint", 1)
		if int(game_state.get("paint_index")) == before:
			failures.append("garage: paint selection does not change")
		game_state.call("cycle_paint", -1)

	print("MSR TEST: graphics/time/vehicle feature checks completed")

	if not failures.is_empty():
		for failure in failures:
			push_error("MSR TEST FAILED: " + failure)
		quit(1)
		return

	print("MSR TEST: PASS - Suramadu, Sandbox and moving-traffic smoke tests completed.")
	quit(0)
