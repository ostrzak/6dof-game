extends SceneTree

const Encounter := preload("res://game/encounter.gd")
const Main := preload("res://game/main.gd")
const Motion := preload("res://game/motion.gd")
const Speech := preload("res://game/speech.gd")
const DT := 1.0 / 60.0

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(1729)
	var game: Main = load("res://game/main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.begin()
	var report := game._report
	var e := game.encounter
	var last_turn := -1
	var end_at := -INF
	var due := INF
	var amplitude := 0.53
	var saw_peak := false
	var max_side := 0.0
	var saw_relative := false
	var last_prompt := Encounter.Advice.NONE
	for frame in int(Encounter.LENGTH / DT) + 2:
		if e.phase == Encounter.Phase.COMPLETE:
			break
		if e.request != last_prompt:
			last_prompt = e.request
			due = e.age + 1.8
		if e.age >= due:
			due = INF
			match e.request:
				Encounter.Advice.PACE:
					amplitude = maxf(0.35, amplitude - 0.16)
				Encounter.Advice.FASTER:
					amplitude = minf(0.66, amplitude + 0.15)
		if frame == 60 * 6 or frame == 60 * 155:
			e.check_in()
		if frame == 60 * 48:
			e.affirm()
		if frame == 60 * 58:
			e.kiss()
		var trigger := 0.5 + 0.43 * sin(TAU * frame / 72.0) * amplitude
		var right := Vector2.ZERO
		if frame >= 60 * 66 and frame < 60 * 66 + 31:
			right.x = 0.87
		if frame >= 60 * 71 and frame < 60 * 71 + 31:
			right.x = -0.87
		if frame >= 60 * 180 and frame < 60 * 192:
			trigger = 0.5
		if frame in [2100, 5100, 8700]:
			e.cycle_hand(1)
		game.step(DT, Vector2.ZERO, right, Vector2.ZERO, Vector2.ZERO, Vector2(0.45, trigger))
		max_side = maxf(max_side, absf(game.motion.local_offset().x))
		saw_peak = saw_peak or game._climax_audio.playing
		saw_relative = saw_relative or e.pace_goal > 0.0
		if e.dialogue_revision != last_turn:
			last_turn = e.dialogue_revision
			_expect(e.age >= end_at or e.phase == Encounter.Phase.COMPLETE, "non-urgent speech did not overlap")
			_expect(Speech.for_line(e.line, e.speaker == Encounter.Speaker.LLEM) != null, "recording for " + e.line)
			end_at = e.speech_until
			print("%6.2f  %s" % [e.age, e.line])
		if frame % 20 == 0:
			await process_frame
	var summary: Dictionary = report.snapshot("test", e.age)["summary"]
	print("Summary ", JSON.stringify(summary))
	_expect(e.phase == Encounter.Phase.COMPLETE and is_equal_approx(e.age, 324.0), "fixed endpoint")
	_expect(saw_relative and saw_peak, "rhythm change and special cue")
	_expect(summary["feedback_resolved"] >= 4, "sustained responses recorded")
	_expect(summary["paused_s"] == 0.0 and summary["disengagements"] == 0, "continuous control with an idle interval")
	_expect(max_side < 0.00001, "no lateral input means no lateral travel")
	_expect(summary["comfortable_movement_s"] >= 200.0, "ordinary gamepad movement stays comfortable")
	game.show_title()
	await create_timer(0.2).timeout
	game.queue_free()
	await process_frame
	print("Continuous replay: %d failures." % failures)
	quit(1 if failures else 0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: ", message)
