class_name RunnerVisual2D
extends Node2D

## Modelo 2D bi-articulado de alto detalle del corredor de Rush (#11161F, grafito #1F2A38,
## contorno #E6F7FF, costuras/visor #00E5FF) con interpolación fluida lerp_angle,
## squash-and-stretch elástico, partículas de polvo/chispas y pool ligero de afterimages (máx. 6).

const COLOR_SUIT: Color = Color("#11161F")
const COLOR_SUIT_BACK: Color = Color("#0B0F16")
const COLOR_GRAPHITE: Color = Color("#1F2A38")
const COLOR_GRAPHITE_BACK: Color = Color("#161F2A")
const COLOR_OUTLINE: Color = Color("#E6F7FF")
const COLOR_VISOR: Color = Color("#00E5FF")
const COLOR_SOLE_CYAN: Color = Color("#00E5FF")
const STATE_IDLE_MENU: StringName = &"IdleMenu"

const MAX_AFTERIMAGES: int = 6
const AFTERIMAGE_LIFETIME_SEC: float = 0.18
const AFTERIMAGE_SPAWN_INTERVAL_SEC: float = 0.032

const BASE_BLEND_SPEED: float = 18.0
const FAST_BLEND_SPEED: float = 22.0
const TRICK_BLEND_SPEED: float = 24.0
const SQUASH_RECOVERY_SPEED: float = 14.0

var _rig_root: Node2D = null
var _torso: Node2D = null
var _head: Node2D = null
var _arm_front: Node2D = null
var _forearm_front: Node2D = null
var _arm_back: Node2D = null
var _forearm_back: Node2D = null
var _leg_front: Node2D = null
var _shin_front: Node2D = null
var _shoe_front: Node2D = null
var _leg_back: Node2D = null
var _shin_back: Node2D = null
var _shoe_back: Node2D = null
var _neck_anchor: Marker2D = null

var _flow_particles: CPUParticles2D = null
var _rush_particles: CPUParticles2D = null
var _flash_particles: CPUParticles2D = null
var _dust_particles: CPUParticles2D = null
var _flash_ring: Line2D = null

var _afterimage_pool_root: Node2D = null
var _afterimage_nodes: Array[Node2D] = []
var _afterimage_timers: Array[float] = []
var _afterimage_cursor: int = 0
var _afterimage_spawn_accum: float = 0.0

var _run_cycle: float = 0.0
var _menu_idle_enabled: bool = false
var _menu_idle_clock: float = 0.0
var _flash_timer: float = 0.0
var _flash_color: Color = COLOR_VISOR
var _is_ghost_mode: bool = false
var _squash_scale: Vector2 = Vector2.ONE
var _last_facing: int = 1
var _spin_active: bool = false

var _suit_polygons: Array[Polygon2D] = []
var _detail_polygons: Array[Polygon2D] = []
var _outline_lines: Array[Line2D] = []


func _ready() -> void:
	_build_afterimage_pool()
	_build_rig()
	_build_effects()


func _build_afterimage_pool() -> void:
	_afterimage_pool_root = Node2D.new()
	_afterimage_pool_root.name = "AfterimagePool"
	_afterimage_pool_root.top_level = true
	_afterimage_pool_root.z_index = -1
	add_child(_afterimage_pool_root)

	_afterimage_nodes.clear()
	_afterimage_timers.clear()
	for idx: int in range(MAX_AFTERIMAGES):
		var snap: Node2D = _create_afterimage_snapshot("Afterimage_%d" % idx)
		snap.visible = false
		_afterimage_pool_root.add_child(snap)
		_afterimage_nodes.append(snap)
		_afterimage_timers.append(0.0)


func _create_afterimage_snapshot(snap_name: String) -> Node2D:
	var root: Node2D = Node2D.new()
	root.name = snap_name
	var tint: Color = Color(COLOR_VISOR.r, COLOR_VISOR.g, COLOR_VISOR.b, 0.45)

	var body_poly: Polygon2D = Polygon2D.new()
	body_poly.color = tint
	body_poly.polygon = PackedVector2Array([
		Vector2(-8.0, -24.0),
		Vector2(9.0, -23.0),
		Vector2(7.0, 2.0),
		Vector2(-6.0, 2.0),
	])
	root.add_child(body_poly)

	var head_poly: Polygon2D = _create_circle_polygon(Vector2(1.0, -31.0), 7.2, 10, tint)
	root.add_child(head_poly)

	var leg_f: Polygon2D = Polygon2D.new()
	leg_f.color = tint
	leg_f.polygon = PackedVector2Array([
		Vector2(-2.0, 2.0),
		Vector2(6.0, 2.0),
		Vector2(9.0, 24.0),
		Vector2(1.0, 24.0),
	])
	root.add_child(leg_f)

	var leg_b: Polygon2D = Polygon2D.new()
	leg_b.color = Color(tint.r, tint.g, tint.b, 0.30)
	leg_b.polygon = PackedVector2Array([
		Vector2(-6.0, 2.0),
		Vector2(1.0, 2.0),
		Vector2(-5.0, 23.0),
		Vector2(-11.0, 22.0),
	])
	root.add_child(leg_b)

	var arm_streak: Line2D = Line2D.new()
	arm_streak.width = 4.0
	arm_streak.default_color = Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.40)
	arm_streak.points = PackedVector2Array([
		Vector2(-16.0, -14.0),
		Vector2(8.0, -18.0),
	])
	root.add_child(arm_streak)

	return root


