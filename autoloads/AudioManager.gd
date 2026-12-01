extends Node

## Gestor global de audio de Rush (Fase 1 + Fase 7):
## - Sincroniza volúmenes de los 4 buses (Master, Music, SFX, Ambient) con SaveManager.
## - Gestiona AudioStreamSynchronized de 3 capas por nivel (0-59%, 60-84%, 85-100%) con bucle LOOP_FORWARD.
## - Gestiona música de menú, camas ambientales por nivel, silbido aerodinámico proporcional a la velocidad
##   y pool de 16 AudioStreamPlayer en el bus SFX reactivo a SignalBus.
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

const SFX_POOL_SIZE: int = 16
const MUSIC_DIR: String = "res://assets/audio/music"
const SFX_DIR: String = "res://assets/audio/sfx"

const AMBIENT_BED_VOLUME_DB: float = -12.0
const WIND_MIN_DB: float = -48.0
const WIND_MAX_DB: float = -10.0
const WIND_MIN_PITCH: float = 0.85
const WIND_MAX_PITCH: float = 1.35

var _music_player: AudioStreamPlayer = null
var _menu_music_player: AudioStreamPlayer = null
var _ambient_bed_player: AudioStreamPlayer = null
var _wind_loop_player: AudioStreamPlayer = null
var _sync_stream: AudioStreamSynchronized = null

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_cursor: int = 0
var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _current_music_key: String = ""

var _layer_linear_gains: Array[float] = [1.0, 0.0, 0.0]
var _current_momentum_pct: float = 0.0

var _muffle_active: bool = false
var _muffle_remaining_sec: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_music_player()
	_setup_ambient_players()
	_setup_sfx_pool()
	reset_impact_muffle()
	sync_volumes_from_save()
	_connect_signal_bus()


func _exit_tree() -> void:
	_disconnect_signal_bus()
	stop_all_audio(true)
	_sync_stream = null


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

	_menu_music_player = AudioStreamPlayer.new()
	_menu_music_player.name = "MenuMusicPlayer"
	_menu_music_player.bus = BUS_MUSIC
	add_child(_menu_music_player)


func _setup_ambient_players() -> void:
	_ambient_bed_player = AudioStreamPlayer.new()
	_ambient_bed_player.name = "AmbientBedPlayer"
	_ambient_bed_player.bus = BUS_AMBIENT
	_ambient_bed_player.volume_db = AMBIENT_BED_VOLUME_DB
	add_child(_ambient_bed_player)

	_wind_loop_player = AudioStreamPlayer.new()
	_wind_loop_player.name = "WindLoopPlayer"
	_wind_loop_player.bus = BUS_AMBIENT
	_wind_loop_player.volume_db = WIND_MIN_DB
	_wind_loop_player.pitch_scale = WIND_MIN_PITCH
	add_child(_wind_loop_player)


func _setup_sfx_pool() -> void:
	_sfx_pool.clear()
	_sfx_pool_cursor = 0
	for i: int in range(SFX_POOL_SIZE):
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = BUS_SFX
		add_child(player)
		_sfx_pool.append(player)


func _connect_signal_bus() -> void:
	if not SignalBus.momentum_changed.is_connected(_on_momentum_changed):
		SignalBus.momentum_changed.connect(_on_momentum_changed)
	if not SignalBus.player_died.is_connected(_on_player_died):
		SignalBus.player_died.connect(_on_player_died)
	if not SignalBus.glass_shattered.is_connected(_on_glass_shattered):
		SignalBus.glass_shattered.connect(_on_glass_shattered)
	if not SignalBus.checkpoint_reached.is_connected(_on_checkpoint_reached):
		SignalBus.checkpoint_reached.connect(_on_checkpoint_reached)
	if not SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.connect(_on_level_completed)
	if not SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.connect(_on_combo_changed)


func _disconnect_signal_bus() -> void:
	if SignalBus.momentum_changed.is_connected(_on_momentum_changed):
		SignalBus.momentum_changed.disconnect(_on_momentum_changed)
	if SignalBus.player_died.is_connected(_on_player_died):
		SignalBus.player_died.disconnect(_on_player_died)
	if SignalBus.glass_shattered.is_connected(_on_glass_shattered):
		SignalBus.glass_shattered.disconnect(_on_glass_shattered)
	if SignalBus.checkpoint_reached.is_connected(_on_checkpoint_reached):
		SignalBus.checkpoint_reached.disconnect(_on_checkpoint_reached)
	if SignalBus.level_completed.is_connected(_on_level_completed):
		SignalBus.level_completed.disconnect(_on_level_completed)
	if SignalBus.combo_changed.is_connected(_on_combo_changed):
		SignalBus.combo_changed.disconnect(_on_combo_changed)


func _process(delta: float) -> void:
	update_momentum_mix(_current_momentum_pct, delta)

	if _muffle_active:
		_muffle_remaining_sec -= delta
		if _muffle_remaining_sec <= 0.0:
			reset_impact_muffle()


