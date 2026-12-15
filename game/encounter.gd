extends RefCounted

const Speech := preload("res://game/speech.gd")

enum Phase { ACTIVE, COMPLETE, DISENGAGED, REJOIN_INVITATION }
enum Speaker { AIA, LLEM }
enum Hand { SHOULDER, WIDE, OFFER }
enum Prompt { NONE, CHECK_IN, AFFIRM, REJOIN }
enum Advice { NONE, PACE, DEPTH, YAW, WIDER_RIGHT, LEFT_GENTLER, RIGHT_GENTLER, LEFT_FIRMER, RIGHT_FIRMER, FASTER }

const LENGTH := 324.0
const SPACE_REQUEST_AFTER := 23.0
const STAY_STILL_AFTER := 6.0
const RHYTHM_REQUEST_AFTER := 13.0
const RHYTHM_REQUEST_INTERVAL := 83.0
const RHYTHM_REQUEST_WINDOW := 17.0
const KISS_LENGTH := 1.8
const CLIMAX_CUE_LENGTH := 3.1
const EARLIEST_CLIMAX := 28.0

const START_DEPTH := 0.53
const LATER_DEPTH := 0.46
const START_YAW := 0.10
const LATER_YAW := -0.08
const DEPTH_ERROR_BAND := Vector2(0.14, 0.38)
const YAW_ERROR_BAND := Vector2(0.18, 0.49)
const COMFORT_PACE := Vector2(0.12, 0.72)
const MIN_MOVING_PACE := 0.04
const PACE_TIME := 0.18
const TURN_GAP := 0.23
const CORRECTION_HOLD := 0.75
const COMFORT_FIT_MIN := 0.63
const RELAXED_SECONDS_REQUIRED := 6.0
const RELAXED_TIME_LOSS := 0.38
const GRIP_MIN := Vector2(0.22, 0.31)
const GRIP_MAX := Vector2(0.55, 0.65)
const GRIP_RELEASE_MARGIN := 0.21
const STRAIN_RATE := 0.78
const FEEDBACK_DEEP_ERROR := 0.16
const FEEDBACK_SHALLOW_ERROR := 0.19
const FEEDBACK_YAW_ERROR := 0.21
const SLOW_FEEDBACK_HOLD := 1.35
const ALIGNMENT_MISS_HOLD := 1.2
const ALIGNMENT_CONFIRM_HOLD := 0.75
const ALIGNMENT_CONFIRM_COOLDOWN := 6.5

const SLIP_DEPTH_LIMIT := 0.04
const SLIP_MIN_OUTWARD_SPEED := 0.32
const SLIP_MIN_AROUSAL := 0.80

const BASE_AROUSAL := 0.10
const AROUSAL_PACE_GAIN := 0.0117
const AROUSAL_PACE_DRAG := 0.00185
const AROUSAL_IDLE_RECOVERY := 0.00370
const AROUSAL_REST_RECOVERY := 0.00850
const MAX_PACE_AROUSAL := 0.76
const FINISH_COMMIT_AROUSAL := 0.56
const FINISH_RAMP_TIME := 45.0

var phase := Phase.ACTIVE
var age := 0.0
var speaker := Speaker.AIA
var line := "I’m ready. Let’s start gently."
var dialogue_revision := 0
var spoken_at := 0.0
var speech_until := Speech.duration(line)
var warmth := 0.0
var tension := 0.0
var positive_at := -INF
var request := Advice.NONE
var rhythm := 0.0
var pace_goal := 0.0
var request_outcome := ""
var advice := Advice.NONE
var pace := 0.0
var comfort := 0.68
var relaxed := false
var arousal := BASE_AROUSAL
var finish_committed := false
var climax_at := -INF
var alignment_confirmed_at := -INF
var hands: Array[Hand] = [Hand.SHOULDER, Hand.SHOULDER]
var joined: Array[bool] = [false, false]

