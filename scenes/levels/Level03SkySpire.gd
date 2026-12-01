class_name Level03SkySpire
extends LevelBase

## Nivel 3: aguja celeste (172 BPM · 135 / 105 / 85 / 70 s · 51 500 px).
## Rascacielos en construcción por encima de un mar de nubes al atardecer dorado/carmín.
## Integra 4 capas Parallax2D, cero plataformas flotantes (edificios, torres de grúa y puentes aterrizados),
## WindZone (viento en contra/a favor), CraneBeam (pendulares/verticales), andamios rápidos (0.55 s),
## hueco de ascensor con wall-jump universal, tirolesas, extractores ascendentes, cristal y neón.

const BREAKABLE_GLASS_SCENE_PATH: String = "res://scenes/obstacles/BreakableGlass.tscn"
const ELECTRIFIED_NEON_SCENE_PATH: String = "res://scenes/obstacles/ElectrifiedNeon.tscn"
const BOUNCY_AWNING_SCENE_PATH: String = "res://scenes/obstacles/BouncyAwning.tscn"
const WIND_ZONE_SCENE_PATH: String = "res://scenes/obstacles/WindZone.tscn"
const CRANE_BEAM_SCENE_PATH: String = "res://scenes/obstacles/CraneBeam.tscn"

const COLOR_SKY_ZENITH: Color = Color("#181A38")
const COLOR_SKY_CARMINE: Color = Color("#8A2B4C")
const COLOR_SKY_GOLD: Color = Color("#F28C38")
const COLOR_CLOUD_RIM: Color = Color("#FFD180")
const COLOR_CLOUD_BODY: Color = Color("#342442")
const COLOR_STEEL_RUST: Color = Color("#B71C1C")
const COLOR_STEEL_ORANGE: Color = Color("#D84315")
const COLOR_CONCRETE_DARK: Color = Color("#262D38")
const COLOR_CONCRETE_MID: Color = Color("#343E4D")
const COLOR_GLASS_STEEL: Color = Color("#1A2D42")
const COLOR_AVIATION_RED: Color = Color("#FF3D3D")
const COLOR_TRIM_LIGHT: Color = Color("#E6F7FF")

var _world_geometry: Node2D = null
var _beacon_lights: Array[Polygon2D] = []
var _beacon_clock: float = 0.0

var wind_zones: Array[WindZone] = []
var crane_beams: Array[CraneBeam] = []
var breakable_glasses: Array[BreakableGlass] = []
var electrified_neons: Array[ElectrifiedNeon] = []
var bouncy_awnings: Array[BouncyAwning] = []


func _init() -> void:
	level_id = "level_03"
	level_start_x = 180.0
	level_finish_x = 51680.0
	kill_y = 1480.0
	player_spawn_position = Vector2(180.0, 0.0)


func _build_level_geometry() -> void:
	vault_obstacles.clear()
	scaffolds.clear()
	checkpoints.clear()
	swing_bars.clear()
	ziplines.clear()
	updraft_fans.clear()
	steam_vents.clear()
	wind_zones.clear()
	crane_beams.clear()
	breakable_glasses.clear()
	electrified_neons.clear()
	bouncy_awnings.clear()
	_beacon_lights.clear()

	_world_geometry = Node2D.new()
	_world_geometry.name = "LevelGeometry"
	add_child(_world_geometry)

	var props_layer: Parallax2D = _build_parallax_layers()
	_build_section_1_construction_girders(props_layer)
	_build_section_2_elevator_shaft_ascent(props_layer)
	_build_section_3_glass_facade_and_cranes(props_layer)
	_build_section_4_helipad_rush_sprint(props_layer)


func _process(delta: float) -> void:
	_beacon_clock += delta
	var pulse: float = 0.35 + 0.65 * maxf(sin(_beacon_clock * 5.4), 0.0)
	for light: Polygon2D in _beacon_lights:
		if is_instance_valid(light):
			light.color = Color(COLOR_AVIATION_RED.r, COLOR_AVIATION_RED.g, COLOR_AVIATION_RED.b, pulse)


func _style_spire(
	fill_col: Color,
	trim_col: Color = COLOR_TRIM_LIGHT,
	win_col: Color = Color("#F59E0B", 0.24)
) -> Dictionary:
	return {
		"fill": fill_col,
		"trim": trim_col,
		"window": win_col,
		"pipe": COLOR_STEEL_RUST,
		"support": COLOR_STEEL_RUST.darkened(0.18),
		"accent_glow": Color("#F28C38", 0.36),
	}


# --- 4 capas Parallax2D: atardecer dorado/carmín sobre mar de nubes ---

