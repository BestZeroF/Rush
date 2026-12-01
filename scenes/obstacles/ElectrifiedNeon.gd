class_name ElectrifiedNeon
extends ResettableObstacle

## Letrero de neón electrificado cíclico de Nivel 2.
## Ciclo determinista en _physics_process (por defecto 3.5 s):
## - 0.0 .. 1.6 s: apagado/seguro (HazardArea deshabilitada).
## - 1.6 .. 2.0 s (últimos 0.4 s de fase segura): advertencia parpadeante ámbar/rojo + chispas previas (seguro).
## - 2.0 .. 3.5 s (1.5 s exactos): energizado en rojo/naranja chispeante pulsante, habilita HazardArea letal.

enum NeonPhase {
	SAFE,
	WARNING,
	LETHAL,
}

const TIME_EPSILON: float = 0.0001
const COLOR_HOUSING: Color = Color("#111827")
const COLOR_HOUSING_BORDER: Color = Color("#334155")
const COLOR_TUBE_SAFE: Color = Color("#3A475A")
const COLOR_WARN_AMBER: Color = Color("#FFB300")
const COLOR_LETHAL_RED: Color = Color("#FF3D3D")
const COLOR_LETHAL_ORANGE: Color = Color("#FF6D00")

@export var sign_size: Vector2 = Vector2(128.0, 40.0)
@export var safe_duration_sec: float = 2.0
@export var warning_lead_sec: float = 0.4
@export var lethal_duration_sec: float = 1.5
@export var phase_offset_sec: float = 0.0
@export var neon_label: String = "CYBER"

var _cycle_time: float = 0.0
var _phase: NeonPhase = NeonPhase.SAFE
var _effective_size: Vector2 = Vector2(128.0, 40.0)

var _hazard_area: Area2D = null
var _hazard_collider: CollisionShape2D = null
var _tube_glow: Line2D = null
var _tube_core: Line2D = null
var _arc_line: Line2D = null
var _label_node: Label = null
var _sparks: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	add_to_group(SignalBus.GRUPO_HAZARDS)
	_effective_size = Vector2(maxf(sign_size.x, 48.0), maxf(sign_size.y, 24.0))
	_build_physics()
	_build_visual()
	reset()


func _build_physics() -> void:
	_hazard_area = Area2D.new()
	_hazard_area.name = "HazardArea"
	_hazard_area.collision_layer = SignalBus.LAYER_PELIGROS
	_hazard_area.collision_mask = SignalBus.LAYER_JUGADOR
	_hazard_area.monitoring = true
	_hazard_area.monitorable = false
	_hazard_area.add_to_group(SignalBus.GRUPO_HAZARDS)
	add_child(_hazard_area)

	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = _effective_size + Vector2(6.0, 6.0)
	_hazard_collider = CollisionShape2D.new()
	_hazard_collider.name = "HazardCollider"
	_hazard_collider.shape = shape
	_hazard_area.add_child(_hazard_collider)
	_hazard_area.body_entered.connect(_on_hazard_body_entered)


func _build_visual() -> void:
	var half_w: float = _effective_size.x * 0.5
	var half_h: float = _effective_size.y * 0.5

	# Carcasa metálica oscura
	var housing: Polygon2D = Polygon2D.new()
	housing.name = "SignHousing"
	housing.color = COLOR_HOUSING
	housing.polygon = PackedVector2Array([
		Vector2(-half_w, -half_h),
		Vector2(half_w, -half_h),
		Vector2(half_w, half_h),
		Vector2(-half_w, half_h),
	])
	add_child(housing)

	var frame_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-half_w + 3.0, -half_h + 3.0),
		Vector2(half_w - 3.0, -half_h + 3.0),
		Vector2(half_w - 3.0, half_h - 3.0),
		Vector2(-half_w + 3.0, half_h - 3.0),
	])

	_tube_glow = Line2D.new()
	_tube_glow.name = "NeonTubeGlow"
	_tube_glow.width = 8.0
	_tube_glow.closed = true
	_tube_glow.default_color = Color(COLOR_TUBE_SAFE.r, COLOR_TUBE_SAFE.g, COLOR_TUBE_SAFE.b, 0.25)
	_tube_glow.points = frame_pts
	add_child(_tube_glow)

	_tube_core = Line2D.new()
	_tube_core.name = "NeonTubeCore"
	_tube_core.width = 3.0
	_tube_core.closed = true
	_tube_core.default_color = COLOR_TUBE_SAFE
	_tube_core.points = frame_pts
	add_child(_tube_core)

	_label_node = UIKit.create_label(neon_label, 16, COLOR_TUBE_SAFE, HORIZONTAL_ALIGNMENT_CENTER)
	_label_node.name = "NeonLabel"
	_label_node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label_node.position = Vector2(-half_w, -half_h)
	_label_node.size = _effective_size
	add_child(_label_node)

	# Arco eléctrico visible en fase letal
	_arc_line = Line2D.new()
	_arc_line.name = "ElectricArc"
	_arc_line.width = 2.4
	_arc_line.default_color = COLOR_LETHAL_ORANGE
	_arc_line.visible = false
	add_child(_arc_line)

	# Chispas eléctricas (aviso previo y energización letal)
	_sparks = CPUParticles2D.new()
	_sparks.name = "ElectricSparks"
	_sparks.amount = 18
	_sparks.lifetime = 0.28
	_sparks.emitting = false
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_sparks.emission_rect_extents = Vector2(half_w * 0.9, half_h * 0.8)
	_sparks.spread = 180.0
	_sparks.gravity = Vector2(0.0, 420.0)
	_sparks.initial_velocity_min = 70.0
	_sparks.initial_velocity_max = 180.0
	_sparks.scale_amount_min = 2.0
	_sparks.scale_amount_max = 4.5
	_sparks.color = COLOR_LETHAL_ORANGE
	add_child(_sparks)


