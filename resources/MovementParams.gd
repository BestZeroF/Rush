class_name MovementParams
extends Resource

## Parámetros oficiales de física, velocidad, momentum y parkour definidos en el GDD de Rush.

@export_group("Escala y Velocidades")
@export var unit_px: float = 64.0
@export var speed_base: float = 480.0
@export var speed_flow: float = 672.0
@export var speed_rush: float = 864.0
@export var run_accel_time: float = 0.40
@export var run_momentum_cap: float = 65.0
@export var flow_threshold: float = 60.0
@export var rush_threshold: float = 85.0

@export_group("Gravedad y Salto")
@export var gravity_rise: float = 1792.0
@export var gravity_fall: float = 2432.0
@export var coyote_time: float = 0.10
@export var jump_buffer_time: float = 0.12
@export var corner_correction_px: float = 5.0

@export_group("Vault, Slide y Roll")
@export var vault_window: float = 0.14
@export var vault_boost: float = 15.0
@export var vault_perfect_window: float = 0.05
@export var vault_perfect_boost: float = 20.0
@export var slide_slope_boost: float = 10.0
@export var roll_window: float = 0.12
@export var roll_min_fall_height: float = 320.0
@export var roll_boost: float = 20.0
@export var hard_landing_stun: float = 0.50

@export_group("Paredes, Barras y Tirolinas")
@export var wall_run_dry_time: float = 1.10
@export var wall_run_wet_time: float = 0.75
@export var bar_swing_boost: float = 18.0
@export var bar_regrab_cooldown: float = 0.25
@export var zipline_regrab_cooldown: float = 0.25

@export_group("Air Dash, Trucos y Respawn")
@export var air_dash_duration: float = 0.18
@export var trick_lock_duration: float = 0.35
@export var trick_min_air_time: float = 1.50
@export var trick_boost: float = 20.0
@export var trick_stumble_speed_mult: float = 0.50
@export var max_combo_multiplier: int = 5
@export var checkpoint_respawn_time: float = 0.25


func get_momentum_tier(momentum_pct: float) -> int:
	if momentum_pct >= rush_threshold:
		return 2
	if momentum_pct >= flow_threshold:
		return 1
	return 0


func get_speed_for_momentum(momentum_pct: float) -> float:
	var clamped: float = clampf(momentum_pct, 0.0, 100.0)
	if clamped >= rush_threshold:
		return speed_rush
	if clamped >= flow_threshold:
		var flow_span: float = maxf(rush_threshold - flow_threshold, 0.001)
		var t_flow: float = (clamped - flow_threshold) / flow_span
		return lerpf(speed_flow, speed_rush, t_flow)
	var base_span: float = maxf(flow_threshold, 0.001)
	var t_base: float = clamped / base_span
	return lerpf(speed_base, speed_flow, t_base)
