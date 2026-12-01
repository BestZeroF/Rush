class_name TrickState
extends PlayerState

## Estado de truco aéreo con 6 variaciones direccionales sin sombreado por D:
## front_flip, back_flip, cork_twist, superman_grab, side_webster y aerial_star.
## Bloqueo estricto de 0.35 s, prohibido cancelar con AirDash durante el bloqueo.
## Al completar 0.35 s otorga +20 % momentum, registra combo (incrementa hasta x5 al variar trucos)
## y recarga air_dash_charges = 1. Si aterriza antes de 0.35 s aplica tropiezo (velocidad x0.50).

const TRICK_FRONT_FLIP: String = "front_flip"
const TRICK_BACK_FLIP: String = "back_flip"
const TRICK_CORK_TWIST: String = "cork_twist"
const TRICK_SUPERMAN_GRAB: String = "superman_grab"
const TRICK_SIDE_WEBSTER: String = "side_webster"
const TRICK_AERIAL_STAR: String = "aerial_star"

const ALL_TRICKS: Array[String] = [
	TRICK_FRONT_FLIP,
	TRICK_BACK_FLIP,
	TRICK_CORK_TWIST,
	TRICK_SUPERMAN_GRAB,
	TRICK_SIDE_WEBSTER,
	TRICK_AERIAL_STAR,
]

const CONTEXTUAL_TRICK_CYCLE: Array[String] = [
	TRICK_FRONT_FLIP,
	TRICK_SUPERMAN_GRAB,
	TRICK_CORK_TWIST,
	TRICK_BACK_FLIP,
	TRICK_SIDE_WEBSTER,
	TRICK_AERIAL_STAR,
]

const BACK_FLIP_VERTICAL_HOLD: float = 115.0
const CORK_TWIST_SPEED_BOOST: float = 80.0
const SUPERMAN_SPEED_BOOST: float = 55.0
const WEBSTER_VERTICAL_KICK: float = 95.0
const STAR_VERTICAL_HOLD: float = 125.0

var trick_name: String = TRICK_FRONT_FLIP
var triggered_by_contextual_jump: bool = false
var _completed: bool = false


func can_exit_to(to_state: StringName) -> bool:
	if to_state == StateMachine.STATE_FALL:
		return elapsed_time + TIME_EPSILON >= player.params.trick_lock_duration
	if to_state == StateMachine.STATE_RUN:
		return true
	return false


func enter(payload: Dictionary = {}) -> void:
	super.enter(payload)
	_completed = false
	triggered_by_contextual_jump = bool(payload.get("from_contextual_jump", false))
	player.set_standing_hitbox()

	var requested: String = str(payload.get("trick_name", ""))
	if requested.is_empty():
		trick_name = _resolve_directional_trick()
	else:
		trick_name = _normalize_trick_name(requested)

	player.active_trick_name = trick_name

	if trick_name == TRICK_BACK_FLIP:
		player.velocity.y = maxf(player.velocity.y - BACK_FLIP_VERTICAL_HOLD, -420.0)
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(0.86, 1.16))
	elif trick_name == TRICK_CORK_TWIST:
		var cur_speed: float = absf(player.velocity.x)
		var target_speed: float = minf(
			maxf(cur_speed + CORK_TWIST_SPEED_BOOST, player.get_current_max_speed()),
			player.params.speed_rush
		)
		player.velocity.x = float(player.facing_dir) * target_speed
		player.trigger_visual_flash(UIKit.COLOR_CYAN)
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(1.16, 0.86))
	elif trick_name == TRICK_SUPERMAN_GRAB:
		var cur_spd_s: float = absf(player.velocity.x)
		var target_spd_s: float = minf(
			maxf(cur_spd_s + SUPERMAN_SPEED_BOOST, player.get_current_max_speed()),
			player.params.speed_rush
		)
		player.velocity.x = float(player.facing_dir) * target_spd_s
		player.velocity.y = minf(player.velocity.y, -40.0)
		player.trigger_visual_flash(UIKit.COLOR_CYAN)
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(1.22, 0.82))
	elif trick_name == TRICK_SIDE_WEBSTER:
		player.velocity.y = maxf(player.velocity.y - WEBSTER_VERTICAL_KICK, -400.0)
		player.trigger_visual_flash(UIKit.COLOR_AMBER)
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(0.88, 1.16))
	elif trick_name == TRICK_AERIAL_STAR:
		player.velocity.y = maxf(player.velocity.y - STAR_VERTICAL_HOLD, -430.0)
		player.trigger_visual_flash(UIKit.COLOR_CYAN)
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(1.14, 1.14))
	else:
		if player.visual != null:
			player.visual.trigger_squash_stretch(Vector2(0.90, 1.12))


