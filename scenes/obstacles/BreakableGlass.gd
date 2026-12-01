class_name BreakableGlass
extends ResettableObstacle

## Panel de cristal rompible exclusivo de Nivel 2 (grosor mínimo >= 24 px anti-tunneling).
## - En estado Rush (>= 85 %): fractura antes del impacto sin frenar al corredor, dispara
##   CPUParticles2D de fragmentos, shake (3.5, 0.1), slow-mo seguro (50 ms) y SignalBus.glass_shattered.
## - Sin Rush (< 85 %): se mantiene sólido, aplica rebote horizontal (-facing_dir * 260 px/s) y drena momentum a 0.

const MIN_THICKNESS_PX: float = 24.0
const MIN_HEIGHT_PX: float = 48.0
const DETECTOR_EXTRA_WIDTH_PX: float = 32.0
const REBOUND_COOLDOWN_SEC: float = 0.15

const COLOR_FRAME: Color = Color("#1B2432")
const COLOR_FRAME_EDGE: Color = Color("#384960")
const COLOR_GLASS_FILL: Color = Color("#64B5F6", 0.55)
const COLOR_GLASS_GLOSS: Color = Color("#E6F7FF", 0.34)
const COLOR_CRACK_WHITE: Color = Color("#E6F7FF", 0.58)
const COLOR_CRACK_CYAN: Color = Color("#00E5FF", 0.52)

@export var panel_size: Vector2 = Vector2(24.0, 180.0)
@export var slowmo_duration_sec: float = 0.05
@export var slowmo_scale: float = 0.35
@export var rebound_speed_x: float = 260.0

var _effective_size: Vector2 = Vector2(24.0, 180.0)
var _is_shattered: bool = false
var _rebound_cooldown: float = 0.0
var _excepted_players: Array[PlayerController] = []

var _glass_body: StaticBody2D = null
var _glass_collider: CollisionShape2D = null
var _rush_detector: Area2D = null
var _rush_detector_collider: CollisionShape2D = null
var _intact_visual: Node2D = null
var _shatter_particles: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	add_to_group(SignalBus.GRUPO_BREAKABLE_GLASS)
	_effective_size = Vector2(
		maxf(panel_size.x, MIN_THICKNESS_PX),
		maxf(panel_size.y, MIN_HEIGHT_PX)
	)
	_build_physics()
	_build_visual()
	reset()


func _physics_process(delta: float) -> void:
	if _rebound_cooldown > 0.0:
		_rebound_cooldown = maxf(_rebound_cooldown - delta, 0.0)