var _reaction_due := 2.0
var _good_run := 0.0
var _kiss_reply := INF
var _last_kiss_reply := -INF
var _next_peak_line := INF
var _confirmation := 0.0
var _choices: Dictionary = {}
var _waiting_words := ""
var _followup := ""
var _followup_at := INF
var _moving_time := 0.0
var _next_change := RHYTHM_REQUEST_AFTER
var _goal_until := INF
var _offer_pending := false
var _guide_depth := 0.5
var _next_request_repeat := 0.0
var _reply_kind := ""
var _reply_at := INF
var _prompt := Prompt.NONE
var _comfortable_motion := 0.0
var _spoken_idle := false
var _gesture_until := -INF
var _climax_interrupted := false
var _kiss_at := -INF
var _offer_at: Array[float] = [INF, INF]
var _next_feedback_at := 2.75
var _strain := 0.0
var _slow_motion := 0.0
var _alignment_outside_time := 0.0
var _alignment_recovery_time := 0.0
var _alignment_pending := false
var _firm_hand := -1
var _light_hand := -1
var _depth := 0.5
var _angle := 0.0
var _idle := 0.0


func check_in() -> bool:
	if phase != Phase.ACTIVE or _prompt != Prompt.NONE:
		return false
	var words := _pick(["How does this feel?", "You doing okay?", "How’s that?",
		"Anything you’d like me to change?", "Do you like it like this?"])
	if request != Advice.NONE and age - spoken_at > 2.0:
		words = "Does that feel better?"
	_ask(Prompt.CHECK_IN, words)
	return true


func request_rejoin() -> bool:
	if phase != Phase.DISENGAGED or _prompt != Prompt.NONE:
		return false
	phase = Phase.REJOIN_INVITATION
	_ask(Prompt.REJOIN, "Would you like to try again?")
	return true


func is_disengaged() -> bool:
	return phase in [Phase.DISENGAGED, Phase.REJOIN_INVITATION]


func affirm() -> bool:
	if phase not in [Phase.ACTIVE, Phase.DISENGAGED] or _prompt != Prompt.NONE:
		return false
	if phase == Phase.ACTIVE:
		var words := _pick(["I like being close to you.", "I’m glad I’m here with you.",
			"I love your smile.", "I love being here, just the two of us.",
			"I love looking at you.", "I’m here with you."])
		_ask(Prompt.AFFIRM, words)
	else:
		_ask(Prompt.AFFIRM, _pick(["Take your time. I’m here.", "We’ve got time."]))
	return true


func kiss() -> bool:
	if phase == Phase.ACTIVE and age - _kiss_at >= KISS_LENGTH:
		_kiss_at = age
		if age - _last_kiss_reply > 17.0:
			_kiss_reply = age + KISS_LENGTH + 0.18
		return true
	return false


func cycle_hand(hand: int) -> void:
	if phase != Phase.ACTIVE:
		return
	hands[hand] = ((int(hands[hand]) + 1) % Hand.size()) as Hand
	joined[hand] = false
	_offer_at[hand] = INF
	if (hand == 0 and request == Advice.LEFT_FIRMER) or (hand == 1 and request == Advice.RIGHT_FIRMER):
		_clear_request("withdrawn")
	if hands[hand] == Hand.OFFER:
		# Two bumpers can arrive on neighboring ticks. Treat palms offered
		# during the same question as a single turn, with independent grips.
		if _offer_at[1 - hand] < INF:
			_offer_at[hand] = _offer_at[1 - hand]
		else:
			_offer_pending = true
			_service_offers()
	elif hand == 1 and hands[hand] == Hand.WIDE and _moving_time >= SPACE_REQUEST_AFTER:
		if request == Advice.WIDER_RIGHT:
			_confirmation = 0.0
		elif _can_talk() and age - positive_at > 3.0:
			_respond("That gives my shoulder more room. Thanks.")


func _service_offers() -> void:
	if not _offer_pending or not _can_talk() or phase != Phase.ACTIVE:
		return
	_offer_pending = false
	var offering := false
	for hand in 2:
		if hands[hand] == Hand.OFFER and not joined[hand] and _offer_at[hand] == INF:
			offering = true
	if not offering:
		return
	_say(Speaker.LLEM, _pick(["Would you like to hold my hand?", "Want to hold hands?"]))
	for hand in 2:
		if hands[hand] == Hand.OFFER and not joined[hand]:
			_offer_at[hand] = speech_until + TURN_GAP


