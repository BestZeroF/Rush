extends Node

## Gestor de sesión de speedrun de Rush.
## Contrato innegociable: al morir el jugador, el cronómetro elapsed_time_sec NUNCA se detiene ni retrocede.
## El Quick Restart resetea nodos en SignalBus.GRUPO_RESETTABLE sin usar reload_current_scene().
## Gestiona además el slow-mo breve (50 ms reales) al fracturar cristal con restauración obligatoria de Engine.time_scale = 1.0.

var elapsed_time_sec: float = 0.0
var current_level_id: String = ""
var is_run_active: bool = false
var deaths_count: int = 0
var active_checkpoint_index: int = 0
var active_spawn_position: Vector2 = Vector2.ZERO

var _slowmo_active: bool = false
var _slowmo_end_usec: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	restore_time_scale()
	if not SignalBus.player_died.is_connected(_on_player_died):
		SignalBus.player_died.connect(_on_player_died)
	if not SignalBus.checkpoint_reached.is_connected(_on_checkpoint_reached):
		SignalBus.checkpoint_reached.connect(_on_checkpoint_reached)


func _exit_tree() -> void:
	restore_time_scale()


func _process(_delta: float) -> void:
	_update_slowmo()


func _physics_process(delta: float) -> void:
	_update_slowmo()
	if is_run_active and not get_tree().paused:
		var safe_scale: float = maxf(Engine.time_scale, 0.01)
		elapsed_time_sec += delta / safe_scale


func trigger_glass_slowmo(duration_real_sec: float = 0.05, scale: float = 0.35) -> void:
	if get_tree() == null or get_tree().paused:
		restore_time_scale()
		return
	var safe_duration: float = maxf(duration_real_sec, 0.0)
	var safe_scale: float = clampf(scale, 0.05, 1.0)
	if safe_duration <= 0.0001 or safe_scale >= 0.999:
		restore_time_scale()
		return

	var now_usec: int = Time.get_ticks_usec()
	var duration_usec: int = int(round(safe_duration * 1000000.0))
	var target_end_usec: int = now_usec + duration_usec
	if _slowmo_active:
		_slowmo_end_usec = maxi(_slowmo_end_usec, target_end_usec)
		Engine.time_scale = minf(Engine.time_scale, safe_scale)
	else:
		_slowmo_active = true
		_slowmo_end_usec = target_end_usec
		Engine.time_scale = safe_scale


func restore_time_scale() -> void:
	_slowmo_active = false
	_slowmo_end_usec = 0
	Engine.time_scale = 1.0


func is_slowmo_active() -> bool:
	return _slowmo_active


func _update_slowmo() -> void:
	if not _slowmo_active:
		if absf(Engine.time_scale - 1.0) > 0.0001:
			Engine.time_scale = 1.0
		return
	var paused: bool = get_tree() != null and get_tree().paused
	if paused or Time.get_ticks_usec() >= _slowmo_end_usec:
		restore_time_scale()


func start_level(level_id: String, initial_spawn: Vector2 = Vector2.ZERO) -> void:
	restore_time_scale()
	current_level_id = level_id
	elapsed_time_sec = 0.0
	deaths_count = 0
	active_checkpoint_index = 0
	active_spawn_position = initial_spawn
	is_run_active = true
	SignalBus.level_started.emit(level_id)


func stop_run() -> void:
	restore_time_scale()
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
	restore_time_scale()
	elapsed_time_sec = 0.0
	deaths_count = 0
	active_checkpoint_index = 0
	is_run_active = true

	var resettables: Array[Node] = get_tree().get_nodes_in_group(SignalBus.GRUPO_RESETTABLE)
	for node: Node in resettables:
		if is_instance_valid(node) and node.has_method("reset"):
			node.call("reset")

	SignalBus.level_quick_restarted.emit(current_level_id)


func complete_level(extra_summary: Dictionary = {}) -> Dictionary:
	restore_time_scale()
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
	for k: Variant in extra_summary.keys():
		summary[k] = extra_summary[k]
	SignalBus.level_completed.emit(summary)
	return summary
