extends Control

## Menú principal de Rush construido dinámicamente con fondo de amanecer industrial,
## siluetas geométricas 2D, corredor estilizado con cinta cian animada en Line2D
## y panel integrado de Opciones (accesibilidad, audio y remapeo con protección de KEY_ESCAPE).

const LEVEL_SELECT_SCENE_PATH: String = "res://scenes/main/LevelSelect.tscn"
const SCARF_SEGMENTS: int = 14
const SCARF_SEGMENT_LENGTH: float = 11.0

var _scarf_line: Line2D = null
var _scarf_glow_line: Line2D = null
var _crane_beacon: Polygon2D = null
var _anim_time_sec: float = 0.0

var _btn_play: Button = null
var _btn_level_select: Button = null
var _btn_options: Button = null
var _btn_quit: Button = null

var _options_backdrop: ColorRect = null
var _options_panel: PanelContainer = null
var _options_status_label: Label = null
var _shake_toggle: CheckButton = null
var _volume_sliders: Dictionary = {}
var _volume_value_labels: Dictionary = {}
var _rebind_value_labels: Dictionary = {}
var _rebind_buttons: Dictionary = {}
var _btn_reset_controls: Button = null
var _btn_close_options: Button = null

var _capturing_action: StringName = &""


func _ready() -> void:
	GameManager.stop_run()
	_build_background_scene()
	_build_main_menu_ui()
	_build_options_overlay()
	_wire_main_focus_neighbors()
	_refresh_options_from_save()
	if _btn_play != null:
		_btn_play.grab_focus()


func _process(delta: float) -> void:
	_anim_time_sec += delta
	_update_scarf_animation(_anim_time_sec)
	if _crane_beacon != null:
		var pulse: float = 0.55 + 0.45 * sin(_anim_time_sec * 3.8)
		_crane_beacon.color = Color(UIKit.COLOR_AMBER.r, UIKit.COLOR_AMBER.g, UIKit.COLOR_AMBER.b, pulse)


func _input(event: InputEvent) -> void:
	if _capturing_action != &"":
		_handle_rebind_capture_event(event)
		return

	if _options_backdrop != null and _options_backdrop.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			close_options_panel()
			get_viewport().set_input_as_handled()


# --- Construcción del fondo 2D estilizado de siluetas ---

