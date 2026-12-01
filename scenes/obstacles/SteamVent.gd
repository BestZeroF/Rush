class_name SteamVent
extends ResettableObstacle

## Chorro de vapor reactivo cíclico (60 Hz determinista, no letal).
## Ciclo por defecto (3.0 s):
## - 0.0 .. 1.4 s: SAFE (válvula cerrada, colisionador deshabilitado).
## - 1.4 .. 1.8 s (0.4 s): WARNING (válvula parpadea en ámbar/rojo + silbido leve, aún seguro).
## - 1.8 .. 3.0 s (1.2 s): ACTIVE (chorro intenso naranja/rojo-blanco con empuje y penalización de momentum).

enum VentPhase {
	SAFE,
	WARNING,
	ACTIVE,
}

const TIME_EPSILON: float = 0.0001
const HIT_COOLDOWN_SEC: float = 0.35

const COLOR_VALVE_IDLE: Color = Color("#374151")
const COLOR_WARN_AMBER: Color = Color("#FFB300")
const COLOR_ACTIVE_RED: Color = Color("#FF3D3D")
const COLOR_ACTIVE_ORANGE: Color = Color("#FF6D00")
const COLOR_STEAM_HOT: Color = Color("#FFF3E0", 0.72)

@export var jet_length: float = 160.0
@export var jet_width: float = 42.0
@export var jet_direction: Vector2 = Vector2.UP
@export var safe_duration_sec: float = 1.8
@export var warning_lead_sec: float = 0.4
@export var active_duration_sec: float = 1.2
@export var phase_offset_sec: float = 0.0
@export var knockback_speed: float = 420.0
@export var momentum_penalty: float = 28.0

var _dir_norm: Vector2 = Vector2.UP
var _cycle_time: float = 0.0
var _phase: VentPhase = VentPhase.SAFE
var _hit_cooldown: float = 0.0

var _jet_area: Area2D = null
var _jet_collider: CollisionShape2D = null
var _valve_ring: Line2D = null
var _jet_plume: Polygon2D = null
var _steam_particles: CPUParticles2D = null


func _ready() -> void:
	super._ready()
	_dir_norm = jet_direction.normalized() if jet_direction.length_squared() > 0.0001 else Vector2.UP
	_build_physics()
	_build_visual()
	reset()


func _build_physics() -> void:
	_jet_area = Area2D.new()
	_jet_area.name = "JetArea"
	_jet_area.collision_layer = SignalBus.LAYER_INTERACTIVOS
	_jet_area.collision_mask = SignalBus.LAYER_JUGADOR
	_jet_area.monitoring = true
	_jet_area.monitorable = false
	add_child(_jet_area)

	var safe_len: float = maxf(jet_length, 48.0)
	var safe_w: float = maxf(jet_width, 24.0)
	var shape: RectangleShape2D = RectangleShape2D.new()
	shape.size = Vector2(safe_len, safe_w)

	_jet_collider = CollisionShape2D.new()
	_jet_collider.name = "JetCollider"
	_jet_collider.shape = shape
	_jet_collider.position = _dir_norm * (safe_len * 0.5)
	_jet_collider.rotation = _dir_norm.angle()
	_jet_area.add_child(_jet_collider)
	_jet_area.body_entered.connect(_on_jet_body_entered)


func _build_visual() -> void:
	var safe_len: float = maxf(jet_length, 48.0)
	var safe_w: float = maxf(jet_width, 24.0)
	var rot_angle: float = _dir_norm.angle()

	var orient_root: Node2D = Node2D.new()
	orient_root.name = "VentVisualRoot"
	orient_root.rotation = rot_angle
	add_child(orient_root)

	# Boquilla industrial fija
	var nozzle: Polygon2D = Polygon2D.new()
	nozzle.name = "ValveNozzle"
	nozzle.color = COLOR_VALVE_IDLE
	nozzle.polygon = PackedVector2Array([
		Vector2(-10.0, -safe_w * 0.48),
		Vector2(14.0, -safe_w * 0.36),
		Vector2(14.0, safe_w * 0.36),
		Vector2(-10.0, safe_w * 0.48),
	])
	orient_root.add_child(nozzle)

	_valve_ring = Line2D.new()
	_valve_ring.name = "ValveWarningRing"
	_valve_ring.width = 4.5
	_valve_ring.default_color = COLOR_VALVE_IDLE.lightened(0.2)
	_valve_ring.points = PackedVector2Array([
		Vector2(10.0, -safe_w * 0.40),
		Vector2(10.0, safe_w * 0.40),
	])
	orient_root.add_child(_valve_ring)

	# Pluma de chorro visible en fase ACTIVE
	_jet_plume = Polygon2D.new()
	_jet_plume.name = "JetPlume"
	_jet_plume.color = Color(COLOR_ACTIVE_ORANGE.r, COLOR_ACTIVE_ORANGE.g, COLOR_ACTIVE_ORANGE.b, 0.32)
	_jet_plume.visible = false
	_jet_plume.polygon = PackedVector2Array([
		Vector2(12.0, -safe_w * 0.28),
		Vector2(safe_len, -safe_w * 0.56),
		Vector2(safe_len, safe_w * 0.56),
		Vector2(12.0, safe_w * 0.28),
	])
	orient_root.add_child(_jet_plume)

	_steam_particles = CPUParticles2D.new()
	_steam_particles.name = "SteamJetParticles"
	_steam_particles.position = Vector2(12.0, 0.0)
	_steam_particles.amount = 24
	_steam_particles.lifetime = clampf(safe_len / 340.0, 0.28, 0.75)
	_steam_particles.emitting = false
	_steam_particles.direction = Vector2(1.0, 0.0)
	_steam_particles.spread = 14.0
	_steam_particles.gravity = Vector2.ZERO
	_steam_particles.initial_velocity_min = 240.0
	_steam_particles.initial_velocity_max = 380.0
	_steam_particles.scale_amount_min = 6.0
	_steam_particles.scale_amount_max = 15.0
	_steam_particles.color = COLOR_STEAM_HOT
	orient_root.add_child(_steam_particles)