func advance(delta: float, movement_pace: float, depth: float = 0.5, angle: float = 0.0,
		grip: Vector2 = Vector2.ZERO, has_motion_input: bool = false, outward_speed: float = 0.0) -> void:
	if phase == Phase.COMPLETE:
		return
	age = minf(age + delta, LENGTH)
	if age >= LENGTH:
		_complete()
		return

	_depth = depth
	_angle = angle
	_guide_depth = lerpf(_guide_depth, depth, 1.0 - exp(-delta / 0.58))
	_start_question()
	if phase == Phase.ACTIVE:
		_service_offers()
		if not _slipped_out(outward_speed):
			_update_active(delta, movement_pace, grip, has_motion_input)
	else:
		pace = 0.0
		comfort = move_toward(comfort, 0.54, delta * 0.65)
		arousal = move_toward(arousal, BASE_AROUSAL, delta * AROUSAL_REST_RECOVERY)
		warmth = move_toward(warmth, 0.0, delta * 2.5)
		tension = move_toward(tension, 0.0, delta * 1.5)

	if age >= _reply_at and kiss_weight() < 0.1:
		_answer()


func peak_active() -> bool:
	return phase == Phase.ACTIVE and not _climax_interrupted and age - climax_at < CLIMAX_CUE_LENGTH


func climax_weight() -> float:
	if not peak_active():
		return 0.0
	var elapsed := age - climax_at
	return smoothstep(0.0, 0.65, elapsed) * (1.0 - smoothstep(1.35, CLIMAX_CUE_LENGTH, elapsed))


func kiss_weight() -> float:
	if phase != Phase.ACTIVE or age - _kiss_at >= KISS_LENGTH:
		return 0.0
	var elapsed := age - _kiss_at
	return smoothstep(0.0, 0.48, elapsed) * (1.0 - smoothstep(1.10, KISS_LENGTH, elapsed))


func holding_up_hand() -> bool:
	return is_disengaged() and age < _gesture_until


func alignment_fit() -> float:
	var depth_fit := 1.0 - smoothstep(DEPTH_ERROR_BAND.x, DEPTH_ERROR_BAND.y, absf(_depth - preferred_depth()))
	var yaw_fit := 1.0 - smoothstep(YAW_ERROR_BAND.x, YAW_ERROR_BAND.y, absf(_angle - preferred_yaw()))
	return minf(depth_fit, yaw_fit)


func grip_comfortable() -> bool:
	return _firm_hand < 0 and _light_hand < 0


func advice_followed(which: Advice, grip: Vector2) -> bool:
	match which:
		Advice.PACE, Advice.FASTER:
			if pace_goal > 0.0:
				if pace <= MIN_MOVING_PACE or rhythm < COMFORT_PACE.x or rhythm > COMFORT_PACE.y:
					return false
				return rhythm <= pace_goal if which == Advice.PACE else rhythm >= pace_goal
			return pace >= COMFORT_PACE.x and pace <= COMFORT_PACE.y
		Advice.DEPTH:
			return _within_depth_range()
		Advice.YAW:
			return _within_yaw_range()
		Advice.WIDER_RIGHT:
			return not needs_right_space()
		Advice.LEFT_GENTLER:
			return grip.x <= GRIP_MAX.x
		Advice.RIGHT_GENTLER:
			return grip.y <= GRIP_MAX.y
		Advice.LEFT_FIRMER:
			return joined[0] and grip.x >= GRIP_MIN.x and grip.x <= GRIP_MAX.x
		Advice.RIGHT_FIRMER:
			return joined[1] and grip.y >= GRIP_MIN.y and grip.y <= GRIP_MAX.y
	return false


func rumble() -> Vector2:
	if phase != Phase.ACTIVE or arousal <= 0.33:
		return Vector2.ZERO
	var strength := smoothstep(0.33, 1.0, arousal)
	var pulse := 0.34 + 0.66 * pow(0.5 + 0.5 * cos(age * TAU * 1.65), 2.0)
	var beat := lerpf(pulse, 1.0, strength * 0.84)
	return Vector2(strength * beat, strength * strength * beat * 0.88)