func _build_background_scene() -> void:
	var sky_base: ColorRect = ColorRect.new()
	sky_base.name = "SkyBaseRect"
	sky_base.color = UIKit.COLOR_DAWN_TOP
	sky_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky_base)

	var dawn_gradient: TextureRect = TextureRect.new()
	dawn_gradient.name = "DawnGradientRect"
	dawn_gradient.texture = UIKit.create_vertical_gradient_texture(
		UIKit.COLOR_DAWN_TOP,
		UIKit.COLOR_DAWN_MID,
		UIKit.COLOR_DAWN_HORIZON,
		360
	)
	dawn_gradient.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dawn_gradient.stretch_mode = TextureRect.STRETCH_SCALE
	dawn_gradient.set_anchors_preset(Control.PRESET_FULL_RECT)
	dawn_gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dawn_gradient)

	var horizon_glow: ColorRect = ColorRect.new()
	horizon_glow.name = "HorizonGlowBand"
	horizon_glow.color = Color(UIKit.COLOR_DAWN_GLOW.r, UIKit.COLOR_DAWN_GLOW.g, UIKit.COLOR_DAWN_GLOW.b, 0.18)
	horizon_glow.position = Vector2(0.0, 440.0)
	horizon_glow.size = Vector2(1280.0, 130.0)
	horizon_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(horizon_glow)

	var silhouettes: Node2D = Node2D.new()
	silhouettes.name = "SilhouettesLayer"
	add_child(silhouettes)

	# Sol industrial semivelado tras las azoteas
	var sun_disc: Polygon2D = _create_circle_polygon(Vector2(960.0, 465.0), 118.0, 28, Color("#FFB300", 0.24))
	sun_disc.name = "DawnSunDisc"
	silhouettes.add_child(sun_disc)

	# Silueta lejana: bloques industriales y chimeneas
	var far_skyline: Polygon2D = Polygon2D.new()
	far_skyline.name = "FarSkyline"
	far_skyline.color = UIKit.COLOR_SILHOUETTE_FAR
	far_skyline.polygon = PackedVector2Array([
		Vector2(0.0, 720.0),
		Vector2(0.0, 520.0),
		Vector2(110.0, 520.0),
		Vector2(110.0, 470.0),
		Vector2(215.0, 470.0),
		Vector2(215.0, 505.0),
		Vector2(305.0, 505.0),
		Vector2(305.0, 430.0),
		Vector2(370.0, 430.0),
		Vector2(370.0, 485.0),
		Vector2(470.0, 485.0),
		Vector2(470.0, 445.0),
		Vector2(545.0, 445.0),
		Vector2(545.0, 355.0),
		Vector2(565.0, 355.0),
		Vector2(565.0, 445.0),
		Vector2(592.0, 445.0),
		Vector2(592.0, 375.0),
		Vector2(610.0, 375.0),
		Vector2(610.0, 460.0),
		Vector2(740.0, 460.0),
		Vector2(740.0, 395.0),
		Vector2(835.0, 395.0),
		Vector2(835.0, 455.0),
		Vector2(955.0, 455.0),
		Vector2(955.0, 412.0),
		Vector2(1070.0, 412.0),
		Vector2(1070.0, 470.0),
		Vector2(1175.0, 470.0),
		Vector2(1175.0, 425.0),
		Vector2(1280.0, 425.0),
		Vector2(1280.0, 720.0),
	])
	silhouettes.add_child(far_skyline)

	# Silueta intermedia: azoteas y grúa industrial
	var mid_skyline: Polygon2D = Polygon2D.new()
	mid_skyline.name = "MidSkyline"
	mid_skyline.color = UIKit.COLOR_SILHOUETTE_MID
	mid_skyline.polygon = PackedVector2Array([
		Vector2(0.0, 720.0),
		Vector2(0.0, 575.0),
		Vector2(240.0, 575.0),
		Vector2(240.0, 535.0),
		Vector2(430.0, 535.0),
		Vector2(430.0, 560.0),
		Vector2(560.0, 560.0),
		Vector2(560.0, 505.0),
		Vector2(690.0, 505.0),
		Vector2(690.0, 540.0),
		Vector2(990.0, 540.0),
		Vector2(990.0, 495.0),
		Vector2(1140.0, 495.0),
		Vector2(1140.0, 520.0),
		Vector2(1280.0, 520.0),
		Vector2(1280.0, 720.0),
	])
	silhouettes.add_child(mid_skyline)

	# Grúa industrial geométrica
	_build_industrial_crane(silhouettes, Vector2(1075.0, 495.0))

	# Primer plano: azotea inclinada donde espera el corredor
	var near_rooftop: Polygon2D = Polygon2D.new()
	near_rooftop.name = "ForegroundRooftop"
	near_rooftop.color = UIKit.COLOR_SILHOUETTE_NEAR
	near_rooftop.polygon = PackedVector2Array([
		Vector2(570.0, 720.0),
		Vector2(620.0, 558.0),
		Vector2(765.0, 558.0),
		Vector2(805.0, 528.0),
		Vector2(1280.0, 528.0),
		Vector2(1280.0, 720.0),
	])
	silhouettes.add_child(near_rooftop)

	# Borde ámbar industrial (lenguaje visual del GDD para saltos/vaults)
	var rooftop_trim: Line2D = Line2D.new()
	rooftop_trim.name = "RooftopAmberTrim"
	rooftop_trim.width = 4.0
	rooftop_trim.default_color = UIKit.COLOR_AMBER
	rooftop_trim.points = PackedVector2Array([
		Vector2(620.0, 558.0),
		Vector2(765.0, 558.0),
		Vector2(805.0, 528.0),
		Vector2(1280.0, 528.0),
	])
	silhouettes.add_child(rooftop_trim)

	# Silueta estilizada del corredor + cinta cian animada
	_build_runner_silhouette(silhouettes, Vector2(885.0, 528.0))


