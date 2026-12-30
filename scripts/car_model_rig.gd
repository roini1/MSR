extends RefCounted
class_name MSRCarRig
## Model-agnostic car rigging helper for Madura Street Racing.
##
## The shipped GLB files come from different sources (Sketchfab, FBX exports) and
## disagree on orientation, unit scale and node naming:
##   * player_car.glb -> Y-up, wheel nodes named "Circle_037_2"
##   * car_2.glb      -> Z-up (FBX export), wheel nodes named "3_Wheel_002"
##   * car_3.glb      -> ~16.5 m long (3x too big), wheel nodes "wheelFR_..."
## Hard-coded node names therefore never match - Godot also rewrites the imported
## name "Circle.037_2" to "Circle_037_2" - which is why no wheel ever spun.
##
## This helper measures the imported scene instead of guessing:
##   1. find wheel meshes by SHAPE (a disc: two long axes, one thin axle axis)
##   2. use the wheel diameter as the unit reference to spot oversized junk
##   3. normalise orientation / scale / grounding of the whole model
##   4. build steering + spin pivots on the measured hub centres
## Everything is derived from geometry, so a newly added car GLB needs no edits.

const TARGET_LENGTH_M := 4.60
const JUNK_FACTOR := 12.0        # hide meshes longer than this x wheel diameter
const FRONT_HINTS: Array[String] = [
	"steer", "radiator", "grille", "grill", "hood", "bonnet", "headlight",
	"head_light", "bumper_f", "front", "_fr", "_fl", "fr_", "fl_", "wheel_f",
	"subframe_f"
]
const REAR_HINTS: Array[String] = [
	"taillight", "tail_light", "trunk", "boot", "bumper_r", "rear", "_rr", "_rl",
	"rr_", "rl_", "wheel_r", "exhaust", "diffuser"
]