func _slipped_out(outward_speed: float) -> bool:
	if _depth > SLIP_DEPTH_LIMIT or outward_speed < SLIP_MIN_OUTWARD_SPEED or arousal < SLIP_MIN_AROUSAL:
		return false
	_gesture_until = age + 1.6
	_disengage()
	return true


func _update_active(delta: float, movement_pace: float, grip: Vector2, has_motion_input: bool) -> void:
	if has_motion_input or movement_pace > MIN_MOVING_PACE:
		_idle = 0.0
	else:
		_idle += delta
	if (_idle >= STAY_STILL_AFTER and _moving_time > 1.0 and not _spoken_idle
			and _can_talk(2.0) and request == Advice.NONE and tension < 0.3):
		_spoken_idle = true
		_say(Speaker.AIA, _pick(["We can stay like this.", "It’s nice just being close like this."]))

	# Average measured speed over a reversal. Direction changes should not
	# read as repeated stops, nor should a single fast frame prompt a request.
	pace = lerpf(pace, movement_pace, 1.0 - exp(-delta / PACE_TIME))
	rhythm = lerpf(rhythm, pace, 1.0 - exp(-delta / 0.66))
	if pace > MIN_MOVING_PACE:
		_moving_time += delta
	var pace_ok := pace >= COMFORT_PACE.x and pace <= COMFORT_PACE.y
	var fit := alignment_fit()
	_update_hands(grip)
	var hands_ok := grip_comfortable() and not needs_right_space()
	relaxed = pace_ok and fit > COMFORT_FIT_MIN and hands_ok
	var desired_comfort := 0.90 if relaxed else lerpf(0.70, 0.21, smoothstep(COMFORT_PACE.y, 1.0, pace))
	desired_comfort = minf(desired_comfort, lerpf(0.27, 0.96, fit))
	if not hands_ok:
		desired_comfort = minf(desired_comfort, 0.64)
	comfort = move_toward(comfort, desired_comfort, delta * 0.52)

	var misaligned := not _within_guide_depth() or not _within_yaw_range()
	var stressed := rhythm > COMFORT_PACE.y or misaligned or not hands_ok
	_strain = move_toward(_strain, 1.0 if stressed else 0.0, delta * (STRAIN_RATE if stressed else 1.3))
	_slow_motion = _slow_motion + delta if _moving_slowly() and not stressed else 0.0
	# These two continuous responses drive posture immediately. Dialogue has
	# longer thresholds, so a wobble doesn't turn into a spoken instruction.
	var waiting_for_change := pace_goal > 0.0 and not advice_followed(request, grip)
	var strain_target := 1.0 if stressed else (0.44 if waiting_for_change else 0.0)
	tension = lerpf(tension, strain_target, 1.0 - exp(-delta * 4.5))
	var positive := relaxed and not misaligned and rhythm <= COMFORT_PACE.y and not waiting_for_change
	warmth = move_toward(warmth, 1.0 if positive else 0.0, delta * (2.5 if positive else 1.55))
	_good_run = clampf(_good_run + delta * (1.0 if positive else -0.85), 0.0, 15.0)
	_comfortable_motion = maxf(0.0, _comfortable_motion + delta * (1.0 if relaxed else -RELAXED_TIME_LOSS))

	_update_alignment_confirmation(delta, hands_ok and pace_ok and request == Advice.NONE)
	_update_request(delta, grip)
	var needs_guidance := _strain >= 1.0 or _slow_motion >= SLOW_FEEDBACK_HOLD
	# A recurring miss at every turnaround may never reach the continuous
	# hold threshold. Offer occasional guidance if no exchange has taken place.
	needs_guidance = needs_guidance or (stressed and age - speech_until > 14.0)
	if _idle < 1.0 and _can_talk(0.6) and age >= _next_feedback_at and needs_guidance:
		_give_feedback(false)
	_update_reactions(positive)

	var change := pace * AROUSAL_PACE_GAIN - AROUSAL_PACE_DRAG if pace > 0.16 else -AROUSAL_IDLE_RECOVERY
	arousal = clampf(arousal + delta * change, BASE_AROUSAL, MAX_PACE_AROUSAL)
	if arousal >= FINISH_COMMIT_AROUSAL:
		finish_committed = true
	if finish_committed:
		var approaching := smoothstep(LENGTH - FINISH_RAMP_TIME, LENGTH, age)
		arousal = maxf(arousal, approaching)


