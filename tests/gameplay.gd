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
	_test_motion()
	_test_consent()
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
	print("Gameplay: %d checks, %d failures." % [_checks, _failures])
	quit(1 if _failures else 0)


func _test_motion() -> void:
	var motion := Motion.new()
	motion.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	motion.step(DT, Vector2(0.13, -0.13), Vector2(0.13, 0.13), Vector2.ZERO, Vector2.ZERO, true)
	_check(motion.offset == Vector3.ZERO and motion.yaw == 0.0, "stick drift stays in deadzone")
	var slow := motion.step(DT, Vector2.ZERO, Vector2(0.20, 0.0), Vector2.ZERO, Vector2.ZERO, true)
	motion.reset()
	motion.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	var fast := motion.step(DT, Vector2.ZERO, Vector2(0.24, 0.0), Vector2.ZERO, Vector2.ZERO, true)
	_check(slow > 0.0 and fast > slow, "a faster stick sweep gives faster motion")

	motion.reset()
	for frame in 61:
		motion.step(DT, Vector2(frame / 60.0, -frame / 60.0), Vector2.ZERO,
			Vector2.ZERO, Vector2.ZERO, true)
	_check(motion.yaw > 0.32 and motion.yaw <= Motion.TURN_LIMIT, "LX rotates within the yaw limit")
	_check(motion.offset.y > 0.08 and motion.offset.y <= Motion.TRAVEL.y, "LY lifts within range")

	for frame in 51:
		motion.step(DT, Vector2.ZERO, Vector2(0.0, -frame / 50.0),
			Vector2.ZERO, Vector2.ZERO, true)
	_check(motion.offset.x > 0.07 and motion.offset.z < -0.15, "RS movement uses the yaw-relative plane")
	_check(motion.depth() > 0.77, "fore-aft movement changes depth in the same plane")
	var before_release := motion.offset
	var coast := motion.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	_check(coast > 0.0, "releasing leaves a short inertial tail")
	for frame in 33:
		motion.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	var settled := motion.offset
	_check(settled.z <= before_release.z, "recentering does not produce a reverse stroke")
	var stopped := motion.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, true)
	_check(stopped < 0.0001, "released sticks stop")
	for frame in 60:
		motion.step(DT, Vector2.ZERO, Vector2(0.0, -1.0), Vector2.ZERO, Vector2.ZERO, true)
	_check(is_equal_approx(motion.offset.z, -Motion.TRAVEL.z), "a held stick stops at the travel limit")
	motion.step(DT, Vector2.ONE, Vector2.ONE, Vector2.ONE, Vector2.ONE, false)
	_check(motion.offset == Vector3.ZERO and motion.yaw == 0.0, "paused contact ignores motion")


func _test_consent() -> void:
	var encounter := Encounter.new()
	_tick(encounter, 7.8)
	_check(encounter.phase == Encounter.Phase.ACTIVE, "the opening gives time to read the controls")
	_tick(encounter, 0.35)
	_check(encounter.phase == Encounter.Phase.REST, "still sticks automatically enter a pause")
	_tick(encounter, 5.95)
	_check(encounter.phase == Encounter.Phase.REST and encounter.partner_paused,
		"Aia initiates the pause with no input")
	_check(encounter.holding_up_hand(), "Aia raises her hand during her request")
	encounter.check_in()
	_check(encounter.phase == Encounter.Phase.INVITATION and encounter.speaker == Encounter.Speaker.LLEM,
		"check-in during rest sends an invitation")
	_tick(encounter, 1.2, 1.0)
	_check(encounter.phase == Encounter.Phase.REST and encounter.line.contains("another moment"),
		"an early invitation can be declined while movement is disabled")
	_tick(encounter, 3.0)
	_check(encounter.phase == Encounter.Phase.REST, "elapsed time alone does not resume contact")
	encounter.check_in()
	_tick(encounter, 1.2)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.line.begins_with("Yes"),
		"a fresh invitation and explicit agreement resume contact")
	_tick(encounter, 3.7)
	_check(encounter.phase == Encounter.Phase.ACTIVE, "a short lull leaves room to settle")
	_tick(encounter, 0.45)
	_tick(encounter, 1.1, 0.8)
	_check(encounter.phase == Encounter.Phase.REST, "motion alone cannot resume an inactivity pause")
	encounter.check_in()
	_tick(encounter, 1.2)
	_check(encounter.phase == Encounter.Phase.ACTIVE, "player pause needs a new agreement too")

	var idle := Encounter.new()
	_tick(idle, Encounter.LENGTH - 1.0)
	_check(idle.phase == Encounter.Phase.REST, "the idle scene continues until the study-based clock expires")
	_tick(idle, 1.2)
	_check(idle.phase == Encounter.Phase.COMPLETE and is_equal_approx(idle.age, 324.0),
		"putting the controller down reaches the lesson at 5 minutes 24 seconds")


