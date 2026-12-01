class_name CollapsibleScaffold
extends ResettableObstacle

## Andamio colapsable reutilizable (Nivel 1: 0.80 s, Nivel 3: 0.55 s).
## Ciclo exacto a 60 Hz: pisada -> aviso visual rojo/naranja pulsante cuando faltan <= 0.50 s ->
## colapso a collapse_delay_sec con astillas/polvo CPUParticles2D -> respawn tras respawn_delay_sec (3.0 s) o inmediato en reset().

enum ScaffoldPhase {
	INTACT,
	COUNTING,
	COLLAPSED,
}

const TIME_EPSILON: float = 0.0001
const MIN_THICKNESS_PX: float = 24.0
const COLOR_TIMBER: Color = Color("#7A4D2B")
const COLOR_TIMBER_ALT: Color = Color("#633D21")
const COLOR_BRACE: Color = Color("#374151")
const COLOR_BOLT: Color = Color("#94A3B8")
const COLOR_TRIM_IDLE: Color = Color("#FFB300")
const COLOR_WARN_RED: Color = Color("#FF3D3D")
const COLOR_WARN_ORANGE: Color = Color("#FF6D00")

@export var platform_size: Vector2 = Vector2(192.0, 24.0)
@export var collapse_delay_sec: float = 0.80
@export var warning_lead_sec: float = 0.50
@export var respawn_delay_sec: float = 3.0

var _phase: ScaffoldPhase = ScaffoldPhase.INTACT
var _phase_timer: float = 0.0
var _is_warning: bool = false
var _fall_velocity_y: float = 0.0
var _effective_size: Vector2 = Vector2(192.0, 24.0)

var _body: StaticBody2D = null
var _collider: CollisionShape2D = null
var _step_detector: Area2D = null
var _visual_root: Node2D = null
var _deck_poly: Polygon2D = null
var _trim_line: Line2D = null
var _debris_particles: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	_effective_size = Vector2(
		maxf(platform_size.x, MIN_THICKNESS_PX),
		maxf(platform_size.y, MIN_THICKNESS_PX)
	)
	_build_physics()
	_build_visual()
	reset()


