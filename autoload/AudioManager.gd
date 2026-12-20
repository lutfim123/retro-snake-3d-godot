extends Node
## AudioManager.gd
## Autoload synthesizer audio chiptune & arcade 100% prosedural berbasis PCM 16-bit (AudioStreamWAV).
## Tidak membutuhkan file .wav/.ogg eksternal sehingga bebas risiko missing asset.

const SAMPLE_RATE: int = 22050
const SFX_POOL_SIZE: int = 8

enum WaveType {
	SQUARE,
	TRIANGLE,
	SAWTOOTH,
	SINE,
	NOISE
}

var _sfx_players: Array[AudioStreamPlayer] = []
var _next_player_idx: int = 0
var _bgm_player: AudioStreamPlayer

var _streams: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_create_audio_players()
	_prebuild_all_waveforms()
	_start_bgm_if_enabled()


func play_click() -> void:
	_play_cached("click", -6.0)


func play_eat_apple() -> void:
	_play_cached("eat_apple", -4.5)


func play_mouse_spawn() -> void:
	_play_cached("mouse_spawn", -5.5)


func play_mouse_fanfare() -> void:
	_play_cached("mouse_fanfare", -3.5)


func play_mouse_escape() -> void:
	_play_cached("mouse_escape", -6.5)


func play_locked_buzz() -> void:
	_play_cached("locked_buzz", -3.5)


func play_level_up_jingle() -> void:
	_play_cached("level_up", -3.0)


func play_crash_gameover() -> void:
	_play_cached("crash", -2.5)


func play_coin_pickup() -> void:
	_play_cached("coin_pickup", -4.5)


func play_reel_stop() -> void:
	_play_cached("reel_stop", -3.5)


func play_jackpot_bell() -> void:
	_play_cached("jackpot_bell", -2.5)


func play_bet_lost() -> void:
	_play_cached("bet_lost", -3.0)


func play_coin_flip() -> void:
	_play_cached("coin_flip", -4.5)


func play_gacha_crank() -> void:
	_play_cached("gacha_crank", -4.0)


func play_capsule_reveal(rarity_tier: int) -> void:
	if rarity_tier >= 3:
		_play_cached("jackpot_bell", -2.0)
	elif rarity_tier == 2:
		_play_cached("level_up", -2.5)
	else:
		_play_cached("mouse_fanfare", -4.0)


func set_bgm_paused(paused: bool) -> void:
	if _bgm_player != null:
		_bgm_player.stream_paused = paused


func is_bgm_muted() -> bool:
	return bool(SaveManager.data.get("settings", {}).get("bgm_muted", false))


func toggle_bgm() -> bool:
	var next_bgm_mute: bool = not is_bgm_muted()
	SaveManager.data["settings"]["bgm_muted"] = next_bgm_mute
	SaveManager.save_game()
	if _bgm_player != null:
		if next_bgm_mute:
			_bgm_player.stop()
		else:
			if _streams.has("bgm_loop"):
				_bgm_player.stream = _streams["bgm_loop"] as AudioStreamWAV
			_bgm_player.play()
	return next_bgm_mute


func _create_audio_players() -> void:
	for i in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.name = "SFXPlayer_%d" % i
		player.bus = "Master"
		add_child(player)
		_sfx_players.append(player)

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMChiptunePlayer"
	_bgm_player.bus = "Master"
	_bgm_player.volume_db = -18.5
	add_child(_bgm_player)


func _play_cached(key: String, vol_db: float = -4.0) -> void:
	if GameManager.is_muted():
		return
	if not _streams.has(key):
		return

	var player := _sfx_players[_next_player_idx]
	_next_player_idx = (_next_player_idx + 1) % SFX_POOL_SIZE
	player.stream = _streams[key] as AudioStreamWAV
	player.volume_db = vol_db
	player.pitch_scale = _rng.randf_range(0.98, 1.02) if key == "eat_apple" else 1.0
	player.play()


