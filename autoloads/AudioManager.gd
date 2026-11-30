extends Node

## Gestor global de audio de Rush:
## - Sincroniza volúmenes de los 4 buses (Master, Music, SFX, Ambient) con SaveManager.
## - Gestiona un AudioStreamPlayer con AudioStreamSynchronized de 3 capas (0-59%, 60-84%, 85-100%).
## - Aplica amortiguación paso-bajo (850 Hz durante 0.4 s) en el bus Music sin reiniciar la pista.

const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const BUS_AMBIENT: StringName = &"Ambient"

const MUSIC_LOWPASS_EFFECT_INDEX: int = 0
const LOWPASS_NORMAL_HZ: float = 20500.0
const LOWPASS_MUFFLED_HZ: float = 850.0
const IMPACT_MUFFLE_DURATION_SEC: float = 0.40

const FLOW_LAYER_THRESHOLD: float = 60.0
const RUSH_LAYER_THRESHOLD: float = 85.0
const LAYER_FADE_SPEED: float = 6.0
const SILENT_DB: float = -60.0

var _music_player: AudioStreamPlayer = null
var _sync_stream: AudioStreamSynchronized = null
var _layer_linear_gains: Array[float] = [1.0, 0.0, 0.0]
var _current_momentum_pct: float = 0.0

var _muffle_active: bool = false
var _muffle_remaining_sec: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_music_player()
	reset_impact_muffle()
	sync_volumes_from_save()

	if not SignalBus.momentum_changed.is_connected(_on_momentum_changed):
		SignalBus.momentum_changed.connect(_on_momentum_changed)
	if not SignalBus.player_died.is_connected(_on_player_died):
		SignalBus.player_died.connect(_on_player_died)


func _setup_music_player() -> void:
	_sync_stream = AudioStreamSynchronized.new()
	_sync_stream.stream_count = 3
	_sync_stream.set_sync_stream_volume(0, 0.0)
	_sync_stream.set_sync_stream_volume(1, SILENT_DB)
	_sync_stream.set_sync_stream_volume(2, SILENT_DB)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "SynchronizedMusicPlayer"
	_music_player.bus = BUS_MUSIC
	_music_player.stream = _sync_stream
	add_child(_music_player)


func _process(delta: float) -> void:
	update_momentum_mix(_current_momentum_pct, delta)

	if _muffle_active:
		_muffle_remaining_sec -= delta
		if _muffle_remaining_sec <= 0.0:
			reset_impact_muffle()


func _on_momentum_changed(momentum_pct: float, _tier: int) -> void:
	_current_momentum_pct = clampf(momentum_pct, 0.0, 100.0)


func _on_player_died(_reason: String) -> void:
	trigger_impact_muffle()


func assign_music_stems(base_stream: AudioStream, flow_stream: AudioStream, rush_stream: AudioStream) -> void:
	if _sync_stream == null:
		return
	_sync_stream.set_sync_stream(0, base_stream)
	_sync_stream.set_sync_stream(1, flow_stream)
	_sync_stream.set_sync_stream(2, rush_stream)


func get_music_player() -> AudioStreamPlayer:
	return _music_player


func get_synchronized_stream() -> AudioStreamSynchronized:
	return _sync_stream


func get_layer_linear_gains() -> Array[float]:
	var copy: Array[float] = []
	for gain: float in _layer_linear_gains:
		copy.append(gain)
	return copy


func update_momentum_mix(momentum_pct: float, delta: float) -> void:
	if _sync_stream == null:
		return
	var clamped: float = clampf(momentum_pct, 0.0, 100.0)
	_current_momentum_pct = clamped

	var targets: Array[float] = [
		1.0,
		1.0 if clamped >= FLOW_LAYER_THRESHOLD else 0.0,
		1.0 if clamped >= RUSH_LAYER_THRESHOLD else 0.0,
	]

	var step: float = maxf(delta, 0.0) * LAYER_FADE_SPEED
	for idx: int in range(3):
		var next_gain: float = move_toward(_layer_linear_gains[idx], targets[idx], step)
		_layer_linear_gains[idx] = next_gain
		var db_value: float = SILENT_DB if next_gain <= 0.0001 else linear_to_db(next_gain)
		_sync_stream.set_sync_stream_volume(idx, db_value)


func trigger_impact_muffle() -> void:
	var music_bus_idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	if music_bus_idx < 0:
		return
	if AudioServer.get_bus_effect_count(music_bus_idx) <= MUSIC_LOWPASS_EFFECT_INDEX:
		return

	var effect: AudioEffect = AudioServer.get_bus_effect(music_bus_idx, MUSIC_LOWPASS_EFFECT_INDEX)
	if effect is AudioEffectLowPassFilter:
		var lowpass: AudioEffectLowPassFilter = effect as AudioEffectLowPassFilter
		lowpass.cutoff_hz = LOWPASS_MUFFLED_HZ
		AudioServer.set_bus_effect_enabled(music_bus_idx, MUSIC_LOWPASS_EFFECT_INDEX, true)
		_muffle_active = true
		_muffle_remaining_sec = IMPACT_MUFFLE_DURATION_SEC


func reset_impact_muffle() -> void:
	_muffle_active = false
	_muffle_remaining_sec = 0.0
	var music_bus_idx: int = AudioServer.get_bus_index(BUS_MUSIC)
	if music_bus_idx < 0:
		return
	if AudioServer.get_bus_effect_count(music_bus_idx) <= MUSIC_LOWPASS_EFFECT_INDEX:
		return

	var effect: AudioEffect = AudioServer.get_bus_effect(music_bus_idx, MUSIC_LOWPASS_EFFECT_INDEX)
	if effect is AudioEffectLowPassFilter:
		var lowpass: AudioEffectLowPassFilter = effect as AudioEffectLowPassFilter
		lowpass.cutoff_hz = LOWPASS_NORMAL_HZ
	AudioServer.set_bus_effect_enabled(music_bus_idx, MUSIC_LOWPASS_EFFECT_INDEX, false)


func is_muffle_active() -> bool:
	return _muffle_active


func sync_volumes_from_save() -> void:
	for bus_name: String in SaveManager.AUDIO_BUS_NAMES:
		var linear_val: float = SaveManager.get_bus_volume(bus_name)
		_apply_bus_volume(bus_name, linear_val)


func set_bus_volume_linear(bus_name: String, linear_value: float, persist: bool = true) -> void:
	var clamped: float = clampf(linear_value, 0.0, 1.0)
	_apply_bus_volume(bus_name, clamped)
	if persist:
		SaveManager.set_bus_volume(bus_name, clamped, true)


func _apply_bus_volume(bus_name: String, linear_value: float) -> void:
	var bus_idx: int = AudioServer.get_bus_index(StringName(bus_name))
	if bus_idx < 0:
		return
	if linear_value <= 0.0001:
		AudioServer.set_bus_mute(bus_idx, true)
		AudioServer.set_bus_volume_db(bus_idx, SILENT_DB)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_value))
