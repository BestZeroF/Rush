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
var _glass_shattered_signal_received: bool = false
var _glass_shattered_pos: Vector2 = Vector2.ZERO
var _last_player_died_reason: String = ""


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
	print("=== RUSH · SUITE DE VERIFICACIÓN HEADLESS (FASE 1 + FASE 2 + FASE 3 + FASE 4 + FASE 5 + FASE 6 + FASE 7 + FASE 8 + FASE 9) ===")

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

	await _test_phase4_directional_tricks_and_combo()
	await _test_phase4_runner_visual_detail_and_afterimages()
	await _test_phase4_level2_obstacles()
	await _test_phase4_level02_neon_district()

	await _test_phase5_ledge_grab_and_mantle()
	await _test_phase5_slide_inertia_and_low_ceiling()
	await _test_phase5_vault_styles_and_visuals()
	await _test_phase5_controls_overlay()
	await _test_phase5_zipline_updraft_and_steam_vent()
	await _test_phase5_redesigned_levels_architecture()

	await _test_phase6_universal_wall_jump()
	await _test_phase6_collision_momentum_protection()
	await _test_phase6_accessible_tricks_and_controls_overlay()
	await _test_phase6_animations_and_4tier_vaults()
	await _test_phase6_wind_zone_and_crane_beam()
	await _test_phase6_level03_sky_spire()

	_test_phase7_audio_assets_exist_and_load()
	await _test_phase7_adaptive_music_sfx_pool_and_wind()
	_test_phase7_export_presets_and_build_scripts()

	await _test_phase8_controls_migration_and_overlay()
	await _test_phase8_contextual_air_trick()
	await _test_phase8_zipline_hanging_and_pose()
	await _test_phase8_downhill_slope_momentum()
	await _test_phase8_themed_vault_catalog_levels_and_menu()

	await _test_phase9_landing_momentum_roll_and_hud_alert()
	await _test_phase9_updraft_fan_power_and_level03_audit()
	await _test_phase9_six_aerial_tricks_no_d_shadowing()
	await _test_phase9_main_menu_idle_hero()
	await _test_phase9_controls_overlay_and_multi_route_finishes()

	_cleanup_isolated_test_environment()
	await get_tree().create_timer(0.25).timeout
	await get_tree().process_frame
	await get_tree().process_frame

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
		_has_key_binding(&"slide_roll", KEY_CTRL) and _has_key_binding(&"slide_roll", KEY_S) and _has_joy_binding(&"slide_roll", JOY_BUTTON_B) and not _has_key_binding(&"slide_roll", KEY_SHIFT),
		"slide_roll tiene KEY_CTRL, KEY_S y Joypad 1 (sin KEY_SHIFT)"
	)
	_assert_true(
		_has_key_binding(&"air_dash", KEY_SHIFT) and _has_key_binding(&"air_dash", KEY_K) and _has_mouse_binding(&"air_dash", MOUSE_BUTTON_RIGHT) and _has_joy_binding(&"air_dash", JOY_BUTTON_X),
		"air_dash tiene KEY_SHIFT, KEY_K, Mouse Right y Joypad 2"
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
			var launched: bool = bool(level_select.call("trigger_run_level", "level_nonexistent"))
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
	_assert_true(player.wall_check_left != null and player.wall_check_left.collision_mask == 3, "Fase 2/6: WallCheckLeft máscara 3 (wall-jump universal)")
	_assert_true(player.wall_check_right != null and player.wall_check_right.collision_mask == 3, "Fase 2/6: WallCheckRight máscara 3 (wall-jump universal)")
	_assert_true(player.visual != null and player.scarf != null and player.camera != null, "Fase 2: RunnerVisual2D, ScarfPhysics2D y RushCamera2D instanciados")

	var registered_states: Array[StringName] = player.state_machine.get_registered_state_names()
	_assert_eq(registered_states.size(), 12, "Fase 2/5: StateMachine registra exactamente 12 estados")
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


# --- SUITE DE FASE 4 (TRUCOS DIRECCIONALES, RIG BI-ARTICULADO, OBSTÁCULOS Y NIVEL 2) ---

func _on_test_glass_shattered(world_pos: Vector2) -> void:
	_glass_shattered_signal_received = true
	_glass_shattered_pos = world_pos


func _on_test_player_died_reason(reason: String) -> void:
	_last_player_died_reason = reason


func _test_phase4_directional_tricks_and_combo() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(2000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -500.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	player.enable_test_input(true)
	player.facing_dir = 1
	player.combo_multiplier = 1
	player.last_trick_name = ""

	# 1. Neutral/frontal -> front_flip
	player.global_position = Vector2(0.0, -500.0)
	player.velocity = Vector2(520.0, -140.0)
	player.air_dash_charges = 0
	player.set_momentum(10.0)
	player.set_test_move_axis(1.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"trick")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_TRICK, "Fase 4 Trucos: entra en TrickState (front_flip)")
	_assert_eq(player.get_active_trick_name(), "front_flip", "Fase 4 Trucos: frontal/neutral selecciona front_flip")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), false, "Fase 4 Trucos: AirDash bloqueado durante 0.35 s en front_flip")
	player.release_test_action(&"trick")
	for _i: int in range(21):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 4 Trucos: front_flip completa tras 0.35 s")
	_assert_eq(player.air_dash_charges, 1, "Fase 4 Trucos: front_flip recarga air_dash_charges = 1")
	_assert_eq(player.combo_multiplier, 2, "Fase 4 Trucos: front_flip sube combo a x2")
	_assert_eq(player.get_active_trick_name(), "", "Fase 4 Trucos: limpia active_trick_name al salir")

	# 2. Dirección opuesta a facing_dir -> back_flip
	player.global_position = Vector2(0.0, -500.0)
	player.facing_dir = 1
	player.velocity = Vector2(520.0, 20.0)
	player.air_dash_charges = 0
	player.set_test_move_axis(-1.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"trick")
	player._physics_process(DT)
	_assert_eq(player.get_active_trick_name(), "back_flip", "Fase 4 Trucos: dirección opuesta selecciona back_flip")
	_assert_true(player.velocity.y < 20.0, "Fase 4 Trucos: back_flip aplica sostén vertical inicial")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), false, "Fase 4 Trucos: AirDash bloqueado durante 0.35 s en back_flip")
	player.release_test_action(&"trick")
	for _i: int in range(21):
		player._physics_process(DT)
	_assert_eq(player.air_dash_charges, 1, "Fase 4 Trucos: back_flip recarga air_dash_charges = 1")
	_assert_eq(player.combo_multiplier, 3, "Fase 4 Trucos: back_flip tras front_flip sube combo a x3")

	# 3. trick + slide_roll -> cork_twist
	player.global_position = Vector2(0.0, -500.0)
	player.facing_dir = 1
	player.velocity = Vector2(600.0, -80.0)
	player.air_dash_charges = 0
	player.set_test_move_axis(0.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"slide_roll")
	player.press_test_action(&"trick")
	player._physics_process(DT)
	_assert_eq(player.get_active_trick_name(), "cork_twist", "Fase 4 Trucos: trick + slide_roll selecciona cork_twist")
	_assert_true(player.velocity.x > 600.0 and player.velocity.x <= player.params.speed_rush + 0.01, "Fase 4 Trucos: cork_twist aplica aceleración horizontal controlada hasta tope Rush")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_AIR_DASH), false, "Fase 4 Trucos: AirDash bloqueado durante 0.35 s en cork_twist")
	player.release_test_action(&"trick")
	player.release_test_action(&"slide_roll")
	for _i: int in range(21):
		player._physics_process(DT)
	_assert_eq(player.air_dash_charges, 1, "Fase 4 Trucos: cork_twist recarga air_dash_charges = 1")
	_assert_eq(player.combo_multiplier, 4, "Fase 4 Trucos: cork_twist sube combo a x4")

	# 4. Encadenamiento variado alcanza multiplicador máximo x5
	player.register_trick("bar_spin", player.params.bar_swing_boost)
	_assert_eq(player.combo_multiplier, 5, "Fase 4 Trucos: encadenar trucos distintos alcanza combo máximo x5")
	player.register_trick("perfect_vault", player.params.vault_perfect_boost)
	_assert_eq(player.combo_multiplier, 5, "Fase 4 Trucos: combo respeta tope max_combo_multiplier == 5")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase4_runner_visual_detail_and_afterimages() -> void:
	const DT: float = 1.0 / 60.0
	var visual: RunnerVisual2D = RunnerVisual2D.new()
	add_child(visual)
	await get_tree().process_frame

	# Verificar nodos base compatibles + sub-articulaciones de Fase 4
	_assert_true(visual.get_node_or_null("BodyRig") != null, "Fase 4 Visual: conserva nodo BodyRig")
	_assert_true(visual.get_node_or_null("BodyRig/Torso") != null, "Fase 4 Visual: conserva nodo Torso")
	_assert_true(visual.get_node_or_null("BodyRig/Torso/Head/Visor") != null, "Fase 4 Visual: conserva Head y Visor")
	_assert_true(visual.get_node_or_null("BodyRig/Torso/NeckAnchor") != null, "Fase 4 Visual: conserva NeckAnchor")
	_assert_true(visual.get_node_or_null("BodyRig/Torso/ArmFront/ForearmFront") != null, "Fase 4 Visual: incluye sub-articulación ForearmFront")
	_assert_true(visual.get_node_or_null("BodyRig/Torso/ArmBack/ForearmBack") != null, "Fase 4 Visual: incluye sub-articulación ForearmBack")
	_assert_true(visual.get_node_or_null("BodyRig/LegFront/ShinFront/ShoeFront") != null, "Fase 4 Visual: incluye ShinFront y ShoeFront")
	_assert_true(visual.get_node_or_null("BodyRig/LegBack/ShinBack/ShoeBack") != null, "Fase 4 Visual: incluye ShinBack y ShoeBack")
	_assert_true(visual.get_node_or_null("GroundDustParticles") != null, "Fase 4 Visual: incluye CPUParticles2D GroundDustParticles")
	_assert_eq(visual.get_afterimage_pool_size(), 6, "Fase 4 Visual: pool ligero de afterimages con capacidad exacta de 6")

	# Simulación interpolada por todos los estados + 3 trucos sin NaN
	var test_states: Array[StringName] = [
		StateMachine.STATE_RUN,
		StateMachine.STATE_JUMP,
		StateMachine.STATE_FALL,
		StateMachine.STATE_VAULT,
		StateMachine.STATE_SLIDE,
		StateMachine.STATE_ROLL,
		StateMachine.STATE_WALL_RUN,
		StateMachine.STATE_BAR_SWING,
		StateMachine.STATE_ZIPLINE,
		StateMachine.STATE_AIR_DASH,
	]
	for st: StringName in test_states:
		for step_i: int in range(8):
			visual.update_animation(st, Vector2(650.0, -80.0), 70.0, 1, 1, float(step_i) * DT, false, DT)
	for trick_id: String in ["front_flip", "back_flip", "cork_twist"]:
		for step_i: int in range(12):
			visual.update_animation(StateMachine.STATE_TRICK, Vector2(720.0, -40.0), 80.0, 1, 1, float(step_i) * DT, false, DT, trick_id)
	_assert_true(visual.has_valid_finite_transforms(), "Fase 4 Visual: sin NaN tras ciclos interpolados en todos los estados y 3 trucos")

	# Activación de afterimages en estado Rush (>= 85 %)
	visual.clear_afterimages()
	for step_i: int in range(10):
		visual.update_animation(StateMachine.STATE_RUN, Vector2(864.0, 0.0), 92.0, 2, 1, float(step_i) * DT, false, DT)
	_assert_true(visual.get_active_afterimage_count() > 0, "Fase 4 Visual: activa siluetas afterimage en estado Rush (>= 85 %)")

	# Estilo fantasma limpia partículas y afterimages sin fallos
	visual.apply_ghost_style()
	_assert_eq(visual.get_active_afterimage_count(), 0, "Fase 4 Visual: apply_ghost_style desactiva afterimages correctamente")
	visual.update_animation(StateMachine.STATE_RUN, Vector2(520.0, 0.0), 95.0, 2, 1, 0.2, false, DT)
	_assert_eq(visual.get_active_afterimage_count(), 0, "Fase 4 Visual: estilo fantasma no genera afterimages en Rush")
	_assert_true(visual.has_valid_finite_transforms(), "Fase 4 Visual: estilo fantasma mantiene transformaciones finitas")

	visual.queue_free()
	await get_tree().process_frame


