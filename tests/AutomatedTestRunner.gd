extends Node

## Suite automatizada headless de Fase 1 para Rush.
## Acepta `--quit-after-tests` para terminar con código 0 (éxito) o 1 (fallo).

const ISOLATED_TEST_DIR: String = "user://rush_phase1_test_isolated"
const ISOLATED_SAVE_PATH: String = "user://rush_phase1_test_isolated/rush_data.json"

var _passed_count: int = 0
var _failed_count: int = 0
var _failures: Array[String] = []
var _quick_restart_signal_received: bool = false
var _quick_restart_level_id: String = ""
var _respawn_signal_received: bool = false
var _respawn_signal_pos: Vector2 = Vector2.ZERO
var _level_completed_signal_received: bool = false
var _level_completed_payload: Dictionary = {}


class MockResettableNode:
	extends Node
	var reset_calls: int = 0

	func reset() -> void:
		reset_calls += 1


func _ready() -> void:
	call_deferred("_run_all_tests")


func _should_quit_after_tests() -> bool:
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	for arg: String in user_args:
		if arg == "--quit-after-tests":
			return true
	var raw_args: PackedStringArray = OS.get_cmdline_args()
	for arg: String in raw_args:
		if arg == "--quit-after-tests":
			return true
	return false


func _assert_true(condition: bool, label: String) -> void:
	if condition:
		_passed_count += 1
		print("[PASS] %s" % label)
	else:
		_failed_count += 1
		_failures.append(label)
		printerr("[FAIL] %s" % label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed_count += 1
		print("[PASS] %s" % label)
	else:
		_failed_count += 1
		var detail: String = "%s (esperado=%s, actual=%s)" % [label, str(expected), str(actual)]
		_failures.append(detail)
		printerr("[FAIL] %s" % detail)


func _assert_approx(actual: float, expected: float, tolerance: float, label: String) -> void:
	if absf(actual - expected) <= tolerance:
		_passed_count += 1
		print("[PASS] %s" % label)
	else:
		_failed_count += 1
		var detail: String = "%s (esperado=%.4f, actual=%.4f)" % [label, expected, actual]
		_failures.append(detail)
		printerr("[FAIL] %s" % detail)


func _run_all_tests() -> void:
	print("=== RUSH · SUITE DE VERIFICACIÓN HEADLESS (FASE 1 + FASE 2 + FASE 3) ===")

	_test_project_settings()
	_test_autoloads_and_order()
	_test_physics_layers()
	_test_input_map_and_escape_protection()
	_test_movement_params_and_level_database()
	await _test_audio_buses_and_muffle()
	_test_save_manager_isolated()
	_test_ghost_manager_interpolation()
	await _test_game_manager_contracts()
	await _test_ui_scenes_instantiation()

	await _test_phase2_player_and_ghost_instantiation()
	await _test_phase2_fsm_closed_matrix()
	await _test_phase2_physics_and_momentum_rules()
	await _test_phase2_camera_scarf_die_and_reset()

	await _test_phase3_vault_instance_collision_exception()
	await _test_phase3_collapsible_scaffold_cycle()
	await _test_phase3_level01_flow_and_ui()

	_cleanup_isolated_test_environment()

	print("======================================================")
	print("Resultado: %d PASS / %d FAIL" % [_passed_count, _failed_count])
	if _failed_count > 0:
		printerr("Aserciones fallidas:")
		for msg: String in _failures:
			printerr("  - %s" % msg)

	if _should_quit_after_tests():
		get_tree().quit(0 if _failed_count == 0 else 1)


func _test_project_settings() -> void:
	_assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_width")), 1280, "Viewport width == 1280")
	_assert_eq(int(ProjectSettings.get_setting("display/window/size/viewport_height")), 720, "Viewport height == 720")
	_assert_eq(str(ProjectSettings.get_setting("display/window/stretch/mode")), "canvas_items", "Stretch mode == canvas_items")
	_assert_eq(str(ProjectSettings.get_setting("display/window/stretch/aspect")), "keep", "Stretch aspect == keep")
	_assert_eq(int(ProjectSettings.get_setting("physics/common/physics_ticks_per_second")), 60, "Physics ticks == 60 Hz")
	_assert_eq(bool(ProjectSettings.get_setting("physics/common/physics_interpolation")), true, "Physics interpolation == true")
	_assert_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method")), "gl_compatibility", "Renderer desktop == gl_compatibility")
	_assert_eq(str(ProjectSettings.get_setting("rendering/renderer/rendering_method.mobile")), "gl_compatibility", "Renderer mobile == gl_compatibility")
	_assert_eq(str(ProjectSettings.get_setting("application/run/main_scene")), "res://scenes/main/MainMenu.tscn", "Main scene == MainMenu.tscn")


func _test_autoloads_and_order() -> void:
	var expected_order: Array[String] = [
		"SignalBus",
		"LevelDatabase",
		"SaveManager",
		"AudioManager",
		"GameManager",
		"GhostManager",
	]
	var root_node: Window = get_tree().root
	var found_order: Array[String] = []
	for child: Node in root_node.get_children():
		if expected_order.has(child.name):
			found_order.append(child.name)

	_assert_eq(found_order, expected_order, "Los 6 Autoloads existen y respetan el orden exacto")
	_assert_true(SignalBus != null and LevelDatabase != null and SaveManager != null, "Autoloads base accesibles")
	_assert_true(AudioManager != null and GameManager != null and GhostManager != null, "Autoloads runtime accesibles")


func _test_physics_layers() -> void:
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_1")), "terreno_solido", "Capa 1 == terreno_solido")
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_2")), "paredes_escalables", "Capa 2 == paredes_escalables")
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_3")), "vault_y_andamios", "Capa 3 == vault_y_andamios")
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_4")), "peligros_letales", "Capa 4 == peligros_letales")
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_5")), "interactivos_area", "Capa 5 == interactivos_area")
	_assert_eq(str(ProjectSettings.get_setting("layer_names/2d_physics/layer_6")), "jugador", "Capa 6 == jugador")

	_assert_eq(SignalBus.LAYER_TERRENO, 1, "SignalBus.LAYER_TERRENO == 1")
	_assert_eq(SignalBus.LAYER_PAREDES, 2, "SignalBus.LAYER_PAREDES == 2")
	_assert_eq(SignalBus.LAYER_VAULT_ANDAMIOS, 4, "SignalBus.LAYER_VAULT_ANDAMIOS == 4")
	_assert_eq(SignalBus.LAYER_PELIGROS, 8, "SignalBus.LAYER_PELIGROS == 8")
	_assert_eq(SignalBus.LAYER_INTERACTIVOS, 16, "SignalBus.LAYER_INTERACTIVOS == 16")
	_assert_eq(SignalBus.LAYER_JUGADOR, 32, "SignalBus.LAYER_JUGADOR == 32")


func _has_key_binding(action_name: StringName, keycode: Key) -> bool:
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev: InputEvent in events:
		if ev is InputEventKey:
			var key_ev: InputEventKey = ev as InputEventKey
			if key_ev.keycode == keycode or key_ev.physical_keycode == keycode:
				return true
	return false


func _has_mouse_binding(action_name: StringName, button_index: MouseButton) -> bool:
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev: InputEvent in events:
		if ev is InputEventMouseButton:
			var mouse_ev: InputEventMouseButton = ev as InputEventMouseButton
			if mouse_ev.button_index == button_index:
				return true
	return false


func _has_joy_binding(action_name: StringName, button_index: JoyButton) -> bool:
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	for ev: InputEvent in events:
		if ev is InputEventJoypadButton:
			var joy_ev: InputEventJoypadButton = ev as InputEventJoypadButton
			if joy_ev.button_index == button_index:
				return true
	return false


func _test_input_map_and_escape_protection() -> void:
	SaveManager.set_custom_save_path_for_tests(ISOLATED_SAVE_PATH)
	SaveManager.reset_controls_to_defaults()

	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		_assert_true(InputMap.has_action(action_name), "InputMap contiene acción '%s'" % String(action_name))

	_assert_true(_has_key_binding(&"move_left", KEY_A) and _has_key_binding(&"move_left", KEY_LEFT), "move_left tiene KEY_A y KEY_LEFT")
	_assert_true(_has_key_binding(&"move_right", KEY_D) and _has_key_binding(&"move_right", KEY_RIGHT), "move_right tiene KEY_D y KEY_RIGHT")
	_assert_true(_has_key_binding(&"jump", KEY_SPACE) and _has_joy_binding(&"jump", JOY_BUTTON_A), "jump tiene KEY_SPACE y Joypad 0")
	_assert_true(
		_has_key_binding(&"slide_roll", KEY_S) and _has_key_binding(&"slide_roll", KEY_SHIFT) and _has_joy_binding(&"slide_roll", JOY_BUTTON_B),
		"slide_roll tiene KEY_S, KEY_SHIFT y Joypad 1"
	)
	_assert_true(
		_has_key_binding(&"air_dash", KEY_K) and _has_mouse_binding(&"air_dash", MOUSE_BUTTON_RIGHT) and _has_joy_binding(&"air_dash", JOY_BUTTON_X),
		"air_dash tiene KEY_K, Mouse Right y Joypad 2"
	)
	_assert_true(_has_key_binding(&"trick", KEY_J) and _has_joy_binding(&"trick", JOY_BUTTON_Y), "trick tiene KEY_J y Joypad 3")
	_assert_true(_has_key_binding(&"quick_restart", KEY_R) and _has_joy_binding(&"quick_restart", JOY_BUTTON_BACK), "quick_restart tiene KEY_R y Joypad 4")
	_assert_true(_has_key_binding(&"pause", KEY_ESCAPE) and _has_joy_binding(&"pause", JOY_BUTTON_START), "pause tiene KEY_ESCAPE y Joypad 6")

	var fake_pause_key: InputEventKey = InputEventKey.new()
	fake_pause_key.keycode = KEY_P
	var rebind_rejected: bool = not SaveManager.rebind_action(&"pause", fake_pause_key, 0)
	_assert_true(rebind_rejected, "SaveManager rechaza sobrescribir KEY_ESCAPE en pause")
	_assert_true(SaveManager.has_escape_in_pause(), "KEY_ESCAPE sigue protegida en pause tras intento de remapeo")

	# Simula diccionario de controles manipulado que intenta eliminar KEY_ESCAPE de pause
	var tampered_controls: Dictionary = {
		"pause": [{"type": "key", "keycode": int(KEY_P), "physical_keycode": 0}],
	}
	SaveManager.apply_control_bindings(tampered_controls)
	_assert_true(SaveManager.has_escape_in_pause(), "apply_control_bindings impide eliminar KEY_ESCAPE de pause")
	SaveManager.reset_controls_to_defaults()


func _test_movement_params_and_level_database() -> void:
	var p: MovementParams = MovementParams.new()
	_assert_approx(p.unit_px, 64.0, 0.001, "MovementParams.unit_px == 64.0")
	_assert_approx(p.speed_base, 480.0, 0.001, "MovementParams.speed_base == 480.0")
	_assert_approx(p.speed_flow, 672.0, 0.001, "MovementParams.speed_flow == 672.0")
	_assert_approx(p.speed_rush, 864.0, 0.001, "MovementParams.speed_rush == 864.0")
	_assert_approx(p.run_accel_time, 0.40, 0.001, "MovementParams.run_accel_time == 0.40")
	_assert_approx(p.run_momentum_cap, 65.0, 0.001, "MovementParams.run_momentum_cap == 65.0")
	_assert_approx(p.flow_threshold, 60.0, 0.001, "MovementParams.flow_threshold == 60.0")
	_assert_approx(p.rush_threshold, 85.0, 0.001, "MovementParams.rush_threshold == 85.0")
	_assert_approx(p.gravity_rise, 1792.0, 0.001, "MovementParams.gravity_rise == 1792.0")
	_assert_approx(p.gravity_fall, 2432.0, 0.001, "MovementParams.gravity_fall == 2432.0")
	_assert_approx(p.coyote_time, 0.10, 0.001, "MovementParams.coyote_time == 0.10")
	_assert_approx(p.jump_buffer_time, 0.12, 0.001, "MovementParams.jump_buffer_time == 0.12")
	_assert_approx(p.corner_correction_px, 5.0, 0.001, "MovementParams.corner_correction_px == 5.0")
	_assert_approx(p.vault_window, 0.14, 0.001, "MovementParams.vault_window == 0.14")
	_assert_approx(p.vault_boost, 15.0, 0.001, "MovementParams.vault_boost == 15.0")
	_assert_approx(p.vault_perfect_window, 0.05, 0.001, "MovementParams.vault_perfect_window == 0.05")
	_assert_approx(p.vault_perfect_boost, 20.0, 0.001, "MovementParams.vault_perfect_boost == 20.0")
	_assert_approx(p.slide_slope_boost, 10.0, 0.001, "MovementParams.slide_slope_boost == 10.0")
	_assert_approx(p.roll_window, 0.12, 0.001, "MovementParams.roll_window == 0.12")
	_assert_approx(p.roll_min_fall_height, 320.0, 0.001, "MovementParams.roll_min_fall_height == 320.0")
	_assert_approx(p.roll_boost, 20.0, 0.001, "MovementParams.roll_boost == 20.0")
	_assert_approx(p.hard_landing_stun, 0.50, 0.001, "MovementParams.hard_landing_stun == 0.50")
	_assert_approx(p.wall_run_dry_time, 1.10, 0.001, "MovementParams.wall_run_dry_time == 1.10")
	_assert_approx(p.wall_run_wet_time, 0.75, 0.001, "MovementParams.wall_run_wet_time == 0.75")
	_assert_approx(p.bar_swing_boost, 18.0, 0.001, "MovementParams.bar_swing_boost == 18.0")
	_assert_approx(p.bar_regrab_cooldown, 0.25, 0.001, "MovementParams.bar_regrab_cooldown == 0.25")
	_assert_approx(p.zipline_regrab_cooldown, 0.25, 0.001, "MovementParams.zipline_regrab_cooldown == 0.25")
	_assert_approx(p.air_dash_duration, 0.18, 0.001, "MovementParams.air_dash_duration == 0.18")
	_assert_approx(p.trick_lock_duration, 0.35, 0.001, "MovementParams.trick_lock_duration == 0.35")
	_assert_approx(p.trick_min_air_time, 1.50, 0.001, "MovementParams.trick_min_air_time == 1.50")
	_assert_approx(p.trick_boost, 20.0, 0.001, "MovementParams.trick_boost == 20.0")
	_assert_approx(p.trick_stumble_speed_mult, 0.50, 0.001, "MovementParams.trick_stumble_speed_mult == 0.50")
	_assert_eq(p.max_combo_multiplier, 5, "MovementParams.max_combo_multiplier == 5")
	_assert_approx(p.checkpoint_respawn_time, 0.25, 0.001, "MovementParams.checkpoint_respawn_time == 0.25")

	var levels: Array[LevelConfig] = LevelDatabase.get_all_levels()
	_assert_eq(levels.size(), 3, "LevelDatabase registra exactamente 3 niveles")
	var l1: LevelConfig = LevelDatabase.get_level("level_01")
	var l2: LevelConfig = LevelDatabase.get_level("level_02")
	var l3: LevelConfig = LevelDatabase.get_level("level_03")
	_assert_true(l1 != null and l2 != null and l3 != null, "level_01, level_02 y level_03 existen en LevelDatabase")
	if l1 != null and l2 != null and l3 != null:
		_assert_eq(l1.bpm, 128, "level_01 BPM == 128")
		_assert_eq(l2.bpm, 158, "level_02 BPM == 158")
		_assert_eq(l3.bpm, 172, "level_03 BPM == 172")
		_assert_eq(l1.medals.evaluate_medal(47.5), "Platino Rush", "MedalThresholds: 47.5s -> Platino Rush")
		_assert_eq(l1.medals.evaluate_medal(55.0), "Oro", "MedalThresholds: 55.0s -> Oro")
		_assert_eq(l1.medals.evaluate_medal(70.0), "Plata", "MedalThresholds: 70.0s -> Plata")
		_assert_eq(l1.medals.evaluate_medal(90.0), "Bronce", "MedalThresholds: 90.0s -> Bronce")
		_assert_eq(l1.medals.evaluate_medal(120.0), "Sin medalla", "MedalThresholds: 120.0s -> Sin medalla")

	_assert_eq(UIKit.format_time_ms(65.23), "01:05.230", "UIKit.format_time_ms formatea MM:SS.mmm")


func _test_audio_buses_and_muffle() -> void:
	AudioManager.reset_impact_muffle()

	_assert_eq(AudioServer.bus_count, 4, "AudioServer tiene exactamente 4 buses")
	var bus_names: Array[String] = []
	for i: int in range(AudioServer.bus_count):
		bus_names.append(AudioServer.get_bus_name(i))
	_assert_eq(bus_names, ["Master", "Music", "SFX", "Ambient"], "Buses en orden: Master, Music, SFX, Ambient")

	var music_idx: int = AudioServer.get_bus_index(&"Music")
	_assert_true(music_idx >= 0, "Bus Music existe")
	_assert_true(AudioServer.get_bus_effect_count(music_idx) >= 1, "Bus Music tiene al menos 1 efecto")

	var effect: AudioEffect = AudioServer.get_bus_effect(music_idx, 0)
	_assert_true(effect is AudioEffectLowPassFilter, "Efecto índice 0 de Music es AudioEffectLowPassFilter")
	if effect is AudioEffectLowPassFilter:
		var lowpass: AudioEffectLowPassFilter = effect as AudioEffectLowPassFilter
		_assert_approx(lowpass.cutoff_hz, 20500.0, 0.1, "LowPassFilter inicial en 20500.0 Hz")
		_assert_eq(AudioServer.is_bus_effect_enabled(music_idx, 0), false, "LowPassFilter inicialmente en bypass (enabled == false)")

		AudioManager.trigger_impact_muffle()
		_assert_approx(lowpass.cutoff_hz, 850.0, 0.1, "trigger_impact_muffle baja cutoff_hz a 850.0 Hz")
		_assert_eq(AudioServer.is_bus_effect_enabled(music_idx, 0), true, "trigger_impact_muffle habilita el filtro")

		await get_tree().create_timer(0.45).timeout
		_assert_approx(lowpass.cutoff_hz, 20500.0, 0.1, "Tras 0.4 s restaura cutoff_hz a 20500.0 Hz")
		_assert_eq(AudioServer.is_bus_effect_enabled(music_idx, 0), false, "Tras 0.4 s restaura bypass (enabled == false)")

	var sync_stream: AudioStreamSynchronized = AudioManager.get_synchronized_stream()
	_assert_true(sync_stream != null and sync_stream.stream_count == 3, "AudioStreamSynchronized preparado con 3 capas")
	AudioManager.update_momentum_mix(30.0, 1.0)
	var gains_low: Array[float] = AudioManager.get_layer_linear_gains()
	_assert_true(gains_low[0] > 0.99 and gains_low[1] < 0.01 and gains_low[2] < 0.01, "Mix 0-59% activa solo capa 0")

	AudioManager.update_momentum_mix(70.0, 1.0)
	var gains_flow: Array[float] = AudioManager.get_layer_linear_gains()
	_assert_true(gains_flow[0] > 0.99 and gains_flow[1] > 0.99 and gains_flow[2] < 0.01, "Mix 60-84% activa capas 0 y 1")

	AudioManager.update_momentum_mix(92.0, 1.0)
	var gains_rush: Array[float] = AudioManager.get_layer_linear_gains()
	_assert_true(gains_rush[0] > 0.99 and gains_rush[1] > 0.99 and gains_rush[2] > 0.99, "Mix 85-100% activa las 3 capas")


func _test_save_manager_isolated() -> void:
	SaveManager.set_custom_save_path_for_tests(ISOLATED_SAVE_PATH)
	_assert_eq(SaveManager.get_active_save_path(), ISOLATED_SAVE_PATH, "SaveManager usa ruta aislada de test")

	SaveManager.set_screen_shake_enabled(false, false)
	SaveManager.set_bus_volume("Music", 0.45, false)
	var is_new_best: bool = SaveManager.record_level_completion("level_01", 46.25, "Platino Rush", 0)
	_assert_true(is_new_best, "record_level_completion guarda nueva mejor marca")
	_assert_true(FileAccess.file_exists(ISOLATED_SAVE_PATH), "Archivo JSON aislado creado en disco")

	var snapshot: Dictionary = SaveManager.get_data_snapshot()
	_assert_true(
		snapshot.has("mejores_marcas") and snapshot.has("fantasmas") and snapshot.has("controles_usuario") and snapshot.has("accesibilidad"),
		"JSON de SaveManager contiene exactamente las 4 llaves raíz obligatorias"
	)

	# Recarga desde disco en una instancia limpia de lectura
	SaveManager.set_custom_save_path_for_tests(ISOLATED_SAVE_PATH)
	_assert_eq(SaveManager.is_screen_shake_enabled(), false, "Persistencia screen_shake_enabled tras recarga")
	_assert_approx(SaveManager.get_bus_volume("Music"), 0.45, 0.001, "Persistencia volumen Music tras recarga")
	var loaded_record: Dictionary = SaveManager.get_best_record("level_01")
	_assert_approx(float(loaded_record.get("best_time_sec", -1.0)), 46.25, 0.001, "Persistencia best_time_sec tras recarga")
	_assert_eq(str(loaded_record.get("medal", "")), "Platino Rush", "Persistencia medalla tras recarga")


func _test_ghost_manager_interpolation() -> void:
	SaveManager.set_custom_save_path_for_tests(ISOLATED_SAVE_PATH)

	GhostManager.start_recording("level_01")
	_assert_true(GhostManager.record_sample(0.0, Vector2(0.0, 0.0), Vector2(480.0, 0.0), "RUN", 1, true), "Graba muestra t=0.0")
	_assert_true(GhostManager.record_sample(1.0, Vector2(100.0, 200.0), Vector2(680.0, -100.0), "JUMP", 1, true), "Graba muestra t=1.0")
	var rec: GhostRecording = GhostManager.stop_recording(1.0)
	_assert_true(rec != null and rec.samples.size() == 2, "GhostRecording almacena 2 muestras")

	var saved: bool = GhostManager.save_ghost(rec)
	_assert_true(saved, "GhostManager guarda ghost_level_01.json junto a SaveManager")

	var loaded: GhostRecording = GhostManager.load_ghost("level_01")
	_assert_true(loaded != null and loaded.samples.size() == 2, "GhostManager carga ghost_level_01.json")

	var mid_sample: Dictionary = GhostManager.sample_ghost_at(0.5)
	var mid_pos_var: Variant = mid_sample.get("position", Vector2.ZERO)
	_assert_true(mid_pos_var is Vector2, "sample_ghost_at devuelve position: Vector2")
	if mid_pos_var is Vector2:
		var mid_pos: Vector2 = mid_pos_var as Vector2
		_assert_approx(mid_pos.x, 50.0, 0.01, "Interpolación lineal fantasma X en t=0.5 == 50.0")
		_assert_approx(mid_pos.y, 100.0, 0.01, "Interpolación lineal fantasma Y en t=0.5 == 100.0")

	var quarter_sample: Dictionary = GhostManager.sample_ghost_at(0.25)
	_assert_approx(float(quarter_sample.get("x", -1.0)), 25.0, 0.01, "Interpolación lineal fantasma X en t=0.25 == 25.0")
	_assert_approx(float(quarter_sample.get("y", -1.0)), 50.0, 0.01, "Interpolación lineal fantasma Y en t=0.25 == 50.0")


func _on_test_quick_restarted(level_id: String) -> void:
	_quick_restart_signal_received = true
	_quick_restart_level_id = level_id


func _test_game_manager_contracts() -> void:
	_quick_restart_signal_received = false
	_quick_restart_level_id = ""
	if not SignalBus.level_quick_restarted.is_connected(_on_test_quick_restarted):
		SignalBus.level_quick_restarted.connect(_on_test_quick_restarted)

	GameManager.start_level("level_01")
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	var time_before_death: float = GameManager.elapsed_time_sec
	_assert_true(time_before_death > 0.0, "GameManager incrementa elapsed_time_sec durante carrera activa")

	SignalBus.player_died.emit("test_hazard")
	_assert_eq(GameManager.deaths_count, 1, "GameManager incrementa deaths_count al morir")
	_assert_true(GameManager.is_run_active, "GameManager mantiene is_run_active == true tras morir")

	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

	_assert_true(
		GameManager.elapsed_time_sec > time_before_death,
		"Contrato innegociable: elapsed_time_sec NO se detiene ni retrocede al morir"
	)

	var mock_resettable: MockResettableNode = MockResettableNode.new()
	mock_resettable.add_to_group(SignalBus.GRUPO_RESETTABLE)
	add_child(mock_resettable)

	GameManager.trigger_quick_restart()
	_assert_approx(GameManager.elapsed_time_sec, 0.0, 0.0001, "Quick Restart reinicia elapsed_time_sec a 0.0")
	_assert_eq(mock_resettable.reset_calls, 1, "Quick Restart invoca reset() en nodos de resettable_objects")
	_assert_true(
		_quick_restart_signal_received and _quick_restart_level_id == "level_01",
		"Quick Restart emite SignalBus.level_quick_restarted sin recargar escena"
	)

	mock_resettable.queue_free()
	GameManager.stop_run()
	AudioManager.reset_impact_muffle()
	if SignalBus.level_quick_restarted.is_connected(_on_test_quick_restarted):
		SignalBus.level_quick_restarted.disconnect(_on_test_quick_restarted)


func _test_ui_scenes_instantiation() -> void:
	var main_menu_packed: PackedScene = ResourceLoader.load("res://scenes/main/MainMenu.tscn") as PackedScene
	_assert_true(main_menu_packed != null, "MainMenu.tscn se carga sin errores")
	if main_menu_packed != null:
		var main_menu: Control = main_menu_packed.instantiate() as Control
		_assert_true(main_menu != null, "MainMenu.tscn se instancia como Control")
		if main_menu != null:
			add_child(main_menu)
			await get_tree().process_frame
			await get_tree().process_frame

			var rebind_nodes: Array[Node] = get_tree().get_nodes_in_group(UIKit.GRUPO_REBIND)
			_assert_eq(rebind_nodes.size(), 8, "MainMenu registra 8 capturadores en ui_rebind_capturers")
			var scarf_var: Variant = main_menu.call("get_runner_scarf")
			_assert_true(scarf_var is Line2D and (scarf_var as Line2D).points.size() >= 10, "MainMenu construye y anima Line2D de cinta cian")

			main_menu.queue_free()
			await get_tree().process_frame

	var level_select_packed: PackedScene = ResourceLoader.load("res://scenes/main/LevelSelect.tscn") as PackedScene
	_assert_true(level_select_packed != null, "LevelSelect.tscn se carga sin errores")
	if level_select_packed != null:
		var level_select: Control = level_select_packed.instantiate() as Control
		_assert_true(level_select != null, "LevelSelect.tscn se instancia como Control")
		if level_select != null:
			add_child(level_select)
			await get_tree().process_frame
			await get_tree().process_frame

			var card_count: int = int(level_select.call("get_level_cards_count"))
			_assert_eq(card_count, 3, "LevelSelect renderiza las 3 tarjetas de niveles")
			var launched: bool = bool(level_select.call("trigger_run_level", "level_02"))
			_assert_eq(launched, false, "LevelSelect evita fallo cuando la escena aún no existe")
			_assert_true(bool(level_select.call("is_notice_visible")), "LevelSelect muestra aviso limpio en pantalla")

			level_select.queue_free()
			await get_tree().process_frame


# --- SUITE DE FASE 2 (CONTROLADOR 2D, FSM 11 ESTADOS, CÁMARA, BUFANDA Y FANTASMA) ---

func _create_static_box(
	parent_node: Node,
	box_pos: Vector2,
	box_size: Vector2,
	layer_mask: int
) -> StaticBody2D:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = box_pos
	body.collision_layer = layer_mask
	body.collision_mask = 0
	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = box_size
	col.shape = rect
	body.add_child(col)
	parent_node.add_child(body)
	return body


func _test_phase2_player_and_ghost_instantiation() -> void:
	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	_assert_true(player_packed != null, "Fase 2: Player.tscn se carga sin errores")
	var ghost_packed: PackedScene = ResourceLoader.load("res://scenes/player/GhostRunner.tscn") as PackedScene
	_assert_true(ghost_packed != null, "Fase 2: GhostRunner.tscn se carga sin errores")

	if player_packed == null or ghost_packed == null:
		return

	var player: PlayerController = player_packed.instantiate() as PlayerController
	_assert_true(player != null, "Fase 2: Player.tscn se instancia como PlayerController")
	var ghost: GhostRunner = ghost_packed.instantiate() as GhostRunner
	_assert_true(ghost != null, "Fase 2: GhostRunner.tscn se instancia como GhostRunner")
	if player == null or ghost == null:
		return

	player.set_physics_process(false)
	add_child(player)
	add_child(ghost)
	await get_tree().physics_frame

	_assert_eq(player.collision_layer, SignalBus.LAYER_JUGADOR, "Fase 2: Player collision_layer == 32")
	_assert_eq(player.collision_mask, 7, "Fase 2: Player collision_mask == 7")
	_assert_true(player.is_in_group(SignalBus.GRUPO_PLAYER), "Fase 2: Player pertenece al grupo player")
	_assert_true(player.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 2: Player pertenece al grupo resettable_objects")

	_assert_true(player.body_collision != null and player.body_collision.shape is RectangleShape2D, "Fase 2: BodyCollision instanciado")
	if player.body_collision != null and player.body_collision.shape is RectangleShape2D:
		var rect: RectangleShape2D = player.body_collision.shape as RectangleShape2D
		_assert_eq(rect.size, Vector2(28.0, 56.0), "Fase 2: Hitbox de pie == 28x56")
		_assert_eq(player.body_collision.position, Vector2(0.0, -28.0), "Fase 2: Centro hitbox de pie en (0, -28)")
		player.set_crouching_hitbox()
		_assert_eq(rect.size, Vector2(28.0, 28.0), "Fase 2: Hitbox agachada == 28x28")
		_assert_eq(player.body_collision.position, Vector2(0.0, -14.0), "Fase 2: Centro hitbox agachada en (0, -14)")
		player.set_standing_hitbox()

	_assert_true(player.ceiling_check != null and player.ceiling_check.collision_mask == 7, "Fase 2: CeilingCheck máscara 7")
	_assert_true(player.vault_check != null and player.vault_check.collision_mask == 4, "Fase 2: VaultCheck máscara 4")
	_assert_true(player.wall_check_left != null and player.wall_check_left.collision_mask == 2, "Fase 2: WallCheckLeft máscara 2")
	_assert_true(player.wall_check_right != null and player.wall_check_right.collision_mask == 2, "Fase 2: WallCheckRight máscara 2")
	_assert_true(player.visual != null and player.scarf != null and player.camera != null, "Fase 2: RunnerVisual2D, ScarfPhysics2D y RushCamera2D instanciados")

	var registered_states: Array[StringName] = player.state_machine.get_registered_state_names()
	_assert_eq(registered_states.size(), 11, "Fase 2: StateMachine registra exactamente 11 estados")
	for expected_name: StringName in StateMachine.ALL_STATE_NAMES:
		_assert_true(registered_states.has(expected_name), "Fase 2: Estado '%s' registrado" % String(expected_name))

	# GhostRunner oculto sin grabación y visible con grabación cargada
	GhostManager.set_playback_recording(null)
	await get_tree().physics_frame
	_assert_eq(ghost.visible, false, "Fase 2: GhostRunner oculto cuando no existe fantasma")

	var rec: GhostRecording = GhostRecording.new()
	rec.level_id = "level_01"
	rec.samples = [
		{"t": 0.0, "x": 10.0, "y": 0.0, "vx": 480.0, "vy": 0.0, "state": "Run", "facing": 1},
		{"t": 1.0, "x": 490.0, "y": -50.0, "vx": 480.0, "vy": 0.0, "state": "Jump", "facing": 1},
	]
	GameManager.current_level_id = "level_01"
	GameManager.elapsed_time_sec = 0.5
	GhostManager.set_playback_recording(rec)
	await get_tree().physics_frame
	_assert_eq(ghost.visible, true, "Fase 2: GhostRunner visible con grabación activa")
	_assert_approx(ghost.global_position.x, 250.0, 1.0, "Fase 2: GhostRunner interpola posición X correctamente")

	GhostManager.set_playback_recording(null)
	GameManager.current_level_id = ""
	GameManager.elapsed_time_sec = 0.0
	player.queue_free()
	ghost.queue_free()
	await get_tree().process_frame


func _test_phase2_fsm_closed_matrix() -> void:
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(1200.0, 40.0), SignalBus.LAYER_TERRENO)
	var low_ceiling: StaticBody2D = _create_static_box(arena, Vector2(0.0, -44.0), Vector2(400.0, 16.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# Vault -> Slide y Vault -> Trick prohibidos; AirDash bloqueado antes de 50 % y permitido desde 50 %
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false})
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_SLIDE), false, "Fase 2 FSM: Vault -> Slide bloqueado")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_TRICK), false, "Fase 2 FSM: Vault -> Trick bloqueado")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), false, "Fase 2 FSM: Vault -> AirDash bloqueado antes del 50 %")
	player.state_machine.current_state.elapsed_time = VaultState.VAULT_DURATION_SEC * 0.55
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), true, "Fase 2 FSM: Vault -> AirDash permitido desde el 50 %")

	# AirDash -> Trick prohibido
	player.air_dash_charges = 1
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_AIR_DASH), "Fase 2 FSM: transición Vault -> AirDash exitosa")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_TRICK), false, "Fase 2 FSM: AirDash -> Trick bloqueado")

	# Trick -> AirDash prohibido durante el bloqueo de 0.35 s; Trick -> Fall bloqueado antes de 0.35 s
	player.air_dash_charges = 1
	player.state_machine.force_transition_to(StateMachine.STATE_TRICK)
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), false, "Fase 2 FSM: Trick -> AirDash bloqueado durante 0.35 s")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_FALL), false, "Fase 2 FSM: Trick -> Fall bloqueado antes de 0.35 s")
	player.state_machine.current_state.elapsed_time = player.params.trick_lock_duration
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_FALL), true, "Fase 2 FSM: Trick -> Fall permitido tras 0.35 s")

	# Slide -> Run y Slide -> Jump bloqueados bajo techo bajo real (CeilingCheck ShapeCast2D)
	player.state_machine.force_transition_to(StateMachine.STATE_SLIDE)
	await get_tree().physics_frame
	_assert_true(player.is_ceiling_blocked(), "Fase 2 FSM: CeilingCheck detecta techo bajo real")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_RUN), false, "Fase 2 FSM: Slide -> Run bloqueado con techo")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), false, "Fase 2 FSM: Slide -> Jump bloqueado con techo")

	# Al retirar el techo, Slide -> Run y Slide -> Jump vuelven a permitirse
	low_ceiling.position = Vector2(0.0, -500.0)
	await get_tree().physics_frame
	_assert_eq(player.is_ceiling_blocked(), false, "Fase 2 FSM: CeilingCheck libre al despejar techo")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_RUN), true, "Fase 2 FSM: Slide -> Run permitido con techo libre")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), true, "Fase 2 FSM: Slide -> Jump permitido con techo libre")

	# Roll -> Jump permitido solo en último 30 %
	player.state_machine.force_transition_to(StateMachine.STATE_ROLL)
	player.state_machine.current_state.elapsed_time = RollState.ROLL_DURATION_SEC * 0.50
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), false, "Fase 2 FSM: Roll -> Jump bloqueado antes del último 30 %")
	player.state_machine.current_state.elapsed_time = RollState.ROLL_DURATION_SEC * 0.75
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), true, "Fase 2 FSM: Roll -> Jump permitido en último 30 %")

	# Fall -> Jump bloqueado con coyote_timer == 0.0 y permitido con coyote_timer > 0.0
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.coyote_timer = 0.0
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), false, "Fase 2 FSM: Fall -> Jump bloqueado con coyote_timer == 0")
	player.coyote_timer = 0.05
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_JUMP), true, "Fase 2 FSM: Fall -> Jump permitido con coyote_timer > 0")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase2_physics_and_momentum_rules() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(2000.0, 20.0), Vector2(6000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1. Tope de momentum de carrera sola en 65.0 %
	player.enable_test_input(true)
	player.set_test_move_axis(1.0)
	for _i: int in range(150):
		player._physics_process(DT)
	_assert_approx(player.momentum, 65.0, 0.1, "Fase 2 Física: carrera sola alcanza tope exacto de 65.0 %")
	_assert_true(player.momentum <= player.params.run_momentum_cap + 0.001, "Fase 2 Física: carrera sola nunca supera 65.0 %")
	player.set_test_move_axis(0.0)

	# 2. Vault normal (+15 %) vs perfecto (+20 %)
	player.set_momentum(10.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false})
	_assert_approx(player.momentum, 25.0, 0.01, "Fase 2 Física: Vault normal otorga +15 % momentum")
	player.set_momentum(10.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": true})
	_assert_approx(player.momentum, 30.0, 0.01, "Fase 2 Física: Vault perfecto otorga +20 % momentum")

	# 3. Jump anula floor_snap_length durante exactamente 1 tick físico y restaura 10.0
	player.state_machine.force_transition_to(StateMachine.STATE_RUN)
	player.global_position = Vector2(0.0, 0.0)
	player.velocity = Vector2.ZERO
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_JUMP), "Fase 2 Física: Run -> Jump exitoso")
	_assert_approx(player.floor_snap_length, 0.0, 0.001, "Fase 2 Física: Jump anula floor_snap_length a 0.0 al entrar")
	_assert_eq(player.floor_snap_disabled_ticks, 1, "Fase 2 Física: floor_snap_disabled_ticks == 1")
	player._physics_process(DT)
	_assert_approx(player.floor_snap_length, 10.0, 0.001, "Fase 2 Física: floor_snap_length restaurado a 10.0 tras exactamente 1 tick")
	_assert_eq(player.floor_snap_disabled_ticks, 0, "Fase 2 Física: floor_snap_disabled_ticks == 0 tras 1 tick")

	# 4. Caída > 320 px CON Roll: evita stun y suma +20 %
	player.global_position = Vector2(100.0, -4.0)
	player.velocity = Vector2(300.0, 600.0)
	player.set_momentum(20.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.is_tracking_fall = true
	player.fall_start_y = -420.0
	player.roll_buffer_timer = player.params.roll_window
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_ROLL, "Fase 2 Física: caída > 320 px con Roll entra en Roll")
	_assert_approx(player.hard_landing_stun_timer, 0.0, 0.001, "Fase 2 Física: Roll evita hard_landing_stun")
	_assert_approx(player.momentum, 40.0, 0.1, "Fase 2 Física: Roll tras caída > 320 px suma +20 %")

	# 5. Caída > 320 px SIN Roll: activa hard_landing_stun de 0.50 s
	player.global_position = Vector2(150.0, -4.0)
	player.velocity = Vector2(300.0, 600.0)
	player.set_momentum(50.0)
	player.roll_buffer_timer = 0.0
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.is_tracking_fall = true
	player.fall_start_y = -420.0
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_RUN, "Fase 2 Física: caída > 320 px sin Roll aterriza en Run")
	_assert_approx(player.hard_landing_stun_timer, 0.50, 0.02, "Fase 2 Física: caída > 320 px sin Roll aplica stun de 0.50 s")
	_assert_true(player.momentum < 50.0, "Fase 2 Física: aterrizaje duro penaliza momentum")

	# 6. Roll con techo bajo encadena automáticamente a Slide al terminar
	player.hard_landing_stun_timer = 0.0
	player.global_position = Vector2(200.0, 0.0)
	player.velocity = Vector2(400.0, 0.0)
	player.set_ceiling_blocked_override_for_tests(1)
	player.state_machine.force_transition_to(StateMachine.STATE_ROLL)
	for _i: int in range(24):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_SLIDE, "Fase 2 Física: Roll bajo techo encadena automáticamente a Slide")
	player.set_ceiling_blocked_override_for_tests(-1)

	# 7. WallRun seco (1.10 s) y húmedo (0.75 s)
	player.global_position = Vector2(200.0, -300.0)
	player.velocity = Vector2.ZERO
	player.state_machine.force_transition_to(StateMachine.STATE_WALL_RUN, {"wall_side": 1, "is_wet": false, "require_wall_contact": false})
	for _i: int in range(60):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_WALL_RUN, "Fase 2 Física: WallRun seco sigue activo a 1.00 s")
	for _i: int in range(7):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 2 Física: WallRun seco termina automáticamente a 1.10 s")

	player.global_position = Vector2(200.0, -300.0)
	player.velocity = Vector2.ZERO
	player.state_machine.force_transition_to(StateMachine.STATE_WALL_RUN, {"wall_side": 1, "is_wet": true, "require_wall_contact": false})
	for _i: int in range(40):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_WALL_RUN, "Fase 2 Física: WallRun húmedo sigue activo a 0.67 s")
	for _i: int in range(6):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 2 Física: WallRun húmedo termina automáticamente a 0.75 s")

	# 8. BarSwing y Zipline: cooldown 0.25 s por instancia y Zipline induce Rush (>= 85 %)
	var mock_bar: Node2D = Node2D.new()
	arena.add_child(mock_bar)
	player.global_position = Vector2(300.0, -200.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(player.enter_bar_swing(mock_bar, Vector2(300.0, -256.0), 56.0), "Fase 2 Física: enter_bar_swing entra en BarSwing")
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_JUMP), "Fase 2 Física: salida de BarSwing a Jump")
	_assert_eq(player.enter_bar_swing(mock_bar, Vector2(300.0, -256.0), 56.0), false, "Fase 2 Física: BarSwing respeta cooldown 0.25 s por instancia")
	for _i: int in range(16):
		player._physics_process(DT)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(player.enter_bar_swing(mock_bar, Vector2(300.0, -256.0), 56.0), "Fase 2 Física: BarSwing permite re-agarre tras 0.25 s")

	var mock_zip: Node2D = Node2D.new()
	arena.add_child(mock_zip)
	player.set_momentum(20.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(player.enter_zipline(mock_zip, Vector2(300.0, -250.0), Vector2(700.0, -220.0)), "Fase 2 Física: enter_zipline entra en Zipline")
	_assert_true(player.momentum >= 85.0 and player.is_rush, "Fase 2 Física: Zipline induce automáticamente estado Rush (>= 85 %)")
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_JUMP), "Fase 2 Física: salida de Zipline a Jump")
	_assert_eq(player.enter_zipline(mock_zip, Vector2(300.0, -250.0), Vector2(700.0, -220.0)), false, "Fase 2 Física: Zipline respeta cooldown 0.25 s por instancia")
	for _i: int in range(16):
		player._physics_process(DT)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(player.enter_zipline(mock_zip, Vector2(300.0, -250.0), Vector2(700.0, -220.0)), "Fase 2 Física: Zipline permite re-agarre tras 0.25 s")

	# 9. AirDash: consume 1 carga, dura 0.18 s sin gravedad a velocidad Rush (864 px/s)
	player.global_position = Vector2(300.0, -500.0)
	player.velocity = Vector2(200.0, 250.0)
	player.facing_dir = 1
	player.air_dash_charges = 1
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_AIR_DASH), "Fase 2 Física: Fall -> AirDash exitoso")
	_assert_eq(player.air_dash_charges, 0, "Fase 2 Física: AirDash consume 1 carga de air_dash_charges")
	for _i: int in range(10):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_AIR_DASH, "Fase 2 Física: AirDash sigue activo antes de 0.18 s")
	_assert_approx(player.velocity.x, 864.0, 0.1, "Fase 2 Física: AirDash mantiene velocidad Rush (864 px/s)")
	_assert_approx(player.velocity.y, 0.0, 0.001, "Fase 2 Física: AirDash mantiene gravedad nula (vy == 0.0)")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 2 Física: AirDash termina tras 0.18 s hacia Fall")

	# 10. Trick completado (0.35 s) suma +20 % y recarga AirDash; aterrizaje prematuro aplica tropiezo 0.50x
	player.global_position = Vector2(300.0, -500.0)
	player.velocity = Vector2(500.0, -100.0)
	player.set_momentum(30.0)
	player.air_dash_charges = 0
	player.state_machine.force_transition_to(StateMachine.STATE_TRICK, {"trick_name": "front_flip"})
	for _i: int in range(21):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 2 Física: Trick completado (0.35 s) transiciona a Fall")
	_assert_approx(player.momentum, 50.0, 0.1, "Fase 2 Física: Trick completado suma +20 % momentum")
	_assert_eq(player.air_dash_charges, 1, "Fase 2 Física: Trick completado recarga air_dash_charges = 1")

	player.global_position = Vector2(300.0, -2.0)
	player.velocity = Vector2(600.0, 300.0)
	player.set_momentum(60.0)
	player.state_machine.force_transition_to(StateMachine.STATE_TRICK, {"trick_name": "back_flip"})
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_RUN, "Fase 2 Física: Trick con aterrizaje prematuro transiciona a Run")
	_assert_approx(player.velocity.x, 300.0, 5.0, "Fase 2 Física: Trick prematuro aplica tropiezo 0.50x en velocidad")
	_assert_true(player.momentum < 60.0, "Fase 2 Física: Trick prematuro penaliza momentum")

	arena.queue_free()
	await get_tree().process_frame


