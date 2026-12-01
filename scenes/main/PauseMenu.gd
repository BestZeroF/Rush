class_name PauseMenu
extends CanvasLayer

## Menú de pausa en partida (process_mode = PROCESS_MODE_ALWAYS, grupo ui_pause_menu).
## Se abre/cierra con la acción pause (KEY_ESCAPE) solo si no está abierta LevelResultsScreen.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main/MainMenu.tscn"
const LEVEL_SELECT_SCENE_PATH: String = "res://scenes/main/LevelSelect.tscn"
const CONTROLS_OVERLAY_SCENE_PATH: String = "res://scenes/main/ControlsOverlay.tscn"

var _is_open: bool = false
var _results_screen_active: bool = false

var _backdrop: ColorRect = null
var _main_buttons_box: VBoxContainer = null
var _options_box: VBoxContainer = null

var _btn_resume: Button = null
var _btn_quick_restart: Button = null
var _btn_controls: Button = null
var _btn_options: Button = null
var _btn_level_select: Button = null
var _btn_main_menu: Button = null
var _btn_options_back: Button = null
var _controls_overlay: ControlsOverlay = null

var _shake_toggle: CheckButton = null
var _volume_sliders: Dictionary = {}
var _volume_labels: Dictionary = {}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(UIKit.GRUPO_PAUSA)
	_build_ui()
	_wire_focus()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if not SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.connect(_on_level_completed)
	if not SignalBus.level_quick_restarted.is_connected(_on_run_reset):
		SignalBus.level_quick_restarted.connect(_on_run_reset)
	if not SignalBus.level_started.is_connected(_on_run_reset):
		SignalBus.level_started.connect(_on_run_reset)


func _disconnect_signals() -> void:
	if SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.disconnect(_on_level_completed)
	if SignalBus.level_quick_restarted.is_connected(_on_run_reset):
		SignalBus.level_quick_restarted.disconnect(_on_run_reset)
	if SignalBus.level_started.is_connected(_on_run_reset):
		SignalBus.level_started.disconnect(_on_run_reset)