func _update_request(delta: float, grip: Vector2) -> void:
	if request == Advice.NONE:
		return
	if age >= _goal_until:
		_clear_request("expired")
		return
	_confirmation = _confirmation + delta if advice_followed(request, grip) else 0.0
	if _confirmation + 0.00001 < CORRECTION_HOLD:
		return
	var addressed := request
	_clear_request("resolved")
	if addressed in [Advice.DEPTH, Advice.YAW]:
		# The alignment response waits until both axes are back in range.
		return
	if addressed == Advice.WIDER_RIGHT:
		_reply_kind = "room"
	elif addressed in [Advice.PACE, Advice.FASTER]:
		_reply_kind = "pace"
	elif joined[0] or joined[1]:
		_reply_kind = "grip"
	else:
		_reply_kind = "release"
	positive_at = age


func _clear_request(outcome: String = "") -> void:
	request_outcome = outcome
	request = Advice.NONE
	pace_goal = 0.0
	_goal_until = INF
	_confirmation = 0.0
	_next_request_repeat = 0.0


func _change_rhythm() -> void:
	# Ask for a small variation relative to the rhythm the player actually
	# established. A suggestion never changes travel, speed or input mapping.
	_next_change = _moving_time + RHYTHM_REQUEST_INTERVAL
	var slower := rhythm >= 0.32
	if slower:
		_say(Speaker.AIA, _pick(["Just a little slower, please.", "Slow down with me a little?"]), Advice.PACE)
	else:
		_say(Speaker.AIA, _pick(["A little quicker, maybe?", "Could we pick up the pace a bit?"]), Advice.FASTER)
	pace_goal = rhythm * (0.85 if slower else 1.17)
	_goal_until = age + RHYTHM_REQUEST_WINDOW


func _after(words: String) -> void:
	_followup = words
	_followup_at = speech_until + randf_range(0.28, 0.50)


func _update_reactions(positive: bool) -> void:
	if not _can_talk():
		return
	if age >= _followup_at:
		var words := _followup
		var timely := age < _followup_at + 0.50
		_followup_at = INF
		if timely and tension < 0.30:
			_say(Speaker.LLEM, words)
			return
	if age >= _next_peak_line:
		_next_peak_line = INF
		if positive and tension < 0.3:
			_respond("Oh, that’s lovely.")
		return
	if _reply_kind != "":
		var kind := _reply_kind
		_reply_kind = ""
		if (tension > 0.45 and kind != "room") or age - positive_at > 3.6:
			return
		match kind:
			"room":
				_respond("That gives my shoulder more room. Thanks.")
				_after("Of course.")
			"pace":
				if positive:
					_respond(_pick(["Yeah, that’s the pace I meant.", "There you go. Stay with me.", "That’s just right."]))
			"grip":
				if grip_comfortable():
					_respond(_pick(["That hold feels good.", "Yeah, hold my hand like that.", "I like having your hand in mine."]))
			"release":
				_respond("Thanks for listening.")
		return
	if age >= _kiss_reply:
		if age - _kiss_reply < 1.5 and tension < 0.2 and _can_talk(0.45):
			_last_kiss_reply = age
			_kiss_reply = INF
			_respond(_pick(["I love that kiss.", "That was sweet.", "I could kiss you all day."]))
			if line == "I could kiss you all day.":
				_after("Me too.")
		elif age - _kiss_reply > 1.5:
			_kiss_reply = INF
		return
	if not positive or warmth < 0.72 or request != Advice.NONE or not _can_talk(0.9):
		return
	if _moving_time >= _next_change and rhythm >= 0.15 and _good_run >= 3.0 and age - _kiss_at > 3.0:
		_change_rhythm()
		return
	if age >= EARLIEST_CLIMAX and _comfortable_motion >= RELAXED_SECONDS_REQUIRED and climax_at == -INF:
		climax_at = age
		_next_peak_line = age + CLIMAX_CUE_LENGTH + 0.12
		_reaction_due = age + 15.0
		return
	if age < _reaction_due or _good_run < 0.95 or age - _kiss_at < KISS_LENGTH or tension > 0.3:
		return
	if (joined[0] or joined[1]) and age - positive_at > 24.0:
		_respond(_pick(["That hold feels good.", "Yeah, hold my hand like that.", "I like having your hand in mine."]))
	elif _good_run > 10.0:
		_respond(_pick(["I like this rhythm.", "I love the way you look at me.",
			"I love it when we find that rhythm together.", "Stay with that for a bit.",
			"I like that we can take our time.", "I can feel us moving together.", "Just like that."]))
	else:
		_respond(_pick(["Yeah, like that.", "Oh, that’s nice.", "Right here is good.", "There. That’s it.", "Just like that.", "There we are."]))


