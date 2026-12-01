extends Node

## Persistencia JSON (mejores marcas, fantasmas, controles de usuario y accesibilidad)
## con protección estricta contra sobrescritura/eliminación de KEY_ESCAPE en la acción pause.

const SAVE_FILE_NAME: String = "rush_data.json"
const FALLBACK_SAVE_PATH: String = "user://rush_data.json"

const KEY_MEJORES_MARCAS: String = "mejores_marcas"
const KEY_FANTASMAS: String = "fantasmas"
const KEY_CONTROLES_USUARIO: String = "controles_usuario"
const KEY_ACCESIBILIDAD: String = "accesibilidad"
const KEY_CONTROLS_SCHEMA_VERSION: String = "controls_schema_version"
const CONTROLS_SCHEMA_VERSION: int = 2

const OFFICIAL_ACTIONS: Array[StringName] = [
	&"move_left",
	&"move_right",
	&"jump",
	&"slide_roll",
	&"air_dash",
	&"trick",
	&"quick_restart",
	&"pause",
]

const AUDIO_BUS_NAMES: Array[String] = [
	"Master",
	"Music",
	"SFX",
	"Ambient",
]

var _custom_save_path: String = ""
var _active_save_path: String = FALLBACK_SAVE_PATH
var _data: Dictionary = {}
var _default_controls: Dictionary = {}


func _ready() -> void:
	_capture_default_controls()
	_active_save_path = _resolve_default_save_path()
	_data = _create_default_data()
	load_data()
	_ensure_pause_escape_in_input_map()


func set_custom_save_path_for_tests(path: String) -> void:
	_custom_save_path = path.strip_edges()
	if _custom_save_path.is_empty():
		_active_save_path = _resolve_default_save_path()
	else:
		_active_save_path = _custom_save_path
	_data = _create_default_data()
	if FileAccess.file_exists(_active_save_path):
		load_data()
	else:
		_apply_default_controls_to_input_map()
		_ensure_pause_escape_in_input_map()


func get_active_save_path() -> String:
	return _active_save_path


func get_active_save_dir() -> String:
	var dir_path: String = _active_save_path.get_base_dir()
	if dir_path.is_empty():
		return "user://"
	return dir_path


func _resolve_default_save_path() -> String:
	if not _custom_save_path.is_empty():
		return _custom_save_path

	if not OS.has_feature("editor"):
		var exe_dir: String = OS.get_executable_path().get_base_dir()
		if not exe_dir.is_empty():
			var portable_path: String = exe_dir.path_join(SAVE_FILE_NAME)
			if _can_use_portable_path(portable_path):
				return portable_path

	return FALLBACK_SAVE_PATH


func _can_use_portable_path(portable_path: String) -> bool:
	if FileAccess.file_exists(portable_path):
		var read_handle: FileAccess = FileAccess.open(portable_path, FileAccess.READ)
		if read_handle != null:
			read_handle.close()
			return true

	var probe_path: String = portable_path.get_base_dir().path_join(".rush_write_probe.tmp")
	var write_handle: FileAccess = FileAccess.open(probe_path, FileAccess.WRITE)
	if write_handle == null:
		return false
	write_handle.close()
	DirAccess.remove_absolute(probe_path)
	return true


func _create_default_data() -> Dictionary:
	return {
		KEY_MEJORES_MARCAS: {},
		KEY_FANTASMAS: {},
		KEY_CONTROLES_USUARIO: _serialize_current_controls(),
		KEY_ACCESIBILIDAD: {
			"screen_shake_enabled": true,
			"Master": 1.0,
			"Music": 0.85,
			"SFX": 1.0,
			"Ambient": 0.80,
		},
	}


func _capture_default_controls() -> void:
	_default_controls.clear()
	_default_controls[KEY_CONTROLS_SCHEMA_VERSION] = CONTROLS_SCHEMA_VERSION
	for action_name: StringName in OFFICIAL_ACTIONS:
		if not InputMap.has_action(action_name):
			continue
		var serialized: Array[Dictionary] = []
		var events: Array[InputEvent] = InputMap.action_get_events(action_name)
		for ev: InputEvent in events:
			var dict_ev: Dictionary = serialize_input_event(ev)
			if not dict_ev.is_empty():
				serialized.append(dict_ev)
		_default_controls[String(action_name)] = serialized


func _apply_default_controls_to_input_map() -> void:
	if _default_controls.is_empty():
		return
	apply_control_bindings(_default_controls)


func _serialize_current_controls() -> Dictionary:
	var result: Dictionary = {
		KEY_CONTROLS_SCHEMA_VERSION: CONTROLS_SCHEMA_VERSION,
	}
	for action_name: StringName in OFFICIAL_ACTIONS:
		if not InputMap.has_action(action_name):
			continue
		var serialized: Array[Dictionary] = []
		var events: Array[InputEvent] = InputMap.action_get_events(action_name)
		for ev: InputEvent in events:
			var dict_ev: Dictionary = serialize_input_event(ev)
			if not dict_ev.is_empty():
				serialized.append(dict_ev)
		result[String(action_name)] = serialized
	return result


