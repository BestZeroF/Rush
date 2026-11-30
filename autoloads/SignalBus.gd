extends Node

## Bus global de señales, máscaras de capas físicas 2D y constantes de grupos oficiales de Rush.

# --- Capas físicas 2D (bitmasks oficiales del GDD) ---
const LAYER_TERRENO: int = 1
const LAYER_PAREDES: int = 2
const LAYER_VAULT_ANDAMIOS: int = 4
const LAYER_PELIGROS: int = 8
const LAYER_INTERACTIVOS: int = 16
const LAYER_JUGADOR: int = 32

# --- Grupos de escena oficiales ---
const GRUPO_PLAYER: StringName = &"player"
const GRUPO_RESETTABLE: StringName = &"resettable_objects"
const GRUPO_CHECKPOINTS: StringName = &"checkpoints"
const GRUPO_VAULTABLES: StringName = &"vaultables"
const GRUPO_BREAKABLE_GLASS: StringName = &"breakable_glass"
const GRUPO_HAZARDS: StringName = &"hazards"
const GRUPO_WIND_ZONES: StringName = &"wind_zones"

# --- Señales globales ---
@warning_ignore("unused_signal")
signal momentum_changed(momentum_pct: float, tier: int)

@warning_ignore("unused_signal")
signal rush_state_changed(is_rush: bool)

@warning_ignore("unused_signal")
signal combo_changed(multiplier: int, trick_name: String)

@warning_ignore("unused_signal")
signal checkpoint_reached(checkpoint_index: int, spawn_position: Vector2)

@warning_ignore("unused_signal")
signal player_died(reason: String)

@warning_ignore("unused_signal")
signal player_respawned(spawn_position: Vector2)

@warning_ignore("unused_signal")
signal level_started(level_id: String)

@warning_ignore("unused_signal")
signal level_quick_restarted(level_id: String)

@warning_ignore("unused_signal")
signal level_completed(summary: Dictionary)

@warning_ignore("unused_signal")
signal glass_shattered(world_pos: Vector2)

@warning_ignore("unused_signal")
signal camera_shake_requested(intensity_px: float, duration_sec: float)

@warning_ignore("unused_signal")
signal level_progress_changed(progress_ratio: float)
