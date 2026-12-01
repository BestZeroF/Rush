extends Control

## Menú principal de Rush construido dinámicamente con fondo de amanecer industrial,
## siluetas geométricas 2D, corredor estilizado con cinta cian animada en Line2D
## y panel integrado de Opciones (accesibilidad, audio y remapeo con protección de KEY_ESCAPE).

const LEVEL_SELECT_SCENE_PATH: String = "res://scenes/main/LevelSelect.tscn"
const CONTROLS_OVERLAY_SCENE_PATH: String = "res://scenes/main/ControlsOverlay.tscn"

var _hero_visual: RunnerVisual2D = null
var _hero_scarf: ScarfPhysics2D = null
var _hvac_rotor: Node2D = null
var _crane_beacon: Polygon2D = null
var _aviation_beacons: Array[Polygon2D] = []
var _menu_clouds: Array[Polygon2D] = []
var _power_cables: Array[Line2D] = []
var _anim_time_sec: float = 0.0

var _btn_play: Button = null
var _btn_level_select: Button = null
var _btn_controls: Button = null
var _btn_options: Button = null
var _btn_quit: Button = null
var _controls_overlay: ControlsOverlay = null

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
	AudioManager.play_menu_music()
	_build_background_scene()
	_build_main_menu_ui()
	_build_options_overlay()
	_build_controls_overlay()
	_wire_main_focus_neighbors()
	_refresh_options_from_save()
	if _btn_play != null:
		_btn_play.grab_focus()
	_wire_menu_button_sfx()


func _process(delta: float) -> void:
	_anim_time_sec += delta
	_update_menu_scene_animation(delta)


func _update_menu_scene_animation(delta: float) -> void:
	var pulse: float = 0.35 + 0.65 * maxf(sin(_anim_time_sec * 3.8), 0.0)
	if _crane_beacon != null:
		_crane_beacon.color = Color(UIKit.COLOR_AMBER.r, UIKit.COLOR_AMBER.g, UIKit.COLOR_AMBER.b, pulse)

	for b_idx: int in range(_aviation_beacons.size()):
		var b: Polygon2D = _aviation_beacons[b_idx]
		if is_instance_valid(b):
			var bp: float = 0.25 + 0.75 * maxf(sin(_anim_time_sec * 4.4 + float(b_idx) * 1.1), 0.0)
			b.color = Color(UIKit.COLOR_RUSH_RED.r, UIKit.COLOR_RUSH_RED.g, UIKit.COLOR_RUSH_RED.b, bp)

	for c_idx: int in range(_menu_clouds.size()):
		var cloud: Polygon2D = _menu_clouds[c_idx]
		if is_instance_valid(cloud):
			var spd: float = 12.0 + float(c_idx % 3) * 7.5
			cloud.position.x += spd * delta
			if cloud.position.x > 1480.0:
				cloud.position.x = -360.0

	if _hvac_rotor != null and is_instance_valid(_hvac_rotor):
		_hvac_rotor.rotation += delta * 6.5

	for p_idx: int in range(_power_cables.size()):
		var cable: Line2D = _power_cables[p_idx]
		if is_instance_valid(cable) and cable.points.size() >= 3:
			var sway: float = sin(_anim_time_sec * 2.6 + float(p_idx) * 1.5) * 6.0
			var pts: PackedVector2Array = cable.points
			var mid_x: float = (pts[0].x + pts[pts.size() - 1].x) * 0.5
			var base_mid_y: float = maxf(pts[0].y, pts[pts.size() - 1].y) + 28.0 + float(p_idx) * 10.0
			pts[1] = Vector2(mid_x, base_mid_y + sway)
			cable.points = pts

	if _hero_visual != null and is_instance_valid(_hero_visual):
		_hero_visual.update_animation(
			RunnerVisual2D.STATE_IDLE_MENU,
			Vector2.ZERO,
			0.0,
			0,
			1,
			_anim_time_sec,
			false,
			delta
		)
	if _hero_scarf != null and _hero_visual != null and is_instance_valid(_hero_scarf):
		_hero_scarf.step_physics(
			_hero_visual.get_neck_global_position(),
			Vector2.ZERO,
			Vector2(-340.0, -24.0),
			88.0,
			2,
			1,
			delta
		)


