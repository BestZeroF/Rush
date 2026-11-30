class_name Level01DawnRooftops
extends LevelBase

## Nivel 1: azoteas del alba (128 BPM · 95 / 75 / 58 / 48 s · ~34 140 px).
## 4 capas Parallax2D en paleta amanecer industrial y 4 tramos jugables calibrados a MovementParams:
## - Tramo 1 (0-25 %): Despertar del ritmo (3 HVAC, conducto 38 px ámbar, balcón de recuperación).
## - Tramo 2 (25-50 %): Descenso en lámina (2 techos inclinados ~19°, ruta dual cartel Trick / cornisa Roll > 360 px).
## - Tramo 3 (50-75 %): Calderas y andamios (vapor CPUParticles2D no letal + 6 andamios 0.80 s).
## - Tramo 4 (75-100 %): Sprint hacia la estación (4 tinacos, pasarela 38 px, salto 9 m = 576 px al tren elevado).

const COLOR_SKY_LAVENDER: Color = Color("#4B476B")
const COLOR_SKY_ORANGE: Color = Color("#E58A52")
const COLOR_SKY_GOLD: Color = Color("#F6C77A")
const COLOR_CONCRETE_WARM: Color = Color("#46424A")
const COLOR_BRICK_WORN: Color = Color("#5B3A35")
const COLOR_RUST_METAL: Color = Color("#6B4232")
const COLOR_SHEET_METAL: Color = Color("#505A66")
const COLOR_DUCT_STEEL: Color = Color("#343C48")
const COLOR_ROOF_TRIM: Color = Color("#C2B8B0")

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


# --- 4 capas Parallax2D en paleta amanecer industrial ---

func _build_parallax_layers() -> Parallax2D:
	parallax_layers.clear()

	# Capa 1 (0.06, 0.03): cielo degradado amanecer, sol naciente y nubes bajas anaranjadas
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
	sky_rect.position = Vector2(-400.0, -780.0)
	sky_rect.size = Vector2(1800.0, 2100.0)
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

	# Capa 2 (0.18, 0.08): chimeneas fabriles y grúas portuarias lejanas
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

	# Capa 3 (0.42, 0.18): bloques de departamentos con tendederos y antenas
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

	var clothesline: Line2D = Line2D.new()
	clothesline.width = 2.0
	clothesline.default_color = Color("#8D6E63", 0.70)
	clothesline.points = PackedVector2Array([
		Vector2(380.0, 150.0),
		Vector2(405.0, 164.0),
		Vector2(430.0, 150.0),
	])
	mid_layer.add_child(clothesline)

	# Capa 4 (1.0, 1.0): plano jugable de props (tuberías, carteles viejos, vapor y palomas)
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
	# Azotea 1A amplia con 3 HVAC rítmicos y conducto metálico a 38 px (obliga a Slide)
	_add_solid_platform(_world_geometry, -200.0, 3400.0, 0.0, 520.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(950.0, 0.0), Vector2(56.0, 44.0), "hvac")
	_spawn_vault_obstacle(_world_geometry, Vector2(1650.0, 0.0), Vector2(56.0, 44.0), "hvac")
	_spawn_vault_obstacle(_world_geometry, Vector2(2350.0, 0.0), Vector2(56.0, 44.0), "hvac")

	# Conducto metálico elevado: 38 px libres sobre y=0 con borde ámbar industrial (#FFB300)
	_add_overhead_duct(_world_geometry, 2850.0, 3190.0, -38.0, 74.0, COLOR_DUCT_STEEL)

	# Primer hueco entre edificios (260 px) CON balcón inferior de recuperación (sin caída letal)
	_add_solid_platform(_world_geometry, 3260.0, 3840.0, 148.0, 260.0, COLOR_BRICK_WORN, UIKit.COLOR_AMBER, 3.0)
	_add_solid_platform(_world_geometry, 3690.0, 3840.0, 76.0, 72.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM, 3.0)

	# Azotea 1B
	_add_solid_platform(_world_geometry, 3660.0, 6200.0, 0.0, 520.0, COLOR_BRICK_WORN, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(4450.0, 0.0), Vector2(54.0, 44.0), "chimney")
	_spawn_vault_obstacle(_world_geometry, Vector2(5350.0, 0.0), Vector2(56.0, 44.0), "hvac")

	# Azotea 1C hasta Checkpoint 1 (hueco 280 px)
	_add_solid_platform(_world_geometry, 6480.0, 8900.0, -24.0, 540.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(7350.0, -24.0), Vector2(56.0, 44.0), "hvac")

	# Decoración y bandadas de palomas 2D
	_add_decorative_billboard(props_layer, Vector2(480.0, 0.0), "DAWN STEEL CO.")
	_add_decorative_clothesline(props_layer, Vector2(3980.0, 0.0), 260.0)
	_add_pigeon_flock(props_layer, Vector2(640.0, 0.0))
	_add_pigeon_flock(props_layer, Vector2(2620.0, 0.0))
	_add_pigeon_flock(props_layer, Vector2(8050.0, -24.0))


