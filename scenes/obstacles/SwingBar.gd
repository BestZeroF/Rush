class_name SwingBar
extends ResettableObstacle

## Barra de balanceo aéreo exclusiva de Nivel 2.
## Conecta con PlayerController.enter_bar_swing() respetando el cooldown por instancia de 0.25 s.
## Muestra anillo indicador del cuadrante óptimo ascendente para liberación `bar_spin` (+18 % momentum).

const COLOR_SUPPORT: Color = Color("#2C384B")
const COLOR_BAR_WHITE: Color = Color("#F5FCFF")
const COLOR_BAR_CYAN: Color = Color("#00E5FF")

@export var rope_length: float = 112.0
@export var grab_radius: float = 34.0

var _grab_area: Area2D = null
var _grab_collider: CollisionShape2D = null
var _bar_halo: Line2D = null
var _optimal_arc: Line2D = null
var _pulse_time: float = 0.0


func _ready() -> void:
	super._ready()
	_build_physics()
	_build_visual()
	reset()


func _process(delta: float) -> void:
	_pulse_time += delta
	var pulse: float = 0.55 + 0.30 * sin(_pulse_time * 5.2)
	if _bar_halo != null:
		_bar_halo.default_color = Color(COLOR_BAR_CYAN.r, COLOR_BAR_CYAN.g, COLOR_BAR_CYAN.b, pulse)
	if _optimal_arc != null:
		_optimal_arc.default_color = Color(COLOR_BAR_CYAN.r, COLOR_BAR_CYAN.g, COLOR_BAR_CYAN.b, pulse * 0.65)


func _build_physics() -> void:
	_grab_area = Area2D.new()
	_grab_area.name = "GrabArea"
	_grab_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_grab_area.collision_mask = SignalBus.LAYER_JUGADOR
	_grab_area.monitoring = true
	_grab_area.monitorable = false
	add_child(_grab_area)

	var shape: CircleShape2D = CircleShape2D.new()
	shape.radius = maxf(grab_radius, 24.0)
	_grab_collider = CollisionShape2D.new()
	_grab_collider.name = "GrabCollider"
	_grab_collider.shape = shape
	_grab_area.add_child(_grab_collider)
	_grab_area.body_entered.connect(_on_grab_body_entered)


func _build_visual() -> void:
	# Soporte metálico superior
	var rod: Line2D = Line2D.new()
	rod.name = "SupportRod"
	rod.width = 5.0
	rod.default_color = COLOR_SUPPORT
	rod.points = PackedVector2Array([
		Vector2(0.0, -56.0),
		Vector2(0.0, 0.0),
	])
	add_child(rod)

	var bracket: Polygon2D = Polygon2D.new()
	bracket.name = "TopBracket"
	bracket.color = Color("#1B2432")
	bracket.polygon = PackedVector2Array([
		Vector2(-16.0, -64.0),
		Vector2(16.0, -64.0),
		Vector2(12.0, -52.0),
		Vector2(-12.0, -52.0),
	])
	add_child(bracket)

	# Anillo indicador de punto óptimo de suelta (cuadrante ascendente derecho)
	_optimal_arc = Line2D.new()
	_optimal_arc.name = "OptimalReleaseArc"
	_optimal_arc.width = 2.4
	_optimal_arc.default_color = Color(COLOR_BAR_CYAN.r, COLOR_BAR_CYAN.g, COLOR_BAR_CYAN.b, 0.45)
	var arc_pts: PackedVector2Array = PackedVector2Array()
	var segments: int = 12
	var arc_radius: float = maxf(grab_radius * 0.92, 26.0)
	arc_pts.resize(segments + 1)
	for i: int in range(segments + 1):
		var a: float = lerpf(0.15, 1.35, float(i) / float(segments))
		arc_pts[i] = Vector2(sin(a), cos(a)) * arc_radius
	_optimal_arc.points = arc_pts
	add_child(_optimal_arc)

	# Halo cian + barra horizontal blanco brillante
	_bar_halo = Line2D.new()
	_bar_halo.name = "BarGlow"
	_bar_halo.width = 11.0
	_bar_halo.begin_cap_mode = Line2D.LINE_CAP_ROUND
	_bar_halo.end_cap_mode = Line2D.LINE_CAP_ROUND
	_bar_halo.default_color = Color(COLOR_BAR_CYAN.r, COLOR_BAR_CYAN.g, COLOR_BAR_CYAN.b, 0.60)
	_bar_halo.points = PackedVector2Array([Vector2(-24.0, 0.0), Vector2(24.0, 0.0)])
	add_child(_bar_halo)

	var bar_core: Line2D = Line2D.new()
	bar_core.name = "BarCore"
	bar_core.width = 4.6
	bar_core.begin_cap_mode = Line2D.LINE_CAP_ROUND
	bar_core.end_cap_mode = Line2D.LINE_CAP_ROUND
	bar_core.default_color = COLOR_BAR_WHITE
	bar_core.points = PackedVector2Array([Vector2(-22.0, 0.0), Vector2(22.0, 0.0)])
	add_child(bar_core)


func _on_grab_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		try_grab_player(body as PlayerController)


func try_grab_player(player: PlayerController) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return player.enter_bar_swing(self, global_position, rope_length)


func reset() -> void:
	_pulse_time = 0.0


func get_grab_area() -> Area2D:
	return _grab_area