func _test_phase4_level2_obstacles() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(3000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)

	# 1. BreakableGlass (sin Rush -> rebote + momentum 0; con Rush -> fractura + slow-mo 50 ms + señal + restauración)
	var glass_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/BreakableGlass.tscn") as PackedScene
	_assert_true(glass_packed != null, "Fase 4 Cristal: BreakableGlass.tscn se carga sin errores")
	var glass: BreakableGlass = glass_packed.instantiate() as BreakableGlass
	glass.position = Vector2(200.0, 0.0)
	arena.add_child(glass)
	await get_tree().physics_frame

	_assert_true(glass.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 4 Cristal: pertenece a resettable_objects")
	_assert_true(glass.get_glass_body().is_in_group(SignalBus.GRUPO_BREAKABLE_GLASS), "Fase 4 Cristal: GlassBody en grupo breakable_glass")
	_assert_eq(glass.get_glass_body().collision_layer, SignalBus.LAYER_TERRENO, "Fase 4 Cristal: GlassBody en capa 1 (terreno_solido)")
	_assert_eq(glass.get_rush_detector().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 4 Cristal: RushBreakDetector en capa 16")
	_assert_eq(glass.get_rush_detector().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 4 Cristal: RushBreakDetector máscara 32")
	_assert_true(glass.get_effective_size().x >= 24.0, "Fase 4 Cristal: grosor anti-tunneling >= 24 px")

	# Sin Rush (< 85 %): rebote limpio y momentum drenado a 0.0
	player.facing_dir = 1
	player.velocity = Vector2(560.0, 0.0)
	player.set_momentum(60.0)
	var broke_no_rush: bool = glass.handle_player_contact(player, false)
	_assert_eq(broke_no_rush, false, "Fase 4 Cristal: no fractura sin estado Rush (< 85 %)")
	_assert_eq(glass.is_shattered(), false, "Fase 4 Cristal: permanece intacto sin Rush")
	_assert_eq(glass.is_collider_disabled(), false, "Fase 4 Cristal: GlassBody permanece sólido sin Rush")
	_assert_approx(player.velocity.x, -260.0, 0.5, "Fase 4 Cristal: sin Rush aplica rebote horizontal (-facing_dir * 260)")
	_assert_approx(player.momentum, 0.0, 0.001, "Fase 4 Cristal: sin Rush drena momentum a 0.0")

	# Con Rush (>= 85 %): fractura sin frenar, señal glass_shattered, slow-mo 50 ms y restauración Engine.time_scale == 1.0
	_glass_shattered_signal_received = false
	if not SignalBus.glass_shattered.is_connected(_on_test_glass_shattered):
		SignalBus.glass_shattered.connect(_on_test_glass_shattered)

	GameManager.start_level("level_02")
	player.facing_dir = 1
	player.velocity = Vector2(864.0, 0.0)
	player.set_momentum(92.0)
	var broke_rush: bool = glass.handle_player_contact(player, false)
	_assert_eq(broke_rush, true, "Fase 4 Cristal: fractura inmediatamente en estado Rush (>= 85 %)")
	_assert_eq(glass.is_shattered(), true, "Fase 4 Cristal: estado interno fracturado")
	_assert_eq(glass.is_collider_disabled(), true, "Fase 4 Cristal: desactiva GlassBody en el instante del impacto")
	_assert_approx(player.velocity.x, 864.0, 0.5, "Fase 4 Cristal: no frena al corredor en Rush")
	_assert_true(_glass_shattered_signal_received, "Fase 4 Cristal: emite SignalBus.glass_shattered")
	_assert_true(Engine.time_scale < 0.99 and GameManager.is_slowmo_active(), "Fase 4 Cristal: activa slow-mo de 50 ms reales")

	# Esperar > 60 ms reales para verificar restauración automática de Engine.time_scale == 1.0
	var wait_start_usec: int = Time.get_ticks_usec()
	while Time.get_ticks_usec() - wait_start_usec < 75000:
		await get_tree().process_frame
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 4 Cristal: restaura automáticamente Engine.time_scale == 1.0 tras 50 ms")
	_assert_eq(GameManager.is_slowmo_active(), false, "Fase 4 Cristal: marca slow-mo inactivo tras expirar")

	# Verificar restauración inmediata en quick_restart y en pausa
	GameManager.trigger_glass_slowmo(0.05, 0.35)
	_assert_true(Engine.time_scale < 0.99, "Fase 4 SlowMo: activo antes de quick_restart")
	GameManager.trigger_quick_restart()
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 4 SlowMo: quick_restart restaura Engine.time_scale == 1.0")
	_assert_eq(glass.is_shattered(), false, "Fase 4 Cristal: reset() restaura panel intacto")
	_assert_eq(glass.is_collider_disabled(), false, "Fase 4 Cristal: reset() reactiva colisionador sólido")

	GameManager.trigger_glass_slowmo(0.05, 0.35)
	get_tree().paused = true
	await get_tree().process_frame
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 4 SlowMo: pausar restaura Engine.time_scale == 1.0")
	get_tree().paused = false
	GameManager.stop_run()

	if SignalBus.glass_shattered.is_connected(_on_test_glass_shattered):
		SignalBus.glass_shattered.disconnect(_on_test_glass_shattered)

	# 2. SwingBar (activa BarSwing, +18 % en cuadrante óptimo, respeta cooldown 0.25 s)
	var bar_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/SwingBar.tscn") as PackedScene
	_assert_true(bar_packed != null, "Fase 4 Barra: SwingBar.tscn se carga sin errores")
	var swing_bar: SwingBar = bar_packed.instantiate() as SwingBar
	swing_bar.position = Vector2(500.0, -240.0)
	swing_bar.rope_length = 112.0
	arena.add_child(swing_bar)
	await get_tree().physics_frame

	_assert_true(swing_bar.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 4 Barra: pertenece a resettable_objects")
	_assert_eq(swing_bar.get_grab_area().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 4 Barra: GrabArea en capa 16")
	_assert_eq(swing_bar.get_grab_area().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 4 Barra: GrabArea máscara 32")

	player.enable_test_input(true)
	player.global_position = Vector2(500.0, -140.0)
	player.facing_dir = 1
	player.velocity = Vector2(540.0, 0.0)
	player.set_momentum(40.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(swing_bar.try_grab_player(player), "Fase 4 Barra: try_grab_player entra en BarSwing")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_BAR_SWING, "Fase 4 Barra: FSM activa en BarSwing")

	var bar_state: BarSwingState = player.state_machine.current_state as BarSwingState
	bar_state.swing_angle = 0.55
	bar_state.angular_velocity = 4.5
	player.press_test_action(&"jump")
	player._physics_process(DT)
	player.release_test_action(&"jump")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_JUMP, "Fase 4 Barra: suelta óptima transiciona a Jump")
	_assert_approx(player.momentum, 58.0, 0.5, "Fase 4 Barra: liberación óptima otorga +18 % momentum (bar_spin)")
	_assert_eq(swing_bar.try_grab_player(player), false, "Fase 4 Barra: respeta cooldown 0.25 s por instancia")
	for _i: int in range(16):
		player._physics_process(DT)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(swing_bar.try_grab_player(player), "Fase 4 Barra: permite re-agarre tras 0.25 s")

	# 3. ElectrifiedNeon (ciclo 0..1.6 seguro, 1.6..2.0 aviso, 2.0..3.5 letal, muerte y reset determinista)
	var neon_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/ElectrifiedNeon.tscn") as PackedScene
	_assert_true(neon_packed != null, "Fase 4 Neón: ElectrifiedNeon.tscn se carga sin errores")
	var neon: ElectrifiedNeon = neon_packed.instantiate() as ElectrifiedNeon
	neon.position = Vector2(820.0, -120.0)
	neon.safe_duration_sec = 2.0
	neon.warning_lead_sec = 0.4
	neon.lethal_duration_sec = 1.5
	neon.phase_offset_sec = 0.0
	neon.set_physics_process(false)
	arena.add_child(neon)
	await get_tree().process_frame

	_assert_true(neon.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 4 Neón: pertenece a resettable_objects")
	_assert_true(neon.get_hazard_area().is_in_group(SignalBus.GRUPO_HAZARDS), "Fase 4 Neón: HazardArea en grupo hazards")
	_assert_eq(neon.get_hazard_area().collision_layer, SignalBus.LAYER_PELIGROS, "Fase 4 Neón: HazardArea en capa 8")
	_assert_eq(neon.get_hazard_area().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 4 Neón: HazardArea máscara 32")

	_assert_true(neon.is_safe() and neon.is_hazard_collider_disabled(), "Fase 4 Neón: inicia en fase segura (t=0.0 s) con colisionador deshabilitado")
	for _i: int in range(90):
		neon._physics_process(DT)
	_assert_true(neon.is_safe() and neon.is_hazard_collider_disabled(), "Fase 4 Neón: t=1.50 s sigue seguro")
	for _i: int in range(9):
		neon._physics_process(DT)
	_assert_true(neon.is_warning() and neon.is_hazard_collider_disabled(), "Fase 4 Neón: t=1.65 s en aviso parpadeante (aún seguro)")
	_assert_eq(neon.check_player_contact(player), false, "Fase 4 Neón: contacto en fase aviso NO mata al jugador")
	for _i: int in range(24):
		neon._physics_process(DT)
	_assert_true(neon.is_lethal() and not neon.is_hazard_collider_disabled(), "Fase 4 Neón: t=2.05 s energizado letal con HazardArea activa")

	_last_player_died_reason = ""
	if not SignalBus.player_died.is_connected(_on_test_player_died_reason):
		SignalBus.player_died.connect(_on_test_player_died_reason)
	player.reset()
	_assert_true(neon.check_player_contact(player), "Fase 4 Neón: contacto en fase letal mata al corredor")
	_assert_true(player.is_respawning(), "Fase 4 Neón: activa estado de respawn al morir")
	_assert_eq(_last_player_died_reason, "electrified_neon", "Fase 4 Neón: emite razón 'electrified_neon'")
	if SignalBus.player_died.is_connected(_on_test_player_died_reason):
		SignalBus.player_died.disconnect(_on_test_player_died_reason)

	for _i: int in range(90):
		neon._physics_process(DT)
	_assert_true(neon.is_safe() and neon.is_hazard_collider_disabled(), "Fase 4 Neón: t=3.55 s reinicia ciclo a fase segura")

	neon.phase_offset_sec = 2.25
	neon.reset()
	_assert_approx(neon.get_cycle_time(), 2.25, 0.001, "Fase 4 Neón: reset() restaura exactamente phase_offset_sec")
	_assert_true(neon.is_lethal(), "Fase 4 Neón: phase_offset_sec=2.25 posiciona deterministamente en fase letal")

	# 4. BouncyAwning (aplica bounce_velocity, reflejo de dirección, momentum_boost y cooldown 0.12 s)
	var awning_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/BouncyAwning.tscn") as PackedScene
	_assert_true(awning_packed != null, "Fase 4 Toldo: BouncyAwning.tscn se carga sin errores")
	var awning: BouncyAwning = awning_packed.instantiate() as BouncyAwning
	awning.position = Vector2(1100.0, -40.0)
	awning.bounce_velocity = Vector2(220.0, -920.0)
	awning.momentum_boost = 18.0
	awning.set_physics_process(false)
	arena.add_child(awning)
	await get_tree().process_frame

	_assert_true(awning.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 4 Toldo: pertenece a resettable_objects")
	_assert_eq(awning.get_bounce_area().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 4 Toldo: BounceArea en capa 16")
	_assert_eq(awning.get_bounce_area().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 4 Toldo: BounceArea máscara 32")

	player.reset()
	player.facing_dir = 1
	player.velocity = Vector2(0.0, 120.0)
	player.set_momentum(30.0)
	_assert_true(awning.trigger_bounce_for_player(player), "Fase 4 Toldo: impulsa al jugador al entrar")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_JUMP, "Fase 4 Toldo: transiciona a Jump")
	_assert_approx(player.velocity.y, -920.0, 0.5, "Fase 4 Toldo: aplica velocidad vertical -920 px/s")
	_assert_approx(player.velocity.x, 220.0, 0.5, "Fase 4 Toldo: aplica velocidad horizontal +220 px/s")
	_assert_approx(player.momentum, 48.0, 0.5, "Fase 4 Toldo: suma +18 % momentum")
	_assert_eq(awning.trigger_bounce_for_player(player), false, "Fase 4 Toldo: respeta cooldown anti-doble-disparo (0.12 s)")

	awning.reset()
	player.facing_dir = -1
	player.velocity = Vector2(0.0, 80.0)
	_assert_true(awning.trigger_bounce_for_player(player), "Fase 4 Toldo: reset() limpia cooldown y permite rebote inmediato")
	_assert_approx(player.velocity.x, -220.0, 0.5, "Fase 4 Toldo: refleja bounce_velocity.x cuando facing_dir == -1")

	AudioManager.reset_impact_muffle()
	arena.queue_free()
	await get_tree().process_frame


func _test_phase4_level02_neon_district() -> void:
	var level_path: String = "res://scenes/levels/Level02NeonDistrict.tscn"
	_assert_true(ResourceLoader.exists(level_path), "Fase 4 Nivel 2: ResourceLoader.exists(Level02NeonDistrict.tscn) == true")

	var phase4_save_path: String = ISOLATED_TEST_DIR.path_join("rush_phase4_data.json")
	SaveManager.set_custom_save_path_for_tests(phase4_save_path)

	var level_packed: PackedScene = ResourceLoader.load(level_path) as PackedScene
	_assert_true(level_packed != null, "Fase 4 Nivel 2: Level02NeonDistrict.tscn se carga sin errores")
	if level_packed == null:
		return

	var level: Level02NeonDistrict = level_packed.instantiate() as Level02NeonDistrict
	_assert_true(level != null, "Fase 4 Nivel 2: instancia como Level02NeonDistrict")
	if level == null:
		return

	add_child(level)
	await get_tree().physics_frame
	await get_tree().physics_frame

	_assert_eq(level.level_id, "level_02", "Fase 4 Nivel 2: level_id == 'level_02'")
	_assert_eq(level.parallax_layers.size(), 4, "Fase 4 Nivel 2: contiene exactamente 4 capas Parallax2D")
	_assert_eq(level.checkpoints.size(), 3, "Fase 4 Nivel 2: contiene 3 CheckpointAntenna")
	var cp_indices: Array[int] = []
	for cp: CheckpointAntenna in level.checkpoints:
		cp_indices.append(cp.checkpoint_index)
	_assert_eq(cp_indices, [1, 2, 3], "Fase 4 Nivel 2: checkpoints indexados 1, 2 y 3")
	_assert_true(level.finish_beacon != null, "Fase 4 Nivel 2: contiene 1 FinishBeacon")

	_assert_true(level.breakable_glasses.size() >= 4, "Fase 4 Nivel 2: contiene >= 4 BreakableGlass")
	_assert_true(level.swing_bars.size() >= 4, "Fase 4 Nivel 2: contiene >= 4 SwingBar")
	_assert_true(level.electrified_neons.size() >= 4, "Fase 4 Nivel 2: contiene >= 4 ElectrifiedNeon")
	_assert_true(level.bouncy_awnings.size() >= 2, "Fase 4 Nivel 2: contiene >= 2 BouncyAwning")

	var total_length: float = level.level_finish_x - level.level_start_x
	_assert_true(total_length >= 42500.0 and total_length <= 45500.0, "Fase 4 Nivel 2: longitud calibrada entre 42 500 y 45 500 px")

	# Verificar paredes acristaladas húmedas (capa 2 + meta is_wet_wall == true -> 0.75 s en WallRunState)
	_assert_true(level.wet_walls.size() >= 2, "Fase 4 Nivel 2: contiene paredes acristaladas húmedas escalables")
	var all_wet_valid: bool = true
	for wall: StaticBody2D in level.wet_walls:
		if wall.collision_layer != SignalBus.LAYER_PAREDES or not bool(wall.get_meta("is_wet_wall", false)):
			all_wet_valid = false
	_assert_true(all_wet_valid, "Fase 4 Nivel 2: todas las paredes escalables están en capa 2 con is_wet_wall == true")

	if not level.wet_walls.is_empty():
		var sample_wall: StaticBody2D = level.wet_walls[0]
		var is_wet_detected: bool = bool(level.player.call("_is_collider_wet_wall", sample_wall))
		_assert_true(is_wet_detected, "Fase 4 Nivel 2: PlayerController detecta pared húmeda por meta is_wet_wall")
		level.player.state_machine.force_transition_to(
			StateMachine.STATE_WALL_RUN,
			{"wall_side": 1, "is_wet": is_wet_detected, "require_wall_contact": false}
		)
		var wr_state: WallRunState = level.player.state_machine.current_state as WallRunState
		_assert_approx(wr_state.max_duration, 0.75, 0.001, "Fase 4 Nivel 2: WallRunState aplica límite estricto de 0.75 s en pared húmeda")

	# Romper un cristal (disparando slow-mo) y verificar Quick Restart limpiando resettable_objects y Engine.time_scale == 1.0
	var glass0: BreakableGlass = level.breakable_glasses[0]
	var cp1: CheckpointAntenna = level.checkpoints[0]
	cp1.activate_for_player(level.player)
	level.player.set_momentum(95.0)
	glass0.handle_player_contact(level.player, false)
	_assert_true(glass0.is_shattered(), "Fase 4 Nivel 2: cristal fracturado antes de Quick Restart")
	_assert_true(Engine.time_scale < 0.99, "Fase 4 Nivel 2: slow-mo activo tras fracturar cristal")

	GameManager.trigger_quick_restart()
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 4 Nivel 2: Quick Restart restaura Engine.time_scale == 1.0")
	_assert_eq(glass0.is_shattered(), false, "Fase 4 Nivel 2: Quick Restart restaura BreakableGlass intacto")
	_assert_eq(cp1.is_activated(), false, "Fase 4 Nivel 2: Quick Restart reinicia Checkpoint 1")
	_assert_true(level.player.global_position.is_equal_approx(level.player_spawn_position), "Fase 4 Nivel 2: Quick Restart restaura jugador al spawn")

	# Verificar medalla Platino Rush <= 59.0 s para level_02
	var cfg2: LevelConfig = LevelDatabase.get_level("level_02")
	_assert_true(cfg2 != null and cfg2.bpm == 158, "Fase 4 Nivel 2: LevelDatabase configura 158 BPM")
	if cfg2 != null and cfg2.medals != null:
		_assert_eq(cfg2.medals.evaluate_medal(58.5), "Platino Rush", "Fase 4 Nivel 2: 58.5 s evalúa Platino Rush (<= 59 s)")
		_assert_eq(cfg2.medals.evaluate_medal(70.0), "Oro", "Fase 4 Nivel 2: 70.0 s evalúa Oro (<= 72 s)")

	get_tree().paused = false
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	level.queue_free()
	await get_tree().process_frame


# --- SUITE DE FASE 5 (LEDGE GRAB, SLIDE INERCIA, 4 ESTILOS VAULT, CONTROLES, OBSTÁCULOS Y NIVELES) ---

func _test_phase5_ledge_grab_and_mantle() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	# Bloque de cornisa: cara izquierda en x = 100.0, superficie superior en y = -100.0
	_create_static_box(arena, Vector2(200.0, -50.0), Vector2(200.0, 100.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(84.0, -54.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	_assert_true(player.ledge_wall_ray != null and player.ledge_wall_ray.collision_mask == 3, "Fase 5 LedgeGrab: LedgeWallRay en máscara 3")
	_assert_true(player.ledge_clearance_ray != null and player.ledge_clearance_ray.collision_mask == 3, "Fase 5 LedgeGrab: LedgeClearanceRay en máscara 3")
	_assert_true(player.ledge_surface_ray != null and player.ledge_surface_ray.collision_mask == 3, "Fase 5 LedgeGrab: LedgeSurfaceRay en máscara 3")

	player.enable_test_input(true)
	player.facing_dir = 1
	player.velocity = Vector2(80.0, 120.0)
	player.set_momentum(60.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)

	# 1. Bloqueado si el jugador mantiene pulsado slide_roll (abajo)
	player.press_test_action(&"slide_roll")
	var blocked_ledge: Dictionary = player.detect_grabbable_ledge()
	_assert_eq(bool(blocked_ledge.get("valid", false)), false, "Fase 5 LedgeGrab: no detecta ni agarra si se mantiene slide_roll")
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_LEDGE_GRAB), false, "Fase 5 LedgeGrab: transición bloqueada con slide_roll pulsado")
	player.release_test_action(&"slide_roll")

	# 2. En Jump ascendente (vy < 0) está prohibido; en Jump descendente (vy >= 0) permitido
	player.state_machine.force_transition_to(StateMachine.STATE_JUMP)
	player.velocity.y = -250.0
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_LEDGE_GRAB), false, "Fase 5 LedgeGrab: Jump -> LedgeGrab bloqueado mientras asciende")
	player.velocity.y = 40.0
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_LEDGE_GRAB), true, "Fase 5 LedgeGrab: Jump -> LedgeGrab permitido al descender")

	# 3. Transición Fall -> LedgeGrab al caer junto al borde
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.global_position = Vector2(84.0, -54.0)
	player.velocity = Vector2(80.0, 120.0)
	var detected: Dictionary = player.detect_grabbable_ledge()
	_assert_true(bool(detected.get("valid", false)), "Fase 5 LedgeGrab: detect_grabbable_ledge() identifica borde superior alcanzable")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_LEDGE_GRAB, "Fase 5 LedgeGrab: Fall transiciona limpiamente a LedgeGrab")
	_assert_eq(player.air_dash_charges, 1, "Fase 5 LedgeGrab: recarga air_dash_charges = 1 al enganchar")
	_assert_true(player.momentum >= 25.0, "Fase 5 LedgeGrab: conserva fracción razonable del momentum (>= 25 %)")

	# 4. Fast-mantle al pulsar jump coloca los pies sobre mantle_pos y transiciona a Run con impulso fluido
	var lg_state: LedgeGrabState = player.state_machine.current_state as LedgeGrabState
	var expected_mantle: Vector2 = lg_state.mantle_position
	player.set_test_move_axis(0.0)
	player.press_test_action(&"jump")
	player._physics_process(DT)
	player.release_test_action(&"jump")
	_assert_true(lg_state.is_mantling and player.is_mantling_ledge, "Fase 5 LedgeGrab: pulsar jump inicia fast-mantle")
	for _i: int in range(11):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_RUN, "Fase 5 LedgeGrab: fast-mantle aterriza en Run tras 0.16 s")
	_assert_approx(player.global_position.y, expected_mantle.y, 6.0, "Fase 5 LedgeGrab: pies colocados sobre la superficie superior mantle_pos")
	_assert_true(absf(player.velocity.x) >= player.params.speed_base * 1.0, "Fase 5 LedgeGrab: conserva impulso horizontal fluido al coronar")
	_assert_true(player.ledge_grab_cooldown > 0.15, "Fase 5 LedgeGrab: activa cooldown anti-reagarre de 0.25 s al salir")

	# 5. Cooldown de 0.25 s impide re-agarre inmediato
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.global_position = Vector2(84.0, -54.0)
	_assert_eq(player.state_machine.can_transition_to(StateMachine.STATE_LEDGE_GRAB), false, "Fase 5 LedgeGrab: cooldown de 0.25 s bloquea re-agarre inmediato")

	# 6. Tiempo máximo colgado (0.90 s) suelta automáticamente a Fall
	player.ledge_grab_cooldown = 0.0
	player.set_test_move_axis(0.0)
	player.state_machine.force_transition_to(
		StateMachine.STATE_LEDGE_GRAB,
		{"wall_dir": 1, "hang_pos": Vector2(84.0, -54.0), "mantle_pos": Vector2(118.0, -101.0)}
	)
	for _i: int in range(50):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_LEDGE_GRAB, "Fase 5 LedgeGrab: permanece colgado antes de 0.90 s")
	for _i: int in range(6):
		player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_FALL, "Fase 5 LedgeGrab: suelta automáticamente a Fall al superar 0.90 s")
	_assert_true(player.ledge_grab_cooldown > 0.0, "Fase 5 LedgeGrab: activa cooldown de 0.25 s tras soltar por tiempo")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase5_slide_inertia_and_low_ceiling() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(1200.0, 20.0), Vector2(3600.0, 40.0), SignalBus.LAYER_TERRENO)
	_create_static_box(arena, Vector2(1200.0, -48.0), Vector2(3600.0, 20.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(100.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_momentum(65.0)
	player.velocity = Vector2(560.0, 0.0)
	player.state_machine.force_transition_to(StateMachine.STATE_SLIDE)
	_assert_true(absf(player.velocity.x) > 560.0, "Fase 5 Slide: aplica burst inicial (+8 %) al entrar con velocidad >= 85 % speed_base")

	var min_vx_under_ceiling: float = INF
	var momentum_before: float = player.momentum
	for _i: int in range(48):
		player._physics_process(DT)
		min_vx_under_ceiling = minf(min_vx_under_ceiling, absf(player.velocity.x))

	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_SLIDE, "Fase 5 Slide: permanece en Slide bajo techo durante 0.80 s")
	_assert_true(min_vx_under_ceiling >= player.params.speed_base - 0.1, "Fase 5 Slide: velocidad bajo techo plano nunca cae por debajo de speed_base (480 px/s)")
	_assert_approx(player.momentum, momentum_before, 0.01, "Fase 5 Slide: suspende drenaje punitivo de momentum bajo techo")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase5_vault_styles_and_visuals() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(2000.0, 40.0), SignalBus.LAYER_TERRENO)

	var vault_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/VaultObstacle.tscn") as PackedScene
	var small_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	small_obs.obstacle_size = Vector2(44.0, 32.0)
	small_obs.visual_variant = "crate"
	arena.add_child(small_obs)

	var med_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	med_obs.obstacle_size = Vector2(56.0, 44.0)
	med_obs.visual_variant = "hvac"
	arena.add_child(med_obs)

	var large_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	large_obs.obstacle_size = Vector2(84.0, 58.0)
	large_obs.visual_variant = "industrial_chiller"
	arena.add_child(large_obs)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	_assert_eq(small_obs.get_size_tier(), "small", "Fase 5 Vault: crate 44x32 clasificado como 'small'")
	_assert_eq(med_obs.get_size_tier(), "medium", "Fase 5 Vault: hvac 56x44 clasificado como 'medium'")
	_assert_eq(large_obs.get_size_tier(), "large", "Fase 5 Vault: industrial_chiller 84x58 clasificado como 'large'")

	_assert_eq(small_obs.get_vault_style(false, 20.0), "speed_vault", "Fase 5 Vault: small -> speed_vault")
	_assert_eq(med_obs.get_vault_style(false, 30.0), "lazy_vault", "Fase 5 Vault: medium base -> lazy_vault")
	_assert_eq(med_obs.get_vault_style(true, 90.0), "kong_vault", "Fase 5 Vault: medium flujo/Rush -> kong_vault")
	_assert_eq(large_obs.get_vault_style(false, 20.0), "dash_vault", "Fase 5 Vault: large -> dash_vault")

	# Verificar activación en VaultState y duraciones diferenciadas
	player.set_momentum(20.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false, "collider": small_obs.get_physics_body()})
	_assert_eq(player.get_active_vault_style(), "speed_vault", "Fase 5 Vault: VaultState activa speed_vault en obstáculo small")
	_assert_approx((player.state_machine.current_state as VaultState).duration, 0.20, 0.001, "Fase 5 Vault: duración small == 0.20 s")

	player.set_momentum(20.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false, "collider": med_obs.get_physics_body()})
	_assert_eq(player.get_active_vault_style(), "lazy_vault", "Fase 5 Vault: VaultState activa lazy_vault en obstáculo medium base")

	player.set_momentum(88.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false, "collider": med_obs.get_physics_body()})
	_assert_eq(player.get_active_vault_style(), "kong_vault", "Fase 5 Vault: VaultState activa kong_vault en obstáculo medium Rush")

	player.set_momentum(40.0)
	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false, "collider": large_obs.get_physics_body()})
	_assert_eq(player.get_active_vault_style(), "dash_vault", "Fase 5 Vault: VaultState activa dash_vault en obstáculo large")
	_assert_approx((player.state_machine.current_state as VaultState).duration, 0.28, 0.001, "Fase 5 Vault: duración large == 0.28 s")

	# Verificar animaciones diferenciadas en RunnerVisual2D sin NaN
	for style_id: String in ["speed_vault", "kong_vault", "lazy_vault", "dash_vault"]:
		for step_i: int in range(8):
			player.visual.update_animation(StateMachine.STATE_VAULT, Vector2(680.0, -140.0), 75.0, 1, 1, float(step_i) * DT, false, DT, "", style_id)
	for step_i: int in range(6):
		player.visual.update_animation(StateMachine.STATE_LEDGE_GRAB, Vector2.ZERO, 40.0, 0, 1, float(step_i) * DT, false, DT, "", "", false, 0.0)
	for step_i: int in range(6):
		player.visual.update_animation(StateMachine.STATE_LEDGE_GRAB, Vector2.ZERO, 40.0, 0, 1, float(step_i) * DT, false, DT, "", "", true, float(step_i) / 5.0)
	_assert_true(player.visual.has_valid_finite_transforms(), "Fase 5 Visual: 4 estilos de Vault y LedgeGrab + mantle sin NaN")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase5_controls_overlay() -> void:
	SaveManager.set_custom_save_path_for_tests(ISOLATED_TEST_DIR.path_join("rush_phase5_controls.json"))
	SaveManager.reset_controls_to_defaults()

	# 1. MainMenu integra ControlsOverlay
	var mm_packed: PackedScene = ResourceLoader.load("res://scenes/main/MainMenu.tscn") as PackedScene
	var mm: Control = mm_packed.instantiate() as Control
	add_child(mm)
	await get_tree().process_frame
	var mm_overlay: ControlsOverlay = mm.call("get_controls_overlay") as ControlsOverlay
	_assert_true(mm_overlay != null and mm_overlay.is_in_group(UIKit.GRUPO_CONTROLES), "Fase 5 Controles: MainMenu instancia ControlsOverlay en ui_controls_overlay")
	mm.call("open_controls_overlay")
	_assert_eq(mm_overlay.is_open(), true, "Fase 5 Controles: MainMenu abre ControlsOverlay")
	_assert_eq(get_tree().paused, false, "Fase 5 Controles: abrir desde MainMenu no pausa SceneTree")

	# Refresco en vivo al cambiar un binding en SaveManager
	var custom_trick_key: InputEventKey = InputEventKey.new()
	custom_trick_key.keycode = KEY_U
	_assert_true(SaveManager.rebind_action(&"trick", custom_trick_key, 0), "Fase 5 Controles: rebind de trick a KEY_U exitoso")
	mm_overlay.refresh_bindings()
	_assert_true(mm_overlay.get_binding_text_for_action(&"trick").contains("U"), "Fase 5 Controles: refresh_bindings() refleja en vivo la nueva tecla U")
	SaveManager.reset_controls_to_defaults()
	mm_overlay.refresh_bindings()
	_assert_true(mm_overlay.get_binding_text_for_action(&"trick").contains("J"), "Fase 5 Controles: restablecer controles vuelve a mostrar J")
	mm_overlay.close_overlay()
	_assert_eq(mm_overlay.is_open(), false, "Fase 5 Controles: close_overlay() cierra ventana en MainMenu")
	mm.queue_free()
	await get_tree().process_frame

	# 2. PauseMenu integra ControlsOverlay sin corromper pausa
	var pm_packed: PackedScene = ResourceLoader.load("res://scenes/main/PauseMenu.tscn") as PackedScene
	var pm: PauseMenu = pm_packed.instantiate() as PauseMenu
	add_child(pm)
	await get_tree().process_frame
	var pm_overlay: ControlsOverlay = pm.get_controls_overlay()
	_assert_true(pm_overlay != null and pm_overlay.is_in_group(UIKit.GRUPO_CONTROLES), "Fase 5 Controles: PauseMenu instancia ControlsOverlay en ui_controls_overlay")
	pm.open_pause()
	pm.open_controls_overlay()
	_assert_eq(pm_overlay.is_open(), true, "Fase 5 Controles: PauseMenu abre ControlsOverlay encima de pausa")
	pm_overlay.close_overlay()
	_assert_eq(get_tree().paused, true, "Fase 5 Controles: cerrar desde PauseMenu mantiene SceneTree pausado")
	pm.close_pause()
	_assert_eq(get_tree().paused, false, "Fase 5 Controles: cerrar PauseMenu reanuda SceneTree")
	pm.queue_free()
	await get_tree().process_frame