func _input(event: InputEvent) -> void:
	if _capturing_action != &"":
		_handle_rebind_capture_event(event)
		return

	if _controls_overlay != null and _controls_overlay.is_open():
		return

	if _options_backdrop != null and _options_backdrop.visible:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			close_options_panel()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and (key_ev.keycode == KEY_F1 or key_ev.physical_keycode == KEY_F1):
			open_controls_overlay()
			get_viewport().set_input_as_handled()


# --- Construcción del fondo 2D estilizado de alto contraste (Fase 8) ---

func _build_background_scene() -> void:
	_aviation_beacons.clear()
	_menu_clouds.clear()
	_power_cables.clear()

	# Cielo de amanecer urbano con degradado multi-banda (índigo -> lavanda -> carmesí -> ámbar dorado)
	var sky_grad: Gradient = Gradient.new()
	sky_grad.colors = PackedColorArray([
		Color("#0E152E"),
		Color("#352954"),
		Color("#A34054"),
		Color("#F59E3F"),
	])
	sky_grad.offsets = PackedFloat32Array([0.0, 0.38, 0.72, 1.0])
	var sky_tex: GradientTexture2D = GradientTexture2D.new()
	sky_tex.gradient = sky_grad
	sky_tex.width = 16
	sky_tex.height = 420
	sky_tex.fill = GradientTexture2D.FILL_LINEAR
	sky_tex.fill_from = Vector2(0.5, 0.0)
	sky_tex.fill_to = Vector2(0.5, 1.0)

	var dawn_gradient: TextureRect = TextureRect.new()
	dawn_gradient.name = "DawnGradientRect"
	dawn_gradient.texture = sky_tex
	dawn_gradient.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dawn_gradient.stretch_mode = TextureRect.STRETCH_SCALE
	dawn_gradient.set_anchors_preset(Control.PRESET_FULL_RECT)
	dawn_gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dawn_gradient)

	var art_root: Node2D = Node2D.new()
	art_root.name = "MenuArtRoot"
	add_child(art_root)

	# Disco solar con halos concéntricos y rayos diagonales translúcidos (sunbeams)
	var sun_center: Vector2 = Vector2(980.0, 445.0)
	art_root.add_child(_create_circle_polygon(sun_center, 230.0, 32, Color("#FFB300", 0.12)))
	art_root.add_child(_create_circle_polygon(sun_center, 152.0, 28, Color("#FF9800", 0.22)))
	var sun_disc: Polygon2D = _create_circle_polygon(sun_center, 88.0, 28, Color("#FFE082", 0.62))
	sun_disc.name = "DawnSunDisc"
	art_root.add_child(sun_disc)

	var beam_angles: Array[float] = [-2.55, -2.18, -1.78, -1.32]
	for b_i: int in range(beam_angles.size()):
		var ang: float = beam_angles[b_i]
		var beam: Polygon2D = Polygon2D.new()
		beam.name = "Sunbeam_%d" % b_i
		beam.color = Color("#FFE082", 0.075)
		var dir_a: Vector2 = Vector2(cos(ang - 0.07), sin(ang - 0.07))
		var dir_b: Vector2 = Vector2(cos(ang + 0.07), sin(ang + 0.07))
		beam.polygon = PackedVector2Array([
			sun_center,
			sun_center + dir_a * 920.0,
			sun_center + dir_b * 920.0,
		])
		art_root.add_child(beam)

	# Nubes estilizadas desplazándose suavemente
	var cloud_specs: Array[Vector3] = [
		Vector3(140.0, 120.0, 240.0),
		Vector3(540.0, 185.0, 310.0),
		Vector3(920.0, 105.0, 260.0),
		Vector3(1190.0, 235.0, 290.0),
		Vector3(340.0, 275.0, 220.0),
	]
	for c_i: int in range(cloud_specs.size()):
		var cs: Vector3 = cloud_specs[c_i]
		var cloud: Polygon2D = Polygon2D.new()
		cloud.name = "MenuCloud_%d" % c_i
		cloud.position = Vector2(cs.x, cs.y)
		cloud.color = Color("#FFD180", 0.16 if c_i % 2 == 0 else 0.12)
		var w: float = cs.z
		cloud.polygon = PackedVector2Array([
			Vector2(0.0, 18.0),
			Vector2(w * 0.20, 0.0),
			Vector2(w * 0.72, 2.0),
			Vector2(w, 16.0),
			Vector2(w * 0.88, 28.0),
			Vector2(w * 0.10, 28.0),
		])
		art_root.add_child(cloud)
		_menu_clouds.append(cloud)

	# Plano 1 (lejano): rascacielos + grúas portuarias con balizas aeronáuticas rojas
	var far_skyline: Polygon2D = Polygon2D.new()
	far_skyline.name = "FarSkyline"
	far_skyline.color = Color("#1B1D36", 0.90)
	far_skyline.polygon = PackedVector2Array([
		Vector2(0.0, 720.0), Vector2(0.0, 495.0), Vector2(95.0, 495.0), Vector2(95.0, 440.0),
		Vector2(185.0, 440.0), Vector2(185.0, 480.0), Vector2(280.0, 480.0), Vector2(280.0, 392.0),
		Vector2(365.0, 392.0), Vector2(365.0, 455.0), Vector2(468.0, 455.0), Vector2(468.0, 355.0),
		Vector2(560.0, 355.0), Vector2(560.0, 448.0), Vector2(695.0, 448.0), Vector2(695.0, 368.0),
		Vector2(785.0, 368.0), Vector2(785.0, 430.0), Vector2(910.0, 430.0), Vector2(910.0, 342.0),
		Vector2(1015.0, 342.0), Vector2(1015.0, 418.0), Vector2(1140.0, 418.0), Vector2(1140.0, 378.0),
		Vector2(1280.0, 378.0), Vector2(1280.0, 720.0),
	])
	art_root.add_child(far_skyline)

	var far_spire_tips: Array[Vector2] = [
		Vector2(322.0, 392.0),
		Vector2(514.0, 355.0),
		Vector2(740.0, 368.0),
		Vector2(962.0, 342.0),
		Vector2(1210.0, 378.0),
	]
	for tip: Vector2 in far_spire_tips:
		var mast: Line2D = Line2D.new()
		mast.width = 2.0
		mast.default_color = Color("#313659")
		mast.points = PackedVector2Array([tip, tip + Vector2(0.0, -34.0)])
		art_root.add_child(mast)
		var beacon: Polygon2D = _create_circle_polygon(tip + Vector2(0.0, -36.0), 3.6, 8, UIKit.COLOR_RUSH_RED)
		art_root.add_child(beacon)
		_aviation_beacons.append(beacon)

	# Plano 2 (medio): edificios industriales con ventanas encendidas, tinacos, antenas y chimeneas con humo
	var mid_buildings: Array[Rect2] = [
		Rect2(0.0, 540.0, 240.0, 180.0),
		Rect2(255.0, 498.0, 210.0, 222.0),
		Rect2(485.0, 470.0, 220.0, 250.0),
		Rect2(720.0, 502.0, 235.0, 218.0),
		Rect2(970.0, 468.0, 310.0, 252.0),
	]
	for b_idx: int in range(mid_buildings.size()):
		var br: Rect2 = mid_buildings[b_idx]
		var b_poly: Polygon2D = Polygon2D.new()
		b_poly.color = Color("#13192B") if b_idx % 2 == 0 else Color("#182034")
		b_poly.polygon = PackedVector2Array([
			br.position,
			br.position + Vector2(br.size.x, 0.0),
			br.position + br.size,
			br.position + Vector2(0.0, br.size.y),
		])
		art_root.add_child(b_poly)

		# Ventanas encendidas cálidas/cian
		var cols: int = maxi(int(br.size.x / 42.0) - 1, 2)
		for r: int in range(3):
			for c: int in range(cols):
				if (b_idx + r + c) % 3 != 0:
					var win: Polygon2D = Polygon2D.new()
					var wx: float = br.position.x + 18.0 + float(c) * 38.0
					var wy: float = br.position.y + 22.0 + float(r) * 36.0
					win.color = Color("#FFB300", 0.34) if (r + c) % 2 == 0 else Color("#00E5FF", 0.24)
					win.polygon = PackedVector2Array([
						Vector2(wx, wy), Vector2(wx + 16.0, wy),
						Vector2(wx + 16.0, wy + 20.0), Vector2(wx, wy + 20.0),
					])
					art_root.add_child(win)

	# Tinaco y chimenea con humo ligero (CPUParticles2D) en plano medio
	var tank: Polygon2D = Polygon2D.new()
	tank.color = Color("#1F2937")
	tank.polygon = PackedVector2Array([
		Vector2(540.0, 470.0), Vector2(540.0, 424.0), Vector2(598.0, 424.0), Vector2(598.0, 470.0),
	])
	art_root.add_child(tank)

	var chimney: Polygon2D = Polygon2D.new()
	chimney.color = Color("#2C1E22")
	chimney.polygon = PackedVector2Array([
		Vector2(648.0, 470.0), Vector2(654.0, 412.0), Vector2(678.0, 412.0), Vector2(684.0, 470.0),
	])
	art_root.add_child(chimney)

	var smoke: CPUParticles2D = CPUParticles2D.new()
	smoke.name = "ChimneySmokeParticles"
	smoke.position = Vector2(666.0, 410.0)
	smoke.amount = 14
	smoke.lifetime = 2.6
	smoke.direction = Vector2(-0.6, -1.0)
	smoke.spread = 22.0
	smoke.gravity = Vector2(-18.0, -14.0)
	smoke.initial_velocity_min = 24.0
	smoke.initial_velocity_max = 48.0
	smoke.scale_amount_min = 5.0
	smoke.scale_amount_max = 12.0
	smoke.color = Color("#CBD5E1", 0.22)
	art_root.add_child(smoke)

	# Grúa industrial en plano medio-derecho
	_build_industrial_crane(art_root, Vector2(1115.0, 468.0))

	# Cables eléctricos ondeantes entre azoteas
	var cable_defs: Array[Array] = [
		[Vector2(490.0, 472.0), Vector2(730.0, 504.0)],
		[Vector2(695.0, 474.0), Vector2(975.0, 470.0)],
	]
	for idx: int in range(cable_defs.size()):
		var pair: Array = cable_defs[idx]
		var p0: Vector2 = pair[0] as Vector2
		var p1: Vector2 = pair[1] as Vector2
		var cable: Line2D = Line2D.new()
		cable.name = "PowerCable_%d" % idx
		cable.width = 2.2
		cable.default_color = Color("#0F172A", 0.82)
		cable.points = PackedVector2Array([p0, (p0 + p1) * 0.5 + Vector2(0.0, 28.0), p1])
		art_root.add_child(cable)
		_power_cables.append(cable)

	# Plano 3 (primer plano): azotea detallada con parapeto, conducto ámbar y unidad HVAC giratoria
	var near_rooftop: Polygon2D = Polygon2D.new()
	near_rooftop.name = "ForegroundRooftop"
	near_rooftop.color = Color("#0D131F")
	near_rooftop.polygon = PackedVector2Array([
		Vector2(560.0, 720.0),
		Vector2(612.0, 562.0),
		Vector2(768.0, 562.0),
		Vector2(804.0, 532.0),
		Vector2(1280.0, 532.0),
		Vector2(1280.0, 720.0),
	])
	art_root.add_child(near_rooftop)

	var parapet: Polygon2D = Polygon2D.new()
	parapet.color = Color("#1B2434")
	parapet.polygon = PackedVector2Array([
		Vector2(804.0, 532.0), Vector2(1280.0, 532.0),
		Vector2(1280.0, 550.0), Vector2(804.0, 550.0),
	])
	art_root.add_child(parapet)

	var rooftop_trim: Line2D = Line2D.new()
	rooftop_trim.name = "RooftopAmberTrim"
	rooftop_trim.width = 4.0
	rooftop_trim.default_color = UIKit.COLOR_AMBER
	rooftop_trim.points = PackedVector2Array([
		Vector2(612.0, 562.0), Vector2(768.0, 562.0),
		Vector2(804.0, 532.0), Vector2(1280.0, 532.0),
	])
	art_root.add_child(rooftop_trim)

	# Unidad HVAC con aspa giratoria en el borde derecho de la azotea
	var hvac_box: Polygon2D = Polygon2D.new()
	hvac_box.name = "ForegroundHVAC"
	hvac_box.color = Color("#1F2937")
	hvac_box.polygon = PackedVector2Array([
		Vector2(1075.0, 532.0), Vector2(1075.0, 458.0),
		Vector2(1195.0, 458.0), Vector2(1195.0, 532.0),
	])
	art_root.add_child(hvac_box)

	var hvac_edge: Line2D = Line2D.new()
	hvac_edge.width = 3.2
	hvac_edge.default_color = UIKit.COLOR_CYAN
	hvac_edge.points = PackedVector2Array([
		Vector2(1075.0, 505.0), Vector2(1075.0, 458.0), Vector2(1195.0, 458.0),
	])
	art_root.add_child(hvac_edge)

	var hvac_cavity: Polygon2D = _create_circle_polygon(Vector2(1122.0, 496.0), 22.0, 14, Color("#0A0F17"))
	art_root.add_child(hvac_cavity)
	_hvac_rotor = Node2D.new()
	_hvac_rotor.name = "ForegroundHVACRotor"
	_hvac_rotor.position = Vector2(1122.0, 496.0)
	art_root.add_child(_hvac_rotor)
	for b_i: int in range(4):
		var a: float = (PI * 0.5) * float(b_i)
		var blade: Line2D = Line2D.new()
		blade.width = 3.2
		blade.default_color = Color("#64748B")
		blade.points = PackedVector2Array([Vector2.ZERO, Vector2(cos(a), sin(a)) * 18.0])
		_hvac_rotor.add_child(blade)

	# Protagonista en primer plano: rig real RunnerVisual2D + ScarfPhysics2D + partículas luminosas de viento
	_build_hero_runner_rig(art_root, Vector2(896.0, 532.0))