# --- Tramo 2: Descenso en lámina (25 % a 50 %, x = 8500..17000) ---

func _build_section_2_sheet_metal_descent(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(8520.0, -24.0), 1)

	# Techo inclinado #1 (~19.5° descendente para acelerar en Slide hacia Rush)
	_add_slope_roof(_world_geometry, 8900.0, -24.0, 9900.0, 330.0, 120.0, COLOR_SHEET_METAL, UIKit.COLOR_AMBER)

	# Puente intermedio
	_add_solid_platform(_world_geometry, 9900.0, 10550.0, 330.0, 420.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(10220.0, 330.0), Vector2(54.0, 44.0), "chimney")

	# Techo inclinado #2 (~19.2° descendente)
	_add_slope_roof(_world_geometry, 10550.0, 330.0, 11500.0, 660.0, 120.0, COLOR_SHEET_METAL, UIKit.COLOR_AMBER)

	# Pista de despegue sobre avenida
	_add_solid_platform(_world_geometry, 11500.0, 12050.0, 660.0, 420.0, COLOR_BRICK_WORN, UIKit.COLOR_AMBER)

	# RUTA DUAL sobre avenida (x = 12050..15240):
	# Ruta alta: cartel metálico superior elevado para ejecutar Trick y conservar 100 % momentum
	_add_solid_platform(_world_geometry, 12460.0, 13580.0, 590.0, 34.0, COLOR_RUST_METAL, UIKit.COLOR_CYAN, 4.0)
	_add_solid_platform(_world_geometry, 14020.0, 14900.0, 660.0, 42.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM, 4.0)

	# Ruta baja: cornisa inferior a y=1040 (caída de 380 px > 360 px -> exige Roll para +20 % y evitar stun)
	_add_solid_platform(_world_geometry, 12260.0, 14320.0, 1040.0, 140.0, COLOR_CONCRETE_WARM, UIKit.COLOR_AMBER, 4.0)
	_add_solid_platform(_world_geometry, 14450.0, 14760.0, 910.0, 40.0, COLOR_BRICK_WORN, COLOR_ROOF_TRIM, 3.0)
	_add_solid_platform(_world_geometry, 14880.0, 15160.0, 780.0, 40.0, COLOR_BRICK_WORN, COLOR_ROOF_TRIM, 3.0)

	# Azotea de reunión hacia Checkpoint 2
	_add_solid_platform(_world_geometry, 15240.0, 18200.0, 660.0, 440.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(15950.0, 660.0), Vector2(56.0, 44.0), "hvac")

	_add_decorative_billboard(props_layer, Vector2(12980.0, 590.0), "METRO EXPRESS")
	_add_pigeon_flock(props_layer, Vector2(16520.0, 660.0))


# --- Tramo 3: Calderas y andamios (50 % a 75 %, x = 17000..25500) ---

