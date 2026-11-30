class_name RunnerVisual2D
extends Node2D

## Modelo 2D articulado del corredor (silueta de alto contraste #11161F, contorno #E6F7FF, visor #00E5FF)
## con animación procedural para los 11 estados FSM y partículas CPUParticles2D compatibles con gl_compatibility.

const COLOR_SUIT: Color = Color("#11161F")
const COLOR_SUIT_BACK: Color = Color("#0B0F16")
const COLOR_OUTLINE: Color = Color("#E6F7FF")
const COLOR_VISOR: Color = Color("#00E5FF")

var _rig_root: Node2D = null
var _torso: Node2D = null
var _head: Node2D = null
var _arm_front: Node2D = null
var _arm_back: Node2D = null
var _leg_front: Node2D = null
var _leg_back: Node2D = null
var _neck_anchor: Marker2D = null

var _flow_particles: CPUParticles2D = null
var _rush_particles: CPUParticles2D = null
var _flash_particles: CPUParticles2D = null
var _flash_ring: Line2D = null

var _run_cycle: float = 0.0
var _flash_timer: float = 0.0
var _flash_color: Color = COLOR_VISOR
var _is_ghost_mode: bool = false
var _suit_polygons: Array[Polygon2D] = []
var _outline_lines: Array[Line2D] = []


func _ready() -> void:
	_build_rig()
	_build_effects()


func _build_rig() -> void:
	_rig_root = Node2D.new()
	_rig_root.name = "BodyRig"
	_rig_root.position = Vector2(0.0, -28.0)
	add_child(_rig_root)

	# Pierna trasera (detrás del torso)
	_leg_back = _create_limb(
		"LegBack",
		Vector2(-2.0, 2.0),
		PackedVector2Array([
			Vector2(-4.0, 0.0),
			Vector2(4.0, 0.0),
			Vector2(5.0, 14.0),
			Vector2(3.5, 26.0),
			Vector2(-3.5, 26.0),
			Vector2(-4.5, 14.0),
		]),
		COLOR_SUIT_BACK,
		Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.45)
	)
	_rig_root.add_child(_leg_back)

	# Torso articulado
	_torso = Node2D.new()
	_torso.name = "Torso"
	_torso.position = Vector2(0.0, 2.0)
	_rig_root.add_child(_torso)

	# Brazo trasero (hijo de Torso, detrás)
	_arm_back = _create_limb(
		"ArmBack",
		Vector2(-2.0, -21.0),
		PackedVector2Array([
			Vector2(-3.0, 0.0),
			Vector2(3.0, 0.0),
			Vector2(3.5, 11.0),
			Vector2(2.5, 20.0),
			Vector2(-2.5, 20.0),
			Vector2(-3.5, 11.0),
		]),
		COLOR_SUIT_BACK,
		Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.45)
	)
	_torso.add_child(_arm_back)

	var torso_poly: Polygon2D = Polygon2D.new()
	torso_poly.name = "TorsoPoly"
	torso_poly.color = COLOR_SUIT
	torso_poly.polygon = PackedVector2Array([
		Vector2(-7.0, -24.0),
		Vector2(8.0, -23.0),
		Vector2(6.0, 2.0),
		Vector2(-6.0, 2.0),
	])
	_torso.add_child(torso_poly)
	_suit_polygons.append(torso_poly)

	var torso_outline: Line2D = Line2D.new()
	torso_outline.width = 1.6
	torso_outline.default_color = COLOR_OUTLINE
	torso_outline.points = PackedVector2Array([
		Vector2(-7.0, -24.0),
		Vector2(8.0, -23.0),
		Vector2(6.0, 2.0),
	])
	_torso.add_child(torso_outline)
	_outline_lines.append(torso_outline)

	_neck_anchor = Marker2D.new()
	_neck_anchor.name = "NeckAnchor"
	_neck_anchor.position = Vector2(-2.0, -24.0)
	_torso.add_child(_neck_anchor)

	# Cabeza con visor cian
	_head = Node2D.new()
	_head.name = "Head"
	_head.position = Vector2(1.0, -31.0)
	_torso.add_child(_head)

	var head_poly: Polygon2D = _create_circle_polygon(Vector2.ZERO, 7.5, 14, COLOR_SUIT)
	head_poly.name = "HeadPoly"
	_head.add_child(head_poly)
	_suit_polygons.append(head_poly)

	var head_rim: Line2D = Line2D.new()
	head_rim.width = 1.4
	head_rim.default_color = COLOR_OUTLINE
	head_rim.points = PackedVector2Array([
		Vector2(-6.0, -4.5),
		Vector2(-1.5, -7.5),
		Vector2(4.5, -6.0),
	])
	_head.add_child(head_rim)
	_outline_lines.append(head_rim)

	var visor: Polygon2D = Polygon2D.new()
	visor.name = "Visor"
	visor.color = COLOR_VISOR
	visor.polygon = PackedVector2Array([
		Vector2(1.5, -3.0),
		Vector2(7.6, -2.2),
		Vector2(7.0, 1.4),
		Vector2(1.2, 0.8),
	])
	_head.add_child(visor)

	# Pierna delantera
	_leg_front = _create_limb(
		"LegFront",
		Vector2(2.0, 2.0),
		PackedVector2Array([
			Vector2(-4.0, 0.0),
			Vector2(4.0, 0.0),
			Vector2(5.0, 14.0),
			Vector2(4.0, 26.0),
			Vector2(-3.5, 26.0),
			Vector2(-4.5, 14.0),
		]),
		COLOR_SUIT,
		COLOR_OUTLINE
	)
	_rig_root.add_child(_leg_front)

	# Brazo delantero
	_arm_front = _create_limb(
		"ArmFront",
		Vector2(2.0, -21.0),
		PackedVector2Array([
			Vector2(-3.0, 0.0),
			Vector2(3.0, 0.0),
			Vector2(3.5, 11.0),
			Vector2(2.5, 20.0),
			Vector2(-2.5, 20.0),
			Vector2(-3.5, 11.0),
		]),
		COLOR_SUIT,
		COLOR_OUTLINE
	)
	_torso.add_child(_arm_front)


