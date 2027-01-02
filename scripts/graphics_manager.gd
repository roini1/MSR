extends Node
class_name GraphicsManager
## Madura Street Racing - Mobile Graphics Manager (Target: Helio G99 / Mali-G57 MC2)
## Mengatur Pencahayaan, Sky HDRI/Prosedural, Kabut, Glow/Bloom, Color Grading, & Preset Kualitas.

enum Quality { POTATO = 0, LOW = 1, MEDIUM = 2, HIGH = 3, EXTREME = 4 }

const DEFAULT_HDRI_PATH: String = "res://assets/textures/rogland_clear_night_2k.hdr"
const FALLBACK_HDRI_PATH: String = "res://assets/env/night_sky.hdr"
const SETTINGS_PATH: String = "user://msr_settings.cfg"

@export var current_quality: Quality = Quality.MEDIUM
@export var hdri_path: String = DEFAULT_HDRI_PATH # Poly Haven CC0

var world_env: WorldEnvironment
var env: Environment
var moon_light: DirectionalLight3D


static func load_saved_preset() -> String:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		var stored := str(config.get_value("graphics", "quality", "medium")).to_lower()
		if stored in ["potato", "low", "medium", "high", "extreme"]:
			return stored
	return "medium"


static func normalize_quality(preset: String) -> Quality:
	match preset.to_lower().strip_edges():
		"potato":
			return Quality.POTATO
		"low":
			return Quality.LOW
		"high":
			return Quality.HIGH
		"extreme":
			return Quality.EXTREME
		_:
			return Quality.MEDIUM


static func apply_quality_preset(viewport: Viewport, target_env: Environment, target_light: DirectionalLight3D, preset: String) -> void:
	var q: Quality = normalize_quality(preset)
	if viewport != null:
		match q:
			Quality.POTATO:
				viewport.scaling_3d_scale = 0.50
				viewport.msaa_3d = Viewport.MSAA_DISABLED
				RenderingServer.directional_shadow_atlas_set_size(512, true)
			Quality.LOW:
				viewport.scaling_3d_scale = 0.78
				viewport.msaa_3d = Viewport.MSAA_DISABLED
				RenderingServer.directional_shadow_atlas_set_size(512, true)
			Quality.HIGH:
				viewport.scaling_3d_scale = 1.0
				viewport.msaa_3d = Viewport.MSAA_2X
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
			Quality.EXTREME:
				viewport.scaling_3d_scale = 1.25
				viewport.msaa_3d = Viewport.MSAA_4X
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
			_:
				viewport.scaling_3d_scale = 0.90
				viewport.msaa_3d = Viewport.MSAA_DISABLED
				RenderingServer.directional_shadow_atlas_set_size(1024, true)

	if target_env != null:
		# Atmospheric scattering and volumetric haze are quality-scaled for Android.
		# High enables richer depth; medium uses a lighter fog volume; low disables it.
		target_env.fog_aerial_perspective = 0.42
		target_env.fog_sky_affect = 0.36
		target_env.volumetric_fog_enabled = q == Quality.HIGH or q == Quality.MEDIUM or q == Quality.EXTREME
		if target_env.volumetric_fog_enabled:
			target_env.volumetric_fog_density = 0.016 if q == Quality.EXTREME else (0.012 if q == Quality.HIGH else 0.006)
			target_env.volumetric_fog_albedo = Color(0.56, 0.66, 0.78)
			target_env.volumetric_fog_emission = Color(0.025, 0.04, 0.07)
			target_env.volumetric_fog_emission_energy = 0.12
			target_env.volumetric_fog_length = 240.0 if q == Quality.EXTREME else (180.0 if q == Quality.HIGH else 95.0)
			target_env.volumetric_fog_detail_spread = 2.0
			target_env.volumetric_fog_sky_affect = 0.28
		match q:
			Quality.POTATO:
				target_env.glow_enabled = false
				target_env.fog_density = 0.0018
			Quality.LOW:
				target_env.glow_enabled = false
				target_env.fog_density = 0.0015
			Quality.EXTREME:
				target_env.glow_enabled = true
				target_env.glow_normalized = false
				target_env.glow_intensity = 1.0
				target_env.glow_strength = 1.5
				target_env.glow_bloom = 0.32
				target_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
				target_env.glow_hdr_threshold = 0.75
				target_env.fog_density = 0.0007
			Quality.HIGH:
				target_env.glow_enabled = true
				target_env.glow_normalized = false
				target_env.glow_intensity = 0.72
				target_env.glow_strength = 1.05
				target_env.glow_bloom = 0.18
				target_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
				target_env.glow_hdr_threshold = 0.90
				target_env.fog_density = 0.0009
			_:
				target_env.glow_enabled = true
				target_env.glow_normalized = false
				target_env.glow_intensity = 0.56
				target_env.glow_strength = 0.95
				target_env.glow_bloom = 0.14
				target_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
				target_env.glow_hdr_threshold = 1.00
				target_env.fog_density = 0.0011

	if target_light != null:
		match q:
			Quality.POTATO, Quality.LOW:
				target_light.shadow_enabled = false
			Quality.HIGH, Quality.EXTREME:
				target_light.shadow_enabled = true
				target_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				target_light.directional_shadow_max_distance = 125.0
			_:
				target_light.shadow_enabled = true
				target_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				target_light.directional_shadow_max_distance = 85.0