func _build_section_3_boilers_and_scaffolds(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(17020.0, 660.0), 2)

	# Columnas de vapor verticales (CPUParticles2D, obstrucción visual no letal)
	_add_steam_column(props_layer, Vector2(17550.0, 660.0))
	_add_steam_column(props_layer, Vector2(18050.0, 660.0))

	# Patio profundo letal #1 con 4 andamios colapsables encadenados (0.80 s)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(18540.0, 660.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19010.0, 648.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19480.0, 660.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(19950.0, 648.0), Vector2(224.0, 24.0), 0.80)

	# Azotea central de calderas
	_add_solid_platform(_world_geometry, 20320.0, 22600.0, 660.0, 440.0, COLOR_RUST_METAL, COLOR_ROOF_TRIM)
	_add_steam_column(props_layer, Vector2(20620.0, 660.0))
	_spawn_vault_obstacle(_world_geometry, Vector2(21150.0, 660.0), Vector2(54.0, 44.0), "chimney")
	_spawn_vault_obstacle(_world_geometry, Vector2(21950.0, 660.0), Vector2(56.0, 44.0), "hvac")
	_add_steam_column(props_layer, Vector2(22360.0, 660.0))

	# Patio secundario con 2 andamios colapsables adicionales (0.80 s)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(22970.0, 650.0), Vector2(224.0, 24.0), 0.80)
	_spawn_collapsible_scaffold(_world_geometry, Vector2(23490.0, 650.0), Vector2(224.0, 24.0), 0.80)

	# Salida de calderas hacia Checkpoint 3
	_add_solid_platform(_world_geometry, 23880.0, 25500.0, 660.0, 440.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_add_steam_column(props_layer, Vector2(24650.0, 660.0))
	_add_pigeon_flock(props_layer, Vector2(25050.0, 660.0))


# --- Tramo 4: Sprint hacia la estación (75 % a 100 %, x = 25500..35400) ---

func _build_section_4_station_sprint(props_layer: Parallax2D) -> void:
	_spawn_checkpoint(_world_geometry, Vector2(25520.0, 660.0), 3)

	# Pista rápida con 4 tinacos consecutivos + pasarela de acero a 38 px + aceleración final
	_add_solid_platform(_world_geometry, 25500.0, 32300.0, 660.0, 440.0, COLOR_CONCRETE_WARM, COLOR_ROOF_TRIM)
	_spawn_vault_obstacle(_world_geometry, Vector2(26450.0, 660.0), Vector2(58.0, 46.0), "water_tank")
	_spawn_vault_obstacle(_world_geometry, Vector2(27200.0, 660.0), Vector2(58.0, 46.0), "water_tank")
	_spawn_vault_obstacle(_world_geometry, Vector2(27950.0, 660.0), Vector2(58.0, 46.0), "water_tank")
	_spawn_vault_obstacle(_world_geometry, Vector2(28700.0, 660.0), Vector2(58.0, 46.0), "water_tank")

	# Pasarela de acero larga para Slide prolongado (38 px libres, señalización ámbar)
	_add_overhead_duct(_world_geometry, 29450.0, 30350.0, 660.0 - 38.0, 82.0, COLOR_DUCT_STEEL)

	# Rampa final de impulso hacia la cornisa de lanzamiento (x = 32300..33500)
	_add_slope_roof(_world_geometry, 32300.0, 660.0, 33000.0, 740.0, 120.0, COLOR_SHEET_METAL, UIKit.COLOR_AMBER)
	_add_solid_platform(_world_geometry, 33000.0, 33500.0, 740.0, 360.0, COLOR_CONCRETE_WARM, UIKit.COLOR_CYAN, 5.0)

	# Salto final de 9 metros exactos (576 px: x = 33500 -> x = 34076) hacia el tren elevado
	_build_elevated_train_station(props_layer, 34076.0, 788.0)
	_spawn_finish_beacon(_world_geometry, Vector2(34320.0, 788.0))


func _build_elevated_train_station(props_layer: Parallax2D, train_start_x: float, roof_y: float) -> void:
	# Techo transitable del tren elevado detenido en la estación
	_add_solid_platform(_world_geometry, train_start_x, train_start_x + 1320.0, roof_y, 128.0, Color("#26303D"), UIKit.COLOR_CYAN, 5.0)

	# Ventanas iluminadas del tren elevado y columnas de vía
	for car_idx: int in range(3):
		var car_x: float = train_start_x + 36.0 + float(car_idx) * 420.0
		for win_idx: int in range(5):
			var win: Polygon2D = Polygon2D.new()
			win.color = Color("#00E5FF", 0.55)
			var wx: float = car_x + float(win_idx) * 72.0
			win.polygon = PackedVector2Array([
				Vector2(wx, roof_y + 28.0),
				Vector2(wx + 52.0, roof_y + 28.0),
				Vector2(wx + 52.0, roof_y + 72.0),
				Vector2(wx, roof_y + 72.0),
			])
			props_layer.add_child(win)

	# Marquesina decorativa de la estación en el fondo
	var canopy: Polygon2D = Polygon2D.new()
	canopy.color = Color("#1F2633", 0.90)
	canopy.polygon = PackedVector2Array([
		Vector2(train_start_x - 40.0, roof_y - 260.0),
		Vector2(train_start_x + 1360.0, roof_y - 260.0),
		Vector2(train_start_x + 1360.0, roof_y - 236.0),
		Vector2(train_start_x - 40.0, roof_y - 236.0),
	])
	props_layer.add_child(canopy)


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
		var a: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(a), sin(a)) * radius
	poly.polygon = verts
	return poly
