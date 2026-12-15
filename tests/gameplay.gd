extends SceneTree

const Encounter := preload("res://game/encounter.gd")
const Motion := preload("res://game/motion.gd")
const Main := preload("res://game/main.gd")
const Stage := preload("res://game/stage.gd")
const Title := preload("res://game/title.gd")
const Appearance := preload("res://game/appearance.gd")
const Figure := preload("res://game/figure.gd")
const EncounterReport := preload("res://game/encounter_report.gd")
const MAIN_SCENE := preload("res://game/main.tscn")
const DT := 1.0 / 60.0

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(7)
	_test_conversation()
	await _test_pose_feedback()
	_test_motion()
	_test_mapping()
	_test_steering_stability()
	_test_continuous_control()
	_test_feedback()
	_test_recovery_feedback()
	_test_disengagement()
	_test_report()
	_test_partner_touches()
	_test_weight_shapes()
	await _test_title_and_rig()
	await _test_playable_arc()
	await _test_controls()
	await _test_rejoin_controls()
	# Let the mixer retire stopped streams when running with --fixed-fps.
	OS.delay_msec(100)
	await process_frame
	await process_frame
	print("Gameplay: %d checks, %d failures." % [_checks, _failures])
	quit(1 if _failures else 0)


func _test_conversation() -> void:
	var e := Encounter.new()
	var questions: Array[String] = []
	for turn in 3:
		_check(e.check_in(), "a fresh check-in is accepted")
		while e.waiting_to_speak():
			e.advance(DT, 0.41)
		questions.append(e.line)
		var question_end := e.speech_until
		_until_answer(e, 0.41)
		_check(e.spoken_at >= question_end + 0.20, "the answer follows a complete question")
	_check(questions[0] != questions[1] and questions[1] != questions[2] and questions[0] != questions[2],
		"successive check-ins vary the words")
	var stale := Encounter.new()
	stale.check_in()
	_tick(stale, 2.8, 0.48, 0.90)
	_until_answer(stale, 0.48, 0.50)
	_check(stale.advice == Encounter.Advice.NONE, "an answer uses current movement, not an old mistake")
	var touch := Encounter.new()
	_tick(touch, 7.0, 0.39, 0.5, 0, Vector2(0, 0.17))
	_check(touch.request == Encounter.Advice.RIGHT_FIRMER, "pressure advice tracks the offered hand")
	touch.cycle_hand(1)
	_tick(touch, 0.25, 0.39)
	_check(touch.request == Encounter.Advice.NONE and touch.request_outcome == "withdrawn",
		"withdrawing the offer also withdraws impossible advice")
	var late := Encounter.new()
	_tick(late, 14.5, 0.45)
	late.cycle_hand(1)
	_tick(late, Encounter.RHYTHM_REQUEST_WINDOW + 0.5, 0.45)
	_check(late.phase == Encounter.Phase.ACTIVE and late.request == Encounter.Advice.NONE,
		"an unanswered tempo change expires and never blocks input")


func _test_pose_feedback() -> void:
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.begin()
	game.set_physics_process(false)
	var initial := game.stage.aia.head.position
	for frame in 102:
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.5 + 0.17 * sin(frame * DT * TAU * 0.9)))
	var relaxed := game.stage.aia.head.position
	_check(game.encounter.dialogue_revision == 0 and relaxed.y > initial.y + 0.035 and game.stage._mood > 0.5,
		"Aia leans in before the first positive line")
	var depth := game.motion.depth()
	for frame in 25:
		game.step(DT, Vector2.ZERO, Vector2.LEFT * 0.8, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.50))
	_check(absf(game.motion.depth() - depth) < 0.03 and game.stage._pose_offset.is_equal_approx(game.motion.offset),
		"the visual rig directly follows the local pose during a turn")
	for frame in 72:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.stage.aia.head.position.y < relaxed.y - 0.025 and game.stage._withdraw > 0.85,
		"Aia moves back and turns away when alignment stays off")
	var offset := game.motion.offset
	var yaw := game.motion.yaw
	for frame in 920:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.stage._separation == 0.0
		and game.motion.offset.is_equal_approx(offset) and is_equal_approx(game.motion.yaw, yaw),
		"extended stillness and crossing 14 seconds never recenter the rig")
	game.step(DT, Vector2.ZERO, Vector2.RIGHT)
	_check(game.motion.yaw > yaw, "after stillness the very next sample turns the character")
	game.show_title()
	game.queue_free()
	await process_frame


func _test_mapping() -> void:
	var pad := Main.Controller.new()
	var rest := PackedFloat32Array([0,0,-1,0,0,-1])
	pad.calibrate(rest)
	for idx in [0,1,3,4,5,2]:
		var move := rest.duplicate()
		move[idx] = -1 if idx == 4 else 1
		pad.update(move)
		pad.update(rest)
	_check(pad.message == "" and Array(pad.read(rest)).all(func(value): return is_zero_approx(value)), "signed triggers rest at zero")
	_check(pad.read(PackedFloat32Array([0,0,0.5,0.25,-0.5,-0.5])) == PackedFloat32Array([0,0,0.25,0.5,0.25,0.75]), "mapped axes and both triggers stay independent")


