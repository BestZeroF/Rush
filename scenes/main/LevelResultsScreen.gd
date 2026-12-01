class_name LevelResultsScreen
extends CanvasLayer

## Pantalla de resultados al cruzar FinishBeacon (process_mode = PROCESS_MODE_ALWAYS, grupo ui_level_results).
## Muestra tiempo final, medalla, rango de estilo (S/A/B/C), muertes, combo máximo y aviso de marca/fantasma.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main/MainMenu.tscn"
const LEVEL_SELECT_SCENE_PATH: String = "res://scenes/main/LevelSelect.tscn"

var _is_visible: bool = false
var _last_summary: Dictionary = {}
var _pending_style_grade: String = "C"
var _pending_max_combo: int = 1
var _pending_ghost_saved: bool = false
var _pending_finish_route: String = FinishBeacon.ROUTE_MID

var _backdrop: ColorRect = null
var _level_name_label: Label = null
var _time_label: Label = null
var _medal_label: Label = null
var _style_label: Label = null
var _route_label: Label = null
var _stats_label: Label = null
var _record_banner: Label = null

var _btn_retry: Button = null
var _btn_level_select: Button = null
var _btn_main_menu: Button = null


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(UIKit.GRUPO_RESULTADOS)
	_build_ui()
	_wire_focus()
	_connect_signals()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if not SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.connect(_on_level_completed)
	if not SignalBus.level_quick_restarted.is_connected(_on_quick_restarted):
		SignalBus.level_quick_restarted.connect(_on_quick_restarted)


