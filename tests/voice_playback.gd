extends SceneTree

const Main := preload("res://game/main.gd")
const Speech := preload("res://game/speech.gd")
const Encounter := preload("res://game/encounter.gd")
const SCENE := preload("res://game/main.tscn")
const DT := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(52)
	var game: Main = SCENE.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var clips := Speech.DIALOGUE.values() + Speech.BREATH_FILES + ["llem_me_too"]
	for filename in clips:
		var audio := Speech.clip(filename)
		_check(audio != null and audio.get_length() > 0.12, "packaged audio exists for " + filename)
	_check(Speech.for_line("Me too.", true) != Speech.for_line("Me too.", false), "shared words retain each voice")
	game.begin()
	var voice := game._voiceover
	var turns := []
	var previous_end := -1.0
	var last_revision := -1
	var moving_mouth := false
	var breathing := false
	var peak_db := -200.0
	var started_at := Time.get_ticks_msec()
	for frame in 765:
		await physics_frame
		if frame == 22:
			_check(game.encounter.check_in(), "a check-in is accepted during the first line")
			_check(not game.encounter.affirm(), "a second press cannot overwrite a pending question")
		if frame == 380:
			_check(voice._last_breath == "aia_sigh", "first free gap has an early sigh")
		if frame == 515:
			_check(game.encounter.affirm(), "kind words start a second exchange")
		var stroke := 0.43 * sin(TAU * DT * frame * 0.84)
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.5 + stroke * 0.42))
		var e := game.encounter
		if e.dialogue_revision != last_revision:
			last_revision = e.dialogue_revision
			var file := voice.stream.resource_path.get_file().get_basename()
			turns.append(file)
			print("%.2f  %s  %s" % [e.age, file, e.line])
			_check(e.age - previous_end >= 0.18, "speaker finishes before next turn")
			previous_end = e.speech_until
			_check(voice.playing and voice.stream == Speech.for_line(e.line, e.speaker == Encounter.Speaker.LLEM),
				"voice follows the current caption")
			_check(game.hud._line == e.line and game.hud._caption_opacity > 0.0, "live subtitle is visible")
		peak_db = maxf(peak_db, AudioServer.get_bus_peak_volume_left_db(0, 0))
		moving_mouth = moving_mouth or voice.mouth > 0.15
		breathing = breathing or (voice.playing and voice._playing_breath)
		_check(not voice.playing or not game._climax_audio.playing, "only one vocal at a time")
	var elapsed := (Time.get_ticks_msec() - started_at) / 1000.0
	_check(elapsed > 12.0, "playback requires real time, run without --fixed-fps")
	_check(turns == ["aia_start", "llem_check", "aia_pace_good", "llem_close", "aia_like_hearing"],
		"opening, check-in, answer, affirmation, and reply all played in order")
	_check(breathing, "a breath fits in the space between exchanges")
	_check(peak_db > -50.0 and moving_mouth, "the mixer output drives mouth movement")
	game.encounter.climax_at = game.encounter.age
	game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(not voice.playing and game._climax_audio.playing, "the isolated cue has exclusive playback")
	game.encounter.age = Encounter.LENGTH - DT * 0.5
	game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(not game._climax_audio.playing and voice.stream == Speech.clip("aia_stop") and voice.playing,
		"the ending has priority")
	game.show_title()
	_check(not voice.playing and not game._climax_audio.playing, "the title is quiet")
	await create_timer(0.20).timeout
	game.queue_free()
	await process_frame
	print("Voice playback: %d clips, %.1f s real time, peak %.1f dB, %d failures." %
		[clips.size(), elapsed, peak_db, failures])
	quit(1 if failures else 0)


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)
