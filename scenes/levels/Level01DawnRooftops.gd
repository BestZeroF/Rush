class_name Level01DawnRooftops
extends LevelBase

## Nivel 1: azoteas del alba (128 BPM · 95 / 75 / 58 / 48 s · ~34 140 px).
## Rediseño arquitectónico Fase 5: cero plataformas flotantes (edificios aterrizados hasta kill_y,
## pasarelas con cerchas/pilares, balcones con ménsulas, carteles con armazón),
## verticalidad en 3 rutas, bóvedas de 3 tamaños (small/medium/large), Zipline, UpdraftFan, SteamVent
## y deslizamiento final acelerado sobre pendiente descendente bajo pasarela de acero.

const COLOR_SKY_LAVENDER: Color = Color("#4B476B")
const COLOR_SKY_ORANGE: Color = Color("#E58A52")
const COLOR_SKY_GOLD: Color = Color("#F6C77A")
const COLOR_CONCRETE_WARM: Color = Color("#46424A")
const COLOR_BRICK_WORN: Color = Color("#5B3A35")
const COLOR_RUST_METAL: Color = Color("#6B4232")
const COLOR_SHEET_METAL: Color = Color("#505A66")
const COLOR_DUCT_STEEL: Color = Color("#343C48")
const COLOR_ROOF_TRIM: Color = Color("#C2B8B0")
const COLOR_DAWN_WINDOW: Color = Color("#E59A5A", 0.36)

var _world_geometry: Node2D = null
var _pigeon_flocks: Array[PigeonFlock] = []


class PigeonFlock:
	extends ResettableObstacle

	const TRIGGER_RADIUS_PX: float = 240.0
	var _flushed: bool = false
	var _flight_time: float = 0.0
	var _birds: Array[Polygon2D] = []
	var _bird_offsets: Array[Vector2] = []
	var _bird_velocities: Array[Vector2] = []

	func _ready() -> void:
		super._ready()
		var offsets: Array[Vector2] = [
			Vector2(-24.0, -4.0),
			Vector2(-6.0, -4.0),
			Vector2(14.0, -4.0),
			Vector2(30.0, -4.0),
		]
		var vels: Array[Vector2] = [
			Vector2(130.0, -210.0),
			Vector2(175.0, -250.0),
			Vector2(95.0, -230.0),
			Vector2(210.0, -195.0),
		]
		for i: int in range(offsets.size()):
			var bird: Polygon2D = Polygon2D.new()
			bird.color = Color("#DDE4EE")
			bird.polygon = PackedVector2Array([
				Vector2(-7.0, 0.0),
				Vector2(0.0, -5.0),
				Vector2(8.0, -1.0),
				Vector2(0.0, 2.0),
			])
			bird.position = offsets[i]
			add_child(bird)
			_birds.append(bird)
			_bird_offsets.append(offsets[i])
			_bird_velocities.append(vels[i])

	func check_player_proximity(player_pos: Vector2) -> void:
		if _flushed:
			return
		if global_position.distance_to(player_pos) <= TRIGGER_RADIUS_PX:
			_flushed = true
			_flight_time = 0.0

	func _process(delta: float) -> void:
		if not _flushed:
			return
		_flight_time += delta
		var alpha: float = clampf(1.0 - (_flight_time / 2.2), 0.0, 1.0)
		for i: int in range(_birds.size()):
			var bird: Polygon2D = _birds[i]
			var vel: Vector2 = _bird_velocities[i]
			var flap: float = sin(_flight_time * 22.0 + float(i) * 1.4) * 28.0
			bird.position += Vector2(vel.x, vel.y + flap) * delta
			bird.modulate = Color(1.0, 1.0, 1.0, alpha)

	func reset() -> void:
		_flushed = false
		_flight_time = 0.0
		for i: int in range(_birds.size()):
			_birds[i].position = _bird_offsets[i]
			_birds[i].modulate = Color.WHITE


func _init() -> void:
	level_id = "level_01"
	level_start_x = 180.0
	level_finish_x = 34320.0
	kill_y = 1200.0
	player_spawn_position = Vector2(180.0, 0.0)


