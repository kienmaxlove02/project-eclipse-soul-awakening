extends Node

const RATE := 22050
const VOICES := 6
const CLIP_SPECS := {
	&"click": [0.065, 1250.0, 720.0, 0.0, 0.0],
	&"attack": [0.18, 620.0, 95.0, 0.78, 0.0],
	&"hit": [0.12, 180.0, 42.0, 0.35, 0.0],
	&"skill": [0.26, 280.0, 930.0, 0.08, 2.01],
	&"ultimate": [0.40, 145.0, 1100.0, 0.15, 1.5],
	&"heal": [0.32, 720.0, 780.0, 0.0, 1.5],
	&"victory": [0.45, 520.0, 524.0, 0.0, 1.25],
	&"defeat": [0.44, 245.0, 94.0, 0.0, 1.19],
	&"summon": [0.34, 430.0, 660.0, 0.0, 2.5],
	&"ssr": [0.45, 660.0, 990.0, 0.0, 2.0],
}

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _clips: Dictionary[StringName, AudioStreamWAV] = {}


func _ready() -> void:
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_players.append(player)


func _get_clip(key: StringName) -> AudioStreamWAV:
	if _clips.has(key):
		return _clips[key]
	if not CLIP_SPECS.has(key):
		return null
	var spec: Array = CLIP_SPECS[key]
	var clip := _render(spec[0], spec[1], spec[2], spec[3], spec[4])
	_clips[key] = clip
	return clip


func _render(seconds: float, start_hz: float, end_hz: float, noise_mix: float = 0.0,
		harmony: float = 0.0) -> AudioStreamWAV:
	var count := roundi(seconds * RATE)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = count
	var phase := 0.0
	var noise := 0.0
	for i in count:
		var t := float(i) / (count - 1)
		phase += TAU * lerpf(start_hz, end_hz, t) / RATE
		var tone := sin(phase)
		if harmony > 0.0:
			tone = 0.55 * tone + 0.3 * sin(phase * harmony) + 0.15 * sin(phase * 3.0)
		if noise_mix > 0.0:
			noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.65 - 0.55 * t)
			tone = lerpf(tone, noise, noise_mix)
		var envelope := smoothstep(0.0, 0.006, t * seconds) * (1.0 - smoothstep(0.0, 1.0, t))
		# Leave headroom even if all six voices peak together.
		pcm.encode_s16(i * 2, roundi(tone * envelope * 5400.0))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	clip.data = pcm
	return clip


func _play(key: StringName) -> void:
	if muted:
		return
	var clip := _get_clip(key)
	if clip == null:
		return
	for player in _players:
		if not player.playing:
			player.stream = clip
			player.play()
			return


func set_muted(val: bool) -> void:
	muted = val
	for player in _players:
		player.volume_db = -80.0 if muted else 0.0


func play_click() -> void:
	_play(&"click")


func play_attack() -> void:
	_play(&"attack")


func play_hit() -> void:
	_play(&"hit")


func play_skill(is_ultimate: bool = false) -> void:
	_play(&"ultimate" if is_ultimate else &"skill")


func play_heal() -> void:
	_play(&"heal")


func play_victory() -> void:
	_play(&"victory")


func play_defeat() -> void:
	_play(&"defeat")


func play_summon(is_ssr: bool = false) -> void:
	_play(&"ssr" if is_ssr else &"summon")