func _respond(words: String) -> void:
	positive_at = age
	_reaction_due = age + randf_range(14.0, 23.0)
	_next_feedback_at = maxf(_next_feedback_at, age + 2.0)
	_say(Speaker.AIA, words)


func _update_alignment_confirmation(delta: float, can_speak: bool) -> void:
	if not _within_depth_range() or not _within_yaw_range():
		_alignment_outside_time += delta
		_alignment_pending = _alignment_pending or _alignment_outside_time >= ALIGNMENT_MISS_HOLD
		_alignment_recovery_time = 0.0
		return
	_alignment_outside_time = 0.0
	if not _alignment_pending:
		return
	_alignment_recovery_time += delta
	if (can_speak and _within_guide_depth() and _can_talk()
			and _alignment_recovery_time >= ALIGNMENT_CONFIRM_HOLD
			and age - alignment_confirmed_at >= ALIGNMENT_CONFIRM_COOLDOWN):
		_alignment_pending = false
		alignment_confirmed_at = age
		_respond(_pick(["That feels better.", "There. That’s it.", "That’s easier. Thank you.", "That’s so much better."]))


func _within_guide_depth() -> bool:
	var error := _guide_depth - preferred_depth()
	return error >= -FEEDBACK_SHALLOW_ERROR and error <= FEEDBACK_DEEP_ERROR


func _within_depth_range() -> bool:
	var error := _depth - preferred_depth()
	return error >= -FEEDBACK_SHALLOW_ERROR and error <= FEEDBACK_DEEP_ERROR


func _within_yaw_range() -> bool:
	return absf(_angle - preferred_yaw()) <= FEEDBACK_YAW_ERROR


func _moving_slowly() -> bool:
	return pace > MIN_MOVING_PACE and pace < COMFORT_PACE.x


func _update_hands(grip: Vector2) -> void:
	_firm_hand = -1
	_light_hand = -1
	for hand in 2:
		var strength := grip[hand]
		var firm := GRIP_MAX[hand]
		var light := GRIP_MIN[hand]
		if joined[hand] and strength > firm:
			_firm_hand = hand
			if strength >= firm + GRIP_RELEASE_MARGIN:
				joined[hand] = false
				if age - climax_at < CLIMAX_CUE_LENGTH:
					_climax_interrupted = true
					_next_peak_line = INF
				_cancel_prompt()
				_ask_for_gentler_grip(hand)
				_next_feedback_at = age + 5.0
		elif joined[hand] and strength < light:
			_light_hand = hand
	if not _can_talk():
		return
	var answered := false
	var accepted := false
	for hand in 2:
		if not joined[hand] and age >= _offer_at[hand]:
			answered = true
			_offer_at[hand] = INF
			if comfort >= 0.51 and grip[hand] <= GRIP_MAX[hand]:
				joined[hand] = true
				accepted = true
	if answered:
		_say(Speaker.AIA, "Yes. I’d like that." if accepted else "I’d rather keep my hand here.")
		_next_feedback_at = speech_until + 0.6


func needs_right_space() -> bool:
	return _moving_time >= SPACE_REQUEST_AFTER and hands[1] == Hand.SHOULDER