func _build_parallax_layers() -> Parallax2D:
	parallax_layers.clear()

	# Capa 1: Cielo dorado/carmín de atardecer en gran altitud + disco solar
	var sky_layer: Parallax2D = Parallax2D.new()
	sky_layer.name = "ParallaxLayer1_SunsetSky"
	sky_layer.scroll_scale = Vector2(0.04, 0.02)
	sky_layer.repeat_size = Vector2(1800.0, 0.0)
	sky_layer.repeat_times = 2
	sky_layer.z_index = -30
	add_child(sky_layer)
	parallax_layers.append(sky_layer)

	var sky_rect: TextureRect = TextureRect.new()
	sky_rect.name = "SunsetSkyGradient"
	sky_rect.texture = UIKit.create_vertical_gradient_texture(
		COLOR_SKY_ZENITH,
		COLOR_SKY_CARMINE,
		COLOR_SKY_GOLD,
		320
	)
	sky_rect.position = Vector2(-400.0, -1600.0)
	sky_rect.size = Vector2(1800.0, 3200.0)
	sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky_layer.add_child(sky_rect)

	var sun_halo: Polygon2D = _make_circle_poly(Vector2(1180.0, -240.0), 190.0, 20, Color("#FFB300", 0.20))
	sky_layer.add_child(sun_halo)
	var sun_disc: Polygon2D = _make_circle_poly(Vector2(1180.0, -240.0), 82.0, 20, Color("#FFE082", 0.72))
	sky_layer.add_child(sun_disc)

	# Capa 2: Mar de nubes iluminado desde abajo + agujas lejanas perforando la bruma
	var cloud_layer: Parallax2D = Parallax2D.new()
	cloud_layer.name = "ParallaxLayer2_CloudSea"
	cloud_layer.scroll_scale = Vector2(0.15, 0.06)
	cloud_layer.repeat_size = Vector2(1800.0, 0.0)
	cloud_layer.repeat_times = 2
	cloud_layer.z_index = -20
	add_child(cloud_layer)
	parallax_layers.append(cloud_layer)

	var distant_spires: Array[Vector4] = [
		Vector4(120.0, -480.0, 140.0, 1980.0),
		Vector4(540.0, -680.0, 175.0, 2180.0),
		Vector4(1020.0, -560.0, 150.0, 2060.0),
		Vector4(1460.0, -760.0, 190.0, 2260.0),
	]
	for sp: Vector4 in distant_spires:
		var sp_poly: Polygon2D = Polygon2D.new()
		sp_poly.color = Color("#241C35", 0.88)
		sp_poly.polygon = PackedVector2Array([
			Vector2(sp.x, sp.y),
			Vector2(sp.x + sp.z, sp.y),
			Vector2(sp.x + sp.z, sp.y + sp.w),
			Vector2(sp.x, sp.y + sp.w),
		])
		cloud_layer.add_child(sp_poly)

		var antenna: Line2D = Line2D.new()
		antenna.width = 2.4
		antenna.default_color = Color("#4B3B5E")
		antenna.points = PackedVector2Array([
			Vector2(sp.x + sp.z * 0.5, sp.y),
			Vector2(sp.x + sp.z * 0.5, sp.y - 78.0),
		])
		cloud_layer.add_child(antenna)

		var tip_beacon: Polygon2D = _make_circle_poly(Vector2(sp.x + sp.z * 0.5, sp.y - 80.0), 4.5, 8, COLOR_AVIATION_RED)
		cloud_layer.add_child(tip_beacon)
		_beacon_lights.append(tip_beacon)

	# Banco continuo de nubes iluminadas en dorado/salmón desde abajo
	for c_idx: int in range(6):
		var cx: float = float(c_idx) * 300.0
		var cy: float = 170.0 + sin(float(c_idx) * 1.4) * 55.0
		var rim_cloud: Polygon2D = Polygon2D.new()
		rim_cloud.color = Color(COLOR_CLOUD_RIM.r, COLOR_CLOUD_RIM.g, COLOR_CLOUD_RIM.b, 0.55)
		rim_cloud.polygon = PackedVector2Array([
			Vector2(cx - 80.0, cy + 40.0),
			Vector2(cx + 70.0, cy - 35.0),
			Vector2(cx + 260.0, cy - 22.0),
			Vector2(cx + 390.0, cy + 46.0),
		])
		cloud_layer.add_child(rim_cloud)

		var belly_cloud: Polygon2D = Polygon2D.new()
		belly_cloud.color = Color(COLOR_CLOUD_BODY.r, COLOR_CLOUD_BODY.g, COLOR_CLOUD_BODY.b, 0.85)
		belly_cloud.polygon = PackedVector2Array([
			Vector2(cx - 90.0, cy + 28.0),
			Vector2(cx + 400.0, cy + 28.0),
			Vector2(cx + 400.0, 1650.0),
			Vector2(cx - 90.0, 1650.0),
		])
		cloud_layer.add_child(belly_cloud)

	# Capa 3: Grúas torre metálicas y celosías gigantes a media distancia
	var crane_bg_layer: Parallax2D = Parallax2D.new()
	crane_bg_layer.name = "ParallaxLayer3_TowerCranes"
	crane_bg_layer.scroll_scale = Vector2(0.38, 0.14)
	crane_bg_layer.repeat_size = Vector2(1800.0, 0.0)
	crane_bg_layer.repeat_times = 2
	crane_bg_layer.z_index = -10
	add_child(crane_bg_layer)
	parallax_layers.append(crane_bg_layer)

	for crane_x: float in [240.0, 1140.0]:
		var mast: Line2D = Line2D.new()
		mast.width = 16.0
		mast.default_color = Color("#3F2730", 0.85)
		mast.points = PackedVector2Array([Vector2(crane_x, -680.0), Vector2(crane_x, 1450.0)])
		crane_bg_layer.add_child(mast)

		var boom: Line2D = Line2D.new()
		boom.width = 10.0
		boom.default_color = Color("#5A2C2E", 0.85)
		boom.points = PackedVector2Array([Vector2(crane_x - 260.0, -640.0), Vector2(crane_x + 480.0, -640.0)])
		crane_bg_layer.add_child(boom)

		var guy_wire: Line2D = Line2D.new()
		guy_wire.width = 2.5
		guy_wire.default_color = Color("#7C4742", 0.72)
		guy_wire.points = PackedVector2Array([
			Vector2(crane_x - 240.0, -640.0),
			Vector2(crane_x, -740.0),
			Vector2(crane_x + 440.0, -640.0),
		])
		crane_bg_layer.add_child(guy_wire)

	# Capa 4: Props estructurales 1:1 en plano del corredor
	var props_layer: Parallax2D = Parallax2D.new()
	props_layer.name = "ParallaxLayer4_SpireProps"
	props_layer.scroll_scale = Vector2(1.0, 1.0)
	props_layer.z_index = -2
	add_child(props_layer)
	parallax_layers.append(props_layer)

	return props_layer