func _test_motion() -> void:
	var m := Motion.new()
	m.step(DT, Vector2.ONE * 0.10, Vector2.ONE * 0.14, Vector2.ZERO, Vector2.ZERO, true)
	_check(m.body == Vector2.ZERO and m.yaw == 0.0, "both stick deadzones reject noise")
	for x in [-1, 0, 1]:
		for y in [-1, 0, 1]:
			for rt in [0.0, 0.5, 1.0]:
				for frame in 45:
					m.step(DT, Vector2(x, y), Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true, rt)
				_check(absf(m.depth() - (0.22 + 0.56 * rt - 0.22 * y)) < 0.0001 and absf(m.body.x - x) < 0.0001,
					"absolute plane and trigger depth %d %d %.1f" % [x,y,rt])
	for frame in 120:
		m.step(DT, Vector2.ZERO, Vector2(1,-1), Vector2.ZERO, Vector2.ZERO, true)
	_check(is_equal_approx(m.yaw, Motion.TURN_LIMIT) and is_equal_approx(rad_to_deg(m.inclination), 42.0), "upper limits")
	var retained := Vector2(m.yaw, m.inclination)
	for frame in 120:
		m.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	_check(retained == Vector2(m.yaw, m.inclination) and m.body.length() < 0.00001, "only left stick returns")
	for frame in 120:
		m.step(DT, Vector2.ZERO, -Vector2(1,-1), Vector2.ZERO, Vector2.ZERO, true)
	_check(is_equal_approx(m.yaw, -Motion.TURN_LIMIT) and is_equal_approx(rad_to_deg(m.inclination), 8.0), "lower limits")


func _test_steering_stability() -> void:
	for hz in [30, 60, 120]:
		var move := Motion.new()
		var reference := Motion.new()
		var dt: float = 1.0 / hz
		var error := 0.0
		var slip := false
		for frame in 324 * hz:
			var rate := sin(TAU * frame * dt * 0.5) * 0.6
			var rt := 0.50 + 0.50 * sin(TAU * frame * dt)
			move.step(dt, Vector2.ZERO, Vector2(rate, rate), Vector2.ZERO, Vector2.ZERO, true, rt)
			reference.step(dt, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true, rt)
			error = maxf(error, absf(move.depth() - reference.depth()) + absf(move.local_offset().x))
			slip = slip or move.outward_speed() > 0.0
		_check(error < 0.000001 and not slip, "324 seconds without lateral drift or trigger-only slips at %d Hz" % hz)
		_check(absf(move.yaw) < 0.0001 and absf(move.inclination - Motion.START_ANGLE) < 0.0001, "turns cancel at %d Hz" % hz)
		var gentle := Motion.new()
		var protected := Motion.new()
		for frame in 2 * hz:
			var retreat := Vector2.DOWN * minf(frame * dt, 1.0)
			gentle.step(dt, retreat, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
			protected.step(dt, Vector2.DOWN if frame > hz else Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true, 0.10)
			slip = slip or (gentle.depth() <= 0.04 and gentle.outward_speed() >= Encounter.SLIP_MIN_OUTWARD_SPEED)
			slip = slip or protected.outward_speed() > 0.0
		_check(not slip and gentle.depth() < 0.01 and protected.depth() > 0.04, "slow retreat and held RT stay engaged at %d Hz" % hz)
		var crossed := false
		for frame in hz:
			move.step(dt, Vector2.DOWN, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true, 0)
			crossed = crossed or (move.depth() <= 0.04 and move.outward_speed() >= Encounter.SLIP_MIN_OUTWARD_SPEED)
		_check(crossed and move.outward_speed() == 0.0, "fast outward crossing detected once at %d Hz" % hz)


func _test_continuous_control() -> void:
	var encounter := Encounter.new()
	_tick(encounter, 14.6, 0.48)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.request == Encounter.Advice.PACE,
		"Aia can ask for a slower pace without interrupting movement")
	_tick(encounter, 1.0, 0.48)
	_check(encounter.request == Encounter.Advice.PACE, "unchanged speed cannot satisfy a relative change")
	_tick(encounter, 2.0, 0.27)
	_check(encounter.request == Encounter.Advice.NONE and encounter.positive_at > 15.0,
		"a gentler sustained rhythm gets an acknowledgment")
	var slow := Encounter.new()
	_tick(slow, 14.6, 0.21)
	_check(slow.request == Encounter.Advice.FASTER, "a steady slower rhythm can prompt an increase instead")
	_tick(slow, 2.0, 0.35)
	_check(slow.request == Encounter.Advice.NONE, "an increase resolves the relative request")
	_tick(encounter, 14.5)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.pace < 0.01,
		"putting the controller down for an extended time keeps the pose available")
	_tick(encounter, 0.6, 0.31)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.pace > 0.25,
		"movement resumes directly without any invitation")
	var idle := Encounter.new()
	_tick(idle, Encounter.LENGTH - 1.0)
	_check(idle.phase == Encounter.Phase.ACTIVE and idle.dialogue_revision == 0,
		"an untouched scene never interrupts or gives unsolicited movement advice")
	_tick(idle, 1.2)
	_check(idle.phase == Encounter.Phase.COMPLETE and is_equal_approx(idle.age, 324.0),
		"putting the controller down reaches the lesson at 5 minutes 24 seconds")


