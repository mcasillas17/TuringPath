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
	capture.buffer_length=4.0
	AudioServer.add_bus_effect(0,capture)
	await create_timer(0.1).timeout
	var barks := []
	for event: String in PROGRAM:
		capture.clear_buffer()
		var slot := sound._next
		sound.play(event)
		var voice := sound._voices[slot]
		check(sound._next!=slot and voice.stream!=null,"Routed "+event)
		if voice.stream==null:
			continue
		if event=="bark":
			barks.append(voice.stream)
		if event in Foley.QUIET_MS:
			var fresh := sound._next
			sound.play(event)
			check(sound._next==fresh,"Cooldown "+event)
		await create_timer(voice.stream.get_length()/voice.pitch_scale+0.12).timeout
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
	check(barks.size()==3 and barks[0]!=barks[1] and barks[1]!=barks[2] and barks[0]!=barks[2],"Three bark takes")
	sound._last.erase("sheep")
	var pen_slot := sound._next
	sound.play("pen")
	check(sound._voices[(pen_slot+1)%4].stream==Foley.CLIPS.sheep[0],"First pen includes a bleat")
	var next_slot := sound._next
	sound.play("pen")
	check(sound._next==(next_slot+1)%4,"Next pen still clicks without a second bleat")
	sound.play("bark")
	sound.enabled=false
	var before := sound._next
	sound.play("land")
	check(sound._next==before,"Mute suppresses new sounds")
	for player in sound._voices:
		check(not player.playing,"Mute stops active sounds")
	AudioServer.remove_bus_effect(0,0)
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