func _build_level_geometry() -> void:
	vault_obstacles.clear()
	scaffolds.clear()
	checkpoints.clear()
	swing_bars.clear()
	ziplines.clear()
	updraft_fans.clear()
	steam_vents.clear()
	_pigeon_flocks.clear()

	_world_geometry = Node2D.new()
	_world_geometry.name = "LevelGeometry"
	add_child(_world_geometry)

	var props_layer: Parallax2D = _build_parallax_layers()
	_build_section_1_dawn_rhythm(props_layer)
	_build_section_2_sheet_metal_descent(props_layer)
	_build_section_3_boilers_and_scaffolds(props_layer)
	_build_section_4_station_sprint(props_layer)


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if player != null and is_instance_valid(player):
		for flock: PigeonFlock in _pigeon_flocks:
			if is_instance_valid(flock):
				flock.check_player_proximity(player.global_position)


func _style_dawn(fill_col: Color, trim_col: Color = COLOR_ROOF_TRIM) -> Dictionary:
	return {
		"fill": fill_col,
		"trim": trim_col,
		"window": COLOR_DAWN_WINDOW,
		"pipe": Color("#2E2A33"),
		"accent_glow": Color("#F6C77A", 0.30),
	}


# --- 4 capas Parallax2D en paleta amanecer industrial ---

func _build_parallax_layers() -> Parallax2D:
	parallax_layers.clear()

	var sky_layer: Parallax2D = Parallax2D.new()
	sky_layer.name = "ParallaxLayer1_Sky"
	sky_layer.scroll_scale = Vector2(0.06, 0.03)
	sky_layer.repeat_size = Vector2(1800.0, 0.0)
	sky_layer.repeat_times = 2
	sky_layer.z_index = -30
	add_child(sky_layer)
	parallax_layers.append(sky_layer)

	var sky_rect: TextureRect = TextureRect.new()
	sky_rect.texture = UIKit.create_vertical_gradient_texture(
		COLOR_SKY_LAVENDER,
		COLOR_SKY_ORANGE,
		COLOR_SKY_GOLD,
		320
	)
	sky_rect.position = Vector2(-400.0, -900.0)
	sky_rect.size = Vector2(1800.0, 2300.0)
	sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_rect)

	var sun: Polygon2D = _create_circle_poly(Vector2(1040.0, -140.0), 150.0, 24, Color("#FFE29A", 0.42))
	sky_layer.add_child(sun)

	for cloud_x: float in [120.0, 680.0, 1280.0]:
		var cloud: Polygon2D = Polygon2D.new()
		cloud.color = Color("#F59E6C", 0.36)
		cloud.polygon = PackedVector2Array([
			Vector2(cloud_x, -260.0),
			Vector2(cloud_x + 280.0, -260.0),
			Vector2(cloud_x + 330.0, -225.0),
			Vector2(cloud_x - 35.0, -225.0),
		])
		sky_layer.add_child(cloud)

	var far_layer: Parallax2D = Parallax2D.new()
	far_layer.name = "ParallaxLayer2_FarIndustry"
	far_layer.scroll_scale = Vector2(0.18, 0.08)
	far_layer.repeat_size = Vector2(1800.0, 0.0)
	far_layer.repeat_times = 2
	far_layer.z_index = -20
	add_child(far_layer)
	parallax_layers.append(far_layer)

	var far_poly: Polygon2D = Polygon2D.new()
	far_poly.color = Color("#3A3548", 0.85)
	far_poly.polygon = PackedVector2Array([
		Vector2(0.0, 1400.0),
		Vector2(0.0, 40.0),
		Vector2(180.0, 40.0),
		Vector2(180.0, -140.0),
		Vector2(214.0, -140.0),
		Vector2(214.0, 40.0),
		Vector2(420.0, 40.0),
		Vector2(420.0, -70.0),
		Vector2(690.0, -70.0),
		Vector2(690.0, 20.0),
		Vector2(940.0, 20.0),
		Vector2(940.0, -175.0),
		Vector2(972.0, -175.0),
		Vector2(972.0, 20.0),
		Vector2(1240.0, 20.0),
		Vector2(1240.0, -90.0),
		Vector2(1540.0, -90.0),
		Vector2(1540.0, 15.0),
		Vector2(1800.0, 15.0),
		Vector2(1800.0, 1400.0),
	])
	far_layer.add_child(far_poly)

	var far_crane: Line2D = Line2D.new()
	far_crane.width = 5.0
	far_crane.default_color = Color("#3A3548", 0.90)
	far_crane.points = PackedVector2Array([
		Vector2(1410.0, -90.0),
		Vector2(1410.0, -330.0),
		Vector2(1170.0, -300.0),
		Vector2(1520.0, -300.0),
	])
	far_layer.add_child(far_crane)

	var mid_layer: Parallax2D = Parallax2D.new()
	mid_layer.name = "ParallaxLayer3_MidApartments"
	mid_layer.scroll_scale = Vector2(0.42, 0.18)
	mid_layer.repeat_size = Vector2(1800.0, 0.0)
	mid_layer.repeat_times = 2
	mid_layer.z_index = -10
	add_child(mid_layer)
	parallax_layers.append(mid_layer)

	var mid_blocks: Array[Vector4] = [
		Vector4(0.0, 120.0, 380.0, 1300.0),
		Vector4(430.0, 60.0, 340.0, 1360.0),
		Vector4(840.0, 150.0, 410.0, 1270.0),
		Vector4(1320.0, 85.0, 430.0, 1335.0),
	]
	for blk: Vector4 in mid_blocks:
		var b_poly: Polygon2D = Polygon2D.new()
		b_poly.color = Color("#312A36", 0.90)
		b_poly.polygon = PackedVector2Array([
			Vector2(blk.x, blk.y),
			Vector2(blk.x + blk.z, blk.y),
			Vector2(blk.x + blk.z, blk.y + blk.w),
			Vector2(blk.x, blk.y + blk.w),
		])
		mid_layer.add_child(b_poly)

		var antenna: Line2D = Line2D.new()
		antenna.width = 2.5
		antenna.default_color = Color("#544A5E")
		antenna.points = PackedVector2Array([
			Vector2(blk.x + blk.z * 0.5, blk.y),
			Vector2(blk.x + blk.z * 0.5, blk.y - 68.0),
		])
		mid_layer.add_child(antenna)

	var props_layer: Parallax2D = Parallax2D.new()
	props_layer.name = "ParallaxLayer4_PlayableProps"
	props_layer.scroll_scale = Vector2(1.0, 1.0)
	props_layer.repeat_size = Vector2.ZERO
	props_layer.z_index = -2
	add_child(props_layer)
	parallax_layers.append(props_layer)

	return props_layer