func _build_industrial_crane(parent_node: Node2D, base_pos: Vector2) -> void:
	var crane: Node2D = Node2D.new()
	crane.name = "IndustrialCrane"
	crane.position = base_pos
	parent_node.add_child(crane)

	var mast: Line2D = Line2D.new()
	mast.width = 7.0
	mast.default_color = UIKit.COLOR_SILHOUETTE_MID
	mast.points = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, -325.0)])
	crane.add_child(mast)

	var jib: Line2D = Line2D.new()
	jib.width = 6.0
	jib.default_color = UIKit.COLOR_SILHOUETTE_MID
	jib.points = PackedVector2Array([Vector2(88.0, -295.0), Vector2(-310.0, -295.0)])
	crane.add_child(jib)

	var tension_left: Line2D = Line2D.new()
	tension_left.width = 2.5
	tension_left.default_color = UIKit.COLOR_SILHOUETTE_MID
	tension_left.points = PackedVector2Array([Vector2(0.0, -325.0), Vector2(-285.0, -295.0)])
	crane.add_child(tension_left)

	var tension_right: Line2D = Line2D.new()
	tension_right.width = 2.5
	tension_right.default_color = UIKit.COLOR_SILHOUETTE_MID
	tension_right.points = PackedVector2Array([Vector2(0.0, -325.0), Vector2(78.0, -295.0)])
	crane.add_child(tension_right)

	var cable: Line2D = Line2D.new()
	cable.width = 2.0
	cable.default_color = Color("#1F2937")
	cable.points = PackedVector2Array([Vector2(-240.0, -295.0), Vector2(-240.0, -150.0)])
	crane.add_child(cable)

	_crane_beacon = _create_circle_polygon(Vector2(0.0, -330.0), 4.5, 10, UIKit.COLOR_AMBER)
	_crane_beacon.name = "CraneBeacon"
	crane.add_child(_crane_beacon)