func _test_feedback() -> void:
	var encounter := Encounter.new()
	encounter.check_in()
	_tick(encounter, 0.9, 0.43)
	_check(encounter.line.contains("pace feels good"), "check-in dialogue reflects the pace")

	_tick(encounter, 13.3, 0.43)
	_tick(encounter, 3.0)
	encounter.check_in()
	_tick(encounter, 1.2)
	encounter.cycle_hand(1)
	_tick(encounter, 12.0, 0.43)
	_check(encounter.climax_at >= 28.0 and encounter.climax_weight() > 0.0,
		"comfortable movement after agreement can trigger the distinct cue")
	_tick(encounter, 4.2)
	_check(encounter.phase == Encounter.Phase.REST and encounter.climax_weight() == 0.0
		and encounter.rumble() == Vector2.ZERO, "inactivity ends contact and stops all cues")
	encounter.check_in()
	_tick(encounter, 1.2)
	_check(encounter.climax_weight() == 0.0, "interrupted cue does not restart with contact")

	var urgency := Encounter.new()
	_tick(urgency, 17.1, 1.0)
	urgency.check_in()
	_tick(urgency, 1.2, 1.0)
	_check(urgency.phase == Encounter.Phase.ACTIVE, "agreement still gates resuming after the first pause")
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
	for frame in 60:
		encounter.advance(DT, 0.98)
		report.record_step(DT, encounter, motion, Vector2.ZERO, true)
	_check(encounter.advice == Encounter.Advice.PACE, "fast check-in creates a measurable pace request")
	for frame in 63:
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
	_check(summary["paused_motion_input_s"] > 0.25 and summary["comfortable_movement_s"] > 0.0,
		"the report distinguishes paused input and comfortable movement")
	var path := report.save("test", encounter.age)
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if not path.is_empty() else null
	_check(saved is Dictionary and saved["schema_version"] == 2, "the report saves locally as valid JSON")


func _test_recovery_feedback() -> void:
	var slow := Encounter.new()
	slow.check_in()
	_tick(slow, 0.9, 0.08)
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
	_tick(still, 0.9)
	_check(still.advice == Encounter.Advice.NONE, "stillness alone leaves room to pause")

	var alignment := Encounter.new()
	var report := EncounterReport.new()
	var motion := Motion.new()
	_tick(alignment, 1.25, 0.38, 0.77)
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
	_tick(requested, 0.85, 0.38, 0.77)
	_check(requested.advice == Encounter.Advice.DEPTH, "a check-in can request alignment before a sustained miss")
	_tick(requested, 0.80, 0.38, 0.53, 0.10)
	_check(requested.line == "That feels better.", "Aia can acknowledge a correction to her specific advice")

	var strokes := Encounter.new()
	for frame in 600:
		var depth := 0.58 + 0.17 * sin(frame * DT * TAU * 0.73)
		strokes.advance(DT, 0.35, depth, 0.10)
	_check(strokes.alignment_confirmed_at == -INF, "ordinary strokes across the advice band do not repeat alignment feedback")


func _test_disengagement() -> void:
	var opening := Encounter.new()
	_tick(opening, 0.90, 0.98, 0.01, -Motion.TURN_LIMIT, Vector2.ZERO, 0.72)
	_check(opening.phase == Encounter.Phase.ACTIVE, "a fast full pullback at the opening leaves contact active")
	opening.check_in()
	_tick(opening, 0.85, 0.38, 0.01)
	_check(opening.phase == Encounter.Phase.ACTIVE and opening.line.contains("deeper"),
		"shallow movement is available for preference feedback")

	var encounter := Encounter.new()
	encounter.age = 312.0
	encounter.partner_paused = true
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
	_tick(encounter, 0.55)
	_check(encounter.phase == Encounter.Phase.ACTIVE and encounter.line.begins_with("Yes")
		and is_equal_approx(encounter.alignment_fit(), 1.0) and encounter.preferred_depth() == Encounter.RESUME_DEPTH,
		"Aia’s agreement restores contact at her current alignment")