# --- Tramo 1: Despertar del ritmo (0 % a 25 %, x = 0..8500) ---

func _build_section_1_dawn_rhythm(props_layer: Parallax2D) -> void:
	# Edificio industrial 1A aterrizado hasta kill_y con catálogo exclusivo Nivel 1 (tiny/small/medium/large)
	add_grounded_building(_world_geometry, Rect2(-200.0, 0.0, 3600.0, 520.0), _style_dawn(COLOR_CONCRETE_WARM))
	_spawn_vault_obstacle(_world_geometry, Vector2(680.0, 0.0), Vector2(48.0, 26.0), "pipe_stack", "tiny")
	_spawn_vault_obstacle(_world_geometry, Vector2(1140.0, 0.0), Vector2(44.0, 32.0), "crate", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(1620.0, 0.0), Vector2(56.0, 44.0), "hvac", "medium")
	_spawn_vault_obstacle(_world_geometry, Vector2(2040.0, 0.0), Vector2(60.0, 44.0), "skylight", "medium")
	_spawn_vault_obstacle(_world_geometry, Vector2(2480.0, 0.0), Vector2(76.0, 64.0), "water_tank", "large")

	# Conducto metálico corto anclado a la azotea (38 px libres, no mata velocidad)
	add_anchored_structure(_world_geometry, Rect2(2860.0, -110.0, 290.0, 72.0), 0.0, "duct", {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_AMBER})

	# Balcón de recuperación con ménsulas ancladas a la fachada entre edificio 1A y 1B
	add_anchored_structure(_world_geometry, Rect2(3350.0, 138.0, 460.0, 30.0), 260.0, "balcony", {"fill": COLOR_BRICK_WORN, "trim": UIKit.COLOR_AMBER})
	add_anchored_structure(_world_geometry, Rect2(3680.0, 68.0, 130.0, 28.0), 138.0, "balcony", {"fill": COLOR_CONCRETE_WARM, "trim": COLOR_ROOF_TRIM})

	# Edificio 1B aterrizado + UpdraftFan abriendo ruta superior por pasarela con cerchas + Zipline #1
	add_grounded_building(_world_geometry, Rect2(3680.0, 0.0, 2520.0, 520.0), _style_dawn(COLOR_BRICK_WORN))
	_spawn_updraft_fan(_world_geometry, Vector2(4060.0, 0.0), Vector2(120.0, 360.0), 3050.0, -760.0)
	# Ruta alta sobre pasarela apoyada en pilares sobre 1B -> Zipline industrial #1 hacia edificio 1C
	add_supported_bridge(_world_geometry, Rect2(4300.0, -250.0, 1460.0, 34.0), 0.0, {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_CYAN})
	_spawn_vault_obstacle(_world_geometry, Vector2(4740.0, -250.0), Vector2(44.0, 32.0), "crate", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(5320.0, -250.0), Vector2(64.0, 46.0), "solar_array", "medium")
	_spawn_zipline(_world_geometry, Vector2(5820.0, -320.0), Vector2(960.0, 195.0), "industrial")

	# Ruta base sobre edificio 1B
	_spawn_vault_obstacle(_world_geometry, Vector2(4650.0, 0.0), Vector2(62.0, 60.0), "chimney", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(5160.0, 0.0), Vector2(46.0, 34.0), "roof_hatch", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(5680.0, 0.0), Vector2(56.0, 44.0), "hvac", "medium")

	# Edificio 1C aterrizado hasta Checkpoint 1
	add_grounded_building(_world_geometry, Rect2(6480.0, -24.0, 2420.0, 540.0), _style_dawn(COLOR_CONCRETE_WARM))
	_spawn_vault_obstacle(_world_geometry, Vector2(7040.0, -24.0), Vector2(48.0, 26.0), "pipe_stack", "tiny")
	_spawn_vault_obstacle(_world_geometry, Vector2(7620.0, -24.0), Vector2(56.0, 44.0), "hvac", "medium")
	_spawn_vault_obstacle(_world_geometry, Vector2(8140.0, -24.0), Vector2(46.0, 34.0), "roof_hatch", "small")

	_add_decorative_billboard(props_layer, Vector2(480.0, 0.0), "DAWN STEEL CO.")
	add_rooftop_antenna_prop(props_layer, Vector2(3280.0, 0.0), 124.0, Color("#564D5E"), Color("#FFB300", 0.85))
	add_rooftop_antenna_prop(props_layer, Vector2(6660.0, -24.0), 118.0, Color("#564D5E"), Color("#FFB300", 0.85))
	add_hanging_cables_prop(props_layer, Vector2(3280.0, -108.0), Vector2(3820.0, -78.0), 38.0, Color("#2A2530", 0.78))
	_add_decorative_clothesline(props_layer, Vector2(3980.0, 0.0), 260.0)
	_add_pigeon_flock(props_layer, Vector2(640.0, 0.0))
	_add_pigeon_flock(props_layer, Vector2(2620.0, 0.0))
	_add_pigeon_flock(props_layer, Vector2(8050.0, -24.0))