func _build_physics() -> void:
	_glass_body = StaticBody2D.new()
	_glass_body.name = "GlassBody"
	_glass_body.collision_layer = SignalBus.LAYER_TERRENO
	_glass_body.collision_mask = 0
	_glass_body.add_to_group(SignalBus.GRUPO_BREAKABLE_GLASS)
	add_child(_glass_body)

	var body_shape: RectangleShape2D = RectangleShape2D.new()
	body_shape.size = _effective_size
	_glass_collider = CollisionShape2D.new()
	_glass_collider.name = "GlassCollider"
	_glass_collider.shape = body_shape
	_glass_collider.position = Vector2(0.0, -_effective_size.y * 0.5)
	_glass_body.add_child(_glass_collider)

	# Detector adelantado (>= panel_size.x + 32 px = 56 px -> 16 px de anticipación > 14.4 px/tick en Rush)
	_rush_detector = Area2D.new()
	_rush_detector.name = "RushBreakDetector"
	_rush_detector.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_rush_detector.collision_mask = SignalBus.LAYER_JUGADOR
	_rush_detector.monitoring = true
	_rush_detector.monitorable = false
	add_child(_rush_detector)

	var detect_shape: RectangleShape2D = RectangleShape2D.new()
	detect_shape.size = Vector2(
		maxf(_effective_size.x + DETECTOR_EXTRA_WIDTH_PX, 56.0),
		_effective_size.y
	)
	_rush_detector_collider = CollisionShape2D.new()
	_rush_detector_collider.name = "RushBreakCollider"
	_rush_detector_collider.shape = detect_shape
	_rush_detector_collider.position = Vector2(0.0, -_effective_size.y * 0.5)
	_rush_detector.add_child(_rush_detector_collider)
	_rush_detector.body_entered.connect(_on_detector_body_entered)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y

	# Marco superior e inferior de acero oscuro (permanece tras fractura)
	var top_frame: Polygon2D = Polygon2D.new()
	top_frame.name = "FrameTop"
	top_frame.color = COLOR_FRAME
	top_frame.polygon = PackedVector2Array([
		Vector2(-half_w - 3.0, -h - 8.0),
		Vector2(half_w + 3.0, -h - 8.0),
		Vector2(half_w + 3.0, -h + 4.0),
		Vector2(-half_w - 3.0, -h + 4.0),
	])
	add_child(top_frame)

	var bottom_frame: Polygon2D = Polygon2D.new()
	bottom_frame.name = "FrameBottom"
	bottom_frame.color = COLOR_FRAME
	bottom_frame.polygon = PackedVector2Array([
		Vector2(-half_w - 3.0, -4.0),
		Vector2(half_w + 3.0, -4.0),
		Vector2(half_w + 3.0, 6.0),
		Vector2(-half_w - 3.0, 6.0),
	])
	add_child(bottom_frame)

	# Panel de vidrio intacto
	_intact_visual = Node2D.new()
	_intact_visual.name = "IntactGlassVisual"
	add_child(_intact_visual)

	var pane: Polygon2D = Polygon2D.new()
	pane.name = "GlassPane"
	pane.color = COLOR_GLASS_FILL
	pane.polygon = PackedVector2Array([
		Vector2(-half_w + 2.0, -4.0),
		Vector2(-half_w + 2.0, -h + 4.0),
		Vector2(half_w - 2.0, -h + 4.0),
		Vector2(half_w - 2.0, -4.0),
	])
	_intact_visual.add_child(pane)

	# Reflejo diagonal brillante
	var gloss: Polygon2D = Polygon2D.new()
	gloss.name = "GlassReflection"
	gloss.color = COLOR_GLASS_GLOSS
	gloss.polygon = PackedVector2Array([
		Vector2(-half_w + 3.0, -h * 0.72),
		Vector2(half_w - 3.0, -h * 0.86),
		Vector2(half_w - 3.0, -h * 0.64),
		Vector2(-half_w + 3.0, -h * 0.50),
	])
	_intact_visual.add_child(gloss)

	# Grietas tenues blancas y cian que señalizan que es rompible en Rush
	var crack_a: Line2D = Line2D.new()
	crack_a.name = "GlassCrackA"
	crack_a.width = 1.6
	crack_a.default_color = COLOR_CRACK_WHITE
	crack_a.points = PackedVector2Array([
		Vector2(-half_w + 3.0, -h * 0.65),
		Vector2(0.0, -h * 0.52),
		Vector2(half_w - 3.0, -h * 0.44),
	])
	_intact_visual.add_child(crack_a)

	var crack_b: Line2D = Line2D.new()
	crack_b.name = "GlassCrackB"
	crack_b.width = 1.5
	crack_b.default_color = COLOR_CRACK_CYAN
	crack_b.points = PackedVector2Array([
		Vector2(0.0, -h * 0.52),
		Vector2(-half_w + 4.0, -h * 0.30),
		Vector2(half_w - 4.0, -h * 0.22),
	])
	_intact_visual.add_child(crack_b)

	# Borde luminoso del panel
	var border_l: Line2D = Line2D.new()
	border_l.name = "GlassBorderLeft"
	border_l.width = 2.4
	border_l.default_color = COLOR_CRACK_CYAN
	border_l.points = PackedVector2Array([
		Vector2(-half_w + 1.0, -4.0),
		Vector2(-half_w + 1.0, -h + 4.0),
	])
	_intact_visual.add_child(border_l)

	var border_r: Line2D = Line2D.new()
	border_r.name = "GlassBorderRight"
	border_r.width = 2.4
	border_r.default_color = COLOR_FRAME_EDGE
	border_r.points = PackedVector2Array([
		Vector2(half_w - 1.0, -4.0),
		Vector2(half_w - 1.0, -h + 4.0),
	])
	_intact_visual.add_child(border_r)

	# Partículas de fragmentos triangulares al romperse (gl_compatibility)
	_shatter_particles = CPUParticles2D.new()
	_shatter_particles.name = "ShatterParticles"
	_shatter_particles.position = Vector2(0.0, -h * 0.5)
	_shatter_particles.amount = 28
	_shatter_particles.lifetime = 0.65
	_shatter_particles.one_shot = true
	_shatter_particles.explosiveness = 0.96
	_shatter_particles.emitting = false
	_shatter_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_shatter_particles.emission_rect_extents = Vector2(half_w * 0.7, h * 0.45)
	_shatter_particles.direction = Vector2(1.0, -0.20)
	_shatter_particles.spread = 42.0
	_shatter_particles.gravity = Vector2(0.0, 980.0)
	_shatter_particles.initial_velocity_min = 240.0
	_shatter_particles.initial_velocity_max = 560.0
	_shatter_particles.angular_velocity_min = -420.0
	_shatter_particles.angular_velocity_max = 420.0
	_shatter_particles.scale_amount_min = 3.5
	_shatter_particles.scale_amount_max = 8.0
	_shatter_particles.color = Color("#90CAF9", 0.88)
	add_child(_shatter_particles)


