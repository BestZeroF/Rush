class_name ScarfPhysics2D
extends Node2D

## Bufanda física de 12 segmentos simulada en coordenadas globales con doble Line2D
## (halo cian #00E5FF + núcleo blanco #F5FCFF). Su longitud y brillo escalan con el tier de momentum.

const SEGMENT_COUNT: int = 12
const BASE_SEGMENT_LENGTH: float = 6.2
const RUSH_SEGMENT_LENGTH: float = 9.4

const COLOR_HALO: Color = Color("#00E5FF")
const COLOR_CORE: Color = Color("#F5FCFF")

var _halo_line: Line2D = null
var _core_line: Line2D = null
var _points_global: PackedVector2Array = PackedVector2Array()
var _sim_time: float = 0.0
var _initialized: bool = false


func _ready() -> void:
	_build_lines()
	reset_chain(global_position, 1)


func _build_lines() -> void:
	var taper: Curve = Curve.new()
	taper.add_point(Vector2(0.0, 1.0))
	taper.add_point(Vector2(1.0, 0.14))

	_halo_line = Line2D.new()
	_halo_line.name = "ScarfHaloLine"
	_halo_line.width = 10.0
	_halo_line.default_color = Color(COLOR_HALO.r, COLOR_HALO.g, COLOR_HALO.b, 0.35)
	_halo_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_halo_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_halo_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_halo_line.width_curve = taper
	add_child(_halo_line)

	_core_line = Line2D.new()
	_core_line.name = "ScarfCoreLine"
	_core_line.width = 3.8
	_core_line.default_color = COLOR_CORE
	_core_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_core_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_core_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	_core_line.width_curve = taper
	add_child(_core_line)


func reset_chain(anchor_global: Vector2, facing_dir: int = 1) -> void:
	var safe_anchor: Vector2 = anchor_global if anchor_global.is_finite() else Vector2.ZERO
	var trail_sign: float = -1.0 if facing_dir >= 0 else 1.0
	_points_global.resize(SEGMENT_COUNT)
	for i: int in range(SEGMENT_COUNT):
		_points_global[i] = safe_anchor + Vector2(trail_sign * float(i) * BASE_SEGMENT_LENGTH, float(i) * 0.6)
	_initialized = true
	_sync_line_geometry()


func step_physics(
	anchor_global: Vector2,
	runner_velocity: Vector2,
	wind_force: Vector2,
	momentum_pct: float,
	tier: int,
	facing_dir: int,
	delta: float
) -> void:
	if not anchor_global.is_finite():
		return
	if not _initialized or _points_global.size() != SEGMENT_COUNT:
		reset_chain(anchor_global, facing_dir)

	var safe_dt: float = clampf(delta, 0.0, 0.05)
	_sim_time += safe_dt

	var safe_vel: Vector2 = runner_velocity if runner_velocity.is_finite() else Vector2.ZERO
	var safe_wind: Vector2 = wind_force if wind_force.is_finite() else Vector2.ZERO
	var mom_ratio: float = clampf(momentum_pct / 100.0, 0.0, 1.0)
	var seg_len: float = lerpf(BASE_SEGMENT_LENGTH, RUSH_SEGMENT_LENGTH, mom_ratio)
	var trail_dir_x: float = -1.0 if facing_dir >= 0 else 1.0

	_points_global[0] = anchor_global

	var gravity_pull: Vector2 = Vector2(0.0, 220.0 * (1.0 - 0.60 * mom_ratio))
	var base_breeze: Vector2 = Vector2(trail_dir_x * (110.0 + 280.0 * mom_ratio), -18.0 * mom_ratio)
	var drag_force: Vector2 = -safe_vel * 0.28 + safe_wind * 0.45

	for i: int in range(1, SEGMENT_COUNT):
		var ratio: float = float(i) / float(SEGMENT_COUNT - 1)
		var flutter_freq: float = 8.5 + mom_ratio * 8.5
		var flutter_amp: float = (18.0 + 42.0 * mom_ratio) * ratio
		var flutter: Vector2 = Vector2(0.0, sin(_sim_time * flutter_freq - float(i) * 0.62) * flutter_amp)

		var target_pt: Vector2 = _points_global[i] + (gravity_pull + base_breeze + drag_force + flutter) * safe_dt
		var prev_pt: Vector2 = _points_global[i - 1]
		var diff: Vector2 = target_pt - prev_pt
		var dist_sq: float = diff.length_squared()
		if dist_sq < 0.0001 or not diff.is_finite():
			diff = Vector2(trail_dir_x * seg_len, 0.0)
		else:
			diff = diff / sqrt(dist_sq) * seg_len
		_points_global[i] = prev_pt + diff

	_update_visual_intensity(tier, mom_ratio)
	_sync_line_geometry()


func _update_visual_intensity(tier: int, mom_ratio: float) -> void:
	if _halo_line == null or _core_line == null:
		return

	if tier >= 2:
		_halo_line.width = 14.5
		_halo_line.default_color = Color(COLOR_HALO.r, COLOR_HALO.g, COLOR_HALO.b, 0.72)
		_core_line.width = 5.0
		_core_line.default_color = COLOR_CORE
	elif tier == 1:
		_halo_line.width = 11.5
		_halo_line.default_color = Color(COLOR_HALO.r, COLOR_HALO.g, COLOR_HALO.b, 0.48)
		_core_line.width = 4.2
		_core_line.default_color = Color(0.88, 0.97, 1.0, 0.95)
	else:
		_halo_line.width = lerpf(8.5, 10.5, mom_ratio)
		_halo_line.default_color = Color(COLOR_HALO.r, COLOR_HALO.g, COLOR_HALO.b, 0.30)
		_core_line.width = 3.6
		_core_line.default_color = Color(0.75, 0.94, 1.0, 0.88)


func _sync_line_geometry() -> void:
	if _halo_line == null or _core_line == null:
		return
	var local_pts: PackedVector2Array = PackedVector2Array()
	local_pts.resize(_points_global.size())
	var in_tree: bool = is_inside_tree()
	for i: int in range(_points_global.size()):
		local_pts[i] = to_local(_points_global[i]) if in_tree else _points_global[i]
	_halo_line.points = local_pts
	_core_line.points = local_pts


func get_points_global() -> PackedVector2Array:
	return _points_global


func has_valid_finite_points() -> bool:
	if _points_global.size() != SEGMENT_COUNT:
		return false
	for pt: Vector2 in _points_global:
		if not pt.is_finite():
			return false
	return true