func exit() -> void:
	player.active_trick_name = ""


func _resolve_directional_trick() -> String:
	var up_pressed: bool = player.is_up_modifier_pressed_safe()
	var slide_pressed: bool = player.is_action_pressed_safe(&"slide_roll")
	var opposite_pressed: bool = player.is_opposite_move_pressed_safe()
	var forward_pressed: bool = player.is_forward_move_pressed_safe()

	# Orden estricto de prioridad (mantener D jamás sobrescribe modificadores)
	if up_pressed and slide_pressed:
		return TRICK_AERIAL_STAR
	if slide_pressed and opposite_pressed:
		return TRICK_SIDE_WEBSTER
	if up_pressed and opposite_pressed:
		return TRICK_SUPERMAN_GRAB
	if up_pressed:
		return TRICK_BACK_FLIP
	if slide_pressed:
		return TRICK_CORK_TWIST
	if opposite_pressed:
		return TRICK_BACK_FLIP

	# Auto-variación ergonómica con Espacio contextual tras completar al menos 1 truco previo
	if triggered_by_contextual_jump and not player.last_trick_name.is_empty():
		var idx: int = CONTEXTUAL_TRICK_CYCLE.find(player.last_trick_name)
		if idx >= 0:
			return CONTEXTUAL_TRICK_CYCLE[(idx + 1) % CONTEXTUAL_TRICK_CYCLE.size()]
		return TRICK_SUPERMAN_GRAB

	# Tecla dedicada trick (J) manteniendo D tras front_flip alterna a superman_grab
	if forward_pressed and not triggered_by_contextual_jump and player.last_trick_name == TRICK_FRONT_FLIP:
		return TRICK_SUPERMAN_GRAB

	return TRICK_FRONT_FLIP


func _normalize_trick_name(raw_name: String) -> String:
	if ALL_TRICKS.has(raw_name):
		return raw_name
	return TRICK_FRONT_FLIP


func physics_update(delta: float) -> void:
	super.physics_update(delta)

	var gravity_val: float = player.params.gravity_rise if player.velocity.y < 0.0 else player.params.gravity_fall
	player.velocity += player.wind_force * delta
	player.velocity.y = minf(player.velocity.y + gravity_val * delta, 1350.0)
	player.move_and_slide()

	var lock_finished: bool = elapsed_time + TIME_EPSILON >= player.params.trick_lock_duration

	if player.is_on_floor() and not lock_finished:
		player.velocity.x *= player.params.trick_stumble_speed_mult
		player.add_momentum(-25.0)
		player.combo_multiplier = 1
		player.trigger_stumble_feedback()
		SignalBus.camera_shake_requested.emit(3.0, 0.10)
		state_machine.transition_to(StateMachine.STATE_RUN)
		return

	if lock_finished and not _completed:
		_completed = true
		player.air_dash_charges = 1
		player.register_trick(trick_name, player.params.trick_boost)
		var flash_col: Color = UIKit.COLOR_CYAN if trick_name == TRICK_CORK_TWIST else UIKit.COLOR_AMBER
		player.trigger_visual_flash(flash_col)
		if player.is_on_floor():
			state_machine.transition_to(StateMachine.STATE_RUN)
		else:
			player.begin_fall_tracking()
			state_machine.transition_to(StateMachine.STATE_FALL)
