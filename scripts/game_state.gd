extends Node

var selected_car_index := 0
var selected_mode := "suramadu" # "suramadu" atau "sandbox"

# Level upgrade (0 sampai 5)
var engine_level := 0
var handling_level := 0
var nitro_level := 0
var cash_rp := 100000
var owned_cars: Array[int] = [0]
var completed_quest_ids: Array[String] = []
var car_tint := Color(0.85, 0.85, 0.88)
var paint_custom := false
var paint_index := 0
const PAINT_COLORS: Array[Dictionary] = [
	{"name": "Original", "color": Color(0.85, 0.85, 0.88), "price": 0},
	{"name": "Merah Madura", "color": Color(0.72, 0.06, 0.08), "price": 25000},
	{"name": "Biru Suramadu", "color": Color(0.05, 0.22, 0.72), "price": 25000},
	{"name": "Kuning Garam", "color": Color(0.95, 0.72, 0.08), "price": 30000},
	{"name": "Hijau Zamrud", "color": Color(0.04, 0.45, 0.28), "price": 30000},
	{"name": "Ungu Neon", "color": Color(0.42, 0.10, 0.72), "price": 45000},
	{"name": "Hitam Pekat", "color": Color(0.03, 0.03, 0.045), "price": 20000},
	{"name": "Putih Mutiara", "color": Color(0.94, 0.95, 0.97), "price": 20000},
]
var owned_paints: Array[int] = [0]

var car_catalog: Array[Dictionary] = [
	{
		"name": "Porsche 911 (930)",
		"paths": ["res://assets/cars/player_car.glb", "res://assets/env/player_car.glb"],
		"base_force": 3200.0,
		"base_steer": 0.44,
		"base_nitro": 1.75,
		"price": 0
	},
	{
		"name": "JDM Tuner (Slot 2)",
		"paths": ["res://assets/cars/car_2.glb"],
		"base_force": 3500.0,
		"base_steer": 0.48,
		"base_nitro": 1.85,
		"price": 350000
	},
	{
		"name": "Muscle GT (Slot 3)",
		"paths": ["res://assets/cars/car_3.glb"],
		"base_force": 3800.0,
		"base_steer": 0.40,
		"base_nitro": 1.90,
		"price": 600000
	}
]


const PROGRESS_PATH := "user://msr_progress.cfg"


func _ready() -> void:
	_load_progress()


func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(PROGRESS_PATH) != OK:
		# Corrupt/missing primary save: fall back to the last good backup
		# instead of silently wiping the player's progress.
		if config.load(PROGRESS_PATH + ".bak") != OK:
			return
		push_warning("MSR: Save utama rusak, memulihkan dari backup.")
	selected_car_index = clampi(int(config.get_value("garage", "selected_car", 0)), 0, car_catalog.size() - 1)
	owned_cars.clear()
	var saved_owned_raw: Variant = config.get_value("garage", "owned_cars", [0])
	var saved_owned: Array = saved_owned_raw if saved_owned_raw is Array else [0]
	for raw_index in saved_owned:
		var car_index := int(raw_index)
		if car_index >= 0 and car_index < car_catalog.size() and not owned_cars.has(car_index):
			owned_cars.append(car_index)
	if not owned_cars.has(0):
		owned_cars.push_front(0)
	if not owned_cars.has(selected_car_index):
		selected_car_index = 0
	engine_level = clampi(int(config.get_value("garage", "engine", 0)), 0, 5)
	handling_level = clampi(int(config.get_value("garage", "handling", 0)), 0, 5)
	nitro_level = clampi(int(config.get_value("garage", "nitro", 0)), 0, 5)
	cash_rp = maxi(0, int(config.get_value("economy", "cash_rp", 100000)))
	var saved_mode := str(config.get_value("game", "mode", selected_mode)).to_lower()
	selected_mode = saved_mode if saved_mode in ["suramadu", "sandbox"] else "suramadu"
	paint_index = clampi(int(config.get_value("garage", "paint_index", 0)), 0, PAINT_COLORS.size() - 1)
	paint_custom = paint_index != 0
	car_tint = PAINT_COLORS[paint_index]["color"]
	owned_paints.clear()
	var saved_paints: Variant = config.get_value("garage", "owned_paints", [0])
	if saved_paints is Array:
		for raw_paint in saved_paints:
			var idx := int(raw_paint)
			if idx >= 0 and idx < PAINT_COLORS.size() and not owned_paints.has(idx):
				owned_paints.append(idx)
	if not owned_paints.has(0):
		owned_paints.push_front(0)
	if not owned_paints.has(paint_index):
		paint_index = 0
		paint_custom = false
	completed_quest_ids.clear()
	var saved_quests: Variant = config.get_value("quests", "completed", [])
	if saved_quests is Array:
		for raw_id in saved_quests:
			var quest_id := str(raw_id)
			if quest_id != "" and not completed_quest_ids.has(quest_id):
				completed_quest_ids.append(quest_id)


