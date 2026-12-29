extends Node

var selected_car_index := 0
var selected_mode := "suramadu" # "suramadu" atau "sandbox"

# Level upgrade (0 sampai 5)
var engine_level := 0
var handling_level := 0
var nitro_level := 0
var car_tint := Color(0.85, 0.85, 0.88)

var car_catalog: Array[Dictionary] = [
	{
		"name": "Porsche 911 (930)",
		"paths": ["res://assets/cars/player_car.glb", "res://assets/env/player_car.glb"],
		"base_force": 3200.0,
		"base_steer": 0.44,
		"base_nitro": 1.75
	},
	{
		"name": "JDM Tuner (Slot 2)",
		"paths": ["res://assets/cars/car_2.glb"],
		"base_force": 3500.0,
		"base_steer": 0.48,
		"base_nitro": 1.85
	},
	{
		"name": "Muscle GT (Slot 3)",
		"paths": ["res://assets/cars/car_3.glb"],
		"base_force": 3800.0,
		"base_steer": 0.40,
		"base_nitro": 1.90
	}
]

func get_selected_car() -> Dictionary:
	return car_catalog[clampi(selected_car_index, 0, car_catalog.size() - 1)]

func get_engine_force() -> float:
	return float(get_selected_car()["base_force"]) + engine_level * 450.0

func get_steer_angle() -> float:
	return float(get_selected_car()["base_steer"]) + handling_level * 0.025

func get_nitro_boost() -> float:
	return float(get_selected_car()["base_nitro"]) + nitro_level * 0.12