func _test_feedback() -> void:
	var encounter := Encounter.new()
	encounter.check_in()
	_until_answer(encounter, 0.43)
	_check(encounter.line.contains("pace feels good"), "check-in dialogue reflects the pace")

	encounter.cycle_hand(1)
	_tick(encounter, 14.2 - encounter.age, 0.43)
	_tick(encounter, 30.0 - encounter.age, 0.27)
	_check(encounter.climax_at >= 28.0 and encounter.climax_weight() > 0.0,
		"comfortable movement can trigger the distinct cue")
	_tick(encounter, 4.2)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.climax_weight() == 0.0
		and encounter.rumble() == Vector2.ZERO, "the breath resolves without leaving active play")
	_tick(encounter, 6.0, 0.32)
	_check(encounter.climax_weight() == 0.0, "the special cue does not repeat")

	var urgency := Encounter.new()
	_tick(urgency, 17.1, 1.0)
	urgency.check_in()
	_until_answer(urgency, 1.0)
	_check(urgency.phase == Encounter.Phase.ACTIVE, "a check-in does not interrupt control")
	_tick(urgency, 15.2, 1.0)
	var light := urgency.rumble()
	_check(light.x > 0.0 and light.x < 0.3, "rising arousal produces light rumble")
	_tick(urgency, 30.0, 1.0)
	_check(urgency.finish_committed and urgency.phase == Encounter.Phase.ACTIVE,
		"arousal can commit to the late signal while the full scene clock continues")
	var before := urgency.arousal
	_tick(urgency, 2.0)
	_check(urgency.arousal < before, "slowing reduces arousal")
	_tick(urgency, Encounter.LENGTH - urgency.age - 0.35, 0.08)
	var strong := urgency.rumble()
	_check(strong.x > 0.65 and strong.y > light.y and strong.y > 0.58, "rumble builds to a strong signal")
	_tick(urgency, 0.6)
	_check(urgency.phase == Encounter.Phase.COMPLETE and urgency.age == Encounter.LENGTH
		and urgency.rumble() == Vector2.ZERO, "the committed run still ends at the fixed study clock")


func _test_report() -> void:
	var encounter := Encounter.new()
	var motion := Motion.new()
	var report := EncounterReport.new()
	encounter.check_in()
	report.record_action("check_in", encounter)
	for frame in 248:
		encounter.advance(DT, 0.98)
		report.record_step(DT, encounter, motion, Vector2.ZERO, true)
	_check(encounter.advice == Encounter.Advice.PACE, "fast check-in creates a measurable pace request")
	for frame in 85:
		encounter.advance(DT, 0.4)
		report.record_step(DT, encounter, motion, Vector2.ZERO, true)
	for frame in 275:
		encounter.advance(DT, 0.0)
		report.record_step(DT, encounter, motion, Vector2.ZERO, false)
	for frame in 18:
		encounter.advance(DT, 0.0, 0.5, 0.0, Vector2.ZERO, true)
		report.record_step(DT, encounter, motion, Vector2.ZERO, true)
	var snapshot := report.snapshot("test", encounter.age)
	var summary: Dictionary = snapshot["summary"]
	_check(snapshot["actions"]["check_in"] == 1 and snapshot["samples"].size() > 25,
		"the report includes input actions and a sampled trajectory")
	_check(summary["feedback_resolved"] == 1 and summary["mean_feedback_response_s"] >= EncounterReport.CORRECTION_HOLD,
		"the report times a sustained correction to Aia’s request")
	_check(summary["paused_motion_input_s"] == 0.0 and summary["paused_s"] == 0.0 and summary["comfortable_movement_s"] > 0.0,
		"the report keeps idle time active and measures comfortable movement")
	var path := report.save("test", encounter.age)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if not path.is_empty() else null
	_check(saved is Dictionary and saved["schema_version"] == 3, "the report saves locally as valid JSON")