func _create_limb(
	limb_name: String,
	pivot: Vector2,
	verts: PackedVector2Array,
	fill_color: Color,
	rim_color: Color
) -> Node2D:
	var node: Node2D = Node2D.new()
	node.name = limb_name
	node.position = pivot

	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	poly.polygon = verts
	node.add_child(poly)
	_suit_polygons.append(poly)

	var rim: Line2D = Line2D.new()
	rim.width = 1.4
	rim.default_color = rim_color
	if verts.size() >= 4:
		rim.points = PackedVector2Array([verts[1], verts[2], verts[3]])
	node.add_child(rim)
	_outline_lines.append(rim)
	return node


func _create_circle_polygon(center: Vector2, radius: float, segments: int, fill_color: Color) -> Polygon2D:
	var poly: Polygon2D = Polygon2D.new()
	poly.color = fill_color
	var verts: PackedVector2Array = PackedVector2Array()
	verts.resize(segments)
	for i: int in range(segments):
		var angle: float = TAU * float(i) / float(segments)
		verts[i] = center + Vector2(cos(angle), sin(angle)) * radius
	poly.polygon = verts
	return poly


func _build_effects() -> void:
	_flow_particles = CPUParticles2D.new()
	_flow_particles.name = "FlowTrailParticles"
	_flow_particles.position = Vector2(0.0, -26.0)
	_flow_particles.amount = 14
	_flow_particles.lifetime = 0.28
	_flow_particles.emitting = false
	_flow_particles.direction = Vector2(-1.0, 0.0)
	_flow_particles.spread = 22.0
	_flow_particles.gravity = Vector2.ZERO
	_flow_particles.initial_velocity_min = 45.0
	_flow_particles.initial_velocity_max = 110.0
	_flow_particles.scale_amount_min = 2.0
	_flow_particles.scale_amount_max = 4.0
	_flow_particles.color = Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.55)
	add_child(_flow_particles)

	_rush_particles = CPUParticles2D.new()
	_rush_particles.name = "RushTrailParticles"
	_rush_particles.position = Vector2(0.0, -28.0)
	_rush_particles.amount = 24
	_rush_particles.lifetime = 0.24
	_rush_particles.emitting = false
	_rush_particles.direction = Vector2(-1.0, 0.0)
	_rush_particles.spread = 16.0
	_rush_particles.gravity = Vector2.ZERO
	_rush_particles.initial_velocity_min = 90.0
	_rush_particles.initial_velocity_max = 220.0
	_rush_particles.scale_amount_min = 3.0
	_rush_particles.scale_amount_max = 6.0
	_rush_particles.color = COLOR_VISOR
	add_child(_rush_particles)

	_flash_particles = CPUParticles2D.new()
	_flash_particles.name = "FlashBurstParticles"
	_flash_particles.position = Vector2(0.0, -28.0)
	_flash_particles.amount = 18
	_flash_particles.lifetime = 0.25
	_flash_particles.one_shot = true
	_flash_particles.explosiveness = 0.92
	_flash_particles.emitting = false
	_flash_particles.spread = 180.0
	_flash_particles.gravity = Vector2.ZERO
	_flash_particles.initial_velocity_min = 80.0
	_flash_particles.initial_velocity_max = 190.0
	_flash_particles.scale_amount_min = 2.5
	_flash_particles.scale_amount_max = 5.0
	_flash_particles.color = COLOR_VISOR
	add_child(_flash_particles)

	_flash_ring = Line2D.new()
	_flash_ring.name = "FlashRing"
	_flash_ring.position = Vector2(0.0, -28.0)
	_flash_ring.width = 2.8
	_flash_ring.closed = true
	_flash_ring.visible = false
	var ring_pts: PackedVector2Array = PackedVector2Array()
	ring_pts.resize(16)
	for i: int in range(16):
		var a: float = TAU * float(i) / 16.0
		ring_pts[i] = Vector2(cos(a), sin(a)) * 22.0
	_flash_ring.points = ring_pts
	add_child(_flash_ring)


