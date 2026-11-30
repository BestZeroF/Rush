class_name LevelBase
extends Node2D

## Clase base reutilizable para todos los circuitos de Rush.
## Instancia Player, GhostRunner, HUD, PauseMenu, LevelResultsScreen y VoidHazardArea,
## actualiza el progreso del nivel, gestiona quick_restart (R) y coordina la meta y rango de estilo.

const PLAYER_SCENE_PATH: String = "res://scenes/player/Player.tscn"
const GHOST_RUNNER_SCENE_PATH: String = "res://scenes/player/GhostRunner.tscn"
const HUD_SCENE_PATH: String = "res://scenes/main/HUD.tscn"
const PAUSE_MENU_SCENE_PATH: String = "res://scenes/main/PauseMenu.tscn"
const RESULTS_SCREEN_SCENE_PATH: String = "res://scenes/main/LevelResultsScreen.tscn"

const VAULT_OBSTACLE_SCENE_PATH: String = "res://scenes/obstacles/VaultObstacle.tscn"
const SCAFFOLD_SCENE_PATH: String = "res://scenes/obstacles/CollapsibleScaffold.tscn"
const CHECKPOINT_SCENE_PATH: String = "res://scenes/obstacles/CheckpointAntenna.tscn"
const FINISH_BEACON_SCENE_PATH: String = "res://scenes/obstacles/FinishBeacon.tscn"

@export var level_id: String = "level_01"
@export var level_start_x: float = 0.0
@export var level_finish_x: float = 34000.0
@export var kill_y: float = 1200.0
@export var player_spawn_position: Vector2 = Vector2(180.0, 0.0)

var level_config: LevelConfig = null
var player: PlayerController = null
var ghost_runner: GhostRunner = null
var hud: RushHUD = null
var pause_menu: PauseMenu = null
var results_screen: LevelResultsScreen = null
var void_hazard_area: Area2D = null

var parallax_layers: Array[Parallax2D] = []
var checkpoints: Array[CheckpointAntenna] = []
var vault_obstacles: Array[VaultObstacle] = []
var scaffolds: Array[CollapsibleScaffold] = []
var finish_beacon: FinishBeacon = null

var max_combo_reached: int = 1
var _level_finished: bool = false
var _last_completion_summary: Dictionary = {}


func _ready() -> void:
	get_tree().paused = false
	level_config = LevelDatabase.get_level(level_id)

	_build_level_geometry()
	_build_void_hazard_area()
	_spawn_runtime_actors_and_ui()
	_connect_level_signals()

	if finish_beacon != null and not finish_beacon.finish_reached.is_connected(_on_finish_reached):
		finish_beacon.finish_reached.connect(_on_finish_reached)

	_begin_level_session()


func _exit_tree() -> void:
	if SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.disconnect(_on_combo_changed)
	if SignalBus.level_quick_restarted.is_connected(_on_level_quick_restarted):
		SignalBus.level_quick_restarted.disconnect(_on_level_quick_restarted)
	if finish_beacon != null and is_instance_valid(finish_beacon) and finish_beacon.finish_reached.is_connected(_on_finish_reached):
		finish_beacon.finish_reached.disconnect(_on_finish_reached)


func _build_level_geometry() -> void:
	pass


func _build_void_hazard_area() -> void:
	void_hazard_area = Area2D.new()
	void_hazard_area.name = "VoidHazardArea"
	void_hazard_area.collision_layer = SignalBus.LAYER_PELIGROS
	void_hazard_area.collision_mask = SignalBus.LAYER_JUGADOR
	void_hazard_area.monitoring = true
	void_hazard_area.monitorable = false
	void_hazard_area.add_to_group(SignalBus.GRUPO_HAZARDS)
	add_child(void_hazard_area)

	var span_width: float = maxf(level_finish_x - level_start_x, 2000.0) + 6000.0
	var center_x: float = (level_start_x + level_finish_x) * 0.5
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(span_width, 400.0)

	var col: CollisionShape2D = CollisionShape2D.new()
	col.name = "VoidHazardCollider"
	col.shape = shape
	col.position = Vector2(center_x, kill_y + 200.0)
	void_hazard_area.add_child(col)
	void_hazard_area.body_entered.connect(_on_void_body_entered)


func _spawn_runtime_actors_and_ui() -> void:
	var ghost_packed: PackedScene = ResourceLoader.load(GHOST_RUNNER_SCENE_PATH) as PackedScene
	if ghost_packed != null:
		ghost_runner = ghost_packed.instantiate() as GhostRunner
		if ghost_runner != null:
			ghost_runner.position = player_spawn_position
			ghost_runner.z_index = 4
			add_child(ghost_runner)

	var player_packed: PackedScene = ResourceLoader.load(PLAYER_SCENE_PATH) as PackedScene
	if player_packed != null:
		player = player_packed.instantiate() as PlayerController
		if player != null:
			player.position = player_spawn_position
			player.z_index = 5
			add_child(player)
			player.spawn_position = player_spawn_position
			player.active_checkpoint_position = player_spawn_position

	var hud_packed: PackedScene = ResourceLoader.load(HUD_SCENE_PATH) as PackedScene
	if hud_packed != null:
		hud = hud_packed.instantiate() as RushHUD
		if hud != null:
			add_child(hud)
			hud.configure_for_level(level_id, player)

	var pause_packed: PackedScene = ResourceLoader.load(PAUSE_MENU_SCENE_PATH) as PackedScene
	if pause_packed != null:
		pause_menu = pause_packed.instantiate() as PauseMenu
		if pause_menu != null:
			add_child(pause_menu)

	var results_packed: PackedScene = ResourceLoader.load(RESULTS_SCREEN_SCENE_PATH) as PackedScene
	if results_packed != null:
		results_screen = results_packed.instantiate() as LevelResultsScreen
		if results_screen != null:
			add_child(results_screen)