func _on_momentum_changed(momentum_pct: float, _tier: int) -> void:
	_current_momentum_pct = clampf(momentum_pct, 0.0, 100.0)


func _on_player_died(_reason: String) -> void:
	play_sfx("player_death", 0.03)
	trigger_impact_muffle()


func _on_glass_shattered(_world_pos: Vector2) -> void:
	play_sfx("glass_shatter", 0.05)


func _on_checkpoint_reached(_checkpoint_index: int, _spawn_position: Vector2) -> void:
	play_sfx("checkpoint", 0.02)


func _on_level_completed(_summary: Dictionary) -> void:
	play_sfx("finish_beacon", 0.0)


func _on_combo_changed(_multiplier: int, trick_name: String) -> void:
	if trick_name == "front_flip" or trick_name == "back_flip" or trick_name == "cork_twist":
		play_sfx("trick_complete", 0.03)


# --- Carga de recursos WAV y configuración de bucle exacto ---

func _configure_wav_loop(stream: AudioStreamWAV) -> void:
	if stream == null:
		return
	var bytes_per_sample: int = 2 if stream.format == AudioStreamWAV.FORMAT_16_BITS else 1
	var channels: int = 2 if stream.stereo else 1
	var frame_stride: int = maxi(bytes_per_sample * channels, 1)
	var frame_count: int = int(stream.data.size() / frame_stride)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	if frame_count > 0:
		stream.loop_end = frame_count


func _load_music_wav(file_stem: String, enable_loop: bool = true) -> AudioStreamWAV:
	if _music_cache.has(file_stem):
		var cached: Variant = _music_cache[file_stem]
		if cached is AudioStreamWAV:
			var wav_cached: AudioStreamWAV = cached as AudioStreamWAV
			if enable_loop:
				_configure_wav_loop(wav_cached)
			return wav_cached

	var path: String = "%s/%s.wav" % [MUSIC_DIR, file_stem]
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path)
	if loaded is AudioStreamWAV:
		var wav: AudioStreamWAV = loaded as AudioStreamWAV
		if enable_loop:
			_configure_wav_loop(wav)
		_music_cache[file_stem] = wav
		return wav
	return null


func _load_sfx_wav(sfx_id: String, enable_loop: bool = false) -> AudioStreamWAV:
	if _sfx_cache.has(sfx_id):
		var cached: Variant = _sfx_cache[sfx_id]
		if cached is AudioStreamWAV:
			var wav_cached: AudioStreamWAV = cached as AudioStreamWAV
			if enable_loop:
				_configure_wav_loop(wav_cached)
			return wav_cached

	var path: String = "%s/%s.wav" % [SFX_DIR, sfx_id]
	if not ResourceLoader.exists(path):
		return null
	var loaded: Resource = ResourceLoader.load(path)
	if loaded is AudioStreamWAV:
		var wav: AudioStreamWAV = loaded as AudioStreamWAV
		if enable_loop:
			_configure_wav_loop(wav)
		_sfx_cache[sfx_id] = wav
		return wav
	return null


# --- Música adaptativa de 3 capas, menú y camas ambientales ---

func assign_music_stems(base_stream: AudioStream, flow_stream: AudioStream, rush_stream: AudioStream) -> void:
	if _sync_stream == null:
		return
	_sync_stream.set_sync_stream(0, base_stream)
	_sync_stream.set_sync_stream(1, flow_stream)
	_sync_stream.set_sync_stream(2, rush_stream)


func play_level_music(level_id: String) -> bool:
	var stem1: AudioStreamWAV = _load_music_wav("%s_layer1_base" % level_id, true)
	var stem2: AudioStreamWAV = _load_music_wav("%s_layer2_flow" % level_id, true)
	var stem3: AudioStreamWAV = _load_music_wav("%s_layer3_rush" % level_id, true)
	if stem1 == null or stem2 == null or stem3 == null:
		return false

	if _menu_music_player != null and _menu_music_player.playing:
		_menu_music_player.stop()

	assign_music_stems(stem1, stem2, stem3)
	update_momentum_mix(_current_momentum_pct, 0.0)

	if _music_player != null:
		if _current_music_key != level_id or not _music_player.playing:
			_music_player.stop()
			_music_player.stream = _sync_stream
			_music_player.play()
	_current_music_key = level_id

	var ambient_wav: AudioStreamWAV = _load_sfx_wav("ambient_%s" % level_id, true)
	if _ambient_bed_player != null and ambient_wav != null:
		if _ambient_bed_player.stream != ambient_wav or not _ambient_bed_player.playing:
			_ambient_bed_player.stop()
			_ambient_bed_player.stream = ambient_wav
			_ambient_bed_player.volume_db = AMBIENT_BED_VOLUME_DB
			_ambient_bed_player.play()

	var wind_wav: AudioStreamWAV = _load_sfx_wav("wind_speed_loop", true)
	if _wind_loop_player != null and wind_wav != null:
		if _wind_loop_player.stream != wind_wav or not _wind_loop_player.playing:
			_wind_loop_player.stop()
			_wind_loop_player.stream = wind_wav
			update_wind_speed(0.0)
			_wind_loop_player.play()

	return true


