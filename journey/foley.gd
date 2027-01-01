class_name FoleyAudio
extends Node

## Layers of filtered air, cloth and short, damped impacts routed across
## Godot AudioServer buses (SFX, UI, Ambience) with AudioStreamRandomizer clips.
const RATE := 22050
const BUS_SFX := &"SFX"
const BUS_UI := &"UI"
const BUS_AMBIENCE := &"Ambience"
const BUS_MUSIC := &"Music"
const UI_EVENTS := ["tap", "dress"]
const AMBIENCE_EVENTS := ["car"]
# Trimmed one-shots wrapped in AudioStreamRandomizer for clip/pitch variety.
const CLIPS := {
	"dig":[preload("res://art/foley/dig.wav")],
	"ice":[preload("res://art/foley/ice.wav")],
	"mud":[preload("res://art/foley/mud.wav")],
	"ring":[preload("res://art/foley/peg.wav")],
	"fetch":[preload("res://art/foley/ball.wav")],
	"bark":[preload("res://art/foley/woof.wav"),preload("res://art/foley/ruff.wav"),preload("res://art/foley/yip.wav")],
	"dog":[preload("res://art/foley/playmate.wav")],
	"sheep":[preload("res://art/foley/sheep.wav")],
	"truck":[preload("res://art/foley/truck.wav")],
	"car":[preload("res://art/foley/car.wav")],
	"bike":[preload("res://art/foley/bell.wav")]
}
# Real time also limits incidental sounds during quick play and retries.
const QUIET_MS := {"truck":9000,"car":35000,"scooter":6500,"bike":8500,"dog":6500,"sheep":5000}
const EFFECTS := {
	"pickup": [[0,68,0.17,0.46,300],[35,106,0.14,0.35,660]],
	"power":  [[0,161,0.08,0.86,0],[24,92,0.39,0.26,0],[5,110,0.22,0.68,109]],
	"rock":   [[0,184,0.39,0.64,108],[47,143,0.59,0.43,157],[119,136,0.44,0.25,220],[164,90,0.41,0.20,146]],
	"tunnel": [[0,237,0.08,0.65,0],[8,100,0.11,0.58,183],[85,107,0.08,0.28,175],[146,92,0.11,0.18,166]],
	"pen":    [[0,116,0.28,0.42,155],[55,124,0.22,0.44,235],[87,65,0.56,0.31,525]],
	"scooter":[[0,415,0.09,0.45,0],[63,43,0.31,0.12,258],[152,47,0.29,0.12,250],[296,39,0.24,0.1,227]],
	"tap":    [[0,48,0.25,0.29,360]],
	"jump":   [[0,68,0.24,0.36,135],[13,145,0.11,0.38,0]],
	"land":   [[0,93,0.10,0.38,125],[26,76,0.18,0.24,142]],
	"hoop":   [[0,196,0.44,0.31,0],[105,80,0.59,0.14,430]],
	"win":    [[0,135,0.11,0.72,0],[17,93,0.22,0.30,155],[156,179,0.10,0.65,0],[182,96,0.20,0.23,155]],
	"travel": [[0,410,0.045,0.82,0],[284,98,0.12,0.35,88]],
	"dress":  [[0,115,0.61,0.24,0],[72,103,0.41,0.29,0]]
}

var enabled := true:
	set(value):
		enabled = value
		_sync_bus_mute()
		if not enabled:
			for voice in _voices:
				voice.stop()

var music_enabled := false:
	set(value):
		music_enabled = value
		var idx := AudioServer.get_bus_index(BUS_MUSIC)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, not music_enabled)
		if not music_enabled and _bgm:
			_bgm.stop()
		elif music_enabled and not _mood.is_empty():
			set_place(_mood)

var _voices: Array[AudioStreamPlayer] = []
var _bgm: AudioStreamPlayer
var _bgm_loops: Dictionary[String, AudioStreamWAV] = {}
var _mood := ""
var _samples: Dictionary[String, AudioStreamWAV] = {}
var _randomizers: Dictionary[String, AudioStreamRandomizer] = {}
var _next := 0
var _last := {}

func _ready() -> void:
	_build_randomizers()
	_sync_bus_mute()
	# Allow a paw landing to overlap a pickup, with a fixed voice budget.
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -11.0
		voice.bus = _resolved_bus(BUS_SFX)
		add_child(voice)
		_voices.append(voice)
	_bgm = AudioStreamPlayer.new()
	_bgm.volume_db = -19.0
	_bgm.bus = _resolved_bus(BUS_MUSIC)
	add_child(_bgm)

## Cozy procedural regional acoustic loops (warm acoustic guitar/kalimba for PNW,
## gentle marimba/nylon pluck for México, crystalline chimes for Cascade Pass).
func set_place(place: String) -> void:
	var mood := "pnw"
	if place == "home":
		mood = "home"
	elif place == "snow":
		mood = "snow"
	elif place in ["xochimilco","coyoacan","san_angel","museo","ajusco","marquesa"]:
		mood = "mexico"
	if mood == _mood and _bgm and _bgm.playing:
		return
	_mood = mood
	if not music_enabled or not is_node_ready() or _bgm == null:
		return
	if not _bgm_loops.has(mood):
		_bgm_loops[mood] = _render_music(mood)
	_bgm.stream = _bgm_loops[mood]
	_bgm.play()