func _disconnect_signals() -> void:
	if SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.disconnect(_on_level_completed)
	if SignalBus.level_quick_restarted.is_connected(_on_quick_restarted):
		SignalBus.level_quick_restarted.disconnect(_on_quick_restarted)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_visible:
		return
	if event.is_action_pressed(&"quick_restart"):
		_on_retry_pressed()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "ResultsBackdrop"
	_backdrop.color = Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.84)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	add_child(_backdrop)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ResultsPanel"
	panel.position = Vector2(310.0, 96.0)
	panel.size = Vector2(660.0, 528.0)
	panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE, UIKit.COLOR_CYAN, 2, 8, 32, 26)
	)
	_backdrop.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)

	vbox.add_child(UIKit.create_label("CIRCUITO COMPLETADO", 14, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))

	_level_name_label = UIKit.create_label("Nivel 1: azoteas del alba", 28, UIKit.COLOR_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_level_name_label.name = "ResultsLevelName"
	vbox.add_child(_level_name_label)

	_time_label = UIKit.create_label("00:00.000", 52, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_time_label.name = "ResultsFinalTime"
	vbox.add_child(_time_label)

	var badges_row: HBoxContainer = HBoxContainer.new()
	badges_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badges_row.add_theme_constant_override("separation", 36)
	vbox.add_child(badges_row)

	var medal_box: VBoxContainer = VBoxContainer.new()
	medal_box.add_child(UIKit.create_label("MEDALLA", 12, UIKit.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_medal_label = UIKit.create_label("Sin medalla", 24, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_medal_label.name = "ResultsMedalLabel"
	medal_box.add_child(_medal_label)
	badges_row.add_child(medal_box)

	var style_box: VBoxContainer = VBoxContainer.new()
	style_box.add_child(UIKit.create_label("ESTILO", 12, UIKit.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_style_label = UIKit.create_label("C", 34, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_style_label.name = "ResultsStyleLabel"
	style_box.add_child(_style_label)
	badges_row.add_child(style_box)

	_route_label = UIKit.create_label("Ruta final: Ruta media", 16, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	_route_label.name = "ResultsFinishRouteLabel"
	vbox.add_child(_route_label)

	_stats_label = UIKit.create_label("Muertes: 0  ·  Combo máximo: x1", 17, UIKit.COLOR_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_stats_label.name = "ResultsStatsLabel"
	vbox.add_child(_stats_label)

	_record_banner = UIKit.create_label("", 15, Color("#00E676"), HORIZONTAL_ALIGNMENT_CENTER)
	_record_banner.name = "ResultsRecordBanner"
	vbox.add_child(_record_banner)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	_btn_retry = Button.new()
	_btn_retry.name = "RetryLevelButton"
	_btn_retry.text = "REPETIR NIVEL (R)"
	_btn_retry.custom_minimum_size = Vector2(0.0, 46.0)
	UIKit.style_button(_btn_retry, UIKit.COLOR_CYAN, true)
	_btn_retry.pressed.connect(_on_retry_pressed)
	vbox.add_child(_btn_retry)

	var bottom_btns: HBoxContainer = HBoxContainer.new()
	bottom_btns.add_theme_constant_override("separation", 14)
	vbox.add_child(bottom_btns)

	_btn_level_select = Button.new()
	_btn_level_select.name = "ResultsLevelSelectButton"
	_btn_level_select.text = "SELECTOR DE NIVEL"
	_btn_level_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_level_select.custom_minimum_size = Vector2(0.0, 44.0)
	UIKit.style_button(_btn_level_select, UIKit.COLOR_AMBER, false)
	_btn_level_select.pressed.connect(_on_level_select_pressed)
	bottom_btns.add_child(_btn_level_select)

	_btn_main_menu = Button.new()
	_btn_main_menu.name = "ResultsMainMenuButton"
	_btn_main_menu.text = "MENÚ PRINCIPAL"
	_btn_main_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_main_menu.custom_minimum_size = Vector2(0.0, 44.0)
	UIKit.style_button(_btn_main_menu, UIKit.COLOR_WHITE, false)
	_btn_main_menu.pressed.connect(_on_main_menu_pressed)
	bottom_btns.add_child(_btn_main_menu)


func _wire_focus() -> void:
	_btn_retry.focus_neighbor_bottom = _btn_level_select.get_path()
	_btn_level_select.focus_neighbor_top = _btn_retry.get_path()
	_btn_level_select.focus_neighbor_right = _btn_main_menu.get_path()
	_btn_main_menu.focus_neighbor_top = _btn_retry.get_path()
	_btn_main_menu.focus_neighbor_left = _btn_level_select.get_path()


func prepare_run_metrics(
	style_grade: String,
	max_combo: int,
	ghost_saved: bool,
	finish_route: String = FinishBeacon.ROUTE_MID
) -> void:
	_pending_style_grade = style_grade
	_pending_max_combo = maxi(max_combo, 1)
	_pending_ghost_saved = ghost_saved
	_pending_finish_route = finish_route if not finish_route.is_empty() else FinishBeacon.ROUTE_MID


func update_ghost_saved_flag(ghost_saved: bool) -> void:
	_pending_ghost_saved = ghost_saved
	if _is_visible:
		_last_summary["ghost_saved"] = ghost_saved
		_refresh_record_banner()


func _on_level_completed(summary: Dictionary) -> void:
	show_results(summary)


func show_results(summary: Dictionary) -> void:
	var enriched: Dictionary = summary.duplicate(true)
	if not enriched.has("style_grade"):
		enriched["style_grade"] = _pending_style_grade
	if not enriched.has("max_combo"):
		enriched["max_combo"] = _pending_max_combo
	if not enriched.has("ghost_saved"):
		enriched["ghost_saved"] = _pending_ghost_saved
	if not enriched.has("finish_route") or str(enriched.get("finish_route", "")).is_empty():
		enriched["finish_route"] = _pending_finish_route

	_last_summary = enriched
	_is_visible = true

	var level_id: String = str(enriched.get("level_id", ""))
	var cfg: LevelConfig = LevelDatabase.get_level(level_id)
	if _level_name_label != null:
		_level_name_label.text = cfg.display_name if cfg != null else level_id

	var final_time: float = float(enriched.get("time_sec", 0.0))
	if _time_label != null:
		_time_label.text = UIKit.format_time_ms(final_time)

	var medal: String = str(enriched.get("medal", MedalThresholds.MEDAL_NONE))
	if _medal_label != null:
		_medal_label.text = medal
		_medal_label.add_theme_color_override("font_color", _get_medal_color(medal))

	var style_grade: String = str(enriched.get("style_grade", "C"))
	if _style_label != null:
		_style_label.text = style_grade
		_style_label.add_theme_color_override("font_color", _get_style_color(style_grade))

	var finish_route: String = str(enriched.get("finish_route", FinishBeacon.ROUTE_MID))
	if _route_label != null:
		_route_label.text = "Ruta final: %s" % finish_route
		var route_col: Color = UIKit.COLOR_CYAN
		if finish_route == FinishBeacon.ROUTE_LOW:
			route_col = UIKit.COLOR_AMBER
		elif finish_route == FinishBeacon.ROUTE_MID:
			route_col = UIKit.COLOR_WHITE
		_route_label.add_theme_color_override("font_color", route_col)

	var deaths: int = int(enriched.get("deaths", 0))
	var max_combo: int = int(enriched.get("max_combo", 1))
	if _stats_label != null:
		_stats_label.text = "Muertes: %d  ·  Combo máximo: x%d" % [deaths, max_combo]

	_refresh_record_banner()

	if _backdrop != null:
		_backdrop.visible = true
	get_tree().paused = true
	if _btn_retry != null:
		_btn_retry.grab_focus()


func _refresh_record_banner() -> void:
	if _record_banner == null:
		return
	var is_new_best: bool = bool(_last_summary.get("is_new_best", false))
	var ghost_saved: bool = bool(_last_summary.get("ghost_saved", false))
	if is_new_best and ghost_saved:
		_record_banner.text = "¡NUEVA MARCA PERSONAL! Fantasma guardado."
	elif is_new_best:
		_record_banner.text = "¡NUEVA MARCA PERSONAL REGISTRADA!"
	elif ghost_saved:
		_record_banner.text = "Fantasma de carrera guardado."
	else:
		_record_banner.text = ""


func _get_medal_color(medal: String) -> Color:
	if medal == MedalThresholds.MEDAL_PLATINUM:
		return UIKit.COLOR_CYAN
	if medal == MedalThresholds.MEDAL_GOLD:
		return UIKit.COLOR_AMBER
	if medal == MedalThresholds.MEDAL_SILVER:
		return Color("#CBD5E1")
	if medal == MedalThresholds.MEDAL_BRONZE:
		return Color("#D97706")
	return UIKit.COLOR_MUTED


func _get_style_color(grade: String) -> Color:
	if grade == "S":
		return UIKit.COLOR_CYAN
	if grade == "A":
		return UIKit.COLOR_AMBER
	if grade == "B":
		return UIKit.COLOR_GLASS_BLUE
	return UIKit.COLOR_MUTED


func hide_results() -> void:
	_is_visible = false
	if _backdrop != null:
		_backdrop.visible = false
	get_tree().paused = false


func is_results_visible() -> bool:
	return _is_visible


func get_last_summary() -> Dictionary:
	return _last_summary.duplicate(true)


func get_finish_route_text() -> String:
	return _route_label.text if _route_label != null else ""


func _on_retry_pressed() -> void:
	hide_results()
	GameManager.trigger_quick_restart()


func _on_level_select_pressed() -> void:
	hide_results()
	GameManager.stop_run()
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE_PATH)


func _on_main_menu_pressed() -> void:
	hide_results()
	GameManager.stop_run()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func _on_quick_restarted(_level_id: String) -> void:
	if _is_visible:
		hide_results()