func _build_runner_silhouette(parent_node: Node2D, feet_pos: Vector2) -> void:
	var runner: Node2D = Node2D.new()
	runner.name = "RunnerSilhouette"
	runner.position = feet_pos
	parent_node.add_child(runner)

	# Cinta cian trasera (brillo suave + núcleo brillante, ambos Line2D compatibles con gl_compatibility)
	_scarf_glow_line = Line2D.new()
	_scarf_glow_line.name = "RunnerScarfGlow"
	_scarf_glow_line.position = Vector2(2.0, -80.0)
	_scarf_glow_line.width = 13.0
	_scarf_glow_line.default_color = Color(UIKit.COLOR_CYAN.r, UIKit.COLOR_CYAN.g, UIKit.COLOR_CYAN.b, 0.25)
	_scarf_glow_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_scarf_glow_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_scarf_glow_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	runner.add_child(_scarf_glow_line)

	_scarf_line = Line2D.new()
	_scarf_line.name = "RunnerScarf"
	_scarf_line.position = Vector2(2.0, -80.0)
	_scarf_line.width = 6.0
	_scarf_line.default_color = UIKit.COLOR_CYAN
	_scarf_line.joint_mode = Line2D.LINE_JOINT_ROUND
	_scarf_line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_scarf_line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var width_curve: Curve = Curve.new()
	width_curve.add_point(Vector2(0.0, 1.0))
	width_curve.add_point(Vector2(1.0, 0.18))
	_scarf_line.width_curve = width_curve
	runner.add_child(_scarf_line)

	# Pierna trasera, pierna delantera, torso en postura ágil de parkour y brazos
	var body_color: Color = Color("#05070A")
	var back_leg: Polygon2D = Polygon2D.new()
	back_leg.color = body_color
	back_leg.polygon = PackedVector2Array([
		Vector2(6.0, -48.0),
		Vector2(20.0, -44.0),
		Vector2(34.0, -16.0),
		Vector2(44.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(18.0, -18.0),
	])
	runner.add_child(back_leg)

	var front_leg: Polygon2D = Polygon2D.new()
	front_leg.color = body_color
	front_leg.polygon = PackedVector2Array([
		Vector2(-8.0, -48.0),
		Vector2(6.0, -44.0),
		Vector2(-12.0, -22.0),
		Vector2(-24.0, 0.0),
		Vector2(-38.0, 0.0),
		Vector2(-26.0, -26.0),
	])
	runner.add_child(front_leg)

	var torso: Polygon2D = Polygon2D.new()
	torso.color = body_color
	torso.polygon = PackedVector2Array([
		Vector2(-16.0, -86.0),
		Vector2(8.0, -82.0),
		Vector2(16.0, -44.0),
		Vector2(-10.0, -44.0),
	])
	runner.add_child(torso)

	var lead_arm: Polygon2D = Polygon2D.new()
	lead_arm.color = body_color
	lead_arm.polygon = PackedVector2Array([
		Vector2(-12.0, -80.0),
		Vector2(-4.0, -72.0),
		Vector2(-32.0, -56.0),
		Vector2(-40.0, -64.0),
	])
	runner.add_child(lead_arm)

	var rear_arm: Polygon2D = Polygon2D.new()
	rear_arm.color = body_color
	rear_arm.polygon = PackedVector2Array([
		Vector2(6.0, -78.0),
		Vector2(14.0, -72.0),
		Vector2(36.0, -54.0),
		Vector2(28.0, -46.0),
	])
	runner.add_child(rear_arm)

	var head: Polygon2D = _create_circle_polygon(Vector2(-8.0, -98.0), 12.5, 16, body_color)
	head.name = "RunnerHead"
	runner.add_child(head)

	var visor: Polygon2D = Polygon2D.new()
	visor.name = "RunnerVisor"
	visor.color = UIKit.COLOR_CYAN
	visor.polygon = PackedVector2Array([
		Vector2(-20.0, -101.0),
		Vector2(-10.0, -100.0),
		Vector2(-11.0, -96.0),
		Vector2(-19.0, -97.0),
	])
	runner.add_child(visor)

	_update_scarf_animation(0.0)


func _update_scarf_animation(time_sec: float) -> void:
	if _scarf_line == null or _scarf_glow_line == null:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(SCARF_SEGMENTS)
	for i: int in range(SCARF_SEGMENTS):
		var ratio: float = float(i) / float(SCARF_SEGMENTS - 1)
		var x_pos: float = float(i) * SCARF_SEGMENT_LENGTH
		var wave_primary: float = sin(time_sec * 6.5 - float(i) * 0.58) * (14.0 * ratio)
		var wave_secondary: float = cos(time_sec * 10.2 - float(i) * 0.92) * (5.0 * ratio)
		var lift: float = -10.0 * ratio
		pts[i] = Vector2(x_pos, lift + wave_primary + wave_secondary)
	_scarf_line.points = pts
	_scarf_glow_line.points = pts


func _create_circle_polygon(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(angle), sin(angle)) * radius
	poly.polygon = verts
	return poly


# --- Interfaz de navegación principal ---

func _build_main_menu_ui() -> void:
	var left_panel: PanelContainer = PanelContainer.new()
	left_panel.name = "MenuPanel"
	left_panel.position = Vector2(72.0, 88.0)
	left_panel.size = Vector2(440.0, 544.0)
	left_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.86), UIKit.COLOR_CYAN, 2, 8, 32, 30)
	)
	add_child(left_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "MenuColumn"
	vbox.add_theme_constant_override("separation", 14)
	left_panel.add_child(vbox)

	var kicker: Label = UIKit.create_label("PARKOUR SPEEDRUN 2D · ALTA VELOCIDAD", 13, UIKit.COLOR_AMBER)
	vbox.add_child(kicker)

	var title: Label = UIKit.create_label("RUSH", 74, UIKit.COLOR_WHITE)
	vbox.add_child(title)

	var accent_bar: ColorRect = ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(180.0, 4.0)
	accent_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	accent_bar.color = UIKit.COLOR_CYAN
	vbox.add_child(accent_bar)

	var subtitle: Label = UIKit.create_label(
		"Encadena vaults, deslizamientos y saltos murales.\nNunca pierdas el Momentum.",
		15,
		UIKit.COLOR_MUTED
	)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(subtitle)

	var spacer_top: Control = Control.new()
	spacer_top.custom_minimum_size = Vector2(0.0, 14.0)
	vbox.add_child(spacer_top)

	_btn_play = Button.new()
	_btn_play.name = "PlayButton"
	_btn_play.text = "JUGAR"
	_btn_play.custom_minimum_size = Vector2(0.0, 48.0)
	UIKit.style_button(_btn_play, UIKit.COLOR_CYAN, true)
	_btn_play.pressed.connect(_on_play_pressed)
	vbox.add_child(_btn_play)

	_btn_level_select = Button.new()
	_btn_level_select.name = "LevelSelectButton"
	_btn_level_select.text = "SELECCIONAR NIVEL"
	_btn_level_select.custom_minimum_size = Vector2(0.0, 46.0)
	UIKit.style_button(_btn_level_select, UIKit.COLOR_AMBER, false)
	_btn_level_select.pressed.connect(_on_level_select_pressed)
	vbox.add_child(_btn_level_select)

	_btn_options = Button.new()
	_btn_options.name = "OptionsButton"
	_btn_options.text = "OPCIONES"
	_btn_options.custom_minimum_size = Vector2(0.0, 46.0)
	UIKit.style_button(_btn_options, UIKit.COLOR_GLASS_BLUE, false)
	_btn_options.pressed.connect(open_options_panel)
	vbox.add_child(_btn_options)

	_btn_quit = Button.new()
	_btn_quit.name = "QuitButton"
	_btn_quit.text = "SALIR"
	_btn_quit.custom_minimum_size = Vector2(0.0, 46.0)
	UIKit.style_button(_btn_quit, UIKit.COLOR_RUSH_RED, false)
	_btn_quit.pressed.connect(_on_quit_pressed)
	vbox.add_child(_btn_quit)

	var spacer_bottom: Control = Control.new()
	spacer_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer_bottom)

	var build_info: Label = UIKit.create_label(
		"1280x720 · 60 Hz · GL Compatibility · Fase 1",
		12,
		UIKit.COLOR_MUTED
	)
	vbox.add_child(build_info)