func preferred_depth() -> float:
	return lerpf(START_DEPTH, LATER_DEPTH, smoothstep(25.0, 40.0, _moving_time))


func preferred_yaw() -> float:
	return lerpf(START_YAW, LATER_YAW, smoothstep(25.0, 40.0, _moving_time))


func _give_feedback(asked: bool = true) -> void:
	var which := Advice.NONE
	var words: Array = []
	if _firm_hand >= 0:
		which = Advice.LEFT_GENTLER if _firm_hand == 0 else Advice.RIGHT_GENTLER
	elif _light_hand == 0:
		which = Advice.LEFT_FIRMER
		words = ["A little firmer with your left hand, please.", "Hold on a little more with your left hand."]
	elif _light_hand == 1:
		which = Advice.RIGHT_FIRMER
		words = ["A little firmer with your right hand, please.", "Hold on a little more with your right hand."]
	elif needs_right_space():
		which = Advice.WIDER_RIGHT
		words = ["Could you brace a little wider on your right?", "I need a bit more room by my shoulder. Move your right hand out?"]
	elif pace_goal > 0.0 and not advice_followed(request, Vector2.ZERO):
		which = request
		if request == Advice.PACE:
			words = ["Can we go a bit more gently?", "Can we slow down a little?"]
		else:
			words = ["Could we pick up the pace a bit?", "A little faster would feel good."]
	elif rhythm > COMFORT_PACE.y:
		which = Advice.PACE
		words = ["A gentler pace would feel better.", "Can we slow down a little?", "Can we go a bit more gently?"]
	elif _guide_depth > preferred_depth() + FEEDBACK_DEEP_ERROR:
		which = Advice.DEPTH
		words = ["Could you keep it a little shallower?", "A little less deep, please.", "A little shallower than that."]
	elif _guide_depth < preferred_depth() - FEEDBACK_SHALLOW_ERROR:
		which = Advice.DEPTH
		words = ["A little deeper would feel good.", "Could you come a little closer? A bit deeper.", "A little deeper, please."]
	elif not _within_yaw_range():
		which = Advice.YAW
		if _angle < preferred_yaw():
			words = ["Could you turn a little to your right?", "Just turn a bit to your right."]
		else:
			words = ["Could you turn a little to your left?", "Just turn a bit to your left."]
	elif _moving_slowly():
		which = Advice.FASTER
		words = ["A little faster would feel good.", "A little quicker, maybe?"]
	elif not asked:
		return
	elif joined[0] or joined[1]:
		_respond(_pick(["That hold feels good.", "Yeah, hold my hand like that.", "I like having your hand in mine."]))
		return
	elif pace >= COMFORT_PACE.x:
		_respond(_pick(["That pace feels good to me.", "Yeah. I’m good.", "That’s just right.", "I like this rhythm.", "Oh, that’s nice.", "I love that you ask."]))
		return
	else:
		_respond(_pick(["I’m comfortable here. Take your time.", "I like that we can take our time.", "It’s nice just being close like this."]))
		return
	if not asked and age < _next_request_repeat and request != Advice.NONE:
		if which == request or (_firm_hand < 0 and which != Advice.WIDER_RIGHT):
			return
	if _firm_hand >= 0:
		_ask_for_gentler_grip(_firm_hand)
	else:
		_say(Speaker.AIA, _pick(words), which)


func _ask_for_gentler_grip(hand: int) -> void:
	if hand == 0:
		_say(Speaker.AIA, _pick(["Softer with your left hand, please.", "Loosen your left hand a little?"]), Advice.LEFT_GENTLER)
	else:
		_say(Speaker.AIA, _pick(["Softer with your right hand, please.", "Loosen your right hand a little?"]), Advice.RIGHT_GENTLER)


func _disengage() -> void:
	phase = Phase.DISENGAGED
	rhythm = 0.0
	pace = 0.0
	relaxed = false
	_strain = 0.0
	_slow_motion = 0.0
	_alignment_outside_time = 0.0
	_alignment_recovery_time = 0.0
	_alignment_pending = false
	_comfortable_motion = 0.0
	_good_run = 0.0
	_next_peak_line = INF
	_kiss_reply = INF
	_clear_request()
	_offer_pending = false
	_reply_kind = ""
	positive_at = -INF
	_climax_interrupted = climax_at > -INF
	_cancel_prompt()
	_release_hands()
	_say(Speaker.AIA, "You slipped out. Let’s line up again.")


