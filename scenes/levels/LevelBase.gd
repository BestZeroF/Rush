class_name LevelBase
extends Node2D

## Clase base reutilizable para todos los circuitos de Rush.
## Instancia Player, GhostRunner, HUD, PauseMenu, LevelResultsScreen, ControlsOverlay (F1)
## y VoidHazardArea; provee helpers de arquitectura aterrizada (cero plataformas flotantes)
## y spawners comunes de obstáculos.

const PLAYER_SCENE_PATH: String = "res://scenes/player/Player.tscn"
const GHOST_RUNNER_SCENE_PATH: String = "res://scenes/player/GhostRunner.tscn"
const HUD_SCENE_PATH: String = "res://scenes/main/HUD.tscn"
const PAUSE_MENU_SCENE_PATH: String = "res://scenes/main/PauseMenu.tscn"
const RESULTS_SCREEN_SCENE_PATH: String = "res://scenes/main/LevelResultsScreen.tscn"
const CONTROLS_OVERLAY_SCENE_PATH: String = "res://scenes/main/ControlsOverlay.tscn"

const VAULT_OBSTACLE_SCENE_PATH: String = "res://scenes/obstacles/VaultObstacle.tscn"
const SCAFFOLD_SCENE_PATH: String = "res://scenes/obstacles/CollapsibleScaffold.tscn"
const CHECKPOINT_SCENE_PATH: String = "res://scenes/obstacles/CheckpointAntenna.tscn"
const FINISH_BEACON_SCENE_PATH: String = "res://scenes/obstacles/FinishBeacon.tscn"
const SWING_BAR_SCENE_PATH: String = "res://scenes/obstacles/SwingBar.tscn"
const ZIPLINE_SCENE_PATH: String = "res://scenes/obstacles/Zipline.tscn"
const UPDRAFT_FAN_SCENE_PATH: String = "res://scenes/obstacles/UpdraftFan.tscn"
const STEAM_VENT_SCENE_PATH: String = "res://scenes/obstacles/SteamVent.tscn"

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
var controls_overlay: ControlsOverlay = null
var void_hazard_area: Area2D = null

var parallax_layers: Array[Parallax2D] = []
var checkpoints: Array[CheckpointAntenna] = []
var vault_obstacles: Array[VaultObstacle] = []
var scaffolds: Array[CollapsibleScaffold] = []
var swing_bars: Array[SwingBar] = []
var ziplines: Array[Zipline] = []
var updraft_fans: Array[UpdraftFan] = []
var steam_vents: Array[SteamVent] = []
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
	AudioManager.play_level_music(level_id)


func _exit_tree() -> void:
	if AudioManager.get_current_music_key() == level_id:
		AudioManager.stop_level_audio()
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

	var controls_packed: PackedScene = ResourceLoader.load(CONTROLS_OVERLAY_SCENE_PATH) as PackedScene
	if controls_packed != null:
		controls_overlay = controls_packed.instantiate() as ControlsOverlay
		if controls_overlay != null:
			add_child(controls_overlay)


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
	AudioManager.update_wind_speed(player.velocity.length(), player.params.speed_rush)

	if not _level_finished and not player.is_respawning() and player.global_position.y >= kill_y:
		player.die("void")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and (key_ev.keycode == KEY_F1 or key_ev.physical_keycode == KEY_F1):
			var results_open: bool = results_screen != null and results_screen.is_results_visible()
			var pause_open: bool = pause_menu != null and pause_menu.is_pause_open()
			if not results_open and not pause_open and controls_overlay != null:
				controls_overlay.toggle_overlay(true)
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed(&"quick_restart"):
		if controls_overlay != null and controls_overlay.is_open():
			controls_overlay.close_overlay()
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
	if controls_overlay != null and controls_overlay.is_open():
		controls_overlay.close_overlay()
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

	if controls_overlay != null and controls_overlay.is_open():
		controls_overlay.close_overlay()

	var style_grade: String = compute_style_grade(GameManager.deaths_count, max_combo_reached)
	var finish_route: String = finish_beacon.get_last_finish_route() if finish_beacon != null else FinishBeacon.ROUTE_MID
	var recorded_ghost: GhostRecording = GhostManager.stop_recording(GameManager.elapsed_time_sec)
	var had_prev_ghost: bool = not SaveManager.get_ghost_metadata(level_id).is_empty()

	if results_screen != null:
		results_screen.prepare_run_metrics(style_grade, max_combo_reached, false, finish_route)

	var summary: Dictionary = GameManager.complete_level({
		"style_grade": style_grade,
		"max_combo": max_combo_reached,
		"finish_route": finish_route,
	})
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
	summary["finish_route"] = finish_route
	summary["ghost_saved"] = ghost_saved
	_last_completion_summary = summary.duplicate(true)

	if results_screen != null:
		results_screen.update_ghost_saved_flag(ghost_saved)

	return summary


