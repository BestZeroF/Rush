class_name Level02NeonDistrict
extends LevelBase

## Nivel 2: distrito de neón (158 BPM · 115 / 90 / 72 / 59 s · 44 000 px).
## Rediseño arquitectónico Fase 5: cero plataformas flotantes (rascacielos aterrizados hasta kill_y
## con ventanas iluminadas, puentes con cerchas/pilares, viaducto con columnas), mayor verticalidad,
## >= 3 Zipline de neón, >= 2 UpdraftFan en pozos de ventilación y bóvedas de los 3 tamaños.

const BREAKABLE_GLASS_SCENE_PATH: String = "res://scenes/obstacles/BreakableGlass.tscn"
const ELECTRIFIED_NEON_SCENE_PATH: String = "res://scenes/obstacles/ElectrifiedNeon.tscn"
const BOUNCY_AWNING_SCENE_PATH: String = "res://scenes/obstacles/BouncyAwning.tscn"

const COLOR_NIGHT_ABYSS: Color = Color("#070B14")
const COLOR_STORM_MID: Color = Color("#0F1729")
const COLOR_STORM_LOW: Color = Color("#18253E")
const COLOR_WET_ASPHALT: Color = Color("#1B2432")
const COLOR_OFFICE_FLOOR: Color = Color("#202B3D")
const COLOR_OFFICE_CEILING: Color = Color("#141C29")
const COLOR_VIADUCT_DECK: Color = Color("#192230")
const COLOR_WET_GLASS_WALL: Color = Color("#0E1A2B")
const COLOR_NEON_CYAN: Color = Color("#00E5FF")
const COLOR_NEON_MAGENTA: Color = Color("#FF2A85")
const COLOR_NEON_ACID: Color = Color("#FFE600")
const COLOR_WALL_EDGE_WHITE: Color = Color("#F5FCFF")

var _world_geometry: Node2D = null
var _lightning_overlay: ColorRect = null
var _lightning_clock: float = 0.0
var _monorail_trains: Array[Node2D] = []
var _rain_particles: CPUParticles2D = null

var breakable_glasses: Array[BreakableGlass] = []
var electrified_neons: Array[ElectrifiedNeon] = []
var bouncy_awnings: Array[BouncyAwning] = []
var wet_walls: Array[StaticBody2D] = []


func _init() -> void:
	level_id = "level_02"
	level_start_x = 180.0
	level_finish_x = 44180.0
	kill_y = 1450.0
	player_spawn_position = Vector2(180.0, 0.0)


func _build_level_geometry() -> void:
	vault_obstacles.clear()
	scaffolds.clear()
	checkpoints.clear()
	swing_bars.clear()
	ziplines.clear()
	updraft_fans.clear()
	steam_vents.clear()
	breakable_glasses.clear()
	electrified_neons.clear()
	bouncy_awnings.clear()
	wet_walls.clear()
	_monorail_trains.clear()

	_world_geometry = Node2D.new()
	_world_geometry.name = "LevelGeometry"
	add_child(_world_geometry)

	var props_layer: Parallax2D = _build_parallax_layers()
	_build_section_1_rainy_awnings(props_layer)
	_build_section_2_neon_well(props_layer)
	_build_section_3_cascading_offices(props_layer)
	_build_section_4_viaduct_rush(props_layer)


func _process(delta: float) -> void:
	_lightning_clock += delta
	if _lightning_overlay != null:
		var cycle_pos: float = fposmod(_lightning_clock, 6.8)
		var flash_alpha: float = 0.0
		if cycle_pos > 5.80 and cycle_pos < 5.94:
			flash_alpha = 0.16 * (1.0 - absf((cycle_pos - 5.87) / 0.07))
		elif cycle_pos > 6.02 and cycle_pos < 6.18:
			flash_alpha = 0.24 * (1.0 - absf((cycle_pos - 6.10) / 0.08))
		_lightning_overlay.color = Color(0.75, 0.92, 1.0, clampf(flash_alpha, 0.0, 0.26))

	for idx: int in range(_monorail_trains.size()):
		var train: Node2D = _monorail_trains[idx]
		if is_instance_valid(train):
			var speed_x: float = 340.0 if idx % 2 == 0 else -420.0
			train.position.x += speed_x * delta
			if train.position.x > 2100.0:
				train.position.x = -360.0
			elif train.position.x < -420.0:
				train.position.x = 2050.0


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _rain_particles != null and player != null and is_instance_valid(player):
		_rain_particles.global_position = player.global_position + Vector2(180.0, -480.0)


func _style_neon(fill_col: Color, trim_col: Color = COLOR_NEON_CYAN, win_col: Color = Color("#00E5FF", 0.24)) -> Dictionary:
	return {
		"fill": fill_col,
		"trim": trim_col,
		"window": win_col,
		"pipe": Color("#0F172A"),
		"support": Color("#131C2D"),
		"accent_glow": Color(trim_col.r, trim_col.g, trim_col.b, 0.45),
	}


# --- 4 capas Parallax2D nocturnas lluviosas (gl_compatibility) ---