func _can_talk(gap: float = TURN_GAP) -> bool:
	return (_prompt == Prompt.NONE and age >= speech_until + gap
		and not peak_active() and kiss_weight() < 0.1)


func waiting_to_speak() -> bool:
	return _waiting_words != ""


func pending_check_in() -> bool:
	return _prompt == Prompt.CHECK_IN


func _ask(prompt: Prompt, message: String) -> void:
	_prompt = prompt
	_waiting_words = message
	_start_question()


func _start_question() -> void:
	if not waiting_to_speak() or age < speech_until + TURN_GAP or peak_active() or kiss_weight() > 0.1:
		return
	_say(Speaker.LLEM, _waiting_words)
	_waiting_words = ""
	_reply_at = speech_until + randf_range(0.21, 0.38)


func _answer() -> void:
	var prompt := _prompt
	_cancel_prompt()
	match prompt:
		Prompt.REJOIN:
			phase = Phase.ACTIVE
			_idle = 0.0
			_next_feedback_at = age + 2.6
			_reaction_due = age + 5.0
			_depth = preferred_depth()
			_guide_depth = _depth
			_angle = preferred_yaw()
			_say(Speaker.AIA, _pick(["Yes. Let’s go gently.", "Yeah, I’m ready now.", "Yes. Let’s keep going."]))
		Prompt.CHECK_IN:
			var question := line
			_give_feedback()
			if question == "Anything you’d like me to change?" and advice != Advice.NONE:
				_after("I’m listening.")
		Prompt.AFFIRM:
			if phase != Phase.ACTIVE:
				_say(Speaker.AIA, "Thank you for giving me space.")
			elif line == "I love your smile.":
				_respond("You make me smile.")
			elif line == "I like being close to you.":
				_respond(_pick(["I like hearing that.", "I feel really close to you, too."]))
			else:
				_respond(_pick(["Me too.", "I’m glad you’re here.", "I was just thinking the same thing."]))


func _cancel_prompt() -> void:
	_prompt = Prompt.NONE
	_reply_at = INF
	_waiting_words = ""


func _pick(variants: Array) -> String:
	# A line family cycles separately from other exchanges. Repeated check-ins
	# still give the same guidance while the wording changes.
	var key: String = variants[0]
	var index: int = _choices.get(key, 0)
	if variants[index] == line:
		index = (index + 1) % variants.size()
	_choices[key] = (index + 1) % variants.size()
	return variants[index]


func _release_hands() -> void:
	_kiss_at = -INF
	_firm_hand = -1
	_light_hand = -1
	for hand in 2:
		joined[hand] = false
		_offer_at[hand] = INF
		if hands[hand] == Hand.OFFER:
			hands[hand] = Hand.SHOULDER


func _complete() -> void:
	request = Advice.NONE
	phase = Phase.COMPLETE
	pace = 0.0
	relaxed = false
	arousal = 0.0
	_cancel_prompt()
	_release_hands()
	_say(Speaker.AIA, "Let’s stop here.")


func _say(who: Speaker, message: String, suggestion: Advice = Advice.NONE) -> void:
	speaker = who
	line = message
	spoken_at = age
	_followup_at = INF
	speech_until = age + Speech.duration(message, who == Speaker.LLEM)
	advice = suggestion
	if suggestion != Advice.NONE:
		if suggestion != request:
			_clear_request()
		request = suggestion
		_next_request_repeat = age + 14.0
		var about_grip := suggestion in [
			Advice.LEFT_FIRMER, Advice.RIGHT_FIRMER, Advice.LEFT_GENTLER, Advice.RIGHT_GENTLER]
		_next_feedback_at = speech_until + (0.8 if about_grip else 3.8)
		_reply_kind = ""
		if request in [Advice.DEPTH, Advice.YAW]:
			_alignment_pending = true
	dialogue_revision += 1