func get_last_completion_summary() -> Dictionary:
	return _last_completion_summary.duplicate(true)


# --- Helpers de arquitectura aterrizada (cero plataformas flotantes) ---

func add_grounded_building(parent_node: Node, rect: Rect2, style: Dictionary = {}) -> StaticBody2D:
	var width: float = maxf(rect.size.x, 32.0)
	var top_y: float = rect.position.y
	var grounded_h: float = maxf((kill_y + 120.0) - top_y, maxf(rect.size.y, 48.0))
	var col_h: float = maxf(rect.size.y, grounded_h)

	var fill_color: Color = _style_color(style, "fill", Color("#3A3842"))
	var shade_color: Color = _style_color(style, "shade", fill_color.darkened(0.24))
	var trim_color: Color = _style_color(style, "trim", Color("#C2B8B0"))
	var window_color: Color = _style_color(style, "window", Color("#1F2937", 0.72))
	var pipe_color: Color = _style_color(style, "pipe", Color("#252D3A"))
	var trim_width: float = float(style.get("trim_width", 4.0))

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "GroundedBuilding"
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = Vector2(rect.position.x, top_y)
	parent_node.add_child(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(width, col_h)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(width * 0.5, col_h * 0.5)
	body.add_child(col)

	# Fachada principal hasta el fondo del cañón urbano
	var facade: Polygon2D = Polygon2D.new()
	facade.color = fill_color
	facade.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(width, 0.0),
		Vector2(width, grounded_h),
		Vector2(0.0, grounded_h),
	])
	body.add_child(facade)

	# Sombra lateral para volumen arquitectónico
	var side_shade_w: float = minf(width * 0.14, 42.0)
	var side_shade: Polygon2D = Polygon2D.new()
	side_shade.color = shade_color
	side_shade.polygon = PackedVector2Array([
		Vector2(width - side_shade_w, 0.0),
		Vector2(width, 0.0),
		Vector2(width, grounded_h),
		Vector2(width - side_shade_w, grounded_h),
	])
	body.add_child(side_shade)

	# Cornisa superior / parapeto con labio de sombra para volumen 3D
	var parapet: Polygon2D = Polygon2D.new()
	parapet.color = fill_color.lightened(0.11)
	parapet.polygon = PackedVector2Array([
		Vector2(-3.0, 0.0),
		Vector2(width + 3.0, 0.0),
		Vector2(width + 3.0, 14.0),
		Vector2(-3.0, 14.0),
	])
	body.add_child(parapet)

	var cornice_shadow: Polygon2D = Polygon2D.new()
	cornice_shadow.color = fill_color.darkened(0.34)
	cornice_shadow.polygon = PackedVector2Array([
		Vector2(0.0, 14.0),
		Vector2(width, 14.0),
		Vector2(width, 21.0),
		Vector2(0.0, 21.0),
	])
	body.add_child(cornice_shadow)

	if style.has("accent_glow") and style["accent_glow"] is Color:
		var glow_col: Color = style["accent_glow"] as Color
		var cornice_glow: Line2D = Line2D.new()
		cornice_glow.width = 2.6
		cornice_glow.default_color = glow_col
		cornice_glow.points = PackedVector2Array([Vector2(4.0, 14.0), Vector2(width - 4.0, 14.0)])
		body.add_child(cornice_glow)

	# Pilastras estructurales verticales sutiles en fachadas amplias
	var pilaster_count: int = clampi(int(floor(width / 380.0)), 0, 6)
	for p_idx: int in range(1, pilaster_count + 1):
		var px: float = width * (float(p_idx) / float(pilaster_count + 1))
		var pilaster: Polygon2D = Polygon2D.new()
		pilaster.color = fill_color.darkened(0.14)
		pilaster.polygon = PackedVector2Array([
			Vector2(px - 6.0, 21.0),
			Vector2(px + 6.0, 21.0),
			Vector2(px + 6.0, grounded_h),
			Vector2(px - 6.0, grounded_h),
		])
		body.add_child(pilaster)

	# Cuadrícula de ventanas con marcos hundidos y brillo superior (capada para 60 Hz)
	var win_cols: int = mini(int(floor((width - 48.0) / 92.0)), 13)
	var win_rows: int = mini(int(floor((grounded_h - 48.0) / 78.0)), 8)
	var frame_color: Color = fill_color.darkened(0.38)
	if win_cols > 0 and win_rows > 0:
		var step_x: float = (width - 48.0) / float(maxi(win_cols, 1))
		for r: int in range(win_rows):
			var wy: float = 34.0 + float(r) * 74.0
			for c: int in range(win_cols):
				var wx: float = 28.0 + float(c) * step_x
				var is_lit: bool = ((r + c) % 3 != 0)
				var win_frame: Polygon2D = Polygon2D.new()
				win_frame.color = frame_color
				win_frame.polygon = PackedVector2Array([
					Vector2(wx - 2.0, wy - 2.0),
					Vector2(wx + 34.0, wy - 2.0),
					Vector2(wx + 34.0, wy + 42.0),
					Vector2(wx - 2.0, wy + 42.0),
				])
				body.add_child(win_frame)

				var win: Polygon2D = Polygon2D.new()
				win.color = window_color if is_lit else window_color.darkened(0.42)
				win.polygon = PackedVector2Array([
					Vector2(wx, wy),
					Vector2(wx + 32.0, wy),
					Vector2(wx + 32.0, wy + 40.0),
					Vector2(wx, wy + 40.0),
				])
				body.add_child(win)

				if is_lit:
					var glint: Line2D = Line2D.new()
					glint.width = 2.0
					glint.default_color = Color(window_color.r, window_color.g, window_color.b, minf(window_color.a + 0.25, 0.85)).lightened(0.28)
					glint.points = PackedVector2Array([Vector2(wx + 2.0, wy + 4.0), Vector2(wx + 30.0, wy + 4.0)])
					body.add_child(glint)

	# Bajante pluvial / tubería lateral aterrizada
	var pipe: Line2D = Line2D.new()
	pipe.width = 4.0
	pipe.default_color = pipe_color
	pipe.points = PackedVector2Array([Vector2(14.0, 14.0), Vector2(14.0, grounded_h)])
	body.add_child(pipe)

	var trim: Line2D = Line2D.new()
	trim.width = trim_width
	trim.default_color = trim_color
	trim.points = PackedVector2Array([Vector2(0.0, trim_width * 0.5), Vector2(width, trim_width * 0.5)])
	body.add_child(trim)

	return body