func _build_hero_runner_rig(parent_node: Node2D, feet_pos: Vector2) -> void:
	_hero_scarf = ScarfPhysics2D.new()
	_hero_scarf.name = "MenuHeroScarf"
	parent_node.add_child(_hero_scarf)

	_hero_visual = RunnerVisual2D.new()
	_hero_visual.name = "MenuHeroVisual"
	_hero_visual.position = feet_pos
	_hero_visual.scale = Vector2(2.35, 2.35)
	parent_node.add_child(_hero_visual)
	_hero_visual.set_menu_idle_pose(true)

	_hero_visual.update_animation(RunnerVisual2D.STATE_IDLE_MENU, Vector2.ZERO, 0.0, 0, 1, 0.0, false, 1.0 / 60.0)
	_hero_scarf.reset_chain(_hero_visual.get_neck_global_position(), 1)

	# Estela cian + motas luminosas de viento
	var wind_sparks: CPUParticles2D = CPUParticles2D.new()
	wind_sparks.name = "MenuWindParticles"
	wind_sparks.position = Vector2(1280.0, 390.0)
	wind_sparks.amount = 28
	wind_sparks.lifetime = 2.4
	wind_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	wind_sparks.emission_rect_extents = Vector2(40.0, 240.0)
	wind_sparks.direction = Vector2(-1.0, -0.06)
	wind_sparks.spread = 6.0
	wind_sparks.gravity = Vector2.ZERO
	wind_sparks.initial_velocity_min = 320.0
	wind_sparks.initial_velocity_max = 580.0
	wind_sparks.scale_amount_min = 2.0
	wind_sparks.scale_amount_max = 4.5
	wind_sparks.color = Color(UIKit.COLOR_CYAN.r, UIKit.COLOR_CYAN.g, UIKit.COLOR_CYAN.b, 0.55)
	parent_node.add_child(wind_sparks)


