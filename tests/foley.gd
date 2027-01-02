extends SceneTree

## Check every shipped cue through Godot's mixer. Use --headless (Dummy)
## to run in silence. Optionally pass -- /new/path.wav for a listening copy.
const Foley := preload("res://journey/foley.gd")
const PROGRAM := ["bark","bark","bark","dog","sheep","pen","truck","car","bike","scooter",
	"jump","land","fetch","ring","dig","hoop","ice","mud","tunnel","pickup","power","rock",
	"travel","dress","tap","win"]
var sound := Foley.new()
var capture := AudioEffectCapture.new()
var errors := 0
var recording := PackedByteArray()

func _initialize() -> void:
	call_deferred("listen")

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr("FAIL ",message)
		errors+=1

func listen() -> void:
	var args := OS.get_cmdline_user_args()
	var save := args.size()==1
	if save and (not args[0].is_absolute_path() or not args[0].ends_with(".wav") or FileAccess.file_exists(args[0])):
		printerr("Supply a new absolute .wav path.")
		quit(1)
		return
	root.add_child(sound)
	check(AudioServer.get_bus_index(&"SFX") > 0, "SFX bus loaded from AudioBusLayout")
	check(AudioServer.get_bus_index(&"UI") > 0, "UI bus loaded from AudioBusLayout")
	check(AudioServer.get_bus_index(&"Ambience") > 0, "Ambience bus loaded from AudioBusLayout")
	check(AudioServer.get_bus_index(&"Music") > 0, "Music bus loaded from AudioBusLayout")
	check(AudioServer.get_bus_effect_count(0) >= 1 and AudioServer.get_bus_effect(0, 0) is AudioEffectLimiter, "Master bus has AudioEffectLimiter")
	capture.buffer_length=4.0
	var capture_slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	await create_timer(0.1).timeout
	# Exercise the real music decoder across every end point, with SFX enabled.
	sound.music_enabled = true
	for place in ["park", "home", "snow", "xochimilco", "patio"]:
		sound.set_place(place)
		var stream := sound._bgm.stream as AudioStreamOggVorbis
		check(stream != null and stream.loop and stream.get_length() > (10 if place=="patio" else 30), "Looping music for " + place)
		if stream != null:
			sound._bgm.seek(stream.get_length() - 0.15)
			capture.clear_buffer()
			await create_timer(.5).timeout
			check(sound._bgm.playing and sound._bgm.get_playback_position() < 2.0, "Loop " + place)
			check(capture.get_frames_available() > 0, "Mix music " + place)
	sound.music_enabled = false
	check(not sound._bgm.playing and sound.enabled, "Independent music mute")
	await create_timer(0.1).timeout
	var bark_rand := sound.randomizer_for("bark")
	check(bark_rand is AudioStreamRandomizer and bark_rand.streams_count == 3, "Bark uses AudioStreamRandomizer with 3 takes")
	check(bark_rand.get_stream(0) != bark_rand.get_stream(1) and bark_rand.get_stream(1) != bark_rand.get_stream(2) and bark_rand.get_stream(0) != bark_rand.get_stream(2), "Three distinct bark takes")
	for event: String in PROGRAM:
		capture.clear_buffer()
		var slot := sound._next
		sound.play(event)
		var voice := sound._voices[slot]
		check(sound._next!=slot and voice.stream!=null,"Routed "+event)
		check(voice.bus == Foley.bus_for(event), "Bus routing for "+event)
		if voice.stream==null:
			continue
		if event in Foley.QUIET_MS:
			var fresh := sound._next
			sound.play(event)
			check(sound._next==fresh,"Cooldown "+event)
		var wait_len := maxf(sound.stream_length(event), voice.stream.get_length())
		await create_timer(wait_len/voice.pitch_scale+0.12).timeout
		var frames := capture.get_buffer(capture.get_frames_available())
		var peak := 0.0
		for frame in frames:
			peak=maxf(peak,absf(frame.x))
		check(peak>0.001 and peak<0.8,"Mixed volume for %s is %.4f"%[event,peak])
		if save:
			var start := recording.size()
			recording.resize(start+frames.size()*2)
			for j in frames.size():
				recording.encode_s16(start+j*2,roundi(frames[j].x*32767))
	sound._last.erase("sheep")
	var pen_slot := sound._next
	sound.play("pen")
	check(sound._voices[(pen_slot+1)%4].stream==sound.randomizer_for("sheep"),"First pen includes a bleat")
	var next_slot := sound._next
	sound.play("pen")
	check(sound._next==(next_slot+1)%4,"Next pen still clicks without a second bleat")
	sound.play("bark")
	sound.enabled=false
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")),"Mute disables SFX bus via AudioServer")
	var before := sound._next
	sound.play("land")
	check(sound._next==before,"Mute suppresses new sounds")
	for player in sound._voices:
		check(not player.playing,"Mute stops active sounds")
	sound.enabled=true
	AudioServer.remove_bus_effect(0,capture_slot)
	if save and not errors:
		var stream := AudioStreamWAV.new()
		stream.mix_rate=roundi(AudioServer.get_mix_rate())
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.data=recording
		check(stream.save_to_wav(args[0])==OK,"Write listening copy")
	sound.queue_free()
	await create_timer(0.2).timeout
	print("Mixed ",PROGRAM.size()," cues, ",errors," failures")
	quit(int(errors>0))
