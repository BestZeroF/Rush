class_name LevelConfig
extends Resource

## Configuración inmutable de un nivel jugable de Rush.

@export var level_id: String = ""
@export var display_name: String = ""
@export var subtitle: String = ""
@export var scene_path: String = ""
@export var bpm: int = 128
@export var medals: MedalThresholds = null
@export var sky_top_color: Color = Color("#0D1117")
@export var sky_bottom_color: Color = Color("#2C3E50")
@export var accent_color: Color = Color("#00E5FF")


func _init(
	p_level_id: String = "",
	p_display_name: String = "",
	p_subtitle: String = "",
	p_scene_path: String = "",
	p_bpm: int = 128,
	p_medals: MedalThresholds = null,
	p_sky_top_color: Color = Color("#0D1117"),
	p_sky_bottom_color: Color = Color("#2C3E50"),
	p_accent_color: Color = Color("#00E5FF")
) -> void:
	level_id = p_level_id
	display_name = p_display_name
	subtitle = p_subtitle
	scene_path = p_scene_path
	bpm = p_bpm
	medals = p_medals if p_medals != null else MedalThresholds.new()
	sky_top_color = p_sky_top_color
	sky_bottom_color = p_sky_bottom_color
	accent_color = p_accent_color