func get_hero_visual() -> RunnerVisual2D:
	return _hero_visual


func get_hero_scarf() -> ScarfPhysics2D:
	return _hero_scarf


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
	left_panel.position = Vector2(72.0, 68.0)
	left_panel.size = Vector2(440.0, 584.0)
	left_panel.add_theme_stylebox_override(
		"panel",
		UIKit.make_panel_style(Color(UIKit.COLOR_BG_DARK.r, UIKit.COLOR_BG_DARK.g, UIKit.COLOR_BG_DARK.b, 0.86), UIKit.COLOR_CYAN, 2, 8, 32, 26)
	)
	add_child(left_panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.name = "MenuColumn"
	vbox.add_theme_constant_override("separation", 12)
	left_panel.add_child(vbox)

	var kicker: Label = UIKit.create_label("PARKOUR SPEEDRUN 2D · ALTA VELOCIDAD", 13, UIKit.COLOR_AMBER)
	vbox.add_child(kicker)

	var title: Label = UIKit.create_label("RUSH", 74, UIKit.COLOR_WHITE)
	vbox.add_child(title)

	var accent_row: HBoxContainer = HBoxContainer.new()
	accent_row.add_theme_constant_override("separation", 6)
	vbox.add_child(accent_row)

	var accent_bar: ColorRect = ColorRect.new()
	accent_bar.custom_minimum_size = Vector2(140.0, 5.0)
	accent_bar.color = UIKit.COLOR_CYAN
	accent_row.add_child(accent_bar)

	var accent_amber: ColorRect = ColorRect.new()
	accent_amber.custom_minimum_size = Vector2(56.0, 5.0)
	accent_amber.color = UIKit.COLOR_AMBER
	accent_row.add_child(accent_amber)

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
	_style_kinetic_menu_button(_btn_play, UIKit.COLOR_CYAN, true)
	_btn_play.pressed.connect(_on_play_pressed)
	vbox.add_child(_btn_play)

	_btn_level_select = Button.new()
	_btn_level_select.name = "LevelSelectButton"
	_btn_level_select.text = "SELECCIONAR NIVEL"
	_btn_level_select.custom_minimum_size = Vector2(0.0, 44.0)
	_style_kinetic_menu_button(_btn_level_select, UIKit.COLOR_AMBER, false)
	_btn_level_select.pressed.connect(_on_level_select_pressed)
	vbox.add_child(_btn_level_select)

	_btn_controls = Button.new()
	_btn_controls.name = "ControlsButton"
	_btn_controls.text = "CONTROLES (F1)"
	_btn_controls.custom_minimum_size = Vector2(0.0, 44.0)
	_style_kinetic_menu_button(_btn_controls, UIKit.COLOR_CYAN, false)
	_btn_controls.pressed.connect(open_controls_overlay)
	vbox.add_child(_btn_controls)

	_btn_options = Button.new()
	_btn_options.name = "OptionsButton"
	_btn_options.text = "OPCIONES"
	_btn_options.custom_minimum_size = Vector2(0.0, 44.0)
	_style_kinetic_menu_button(_btn_options, UIKit.COLOR_GLASS_BLUE, false)
	_btn_options.pressed.connect(open_options_panel)
	vbox.add_child(_btn_options)

	_btn_quit = Button.new()
	_btn_quit.name = "QuitButton"
	_btn_quit.text = "SALIR"
	_btn_quit.custom_minimum_size = Vector2(0.0, 44.0)
	_style_kinetic_menu_button(_btn_quit, UIKit.COLOR_RUSH_RED, false)
	_btn_quit.pressed.connect(_on_quit_pressed)
	vbox.add_child(_btn_quit)

	var spacer_bottom: Control = Control.new()
	spacer_bottom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer_bottom)

	var build_info: Label = UIKit.create_label(
		"1280x720 · 60 Hz · GL Compatibility · Audio Adaptativo",
		12,
		UIKit.COLOR_MUTED
	)
	vbox.add_child(build_info)


