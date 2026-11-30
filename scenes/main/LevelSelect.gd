extends Control

## Selector de niveles de Rush: lee los 3 circuitos desde LevelDatabase y las mejores marcas
## desde SaveManager, validando con ResourceLoader.exists() antes de lanzar cada escena.

const MAIN_MENU_SCENE_PATH: String = "res://scenes/main/MainMenu.tscn"

var _btn_back: Button = null
var _notice_panel: PanelContainer = null
var _notice_label: Label = null
var _cards_container: HBoxContainer = null
var _run_buttons: Array[Button] = []
var _level_configs: Array[LevelConfig] = []


func _ready() -> void:
	GameManager.stop_run()
	_build_backdrop()
	_build_layout()
	_populate_level_cards()
	_wire_focus_navigation()
	if not _run_buttons.is_empty():
		_run_buttons[0].grab_focus()
	elif _btn_back != null:
		_btn_back.grab_focus()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _build_backdrop() -> void:
	var bg: ColorRect = ColorRect.new()
	bg.name = "BackgroundRect"
	bg.color = UIKit.COLOR_BG_DARK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var grad: TextureRect = TextureRect.new()
	grad.name = "BackdropGradient"
	grad.texture = UIKit.create_vertical_gradient_texture(
		Color("#090D14"),
		Color("#111927"),
		Color("#1A2234"),
		256
	)
	grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(grad)

	var skyline: Polygon2D = Polygon2D.new()
	skyline.name = "HorizonSilhouette"
	skyline.color = Color("#070A0F")
	skyline.polygon = PackedVector2Array([
		Vector2(0.0, 720.0),
		Vector2(0.0, 650.0),
		Vector2(180.0, 650.0),
		Vector2(180.0, 622.0),
		Vector2(340.0, 622.0),
		Vector2(340.0, 665.0),
		Vector2(620.0, 665.0),
		Vector2(620.0, 635.0),
		Vector2(890.0, 635.0),
		Vector2(890.0, 610.0),
		Vector2(1080.0, 610.0),
		Vector2(1080.0, 648.0),
		Vector2(1280.0, 648.0),
		Vector2(1280.0, 720.0),
	])
	add_child(skyline)


func _build_layout() -> void:
	var margin: MarginContainer = MarginContainer.new()
	margin.name = "RootMargin"
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 18)
	margin.add_child(root_vbox)

	# Barra superior
	var header_bar: HBoxContainer = HBoxContainer.new()
	header_bar.add_theme_constant_override("separation", 16)
	root_vbox.add_child(header_bar)

	var title_box: VBoxContainer = VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 4)
	header_bar.add_child(title_box)

	title_box.add_child(UIKit.create_label("SELECCIONAR NIVEL", 34, UIKit.COLOR_WHITE))
	title_box.add_child(
		UIKit.create_label(
			"Supera el umbral Platino Rush en los 3 circuitos oficiales.",
			15,
			UIKit.COLOR_MUTED
		)
	)

	_btn_back = Button.new()
	_btn_back.name = "BackButton"
	_btn_back.text = "VOLVER"
	_btn_back.custom_minimum_size = Vector2(150.0, 44.0)
	UIKit.style_button(_btn_back, UIKit.COLOR_CYAN, false)
	_btn_back.pressed.connect(_on_back_pressed)
	header_bar.add_child(_btn_back)

	# Aviso limpio en pantalla cuando el escenario de Fase 3 aún no existe
	_notice_panel = PanelContainer.new()
	_notice_panel.name = "NoticeBanner"
	_notice_panel.visible = false
	_notice_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color("#1C1917"), UIKit.COLOR_AMBER, 2, 6, 18, 10)
	)
	root_vbox.add_child(_notice_panel)

	_notice_label = UIKit.create_label("", 15, UIKit.COLOR_AMBER)
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_panel.add_child(_notice_label)

	# Contenedor de tarjetas de nivel
	_cards_container = HBoxContainer.new()
	_cards_container.name = "LevelCardsContainer"
	_cards_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_container.add_theme_constant_override("separation", 22)
	root_vbox.add_child(_cards_container)


func _populate_level_cards() -> void:
	_run_buttons.clear()
	_level_configs = LevelDatabase.get_all_levels()

	for config: LevelConfig in _level_configs:
		var card: PanelContainer = _build_level_card(config)
		_cards_container.add_child(card)