func _unhandled_input(event: InputEvent) -> void:
	if _results_screen_active:
		return
	if _controls_overlay != null and _controls_overlay.is_open():
		return

	if event.is_action_pressed(&"pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	if _is_open and event.is_action_pressed(&"quick_restart"):
		_on_quick_restart_pressed()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "PauseBackdrop"
	_backdrop.color = Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.78)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	add_child(_backdrop)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PausePanel"
	panel.position = Vector2(390.0, 96.0)
	panel.size = Vector2(500.0, 528.0)
	panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE, UIKit.COLOR_CYAN, 2, 8, 28, 24)
	)
	_backdrop.add_child(panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	panel.add_child(root_vbox)

	root_vbox.add_child(UIKit.create_label("PAUSA", 34, UIKit.COLOR_WHITE, HORIZONTAL_ALIGNMENT_CENTER))

	_main_buttons_box = VBoxContainer.new()
	_main_buttons_box.name = "PauseMainButtons"
	_main_buttons_box.add_theme_constant_override("separation", 10)
	root_vbox.add_child(_main_buttons_box)

	_btn_resume = Button.new()
	_btn_resume.name = "ResumeButton"
	_btn_resume.text = "REANUDAR"
	_btn_resume.custom_minimum_size = Vector2(0.0, 44.0)
	UIKit.style_button(_btn_resume, UIKit.COLOR_CYAN, true)
	_btn_resume.pressed.connect(close_pause)
	_main_buttons_box.add_child(_btn_resume)

	_btn_quick_restart = Button.new()
	_btn_quick_restart.name = "QuickRestartButton"
	_btn_quick_restart.text = "REINICIO RÁPIDO (R)"
	_btn_quick_restart.custom_minimum_size = Vector2(0.0, 42.0)
	UIKit.style_button(_btn_quick_restart, UIKit.COLOR_AMBER, false)
	_btn_quick_restart.pressed.connect(_on_quick_restart_pressed)
	_main_buttons_box.add_child(_btn_quick_restart)

	_btn_controls = Button.new()
	_btn_controls.name = "PauseControlsButton"
	_btn_controls.text = "CONTROLES"
	_btn_controls.custom_minimum_size = Vector2(0.0, 42.0)
	UIKit.style_button(_btn_controls, UIKit.COLOR_CYAN, false)
	_btn_controls.pressed.connect(open_controls_overlay)
	_main_buttons_box.add_child(_btn_controls)

	_btn_options = Button.new()
	_btn_options.name = "PauseOptionsButton"
	_btn_options.text = "OPCIONES"
	_btn_options.custom_minimum_size = Vector2(0.0, 42.0)
	UIKit.style_button(_btn_options, UIKit.COLOR_GLASS_BLUE, false)
	_btn_options.pressed.connect(_open_compact_options)
	_main_buttons_box.add_child(_btn_options)

	_btn_level_select = Button.new()
	_btn_level_select.name = "PauseLevelSelectButton"
	_btn_level_select.text = "SELECTOR DE NIVEL"
	_btn_level_select.custom_minimum_size = Vector2(0.0, 44.0)
	UIKit.style_button(_btn_level_select, UIKit.COLOR_WHITE, false)
	_btn_level_select.pressed.connect(_on_level_select_pressed)
	_main_buttons_box.add_child(_btn_level_select)

	_btn_main_menu = Button.new()
	_btn_main_menu.name = "PauseMainMenuButton"
	_btn_main_menu.text = "MENÚ PRINCIPAL"
	_btn_main_menu.custom_minimum_size = Vector2(0.0, 44.0)
	UIKit.style_button(_btn_main_menu, UIKit.COLOR_RUSH_RED, false)
	_btn_main_menu.pressed.connect(_on_main_menu_pressed)
	_main_buttons_box.add_child(_btn_main_menu)

	# Panel compacto de Opciones (screen shake + 4 sliders de audio)
	_options_box = VBoxContainer.new()
	_options_box.name = "PauseOptionsBox"
	_options_box.visible = false
	_options_box.add_theme_constant_override("separation", 12)
	root_vbox.add_child(_options_box)

	_shake_toggle = CheckButton.new()
	_shake_toggle.name = "PauseShakeToggle"
	_shake_toggle.text = "Sacudida de cámara (Screen Shake)"
	_shake_toggle.add_theme_color_override("font_color", UIKit.COLOR_WHITE)
	_shake_toggle.add_theme_font_size_override("font_size", 15)
	_shake_toggle.toggled.connect(_on_shake_toggled)
	_options_box.add_child(_shake_toggle)

	for bus_name: String in SaveManager.AUDIO_BUS_NAMES:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_options_box.add_child(row)

		var lbl: Label = UIKit.create_label(bus_name, 14, UIKit.COLOR_WHITE)
		lbl.custom_minimum_size = Vector2(88.0, 0.0)
		row.add_child(lbl)

		var slider: HSlider = HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(_on_bus_slider_changed.bind(bus_name))
		row.add_child(slider)
		_volume_sliders[bus_name] = slider

		var pct: Label = UIKit.create_label("100%", 14, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
		pct.custom_minimum_size = Vector2(48.0, 0.0)
		row.add_child(pct)
		_volume_labels[bus_name] = pct

	_btn_options_back = Button.new()
	_btn_options_back.name = "PauseOptionsBackButton"
	_btn_options_back.text = "VOLVER A PAUSA"
	_btn_options_back.custom_minimum_size = Vector2(0.0, 42.0)
	UIKit.style_button(_btn_options_back, UIKit.COLOR_CYAN, true)
	_btn_options_back.pressed.connect(_close_compact_options)
	_options_box.add_child(_btn_options_back)

	var controls_packed: PackedScene = ResourceLoader.load(CONTROLS_OVERLAY_SCENE_PATH) as PackedScene
	if controls_packed != null:
		_controls_overlay = controls_packed.instantiate() as ControlsOverlay
		if _controls_overlay != null:
			add_child(_controls_overlay)
			_controls_overlay.overlay_closed.connect(_on_controls_overlay_closed)


func _wire_focus() -> void:
	var btns: Array[Button] = [_btn_resume, _btn_quick_restart, _btn_controls, _btn_options, _btn_level_select, _btn_main_menu]
	for idx: int in range(btns.size()):
		var prev_b: Button = btns[(idx - 1 + btns.size()) % btns.size()]
		var next_b: Button = btns[(idx + 1) % btns.size()]
		btns[idx].focus_neighbor_top = prev_b.get_path()
		btns[idx].focus_neighbor_bottom = next_b.get_path()


func _refresh_compact_options() -> void:
	if _shake_toggle != null:
		_shake_toggle.set_pressed_no_signal(SaveManager.is_screen_shake_enabled())
	for bus_name: String in SaveManager.AUDIO_BUS_NAMES:
		var val: float = SaveManager.get_bus_volume(bus_name)
		if _volume_sliders.has(bus_name):
			(_volume_sliders[bus_name] as HSlider).set_value_no_signal(val)
		if _volume_labels.has(bus_name):
			(_volume_labels[bus_name] as Label).text = "%d%%" % int(round(val * 100.0))


func open_pause() -> void:
	if _results_screen_active or _is_open:
		return
	_is_open = true
	if _backdrop != null:
		_backdrop.visible = true
	if _main_buttons_box != null:
		_main_buttons_box.visible = true
	if _options_box != null:
		_options_box.visible = false
	get_tree().paused = true
	if _btn_resume != null:
		_btn_resume.grab_focus()


func close_pause() -> void:
	if _controls_overlay != null and _controls_overlay.is_open():
		_controls_overlay.close_overlay()
	if not _is_open:
		return
	_is_open = false
	if _backdrop != null:
		_backdrop.visible = false
	get_tree().paused = false


func open_controls_overlay() -> void:
	if _controls_overlay != null:
		_controls_overlay.open_overlay(false)


func get_controls_overlay() -> ControlsOverlay:
	return _controls_overlay


func _on_controls_overlay_closed() -> void:
	if _is_open and _btn_controls != null:
		_btn_controls.grab_focus()


func toggle_pause() -> void:
	if _is_open:
		close_pause()
	else:
		open_pause()


func is_pause_open() -> bool:
	return _is_open


func set_results_screen_active(active: bool) -> void:
	_results_screen_active = active
	if active and _controls_overlay != null and _controls_overlay.is_open():
		_controls_overlay.close_overlay()
	if active and _is_open:
		_is_open = false
		if _backdrop != null:
			_backdrop.visible = false


func _open_compact_options() -> void:
	_refresh_compact_options()
	if _main_buttons_box != null:
		_main_buttons_box.visible = false
	if _options_box != null:
		_options_box.visible = true
	if _shake_toggle != null:
		_shake_toggle.grab_focus()


func _close_compact_options() -> void:
	if _options_box != null:
		_options_box.visible = false
	if _main_buttons_box != null:
		_main_buttons_box.visible = true
	if _btn_options != null:
		_btn_options.grab_focus()


func _on_shake_toggled(enabled: bool) -> void:
	SaveManager.set_screen_shake_enabled(enabled, true)


func _on_bus_slider_changed(value: float, bus_name: String) -> void:
	AudioManager.set_bus_volume_linear(bus_name, value, true)
	if _volume_labels.has(bus_name):
		(_volume_labels[bus_name] as Label).text = "%d%%" % int(round(value * 100.0))


func _on_quick_restart_pressed() -> void:
	close_pause()
	GameManager.trigger_quick_restart()


func _on_level_select_pressed() -> void:
	close_pause()
	GameManager.stop_run()
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE_PATH)


func _on_main_menu_pressed() -> void:
	close_pause()
	GameManager.stop_run()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_level_completed(_summary: Dictionary) -> void:
	set_results_screen_active(true)


func _on_run_reset(_level_id: String) -> void:
	_results_screen_active = false
	if _is_open:
		close_pause()
