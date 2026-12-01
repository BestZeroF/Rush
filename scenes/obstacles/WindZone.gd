class_name WindZone
extends ResettableObstacle

## Zona de viento lateral en altura (Nivel 3: aguja celeste, grupo wind_zones).
## Viento en contra (-1 respecto al sentido del corredor) reduce velocidad aérea en -20 %;
## viento a favor (+1) incrementa velocidad aérea en +28 % y prolonga saltos.
## Actualiza player.wind_force para que ScarfPhysics2D y los efectos visuales reaccionen.

const COLOR_TAILWIND: Color = Color("#00E5FF")
const COLOR_HEADWIND: Color = Color("#FF6D00")
const COLOR_TARP_ORANGE: Color = Color("#FF6D00")
const COLOR_POLE: Color = Color("#475569")

@export var zone_size: Vector2 = Vector2(900.0, 420.0)
@export var wind_direction: int = 1
@export var headwind_air_penalty: float = 0.20
@export var tailwind_air_boost: float = 0.28

var _effective_size: Vector2 = Vector2(900.0, 420.0)
var _wind_area: Area2D = null
var _wind_collider: CollisionShape2D = null
var _particles: CPUParticles2D = null
var _chevrons: Array[Line2D] = []
var _tarps: Array[Polygon2D] = []
var _tracked_players: Array[PlayerController] = []
var _anim_phase: float = 0.0


func _ready() -> void:
	super._ready()
	add_to_group(SignalBus.GRUPO_WIND_ZONES)
	_effective_size = Vector2(maxf(zone_size.x, 120.0), maxf(zone_size.y, 120.0))
	_build_physics()
	_build_visual()
	reset()


func _process(delta: float) -> void:
	_anim_phase += delta * 2.8
	var safe_dir: float = float(_safe_direction())
	var half_w: float = _effective_size.x * 0.5
	var accent: Color = COLOR_TAILWIND if safe_dir > 0.0 else COLOR_HEADWIND

	for i: int in range(_chevrons.size()):
		var chev: Line2D = _chevrons[i]
		if is_instance_valid(chev):
			var scroll: float = fposmod(_anim_phase * 0.45 + float(i) / maxf(float(_chevrons.size()), 1.0), 1.0)
			var x_pos: float = lerpf(-half_w + 40.0, half_w - 40.0, scroll if safe_dir > 0.0 else (1.0 - scroll))
			chev.position.x = x_pos
			var alpha: float = sin(scroll * PI) * 0.58
			chev.default_color = Color(accent.r, accent.g, accent.b, alpha)

	for t_idx: int in range(_tarps.size()):
		var tarp: Polygon2D = _tarps[t_idx]
		if is_instance_valid(tarp):
			var wave_a: float = sin(_anim_phase * 5.6 + float(t_idx) * 1.3) * 7.0
			var wave_b: float = cos(_anim_phase * 7.4 + float(t_idx) * 1.9) * 5.0
			tarp.polygon = PackedVector2Array([
				Vector2(0.0, 0.0),
				Vector2(safe_dir * 26.0, 3.0 + wave_a * 0.45),
				Vector2(safe_dir * 52.0, 6.0 + wave_a),
				Vector2(safe_dir * 48.0, 22.0 + wave_b),
				Vector2(safe_dir * 22.0, 19.0 + wave_b * 0.5),
				Vector2(0.0, 18.0),
			])


func _physics_process(_delta: float) -> void:
	var active: Array[PlayerController] = []
	for p: PlayerController in _tracked_players:
		if is_instance_valid(p) and not active.has(p):
			active.append(p)
	if _wind_area != null and _wind_area.monitoring:
		for body: Node2D in _wind_area.get_overlapping_bodies():
			if body is PlayerController:
				var p: PlayerController = body as PlayerController
				if not active.has(p):
					active.append(p)
	for rider: PlayerController in active:
		apply_to_player(rider)