func _test_recovery_feedback() -> void:
	var slow := Encounter.new()
	slow.check_in()
	_until_answer(slow, 0.08)
	_check(slow.advice == Encounter.Advice.FASTER and slow.line.contains("faster"),
		"a check-in can ask for more speed while Llem moves slowly")
	_tick(slow, 0.5, 0.95)
	_check(not slow.advice_followed(Encounter.Advice.FASTER, Vector2.ZERO), "going too fast misses the speed request")
	_tick(slow, 0.5, 0.4)
	_check(slow.advice_followed(Encounter.Advice.FASTER, Vector2.ZERO), "a comfortable increase answers the speed request")
	_tick(slow, 0.5)
	_check(not slow.advice_followed(Encounter.Advice.FASTER, Vector2.ZERO), "stillness misses the speed request")

	var proactive := Encounter.new()
	_tick(proactive, 6.7, 0.08)
	_check(proactive.advice == Encounter.Advice.FASTER, "Aia can volunteer the speed request")
	var still := Encounter.new()
	still.check_in()
	_until_answer(still)
	_check(still.advice == Encounter.Advice.NONE, "stillness alone does not trigger a speed request")

	var alignment := Encounter.new()
	var report := EncounterReport.new()
	var motion := Motion.new()
	_tick(alignment, 1.95, 0.38, 0.77)
	_tick(alignment, 0.60, 0.38, 0.53, 0.10)
	_check(alignment.phase == Encounter.Phase.ACTIVE and alignment.alignment_confirmed_at == -INF,
		"a correction needs time inside the alignment band")
	_tick(alignment, 0.20, 0.38, 0.53, 0.10)
	report.record_step(DT, alignment, motion, Vector2.ZERO, true)
	_check(alignment.line == "That feels better." and alignment.alignment_confirmed_at > 0.0,
		"Aia acknowledges a sustained alignment correction")
	_tick(alignment, 1.20, 0.38, 0.53, 0.10)
	report.record_step(DT, alignment, motion, Vector2.ZERO, true)
	_check(report.snapshot("test", alignment.age)["summary"]["alignment_confirmations"] == 1,
		"one alignment correction records one acknowledgement")

	var requested := Encounter.new()
	requested.check_in()
	_until_answer(requested, 0.38, 0.77)
	_check(requested.advice == Encounter.Advice.DEPTH, "a check-in can request alignment before a sustained miss")
	_tick(requested, 0.80, 0.38, 0.53, 0.10)
	_check(requested.request == Encounter.Advice.NONE and requested.line.contains("shallower"),
		"an immediate correction is registered without interrupting Aia")
	_tick(requested, 1.60, 0.38, 0.53, 0.10)
	_check(requested.line == "That feels better.", "Aia can acknowledge a correction to her specific advice")

	var strokes := Encounter.new()
	for frame in 600:
		var depth := 0.58 + 0.17 * sin(frame * DT * TAU * 0.73)
		strokes.advance(DT, 0.35, depth, 0.10)
	_check(strokes.alignment_confirmed_at == -INF, "ordinary strokes across the advice band do not repeat alignment feedback")


func _test_disengagement() -> void:
	var opening := Encounter.new()
	_tick(opening, 0.90, 0.98, 0.01, -Motion.TURN_LIMIT, Vector2.ZERO, 0.0)
	_check(opening.phase == Encounter.Phase.ACTIVE, "a shallow position without coordinated retreat leaves contact active")
	opening.check_in()
	_until_answer(opening, 0.38, 0.01)
	_check(opening.phase == Encounter.Phase.ACTIVE and opening.line.contains("deeper"),
		"shallow movement is available for preference feedback")

	var encounter := Encounter.new()
	encounter.age = 312.0
	encounter._moving_time = 200.0
	encounter.finish_committed = true
	encounter.arousal = 0.84
	_check(not encounter.request_rejoin(), "the rejoin button acts only after disengagement")
	_tick(encounter, 0.20, 0.95, 0.10, Motion.TURN_LIMIT, Vector2.ZERO, 0.70)
	_check(encounter.phase == Encounter.Phase.ACTIVE, "a fast stroke before the outer edge leaves contact active even late")
	_tick(encounter, 0.40, 0.20, 0.0, -Motion.TURN_LIMIT, Vector2.ZERO, 0.15)
	_tick(encounter, 0.20, 0.0, 0.0)
	_check(encounter.phase == Encounter.Phase.ACTIVE, "a gentle retreat and settling at the outer edge leave contact active")
	_tick(encounter, DT, 0.95, 0.02, 0.0, Vector2.ZERO, 0.64)
	_check(encounter.phase == Encounter.Phase.DISENGAGED, "a fast outward stroke at the travel limit near climax disengages")
	encounter.check_in()
	_tick(encounter, 1.5, 0.6)
	_check(encounter.phase == Encounter.Phase.DISENGAGED and encounter.rumble() == Vector2.ZERO and not encounter.kiss(),
		"motion, Ask and Kiss leave disengaged contact paused")
	_check(encounter.request_rejoin() and not encounter.request_rejoin(), "one button press sends a single rejoin invitation")
	_tick(encounter, 0.65, 0.6)
	_check(encounter.phase == Encounter.Phase.REJOIN_INVITATION, "the encounter waits for Aia’s reply")
	_until_answer(encounter)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.line.begins_with("Yes")
		and is_equal_approx(encounter.alignment_fit(), 1.0) and encounter.preferred_depth() == Encounter.LATER_DEPTH,
		"Aia’s agreement restores contact at her current alignment")


