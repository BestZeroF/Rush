extends Node

## Gestor de sesión de speedrun de Rush.
## Contrato innegociable: al morir el jugador, el cronómetro elapsed_time_sec NUNCA se detiene ni retrocede.
## El Quick Restart resetea nodos en SignalBus.GRUPO_RESETTABLE sin usar reload_current_scene().

var elapsed_time_sec: float = 0.0
var current_level_id: String = ""
var is_run_active: bool = false
var deaths_count: int = 0
var active_checkpoint_index: int = 0
var active_spawn_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	if not SignalBus.player_died.is_connected(_on_player_died):
		SignalBus.player_died.connect(_on_player_died)
	if not SignalBus.checkpoint_reached.is_connected(_on_checkpoint_reached):
		SignalBus.checkpoint_reached.connect(_on_checkpoint_reached)


func _physics_process(delta: float) -> void:
	if is_run_active and not get_tree().paused:
		elapsed_time_sec += delta


func start_level(level_id: String, initial_spawn: Vector2 = Vector2.ZERO) -> void:
	current_level_id = level_id
	elapsed_time_sec = 0.0
	deaths_count = 0
	active_checkpoint_index = 0
	active_spawn_position = initial_spawn
	is_run_active = true
	SignalBus.level_started.emit(level_id)


func stop_run() -> void:
	is_run_active = false


func _on_player_died(_reason: String) -> void:
	if is_run_active:
		deaths_count += 1
	# Contrato del GDD: NO detener ni retroceder elapsed_time_sec al morir.


func _on_checkpoint_reached(checkpoint_index: int, spawn_position: Vector2) -> void:
	if checkpoint_index >= active_checkpoint_index:
		active_checkpoint_index = checkpoint_index
		active_spawn_position = spawn_position


func trigger_quick_restart() -> void:
	elapsed_time_sec = 0.0
	deaths_count = 0
	active_checkpoint_index = 0
	is_run_active = true

	var resettables: Array[Node] = get_tree().get_nodes_in_group(SignalBus.GRUPO_RESETTABLE)
	for node: Node in resettables:
		if is_instance_valid(node) and node.has_method("reset"):
			node.call("reset")

	SignalBus.level_quick_restarted.emit(current_level_id)


func complete_level() -> Dictionary:
	is_run_active = false
	var level_cfg: LevelConfig = LevelDatabase.get_level(current_level_id)
	var medal: String = MedalThresholds.MEDAL_NONE
	if level_cfg != null and level_cfg.medals != null:
		medal = level_cfg.medals.evaluate_medal(elapsed_time_sec)

	var is_new_best: bool = false
	if not current_level_id.is_empty():
		is_new_best = SaveManager.record_level_completion(
			current_level_id,
			elapsed_time_sec,
			medal,
			deaths_count
		)

	var summary: Dictionary = {
		"level_id": current_level_id,
		"time_sec": elapsed_time_sec,
		"medal": medal,
		"deaths": deaths_count,
		"is_new_best": is_new_best,
	}
	SignalBus.level_completed.emit(summary)
	return summary
