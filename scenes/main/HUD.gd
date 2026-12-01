class_name RushHUD
extends CanvasLayer

## HUD minimalista de speedrun (grupo ui_hud_speedrun):
## - Superior izquierda: cronómetro MM:SS.mmm y delta en tiempo real (+/-MM:SS.mmm verde/rojo).
## - Inferior izquierda: barra de momentum (marcas 60 % Flujo y 85 % Rush), carga Air Dash, combo y último truco.
## - Superior derecha: barra de progreso lineal (0..100 %) con separadores en 25 %, 50 % y 75 %.

const COLOR_DELTA_AHEAD: Color = Color("#00E676")
const COLOR_DELTA_BEHIND: Color = Color("#FF3D3D")
const MOMENTUM_BAR_WIDTH: float = 260.0
const PROGRESS_BAR_WIDTH: float = 240.0
const HARD_LANDING_ALERT_TEXT: String = "¡IMPACTO FUERTE! USA CTRL/S PARA RODAR"
const HARD_LANDING_ALERT_SEC: float = 2.2

var _level_id: String = ""
var _reference_time_sec: float = 58.0
var _reference_source_tag: String = "vs ORO"
var _player_ref: PlayerController = null

var _momentum_pct: float = 0.0
var _momentum_tier: int = 0
var _combo_mult: int = 1
var _last_trick: String = ""
var _progress_ratio: float = 0.0
var _trick_fade_timer: float = 0.0
var _combo_pulse_timer: float = 0.0
var _alert_text: String = ""
var _alert_timer: float = 0.0

var _timer_label: Label = null
var _delta_label: Label = null
var _ref_tag_label: Label = null

var _momentum_fill: ColorRect = null
var _momentum_value_label: Label = null
var _air_dash_pip: ColorRect = null
var _air_dash_label: Label = null
var _combo_label: Label = null
var _trick_label: Label = null

var _progress_fill: ColorRect = null
var _progress_pct_label: Label = null
var _controls_hint_label: Label = null
var _alert_panel: PanelContainer = null
var _alert_label: Label = null


func _ready() -> void:
	layer = 10
	add_to_group(UIKit.GRUPO_HUD)
	_build_ui()
	_connect_signals()
	_refresh_visuals()


func _exit_tree() -> void:
	_disconnect_signals()


func _connect_signals() -> void:
	if not SignalBus.momentum_changed.is_connected(_on_momentum_changed):
		SignalBus.momentum_changed.connect(_on_momentum_changed)
	if not SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.connect(_on_combo_changed)
	if not SignalBus.level_progress_changed.is_connected(_on_progress_changed):
		SignalBus.level_progress_changed.connect(_on_progress_changed)
	if not SignalBus.level_quick_restarted.is_connected(_on_level_reset):
		SignalBus.level_quick_restarted.connect(_on_level_reset)
	if not SignalBus.level_started.is_connected(_on_level_reset):
		SignalBus.level_started.connect(_on_level_reset)


func _disconnect_signals() -> void:
	if SignalBus.momentum_changed.is_connected(_on_momentum_changed):
		SignalBus.momentum_changed.disconnect(_on_momentum_changed)
	if SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.disconnect(_on_combo_changed)
	if SignalBus.level_progress_changed.is_connected(_on_progress_changed):
		SignalBus.level_progress_changed.disconnect(_on_progress_changed)
	if SignalBus.level_quick_restarted.is_connected(_on_level_reset):
		SignalBus.level_quick_restarted.disconnect(_on_level_reset)
	if SignalBus.level_started.is_connected(_on_level_reset):
		SignalBus.level_started.disconnect(_on_level_reset)
	if _player_ref != null and is_instance_valid(_player_ref) and _player_ref.hard_landing_triggered.is_connected(_on_player_hard_landing):
		_player_ref.hard_landing_triggered.disconnect(_on_player_hard_landing)