func _build_rig() -> void:
	_rig_root = Node2D.new()
	_rig_root.name = "BodyRig"
	_rig_root.position = Vector2(0.0, -28.0)
	add_child(_rig_root)

	# Pierna trasera bi-articulada (muslo -> espinilla + rodillera -> zapatilla)
	var back_leg_parts: Dictionary = _create_articulated_leg(
		"LegBack",
		"ShinBack",
		"ShoeBack",
		Vector2(-2.0, 2.0),
		COLOR_SUIT_BACK,
		COLOR_GRAPHITE_BACK,
		Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.45),
		false
	)
	_leg_back = back_leg_parts["thigh"] as Node2D
	_shin_back = back_leg_parts["shin"] as Node2D
	_shoe_back = back_leg_parts["shoe"] as Node2D
	_rig_root.add_child(_leg_back)

	# Torso articulado con chaqueta, arnés grafito y costuras cian
	_torso = Node2D.new()
	_torso.name = "Torso"
	_torso.position = Vector2(0.0, 2.0)
	_rig_root.add_child(_torso)

	# Brazo trasero bi-articulado (hombro -> antebrazo + guante)
	var back_arm_parts: Dictionary = _create_articulated_arm(
		"ArmBack",
		"ForearmBack",
		Vector2(-2.0, -21.0),
		COLOR_SUIT_BACK,
		COLOR_GRAPHITE_BACK,
		Color(COLOR_OUTLINE.r, COLOR_OUTLINE.g, COLOR_OUTLINE.b, 0.45)
	)
	_arm_back = back_arm_parts["upper"] as Node2D
	_forearm_back = back_arm_parts["forearm"] as Node2D
	_torso.add_child(_arm_back)

	var torso_poly: Polygon2D = Polygon2D.new()
	torso_poly.name = "TorsoPoly"
	torso_poly.color = COLOR_SUIT
	torso_poly.polygon = PackedVector2Array([
		Vector2(-7.5, -24.5),
		Vector2(8.5, -23.5),
		Vector2(6.5, 2.0),
		Vector2(-6.5, 2.0),
	])
	_torso.add_child(torso_poly)
	_suit_polygons.append(torso_poly)

	# Chaqueta táctica y arnés en gris grafito (#1F2A38)
	var jacket_panel: Polygon2D = Polygon2D.new()
	jacket_panel.name = "JacketPanel"
	jacket_panel.color = COLOR_GRAPHITE
	jacket_panel.polygon = PackedVector2Array([
		Vector2(-7.5, -24.0),
		Vector2(3.0, -23.5),
		Vector2(5.5, -7.0),
		Vector2(-6.8, -6.0),
	])
	_torso.add_child(jacket_panel)
	_detail_polygons.append(jacket_panel)

	var harness_strap: Line2D = Line2D.new()
	harness_strap.name = "HarnessStrap"
	harness_strap.width = 2.4
	harness_strap.default_color = COLOR_GRAPHITE.lightened(0.14)
	harness_strap.points = PackedVector2Array([
		Vector2(-5.5, -22.5),
		Vector2(5.5, -4.0),
	])
	_torso.add_child(harness_strap)
	_outline_lines.append(harness_strap)

	# Costuras cian (#00E5FF) en la chaqueta y arnés
	var cyan_seam: Line2D = Line2D.new()
	cyan_seam.name = "JacketCyanSeam"
	cyan_seam.width = 1.6
	cyan_seam.default_color = COLOR_VISOR
	cyan_seam.points = PackedVector2Array([
		Vector2(-5.5, -22.0),
		Vector2(2.0, -14.0),
		Vector2(5.5, -5.0),
	])
	_torso.add_child(cyan_seam)

	var belt_accent: Line2D = Line2D.new()
	belt_accent.name = "BeltCyanAccent"
	belt_accent.width = 1.8
	belt_accent.default_color = Color(COLOR_VISOR.r, COLOR_VISOR.g, COLOR_VISOR.b, 0.85)
	belt_accent.points = PackedVector2Array([
		Vector2(-6.0, -1.0),
		Vector2(6.0, -1.0),
	])
	_torso.add_child(belt_accent)

	var torso_outline: Line2D = Line2D.new()
	torso_outline.name = "TorsoOutline"
	torso_outline.width = 1.7
	torso_outline.default_color = COLOR_OUTLINE
	torso_outline.points = PackedVector2Array([
		Vector2(-7.5, -24.5),
		Vector2(8.5, -23.5),
		Vector2(6.5, 2.0),
	])
	_torso.add_child(torso_outline)
	_outline_lines.append(torso_outline)

	_neck_anchor = Marker2D.new()
	_neck_anchor.name = "NeckAnchor"
	_neck_anchor.position = Vector2(-2.0, -24.5)
	_torso.add_child(_neck_anchor)

	# Cabeza con capucha/perfil aerodinámico y visor cian
	_head = Node2D.new()
	_head.name = "Head"
	_head.position = Vector2(1.0, -31.5)
	_torso.add_child(_head)

	var hood_poly: Polygon2D = Polygon2D.new()
	hood_poly.name = "AerodynamicHood"
	hood_poly.color = COLOR_GRAPHITE
	hood_poly.polygon = PackedVector2Array([
		Vector2(-10.5, -2.0),
		Vector2(-6.0, -8.2),
		Vector2(4.0, -7.8),
		Vector2(7.0, -4.5),
		Vector2(-1.0, 5.5),
		Vector2(-9.5, 4.5),
	])
	_head.add_child(hood_poly)
	_detail_polygons.append(hood_poly)

	var head_poly: Polygon2D = _create_circle_polygon(Vector2.ZERO, 7.4, 14, COLOR_SUIT)
	head_poly.name = "HeadPoly"
	_head.add_child(head_poly)
	_suit_polygons.append(head_poly)

	var head_rim: Line2D = Line2D.new()
	head_rim.name = "HeadRim"
	head_rim.width = 1.5
	head_rim.default_color = COLOR_OUTLINE
	head_rim.points = PackedVector2Array([
		Vector2(-10.0, -2.0),
		Vector2(-5.5, -8.0),
		Vector2(3.8, -7.5),
		Vector2(7.2, -3.5),
	])
	_head.add_child(head_rim)
	_outline_lines.append(head_rim)

	var visor: Polygon2D = Polygon2D.new()
	visor.name = "Visor"
	visor.color = COLOR_VISOR
	visor.polygon = PackedVector2Array([
		Vector2(1.2, -3.2),
		Vector2(8.0, -2.2),
		Vector2(7.3, 1.6),
		Vector2(1.0, 0.9),
	])
	_head.add_child(visor)

	var visor_glint: Line2D = Line2D.new()
	visor_glint.name = "VisorGlint"
	visor_glint.width = 1.2
	visor_glint.default_color = COLOR_OUTLINE
	visor_glint.points = PackedVector2Array([
		Vector2(2.2, -2.1),
		Vector2(7.0, -1.5),
	])
	_head.add_child(visor_glint)

	# Pierna delantera bi-articulada (muslo -> espinilla + rodillera -> zapatilla)
	var front_leg_parts: Dictionary = _create_articulated_leg(
		"LegFront",
		"ShinFront",
		"ShoeFront",
		Vector2(2.0, 2.0),
		COLOR_SUIT,
		COLOR_GRAPHITE,
		COLOR_OUTLINE,
		true
	)
	_leg_front = front_leg_parts["thigh"] as Node2D
	_shin_front = front_leg_parts["shin"] as Node2D
	_shoe_front = front_leg_parts["shoe"] as Node2D
	_rig_root.add_child(_leg_front)

	# Brazo delantero bi-articulado (hombro -> antebrazo + guante)
	var front_arm_parts: Dictionary = _create_articulated_arm(
		"ArmFront",
		"ForearmFront",
		Vector2(2.0, -21.0),
		COLOR_SUIT,
		COLOR_GRAPHITE,
		COLOR_OUTLINE
	)
	_arm_front = front_arm_parts["upper"] as Node2D
	_forearm_front = front_arm_parts["forearm"] as Node2D
	_torso.add_child(_arm_front)


