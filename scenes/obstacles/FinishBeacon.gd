class_name FinishBeacon
extends ResettableObstacle

## Baliza vertical de meta: haz estilizado cian/blanco con área anti-tunneling (>= 48x260 px).
## Emite finish_reached una sola vez por intento hasta reset().

signal finish_reached(player: PlayerController)

const COLOR_BEAM_CYAN: Color = Color("#00E5FF")
const COLOR_BEAM_WHITE: Color = Color("#F8FAFC")

var _triggered: bool = false
var _anim_time: float = 0.0
var _trigger_area: Area2D = null
var _outer_beam: Polygon2D = null
var _core_beam: Polygon2D = null


func _ready() -> void:
	super._ready()
	_build_trigger_area()
	_build_visual()
	reset()


func _build_trigger_area() -> void:
	_trigger_area = Area2D.new()
	_trigger_area.name = "FinishArea"
	_trigger_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_trigger_area.collision_mask = SignalBus.LAYER_JUGADOR
	_trigger_area.monitoring = true
	_trigger_area.monitorable = false
	add_child(_trigger_area)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(64.0, 300.0)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.name = "FinishCollider"
	col.shape = shape
	col.position = Vector2(0.0, -150.0)
	_trigger_area.add_child(col)
	_trigger_area.body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	_outer_beam = Polygon2D.new()
	_outer_beam.name = "OuterLightBeam"
	_outer_beam.color = Color(COLOR_BEAM_CYAN.r, COLOR_BEAM_CYAN.g, COLOR_BEAM_CYAN.b, 0.30)
	_outer_beam.polygon = PackedVector2Array([
		Vector2(-30.0, 0.0),
		Vector2(-22.0, -340.0),
		Vector2(22.0, -340.0),
		Vector2(30.0, 0.0),
	])
	add_child(_outer_beam)

	_core_beam = Polygon2D.new()
	_core_beam.name = "CoreLightBeam"
	_core_beam.color = Color(COLOR_BEAM_WHITE.r, COLOR_BEAM_WHITE.g, COLOR_BEAM_WHITE.b, 0.85)
	_core_beam.polygon = PackedVector2Array([
		Vector2(-8.0, 0.0),
		Vector2(-5.0, -340.0),
		Vector2(5.0, -340.0),
		Vector2(8.0, 0.0),
	])
	add_child(_core_beam)

	var pad: Polygon2D = Polygon2D.new()
	pad.name = "EmitterPad"
	pad.color = Color("#161B22")
	pad.polygon = PackedVector2Array([
		Vector2(-36.0, 0.0),
		Vector2(-28.0, -10.0),
		Vector2(28.0, -10.0),
		Vector2(36.0, 0.0),
	])
	add_child(pad)

	var pad_trim: Line2D = Line2D.new()
	pad_trim.width = 3.0
	pad_trim.default_color = COLOR_BEAM_CYAN
	pad_trim.points = PackedVector2Array([Vector2(-28.0, -10.0), Vector2(28.0, -10.0)])
	add_child(pad_trim)


func _process(delta: float) -> void:
	_anim_time += delta
	if _outer_beam != null:
		var alpha: float = 0.24 + 0.14 * sin(_anim_time * 5.0)
		_outer_beam.color = Color(COLOR_BEAM_CYAN.r, COLOR_BEAM_CYAN.g, COLOR_BEAM_CYAN.b, alpha)


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		trigger_finish(body as PlayerController)


func trigger_finish(player: PlayerController) -> bool:
	if _triggered:
		return false
	_triggered = true
	finish_reached.emit(player)
	return true


func is_triggered() -> bool:
	return _triggered


func reset() -> void:
	_triggered = false