# --- Tramo 2: Descenso en lámina y 3 rutas (25 % a 50 %, x = 8500..17000) ---

func _build_section_2_sheet_metal_descent(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(8520.0, -24.0), 1)

	# Galpón inclinado #1 aterrizado (~19.5° descendente para acelerar en Slide)
	add_sloped_roof_building(_world_geometry, Vector2(8900.0, -24.0), Vector2(9900.0, 330.0), 48.0, {"roof": COLOR_SHEET_METAL, "fill": COLOR_CONCRETE_WARM, "trim": UIKit.COLOR_AMBER})

	# Edificio intermedio aterrizado
	add_grounded_building(_world_geometry, Rect2(9900.0, 330.0, 650.0, 420.0), _style_dawn(COLOR_CONCRETE_WARM))
	_spawn_vault_obstacle(_world_geometry, Vector2(10220.0, 330.0), Vector2(62.0, 60.0), "chimney", "large")

	# Galpón inclinado #2 aterrizado
	add_sloped_roof_building(_world_geometry, Vector2(10550.0, 330.0), Vector2(11500.0, 660.0), 48.0, {"roof": COLOR_SHEET_METAL, "fill": COLOR_BRICK_WORN, "trim": UIKit.COLOR_AMBER})

	# Edificio lanzadera aterrizado
	add_grounded_building(_world_geometry, Rect2(11500.0, 660.0, 560.0, 420.0), _style_dawn(COLOR_BRICK_WORN, UIKit.COLOR_AMBER))

	# 3 RUTAS ELEGIBLES sobre la avenida (x = 12060..15240):
	# Ruta 3 (baja): avenida/cornisa aterrizada (caída 380 px > 360 px -> premia Roll +20 %) con escalones apoyados
	add_grounded_building(_world_geometry, Rect2(12260.0, 1040.0, 2100.0, 260.0), _style_dawn(COLOR_CONCRETE_WARM, UIKit.COLOR_AMBER))
	add_supported_bridge(_world_geometry, Rect2(14450.0, 910.0, 310.0, 34.0), kill_y + 120.0, {"fill": COLOR_BRICK_WORN, "trim": COLOR_ROOF_TRIM})
	add_supported_bridge(_world_geometry, Rect2(14880.0, 780.0, 280.0, 34.0), kill_y + 120.0, {"fill": COLOR_BRICK_WORN, "trim": COLOR_ROOF_TRIM})

	# Ruta 2 (media): puente peatonal industrial con pilares bajando hasta la avenida inferior
	add_supported_bridge(_world_geometry, Rect2(12460.0, 620.0, 1180.0, 34.0), 1040.0, {"fill": COLOR_RUST_METAL, "trim": UIKit.COLOR_CYAN})
	add_supported_bridge(_world_geometry, Rect2(13960.0, 660.0, 980.0, 38.0), 1040.0, {"fill": COLOR_CONCRETE_WARM, "trim": COLOR_ROOF_TRIM})

	# Ruta 1 (alta): cartel publicitario con armazón triangular anclado al puente + Zipline #2 veloz entre azoteas
	add_anchored_structure(_world_geometry, Rect2(12720.0, 460.0, 620.0, 30.0), 620.0, "billboard", {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_CYAN})
	_spawn_zipline(_world_geometry, Vector2(13420.0, 410.0), Vector2(1820.0, 210.0), "industrial")

	# Edificio de reunión hacia Checkpoint 2 aterrizado
	add_grounded_building(_world_geometry, Rect2(15240.0, 660.0, 2960.0, 440.0), _style_dawn(COLOR_CONCRETE_WARM))
	_spawn_vault_obstacle(_world_geometry, Vector2(15820.0, 660.0), Vector2(60.0, 44.0), "skylight", "medium")
	_spawn_vault_obstacle(_world_geometry, Vector2(16460.0, 660.0), Vector2(64.0, 46.0), "solar_array", "medium")

	_add_decorative_billboard(props_layer, Vector2(13030.0, 460.0), "METRO EXPRESS")
	add_rooftop_antenna_prop(props_layer, Vector2(15420.0, 660.0), 130.0, Color("#564D5E"), Color("#FFB300", 0.80))
	_add_pigeon_flock(props_layer, Vector2(16520.0, 660.0))