func _create_articulated_arm(
	upper_name: String,
	forearm_name: String,
	shoulder_pivot: Vector2,
	fill_color: Color,
	glove_color: Color,
	rim_color: Color
) -> Dictionary:
	var upper: Node2D = Node2D.new()
	upper.name = upper_name
	upper.position = shoulder_pivot

	var upper_poly: Polygon2D = Polygon2D.new()
	upper_poly.color = fill_color
	upper_poly.polygon = PackedVector2Array([
		Vector2(-3.2, -1.0),
		Vector2(3.2, -1.0),
		Vector2(3.0, 11.5),
		Vector2(-2.8, 11.5),
	])
	upper.add_child(upper_poly)
	_suit_polygons.append(upper_poly)

	var upper_rim: Line2D = Line2D.new()
	upper_rim.width = 1.4
	upper_rim.default_color = rim_color
	upper_rim.points = PackedVector2Array([Vector2(3.2, -1.0), Vector2(3.0, 11.5)])
	upper.add_child(upper_rim)
	_outline_lines.append(upper_rim)

	var forearm: Node2D = Node2D.new()
	forearm.name = forearm_name
	forearm.position = Vector2(0.0, 11.0)
	upper.add_child(forearm)

	var fore_poly: Polygon2D = Polygon2D.new()
	fore_poly.color = fill_color
	fore_poly.polygon = PackedVector2Array([
		Vector2(-2.6, 0.0),
		Vector2(2.8, 0.0),
		Vector2(2.3, 6.0),
		Vector2(-2.2, 6.0),
	])
	forearm.add_child(fore_poly)
	_suit_polygons.append(fore_poly)

	# Guante en gris grafito (#1F2A38) con ribete cian en muñeca
	var glove_poly: Polygon2D = Polygon2D.new()
	glove_poly.name = "Glove"
	glove_poly.color = glove_color
	glove_poly.polygon = PackedVector2Array([
		Vector2(-2.6, 5.5),
		Vector2(2.8, 5.5),
		Vector2(2.5, 10.5),
		Vector2(-2.2, 10.5),
	])
	forearm.add_child(glove_poly)
	_detail_polygons.append(glove_poly)

	var fore_rim: Line2D = Line2D.new()
	fore_rim.width = 1.3
	fore_rim.default_color = rim_color
	fore_rim.points = PackedVector2Array([Vector2(2.8, 0.0), Vector2(2.5, 10.5)])
	forearm.add_child(fore_rim)
	_outline_lines.append(fore_rim)

	return {"upper": upper, "forearm": forearm}


func _create_articulated_leg(
	thigh_name: String,
	shin_name: String,
	shoe_name: String,
	hip_pivot: Vector2,
	fill_color: Color,
	pad_color: Color,
	rim_color: Color,
	show_sole_accent: bool
) -> Dictionary:
	var thigh: Node2D = Node2D.new()
	thigh.name = thigh_name
	thigh.position = hip_pivot

	var thigh_poly: Polygon2D = Polygon2D.new()
	thigh_poly.color = fill_color
	thigh_poly.polygon = PackedVector2Array([
		Vector2(-4.2, 0.0),
		Vector2(4.2, 0.0),
		Vector2(3.8, 13.5),
		Vector2(-3.8, 13.5),
	])
	thigh.add_child(thigh_poly)
	_suit_polygons.append(thigh_poly)

	var thigh_rim: Line2D = Line2D.new()
	thigh_rim.width = 1.4
	thigh_rim.default_color = rim_color
	thigh_rim.points = PackedVector2Array([Vector2(4.2, 0.0), Vector2(3.8, 13.5)])
	thigh.add_child(thigh_rim)
	_outline_lines.append(thigh_rim)

	var shin: Node2D = Node2D.new()
	shin.name = shin_name
	shin.position = Vector2(0.0, 13.0)
	thigh.add_child(shin)

	var shin_poly: Polygon2D = Polygon2D.new()
	shin_poly.color = fill_color
	shin_poly.polygon = PackedVector2Array([
		Vector2(-3.5, 0.0),
		Vector2(3.5, 0.0),
		Vector2(2.8, 12.5),
		Vector2(-2.8, 12.5),
	])
	shin.add_child(shin_poly)
	_suit_polygons.append(shin_poly)

	# Rodillera en gris grafito (#1F2A38)
	var kneepad: Polygon2D = Polygon2D.new()
	kneepad.name = "Kneepad"
	kneepad.color = pad_color
	kneepad.polygon = PackedVector2Array([
		Vector2(-3.2, -1.8),
		Vector2(4.3, -1.4),
		Vector2(4.0, 3.6),
		Vector2(-2.8, 3.2),
	])
	shin.add_child(kneepad)
	_detail_polygons.append(kneepad)

	var shin_rim: Line2D = Line2D.new()
	shin_rim.width = 1.4
	shin_rim.default_color = rim_color
	shin_rim.points = PackedVector2Array([Vector2(3.8, -1.0), Vector2(2.8, 12.5)])
	shin.add_child(shin_rim)
	_outline_lines.append(shin_rim)

	# Zapatilla aerodinámica articulada
	var shoe: Node2D = Node2D.new()
	shoe.name = shoe_name
	shoe.position = Vector2(0.0, 12.2)
	shin.add_child(shoe)

	var shoe_poly: Polygon2D = Polygon2D.new()
	shoe_poly.color = pad_color
	shoe_poly.polygon = PackedVector2Array([
		Vector2(-3.5, -0.5),
		Vector2(3.2, -0.5),
		Vector2(7.6, 2.0),
		Vector2(7.2, 4.2),
		Vector2(-3.8, 4.2),
	])
	shoe.add_child(shoe_poly)
	_detail_polygons.append(shoe_poly)

	if show_sole_accent:
		var sole: Line2D = Line2D.new()
		sole.name = "SoleAccent"
		sole.width = 1.6
		sole.default_color = COLOR_SOLE_CYAN
		sole.points = PackedVector2Array([Vector2(-3.4, 3.8), Vector2(7.0, 3.8)])
		shoe.add_child(sole)

	return {"thigh": thigh, "shin": shin, "shoe": shoe}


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

	_dust_particles = CPUParticles2D.new()
	_dust_particles.name = "GroundDustParticles"
	_dust_particles.position = Vector2(0.0, -2.0)
	_dust_particles.amount = 16
	_dust_particles.lifetime = 0.30
	_dust_particles.emitting = false
	_dust_particles.direction = Vector2(-1.0, -0.45)
	_dust_particles.spread = 34.0
	_dust_particles.gravity = Vector2(0.0, 320.0)
	_dust_particles.initial_velocity_min = 55.0
	_dust_particles.initial_velocity_max = 155.0
	_dust_particles.scale_amount_min = 2.5
	_dust_particles.scale_amount_max = 5.5
	_dust_particles.color = Color("#CBD5E1", 0.72)
	add_child(_dust_particles)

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
	var ghost_detail: Color = Color(0.15, 0.92, 1.0, 0.28)
	var ghost_rim: Color = Color(0.75, 0.97, 1.0, 0.72)
	for poly: Polygon2D in _suit_polygons:
		if is_instance_valid(poly):
			poly.color = ghost_fill
	for detail: Polygon2D in _detail_polygons:
		if is_instance_valid(detail):
			detail.color = ghost_detail
	for line: Line2D in _outline_lines:
		if is_instance_valid(line):
			line.default_color = ghost_rim
	if _flow_particles != null:
		_flow_particles.emitting = false
	if _rush_particles != null:
		_rush_particles.emitting = false
	if _dust_particles != null:
		_dust_particles.emitting = false
	clear_afterimages()