func _safe_direction() -> int:
	return -1 if wind_direction < 0 else 1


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
	var safe_dir: float = float(_safe_direction())
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y
	var accent: Color = COLOR_TAILWIND if safe_dir > 0.0 else COLOR_HEADWIND

	# Velo translúcido atmosférico del corredor de viento
	var tint_band: Polygon2D = Polygon2D.new()
	tint_band.name = "WindCorridorTint"
	tint_band.color = Color(accent.r, accent.g, accent.b, 0.08)
	tint_band.polygon = PackedVector2Array([
		Vector2(-half_w, 0.0),
		Vector2(-half_w, -h),
		Vector2(half_w, -h),
		Vector2(half_w, 0.0),
	])
	add_child(tint_band)

	# Cheurones direccionales animados de lectura rápida (< 150 ms)
	_chevrons.clear()
	var chev_count: int = clampi(int(_effective_size.x / 180.0), 3, 8)
	for i: int in range(chev_count):
		var chev: Line2D = Line2D.new()
		chev.name = "WindChevron_%d" % i
		chev.width = 3.2
		chev.default_color = Color(accent.r, accent.g, accent.b, 0.45)
		var y_row: float = -h * (0.28 + float(i % 3) * 0.24)
		chev.position = Vector2(0.0, y_row)
		chev.points = PackedVector2Array([
			Vector2(-safe_dir * 16.0, -14.0),
			Vector2(safe_dir * 6.0, 0.0),
			Vector2(-safe_dir * 16.0, 14.0),
		])
		add_child(chev)
		_chevrons.append(chev)

	# Lonas naranjas de obra ondeando en los extremos del corredor
	_tarps.clear()
	var pole_xs: Array[float] = [-half_w + 18.0, half_w - 18.0]
	for idx: int in range(pole_xs.size()):
		var px: float = pole_xs[idx]
		var pole: Line2D = Line2D.new()
		pole.name = "WindPole_%d" % idx
		pole.width = 4.0
		pole.default_color = COLOR_POLE
		pole.points = PackedVector2Array([Vector2(px, 0.0), Vector2(px, -84.0)])
		add_child(pole)

		var tarp: Polygon2D = Polygon2D.new()
		tarp.name = "FlutterTarp_%d" % idx
		tarp.position = Vector2(px, -80.0)
		tarp.color = Color(COLOR_TARP_ORANGE.r, COLOR_TARP_ORANGE.g, COLOR_TARP_ORANGE.b, 0.88)
		tarp.polygon = PackedVector2Array([
			Vector2(0.0, 0.0),
			Vector2(safe_dir * 48.0, 4.0),
			Vector2(safe_dir * 44.0, 20.0),
			Vector2(0.0, 18.0),
		])
		add_child(tarp)
		_tarps.append(tarp)

	# Partículas direccionales de ráfagas
	_particles = CPUParticles2D.new()
	_particles.name = "WindParticles"
	_particles.position = Vector2(-safe_dir * half_w * 0.72, -h * 0.5)
	_particles.emitting = true
	_particles.amount = 24
	_particles.lifetime = 0.85
	_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_particles.emission_rect_extents = Vector2(36.0, h * 0.44)
	_particles.direction = Vector2(safe_dir, 0.0)
	_particles.spread = 4.0
	_particles.gravity = Vector2.ZERO
	_particles.initial_velocity_min = 420.0
	_particles.initial_velocity_max = 680.0
	_particles.scale_amount_min = 2.0
	_particles.scale_amount_max = 4.2
	_particles.color = Color(accent.r, accent.g, accent.b, 0.65)
	add_child(_particles)


func _on_wind_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		var player: PlayerController = body as PlayerController
		if not _tracked_players.has(player):
			_tracked_players.append(player)
		apply_to_player(player)


func _on_wind_body_exited(body: Node2D) -> void:
	if body is PlayerController:
		var player: PlayerController = body as PlayerController
		_tracked_players.erase(player)
		remove_from_player(player)


func apply_to_player(player: PlayerController) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.set_wind_zone_effect(_safe_direction(), headwind_air_penalty, tailwind_air_boost)


func remove_from_player(player: PlayerController) -> void:
	if player == null or not is_instance_valid(player):
		return
	player.clear_wind_zone_effect()


func reset() -> void:
	for player: PlayerController in _tracked_players:
		if is_instance_valid(player):
			player.clear_wind_zone_effect()
	_tracked_players.clear()
	_anim_phase = 0.0


func get_wind_direction() -> int:
	return _safe_direction()


func get_wind_area() -> Area2D:
	return _wind_area


func get_effective_size() -> Vector2:
	return _effective_size