func _build_level_card(config: LevelConfig) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.name = "Card_%s" % config.level_id
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE, config.accent_color, 2, 8, 18, 18)
	)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	# Banner cromático con la paleta distintiva del nivel
	var preview_frame: Control = Control.new()
	preview_frame.custom_minimum_size = Vector2(0.0, 112.0)
	preview_frame.clip_contents = true
	vbox.add_child(preview_frame)

	var banner_grad: TextureRect = TextureRect.new()
	banner_grad.texture = UIKit.create_vertical_gradient_texture(
		config.sky_top_color,
		config.sky_top_color.lerp(config.sky_bottom_color, 0.5),
		config.sky_bottom_color,
		128
	)
	banner_grad.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner_grad.stretch_mode = TextureRect.STRETCH_SCALE
	banner_grad.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_frame.add_child(banner_grad)

	var accent_strip: ColorRect = ColorRect.new()
	accent_strip.color = config.accent_color
	accent_strip.position = Vector2(0.0, 106.0)
	accent_strip.size = Vector2(520.0, 6.0)
	preview_frame.add_child(accent_strip)

	var bpm_badge: PanelContainer = PanelContainer.new()
	bpm_badge.position = Vector2(12.0, 12.0)
	bpm_badge.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.85), config.accent_color, 1, 4, 10, 4)
	)
	bpm_badge.add_child(UIKit.create_label("%d BPM" % config.bpm, 14, config.accent_color))
	preview_frame.add_child(bpm_badge)

	# Título y subtítulo
	var title_lbl: Label = UIKit.create_label(config.display_name, 21, UIKit.COLOR_WHITE)
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(title_lbl)

	var sub_lbl: Label = UIKit.create_label(config.subtitle, 13, UIKit.COLOR_MUTED)
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.custom_minimum_size = Vector2(0.0, 38.0)
	vbox.add_child(sub_lbl)

	# Tiempos objetivo de medallas
	var medals_panel: PanelContainer = PanelContainer.new()
	medals_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_BG_DARK, Color("#263042"), 1, 6, 12, 10)
	)
	vbox.add_child(medals_panel)

	var medals_vbox: VBoxContainer = VBoxContainer.new()
	medals_vbox.add_theme_constant_override("separation", 6)
	medals_panel.add_child(medals_vbox)
	medals_vbox.add_child(UIKit.create_label("TIEMPOS OBJETIVO", 12, UIKit.COLOR_MUTED))

	if config.medals != null:
		medals_vbox.add_child(_create_medal_row("Platino Rush", config.medals.platinum_sec, UIKit.COLOR_CYAN))
		medals_vbox.add_child(_create_medal_row("Oro", config.medals.gold_sec, UIKit.COLOR_AMBER))
		medals_vbox.add_child(_create_medal_row("Plata", config.medals.silver_sec, Color("#CBD5E1")))
		medals_vbox.add_child(_create_medal_row("Bronce", config.medals.bronze_sec, Color("#D97706")))

	# Mejor marca personal desde SaveManager
	var best_record: Dictionary = SaveManager.get_best_record(config.level_id)
	var best_text: String = "Sin marca registrada"
	var best_color: Color = UIKit.COLOR_MUTED
	if not best_record.is_empty():
		var best_time: float = float(best_record.get("best_time_sec", 0.0))
		var best_medal: String = str(best_record.get("medal", MedalThresholds.MEDAL_NONE))
		best_text = "%s · %s" % [UIKit.format_time_ms(best_time), best_medal]
		best_color = config.accent_color

	var best_box: VBoxContainer = VBoxContainer.new()
	best_box.add_theme_constant_override("separation", 2)
	best_box.add_child(UIKit.create_label("MEJOR MARCA", 12, UIKit.COLOR_MUTED))
	best_box.add_child(UIKit.create_label(best_text, 16, best_color))
	vbox.add_child(best_box)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)

	var run_btn: Button = Button.new()
	run_btn.name = "RunButton_%s" % config.level_id
	run_btn.text = "CORRER"
	run_btn.custom_minimum_size = Vector2(0.0, 46.0)
	UIKit.style_button(run_btn, config.accent_color, true)
	run_btn.pressed.connect(_on_run_level_pressed.bind(config))
	vbox.add_child(run_btn)
	_run_buttons.append(run_btn)

	return card


func _create_medal_row(medal_name: String, target_sec: float, label_color: Color) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var name_lbl: Label = UIKit.create_label(medal_name, 14, label_color)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)

	var time_lbl: Label = UIKit.create_label(
		UIKit.format_time_ms(target_sec),
		14,
		UIKit.COLOR_WHITE,
		HORIZONTAL_ALIGNMENT_RIGHT
	)
	row.add_child(time_lbl)
	return row


func _wire_focus_navigation() -> void:
	var count: int = _run_buttons.size()
	for idx: int in range(count):
		var btn: Button = _run_buttons[idx]
		var left_btn: Button = _run_buttons[(idx - 1 + count) % count]
		var right_btn: Button = _run_buttons[(idx + 1) % count]
		btn.focus_neighbor_left = left_btn.get_path()
		btn.focus_neighbor_right = right_btn.get_path()
		if _btn_back != null:
			btn.focus_neighbor_top = _btn_back.get_path()
			btn.focus_neighbor_bottom = _btn_back.get_path()

	if _btn_back != null and count > 0:
		_btn_back.focus_neighbor_bottom = _run_buttons[0].get_path()
		_btn_back.focus_neighbor_top = _run_buttons[0].get_path()


func _on_run_level_pressed(config: LevelConfig) -> void:
	trigger_run_level(config.level_id)


func trigger_run_level(level_id: String) -> bool:
	var config: LevelConfig = LevelDatabase.get_level(level_id)
	if config == null:
		_show_notice("Nivel desconocido: '%s'." % level_id)
		return false

	if ResourceLoader.exists(config.scene_path):
		_hide_notice()
		get_tree().paused = false
		get_tree().change_scene_to_file(config.scene_path)
		return true

	_show_notice(
		"Aviso: '%s' (%s) aún no está disponible. Los circuitos jugables se construyen en Fase 3." % [
			config.display_name,
			config.scene_path,
		]
	)
	return false


func _show_notice(message: String) -> void:
	if _notice_label != null:
		_notice_label.text = message
	if _notice_panel != null:
		_notice_panel.visible = true


func _hide_notice() -> void:
	if _notice_panel != null:
		_notice_panel.visible = false


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)


func get_level_cards_count() -> int:
	return _run_buttons.size()


func is_notice_visible() -> bool:
	return _notice_panel != null and _notice_panel.visible


func get_notice_text() -> String:
	return _notice_label.text if _notice_label != null else ""
