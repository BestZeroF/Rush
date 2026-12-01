class_name UpdraftFan
extends ResettableObstacle

## Extractor industrial de corriente ascendente (grupo wind_zones).
## Eleva de forma controlada al corredor dentro de la columna de viento para alcanzar rutas altas
## y ejecutar trucos aéreos que recargan air_dash.

const COLOR_HOUSING: Color = Color("#1F2937")
const COLOR_GRILLE: Color = Color("#475569")
const COLOR_AMBER: Color = Color("#FFB300")
const COLOR_CYAN: Color = Color("#00E5FF")

@export var column_size: Vector2 = Vector2(140.0, 420.0)
@export var lift_acceleration: float = 4200.0
@export var max_upward_speed: float = -880.0

var _effective_size: Vector2 = Vector2(140.0, 420.0)
var _wind_area: Area2D = null
var _wind_collider: CollisionShape2D = null
var _fan_rotor: Node2D = null
var _stream_lines: Array[Line2D] = []
var _stream_phase: float = 0.0
var _tracked_players: Array[PlayerController] = []


func _ready() -> void:
	super._ready()
	add_to_group(SignalBus.GRUPO_WIND_ZONES)
	_effective_size = Vector2(maxf(column_size.x, 56.0), maxf(column_size.y, 120.0))
	_build_physics()
	_build_visual()
	reset()


func _process(delta: float) -> void:
	_stream_phase += delta * 3.8
	if _fan_rotor != null and is_instance_valid(_fan_rotor):
		_fan_rotor.rotation += delta * 18.0
	var h: float = _effective_size.y
	for i: int in range(_stream_lines.size()):
		var line: Line2D = _stream_lines[i]
		if is_instance_valid(line):
			var scroll: float = fposmod(_stream_phase + float(i) * 0.37, 1.0)
			line.position.y = -scroll * (h * 0.72)
			var alpha: float = sin(scroll * PI) * 0.55
			line.default_color = Color(COLOR_CYAN.r, COLOR_CYAN.g, COLOR_CYAN.b, alpha)


func _physics_process(delta: float) -> void:
	var active_riders: Array[PlayerController] = []
	for p: PlayerController in _tracked_players:
		if is_instance_valid(p) and not active_riders.has(p):
			active_riders.append(p)
	if _wind_area != null and _wind_area.monitoring:
		for body: Node2D in _wind_area.get_overlapping_bodies():
			if body is PlayerController:
				var p: PlayerController = body as PlayerController
				if not active_riders.has(p):
					active_riders.append(p)
	for rider: PlayerController in active_riders:
		apply_updraft_to_player(rider, delta)


func _build_physics() -> void:
	_wind_area = Area2D.new()
	_wind_area.name = "WindArea"
	_wind_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_wind_area.collision_mask = SignalBus.LAYER_JUGADOR
	_wind_area.monitoring = true
	_wind_area.monitorable = false
	_wind_area.add_to_group(SignalBus.GRUPO_WIND_ZONES)
	add_child(_wind_area)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = _effective_size
	_wind_collider = CollisionShape2D.new()
	_wind_collider.name = "WindCollider"
	_wind_collider.shape = shape
	_wind_collider.position = Vector2(0.0, -_effective_size.y * 0.5)
	_wind_area.add_child(_wind_collider)

	_wind_area.body_entered.connect(_on_wind_body_entered)
	_wind_area.body_exited.connect(_on_wind_body_exited)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y

	# Carcasa industrial empotrada en el suelo/techo
	var housing: Polygon2D = Polygon2D.new()
	housing.name = "FanHousing"
	housing.color = COLOR_HOUSING
	housing.polygon = PackedVector2Array([
		Vector2(-half_w - 6.0, 14.0),
		Vector2(-half_w - 6.0, -14.0),
		Vector2(half_w + 6.0, -14.0),
		Vector2(half_w + 6.0, 14.0),
	])
	add_child(housing)

	# Rotor giratorio rápido visible tras la rejilla
	_fan_rotor = Node2D.new()
	_fan_rotor.name = "FanBlades"
	_fan_rotor.position = Vector2(0.0, 0.0)
	add_child(_fan_rotor)
	for b: int in range(3):
		var ang: float = (TAU / 3.0) * float(b)
		var blade: Line2D = Line2D.new()
		blade.width = 4.0
		blade.default_color = Color("#94A3B8")
		blade.points = PackedVector2Array([
			Vector2.ZERO,
			Vector2(cos(ang) * (half_w * 0.72), sin(ang) * 7.0),
		])
		_fan_rotor.add_child(blade)

	# Rejilla metálica superior y franjas amarillo/ámbar + cian
	for slat_i: int in range(5):
		var sx: float = lerpf(-half_w + 8.0, half_w - 8.0, float(slat_i) / 4.0)
		var bar: Line2D = Line2D.new()
		bar.width = 2.6
		bar.default_color = COLOR_GRILLE
		bar.points = PackedVector2Array([Vector2(sx, -14.0), Vector2(sx, 12.0)])
		add_child(bar)

	var amber_trim: Line2D = Line2D.new()
	amber_trim.name = "AmberTrim"
	amber_trim.width = 3.5
	amber_trim.default_color = COLOR_AMBER
	amber_trim.points = PackedVector2Array([Vector2(-half_w - 6.0, -14.0), Vector2(half_w + 6.0, -14.0)])
	add_child(amber_trim)

	var cyan_rim: Line2D = Line2D.new()
	cyan_rim.name = "CyanAirRim"
	cyan_rim.width = 2.4
	cyan_rim.default_color = COLOR_CYAN
	cyan_rim.points = PackedVector2Array([Vector2(-half_w, -18.0), Vector2(half_w, -18.0)])
	add_child(cyan_rim)

	# Líneas translúcidas animadas en la columna de aire
	_stream_lines.clear()
	for s_idx: int in range(4):
		var lx: float = lerpf(-half_w * 0.75, half_w * 0.75, float(s_idx) / 3.0)
		var stream: Line2D = Line2D.new()
		stream.width = 2.4
		stream.default_color = Color(COLOR_CYAN.r, COLOR_CYAN.g, COLOR_CYAN.b, 0.35)
		stream.points = PackedVector2Array([Vector2(lx, -20.0), Vector2(lx, -96.0)])
		add_child(stream)
		_stream_lines.append(stream)

	# Partículas ascendentes compatibles con gl_compatibility
	var particles: CPUParticles2D = CPUParticles2D.new()
	particles.name = "UpdraftParticles"
	particles.position = Vector2(0.0, -16.0)
	particles.amount = 28
	particles.lifetime = clampf(h / 460.0, 0.50, 1.85)
	particles.emitting = true
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(half_w * 0.85, 6.0)
	particles.direction = Vector2(0.0, -1.0)
	particles.spread = 8.0
	particles.gravity = Vector2(0.0, -180.0)
	particles.initial_velocity_min = 380.0
	particles.initial_velocity_max = 560.0
	particles.scale_amount_min = 2.5
	particles.scale_amount_max = 5.0
	particles.color = Color("#9BE7FF", 0.58)
	add_child(particles)


func _on_wind_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		var p: PlayerController = body as PlayerController
		if not _tracked_players.has(p):
			_tracked_players.append(p)


func _on_wind_body_exited(body: Node2D) -> void:
	if body is PlayerController:
		_tracked_players.erase(body as PlayerController)


func apply_updraft_to_player(player: PlayerController, delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.apply_updraft(lift_acceleration, max_upward_speed, delta)


func get_wind_area() -> Area2D:
	return _wind_area


func reset() -> void:
	_tracked_players.clear()
	_stream_phase = 0.0