func add_sloped_roof_building(
	parent_node: Node,
	start_pt: Vector2,
	end_pt: Vector2,
	thickness: float,
	style: Dictionary = {}
) -> StaticBody2D:
	var dx: float = maxf(end_pt.x - start_pt.x, 48.0)
	var dy: float = end_pt.y - start_pt.y
	var safe_t: float = maxf(thickness, 36.0)
	var bottom_rel_y: float = maxf((kill_y + 120.0) - start_pt.y, maxf(dy, 0.0) + safe_t)

	var roof_color: Color = _style_color(style, "roof", Color("#505A66"))
	var wall_color: Color = _style_color(style, "fill", Color("#3A3842"))
	var trim_color: Color = _style_color(style, "trim", UIKit.COLOR_AMBER)

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "SlopedRoofBuilding"
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = start_pt
	parent_node.add_child(body)

	# Fachada completa del galpón/edificio descendiendo hasta kill_y + 120
	var building_poly: Polygon2D = Polygon2D.new()
	building_poly.color = wall_color
	building_poly.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(dx, dy),
		Vector2(dx, bottom_rel_y),
		Vector2(0.0, bottom_rel_y),
	])
	body.add_child(building_poly)

	# Costillas estructurales verticales del galpón
	var rib_count: int = clampi(int(floor(dx / 180.0)), 2, 8)
	for i: int in range(1, rib_count):
		var ratio: float = float(i) / float(rib_count)
		var rx: float = dx * ratio
		var ry: float = dy * ratio
		var rib: Line2D = Line2D.new()
		rib.width = 4.0
		rib.default_color = wall_color.darkened(0.26)
		rib.points = PackedVector2Array([Vector2(rx, ry + safe_t * 0.5), Vector2(rx, bottom_rel_y)])
		body.add_child(rib)

	# Placa inclinada del techo + colisionador sólido
	var roof_verts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(dx, dy),
		Vector2(dx, dy + safe_t),
		Vector2(0.0, safe_t),
	])
	var col: CollisionPolygon2D = CollisionPolygon2D.new()
	col.polygon = roof_verts
	body.add_child(col)

	var roof_poly: Polygon2D = Polygon2D.new()
	roof_poly.color = roof_color
	roof_poly.polygon = roof_verts
	body.add_child(roof_poly)

	# Juntas metálicas transversales sobre la chapa del techo inclinado
	var seam_count: int = clampi(int(floor(dx / 140.0)), 2, 10)
	for s_i: int in range(1, seam_count):
		var sr: float = float(s_i) / float(seam_count)
		var sx: float = dx * sr
		var sy: float = dy * sr
		var seam: Line2D = Line2D.new()
		seam.width = 2.0
		seam.default_color = roof_color.lightened(0.18)
		seam.points = PackedVector2Array([Vector2(sx, sy + 4.0), Vector2(sx, sy + safe_t - 4.0)])
		body.add_child(seam)

	# Franja amarillo/ámbar industrial señalizando deslizamiento acelerado
	var trim: Line2D = Line2D.new()
	trim.width = 5.0
	trim.default_color = trim_color
	trim.points = PackedVector2Array([Vector2(0.0, 2.5), Vector2(dx, dy + 2.5)])
	body.add_child(trim)
	return body


