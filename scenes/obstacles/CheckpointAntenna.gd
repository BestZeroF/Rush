class_name CheckpointAntenna
extends ResettableObstacle

## Antena de checkpoint (grupo checkpoints + resettable_objects).
## Baliza roja (#FF3D3D) -> cian brillante (#00E5FF) con pulso al cruzarla; una activación por intento hasta reset().

const COLOR_IDLE_RED: Color = Color("#FF3D3D")
const COLOR_ACTIVE_CYAN: Color = Color("#00E5FF")
const COLOR_MAST: Color = Color("#2C3545")

@export var checkpoint_index: int = 1
@export var spawn_offset: Vector2 = Vector2.ZERO

var _activated: bool = false
var _pulse_timer: float = 0.0
var _trigger_area: Area2D = null
var _beacon_orb: Polygon2D = null
var _pulse_ring: Line2D = null


func _ready() -> void:
	super._ready()
	add_to_group(SignalBus.GRUPO_CHECKPOINTS)
	_build_trigger_area()
	_build_visual()
	reset()


func _build_trigger_area() -> void:
	_trigger_area = Area2D.new()
	_trigger_area.name = "CheckpointArea"
	_trigger_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_trigger_area.collision_mask = SignalBus.LAYER_JUGADOR
	_trigger_area.monitoring = true
	_trigger_area.monitorable = false
	_trigger_area.add_to_group(SignalBus.GRUPO_CHECKPOINTS)
	add_child(_trigger_area)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(48.0, 220.0)
	var col: CollisionShape2D = CollisionShape2D.new()
	col.name = "CheckpointCollider"
	col.shape = shape
	col.position = Vector2(0.0, -110.0)
	_trigger_area.add_child(col)
	_trigger_area.body_entered.connect(_on_body_entered)


func _build_visual() -> void:
	var base: Polygon2D = Polygon2D.new()
	base.color = Color("#1B222E")
	base.polygon = PackedVector2Array([
		Vector2(-14.0, 0.0),
		Vector2(-10.0, -16.0),
		Vector2(10.0, -16.0),
		Vector2(14.0, 0.0),
	])
	add_child(base)

	var mast: Line2D = Line2D.new()
	mast.name = "AntennaMast"
	mast.width = 5.0
	mast.default_color = COLOR_MAST
	mast.points = PackedVector2Array([Vector2(0.0, -14.0), Vector2(0.0, -118.0)])
	add_child(mast)

	var crossbar: Line2D = Line2D.new()
	crossbar.width = 3.0
	crossbar.default_color = Color("#4B5B73")
	crossbar.points = PackedVector2Array([Vector2(-18.0, -96.0), Vector2(18.0, -96.0)])
	add_child(crossbar)

	_beacon_orb = _create_circle_polygon(Vector2(0.0, -124.0), 9.0, 14, COLOR_IDLE_RED)
	_beacon_orb.name = "BeaconOrb"
	add_child(_beacon_orb)

	_pulse_ring = Line2D.new()
	_pulse_ring.name = "ActivationPulseRing"
	_pulse_ring.position = Vector2(0.0, -124.0)
	_pulse_ring.width = 3.0
	_pulse_ring.closed = true
	_pulse_ring.visible = false
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(16)
	for i: int in range(16):
		var a: float = TAU * float(i) / 16.0
		pts[i] = Vector2(cos(a), sin(a)) * 14.0
	_pulse_ring.points = pts
	add_child(_pulse_ring)


func _create_circle_polygon(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var a: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(a), sin(a)) * radius
	poly.polygon = verts
	return poly


func _process(delta: float) -> void:
	if _pulse_ring == null:
		return
	if _pulse_timer > 0.0:
		_pulse_timer = maxf(_pulse_timer - delta, 0.0)
		var t: float = 1.0 - (_pulse_timer / 0.45)
		_pulse_ring.visible = true
		_pulse_ring.scale = Vector2.ONE * lerpf(0.8, 3.2, t)
		_pulse_ring.default_color = Color(COLOR_ACTIVE_CYAN.r, COLOR_ACTIVE_CYAN.g, COLOR_ACTIVE_CYAN.b, 1.0 - t)
	else:
		_pulse_ring.visible = false


func _on_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		activate_for_player(body as PlayerController)


func activate_for_player(player: PlayerController) -> bool:
	if _activated or player == null:
		return false
	_activated = true
	_pulse_timer = 0.45
	if _beacon_orb != null:
		_beacon_orb.color = COLOR_ACTIVE_CYAN
	var spawn_pt: Vector2 = get_spawn_world_position()
	# PlayerController.set_checkpoint actualiza active_checkpoint_position y emite SignalBus.checkpoint_reached.
	player.set_checkpoint(checkpoint_index, spawn_pt)
	return true


func get_spawn_world_position() -> Vector2:
	return global_position + spawn_offset


func is_activated() -> bool:
	return _activated


func reset() -> void:
	_activated = false
	_pulse_timer = 0.0
	if _beacon_orb != null:
		_beacon_orb.color = COLOR_IDLE_RED
	if _pulse_ring != null:
		_pulse_ring.visible = false