func apply_ghost_style() -> void:
	_is_ghost_mode = true
	var ghost_fill: Color = Color(0.0, 0.88, 1.0, 0.34)
	var ghost_rim: Color = Color(0.75, 0.97, 1.0, 0.72)
	for poly: Polygon2D in _suit_polygons:
		if is_instance_valid(poly):
			poly.color = ghost_fill
	for line: Line2D in _outline_lines:
		if is_instance_valid(line):
			line.default_color = ghost_rim
	if _flow_particles != null:
		_flow_particles.emitting = false
	if _rush_particles != null:
		_rush_particles.emitting = false


func trigger_flash(flash_color: Color = COLOR_VISOR) -> void:
	if _is_ghost_mode:
		return
	_flash_color = flash_color
	_flash_timer = 0.22
	if _flash_particles != null:
		_flash_particles.color = flash_color
		_flash_particles.restart()
		_flash_particles.emitting = true


func get_neck_global_position() -> Vector2:
	if _neck_anchor != null and is_inside_tree():
		return _neck_anchor.global_position
	return global_position + Vector2(0.0, -48.0)


func update_animation(
	state_name: StringName,
	velocity: Vector2,
	momentum_pct: float,
	tier: int,
	facing_dir: int,
	state_elapsed: float,
	is_stumbling: bool,
	delta: float
) -> void:
	if _rig_root == null:
		return

	var safe_facing: int = -1 if facing_dir < 0 else 1
	_rig_root.scale.x = float(safe_facing)
	_rig_root.position = Vector2(0.0, -28.0)
	_rig_root.rotation = 0.0
	_torso.rotation = 0.0
	_head.rotation = 0.0
	_arm_front.rotation = 0.0
	_arm_back.rotation = 0.0
	_leg_front.rotation = 0.0
	_leg_back.rotation = 0.0

	var speed_ratio: float = clampf(absf(velocity.x) / 864.0, 0.0, 1.0)
	var mom_ratio: float = clampf(momentum_pct / 100.0, 0.0, 1.0)

	match state_name:
		StateMachine.STATE_RUN:
			if is_stumbling:
				var wobble: float = sin(state_elapsed * 28.0) * 0.22
				_rig_root.position.y = -24.0
				_torso.rotation = 0.42 + wobble
				_arm_front.rotation = -0.7 + wobble
				_arm_back.rotation = 0.6 - wobble
				_leg_front.rotation = -0.35
				_leg_back.rotation = 0.35
			elif absf(velocity.x) < 25.0:
				_run_cycle += delta * 2.5
				_rig_root.position.y = -28.0 + sin(_run_cycle) * 1.2
				_torso.rotation = 0.06
				_arm_front.rotation = 0.12
				_arm_back.rotation = -0.10
			else:
				_run_cycle += delta * (9.5 + speed_ratio * 11.5)
				var stride: float = sin(_run_cycle)
				var bob: float = absf(cos(_run_cycle)) * 3.8
				_rig_root.position.y = -28.0 - bob
				_torso.rotation = lerpf(0.10, 0.38, mom_ratio)
				_head.rotation = -_torso.rotation * 0.55
				_leg_front.rotation = stride * (0.65 + speed_ratio * 0.35)
				_leg_back.rotation = -stride * (0.65 + speed_ratio * 0.35)
				_arm_front.rotation = -stride * (0.75 + speed_ratio * 0.30)
				_arm_back.rotation = stride * (0.75 + speed_ratio * 0.30)

		StateMachine.STATE_JUMP:
			_rig_root.position.y = -30.0
			_torso.rotation = 0.18
			_leg_front.rotation = -0.68
			_leg_back.rotation = 0.45
			_arm_front.rotation = -1.15
			_arm_back.rotation = 0.65

		StateMachine.STATE_FALL:
			_rig_root.position.y = -29.0
			_torso.rotation = 0.08
			_leg_front.rotation = -0.22
			_leg_back.rotation = 0.32
			_arm_front.rotation = -2.15
			_arm_back.rotation = -1.75

		StateMachine.STATE_VAULT:
			_rig_root.position.y = -24.0
			_torso.rotation = 0.85
			_arm_front.rotation = 0.65
			_arm_back.rotation = -1.15
			_leg_front.rotation = -0.95
			_leg_back.rotation = -0.55

		StateMachine.STATE_SLIDE:
			_rig_root.position = Vector2(0.0, -13.0)
			_torso.rotation = -0.74
			_head.rotation = 0.45
			_leg_front.rotation = -1.25
			_leg_back.rotation = -0.45
			_arm_front.rotation = 0.55
			_arm_back.rotation = 1.10

		StateMachine.STATE_ROLL:
			var roll_progress: float = clampf(state_elapsed / RollState.ROLL_DURATION_SEC, 0.0, 1.0)
			_rig_root.position = Vector2(0.0, -16.0)
			_rig_root.rotation = TAU * roll_progress * float(safe_facing)
			_torso.rotation = 0.45
			_leg_front.rotation = -1.05
			_leg_back.rotation = -0.90
			_arm_front.rotation = -0.85
			_arm_back.rotation = -0.70

		StateMachine.STATE_WALL_RUN:
			_run_cycle += delta * 18.0
			var wall_stride: float = sin(_run_cycle)
			_rig_root.position.y = -29.0
			_torso.rotation = 0.28
			_leg_front.rotation = wall_stride * 0.72
			_leg_back.rotation = -wall_stride * 0.72
			_arm_front.rotation = -1.25
			_arm_back.rotation = wall_stride * 0.60

		StateMachine.STATE_BAR_SWING:
			var swing_tilt: float = clampf(velocity.x / 650.0, -0.65, 0.65)
			_rig_root.position.y = -26.0
			_rig_root.rotation = -swing_tilt * float(safe_facing)
			_arm_front.rotation = -2.85
			_arm_back.rotation = -2.70
			_leg_front.rotation = 0.35
			_leg_back.rotation = 0.55

		StateMachine.STATE_ZIPLINE:
			_rig_root.position.y = -25.0
			_torso.rotation = -0.35
			_arm_front.rotation = -2.80
			_arm_back.rotation = -2.45
			_leg_front.rotation = 0.55
			_leg_back.rotation = 0.78

		StateMachine.STATE_AIR_DASH:
			_rig_root.position.y = -27.0
			_torso.rotation = 0.78
			_head.rotation = -0.45
			_arm_front.rotation = 0.85
			_arm_back.rotation = 1.05
			_leg_front.rotation = 0.55
			_leg_back.rotation = 0.85

		StateMachine.STATE_TRICK:
			var trick_progress: float = clampf(state_elapsed / 0.35, 0.0, 1.0)
			_rig_root.position.y = -28.0
			_rig_root.rotation = -TAU * trick_progress * float(safe_facing)
			_torso.rotation = 0.35
			_leg_front.rotation = -1.10
			_leg_back.rotation = -0.95
			_arm_front.rotation = -0.95
			_arm_back.rotation = -0.80

	_update_particles_and_flash(tier, safe_facing, delta)


func _update_particles_and_flash(tier: int, safe_facing: int, delta: float) -> void:
	if _is_ghost_mode:
		return

	var trail_dir: Vector2 = Vector2(-float(safe_facing), 0.0)
	if _flow_particles != null:
		_flow_particles.direction = trail_dir
		_flow_particles.emitting = tier >= 1

	if _rush_particles != null:
		_rush_particles.direction = trail_dir
		_rush_particles.emitting = tier >= 2

	if _flash_ring != null:
		if _flash_timer > 0.0:
			_flash_timer = maxf(_flash_timer - delta, 0.0)
			var t: float = 1.0 - (_flash_timer / 0.22)
			_flash_ring.visible = true
			_flash_ring.scale = Vector2.ONE * lerpf(0.65, 2.0, t)
			_flash_ring.default_color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 1.0 - t)
		else:
			_flash_ring.visible = false