func _test_partner_touches() -> void:
	var touch := Encounter.new()
	touch.check_in()
	_until_answer(touch, 0.42, 0.88)
	_check(touch.line.contains("shallower"), "a check-in can respond to depth")
	touch.check_in()
	_until_answer(touch, 0.42, 0.52, -0.29)
	_check(touch.line.contains("to your right"), "a check-in can respond to yaw")

	touch.affirm()
	_tick(touch, touch.speech_until + 0.30 - touch.age, 0.38)
	_check(touch.speaker == Encounter.Speaker.LLEM and touch.line.contains("like being close"),
		"affirmation gives a spoken positive line")
	var affirmation := touch.line
	_check(touch.kiss() and touch.line == affirmation, "Kiss starts during active contact without interrupting dialogue")
	_tick(touch, 0.18, 0.38)
	_check(touch.kiss_weight() > 0.0 and not touch.kiss(), "the active kiss animation runs to completion")
	_tick(touch, 4.2)
	_check(touch.kiss_weight() == 0.0 and touch.phase == Encounter.Phase.ACTIVE,
		"the kiss resolves and contact stays active")
	_check(touch.kiss(), "Kiss is still available while the sticks are stationary")

	var hands := Encounter.new()
	hands.cycle_hand(0)
	_check(hands.hands == [Encounter.Hand.HEAD, Encounter.Hand.PALM] and hands.joined[1], "default head support and hand hold")
	for placement in [Encounter.Hand.PALM, Encounter.Hand.BREAST, Encounter.Hand.BUTTOCK]:
		_check(hands.hands[1] == placement, "LB cycles right placement %d" % placement)
		_tick(hands, 7.0, 0.34, 0.5, 0, Vector2(0, 0.16))
		_check(hands.request == Encounter.Advice.RIGHT_FIRMER, "light pressure cue")
		_tick(hands, 2.0, 0.34, 0.5, 0, Vector2(0, 0.43))
		_check(hands.grip_comfortable() and hands.request == Encounter.Advice.NONE, "comfortable squeeze")
		_tick(hands, 0.2, 0.34, 0.5, 0, Vector2(0, 0.95))
		_check(hands.withdrawn and not hands.joined[1] and hands.request == Encounter.Advice.RIGHT_GENTLER, "excess pressure releases contact")
		hands.cycle_hand(1)
	_tick(hands, 8.0, 0.34, 0.5, 0, Vector2(0, 0.44))
	_check(hands.joined[1], "Aia can accept a new hand offer")


func _test_controls() -> void:
	Input.set_use_accumulated_input(false)
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.begin()
	await _frames(3)
	_check(game.encounter.ready and game.encounter.age == 0 and not game._voiceover.playing, "before RT the clock and audio wait")
	_key(KEY_E, true)
	await _frames(10)
	_key(KEY_E, false)
	_key(KEY_Q, true)
	await _frames(7)
	_key(KEY_Q, false)
	await _frames(2)
	_check(is_equal_approx(game._grip.y, 0.18) and game._grip.x == 0.0 and not game.encounter.ready,
		"E starts the clock and Q sets pressure on the right hand")
	_key(KEY_W, true)
	_key(KEY_UP, true)
	await _frames(15)
	_key(KEY_W, false)
	_key(KEY_UP, false)
	_check(game.motion.inclination > Motion.START_ANGLE and game.motion.body.y < 0.0, "W and arrow keys move the normal scene")
	game.set_physics_process(false)
	for frame in 270:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.set_physics_process(true)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE, "still sticks never freeze the scene")
	_key(KEY_E, true)
	await _frames(24)
	var held_depth := game.motion.depth()
	_key(KEY_DOWN, true)
	await _frames(4)
	_key(KEY_DOWN, false)
	_key(KEY_E, false)
	_check(game.motion.depth() < held_depth, "a new stroke works immediately without a face button")
	_key(KEY_SPACE, true)
	await _frames(3)
	_key(KEY_SPACE, false)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.encounter._prompt == Encounter.Prompt.CHECK_IN,
		"Space checks in while control remains live")
	await _frames(228)
	_check(game.encounter.speaker == Encounter.Speaker.AIA, "the check-in gets a spoken answer")
	_key(KEY_R, true)
	await _frames(3)
	_key(KEY_R, false)
	_check(game.encounter.age < 0.1 and game.encounter.ready and game.motion.body == Vector2.ZERO, "R resets pose and clock")

	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.09)
	await _frames(3)
	_check(game.encounter.ready, "subthreshold RT does not start clock")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.50)
	_joy_axis(JOY_AXIS_RIGHT_X, -0.55)
	_joy_axis(JOY_AXIS_RIGHT_Y, 0.7)
	_joy_axis(JOY_AXIS_LEFT_X, 0.35)
	await _frames(3)
	_joy_axis(JOY_AXIS_LEFT_X, 0.8)
	await _frames(10)
	_check(game.motion.body.x > 0.5 and game.motion.yaw < -0.04, "simulated LX reaches the scene motion controller")
	_joy_axis(JOY_AXIS_LEFT_X, 0.0)
	_joy_axis(JOY_AXIS_RIGHT_X, 0.0)
	_joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	var held := Vector2(game.motion.yaw, game.motion.inclination)
	var stray := InputEventJoypadMotion.new()
	stray.device = 1
	stray.axis = JOY_AXIS_TRIGGER_LEFT
	stray.axis_value = 0.8
	Input.parse_input_event(stray)
	await _frames(2)
	_check(game._pad == 0 and absf(game.motion.thrust - 0.5) < 0.01, "another pad cannot steal the trigger")
	_joy_button(JOY_BUTTON_A, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_A, false)
	_check(game.encounter.waiting_to_speak(), "A/Cross schedules a check-in during the opening")
	await _frames(139)
	_check(held.y < Motion.START_ANGLE and held == Vector2(game.motion.yaw, game.motion.inclination)
		and game.motion.body.length() < 0.001, "right-stick pose holds during A while left returns")
	_check(game.encounter.speaker == Encounter.Speaker.LLEM, "A/Cross checks in")
	_joy_button(JOY_BUTTON_B, true)
	await _frames(52)
	_joy_button(JOY_BUTTON_B, false)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.encounter.age > 1.0,
		"B/Circle leaves active contact alone")
	_joy_button(JOY_BUTTON_START, true)
	await _frames(56)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.encounter.age < 0.35,
		"holding Menu/Options restarts once")
	_joy_button(JOY_BUTTON_START, false)
	_check(game.encounter.ready, "held trigger cannot restart contact")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(4)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	await _frames(3)
	_joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_check(game.encounter.hands[1] == Encounter.Hand.BREAST, "LB/L1 cycles the right hand")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.45)
	await _frames(13)
	_check(game._grip.y > 0.35 and game._grip.x == 0.0, "LT/L2 applies right pressure")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.63)
	await _frames(15)
	_check(game._grip.y == 0.0 and game.motion.thrust > 0.6, "RT/R2 controls the pelvis independently")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_joy_button(JOY_BUTTON_X, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_X, false)
	await _frames(128)
	_check(game.encounter.speaker == Encounter.Speaker.LLEM and game.encounter.line.contains("close"),
		"X/Square says something kind")
	await _frames(56)
	_joy_button(JOY_BUTTON_Y, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_Y, false)
	_check(game.encounter.kiss_weight() > 0.0, "Y/Triangle starts the kiss animation")
	game.queue_free()
	await process_frame