func _physics_process(delta: float) -> void:
	var total_cycle: float = get_total_cycle_duration()
	_cycle_time = fposmod(_cycle_time + delta, total_cycle)
	_apply_phase_from_time()

	if _phase == NeonPhase.LETHAL and _hazard_area != null and _hazard_area.monitoring:
		var overlapping: Array[Node2D] = _hazard_area.get_overlapping_bodies()
		for body: Node2D in overlapping:
			if body is PlayerController:
				check_player_contact(body as PlayerController)


func _apply_phase_from_time(emit_audio: bool = true) -> void:
	var prev_phase: NeonPhase = _phase
	var warn_start: float = maxf(safe_duration_sec - warning_lead_sec, 0.0)
	if _cycle_time + TIME_EPSILON < warn_start:
		_phase = NeonPhase.SAFE
	elif _cycle_time + TIME_EPSILON < safe_duration_sec:
		_phase = NeonPhase.WARNING
	else:
		_phase = NeonPhase.LETHAL

	if emit_audio and _phase == NeonPhase.WARNING and prev_phase != NeonPhase.WARNING:
		if _should_emit_warning_sfx():
			AudioManager.play_sfx("neon_warning", 0.03)

	var lethal_now: bool = (_phase == NeonPhase.LETHAL)
	if _hazard_collider != null:
		_hazard_collider.disabled = not lethal_now

	_update_visual_for_phase()


func _should_emit_warning_sfx() -> bool:
	if not is_inside_tree():
		return false
	var players: Array[Node] = get_tree().get_nodes_in_group(SignalBus.GRUPO_PLAYER)
	if players.is_empty():
		return true
	for p: Node in players:
		if p is Node2D and (p as Node2D).global_position.distance_to(global_position) <= 950.0:
			return true
	return false


func _update_visual_for_phase() -> void:
	if _phase == NeonPhase.SAFE:
		if _tube_core != null:
			_tube_core.default_color = COLOR_TUBE_SAFE
		if _tube_glow != null:
			_tube_glow.default_color = Color(COLOR_TUBE_SAFE.r, COLOR_TUBE_SAFE.g, COLOR_TUBE_SAFE.b, 0.20)
		if _label_node != null:
			_label_node.add_theme_color_override("font_color", COLOR_TUBE_SAFE)
		if _arc_line != null:
			_arc_line.visible = false
		if _sparks != null:
			_sparks.emitting = false
	elif _phase == NeonPhase.WARNING:
		var blink: float = 0.5 + 0.5 * sin(_cycle_time * 42.0)
		var warn_col: Color = COLOR_WARN_AMBER.lerp(COLOR_LETHAL_RED, blink)
		if _tube_core != null:
			_tube_core.default_color = warn_col
		if _tube_glow != null:
			_tube_glow.default_color = Color(warn_col.r, warn_col.g, warn_col.b, 0.55)
		if _label_node != null:
			_label_node.add_theme_color_override("font_color", warn_col)
		if _arc_line != null:
			_arc_line.visible = false
		if _sparks != null:
			_sparks.color = COLOR_WARN_AMBER
			_sparks.emitting = true
	else:
		var pulse: float = 0.5 + 0.5 * sin(_cycle_time * 36.0)
		var hot_col: Color = COLOR_LETHAL_RED.lerp(COLOR_LETHAL_ORANGE, pulse)
		if _tube_core != null:
			_tube_core.default_color = hot_col
		if _tube_glow != null:
			_tube_glow.default_color = Color(hot_col.r, hot_col.g, hot_col.b, 0.78)
		if _label_node != null:
			_label_node.add_theme_color_override("font_color", Color("#FFF3E0").lerp(hot_col, 0.45))
		if _sparks != null:
			_sparks.color = hot_col
			_sparks.emitting = true
		if _arc_line != null:
			_arc_line.visible = true
			_arc_line.default_color = hot_col
			var half_w: float = _effective_size.x * 0.46
			var half_h: float = _effective_size.y * 0.40
			var jitter_a: float = sin(_cycle_time * 73.0) * half_h
			var jitter_b: float = cos(_cycle_time * 89.0) * half_h
			_arc_line.points = PackedVector2Array([
				Vector2(-half_w, 0.0),
				Vector2(-half_w * 0.35, jitter_a),
				Vector2(half_w * 0.35, jitter_b),
				Vector2(half_w, 0.0),
			])


func _on_hazard_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		check_player_contact(body as PlayerController)


func check_player_contact(player: PlayerController) -> bool:
	if _phase != NeonPhase.LETHAL or player == null or not is_instance_valid(player):
		return false
	if player.is_respawning():
		return false
	player.die("electrified_neon")
	return true


func reset() -> void:
	var total_cycle: float = get_total_cycle_duration()
	_cycle_time = fposmod(phase_offset_sec, total_cycle)
	_apply_phase_from_time(false)


func get_total_cycle_duration() -> float:
	return maxf(safe_duration_sec + lethal_duration_sec, 0.1)


func get_cycle_time() -> float:
	return _cycle_time


func get_phase() -> NeonPhase:
	return _phase


func is_safe() -> bool:
	return _phase == NeonPhase.SAFE


func is_warning() -> bool:
	return _phase == NeonPhase.WARNING


func is_lethal() -> bool:
	return _phase == NeonPhase.LETHAL


func is_hazard_collider_disabled() -> bool:
	return _hazard_collider != null and _hazard_collider.disabled


func get_hazard_area() -> Area2D:
	return _hazard_area