func _ready() -> void:
	_setup_environment()
	_setup_moonlight()
	apply_quality(current_quality)


func _resolve_hdri_path() -> String:
	if hdri_path != "" and ResourceLoader.exists(hdri_path):
		return hdri_path
	if ResourceLoader.exists(DEFAULT_HDRI_PATH):
		return DEFAULT_HDRI_PATH
	if ResourceLoader.exists(FALLBACK_HDRI_PATH):
		return FALLBACK_HDRI_PATH
	return ""


func _setup_environment() -> void:
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env

	# === LANGIT (HDRI malam dengan fallback ke Procedural Sky) ===
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var resolved_hdri := _resolve_hdri_path()
	if resolved_hdri != "":
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(resolved_hdri)
		pano.energy_multiplier = 1.25
		sky.sky_material = pano
	else:
		var proc := ProceduralSkyMaterial.new()
		proc.sky_top_color = Color(0.025, 0.045, 0.11)
		proc.sky_horizon_color = Color(0.10, 0.15, 0.28)
		proc.ground_bottom_color = Color(0.015, 0.025, 0.05)
		proc.ground_horizon_color = Color(0.08, 0.12, 0.22)
		proc.sky_curve = 0.22
		proc.ground_curve = 0.12
		proc.sun_angle_max = 18.0
		sky.sky_material = proc
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.82
	env.ambient_light_energy = 1.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# === TONEMAPPING (ACES = Standar sinematik untuk mobil malam) ===
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.tonemap_white = 4.5

	# === KABUT (Menyamarkan ujung laut & ujung jembatan Suramadu) ===
	env.fog_enabled = true
	env.fog_light_color = Color(0.10, 0.16, 0.29)
	env.fog_light_energy = 0.90
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.28
	env.fog_aerial_perspective = 0.30

	# === COLOR GRADING (Kontras & saturasi tipis biar lampu & bodi hidup) ===
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.03
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.16


func _setup_moonlight() -> void:
	moon_light = get_node_or_null("MoonLight") as DirectionalLight3D
	if moon_light == null:
		moon_light = DirectionalLight3D.new()
		moon_light.name = "MoonLight"
		add_child(moon_light)

	moon_light.rotation_degrees = Vector3(-34.0, 28.0, 0.0)
	moon_light.light_color = Color(0.74, 0.85, 1.0)
	moon_light.light_energy = 1.65
	moon_light.shadow_bias = 0.04
	moon_light.shadow_normal_bias = 1.2
	moon_light.shadow_blur = 1.0
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon_light.directional_shadow_max_distance = 125.0


func apply_quality(q: Quality) -> void:
	current_quality = q
	var preset_name := "medium"
	match q:
		Quality.POTATO:
			preset_name = "potato"
		Quality.LOW:
			preset_name = "low"
		Quality.HIGH:
			preset_name = "high"
		Quality.EXTREME:
			preset_name = "extreme"
	apply_quality_preset(get_viewport(), env, moon_light, preset_name)
