extends Node

## Gestor de grabación (30 Hz), persistencia (ghost_<level_id>.json) e interpolación lineal de fantasmas.

const SAMPLE_RATE_HZ: float = 30.0
const SAMPLE_INTERVAL_SEC: float = 1.0 / 30.0

var is_recording: bool = false
var current_recording: GhostRecording = null
var playback_recording: GhostRecording = null
var _last_recorded_time_sec: float = -1.0


func start_recording(level_id: String) -> void:
	current_recording = GhostRecording.new()
	current_recording.level_id = level_id
	current_recording.sample_rate_hz = SAMPLE_RATE_HZ
	current_recording.total_time_sec = 0.0
	current_recording.samples = []
	is_recording = true
	_last_recorded_time_sec = -1.0


func record_sample(
	time_sec: float,
	world_position: Vector2,
	velocity: Vector2 = Vector2.ZERO,
	state_name: String = "RUN",
	facing: int = 1,
	force: bool = false
) -> bool:
	if not is_recording or current_recording == null:
		return false

	var should_record: bool = force or current_recording.samples.is_empty()
	if not should_record and (time_sec - _last_recorded_time_sec) >= (SAMPLE_INTERVAL_SEC - 0.0001):
		should_record = true

	if not should_record:
		return false

	var sample: Dictionary = {
		"t": time_sec,
		"x": world_position.x,
		"y": world_position.y,
		"vx": velocity.x,
		"vy": velocity.y,
		"state": state_name,
		"facing": facing,
	}
	current_recording.samples.append(sample)
	current_recording.total_time_sec = maxf(current_recording.total_time_sec, time_sec)
	_last_recorded_time_sec = time_sec
	return true


func stop_recording(final_time_sec: float = -1.0) -> GhostRecording:
	is_recording = false
	if current_recording != null and final_time_sec >= 0.0:
		current_recording.total_time_sec = maxf(current_recording.total_time_sec, final_time_sec)
	return current_recording


func get_ghost_file_name(level_id: String) -> String:
	return "ghost_%s.json" % level_id


func get_ghost_file_path(level_id: String) -> String:
	return SaveManager.get_active_save_dir().path_join(get_ghost_file_name(level_id))


func save_ghost(recording: GhostRecording) -> bool:
	if recording == null or recording.level_id.is_empty():
		return false

	var target_path: String = get_ghost_file_path(recording.level_id)
	var dir_path: String = target_path.get_base_dir()
	if not dir_path.is_empty() and dir_path != "user:" and dir_path != "user://":
		var abs_dir: String = ProjectSettings.globalize_path(dir_path)
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if dir_err != OK:
			return false

	var file: FileAccess = FileAccess.open(target_path, FileAccess.WRITE)
	if file == null:
		return false

	file.store_string(JSON.stringify(recording.to_dict(), "\t"))
	file.close()

	SaveManager.register_ghost_metadata(
		recording.level_id,
		get_ghost_file_name(recording.level_id),
		recording.total_time_sec
	)
	return true


func load_ghost(level_id: String) -> GhostRecording:
	var target_path: String = get_ghost_file_path(level_id)
	if not FileAccess.file_exists(target_path):
		playback_recording = null
		return null

	var file: FileAccess = FileAccess.open(target_path, FileAccess.READ)
	if file == null:
		playback_recording = null
		return null

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed_var: Variant = JSON.parse_string(raw_text)
	if not (parsed_var is Dictionary):
		playback_recording = null
		return null

	var loaded: GhostRecording = GhostRecording.from_dict(parsed_var as Dictionary)
	playback_recording = loaded
	return loaded


func set_playback_recording(recording: GhostRecording) -> void:
	playback_recording = recording


func sample_ghost_at(time_sec: float) -> Dictionary:
	if playback_recording == null or playback_recording.samples.is_empty():
		return {}

	var samples: Array[Dictionary] = playback_recording.samples
	var count: int = samples.size()
	if count == 1:
		return _build_interpolated_result(samples[0], samples[0], 0.0, float(samples[0].get("t", 0.0)))

	var first: Dictionary = samples[0]
	var first_t: float = float(first.get("t", 0.0))
	if time_sec <= first_t:
		return _build_interpolated_result(first, first, 0.0, first_t)

	var last: Dictionary = samples[count - 1]
	var last_t: float = float(last.get("t", 0.0))
	if time_sec >= last_t:
		return _build_interpolated_result(last, last, 1.0, last_t)

	# Búsqueda binaria del intervalo [a, b] tal que a.t <= time_sec <= b.t
	var low: int = 0
	var high: int = count - 1
	while low + 1 < high:
		@warning_ignore("integer_division")
		var mid: int = (low + high) / 2
		var mid_t: float = float(samples[mid].get("t", 0.0))
		if mid_t <= time_sec:
			low = mid
		else:
			high = mid

	var sample_a: Dictionary = samples[low]
	var sample_b: Dictionary = samples[high]
	var t_a: float = float(sample_a.get("t", 0.0))
	var t_b: float = float(sample_b.get("t", 0.0))
	var span: float = t_b - t_a
	var alpha: float = 0.0 if span <= 0.000001 else clampf((time_sec - t_a) / span, 0.0, 1.0)
	return _build_interpolated_result(sample_a, sample_b, alpha, time_sec)


func _build_interpolated_result(sample_a: Dictionary, sample_b: Dictionary, alpha: float, sample_time: float) -> Dictionary:
	var x_a: float = float(sample_a.get("x", 0.0))
	var y_a: float = float(sample_a.get("y", 0.0))
	var x_b: float = float(sample_b.get("x", 0.0))
	var y_b: float = float(sample_b.get("y", 0.0))

	var vx_a: float = float(sample_a.get("vx", 0.0))
	var vy_a: float = float(sample_a.get("vy", 0.0))
	var vx_b: float = float(sample_b.get("vx", 0.0))
	var vy_b: float = float(sample_b.get("vy", 0.0))

	var pos_x: float = lerpf(x_a, x_b, alpha)
	var pos_y: float = lerpf(y_a, y_b, alpha)
	var vel_x: float = lerpf(vx_a, vx_b, alpha)
	var vel_y: float = lerpf(vy_a, vy_b, alpha)

	var active_src: Dictionary = sample_b if alpha >= 1.0 else sample_a
	return {
		"t": sample_time,
		"x": pos_x,
		"y": pos_y,
		"vx": vel_x,
		"vy": vel_y,
		"position": Vector2(pos_x, pos_y),
		"velocity": Vector2(vel_x, vel_y),
		"state": str(active_src.get("state", "IDLE")),
		"facing": int(active_src.get("facing", 1)),
	}