func _on_detector_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		handle_player_contact(body as PlayerController, true)


func handle_player_contact(player: PlayerController, defer_collider_disable: bool = false) -> bool:
	if _is_shattered or player == null or not is_instance_valid(player):
		return false
	if player.is_respawning():
		return false

	if player.is_rush:
		_shatter_for_player(player, defer_collider_disable)
		return true

	if _rebound_cooldown <= 0.0:
		_rebound_cooldown = REBOUND_COOLDOWN_SEC
		AudioManager.play_sfx("glass_rebound", 0.04)
		player.apply_glass_rebound(rebound_speed_x)
	return false


func _shatter_for_player(player: PlayerController, defer_collider_disable: bool) -> void:
	_is_shattered = true
	if _glass_body != null and not _excepted_players.has(player):
		player.add_collision_exception_with(_glass_body)
		_excepted_players.append(player)

	if _glass_collider != null:
		if defer_collider_disable:
			_glass_collider.set_deferred("disabled", true)
		else:
			_glass_collider.disabled = true

	if _intact_visual != null:
		_intact_visual.visible = false

	if _shatter_particles != null:
		var dir_x: float = float(-1 if player.facing_dir < 0 else 1)
		_shatter_particles.direction = Vector2(dir_x, -0.22)
		_shatter_particles.restart()
		_shatter_particles.emitting = true

	var shatter_pos: Vector2 = global_position + Vector2(0.0, -_effective_size.y * 0.5)
	SignalBus.camera_shake_requested.emit(3.5, 0.1)
	GameManager.trigger_glass_slowmo(slowmo_duration_sec, slowmo_scale)
	SignalBus.glass_shattered.emit(shatter_pos)


func reset() -> void:
	_is_shattered = false
	_rebound_cooldown = 0.0
	for p: PlayerController in _excepted_players:
		if is_instance_valid(p) and _glass_body != null and is_instance_valid(_glass_body):
			p.remove_collision_exception_with(_glass_body)
	_excepted_players.clear()

	if _glass_collider != null:
		_glass_collider.disabled = false
	if _intact_visual != null:
		_intact_visual.visible = true
	if _shatter_particles != null:
		_shatter_particles.emitting = false


func is_shattered() -> bool:
	return _is_shattered


func is_collider_disabled() -> bool:
	return _glass_collider != null and _glass_collider.disabled


func get_glass_body() -> StaticBody2D:
	return _glass_body


func get_rush_detector() -> Area2D:
	return _rush_detector


func get_effective_size() -> Vector2:
	return _effective_size