func _connect_level_signals() -> void:
	if not SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.connect(_on_combo_changed)
	if not SignalBus.level_quick_restarted.is_connected(_on_level_quick_restarted):
		SignalBus.level_quick_restarted.connect(_on_level_quick_restarted)


func _begin_level_session() -> void:
	_level_finished = false
	max_combo_reached = 1
	_last_completion_summary = {}

	GameManager.start_level(level_id, player_spawn_position)
	GhostManager.load_ghost(level_id)
	GhostManager.start_recording(level_id)
	SignalBus.level_progress_changed.emit(0.0)


func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return

	var total_span: float = maxf(1.0, level_finish_x - level_start_x)
	var progress_ratio: float = clampf((player.global_position.x - level_start_x) / total_span, 0.0, 1.0)
	SignalBus.level_progress_changed.emit(progress_ratio)

	if not _level_finished and not player.is_respawning() and player.global_position.y >= kill_y:
		player.die("void")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quick_restart"):
		if pause_menu != null and pause_menu.is_pause_open():
			pause_menu.close_pause()
		if results_screen != null and results_screen.is_results_visible():
			results_screen.hide_results()
		get_tree().paused = false
		GameManager.trigger_quick_restart()
		get_viewport().set_input_as_handled()


func _on_void_body_entered(body: Node2D) -> void:
	if _level_finished:
		return
	if body is PlayerController:
		(body as PlayerController).die("void")


func _on_combo_changed(multiplier: int, _trick_name: String) -> void:
	max_combo_reached = maxi(max_combo_reached, multiplier)


func _on_level_quick_restarted(_restarted_level_id: String) -> void:
	_level_finished = false
	max_combo_reached = 1
	_last_completion_summary = {}
	get_tree().paused = false
	GhostManager.load_ghost(level_id)
	GhostManager.start_recording(level_id)
	SignalBus.level_progress_changed.emit(0.0)


func _on_finish_reached(_finishing_player: PlayerController) -> void:
	complete_current_run()


static func compute_style_grade(deaths: int, max_combo: int) -> String:
	if deaths == 0 and max_combo >= 4:
		return "S"
	if deaths <= 1 and max_combo >= 3:
		return "A"
	if deaths <= 2 and max_combo >= 2:
		return "B"
	return "C"


func complete_current_run() -> Dictionary:
	if _level_finished:
		return _last_completion_summary.duplicate(true)
	_level_finished = true

	var style_grade: String = compute_style_grade(GameManager.deaths_count, max_combo_reached)
	var recorded_ghost: GhostRecording = GhostManager.stop_recording(GameManager.elapsed_time_sec)
	var had_prev_ghost: bool = not SaveManager.get_ghost_metadata(level_id).is_empty()

	if results_screen != null:
		results_screen.prepare_run_metrics(style_grade, max_combo_reached, false)

	var summary: Dictionary = GameManager.complete_level()
	var is_new_best: bool = bool(summary.get("is_new_best", false))
	var ghost_saved: bool = false
	if recorded_ghost != null and (is_new_best or not had_prev_ghost):
		if recorded_ghost.samples.is_empty() and player != null:
			recorded_ghost.samples.append({
				"t": 0.0,
				"x": player_spawn_position.x,
				"y": player_spawn_position.y,
				"vx": 0.0,
				"vy": 0.0,
				"state": "Run",
				"facing": 1,
			})
			recorded_ghost.samples.append({
				"t": maxf(GameManager.elapsed_time_sec, 0.01),
				"x": player.global_position.x,
				"y": player.global_position.y,
				"vx": player.velocity.x,
				"vy": player.velocity.y,
				"state": "Run",
				"facing": player.facing_dir,
			})
		ghost_saved = GhostManager.save_ghost(recorded_ghost)

	summary["style_grade"] = style_grade
	summary["max_combo"] = max_combo_reached
	summary["ghost_saved"] = ghost_saved
	_last_completion_summary = summary.duplicate(true)

	if results_screen != null:
		results_screen.update_ghost_saved_flag(ghost_saved)

	return summary


func get_last_completion_summary() -> Dictionary:
	return _last_completion_summary.duplicate(true)


# --- Helpers de construcción geométrica e interactivos reutilizables ---

