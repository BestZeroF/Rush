class_name RushCamera2D
extends Camera2D

## Cámara dinámica de Rush:
## - Interpola zoom 1.00 (base/flujo) <-> 0.90 (-10 % en Rush).
## - Compensa offset.x por zoom.x para ubicar al corredor al 35 % (base) y al 22 % (Rush -> 78 % delante).
## - Microsacudida (2-4 px, 0.1 s) filtrada por accesibilidad (SaveManager.is_screen_shake_enabled()).

const VIEWPORT_WIDTH_PX: float = 1280.0
const ZOOM_BASE: Vector2 = Vector2(1.0, 1.0)
const ZOOM_RUSH: Vector2 = Vector2(0.90, 0.90)
const SCREEN_RATIO_BASE: float = 0.35
const SCREEN_RATIO_RUSH: float = 0.22
const BASE_OFFSET_Y: float = -48.0

const ZOOM_LERP_SPEED: float = 5.5
const OFFSET_LERP_SPEED: float = 6.5

var _is_rush: bool = false
var _facing_dir: int = 1
var _lookahead_offset_x: float = 0.0

var _shake_intensity_px: float = 0.0
var _shake_remaining_sec: float = 0.0
var _shake_duration_sec: float = 0.10
var _shake_offset: Vector2 = Vector2.ZERO
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	zoom = ZOOM_BASE
	_lookahead_offset_x = get_target_offset_x()
	offset = Vector2(_lookahead_offset_x, BASE_OFFSET_Y)

	if not SignalBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		SignalBus.camera_shake_requested.connect(_on_camera_shake_requested)
	if not SignalBus.rush_state_changed.is_connected(_on_rush_state_changed):
		SignalBus.rush_state_changed.connect(_on_rush_state_changed)


func _exit_tree() -> void:
	if SignalBus.camera_shake_requested.is_connected(_on_camera_shake_requested):
		SignalBus.camera_shake_requested.disconnect(_on_camera_shake_requested)
	if SignalBus.rush_state_changed.is_connected(_on_rush_state_changed):
		SignalBus.rush_state_changed.disconnect(_on_rush_state_changed)


func _process(delta: float) -> void:
	step_camera(delta)


func step_camera(delta: float) -> void:
	var safe_dt: float = clampf(delta, 0.0, 0.1)
	var target_zoom: Vector2 = ZOOM_RUSH if _is_rush else ZOOM_BASE
	zoom = zoom.lerp(target_zoom, clampf(safe_dt * ZOOM_LERP_SPEED, 0.0, 1.0))

	var target_offset_x: float = get_target_offset_x()
	_lookahead_offset_x = lerpf(_lookahead_offset_x, target_offset_x, clampf(safe_dt * OFFSET_LERP_SPEED, 0.0, 1.0))

	if _shake_remaining_sec > 0.0 and SaveManager.is_screen_shake_enabled():
		_shake_remaining_sec = maxf(_shake_remaining_sec - safe_dt, 0.0)
		var decay: float = _shake_remaining_sec / maxf(_shake_duration_sec, 0.001)
		var current_amp: float = _shake_intensity_px * decay
		_shake_offset = Vector2(
			_rng.randf_range(-current_amp, current_amp),
			_rng.randf_range(-current_amp, current_amp)
		)
		if _shake_remaining_sec <= 0.0:
			_shake_offset = Vector2.ZERO
	else:
		_shake_remaining_sec = 0.0
		_shake_offset = Vector2.ZERO

	offset = Vector2(_lookahead_offset_x, BASE_OFFSET_Y) + _shake_offset


func set_facing_dir(dir: int) -> void:
	_facing_dir = -1 if dir < 0 else 1


func set_rush_mode(rush_active: bool) -> void:
	_is_rush = rush_active


func get_target_offset_x() -> float:
	var screen_ratio: float = SCREEN_RATIO_RUSH if _is_rush else SCREEN_RATIO_BASE
	var safe_zoom_x: float = maxf(zoom.x, 0.01)
	return (VIEWPORT_WIDTH_PX / safe_zoom_x) * (0.50 - screen_ratio) * float(_facing_dir)


func snap_to_targets() -> void:
	zoom = ZOOM_RUSH if _is_rush else ZOOM_BASE
	_lookahead_offset_x = get_target_offset_x()
	_shake_remaining_sec = 0.0
	_shake_offset = Vector2.ZERO
	offset = Vector2(_lookahead_offset_x, BASE_OFFSET_Y)


func get_current_shake_offset() -> Vector2:
	return _shake_offset


func is_shake_active() -> bool:
	return _shake_remaining_sec > 0.0


func _on_rush_state_changed(is_rush: bool) -> void:
	_is_rush = is_rush


func _on_camera_shake_requested(intensity_px: float, duration_sec: float) -> void:
	if not SaveManager.is_screen_shake_enabled():
		_shake_remaining_sec = 0.0
		_shake_offset = Vector2.ZERO
		return
	_shake_intensity_px = clampf(intensity_px, 0.0, 12.0)
	_shake_duration_sec = maxf(duration_sec, 0.01)
	_shake_remaining_sec = _shake_duration_sec