func configure_for_level(level_id: String, player_ref: PlayerController = null) -> void:
	if _player_ref != null and is_instance_valid(_player_ref) and _player_ref.hard_landing_triggered.is_connected(_on_player_hard_landing):
		_player_ref.hard_landing_triggered.disconnect(_on_player_hard_landing)
	_level_id = level_id
	_player_ref = player_ref
	if _player_ref != null and is_instance_valid(_player_ref) and not _player_ref.hard_landing_triggered.is_connected(_on_player_hard_landing):
		_player_ref.hard_landing_triggered.connect(_on_player_hard_landing)
	_reload_reference_time()
	_refresh_visuals()


func _reload_reference_time() -> void:
	var best_rec: Dictionary = SaveManager.get_best_record(_level_id)
	if not best_rec.is_empty() and float(best_rec.get("best_time_sec", 0.0)) > 0.0:
		_reference_time_sec = float(best_rec.get("best_time_sec", 58.0))
		_reference_source_tag = "vs PB"
		return

	var cfg: LevelConfig = LevelDatabase.get_level(_level_id)
	if cfg != null and cfg.medals != null:
		_reference_time_sec = cfg.medals.gold_sec
	else:
		_reference_time_sec = 58.0
	_reference_source_tag = "vs ORO"


func _build_ui() -> void:
	var root: Control = Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Esquina superior izquierda: Cronómetro y delta
	var timer_panel: PanelContainer = PanelContainer.new()
	timer_panel.name = "TimerPanel"
	timer_panel.position = Vector2(22.0, 18.0)
	timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.78), UIKit.COLOR_CYAN, 2, 6, 16, 10)
	)
	root.add_child(timer_panel)

	var timer_vbox: VBoxContainer = VBoxContainer.new()
	timer_vbox.add_theme_constant_override("separation", 2)
	timer_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_panel.add_child(timer_vbox)

	_timer_label = UIKit.create_label("00:00.000", 34, UIKit.COLOR_WHITE)
	_timer_label.name = "TimerLabel"
	timer_vbox.add_child(_timer_label)

	var delta_row: HBoxContainer = HBoxContainer.new()
	delta_row.add_theme_constant_override("separation", 10)
	timer_vbox.add_child(delta_row)

	_delta_label = UIKit.create_label("-00:00.000", 16, COLOR_DELTA_AHEAD)
	_delta_label.name = "DeltaLabel"
	delta_row.add_child(_delta_label)

	_ref_tag_label = UIKit.create_label(_reference_source_tag, 13, UIKit.COLOR_MUTED)
	delta_row.add_child(_ref_tag_label)

	# 2. Esquina superior derecha: Barra de progreso lineal (25 %, 50 %, 75 %)
	var progress_panel: PanelContainer = PanelContainer.new()
	progress_panel.name = "ProgressPanel"
	progress_panel.position = Vector2(1280.0 - 294.0, 18.0)
	progress_panel.size = Vector2(272.0, 56.0)
	progress_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.78), Color("#334155"), 2, 6, 14, 10)
	)
	root.add_child(progress_panel)

	var prog_vbox: VBoxContainer = VBoxContainer.new()
	prog_vbox.add_theme_constant_override("separation", 6)
	progress_panel.add_child(prog_vbox)

	var prog_header: HBoxContainer = HBoxContainer.new()
	prog_vbox.add_child(prog_header)

	var prog_title: Label = UIKit.create_label("PROGRESO", 12, UIKit.COLOR_MUTED)
	prog_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog_header.add_child(prog_title)

	_progress_pct_label = UIKit.create_label("0 %", 13, UIKit.COLOR_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	_progress_pct_label.name = "ProgressPctLabel"
	prog_header.add_child(_progress_pct_label)

	var prog_track: Control = Control.new()
	prog_track.name = "ProgressTrack"
	prog_track.custom_minimum_size = Vector2(PROGRESS_BAR_WIDTH, 10.0)
	prog_vbox.add_child(prog_track)

	var prog_bg: ColorRect = ColorRect.new()
	prog_bg.color = Color("#1F2937")
	prog_bg.size = Vector2(PROGRESS_BAR_WIDTH, 10.0)
	prog_track.add_child(prog_bg)

	_progress_fill = ColorRect.new()
	_progress_fill.name = "ProgressFill"
	_progress_fill.color = UIKit.COLOR_CYAN
	_progress_fill.size = Vector2(0.0, 10.0)
	prog_track.add_child(_progress_fill)

	for split_ratio: float in [0.25, 0.50, 0.75]:
		var divider: ColorRect = ColorRect.new()
		divider.color = UIKit.COLOR_BG_DARK
		divider.position = Vector2(PROGRESS_BAR_WIDTH * split_ratio - 1.0, 0.0)
		divider.size = Vector2(2.0, 10.0)
		prog_track.add_child(divider)

	# 3. Esquina inferior izquierda: Momentum (marcas 60 % y 85 %), Air Dash, combo y truco
	var mom_panel: PanelContainer = PanelContainer.new()
	mom_panel.name = "MomentumPanel"
	mom_panel.position = Vector2(22.0, 720.0 - 114.0)
	mom_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mom_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.80), UIKit.COLOR_AMBER, 2, 6, 16, 12)
	)
	root.add_child(mom_panel)

	var mom_vbox: VBoxContainer = VBoxContainer.new()
	mom_vbox.add_theme_constant_override("separation", 7)
	mom_panel.add_child(mom_vbox)

	var top_info: HBoxContainer = HBoxContainer.new()
	top_info.add_theme_constant_override("separation", 12)
	mom_vbox.add_child(top_info)

	_momentum_value_label = UIKit.create_label("0 % · BASE", 15, UIKit.COLOR_WHITE)
	_momentum_value_label.name = "MomentumLabel"
	_momentum_value_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_info.add_child(_momentum_value_label)

	_combo_label = UIKit.create_label("x1", 18, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	_combo_label.name = "ComboLabel"
	top_info.add_child(_combo_label)

	var mom_track: Control = Control.new()
	mom_track.name = "MomentumTrack"
	mom_track.custom_minimum_size = Vector2(MOMENTUM_BAR_WIDTH, 16.0)
	mom_vbox.add_child(mom_track)

	var mom_bg: ColorRect = ColorRect.new()
	mom_bg.color = Color("#1F2937")
	mom_bg.size = Vector2(MOMENTUM_BAR_WIDTH, 16.0)
	mom_track.add_child(mom_bg)

	_momentum_fill = ColorRect.new()
	_momentum_fill.name = "MomentumFill"
	_momentum_fill.color = UIKit.COLOR_WHITE
	_momentum_fill.size = Vector2(0.0, 16.0)
	mom_track.add_child(_momentum_fill)

	# Marca visual Flujo (60 %) y Rush (85 %)
	var mark_flow: ColorRect = ColorRect.new()
	mark_flow.name = "FlowThresholdMark"
	mark_flow.color = UIKit.COLOR_AMBER
	mark_flow.position = Vector2(MOMENTUM_BAR_WIDTH * 0.60 - 1.0, -2.0)
	mark_flow.size = Vector2(2.0, 20.0)
	mom_track.add_child(mark_flow)

	var mark_rush: ColorRect = ColorRect.new()
	mark_rush.name = "RushThresholdMark"
	mark_rush.color = UIKit.COLOR_CYAN
	mark_rush.position = Vector2(MOMENTUM_BAR_WIDTH * 0.85 - 1.0, -2.0)
	mark_rush.size = Vector2(2.0, 20.0)
	mom_track.add_child(mark_rush)

	var bottom_row: HBoxContainer = HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 10)
	mom_vbox.add_child(bottom_row)

	_air_dash_pip = ColorRect.new()
	_air_dash_pip.name = "AirDashPip"
	_air_dash_pip.custom_minimum_size = Vector2(14.0, 14.0)
	_air_dash_pip.color = UIKit.COLOR_CYAN
	bottom_row.add_child(_air_dash_pip)

	_air_dash_label = UIKit.create_label("AIR DASH", 12, UIKit.COLOR_CYAN)
	bottom_row.add_child(_air_dash_label)

	_trick_label = UIKit.create_label("", 13, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_RIGHT)
	_trick_label.name = "TrickLabel"
	_trick_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(_trick_label)

	# 4. Esquina inferior derecha: indicador discreto [F1] Controles
	var hint_panel: PanelContainer = PanelContainer.new()
	hint_panel.name = "ControlsHintPanel"
	hint_panel.position = Vector2(1280.0 - 178.0, 720.0 - 44.0)
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.72), Color("#334155"), 1, 5, 12, 5)
	)
	root.add_child(hint_panel)

	_controls_hint_label = UIKit.create_label("[F1] Controles", 12, UIKit.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_controls_hint_label.name = "ControlsHintLabel"
	hint_panel.add_child(_controls_hint_label)

	# 5. Aviso breve superior-central para aterrizaje duro (> 320 px sin Roll)
	_alert_panel = PanelContainer.new()
	_alert_panel.name = "HardLandingAlertPanel"
	_alert_panel.position = Vector2(360.0, 26.0)
	_alert_panel.size = Vector2(560.0, 40.0)
	_alert_panel.visible = false
	_alert_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alert_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(0.16, 0.06, 0.08, 0.90), UIKit.COLOR_AMBER, 2, 6, 16, 7)
	)
	root.add_child(_alert_panel)

	_alert_label = UIKit.create_label("", 15, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_alert_label.name = "HardLandingAlertLabel"
	_alert_panel.add_child(_alert_label)


func _process(delta: float) -> void:
	if _trick_fade_timer > 0.0:
		_trick_fade_timer = maxf(_trick_fade_timer - delta, 0.0)
		if _trick_fade_timer <= 0.0:
			_last_trick = ""
	if _combo_pulse_timer > 0.0:
		_combo_pulse_timer = maxf(_combo_pulse_timer - delta, 0.0)
	if _alert_timer > 0.0:
		_alert_timer = maxf(_alert_timer - delta, 0.0)
		if _alert_timer <= 0.0:
			_alert_text = ""
	_refresh_visuals()


func _refresh_visuals() -> void:
	var elapsed: float = GameManager.elapsed_time_sec
	if _timer_label != null:
		_timer_label.text = UIKit.format_time_ms(elapsed)

	var expected_at_progress: float = _reference_time_sec * _progress_ratio
	var delta_sec: float = elapsed - expected_at_progress
	if _delta_label != null:
		var sign_prefix: String = "+" if delta_sec > 0.0005 else "-"
		_delta_label.text = "%s%s" % [sign_prefix, UIKit.format_time_ms(absf(delta_sec))]
		_delta_label.add_theme_color_override(
			"font_color",
			COLOR_DELTA_BEHIND if delta_sec > 0.0005 else COLOR_DELTA_AHEAD
		)
	if _ref_tag_label != null:
		_ref_tag_label.text = _reference_source_tag

	if _momentum_fill != null:
		var ratio: float = clampf(_momentum_pct / 100.0, 0.0, 1.0)
		_momentum_fill.size.x = MOMENTUM_BAR_WIDTH * ratio
		var fill_color: Color = UIKit.COLOR_WHITE
		var tier_text: String = "BASE"
		if _momentum_tier >= 2:
			fill_color = UIKit.COLOR_CYAN
			tier_text = "RUSH"
		elif _momentum_tier == 1:
			fill_color = UIKit.COLOR_AMBER
			tier_text = "FLUJO"
		_momentum_fill.color = fill_color
		if _momentum_value_label != null:
			_momentum_value_label.text = "%d %% · %s" % [int(round(_momentum_pct)), tier_text]
			_momentum_value_label.add_theme_color_override("font_color", fill_color)

	var dash_ready: bool = true
	if _player_ref != null and is_instance_valid(_player_ref):
		dash_ready = _player_ref.air_dash_charges > 0
	if _air_dash_pip != null:
		_air_dash_pip.color = UIKit.COLOR_CYAN if dash_ready else Color("#334155")
	if _air_dash_label != null:
		_air_dash_label.add_theme_color_override("font_color", UIKit.COLOR_CYAN if dash_ready else UIKit.COLOR_MUTED)

	if _combo_label != null:
		_combo_label.text = "x%d" % maxi(_combo_mult, 1)
		var combo_col: Color = UIKit.COLOR_CYAN if (_combo_pulse_timer > 0.0 or _combo_mult >= 4) else UIKit.COLOR_AMBER
		_combo_label.add_theme_color_override("font_color", combo_col)
	if _trick_label != null:
		_trick_label.text = _last_trick
		var trick_col: Color = UIKit.COLOR_CYAN if _combo_pulse_timer > 0.0 else UIKit.COLOR_AMBER
		_trick_label.add_theme_color_override("font_color", trick_col)

	if _alert_panel != null and _alert_label != null:
		var has_alert: bool = not _alert_text.is_empty() and _alert_timer > 0.0
		_alert_panel.visible = has_alert
		if has_alert:
			_alert_label.text = _alert_text
			var fade_alpha: float = clampf(_alert_timer / 0.45, 0.0, 1.0)
			_alert_panel.modulate = Color(1.0, 1.0, 1.0, fade_alpha)

	if _progress_fill != null:
		_progress_fill.size.x = PROGRESS_BAR_WIDTH * clampf(_progress_ratio, 0.0, 1.0)
	if _progress_pct_label != null:
		_progress_pct_label.text = "%d %%" % int(round(clampf(_progress_ratio, 0.0, 1.0) * 100.0))


func _on_momentum_changed(momentum_pct: float, tier: int) -> void:
	_momentum_pct = clampf(momentum_pct, 0.0, 100.0)
	_momentum_tier = tier
	_refresh_visuals()


func _format_trick_display_name(trick_name: String) -> String:
	match trick_name:
		"front_flip":
			return "MORTAL FRONTAL"
		"back_flip":
			return "MORTAL TRASERO"
		"cork_twist":
			return "SACACORCHOS"
		"superman_grab":
			return "SUPERMAN"
		"side_webster":
			return "WEBSTER"
		"aerial_star":
			return "ESTRELLA 360°"
		_:
			return trick_name.replace("_", " ").to_upper()


func _on_combo_changed(multiplier: int, trick_name: String) -> void:
	_combo_mult = multiplier
	_last_trick = _format_trick_display_name(trick_name)
	_trick_fade_timer = 1.9
	_combo_pulse_timer = 0.45
	_refresh_visuals()


func _on_player_hard_landing(_fall_height_px: float) -> void:
	show_hard_landing_alert()


func show_hard_landing_alert() -> void:
	_alert_text = HARD_LANDING_ALERT_TEXT
	_alert_timer = HARD_LANDING_ALERT_SEC
	_refresh_visuals()


func _on_progress_changed(progress_ratio: float) -> void:
	_progress_ratio = clampf(progress_ratio, 0.0, 1.0)
	_refresh_visuals()


func _on_level_reset(_level: String) -> void:
	_momentum_pct = 0.0
	_momentum_tier = 0
	_combo_mult = 1
	_last_trick = ""
	_trick_fade_timer = 0.0
	_combo_pulse_timer = 0.0
	_alert_text = ""
	_alert_timer = 0.0
	_progress_ratio = 0.0
	_reload_reference_time()
	_refresh_visuals()


func get_timer_text() -> String:
	return _timer_label.text if _timer_label != null else ""


func get_delta_text() -> String:
	return _delta_label.text if _delta_label != null else ""


func get_progress_ratio() -> float:
	return _progress_ratio


func get_momentum_pct() -> float:
	return _momentum_pct


func get_combo_text() -> String:
	return _combo_label.text if _combo_label != null else ""


func get_trick_text() -> String:
	return _trick_label.text if _trick_label != null else ""


func get_controls_hint_text() -> String:
	return _controls_hint_label.text if _controls_hint_label != null else ""


func get_alert_text() -> String:
	return _alert_text
