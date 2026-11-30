class_name MedalThresholds
extends Resource

## Umbrales de tiempo (en segundos) para asignar medallas de speedrun.

const MEDAL_PLATINUM: String = "Platino Rush"
const MEDAL_GOLD: String = "Oro"
const MEDAL_SILVER: String = "Plata"
const MEDAL_BRONZE: String = "Bronce"
const MEDAL_NONE: String = "Sin medalla"

@export var bronze_sec: float = 95.0
@export var silver_sec: float = 75.0
@export var gold_sec: float = 58.0
@export var platinum_sec: float = 48.0


func _init(
	p_bronze_sec: float = 95.0,
	p_silver_sec: float = 75.0,
	p_gold_sec: float = 58.0,
	p_platinum_sec: float = 48.0
) -> void:
	bronze_sec = p_bronze_sec
	silver_sec = p_silver_sec
	gold_sec = p_gold_sec
	platinum_sec = p_platinum_sec


func evaluate_medal(time_sec: float) -> String:
	if time_sec <= 0.0:
		return MEDAL_NONE
	if time_sec <= platinum_sec:
		return MEDAL_PLATINUM
	if time_sec <= gold_sec:
		return MEDAL_GOLD
	if time_sec <= silver_sec:
		return MEDAL_SILVER
	if time_sec <= bronze_sec:
		return MEDAL_BRONZE
	return MEDAL_NONE