func _on_test_player_respawned(pos: Vector2) -> void:
	_respawn_signal_received = true
	_respawn_signal_pos = pos


func _test_phase2_camera_scarf_die_and_reset() -> void:
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(300.0, 20.0), Vector2(1200.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(50.0, 0.0)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1. RushCamera2D: zoom 1.0 -> 0.90 y offset.x compensado (35 % base / 22 % Rush)
	var cam: RushCamera2D = player.camera
	cam.set_facing_dir(1)
	cam.set_rush_mode(false)
	cam.snap_to_targets()
	_assert_approx(cam.zoom.x, 1.0, 0.001, "Fase 2 Cámara: zoom base == 1.0")
	_assert_approx(cam.offset.x, 192.0, 0.1, "Fase 2 Cámara: offset.x base ubica corredor al 35 % (192 px)")

	SignalBus.rush_state_changed.emit(true)
	for _i: int in range(60):
		cam.step_camera(0.05)
	_assert_approx(cam.zoom.x, 0.90, 0.005, "Fase 2 Cámara: zoom Rush interpola a 0.90 (-10 %)")
	var expected_rush_offset: float = (1280.0 / 0.90) * (0.50 - 0.22)
	_assert_approx(cam.offset.x, expected_rush_offset, 2.0, "Fase 2 Cámara: offset.x Rush compensado ubica corredor al 22 % (78 % delante)")

	# Bloqueo de screen shake por accesibilidad
	SaveManager.set_screen_shake_enabled(false, false)
	SignalBus.camera_shake_requested.emit(4.0, 0.10)
	cam.step_camera(0.016)
	_assert_eq(cam.is_shake_active(), false, "Fase 2 Cámara: screen shake bloqueado cuando accesibilidad lo desactiva")
	_assert_eq(cam.get_current_shake_offset(), Vector2.ZERO, "Fase 2 Cámara: desplazamiento shake == Vector2.ZERO sin accesibilidad")

	SaveManager.set_screen_shake_enabled(true, false)
	SignalBus.camera_shake_requested.emit(4.0, 0.10)
	_assert_eq(cam.is_shake_active(), true, "Fase 2 Cámara: screen shake activo cuando accesibilidad está habilitada")
	SignalBus.rush_state_changed.emit(false)

	# 2. ScarfPhysics2D: sin valores NaN tras pasos físicos con velocidad y viento
	var scarf: ScarfPhysics2D = player.scarf
	for i: int in range(30):
		scarf.step_physics(
			Vector2(100.0 + float(i) * 14.4, -48.0),
			Vector2(864.0, -120.0),
			Vector2(-320.0, 80.0),
			90.0,
			2,
			1,
			1.0 / 60.0
		)
	_assert_true(scarf.has_valid_finite_points(), "Fase 2 Bufanda: 12 segmentos finitos sin NaN tras simulación física")

	# 3. die() y respawn en 0.25 s sin detener GameManager.elapsed_time_sec + reset()
	_respawn_signal_received = false
	_respawn_signal_pos = Vector2.ZERO
	if not SignalBus.player_respawned.is_connected(_on_test_player_respawned):
		SignalBus.player_respawned.connect(_on_test_player_respawned)

	GameManager.start_level("level_01", Vector2(50.0, 0.0))
	player.spawn_position = Vector2(50.0, 0.0)
	player.set_checkpoint(1, Vector2(320.0, 0.0))
	player.global_position = Vector2(600.0, 120.0)
	player.set_momentum(75.0)
	await get_tree().physics_frame
	var timer_before_die: float = GameManager.elapsed_time_sec

	player.die("test_pit")
	_assert_true(player.is_respawning(), "Fase 2 Respawn: die() bloquea control durante 0.25 s")

	for _i: int in range(18):
		await get_tree().physics_frame

	_assert_eq(player.is_respawning(), false, "Fase 2 Respawn: control restaurado tras 0.25 s")
	_assert_true(_respawn_signal_received, "Fase 2 Respawn: emite SignalBus.player_respawned")
	_assert_true(_respawn_signal_pos.is_equal_approx(Vector2(320.0, 0.0)), "Fase 2 Respawn: señal reporta active_checkpoint_position")
	_assert_true(player.global_position.is_equal_approx(Vector2(320.0, 0.0)), "Fase 2 Respawn: recoloca en active_checkpoint_position")
	_assert_approx(player.momentum, 0.0, 0.001, "Fase 2 Respawn: reinicia momentum a 0.0")
	_assert_true(GameManager.elapsed_time_sec > timer_before_die, "Fase 2 Respawn: GameManager.elapsed_time_sec nunca se detiene")

	# reset() restaura al spawn original
	player.set_momentum(60.0)
	player.reset()
	_assert_true(player.global_position.is_equal_approx(Vector2(50.0, 0.0)), "Fase 2 Reset: restaura global_position a spawn_position")
	_assert_true(player.active_checkpoint_position.is_equal_approx(Vector2(50.0, 0.0)), "Fase 2 Reset: restaura active_checkpoint_position")
	_assert_approx(player.momentum, 0.0, 0.001, "Fase 2 Reset: restaura momentum a 0.0")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_RUN, "Fase 2 Reset: fuerza transición limpia a Run")

	if SignalBus.player_respawned.is_connected(_on_test_player_respawned):
		SignalBus.player_respawned.disconnect(_on_test_player_respawned)
	GameManager.stop_run()
	AudioManager.reset_impact_muffle()
	arena.queue_free()
	await get_tree().process_frame