func _build_parallax_layers() -> Parallax2D:
	parallax_layers.clear()

	var sky_layer: Parallax2D = Parallax2D.new()
	sky_layer.name = "ParallaxLayer1_StormSky"
	sky_layer.scroll_scale = Vector2(0.05, 0.02)
	sky_layer.repeat_size = Vector2(1800.0, 0.0)
	sky_layer.repeat_times = 2
	sky_layer.z_index = -30
	add_child(sky_layer)
	parallax_layers.append(sky_layer)

	var sky_rect: TextureRect = TextureRect.new()
	sky_rect.name = "StormSkyGradient"
	sky_rect.texture = UIKit.create_vertical_gradient_texture(
		COLOR_NIGHT_ABYSS,
		COLOR_STORM_MID,
		COLOR_STORM_LOW,
		320
	)
	sky_rect.position = Vector2(-400.0, -1350.0)
	sky_rect.size = Vector2(1800.0, 2900.0)
	sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_rect)

	for cloud_x: float in [80.0, 640.0, 1220.0]:
		var storm_cloud: Polygon2D = Polygon2D.new()
		storm_cloud.color = Color("#121D33", 0.62)
		storm_cloud.polygon = PackedVector2Array([
			Vector2(cloud_x, -420.0),
			Vector2(cloud_x + 360.0, -420.0),
			Vector2(cloud_x + 410.0, -355.0),
			Vector2(cloud_x - 40.0, -355.0),
		])
		sky_layer.add_child(storm_cloud)

	_lightning_overlay = ColorRect.new()
	_lightning_overlay.name = "LightningFlashOverlay"
	_lightning_overlay.position = Vector2(-400.0, -1350.0)
	_lightning_overlay.size = Vector2(1800.0, 2900.0)
	_lightning_overlay.color = Color(0.75, 0.92, 1.0, 0.0)
	_lightning_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(_lightning_overlay)

	var tower_layer: Parallax2D = Parallax2D.new()
	tower_layer.name = "ParallaxLayer2_Skyscrapers"
	tower_layer.scroll_scale = Vector2(0.18, 0.07)
	tower_layer.repeat_size = Vector2(1800.0, 0.0)
	tower_layer.repeat_times = 2
	tower_layer.z_index = -20
	add_child(tower_layer)
	parallax_layers.append(tower_layer)

	var towers: Array[Vector4] = [
		Vector4(20.0, -460.0, 230.0, 1950.0),
		Vector4(290.0, -640.0, 280.0, 2130.0),
		Vector4(620.0, -380.0, 240.0, 1870.0),
		Vector4(910.0, -720.0, 310.0, 2210.0),
		Vector4(1280.0, -520.0, 250.0, 2010.0),
		Vector4(1560.0, -410.0, 220.0, 1900.0),
	]
	var win_colors: Array[Color] = [
		Color(COLOR_NEON_CYAN.r, COLOR_NEON_CYAN.g, COLOR_NEON_CYAN.b, 0.34),
		Color(COLOR_NEON_MAGENTA.r, COLOR_NEON_MAGENTA.g, COLOR_NEON_MAGENTA.b, 0.30),
		Color(COLOR_NEON_ACID.r, COLOR_NEON_ACID.g, COLOR_NEON_ACID.b, 0.28),
	]
	for t_idx: int in range(towers.size()):
		var t: Vector4 = towers[t_idx]
		var t_poly: Polygon2D = Polygon2D.new()
		t_poly.color = Color("#0C1220", 0.94)
		t_poly.polygon = PackedVector2Array([
			Vector2(t.x, t.y),
			Vector2(t.x + t.z, t.y),
			Vector2(t.x + t.z, t.y + t.w),
			Vector2(t.x, t.y + t.w),
		])
		tower_layer.add_child(t_poly)

		var roof_neon: Line2D = Line2D.new()
		roof_neon.width = 2.8
		roof_neon.default_color = win_colors[t_idx % win_colors.size()]
		roof_neon.points = PackedVector2Array([Vector2(t.x + 8.0, t.y + 8.0), Vector2(t.x + t.z - 8.0, t.y + 8.0)])
		tower_layer.add_child(roof_neon)

		var win_col: Color = win_colors[(t_idx + 1) % win_colors.size()]
		for row_i: int in range(6):
			var wy: float = t.y + 38.0 + float(row_i) * 58.0
			for col_i: int in range(3):
				if (t_idx + row_i + col_i) % 2 == 0:
					var wx: float = t.x + 22.0 + float(col_i) * (t.z * 0.28)
					var w_poly: Polygon2D = Polygon2D.new()
					w_poly.color = win_col
					w_poly.polygon = PackedVector2Array([
						Vector2(wx, wy),
						Vector2(wx + 32.0, wy),
						Vector2(wx + 32.0, wy + 12.0),
						Vector2(wx, wy + 12.0),
					])
					tower_layer.add_child(w_poly)

	var mid_layer: Parallax2D = Parallax2D.new()
	mid_layer.name = "ParallaxLayer3_MonorailHolograms"
	mid_layer.scroll_scale = Vector2(0.42, 0.16)
	mid_layer.repeat_size = Vector2(1800.0, 0.0)
	mid_layer.repeat_times = 2
	mid_layer.z_index = -10
	add_child(mid_layer)
	parallax_layers.append(mid_layer)

	var rail_beam: Polygon2D = Polygon2D.new()
	rail_beam.name = "MonorailViaductBeam"
	rail_beam.color = Color("#131C2D", 0.94)
	rail_beam.polygon = PackedVector2Array([
		Vector2(0.0, -40.0),
		Vector2(1800.0, -40.0),
		Vector2(1800.0, -10.0),
		Vector2(0.0, -10.0),
	])
	mid_layer.add_child(rail_beam)

	var rail_glow: Line2D = Line2D.new()
	rail_glow.width = 2.6
	rail_glow.default_color = Color(COLOR_NEON_CYAN.r, COLOR_NEON_CYAN.g, COLOR_NEON_CYAN.b, 0.55)
	rail_glow.points = PackedVector2Array([Vector2(0.0, -39.0), Vector2(1800.0, -39.0)])
	mid_layer.add_child(rail_glow)

	for px: float in [240.0, 840.0, 1440.0]:
		var pillar: Polygon2D = Polygon2D.new()
		pillar.color = Color("#101725", 0.92)
		pillar.polygon = PackedVector2Array([
			Vector2(px, -10.0),
			Vector2(px + 38.0, -10.0),
			Vector2(px + 44.0, 1200.0),
			Vector2(px - 6.0, 1200.0),
		])
		mid_layer.add_child(pillar)

	_monorail_trains.append(_create_monorail_train(mid_layer, Vector2(120.0, -68.0), COLOR_NEON_CYAN))
	_monorail_trains.append(_create_monorail_train(mid_layer, Vector2(1180.0, -68.0), COLOR_NEON_MAGENTA))

	_add_giant_hologram(mid_layer, Vector2(360.0, -360.0), "RUSH", COLOR_NEON_CYAN)
	_add_giant_hologram(mid_layer, Vector2(980.0, -430.0), "NEON", COLOR_NEON_MAGENTA)
	_add_giant_hologram(mid_layer, Vector2(1520.0, -340.0), "SEC-02", COLOR_NEON_ACID)

	var props_layer: Parallax2D = Parallax2D.new()
	props_layer.name = "ParallaxLayer4_RainAndProps"
	props_layer.scroll_scale = Vector2(1.0, 1.0)
	props_layer.repeat_size = Vector2.ZERO
	props_layer.z_index = -2
	add_child(props_layer)
	parallax_layers.append(props_layer)

	_rain_particles = CPUParticles2D.new()
	_rain_particles.name = "DiagonalRainParticles"
	_rain_particles.position = Vector2(360.0, -480.0)
	_rain_particles.amount = 72
	_rain_particles.lifetime = 1.15
	_rain_particles.preprocess = 1.0
	_rain_particles.emitting = true
	_rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain_particles.emission_rect_extents = Vector2(920.0, 40.0)
	_rain_particles.direction = Vector2(-0.32, 1.0)
	_rain_particles.spread = 4.0
	_rain_particles.gravity = Vector2(-90.0, 420.0)
	_rain_particles.initial_velocity_min = 680.0
	_rain_particles.initial_velocity_max = 920.0
	_rain_particles.scale_amount_min = 1.8
	_rain_particles.scale_amount_max = 3.2
	_rain_particles.color = Color("#9BE7FF", 0.34)
	_rain_particles.z_index = 12
	props_layer.add_child(_rain_particles)

	return props_layer