func play_menu_music() -> bool:
	if _music_player != null and _music_player.playing:
		_music_player.stop()
	stop_ambient()

	var menu_wav: AudioStreamWAV = _load_music_wav("menu_loop", true)
	if menu_wav == null or _menu_music_player == null:
		return false

	if _current_music_key != "menu" or not _menu_music_player.playing:
		_menu_music_player.stop()
		_menu_music_player.stream = menu_wav
		_menu_music_player.play()
	_current_music_key = "menu"
	return true


func stop_ambient() -> void:
	if _ambient_bed_player != null and _ambient_bed_player.playing:
		_ambient_bed_player.stop()
	if _wind_loop_player != null:
		if _wind_loop_player.playing:
			_wind_loop_player.stop()
		_wind_loop_player.volume_db = WIND_MIN_DB
		_wind_loop_player.pitch_scale = WIND_MIN_PITCH


func stop_level_audio() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()
	stop_ambient()
	if _current_music_key != "menu":
		_current_music_key = ""


func stop_all_audio(release_caches: bool = false) -> void:
	stop_level_audio()
	if _menu_music_player != null:
		_menu_music_player.stop()
		_menu_music_player.stream = null
	if _music_player != null:
		_music_player.stop()
		_music_player.stream = null
	if _ambient_bed_player != null:
		_ambient_bed_player.stop()
		_ambient_bed_player.stream = null
	if _wind_loop_player != null:
		_wind_loop_player.stop()
		_wind_loop_player.stream = null
	for p: AudioStreamPlayer in _sfx_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	if release_caches:
		if _sync_stream != null:
			for idx: int in range(_sync_stream.stream_count):
				_sync_stream.set_sync_stream(idx, null)
		_sfx_cache.clear()
		_music_cache.clear()
	_current_music_key = ""


func update_wind_speed(speed_px: float, max_speed_px: float = 864.0) -> void:
	if _wind_loop_player == null:
		return
	var safe_max: float = maxf(max_speed_px, 1.0)
	var ratio: float = clampf(absf(speed_px) / safe_max, 0.0, 1.0)
	_wind_loop_player.volume_db = lerpf(WIND_MIN_DB, WIND_MAX_DB, ratio)
	_wind_loop_player.pitch_scale = lerpf(WIND_MIN_PITCH, WIND_MAX_PITCH, ratio)


# --- Pool de efectos de sonido (SFX) ---

func play_sfx(sfx_id: String, pitch_variance: float = 0.04, volume_db: float = 0.0) -> bool:
	if sfx_id.is_empty() or _sfx_pool.is_empty():
		return false
	var wav: AudioStreamWAV = _load_sfx_wav(sfx_id, false)
	if wav == null:
		return false

	var chosen: AudioStreamPlayer = _acquire_sfx_player()
	if chosen == null:
		return false

	var variance: float = clampf(absf(pitch_variance), 0.0, 0.40)
	var pitch: float = 1.0 if variance <= 0.0001 else randf_range(1.0 - variance, 1.0 + variance)
	chosen.stop()
	chosen.stream = wav
	chosen.volume_db = volume_db
	chosen.pitch_scale = maxf(pitch, 0.25)
	chosen.play()
	return true


func _acquire_sfx_player() -> AudioStreamPlayer:
	var pool_len: int = _sfx_pool.size()
	if pool_len == 0:
		return null
	for offset: int in range(pool_len):
		var idx: int = (_sfx_pool_cursor + offset) % pool_len
		var candidate: AudioStreamPlayer = _sfx_pool[idx]
		if is_instance_valid(candidate) and not candidate.playing:
			_sfx_pool_cursor = (idx + 1) % pool_len
			return candidate
	var fallback: AudioStreamPlayer = _sfx_pool[_sfx_pool_cursor]
	_sfx_pool_cursor = (_sfx_pool_cursor + 1) % pool_len
	return fallback


# --- Consultas, mezcla de momentum, filtro paso-bajo y volúmenes ---

func get_music_player() -> AudioStreamPlayer:
	return _music_player


func get_menu_music_player() -> AudioStreamPlayer:
	return _menu_music_player


func get_ambient_bed_player() -> AudioStreamPlayer:
	return _ambient_bed_player


func get_wind_loop_player() -> AudioStreamPlayer:
	return _wind_loop_player


func get_sfx_pool() -> Array[AudioStreamPlayer]:
	var copy: Array[AudioStreamPlayer] = []
	for p: AudioStreamPlayer in _sfx_pool:
		copy.append(p)
	return copy


func get_sfx_pool_size() -> int:
	return _sfx_pool.size()


func get_current_music_key() -> String:
	return _current_music_key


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