func _test_partner_touches() -> void:
	var touch := Encounter.new()
	touch.check_in()
	_tick(touch, 0.9, 0.42, 0.88)
	_check(touch.line.contains("shallower"), "a check-in can respond to depth")
	touch.check_in()
	_tick(touch, 0.9, 0.42, 0.52, -0.29)
	_check(touch.line.contains("to your right"), "a check-in can respond to yaw")

	touch.affirm()
	_check(touch.speaker == Encounter.Speaker.LLEM and touch.line.contains("like being close"),
		"affirmation gives a spoken positive line")
	var affirmation := touch.line
	_check(touch.kiss() and touch.line == affirmation, "Kiss starts during active contact without interrupting dialogue")
	_tick(touch, 0.18, 0.38)
	_check(touch.kiss_weight() > 0.0 and not touch.kiss(), "the active kiss animation runs to completion")
	_tick(touch, 4.2)
	_check(touch.kiss_weight() == 0.0 and touch.phase == Encounter.Phase.REST,
		"the kiss resolves and still sticks enter rest")
	_check(not touch.kiss() and touch.phase == Encounter.Phase.REST, "Kiss cannot resume paused contact")

	var hands := Encounter.new()
	hands.cycle_hand(0)
	_check(hands.hands[0] == Encounter.Hand.WIDE and hands.hands[1] == Encounter.Hand.SHOULDER,
		"each bumper changes only its own hand")
	hands.cycle_hand(0)
	hands.cycle_hand(1)
	hands.cycle_hand(1)
	_check(hands.joined == [false, false], "offering a palm waits for acceptance")
	_tick(hands, 0.95, 0.0, 0.5, 0.0, Vector2(0.25, 0.16))
	_check(hands.joined == [true, true], "Aia can accept each hand independently")
	_tick(hands, 1.5, 0.34, 0.5, 0.0, Vector2(0.28, 0.14))
	_check(hands.line.contains("firmer with your right hand"),
		"Aia volunteers a request for firmer pressure on a specific hand")
	_tick(hands, 3.35, 0.34, 0.5, 0.0, Vector2(0.63, 0.42))
	_check(hands.joined == [true, true] and hands.line.contains("Softer with your left hand"),
		"Aia volunteers a request for gentler pressure before withdrawing")
	_tick(hands, 0.2, 0.0, 0.5, 0.0, Vector2(0.87, 0.30))
	_check(hands.joined == [false, true] and hands.line.contains("left hand"),
		"excess left pressure releases the left hand only")
	_tick(hands, 0.2, 0.0, 0.5, 0.0, Vector2(0.10, 0.94))
	_check(hands.joined == [false, false] and hands.line.contains("right hand"),
		"excess right pressure releases the right hand without regrasping the left")

	var placement := Encounter.new()
	_tick(placement, 17.1)
	placement.check_in()
	_tick(placement, 1.2)
	_tick(placement, 2.85, 0.33)
	_check(placement.line.contains("wider on your right"), "Aia volunteers a specific hand placement")
	placement.cycle_hand(1)
	_check(placement.line.contains("more room"), "Aia responds to a wider brace")