func trigger_flash(flash_color: Color = COLOR_VISOR) -> void:
	if _is_ghost_mode:
		return
	_flash_color = flash_color
	_flash_timer = 0.22
	if _flash_particles != null:
		_flash_particles.color = flash_color
		_flash_particles.restart()
		_flash_particles.emitting = true


func trigger_squash_stretch(impulse_scale: Vector2) -> void:
	var sx: float = clampf(impulse_scale.x, 0.65, 1.45)
	var sy: float = clampf(impulse_scale.y, 0.65, 1.45)
	if is_finite(sx) and is_finite(sy):
		_squash_scale = Vector2(sx, sy)


func on_state_transition(prev_state: StringName, new_state: StringName) -> void:
	if _is_ghost_mode:
		return
	if new_state == StateMachine.STATE_JUMP:
		trigger_squash_stretch(Vector2(0.84, 1.18))
		_emit_dust_burst(_last_facing, Color("#CBD5E1", 0.70))
	elif new_state == StateMachine.STATE_AIR_DASH:
		trigger_squash_stretch(Vector2(1.25, 0.80))
		trigger_flash(COLOR_VISOR)
	elif new_state == StateMachine.STATE_ROLL:
		trigger_squash_stretch(Vector2(1.22, 0.78))
		_emit_dust_burst(_last_facing, Color("#FFE600", 0.78))
	elif new_state == StateMachine.STATE_SLIDE:
		trigger_squash_stretch(Vector2(1.18, 0.82))
		_emit_dust_burst(_last_facing, Color("#FFB300", 0.76))
	elif new_state == StateMachine.STATE_RUN and (prev_state == StateMachine.STATE_FALL or prev_state == StateMachine.STATE_JUMP or prev_state == StateMachine.STATE_TRICK):
		trigger_squash_stretch(Vector2(1.22, 0.78))
		_emit_dust_burst(_last_facing, Color("#CBD5E1", 0.75))


func _emit_dust_burst(facing_dir: int, dust_color: Color) -> void:
	if _dust_particles == null or _is_ghost_mode:
		return
	_dust_particles.direction = Vector2(-float(facing_dir), -0.45)
	_dust_particles.color = dust_color
	_dust_particles.emitting = true


func clear_afterimages() -> void:
	_afterimage_spawn_accum = 0.0
	for i: int in range(_afterimage_nodes.size()):
		_afterimage_timers[i] = 0.0
		if is_instance_valid(_afterimage_nodes[i]):
			_afterimage_nodes[i].visible = false


func get_afterimage_pool_size() -> int:
	return _afterimage_nodes.size()


func get_active_afterimage_count() -> int:
	var active: int = 0
	for t: float in _afterimage_timers:
		if t > 0.0:
			active += 1
	return active


func get_neck_global_position() -> Vector2:
	if _neck_anchor != null and is_inside_tree():
		return _neck_anchor.global_position
	return global_position + Vector2(0.0, -48.0)


func get_front_foot_local_position() -> Vector2:
	if _rig_root == null or _leg_front == null or _shin_front == null or _shoe_front == null:
		return Vector2.ZERO
	var tf: Transform2D = (
		_rig_root.transform
		* _leg_front.transform
		* _shin_front.transform
		* _shoe_front.transform
	)
	return tf.origin


func get_run_cycle_phase() -> float:
	return _run_cycle


func set_menu_idle_pose(enabled: bool) -> void:
	_menu_idle_enabled = enabled
	if enabled:
		_run_cycle = 0.0
		clear_afterimages()


func is_menu_idle_pose() -> bool:
	return _menu_idle_enabled


func get_pose_signature() -> Dictionary:
	return {
		"rig_rot": _rig_root.rotation if _rig_root != null else 0.0,
		"torso_rot": _torso.rotation if _torso != null else 0.0,
		"torso_scale_x": _torso.scale.x if _torso != null else 1.0,
		"arm_f": _arm_front.rotation if _arm_front != null else 0.0,
		"arm_b": _arm_back.rotation if _arm_back != null else 0.0,
		"leg_f": _leg_front.rotation if _leg_front != null else 0.0,
		"leg_b": _leg_back.rotation if _leg_back != null else 0.0,
	}


func has_valid_finite_transforms() -> bool:
	var nodes: Array[Node2D] = [
		_rig_root,
		_torso,
		_head,
		_arm_front,
		_forearm_front,
		_arm_back,
		_forearm_back,
		_leg_front,
		_shin_front,
		_shoe_front,
		_leg_back,
		_shin_back,
		_shoe_back,
	]
	for n: Node2D in nodes:
		if n == null:
			return false
		if not is_finite(n.rotation) or not n.position.is_finite() or not n.scale.is_finite():
			return false
	return true


