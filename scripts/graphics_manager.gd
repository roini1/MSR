extends Node
class_name GraphicsManager
## Madura Street Racing - Mobile Graphics Manager (Target: Helio G99 / Mali-G57 MC2)
## Mengatur Pencahayaan, Sky HDRI/Prosedural, Kabut, Glow/Bloom, Color Grading, & Preset Kualitas.

enum Quality { LOW = 0, MEDIUM = 1, HIGH = 2 }

@export var current_quality: Quality = Quality.MEDIUM
@export var hdri_path: String = "res://assets/sky/night_sky.hdr" # Opsional (Poly Haven CC0)

var world_env: WorldEnvironment
var env: Environment
var moon_light: DirectionalLight3D


func _ready() -> void:
	_setup_environment()
	_setup_moonlight()
	apply_quality(current_quality)


func _setup_environment() -> void:
	world_env = get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		add_child(world_env)

	env = Environment.new()
	world_env.environment = env

	# === LANGIT (HDRI jika ada, fallback ke Procedural Sky malam yang indah) ===
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if ResourceLoader.exists(hdri_path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(hdri_path)
		pano.energy_multiplier = 0.85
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
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# === TONEMAPPING (ACES = Standar sinematik untuk mobil malam) ===
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0

	# === KABUT (Menyamarkan ujung laut & ujung jembatan Suramadu) ===
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.22)
	env.fog_light_energy = 0.90
	env.fog_density = 0.0028
	env.fog_sky_affect = 0.45
	env.fog_aerial_perspective = 0.35

	# === COLOR GRADING (Kontras & saturasi tipis biar warna merah/biru hidup) ===
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.18


func _setup_moonlight() -> void:
	moon_light = get_node_or_null("MoonLight") as DirectionalLight3D
	if moon_light == null:
		moon_light = DirectionalLight3D.new()
		moon_light.name = "MoonLight"
		add_child(moon_light)

	moon_light.rotation_degrees = Vector3(-32.0, 28.0, 0.0)
	moon_light.light_color = Color(0.68, 0.80, 1.0)
	moon_light.light_energy = 1.25
	moon_light.shadow_bias = 0.04
	moon_light.shadow_normal_bias = 1.2
	moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon_light.directional_shadow_max_distance = 110.0


func apply_quality(q: Quality) -> void:
	current_quality = q
	var vp := get_viewport()

	match q:
		Quality.LOW:
			# Fokus FPS 60 stabil di Helio G99
			vp.scaling_3d_scale = 0.75
			vp.msaa_3d = Viewport.MSAA_DISABLED
			moon_light.shadow_enabled = false
			env.glow_enabled = false
			env.fog_density = 0.0038
			RenderingServer.directional_shadow_atlas_set_size(512, true)

		Quality.MEDIUM:
			# Rekomendasi default Helio G99 (cantik + lancar)
			vp.scaling_3d_scale = 0.90
			vp.msaa_3d = Viewport.MSAA_DISABLED
			moon_light.shadow_enabled = true
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			moon_light.directional_shadow_max_distance = 85.0
			env.glow_enabled = true
			env.glow_normalized = false
			env.glow_intensity = 0.55
			env.glow_strength = 0.95
			env.glow_bloom = 0.14
			env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			env.glow_hdr_threshold = 1.05
			env.fog_density = 0.0028
			RenderingServer.directional_shadow_atlas_set_size(1024, true)

		Quality.HIGH:
			# Kualitas foto/video terbaik di Helio G99
			vp.scaling_3d_scale = 1.0
			vp.msaa_3d = Viewport.MSAA_2X
			moon_light.shadow_enabled = true
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			moon_light.directional_shadow_max_distance = 120.0
			env.glow_enabled = true
			env.glow_normalized = false
			env.glow_intensity = 0.72
			env.glow_strength = 1.05
			env.glow_bloom = 0.18
			env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
			env.glow_hdr_threshold = 0.95
			env.fog_density = 0.0024
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