func _style_kinetic_menu_button(btn: Button, accent: Color, is_primary: bool) -> void:
	UIKit.style_button(btn, accent, is_primary)
	var normal_box: StyleBoxFlat = StyleBoxFlat.new()
	normal_box.bg_color = Color("#101726", 0.88) if not is_primary else Color("#122436", 0.92)
	normal_box.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	normal_box.border_width_left = 4 if is_primary else 2
	normal_box.border_width_top = 1
	normal_box.border_width_right = 1
	normal_box.border_width_bottom = 1
	normal_box.corner_radius_top_left = 4
	normal_box.corner_radius_top_right = 6
	normal_box.corner_radius_bottom_left = 4
	normal_box.corner_radius_bottom_right = 6
	normal_box.content_margin_left = 18
	normal_box.content_margin_right = 16
	normal_box.content_margin_top = 10
	normal_box.content_margin_bottom = 10

	var focus_box: StyleBoxFlat = normal_box.duplicate() as StyleBoxFlat
	focus_box.bg_color = Color("#162A42", 0.96)
	focus_box.border_color = UIKit.COLOR_CYAN
	focus_box.border_width_left = 7
	focus_box.border_width_top = 2
	focus_box.border_width_right = 2
	focus_box.border_width_bottom = 2

	btn.add_theme_stylebox_override("normal", normal_box)
	btn.add_theme_stylebox_override("hover", focus_box)
	btn.add_theme_stylebox_override("focus", focus_box)