func save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("garage", "selected_car", selected_car_index)
	config.set_value("garage", "owned_cars", owned_cars)
	config.set_value("garage", "engine", engine_level)
	config.set_value("garage", "handling", handling_level)
	config.set_value("garage", "nitro", nitro_level)
	config.set_value("economy", "cash_rp", cash_rp)
	config.set_value("game", "mode", selected_mode)
	config.set_value("quests", "completed", completed_quest_ids)
	config.set_value("garage", "paint_index", paint_index)
	config.set_value("garage", "owned_paints", owned_paints)
	# Atomic-ish save: write temp, keep previous as .bak, then rename.
	var tmp_path := PROGRESS_PATH + ".tmp"
	var err := config.save(tmp_path)
	if err != OK:
		push_warning("MSR: Gagal menyimpan progres: %s" % error_string(err))
		return
	var dir := DirAccess.open("user://")
	if dir != null:
		if dir.file_exists("msr_progress.cfg"):
			dir.copy("msr_progress.cfg", "msr_progress.cfg.bak")
		if dir.file_exists("msr_progress.cfg"):
			dir.remove("msr_progress.cfg")
		err = dir.rename("msr_progress.cfg.tmp", "msr_progress.cfg")
	if err != OK:
		push_warning("MSR: Gagal menyelesaikan simpan progres: %s" % error_string(err))


func is_quest_completed(quest_id: String) -> bool:
	return completed_quest_ids.has(quest_id)


func mark_quest_completed(quest_id: String) -> bool:
	# Returns false when the quest was already rewarded, so rewards cannot
	# be farmed by leaving and re-entering the world.
	if quest_id == "" or completed_quest_ids.has(quest_id):
		return false
	completed_quest_ids.append(quest_id)
	save_progress()
	return true


func add_cash(amount: int) -> void:
	cash_rp = maxi(0, cash_rp + amount)
	save_progress()


func get_upgrade_cost(upgrade_type: String) -> int:
	match upgrade_type:
		"engine":
			return 60000 + engine_level * 40000
		"handling":
			return 50000 + handling_level * 30000
		"nitro":
			return 40000 + nitro_level * 25000
	return 0


func upgrade_engine() -> bool:
	if engine_level >= 5:
		return false
	var cost := get_upgrade_cost("engine")
	if cash_rp < cost:
		return false
	cash_rp -= cost
	engine_level += 1
	save_progress()
	return true


func upgrade_handling() -> bool:
	if handling_level >= 5:
		return false
	var cost := get_upgrade_cost("handling")
	if cash_rp < cost:
		return false
	cash_rp -= cost
	handling_level += 1
	save_progress()
	return true


func upgrade_nitro() -> bool:
	if nitro_level >= 5:
		return false
	var cost := get_upgrade_cost("nitro")
	if cash_rp < cost:
		return false
	cash_rp -= cost
	nitro_level += 1
	save_progress()
	return true

func is_car_owned(car_index: int) -> bool:
	return owned_cars.has(car_index)


func buy_car(car_index: int) -> bool:
	if car_index < 0 or car_index >= car_catalog.size() or is_car_owned(car_index):
		return false
	var price := int(car_catalog[car_index].get("price", 0))
	if cash_rp < price:
		return false
	cash_rp -= price
	owned_cars.append(car_index)
	save_progress()
	return true


func select_car(car_index: int) -> bool:
	if car_index < 0 or car_index >= car_catalog.size() or not is_car_owned(car_index):
		return false
	selected_car_index = car_index
	save_progress()
	return true


func get_selected_car() -> Dictionary:
	return car_catalog[clampi(selected_car_index, 0, car_catalog.size() - 1)]

func get_engine_force() -> float:
	return float(get_selected_car()["base_force"]) + engine_level * 450.0

func get_steer_angle() -> float:
	return float(get_selected_car()["base_steer"]) + handling_level * 0.025

func get_nitro_boost() -> float:
	return float(get_selected_car()["base_nitro"]) + nitro_level * 0.12


func cycle_paint(direction: int) -> Dictionary:
	paint_index = wrapi(paint_index + direction, 0, PAINT_COLORS.size())
	return PAINT_COLORS[paint_index]


func apply_paint() -> bool:
	# Buy (once) and apply the currently browsed paint colour.
	if not owned_paints.has(paint_index):
		var price := int(PAINT_COLORS[paint_index]["price"])
		if cash_rp < price:
			return false
		cash_rp -= price
		owned_paints.append(paint_index)
	car_tint = PAINT_COLORS[paint_index]["color"]
	paint_custom = paint_index != 0
	save_progress()
	return true
