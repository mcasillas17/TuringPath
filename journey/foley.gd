extends Node

## Layers of filtered air, cloth and short, damped impacts.
## Each row gives delay and duration in milliseconds, brightness, gain and
## the resonant frequency of a contact (zero for a swish).
const RATE := 22050
# Trimmed one-shots. Variants rotate independently of gameplay RNG.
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
		if not enabled:
			for voice in _voices:
				voice.stop()

var _voices: Array[AudioStreamPlayer] = []
var _samples := {}
var _next := 0
var _last := {}
var _variant := {}

func _ready() -> void:
	# Allow a paw landing to overlap a pickup, with a fixed voice budget.
	for i in 4:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -11.0
		add_child(voice)
		_voices.append(voice)

func play(event: String) -> void:
	if not enabled or not is_node_ready():
		return
	if event in QUIET_MS:
		var now := Time.get_ticks_msec()
		if _last.has(event) and now-_last[event]<QUIET_MS[event]:
			return
		_last[event]=now
	var voice := _voices[_next]
	if event in CLIPS:
		var takes: Array = CLIPS[event]
		var take: int = _variant.get(event,0)
		voice.stream=takes[take%takes.size()]
		_variant[event]=take+1
		voice.pitch_scale=[1.0,0.95,1.045][take%3] if takes.size()==1 else 1.0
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