func _wire_main_focus_neighbors() -> void:
	var buttons: Array[Button] = [_btn_play, _btn_level_select, _btn_options, _btn_quit]
	for idx: int in range(buttons.size()):
		var prev_btn: Button = buttons[(idx - 1 + buttons.size()) % buttons.size()]
		var next_btn: Button = buttons[(idx + 1) % buttons.size()]
		buttons[idx].focus_neighbor_top = prev_btn.get_path()
		buttons[idx].focus_neighbor_bottom = next_btn.get_path()


# --- Panel integrado de Opciones ---

func _build_options_overlay() -> void:
	_options_backdrop = ColorRect.new()
	_options_backdrop.name = "OptionsBackdrop"
	_options_backdrop.color = Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.80)
	_options_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_options_backdrop.visible = false
	add_child(_options_backdrop)

	_options_panel = PanelContainer.new()
	_options_panel.name = "OptionsPanel"
	_options_panel.position = Vector2(210.0, 48.0)
	_options_panel.size = Vector2(860.0, 624.0)
	_options_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(UIKit.COLOR_SURFACE, UIKit.COLOR_CYAN, 2, 8, 26, 22)
	)
	_options_backdrop.add_child(_options_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 12)
	_options_panel.add_child(root_vbox)

	var header: Label = UIKit.create_label("OPCIONES · ACCESIBILIDAD, AUDIO Y CONTROLES", 24, UIKit.COLOR_WHITE)
	root_vbox.add_child(header)

	_options_status_label = UIKit.create_label(
		"Ajusta accesibilidad, mezcla de buses o remapea acciones (ESC en Pausa está protegida).",
		14,
		UIKit.COLOR_CYAN
	)
	_options_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_vbox.add_child(_options_status_label)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	var content_vbox: VBoxContainer = VBoxContainer.new()
	content_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_vbox.add_theme_constant_override("separation", 14)
	scroll.add_child(content_vbox)

	# Sección 1: Accesibilidad
	content_vbox.add_child(UIKit.create_label("ACCESIBILIDAD", 16, UIKit.COLOR_AMBER))
	_shake_toggle = CheckButton.new()
	_shake_toggle.name = "ScreenShakeToggle"
	_shake_toggle.text = "Sacudida de cámara (Screen Shake)"
	_shake_toggle.add_theme_color_override("font_color", UIKit.COLOR_WHITE)
	_shake_toggle.add_theme_font_size_override("font_size", 16)
	_shake_toggle.toggled.connect(_on_screen_shake_toggled)
	content_vbox.add_child(_shake_toggle)

	# Sección 2: Audio (4 buses)
	content_vbox.add_child(UIKit.create_label("VOLUMEN DE BUSES DE AUDIO", 16, UIKit.COLOR_AMBER))
	for bus_name: String in SaveManager.AUDIO_BUS_NAMES:
		var bus_row: HBoxContainer = HBoxContainer.new()
		bus_row.add_theme_constant_override("separation", 14)
		content_vbox.add_child(bus_row)

		var bus_label: Label = UIKit.create_label(bus_name, 15, UIKit.COLOR_WHITE)
		bus_label.custom_minimum_size = Vector2(120.0, 0.0)
		bus_row.add_child(bus_label)

		var slider: HSlider = HSlider.new()
		slider.name = "%sVolumeSlider" % bus_name
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(_on_bus_volume_changed.bind(bus_name))
		bus_row.add_child(slider)
		_volume_sliders[bus_name] = slider

		var pct_label: Label = UIKit.create_label("100%", 15, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
		pct_label.custom_minimum_size = Vector2(56.0, 0.0)
		bus_row.add_child(pct_label)
		_volume_value_labels[bus_name] = pct_label

	# Sección 3: Remapeo de acciones de InputMap
	content_vbox.add_child(UIKit.create_label("REMAPEO DE CONTROLES (INPUT MAP)", 16, UIKit.COLOR_AMBER))
	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		var action_row: HBoxContainer = HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 12)
		content_vbox.add_child(action_row)

		var name_label: Label = UIKit.create_label(UIKit.get_action_display_name(action_name), 15, UIKit.COLOR_WHITE)
		name_label.custom_minimum_size = Vector2(180.0, 0.0)
		action_row.add_child(name_label)

		var bind_label: Label = UIKit.create_label(
			UIKit.format_action_bindings(action_name),
			14,
			UIKit.COLOR_MUTED
		)
		bind_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		action_row.add_child(bind_label)
		_rebind_value_labels[action_name] = bind_label

		var capture_btn: Button = Button.new()
		capture_btn.name = "Rebind_%s" % String(action_name)
		capture_btn.custom_minimum_size = Vector2(190.0, 36.0)
		capture_btn.add_to_group(UIKit.GRUPO_REBIND)
		if action_name == &"pause":
			capture_btn.text = "MANDO (ESC fija)"
			UIKit.style_button(capture_btn, UIKit.COLOR_RUSH_RED, false)
		else:
			capture_btn.text = "Remapear"
			UIKit.style_button(capture_btn, UIKit.COLOR_CYAN, false)
		capture_btn.pressed.connect(_on_rebind_button_pressed.bind(action_name))
		action_row.add_child(capture_btn)
		_rebind_buttons[action_name] = capture_btn

	# Pie del modal
	var footer: HBoxContainer = HBoxContainer.new()
	footer.add_theme_constant_override("separation", 14)
	root_vbox.add_child(footer)

	_btn_reset_controls = Button.new()
	_btn_reset_controls.name = "ResetControlsButton"
	_btn_reset_controls.text = "Restablecer controles"
	UIKit.style_button(_btn_reset_controls, UIKit.COLOR_AMBER, false)
	_btn_reset_controls.pressed.connect(_on_reset_controls_pressed)
	footer.add_child(_btn_reset_controls)

	var footer_spacer: Control = Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_spacer)

	_btn_close_options = Button.new()
	_btn_close_options.name = "CloseOptionsButton"
	_btn_close_options.text = "Cerrar"
	UIKit.style_button(_btn_close_options, UIKit.COLOR_CYAN, true)
	_btn_close_options.pressed.connect(close_options_panel)
	footer.add_child(_btn_close_options)