func _test_phase5_zipline_updraft_and_steam_vent() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(3000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)

	# 1. Zipline
	var zip_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/Zipline.tscn") as PackedScene
	_assert_true(zip_packed != null, "Fase 5 Zipline: Zipline.tscn se carga sin errores")
	var zip: Zipline = zip_packed.instantiate() as Zipline
	zip.position = Vector2(100.0, -200.0)
	zip.end_offset = Vector2(560.0, 140.0)
	arena.add_child(zip)
	await get_tree().physics_frame

	_assert_true(zip.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 5 Zipline: pertenece a resettable_objects")
	_assert_eq(zip.get_grab_area().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 5 Zipline: GrabArea en capa 16")
	_assert_eq(zip.get_grab_area().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 5 Zipline: GrabArea máscara 32")

	player.global_position = Vector2(120.0, -195.0)
	player.set_momentum(20.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(zip.try_grab_player(player), "Fase 5 Zipline: engancha corredor en ZiplineState")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_ZIPLINE, "Fase 5 Zipline: FSM activa en Zipline")
	_assert_true(player.is_rush and player.momentum >= 85.0, "Fase 5 Zipline: induce estado Rush (>= 85 %)")
	player.state_machine.transition_to(StateMachine.STATE_JUMP)
	_assert_eq(zip.try_grab_player(player), false, "Fase 5 Zipline: respeta cooldown 0.25 s por instancia")
	zip.reset()

	# 2. UpdraftFan
	var fan_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/UpdraftFan.tscn") as PackedScene
	_assert_true(fan_packed != null, "Fase 5 UpdraftFan: UpdraftFan.tscn se carga sin errores")
	var fan: UpdraftFan = fan_packed.instantiate() as UpdraftFan
	fan.position = Vector2(500.0, 0.0)
	fan.set_physics_process(false)
	arena.add_child(fan)
	await get_tree().process_frame

	_assert_true(fan.is_in_group(SignalBus.GRUPO_WIND_ZONES), "Fase 5 UpdraftFan: registrado en grupo wind_zones")
	_assert_true(fan.get_wind_area().is_in_group(SignalBus.GRUPO_WIND_ZONES), "Fase 5 UpdraftFan: WindArea en grupo wind_zones")
	_assert_true(fan.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 5 UpdraftFan: pertenece a resettable_objects")

	player.reset()
	player.global_position = Vector2(500.0, -80.0)
	player.velocity = Vector2(200.0, 220.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	for _i: int in range(12):
		fan.apply_updraft_to_player(player, DT)
	_assert_true(player.velocity.y < -200.0, "Fase 5 UpdraftFan: aplica impulso vertical ascendente controlado (vy < 0)")

	# 3. SteamVent
	var vent_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/SteamVent.tscn") as PackedScene
	_assert_true(vent_packed != null, "Fase 5 SteamVent: SteamVent.tscn se carga sin errores")
	var vent: SteamVent = vent_packed.instantiate() as SteamVent
	vent.position = Vector2(850.0, 0.0)
	vent.safe_duration_sec = 1.8
	vent.warning_lead_sec = 0.4
	vent.active_duration_sec = 1.2
	vent.phase_offset_sec = 0.0
	vent.set_physics_process(false)
	arena.add_child(vent)
	await get_tree().process_frame

	_assert_true(vent.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 5 SteamVent: pertenece a resettable_objects")
	_assert_eq(vent.get_jet_area().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 5 SteamVent: JetArea en capa 16")
	_assert_true(vent.is_safe() and vent.is_jet_collider_disabled(), "Fase 5 SteamVent: inicia en fase SAFE")

	for _i: int in range(87):
		vent._physics_process(DT)
	_assert_true(vent.is_warning() and vent.is_jet_collider_disabled(), "Fase 5 SteamVent: entra en WARNING (0.4 s) con colisionador deshabilitado")
	_assert_eq(vent.check_player_contact(player), false, "Fase 5 SteamVent: no empuja en fase WARNING")

	for _i: int in range(24):
		vent._physics_process(DT)
	_assert_true(vent.is_active() and not vent.is_jet_collider_disabled(), "Fase 5 SteamVent: activa chorro ACTIVE durante 1.2 s")

	player.reset()
	player.set_momentum(60.0)
	player.velocity = Vector2(400.0, 0.0)
	_assert_true(vent.check_player_contact(player), "Fase 5 SteamVent: aplica empuje al corredor en fase ACTIVE")
	_assert_true(player.velocity.y < -200.0, "Fase 5 SteamVent: impulsa direccionalmente al jugador")
	_assert_approx(player.momentum, 32.0, 0.5, "Fase 5 SteamVent: resta momentum_penalty (28 %)")
	_assert_eq(player.is_respawning(), false, "Fase 5 SteamVent: es reactivo pero no letal")
	_assert_eq(vent.check_player_contact(player), false, "Fase 5 SteamVent: respeta cooldown anti-multigolpe")

	vent.phase_offset_sec = 2.1
	vent.reset()
	_assert_approx(vent.get_cycle_time(), 2.1, 0.001, "Fase 5 SteamVent: reset() restaura exactamente phase_offset_sec")
	_assert_true(vent.is_active(), "Fase 5 SteamVent: phase_offset_sec=2.1 inicia deterministamente en ACTIVE")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase5_redesigned_levels_architecture() -> void:
	# 1. Nivel 1 rediseñado
	var l1_packed: PackedScene = ResourceLoader.load("res://scenes/levels/Level01DawnRooftops.tscn") as PackedScene
	var l1: Level01DawnRooftops = l1_packed.instantiate() as Level01DawnRooftops
	add_child(l1)
	await get_tree().physics_frame

	_assert_true(l1.ziplines.size() >= 2, "Fase 5 Nivel 1: contiene >= 2 Zipline entre edificios")
	_assert_true(l1.updraft_fans.size() >= 1, "Fase 5 Nivel 1: contiene >= 1 UpdraftFan")
	_assert_true(l1.steam_vents.size() >= 1, "Fase 5 Nivel 1: contiene >= 1 SteamVent en calderas")
	_assert_true(l1.controls_overlay != null and l1.controls_overlay.is_in_group(UIKit.GRUPO_CONTROLES), "Fase 5 Nivel 1: LevelBase instancia ControlsOverlay")
	_assert_true(l1.hud.get_controls_hint_text().contains("F1"), "Fase 5 Nivel 1: HUD muestra indicador [F1] Controles")

	var l1_tiers: Dictionary = {}
	for obs: VaultObstacle in l1.vault_obstacles:
		l1_tiers[obs.get_size_tier()] = true
	_assert_true(l1_tiers.has("small") and l1_tiers.has("medium") and l1_tiers.has("large"), "Fase 5 Nivel 1: incluye VaultObstacle de los 3 tamaños (small, medium, large)")

	# Apertura/cierre F1 de ControlsOverlay en partida sin corromper get_tree().paused
	l1.controls_overlay.toggle_overlay(true)
	_assert_true(l1.controls_overlay.is_open() and get_tree().paused, "Fase 5 Nivel 1: ControlsOverlay pausa partida al abrir con F1")
	l1.controls_overlay.toggle_overlay(true)
	_assert_true(not l1.controls_overlay.is_open() and not get_tree().paused, "Fase 5 Nivel 1: cerrar ControlsOverlay reanuda partida limpiamente")

	GameManager.trigger_quick_restart()
	_assert_approx(GameManager.elapsed_time_sec, 0.0, 0.001, "Fase 5 Nivel 1: quick_restart limpio tras rediseño")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l1.queue_free()
	await get_tree().process_frame

	# 2. Nivel 2 rediseñado
	var l2_packed: PackedScene = ResourceLoader.load("res://scenes/levels/Level02NeonDistrict.tscn") as PackedScene
	var l2: Level02NeonDistrict = l2_packed.instantiate() as Level02NeonDistrict
	add_child(l2)
	await get_tree().physics_frame

	_assert_true(l2.ziplines.size() >= 3, "Fase 5 Nivel 2: contiene >= 3 Zipline de neón entre rascacielos")
	var all_neon_zips: bool = true
	for z: Zipline in l2.ziplines:
		if z.theme_variant != "neon":
			all_neon_zips = false
	_assert_true(all_neon_zips, "Fase 5 Nivel 2: todas las tirolesas usan theme_variant == 'neon'")
	_assert_true(l2.updraft_fans.size() >= 2, "Fase 5 Nivel 2: contiene >= 2 UpdraftFan en pozos de ventilación")
	_assert_true(l2.controls_overlay != null and l2.controls_overlay.is_in_group(UIKit.GRUPO_CONTROLES), "Fase 5 Nivel 2: LevelBase instancia ControlsOverlay")

	var l2_tiers: Dictionary = {}
	for obs: VaultObstacle in l2.vault_obstacles:
		l2_tiers[obs.get_size_tier()] = true
	_assert_true(l2_tiers.has("small") and l2_tiers.has("medium") and l2_tiers.has("large"), "Fase 5 Nivel 2: incluye VaultObstacle de los 3 tamaños (small, medium, large)")

	GameManager.trigger_quick_restart()
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 5 Nivel 2: quick_restart mantiene Engine.time_scale == 1.0")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l2.queue_free()
	await get_tree().process_frame


# --- SUITE DE FASE 6 (WALL-JUMP UNIVERSAL, PROTECCIÓN MOMENTUM, TRUCOS, ANIMACIONES, WINDZONE, CRANEBEAM Y NIVEL 3) ---

func _test_phase6_universal_wall_jump() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(1200.0, 40.0), SignalBus.LAYER_TERRENO)
	# Pared vertical puramente en capa 1 (terreno_solido, SIN capa 2)
	var solid_wall: StaticBody2D = _create_static_box(arena, Vector2(90.0, -160.0), Vector2(40.0, 320.0), SignalBus.LAYER_TERRENO)
	# Pared húmeda en capa 1 con metadato is_wet_wall
	var wet_wall: StaticBody2D = _create_static_box(arena, Vector2(-90.0, -160.0), Vector2(40.0, 320.0), SignalBus.LAYER_TERRENO)
	wet_wall.set_meta("is_wet_wall", true)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(54.0, -120.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	_assert_true(solid_wall.collision_layer == SignalBus.LAYER_TERRENO, "Fase 6 WallJump: pared de prueba pertenece solo a capa 1")
	_assert_true(player.is_wall_detected(1), "Fase 6 WallJump: WallCheckRight detecta pared sólida en capa 1")

	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_momentum(40.0)
	player.velocity = Vector2(480.0, -120.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.set_test_move_axis(1.0)
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_WALL_RUN, "Fase 6 WallJump: entra en WallRun sobre pared sólida capa 1")
	var wr_dry: WallRunState = player.state_machine.current_state as WallRunState
	_assert_approx(wr_dry.max_duration, 1.10, 0.001, "Fase 6 WallJump: pared seca conserva límite estricto 1.10 s")

	# Ejecutar wall-jump hacia lado opuesto
	var mom_before_wj: float = player.momentum
	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_JUMP, "Fase 6 WallJump: salto mural transiciona a Jump")
	_assert_eq(player.facing_dir, -1, "Fase 6 WallJump: invierte orientación al alejarse de la pared")
	_assert_true(player.velocity.x <= -440.0, "Fase 6 WallJump: conserva impulso horizontal alto al rebotar")
	_assert_true(player.momentum >= mom_before_wj + 9.0, "Fase 6 WallJump: otorga +10 % momentum al rebotar")

	# Verificar pared húmeda (0.75 s)
	player.release_test_action(&"jump")
	player.position = Vector2(-54.0, -120.0)
	player.facing_dir = -1
	player.set_test_move_axis(-1.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	await get_tree().physics_frame
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_WALL_RUN, "Fase 6 WallJump: detecta pared húmeda en capa 1")
	var wr_wet: WallRunState = player.state_machine.current_state as WallRunState
	_assert_approx(wr_wet.max_duration, 0.75, 0.001, "Fase 6 WallJump: pared húmeda mantiene límite estricto 0.75 s")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase6_collision_momentum_protection() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(2000.0, 40.0), SignalBus.LAYER_TERRENO)
	# Pared sólida vertical en x = 140 (borde izquierdo en x = 120)
	_create_static_box(arena, Vector2(140.0, -80.0), Vector2(40.0, 160.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(96.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1) Micro-impacto (< 0.12 s) + salto de recuperación preserva velocidad y momentum
	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_momentum(62.0)
	player.velocity = Vector2(520.0, 0.0)
	player.state_machine.force_transition_to(StateMachine.STATE_RUN)
	player.set_test_move_axis(1.0)
	for _i: int in range(4):
		player._physics_process(DT)
	_assert_true(player.wall_impact_grace_timer > 0.0 and player.wall_impact_grace_timer < PlayerController.WALL_IMPACT_GRACE_SEC, "Fase 6 Momentum: ventana de gracia activa en micro-colisión (< 0.12 s)")
	_assert_true(player.momentum >= 61.0, "Fase 6 Momentum: sin penalización -25 % durante micro-colisión (< 0.12 s)")

	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_JUMP, "Fase 6 Momentum: salta durante ventana de gracia")
	_assert_true(absf(player.velocity.x) >= 480.0, "Fase 6 Momentum: restaura velocidad pre-impacto al saltar en gracia")
	_assert_true(player.momentum >= 61.0, "Fase 6 Momentum: momentum íntegro tras recuperación en gracia")

	# 2) Choque frontal sostenido (> 0.12 s) sí penaliza -25 %
	player.release_test_action(&"jump")
	player.position = Vector2(96.0, 0.0)
	player.velocity = Vector2(520.0, 0.0)
	player.set_momentum(62.0)
	player.clear_wall_impact_grace()
	player.state_machine.force_transition_to(StateMachine.STATE_RUN)
	player.set_test_move_axis(1.0)
	await get_tree().physics_frame
	for _i: int in range(10):
		player._physics_process(DT)
	_assert_true(player.momentum <= 40.0, "Fase 6 Momentum: choque sostenido (> 0.12 s) aplica penalización -25 %")

	# 3) Micro-escalón (<= 5 px) superado por apply_corner_correction sin perder impulso
	var step_arena: Node2D = Node2D.new()
	add_child(step_arena)
	_create_static_box(step_arena, Vector2(0.0, 20.0), Vector2(400.0, 40.0), SignalBus.LAYER_TERRENO)
	_create_static_box(step_arena, Vector2(360.0, 16.0), Vector2(400.0, 40.0), SignalBus.LAYER_TERRENO)
	var p2: PlayerController = player_packed.instantiate() as PlayerController
	p2.position = Vector2(142.0, 0.0)
	p2.set_physics_process(false)
	step_arena.add_child(p2)
	await get_tree().physics_frame
	p2.enable_test_input(true)
	p2.facing_dir = 1
	p2.set_momentum(58.0)
	p2.velocity = Vector2(480.0, 0.0)
	p2.state_machine.force_transition_to(StateMachine.STATE_RUN)
	p2.set_test_move_axis(1.0)
	for _i: int in range(8):
		p2._physics_process(DT)
	_assert_true(p2.position.x > 180.0 and p2.velocity.x >= 400.0 and p2.momentum >= 57.0, "Fase 6 Momentum: micro-escalón de 4 px superado sin perder velocidad ni momentum")

	step_arena.queue_free()
	arena.queue_free()
	await get_tree().process_frame


func _test_phase6_accessible_tricks_and_controls_overlay() -> void:
	const DT: float = 1.0 / 60.0
	_assert_eq(SaveManager.OFFICIAL_ACTIONS.size(), 8, "Fase 6 Trucos: se conservan exactamente las 8 acciones oficiales de InputMap")

	var arena: Node2D = Node2D.new()
	add_child(arena)
	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -320.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# W / UP + trick dispara back_flip conservando velocidad frontal
	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_test_move_axis(1.0)
	player.set_test_up_modifier(true)
	player.velocity = Vector2(560.0, -180.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"trick")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_TRICK, "Fase 6 Trucos: [W/↑] + trick entra en TrickState")
	_assert_eq(player.get_active_trick_name(), TrickState.TRICK_BACK_FLIP, "Fase 6 Trucos: [W/↑] + trick selecciona back_flip sin frenar hacia atrás")
	_assert_true(player.velocity.x >= 500.0, "Fase 6 Trucos: back_flip con [W/↑] conserva avance horizontal frontal")
	player.release_test_action(&"trick")
	player.set_test_up_modifier(false)
	for _i: int in range(24):
		player._physics_process(DT)
	_assert_eq(player.last_trick_name, TrickState.TRICK_BACK_FLIP, "Fase 6 Trucos: back_flip completa 0.35 s y registra combo")

	# slide_roll + trick -> cork_twist y sube combo
	player.position = Vector2(0.0, -320.0)
	player.velocity = Vector2(520.0, -160.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"slide_roll")
	player.press_test_action(&"trick")
	player._physics_process(DT)
	_assert_eq(player.get_active_trick_name(), TrickState.TRICK_CORK_TWIST, "Fase 6 Trucos: [slide_roll] + trick selecciona cork_twist")
	player.release_test_action(&"trick")
	player.release_test_action(&"slide_roll")
	for _i: int in range(24):
		player._physics_process(DT)
	_assert_eq(player.combo_multiplier, 3, "Fase 6 Trucos: variar back_flip -> cork_twist incrementa combo a x3")

	# ControlsOverlay refleja los atajos actualizados
	var overlay_packed: PackedScene = ResourceLoader.load("res://scenes/main/ControlsOverlay.tscn") as PackedScene
	var overlay: ControlsOverlay = overlay_packed.instantiate() as ControlsOverlay
	add_child(overlay)
	await get_tree().process_frame
	overlay.refresh_bindings()
	var back_hint: String = overlay._trick_back_label.text if overlay._trick_back_label != null else ""
	_assert_true(back_hint.contains("W / ↑"), "Fase 6 ControlsOverlay: refleja atajo accesible [W / ↑] para back_flip")

	overlay.queue_free()
	arena.queue_free()
	await get_tree().process_frame


func _test_phase6_animations_and_4tier_vaults() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(1800.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, 0.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1) Verificación anti-moonwalk: evalúa trayectoria real del pie (apoyo en punto bajo retrocede dx < 0; recuperación en punto alto avanza dx > 0)
	for warm: int in range(24):
		player.visual.update_animation(StateMachine.STATE_RUN, Vector2(580.0, 0.0), 65.0, 1, 1, float(warm) * DT, false, DT)

	var foot_samples: Array[Vector2] = []
	var min_y: float = 1e9
	var max_y: float = -1e9
	for step_i: int in range(60):
		player.visual.update_animation(StateMachine.STATE_RUN, Vector2(580.0, 0.0), 65.0, 1, 1, float(step_i + 24) * DT, false, DT)
		var fpos: Vector2 = player.visual.get_front_foot_local_position()
		foot_samples.append(fpos)
		min_y = minf(min_y, fpos.y)
		max_y = maxf(max_y, fpos.y)

	var y_span: float = maxf(max_y - min_y, 0.01)
	var avg_y: float = (min_y + max_y) * 0.5
	var low_thresh_y: float = min_y + y_span * 0.72
	var stance_samples: int = 0
	var stance_backward_ok: int = 0
	var loop_circulation: float = 0.0
	for i: int in range(1, foot_samples.size()):
		var prev_p: Vector2 = foot_samples[i - 1]
		var cur_p: Vector2 = foot_samples[i]
		var dx: float = cur_p.x - prev_p.x
		var mid_y: float = (cur_p.y + prev_p.y) * 0.5
		loop_circulation += dx * (mid_y - avg_y)
		if mid_y >= low_thresh_y:
			stance_samples += 1
			if dx < 0.0:
				stance_backward_ok += 1

	_assert_true(
		stance_samples >= 6 and stance_backward_ok >= int(float(stance_samples) * 0.80),
		"Fase 6 Animación Run: pie en apoyo retrocede (dx < 0) sin moonwalk (stance=%d/%d, y=[%.1f..%.1f])" % [stance_backward_ok, stance_samples, min_y, max_y]
	)
	_assert_true(
		loop_circulation < -20.0,
		"Fase 6 Animación Run: trayectoria del pie describe ciclo horario hacia adelante sin moonwalk (circ=%.1f)" % loop_circulation
	)

	# 2) Zipline mejorada + 4 rangos de altura de VaultObstacle (tiny, small, medium, large) y hurdle_vault
	var vault_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/VaultObstacle.tscn") as PackedScene
	var tiny_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	tiny_obs.obstacle_size = Vector2(48.0, 26.0)
	tiny_obs.visual_variant = "pipe_stack"
	arena.add_child(tiny_obs)

	var barrier_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	barrier_obs.obstacle_size = Vector2(52.0, 28.0)
	barrier_obs.visual_variant = "construction_barrier"
	arena.add_child(barrier_obs)

	var steel_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	steel_obs.obstacle_size = Vector2(58.0, 48.0)
	steel_obs.visual_variant = "steel_barrier"
	arena.add_child(steel_obs)

	var tall_obs: VaultObstacle = vault_packed.instantiate() as VaultObstacle
	tall_obs.obstacle_size = Vector2(74.0, 66.0)
	tall_obs.visual_variant = "tall_ac_unit"
	arena.add_child(tall_obs)
	await get_tree().physics_frame

	_assert_eq(tiny_obs.get_size_tier(), "tiny", "Fase 6 Vault 4 alturas: pipe_stack 48x26 clasificado como 'tiny'")
	_assert_eq(barrier_obs.get_size_tier(), "tiny", "Fase 6 Vault 4 alturas: construction_barrier 52x28 clasificado como 'tiny'")
	_assert_eq(steel_obs.get_size_tier(), "medium", "Fase 6 Vault 4 alturas: steel_barrier 58x48 clasificado como 'medium'")
	_assert_eq(tall_obs.get_size_tier(), "large", "Fase 6 Vault 4 alturas: tall_ac_unit 74x66 clasificado como 'large'")
	_assert_eq(tiny_obs.get_vault_style(false, 20.0), VaultState.STYLE_HURDLE_VAULT, "Fase 6 Vault: tiny -> hurdle_vault")

	player.state_machine.force_transition_to(StateMachine.STATE_VAULT, {"perfect": false, "collider": tiny_obs.get_physics_body()})
	_assert_eq(player.get_active_vault_style(), VaultState.STYLE_HURDLE_VAULT, "Fase 6 VaultState: activa hurdle_vault en obstáculo tiny")
	_assert_approx((player.state_machine.current_state as VaultState).duration, 0.18, 0.001, "Fase 6 VaultState: duración tiny == 0.18 s")

	for style_id: String in [
		VaultState.STYLE_HURDLE_VAULT,
		VaultState.STYLE_SPEED_VAULT,
		VaultState.STYLE_KONG_VAULT,
		VaultState.STYLE_LAZY_VAULT,
		VaultState.STYLE_DASH_VAULT,
	]:
		for i: int in range(6):
			player.visual.update_animation(StateMachine.STATE_VAULT, Vector2(680.0, -140.0), 80.0, 1, 1, float(i) * DT, false, DT, "", style_id)
	for i: int in range(10):
		player.visual.update_animation(StateMachine.STATE_ZIPLINE, Vector2(780.0, 90.0), 90.0, 2, 1, float(i) * DT, false, DT)
	_assert_true(player.visual.has_valid_finite_transforms(), "Fase 6 Visual: hurdle_vault (5 estilos Vault) y Zipline colgado sin NaN")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase6_wind_zone_and_crane_beam() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)

	var wz_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/WindZone.tscn") as PackedScene
	var headwind: WindZone = wz_packed.instantiate() as WindZone
	headwind.position = Vector2(-2500.0, 0.0)
	headwind.zone_size = Vector2(900.0, 400.0)
	headwind.wind_direction = -1
	arena.add_child(headwind)

	var tailwind: WindZone = wz_packed.instantiate() as WindZone
	tailwind.position = Vector2(2500.0, 0.0)
	tailwind.zone_size = Vector2(900.0, 400.0)
	tailwind.wind_direction = 1
	arena.add_child(tailwind)

	var cb_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/CraneBeam.tscn") as PackedScene
	var crane_pend: CraneBeam = cb_packed.instantiate() as CraneBeam
	crane_pend.motion_mode = "pendulum"
	crane_pend.swing_radius = 200.0
	crane_pend.swing_amplitude_rad = 0.52
	crane_pend.cycle_period_sec = 3.2
	arena.add_child(crane_pend)

	var crane_vert: CraneBeam = cb_packed.instantiate() as CraneBeam
	crane_vert.motion_mode = "vertical"
	crane_vert.swing_radius = 200.0
	crane_vert.vertical_amplitude = 110.0
	crane_vert.cycle_period_sec = 3.0
	arena.add_child(crane_vert)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -260.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1) WindZone contratos y efecto aéreo -20 % / +28 %
	_assert_true(headwind.is_in_group(SignalBus.GRUPO_WIND_ZONES), "Fase 6 WindZone: pertenece a grupo wind_zones")
	_assert_true(headwind.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 6 WindZone: pertenece a grupo resettable_objects")
	_assert_eq(headwind.get_wind_area().collision_layer, SignalBus.LAYER_INTERACTIVOS, "Fase 6 WindZone: WindArea en capa 16")
	_assert_eq(headwind.get_wind_area().collision_mask, SignalBus.LAYER_JUGADOR, "Fase 6 WindZone: WindArea máscara 32")

	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_momentum(0.0)
	player.set_test_move_axis(1.0)
	headwind.apply_to_player(player)
	_assert_true(player.wind_force.x < 0.0, "Fase 6 WindZone: viento en contra actualiza player.wind_force.x < 0")
	_assert_approx(player.get_air_speed_multiplier(), 0.80, 0.001, "Fase 6 WindZone: viento en contra reduce velocidad aérea en -20 %")
	var base_spd: float = player.params.speed_base
	player.velocity = Vector2(base_spd, -400.0)
	player.state_machine.force_transition_to(StateMachine.STATE_JUMP, {"custom_velocity": Vector2(base_spd, -400.0)})
	for _i: int in range(15):
		player._physics_process(DT)
	_assert_approx(player.velocity.x, base_spd * 0.80, 12.0, "Fase 6 WindZone: velocidad aérea real converge a 0.80x en viento en contra")

	tailwind.apply_to_player(player)
	_assert_true(player.wind_force.x > 0.0, "Fase 6 WindZone: viento a favor actualiza player.wind_force.x > 0")
	_assert_approx(player.get_air_speed_multiplier(), 1.28, 0.001, "Fase 6 WindZone: viento a favor incrementa velocidad aérea en +28 %")
	player.position = Vector2(0.0, -260.0)
	player.state_machine.force_transition_to(StateMachine.STATE_JUMP, {"custom_velocity": Vector2(base_spd, -400.0)})
	for _i: int in range(15):
		player._physics_process(DT)
	_assert_approx(player.velocity.x, base_spd * 1.28, 12.0, "Fase 6 WindZone: velocidad aérea real converge a 1.28x en viento a favor")

	tailwind.remove_from_player(player)
	_assert_eq(player.wind_force, Vector2.ZERO, "Fase 6 WindZone: al salir limpia player.wind_force")
	_assert_approx(player.get_air_speed_multiplier(), 1.0, 0.001, "Fase 6 WindZone: al salir restaura multiplicador aéreo 1.0")

	# 2) CraneBeam AnimatableBody2D determinista a 60 Hz real + reset() exacto
	_assert_true(crane_pend.is_in_group(SignalBus.GRUPO_RESETTABLE), "Fase 6 CraneBeam: pertenece a grupo resettable_objects")
	_assert_true(crane_pend.get_beam_body() is AnimatableBody2D and crane_pend.get_beam_body().sync_to_physics, "Fase 6 CraneBeam: usa AnimatableBody2D con sync_to_physics = true")
	_assert_eq(crane_pend.get_beam_body().collision_layer, SignalBus.LAYER_TERRENO, "Fase 6 CraneBeam: viga en capa 1 (terreno_solido)")

	crane_pend.reset()
	crane_vert.reset()
	var pend_init: Vector2 = crane_pend.get_initial_beam_local_position()
	var vert_init: Vector2 = crane_vert.get_initial_beam_local_position()
	for _i: int in range(18):
		await get_tree().physics_frame
	var pend_dx: float = absf(crane_pend.get_beam_body().position.x - pend_init.x)
	var vert_dy: float = absf(crane_vert.get_beam_body().position.y - vert_init.y)
	_assert_true(pend_dx > 40.0, "Fase 6 CraneBeam: modo pendulum desplaza horizontalmente a 60 Hz (dx=%.2f, pos=%s, init=%s)" % [pend_dx, str(crane_pend.get_beam_body().position), str(pend_init)])
	_assert_true(vert_dy > 40.0, "Fase 6 CraneBeam: modo vertical desplaza verticalmente a 60 Hz (dy=%.2f)" % vert_dy)

	crane_pend.reset()
	crane_vert.reset()
	_assert_true(crane_pend.get_beam_body().position.distance_to(pend_init) <= 0.01, "Fase 6 CraneBeam: reset() restaura posición exacta del péndulo")
	_assert_true(crane_vert.get_beam_body().position.distance_to(vert_init) <= 0.01, "Fase 6 CraneBeam: reset() restaura posición exacta vertical")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase6_level03_sky_spire() -> void:
	var l3_packed: PackedScene = ResourceLoader.load("res://scenes/levels/Level03SkySpire.tscn") as PackedScene
	_assert_true(l3_packed != null, "Fase 6 Nivel 3: Level03SkySpire.tscn se carga sin errores")
	if l3_packed == null:
		return

	var l3: Level03SkySpire = l3_packed.instantiate() as Level03SkySpire
	_assert_true(l3 != null, "Fase 6 Nivel 3: instancia como Level03SkySpire")
	if l3 == null:
		return

	add_child(l3)
	await get_tree().physics_frame

	_assert_eq(l3.level_id, "level_03", "Fase 6 Nivel 3: level_id == 'level_03'")
	_assert_true(l3.level_config != null and l3.level_config.bpm == 172, "Fase 6 Nivel 3: BPM == 172")
	_assert_approx(l3.level_config.medals.platinum_sec, 70.0, 0.001, "Fase 6 Nivel 3: Platino == 70 s")
	_assert_approx(l3.level_config.medals.gold_sec, 85.0, 0.001, "Fase 6 Nivel 3: Oro == 85 s")
	_assert_approx(l3.level_config.medals.silver_sec, 105.0, 0.001, "Fase 6 Nivel 3: Plata == 105 s")
	_assert_approx(l3.level_config.medals.bronze_sec, 135.0, 0.001, "Fase 6 Nivel 3: Bronce == 135 s")

	var span_px: float = l3.level_finish_x - l3.level_start_x
	_assert_true(span_px >= 50000.0 and span_px <= 53000.0, "Fase 6 Nivel 3: longitud calibrada entre 50 000 y 53 000 px")
	_assert_eq(l3.parallax_layers.size(), 4, "Fase 6 Nivel 3: exactamente 4 capas Parallax2D sobre mar de nubes")
	_assert_eq(l3.checkpoints.size(), 3, "Fase 6 Nivel 3: exactamente 3 CheckpointAntenna")
	_assert_true(l3.finish_beacon != null, "Fase 6 Nivel 3: contiene FinishBeacon en el helipuerto")
	_assert_true(l3.wind_zones.size() >= 2, "Fase 6 Nivel 3: contiene >= 2 WindZone")
	_assert_true(l3.crane_beams.size() >= 3, "Fase 6 Nivel 3: contiene >= 3 CraneBeam")
	_assert_true(l3.ziplines.size() >= 2, "Fase 6 Nivel 3: contiene >= 2 Zipline")
	_assert_true(l3.updraft_fans.size() >= 1, "Fase 6 Nivel 3: contiene >= 1 UpdraftFan")
	_assert_true(l3.breakable_glasses.size() >= 1, "Fase 6 Nivel 3: contiene BreakableGlass")
	_assert_true(l3.electrified_neons.size() >= 1, "Fase 6 Nivel 3: contiene ElectrifiedNeon")

	var has_fast_scaffold: bool = false
	for sc: CollapsibleScaffold in l3.scaffolds:
		if absf(sc.collapse_delay_sec - 0.55) <= 0.01:
			has_fast_scaffold = true
	_assert_true(l3.scaffolds.size() >= 3 and has_fast_scaffold, "Fase 6 Nivel 3: contiene andamios rápidos de 0.55 s")

	var has_headwind: bool = false
	var has_tailwind: bool = false
	for wz: WindZone in l3.wind_zones:
		if wz.get_wind_direction() < 0:
			has_headwind = true
		elif wz.get_wind_direction() > 0:
			has_tailwind = true
	_assert_true(has_headwind and has_tailwind, "Fase 6 Nivel 3: incluye WindZone tanto en contra (-1) como a favor (+1)")

	var l3_tiers: Dictionary = {}
	for obs: VaultObstacle in l3.vault_obstacles:
		l3_tiers[obs.get_size_tier()] = true
	_assert_true(
		l3_tiers.has("tiny") and l3_tiers.has("small") and l3_tiers.has("medium") and l3_tiers.has("large"),
		"Fase 6 Nivel 3: incluye VaultObstacle de los 4 rangos de altura (tiny, small, medium, large)"
	)

	# Verificar quick_restart determinista restaurando CraneBeam, WindZone y cronómetro
	var first_crane: CraneBeam = l3.crane_beams[0]
	var crane_init_pos: Vector2 = first_crane.get_initial_beam_local_position()
	for _i: int in range(25):
		first_crane.step_motion(1.0 / 60.0)
	GameManager.trigger_quick_restart()
	_assert_approx(GameManager.elapsed_time_sec, 0.0, 0.001, "Fase 6 Nivel 3: quick_restart reinicia cronómetro a 0.0 s")
	_assert_approx(Engine.time_scale, 1.0, 0.001, "Fase 6 Nivel 3: quick_restart conserva Engine.time_scale == 1.0")
	_assert_approx(first_crane.get_beam_body().position.distance_to(crane_init_pos), 0.0, 0.01, "Fase 6 Nivel 3: quick_restart restaura posición exacta de CraneBeam")

	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l3.queue_free()
	await get_tree().process_frame


# --- SUITE DE FASE 7 (AUDIO ADAPTATIVO 3 CAPAS, SFX POOL, VIENTO Y EXPORTACIÓN PORTABLE) ---

func _test_phase7_audio_assets_exist_and_load() -> void:
	var expected_music: Array[String] = [
		"menu_loop",
		"level_01_layer1_base",
		"level_01_layer2_flow",
		"level_01_layer3_rush",
		"level_02_layer1_base",
		"level_02_layer2_flow",
		"level_02_layer3_rush",
		"level_03_layer1_base",
		"level_03_layer2_flow",
		"level_03_layer3_rush",
	]
	for stem_name: String in expected_music:
		var path: String = "res://assets/audio/music/%s.wav" % stem_name
		var loaded: Resource = ResourceLoader.load(path) if ResourceLoader.exists(path) else null
		var wav: AudioStreamWAV = loaded as AudioStreamWAV
		_assert_true(
			wav != null and wav.data.size() > 0 and wav.mix_rate == 44100,
			"Fase 7 Música WAV: '%s.wav' existe y carga como AudioStreamWAV (44100 Hz)" % stem_name
		)

	var expected_sfx: Array[String] = [
		"ambient_level_01",
		"ambient_level_02",
		"ambient_level_03",
		"wind_speed_loop",
		"footstep_concrete",
		"footstep_metal",
		"footstep_glass",
		"footstep_water",
		"footstep_steel",
		"jump",
		"vault_normal",
		"vault_perfect",
		"roll_perfect",
		"hard_landing",
		"slide_start",
		"wall_jump",
		"air_dash",
		"ledge_grab",
		"trick_start",
		"trick_complete",
		"trick_stumble",
		"glass_shatter",
		"glass_rebound",
		"scaffold_creak",
		"neon_warning",
		"zipline_attach",
		"awning_bounce",
		"steam_vent",
		"checkpoint",
		"finish_beacon",
		"player_death",
		"ui_hover",
		"ui_click",
	]
	for sfx_name: String in expected_sfx:
		var path: String = "res://assets/audio/sfx/%s.wav" % sfx_name
		var loaded: Resource = ResourceLoader.load(path) if ResourceLoader.exists(path) else null
		var wav: AudioStreamWAV = loaded as AudioStreamWAV
		_assert_true(
			wav != null and wav.data.size() > 0 and wav.mix_rate == 44100,
			"Fase 7 SFX/Ambient WAV: '%s.wav' existe y carga como AudioStreamWAV (44100 Hz)" % sfx_name
		)


func _test_phase7_adaptive_music_sfx_pool_and_wind() -> void:
	# 1) Carga de música adaptativa de 3 capas en LOOP_FORWARD para level_01, level_02 y level_03
	for lvl_id: String in ["level_01", "level_02", "level_03"]:
		var ok: bool = AudioManager.play_level_music(lvl_id)
		_assert_true(ok, "Fase 7 AudioManager: play_level_music('%s') retorna true" % lvl_id)
		var sync: AudioStreamSynchronized = AudioManager.get_synchronized_stream()
		_assert_true(sync != null and sync.stream_count == 3, "Fase 7 AudioManager: '%s' mantiene 3 streams en AudioStreamSynchronized" % lvl_id)
		var all_looping: bool = true
		var first_len: int = -1
		var equal_lens: bool = true
		for idx: int in range(3):
			var st: AudioStream = sync.get_sync_stream(idx)
			if not (st is AudioStreamWAV):
				all_looping = false
				equal_lens = false
				continue
			var wav: AudioStreamWAV = st as AudioStreamWAV
			if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD or wav.loop_begin != 0 or wav.loop_end <= 0:
				all_looping = false
			if first_len < 0:
				first_len = wav.loop_end
			elif wav.loop_end != first_len:
				equal_lens = false
		_assert_true(all_looping, "Fase 7 AudioManager: los 3 stems de '%s' usan LOOP_FORWARD exacto" % lvl_id)
		_assert_true(equal_lens, "Fase 7 AudioManager: los 3 stems de '%s' tienen exactamente la misma longitud en frames" % lvl_id)

	# 2) AmbientBedPlayer, WindLoopPlayer y MenuMusicPlayer
	var amb_player: AudioStreamPlayer = AudioManager.get_ambient_bed_player()
	var wind_player: AudioStreamPlayer = AudioManager.get_wind_loop_player()
	_assert_true(amb_player != null and amb_player.bus == AudioManager.BUS_AMBIENT, "Fase 7 AudioManager: AmbientBedPlayer en bus Ambient")
	_assert_true(wind_player != null and wind_player.bus == AudioManager.BUS_AMBIENT, "Fase 7 AudioManager: WindLoopPlayer en bus Ambient")
	_assert_true(amb_player.stream is AudioStreamWAV and (amb_player.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Fase 7 AudioManager: cama ambiental en bucle LOOP_FORWARD")

	# 3) Modulación del viento por velocidad (0 px/s vs 864 px/s Rush)
	AudioManager.update_wind_speed(0.0, 864.0)
	var idle_db: float = wind_player.volume_db
	var idle_pitch: float = wind_player.pitch_scale
	AudioManager.update_wind_speed(864.0, 864.0)
	var rush_db: float = wind_player.volume_db
	var rush_pitch: float = wind_player.pitch_scale
	_assert_approx(idle_db, -48.0, 0.05, "Fase 7 Viento: quieto (0 px/s) volumen == -48.0 dB")
	_assert_approx(rush_db, -10.0, 0.05, "Fase 7 Viento: Rush (864 px/s) volumen == -10.0 dB")
	_assert_approx(idle_pitch, 0.85, 0.01, "Fase 7 Viento: quieto pitch_scale == 0.85")
	_assert_approx(rush_pitch, 1.35, 0.01, "Fase 7 Viento: Rush pitch_scale == 1.35")
	_assert_true(rush_db > idle_db and rush_pitch > idle_pitch, "Fase 7 Viento: volumen y pitch crecen proporcionalmente con la velocidad")

	# 4) Pool de 16 reproductores SFX
	_assert_eq(AudioManager.get_sfx_pool_size(), 16, "Fase 7 SFX Pool: exactamente 16 AudioStreamPlayer en pool")
	var all_sfx_bus: bool = true
	for p: AudioStreamPlayer in AudioManager.get_sfx_pool():
		if p == null or p.bus != AudioManager.BUS_SFX:
			all_sfx_bus = false
	_assert_true(all_sfx_bus, "Fase 7 SFX Pool: todos los reproductores están conectados al bus SFX")
	_assert_true(AudioManager.play_sfx("vault_perfect"), "Fase 7 SFX Pool: play_sfx('vault_perfect') reproduce sin error")
	_assert_true(AudioManager.play_sfx("glass_shatter"), "Fase 7 SFX Pool: play_sfx('glass_shatter') reproduce sin error")
	_assert_true(AudioManager.play_sfx("scaffold_creak"), "Fase 7 SFX Pool: play_sfx('scaffold_creak') reproduce sin error")
	_assert_true(AudioManager.play_sfx("neon_warning"), "Fase 7 SFX Pool: play_sfx('neon_warning') reproduce sin error")
	_assert_eq(AudioManager.play_sfx("sfx_inexistente_999"), false, "Fase 7 SFX Pool: id inexistente retorna false limpiamente")

	# 5) Música de menú y muffle de impacto (850 Hz -> 20500 Hz)
	_assert_true(AudioManager.play_menu_music(), "Fase 7 AudioManager: play_menu_music() carga menu_loop.wav")
	var menu_pl: AudioStreamPlayer = AudioManager.get_menu_music_player()
	_assert_true(menu_pl != null and menu_pl.stream is AudioStreamWAV and (menu_pl.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD, "Fase 7 AudioManager: menu_loop.wav en LOOP_FORWARD")

	AudioManager.reset_impact_muffle()
	var music_idx: int = AudioServer.get_bus_index(&"Music")
	var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(music_idx, 0) as AudioEffectLowPassFilter
	AudioManager.trigger_impact_muffle()
	_assert_approx(lp.cutoff_hz, 850.0, 0.1, "Fase 7 AudioManager: trigger_impact_muffle fija cutoff_hz == 850.0 Hz")
	await get_tree().create_timer(0.45).timeout
	_assert_approx(lp.cutoff_hz, 20500.0, 0.1, "Fase 7 AudioManager: tras 0.4 s restaura cutoff_hz == 20500.0 Hz")
	AudioManager.stop_level_audio()


func _test_phase7_export_presets_and_build_scripts() -> void:
	_assert_true(FileAccess.file_exists("res://export_presets.cfg"), "Fase 7 Export: existe res://export_presets.cfg")
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load("res://export_presets.cfg")
	_assert_eq(err, OK, "Fase 7 Export: export_presets.cfg es un ConfigFile válido")

	_assert_eq(str(cfg.get_value("preset.0", "name", "")), "Windows Desktop", "Fase 7 Export: preset.0 es 'Windows Desktop'")
	_assert_eq(str(cfg.get_value("preset.0", "export_path", "")), "builds/windows/Rush.exe", "Fase 7 Export: preset.0 apunta a builds/windows/Rush.exe")
	_assert_eq(bool(cfg.get_value("preset.0.options", "binary_format/embed_pck", false)), true, "Fase 7 Export: Windows Desktop tiene embed_pck = true")
	_assert_eq(str(cfg.get_value("preset.0.options", "binary_format/architecture", "")), "x86_64", "Fase 7 Export: Windows Desktop usa arquitectura x86_64")

	_assert_eq(str(cfg.get_value("preset.1", "name", "")), "Linux", "Fase 7 Export: preset.1 es 'Linux'")
	_assert_eq(str(cfg.get_value("preset.1", "export_path", "")), "builds/linux/Rush.x86_64", "Fase 7 Export: preset.1 apunta a builds/linux/Rush.x86_64")
	_assert_eq(bool(cfg.get_value("preset.1.options", "binary_format/embed_pck", false)), true, "Fase 7 Export: Linux tiene embed_pck = true")
	_assert_eq(str(cfg.get_value("preset.1.options", "binary_format/architecture", "")), "x86_64", "Fase 7 Export: Linux usa arquitectura x86_64")

	var excl0: String = str(cfg.get_value("preset.0", "exclude_filter", ""))
	var excl1: String = str(cfg.get_value("preset.1", "exclude_filter", ""))
	_assert_true(excl0.contains("tools/*") and excl0.contains("tests/*") and excl0.contains("scripts/*") and excl0.contains("builds/*"), "Fase 7 Export: preset.0 excluye tools/scripts/tests/builds")
	_assert_true(excl1.contains("tools/*") and excl1.contains("tests/*") and excl1.contains("scripts/*") and excl1.contains("builds/*"), "Fase 7 Export: preset.1 excluye tools/scripts/tests/builds")

	_assert_true(FileAccess.file_exists("res://tools/generate_rush_audio.py"), "Fase 7 Export: existe tools/generate_rush_audio.py")
	_assert_true(FileAccess.file_exists("res://scripts/build_portable.sh"), "Fase 7 Export: existe scripts/build_portable.sh")
	_assert_true(FileAccess.file_exists("res://scripts/build_portable.ps1"), "Fase 7 Export: existe scripts/build_portable.ps1")


# --- SUITE DE FASE 8 (CONTROLES SHIFT/CTRL, MIGRACIÓN V2, TRUCO CONTEXTUAL, TIROLESA COLGADO, BAJADAS, MENÚ Y CATÁLOGOS EXCLUSIVOS) ---

func _test_phase8_controls_migration_and_overlay() -> void:
	# 1) Esquema v2 por defecto: Shift -> air_dash, Ctrl -> slide_roll, exactamente 8 acciones
	_assert_eq(SaveManager.OFFICIAL_ACTIONS.size(), 8, "Fase 8 Controles: mantiene exactamente 8 acciones oficiales")
	SaveManager.reset_controls_to_defaults()
	_assert_true(_has_key_binding(&"air_dash", KEY_SHIFT), "Fase 8 Controles: KEY_SHIFT asignada a air_dash")
	_assert_true(_has_key_binding(&"slide_roll", KEY_CTRL) and not _has_key_binding(&"slide_roll", KEY_SHIFT), "Fase 8 Controles: KEY_CTRL asignada a slide_roll sin KEY_SHIFT")

	# 2) Migración automática desde guardado legado v1 (KEY_SHIFT en slide_roll) preservando marcas y KEY_ESCAPE
	var abs_dir: String = ProjectSettings.globalize_path(ISOLATED_TEST_DIR)
	DirAccess.make_dir_recursive_absolute(abs_dir)
	var legacy_path: String = ISOLATED_TEST_DIR.path_join("rush_phase8_legacy_v1.json")
	var legacy_payload: Dictionary = {
		"mejores_marcas": {
			"level_01": {"best_time_sec": 52.34, "medal": "Oro", "deaths": 0},
		},
		"fantasmas": {},
		"controles_usuario": {
			"slide_roll": [
				{"type": "key", "keycode": int(KEY_S), "physical_keycode": 0},
				{"type": "key", "keycode": int(KEY_SHIFT), "physical_keycode": 0},
				{"type": "joy_button", "button_index": int(JOY_BUTTON_B)},
			],
			"air_dash": [
				{"type": "key", "keycode": int(KEY_K), "physical_keycode": 0},
				{"type": "mouse_button", "button_index": int(MOUSE_BUTTON_RIGHT)},
				{"type": "joy_button", "button_index": int(JOY_BUTTON_X)},
			],
			"pause": [
				{"type": "key", "keycode": int(KEY_ESCAPE), "physical_keycode": 0},
			],
		},
		"accesibilidad": {"screen_shake_enabled": true},
	}
	var wf: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	_assert_true(wf != null, "Fase 8 Migración: crea archivo JSON legado v1 aislado")
	if wf != null:
		wf.store_string(JSON.stringify(legacy_payload, "\t"))
		wf.close()

	SaveManager.set_custom_save_path_for_tests(legacy_path)
	var snap: Dictionary = SaveManager.get_data_snapshot()
	var ctrl_dict: Dictionary = snap.get(SaveManager.KEY_CONTROLES_USUARIO, {}) as Dictionary
	_assert_eq(int(ctrl_dict.get(SaveManager.KEY_CONTROLS_SCHEMA_VERSION, 0)), SaveManager.CONTROLS_SCHEMA_VERSION, "Fase 8 Migración: eleva controls_schema_version a 2")
	_assert_eq(snap.keys().size(), 4, "Fase 8 Migración: preserva exactamente las 4 llaves raíz oficiales en rush_data.json")
	_assert_true(_has_key_binding(&"slide_roll", KEY_CTRL) and not _has_key_binding(&"slide_roll", KEY_SHIFT), "Fase 8 Migración: migra slide_roll de Shift a Ctrl")
	_assert_true(_has_key_binding(&"air_dash", KEY_SHIFT), "Fase 8 Migración: añade Shift a air_dash automáticamente")
	_assert_true(SaveManager.has_escape_in_pause(), "Fase 8 Migración: conserva KEY_ESCAPE protegida en pause")
	var preserved_rec: Dictionary = SaveManager.get_best_record("level_01")
	_assert_approx(float(preserved_rec.get("best_time_sec", -1.0)), 52.34, 0.01, "Fase 8 Migración: preserva mejores_marcas intactas tras migrar")

	# 3) ControlsOverlay refleja Shift, Ctrl y Espacio contextual en el aire
	SaveManager.reset_controls_to_defaults()
	var overlay_packed: PackedScene = ResourceLoader.load("res://scenes/main/ControlsOverlay.tscn") as PackedScene
	var overlay: ControlsOverlay = overlay_packed.instantiate() as ControlsOverlay
	add_child(overlay)
	await get_tree().process_frame
	overlay.refresh_bindings()
	_assert_true(overlay.get_binding_text_for_action(&"air_dash").to_upper().contains("SHIFT"), "Fase 8 ControlsOverlay: muestra SHIFT en air_dash")
	_assert_true(overlay.get_binding_text_for_action(&"slide_roll").to_upper().contains("CTRL"), "Fase 8 ControlsOverlay: muestra CTRL en slide_roll")
	var front_hint: String = overlay._trick_front_label.text if overlay._trick_front_label != null else ""
	_assert_true(front_hint.contains("en el aire"), "Fase 8 ControlsOverlay: documenta truco aéreo contextual con Espacio en el aire")
	overlay.queue_free()
	await get_tree().process_frame


func _test_phase8_contextual_air_trick() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 20.0), Vector2(2000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -340.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_test_move_axis(1.0)
	player.coyote_timer = 0.0
	player.air_time_sec = 0.25
	player.velocity = Vector2(560.0, -120.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)

	# 1) En aire abierto (>= 200 px sobre suelo): Espacio dispara front_flip
	_assert_eq(player.is_ground_close_for_jump_buffer(), false, "Fase 8 Truco Contextual: aire abierto (> 96 px) no activa proximidad de suelo")
	_assert_eq(player.can_trigger_contextual_air_trick(), true, "Fase 8 Truco Contextual: can_trigger_contextual_air_trick() == true en aire libre")
	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_TRICK, "Fase 8 Truco Contextual: pulsar jump en aire libre entra en TrickState")
	_assert_eq(player.get_active_trick_name(), TrickState.TRICK_FRONT_FLIP, "Fase 8 Truco Contextual: Espacio neutral dispara front_flip")
	player.release_test_action(&"jump")

	# 2) W/↑ + Espacio en aire libre -> back_flip
	player.global_position = Vector2(0.0, -340.0)
	player.air_time_sec = 0.25
	player.coyote_timer = 0.0
	player.velocity = Vector2(560.0, -100.0)
	player.state_machine.force_transition_to(StateMachine.STATE_JUMP, {"custom_velocity": Vector2(560.0, -100.0)})
	player.set_test_up_modifier(true)
	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_TRICK, "Fase 8 Truco Contextual: JumpState admite W + Espacio para back_flip")
	_assert_eq(player.get_active_trick_name(), TrickState.TRICK_BACK_FLIP, "Fase 8 Truco Contextual: W + Espacio selecciona back_flip")
	player.release_test_action(&"jump")
	player.set_test_up_modifier(false)

	# 3) Cerca del suelo (< 96 px): prioriza jump buffer y bloquea truco contextual
	player.global_position = Vector2(0.0, -48.0)
	player.air_time_sec = 0.30
	player.coyote_timer = 0.0
	player.velocity = Vector2(520.0, 220.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	await get_tree().physics_frame
	_assert_eq(player.is_ground_close_for_jump_buffer(), true, "Fase 8 Truco Contextual: GroundProximityRay detecta suelo a 48 px (< 96 px)")
	_assert_eq(player.can_trigger_contextual_air_trick(), false, "Fase 8 Truco Contextual: bloquea truco contextual cerca del suelo")
	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_true(player.state_machine.current_state_name != StateMachine.STATE_TRICK, "Fase 8 Truco Contextual: pulsar jump a 48 px del suelo NO dispara TrickState")
	_assert_true(player.jump_buffer_timer > 0.0, "Fase 8 Truco Contextual: conserva jump_buffer_timer para salto inmediato al aterrizar")
	player.release_test_action(&"jump")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase8_zipline_hanging_and_pose() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(0.0, 240.0), Vector2(3000.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(120.0, -140.0)
	player.set_physics_process(false)
	arena.add_child(player)

	var zip_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/Zipline.tscn") as PackedScene
	var zip: Zipline = zip_packed.instantiate() as Zipline
	zip.position = Vector2(100.0, -220.0)
	zip.end_offset = Vector2(960.0, 180.0)
	arena.add_child(zip)
	await get_tree().physics_frame

	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	_assert_true(zip.try_grab_player(player), "Fase 8 Tirolesa: engancha corredor pasando referencia zipline_node")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_ZIPLINE, "Fase 8 Tirolesa: entra en ZiplineState")
	_assert_eq(player.collision_mask, 0, "Fase 8 Tirolesa: desactiva máscara de terreno mientras cuelga del cable")

	var zip_state: ZiplineState = player.state_machine.current_state as ZiplineState
	var max_anchor_err: float = 0.0
	var max_pulley_err: float = 0.0
	for _i: int in range(18):
		player._physics_process(DT)
		var cable_pt: Vector2 = zip_state.get_current_cable_world_pos()
		var expected_feet_y: float = cable_pt.y + PlayerController.ZIPLINE_HAND_OFFSET_Y
		max_anchor_err = maxf(max_anchor_err, absf(player.global_position.y - expected_feet_y))
		max_pulley_err = maxf(max_pulley_err, zip.get_pulley_world_position().distance_to(cable_pt))

	_assert_true(max_anchor_err <= 2.0, "Fase 8 Tirolesa: pies anclados exactamente a cable.y + 74 px (err=%.2f)" % max_anchor_err)
	_assert_true(max_pulley_err <= 2.0, "Fase 8 Tirolesa: polea sincronizada exactamente sobre cable_pt (err=%.2f)" % max_pulley_err)
	_assert_true(player.visual.has_valid_finite_transforms(), "Fase 8 Tirolesa: pose colgado con brazos hacia arriba sin NaN")

	# Soltar con jump restaura collision_mask == 7 y lanza a velocidad Rush
	player.enable_test_input(true)
	player.press_test_action(&"jump")
	player._physics_process(DT)
	player.release_test_action(&"jump")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_JUMP, "Fase 8 Tirolesa: jump suelta a JumpState")
	_assert_eq(player.collision_mask, 7, "Fase 8 Tirolesa: exit() restaura collision_mask == 7")
	_assert_true(absf(player.velocity.x) >= player.params.speed_rush - 1.0, "Fase 8 Tirolesa: liberación conserva velocidad Rush (864 px/s)")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase8_downhill_slope_momentum() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)

	# Rampa descendente de ~19.5° (0,0) -> (900, 320) seguida de suelo plano (900, 320) -> (2600, 320)
	var slope_body: StaticBody2D = StaticBody2D.new()
	slope_body.collision_layer = SignalBus.LAYER_TERRENO
	slope_body.collision_mask = 0
	arena.add_child(slope_body)

	var slope_col: CollisionPolygon2D = CollisionPolygon2D.new()
	slope_col.polygon = PackedVector2Array([
		Vector2(-200.0, 0.0),
		Vector2(0.0, 0.0),
		Vector2(900.0, 320.0),
		Vector2(2600.0, 320.0),
		Vector2(2600.0, 520.0),
		Vector2(-200.0, 520.0),
	])
	slope_body.add_child(slope_col)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(80.0, 28.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1) Bajada en RunState + paso por el vértice inferior hacia plano
	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_test_move_axis(1.0)
	player.set_momentum(65.0)
	player.velocity = Vector2(player.params.speed_flow, 120.0)
	player.state_machine.force_transition_to(StateMachine.STATE_RUN)

	var detected_downhill_run: bool = false
	var momentum_dropped_run: bool = false
	var prev_mom: float = player.momentum
	var peak_speed_run: float = player.velocity.x
	for _i: int in range(85):
		player._physics_process(DT)
		if player.is_on_downhill_slope():
			detected_downhill_run = true
			if player.momentum + 0.05 < prev_mom:
				momentum_dropped_run = true
			prev_mom = maxf(prev_mom, player.momentum)
			peak_speed_run = maxf(peak_speed_run, absf(player.velocity.x))

	_assert_true(detected_downhill_run, "Fase 8 Bajada Run: detecta is_on_downhill_slope() sobre rampa ~19.5°")
	_assert_eq(momentum_dropped_run, false, "Fase 8 Bajada Run: nunca pierde momentum en ningún tick cuesta abajo")
	_assert_true(player.momentum > 66.0, "Fase 8 Bajada Run: gana momentum por encima del tope plano 65 %% (actual=%.1f)" % player.momentum)
	_assert_true(player.global_position.x > 920.0, "Fase 8 Bajada Run: cruza suavemente el vértice hacia el tramo plano (x=%.1f)" % player.global_position.x)
	_assert_true(absf(player.velocity.x) >= peak_speed_run * 0.94, "Fase 8 Bajada Run: conserva velocidad ganada al cruzar vértice (vx=%.1f, peak=%.1f)" % [player.velocity.x, peak_speed_run])

	# 2) Bajada en SlideState + paso por el vértice inferior
	player.global_position = Vector2(80.0, 28.0)
	player.facing_dir = 1
	player.set_momentum(55.0)
	player.velocity = Vector2(player.params.speed_base, 120.0)
	player.was_on_downhill_slope = false
	player.slope_exit_boost_timer = 0.0
	player.state_machine.force_transition_to(StateMachine.STATE_SLIDE)
	player.press_test_action(&"slide_roll")

	var detected_downhill_slide: bool = false
	var momentum_dropped_slide: bool = false
	var slide_prev_mom: float = player.momentum
	var slide_peak_speed: float = absf(player.velocity.x)
	for _i: int in range(75):
		player._physics_process(DT)
		if player.is_on_downhill_slope():
			detected_downhill_slide = true
			if player.momentum + 0.05 < slide_prev_mom:
				momentum_dropped_slide = true
			slide_prev_mom = maxf(slide_prev_mom, player.momentum)
			slide_peak_speed = maxf(slide_peak_speed, absf(player.velocity.x))

	player.release_test_action(&"slide_roll")
	_assert_true(detected_downhill_slide, "Fase 8 Bajada Slide: detecta is_on_downhill_slope() deslizándose")
	_assert_eq(momentum_dropped_slide, false, "Fase 8 Bajada Slide: nunca pierde momentum cuesta abajo")
	_assert_true(player.momentum >= 70.0, "Fase 8 Bajada Slide: suma impulso de pendiente y flujo sostenido (actual=%.1f)" % player.momentum)
	_assert_true(slide_peak_speed >= 760.0, "Fase 8 Bajada Slide: acelera agresivamente hacia Rush (peak=%.1f)" % slide_peak_speed)
	_assert_true(absf(player.velocity.x) >= slide_peak_speed * 0.94, "Fase 8 Bajada Slide: conserva velocidad en la transición del vértice (vx=%.1f)" % player.velocity.x)

	arena.queue_free()
	await get_tree().process_frame


func _test_phase8_themed_vault_catalog_levels_and_menu() -> void:
	# 1) Catálogo completo de 22 geometrías VaultObstacle divididas en 3 conjuntos disjuntos
	var total_catalog: int = VaultObstacle.LEVEL_01_VARIANTS.size() + VaultObstacle.LEVEL_02_VARIANTS.size() + VaultObstacle.LEVEL_03_VARIANTS.size()
	_assert_eq(total_catalog, 22, "Fase 8 Catálogo Vault: 22 geometrías totales entre los 3 niveles")

	var arena: Node2D = Node2D.new()
	add_child(arena)
	var vault_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/VaultObstacle.tscn") as PackedScene
	var all_variants: Array[String] = []
	all_variants.append_array(VaultObstacle.LEVEL_01_VARIANTS)
	all_variants.append_array(VaultObstacle.LEVEL_02_VARIANTS)
	all_variants.append_array(VaultObstacle.LEVEL_03_VARIANTS)
	var all_valid_geom: bool = true
	for v_name: String in all_variants:
		var vo: VaultObstacle = vault_packed.instantiate() as VaultObstacle
		vo.visual_variant = v_name
		vo.obstacle_size = Vector2(56.0, 44.0)
		arena.add_child(vo)
		var eff: Vector2 = vo.get_effective_size()
		if eff.x < 24.0 or eff.y < 24.0:
			all_valid_geom = false
	await get_tree().process_frame
	_assert_true(all_valid_geom, "Fase 8 Catálogo Vault: todas las 22 variantes instancian con grosor >= 24 px")
	arena.queue_free()
	await get_tree().process_frame

	# 2) Exclusividad estricta de variantes entre Nivel 1, Nivel 2 y Nivel 3
	var l1_set: Dictionary = {}
	var l2_set: Dictionary = {}
	var l3_set: Dictionary = {}

	var l1: Level01DawnRooftops = (ResourceLoader.load("res://scenes/levels/Level01DawnRooftops.tscn") as PackedScene).instantiate() as Level01DawnRooftops
	add_child(l1)
	await get_tree().physics_frame
	_assert_true(l1.vault_obstacles.size() >= 20, "Fase 8 Nivel 1: contiene >= 20 VaultObstacle temáticos (actual=%d)" % l1.vault_obstacles.size())
	var l1_exclusive_ok: bool = true
	for obs: VaultObstacle in l1.vault_obstacles:
		l1_set[obs.visual_variant] = true
		if not VaultObstacle.LEVEL_01_VARIANTS.has(obs.visual_variant):
			l1_exclusive_ok = false
	_assert_true(l1_exclusive_ok, "Fase 8 Nivel 1: todos los VaultObstacle pertenecen exclusivamente a LEVEL_01_VARIANTS")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l1.queue_free()
	await get_tree().process_frame

	var l2: Level02NeonDistrict = (ResourceLoader.load("res://scenes/levels/Level02NeonDistrict.tscn") as PackedScene).instantiate() as Level02NeonDistrict
	add_child(l2)
	await get_tree().physics_frame
	_assert_true(l2.vault_obstacles.size() >= 16, "Fase 8 Nivel 2: contiene >= 16 VaultObstacle temáticos (actual=%d)" % l2.vault_obstacles.size())
	var l2_exclusive_ok: bool = true
	for obs: VaultObstacle in l2.vault_obstacles:
		l2_set[obs.visual_variant] = true
		if not VaultObstacle.LEVEL_02_VARIANTS.has(obs.visual_variant):
			l2_exclusive_ok = false
	_assert_true(l2_exclusive_ok, "Fase 8 Nivel 2: todos los VaultObstacle pertenecen exclusivamente a LEVEL_02_VARIANTS")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l2.queue_free()
	await get_tree().process_frame

	var l3: Level03SkySpire = (ResourceLoader.load("res://scenes/levels/Level03SkySpire.tscn") as PackedScene).instantiate() as Level03SkySpire
	add_child(l3)
	await get_tree().physics_frame
	_assert_true(l3.vault_obstacles.size() >= 16, "Fase 8 Nivel 3: contiene >= 16 VaultObstacle temáticos (actual=%d)" % l3.vault_obstacles.size())
	var l3_exclusive_ok: bool = true
	for obs: VaultObstacle in l3.vault_obstacles:
		l3_set[obs.visual_variant] = true
		if not VaultObstacle.LEVEL_03_VARIANTS.has(obs.visual_variant):
			l3_exclusive_ok = false
	_assert_true(l3_exclusive_ok, "Fase 8 Nivel 3: todos los VaultObstacle pertenecen exclusivamente a LEVEL_03_VARIANTS")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l3.queue_free()
	await get_tree().process_frame

	var overlap_found: bool = false
	for k1: Variant in l1_set.keys():
		if l2_set.has(k1) or l3_set.has(k1):
			overlap_found = true
	for k2: Variant in l2_set.keys():
		if l3_set.has(k2):
			overlap_found = true
	_assert_eq(overlap_found, false, "Fase 8 Exclusividad: intersección vacía de variantes VaultObstacle entre Niveles 1, 2 y 3")

	# 3) MainMenu artístico con rig real RunnerVisual2D + ScarfPhysics2D
	var mm: Control = (ResourceLoader.load("res://scenes/main/MainMenu.tscn") as PackedScene).instantiate() as Control
	add_child(mm)
	await get_tree().process_frame
	mm._process(1.0 / 60.0)
	mm._process(1.0 / 60.0)
	var hero_vis: RunnerVisual2D = mm.call("get_hero_visual") as RunnerVisual2D
	var hero_scarf: ScarfPhysics2D = mm.call("get_hero_scarf") as ScarfPhysics2D
	_assert_true(hero_vis != null and hero_vis.has_valid_finite_transforms(), "Fase 8 MainMenu: integra RunnerVisual2D real sin NaN")
	_assert_true(hero_scarf != null, "Fase 8 MainMenu: integra ScarfPhysics2D animada en vivo")
	mm.queue_free()
	await get_tree().process_frame


# --- SUITE DE FASE 9 (ATERRIZAJES/ROLL, UPDRATFAN NIVEL 3, 6 TRUCOS SIN SOMBREADO D, MENÚ IDLE Y 3 RUTAS FINALES) ---

func _test_phase9_landing_momentum_roll_and_hud_alert() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	_create_static_box(arena, Vector2(600.0, 20.0), Vector2(2800.0, 40.0), SignalBus.LAYER_TERRENO)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(100.0, -40.0)
	player.set_physics_process(false)
	arena.add_child(player)

	var hud_packed: PackedScene = ResourceLoader.load("res://scenes/main/HUD.tscn") as PackedScene
	var hud: RushHUD = hud_packed.instantiate() as RushHUD
	arena.add_child(hud)
	await get_tree().physics_frame
	hud.configure_for_level("level_01", player)

	# 1) Caída normal (200 px <= 320 px) a 672 px/s conserva momentum y velocidad horizontal sin frenazo
	player.enable_test_input(true)
	player.facing_dir = 1
	player.set_test_move_axis(1.0)
	player.global_position = Vector2(120.0, -18.0)
	player.velocity = Vector2(player.params.speed_flow, 380.0)
	player.set_momentum(62.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.fall_start_y = -200.0
	player.is_tracking_fall = true
	for _i: int in range(6):
		player._physics_process(DT)
		if player.state_machine.current_state_name == StateMachine.STATE_RUN:
			break
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_RUN, "Fase 9 Aterrizaje: caída normal (200 px) aterriza en Run")
	_assert_approx(player.hard_landing_stun_timer, 0.0, 0.001, "Fase 9 Aterrizaje: caída normal no dispara hard_landing_stun")
	_assert_true(player.momentum >= 61.5, "Fase 9 Aterrizaje: caída normal conserva 100 %% momentum (actual=%.1f)" % player.momentum)
	_assert_true(absf(player.velocity.x) >= 640.0, "Fase 9 Aterrizaje: caída normal conserva velocidad horizontal (vx=%.1f)" % player.velocity.x)

	# 2) Caída alta (420 px > 320 px) manteniendo slide_roll (sin buffer reciente) entra a Roll +20 % sin stun
	player.global_position = Vector2(360.0, -18.0)
	player.velocity = Vector2(560.0, 460.0)
	player.set_momentum(50.0)
	player.roll_buffer_timer = 0.0
	player.hard_landing_stun_timer = 0.0
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.fall_start_y = -420.0
	player.is_tracking_fall = true
	player.press_test_action(&"slide_roll")
	player._clear_test_edge_inputs()
	player.roll_buffer_timer = 0.0
	for _i: int in range(6):
		player._physics_process(DT)
		if player.state_machine.current_state_name == StateMachine.STATE_ROLL:
			break
	player.release_test_action(&"slide_roll")
	_assert_eq(player.state_machine.current_state_name, StateMachine.STATE_ROLL, "Fase 9 Roll mantenido: caída 420 px con slide_roll mantenido activa Roll")
	_assert_approx(player.hard_landing_stun_timer, 0.0, 0.001, "Fase 9 Roll mantenido: evita hard_landing_stun")
	_assert_approx(player.momentum, 70.0, 0.5, "Fase 9 Roll mantenido: otorga +20 % momentum (50 -> 70)")
	_assert_true(absf(player.velocity.x) >= 560.0, "Fase 9 Roll mantenido: conserva impulso horizontal >= pre_land_speed_x (vx=%.1f)" % player.velocity.x)

	# 3) Caída alta (420 px > 320 px) SIN slide_roll activa hard_landing_stun = 0.50 s y muestra alerta en HUD
	player.global_position = Vector2(760.0, -18.0)
	player.velocity = Vector2(560.0, 460.0)
	player.set_momentum(60.0)
	player.roll_buffer_timer = 0.0
	player.hard_landing_stun_timer = 0.0
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.fall_start_y = -420.0
	player.is_tracking_fall = true
	for _i: int in range(6):
		player._physics_process(DT)
		if player.hard_landing_stun_timer > 0.0:
			break
	_assert_approx(player.hard_landing_stun_timer, player.params.hard_landing_stun, 0.02, "Fase 9 Hard Landing: caída 420 px sin slide_roll activa stun 0.50 s")
	_assert_true(hud.get_alert_text().contains("IMPACTO FUERTE") and hud.get_alert_text().contains("RODAR"), "Fase 9 HUD Alerta: muestra aviso claro de impacto fuerte para rodar")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase9_updraft_fan_power_and_level03_audit() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)

	var fan_packed: PackedScene = ResourceLoader.load("res://scenes/obstacles/UpdraftFan.tscn") as PackedScene
	var fan: UpdraftFan = fan_packed.instantiate() as UpdraftFan
	fan.position = Vector2(0.0, 0.0)
	fan.column_size = Vector2(180.0, 740.0)
	fan.lift_acceleration = 4600.0
	fan.max_upward_speed = -980.0
	fan.set_physics_process(false)
	arena.add_child(fan)

	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -160.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	# 1) Caída rápida (+520 px/s) entrando al UpdraftFan invierte a < -400 px/s en < 0.55 s y recarga Air Dash
	player.enable_test_input(true)
	player.air_dash_charges = 0
	player.velocity = Vector2(480.0, 520.0)
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	var start_y: float = player.global_position.y
	var reached_target_vy: bool = false
	var time_to_invert: float = 99.0
	for step_i: int in range(32):
		fan.apply_updraft_to_player(player, DT)
		player._physics_process(DT)
		if not reached_target_vy and player.velocity.y < -400.0:
			reached_target_vy = true
			time_to_invert = float(step_i + 1) * DT
	_assert_true(reached_target_vy and time_to_invert < 0.55, "Fase 9 UpdraftFan: invierte caída +520 a < -400 px/s en < 0.55 s (t=%.2f s, vy=%.1f)" % [time_to_invert, player.velocity.y])
	_assert_eq(player.air_dash_charges, 1, "Fase 9 UpdraftFan: recarga air_dash_charges = 1 al entrar")
	_assert_true(player.global_position.y < start_y - 120.0, "Fase 9 UpdraftFan: eleva sobradamente al corredor (dy=%.1f)" % (start_y - player.global_position.y))

	arena.queue_free()
	await get_tree().process_frame

	# 2) Auditoría de TODOS los UpdraftFan de Level03SkySpire
	var l3: Level03SkySpire = (ResourceLoader.load("res://scenes/levels/Level03SkySpire.tscn") as PackedScene).instantiate() as Level03SkySpire
	add_child(l3)
	await get_tree().physics_frame
	_assert_true(l3.updraft_fans.size() >= 4, "Fase 9 Nivel 3 UpdraftFan: contiene >= 4 extractores calibrados (actual=%d)" % l3.updraft_fans.size())
	var all_fans_calibrated: bool = true
	for f: UpdraftFan in l3.updraft_fans:
		if f.column_size.x < 150.0 or f.lift_acceleration < 4000.0:
			all_fans_calibrated = false
	_assert_true(all_fans_calibrated, "Fase 9 Nivel 3 UpdraftFan: todos cumplen column_size.x >= 150 y lift_acceleration >= 4000")
	GameManager.stop_run()
	GhostManager.stop_recording()
	AudioManager.reset_impact_muffle()
	l3.queue_free()
	await get_tree().process_frame


func _test_phase9_six_aerial_tricks_no_d_shadowing() -> void:
	const DT: float = 1.0 / 60.0
	var arena: Node2D = Node2D.new()
	add_child(arena)
	var player_packed: PackedScene = ResourceLoader.load("res://scenes/player/Player.tscn") as PackedScene
	var player: PlayerController = player_packed.instantiate() as PlayerController
	player.position = Vector2(0.0, -400.0)
	player.set_physics_process(false)
	arena.add_child(player)
	await get_tree().physics_frame

	player.enable_test_input(true)
	player.facing_dir = 1

	# Helper local inline: probar cada uno de los 6 trucos manteniendo D (move_right) pulsado
	var cases: Array[Dictionary] = [
		{"name": TrickState.TRICK_FRONT_FLIP, "up": false, "slide": false, "opp": false, "label": "D + trick -> front_flip"},
		{"name": TrickState.TRICK_BACK_FLIP, "up": true, "slide": false, "opp": false, "label": "D + W + trick -> back_flip"},
		{"name": TrickState.TRICK_CORK_TWIST, "up": false, "slide": true, "opp": false, "label": "D + Ctrl/S + trick -> cork_twist"},
		{"name": TrickState.TRICK_SUPERMAN_GRAB, "up": true, "slide": false, "opp": true, "label": "D + W + A + trick -> superman_grab"},
		{"name": TrickState.TRICK_SIDE_WEBSTER, "up": false, "slide": true, "opp": true, "label": "D + Ctrl/S + A + trick -> side_webster"},
		{"name": TrickState.TRICK_AERIAL_STAR, "up": true, "slide": true, "opp": false, "label": "D + W + Ctrl/S + trick -> aerial_star"},
	]

	for c_dict: Dictionary in cases:
		player.global_position = Vector2(0.0, -400.0)
		player.velocity = Vector2(580.0, -140.0)
		player.last_trick_name = ""
		player.state_machine.force_transition_to(StateMachine.STATE_FALL)
		player.set_test_move_axis(1.0)
		player.press_test_action(&"move_right")
		player.set_test_up_modifier(bool(c_dict["up"]))
		if bool(c_dict["slide"]):
			player.press_test_action(&"slide_roll")
		else:
			player.release_test_action(&"slide_roll")
		if bool(c_dict["opp"]):
			player.press_test_action(&"move_left")
		else:
			player.release_test_action(&"move_left")
		player.press_test_action(&"trick")
		player._physics_process(DT)
		_assert_eq(player.get_active_trick_name(), str(c_dict["name"]), "Fase 9 Trucos: %s (sin sombreado por D)" % str(c_dict["label"]))
		player.release_test_action(&"trick")
		player.release_test_action(&"slide_roll")
		player.release_test_action(&"move_left")
		player.set_test_up_modifier(false)

	# Auto-variación con Espacio contextual tras completar front_flip
	player.global_position = Vector2(0.0, -400.0)
	player.velocity = Vector2(580.0, -140.0)
	player.air_time_sec = 0.25
	player.coyote_timer = 0.0
	player.last_trick_name = TrickState.TRICK_FRONT_FLIP
	player.state_machine.force_transition_to(StateMachine.STATE_FALL)
	player.press_test_action(&"jump")
	player._physics_process(DT)
	_assert_eq(player.get_active_trick_name(), TrickState.TRICK_SUPERMAN_GRAB, "Fase 9 Trucos: Espacio contextual auto-varía tras front_flip a superman_grab")
	player.release_test_action(&"jump")

	# Verificar 6 animaciones distintas sin NaN en RunnerVisual2D
	var pose_keys: Array[String] = []
	for t_id: String in TrickState.ALL_TRICKS:
		for step_i: int in range(10):
			player.visual.update_animation(StateMachine.STATE_TRICK, Vector2(680.0, -80.0), 82.0, 2, 1, float(step_i) * DT, false, DT, t_id)
		var sig: Dictionary = player.visual.get_pose_signature()
		var key_str: String = "%.1f|%.1f|%.1f|%.1f" % [
			float(sig["torso_rot"]),
			float(sig["arm_f"]),
			float(sig["leg_f"]),
			float(sig["leg_b"]),
		]
		if not pose_keys.has(key_str):
			pose_keys.append(key_str)
	_assert_true(player.visual.has_valid_finite_transforms(), "Fase 9 Visual: 6 animaciones de truco sin NaN")
	_assert_eq(pose_keys.size(), 6, "Fase 9 Visual: los 6 trucos aéreos producen 6 poses diferenciadas (actual=%d)" % pose_keys.size())

	# Verificar nombres legibles en HUD
	var hud: RushHUD = (ResourceLoader.load("res://scenes/main/HUD.tscn") as PackedScene).instantiate() as RushHUD
	arena.add_child(hud)
	await get_tree().process_frame
	SignalBus.combo_changed.emit(3, TrickState.TRICK_AERIAL_STAR)
	_assert_eq(hud.get_trick_text(), "ESTRELLA 360°", "Fase 9 HUD: muestra 'ESTRELLA 360°' para aerial_star")
	SignalBus.combo_changed.emit(4, TrickState.TRICK_SUPERMAN_GRAB)
	_assert_eq(hud.get_trick_text(), "SUPERMAN", "Fase 9 HUD: muestra 'SUPERMAN' para superman_grab")
	SignalBus.combo_changed.emit(5, TrickState.TRICK_SIDE_WEBSTER)
	_assert_eq(hud.get_trick_text(), "WEBSTER", "Fase 9 HUD: muestra 'WEBSTER' para side_webster")

	arena.queue_free()
	await get_tree().process_frame


func _test_phase9_main_menu_idle_hero() -> void:
	var mm: Control = (ResourceLoader.load("res://scenes/main/MainMenu.tscn") as PackedScene).instantiate() as Control
	add_child(mm)
	await get_tree().process_frame
	var hero_vis: RunnerVisual2D = mm.call("get_hero_visual") as RunnerVisual2D
	var hero_scarf: ScarfPhysics2D = mm.call("get_hero_scarf") as ScarfPhysics2D
	_assert_true(hero_vis != null and hero_vis.is_menu_idle_pose(), "Fase 9 MainMenu: protagonista configurado en pose quieta IdleMenu")
	var phase_before: float = hero_vis.get_run_cycle_phase()
	for _i: int in range(30):
		mm._process(1.0 / 60.0)
	_assert_approx(hero_vis.get_run_cycle_phase(), phase_before, 0.0001, "Fase 9 MainMenu: fase de carrera congelada tras 30 frames (sin correr en el sitio)")
	_assert_true(hero_vis.has_valid_finite_transforms(), "Fase 9 MainMenu: pose IdleMenu mantiene transformaciones finitas")
	_assert_true(hero_scarf != null and hero_scarf.has_valid_finite_points(), "Fase 9 MainMenu: ScarfPhysics2D sigue ondeando suavemente sin NaN")
	mm.queue_free()
	await get_tree().process_frame


func _test_phase9_controls_overlay_and_multi_route_finishes() -> void:
	# 1) ControlsOverlay documenta los 6 trucos y la mecánica de rodar en caídas altas
	var overlay: ControlsOverlay = (ResourceLoader.load("res://scenes/main/ControlsOverlay.tscn") as PackedScene).instantiate() as ControlsOverlay
	add_child(overlay)
	await get_tree().process_frame
	overlay.refresh_bindings()
	var full_txt: String = overlay.get_all_overlay_text()
	_assert_true(
		full_txt.contains("front_flip")
		and full_txt.contains("back_flip")
		and full_txt.contains("cork_twist")
		and full_txt.contains("superman_grab")
		and full_txt.contains("side_webster")
		and full_txt.contains("aerial_star"),
		"Fase 9 ControlsOverlay: lista explícitamente los 6 trucos aéreos"
	)
	_assert_true(full_txt.contains("Rodar") and full_txt.contains("+20 %"), "Fase 9 ControlsOverlay: documenta rodar en caídas altas (+20 % momentum)")
	overlay.queue_free()
	await get_tree().process_frame

	# 2) Validación de las 3 rutas finales (alta/media/baja) en Niveles 1, 2 y 3 + propagación a LevelResultsScreen
	var level_specs: Array[Dictionary] = [
		{"scene": "res://scenes/levels/Level01DawnRooftops.tscn", "tag": "Nivel 1", "high_y": 620.0, "mid_y": 788.0, "low_y": 956.0},
		{"scene": "res://scenes/levels/Level02NeonDistrict.tscn", "tag": "Nivel 2", "high_y": 80.0, "mid_y": 330.0, "low_y": 540.0},
		{"scene": "res://scenes/levels/Level03SkySpire.tscn", "tag": "Nivel 3", "high_y": -460.0, "mid_y": -180.0, "low_y": 80.0},
	]
	SaveManager.set_custom_save_path_for_tests(ISOLATED_TEST_DIR.path_join("rush_phase9_routes.json"))

	for spec: Dictionary in level_specs:
		var lvl: LevelBase = (ResourceLoader.load(str(spec["scene"])) as PackedScene).instantiate() as LevelBase
		add_child(lvl)
		await get_tree().physics_frame

		var tag: String = str(spec["tag"])
		var beacon: FinishBeacon = lvl.finish_beacon
		_assert_true(beacon != null and beacon.beacon_height >= 500.0, "Fase 9 %s: FinishBeacon multi-nivel cubre las 3 alturas (>= 500 px)" % tag)
		_assert_eq(beacon.classify_finish_route(float(spec["high_y"])), FinishBeacon.ROUTE_HIGH, "Fase 9 %s: clasifica acceso superior como 'Ruta alta'" % tag)
		_assert_eq(beacon.classify_finish_route(float(spec["mid_y"])), FinishBeacon.ROUTE_MID, "Fase 9 %s: clasifica acceso central como 'Ruta media'" % tag)
		_assert_eq(beacon.classify_finish_route(float(spec["low_y"])), FinishBeacon.ROUTE_LOW, "Fase 9 %s: clasifica acceso inferior como 'Ruta baja'" % tag)

		# Disparar llegada por Ruta alta y comprobar propagación a summary y LevelResultsScreen
		lvl.player.global_position = Vector2(beacon.global_position.x, float(spec["high_y"]))
		_assert_true(beacon.trigger_finish(lvl.player), "Fase 9 %s: FinishBeacon registra llegada por Ruta alta" % tag)
		var comp_summary: Dictionary = lvl.get_last_completion_summary()
		_assert_eq(str(comp_summary.get("finish_route", "")), FinishBeacon.ROUTE_HIGH, "Fase 9 %s: summary['finish_route'] == 'Ruta alta'" % tag)
		_assert_true(lvl.results_screen.get_finish_route_text().contains(FinishBeacon.ROUTE_HIGH), "Fase 9 %s: LevelResultsScreen muestra 'Ruta final: Ruta alta'" % tag)

		lvl.results_screen.hide_results()
		get_tree().paused = false
		GameManager.stop_run()
		GhostManager.stop_recording()
		AudioManager.reset_impact_muffle()
		lvl.queue_free()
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
	AudioManager.stop_all_audio(true)
	AudioManager.sync_volumes_from_save()
	AudioManager.reset_impact_muffle()