func _test_controls() -> void:
	Input.set_use_accumulated_input(false)
	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.begin()
	await _frames(3)
	_key(KEY_Q, true)
	await _frames(7)
	_key(KEY_Q, false)
	await _frames(2)
	_check(is_equal_approx(game._grip.x, 0.18) and game._grip.y == 0.0,
		"keyboard pressure stays at the selected level on its own hand")
	_key(KEY_W, true)
	_key(KEY_UP, true)
	await _frames(15)
	_key(KEY_W, false)
	_key(KEY_UP, false)
	_check(game.motion.offset.y > 0.0 and game.motion.offset.z < 0.0, "W and arrow keys move the normal scene")
	game.set_physics_process(false)
	for frame in 270:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.set_physics_process(true)
	_check(game.encounter.phase == Encounter.Phase.REST, "still sticks pause the normal scene")
	_key(KEY_SPACE, true)
	await _frames(3)
	_key(KEY_SPACE, false)
	_check(game.encounter.phase == Encounter.Phase.INVITATION, "Space requests a resume")
	await _frames(72)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE, "invitation is answered in the normal scene")
	_key(KEY_R, true)
	await _frames(3)
	_key(KEY_R, false)
	_check(game.encounter.age < 0.1 and game.motion.offset == Vector3.ZERO, "R resets pose and clock")

	_joy_axis(JOY_AXIS_LEFT_X, 0.35)
	await _frames(3)
	_joy_axis(JOY_AXIS_LEFT_X, 0.8)
	await _frames(10)
	_check(game.motion.yaw > 0.0, "simulated LX reaches the scene motion controller")
	_joy_axis(JOY_AXIS_LEFT_X, 0.0)
	_joy_button(JOY_BUTTON_A, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_A, false)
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
	_joy_button(JOY_BUTTON_LEFT_SHOULDER, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_LEFT_SHOULDER, false)
	_check(game.encounter.hands[0] == Encounter.Hand.WIDE, "LB/L1 cycles the left hand")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.45)
	await _frames(13)
	_check(game._grip.x > 0.35 and game._grip.y == 0.0, "LT/L2 applies proportional left pressure")
	_joy_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.63)
	await _frames(15)
	_check(game._grip.x == 0.0 and game._grip.y > 0.55, "RT/R2 applies proportional right pressure")
	_joy_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_joy_button(JOY_BUTTON_X, true)
	await _frames(3)
	_joy_button(JOY_BUTTON_X, false)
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
	_key(KEY_DOWN, true)
	await _frames(65)
	_key(KEY_DOWN, false)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.motion.depth() <= Encounter.SLIP_DEPTH_LIMIT,
		"the original opening pullback reaches full travel without slipping")
	game.restart()
	game.encounter.age = 312.0
	game.encounter.partner_paused = true
	game.encounter.partner_agreed = true
	game.encounter.finish_committed = true
	game.encounter.arousal = 0.84
	for frame in 64:
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2(0.66, -0.75), Vector2(0.85, 0.0))
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.motion.offset.y > 0.11 and game.motion.yaw > 0.40,
		"combined side shift, lift and full yaw remain active even with late arousal")
	game.motion.reset()
	game.motion.align_to(0.33, game.encounter.preferred_yaw())
	for frame in 15:
		_joy_axis(JOY_AXIS_RIGHT_Y, frame / 14.0)
		await _frames(1)
	_joy_axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _frames(37)
	_check(game.encounter.phase == Encounter.Phase.DISENGAGED and game.stage._separation > 0.8,
		"a fast late gamepad pullback separates the figures in the playable scene")
	await _tap_joy(JOY_BUTTON_B)
	_check(game.encounter.phase == Encounter.Phase.REJOIN_INVITATION, "B/Circle sends the invitation after disengagement")
	await _frames(86)
	_check(game.encounter.phase == Encounter.Phase.ACTIVE and game.stage._separation < 0.4
		and is_equal_approx(game.motion.depth(), game.encounter.preferred_depth())
		and is_equal_approx(game.motion.yaw, game.encounter.preferred_yaw()), "rejoining resets the playable pose to Aia’s preference")

	_key(KEY_DOWN, true)
	await _frames(68)
	_key(KEY_DOWN, false)
	await _frames(3)
	_key(KEY_J, true)
	await _frames(3)
	_key(KEY_J, false)
	_check(game.encounter.phase == Encounter.Phase.REJOIN_INVITATION, "J sends the same rejoin invitation")
	await _frames(72)
	var report := game._report.snapshot("test", game.encounter.age)
	var summary: Dictionary = report["summary"]
	var slips: Array = report["events"].filter(func(event: Dictionary) -> bool: return event["type"] == "disengaged")
	_check(report["actions"].get("rejoin_invitation", 0) == 2 and summary["disengagements"] == 2
		and summary["rejoin_agreements"] == 2 and summary["disengaged_s"] > 2.0,
		"the playable reports count disengagements, invitations, agreements and time apart")
	_check(slips.size() == 2 and slips[0]["cause"] == "withdrawal" and slips[0]["depth"] <= Encounter.SLIP_DEPTH_LIMIT
		and slips[0]["outward_speed"] >= Encounter.SLIP_MIN_OUTWARD_SPEED and slips[0]["arousal"] >= Encounter.SLIP_MIN_AROUSAL,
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
	for frame in 1030:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.encounter.check_in()
	for frame in 72:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	game.encounter.cycle_hand(1)
	var played := false
	for frame in 1600:
		var sweep := sin(frame * DT * TAU * 0.75) * 0.45
		game.step(DT, Vector2.ZERO, Vector2(0.0, sweep))
		if game._climax_audio.playing:
			played = true
			break
	_check(played, "a comfortable analog playthrough reaches the audible partner cue")
	for frame in 270:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.encounter.phase == Encounter.Phase.REST and not game._climax_audio.playing,
		"the native scene stops the cue when still sticks enter rest")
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
	for hand in 2:
		game.encounter.cycle_hand(hand)
		game.encounter.cycle_hand(hand)
	for frame in 91:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
	_check(game.encounter.joined == [true, true], "both hand offers reach the joined pose")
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
	var before := game.stage._touch_pose
	game.restart()
	_check(game.stage._touch_pose != before, "a restart picks a different Aia hand placement")
	for pattern in Stage.AIA_TOUCH_POSES.size():
		game.restart()
		game.stage._touch_pose = pattern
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
	_check(game.encounter.phase == Encounter.Phase.REST and game.stage._body_touch[0] < 0.01
		and game.stage._body_touch[1] < 0.01, "Aia withdraws both touches during a pause")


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


func _tick(encounter: Encounter, seconds: float, pace: float = 0.0, depth: float = 0.5,
		angle: float = 0.0, pressure: Vector2 = Vector2.ZERO, outward_speed: float = 0.0) -> void:
	for frame in ceili(seconds / DT):
		encounter.advance(DT, pace, depth, angle, pressure, false, outward_speed)


func _check(passed: bool, message: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
		printerr("FAIL: ", message)