func _test_rejoin_controls() -> void:
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.begin()
	await _frames(3)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.7)
	await _frames(30)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _frames(35)
	_check(not game.encounter.ready and game.encounter.phase == Encounter.Phase.ACTIVE, "trigger release alone stays active")
	_joy_axis(JOY_AXIS_LEFT_Y, 1.0)
	await _frames(10)
	_joy_axis(JOY_AXIS_LEFT_Y, 0.0)
	await _frames(37)
	_check(game.encounter.phase == Encounter.Phase.DISENGAGED and game.stage._separation > 0.8,
		"a fast early gamepad pullback separates the figures in the playable scene")
	await _tap_joy(JOY_BUTTON_B)
	_check(game.encounter.phase == Encounter.Phase.REJOIN_INVITATION, "B/Circle sends the invitation after disengagement")
	await _frames(231)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.stage._separation < 0.4
		and absf(game.motion.depth() - 0.22) < 0.001
		and is_equal_approx(game.motion.yaw, game.encounter.preferred_yaw()), "rejoining resets the playable pose to Aia’s preference")

	_key(KEY_DOWN, true)
	await _frames(68)
	_key(KEY_DOWN, false)
	await _frames(3)
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	_check(game.encounter.phase == Encounter.Phase.REJOIN_INVITATION, "J sends the same rejoin invitation")
	await _frames(240)
	var report := game._report.snapshot("test", game.encounter.age)
	var summary: Dictionary = report["summary"]
	var slips: Array = report["events"].filter(func(event: Dictionary) -> bool: return event["type"] == "disengaged")
	_check(report["actions"].get("rejoin_invitation", 0) == 2 and summary["disengagements"] == 2
		and summary["rejoin_agreements"] == 2 and summary["disengaged_s"] > 2.0,
		"the playable reports count disengagements, invitations, agreements and time apart")
	_check(slips.size() == 2 and slips[0]["cause"] == "withdrawal" and slips[0]["depth"] <= Encounter.SLIP_DEPTH_LIMIT
		and slips[0]["outward_speed"] >= Encounter.SLIP_MIN_OUTWARD_SPEED and slips[0]["arousal"] < 0.8,
		"the report records the full trigger before motion resets")
	game.show_title()
	await _frames(6)
	game.queue_free()
	await process_frame


func _test_playable_arc() -> void:
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.begin()
	game.set_physics_process(false)
	game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.5))
	for frame in 1030:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.encounter.check_in()
	for frame in 100:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.encounter.cycle_hand(1)
	var played := false
	for frame in 1600:
		var sweep := sin(frame * DT * TAU * 0.75) * 0.45
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.5 + sweep * 0.39))
		if game._climax_audio.playing:
			played = true
			break
	_check(played, "a comfortable analog playthrough reaches the audible partner cue")
	for frame in 270:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and not game._climax_audio.playing,
		"the native cue ends without a pause")
	game.queue_free()
	await process_frame