# --- Tramo 3: Calderas, vapor reactivo y andamios (50 % a 75 %, x = 17000..25500) ---

func _build_section_3_boilers_and_scaffolds(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(17020.0, 660.0), 2)

	# Chorros de vapor reactivos (SteamVent) en zona de calderas + vapor decorativo
	_spawn_steam_vent(_world_geometry, Vector2(17480.0, 660.0), 150.0, 42.0, Vector2.UP, 0.0)
	_spawn_steam_vent(_world_geometry, Vector2(17960.0, 660.0), 150.0, 42.0, Vector2.UP, 1.5)

	# UpdraftFan #2 abriendo ruta alta de pasarela de calderas + SwingBar industrial sobre el patio de andamios
	_spawn_updraft_fan(_world_geometry, Vector2(18120.0, 660.0), Vector2(115.0, 360.0), 3050.0, -760.0)
	add_supported_bridge(_world_geometry, Rect2(18420.0, 370.0, 740.0, 32.0), kill_y + 120.0, {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_AMBER})
	_spawn_swing_bar(_world_geometry, Vector2(19660.0, 290.0), 112.0, 36.0)

	# Ruta baja sobre 4 andamios colapsables (0.80 s)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(18540.0, 660.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19010.0, 648.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19480.0, 660.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19950.0, 648.0), Vector2(224.0, 24.0), 0.80)

	# Planta central de calderas aterrizada
	add_grounded_building(_world_geometry, Rect2(20320.0, 660.0, 2280.0, 440.0), _style_dawn(COLOR_RUST_METAL))
	_spawn_steam_vent(_world_geometry, Vector2(20720.0, 660.0), 155.0, 42.0, Vector2.UP, 0.75)
	_spawn_vault_obstacle(_world_geometry, Vector2(21180.0, 660.0), Vector2(62.0, 60.0), "chimney", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(21920.0, 660.0), Vector2(56.0, 44.0), "hvac", "medium")
	_add_steam_column(props_layer, Vector2(22360.0, 660.0))

	# Patio secundario con 2 andamios colapsables adicionales (0.80 s)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(22970.0, 650.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(23490.0, 650.0), Vector2(224.0, 24.0), 0.80)

	# Salida de calderas aterrizada hacia Checkpoint 3
	add_grounded_building(_world_geometry, Rect2(23880.0, 660.0, 1620.0, 440.0), _style_dawn(COLOR_CONCRETE_WARM))
	_spawn_vault_obstacle(_world_geometry, Vector2(24420.0, 660.0), Vector2(48.0, 26.0), "pipe_stack", "tiny")
	add_hanging_cables_prop(props_layer, Vector2(22560.0, 560.0), Vector2(23940.0, 580.0), 46.0, Color("#2A2530", 0.74))
	_add_steam_column(props_layer, Vector2(24650.0, 660.0))
	_add_pigeon_flock(props_layer, Vector2(25050.0, 660.0))


