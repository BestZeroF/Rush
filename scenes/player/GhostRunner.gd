class_name GhostRunner
extends Node2D

## Corredor fantasma 2D: reproduce en tiempo real la grabación cargada en GhostManager
## con silueta cian translúcida articulada y estela ligera. Permanece oculto si no existe fantasma.

const TRAIL_POINTS_MAX: int = 10

var _visual: RunnerVisual2D = null
var _trail_line: Line2D = null
var _trail_global_points: Array[Vector2] = []
var _last_state_name: StringName = StateMachine.STATE_RUN
var _state_elapsed: float = 0.0


func _ready() -> void:
	visible = false
	_build_visual()


func _build_visual() -> void:
	_trail_line = Line2D.new()
	_trail_line.name = "GhostTrailLine"
	_trail_line.width = 6.0
	_trail_line.default_color = Color(0.0, 0.90, 1.0, 0.28)
	_trail_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_trail_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_trail_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var taper: Curve = Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.05))
	_trail_line.width_curve = taper
	add_child(_trail_line)

	_visual = RunnerVisual2D.new()
	_visual.name = "GhostVisual"
	add_child(_visual)
	_visual.apply_ghost_style()


func _physics_process(delta: float) -> void:
	var rec: GhostRecording = GhostManager.playback_recording
	if rec == null or rec.samples.is_empty():
		_hide_ghost()
		return

	if not GameManager.current_level_id.is_empty() and rec.level_id != GameManager.current_level_id:
		_hide_ghost()
		return

	var sample: Dictionary = GhostManager.sample_ghost_at(GameManager.elapsed_time_sec)
	if sample.is_empty():
		_hide_ghost()
		return

	visible = true
	var pos_var: Variant = sample.get("position", global_position)
	if pos_var is Vector2:
		global_position = pos_var as Vector2

	var vel_var: Variant = sample.get("velocity", Vector2.ZERO)
	var vel: Vector2 = vel_var as Vector2 if vel_var is Vector2 else Vector2.ZERO
	var facing: int = int(sample.get("facing", 1))
	var state_str: String = str(sample.get("state", "Run"))
	var normalized_state: StringName = _normalize_state_name(state_str)

	if normalized_state != _last_state_name:
		_last_state_name = normalized_state
		_state_elapsed = 0.0
	else:
		_state_elapsed += delta

	if _visual != null:
		_visual.update_animation(normalized_state, vel, 70.0, 1, facing, _state_elapsed, false, delta)

	_update_trail(global_position + Vector2(0.0, -36.0))


func _hide_ghost() -> void:
	if visible:
		visible = false
	if not _trail_global_points.is_empty():
		_trail_global_points.clear()
		if _trail_line != null:
			_trail_line.points = PackedVector2Array()


func _update_trail(anchor_global: Vector2) -> void:
	if _trail_line == null:
		return
	_trail_global_points.push_front(anchor_global)
	while _trail_global_points.size() > TRAIL_POINTS_MAX:
		_trail_global_points.pop_back()

	var local_pts: PackedVector2Array = PackedVector2Array()
	local_pts.resize(_trail_global_points.size())
	var in_tree: bool = is_inside_tree()
	for i: int in range(_trail_global_points.size()):
		local_pts[i] = to_local(_trail_global_points[i]) if in_tree else _trail_global_points[i]
	_trail_line.points = local_pts


func _normalize_state_name(raw_name: String) -> StringName:
	for valid_state: StringName in StateMachine.ALL_STATE_NAMES:
		if String(valid_state).to_lower() == raw_name.to_lower():
			return valid_state
	return StateMachine.STATE_RUN
