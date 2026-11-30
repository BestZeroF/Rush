extends Node

## Catálogo oficial de niveles de Rush (metadatos, BPM, medallas y paleta).

var _ordered_levels: Array[LevelConfig] = []
var _levels_by_id: Dictionary = {}
var _initialized: bool = false


func _init() -> void:
	_ensure_initialized()


func _ready() -> void:
	_ensure_initialized()


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true

	_ordered_levels.clear()
	_levels_by_id.clear()

	_register_level(LevelConfig.new(
		"level_01",
		"Nivel 1: azoteas del alba",
		"Amanecer industrial · Tejado en cadena, bóvedas y grúas",
		"res://scenes/levels/Level01DawnRooftops.tscn",
		128,
		MedalThresholds.new(95.0, 75.0, 58.0, 48.0),
		Color("#161E33"),
		Color("#E07A48"),
		Color("#FFB300")
	))

	_register_level(LevelConfig.new(
		"level_02",
		"Nivel 2: distrito de neón",
		"Lluvia nocturna · Superficies húmedas, cristales y barras",
		"res://scenes/levels/Level02NeonDistrict.tscn",
		158,
		MedalThresholds.new(115.0, 90.0, 72.0, 59.0),
		Color("#070B14"),
		Color("#18304F"),
		Color("#00E5FF")
	))

	_register_level(LevelConfig.new(
		"level_03",
		"Nivel 3: aguja celeste",
		"Tormenta en altura · Vientos cruzados y precisión extrema",
		"res://scenes/levels/Level03SkySpire.tscn",
		172,
		MedalThresholds.new(135.0, 105.0, 85.0, 70.0),
		Color("#0D1117"),
		Color("#3A4754"),
		Color("#FF3D3D")
	))


func _register_level(config: LevelConfig) -> void:
	_ordered_levels.append(config)
	_levels_by_id[config.level_id] = config


func get_level(level_id: String) -> LevelConfig:
	_ensure_initialized()
	if not _levels_by_id.has(level_id):
		return null
	var value: Variant = _levels_by_id[level_id]
	if value is LevelConfig:
		return value as LevelConfig
	return null


func get_all_levels() -> Array[LevelConfig]:
	_ensure_initialized()
	var copy: Array[LevelConfig] = []
	for cfg: LevelConfig in _ordered_levels:
		copy.append(cfg)
	return copy


func has_level(level_id: String) -> bool:
	_ensure_initialized()
	return _levels_by_id.has(level_id)
