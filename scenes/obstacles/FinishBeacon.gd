class_name FinishBeacon
extends ResettableObstacle

## Baliza vertical de meta multi-nivel: haz estilizado cian/blanco con área anti-tunneling
## (altura configurable hasta 680+ px) y clasificación automática de ruta final
## ("Ruta alta", "Ruta media" o "Ruta baja") según coordenada Y de llegada.

signal finish_reached(player: PlayerController)

const COLOR_BEAM_CYAN: Color = Color("#00E5FF")
const COLOR_BEAM_WHITE: Color = Color("#F8FAFC")
const COLOR_BEAM_AMBER: Color = Color("#FFB300")

const ROUTE_HIGH: String = "Ruta alta"
const ROUTE_MID: String = "Ruta media"
const ROUTE_LOW: String = "Ruta baja"

@export var beacon_height: float = 300.0
@export var high_route_max_y: float = -1000000.0
@export var low_route_min_y: float = 1000000.0
@export var route_thresholds_configured: bool = false

var _triggered: bool = false
var _anim_time: float = 0.0
var _last_finish_route: String = ROUTE_MID
var _trigger_area: Area2D = null
var _trigger_collider: CollisionShape2D = null
var _trigger_shape: RectangleShape2D = null
var _outer_beam: Polygon2D = null
var _core_beam: Polygon2D = null
var _route_markers: Node2D = null


func _ready() -> void:
	super._ready()
	_build_trigger_area()
	_build_visual()
	_sync_height_geometry()
	reset()


func _build_trigger_area() -> void:
	_trigger_area = Area2D.new()
	_trigger_area.name = "FinishArea"
	_trigger_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_trigger_area.collision_mask = SignalBus.LAYER_JUGADOR
	_trigger_area.monitoring = true
	_trigger_area.monitorable = false
	add_child(_trigger_area)

	_trigger_shape = RectangleShape2D.new()
	_trigger_shape.size = Vector2(72.0, maxf(beacon_height, 300.0))
	_trigger_collider = CollisionShape2D.new()
	_trigger_collider.name = "FinishCollider"
	_trigger_collider.shape = _trigger_shape
	_trigger_collider.position = Vector2(0.0, -_trigger_shape.size.y * 0.5)
	_trigger_area.add_child(_trigger_collider)
	_trigger_area.body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	_outer_beam = Polygon2D.new()
	_outer_beam.name = "OuterLightBeam"
	_outer_beam.color = Color(COLOR_BEAM_CYAN.r, COLOR_BEAM_CYAN.g, COLOR_BEAM_CYAN.b, 0.30)
	add_child(_outer_beam)

	_core_beam = Polygon2D.new()
	_core_beam.name = "CoreLightBeam"
	_core_beam.color = Color(COLOR_BEAM_WHITE.r, COLOR_BEAM_WHITE.g, COLOR_BEAM_WHITE.b, 0.85)
	add_child(_core_beam)

	_route_markers = Node2D.new()
	_route_markers.name = "MultiRouteMarkers"
	add_child(_route_markers)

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


func _sync_height_geometry() -> void:
	var h: float = maxf(beacon_height, 300.0)
	var visual_h: float = h + 40.0
	if _trigger_shape != null and _trigger_collider != null:
		_trigger_shape.size = Vector2(72.0, h)
		_trigger_collider.position = Vector2(0.0, -h * 0.5)
	if _outer_beam != null:
		_outer_beam.polygon = PackedVector2Array([
			Vector2(-32.0, 0.0),
			Vector2(-24.0, -visual_h),
			Vector2(24.0, -visual_h),
			Vector2(32.0, 0.0),
		])
	if _core_beam != null:
		_core_beam.polygon = PackedVector2Array([
			Vector2(-8.0, 0.0),
			Vector2(-5.0, -visual_h),
			Vector2(5.0, -visual_h),
			Vector2(8.0, 0.0),
		])
	if _route_markers != null:
		for child: Node in _route_markers.get_children():
			child.queue_free()
		if route_thresholds_configured:
			for thr_y: float in [high_route_max_y, low_route_min_y]:
				var local_y: float = thr_y - position.y
				if local_y < -12.0 and local_y > -visual_h + 12.0:
					var tick: Line2D = Line2D.new()
					tick.width = 2.6
					tick.default_color = Color(COLOR_BEAM_AMBER.r, COLOR_BEAM_AMBER.g, COLOR_BEAM_AMBER.b, 0.72)
					tick.points = PackedVector2Array([Vector2(-34.0, local_y), Vector2(34.0, local_y)])
					_route_markers.add_child(tick)


func configure_multi_route(total_height_px: float, high_max_y: float, low_min_y: float) -> void:
	beacon_height = maxf(total_height_px, 300.0)
	high_route_max_y = high_max_y
	low_route_min_y = low_min_y
	route_thresholds_configured = true
	_sync_height_geometry()


func classify_finish_route(player_y: float) -> String:
	if route_thresholds_configured:
		if player_y <= high_route_max_y:
			return ROUTE_HIGH
		if player_y >= low_route_min_y:
			return ROUTE_LOW
		return ROUTE_MID
	var h: float = maxf(beacon_height, 300.0)
	var base_y: float = global_position.y if is_inside_tree() else position.y
	if player_y <= base_y - h * 0.62:
		return ROUTE_HIGH
	if player_y >= base_y - h * 0.25:
		return ROUTE_LOW
	return ROUTE_MID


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
	if player != null and is_instance_valid(player):
		_last_finish_route = classify_finish_route(player.global_position.y)
	else:
		_last_finish_route = ROUTE_MID
	finish_reached.emit(player)
	return true


func get_last_finish_route() -> String:
	return _last_finish_route


func is_triggered() -> bool:
	return _triggered


func reset() -> void:
	_triggered = false
	_last_finish_route = ROUTE_MID