# --- Tramo 4: Sprint hacia la estación con 3 rutas finales (75 % a 100 %, x = 25500..35400) ---

func _build_section_4_station_sprint(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(25520.0, 660.0), 3)
	add_route_branch_signpost(
		props_layer,
		Vector2(25690.0, 660.0),
		"TECHO DEL TREN",
		"CUBIERTA MEDIA",
		"ANDÉN INFERIOR"
	)

	# Edificio terminal aterrizado con bóvedas variadas (incluye 4 water_tank consecutivos)
	add_grounded_building(_world_geometry, Rect2(25500.0, 660.0, 3900.0, 440.0), _style_dawn(COLOR_CONCRETE_WARM))
	# RUTA ALTA (velocidad/trucos): UpdraftFan + pasarela superior con bóvedas + tirolesa industrial al techo del tren
	_spawn_updraft_fan(_world_geometry, Vector2(25880.0, 660.0), Vector2(160.0, 400.0), 4400.0, -920.0)
	add_supported_bridge(_world_geometry, Rect2(26240.0, 420.0, 3020.0, 32.0), 660.0, {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_CYAN})
	_spawn_vault_obstacle(_world_geometry, Vector2(27120.0, 420.0), Vector2(44.0, 32.0), "crate", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(28240.0, 420.0), Vector2(60.0, 44.0), "skylight", "medium")

	# RUTA MEDIA (clásica/precisión): 4 water_tank + rampa aceleradora bajo pasarela + salto exacto 9 m (576 px)
	_spawn_vault_obstacle(_world_geometry, Vector2(26260.0, 660.0), Vector2(44.0, 32.0), "crate", "small")
	_spawn_vault_obstacle(_world_geometry, Vector2(26680.0, 660.0), Vector2(76.0, 64.0), "water_tank", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(27300.0, 660.0), Vector2(76.0, 64.0), "water_tank", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(27960.0, 660.0), Vector2(76.0, 64.0), "water_tank", "large")
	_spawn_vault_obstacle(_world_geometry, Vector2(28620.0, 660.0), Vector2(76.0, 64.0), "water_tank", "large")

	# Rampa descendente de lámina bajo pasarela de acero con soportes
	add_sloped_roof_building(_world_geometry, Vector2(29400.0, 660.0), Vector2(30600.0, 740.0), 54.0, {"roof": COLOR_SHEET_METAL, "fill": COLOR_CONCRETE_WARM, "trim": UIKit.COLOR_AMBER})
	add_anchored_structure(_world_geometry, Rect2(29520.0, 564.0, 900.0, 56.0), 700.0, "duct", {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_AMBER})

	# Continuación de Ruta Alta apoyada en pilares hasta tirolesa industrial #3 -> techo del tren (y = 620)
	add_supported_bridge(_world_geometry, Rect2(29620.0, 440.0, 2960.0, 30.0), 740.0, {"fill": COLOR_DUCT_STEEL, "trim": UIKit.COLOR_CYAN})
	_spawn_vault_obstacle(_world_geometry, Vector2(31080.0, 440.0), Vector2(64.0, 46.0), "solar_array", "medium")
	_spawn_zipline(_world_geometry, Vector2(32640.0, 400.0), Vector2(1500.0, 170.0), "industrial")

	# Pista de Ruta Media sostenida sobre pilares (deja paso libre inferior para la Ruta Baja)
	add_supported_bridge(_world_geometry, Rect2(30600.0, 740.0, 2900.0, 42.0), 956.0, {"fill": COLOR_CONCRETE_WARM, "trim": UIKit.COLOR_CYAN, "support": Color("#2E2A33")})
	_spawn_vault_obstacle(_world_geometry, Vector2(31320.0, 740.0), Vector2(64.0, 46.0), "solar_array", "medium")
	_spawn_vault_obstacle(_world_geometry, Vector2(31920.0, 740.0), Vector2(62.0, 60.0), "chimney", "large")
	add_rooftop_antenna_prop(props_layer, Vector2(33240.0, 740.0), 132.0, Color("#564D5E"), Color("#00E5FF", 0.85))

	# RUTA BAJA (técnica/andamios): balcón de servicio + corredor con SteamVent + 3 andamios (0.80 s) al andén inferior
	add_anchored_structure(_world_geometry, Rect2(30680.0, 854.0, 380.0, 28.0), 956.0, "balcony", {"fill": COLOR_BRICK_WORN, "trim": UIKit.COLOR_AMBER})
	add_grounded_building(_world_geometry, Rect2(31060.0, 956.0, 1300.0, 260.0), _style_dawn(COLOR_RUST_METAL, UIKit.COLOR_AMBER))
	_spawn_steam_vent(_world_geometry, Vector2(31680.0, 956.0), 145.0, 42.0, Vector2.UP, 0.35)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(32620.0, 956.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(33080.0, 956.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(33560.0, 956.0), Vector2(224.0, 24.0), 0.80)

	# Estación de tren elevado en 3 niveles (Techo y=620 / Tren y=788 / Andén y=956) + FinishBeacon multi-ruta
	_build_elevated_train_station(props_layer, 34076.0, 788.0)
	_spawn_finish_beacon(_world_geometry, Vector2(34320.0, 956.0), 520.0, 690.0, 870.0, true)


func _build_elevated_train_station(props_layer: Parallax2D, train_start_x: float, roof_y: float) -> void:
	var lower_platform_y: float = roof_y + 168.0
	var upper_roof_y: float = roof_y - 168.0

	# Nivel inferior (Ruta baja): andén aterrizado de la estación
	add_grounded_building(_world_geometry, Rect2(train_start_x - 30.0, lower_platform_y, 1400.0, 260.0), _style_dawn(Color("#323B48"), UIKit.COLOR_AMBER))
	# Nivel medio (Ruta media): cubierta transitable del tren elevado apoyada sobre pilares hacia el andén
	add_supported_bridge(_world_geometry, Rect2(train_start_x, roof_y, 1320.0, 46.0), lower_platform_y, {"fill": Color("#26303D"), "trim": UIKit.COLOR_CYAN, "trim_width": 5.0, "support": Color("#1E2530")})
	# Nivel superior (Ruta alta): techo transitable de la marquesina del tren sobre columnas de estación
	add_supported_bridge(_world_geometry, Rect2(train_start_x, upper_roof_y, 1320.0, 34.0), roof_y, {"fill": Color("#1F2633"), "trim": UIKit.COLOR_CYAN, "trim_width": 4.5, "support": Color("#18202B")})

	for car_idx: int in range(3):
		var car_x: float = train_start_x + 36.0 + float(car_idx) * 420.0
		for win_idx: int in range(5):
			var win: Polygon2D = Polygon2D.new()
			win.color = Color("#00E5FF", 0.50)
			var wx: float = car_x + float(win_idx) * 72.0
			win.polygon = PackedVector2Array([
				Vector2(wx, roof_y + 12.0),
				Vector2(wx + 52.0, roof_y + 12.0),
				Vector2(wx + 52.0, roof_y + 38.0),
				Vector2(wx, roof_y + 38.0),
			])
			props_layer.add_child(win)

	# Señalización luminosa de los 3 accesos de la estación
	for tag_cfg: Dictionary in [
		{"txt": "RUTA ALTA · TECHO TREN", "y": upper_roof_y - 30.0, "col": UIKit.COLOR_CYAN},
		{"txt": "RUTA MEDIA · CUBIERTA", "y": roof_y - 30.0, "col": UIKit.COLOR_WHITE},
		{"txt": "RUTA BAJA · ANDÉN", "y": lower_platform_y - 30.0, "col": UIKit.COLOR_AMBER},
	]:
		var lbl: Label = UIKit.create_label(str(tag_cfg["txt"]), 12, tag_cfg["col"] as Color, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.position = Vector2(train_start_x + 36.0, float(tag_cfg["y"]))
		lbl.size = Vector2(220.0, 22.0)
		props_layer.add_child(lbl)


# --- Helpers visuales de ambientación ---

func _add_steam_column(parent_node: Node, base_pos: Vector2) -> void:
	var pipe: Polygon2D = Polygon2D.new()
	pipe.color = COLOR_DUCT_STEEL
	pipe.position = base_pos
	pipe.polygon = PackedVector2Array([
		Vector2(-14.0, 0.0),
		Vector2(-10.0, -28.0),
		Vector2(10.0, -28.0),
		Vector2(14.0, 0.0),
	])
	parent_node.add_child(pipe)

	var steam: CPUParticles2D = CPUParticles2D.new()
	steam.name = "SteamColumnParticles"
	steam.position = base_pos + Vector2(0.0, -28.0)
	steam.amount = 22
	steam.lifetime = 1.4
	steam.emitting = true
	steam.direction = Vector2(0.0, -1.0)
	steam.spread = 14.0
	steam.gravity = Vector2(18.0, -45.0)
	steam.initial_velocity_min = 120.0
	steam.initial_velocity_max = 210.0
	steam.scale_amount_min = 12.0
	steam.scale_amount_max = 26.0
	steam.color = Color("#F5ECE6", 0.34)
	parent_node.add_child(steam)


func _add_decorative_billboard(parent_node: Node, base_pos: Vector2, text_label: String) -> void:
	var root: Node2D = Node2D.new()
	root.position = base_pos
	parent_node.add_child(root)

	var posts: Line2D = Line2D.new()
	posts.width = 5.0
	posts.default_color = COLOR_DUCT_STEEL
	posts.points = PackedVector2Array([
		Vector2(-70.0, 0.0),
		Vector2(-70.0, -145.0),
		Vector2(70.0, -145.0),
		Vector2(70.0, 0.0),
	])
	root.add_child(posts)

	var board: Polygon2D = Polygon2D.new()
	board.color = Color("#2A2226", 0.92)
	board.polygon = PackedVector2Array([
		Vector2(-96.0, -145.0),
		Vector2(96.0, -145.0),
		Vector2(96.0, -78.0),
		Vector2(-96.0, -78.0),
	])
	root.add_child(board)

	var lbl: Label = UIKit.create_label(text_label, 14, UIKit.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	lbl.position = Vector2(-90.0, -124.0)
	lbl.size = Vector2(180.0, 30.0)
	root.add_child(lbl)


func _add_decorative_clothesline(parent_node: Node, start_pos: Vector2, span_px: float) -> void:
	var line: Line2D = Line2D.new()
	line.width = 2.0
	line.default_color = Color("#A8988E", 0.80)
	line.points = PackedVector2Array([
		start_pos + Vector2(0.0, -90.0),
		start_pos + Vector2(span_px * 0.5, -72.0),
		start_pos + Vector2(span_px, -90.0),
	])
	parent_node.add_child(line)


func _add_pigeon_flock(parent_node: Node, pos: Vector2) -> void:
	var flock: PigeonFlock = PigeonFlock.new()
	flock.position = pos
	parent_node.add_child(flock)
	_pigeon_flocks.append(flock)


func _create_circle_poly(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(angle), sin(angle)) * radius
	poly.polygon = verts
	return poly
