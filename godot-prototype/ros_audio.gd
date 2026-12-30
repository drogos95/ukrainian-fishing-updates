extends Node
# The packed sounds are compressed, imported Vorbis streams. No decoding
# of optional downloaded WAV content or streaming work while off the river.
var water: AudioStreamPlayer
var rain: AudioStreamPlayer
var wet := 0.0
var gain := 0.0

func _voice(path: String) -> AudioStreamPlayer:
	var voice := AudioStreamPlayer.new()
	var source: AudioStreamOggVorbis = load(path)
	source.loop = true
	voice.stream = source
	add_child(voice)
	return voice

func _level(voice: AudioStreamPlayer, amount: float) -> void:
	if amount<0.001:
		if voice.playing:
			voice.stop()
		return
	voice.volume_db = linear_to_db(amount)
	if not voice.playing:
		voice.play()

func mix_scene(delta: float, percent: float, rain_fraction: float) -> void:
	if percent<=0.0:
		silence()
		return
	if not is_instance_valid(water):
		water = _voice("res://river_audio/water.ogg")
		rain = _voice("res://river_audio/rain.ogg")
	var dt := clampf(delta,0.0,0.1)
	wet = move_toward(wet,clampf(rain_fraction,0,1),dt*0.64)
	gain = move_toward(gain,percent*0.01,dt*1.6)
	_level(water,gain*(0.69-0.32*wet))
	_level(rain,gain*wet*0.74)

func silence() -> void:
	if gain==0.0:
		return
	gain = 0.0
	wet = 0.0
	water.stop()
	rain.stop()