func update_animation(
	state_name: StringName,
	velocity: Vector2,
	momentum_pct: float,
	tier: int,
	facing_dir: int,
	state_elapsed: float,
	is_stumbling: bool,
	delta: float,
	active_trick_name: String = "",
	active_vault_style: String = "",
	is_mantling_ledge: bool = false,
	ledge_mantle_progress: float = 0.0,
	is_hard_landing: bool = false
) -> void:
	if _rig_root == null:
		return

	var safe_dt: float = clampf(delta, 0.0, 0.05)
	var safe_facing: int = -1 if facing_dir < 0 else 1
	_last_facing = safe_facing

	var effective_state: StringName = STATE_IDLE_MENU if (_menu_idle_enabled or state_name == STATE_IDLE_MENU) else state_name
	var speed_ratio: float = clampf(absf(velocity.x) / 864.0, 0.0, 1.0)
	var mom_ratio: float = clampf(momentum_pct / 100.0, 0.0, 1.0)

	var target_rig_pos: Vector2 = Vector2(0.0, -28.0)
	var target_rig_rot: float = 0.0
	var direct_rig_spin: bool = false
	var target_torso_scale_x: float = 1.0
	var target_torso_rot: float = 0.0
	var target_head_rot: float = 0.0
	var target_arm_f: float = 0.0
	var target_forearm_f: float = -0.35
	var target_arm_b: float = 0.0
	var target_forearm_b: float = -0.35
	var target_leg_f: float = 0.0
	var target_shin_f: float = 0.15
	var target_shoe_f: float = 0.0
	var target_leg_b: float = 0.0
	var target_shin_b: float = 0.15
	var target_shoe_b: float = 0.0
	var blend_speed: float = BASE_BLEND_SPEED
	var continuous_dust: bool = false

	match effective_state:
		STATE_IDLE_MENU:
			# Postura quieta atlética sobre la azotea: pies plantados sin ciclo de carrera y respiración sutil 0.45 Hz
			_menu_idle_clock += safe_dt
			var breath: float = sin(_menu_idle_clock * TAU * 0.45) * 1.2
			target_rig_pos = Vector2(0.0, -28.0 + breath * 0.45)
			target_torso_rot = 0.05 + breath * 0.012
			target_head_rot = -0.04
			target_arm_f = 0.18 + breath * 0.02
			target_forearm_f = -0.32
			target_arm_b = -0.14 - breath * 0.02
			target_forearm_b = -0.28
			target_leg_f = -0.10
			target_shin_f = 0.12
			target_shoe_f = -0.02
			target_leg_b = 0.12
			target_shin_b = 0.10
			target_shoe_b = -0.22
			blend_speed = 14.0

		StateMachine.STATE_RUN:
			if is_hard_landing:
				# Pose clara de aterrizaje pesado absorbiendo impacto (rodillas flexionadas y manos hacia el suelo)
				target_rig_pos = Vector2(0.0, -18.5)
				target_torso_rot = 0.78
				target_head_rot = -0.38
				target_arm_f = -0.18
				target_forearm_f = -0.45
				target_arm_b = 0.42
				target_forearm_b = -0.52
				target_leg_f = -1.02
				target_shin_f = 1.48
				target_shoe_f = -0.44
				target_leg_b = 0.24
				target_shin_b = 1.22
				target_shoe_b = -0.36
				blend_speed = FAST_BLEND_SPEED
				continuous_dust = true
			elif is_stumbling:
				var wobble: float = sin(state_elapsed * 28.0) * 0.22
				target_rig_pos = Vector2(0.0, -24.0)
				target_torso_rot = 0.44 + wobble
				target_head_rot = -0.20
				target_arm_f = -0.70 + wobble
				target_forearm_f = -0.85
				target_arm_b = 0.62 - wobble
				target_forearm_b = -0.60
				target_leg_f = -0.36
				target_shin_f = 0.55
				target_leg_b = 0.36
				target_shin_b = 0.42
				blend_speed = FAST_BLEND_SPEED
			elif absf(velocity.x) < 25.0:
				_run_cycle += safe_dt * 2.6
				target_rig_pos = Vector2(0.0, -28.0 + sin(_run_cycle) * 1.3)
				target_torso_rot = 0.06
				target_head_rot = -0.04
				target_arm_f = 0.14 + sin(_run_cycle) * 0.05
				target_forearm_f = -0.45
				target_arm_b = -0.10 - sin(_run_cycle) * 0.05
				target_forearm_b = -0.38
				target_leg_f = 0.06
				target_shin_f = 0.08
				target_leg_b = -0.06
				target_shin_b = 0.10
				blend_speed = 16.0
			else:
				_run_cycle += safe_dt * (9.8 + speed_ratio * 12.2)
				var stride: float = sin(_run_cycle)
				var lift_f: float = maxf(cos(_run_cycle), 0.0)
				var lift_b: float = maxf(-cos(_run_cycle), 0.0)
				# Elevación vertical biomecánica: cadera más alta en fase aérea (|sin|) y más baja en apoyo (cos)
				var bob: float = absf(stride) * (3.0 + speed_ratio * 1.4)
				target_rig_pos = Vector2(0.0, -28.0 - bob)
				target_torso_rot = lerpf(0.12, 0.42, mom_ratio)
				target_head_rot = -target_torso_rot * 0.55

				# Cinemática de zancada hacia adelante (pie en apoyo retrocede dx < 0 con rodilla extendida,
				# y en fase aérea recoge la rodilla para avanzar dx > 0 sin efecto moonwalk)
				var leg_amp: float = 0.68 + speed_ratio * 0.36
				target_leg_f = -stride * leg_amp
				target_shin_f = 0.16 + lift_f * (1.02 + speed_ratio * 0.36)
				target_shoe_f = -target_shin_f * 0.32

				target_leg_b = stride * leg_amp
				target_shin_b = 0.16 + lift_b * (1.02 + speed_ratio * 0.36)
				target_shoe_b = -target_shin_b * 0.32

				# Braceo contralateral (opuesto a la pierna del mismo lado)
				var arm_amp: float = 0.78 + speed_ratio * 0.34
				target_arm_f = stride * arm_amp
				target_forearm_f = -0.78 - maxf(-stride, 0.0) * 0.52
				target_arm_b = -stride * arm_amp
				target_forearm_b = -0.78 - maxf(stride, 0.0) * 0.52
				blend_speed = lerpf(18.0, 23.0, speed_ratio)

				# Polvo/chispas al derrapar (velocidad opuesta al facing)
				if (velocity.x * float(safe_facing)) < -60.0:
					continuous_dust = true

		StateMachine.STATE_JUMP:
			target_rig_pos = Vector2(0.0, -30.0)
			target_torso_rot = 0.18
			target_head_rot = -0.10
			target_leg_f = -0.78
			target_shin_f = 1.05
			target_shoe_f = 0.25
			target_leg_b = 0.48
			target_shin_b = 0.55
			target_shoe_b = 0.30
			target_arm_f = -1.25
			target_forearm_f = -0.85
			target_arm_b = 0.72
			target_forearm_b = -0.55
			blend_speed = FAST_BLEND_SPEED

		StateMachine.STATE_FALL:
			target_rig_pos = Vector2(0.0, -29.0)
			target_torso_rot = 0.08
			target_head_rot = 0.12
			target_leg_f = -0.26
			target_shin_f = 0.52
			target_shoe_f = 0.18
			target_leg_b = 0.36
			target_shin_b = 0.68
			target_shoe_b = 0.22
			target_arm_f = -2.15
			target_forearm_f = -0.52
			target_arm_b = -1.72
			target_forearm_b = -0.64
			blend_speed = BASE_BLEND_SPEED

		StateMachine.STATE_VAULT:
			blend_speed = FAST_BLEND_SPEED
			var vault_t: float = clampf(state_elapsed / VaultState.VAULT_DURATION_SEC, 0.0, 1.0)
			if active_vault_style == VaultState.STYLE_HURDLE_VAULT:
				# Hurdle vault: paso de valla explosivo sin apoyar manos (pierna guía extendida, trasera recogida)
				target_rig_pos = Vector2(0.0, -27.0)
				target_torso_rot = 0.46
				target_head_rot = -0.26
				target_arm_f = 0.68
				target_forearm_f = -0.82
				target_arm_b = -1.24
				target_forearm_b = -0.68
				target_leg_f = -1.32
				target_shin_f = 0.28
				target_shoe_f = -0.15
				target_leg_b = 0.72
				target_shin_b = 1.48
			elif active_vault_style == VaultState.STYLE_SPEED_VAULT:
				# Speed vault: torso inclinado 35°, brazo frontal apoyado en el borde, pierna trasera lanzada en zancada amplia
				target_rig_pos = Vector2(0.0, -25.0)
				target_torso_rot = 0.61
				target_head_rot = -0.32
				target_arm_f = 0.28
				target_forearm_f = -0.10
				target_arm_b = -1.25
				target_forearm_b = -0.62
				target_leg_f = -0.92
				target_shin_f = 0.85
				target_leg_b = 1.08
				target_shin_b = 0.45
			elif active_vault_style == VaultState.STYLE_KONG_VAULT:
				# Kong vault: torso casi horizontal (~75°), ambos brazos empujando hacia abajo/atrás, rodillas recogidas al pecho
				target_rig_pos = Vector2(0.0, -24.0)
				target_torso_rot = 1.31
				target_head_rot = -0.78
				target_arm_f = lerpf(-0.35, 1.05, vault_t)
				target_forearm_f = -0.14
				target_arm_b = lerpf(-0.15, 1.18, vault_t)
				target_forearm_b = -0.16
				target_leg_f = -1.35
				target_shin_f = 1.75
				target_leg_b = -1.22
				target_shin_b = 1.65
			elif active_vault_style == VaultState.STYLE_DASH_VAULT:
				# Dash vault: piernas lanzadas juntas hacia adelante pasando primero, brazos empujando desde atrás en la 2a mitad
				var push_phase: float = clampf((vault_t - 0.35) / 0.65, 0.0, 1.0)
				target_rig_pos = Vector2(0.0, -27.0)
				target_torso_rot = lerpf(-0.34, 0.22, push_phase)
				target_head_rot = lerpf(0.24, -0.10, push_phase)
				target_leg_f = -1.48
				target_shin_f = 0.22
				target_shoe_f = 0.15
				target_leg_b = -1.32
				target_shin_b = 0.34
				target_arm_f = lerpf(-0.65, 1.12, push_phase)
				target_forearm_f = -0.18
				target_arm_b = lerpf(-0.55, 1.24, push_phase)
				target_forearm_b = -0.18
			else:
				# Lazy vault: torso reclinado ligeramente hacia atrás (-18°), brazo trasero apoyado y piernas en tijera lateral
				target_rig_pos = Vector2(0.0, -24.0)
				target_torso_rot = -0.31
				target_head_rot = 0.22
				target_arm_b = 0.58
				target_forearm_b = -0.12
				target_arm_f = -1.35
				target_forearm_f = -0.58
				target_leg_f = -1.18
				target_shin_f = 0.42
				target_leg_b = -0.45
				target_shin_b = 0.92

		StateMachine.STATE_LEDGE_GRAB:
			blend_speed = FAST_BLEND_SPEED
			if is_mantling_ledge:
				var m_t: float = clampf(ledge_mantle_progress, 0.0, 1.0)
				target_rig_pos = Vector2(0.0, lerpf(-24.0, -28.0, m_t))
				target_torso_rot = lerpf(0.18, 0.64, sin(m_t * PI))
				target_head_rot = -target_torso_rot * 0.45
				target_arm_f = lerpf(-2.75, 0.52, m_t)
				target_forearm_f = lerpf(-0.25, -0.35, m_t)
				target_arm_b = lerpf(-2.60, 0.44, m_t)
				target_forearm_b = lerpf(-0.28, -0.40, m_t)
				target_leg_f = lerpf(0.10, -1.18, sin(m_t * PI))
				target_shin_f = lerpf(0.45, 1.38, sin(m_t * PI))
				target_leg_b = lerpf(0.28, 0.35, m_t)
				target_shin_b = lerpf(0.62, 0.30, m_t)
			else:
				var dangle: float = sin(state_elapsed * 4.5) * 0.12
				target_rig_pos = Vector2(-2.0, -23.0)
				target_torso_rot = 0.06 + dangle * 0.35
				target_head_rot = -0.22
				target_arm_f = -2.96
				target_forearm_f = -0.22
				target_arm_b = -2.82
				target_forearm_b = -0.26
				target_leg_f = 0.18 + dangle
				target_shin_f = 0.48
				target_leg_b = 0.34 - dangle * 0.8
				target_shin_b = 0.62

		StateMachine.STATE_SLIDE:
			target_rig_pos = Vector2(0.0, -13.0)
			target_torso_rot = -0.76
			target_head_rot = 0.48
			target_leg_f = -1.32
			target_shin_f = 0.24
			target_shoe_f = -0.20
			target_leg_b = -0.52
			target_shin_b = 1.42
			target_arm_f = 0.52
			target_forearm_f = -0.55
			target_arm_b = 1.15
			target_forearm_b = -0.30
			blend_speed = FAST_BLEND_SPEED
			continuous_dust = true

		StateMachine.STATE_ROLL:
			var roll_progress: float = clampf(state_elapsed / RollState.ROLL_DURATION_SEC, 0.0, 1.0)
			target_rig_pos = Vector2(0.0, -16.0)
			target_rig_rot = TAU * roll_progress * float(safe_facing)
			direct_rig_spin = true
			target_torso_rot = 0.48
			target_head_rot = 0.25
			target_leg_f = -1.15
			target_shin_f = 1.55
			target_leg_b = -0.98
			target_shin_b = 1.45
			target_arm_f = -0.88
			target_forearm_f = -1.10
			target_arm_b = -0.75
			target_forearm_b = -1.05
			blend_speed = TRICK_BLEND_SPEED
			continuous_dust = roll_progress < 0.75

		StateMachine.STATE_WALL_RUN:
			_run_cycle += safe_dt * 18.5
			var wall_stride: float = sin(_run_cycle)
			target_rig_pos = Vector2(0.0, -29.0)
			target_torso_rot = 0.30
			target_head_rot = -0.18
			target_leg_f = -wall_stride * 0.78
			target_shin_f = 0.35 + maxf(cos(_run_cycle), 0.0) * 0.82
			target_leg_b = wall_stride * 0.78
			target_shin_b = 0.35 + maxf(-cos(_run_cycle), 0.0) * 0.82
			target_arm_f = -1.32
			target_forearm_f = -0.65
			target_arm_b = -wall_stride * 0.65
			target_forearm_b = -0.70
			blend_speed = FAST_BLEND_SPEED

		StateMachine.STATE_BAR_SWING:
			var swing_tilt: float = clampf(velocity.x / 650.0, -0.68, 0.68)
			target_rig_pos = Vector2(0.0, -26.0)
			target_rig_rot = -swing_tilt * float(safe_facing)
			target_torso_rot = -0.12
			target_arm_f = -2.85
			target_forearm_f = -0.18
			target_arm_b = -2.72
			target_forearm_b = -0.22
			target_leg_f = 0.34
			target_shin_f = 0.48
			target_leg_b = 0.56
			target_shin_b = 0.62
			blend_speed = FAST_BLEND_SPEED

		StateMachine.STATE_ZIPLINE:
			# Colgado del maneral en y = -74: brazos totalmente extendidos arriba hacia la polea,
			# torso inclinado 22°-32° hacia atrás por velocidad y piernas colgando con balanceo suave
			var zip_sway: float = (
				sin(state_elapsed * 5.0) * exp(-state_elapsed * 0.9) * 0.12
				+ sin(state_elapsed * 2.8) * 0.045
			)
			var lean_back: float = -lerpf(0.38, 0.56, speed_ratio) + zip_sway
			target_rig_pos = Vector2(4.0, -35.0)
			target_torso_rot = lean_back
			target_head_rot = -lean_back * 0.65
			target_arm_f = -PI - lean_back + 0.10
			target_forearm_f = -0.06
			target_arm_b = -PI - lean_back - 0.08
			target_forearm_b = -0.08
			target_leg_f = 0.52 + speed_ratio * 0.30 + zip_sway * 1.1
			target_shin_f = 0.68
			target_shoe_f = 0.22
			target_leg_b = 0.72 + speed_ratio * 0.34 + zip_sway * 0.9
			target_shin_b = 0.84
			target_shoe_b = 0.26
			blend_speed = FAST_BLEND_SPEED

		StateMachine.STATE_AIR_DASH:
			target_rig_pos = Vector2(0.0, -27.0)
			target_torso_rot = 0.82
			target_head_rot = -0.48
			target_arm_f = 0.92
			target_forearm_f = -0.35
			target_arm_b = 1.12
			target_forearm_b = -0.28
			target_leg_f = 0.62
			target_shin_f = 0.42
			target_leg_b = 0.92
			target_shin_b = 0.58
			blend_speed = TRICK_BLEND_SPEED

		StateMachine.STATE_TRICK:
			var trick_progress: float = clampf(state_elapsed / 0.35, 0.0, 1.0)
			target_rig_pos = Vector2(0.0, -28.0)
			direct_rig_spin = true
			blend_speed = TRICK_BLEND_SPEED
			if active_trick_name == TrickState.TRICK_BACK_FLIP:
				# back_flip: arco dorsal amplio girando -360° hacia atrás con pierna guía extendida
				target_rig_rot = -TAU * trick_progress * float(safe_facing)
				target_torso_rot = -0.48
				target_head_rot = -0.32
				target_leg_f = -0.22
				target_shin_f = 0.18
				target_leg_b = 0.82
				target_shin_b = 0.94
				target_arm_f = -2.35
				target_forearm_f = -0.42
				target_arm_b = -1.92
				target_forearm_b = -0.54
			elif active_trick_name == TrickState.TRICK_CORK_TWIST:
				# cork_twist: giro diagonal rápido con compresión horizontal 3D y brazos cruzados al pecho
				target_rig_rot = TAU * trick_progress * float(safe_facing)
				target_torso_scale_x = maxf(0.38, absf(cos(trick_progress * TAU * 1.5)))
				target_torso_rot = 0.28
				target_head_rot = -0.14
				target_leg_f = -0.82
				target_shin_f = 1.08
				target_leg_b = 0.72
				target_shin_b = 0.56
				target_arm_f = -0.52
				target_forearm_f = -1.65
				target_arm_b = 0.44
				target_forearm_b = -1.55
			elif active_trick_name == TrickState.TRICK_SUPERMAN_GRAB:
				# superman_grab: cuerpo horizontal aerodinámico totalmente extendido paralelo al suelo
				direct_rig_spin = false
				var glide_arc: float = sin(trick_progress * PI)
				target_rig_pos = Vector2(0.0, -30.0 - glide_arc * 4.0)
				target_rig_rot = 0.12 * glide_arc * float(safe_facing)
				target_torso_rot = 1.38
				target_head_rot = -0.96
				target_arm_f = -2.82
				target_forearm_f = -0.08
				target_arm_b = 1.34
				target_forearm_b = -0.14
				target_leg_f = 1.48
				target_shin_f = 0.12
				target_shoe_f = 0.35
				target_leg_b = 1.36
				target_shin_b = 0.18
				target_shoe_b = 0.35
			elif active_trick_name == TrickState.TRICK_SIDE_WEBSTER:
				# side_webster: giro invertido con patada alta frontal y pierna trasera recogida + brazo proyectado
				target_rig_rot = (TAU * trick_progress + 0.35 * sin(trick_progress * PI)) * float(safe_facing)
				target_torso_rot = -0.22
				target_head_rot = 0.26
				target_leg_f = -1.68
				target_shin_f = 0.10
				target_shoe_f = 0.20
				target_leg_b = 0.62
				target_shin_b = 1.66
				target_arm_f = -2.45
				target_forearm_f = -0.15
				target_arm_b = 1.18
				target_forearm_b = -0.82
			elif active_trick_name == TrickState.TRICK_AERIAL_STAR:
				# aerial_star: extremidades completamente abiertas en X girando +360° con energía brillante
				target_rig_rot = TAU * trick_progress * float(safe_facing)
				target_torso_rot = 0.04
				target_head_rot = -0.08
				target_arm_f = -2.32
				target_forearm_f = -0.06
				target_arm_b = 2.32
				target_forearm_b = -0.06
				target_leg_f = -0.92
				target_shin_f = 0.08
				target_shoe_f = 0.18
				target_leg_b = 0.92
				target_shin_b = 0.08
				target_shoe_b = 0.18
			else:
				# front_flip: ovillo compacto girando +360° hacia adelante
				target_rig_rot = TAU * trick_progress * float(safe_facing)
				target_torso_rot = 0.44
				target_head_rot = 0.24
				target_leg_f = -1.28
				target_shin_f = 1.66
				target_leg_b = -1.08
				target_shin_b = 1.52
				target_arm_f = -0.94
				target_forearm_f = -1.06
				target_arm_b = -0.80
				target_forearm_b = -0.96

	# Interpolación fluida de ángulos y posiciones (prohibidos los cortes bruscos)
	var w: float = clampf(safe_dt * blend_speed, 0.0, 1.0)
	_squash_scale = _squash_scale.lerp(Vector2.ONE, clampf(safe_dt * SQUASH_RECOVERY_SPEED, 0.0, 1.0))

	_rig_root.position = _rig_root.position.lerp(target_rig_pos, w)
	_rig_root.scale = Vector2(float(safe_facing) * _squash_scale.x, _squash_scale.y)
	if direct_rig_spin:
		_rig_root.rotation = target_rig_rot
		_spin_active = true
	else:
		if _spin_active:
			_rig_root.rotation = fposmod(_rig_root.rotation + PI, TAU) - PI
			_spin_active = false
		_rig_root.rotation = lerp_angle(_rig_root.rotation, target_rig_rot, w)

	_torso.scale.x = lerpf(_torso.scale.x, target_torso_scale_x, w)
	_torso.rotation = lerp_angle(_torso.rotation, target_torso_rot, w)
	_head.rotation = lerp_angle(_head.rotation, target_head_rot, w)

	_arm_front.rotation = lerp_angle(_arm_front.rotation, target_arm_f, w)
	_forearm_front.rotation = lerp_angle(_forearm_front.rotation, target_forearm_f, w)
	_arm_back.rotation = lerp_angle(_arm_back.rotation, target_arm_b, w)
	_forearm_back.rotation = lerp_angle(_forearm_back.rotation, target_forearm_b, w)

	_leg_front.rotation = lerp_angle(_leg_front.rotation, target_leg_f, w)
	_shin_front.rotation = lerp_angle(_shin_front.rotation, target_shin_f, w)
	_shoe_front.rotation = lerp_angle(_shoe_front.rotation, target_shoe_f, w)
	_leg_back.rotation = lerp_angle(_leg_back.rotation, target_leg_b, w)
	_shin_back.rotation = lerp_angle(_shin_back.rotation, target_shin_b, w)
	_shoe_back.rotation = lerp_angle(_shoe_back.rotation, target_shoe_b, w)

	var emit_afterimages: bool = (
		not _is_ghost_mode
		and effective_state != STATE_IDLE_MENU
		and (
			tier >= 2
			or momentum_pct >= 85.0
			or effective_state == StateMachine.STATE_AIR_DASH
			or effective_state == StateMachine.STATE_TRICK
		)
	)
	_update_afterimages(emit_afterimages, safe_facing, safe_dt)
	_update_particles_and_flash(tier, safe_facing, continuous_dust, safe_dt)