# --- Sección 1: Vigas de obra y primeros vientos (x = 0 .. 12 950) ---

func _build_section_1_construction_girders(props_layer: Parallax2D) -> void:
	# Plataforma inicial de obra de acero (aterrizada hasta kill_y) — catálogo exclusivo Nivel 3
	add_grounded_building(
		_world_geometry,
		Rect2(0.0, 0.0, 2600.0, 140.0),
		_style_spire(COLOR_CONCRETE_MID, COLOR_TRIM_LIGHT)
	)
	_add_steel_guardrail_prop(props_layer, 60.0, 740.0, 0.0)
	add_welding_sparks_prop(props_layer, Vector2(540.0, -48.0))
	_spawn_vault_obstacle(_world_geometry, Vector2(820.0, 0.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_vault_obstacle(_world_geometry, Vector2(1480.0, 0.0), Vector2(46.0, 34.0), "tool_chest")
	_add_overhead_duct(_world_geometry, 1720.0, 1980.0, -36.0, 44.0, COLOR_STEEL_RUST)
	_spawn_vault_obstacle(_world_geometry, Vector2(2120.0, 0.0), Vector2(52.0, 28.0), "construction_barrier")

	# Andamio rápido (0.55 s) sobre brecha 2600..2920
	_spawn_collapsible_scaffold(_world_geometry, Vector2(2760.0, 14.0), Vector2(220.0, 28.0), 0.55)

	# Terraza de viento en contra + ruta superior por extractor ascendente
	add_grounded_building(
		_world_geometry,
		Rect2(2920.0, -20.0, 2580.0, 140.0),
		_style_spire(COLOR_CONCRETE_DARK, COLOR_STEEL_ORANGE)
	)
	_spawn_updraft_fan(_world_geometry, Vector2(3040.0, -20.0), Vector2(160.0, 360.0), 4400.0, -920.0)
	add_supported_bridge(
		_world_geometry,
		Rect2(3260.0, -175.0, 1200.0, 30.0),
		-20.0,
		_style_spire(COLOR_STEEL_RUST, UIKit.COLOR_CYAN)
	)
	_spawn_wind_zone(_world_geometry, Vector2(3850.0, -20.0), Vector2(1500.0, 440.0), -1)
	_spawn_vault_obstacle(_world_geometry, Vector2(3520.0, -20.0), Vector2(58.0, 48.0), "steel_barrier")
	_add_overhead_duct(_world_geometry, 3920.0, 4240.0, -56.0, 44.0, COLOR_CONCRETE_MID)
	_spawn_vault_obstacle(_world_geometry, Vector2(4860.0, -20.0), Vector2(74.0, 66.0), "tall_ac_unit")

	# Callejón de grúas #1 (5500 .. 6920) — cada CraneBeam anclado a pórtico de grúa aterrizado
	_add_crane_gantry_tower(props_layer, 5660.0, 5880.0, -230.0)
	_spawn_crane_beam(_world_geometry, Vector2(5880.0, -230.0), "pendulum", Vector2(250.0, 28.0), 195.0, 0.46, 0.0, 3.2, 0.0)

	_add_crane_gantry_tower(props_layer, 6720.0, 6500.0, -280.0)
	_spawn_crane_beam(_world_geometry, Vector2(6500.0, -280.0), "vertical", Vector2(250.0, 28.0), 210.0, 0.0, 95.0, 3.0, 0.6)

	# Cubierta de acero 1C con andamio rápido intermedio
	add_grounded_building(
		_world_geometry,
		Rect2(6920.0, -60.0, 960.0, 140.0),
		_style_spire(COLOR_CONCRETE_MID, COLOR_TRIM_LIGHT)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(7420.0, -60.0), Vector2(52.0, 28.0), "construction_barrier")
	_spawn_collapsible_scaffold(_world_geometry, Vector2(8020.0, -46.0), Vector2(220.0, 28.0), 0.55)

	add_grounded_building(
		_world_geometry,
		Rect2(8160.0, -60.0, 1240.0, 140.0),
		_style_spire(COLOR_CONCRETE_DARK, COLOR_STEEL_ORANGE)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(8620.0, -60.0), Vector2(60.0, 48.0), "concrete_mixer")
	_spawn_electrified_neon(_world_geometry, Vector2(9000.0, -165.0), Vector2(180.0, 28.0), 0.0, "SPIRE")
	add_welding_sparks_prop(props_layer, Vector2(9220.0, -110.0))

	# Tirolesa de alta tensión #1 sobre el abismo (con barra inferior de ruta alternativa)
	_spawn_zipline(_world_geometry, Vector2(9340.0, -145.0), Vector2(1380.0, 120.0), "industrial")
	add_supported_bridge(
		_world_geometry,
		Rect2(9720.0, 80.0, 560.0, 28.0),
		kill_y + 120.0,
		_style_spire(COLOR_CONCRETE_DARK, UIKit.COLOR_AMBER)
	)
	_spawn_swing_bar(_world_geometry, Vector2(10020.0, -120.0), 108.0, 36.0)

	# Cubierta 1D + Checkpoint #1
	add_grounded_building(
		_world_geometry,
		Rect2(10660.0, -40.0, 2290.0, 140.0),
		_style_spire(COLOR_CONCRETE_MID, COLOR_TRIM_LIGHT)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(11260.0, -40.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_vault_obstacle(_world_geometry, Vector2(11920.0, -40.0), Vector2(84.0, 58.0), "industrial_chiller")
	_spawn_checkpoint(_world_geometry, Vector2(12620.0, -40.0), 1)


# --- Sección 2: Ascenso por hueco de ascensor con wall-jump universal (x = 12 950 .. 26 100) ---

func _build_section_2_elevator_shaft_ascent(props_layer: Parallax2D) -> void:
	# Acceso al núcleo de hormigón del hueco de ascensor
	add_grounded_building(
		_world_geometry,
		Rect2(12950.0, -40.0, 2250.0, 140.0),
		_style_spire(COLOR_CONCRETE_DARK, COLOR_TRIM_LIGHT)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(13560.0, -40.0), Vector2(46.0, 34.0), "tool_chest")
	_spawn_updraft_fan(_world_geometry, Vector2(14360.0, -40.0), Vector2(180.0, 740.0), 4600.0, -980.0)
	_spawn_steam_vent(_world_geometry, Vector2(14860.0, -40.0), 160.0, 42.0, Vector2.UP, 0.4)

	# Fondo del hueco de ascensor + paredes sólidas en capa 1 (wall-jump universal)
	add_grounded_building(
		_world_geometry,
		Rect2(15200.0, -40.0, 850.0, 140.0),
		_style_spire(COLOR_CONCRETE_DARK, UIKit.COLOR_AMBER)
	)
	# Columna izquierda del hueco (aterrizada hasta el suelo del hueco)
	add_grounded_building(
		_world_geometry,
		Rect2(15200.0, -580.0, 220.0, 540.0),
		_style_spire(COLOR_CONCRETE_MID, UIKit.COLOR_CYAN)
	)
	# Repisa intermedia anclada a la pared izquierda del hueco
	add_anchored_structure(
		_world_geometry,
		Rect2(15420.0, -280.0, 140.0, 28.0),
		-40.0,
		"balcony",
		_style_spire(COLOR_STEEL_RUST, UIKit.COLOR_AMBER)
	)
	# Extractor central calibrado en la base del hueco (supera > 180 px la cornisa destino y = -640)
	_spawn_updraft_fan(_world_geometry, Vector2(15580.0, -40.0), Vector2(190.0, 820.0), 4800.0, -1020.0)
	_add_aviation_beacon_mast(props_layer, Vector2(15310.0, -580.0), 96.0)

	# Corona alta 2B (salto al salir del hueco, viento a favor +28 %)
	add_grounded_building(
		_world_geometry,
		Rect2(15740.0, -640.0, 3460.0, 180.0),
		_style_spire(COLOR_CONCRETE_MID, UIKit.COLOR_CYAN)
	)
	_spawn_wind_zone(_world_geometry, Vector2(17500.0, -640.0), Vector2(2600.0, 460.0), 1)
	_spawn_vault_obstacle(_world_geometry, Vector2(16650.0, -640.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_vault_obstacle(_world_geometry, Vector2(17350.0, -640.0), Vector2(58.0, 48.0), "steel_barrier")
	_spawn_vault_obstacle(_world_geometry, Vector2(18150.0, -640.0), Vector2(78.0, 58.0), "generator_unit")

	# Gran brecha con viento a favor: SwingBar #2 -> CraneBeam #3 -> CollapsibleScaffold #3
	_spawn_swing_bar(_world_geometry, Vector2(19580.0, -760.0), 112.0, 36.0)
	_add_crane_gantry_tower(props_layer, 20020.0, 20280.0, -840.0)
	_spawn_crane_beam(_world_geometry, Vector2(20280.0, -840.0), "pendulum", Vector2(250.0, 28.0), 200.0, 0.48, 0.0, 3.1, 0.3)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(20960.0, -596.0), Vector2(240.0, 28.0), 0.55)

	# Bajada por techo inclinado de celosía metálica (deslizamiento acelerado hacia Rush)
	add_sloped_roof_building(
		_world_geometry,
		Vector2(21450.0, -610.0),
		Vector2(23200.0, -320.0),
		46.0,
		{"roof": COLOR_STEEL_RUST, "fill": COLOR_CONCRETE_DARK, "trim": UIKit.COLOR_AMBER}
	)

	# Plataforma 2C + Checkpoint #2
	add_grounded_building(
		_world_geometry,
		Rect2(23200.0, -320.0, 2900.0, 140.0),
		_style_spire(COLOR_CONCRETE_MID, COLOR_TRIM_LIGHT)
	)
	_add_overhead_duct(_world_geometry, 23650.0, 24050.0, -356.0, 44.0, COLOR_STEEL_RUST)
	_spawn_vault_obstacle(_world_geometry, Vector2(24480.0, -320.0), Vector2(52.0, 28.0), "construction_barrier")
	_spawn_vault_obstacle(_world_geometry, Vector2(25080.0, -320.0), Vector2(60.0, 48.0), "concrete_mixer")
	_spawn_checkpoint(_world_geometry, Vector2(25780.0, -320.0), 2)


# --- Sección 3: Fachada de cristal suspendida y grúas pendulares (x = 26 100 .. 39 300) ---

func _build_section_3_glass_facade_and_cranes(props_layer: Parallax2D) -> void:
	# Torre acristalada superior con paneles rompibles en Rush
	add_grounded_building(
		_world_geometry,
		Rect2(26100.0, -320.0, 3300.0, 160.0),
		_style_spire(COLOR_GLASS_STEEL, UIKit.COLOR_CYAN, Color("#7DD3FC", 0.28))
	)
	_spawn_breakable_glass(_world_geometry, Vector2(27200.0, -320.0), Vector2(28.0, 170.0))
	_spawn_vault_obstacle(_world_geometry, Vector2(27860.0, -320.0), Vector2(46.0, 34.0), "tool_chest")
	_spawn_electrified_neon(_world_geometry, Vector2(28360.0, -405.0), Vector2(200.0, 28.0), 0.6, "SKYLINE")
	_spawn_breakable_glass(_world_geometry, Vector2(28940.0, -320.0), Vector2(28.0, 170.0))

	# Tirolesa #2 sobre el abismo + plataforma inferior con toldo elástico de recuperación
	_spawn_zipline(_world_geometry, Vector2(29360.0, -405.0), Vector2(1580.0, 150.0), "industrial")
	add_grounded_building(
		_world_geometry,
		Rect2(29820.0, -140.0, 460.0, 120.0),
		_style_spire(COLOR_CONCRETE_DARK, UIKit.COLOR_AMBER)
	)
	_spawn_bouncy_awning(_world_geometry, Vector2(30050.0, -140.0), Vector2(190.0, 28.0), Vector2(460.0, -820.0))

	# Cubierta 3B con viento en contra (-20 %) y chorro de vapor
	add_grounded_building(
		_world_geometry,
		Rect2(30880.0, -270.0, 2320.0, 150.0),
		_style_spire(COLOR_CONCRETE_MID, COLOR_STEEL_ORANGE)
	)
	_spawn_wind_zone(_world_geometry, Vector2(32000.0, -270.0), Vector2(1800.0, 440.0), -1)
	_spawn_vault_obstacle(_world_geometry, Vector2(31620.0, -270.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_steam_vent(_world_geometry, Vector2(32240.0, -270.0), 165.0, 42.0, Vector2.UP, 1.1)
	_spawn_vault_obstacle(_world_geometry, Vector2(32720.0, -270.0), Vector2(58.0, 48.0), "steel_barrier")

	# Gran secuencia de grúas pendulares y verticales (33 200 .. 36 250)
	_add_crane_gantry_tower(props_layer, 33420.0, 33680.0, -470.0)
	_spawn_crane_beam(_world_geometry, Vector2(33680.0, -470.0), "pendulum", Vector2(260.0, 28.0), 200.0, 0.50, 0.0, 3.2, 0.0)

	_spawn_collapsible_scaffold(_world_geometry, Vector2(34360.0, -256.0), Vector2(220.0, 28.0), 0.55)

	_add_crane_gantry_tower(props_layer, 35340.0, 35080.0, -510.0)
	_spawn_crane_beam(_world_geometry, Vector2(35080.0, -510.0), "vertical", Vector2(260.0, 28.0), 220.0, 0.0, 95.0, 2.9, 0.8)

	_spawn_swing_bar(_world_geometry, Vector2(35820.0, -380.0), 114.0, 36.0)

	# Cubierta 3C + Checkpoint #3
	add_grounded_building(
		_world_geometry,
		Rect2(36250.0, -290.0, 3050.0, 150.0),
		_style_spire(COLOR_CONCRETE_DARK, COLOR_TRIM_LIGHT)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(36920.0, -290.0), Vector2(74.0, 66.0), "tall_ac_unit")
	_add_overhead_duct(_world_geometry, 37480.0, 37920.0, -326.0, 44.0, COLOR_STEEL_RUST)
	_spawn_vault_obstacle(_world_geometry, Vector2(38380.0, -290.0), Vector2(52.0, 28.0), "construction_barrier")
	add_welding_sparks_prop(props_layer, Vector2(38640.0, -330.0))
	_spawn_checkpoint(_world_geometry, Vector2(38960.0, -290.0), 3)


# --- Sección 4: Sprint final con 3 rutas elegibles hacia la cima y helipuerto (x = 39 300 .. 52 600) ---

func _build_section_4_helipad_rush_sprint(props_layer: Parallax2D) -> void:
	add_route_branch_signpost(
		props_layer,
		Vector2(39140.0, -290.0),
		"CIMA ANTENA",
		"HELIPUERTO",
		"CUBIERTA TÉCNICA"
	)

	# Gran corredor de viento a favor (+28 %) cubriendo las 3 alturas finales
	_spawn_wind_zone(_world_geometry, Vector2(43600.0, -140.0), Vector2(7400.0, 920.0), 1)

	add_grounded_building(
		_world_geometry,
		Rect2(39300.0, -290.0, 3300.0, 150.0),
		_style_spire(COLOR_GLASS_STEEL, UIKit.COLOR_CYAN, Color("#FDE68A", 0.24))
	)
	# RUTA ALTA (tirolesa / viento a favor): UpdraftFan calibrado -> pasarela celosía alta -> tirolesa larga -> cima antena (y=-460)
	_spawn_updraft_fan(_world_geometry, Vector2(39560.0, -290.0), Vector2(170.0, 450.0), 4500.0, -960.0)
	add_supported_bridge(
		_world_geometry,
		Rect2(39920.0, -540.0, 6760.0, 32.0),
		-290.0,
		_style_spire(COLOR_STEEL_RUST, UIKit.COLOR_CYAN)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(41600.0, -540.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_vault_obstacle(_world_geometry, Vector2(44200.0, -540.0), Vector2(58.0, 48.0), "steel_barrier")
	_spawn_zipline(_world_geometry, Vector2(46740.0, -580.0), Vector2(3620.0, 100.0), "industrial")
	# Mástil sólido de rebote en pared junto a la plataforma cimera (wall-jump universal)
	add_anchored_structure(
		_world_geometry,
		Rect2(50520.0, -560.0, 36.0, 220.0),
		-180.0,
		"balcony",
		_style_spire(COLOR_STEEL_ORANGE, UIKit.COLOR_CYAN)
	)

	# RUTA MEDIA (clásica / andamios 0.55 s + grúa pendular -> helipuerto principal y=-180)
	_spawn_vault_obstacle(_world_geometry, Vector2(39920.0, -290.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_vault_obstacle(_world_geometry, Vector2(40660.0, -290.0), Vector2(46.0, 34.0), "tool_chest")
	_spawn_breakable_glass(_world_geometry, Vector2(41320.0, -290.0), Vector2(28.0, 175.0))
	_spawn_vault_obstacle(_world_geometry, Vector2(42020.0, -290.0), Vector2(60.0, 48.0), "concrete_mixer")

	# Doble andamio colapsable rápido (0.55 s) sobre la brecha de vigas
	_spawn_collapsible_scaffold(_world_geometry, Vector2(42940.0, -276.0), Vector2(240.0, 28.0), 0.55)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(43540.0, -276.0), Vector2(240.0, 28.0), 0.55)

	# Cubierta intermedia sostenida sobre pilares (deja paso libre debajo a la Ruta Baja de estructura interna)
	add_supported_bridge(
		_world_geometry,
		Rect2(43880.0, -290.0, 2920.0, 46.0),
		80.0,
		_style_spire(COLOR_CONCRETE_MID, COLOR_STEEL_ORANGE)
	)
	_spawn_electrified_neon(_world_geometry, Vector2(44450.0, -380.0), Vector2(210.0, 28.0), 1.1, "HELIPAD")
	_spawn_vault_obstacle(_world_geometry, Vector2(45060.0, -290.0), Vector2(58.0, 48.0), "steel_barrier")
	_spawn_breakable_glass(_world_geometry, Vector2(45780.0, -290.0), Vector2(28.0, 175.0))
	_spawn_vault_obstacle(_world_geometry, Vector2(46340.0, -290.0), Vector2(78.0, 58.0), "generator_unit")

	# Grúa pendular final en Ruta Media hacia el helipuerto
	_add_crane_gantry_tower(props_layer, 47120.0, 47480.0, -450.0)
	_spawn_crane_beam(_world_geometry, Vector2(47480.0, -450.0), "pendulum", Vector2(260.0, 28.0), 195.0, 0.44, 0.0, 3.1, 0.2)

	# RUTA BAJA (estructura interna): vigas rojas aterrizadas con BreakableGlass, SteamVent, UpdraftFan y SwingBar final
	add_anchored_structure(
		_world_geometry,
		Rect2(43060.0, -60.0, 740.0, 30.0),
		80.0,
		"balcony",
		_style_spire(COLOR_STEEL_RUST, UIKit.COLOR_AMBER)
	)
	add_grounded_building(
		_world_geometry,
		Rect2(43880.0, 80.0, 5640.0, 260.0),
		_style_spire(COLOR_STEEL_RUST, UIKit.COLOR_AMBER)
	)
	_spawn_breakable_glass(_world_geometry, Vector2(45880.0, 80.0), Vector2(28.0, 170.0))
	_spawn_steam_vent(_world_geometry, Vector2(47120.0, 80.0), 160.0, 42.0, Vector2.UP, 0.5)
	_spawn_updraft_fan(_world_geometry, Vector2(47560.0, 80.0), Vector2(180.0, 560.0), 4600.0, -980.0)
	_spawn_vault_obstacle(_world_geometry, Vector2(48340.0, 80.0), Vector2(50.0, 26.0), "rebar_bundle")
	_spawn_swing_bar(_world_geometry, Vector2(49980.0, -70.0), 112.0, 36.0)

	# Estructura final en 3 niveles (Cima Antena y=-460 / Helipuerto y=-180 / Cubierta Técnica y=80)
	add_grounded_building(
		_world_geometry,
		Rect2(50520.0, 80.0, 2080.0, 260.0),
		_style_spire(COLOR_CONCRETE_DARK, UIKit.COLOR_AMBER)
	)
	add_supported_bridge(
		_world_geometry,
		Rect2(48500.0, -180.0, 4100.0, 48.0),
		80.0,
		_style_spire(COLOR_CONCRETE_DARK, UIKit.COLOR_AMBER)
	)
	add_supported_bridge(
		_world_geometry,
		Rect2(50780.0, -460.0, 1820.0, 34.0),
		-180.0,
		_style_spire(COLOR_STEEL_ORANGE, UIKit.COLOR_CYAN)
	)
	_spawn_vault_obstacle(_world_geometry, Vector2(49180.0, -180.0), Vector2(52.0, 28.0), "construction_barrier")
	_spawn_vault_obstacle(_world_geometry, Vector2(49860.0, -180.0), Vector2(46.0, 34.0), "tool_chest")
	_spawn_breakable_glass(_world_geometry, Vector2(50640.0, -180.0), Vector2(28.0, 180.0))

	_add_helipad_visual_props(props_layer, Vector2(51680.0, -180.0))
	_add_aviation_beacon_mast(props_layer, Vector2(51140.0, -460.0), 150.0)
	_add_aviation_beacon_mast(props_layer, Vector2(52220.0, -460.0), 150.0)
	for tag_cfg: Dictionary in [
		{"txt": "RUTA ALTA · CIMA ANTENA", "y": -490.0, "col": UIKit.COLOR_CYAN},
		{"txt": "RUTA MEDIA · HELIPUERTO", "y": -210.0, "col": UIKit.COLOR_WHITE},
		{"txt": "RUTA BAJA · CUBIERTA TÉCNICA", "y": 50.0, "col": UIKit.COLOR_AMBER},
	]:
		var lbl: Label = UIKit.create_label(str(tag_cfg["txt"]), 12, tag_cfg["col"] as Color, HORIZONTAL_ALIGNMENT_LEFT)
		lbl.position = Vector2(50820.0, float(tag_cfg["y"]))
		lbl.size = Vector2(250.0, 22.0)
		props_layer.add_child(lbl)

	_spawn_finish_beacon(_world_geometry, Vector2(51680.0, 80.0), 680.0, -320.0, -40.0, true)


# --- Spawners específicos de Nivel 3 y arquitectura de grúas aterrizadas ---

func _spawn_wind_zone(
	parent_node: Node,
	pos: Vector2,
	size: Vector2,
	direction: int
) -> WindZone:
	var packed: PackedScene = ResourceLoader.load(WIND_ZONE_SCENE_PATH) as PackedScene
	var wz: WindZone = packed.instantiate() as WindZone
	wz.position = pos
	wz.zone_size = size
	wz.wind_direction = direction
	parent_node.add_child(wz)
	wind_zones.append(wz)
	return wz


func _spawn_crane_beam(
	parent_node: Node,
	hook_pos: Vector2,
	mode: String,
	size: Vector2,
	radius: float,
	swing_rad: float,
	vert_amp: float,
	period_sec: float,
	phase_sec: float
) -> CraneBeam:
	var packed: PackedScene = ResourceLoader.load(CRANE_BEAM_SCENE_PATH) as PackedScene
	var cb: CraneBeam = packed.instantiate() as CraneBeam
	cb.position = hook_pos
	cb.motion_mode = mode
	cb.beam_size = size
	cb.swing_radius = radius
	cb.swing_amplitude_rad = swing_rad
	cb.vertical_amplitude = vert_amp
	cb.cycle_period_sec = period_sec
	cb.phase_offset_sec = phase_sec
	parent_node.add_child(cb)
	crane_beams.append(cb)
	return cb


func _spawn_breakable_glass(parent_node: Node, pos: Vector2, size: Vector2) -> BreakableGlass:
	var packed: PackedScene = ResourceLoader.load(BREAKABLE_GLASS_SCENE_PATH) as PackedScene
	var glass: BreakableGlass = packed.instantiate() as BreakableGlass
	glass.position = pos
	glass.panel_size = size
	parent_node.add_child(glass)
	breakable_glasses.append(glass)
	return glass


func _spawn_electrified_neon(
	parent_node: Node,
	pos: Vector2,
	size: Vector2,
	phase_offset: float = 0.0,
	label_text: String = "SPIRE"
) -> ElectrifiedNeon:
	var packed: PackedScene = ResourceLoader.load(ELECTRIFIED_NEON_SCENE_PATH) as PackedScene
	var neon: ElectrifiedNeon = packed.instantiate() as ElectrifiedNeon
	neon.position = pos
	neon.sign_size = size
	neon.phase_offset_sec = phase_offset
	neon.neon_label = label_text
	parent_node.add_child(neon)
	electrified_neons.append(neon)
	return neon


func _spawn_bouncy_awning(
	parent_node: Node,
	pos: Vector2,
	size: Vector2,
	bounce_vel: Vector2
) -> BouncyAwning:
	var packed: PackedScene = ResourceLoader.load(BOUNCY_AWNING_SCENE_PATH) as PackedScene
	var awning: BouncyAwning = packed.instantiate() as BouncyAwning
	awning.position = pos
	awning.awning_size = size
	awning.bounce_velocity = bounce_vel
	parent_node.add_child(awning)
	bouncy_awnings.append(awning)
	return awning


func _add_crane_gantry_tower(
	props_layer: Node,
	mast_x: float,
	hook_x: float,
	boom_y: float
) -> void:
	# Torre de grúa aterrizada hasta kill_y + 120 con celosía en X y pluma horizontal sosteniendo el gancho
	var mast_top_y: float = boom_y - 110.0
	var mast_bottom_y: float = kill_y + 120.0

	for side_dx: float in [-12.0, 12.0]:
		var rail: Line2D = Line2D.new()
		rail.name = "CraneGantryMastRail"
		rail.width = 5.0
		rail.default_color = COLOR_STEEL_RUST.darkened(0.20)
		rail.points = PackedVector2Array([Vector2(mast_x + side_dx, mast_top_y), Vector2(mast_x + side_dx, mast_bottom_y)])
		props_layer.add_child(rail)

	var truss_y: float = mast_top_y + 24.0
	var max_truss_y: float = minf(mast_bottom_y, boom_y + 720.0)
	while truss_y < max_truss_y:
		var next_y: float = minf(truss_y + 54.0, max_truss_y)
		var diag_a: Line2D = Line2D.new()
		diag_a.width = 2.4
		diag_a.default_color = COLOR_STEEL_ORANGE.darkened(0.18)
		diag_a.points = PackedVector2Array([Vector2(mast_x - 11.0, truss_y), Vector2(mast_x + 11.0, next_y)])
		props_layer.add_child(diag_a)
		var diag_b: Line2D = Line2D.new()
		diag_b.width = 2.4
		diag_b.default_color = COLOR_STEEL_ORANGE.darkened(0.18)
		diag_b.points = PackedVector2Array([Vector2(mast_x + 11.0, truss_y), Vector2(mast_x - 11.0, next_y)])
		props_layer.add_child(diag_b)
		truss_y = next_y

	var boom_start: float = minf(mast_x, hook_x) - 120.0
	var boom_end: float = maxf(mast_x, hook_x) + 120.0
	var boom: Line2D = Line2D.new()
	boom.name = "CraneGantryBoom"
	boom.width = 14.0
	boom.default_color = COLOR_STEEL_ORANGE
	boom.points = PackedVector2Array([Vector2(boom_start, boom_y - 12.0), Vector2(boom_end, boom_y - 12.0)])
	props_layer.add_child(boom)

	var guy: Line2D = Line2D.new()
	guy.width = 3.2
	guy.default_color = Color("#CBD5E1", 0.72)
	guy.points = PackedVector2Array([
		Vector2(boom_start + 20.0, boom_y - 12.0),
		Vector2(mast_x, mast_top_y),
		Vector2(boom_end - 20.0, boom_y - 12.0),
	])
	props_layer.add_child(guy)

	var warning_tip: Polygon2D = _make_circle_poly(Vector2(mast_x, mast_top_y - 6.0), 5.0, 8, COLOR_AVIATION_RED)
	props_layer.add_child(warning_tip)
	_beacon_lights.append(warning_tip)


func _add_steel_guardrail_prop(props_layer: Node, x_start: float, x_end: float, floor_y: float) -> void:
	var rail: Line2D = Line2D.new()
	rail.width = 3.2
	rail.default_color = Color(UIKit.COLOR_AMBER.r, UIKit.COLOR_AMBER.g, UIKit.COLOR_AMBER.b, 0.78)
	rail.points = PackedVector2Array([Vector2(x_start, floor_y - 36.0), Vector2(x_end, floor_y - 36.0)])
	props_layer.add_child(rail)

	var post_x: float = x_start
	while post_x <= x_end:
		var post: Line2D = Line2D.new()
		post.width = 3.0
		post.default_color = Color("#475569")
		post.points = PackedVector2Array([Vector2(post_x, floor_y), Vector2(post_x, floor_y - 38.0)])
		props_layer.add_child(post)
		post_x += 120.0


func _add_aviation_beacon_mast(props_layer: Node, base_pos: Vector2, height: float) -> void:
	var mast: Line2D = Line2D.new()
	mast.width = 5.0
	mast.default_color = Color("#64748B")
	mast.points = PackedVector2Array([base_pos, base_pos + Vector2(0.0, -height)])
	props_layer.add_child(mast)

	var strobe: Polygon2D = _make_circle_poly(base_pos + Vector2(0.0, -height - 4.0), 6.0, 10, COLOR_AVIATION_RED)
	props_layer.add_child(strobe)
	_beacon_lights.append(strobe)


func _add_helipad_visual_props(props_layer: Node, center_pos: Vector2) -> void:
	# Demarcación industrial de helipuerto (bandas amarillas + torre de control baja)
	var pad_strip: Line2D = Line2D.new()
	pad_strip.name = "HelipadPerimeterStrip"
	pad_strip.width = 6.0
	pad_strip.default_color = UIKit.COLOR_AMBER
	pad_strip.points = PackedVector2Array([
		center_pos + Vector2(-420.0, -3.0),
		center_pos + Vector2(420.0, -3.0),
	])
	props_layer.add_child(pad_strip)

	# Señalización elevada H-PAD detrás de la meta
	var sign_frame: Polygon2D = Polygon2D.new()
	sign_frame.color = Color("#1E293B")
	sign_frame.polygon = PackedVector2Array([
		center_pos + Vector2(-120.0, -140.0),
		center_pos + Vector2(120.0, -140.0),
		center_pos + Vector2(120.0, -210.0),
		center_pos + Vector2(-120.0, -210.0),
	])
	props_layer.add_child(sign_frame)

	for sx: float in [-96.0, 96.0]:
		var leg: Line2D = Line2D.new()
		leg.width = 6.0
		leg.default_color = COLOR_STEEL_RUST
		leg.points = PackedVector2Array([
			center_pos + Vector2(sx, 0.0),
			center_pos + Vector2(sx, -140.0),
		])
		props_layer.add_child(leg)

	var h_mark: Line2D = Line2D.new()
	h_mark.width = 5.0
	h_mark.default_color = UIKit.COLOR_AMBER
	h_mark.points = PackedVector2Array([
		center_pos + Vector2(-24.0, -154.0),
		center_pos + Vector2(-24.0, -196.0),
	])
	props_layer.add_child(h_mark)

	var h_mark_r: Line2D = Line2D.new()
	h_mark_r.width = 5.0
	h_mark_r.default_color = UIKit.COLOR_AMBER
	h_mark_r.points = PackedVector2Array([
		center_pos + Vector2(24.0, -154.0),
		center_pos + Vector2(24.0, -196.0),
	])
	props_layer.add_child(h_mark_r)

	var h_bar: Line2D = Line2D.new()
	h_bar.width = 5.0
	h_bar.default_color = UIKit.COLOR_AMBER
	h_bar.points = PackedVector2Array([
		center_pos + Vector2(-24.0, -175.0),
		center_pos + Vector2(24.0, -175.0),
	])
	props_layer.add_child(h_bar)


func _make_circle_poly(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var a: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(a), sin(a)) * radius
	poly.polygon = verts
	return poly