func add_supported_bridge(
	parent_node: Node,
	rect: Rect2,
	support_bottom_y: float,
	style: Dictionary = {}
) -> StaticBody2D:
	var width: float = maxf(rect.size.x, 48.0)
	var deck_h: float = maxf(rect.size.y, 28.0)
	var fill_color: Color = _style_color(style, "fill", Color("#2B3442"))
	var trim_color: Color = _style_color(style, "trim", UIKit.COLOR_CYAN)
	var support_color: Color = _style_color(style, "support", Color("#1F2937"))
	var trim_width: float = float(style.get("trim_width", 4.0))

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "SupportedBridge"
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = rect.position
	parent_node.add_child(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(width, deck_h)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(width * 0.5, deck_h * 0.5)
	body.add_child(col)

	# Pilares y cerchas metálicas diagonales bajando hasta el edificio/viaducto inferior
	var drop_h: float = maxf(support_bottom_y - (rect.position.y + deck_h), 40.0)
	var pillar_count: int = clampi(int(ceil(width / 420.0)) + 1, 2, 6)
	for p_i: int in range(pillar_count):
		var px: float = lerpf(22.0, width - 22.0, float(p_i) / float(maxi(pillar_count - 1, 1)))
		var pillar: Line2D = Line2D.new()
		pillar.width = 12.0
		pillar.default_color = support_color
		pillar.points = PackedVector2Array([Vector2(px, deck_h), Vector2(px, deck_h + drop_h)])
		body.add_child(pillar)

		if p_i < pillar_count - 1:
			var next_px: float = lerpf(22.0, width - 22.0, float(p_i + 1) / float(maxi(pillar_count - 1, 1)))
			var truss_depth: float = minf(drop_h, 58.0)
			var brace: Line2D = Line2D.new()
			brace.width = 3.2
			brace.default_color = support_color.lightened(0.18)
			brace.points = PackedVector2Array([
				Vector2(px, deck_h + truss_depth),
				Vector2((px + next_px) * 0.5, deck_h + 4.0),
				Vector2(next_px, deck_h + truss_depth),
			])
			body.add_child(brace)

	# Tablero del puente / pasarela
	var deck_poly: Polygon2D = Polygon2D.new()
	deck_poly.color = fill_color
	deck_poly.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(width, 0.0),
		Vector2(width, deck_h),
		Vector2(0.0, deck_h),
	])
	body.add_child(deck_poly)

	var trim: Line2D = Line2D.new()
	trim.width = trim_width
	trim.default_color = trim_color
	trim.points = PackedVector2Array([Vector2(0.0, trim_width * 0.5), Vector2(width, trim_width * 0.5)])
	body.add_child(trim)
	return body