func _update_afterimages(should_spawn: bool, safe_facing: int, delta: float) -> void:
	for i: int in range(_afterimage_nodes.size()):
		if _afterimage_timers[i] > 0.0:
			_afterimage_timers[i] = maxf(_afterimage_timers[i] - delta, 0.0)
			var alpha: float = (_afterimage_timers[i] / AFTERIMAGE_LIFETIME_SEC) * 0.55
			var node: Node2D = _afterimage_nodes[i]
			if is_instance_valid(node):
				node.modulate = Color(1.0, 1.0, 1.0, alpha)
				if _afterimage_timers[i] <= 0.0:
					node.visible = false

	if not should_spawn or _rig_root == null or _afterimage_nodes.is_empty():
		_afterimage_spawn_accum = 0.0
		return

	_afterimage_spawn_accum += delta
	if _afterimage_spawn_accum >= AFTERIMAGE_SPAWN_INTERVAL_SEC:
		_afterimage_spawn_accum = 0.0
		var slot: int = _afterimage_cursor
		_afterimage_cursor = (_afterimage_cursor + 1) % _afterimage_nodes.size()
		var snap: Node2D = _afterimage_nodes[slot]
		if is_instance_valid(snap):
			snap.global_position = _rig_root.global_position if is_inside_tree() else (global_position + _rig_root.position)
			snap.rotation = _rig_root.rotation + _torso.rotation * 0.45 * float(safe_facing)
			snap.scale = Vector2(float(safe_facing), 1.0)
			snap.modulate = Color(1.0, 1.0, 1.0, 0.55)
			snap.visible = true
			_afterimage_timers[slot] = AFTERIMAGE_LIFETIME_SEC


func _update_particles_and_flash(
	tier: int,
	safe_facing: int,
	continuous_dust: bool,
	delta: float
) -> void:
	if _is_ghost_mode:
		return

	var trail_dir: Vector2 = Vector2(-float(safe_facing), 0.0)
	if _flow_particles != null:
		_flow_particles.direction = trail_dir
		_flow_particles.emitting = tier >= 1

	if _rush_particles != null:
		_rush_particles.direction = trail_dir
		_rush_particles.emitting = tier >= 2

	if _dust_particles != null:
		_dust_particles.direction = Vector2(-float(safe_facing), -0.42)
		_dust_particles.emitting = continuous_dust

	if _flash_ring != null:
		if _flash_timer > 0.0:
			_flash_timer = maxf(_flash_timer - delta, 0.0)
			var t: float = 1.0 - (_flash_timer / 0.22)
			_flash_ring.visible = true
			_flash_ring.scale = Vector2.ONE * lerpf(0.65, 2.0, t)
			_flash_ring.default_color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 1.0 - t)
		else:
			_flash_ring.visible = false
