extends Node
## Sound for defenses. The battle announces what happened (battle.cue) and this plays a short baked
## clip for it. The bank is synthesized by tools/defense_audio/bake_sounds.gd.

const Bank = preload("res://scripts/battle/sound_bank.gd")
const BANK_PATH := "res://assets/audio/defense.res"
const VOICES := 8
## cue: [clip, volume, pitch, seconds before the same cue may sound again]. Busy fights raise
## dozens of cues a second; the gap keeps them from stacking into noise.
const CUES := {
	"deploy": ["deploy", 0.8, 1.0, 0.05],
	"move": ["move", 0.7, 1.0, 0.05],
	"upgrade": ["upgrade", 0.7, 1.0, 0.05],
	"capstone": ["upgrade", 0.9, 1.26, 0.05],
	"active": ["active", 0.8, 1.0, 0.1],
	"draft": ["draft", 0.75, 1.0, 0.5],
	"card": ["card", 0.7, 1.0, 0.05],
	"wave": ["wave", 0.75, 1.0, 0.3],
	"wave_elite": ["alert", 0.7, 1.0, 0.3],
	"wave_boss": ["alert", 0.85, 0.8, 0.3],
	"boss_enter": ["boss", 1.0, 1.0, 1.0],
	"boss_windup": ["windup", 0.85, 1.0, 0.4],
	"stomp": ["stomp", 1.0, 1.0, 0.2],
	"daze": ["daze", 0.55, 1.0, 0.3],
	"leak": ["leak", 0.9, 1.0, 0.15],
	"kill": ["kill", 0.3, 1.0, 0.09],
	"elite_kill": ["elite_kill", 0.8, 1.0, 0.1],
	"boss_kill": ["boss_kill", 1.0, 1.0, 0.5],
	"reaction_blast": ["react_blast", 0.7, 1.0, 0.14],
	"reaction_shards": ["react_blast", 0.6, 1.3, 0.14],
	"reaction_field": ["react_blast", 0.6, 0.8, 0.14],
	"reaction_stun": ["react_zap", 0.65, 1.0, 0.14],
	"reaction_arc": ["react_zap", 0.65, 1.2, 0.14],
	"reaction_etch": ["react_zap", 0.6, 0.85, 0.14],
	"reaction_corrode": ["react_chem", 0.65, 1.0, 0.14],
	"reaction_mark_area": ["react_chem", 0.6, 1.2, 0.14],
	"reaction_vitrify": ["react_chem", 0.65, 0.8, 0.14],
	"reaction_slow_area": ["react_chem", 0.6, 0.9, 0.14],
	"level_up": ["level", 0.6, 1.0, 0.25],
	"evolve": ["evolve", 0.85, 1.0, 0.5],
	"wave_clear": ["clear", 0.6, 1.0, 0.3],
	"victory": ["victory", 0.9, 1.0, 1.0],
	"defeat": ["defeat", 0.9, 1.0, 1.0],
}

var bank: Bank
var voices: Array[AudioStreamPlayer] = []
var rng := RandomNumberGenerator.new()
var _last := {}
var _unregistered: Array = []


func _ready() -> void:
	# Headless test runs have no mixer worth feeding. The clips load in the background: the first
	# seconds of a defense are placement, and nothing waits for them.
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(BANK_PATH) or ResourceLoader.load_threaded_request(BANK_PATH) != OK:
		set_process(false)
		return
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		voices.append(p)


## The browser mixes registered samples without a round trip per play. One clip a frame keeps the
## opening of a defense smooth.
func _process(_delta: float) -> void:
	if bank == null:
		if ResourceLoader.load_threaded_get_status(BANK_PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		bank = ResourceLoader.load_threaded_get(BANK_PATH) as Bank
		if bank != null:
			rng.state = bank.playback_rng_state
			if OS.has_feature("web"):
				_unregistered = bank.clips.values()
	if _unregistered.is_empty():
		set_process(false)
		return
	var clip: AudioStreamWAV = _unregistered.pop_back()
	if not AudioServer.is_stream_registered_as_sample(clip):
		AudioServer.register_stream_as_sample(clip)
	if _unregistered.is_empty():
		set_process(false)


func play(cue: String) -> void:
	if bank == null or not CUES.has(cue) or not Game.defense_sound():
		return
	var c: Array = CUES[cue]
	var now := Time.get_ticks_msec()
	if now - int(_last.get(cue, -100000)) < int(float(c[3]) * 1000.0):
		return
	_last[cue] = now
	var voice: AudioStreamPlayer = voices[0]
	for v in voices:
		if not v.playing:
			voice = v
			break
	voice.stream = bank.clips[c[0]]
	voice.volume_db = linear_to_db(float(c[1])) - 8.0
	voice.pitch_scale = float(c[2]) * rng.randf_range(0.97, 1.03)
	voice.play()


func set_paused(paused: bool) -> void:
	for v in voices:
		v.stream_paused = paused