func _physics_process(delta: float) -> void:
	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)

	var total_cycle: float = get_total_cycle_duration()
	_cycle_time = fposmod(_cycle_time + delta, total_cycle)
	_apply_phase_from_time()

	if _phase == VentPhase.ACTIVE and _jet_area != null and _jet_area.monitoring:
		for body: Node2D in _jet_area.get_overlapping_bodies():
			if body is PlayerController:
				check_player_contact(body as PlayerController)


func _apply_phase_from_time(emit_audio: bool = true) -> void:
	var prev_phase: VentPhase = _phase
	var warn_start: float = maxf(safe_duration_sec - warning_lead_sec, 0.0)
	if _cycle_time + TIME_EPSILON < warn_start:
		_phase = VentPhase.SAFE
	elif _cycle_time + TIME_EPSILON < safe_duration_sec:
		_phase = VentPhase.WARNING
	else:
		_phase = VentPhase.ACTIVE

	if emit_audio and _phase == VentPhase.ACTIVE and prev_phase != VentPhase.ACTIVE:
		if _should_emit_steam_sfx():
			AudioManager.play_sfx("steam_vent", 0.04)

	var active_now: bool = (_phase == VentPhase.ACTIVE)
	if _jet_collider != null:
		_jet_collider.disabled = not active_now

	_update_visual_for_phase()


func _should_emit_steam_sfx() -> bool:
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
	if _phase == VentPhase.SAFE:
		if _valve_ring != null:
			_valve_ring.default_color = COLOR_VALVE_IDLE.lightened(0.20)
		if _jet_plume != null:
			_jet_plume.visible = false
		if _steam_particles != null:
			_steam_particles.emitting = false
	elif _phase == VentPhase.WARNING:
		var blink: float = 0.5 + 0.5 * sin(_cycle_time * 40.0)
		var warn_col: Color = COLOR_WARN_AMBER.lerp(COLOR_ACTIVE_RED, blink)
		if _valve_ring != null:
			_valve_ring.default_color = warn_col
		if _jet_plume != null:
			_jet_plume.visible = false
		if _steam_particles != null:
			_steam_particles.color = Color(COLOR_WARN_AMBER.r, COLOR_WARN_AMBER.g, COLOR_WARN_AMBER.b, 0.35)
			_steam_particles.initial_velocity_min = 90.0
			_steam_particles.initial_velocity_max = 140.0
			_steam_particles.emitting = true
	else:
		var pulse: float = 0.5 + 0.5 * sin(_cycle_time * 32.0)
		var hot_col: Color = COLOR_ACTIVE_RED.lerp(COLOR_ACTIVE_ORANGE, pulse)
		if _valve_ring != null:
			_valve_ring.default_color = hot_col
		if _jet_plume != null:
			_jet_plume.visible = true
			_jet_plume.color = Color(hot_col.r, hot_col.g, hot_col.b, 0.34)
		if _steam_particles != null:
			_steam_particles.color = COLOR_STEAM_HOT
			_steam_particles.initial_velocity_min = 240.0
			_steam_particles.initial_velocity_max = 380.0
			_steam_particles.emitting = true


func _on_jet_body_entered(body: Node2D) -> void:
	if body is PlayerController:
		check_player_contact(body as PlayerController)


func check_player_contact(player: PlayerController) -> bool:
	if _phase != VentPhase.ACTIVE or _hit_cooldown > 0.0:
		return false
	if player == null or not is_instance_valid(player) or player.is_respawning():
		return false
	_hit_cooldown = HIT_COOLDOWN_SEC
	player.apply_steam_vent_push(_dir_norm * knockback_speed, momentum_penalty)
	return true


func reset() -> void:
	_hit_cooldown = 0.0
	var total_cycle: float = get_total_cycle_duration()
	_cycle_time = fposmod(phase_offset_sec, total_cycle)
	_apply_phase_from_time(false)


func get_total_cycle_duration() -> float:
	return maxf(safe_duration_sec + active_duration_sec, 0.1)


func get_cycle_time() -> float:
	return _cycle_time


func get_phase() -> VentPhase:
	return _phase


func is_safe() -> bool:
	return _phase == VentPhase.SAFE


func is_warning() -> bool:
	return _phase == VentPhase.WARNING


func is_active() -> bool:
	return _phase == VentPhase.ACTIVE


func is_jet_collider_disabled() -> bool:
	return _jet_collider != null and _jet_collider.disabled


func get_jet_area() -> Area2D:
	return _jet_area