func _create_monorail_train(parent_node: Node, pos: Vector2, neon_col: Color) -> Node2D:
	var train: Node2D = Node2D.new()
	train.name = "MonorailTrain"
	train.position = pos
	parent_node.add_child(train)

	var body: Polygon2D = Polygon2D.new()
	body.color = Color("#1A2436")
	body.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(290.0, 0.0),
		Vector2(310.0, 26.0),
		Vector2(-12.0, 26.0),
	])
	train.add_child(body)

	var stripe: Line2D = Line2D.new()
	stripe.width = 4.5
	stripe.default_color = neon_col
	stripe.points = PackedVector2Array([Vector2(4.0, 14.0), Vector2(294.0, 14.0)])
	train.add_child(stripe)
	return train


func _add_giant_hologram(parent_node: Node, pos: Vector2, text_val: String, neon_col: Color) -> void:
	var holo: Node2D = Node2D.new()
	holo.position = pos
	parent_node.add_child(holo)

	var back: Polygon2D = Polygon2D.new()
	back.color = Color(neon_col.r, neon_col.g, neon_col.b, 0.12)
	back.polygon = PackedVector2Array([
		Vector2(-48.0, 0.0),
		Vector2(48.0, 0.0),
		Vector2(48.0, 210.0),
		Vector2(-48.0, 210.0),
	])
	holo.add_child(back)

	var frame: Line2D = Line2D.new()
	frame.width = 2.6
	frame.closed = true
	frame.default_color = Color(neon_col.r, neon_col.g, neon_col.b, 0.65)
	frame.points = back.polygon
	holo.add_child(frame)

	var lbl: Label = UIKit.create_label(text_val, 20, neon_col, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.position = Vector2(-46.0, 84.0)
	lbl.size = Vector2(92.0, 36.0)
	holo.add_child(lbl)


# --- Tramo 1: Marquesinas bajo la lluvia (0 % a 25 %, x = 0..11000) ---

func _build_section_1_rainy_awnings(props_layer: Parallax2D) -> void:
	# Rascacielos inicial aterrizado hasta kill_y con catálogo exclusivo Nivel 2 (tiny/small/medium/large)
	add_grounded_building(_world_geometry, Rect2(-200.0, 0.0, 2800.0, 520.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(760.0, 0.0), Vector2(46.0, 26.0), "cable_coil", "tiny")
	_spawn_vault_obstacle(_world_geometry, Vector2(1360.0, 0.0), Vector2(46.0, 34.0), "holo_projector", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(1960.0, 0.0), Vector2(54.0, 50.0), "server_rack", "medium")
	_add_reflective_puddle(props_layer, Vector2(540.0, 0.0), 190.0, COLOR_NEON_CYAN)
	_add_reflective_puddle(props_layer, Vector2(1420.0, 0.0), 210.0, COLOR_NEON_MAGENTA)
	_add_sewer_steam(props_layer, Vector2(2260.0, 0.0))
	_add_hanging_cables(props_layer, Vector2(220.0, -180.0), 760.0)
	add_neon_vertical_sign_prop(props_layer, Vector2(360.0, -12.0), "KAIRO", COLOR_NEON_CYAN, 146.0)
	add_neon_vertical_sign_prop(props_layer, Vector2(2460.0, -12.0), "CYBER", COLOR_NEON_MAGENTA, 146.0)

	# Avenida inferior aterrizada sosteniendo las torres de marquesinas
	add_grounded_building(_world_geometry, Rect2(2560.0, 180.0, 2320.0, 440.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_MAGENTA, Color("#FF2A85", 0.22)))
	add_anchored_structure(_world_geometry, Rect2(4620.0, 90.0, 260.0, 30.0), 180.0, "balcony", _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))

	# 2 BouncyAwning consecutivos anclados a fachadas + puentes acristalados apoyados con pilares
	_spawn_bouncy_awning(_world_geometry, Vector2(2830.0, 46.0), Vector2(148.0, 26.0), Vector2(360.0, -860.0), 18.0)
	add_supported_bridge(_world_geometry, Rect2(3180.0, -180.0, 1260.0, 40.0), 180.0, _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(3820.0, -180.0), Vector2(56.0, 48.0), "neon_kiosk", "medium")
	_add_reflective_puddle(props_layer, Vector2(3520.0, -180.0), 160.0, COLOR_NEON_ACID)

	_spawn_bouncy_awning(_world_geometry, Vector2(4680.0, -120.0), Vector2(148.0, 26.0), Vector2(380.0, -880.0), 18.0)
	# Rascacielos comercial alto 1B aterrizado hasta kill_y con bóveda large y UpdraftFan #1
	add_grounded_building(_world_geometry, Rect2(5060.0, -340.0, 1840.0, 520.0), _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_MAGENTA, Color("#FF2A85", 0.24)))
	_spawn_vault_obstacle(_world_geometry, Vector2(5560.0, -340.0), Vector2(82.0, 60.0), "ac_billboard_unit", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(6200.0, -340.0), Vector2(54.0, 50.0), "server_rack", "medium")
	add_neon_vertical_sign_prop(props_layer, Vector2(5220.0, -352.0), "PULSE", COLOR_NEON_ACID, 150.0)

	# UpdraftFan #1 abriendo atajo aéreo de neón por Zipline #1 sobre el primer BreakableGlass
	_spawn_updraft_fan(_world_geometry, Vector2(6660.0, -340.0), Vector2(115.0, 380.0), 3050.0, -760.0)
	add_supported_bridge(_world_geometry, Rect2(6920.0, -560.0, 620.0, 32.0), -340.0, _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_zipline(_world_geometry, Vector2(7600.0, -610.0), Vector2(2150.0, 490.0), "neon")

	# Rampa de aceleración aterrizada hacia el 1er BreakableGlass
	add_sloped_roof_building(_world_geometry, Vector2(6900.0, -340.0), Vector2(8150.0, 0.0), 56.0, {"roof": COLOR_WET_ASPHALT, "fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})

	# Explanada con BreakableGlass #1 sobre puente apoyado + pasarela baja aterrizada si no llegó en Rush
	add_grounded_building(_world_geometry, Rect2(8150.0, 0.0, 420.0, 460.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	add_grounded_building(_world_geometry, Rect2(8420.0, 140.0, 1400.0, 420.0), _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_vault_obstacle(_world_geometry, Vector2(9180.0, 140.0), Vector2(46.0, 26.0), "cable_coil", "tiny")
	add_supported_bridge(_world_geometry, Rect2(8780.0, 0.0, 680.0, 38.0), 140.0, _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_spawn_breakable_glass(_world_geometry, Vector2(9020.0, 0.0), Vector2(24.0, 180.0))
	add_anchored_structure(_world_geometry, Rect2(9560.0, 68.0, 240.0, 28.0), 140.0, "balcony", _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))

	# Continuación aterrizada hacia Checkpoint 1 con conducto bajo anclado
	add_grounded_building(_world_geometry, Rect2(9760.0, 0.0, 1590.0, 520.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	add_anchored_structure(_world_geometry, Rect2(10020.0, -112.0, 540.0, 74.0), 0.0, "duct", {"fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})
	_add_reflective_puddle(props_layer, Vector2(9860.0, 0.0), 200.0, COLOR_NEON_CYAN)
	_add_sewer_steam(props_layer, Vector2(10720.0, 0.0))


# --- Tramo 2: El pozo de neón y rutas triples (25 % a 50 %, x = 11000..22000) ---

func _build_section_2_neon_well(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(11020.0, 0.0), 1)

	add_grounded_building(_world_geometry, Rect2(11350.0, 0.0, 1510.0, 520.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(12060.0, 0.0), Vector2(46.0, 34.0), "holo_projector", "small")
	_add_reflective_puddle(props_layer, Vector2(11820.0, 0.0), 180.0, COLOR_NEON_MAGENTA)

	# Callejón vertical entre 2 fachadas acristaladas húmedas (is_wet_wall = true -> 0.75 s) + 2 ElectrifiedNeon
	_add_wet_wall(_world_geometry, 12820.0, -980.0, 20.0, 36.0, -1)
	_add_wet_wall(_world_geometry, 12460.0, -1060.0, -120.0, 36.0, 1)
	_spawn_electrified_neon(_world_geometry, Vector2(12655.0, -340.0), Vector2(124.0, 38.0), 0.0, "NEON")
	_spawn_electrified_neon(_world_geometry, Vector2(12655.0, -700.0), Vector2(124.0, 38.0), 1.75, "VOLT")

	# Torre de salida del pozo aterrizada + rampa de lanzamiento aterrizada
	add_grounded_building(_world_geometry, Rect2(12856.0, -980.0, 1564.0, 620.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(13540.0, -980.0), Vector2(46.0, 34.0), "holo_projector", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(14080.0, -980.0), Vector2(46.0, 26.0), "cable_coil", "tiny")
	add_sloped_roof_building(_world_geometry, Vector2(14420.0, -980.0), Vector2(15440.0, -720.0), 56.0, {"roof": COLOR_WET_ASPHALT, "fill": COLOR_OFFICE_FLOOR, "trim": UIKit.COLOR_AMBER})

	# RUTA TRIPLE (x = 15440..19600):
	# Ruta baja aterrizada con BouncyAwning #3 de recuperación
	add_grounded_building(_world_geometry, Rect2(15680.0, -420.0, 2980.0, 520.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_MAGENTA, Color("#FF2A85", 0.22)))
	_spawn_vault_obstacle(_world_geometry, Vector2(17360.0, -420.0), Vector2(54.0, 50.0), "server_rack", "medium")
	_add_reflective_puddle(props_layer, Vector2(16850.0, -420.0), 210.0, COLOR_NEON_CYAN)
	_spawn_bouncy_awning(_world_geometry, Vector2(18940.0, -410.0), Vector2(150.0, 26.0), Vector2(360.0, -920.0), 18.0)

	# Ruta media: SwingBar #1 -> puente acristalado con pilares -> SwingBar #2
	_spawn_swing_bar(_world_geometry, Vector2(16180.0, -880.0), 112.0, 36.0)
	add_supported_bridge(_world_geometry, Rect2(16660.0, -760.0, 1720.0, 40.0), -420.0, _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(17520.0, -760.0), Vector2(56.0, 48.0), "neon_kiosk", "medium")
	_spawn_swing_bar(_world_geometry, Vector2(19000.0, -880.0), 112.0, 36.0)

	# Ruta alta exprés: pasarela de antenas anclada + Zipline #2 de neón volando entre rascacielos
	add_anchored_structure(_world_geometry, Rect2(17120.0, -960.0, 520.0, 30.0), -760.0, "billboard", _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_zipline(_world_geometry, Vector2(17680.0, -1010.0), Vector2(2040.0, 220.0), "neon")

	# Rascacielos de reunión hacia Checkpoint 2 aterrizado
	add_grounded_building(_world_geometry, Rect2(19540.0, -720.0, 2860.0, 520.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_add_wet_wall(_world_geometry, 20640.0, -1040.0, -810.0, 32.0, -1)
	_spawn_vault_obstacle(_world_geometry, Vector2(20120.0, -720.0), Vector2(46.0, 26.0), "cable_coil", "tiny")
	_spawn_vault_obstacle(_world_geometry, Vector2(21240.0, -720.0), Vector2(74.0, 62.0), "satellite_dish", "large")
	add_neon_vertical_sign_prop(props_layer, Vector2(21780.0, -732.0), "SYNTH", COLOR_NEON_CYAN, 152.0)
	_add_hanging_cables(props_layer, Vector2(19800.0, -880.0), 820.0)


# --- Tramo 3: Oficinas en cascada (50 % a 75 %, x = 22000..33000) ---

func _build_section_3_cascading_offices(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(22020.0, -720.0), 2)

	# Torre corporativa piso 1 aterrizada + conducto anclado + rampa + BreakableGlass #2
	add_grounded_building(_world_geometry, Rect2(22400.0, -720.0, 1520.0, 520.0), _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_CYAN))
	add_anchored_structure(_world_geometry, Rect2(22680.0, -840.0, 560.0, 82.0), -720.0, "duct", {"fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})
	_spawn_vault_obstacle(_world_geometry, Vector2(23560.0, -720.0), Vector2(54.0, 50.0), "server_rack", "medium")
	add_sloped_roof_building(_world_geometry, Vector2(23920.0, -720.0), Vector2(24500.0, -580.0), 54.0, {"roof": COLOR_OFFICE_FLOOR, "fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})
	add_grounded_building(_world_geometry, Rect2(24500.0, -580.0, 540.0, 480.0), _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_CYAN))
	add_anchored_structure(_world_geometry, Rect2(24620.0, -664.0, 120.0, 26.0), -580.0, "balcony", _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_breakable_glass(_world_geometry, Vector2(24860.0, -580.0), Vector2(24.0, 180.0))

	# Caída 1 de 380 px (> 360 px -> Roll +20 %) hacia Piso corporativo 2 aterrizado
	add_grounded_building(_world_geometry, Rect2(25140.0, -200.0, 3320.0, 520.0), _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_MAGENTA, Color("#FF2A85", 0.24)))
	add_anchored_structure(_world_geometry, Rect2(25940.0, -322.0, 620.0, 84.0), -200.0, "duct", {"fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})
	_add_reflective_puddle(props_layer, Vector2(26800.0, -200.0), 180.0, COLOR_NEON_CYAN)

	# UpdraftFan #2 abriendo ruta superior por techo de oficinas con bóvedas sobre los cristales #3 y #4
	_spawn_updraft_fan(_world_geometry, Vector2(26720.0, -200.0), Vector2(110.0, 360.0), 3050.0, -760.0)
	add_supported_bridge(_world_geometry, Rect2(27060.0, -450.0, 1340.0, 32.0), -200.0, _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_vault_obstacle(_world_geometry, Vector2(27680.0, -450.0), Vector2(46.0, 34.0), "holo_projector", "small")

	# BreakableGlass #3 y #4 en cadena con repisas ancladas anti-bloqueo
	add_anchored_structure(_world_geometry, Rect2(27020.0, -284.0, 120.0, 26.0), -200.0, "balcony", _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_breakable_glass(_world_geometry, Vector2(27280.0, -200.0), Vector2(24.0, 180.0))
	add_anchored_structure(_world_geometry, Rect2(27900.0, -284.0, 120.0, 26.0), -200.0, "balcony", _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_ACID))
	_spawn_breakable_glass(_world_geometry, Vector2(28160.0, -200.0), Vector2(24.0, 180.0))

	# Caída 2 de 380 px (> 360 px -> Roll +20 %) hacia Piso corporativo 3 y terrazas aterrizadas
	add_grounded_building(_world_geometry, Rect2(28560.0, 180.0, 3180.0, 460.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	add_anchored_structure(_world_geometry, Rect2(29440.0, 58.0, 640.0, 84.0), 180.0, "duct", {"fill": COLOR_OFFICE_CEILING, "trim": UIKit.COLOR_AMBER})
	_spawn_vault_obstacle(_world_geometry, Vector2(30680.0, 180.0), Vector2(82.0, 60.0), "ac_billboard_unit", "large")
	_add_reflective_puddle(props_layer, Vector2(31120.0, 180.0), 220.0, COLOR_NEON_MAGENTA)
	_add_sewer_steam(props_layer, Vector2(31520.0, 180.0))

	# Terraza aterrizada hacia Checkpoint 3 (hueco 320 px)
	add_grounded_building(_world_geometry, Rect2(32060.0, 180.0, 1340.0, 460.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(32540.0, 180.0), Vector2(56.0, 48.0), "neon_kiosk", "medium")
	add_neon_vertical_sign_prop(props_layer, Vector2(32240.0, 168.0), "LINK", COLOR_NEON_MAGENTA, 144.0)


# --- Tramo 4: Carrera sobre el viaducto con 3 rutas finales (75 % a 100 %, x = 33000..44800) ---

func _build_section_4_viaduct_rush(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(33020.0, 180.0), 3)
	add_route_branch_signpost(
		props_layer,
		Vector2(33220.0, 180.0),
		"AZOTEA ANTENA",
		"TERRAZA PRINCIPAL",
		"VESTÍBULO INFERIOR"
	)

	# Viaducto sostenido por pilares masivos hasta kill_y
	add_supported_bridge(_world_geometry, Rect2(33400.0, 180.0, 1260.0, 52.0), kill_y + 120.0, _style_neon(COLOR_VIADUCT_DECK, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(33880.0, 180.0), Vector2(54.0, 50.0), "server_rack", "medium")
	_add_reflective_puddle(props_layer, Vector2(34220.0, 180.0), 200.0, COLOR_NEON_ACID)

	# RUTA MEDIA (viaducto/barras): 3 SwingBar encadenadas sobre el tráfico nocturno + pilares bajos
	_spawn_swing_bar(_world_geometry, Vector2(35120.0, 20.0), 112.0, 36.0)
	_spawn_swing_bar(_world_geometry, Vector2(36080.0, 0.0), 112.0, 36.0)
	_spawn_swing_bar(_world_geometry, Vector2(37040.0, -20.0), 112.0, 36.0)

	add_supported_bridge(_world_geometry, Rect2(35500.0, 340.0, 240.0, 48.0), kill_y + 120.0, _style_neon(COLOR_VIADUCT_DECK, COLOR_NEON_MAGENTA))
	add_supported_bridge(_world_geometry, Rect2(36460.0, 340.0, 240.0, 48.0), kill_y + 120.0, _style_neon(COLOR_VIADUCT_DECK, COLOR_NEON_MAGENTA))

	# Autopista de viaducto apoyada con pilares sobre el pasillo sub-viaducto + 2 ElectrifiedNeon sincronizados
	add_supported_bridge(_world_geometry, Rect2(37540.0, 180.0, 5720.0, 56.0), 540.0, _style_neon(COLOR_VIADUCT_DECK, COLOR_NEON_CYAN))
	_spawn_vault_obstacle(_world_geometry, Vector2(38120.0, 180.0), Vector2(46.0, 26.0), "cable_coil", "tiny")
	_spawn_electrified_neon(_world_geometry, Vector2(38650.0, 146.0), Vector2(132.0, 40.0), 0.0, "CYBER")
	_spawn_electrified_neon(_world_geometry, Vector2(39750.0, 146.0), Vector2(132.0, 40.0), 0.35, "PULSE")
	_spawn_vault_obstacle(_world_geometry, Vector2(40380.0, 180.0), Vector2(74.0, 62.0), "satellite_dish", "large")
	_add_reflective_puddle(props_layer, Vector2(39180.0, 180.0), 230.0, COLOR_NEON_MAGENTA)
	_add_sewer_steam(props_layer, Vector2(40280.0, 180.0))

	# RUTA ALTA (aérea/Rush): BouncyAwning + pasarela acristalada con BreakableGlass #5 + Zipline #3 de neón -> azotea superior (y=80)
	_spawn_bouncy_awning(_world_geometry, Vector2(40860.0, 168.0), Vector2(148.0, 26.0), Vector2(460.0, -880.0), 18.0)
	add_supported_bridge(_world_geometry, Rect2(41440.0, -60.0, 1720.0, 36.0), 180.0, _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_CYAN))
	_spawn_breakable_glass(_world_geometry, Vector2(42460.0, -60.0), Vector2(24.0, 180.0))
	_spawn_zipline(_world_geometry, Vector2(42680.0, -120.0), Vector2(1140.0, 175.0), "neon")

	# RUTA BAJA (sub-viaducto/wall-jump): pasillo técnico inferior con Slide bajo anuncios, paredes húmedas y BouncyAwning final
	add_grounded_building(_world_geometry, Rect2(37480.0, 540.0, 5420.0, 340.0), _style_neon(COLOR_OFFICE_CEILING, COLOR_NEON_MAGENTA, Color("#FF2A85", 0.20)))
	add_anchored_structure(_world_geometry, Rect2(38560.0, 426.0, 820.0, 76.0), 540.0, "duct", {"fill": COLOR_WET_ASPHALT, "trim": UIKit.COLOR_AMBER})
	_spawn_vault_obstacle(_world_geometry, Vector2(40040.0, 540.0), Vector2(46.0, 34.0), "holo_projector", "small")
	_add_wet_wall(_world_geometry, 40780.0, 260.0, 468.0, 32.0, -1)
	_add_wet_wall(_world_geometry, 41140.0, 260.0, 468.0, 32.0, 1)
	_spawn_bouncy_awning(_world_geometry, Vector2(43080.0, 528.0), Vector2(148.0, 26.0), Vector2(440.0, -560.0), 18.0)

	# Torre central de comunicaciones en 3 niveles (Azotea y=80 / Terraza y=330 / Vestíbulo y=540) + FinishBeacon multi-ruta
	_build_communications_tower_finish(props_layer, 43480.0, 330.0)
	_spawn_finish_beacon(_world_geometry, Vector2(44180.0, 540.0), 620.0, 190.0, 440.0, true)


func _build_communications_tower_finish(props_layer: Parallax2D, start_x: float, deck_y: float) -> void:
	var lower_vestibule_y: float = deck_y + 210.0
	var upper_antenna_y: float = deck_y - 250.0

	# Nivel inferior (Ruta baja): vestíbulo aterrizado hasta kill_y
	add_grounded_building(_world_geometry, Rect2(start_x, lower_vestibule_y, 1600.0, 340.0), _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_MAGENTA))
	# Nivel medio (Ruta media): terraza principal acristalada apoyada sobre pilares hacia el vestíbulo
	add_supported_bridge(_world_geometry, Rect2(start_x, deck_y, 1600.0, 44.0), lower_vestibule_y, _style_neon(COLOR_WET_ASPHALT, COLOR_NEON_CYAN))
	# Nivel superior (Ruta alta): azotea de la antena superior apoyada sobre la terraza
	add_supported_bridge(_world_geometry, Rect2(start_x, upper_antenna_y, 1600.0, 36.0), deck_y, _style_neon(COLOR_OFFICE_FLOOR, COLOR_NEON_ACID))
	_add_reflective_puddle(props_layer, Vector2(start_x + 320.0, deck_y), 240.0, COLOR_NEON_CYAN)

	var tower_x: float = start_x + 920.0
	var spire: Polygon2D = Polygon2D.new()
	spire.name = "CommTowerSpire"
	spire.color = Color("#121B2B", 0.95)
	spire.polygon = PackedVector2Array([
		Vector2(tower_x - 75.0, upper_antenna_y),
		Vector2(tower_x - 36.0, upper_antenna_y - 320.0),
		Vector2(tower_x + 36.0, upper_antenna_y - 320.0),
		Vector2(tower_x + 75.0, upper_antenna_y),
	])
	props_layer.add_child(spire)

	var antenna: Line2D = Line2D.new()
	antenna.width = 5.0
	antenna.default_color = COLOR_NEON_CYAN
	antenna.points = PackedVector2Array([
		Vector2(tower_x, upper_antenna_y - 320.0),
		Vector2(tower_x, upper_antenna_y - 520.0),
	])
	props_layer.add_child(antenna)

	var badge: Label = UIKit.create_label("CENTRAL COMM TOWER · SECTOR 02", 16, COLOR_NEON_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
	badge.position = Vector2(tower_x - 160.0, upper_antenna_y - 210.0)
	badge.size = Vector2(320.0, 30.0)
	props_layer.add_child(badge)

	for tag_cfg: Dictionary in [
		{"txt": "RUTA ALTA · AZOTEA ANTENA", "y": upper_antenna_y - 30.0, "col": COLOR_NEON_ACID},
		{"txt": "RUTA MEDIA · TERRAZA", "y": deck_y - 30.0, "col": COLOR_NEON_CYAN},
		{"txt": "RUTA BAJA · VESTÍBULO", "y": lower_vestibule_y - 30.0, "col": COLOR_NEON_MAGENTA},
	]:
		var lbl: Label = UIKit.create_label(str(tag_cfg["txt"]), 12, tag_cfg["col"] as Color, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.position = Vector2(start_x + 42.0, float(tag_cfg["y"]))
		lbl.size = Vector2(240.0, 22.0)
		props_layer.add_child(lbl)


# --- Helpers de construcción exclusivos de Nivel 2 ---

func _add_wet_wall(
	parent_node: Node,
	x_pos: float,
	y_top: float,
	y_bottom: float,
	width: float,
	climb_side_dir: int
) -> StaticBody2D:
	var safe_w: float = maxf(width, 28.0)
	var height: float = maxf(y_bottom - y_top, 64.0)

	var body: StaticBody2D = StaticBody2D.new()
	body.name = "WetGlassWall_%d" % wet_walls.size()
	body.collision_layer = SignalBus.LAYER_PAREDES
	body.collision_mask = 0
	body.position = Vector2(x_pos, y_top)
	body.set_meta("is_wet_wall", true)
	parent_node.add_child(body)
	wet_walls.append(body)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(safe_w, height)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.shape = shape
	col.position = Vector2(safe_w * 0.5, height * 0.5)
	body.add_child(col)

	var facade: Polygon2D = Polygon2D.new()
	facade.color = COLOR_WET_GLASS_WALL
	facade.polygon = PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(safe_w, 0.0),
		Vector2(safe_w, height),
		Vector2(0.0, height),
	])
	body.add_child(facade)

	var edge_x: float = 1.5 if climb_side_dir < 0 else (safe_w - 1.5)
	var glow: Line2D = Line2D.new()
	glow.width = 7.0
	glow.default_color = Color(COLOR_NEON_CYAN.r, COLOR_NEON_CYAN.g, COLOR_NEON_CYAN.b, 0.45)
	glow.points = PackedVector2Array([Vector2(edge_x, 0.0), Vector2(edge_x, height)])
	body.add_child(glow)

	var core: Line2D = Line2D.new()
	core.width = 3.0
	core.default_color = COLOR_WALL_EDGE_WHITE
	core.points = PackedVector2Array([Vector2(edge_x, 0.0), Vector2(edge_x, height)])
	body.add_child(core)

	return body


func _spawn_breakable_glass(parent_node: Node, pos: Vector2, p_size: Vector2) -> BreakableGlass:
	var packed: PackedScene = ResourceLoader.load(BREAKABLE_GLASS_SCENE_PATH) as PackedScene
	var glass: BreakableGlass = packed.instantiate() as BreakableGlass
	glass.position = pos
	glass.panel_size = p_size
	parent_node.add_child(glass)
	breakable_glasses.append(glass)
	return glass


func _spawn_electrified_neon(
	parent_node: Node,
	pos: Vector2,
	s_size: Vector2,
	phase_offset: float = 0.0,
	label_text: String = "CYBER"
) -> ElectrifiedNeon:
	var packed: PackedScene = ResourceLoader.load(ELECTRIFIED_NEON_SCENE_PATH) as PackedScene
	var neon: ElectrifiedNeon = packed.instantiate() as ElectrifiedNeon
	neon.position = pos
	neon.sign_size = s_size
	neon.phase_offset_sec = phase_offset
	neon.neon_label = label_text
	parent_node.add_child(neon)
	electrified_neons.append(neon)
	return neon


func _spawn_bouncy_awning(
	parent_node: Node,
	pos: Vector2,
	a_size: Vector2,
	bounce_vel: Vector2,
	boost_pct: float = 18.0
) -> BouncyAwning:
	var packed: PackedScene = ResourceLoader.load(BOUNCY_AWNING_SCENE_PATH) as PackedScene
	var awning: BouncyAwning = packed.instantiate() as BouncyAwning
	awning.position = pos
	awning.awning_size = a_size
	awning.bounce_velocity = bounce_vel
	awning.momentum_boost = boost_pct
	parent_node.add_child(awning)
	bouncy_awnings.append(awning)
	return awning


func _add_reflective_puddle(parent_node: Node, pos: Vector2, width_px: float, tint: Color) -> void:
	var puddle: Polygon2D = Polygon2D.new()
	puddle.position = pos
	puddle.color = Color(tint.r, tint.g, tint.b, 0.28)
	puddle.polygon = PackedVector2Array([
		Vector2(-width_px * 0.5, 2.0),
		Vector2(width_px * 0.5, 2.0),
		Vector2(width_px * 0.42, 7.0),
		Vector2(-width_px * 0.42, 7.0),
	])
	parent_node.add_child(puddle)

	var sheen: Line2D = Line2D.new()
	sheen.width = 2.0
	sheen.default_color = Color(tint.r, tint.g, tint.b, 0.72)
	sheen.points = PackedVector2Array([
		pos + Vector2(-width_px * 0.36, 1.5),
		pos + Vector2(width_px * 0.36, 1.5),
	])
	parent_node.add_child(sheen)


func _add_sewer_steam(parent_node: Node, base_pos: Vector2) -> void:
	var steam: CPUParticles2D = CPUParticles2D.new()
	steam.name = "SewerSteamParticles"
	steam.position = base_pos + Vector2(0.0, -4.0)
	steam.amount = 16
	steam.lifetime = 1.2
	steam.emitting = true
	steam.direction = Vector2(0.15, -1.0)
	steam.spread = 22.0
	steam.gravity = Vector2(20.0, -35.0)
	steam.initial_velocity_min = 65.0
	steam.initial_velocity_max = 135.0
	steam.scale_amount_min = 9.0
	steam.scale_amount_max = 20.0
	steam.color = Color("#9BE7FF", 0.22)
	parent_node.add_child(steam)


func _add_hanging_cables(parent_node: Node, start_pos: Vector2, span_px: float) -> void:
	var cable: Line2D = Line2D.new()
	cable.width = 2.0
	cable.default_color = Color("#0A0F1A", 0.85)
	cable.points = PackedVector2Array([
		start_pos,
		start_pos + Vector2(span_px * 0.35, 36.0),
		start_pos + Vector2(span_px * 0.65, 38.0),
		start_pos + Vector2(span_px, 4.0),
	])
	parent_node.add_child(cable)