func add_anchored_structure(
	parent_node: Node,
	rect: Rect2,
	anchor_y: float,
	variant: String = "duct",
	style: Dictionary = {}
) -> StaticBody2D:
	var width: float = maxf(rect.size.x, 48.0)
	var height: float = maxf(rect.size.y, 26.0)
	var fill_color: Color = _style_color(style, "fill", Color("#2D3748"))
	var support_color: Color = _style_color(style, "support", Color("#1F2937"))
	var trim_color: Color = _style_color(style, "trim", UIKit.COLOR_AMBER)

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "AnchoredStructure_%s" % variant
	body.collision_layer = SignalBus.LAYER_TERRENO
	body.collision_mask = 0
	body.position = rect.position
	parent_node.add_child(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(width, height)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(width * 0.5, height * 0.5)
	body.add_child(col)

	var drop_to_anchor: float = anchor_y - rect.position.y
	if variant == "duct":
		# Columnas metálicas de soporte desde ambos extremos del conducto hasta la azotea inferior
		var col_bottom: float = maxf(drop_to_anchor, height + 36.0)
		for sx: float in [10.0, width - 10.0]:
			var leg: Line2D = Line2D.new()
			leg.width = 6.0
			leg.default_color = support_color
			leg.points = PackedVector2Array([Vector2(sx, height), Vector2(sx, col_bottom)])
			body.add_child(leg)
	elif variant == "billboard":
		# Armazón triangular de acero anclado al tejado
		var base_y: float = maxf(drop_to_anchor, height + 64.0)
		var frame: Line2D = Line2D.new()
		frame.width = 5.0
		frame.default_color = support_color
		frame.points = PackedVector2Array([
			Vector2(24.0, height),
			Vector2(24.0, base_y),
			Vector2(width * 0.5, height),
			Vector2(width - 24.0, base_y),
			Vector2(width - 24.0, height),
		])
		body.add_child(frame)
	else:
		# Balcón / repisa en voladizo con ménsulas diagonales conectadas al muro o suelo cercano
		var bracket_drop: float = clampf(maxf(drop_to_anchor, 64.0), 48.0, 220.0)
		var brace_l: Line2D = Line2D.new()
		brace_l.width = 5.0
		brace_l.default_color = support_color
		brace_l.points = PackedVector2Array([
			Vector2(8.0, height),
			Vector2(8.0, height + bracket_drop),
			Vector2(minf(width * 0.45, 96.0), height),
		])
		body.add_child(brace_l)

		var brace_r: Line2D = Line2D.new()
		brace_r.width = 5.0
		brace_r.default_color = support_color
		brace_r.points = PackedVector2Array([
			Vector2(width - 8.0, height),
			Vector2(width - 8.0, height + bracket_drop),
			Vector2(maxf(width * 0.55, width - 96.0), height),
		])
		body.add_child(brace_r)

	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	poly.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(width, 0.0),
		Vector2(width, height),
		Vector2(0.0, height),
	])
	body.add_child(poly)

	if variant == "duct":
		# Borde inferior ámbar para lectura inmediata de Slide
		var amber_edge: Line2D = Line2D.new()
		amber_edge.width = 5.0
		amber_edge.default_color = trim_color
		amber_edge.points = PackedVector2Array([
			Vector2(0.0, height - 2.5),
			Vector2(width, height - 2.5),
		])
		body.add_child(amber_edge)
	else:
		var top_edge: Line2D = Line2D.new()
		top_edge.width = 4.0
		top_edge.default_color = trim_color
		top_edge.points = PackedVector2Array([Vector2(0.0, 2.0), Vector2(width, 2.0)])
		body.add_child(top_edge)

	return body