func load_data() -> bool:
	_data = _create_default_data()
	if not FileAccess.file_exists(_active_save_path):
		return false

	var file: FileAccess = FileAccess.open(_active_save_path, FileAccess.READ)
	if file == null:
		return false

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed_var: Variant = JSON.parse_string(raw_text)
	if not (parsed_var is Dictionary):
		return false

	var parsed: Dictionary = parsed_var as Dictionary
	_merge_loaded_data(parsed)

	var migrated: bool = false
	var loaded_controls_var: Variant = _data.get(KEY_CONTROLES_USUARIO, {})
	if loaded_controls_var is Dictionary:
		var controls_dict: Dictionary = loaded_controls_var as Dictionary
		migrated = _migrate_legacy_controls(controls_dict)
		apply_control_bindings(controls_dict)

	_ensure_pause_escape_in_input_map()
	if migrated:
		save_data()
	return true


func _migrate_legacy_controls(controls_dict: Dictionary) -> bool:
	var schema_ver: int = int(controls_dict.get(KEY_CONTROLS_SCHEMA_VERSION, 1))
	if schema_ver >= CONTROLS_SCHEMA_VERSION:
		return false

	var changed: bool = false
	var shift_code: int = int(KEY_SHIFT)
	var ctrl_code: int = int(KEY_CTRL)

	var slide_var: Variant = controls_dict.get("slide_roll", [])
	var slide_had_shift: bool = false
	if slide_var is Array:
		var slide_list: Array = slide_var as Array
		var cleaned_slide: Array = []
		var has_ctrl: bool = false
		for item: Variant in slide_list:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var kc: int = int(d.get("keycode", 0))
				var pkc: int = int(d.get("physical_keycode", 0))
				if str(d.get("type", "")) == "key" and (kc == shift_code or pkc == shift_code):
					slide_had_shift = true
					continue
				if str(d.get("type", "")) == "key" and (kc == ctrl_code or pkc == ctrl_code):
					has_ctrl = true
			cleaned_slide.append(item)
		if slide_had_shift:
			if not has_ctrl:
				cleaned_slide.push_front({
					"type": "key",
					"keycode": ctrl_code,
					"physical_keycode": 0,
				})
			controls_dict["slide_roll"] = cleaned_slide
			changed = true

	if slide_had_shift:
		var dash_var: Variant = controls_dict.get("air_dash", [])
		var dash_list: Array = (dash_var as Array).duplicate(true) if (dash_var is Array) else []
		var dash_has_shift: bool = false
		for item: Variant in dash_list:
			if item is Dictionary:
				var d: Dictionary = item as Dictionary
				var kc: int = int(d.get("keycode", 0))
				var pkc: int = int(d.get("physical_keycode", 0))
				if str(d.get("type", "")) == "key" and (kc == shift_code or pkc == shift_code):
					dash_has_shift = true
					break
		if not dash_has_shift:
			dash_list.push_front({
				"type": "key",
				"keycode": shift_code,
				"physical_keycode": 0,
			})
			controls_dict["air_dash"] = dash_list
			changed = true

	controls_dict[KEY_CONTROLS_SCHEMA_VERSION] = CONTROLS_SCHEMA_VERSION
	return changed or schema_ver < CONTROLS_SCHEMA_VERSION


func _merge_loaded_data(parsed: Dictionary) -> void:
	var marcas_var: Variant = parsed.get(KEY_MEJORES_MARCAS, {})
	if marcas_var is Dictionary:
		_data[KEY_MEJORES_MARCAS] = (marcas_var as Dictionary).duplicate(true)

	var fantasmas_var: Variant = parsed.get(KEY_FANTASMAS, {})
	if fantasmas_var is Dictionary:
		_data[KEY_FANTASMAS] = (fantasmas_var as Dictionary).duplicate(true)

	var controles_var: Variant = parsed.get(KEY_CONTROLES_USUARIO, {})
	if controles_var is Dictionary:
		_data[KEY_CONTROLES_USUARIO] = (controles_var as Dictionary).duplicate(true)

	var acc_var: Variant = parsed.get(KEY_ACCESIBILIDAD, {})
	if acc_var is Dictionary:
		var acc_in: Dictionary = acc_var as Dictionary
		var acc_out: Dictionary = _data[KEY_ACCESIBILIDAD] as Dictionary
		if acc_in.has("screen_shake_enabled"):
			acc_out["screen_shake_enabled"] = bool(acc_in["screen_shake_enabled"])
		for bus_name: String in AUDIO_BUS_NAMES:
			if acc_in.has(bus_name):
				acc_out[bus_name] = clampf(float(acc_in[bus_name]), 0.0, 1.0)
		_data[KEY_ACCESIBILIDAD] = acc_out