func _prebuild_all_waveforms() -> void:
	# 1. Navigasi Klik UI (Square 880 Hz, 40ms)
	_streams["click"] = _synth_sequence([
		{"freq_start": 880.0, "freq_end": 920.0, "dur": 0.04, "wave": WaveType.SQUARE, "vol": 0.45}
	])

	# 2. Makan Apel (Dua nada Square naik cepat 523 Hz -> 784 Hz, 90ms)
	_streams["eat_apple"] = _synth_sequence([
		{"freq_start": 523.25, "freq_end": 540.0, "dur": 0.042, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 783.99, "freq_end": 830.0, "dur": 0.052, "wave": WaveType.SQUARE, "vol": 0.58}
	])

	# 3. Kemunculan Tikus Langka (Cicit pendek naik-turun)
	_streams["mouse_spawn"] = _synth_sequence([
		{"freq_start": 1350.0, "freq_end": 1820.0, "dur": 0.055, "wave": WaveType.TRIANGLE, "vol": 0.55},
		{"freq_start": 1480.0, "freq_end": 1960.0, "dur": 0.065, "wave": WaveType.TRIANGLE, "vol": 0.55}
	])

	# 4. Tangkap Tikus Langka (Arpeggio 4 nada C5 - E5 - G5 - C6, 280ms)
	_streams["mouse_fanfare"] = _synth_sequence([
		{"freq_start": 523.25, "freq_end": 523.25, "dur": 0.06, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 659.25, "freq_end": 659.25, "dur": 0.06, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 783.99, "freq_end": 783.99, "dur": 0.06, "wave": WaveType.SQUARE, "vol": 0.58},
		{"freq_start": 1046.50, "freq_end": 1060.0, "dur": 0.11, "wave": WaveType.SQUARE, "vol": 0.62}
	])

	# 5. Tikus Kabur Poof (Desis turun lembut)
	_streams["mouse_escape"] = _synth_sequence([
		{"freq_start": 420.0, "freq_end": 135.0, "dur": 0.16, "wave": WaveType.TRIANGLE, "vol": 0.45, "noise_mix": 0.45}
	])

	# 6. Level Terkunci Buzz (Sawtooth rendah kasar 130 Hz -> 110 Hz, 180ms)
	_streams["locked_buzz"] = _synth_sequence([
		{"freq_start": 132.0, "freq_end": 124.0, "dur": 0.08, "wave": WaveType.SAWTOOTH, "vol": 0.65},
		{"freq_start": 115.0, "freq_end": 104.0, "dur": 0.10, "wave": WaveType.SAWTOOTH, "vol": 0.65}
	])

	# 7. Level Up Jingle (6 nada kemenangan naik, ~450ms)
	_streams["level_up"] = _synth_sequence([
		{"freq_start": 523.25, "freq_end": 523.25, "dur": 0.065, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 659.25, "freq_end": 659.25, "dur": 0.065, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 783.99, "freq_end": 783.99, "dur": 0.065, "wave": WaveType.SQUARE, "vol": 0.58},
		{"freq_start": 1046.50, "freq_end": 1046.50, "dur": 0.085, "wave": WaveType.SQUARE, "vol": 0.60},
		{"freq_start": 783.99, "freq_end": 783.99, "dur": 0.055, "wave": WaveType.SQUARE, "vol": 0.52},
		{"freq_start": 1046.50, "freq_end": 1052.0, "dur": 0.145, "wave": WaveType.SQUARE, "vol": 0.64}
	])

	# 8. Crash Game Over (Sweep turun 320 Hz -> 65 Hz + white noise, 380ms)
	_streams["crash"] = _synth_sequence([
		{"freq_start": 320.0, "freq_end": 65.0, "dur": 0.38, "wave": WaveType.SAWTOOTH, "vol": 0.68, "noise_mix": 0.28}
	])

	# 8b. SFX Kasino & Ekonomi Bagian 3
	# Denting koin metalik tinggi ganda (1200 Hz -> 1600 Hz, 70ms)
	_streams["coin_pickup"] = _synth_sequence([
		{"freq_start": 1200.0, "freq_end": 1240.0, "dur": 0.032, "wave": WaveType.SINE, "vol": 0.60},
		{"freq_start": 1600.0, "freq_end": 1680.0, "dur": 0.045, "wave": WaveType.SINE, "vol": 0.65}
	])

	# Bunyi mekanis roda slot berhenti (clunk 180 Hz, 45ms)
	_streams["reel_stop"] = _synth_sequence([
		{"freq_start": 185.0, "freq_end": 92.0, "dur": 0.046, "wave": WaveType.SQUARE, "vol": 0.65, "noise_mix": 0.22}
	])

	# Rentetan lonceng arpeggio Jackpot meriah (650ms)
	_streams["jackpot_bell"] = _synth_sequence([
		{"freq_start": 1046.50, "freq_end": 1046.50, "dur": 0.075, "wave": WaveType.SQUARE, "vol": 0.56},
		{"freq_start": 1318.51, "freq_end": 1318.51, "dur": 0.075, "wave": WaveType.SQUARE, "vol": 0.58},
		{"freq_start": 1567.98, "freq_end": 1567.98, "dur": 0.075, "wave": WaveType.SQUARE, "vol": 0.60},
		{"freq_start": 2093.00, "freq_end": 2093.00, "dur": 0.095, "wave": WaveType.SQUARE, "vol": 0.64},
		{"freq_start": 1567.98, "freq_end": 1567.98, "dur": 0.070, "wave": WaveType.SQUARE, "vol": 0.58},
		{"freq_start": 2093.00, "freq_end": 2093.00, "dur": 0.095, "wave": WaveType.SQUARE, "vol": 0.65},
		{"freq_start": 2637.02, "freq_end": 2660.00, "dur": 0.165, "wave": WaveType.SQUARE, "vol": 0.68}
	])

	# Taruhan kalah / hangus (nada turun wah-wah minor, 350ms)
	_streams["bet_lost"] = _synth_sequence([
		{"freq_start": 392.0, "freq_end": 370.0, "dur": 0.09, "wave": WaveType.SAWTOOTH, "vol": 0.55},
		{"freq_start": 349.23, "freq_end": 330.0, "dur": 0.09, "wave": WaveType.SAWTOOTH, "vol": 0.55},
		{"freq_start": 311.13, "freq_end": 220.0, "dur": 0.17, "wave": WaveType.SAWTOOTH, "vol": 0.60}
	])

	# Lempar koin ke udara (zing metalik)
	_streams["coin_flip"] = _synth_sequence([
		{"freq_start": 880.0, "freq_end": 1760.0, "dur": 0.06, "wave": WaveType.TRIANGLE, "vol": 0.55}
	])

	# Putaran engkol mekanis Mesin Gacha 3D
	_streams["gacha_crank"] = _synth_sequence([
		{"freq_start": 210.0, "freq_end": 260.0, "dur": 0.07, "wave": WaveType.SQUARE, "vol": 0.50},
		{"freq_start": 160.0, "freq_end": 160.0, "dur": 0.03, "wave": WaveType.NOISE, "vol": 0.25},
		{"freq_start": 280.0, "freq_end": 350.0, "dur": 0.08, "wave": WaveType.SQUARE, "vol": 0.55},
		{"freq_start": 160.0, "freq_end": 160.0, "dur": 0.03, "wave": WaveType.NOISE, "vol": 0.25},
		{"freq_start": 360.0, "freq_end": 460.0, "dur": 0.10, "wave": WaveType.SQUARE, "vol": 0.58}
	])

	# 9. BGM Loop Retro Bassline lembut (16 ketukan @ 0.20s = 3.2s loop)
	var bgm_notes: Array[float] = [
		110.0, 0.0, 110.0, 130.81,
		146.83, 0.0, 130.81, 164.81,
		110.0, 0.0, 110.0, 130.81,
		164.81, 146.83, 130.81, 98.00
	]
	var bgm_steps: Array[Dictionary] = []
	for hz: float in bgm_notes:
		if hz <= 1.0:
			bgm_steps.append({"freq_start": 100.0, "freq_end": 100.0, "dur": 0.20, "wave": WaveType.TRIANGLE, "vol": 0.0})
		else:
			bgm_steps.append({"freq_start": hz, "freq_end": hz, "dur": 0.20, "wave": WaveType.TRIANGLE, "vol": 0.36})
	_streams["bgm_loop"] = _synth_sequence(bgm_steps, true)