func _style_color(style: Dictionary, key: String, fallback: Color) -> Color:
	if style.has(key) and style[key] is Color:
		return style[key] as Color
	return fallback


# --- Helpers de acabado visual arquitectónico por bioma (sin colisión) ---

func add_rooftop_antenna_prop(
	parent_node: Node,
	base_pos: Vector2,
	height_px: float = 112.0,
	tint: Color = Color("#545E6E"),
	beacon_color: Color = Color(0.0, 0.0, 0.0, 0.0)
) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = "RooftopAntennaProp"
	root.position = base_pos
	parent_node.add_child(root)

	var mast: Line2D = Line2D.new()
	mast.width = 3.2
	mast.default_color = tint
	mast.points = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, -height_px)])
	root.add_child(mast)

	var guy: Line2D = Line2D.new()
	guy.width = 1.4
	guy.default_color = Color(tint.r, tint.g, tint.b, 0.55)
	guy.points = PackedVector2Array([
		Vector2(-24.0, 0.0),
		Vector2(0.0, -height_px * 0.62),
		Vector2(24.0, 0.0),
	])
	root.add_child(guy)

	for bar_ratio: float in [0.58, 0.78, 0.92]:
		var by: float = -height_px * bar_ratio
		var hw: float = lerpf(22.0, 10.0, bar_ratio)
		var bar: Line2D = Line2D.new()
		bar.width = 2.0
		bar.default_color = tint.lightened(0.16)
		bar.points = PackedVector2Array([Vector2(-hw, by), Vector2(hw, by)])
		root.add_child(bar)

	if beacon_color.a > 0.01:
		var tip: Polygon2D = Polygon2D.new()
		tip.color = beacon_color
		tip.polygon = PackedVector2Array([
			Vector2(-3.5, -height_px - 3.5),
			Vector2(3.5, -height_px - 3.5),
			Vector2(3.5, -height_px + 3.5),
			Vector2(-3.5, -height_px + 3.5),
		])
		root.add_child(tip)
	return root


func add_hanging_cables_prop(
	parent_node: Node,
	start_pos: Vector2,
	end_pos: Vector2,
	sag_px: float = 34.0,
	cable_color: Color = Color("#1E2430", 0.78)
) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = "HangingCablesProp"
	parent_node.add_child(root)

	for offset_idx: int in range(2):
		var sag: float = sag_px + float(offset_idx) * 14.0
		var line: Line2D = Line2D.new()
		line.width = 2.0 if offset_idx == 0 else 1.5
		line.default_color = cable_color
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in range(9):
			var t: float = float(i) / 8.0
			var p: Vector2 = start_pos.lerp(end_pos, t)
			p.y += sin(t * PI) * sag
			pts.append(p)
		line.points = pts
		root.add_child(line)
	return root


