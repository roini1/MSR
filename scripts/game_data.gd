extends RefCounted

const SAVE_PATH := "user://msr_save.cfg"

static var _loaded := false
static var cash: int = 250000
static var owned_cars: Array[String] = ["porsche_930"]
static var selected_car_id: String = "porsche_930"
static var selected_track_id: String = "suramadu_sprint"
static var time_mode: String = "day"
static var use_custom_hdri: bool = false
static var paint_id: String = "original"
static var underglow_id: String = "off"
static var extra_spoiler: bool = false
static var cam_recenter: bool = true
static var upgrades: Dictionary = {}

static func get_cars() -> Array:
	return [
		{
			"id": "porsche_930",
			"name": "Porsche 911 (930) Turbo",
			"tag": "Klasik Turbo",
			"price": 0,
			"glb_paths": ["res://assets/cars/player_car.glb", "res://assets/env/player_car.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 3400.0,
			"base_steer": 0.44,
			"base_brake": 180.0,
			"base_nitro_boost": 1.75,
			"base_grip": 2.8,
			"body_color": Color(0.28, 0.3, 0.33),
			"wing_style": "ducktail",
			"tail_style": "bar",
			"tail_x": 0.65, "tail_y": 0.66, "tail_z": -2.06,
			"head_x": 0.68, "head_y": 0.64, "head_z": 2.02,
			"exhaust_x": 0.48, "exhaust_y": 0.32, "exhaust_z": -2.14,
			"wheel_x": 0.96, "wheel_fz": 1.32, "wheel_rz": -1.32,
			"stat_speed": 78, "stat_accel": 76, "stat_handling": 74, "stat_nitro": 72
		},
		{
			"id": "gtr_r35",
			"name": "GT-R R35 Street",
			"tag": "AWD Monster",
			"price": 65000,
			"glb_paths": ["res://assets/cars/car_gtr.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 4100.0,
			"base_steer": 0.43,
			"base_brake": 210.0,
			"base_nitro_boost": 1.88,
			"base_grip": 3.3,
			"body_color": Color(0.72, 0.75, 0.79),
			"wing_style": "gt_high",
			"tail_style": "quad",
			"tail_x": 0.66, "tail_y": 0.72, "tail_z": -2.2,
			"head_x": 0.72, "head_y": 0.6, "head_z": 2.2,
			"exhaust_x": 0.56, "exhaust_y": 0.32, "exhaust_z": -2.25,
			"wheel_x": 1.0, "wheel_fz": 1.4, "wheel_rz": -1.36,
			"stat_speed": 92, "stat_accel": 90, "stat_handling": 86, "stat_nitro": 84
		},
		{
			"id": "supra_mk4",
			"name": "Supra MK4 Drift",
			"tag": "Legend JDM",
			"price": 45000,
			"glb_paths": ["res://assets/cars/car_supra.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 3750.0,
			"base_steer": 0.47,
			"base_brake": 190.0,
			"base_nitro_boost": 1.92,
			"base_grip": 2.65,
			"body_color": Color(0.92, 0.42, 0.08),
			"wing_style": "arch",
			"tail_style": "quad",
			"tail_x": 0.62, "tail_y": 0.64, "tail_z": -2.14,
			"head_x": 0.68, "head_y": 0.58, "head_z": 2.16,
			"exhaust_x": 0.48, "exhaust_y": 0.3, "exhaust_z": -2.18,
			"wheel_x": 0.98, "wheel_fz": 1.36, "wheel_rz": -1.34,
			"stat_speed": 88, "stat_accel": 82, "stat_handling": 80, "stat_nitro": 90
		},
		{
			"id": "rx7_fd",
			"name": "RX-7 FD3S Touge",
			"tag": "Ringan & Lincah",
			"price": 38000,
			"glb_paths": ["res://assets/cars/car_rx7.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 3500.0,
			"base_steer": 0.5,
			"base_brake": 185.0,
			"base_nitro_boost": 1.82,
			"base_grip": 2.95,
			"body_color": Color(0.84, 0.1, 0.14),
			"wing_style": "ducktail",
			"tail_style": "bar",
			"tail_x": 0.6, "tail_y": 0.62, "tail_z": -2.08,
			"head_x": 0.65, "head_y": 0.54, "head_z": 2.1,
			"exhaust_x": 0.44, "exhaust_y": 0.3, "exhaust_z": -2.12,
			"wheel_x": 0.96, "wheel_fz": 1.32, "wheel_rz": -1.32,
			"stat_speed": 80, "stat_accel": 84, "stat_handling": 94, "stat_nitro": 78
		},
		{
			"id": "evo_ix",
			"name": "Lancer Evo IX MR",
			"tag": "Street Rally",
			"price": 32000,
			"glb_paths": ["res://assets/cars/car_evo.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 3600.0,
			"base_steer": 0.46,
			"base_brake": 205.0,
			"base_nitro_boost": 1.78,
			"base_grip": 3.4,
			"body_color": Color(0.12, 0.32, 0.78),
			"wing_style": "gt_high",
			"tail_style": "twin",
			"tail_x": 0.64, "tail_y": 0.74, "tail_z": -2.12,
			"head_x": 0.68, "head_y": 0.66, "head_z": 2.12,
			"exhaust_x": 0.52, "exhaust_y": 0.32, "exhaust_z": -2.16,
			"wheel_x": 0.96, "wheel_fz": 1.35, "wheel_rz": -1.35,
			"stat_speed": 81, "stat_accel": 88, "stat_handling": 89, "stat_nitro": 75
		},
		{
			"id": "civic_r",
			"name": "Civic Type R Street",
			"tag": "Harian Kencang",
			"price": 22000,
			"glb_paths": ["res://assets/cars/car_civic.glb"],
			"model_scale": 1.0,
			"model_rot_y": 0.0,
			"model_offset_y": 0.0,
			"base_engine": 3150.0,
			"base_steer": 0.48,
			"base_brake": 190.0,
			"base_nitro_boost": 1.74,
			"base_grip": 3.1,
			"body_color": Color(0.92, 0.92, 0.9),
			"wing_style": "lip",
			"tail_style": "twin",
			"tail_x": 0.64, "tail_y": 0.76, "tail_z": -2.06,
			"head_x": 0.66, "head_y": 0.64, "head_z": 2.08,
			"exhaust_x": 0.25, "exhaust_y": 0.32, "exhaust_z": -2.1,
			"wheel_x": 0.94, "wheel_fz": 1.32, "wheel_rz": -1.3,
			"stat_speed": 72, "stat_accel": 75, "stat_handling": 85, "stat_nitro": 74
		}
	]

static func get_tracks() -> Array:
	return [
		{
			"id": "suramadu_sprint",
			"name": "Suramadu Sprint",
			"desc": "Balap 1.8 km lurus melewati 2 pilon utama Jembatan Suramadu",
			"length_label": "1.8 KM",
			"reward": 18000,
			"is_sandbox": false,
			"spawn_z": -240.0,
			"finish_z": 1560.0
		},
		{
			"id": "suramadu_long",
			"name": "Suramadu Ekspres",
			"desc": "Trek 3.6 km untuk tes top speed & nitro melewati 4 menara pilon",
			"length_label": "3.6 KM",
			"reward": 30000,
			"is_sandbox": false,
			"spawn_z": -240.0,
			"finish_z": 3360.0
		},
		{
			"id": "madura_coastal",
			"name": "Pesisir Bangkalan",
			"desc": "Jembatan Suramadu langsung tembus boulevard pesisir, kota & finis",
			"length_label": "2.0 KM",
			"reward": 24000,
			"is_sandbox": false,
			"spawn_z": -240.0,
			"finish_z": 1760.0
		},
		{
			"id": "madura_sandbox",
			"name": "Sandbox Pulau Madura",
			"desc": "Jelajah bebas: Suramadu, Bundaran, Kota, Masjid, Dermaga, Pantai & Bukit",
			"length_label": "BEBAS",
			"reward": 0,
			"is_sandbox": true,
			"spawn_z": -240.0,
			"finish_z": 99999.0
		}
	]

static func get_paints() -> Array:
	return [
		{"id": "original", "name": "Asli", "color": Color(0.55, 0.58, 0.62)},
		{"id": "silver", "name": "Silver", "color": Color(0.76, 0.79, 0.84)},
		{"id": "crimson", "name": "Merah", "color": Color(0.84, 0.1, 0.14)},
		{"id": "midnight_blue", "name": "Biru", "color": Color(0.1, 0.28, 0.78)},
		{"id": "emerald", "name": "Hijau", "color": Color(0.08, 0.58, 0.34)},
		{"id": "sunburst", "name": "Kuning", "color": Color(0.95, 0.72, 0.08)},
		{"id": "matte_black", "name": "Hitam", "color": Color(0.1, 0.11, 0.13)}
	]

static func get_underglows() -> Array:
	return [
		{"id": "off", "name": "Mati", "color": Color(0.0, 0.0, 0.0, 0.0)},
		{"id": "red", "name": "Merah", "color": Color(1.0, 0.08, 0.14, 1.0)},
		{"id": "cyan", "name": "Cyan", "color": Color(0.08, 0.85, 1.0, 1.0)},
		{"id": "purple", "name": "Ungu", "color": Color(0.72, 0.15, 1.0, 1.0)},
		{"id": "green", "name": "Hijau", "color": Color(0.15, 1.0, 0.35, 1.0)},
		{"id": "amber", "name": "Oranye", "color": Color(1.0, 0.52, 0.08, 1.0)}
	]

static func get_time_modes() -> Array:
	return [
		{"id": "day", "name": "Siang Terang"},
		{"id": "sunset", "name": "Sore Emas"},
		{"id": "night", "name": "Malam Neon"}
	]

static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		cash = int(cfg.get_value("player", "cash", 250000))
		var saved_owned: Variant = cfg.get_value("player", "owned_cars", ["porsche_930"])
		owned_cars.clear()
		if saved_owned is Array:
			for c in saved_owned:
				owned_cars.append(str(c))
		if owned_cars.is_empty():
			owned_cars.append("porsche_930")
		selected_car_id = str(cfg.get_value("player", "selected_car_id", "porsche_930"))
		selected_track_id = str(cfg.get_value("player", "selected_track_id", "suramadu_sprint"))
		time_mode = str(cfg.get_value("env", "time_mode", "day"))
		use_custom_hdri = bool(cfg.get_value("env", "use_custom_hdri", false))
		paint_id = str(cfg.get_value("mod", "paint_id", "original"))
		underglow_id = str(cfg.get_value("mod", "underglow_id", "off"))
		extra_spoiler = bool(cfg.get_value("mod", "extra_spoiler", false))
		cam_recenter = bool(cfg.get_value("cam", "recenter", true))
		var saved_upg: Variant = cfg.get_value("mod", "upgrades", {})
		if saved_upg is Dictionary:
			upgrades = saved_upg.duplicate(true)

static func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "cash", cash)
	cfg.set_value("player", "owned_cars", owned_cars)
	cfg.set_value("player", "selected_car_id", selected_car_id)
	cfg.set_value("player", "selected_track_id", selected_track_id)
	cfg.set_value("env", "time_mode", time_mode)
	cfg.set_value("env", "use_custom_hdri", use_custom_hdri)
	cfg.set_value("mod", "paint_id", paint_id)
	cfg.set_value("mod", "underglow_id", underglow_id)
	cfg.set_value("mod", "extra_spoiler", extra_spoiler)
	cfg.set_value("cam", "recenter", cam_recenter)
	cfg.set_value("mod", "upgrades", upgrades)
	cfg.save(SAVE_PATH)

static func get_car(car_id: String = "") -> Dictionary:
	load_data()
	var target := car_id if car_id != "" else selected_car_id
	for c in get_cars():
		if str(c["id"]) == target:
			return c
	return get_cars()[0]

static func get_track(track_id: String = "") -> Dictionary:
	load_data()
	var target := track_id if track_id != "" else selected_track_id
	for t in get_tracks():
		if str(t["id"]) == target:
			return t
	return get_tracks()[0]

static func get_paint(pid: String = "") -> Dictionary:
	load_data()
	var target := pid if pid != "" else paint_id
	for p in get_paints():
		if str(p["id"]) == target:
			return p
	return get_paints()[0]

static func get_underglow(uid: String = "") -> Dictionary:
	load_data()
	var target := uid if uid != "" else underglow_id
	for u in get_underglows():
		if str(u["id"]) == target:
			return u
	return get_underglows()[0]

static func is_car_owned(car_id: String) -> bool:
	load_data()
	return owned_cars.has(car_id)

static func buy_car(car_id: String) -> bool:
	load_data()
	if owned_cars.has(car_id):
		return true
	var car := get_car(car_id)
	var price := int(car["price"])
	if cash < price:
		return false
	cash -= price
	owned_cars.append(car_id)
	selected_car_id = car_id
	save_data()
	return true

static func get_upgrade_level(car_id: String, stat_key: String) -> int:
	load_data()
	if not upgrades.has(car_id):
		return 1
	var car_u: Dictionary = upgrades[car_id]
	return int(car_u.get(stat_key, 1))

static func get_upgrade_cost(current_level: int) -> int:
	return 8000 + (current_level - 1) * 9000

static func buy_upgrade(car_id: String, stat_key: String) -> bool:
	load_data()
	var lv := get_upgrade_level(car_id, stat_key)
	if lv >= 5:
		return false
	var cost := get_upgrade_cost(lv)
	if cash < cost:
		return false
	cash -= cost
	if not upgrades.has(car_id):
		upgrades[car_id] = {}
	var car_u: Dictionary = upgrades[car_id]
	car_u[stat_key] = lv + 1
	upgrades[car_id] = car_u
	save_data()
	return true

static func add_cash(amount: int) -> void:
	load_data()
	cash += amount
	save_data()

static func get_effective_stats(car_id: String = "") -> Dictionary:
	var c := get_car(car_id)
	var cid := str(c["id"])
	var lv_eng := get_upgrade_level(cid, "engine")
	var lv_trb := get_upgrade_level(cid, "turbo")
	var lv_grp := get_upgrade_level(cid, "grip")
	var lv_sus := get_upgrade_level(cid, "suspension")
	return {
		"engine_force": float(c["base_engine"]) * (1.0 + (lv_eng - 1) * 0.14),
		"nitro_boost": float(c["base_nitro_boost"]) + (lv_trb - 1) * 0.1,
		"nitro_drain": maxf(13.0, 24.0 - (lv_trb - 1) * 2.2),
		"grip": float(c["base_grip"]) + (lv_grp - 1) * 0.25,
		"brake": float(c["base_brake"]) * (1.0 + (lv_grp - 1) * 0.12),
		"steer_angle": float(c["base_steer"]) + (lv_sus - 1) * 0.02,
		"stiffness": 50.0 + (lv_sus - 1) * 6.0,
		"speed_bar": mini(100, int(c["stat_speed"]) + (lv_eng - 1) * 4),
		"accel_bar": mini(100, int(c["stat_accel"]) + (lv_eng - 1) * 3 + (lv_trb - 1) * 2),
		"handle_bar": mini(100, int(c["stat_handling"]) + (lv_grp - 1) * 2 + (lv_sus - 1) * 3),
		"nitro_bar": mini(100, int(c["stat_nitro"]) + (lv_trb - 1) * 5)
	}