func save_data() -> bool:
	_ensure_pause_escape_in_input_map()
	_data[KEY_CONTROLES_USUARIO] = _serialize_current_controls()

	if not _ensure_parent_dir_exists(_active_save_path):
		if _custom_save_path.is_empty() and _active_save_path != FALLBACK_SAVE_PATH:
			_active_save_path = FALLBACK_SAVE_PATH
		else:
			return false

	var file: FileAccess = FileAccess.open(_active_save_path, FileAccess.WRITE)
	if file == null:
		if _custom_save_path.is_empty() and _active_save_path != FALLBACK_SAVE_PATH:
			_active_save_path = FALLBACK_SAVE_PATH
			file = FileAccess.open(_active_save_path, FileAccess.WRITE)
		if file == null:
			return false

	var json_text: String = JSON.stringify(_data, "\t")
	file.store_string(json_text)
	file.close()
	return true


func _ensure_parent_dir_exists(file_path: String) -> bool:
	var dir_path: String = file_path.get_base_dir()
	if dir_path.is_empty() or dir_path == "user:" or dir_path == "user://":
		return true
	var abs_dir: String = ProjectSettings.globalize_path(dir_path)
	var err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
	return err == OK


func get_data_snapshot() -> Dictionary:
	return _data.duplicate(true)


# --- Mejores marcas ---

func record_level_completion(level_id: String, time_sec: float, medal: String, deaths: int) -> bool:
	var marcas: Dictionary = _data[KEY_MEJORES_MARCAS] as Dictionary
	var is_new_best: bool = true

	if marcas.has(level_id) and marcas[level_id] is Dictionary:
		var existing: Dictionary = marcas[level_id] as Dictionary
		var prev_time: float = float(existing.get("best_time_sec", INF))
		if time_sec >= prev_time:
			is_new_best = false

	if is_new_best:
		marcas[level_id] = {
			"best_time_sec": time_sec,
			"medal": medal,
			"deaths": deaths,
		}
		_data[KEY_MEJORES_MARCAS] = marcas
		save_data()

	return is_new_best


func get_best_record(level_id: String) -> Dictionary:
	var marcas: Dictionary = _data[KEY_MEJORES_MARCAS] as Dictionary
	if marcas.has(level_id) and marcas[level_id] is Dictionary:
		return (marcas[level_id] as Dictionary).duplicate(true)
	return {}


# --- Metadatos de fantasmas ---

func register_ghost_metadata(level_id: String, file_name: String, best_time_sec: float) -> void:
	var fantasmas: Dictionary = _data[KEY_FANTASMAS] as Dictionary
	fantasmas[level_id] = {
		"file": file_name,
		"best_time_sec": best_time_sec,
	}
	_data[KEY_FANTASMAS] = fantasmas
	save_data()


func get_ghost_metadata(level_id: String) -> Dictionary:
	var fantasmas: Dictionary = _data[KEY_FANTASMAS] as Dictionary
	if fantasmas.has(level_id) and fantasmas[level_id] is Dictionary:
		return (fantasmas[level_id] as Dictionary).duplicate(true)
	return {}


# --- Accesibilidad y volúmenes ---

func is_screen_shake_enabled() -> bool:
	var acc: Dictionary = _data[KEY_ACCESIBILIDAD] as Dictionary
	return bool(acc.get("screen_shake_enabled", true))


func set_screen_shake_enabled(enabled: bool, persist: bool = true) -> void:
	var acc: Dictionary = _data[KEY_ACCESIBILIDAD] as Dictionary
	acc["screen_shake_enabled"] = enabled
	_data[KEY_ACCESIBILIDAD] = acc
	if persist:
		save_data()


func get_bus_volume(bus_name: String) -> float:
	var acc: Dictionary = _data[KEY_ACCESIBILIDAD] as Dictionary
	return clampf(float(acc.get(bus_name, 1.0)), 0.0, 1.0)


func set_bus_volume(bus_name: String, linear_value: float, persist: bool = true) -> void:
	if not AUDIO_BUS_NAMES.has(bus_name):
		return
	var acc: Dictionary = _data[KEY_ACCESIBILIDAD] as Dictionary
	acc[bus_name] = clampf(linear_value, 0.0, 1.0)
	_data[KEY_ACCESIBILIDAD] = acc
	if persist:
		save_data()


# --- Remapeo de InputMap con protección innegociable de KEY_ESCAPE en pause ---

static func is_escape_key_event(event: InputEvent) -> bool:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		return key_ev.keycode == KEY_ESCAPE or key_ev.physical_keycode == KEY_ESCAPE
	return false