func _build_physics() -> void:
	_body = StaticBody2D.new()
	_body.name = "PlatformBody"
	_body.collision_layer = SignalBus.LAYER_VAULT_ANDAMIOS
	_body.collision_mask = 0
	add_child(_body)

	var body_shape: RectangleShape2D = RectangleShape2D.new()
	body_shape.size = _effective_size
	_collider = CollisionShape2D.new()
	_collider.name = "PlatformCollider"
	_collider.shape = body_shape
	_collider.position = Vector2(0.0, _effective_size.y * 0.5)
	_body.add_child(_collider)

	_step_detector = Area2D.new()
	_step_detector.name = "StepDetector"
	_step_detector.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_step_detector.collision_mask = SignalBus.LAYER_JUGADOR
	_step_detector.monitoring = true
	_step_detector.monitorable = false
	add_child(_step_detector)

	var detect_shape: RectangleShape2D = RectangleShape2D.new()
	detect_shape.size = Vector2(_effective_size.x + 8.0, 20.0)
	var detect_col: CollisionShape2D = CollisionShape2D.new()
	detect_col.name = "StepCollider"
	detect_col.shape = detect_shape
	detect_col.position = Vector2(0.0, -8.0)
	_step_detector.add_child(detect_col)
	_step_detector.body_entered.connect(_on_step_body_entered)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var h: float = _effective_size.y

	_visual_root = Node2D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	# Postes verticales y crucetas metálicas en X bajo el andamio
	var truss: Line2D = Line2D.new()
	truss.name = "ScaffoldTruss"
	truss.width = 3.2
	truss.default_color = COLOR_BRACE
	truss.points = PackedVector2Array([
		Vector2(-half_w + 8.0, h),
		Vector2(-half_w + 8.0, h + 30.0),
		Vector2(0.0, h),
		Vector2(half_w - 8.0, h + 30.0),
		Vector2(half_w - 8.0, h),
	])
	_visual_root.add_child(truss)

	var cross_brace_a: Line2D = Line2D.new()
	cross_brace_a.name = "CrossBraceA"
	cross_brace_a.width = 2.2
	cross_brace_a.default_color = Color("#4B5563")
	cross_brace_a.points = PackedVector2Array([
		Vector2(-half_w + 8.0, h),
		Vector2(0.0, h + 30.0),
		Vector2(half_w - 8.0, h),
	])
	_visual_root.add_child(cross_brace_a)

	var lower_bar: Line2D = Line2D.new()
	lower_bar.name = "LowerSupportBar"
	lower_bar.width = 2.6
	lower_bar.default_color = COLOR_BRACE
	lower_bar.points = PackedVector2Array([
		Vector2(-half_w + 8.0, h + 28.0),
		Vector2(half_w - 8.0, h + 28.0),
	])
	_visual_root.add_child(lower_bar)

	# Tablero base de madera
	_deck_poly = Polygon2D.new()
	_deck_poly.name = "TimberDeck"
	_deck_poly.color = COLOR_TIMBER
	_deck_poly.polygon = PackedVector2Array([
		Vector2(-half_w, 0.0),
		Vector2(half_w, 0.0),
		Vector2(half_w, h),
		Vector2(-half_w, h),
	])
	_visual_root.add_child(_deck_poly)

	# Tablones diferenciados con juntas y vetas alternas
	var plank_count: int = maxi(int(floor(_effective_size.x / 48.0)), 3)
	var plank_w: float = _effective_size.x / float(plank_count)
	for p_idx: int in range(plank_count):
		var px: float = -half_w + float(p_idx) * plank_w
		if p_idx % 2 == 1:
			var alt_plank: Polygon2D = Polygon2D.new()
			alt_plank.color = COLOR_TIMBER_ALT
			alt_plank.polygon = PackedVector2Array([
				Vector2(px, 4.0),
				Vector2(px + plank_w, 4.0),
				Vector2(px + plank_w, h - 2.0),
				Vector2(px, h - 2.0),
			])
			_visual_root.add_child(alt_plank)
		if p_idx > 0:
			var seam: Line2D = Line2D.new()
			seam.width = 1.6
			seam.default_color = Color("#2C1A0E", 0.85)
			seam.points = PackedVector2Array([Vector2(px, 2.0), Vector2(px, h)])
			_visual_root.add_child(seam)

	# Cheurones industriales de advertencia en extremos
	for side_dir: float in [-1.0, 1.0]:
		var cx: float = side_dir * (half_w - 14.0)
		var chevron: Line2D = Line2D.new()
		chevron.width = 3.0
		chevron.default_color = Color("#11161F", 0.78)
		chevron.points = PackedVector2Array([
			Vector2(cx - 5.0, h - 3.0),
			Vector2(cx + 3.0, 6.0),
		])
		_visual_root.add_child(chevron)

		var bolt: Polygon2D = Polygon2D.new()
		bolt.color = COLOR_BOLT
		bolt.polygon = PackedVector2Array([
			Vector2(cx - 2.0, h - 7.0),
			Vector2(cx + 2.0, h - 7.0),
			Vector2(cx + 2.0, h - 3.0),
			Vector2(cx - 2.0, h - 3.0),
		])
		_visual_root.add_child(bolt)

	_trim_line = Line2D.new()
	_trim_line.name = "StatusTrim"
	_trim_line.width = 4.0
	_trim_line.default_color = COLOR_TRIM_IDLE
	_trim_line.points = PackedVector2Array([
		Vector2(-half_w, 2.0),
		Vector2(half_w, 2.0),
	])
	_visual_root.add_child(_trim_line)

	# Astillas y polvo al colapsar (CPUParticles2D compatible con gl_compatibility)
	_debris_particles = CPUParticles2D.new()
	_debris_particles.name = "CollapseDebrisParticles"
	_debris_particles.position = Vector2(0.0, h * 0.5)
	_debris_particles.amount = 20
	_debris_particles.lifetime = 0.55
	_debris_particles.one_shot = true
	_debris_particles.explosiveness = 0.88
	_debris_particles.emitting = false
	_debris_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_debris_particles.emission_rect_extents = Vector2(half_w * 0.85, h * 0.35)
	_debris_particles.direction = Vector2(0.0, -0.35)
	_debris_particles.spread = 85.0
	_debris_particles.gravity = Vector2(0.0, 920.0)
	_debris_particles.initial_velocity_min = 60.0
	_debris_particles.initial_velocity_max = 175.0
	_debris_particles.scale_amount_min = 3.0
	_debris_particles.scale_amount_max = 6.5
	_debris_particles.color = Color("#B57C4C", 0.90)
	add_child(_debris_particles)