func _add_solid_platform(
	parent_node: Node,
	x_start: float,
	x_end: float,
	top_y: float,
	height: float,
	fill_color: Color,
	trim_color: Color,
	trim_width: float = 4.0
) -> StaticBody2D:
	var width: float = maxf(x_end - x_start, 24.0)
	var safe_h: float = maxf(height, 24.0)

	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = Vector2(x_start, top_y)
	parent_node.add_child(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(width, safe_h)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(width * 0.5, safe_h * 0.5)
	body.add_child(col)

	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	poly.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(width, 0.0),
		Vector2(width, safe_h),
		Vector2(0.0, safe_h),
	])
	body.add_child(poly)

	var trim: Line2D = Line2D.new()
	trim.width = trim_width
	trim.default_color = trim_color
	trim.points = PackedVector2Array([Vector2(0.0, trim_width * 0.5), Vector2(width, trim_width * 0.5)])
	body.add_child(trim)
	return body


func _add_slope_roof(
	parent_node: Node,
	x_start: float,
	y_start: float,
	x_end: float,
	y_end: float,
	thickness: float,
	fill_color: Color,
	trim_color: Color
) -> StaticBody2D:
	var dx: float = maxf(x_end - x_start, 48.0)
	var dy: float = y_end - y_start
	var safe_t: float = maxf(thickness, 36.0)

	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = Vector2(x_start, y_start)
	parent_node.add_child(body)

	var verts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(dx, dy),
		Vector2(dx, dy + safe_t),
		Vector2(0.0, safe_t),
	])
	var col: CollisionPolygon2D = CollisionPolygon2D.new()
	col.polygon = verts
	body.add_child(col)

	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	poly.polygon = verts
	body.add_child(poly)

	# Franja amarillo/ámbar industrial señalizando deslizamiento acelerado
	var trim: Line2D = Line2D.new()
	trim.width = 5.0
	trim.default_color = trim_color
	trim.points = PackedVector2Array([Vector2(0.0, 2.0), Vector2(dx, dy + 2.0)])
	body.add_child(trim)
	return body


func _add_overhead_duct(
	parent_node: Node,
	x_start: float,
	x_end: float,
	bottom_y: float,
	thickness: float,
	body_color: Color
) -> StaticBody2D:
	var width: float = maxf(x_end - x_start, 64.0)
	var safe_t: float = maxf(thickness, 32.0)

	var body: StaticBody2D = StaticBody2D.new()
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = Vector2(x_start, bottom_y - safe_t)
	parent_node.add_child(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(width, safe_t)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(width * 0.5, safe_t * 0.5)
	body.add_child(col)

	var poly: Polygon2D = Polygon2D.new()
	poly.color = body_color
	poly.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(width, 0.0),
		Vector2(width, safe_t),
		Vector2(0.0, safe_t),
	])
	body.add_child(poly)

	# Borde inferior amarillo/ámbar industrial para lectura rápida de Slide
	var amber_edge: Line2D = Line2D.new()
	amber_edge.width = 5.0
	amber_edge.default_color = UIKit.COLOR_AMBER
	amber_edge.points = PackedVector2Array([
		Vector2(0.0, safe_t - 2.5),
		Vector2(width, safe_t - 2.5),
	])
	body.add_child(amber_edge)
	return body


func _spawn_vault_obstacle(
	parent_node: Node,
	pos: Vector2,
	obs_size: Vector2,
	variant: String
) -> VaultObstacle:
	var packed: PackedScene = ResourceLoader.load(VAULT_OBSTACLE_SCENE_PATH) as PackedScene
	var obs: VaultObstacle = packed.instantiate() as VaultObstacle
	obs.position = pos
	obs.obstacle_size = obs_size
	obs.visual_variant = variant
	parent_node.add_child(obs)
	vault_obstacles.append(obs)
	return obs


func _spawn_collapsible_scaffold(
	parent_node: Node,
	center_pos: Vector2,
	plat_size: Vector2,
	collapse_delay: float = 0.80
) -> CollapsibleScaffold:
	var packed: PackedScene = ResourceLoader.load(SCAFFOLD_SCENE_PATH) as PackedScene
	var scaf: CollapsibleScaffold = packed.instantiate() as CollapsibleScaffold
	scaf.position = center_pos
	scaf.platform_size = plat_size
	scaf.collapse_delay_sec = collapse_delay
	parent_node.add_child(scaf)
	scaffolds.append(scaf)
	return scaf


func _spawn_checkpoint(parent_node: Node, pos: Vector2, idx: int) -> CheckpointAntenna:
	var packed: PackedScene = ResourceLoader.load(CHECKPOINT_SCENE_PATH) as PackedScene
	var cp: CheckpointAntenna = packed.instantiate() as CheckpointAntenna
	cp.position = pos
	cp.checkpoint_index = idx
	parent_node.add_child(cp)
	checkpoints.append(cp)
	return cp


func _spawn_finish_beacon(parent_node: Node, pos: Vector2) -> FinishBeacon:
	var packed: PackedScene = ResourceLoader.load(FINISH_BEACON_SCENE_PATH) as PackedScene
	var beacon: FinishBeacon = packed.instantiate() as FinishBeacon
	beacon.position = pos
	parent_node.add_child(beacon)
	finish_beacon = beacon
	return beacon