static func _render_music(mood: String) -> AudioStreamWAV:
	# Seamless 8-second gentle pentatonic arpeggio loop with soft warm harmonics.
	var seconds := 8.0
	var total := roundi(seconds * RATE)
	var mix := PackedFloat32Array()
	mix.resize(total)
	var notes: Array
	var decay := 2.6
	match mood:
		"home":
			# Cozy C-major acoustic guitar fingerpicking (C4, E4, G4, A4, D4, B3)
			notes = [261.63, 329.63, 392.00, 440.00, 392.00, 329.63, 293.66, 392.00,
				261.63, 329.63, 523.25, 440.00, 392.00, 329.63, 293.66, 246.94]
			decay = 2.8
		"mexico":
			# Warm sunlit wooden marimba & nylon guitar in F-major / D-minor pentatonic
			notes = [349.23, 440.00, 523.25, 587.33, 523.25, 440.00, 392.00, 440.00,
				293.66, 349.23, 440.00, 523.25, 440.00, 392.00, 349.23, 261.63]
			decay = 3.8
		"snow":
			# Soft crystalline winter chimes in G-major pentatonic
			notes = [392.00, 493.88, 587.33, 783.99, 659.25, 587.33, 493.88, 587.33,
				392.00, 587.33, 659.25, 783.99, 659.25, 493.88, 440.00, 392.00]
			decay = 2.2
		_:
			# Airy PNW kalimba/folk harp in G-major / E-minor
			notes = [392.00, 440.00, 493.88, 587.33, 493.88, 440.00, 329.63, 392.00,
				293.66, 392.00, 493.88, 659.25, 587.33, 493.88, 440.00, 329.63]
			decay = 3.0
	var step := total / notes.size()
	for n in notes.size():
		var hz: float = notes[n]
		var start := n * step
		var length := mini(roundi(1.35 * RATE), total)
		for i in length:
			var t := float(i) / RATE
			var env := minf(1.0, i / 180.0) * exp(-t * decay)
			var sample := (sin(TAU * hz * t) * 0.68 + sin(TAU * hz * 2.0 * t) * 0.22 * exp(-t * 2.5) + sin(TAU * hz * 0.5 * t) * 0.14) * env * 0.28
			var idx := (start + i) % total
			mix[idx] += sample
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in total:
		bytes.encode_s16(i * 2, roundi(clampf(mix[i], -0.95, 0.95) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = total
	stream.data = bytes
	return stream

func _exit_tree() -> void:
	_randomizers.clear()
	_samples.clear()
	_bgm_loops.clear()

func _build_randomizers() -> void:
	if not _randomizers.is_empty():
		return
	for event: String in CLIPS:
		var rand := AudioStreamRandomizer.new()
		var takes: Array = CLIPS[event]
		rand.playback_mode = AudioStreamRandomizer.PLAYBACK_SEQUENTIAL if takes.size() > 1 else AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		rand.random_pitch = 1.0 if takes.size() > 1 else 1.045
		rand.random_volume_offset_db = 0.0
		for clip: AudioStream in takes:
			rand.add_stream(-1, clip)
		_randomizers[event] = rand

func _sync_bus_mute() -> void:
	for bus_name: StringName in [BUS_SFX, BUS_UI, BUS_AMBIENCE]:
		var idx := AudioServer.get_bus_index(bus_name)
		if idx >= 0:
			AudioServer.set_bus_mute(idx, not enabled)

static func bus_for(event: String) -> StringName:
	if event in UI_EVENTS:
		return BUS_UI
	if event in AMBIENCE_EVENTS:
		return BUS_AMBIENCE
	return BUS_SFX

func _resolved_bus(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"

func randomizer_for(event: String) -> AudioStreamRandomizer:
	_build_randomizers()
	return _randomizers.get(event)

func stream_length(event: String) -> float:
	if event in CLIPS:
		var longest := 0.0
		for clip: AudioStream in CLIPS[event]:
			longest = maxf(longest, clip.get_length())
		return longest
	if event in EFFECTS:
		if not _samples.has(event):
			_samples[event] = _render(event)
		return _samples[event].get_length()
	return 0.0

func play(event: String) -> void:
	if not enabled or not is_node_ready():
		return
	if event in QUIET_MS:
		var now := Time.get_ticks_msec()
		if _last.has(event) and now-_last[event]<QUIET_MS[event]:
			return
		_last[event]=now
	var voice := _voices[_next]
	voice.bus = _resolved_bus(bus_for(event))
	if event in CLIPS:
		_build_randomizers()
		voice.stream = _randomizers[event]
		voice.pitch_scale = 1.0
	elif event in EFFECTS:
		if not _samples.has(event):
			_samples[event]=_render(event)
		voice.stream=_samples[event]
		voice.pitch_scale=1.0
	else:
		return
	_next = (_next+1)%_voices.size()
	voice.play()
	# A first nudge can send the sheep straight home. Keep the latch
	# even if a recent bleat suppresses this one.
	if event=="pen":
		play("sheep")

static func _render(event: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = event.hash()
	var mix := PackedFloat32Array()
	for layer: Array in EFFECTS[event]:
		var offset := roundi(layer[0]*RATE/1000.0)
		var frames := roundi(layer[1]*RATE/1000.0)
		mix.resize(maxi(mix.size(),offset+frames))
		var air := 0.0
		var rumble := 0.0
		var hz: float = layer[4]
		for i in frames:
			var t := float(i)/(frames-1)
			air += (rng.randf_range(-1.0,1.0)-air)*layer[2]
			rumble += (air-rumble)*0.022
			var noise := air-rumble
			var sound := noise*sin(PI*t)*0.67
			if hz > 0:
				var attack := minf(1.0,i/36.0)
				var contact := sin(TAU*hz*(1.0-0.18*t)*i/RATE)
				sound = (contact*0.66+noise*0.44)*attack*pow(1.0-t,3)
			mix[offset+i] += layer[3]*sound
	var bytes := PackedByteArray()
	bytes.resize(mix.size()*2)
	for i in mix.size():
		bytes.encode_s16(i*2,roundi(clampf(mix[i],-1.0,1.0)*32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