func _test_title_and_rig() -> void:
	Input.set_use_accumulated_input(false)
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	await _frames(3)
	var title := game.title
	_check(title.visible and game.encounter.age == 0.0, "title holds the encounter clock")
	_check(root.gui_get_focus_owner() == title._menu_buttons[0], "the menu initially focuses Start scene")
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_A)
	_check(title.page == Title.Page.APPEARANCE, "the gamepad opens the separate appearance screen")
	_check(root.gui_get_focus_owner() == title._options[0], "the gamepad can reach the appearance controls")
	_check(title._options.size() == 8 and title.find_children("*", "SubViewport", true, false).is_empty(),
		"Appearance contains the eight values for both characters")
	await _tap_joy(JOY_BUTTON_DPAD_RIGHT)
	_check(root.gui_get_focus_owner() == title._options[4], "right moves to Llem’s corresponding value")
	await _tap_joy(JOY_BUTTON_DPAD_LEFT)
	await _tap_joy(JOY_BUTTON_A)
	_check(title._options[0].get_popup().visible, "A opens a focused appearance selector")
	await _tap_joy(JOY_BUTTON_B)
	_check(not title._options[0].get_popup().visible and title.page == Title.Page.APPEARANCE,
		"B closes the selector while keeping Appearance open")

	var aia_torso := game.stage.aia.torso.mesh
	_select_option(title._options[0], 5)
	_select_option(title._options[1], 1)
	_select_option(title._options[2], 4)
	_select_option(title._options[3], 0)
	_select_option(title._options[7], 4)
	_check(title.appearances[0].weight == 0 and title.appearances[1].weight == 4,
		"the characters keep separate body settings")

	await _tap_joy(JOY_BUTTON_B)
	_check(title.page == Title.Page.MENU and root.gui_get_focus_owner() == title._menu_buttons[1],
		"Back restores focus to Appearance on the main menu")
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_A)
	_check(title.page == Title.Page.CONTROLS, "the gamepad opens the steering and controls guide")
	_check(root.gui_get_focus_owner() == title._entry_focus[Title.Page.CONTROLS], "Back has focus")
	await _tap_joy(JOY_BUTTON_B)
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_A)
	_check(title.page == Title.Page.LINKS and root.gui_get_focus_owner() == title._entry_focus[Title.Page.LINKS],
		"the gamepad opens and focuses the useful links")
	await _tap_joy(JOY_BUTTON_B)
	await _tap_joy(JOY_BUTTON_DPAD_DOWN)
	await _tap_joy(JOY_BUTTON_A)
	_check(title.page == Title.Page.CONSENT and game.encounter.age == 0.0 and not game.stage.visible,
		"Start scene opens the consent card before starting the clock")
	await _tap_joy(JOY_BUTTON_B)
	_check(title.page == Title.Page.MENU and game.encounter.age == 0.0, "Back leaves the consent card before the scene")
	await _tap_joy(JOY_BUTTON_A)
	await _tap_joy(JOY_BUTTON_A)
	_check(not title.visible and game.stage.visible, "Begin scene starts gameplay from the consent card")
	_check(game.encounter.ready and game.hud.pad, "the menu steering selection and pad prompts reach the scene")
	_check(game.stage.aia._skin.albedo_color == Appearance.SKIN_COLORS[5]
		and game.stage.aia._hair.albedo_color == Appearance.HAIR_COLORS[4]
		and game.stage.aia._hair_styles[1].visible,
		"the live figure uses the selected skin and hair colours")
	_check(game.stage.aia.torso.basis.x.length() < 0.243 and game.stage.aia.torso.mesh == aia_torso
		and game.stage.aia._breasts[0].scale.is_equal_approx(Appearance.AIA_BREAST_SIZES[0]),
		"Aia’s selected breast size is applied over her original torso")
	_check(game.stage.llem.torso.mesh == Figure._llem_body_mesh(4)
		and game.stage.llem.torso.basis.z.dot(Vector3.DOWN) > 0.0,
		"Llem’s selected abdomen faces forward when he lies face down")

	game.set_physics_process(false)
	var penis := game.stage.llem._penis
	var initial_attachment := penis.position - penis.basis.y * 0.5
	for frame in 25:
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2(0.44, -0.62), Vector2(0.42, 0.43))
	var attachment := penis.position - penis.basis.y * 0.5
	_check(penis.material_override == game.stage.llem._skin and penis.is_visible_in_tree()
		and attachment.is_equal_approx(game.stage.llem.torso.transform * Figure.PENIS_ATTACHMENT),
		"Llem’s anatomy follows the moving pelvis and uses his skin material")
	_check(attachment.distance_to(initial_attachment) > 0.05 and is_equal_approx(penis.basis.y.length(), Figure.PENIS_LENGTH),
		"the anatomy moves with the rig at a fixed proportion")
	_test_aia_touch(game)
	game.restart()
	for frame in 90:
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0.42, 0.5))
	_check(game.stage.aia._hands[1].position.distance_to(game.stage.llem._hands[1].position) < 0.09, "joined palms touch")
	for hand in 2:
		var forearm: MeshInstance3D = game.stage.aia._forearms[hand]
		_check(is_equal_approx(forearm.basis.y.length(), 0.285),
			"Aia’s forearm keeps its length when holding hand %d" % hand)

	game.encounter.advance(Encounter.LENGTH, 0.0)
	game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.hud._gallery.visible and game.hud._back.visible, "the anatomy lesson offers gallery and title buttons")
	game.hud._back.pressed.emit()
	_check(game.title.visible and game.title.appearances[0].skin == 5,
		"returning to the title retains appearance choices")
	game.queue_free()
	await process_frame