func _wire_main_focus_neighbors() -> void:
	var buttons: Array[Button] = [_btn_play, _btn_level_select, _btn_controls, _btn_options, _btn_quit]
	for idx: int in range(buttons.size()):
		var prev_btn: Button = buttons[(idx - 1 + buttons.size()) % buttons.size()]
		var next_btn: Button = buttons[(idx + 1) % buttons.size()]
		buttons[idx].focus_neighbor_top = prev_btn.get_path()
		buttons[idx].focus_neighbor_bottom = next_btn.get_path()


func _wire_menu_button_sfx() -> void:
	var buttons: Array[Button] = [_btn_play, _btn_level_select, _btn_controls, _btn_options, _btn_quit]
	for btn: Button in buttons:
		if btn != null:
			btn.focus_entered.connect(_on_menu_button_hover)
			btn.mouse_entered.connect(_on_menu_button_hover)
			btn.pressed.connect(_on_menu_button_click)


func _on_menu_button_hover() -> void:
	AudioManager.play_sfx("ui_hover", 0.03, -6.0)


func _on_menu_button_click() -> void:
	AudioManager.play_sfx("ui_click", 0.02)


func _build_controls_overlay() -> void:
	var packed: PackedScene = ResourceLoader.load(CONTROLS_OVERLAY_SCENE_PATH) as PackedScene
	if packed != null:
		_controls_overlay = packed.instantiate() as ControlsOverlay
		if _controls_overlay != null:
			add_child(_controls_overlay)
			_controls_overlay.overlay_closed.connect(_on_controls_overlay_closed)


func open_controls_overlay() -> void:
	if _controls_overlay != null:
		_controls_overlay.open_overlay(false)


func get_controls_overlay() -> ControlsOverlay:
	return _controls_overlay


func _on_controls_overlay_closed() -> void:
	if _btn_controls != null:
		_btn_controls.grab_focus()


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
	if _controls_overlay != null:
		_controls_overlay.refresh_bindings()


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
	if _hero_scarf != null:
		return _hero_scarf.get_node_or_null("ScarfCoreLine") as Line2D
	return null


func get_rebind_buttons() -> Array[Button]:
	var list: Array[Button] = []
	for action_name: StringName in SaveManager.OFFICIAL_ACTIONS:
		if _rebind_buttons.has(action_name):
			list.append(_rebind_buttons[action_name] as Button)
	return list