static func create_escape_key_event() -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	return ev


func has_escape_in_pause() -> bool:
	if not InputMap.has_action(&"pause"):
		return false
	var events: Array[InputEvent] = InputMap.action_get_events(&"pause")
	for ev: InputEvent in events:
		if is_escape_key_event(ev):
			return true
	return false


func _ensure_pause_escape_in_input_map() -> void:
	if not InputMap.has_action(&"pause"):
		InputMap.add_action(&"pause")
	if not has_escape_in_pause():
		var current: Array[InputEvent] = InputMap.action_get_events(&"pause")
		InputMap.action_erase_events(&"pause")
		InputMap.action_add_event(&"pause", create_escape_key_event())
		for ev: InputEvent in current:
			InputMap.action_add_event(&"pause", ev)


func rebind_action(action_name: StringName, new_event: InputEvent, slot_index: int = 0) -> bool:
	if new_event == null or not InputMap.has_action(action_name):
		return false

	# Reservar KEY_ESCAPE exclusivamente para pause.
	if action_name != &"pause" and is_escape_key_event(new_event):
		return false

	var events: Array[InputEvent] = InputMap.action_get_events(action_name)

	# Rechazar cualquier sobrescritura o eliminación de KEY_ESCAPE en pause.
	if action_name == &"pause":
		if new_event is InputEventKey:
			return false
		if slot_index >= 0 and slot_index < events.size() and is_escape_key_event(events[slot_index]):
			return false

	var updated: Array[InputEvent] = []
	for ev: InputEvent in events:
		updated.append(ev)

	if slot_index >= 0 and slot_index < updated.size():
		updated[slot_index] = new_event
	else:
		updated.append(new_event)

	InputMap.action_erase_events(action_name)
	for ev: InputEvent in updated:
		InputMap.action_add_event(action_name, ev)

	_ensure_pause_escape_in_input_map()
	save_data()
	return true


func apply_control_bindings(controls_dict: Dictionary) -> void:
	for action_name: StringName in OFFICIAL_ACTIONS:
		var action_key: String = String(action_name)
		if not controls_dict.has(action_key) or not InputMap.has_action(action_name):
			continue
		var raw_list_var: Variant = controls_dict[action_key]
		if not (raw_list_var is Array):
			continue

		var raw_list: Array = raw_list_var as Array
		var deserialized: Array[InputEvent] = []
		for item: Variant in raw_list:
			if item is Dictionary:
				var ev: InputEvent = deserialize_input_event(item as Dictionary)
				if ev != null:
					if action_name != &"pause" and is_escape_key_event(ev):
						continue
					deserialized.append(ev)

		if deserialized.is_empty():
			continue

		if action_name == &"pause":
			var has_escape: bool = false
			for ev: InputEvent in deserialized:
				if is_escape_key_event(ev):
					has_escape = true
					break
			if not has_escape:
				# Rechaza eliminar KEY_ESCAPE y lo mantiene protegido en índice 0.
				deserialized.push_front(create_escape_key_event())

		InputMap.action_erase_events(action_name)
		for ev: InputEvent in deserialized:
			InputMap.action_add_event(action_name, ev)

	_ensure_pause_escape_in_input_map()


func reset_controls_to_defaults() -> void:
	_apply_default_controls_to_input_map()
	_ensure_pause_escape_in_input_map()
	save_data()


static func serialize_input_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		return {
			"type": "key",
			"keycode": int(key_ev.keycode),
			"physical_keycode": int(key_ev.physical_keycode),
		}
	if event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		return {
			"type": "mouse_button",
			"button_index": int(mouse_ev.button_index),
		}
	if event is InputEventJoypadButton:
		var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
		return {
			"type": "joypad_button",
			"button_index": int(joy_ev.button_index),
		}
	return {}


static func deserialize_input_event(data: Dictionary) -> InputEvent:
	var ev_type: String = str(data.get("type", ""))
	if ev_type == "key":
		var key_ev: InputEventKey = InputEventKey.new()
		key_ev.keycode = int(data.get("keycode", 0)) as Key
		key_ev.physical_keycode = int(data.get("physical_keycode", 0)) as Key
		if key_ev.keycode == KEY_NONE and key_ev.physical_keycode == KEY_NONE:
			return null
		return key_ev
	if ev_type == "mouse_button":
		var mouse_ev: InputEventMouseButton = InputEventMouseButton.new()
		mouse_ev.button_index = int(data.get("button_index", 0)) as MouseButton
		return mouse_ev
	if ev_type == "joypad_button":
		var joy_ev: InputEventJoypadButton = InputEventJoypadButton.new()
		joy_ev.button_index = int(data.get("button_index", 0)) as JoyButton
		return joy_ev
	return null