func _on_step_body_entered(body: Node2D) -> void:
	if body != null and body.is_in_group(SignalBus.GRUPO_PLAYER):
		trigger_step()


func trigger_step() -> void:
	if _phase != ScaffoldPhase.INTACT:
		return
	_phase = ScaffoldPhase.COUNTING
	_phase_timer = 0.0
	_is_warning = false


func _physics_process(delta: float) -> void:
	if _phase == ScaffoldPhase.COUNTING:
		_phase_timer += delta
		var remaining: float = collapse_delay_sec - _phase_timer

		if remaining <= warning_lead_sec + TIME_EPSILON:
			if not _is_warning:
				_is_warning = true
				AudioManager.play_sfx("scaffold_creak", 0.04)
			var pulse: float = 0.5 + 0.5 * sin(_phase_timer * 34.0)
			var warn_color: Color = COLOR_WARN_RED.lerp(COLOR_WARN_ORANGE, pulse)
			if _trim_line != null:
				_trim_line.default_color = warn_color
			if _deck_poly != null:
				_deck_poly.color = COLOR_TIMBER.lerp(warn_color, 0.45)
			if _visual_root != null:
				_visual_root.position = Vector2(
					sin(_phase_timer * 68.0) * 2.5,
					cos(_phase_timer * 54.0) * 1.4
				)

		if _phase_timer + TIME_EPSILON >= collapse_delay_sec:
			_collapse_now()
	elif _phase == ScaffoldPhase.COLLAPSED:
		_phase_timer += delta
		_fall_velocity_y += 1450.0 * delta
		if _visual_root != null:
			_visual_root.position.y += _fall_velocity_y * delta
			_visual_root.rotation += 0.85 * delta
			var fade_ratio: float = clampf(1.0 - (_phase_timer / 0.55), 0.0, 1.0)
			_visual_root.modulate = Color(1.0, 1.0, 1.0, fade_ratio)

		if _phase_timer + TIME_EPSILON >= respawn_delay_sec:
			reset()


func _collapse_now() -> void:
	_phase = ScaffoldPhase.COLLAPSED
	_phase_timer = 0.0
	_is_warning = false
	_fall_velocity_y = 120.0
	if _collider != null:
		_collider.disabled = true
	if _debris_particles != null:
		_debris_particles.restart()
		_debris_particles.emitting = true


func reset() -> void:
	_phase = ScaffoldPhase.INTACT
	_phase_timer = 0.0
	_is_warning = false
	_fall_velocity_y = 0.0
	if _collider != null:
		_collider.disabled = false
	if _visual_root != null:
		_visual_root.position = Vector2.ZERO
		_visual_root.rotation = 0.0
		_visual_root.modulate = Color.WHITE
	if _deck_poly != null:
		_deck_poly.color = COLOR_TIMBER
	if _trim_line != null:
		_trim_line.default_color = COLOR_TRIM_IDLE
	if _debris_particles != null:
		_debris_particles.emitting = false


func is_warning_active() -> bool:
	return _is_warning


func is_collapsed() -> bool:
	return _phase == ScaffoldPhase.COLLAPSED


func is_collider_disabled() -> bool:
	return _collider != null and _collider.disabled


func get_physics_body() -> StaticBody2D:
	return _body