func _refresh_options_from_save() -> void:
	if _shake_toggle != null:
		_shake_toggle.set_pressed_no_signal(SaveManager.is_screen_shake_enabled())

	for bus_name: String in SaveManager.AUDIO_BUS_NAMES:
		var linear_val: float = SaveManager.get_bus_volume(bus_name)
		if _volume_sliders.has(bus_name):
			var slider: HSlider = _volume_sliders[bus_name] as HSlider
			slider.set_value_no_signal(linear_val)
		if _volume_value_labels.has(bus_name):
			var pct_lbl: Label = _volume_value_labels[bus_name] as Label
			pct_lbl.text = "%d%%" % int(round(linear_val * 100.0))

	_refresh_binding_labels()


func _refresh_binding_labels() -> void:
	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		if _rebind_value_labels.has(action_name):
			var lbl: Label = _rebind_value_labels[action_name] as Label
			lbl.text = UIKit.format_action_bindings(action_name)
		if _rebind_buttons.has(action_name):
			var btn: Button = _rebind_buttons[action_name] as Button
			if _capturing_action == action_name:
				btn.text = "Pulsa tecla/botón..."
			elif action_name == &"pause":
				btn.text = "MANDO (ESC fija)"
			else:
				btn.text = "Remapear"


# --- Acciones de menú y opciones ---

