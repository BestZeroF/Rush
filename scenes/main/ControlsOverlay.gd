class_name ControlsOverlay
extends CanvasLayer

## Ventana modal interactiva de guía de controles (layer = 30, PROCESS_MODE_ALWAYS, grupo ui_controls_overlay).
## Lee dinámicamente InputMap.action_get_events() en refresh_bindings() y gestiona de forma segura
## la pausa cuando se abre desde partida con F1 sin interferir con PauseMenu ni LevelResultsScreen.

signal overlay_closed

var _is_open: bool = false
var _managed_pause: bool = false
var _was_paused_before_open: bool = false

var _backdrop: ColorRect = null
var _btn_close: Button = null

var _action_badge_labels: Dictionary = {}
var _trick_front_label: Label = null
var _trick_back_label: Label = null
var _trick_cork_label: Label = null
var _trick_superman_label: Label = null
var _trick_webster_label: Label = null
var _trick_star_label: Label = null
var _ledge_desc_label: Label = null
var _zip_desc_label: Label = null
var _all_info_labels: Array[Label] = []


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(UIKit.GRUPO_CONTROLES)
	_build_ui()
	refresh_bindings()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return

	var is_f1: bool = false
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			is_f1 = (key_ev.keycode == KEY_F1 or key_ev.physical_keycode == KEY_F1)

	if is_f1 or event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		close_overlay()
		get_viewport().set_input_as_handled()


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "ControlsOverlayBackdrop"
	_backdrop.color = Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.84)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.visible = false
	add_child(_backdrop)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ControlsOverlayPanel"
	panel.position = Vector2(96.0, 28.0)
	panel.size = Vector2(1088.0, 664.0)
	panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE, UIKit.COLOR_CYAN, 2, 8, 24, 18)
	)
	_backdrop.add_child(panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 10)
	panel.add_child(root_vbox)

	# Encabezado
	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header_row.add_child(title_col)

	title_col.add_child(UIKit.create_label("GUÍA INTERACTIVA DE CONTROLES", 26, UIKit.COLOR_WHITE))
	title_col.add_child(
		UIKit.create_label(
			"Las teclas reflejan en vivo tu configuración actual de InputMap / Opciones.",
			13,
			UIKit.COLOR_MUTED
		)
	)

	var f1_badge: PanelContainer = PanelContainer.new()
	f1_badge.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_BG_DARK, UIKit.COLOR_AMBER, 1, 4, 10, 4)
	)
	f1_badge.add_child(UIKit.create_label("F1 / ESC CERRAR", 12, UIKit.COLOR_AMBER))
	header_row.add_child(f1_badge)

	# Cuadrícula de 2 columnas con los 4 bloques temáticos
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 20)
	root_vbox.add_child(columns)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 14)
	columns.add_child(left_col)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 14)
	columns.add_child(right_col)

	# Bloque 1: Movimiento y parkour
	var block1: VBoxContainer = _create_section_card(left_col, "1. MOVIMIENTO Y PARKOUR", UIKit.COLOR_CYAN)
	_add_action_row(block1, &"move_left", "Correr izquierda")
	_add_action_row(block1, &"move_right", "Correr derecha")
	_add_action_row(block1, &"jump", "Salto / Bóveda automática / Salto en pared (cualquier pared) / Subir cornisa")
	_add_action_row(block1, &"slide_roll", "Agacharse / Deslizar en pendientes / Rodar al caer desde > 5 m (evita aturdimiento y gana +20 % momentum)")

	# Bloque 2: Impulso y traversal
	var block2: VBoxContainer = _create_section_card(left_col, "2. IMPULSO Y TRAVERSAL", UIKit.COLOR_AMBER)
	_add_action_row(block2, &"air_dash", "Air Dash aéreo a velocidad Rush (se recarga con trucos, cornisas y extractores)")
	_ledge_desc_label = _add_info_row(
		block2,
		"Cornisas automáticas (LedgeGrab)",
		"Automático en borde · [ESPACIO] sube rápido · [CTRL / S] suelta"
	)
	_zip_desc_label = _add_info_row(
		block2,
		"Barras, Tirolesas y Extractores ascendentes",
		"Automático al tocar · [ESPACIO] salta (+18 % en barra) · Extractores recargan Air Dash"
	)

	# Bloque 3: Catálogo de los 6 trucos aéreos (recargan Air Dash y suben combo x5)
	var block3: VBoxContainer = _create_section_card(right_col, "3. CATÁLOGO DE 6 TRUCOS AÉREOS (RECARGAN AIR DASH · COMBO x5)", UIKit.COLOR_CYAN)
	_add_action_row(block3, &"trick", "Tecla dedicada de truco (+20 % momentum · también [ESPACIO] en aire despejado)")
	_trick_front_label = _add_info_row(block3, "Mortal frontal (front_flip)", "[ESPACIO en el aire / J] (o secuencia variada con Espacio)")
	_trick_back_label = _add_info_row(block3, "Mortal trasero (back_flip)", "[W / ↑] + [ESPACIO / J] o [Dir. opuesta] (sostén vertical)")
	_trick_cork_label = _add_info_row(block3, "Giro sacacorchos (cork_twist)", "[CTRL / S] + [ESPACIO / J] (impulso horizontal hacia Rush)")
	_trick_superman_label = _add_info_row(block3, "Plancha Superman (superman_grab)", "[W / ↑] + [A / ←] + [ESPACIO / J] (planeo aerodinámico)")
	_trick_webster_label = _add_info_row(block3, "Patada Webster (side_webster)", "[CTRL / S] + [A / ←] + [ESPACIO / J] (giro invertido con patada)")
	_trick_star_label = _add_info_row(block3, "Estrella 360° (aerial_star)", "[W / ↑] + [CTRL / S] + [ESPACIO / J] (giro abierto en X)")

	# Bloque 4: Sistema y speedrun
	var block4: VBoxContainer = _create_section_card(right_col, "4. SISTEMA Y SPEEDRUN", UIKit.COLOR_GLASS_BLUE)
	_add_action_row(block4, &"quick_restart", "Reinicio rápido instantáneo (resetea cronómetro y objetos)")
	_add_action_row(block4, &"pause", "Abrir / cerrar menú de pausa (ESC protegida)")
	_add_info_row(block4, "Guía de controles", "F1 (abrir o cerrar en cualquier momento)")

	# Pie con botón Cerrar
	var footer: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(footer)

	var tip_lbl: Label = UIKit.create_label(
		"Consejo: encadena trucos distintos, bóvedas perfectas y barras para mantener combo x5 y Rush.",
		13,
		UIKit.COLOR_MUTED
	)
	tip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(tip_lbl)

	_btn_close = Button.new()
	_btn_close.name = "CloseControlsButton"
	_btn_close.text = "CERRAR"
	_btn_close.custom_minimum_size = Vector2(150.0, 42.0)
	UIKit.style_button(_btn_close, UIKit.COLOR_CYAN, true)
	_btn_close.pressed.connect(close_overlay)
	footer.add_child(_btn_close)