## Main entry point. `car_model` must already be inside the scene tree.
static func rig(car_model: Node3D, options: Dictionary = {}) -> Dictionary:
	var result := {
		"ok": false,
		"spin_pivots": [] as Array[Node3D],
		"steer_pivots": [] as Array[Node3D],
		"wheel_radius": 0.34,
		"body_size": Vector3.ZERO,
		"scale_applied": 1.0,
		"wheel_count": 0,
		"hidden_junk": 0,
		"log": [] as Array[String],
	}
	if car_model == null or not car_model.is_inside_tree():
		_log(result, "model not inside tree - abort")
		return result

	var parent := car_model.get_parent() as Node3D
	if parent == null:
		_log(result, "model has no parent - abort")
		return result

	var meshes := _collect_meshes(car_model)
	if meshes.is_empty():
		_log(result, "no mesh found - abort")
		return result

	# --- 1. wheels by shape -------------------------------------------------
	var clusters := _detect_wheel_clusters(meshes)
	var wheel_diameter := 0.0
	if not clusters.is_empty():
		wheel_diameter = _median_radius(clusters) * 2.0
		_log(result, "%d wheel clusters, diameter %.3f (model units)" % [clusters.size(), wheel_diameter])
	else:
		_log(result, "no wheel-shaped mesh found")

	# --- 2. junk filter (Sketchfab backdrops, light planes, ...) ------------
	var junk_limit := wheel_diameter * JUNK_FACTOR
	if junk_limit <= 0.0:
		junk_limit = _percentile_max_dim(meshes, 0.75) * 25.0
	var body_meshes: Array[Dictionary] = []
	for entry in meshes:
		if float(entry["max_dim"]) > junk_limit:
			(entry["mi"] as MeshInstance3D).visible = false
			result["hidden_junk"] = int(result["hidden_junk"]) + 1
		else:
			body_meshes.append(entry)
	if body_meshes.is_empty():
		body_meshes = meshes
	if int(result["hidden_junk"]) > 0:
		_log(result, "hid %d oversized junk mesh(es)" % int(result["hidden_junk"]))

	# --- 3. orientation + scale ---------------------------------------------
	var bounds := _union_bounds(body_meshes)
	var target_length := float(options.get("target_length", TARGET_LENGTH_M))
	var front_override := float(options.get("front_sign", 0.0))
	var basis_model := _orientation_basis(bounds, meshes, front_override, result)
	var length_axis := _longest_axis(bounds.size)
	var raw_length: float = Vector3(bounds.size)[length_axis]
	var scale := 1.0
	if raw_length > 0.05 and target_length > 0.0:
		scale = clampf(target_length / raw_length, 0.005, 400.0)

	# --- 4. centre the car and put the tyres on the ground ------------------
	var centre := bounds.get_center()
	var radius := _median_radius(clusters) * scale if not clusters.is_empty() else 0.0
	var translation := basis_model * (Vector3(-centre.x, -centre.y, -centre.z) * scale)
	if radius > 0.05 and not clusters.is_empty():
		var hub_y := 0.0
		for cluster in clusters:
			hub_y += (basis_model * (Vector3(cluster["center"]) * scale)).y
		hub_y /= float(clusters.size())
		translation.y += radius - hub_y
	var normalise := Transform3D(basis_model.scaled(Vector3.ONE * scale), translation)
	car_model.transform = normalise

	result["scale_applied"] = scale
	result["body_size"] = bounds.size * scale
	result["wheel_radius"] = radius if radius > 0.05 else 0.34
	_log(result, "normalised scale=%.3f size=(%.2f, %.2f, %.2f) wheel radius=%.3f" % [
		scale, result["body_size"].x, result["body_size"].y, result["body_size"].z, result["wheel_radius"]
	])

	# --- 5. steering + spin pivots ------------------------------------------
	if clusters.is_empty():
		result["ok"] = true
		return result

	var hubs: Array[Dictionary] = []
	var index := 0
	for cluster in clusters:
		var hub_car: Vector3 = normalise * (Vector3(cluster["center"]) * scale)
		var axle_car: Vector3 = (basis_model * Vector3(cluster["axle"])).normalized()
		hubs.append({
			"id": index,
			"hub": hub_car,
			"axle": axle_car,
			"nodes": cluster["nodes"] as Array,
			"radius": float(cluster["radius"]) * scale,
		})
		index += 1
	hubs = _pick_four_wheels(hubs, result)

	var measured_radius := 0.0
	for hub in hubs:
		var steer_pivot := Node3D.new()
		steer_pivot.name = "WheelSteer_%d" % int(hub["id"])
		parent.add_child(steer_pivot)
		steer_pivot.transform = Transform3D(Basis.IDENTITY, Vector3(hub["hub"]))

		var spin_pivot := Node3D.new()
		spin_pivot.name = "WheelSpin_%d" % int(hub["id"])
		steer_pivot.add_child(spin_pivot)
		var axle: Vector3 = hub["axle"]
		if absf(axle.dot(Vector3.RIGHT)) < 0.92:
			# The axle is not parallel to X: build a basis whose X IS the axle.
			var hint := Vector3.UP if absf(axle.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
			var spin_basis := Basis()
			spin_basis.x = axle
			spin_basis.y = hint.cross(axle).normalized()
			spin_basis.z = spin_basis.x.cross(spin_basis.y).normalized()
			spin_pivot.transform = Transform3D(spin_basis, Vector3.ZERO)

		for node in hub["nodes"]:
			if is_instance_valid(node) and node is Node3D and node.get_parent() != spin_pivot:
				(node as Node3D).reparent(spin_pivot, true)

		result["spin_pivots"].append(spin_pivot)
		if Vector3(hub["hub"]).z < 0.0:
			result["steer_pivots"].append(steer_pivot)
		measured_radius += float(hub["radius"])

	if hubs.size() > 0 and measured_radius > 0.0:
		result["wheel_radius"] = clampf(measured_radius / float(hubs.size()), 0.18, 0.75)
	result["wheel_count"] = hubs.size()
	result["ok"] = true
	_log(result, "rigged %d wheels, %d of them steerable" % [hubs.size(), result["steer_pivots"].size()])
	return result


# ---------------------------------------------------------------------------
# measurement helpers
# ---------------------------------------------------------------------------

static func _collect_meshes(car_model: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var inverse := car_model.global_transform.affine_inverse()
	var stack: Array[Node] = [car_model]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var mi := node as MeshInstance3D
			var local_aabb := mi.mesh.get_aabb()
			var rel := inverse * mi.global_transform
			var box := _transformed_aabb(rel, local_aabb)
			var thin_axis := _shortest_axis(local_aabb.size)
			var axle_local := _axis_vector(thin_axis)
			out.append({
				"mi": mi,
				"node": node,
				"local_size": local_aabb.size,
				"center": box.get_center(),
				"size": box.size,
				"max_dim": maxf(box.size.x, maxf(box.size.y, box.size.z)),
				"axle": (rel.basis * axle_local).normalized(),
				"chain": _ancestor_names(node, car_model),
			})
		for child in node.get_children():
			stack.append(child)
	return out


static func _ancestor_names(node: Node, stop_at: Node) -> String:
	var parts: Array[String] = []
	var current: Node = node
	while current != null and current != stop_at:
		parts.append(str(current.name).to_lower())
		current = current.get_parent()
	return "/".join(parts)


static func _transformed_aabb(t: Transform3D, a: AABB) -> AABB:
	var points: Array[Vector3] = []
	for i in range(8):
		points.append(t * Vector3(
			a.position.x if (i & 1) == 0 else a.end.x,
			a.position.y if (i & 2) == 0 else a.end.y,
			a.position.z if (i & 4) == 0 else a.end.z))
	var minimum: Vector3 = points[0]
	var maximum: Vector3 = points[0]
	for p in points:
		minimum = Vector3(minf(minimum.x, p.x), minf(minimum.y, p.y), minf(minimum.z, p.z))
		maximum = Vector3(maxf(maximum.x, p.x), maxf(maximum.y, p.y), maxf(maximum.z, p.z))
	return AABB(minimum, maximum - minimum)


static func _union_bounds(meshes: Array[Dictionary]) -> AABB:
	var bounds := AABB()
	var first := true
	for entry in meshes:
		var box := AABB(Vector3(entry["center"]) - Vector3(entry["size"]) * 0.5, Vector3(entry["size"]))
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds


static func _percentile_max_dim(meshes: Array[Dictionary], percentile: float) -> float:
	var values: Array[float] = []
	for entry in meshes:
		values.append(float(entry["max_dim"]))
	if values.is_empty():
		return 0.0
	values.sort()
	return values[int(clampf(percentile, 0.0, 1.0) * float(values.size() - 1))]


static func _is_wheel_shaped(local_size: Vector3) -> bool:
	var dims := [local_size.x, local_size.y, local_size.z]
	dims.sort()
	var thin := float(dims[0])
	var mid := float(dims[1])
	var big := float(dims[2])
	if big <= 0.001 or thin <= 0.0:
		return false
	# A tyre/rim is a disc: two nearly equal large axes, one clearly thinner axle.
	return thin < big * 0.55 and mid > big * 0.70


static func _detect_wheel_clusters(meshes: Array[Dictionary]) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for entry in meshes:
		if _is_wheel_shaped(Vector3(entry["local_size"])):
			candidates.append(entry)
	if candidates.size() < 2:
		return []

	# Tyre, rim and brake disc are separate nodes sharing one hub: cluster them.
	var clusters: Array[Dictionary] = []
	for entry in candidates:
		var centre := Vector3(entry["center"])
		var reach := maxf(Vector3(entry["local_size"]).length() * 0.8, 0.05)
		var radius := _big_dim(Vector3(entry["local_size"])) * 0.5
		var placed := false
		for cluster in clusters:
			if Vector3(cluster["center"]).distance_to(centre) <= reach:
				var nodes := cluster["nodes"] as Array
				if not nodes.has(entry["node"]):
					nodes.append(entry["node"])
				cluster["sum_center"] = Vector3(cluster["sum_center"]) + centre
				cluster["count"] = int(cluster["count"]) + 1
				cluster["center"] = Vector3(cluster["sum_center"]) / float(cluster["count"])
				cluster["radius"] = maxf(float(cluster["radius"]), radius)
				var axle := Vector3(cluster["axle"])
				if axle.dot(Vector3(entry["axle"])) < 0.0:
					axle = -axle
				cluster["axle"] = (axle + Vector3(entry["axle"])).normalized()
				placed = true
				break
		if not placed:
			clusters.append({
				"center": centre,
				"sum_center": centre,
				"count": 1,
				"radius": radius,
				"axle": Vector3(entry["axle"]),
				"nodes": [entry["node"]] as Array,
			})

	# Keep clusters whose radius matches the dominant wheel size.
	var radii: Array[float] = []
	for cluster in clusters:
		radii.append(float(cluster["radius"]))
	radii.sort()
	radii.reverse()
	var kept: Array[Dictionary] = []
	if radii.is_empty():
		return kept
	var sample: Array[float] = []
	for i in range(mini(4, radii.size())):
		sample.append(radii[i])
	sample.sort()
	var reference := sample[int(float(sample.size()) / 2.0)]
	if reference <= 0.0:
		return kept
	for cluster in clusters:
		var ratio := float(cluster["radius"]) / reference
		if ratio > 0.5 and ratio < 1.8:
			kept.append(cluster)
	return kept


static func _big_dim(local_size: Vector3) -> float:
	return maxf(local_size.x, maxf(local_size.y, local_size.z))


static func _median_radius(clusters: Array[Dictionary]) -> float:
	var radii: Array[float] = []
	for cluster in clusters:
		radii.append(float(cluster["radius"]))
	if radii.is_empty():
		return 0.0
	radii.sort()
	return radii[int(float(radii.size()) / 2.0)]


static func _axis_vector(axis: int) -> Vector3:
	if axis == 0:
		return Vector3.RIGHT
	if axis == 1:
		return Vector3.UP
	return Vector3(0.0, 0.0, 1.0)


static func _longest_axis(size: Vector3) -> int:
	var axis := 0
	if size[axis] < size.y:
		axis = 1
	if size[axis] < size.z:
		axis = 2
	return axis


static func _shortest_axis(size: Vector3) -> int:
	var axis := 0
	if size[axis] > size.y:
		axis = 1
	if size[axis] > size.z:
		axis = 2
	return axis


## Rotation that puts car length on Z (nose at -Z), height on Y, width on X.
static func _orientation_basis(bounds: AABB, meshes: Array[Dictionary], front_override: float, result: Dictionary) -> Basis:
	var size := bounds.size
	var length_axis := _longest_axis(size)
	var height_axis := _shortest_axis(size)
	var width_axis := 3 - length_axis - height_axis

	var front_sign := front_override if absf(front_override) > 0.5 else _detect_front_sign(bounds, meshes, length_axis)
	var up_image := Vector3.UP
	var length_image := Vector3.FORWARD * front_sign          # nose -> -Z
	var width_image := up_image.cross(length_image).normalized()

	var basis := Basis()
	basis[height_axis] = up_image
	basis[length_axis] = length_image
	basis[width_axis] = width_image
	if basis.determinant() < 0.0:
		basis[width_axis] = -width_image
	_log(result, "axes length=%d height=%d width=%d front_sign=%+.0f det=%.2f" % [
		length_axis, height_axis, width_axis, front_sign, basis.determinant()
	])
	return basis


static func _detect_front_sign(bounds: AABB, meshes: Array[Dictionary], length_axis: int) -> float:
	var centre: float = Vector3(bounds.get_center())[length_axis]
	var front_score := 0.0
	var rear_score := 0.0
	for entry in meshes:
		var chain: String = entry["chain"]
		var coordinate: float = Vector3(entry["center"])[length_axis] - centre
		if absf(coordinate) < 0.02:
			continue
		var is_front := false
		var is_rear := false
		for hint in FRONT_HINTS:
			if hint in chain:
				is_front = true
				break
		for hint in REAR_HINTS:
			if hint in chain:
				is_rear = true
				break
		if is_front and not is_rear:
			front_score += signf(coordinate)
		elif is_rear and not is_front:
			rear_score += signf(coordinate)
	if absf(front_score) >= absf(rear_score) and absf(front_score) > 0.5:
		return signf(front_score)
	if absf(rear_score) > 0.5:
		return -signf(rear_score)
	return 1.0


## Keeps the four real wheels when flat discs (roof, seats, steering wheel) also
## matched the wheel shape test.
static func _pick_four_wheels(hubs: Array[Dictionary], result: Dictionary) -> Array[Dictionary]:
	if hubs.size() <= 4:
		return hubs
	var ground_y := INF
	for hub in hubs:
		ground_y = minf(ground_y, Vector3(hub["hub"]).y)
	var scored: Array[Dictionary] = []
	for hub in hubs:
		var position := Vector3(hub["hub"])
		var score := absf(position.x) * 2.0 - absf(position.y - ground_y) * 1.5 - absf(position.z) * 0.05
		scored.append({"hub": hub, "score": score})
	scored.sort_custom(func(a, b): return float(a["score"]) > float(b["score"]))
	var picked: Array[Dictionary] = []
	for i in range(mini(4, scored.size())):
		picked.append(scored[i]["hub"])
	_log(result, "kept 4 of %d candidate clusters" % hubs.size())
	return picked


static func _log(result: Dictionary, message: String) -> void:
	var lines := result["log"] as Array[String]
	lines.append(message)
	print("[CAR-RIG] ", message)
