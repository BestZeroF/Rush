class_name UIKit
extends RefCounted

## Grupos UI oficiales, paleta de alto contraste del GDD y constructores de estilo tipados.

# --- Grupos UI oficiales ---
const GRUPO_HUD: StringName = &"ui_hud_speedrun"
const GRUPO_PAUSA: StringName = &"ui_pause_menu"
const GRUPO_RESULTADOS: StringName = &"ui_level_results"
const GRUPO_REBIND: StringName = &"ui_rebind_capturers"
const GRUPO_CONTROLES: StringName = &"ui_controls_overlay"

# --- Paleta oficial de alto contraste del GDD ---
const COLOR_BG_DARK: Color = Color("#0D1117")
const COLOR_SURFACE: Color = Color("#161B22")
const COLOR_SURFACE_ALT: Color = Color("#1E2633")
const COLOR_WHITE: Color = Color("#F8FAFC")
const COLOR_MUTED: Color = Color("#94A3B8")
const COLOR_CYAN: Color = Color("#00E5FF")
const COLOR_AMBER: Color = Color("#FFB300")
const COLOR_RUSH_RED: Color = Color("#FF3D3D")
const COLOR_GLASS_BLUE: Color = Color("#64B5F6")

const COLOR_DAWN_TOP: Color = Color("#0D1117")
const COLOR_DAWN_MID: Color = Color("#241C35")
const COLOR_DAWN_HORIZON: Color = Color("#D96B38")
const COLOR_DAWN_GLOW: Color = Color("#FFB300")

const COLOR_SILHOUETTE_FAR: Color = Color("#1A1F2E")
const COLOR_SILHOUETTE_MID: Color = Color("#111622")
const COLOR_SILHOUETTE_NEAR: Color = Color("#070A0F")


static func format_time_ms(seconds: float) -> String:
	var clamped: float = maxf(seconds, 0.0)
	var total_ms: int = int(round(clamped * 1000.0))
	var ms: int = total_ms % 1000
	@warning_ignore("integer_division")
	var total_sec: int = total_ms / 1000
	var sec: int = total_sec % 60
	@warning_ignore("integer_division")
	var mins: int = total_sec / 60
	return "%02d:%02d.%03d" % [mins, sec, ms]