func add_neon_vertical_sign_prop(
	parent_node: Node,
	pos: Vector2,
	label_text: String,
	neon_color: Color,
	sign_height: float = 148.0
) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = "NeonVerticalSignProp"
	root.position = pos
	parent_node.add_child(root)

	var hw: float = 24.0
	var glow_bg: Polygon2D = Polygon2D.new()
	glow_bg.color = Color(neon_color.r, neon_color.g, neon_color.b, 0.14)
	glow_bg.polygon = PackedVector2Array([
		Vector2(-hw - 6.0, -sign_height - 6.0),
		Vector2(hw + 6.0, -sign_height - 6.0),
		Vector2(hw + 6.0, 6.0),
		Vector2(-hw - 6.0, 6.0),
	])
	root.add_child(glow_bg)

	var board: Polygon2D = Polygon2D.new()
	board.color = Color("#0C1220", 0.94)
	board.polygon = PackedVector2Array([
		Vector2(-hw, -sign_height),
		Vector2(hw, -sign_height),
		Vector2(hw, 0.0),
		Vector2(-hw, 0.0),
	])
	root.add_child(board)

	var border: Line2D = Line2D.new()
	border.width = 2.6
	border.closed = true
	border.default_color = neon_color
	border.points = board.polygon
	root.add_child(border)

	var stacked: String = ""
	for ch_i: int in range(label_text.length()):
		if ch_i > 0:
			stacked += "\n"
		stacked += label_text.substr(ch_i, 1)
	var lbl: Label = UIKit.create_label(stacked, 13, neon_color, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.position = Vector2(-hw + 2.0, -sign_height + 10.0)
	lbl.size = Vector2((hw - 2.0) * 2.0, sign_height - 16.0)
	root.add_child(lbl)
	return root


func add_welding_sparks_prop(parent_node: Node, pos: Vector2) -> CPUParticles2D:
	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.name = "WeldingSparksParticles"
	sparks.position = pos
	sparks.amount = 14
	sparks.lifetime = 0.65
	sparks.emitting = true
	sparks.direction = Vector2(0.4, 0.85)
	sparks.spread = 48.0
	sparks.gravity = Vector2(0.0, 560.0)
	sparks.initial_velocity_min = 90.0
	sparks.initial_velocity_max = 210.0
	sparks.scale_amount_min = 2.2
	sparks.scale_amount_max = 4.2
	sparks.color = Color("#FFD54F", 0.92)
	parent_node.add_child(sparks)
	return sparks


# --- Helpers de construcción geométrica e interactivos reutilizables (compatibilidad) ---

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
	return add_grounded_building(
		parent_node,
		Rect2(x_start, top_y, maxf(x_end - x_start, 24.0), maxf(height, 24.0)),
		{"fill": fill_color, "trim": trim_color, "trim_width": trim_width}
	)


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
	return add_sloped_roof_building(
		parent_node,
		Vector2(x_start, y_start),
		Vector2(x_end, y_end),
		thickness,
		{"roof": fill_color, "fill": fill_color.darkened(0.22), "trim": trim_color}
	)


func _add_overhead_duct(
	parent_node: Node,
	x_start: float,
	x_end: float,
	bottom_y: float,
	thickness: float,
	body_color: Color
) -> StaticBody2D:
	var safe_t: float = maxf(thickness, 32.0)
	return add_anchored_structure(
		parent_node,
		Rect2(x_start, bottom_y - safe_t, maxf(x_end - x_start, 64.0), safe_t),
		bottom_y + 42.0,
		"duct",
		{"fill": body_color, "trim": UIKit.COLOR_AMBER}
	)


func _spawn_vault_obstacle(
	parent_node: Node,
	pos: Vector2,
	obs_size: Vector2,
	variant: String,
	size_tier: String = "auto"
) -> VaultObstacle:
	var packed: PackedScene = ResourceLoader.load(VAULT_OBSTACLE_SCENE_PATH) as PackedScene
	var obs: VaultObstacle = packed.instantiate() as VaultObstacle
	obs.position = pos
	obs.obstacle_size = obs_size
	obs.visual_variant = variant
	obs.vault_size_tier = size_tier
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


func _spawn_swing_bar(
	parent_node: Node,
	pos: Vector2,
	rope_len: float = 112.0,
	grab_rad: float = 34.0
) -> SwingBar:
	var packed: PackedScene = ResourceLoader.load(SWING_BAR_SCENE_PATH) as PackedScene
	var bar: SwingBar = packed.instantiate() as SwingBar
	bar.position = pos
	bar.rope_length = rope_len
	bar.grab_radius = grab_rad
	parent_node.add_child(bar)
	swing_bars.append(bar)
	return bar


func _spawn_zipline(
	parent_node: Node,
	start_pos: Vector2,
	end_offset: Vector2,
	theme_variant: String = "industrial"
) -> Zipline:
	var packed: PackedScene = ResourceLoader.load(ZIPLINE_SCENE_PATH) as PackedScene
	var zip: Zipline = packed.instantiate() as Zipline
	zip.position = start_pos
	zip.end_offset = end_offset
	zip.theme_variant = theme_variant
	parent_node.add_child(zip)
	ziplines.append(zip)
	return zip


func _spawn_updraft_fan(
	parent_node: Node,
	pos: Vector2,
	col_size: Vector2 = Vector2(110.0, 380.0),
	lift_accel: float = 2950.0,
	max_up_speed: float = -760.0
) -> UpdraftFan:
	var packed: PackedScene = ResourceLoader.load(UPDRAFT_FAN_SCENE_PATH) as PackedScene
	var fan: UpdraftFan = packed.instantiate() as UpdraftFan
	fan.position = pos
	fan.column_size = col_size
	fan.lift_acceleration = lift_accel
	fan.max_upward_speed = max_up_speed
	parent_node.add_child(fan)
	updraft_fans.append(fan)
	return fan


func _spawn_steam_vent(
	parent_node: Node,
	pos: Vector2,
	jet_len: float = 160.0,
	jet_w: float = 42.0,
	jet_dir: Vector2 = Vector2.UP,
	phase_offset: float = 0.0
) -> SteamVent:
	var packed: PackedScene = ResourceLoader.load(STEAM_VENT_SCENE_PATH) as PackedScene
	var vent: SteamVent = packed.instantiate() as SteamVent
	vent.position = pos
	vent.jet_length = jet_len
	vent.jet_width = jet_w
	vent.jet_direction = jet_dir
	vent.phase_offset_sec = phase_offset
	parent_node.add_child(vent)
	steam_vents.append(vent)
	return vent


func _spawn_checkpoint(parent_node: Node, pos: Vector2, idx: int) -> CheckpointAntenna:
	var packed: PackedScene = ResourceLoader.load(CHECKPOINT_SCENE_PATH) as PackedScene
	var cp: CheckpointAntenna = packed.instantiate() as CheckpointAntenna
	cp.position = pos
	cp.checkpoint_index = idx
	parent_node.add_child(cp)
	checkpoints.append(cp)
	return cp


func _spawn_finish_beacon(
	parent_node: Node,
	pos: Vector2,
	beacon_h: float = 300.0,
	high_max_y: float = -1000000.0,
	low_min_y: float = 1000000.0,
	use_multi_route: bool = false
) -> FinishBeacon:
	var packed: PackedScene = ResourceLoader.load(FINISH_BEACON_SCENE_PATH) as PackedScene
	var beacon: FinishBeacon = packed.instantiate() as FinishBeacon
	beacon.position = pos
	beacon.beacon_height = maxf(beacon_h, 300.0)
	if use_multi_route:
		beacon.high_route_max_y = high_max_y
		beacon.low_route_min_y = low_min_y
		beacon.route_thresholds_configured = true
	parent_node.add_child(beacon)
	if use_multi_route:
		beacon.configure_multi_route(beacon_h, high_max_y, low_min_y)
	finish_beacon = beacon
	return beacon


func add_route_branch_signpost(
	parent_node: Node,
	base_pos: Vector2,
	high_label: String,
	mid_label: String,
	low_label: String
) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = "RouteBranchSignpost"
	root.position = base_pos
	parent_node.add_child(root)

	var post: Line2D = Line2D.new()
	post.width = 6.0
	post.default_color = Color("#334155")
	post.points = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, -158.0)])
	root.add_child(post)

	var board: Polygon2D = Polygon2D.new()
	board.color = Color("#0D1321", 0.92)
	board.polygon = PackedVector2Array([
		Vector2(-108.0, -158.0),
		Vector2(108.0, -158.0),
		Vector2(108.0, -68.0),
		Vector2(-108.0, -68.0),
	])
	root.add_child(board)

	var border: Line2D = Line2D.new()
	border.width = 2.4
	border.closed = true
	border.default_color = UIKit.COLOR_CYAN
	border.points = board.polygon
	root.add_child(border)

	var rows: Array[Dictionary] = [
		{"txt": "▲ ALTA: " + high_label, "col": UIKit.COLOR_CYAN, "y": -152.0},
		{"txt": "► MEDIA: " + mid_label, "col": UIKit.COLOR_WHITE, "y": -124.0},
		{"txt": "▼ BAJA: " + low_label, "col": UIKit.COLOR_AMBER, "y": -96.0},
	]
	for r_dict: Dictionary in rows:
		var lbl: Label = UIKit.create_label(str(r_dict["txt"]), 11, r_dict["col"] as Color, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.position = Vector2(-100.0, float(r_dict["y"]))
		lbl.size = Vector2(200.0, 22.0)
		root.add_child(lbl)

	return root
