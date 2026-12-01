class_name BouncyAwning
extends ResettableObstacle

## Toldo elástico amarillo/ámbar industrial (#FFB300) exclusivo de Nivel 2.
## Impulsa al corredor mediante PlayerController.apply_external_bounce(bounce_velocity, momentum_boost)
## con cooldown anti-doble-disparo (0.12 s) y deformación elástica visible.

const COLOR_AWNING_AMBER: Color = Color("#FFB300")
const COLOR_AWNING_DARK: Color = Color("#1B2432")
const COLOR_AWNING_BRIGHT: Color = Color("#FFE600")
const COLOR_BRACKET: Color = Color("#334155")

@export var awning_size: Vector2 = Vector2(140.0, 26.0)
@export var bounce_velocity: Vector2 = Vector2(220.0, -920.0)
@export var momentum_boost: float = 18.0
@export var trigger_cooldown_sec: float = 0.12

var _effective_size: Vector2 = Vector2(140.0, 26.0)
var _cooldown_timer: float = 0.0
var _deform_scale: Vector2 = Vector2.ONE

var _bounce_area: Area2D = null
var _bounce_collider: CollisionShape2D = null
var _visual_root: Node2D = null
var _bounce_sparks: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	_effective_size = Vector2(maxf(awning_size.x, 48.0), maxf(awning_size.y, 20.0))
	_build_physics()
	_build_visual()
	reset()


func _physics_process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)


func _process(delta: float) -> void:
	if _visual_root != null:
		_deform_scale = _deform_scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
		_visual_root.scale = _deform_scale


func _build_physics() -> void:
	_bounce_area = Area2D.new()
	_bounce_area.name = "BounceArea"
	_bounce_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_bounce_area.collision_mask = SignalBus.LAYER_JUGADOR
	_bounce_area.monitoring = true
	_bounce_area.monitorable = false
	add_child(_bounce_area)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(_effective_size.x, maxf(_effective_size.y + 12.0, 32.0))
	_bounce_collider = CollisionShape2D.new()
	_bounce_collider.name = "BounceCollider"
	_bounce_collider.shape = shape
	_bounce_area.add_child(_bounce_collider)
	_bounce_area.body_entered.connect(_on_bounce_body_entered)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var half_h: float = _effective_size.y * 0.5

	# Soportes metálicos fijos a la fachada
	for side_dir: float in [-1.0, 1.0]:
		var strut: Line2D = Line2D.new()
		strut.name = "AwningStrut"
		strut.width = 4.0
		strut.default_color = COLOR_BRACKET
		strut.points = PackedVector2Array([
			Vector2(side_dir * (half_w - 10.0), half_h + 18.0),
			Vector2(side_dir * (half_w - 6.0), -half_h + 4.0),
		])
		add_child(strut)

	_visual_root = Node2D.new()
	_visual_root.name = "AwningVisualRoot"
	add_child(_visual_root)

	# Lona inclinada tensada con franjas alternas amarillo/ámbar industrial y carbón
	var canopy_base: Polygon2D = Polygon2D.new()
	canopy_base.name = "CanopyBase"
	canopy_base.color = COLOR_AWNING_AMBER
	canopy_base.polygon = PackedVector2Array([
		Vector2(-half_w, -half_h - 4.0),
		Vector2(half_w, -half_h + 4.0),
		Vector2(half_w + 6.0, half_h),
		Vector2(-half_w - 6.0, half_h - 4.0),
	])
	_visual_root.add_child(canopy_base)

	var stripe_count: int = 5
	var stripe_w: float = _effective_size.x / float(stripe_count)
	for i: int in range(stripe_count):
		if i % 2 == 1:
			var sx0: float = -half_w + float(i) * stripe_w
			var sx1: float = sx0 + stripe_w
			var t0: float = float(i) / float(stripe_count)
			var t1: float = float(i + 1) / float(stripe_count)
			var top_y0: float = lerpf(-half_h - 4.0, -half_h + 4.0, t0)
			var top_y1: float = lerpf(-half_h - 4.0, -half_h + 4.0, t1)
			var bot_y0: float = lerpf(half_h - 4.0, half_h, t0)
			var bot_y1: float = lerpf(half_h - 4.0, half_h, t1)
			var stripe: Polygon2D = Polygon2D.new()
			stripe.color = COLOR_AWNING_DARK
			stripe.polygon = PackedVector2Array([
				Vector2(sx0, top_y0),
				Vector2(sx1, top_y1),
				Vector2(sx1, bot_y1),
				Vector2(sx0, bot_y0),
			])
			_visual_root.add_child(stripe)

	# Borde elástico superior luminoso (lectura inmediata de rebote)
	var top_trim: Line2D = Line2D.new()
	top_trim.name = "BounceTopEdge"
	top_trim.width = 4.2
	top_trim.default_color = COLOR_AWNING_BRIGHT
	top_trim.points = PackedVector2Array([
		Vector2(-half_w, -half_h - 4.0),
		Vector2(half_w, -half_h + 4.0),
	])
	_visual_root.add_child(top_trim)

	# Flecha cheurón ascendente sutil sobre el toldo
	var arrow: Line2D = Line2D.new()
	arrow.name = "BounceChevron"
	arrow.width = 2.6
	arrow.default_color = Color("#F5FCFF", 0.78)
	arrow.points = PackedVector2Array([
		Vector2(-10.0, -half_h - 10.0),
		Vector2(0.0, -half_h - 20.0),
		Vector2(10.0, -half_h - 10.0),
	])
	_visual_root.add_child(arrow)

	_bounce_sparks = CPUParticles2D.new()
	_bounce_sparks.name = "BounceSparks"
	_bounce_sparks.position = Vector2(0.0, -half_h)
	_bounce_sparks.amount = 16
	_bounce_sparks.lifetime = 0.32
	_bounce_sparks.one_shot = true
	_bounce_sparks.explosiveness = 0.90
	_bounce_sparks.emitting = false
	_bounce_sparks.direction = Vector2(0.0, -1.0)
	_bounce_sparks.spread = 58.0
	_bounce_sparks.gravity = Vector2(0.0, 520.0)
	_bounce_sparks.initial_velocity_min = 120.0
	_bounce_sparks.initial_velocity_max = 260.0
	_bounce_sparks.scale_amount_min = 2.5
	_bounce_sparks.scale_amount_max = 5.5
	_bounce_sparks.color = COLOR_AWNING_BRIGHT
	add_child(_bounce_sparks)


func _on_bounce_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		trigger_bounce_for_player(body as PlayerController)


func trigger_bounce_for_player(player: PlayerController) -> bool:
	if _cooldown_timer > 0.0 or player == null or not is_instance_valid(player):
		return false
	if player.is_respawning():
		return false

	_cooldown_timer = trigger_cooldown_sec
	_deform_scale = Vector2(1.16, 0.68)
	if _visual_root != null:
		_visual_root.scale = _deform_scale
	if _bounce_sparks != null:
		_bounce_sparks.restart()
		_bounce_sparks.emitting = true

	AudioManager.play_sfx("awning_bounce", 0.04)
	player.apply_external_bounce(bounce_velocity, momentum_boost)
	return true


func reset() -> void:
	_cooldown_timer = 0.0
	_deform_scale = Vector2.ONE
	if _visual_root != null:
		_visual_root.scale = Vector2.ONE
	if _bounce_sparks != null:
		_bounce_sparks.emitting = false


func is_on_cooldown() -> bool:
	return _cooldown_timer > 0.0


func get_bounce_area() -> Area2D:
	return _bounce_area