# --- SUITE DE FASE 3 (VAULT POR INSTANCIA, OBSTÁCULOS, UI EN PARTIDA Y NIVEL 1) ---

func _test_phase3_vault_instance_collision_exception() -> void:
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(1200.0, 40.0), SignalBus.LAYER_TERRENO)

	var vault_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/VaultObstacle.tscn") as PackedScene
	var scaf_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/CollapsibleScaffold.tscn") as PackedScene
	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene

	var vault_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	vault_obs.position = Vector2(36.0, 0.0)
	arena.add_child(vault_obs)

	var scaffold: CollapsibleScaffold = scaf_packed.instantiate() as CollapsibleScaffold
	scaffold.position = Vector2(0.0, 1.0)
	arena.add_child(scaffold)

	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	player.facing_dir = 1
	player.vault_buffer_timer = player.params.vault_window
	_assert_true(player.can_trigger_vault(), "Fase 3 Vault: VaultCheck detecta VaultObstacle en capa 3")
	var payload: Dictionary = player.build_vault_payload()
	_assert_true(player.state_machine.transition_to(StateMachine.STATE_VAULT, payload), "Fase 3 Vault: entra en VaultState")

	_assert_eq(player.collision_mask, 7, "Fase 3 Vault: mantiene intacto el bit de capa 3 (collision_mask == 7)")
	var exceptions: Array[PhysicsBody2D] = player.get_vault_collision_exceptions()
	_assert_true(exceptions.has(vault_obs.get_physics_body()), "Fase 3 Vault: añade excepción por instancia al VaultObstacle")
	_assert_eq(exceptions.has(scaffold.get_physics_body()), false, "Fase 3 Vault: NO añade excepción al CollapsibleScaffold adyacente")
	_assert_true(
		player.test_move(Transform2D(0.0, Vector2(0.0, 0.0)), Vector2(0.0, 4.0)),
		"Fase 3 Vault: el corredor sigue colisionando sólidamente con el andamio en capa 3"
	)

	player.state_machine.force_transition_to(StateMachine.STATE_RUN)
	_assert_eq(player.get_vault_collision_exceptions().size(), 0, "Fase 3 Vault: exit() limpia excepciones de colisión")

	player.add_vault_collision_exception(vault_obs.get_physics_body())
	player.reset()
	_assert_eq(player.get_vault_collision_exceptions().size(), 0, "Fase 3 Vault: reset() limpia excepciones pendientes")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase3_collapsible_scaffold_cycle() -> void:
	const DT: float = 1.0 / 60.0
	var scaf_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/CollapsibleScaffold.tscn") as PackedScene
	_assert_true(scaf_packed != null, "Fase 3 Andamio: CollapsibleScaffold.tscn se carga sin errores")
	if scaf_packed == null:
		return

	var scaf: CollapsibleScaffold = scaf_packed.instantiate() as CollapsibleScaffold
	scaf.collapse_delay_sec = 0.80
	scaf.warning_lead_sec = 0.50
	scaf.respawn_delay_sec = 3.0
	scaf.set_physics_process(false)
	add_child(scaf)
	await get_tree().process_frame

	_assert_true(scaf.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 3 Andamio: pertenece a resettable_objects")
	_assert_eq(scaf.is_collapsed(), false, "Fase 3 Andamio: inicia intacto")
	_assert_eq(scaf.is_collider_disabled(), false, "Fase 3 Andamio: colisionador activo al inicio")

	scaf.trigger_step()
	for _i: int in range(15):
		scaf._physics_process(DT)
	_assert_eq(scaf.is_warning_active(), false, "Fase 3 Andamio: sin aviso aún a 0.25 s")

	for _i: int in range(3):
		scaf._physics_process(DT)
	_assert_eq(scaf.is_warning_active(), true, "Fase 3 Andamio: activa aviso visual a 0.30 s (0.50 s antes de caer)")
	_assert_eq(scaf.is_collapsed(), false, "Fase 3 Andamio: sigue sólido durante el aviso")

	for _i: int in range(30):
		scaf._physics_process(DT)
	_assert_eq(scaf.is_collapsed(), true, "Fase 3 Andamio: colapsa exactamente a 0.80 s")
	_assert_eq(scaf.is_collider_disabled(), true, "Fase 3 Andamio: desactiva su colisionador al colapsar")

	scaf.reset()
	_assert_eq(scaf.is_collapsed(), false, "Fase 3 Andamio: reset() restaura estado intacto de inmediato")
	_assert_eq(scaf.is_collider_disabled(), false, "Fase 3 Andamio: reset() reactiva el colisionador")
	_assert_eq(scaf.is_warning_active(), false, "Fase 3 Andamio: reset() limpia el aviso visual")

	scaf.queue_free()
	await get_tree().process_frame


func _on_test_level_completed(summary: Dictionary) -> void:
	_level_completed_signal_received = true
	_level_completed_payload = summary.duplicate(true)


func _test_phase3_level01_flow_and_ui() -> void:
	var level_path: String = "res://scenes/levels/Level01DawnRooftops.tscn"
	_assert_true(ResourceLoader.exists(level_path), "Fase 3 Nivel 1: ResourceLoader.exists(Level01DawnRooftops.tscn) == true")

	var phase3_save_path: String = ISOLATED_TEST_DIR.path_join("rush_phase3_data.json")
	SaveManager.set_custom_save_path_for_tests(phase3_save_path)

	var level_packed: PackedScene = ResourceLoader.load(level_path) as PackedScene
	_assert_true(level_packed != null, "Fase 3 Nivel 1: Level01DawnRooftops.tscn se carga sin errores")
	if level_packed == null:
		return

	var level: Level01DawnRooftops = level_packed.instantiate() as Level01DawnRooftops
	_assert_true(level != null, "Fase 3 Nivel 1: instancia como Level01DawnRooftops")
	if level == null:
		return

	add_child(level)
	await get_tree().physics_frame
	await get_tree().physics_frame

	# 1. Estructura completa del circuito
	_assert_eq(level.parallax_layers.size(), 4, "Fase 3 Nivel 1: contiene exactamente 4 capas Parallax2D")
	_assert_eq(level.checkpoints.size(), 3, "Fase 3 Nivel 1: contiene 3 CheckpointAntenna")
	var cp_indices: Array[int] = []
	for cp: CheckpointAntenna in level.checkpoints:
		cp_indices.append(cp.checkpoint_index)
	_assert_eq(cp_indices, [1, 2, 3], "Fase 3 Nivel 1: checkpoints indexados 1, 2 y 3")
	_assert_true(level.finish_beacon != null, "Fase 3 Nivel 1: contiene 1 FinishBeacon")

	var hvac_count: int = 0
	var tank_count: int = 0
	for obs: VaultObstacle in level.vault_obstacles:
		if obs.visual_variant == "hvac":
			hvac_count += 1
		elif obs.visual_variant == "water_tank":
			tank_count += 1
	_assert_true(level.vault_obstacles.size() >= 7, "Fase 3 Nivel 1: contiene >= 7 VaultObstacle")
	_assert_true(hvac_count >= 3, "Fase 3 Nivel 1: incluye >= 3 obstáculos 'hvac'")
	_assert_true(tank_count >= 4, "Fase 3 Nivel 1: incluye 4 obstáculos 'water_tank' consecutivos")

	_assert_true(level.scaffolds.size() >= 3, "Fase 3 Nivel 1: contiene >= 3 CollapsibleScaffold")
	var all_scaffolds_080: bool = true
	for scaf: CollapsibleScaffold in level.scaffolds:
		if absf(scaf.collapse_delay_sec - 0.80) > 0.001:
			all_scaffolds_080 = false
	_assert_true(all_scaffolds_080, "Fase 3 Nivel 1: todos los andamios tienen collapse_delay_sec == 0.80")

	var total_length: float = level.level_finish_x - level.level_start_x
	_assert_true(total_length >= 30000.0 and total_length <= 38000.0, "Fase 3 Nivel 1: longitud calibrada entre 30 000 y 38 000 px")

	_assert_true(level.player != null and level.ghost_runner != null, "Fase 3 Nivel 1: instancia Player y GhostRunner")
	_assert_true(level.hud != null and level.pause_menu != null and level.results_screen != null, "Fase 3 Nivel 1: instancia HUD, PauseMenu y LevelResultsScreen")
	_assert_true(level.hud.is_in_group(UIKit.GRUPO_HUD), "Fase 3 UI: HUD registrado en ui_hud_speedrun")
	_assert_true(level.pause_menu.is_in_group(UIKit.GRUPO_PAUSA), "Fase 3 UI: PauseMenu registrado en ui_pause_menu")
	_assert_true(level.results_screen.is_in_group(UIKit.GRUPO_RESULTADOS), "Fase 3 UI: LevelResultsScreen registrado en ui_level_results")
	_assert_true(
		level.void_hazard_area != null and level.void_hazard_area.collision_layer == SignalBus.LAYER_PELIGROS and level.void_hazard_area.is_in_group(SignalBus.GRUPO_HAZARDS),
		"Fase 3 Nivel 1: VoidHazardArea en capa 8 y grupo hazards"
	)

	# 2. Checkpoint 1 -> muerte en vacío -> respawn 0.25 s sin detener cronómetro -> Quick Restart
	var cp1: CheckpointAntenna = level.checkpoints[0]
	_assert_true(cp1.activate_for_player(level.player), "Fase 3 Flujo: activa Checkpoint 1")
	_assert_eq(cp1.activate_for_player(level.player), false, "Fase 3 Flujo: Checkpoint 1 es de una sola activación por intento")
	_assert_true(level.player.active_checkpoint_position.is_equal_approx(cp1.get_spawn_world_position()), "Fase 3 Flujo: jugador actualiza active_checkpoint_position")

	var time_before_void: float = GameManager.elapsed_time_sec
	level._on_void_body_entered(level.player)
	_assert_true(level.player.is_respawning(), "Fase 3 Flujo: VoidHazardArea inicia respawn de 0.25 s")
	for _i: int in range(18):
		await get_tree().physics_frame
	_assert_eq(level.player.is_respawning(), false, "Fase 3 Flujo: respawn tras vacío completado en 0.25 s")
	_assert_true(level.player.global_position.is_equal_approx(cp1.get_spawn_world_position()), "Fase 3 Flujo: reaparece en Checkpoint 1")
	_assert_true(GameManager.elapsed_time_sec > time_before_void, "Fase 3 Flujo: muerte en vacío nunca detiene GameManager.elapsed_time_sec")

	# Colapsar un andamio y verificar Quick Restart sin reload_current_scene()
	var scaf0: CollapsibleScaffold = level.scaffolds[0]
	scaf0._collapse_now()
	_assert_true(scaf0.is_collapsed(), "Fase 3 Flujo: andamio colapsado antes de Quick Restart")
	GameManager.trigger_quick_restart()
	_assert_approx(GameManager.elapsed_time_sec, 0.0, 0.001, "Fase 3 Quick Restart: reinicia elapsed_time_sec a 0.0")
	_assert_eq(cp1.is_activated(), false, "Fase 3 Quick Restart: reinicia Checkpoint 1")
	_assert_eq(scaf0.is_collapsed(), false, "Fase 3 Quick Restart: restaura andamios colapsables")
	_assert_true(level.player.global_position.is_equal_approx(level.player_spawn_position), "Fase 3 Quick Restart: restaura jugador al inicio")

	# 3. Actualización de HUD y toggle de PauseMenu
	level.player.global_position.x = (level.level_start_x + level.level_finish_x) * 0.5
	SignalBus.momentum_changed.emit(90.0, 2)
	SignalBus.combo_changed.emit(4, "perfect_vault")
	await get_tree().physics_frame
	await get_tree().process_frame
	_assert_approx(level.hud.get_momentum_pct(), 90.0, 0.1, "Fase 3 HUD: refleja momentum 90 %")
	_assert_eq(level.hud.get_combo_text(), "x4", "Fase 3 HUD: refleja multiplicador de combo x4")
	_assert_eq(level.hud.get_trick_text(), "PERFECT VAULT", "Fase 3 HUD: muestra último truco")
	_assert_approx(level.hud.get_progress_ratio(), 0.50, 0.02, "Fase 3 HUD: refleja progreso 50 % desde LevelBase")
	_assert_eq(level.hud.get_timer_text().length(), 9, "Fase 3 HUD: cronómetro con formato MM:SS.mmm")

	level.pause_menu.toggle_pause()
	_assert_eq(level.pause_menu.is_pause_open(), true, "Fase 3 Pausa: toggle_pause() abre PauseMenu")
	_assert_eq(get_tree().paused, true, "Fase 3 Pausa: pausa SceneTree")
	level.pause_menu.toggle_pause()
	_assert_eq(level.pause_menu.is_pause_open(), false, "Fase 3 Pausa: segundo toggle cierra PauseMenu")
	_assert_eq(get_tree().paused, false, "Fase 3 Pausa: reanuda SceneTree")

	# 4. Calificación de estilo S/A/B/C y flujo de meta FinishBeacon -> LevelResultsScreen + SaveManager aislado
	_assert_eq(LevelBase.compute_style_grade(0, 4), "S", "Fase 3 Estilo: 0 muertes + combo 4 -> S")
	_assert_eq(LevelBase.compute_style_grade(1, 3), "A", "Fase 3 Estilo: 1 muerte + combo 3 -> A")
	_assert_eq(LevelBase.compute_style_grade(2, 2), "B", "Fase 3 Estilo: 2 muertes + combo 2 -> B")
	_assert_eq(LevelBase.compute_style_grade(4, 1), "C", "Fase 3 Estilo: resto -> C")

	_level_completed_signal_received = false
	_level_completed_payload = {}
	if not SignalBus.level_completed.is_connected(_on_test_level_completed):
		SignalBus.level_completed.connect(_on_test_level_completed)

	GameManager.elapsed_time_sec = 46.50
	GameManager.deaths_count = 0
	level.max_combo_reached = 4
	_assert_true(level.finish_beacon.trigger_finish(level.player), "Fase 3 Meta: FinishBeacon se dispara una vez")
	_assert_eq(level.finish_beacon.trigger_finish(level.player), false, "Fase 3 Meta: FinishBeacon evita doble disparo antes de reset")

	_assert_true(_level_completed_signal_received, "Fase 3 Meta: emite SignalBus.level_completed")
	var summary: Dictionary = level.get_last_completion_summary()
	_assert_eq(str(summary.get("medal", "")), "Platino Rush", "Fase 3 Meta: 46.50 s evalúa Platino Rush")
	_assert_eq(str(summary.get("style_grade", "")), "S", "Fase 3 Meta: 0 muertes y combo 4 evalúa estilo S")
	_assert_true(level.results_screen.is_results_visible(), "Fase 3 Meta: LevelResultsScreen se hace visible")
	_assert_eq(get_tree().paused, true, "Fase 3 Meta: pausa la simulación al mostrar resultados")

	var saved_best: Dictionary = SaveManager.get_best_record("level_01")
	_assert_approx(float(saved_best.get("best_time_sec", -1.0)), 46.50, 0.01, "Fase 3 Meta: persiste marca en SaveManager aislado")
	_assert_eq(str(saved_best.get("medal", "")), "Platino Rush", "Fase 3 Meta: persiste medalla en SaveManager aislado")

	if SignalBus.level_completed.is_connected(_on_test_level_completed):
		SignalBus.level_completed.disconnect(_on_test_level_completed)
	level.results_screen.hide_results()
	get_tree().paused = false
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	level.queue_free()
	await get_tree().process_frame


func _cleanup_isolated_test_environment() -> void:
	SaveManager.reset_controls_to_defaults()
	var abs_dir: String = ProjectSettings.globalize_path(ISOLATED_TEST_DIR)
	if DirAccess.dir_exists_absolute(abs_dir):
		var dir: DirAccess = DirAccess.open(ISOLATED_TEST_DIR)
		if dir != null:
			dir.list_dir_begin()
			var file_name: String = dir.get_next()
			while not file_name.is_empty():
				if not dir.current_is_dir():
					DirAccess.remove_absolute(abs_dir.path_join(file_name))
				file_name = dir.get_next()
			dir.list_dir_end()
		DirAccess.remove_absolute(abs_dir)
	SaveManager.set_custom_save_path_for_tests("")
	AudioManager.sync_volumes_from_save()
	AudioManager.reset_impact_muffle()