func _on_play_pressed() -> void:
	get_tree().paused = false
	var first_level: LevelConfig = LevelDatabase.get_level("level_01")
	if first_level != null and ResourceLoader.exists(first_level.scene_path):
		get_tree().change_scene_to_file(first_level.scene_path)
		return
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE_PATH)


func _on_level_select_pressed() -> void:
	get_tree().change_scene_to_file(LEVEL_SELECT_SCENE_PATH)


func _on_quit_pressed() -> void:
	get_tree().quit()


func open_options_panel() -> void:
	_capturing_action = &""
	_refresh_options_from_save()
	if _options_backdrop != null:
		_options_backdrop.visible = true
	if _shake_toggle != null:
		_shake_toggle.grab_focus()


func close_options_panel() -> void:
	_capturing_action = &""
	_refresh_binding_labels()
	if _options_backdrop != null:
		_options_backdrop.visible = false
	if _btn_options != null:
		_btn_options.grab_focus()


func _on_screen_shake_toggled(toggled_on: bool) -> void:
	SaveManager.set_screen_shake_enabled(toggled_on, true)
	_set_options_status(
		"Sacudida de cámara %s." % ("activada" if toggled_on else "desactivada"),
		UIKit.COLOR_CYAN
	)


func _on_bus_volume_changed(value: float, bus_name: String) -> void:
	AudioManager.set_bus_volume_linear(bus_name, value, true)
	if _volume_value_labels.has(bus_name):
		var pct_lbl: Label = _volume_value_labels[bus_name] as Label
		pct_lbl.text = "%d%%" % int(round(value * 100.0))


func _on_rebind_button_pressed(action_name: StringName) -> void:
	_capturing_action = action_name
	_refresh_binding_labels()
	if action_name == &"pause":
		_set_options_status(
			"Pausa: KEY_ESCAPE está protegida y no puede modificarse. Pulsa un botón de mando o ESC para cancelar.",
			UIKit.COLOR_AMBER
		)
	else:
		_set_options_status(
			"Esperando entrada para '%s'... (ESC cancela)." % UIKit.get_action_display_name(action_name),
			UIKit.COLOR_CYAN
		)


func _handle_rebind_capture_event(event: InputEvent) -> void:
	var is_supported_press: bool = false
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		is_supported_press = key_ev.pressed and not key_ev.echo
	elif event is InputEventMouseButton:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		is_supported_press = mouse_ev.pressed
	elif event is InputEventJoypadButton:
		var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
		is_supported_press = joy_ev.pressed

	if not is_supported_press:
		return

	get_viewport().set_input_as_handled()
	var target_action: StringName = _capturing_action
	_capturing_action = &""

	if SaveManager.is_escape_key_event(event):
		_set_options_status("Captura cancelada. KEY_ESCAPE permanece protegida en 'pause'.", UIKit.COLOR_AMBER)
		_refresh_binding_labels()
		return

	var slot_index: int = 1 if target_action == &"pause" else 0
	var applied: bool = SaveManager.rebind_action(target_action, event, slot_index)
	if not applied:
		_set_options_status(
			"Remapeo rechazado: KEY_ESCAPE en 'pause' está protegida contra sobrescritura.",
			UIKit.COLOR_RUSH_RED
		)
	else:
		_set_options_status(
			"Acción '%s' actualizada a %s." % [
				UIKit.get_action_display_name(target_action),
				UIKit.format_input_event(event),
			],
			UIKit.COLOR_CYAN
		)
	_refresh_binding_labels()


func _on_reset_controls_pressed() -> void:
	_capturing_action = &""
	SaveManager.reset_controls_to_defaults()
	_refresh_binding_labels()
	_set_options_status("Controles restablecidos a los valores oficiales de Rush.", UIKit.COLOR_CYAN)


func _set_options_status(message: String, color: Color) -> void:
	if _options_status_label == null:
		return
	_options_status_label.text = message
	_options_status_label.add_theme_color_override("font_color", color)


func get_runner_scarf() -> Line2D:
	return _scarf_line


func get_rebind_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		if _rebind_buttons.has(action_name):
			list.append(_rebind_buttons[action_name] as Button)
	return list
