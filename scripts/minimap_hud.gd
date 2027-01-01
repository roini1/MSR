extends CanvasLayer

var panel: PanelContainer
var canvas: Control
var zone_label: Label
var coord_label: Label
var player_car: Node3D = null


func _ready() -> void:
	layer = 12
	_build_minimap()


func _build_minimap() -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(22, 82)
	panel.custom_minimum_size = Vector2(180, 150)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.11, 0.62)
	sb.border_color = Color(0.85, 0.92, 1.0, 0.45)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 2)
	panel.add_child(vbox)

	zone_label = Label.new()
	zone_label.text = "  SURAMADU"
	zone_label.add_theme_font_size_override("font_size", 11)
	zone_label.add_theme_color_override("font_color", Color(0.42, 0.88, 1.0))
	vbox.add_child(zone_label)

	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(176, 108)
	canvas.draw.connect(_on_draw_map)
	vbox.add_child(canvas)

	coord_label = Label.new()
	coord_label.text = "  (0, 0)"
	coord_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	coord_label.add_theme_font_size_override("font_size", 10)
	coord_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96, 0.85))
	vbox.add_child(coord_label)


func _is_sandbox_mode() -> bool:
	if has_node("/root/GameState"):
		var raw = get_node("/root/GameState").get("selected_mode")
		if raw != null:
			var m: String = str(raw).to_lower().strip_edges()
			return ("sandbox" in m) or ("madura" in m)
	return false


func _find_focus_actor() -> Node3D:
	for candidate in get_tree().get_nodes_in_group("player_character"):
		if candidate is Node3D and bool(candidate.get("is_active")):
			return candidate as Node3D
	return get_tree().get_first_node_in_group("player_vehicle") as Node3D


func _process(_delta: float) -> void:
	var cur := get_tree().current_scene
	if cur != null and "main_menu" in cur.scene_file_path.to_lower():
		panel.visible = false
		return
	panel.visible = true

	var focus := _find_focus_actor()
	if focus == null:
		return
	player_car = focus

	var p := player_car.global_position
	if _is_sandbox_mode():
		zone_label.text = "  MADURA SANDBOX"
	else:
		if p.z > -100.0:
			zone_label.text = "  SURABAYA"
		elif p.z > -5438.0:
			zone_label.text = "  JEMBATAN SURAMADU"
		else:
			zone_label.text = "  MADURA"
	coord_label.text = "(%d, %d)  " % [int(p.x), int(p.z)]
	canvas.queue_redraw()


func _on_draw_map() -> void:
	if player_car == null or not is_instance_valid(player_car):
		return
	var c := canvas.size * 0.5
	var p := player_car.global_position
	var scale_f := 0.72

	if _is_sandbox_mode():
		# Draw the actual three north-south roads and four cross streets.
		for road_x in [-280.0, 0.0, 280.0]:
			var screen_x: float = c.x + (float(road_x) - p.x) * scale_f
			canvas.draw_rect(Rect2(screen_x - 7.0, 0.0, 14.0, canvas.size.y), Color(0.28, 0.30, 0.34, 0.92))
		for road_z in [100.0, -180.0, -460.0, -740.0]:
			var screen_y: float = c.y + (float(road_z) - p.z) * scale_f
			canvas.draw_rect(Rect2(0.0, screen_y - 7.0, canvas.size.x, 14.0), Color(0.28, 0.30, 0.34, 0.92))
	else:
		var road_x := c.x - p.x * scale_f
		canvas.draw_rect(Rect2(road_x - 14.0, 0.0, 28.0, canvas.size.y), Color(0.28, 0.30, 0.34, 0.92))
		canvas.draw_line(Vector2(road_x, 0.0), Vector2(road_x, canvas.size.y), Color(0.95, 0.78, 0.20, 0.85), 1.5)

	var traffic_mgr := get_node_or_null("/root/TrafficAI")
	if traffic_mgr != null and "vehicles" in traffic_mgr:
		for v in traffic_mgr.vehicles:
			var n: Node3D = v["node"]
			if n == null or not is_instance_valid(n):
				continue
			var rel := n.global_position - p
			var pt := Vector2(c.x + rel.x * scale_f, c.y + rel.z * scale_f)
			if Rect2(Vector2.ZERO, canvas.size).has_point(pt):
				var col := Color(1.0, 0.78, 0.22) if v["kind"] == "truck" or v["kind"] == "bus" else Color(0.85, 0.92, 1.0)
				canvas.draw_circle(pt, 2.8, col)

	var yaw := player_car.global_rotation.y
	var visual := player_car.find_child("RacerVisual", true, false) as Node3D
	if visual != null:
		yaw += visual.rotation.y
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(-fwd.y, fwd.x)
	var tri := PackedVector2Array([
		c + fwd * 8.0,
		c - fwd * 5.0 + right * 5.5,
		c - fwd * 5.0 - right * 5.5,
	])
	canvas.draw_colored_polygon(tri, Color(0.32, 0.96, 0.62))