static func make_panel_style(
	bg_color: Color = COLOR_SURFACE,
	border_color: Color = COLOR_CYAN,
	border_width: int = 2,
	corner_radius: int = 6,
	pad_h: int = 20,
	pad_v: int = 16
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_width
	style.border_width_right = border_width
	style.border_width_top = border_width
	style.border_width_bottom = border_width
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius
	style.content_margin_left = float(pad_h)
	style.content_margin_right = float(pad_h)
	style.content_margin_top = float(pad_v)
	style.content_margin_bottom = float(pad_v)
	return style


static func make_button_style(
	bg_color: Color,
	border_color: Color,
	border_width: int = 2,
	corner_radius: int = 4,
	pad_h: int = 20,
	pad_v: int = 10
) -> StyleBoxFlat:
	return make_panel_style(bg_color, border_color, border_width, corner_radius, pad_h, pad_v)


static func style_button(button: Button, accent: Color = COLOR_CYAN, is_primary: bool = false) -> void:
	var normal_bg: Color = COLOR_SURFACE_ALT if is_primary else COLOR_SURFACE
	var normal_border: Color = accent if is_primary else Color(accent.r, accent.g, accent.b, 0.45)
	var hover_bg: Color = Color(accent.r, accent.g, accent.b, 0.20).blend(COLOR_SURFACE_ALT)
	var pressed_bg: Color = accent
	var disabled_bg: Color = Color("#11151C")
	var disabled_border: Color = Color("#2D3748")

	button.add_theme_stylebox_override("normal", make_button_style(normal_bg, normal_border, 2, 4, 20, 11))
	button.add_theme_stylebox_override("hover", make_button_style(hover_bg, accent, 2, 4, 20, 11))
	button.add_theme_stylebox_override("focus", make_button_style(hover_bg, COLOR_WHITE, 3, 4, 20, 11))
	button.add_theme_stylebox_override("pressed", make_button_style(pressed_bg, COLOR_WHITE, 2, 4, 20, 11))
	button.add_theme_stylebox_override("disabled", make_button_style(disabled_bg, disabled_border, 1, 4, 20, 11))

	button.add_theme_color_override("font_color", COLOR_WHITE)
	button.add_theme_color_override("font_hover_color", COLOR_WHITE)
	button.add_theme_color_override("font_focus_color", accent)
	button.add_theme_color_override("font_pressed_color", COLOR_BG_DARK)
	button.add_theme_color_override("font_disabled_color", COLOR_MUTED)
	button.add_theme_font_size_override("font_size", 18)


static func create_label(
	text_value: String,
	font_size: int = 18,
	color: Color = COLOR_WHITE,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func create_vertical_gradient_texture(
	top_color: Color,
	mid_color: Color,
	bottom_color: Color,
	height: int = 256
) -> GradientTexture2D:
	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([top_color, mid_color, bottom_color])
	gradient.offsets = PackedFloat32Array([0.0, 0.56, 1.0])

	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.gradient = gradient
	tex.width = 16
	tex.height = height
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


static func get_action_display_name(action_name: StringName) -> String:
	match action_name:
		&"move_left":
			return "Mover izquierda"
		&"move_right":
			return "Mover derecha"
		&"jump":
			return "Saltar"
		&"slide_roll":
			return "Deslizar / Rodar"
		&"air_dash":
			return "Air Dash"
		&"trick":
			return "Truco aéreo"
		&"quick_restart":
			return "Reinicio rápido"
		&"pause":
			return "Pausa"
		_:
			return String(action_name)


static func format_input_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		var code: Key = key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
		if code == KEY_ESCAPE:
			return "ESC"
		if code == KEY_SPACE:
			return "ESPACIO"
		if code == KEY_SHIFT:
			return "SHIFT"
		if code == KEY_LEFT:
			return "FLECHA IZQ"
		if code == KEY_RIGHT:
			return "FLECHA DER"
		return OS.get_keycode_string(code).to_upper()
	if event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		if mouse_ev.button_index == MOUSE_BUTTON_RIGHT:
			return "RATÓN DER"
		if mouse_ev.button_index == MOUSE_BUTTON_LEFT:
			return "RATÓN IZQ"
		return "RATÓN B%d" % int(mouse_ev.button_index)
	if event is InputEventJoypadButton:
		var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
		return "MANDO B%d" % int(joy_ev.button_index)
	return "?"


static func format_action_bindings(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return "Sin asignar"
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	var parts: PackedStringArray = PackedStringArray()
	for ev: InputEvent in events:
		var formatted: String = format_input_event(ev)
		if action_name == &"pause" and SaveManager.is_escape_key_event(ev):
			formatted += " (Protegida)"
		parts.append(formatted)
	if parts.is_empty():
		return "Sin asignar"
	return " / ".join(parts)


static func format_action_bindings_compact(action_name: StringName) -> String:
	if not InputMap.has_action(action_name):
		return "—"
	var events: Array[InputEvent] = InputMap.action_get_events(action_name)
	var parts: PackedStringArray = PackedStringArray()
	for ev: InputEvent in events:
		var token: String = _format_compact_event(ev)
		if not token.is_empty() and not parts.has(token):
			parts.append(token)
	if parts.is_empty():
		return "—"
	return " / ".join(parts)


static func _format_compact_event(event: InputEvent) -> String:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		var code: Key = key_ev.keycode if key_ev.keycode != KEY_NONE else key_ev.physical_keycode
		if code == KEY_LEFT:
			return "←"
		if code == KEY_RIGHT:
			return "→"
		if code == KEY_UP:
			return "↑"
		if code == KEY_DOWN:
			return "↓"
		if code == KEY_ESCAPE:
			return "ESC"
		if code == KEY_SPACE:
			return "ESPACIO"
		if code == KEY_SHIFT:
			return "SHIFT"
		return OS.get_keycode_string(code).to_upper()
	if event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		if mouse_ev.button_index == MOUSE_BUTTON_RIGHT:
			return "CLIC DER."
		if mouse_ev.button_index == MOUSE_BUTTON_LEFT:
			return "CLIC IZQ."
		return "RATÓN B%d" % int(mouse_ev.button_index)
	if event is InputEventJoypadButton:
		var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
		return "PAD B%d" % int(joy_ev.button_index)
	return ""
