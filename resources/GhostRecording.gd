class_name GhostRecording
extends Resource

## Grabación serializable de carrera fantasma muestreada a 30 Hz.

@export var level_id: String = ""
@export var sample_rate_hz: float = 30.0
@export var total_time_sec: float = 0.0
@export var samples: Array[Dictionary] = []


func to_dict() -> Dictionary:
	var serialized_samples: Array[Dictionary] = []
	for item: Dictionary in samples:
		var clean_sample: Dictionary = {
			"t": float(item.get("t", 0.0)),
			"x": float(item.get("x", 0.0)),
			"y": float(item.get("y", 0.0)),
			"vx": float(item.get("vx", 0.0)),
			"vy": float(item.get("vy", 0.0)),
			"state": str(item.get("state", "IDLE")),
			"facing": int(item.get("facing", 1)),
		}
		serialized_samples.append(clean_sample)

	return {
		"level_id": level_id,
		"sample_rate_hz": sample_rate_hz,
		"total_time_sec": total_time_sec,
		"samples": serialized_samples,
	}


static func from_dict(data: Dictionary) -> GhostRecording:
	var recording: GhostRecording = GhostRecording.new()
	recording.level_id = str(data.get("level_id", ""))
	recording.sample_rate_hz = maxf(float(data.get("sample_rate_hz", 30.0)), 1.0)
	recording.total_time_sec = maxf(float(data.get("total_time_sec", 0.0)), 0.0)

	var parsed_samples: Array[Dictionary] = []
	var raw_samples_var: Variant = data.get("samples", [])
	if raw_samples_var is Array:
		var raw_samples: Array = raw_samples_var as Array
		for entry: Variant in raw_samples:
			if entry is Dictionary:
				var src: Dictionary = entry as Dictionary
				var normalized: Dictionary = {
					"t": float(src.get("t", 0.0)),
					"x": float(src.get("x", 0.0)),
					"y": float(src.get("y", 0.0)),
					"vx": float(src.get("vx", 0.0)),
					"vy": float(src.get("vy", 0.0)),
					"state": str(src.get("state", "IDLE")),
					"facing": int(src.get("facing", 1)),
				}
				parsed_samples.append(normalized)

	recording.samples = parsed_samples
	return recording