func _create_section_card(parent: Control, title: String, accent: Color) -> VBoxContainer:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_BG_DARK, Color(accent.r, accent.g, accent.b, 0.55), 1, 6, 14, 12)
	)
	parent.add_child(card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	card.add_child(vbox)

	vbox.add_child(UIKit.create_label(title, 13, accent))
	return vbox


func _add_action_row(parent: VBoxContainer, action_name: StringName, description: String) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var badge: PanelContainer = PanelContainer.new()
	badge.custom_minimum_size = Vector2(126.0, 24.0)
	badge.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE_ALT, UIKit.COLOR_CYAN, 1, 4, 6, 2)
	)
	row.add_child(badge)

	var key_lbl: Label = UIKit.create_label("", 11, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	key_lbl.name = "BindBadge_%s" % String(action_name)
	badge.add_child(key_lbl)
	_action_badge_labels[action_name] = key_lbl

	var desc_lbl: Label = UIKit.create_label(description, 12, UIKit.COLOR_WHITE)
	desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(desc_lbl)
	_all_info_labels.append(desc_lbl)


func _add_info_row(parent: VBoxContainer, label_title: String, detail_text: String) -> Label:
	var row: VBoxContainer = VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	parent.add_child(row)

	var title_lbl: Label = UIKit.create_label(label_title, 12, UIKit.COLOR_AMBER)
	row.add_child(title_lbl)
	_all_info_labels.append(title_lbl)
	var detail_lbl: Label = UIKit.create_label(detail_text, 11, UIKit.COLOR_MUTED)
	detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(detail_lbl)
	_all_info_labels.append(detail_lbl)
	return detail_lbl


func refresh_bindings() -> void:
	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		if _action_badge_labels.has(action_name):
			var lbl: Label = _action_badge_labels[action_name] as Label
			lbl.text = UIKit.format_action_bindings_compact(action_name)

	var jump_txt: String = UIKit.format_action_bindings_compact(&"jump")
	var slide_txt: String = UIKit.format_action_bindings_compact(&"slide_roll")
	var trick_txt: String = UIKit.format_action_bindings_compact(&"trick")
	var left_txt: String = UIKit.format_action_bindings_compact(&"move_left")

	if _ledge_desc_label != null:
		_ledge_desc_label.text = "Automático en borde · [%s] sube rápido · [%s] suelta" % [jump_txt, slide_txt]
	if _zip_desc_label != null:
		_zip_desc_label.text = "Automático al tocar · [%s] salta (+18 %% en barra) · Extractores recargan Air Dash" % jump_txt
	if _trick_front_label != null:
		_trick_front_label.text = "[%s en el aire / %s] (neutral o secuencia variada con %s)" % [jump_txt, trick_txt, jump_txt]
	if _trick_back_label != null:
		_trick_back_label.text = "[W / ↑] + [%s / %s] o [Dir. opuesta] (sostén vertical sin frenar)" % [jump_txt, trick_txt]
	if _trick_cork_label != null:
		_trick_cork_label.text = "[%s] + [%s / %s] (impulso horizontal hacia Rush)" % [slide_txt, jump_txt, trick_txt]
	if _trick_superman_label != null:
		_trick_superman_label.text = "[W / ↑] + [%s] + [%s / %s] (planeo horizontal aerodinámico)" % [left_txt, jump_txt, trick_txt]
	if _trick_webster_label != null:
		_trick_webster_label.text = "[%s] + [%s] + [%s / %s] (giro invertido con patada alta)" % [slide_txt, left_txt, jump_txt, trick_txt]
	if _trick_star_label != null:
		_trick_star_label.text = "[W / ↑] + [%s] + [%s / %s] (giro abierto en X 360°)" % [slide_txt, jump_txt, trick_txt]


func get_all_overlay_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for lbl: Label in _all_info_labels:
		if is_instance_valid(lbl):
			parts.append(lbl.text)
	return "\n".join(parts)


func open_overlay(manage_tree_pause: bool = false) -> void:
	refresh_bindings()
	if _is_open:
		return
	_is_open = true
	_managed_pause = manage_tree_pause
	if manage_tree_pause and get_tree() != null:
		_was_paused_before_open = get_tree().paused
		get_tree().paused = true
	if _backdrop != null:
		_backdrop.visible = true
	if _btn_close != null:
		_btn_close.grab_focus()


func close_overlay() -> void:
	if not _is_open:
		return
	_is_open = false
	if _backdrop != null:
		_backdrop.visible = false
	if _managed_pause and get_tree() != null:
		get_tree().paused = _was_paused_before_open
	_managed_pause = false
	overlay_closed.emit()


func toggle_overlay(manage_tree_pause: bool = false) -> void:
	if _is_open:
		close_overlay()
	else:
		open_overlay(manage_tree_pause)


func is_open() -> bool:
	return _is_open


func get_binding_text_for_action(action_name: StringName) -> String:
	if _action_badge_labels.has(action_name):
		return (_action_badge_labels[action_name] as Label).text
	return ""
