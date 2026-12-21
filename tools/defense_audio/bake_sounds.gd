extends SceneTree
## Regenerate the defense sound bank with godot --headless --script tools/defense_audio/bake_sounds.gd.
## Every cue is a short synthesized clip; scripts/battle/defense_sfx.gd maps battle cues onto them.
const Bank = preload("res://scripts/battle/sound_bank.gd")
const RATE := 16000
const LOW_RATE := 11025
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	var bank := Bank.new()
	var c := bank.clips
	rng.seed = 11
	c["deploy"] = _clip(0.20, func(t, d): return (sin(TAU * 96.0 * t) * 0.6 * exp(-28.0 * t) + sin(TAU * (420.0 + 900.0 * t) * t) * 0.22 * _env(t, d, 0.02, 1.4)))
	c["move"] = _clip(0.22, func(t, d): return (_noise() * 0.16 * sin(PI * t / d) + sin(TAU * (300.0 if t < 0.1 else 450.0) * t) * 0.24) * _env(t, d, 0.01, 1.2))
	c["upgrade"] = _clip(0.24, func(t, d): return _tone(t, [523.0, 659.0, 784.0][mini(2, int(t / 0.07))], 0.3) * _env(t, d, 0.004, 1.1))
	c["active"] = _clip(0.34, func(t, d): return (sin(TAU * (180.0 + 1400.0 * t * t / d) * t) * 0.3 + _sq(t, 90.0 + 300.0 * t) * 0.08) * _env(t, d, 0.03, 0.9))
	c["draft"] = _clip(0.46, func(t, d): return _tone(t, [784.0, 988.0, 1319.0][mini(2, int(t / 0.11))], 0.24) * _env(fmod(t, 0.11) if t < 0.33 else t - 0.22, 0.24, 0.004, 1.6))
	c["card"] = _clip(0.14, func(t, d): return _tone(t, 880.0, 0.3) * _env(t, d, 0.002, 2.2))
	c["wave"] = _clip(0.38, func(t, d): return (_sq(t, 110.0) * 0.14 + sin(TAU * 165.0 * t) * 0.3 + sin(TAU * 220.0 * t) * 0.14) * _env(t, d, 0.03, 0.8), LOW_RATE)
	c["alert"] = _clip(0.42, func(t, d): return _tone(t, 392.0 if fmod(t, 0.21) < 0.105 else 311.0, 0.3) * _env(fmod(t, 0.21), 0.21, 0.006, 0.7))
	c["boss"] = _clip(0.78, func(t, d): return (sin(TAU * (58.0 - 16.0 * t) * t) * 0.62 + _sq(t, 41.0) * 0.12 + _noise() * 0.12 * exp(-7.0 * t)) * _env(t, d, 0.05, 0.9), LOW_RATE)
	c["leak"] = _clip(0.30, func(t, d): return (_sq(t, lerpf(190.0, 70.0, t / d)) * 0.3 + _noise() * 0.2 * exp(-14.0 * t)) * _env(t, d, 0.003, 1.3), LOW_RATE)
	c["kill"] = _clip(0.07, func(t, d): return (sin(TAU * (700.0 - 3800.0 * t) * t) * 0.3 + _noise() * 0.14) * _env(t, d, 0.001, 2.4))
	c["elite_kill"] = _clip(0.30, func(t, d): return (_noise() * 0.3 * exp(-18.0 * t) + _tone(t, 659.0 if t < 0.1 else 988.0, 0.26)) * _env(t, d, 0.002, 1.3))
	c["boss_kill"] = _clip(0.85, func(t, d): return (sin(TAU * (90.0 - 50.0 * t / d) * t) * 0.55 * exp(-3.0 * t) + _noise() * 0.34 * exp(-5.0 * t) + _tone(t, [392.0, 523.0, 784.0][mini(2, int(t / 0.16))], 0.16)) * _env(t, d, 0.002, 1.0))
	c["react_blast"] = _clip(0.26, func(t, d): return (sin(TAU * (130.0 - 260.0 * t) * t) * 0.5 + _noise() * 0.3 * exp(-16.0 * t)) * _env(t, d, 0.002, 1.5))
	c["react_zap"] = _clip(0.20, func(t, d): return (_sq(t, lerpf(1300.0, 240.0, pow(t / d, 0.5))) * 0.2 + _noise() * 0.22 * (0.5 + 0.5 * _sq(t, 130.0))) * _env(t, d, 0.001, 1.8))
	c["react_chem"] = _clip(0.28, func(t, d): return (_noise() * 0.22 * (0.4 + 0.6 * absf(sin(TAU * 26.0 * t))) + sin(TAU * (260.0 + 520.0 * t) * t) * 0.16) * _env(t, d, 0.02, 1.3))
	c["level"] = _clip(0.26, func(t, d): return _tone(t, 659.0 if t < 0.09 else 880.0, 0.28) * _env(t, d, 0.004, 1.2))
	c["evolve"] = _clip(0.62, func(t, d): return _tone(t, [523.0, 659.0, 784.0, 1047.0, 1319.0][mini(4, int(t / 0.09))], 0.26) * _env(t, d, 0.005, 0.8))
	c["daze"] = _clip(0.22, func(t, d): return sin(TAU * (520.0 + 90.0 * sin(TAU * 17.0 * t)) * t) * 0.24 * _env(t, d, 0.01, 1.2))
	c["stomp"] = _clip(0.42, func(t, d): return (sin(TAU * (74.0 - 60.0 * t) * t) * 0.8 * exp(-8.0 * t) + _noise() * 0.4 * exp(-22.0 * t)) * _env(t, d, 0.002, 1.0), LOW_RATE)
	c["windup"] = _clip(0.50, func(t, d): return (_sq(t, 55.0 + 70.0 * t / d) * 0.16 + sin(TAU * (80.0 + 120.0 * t) * t) * 0.3) * _env(d - t, d, 0.04, 0.5) * minf(1.0, t / 0.05), LOW_RATE)
	c["clear"] = _clip(0.30, func(t, d): return _tone(t, 587.0 if t < 0.1 else 784.0, 0.24) * _env(t, d, 0.004, 1.3))
	c["victory"] = _clip(1.00, func(t, d): return _tone(t, [523.0, 659.0, 784.0, 1047.0][mini(3, int(t / 0.15))], 0.28) * _env(t, d, 0.006, 0.7))
	c["defeat"] = _clip(0.90, func(t, d): return (_tone(t, [392.0, 330.0, 262.0][mini(2, int(t / 0.22))], 0.26) + sin(TAU * 65.0 * t) * 0.2) * _env(t, d, 0.01, 0.8), LOW_RATE)
	bank.playback_rng_state = rng.state
	var err := ResourceSaver.save(bank, "res://assets/audio/defense.res", ResourceSaver.FLAG_COMPRESS)
	var seconds := 0.0
	for clip: AudioStreamWAV in c.values():
		seconds += clip.get_length()
	print("Baked %d defense cues, %.1f s" % [c.size(), seconds])
	quit(0 if err == OK else 1)


## A soft tone with one overtone, so chimes don't sound like bare test tones.
static func _tone(t: float, freq: float, level: float) -> float:
	return (sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t)) * level


func _clip(duration: float, wave: Callable, rate := RATE) -> AudioStreamWAV:
	var n := int(duration * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		data.encode_s16(i * 2, int(clampf(float(wave.call(t, duration)), -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.stereo = false
	s.data = data
	return s


static func _env(t: float, d: float, attack: float, curve: float) -> float:
	if t < attack:
		return t / attack
	return pow(maxf(0.0, 1.0 - (t - attack) / maxf(0.001, d - attack)), curve)


static func _sq(t: float, freq: float) -> float:
	return 1.0 if fmod(t * freq, 1.0) < 0.5 else -1.0


func _noise() -> float:
	return rng.randf_range(-1.0, 1.0)