func _start_bgm_if_enabled() -> void:
	if _bgm_player == null or not _streams.has("bgm_loop"):
		return
	var bgm_muted := bool(SaveManager.data.get("settings", {}).get("bgm_muted", false))
	_bgm_player.stream = _streams["bgm_loop"] as AudioStreamWAV
	if not bgm_muted:
		_bgm_player.play()


func _synth_sequence(segments_cfg: Array, loop_enabled: bool = false) -> AudioStreamWAV:
	var total_samples: int = 0
	for seg_var in segments_cfg:
		var seg: Dictionary = seg_var
		total_samples += maxi(1, int(round(float(seg.get("dur", 0.05)) * float(SAMPLE_RATE))))

	var pcm_bytes := PackedByteArray()
	pcm_bytes.resize((total_samples + 4) * 2)

	var write_index: int = 0
	var phase: float = 0.0

	for seg_var in segments_cfg:
		var seg: Dictionary = seg_var
		var dur := float(seg.get("dur", 0.05))
		var seg_samples := maxi(1, int(round(dur * float(SAMPLE_RATE))))
		var f_start := float(seg.get("freq_start", 440.0))
		var f_end := float(seg.get("freq_end", f_start))
		var wave := int(seg.get("wave", WaveType.SQUARE))
		var amp := float(seg.get("vol", 0.5))
		var noise_mix := float(seg.get("noise_mix", 0.0))

		var attack_samples: int = mini(int(0.004 * float(SAMPLE_RATE)), int(floor(float(seg_samples) * 0.25)))
		var release_samples: int = mini(int(0.014 * float(SAMPLE_RATE)), int(floor(float(seg_samples) / 3.0)))

		for i in range(seg_samples):
			var t := float(i) / float(maxi(1, seg_samples - 1))
			var freq := lerpf(f_start, f_end, t)
			phase = fmod(phase + (freq / float(SAMPLE_RATE)), 1.0)

			var raw := _sample_waveform(wave, phase)
			if noise_mix > 0.001:
				var n := _rng.randf_range(-1.0, 1.0)
				raw = lerpf(raw, n, noise_mix)

			# Envelope lembut agar bebas bunyi klik/popping di ujung nada
			var env := 1.0
			if attack_samples > 0 and i < attack_samples:
				env = float(i) / float(attack_samples)
			elif release_samples > 0 and i > (seg_samples - release_samples):
				env = float(seg_samples - i) / float(release_samples)

			var sample_val := clampf(raw * amp * env, -1.0, 1.0)
			var int_pcm := clampi(int(round(sample_val * 32767.0)), -32768, 32767)
			pcm_bytes.encode_s16(write_index * 2, int_pcm)
			write_index += 1

	# Guard tail samples (mencegah out-of-bounds cubic interpolation pada resampler AudioTrack ARM64 Android)
	for pad_i in range(4):
		pcm_bytes.encode_s16((write_index + pad_i) * 2, 0)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = pcm_bytes
	if loop_enabled:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = maxi(1, total_samples - 1)
	return stream


func _sample_waveform(wave: int, phase: float) -> float:
	match wave:
		WaveType.SQUARE:
			# Duty cycle 50% klasik chiptune
			return 0.85 if phase < 0.5 else -0.85
		WaveType.TRIANGLE:
			return 1.0 - 4.0 * absf(phase - 0.5)
		WaveType.SAWTOOTH:
			return (2.0 * phase) - 1.0
		WaveType.SINE:
			return sin(phase * TAU)
		WaveType.NOISE:
			return _rng.randf_range(-1.0, 1.0)
	return 0.0