func _select_option(option: OptionButton, value: int) -> void:
	option.select(value)
	option.item_selected.emit(value)


func _test_weight_shapes() -> void:
	var aia := Figure.new()
	root.add_child(aia)
	var appearance := Appearance.new(false)
	aia.build(false, appearance)
	var torso_mesh := aia.torso.mesh
	var previous_size := Vector3.ZERO
	for weight in Appearance.WEIGHT_NAMES.size():
		appearance.weight = weight
		aia.apply_appearance(appearance)
		var left := aia._breasts[0]
		var right := aia._breasts[1]
		var size := left.scale
		var is_larger := size.x > previous_size.x and size.y > previous_size.y and size.z > previous_size.z
		_check(is_larger and size.is_equal_approx(right.scale), "Aia’s paired breast shapes grow at weight %d" % weight)
		_check(aia.torso.mesh == torso_mesh and left.get_parent() == aia.torso
			and right.get_parent() == aia.torso, "The breast shapes sit on the base torso at weight %d" % weight)
		previous_size = size
	aia.queue_free()

	var medium := Figure._llem_body_mesh(2)
	var medium_heavy := Figure._llem_body_mesh(3).get_aabb()
	var heavy := Figure._llem_body_mesh(4).get_aabb()
	_check(Figure._llem_body_mesh(0) == medium and Figure._llem_body_mesh(1) == medium,
		"Llem’s first three presets share the base torso contour")
	_check(medium_heavy.end.z > medium.get_aabb().end.z and heavy.end.z > medium_heavy.end.z,
		"Llem’s two heavier presets have progressively rounder bellies")


func _test_aia_touch(game: Main) -> void:
	for weight in Appearance.WEIGHT_NAMES.size():
		game.title.appearances[0].weight = weight
		game.begin()
		for placement in [Encounter.Hand.PALM, Encounter.Hand.BREAST, Encounter.Hand.BUTTOCK]:
			for frame in 56:
				game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0.42, 0.5))
			var rig := game.stage
			var palm := rig.llem._hands[1].position
			var cradle := rig.llem._hands[0].position - rig.aia.head.position
			_check(cradle.y < -0.05 and cradle.length() < 0.18, "left hand follows the head at weight %d" % weight)
			var target := rig.aia._hands[1].position
			if placement == Encounter.Hand.BREAST:
				target = rig.aia.torso.transform * rig.aia._breasts[1].position
			elif placement == Encounter.Hand.BUTTOCK:
				target = rig.aia.torso.transform * Vector3(0.96, -0.35, 0)
			_check(palm.distance_to(target) < 0.16, "right hand reaches placement %d at weight %d" % [placement, weight])
			game.encounter.cycle_hand(1)
	var before := game.stage._touch_pose
	game.restart()
	_check(game.stage._touch_pose != before, "a restart picks a different Aia hand placement")
	for pattern in Stage.AIA_TOUCH_POSES.size():
		game.restart()
		game.stage._touch_pose = pattern
		game.encounter.cycle_hand(1)
		for frame in 96:
			game.step(DT, Vector2.ZERO, Vector2.ZERO)
		for hand in 2:
			var on_arm := game.stage._body_touch[hand] > 0.98
			var palm: Vector3 = game.stage.aia._hands[hand].position
			var surface: Vector3 = game.stage._touch_frames[hand].origin
			_check(on_arm and palm.distance_to(surface) < 0.024,
				"Aia can rest hand %d on Llem’s arm in placement %d" % [hand, pattern])
	for frame in 447:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.stage._body_touch[0] > 0.98
		and game.stage._body_touch[1] > 0.98, "stillness preserves both touches")


func _tap_joy(button: JoyButton) -> void:
	_joy_button(button, true)
	await _frames(3)
	_joy_button(button, false)
	await _frames(3)


func _frames(count: int) -> void:
	for frame in count:
		await physics_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _joy_button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)


func _joy_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _until_answer(encounter: Encounter, pace: float = 0.0, depth: float = 0.5,
		angle: float = 0.0) -> void:
	var deadline := encounter.age + 8.0
	for frame in 480:
		if encounter._prompt == Encounter.Prompt.NONE:
			break
		encounter.advance(DT, pace, depth, angle)
	_check(encounter.age < deadline and encounter._prompt == Encounter.Prompt.NONE, "a voiced exchange finishes in time")


func _tick(encounter: Encounter, seconds: float, pace: float = 0.0, depth: float = 0.5,
		angle: float = 0.0, pressure: Vector2 = Vector2.ZERO, outward_speed: float = 0.0) -> void:
	for frame in ceili(seconds / DT):
		encounter.advance(DT, pace, depth, angle, pressure, false, outward_speed)


func _check(passed: bool, message: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", message)
