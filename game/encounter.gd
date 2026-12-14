extends RefCounted

enum Phase { ACTIVE, REST, INVITATION, COMPLETE, DISENGAGED, REJOIN_INVITATION }
enum Speaker { AIA, LLEM }
enum Hand { SHOULDER, WIDE, OFFER }
enum Prompt { NONE, CHECK_IN, CONTINUE, AFFIRM, REJOIN }
enum Advice { NONE, PACE, DEPTH, YAW, WIDER_RIGHT, LEFT_GENTLER, RIGHT_GENTLER, LEFT_FIRMER, RIGHT_FIRMER, FASTER }
enum ContactLoss { NONE, WITHDRAWAL, MISALIGNMENT }

const LENGTH := 324.0
const PARTNER_PAUSE_AT := 14.0
const MIN_REST := 2.8
const OPENING_IDLE := 8.0
const IDLE_BEFORE_PAUSE := 4.0
const INVITATION_REPLY_TIME := 1.10
const KISS_LENGTH := 1.8
const CLIMAX_CUE_LENGTH := 3.1
const EARLIEST_CLIMAX := 28.0

const START_DEPTH := 0.53
const RESUME_DEPTH := 0.43
const START_YAW := 0.10
const RESUME_YAW := -0.08
const DEPTH_ERROR_BAND := Vector2(0.14, 0.38)
const YAW_ERROR_BAND := Vector2(0.18, 0.49)
const COMFORT_PACE := Vector2(0.12, 0.72)
const MIN_MOVING_PACE := 0.04
const PACE_FOLLOW_RATE := 2.8
const COMFORT_FIT_MIN := 0.63
const RELAXED_SECONDS_REQUIRED := 6.0
const RELAXED_TIME_LOSS := 0.38
const GRIP_MIN := Vector2(0.22, 0.31)
const GRIP_MAX := Vector2(0.55, 0.65)
const GRIP_RELEASE_MARGIN := 0.21
const STRAIN_RATE := 0.78
const STRESS_PACE := 0.78
const STRESS_FIT := 0.54
const FEEDBACK_DEEP_ERROR := 0.16
const FEEDBACK_SHALLOW_ERROR := 0.19
const FEEDBACK_YAW_ERROR := 0.21
const SLOW_FEEDBACK_HOLD := 1.35
const ALIGNMENT_MISS_HOLD := 1.2
const ALIGNMENT_CONFIRM_HOLD := 0.75
const ALIGNMENT_CONFIRM_COOLDOWN := 6.5

const WITHDRAWAL_DEPTH := 0.075
const CONTACT_LIMITS := Vector3(0.19, 0.125, 0.49)
const CONTACT_LOSS_HOLD := 0.28
const REJOIN_SETTLE_TIME := 0.8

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
var advice := Advice.NONE
var pace := 0.0
var comfort := 0.68
var relaxed := false
var arousal := BASE_AROUSAL
var finish_committed := false
var climax_at := -INF
var partner_paused := false
var partner_agreed := false
var contact_loss := ContactLoss.NONE
var alignment_confirmed_at := -INF
var hands: Array[Hand] = [Hand.SHOULDER, Hand.SHOULDER]
var joined: Array[bool] = [false, false]

var _settle_at := INF
var _reply_at := INF
var _prompt := Prompt.NONE
var _comfortable_motion := 0.0
var _spoken_idle := false
var _gesture_until := -INF
var _climax_interrupted := false
var _kiss_at := -INF
var _offer_at: Array[float] = [INF, INF]
var _next_feedback_at := 6.5
var _strain := 0.0
var _slow_motion := 0.0
var _alignment_outside_time := 0.0
var _alignment_recovery_time := 0.0
var _alignment_pending := false
var _contact_loss_time := 0.0
var _firm_hand := -1
var _light_hand := -1
var _depth := 0.5
var _angle := 0.0
var _idle := 0.0
var _idle_limit := OPENING_IDLE


func check_in() -> void:
	if phase == Phase.ACTIVE and _prompt == Prompt.NONE:
		_ask(Prompt.CHECK_IN, "How does this feel?", 0.78)
	elif phase == Phase.REST:
		phase = Phase.INVITATION
		_ask(Prompt.CONTINUE, "Would you like to continue?", INVITATION_REPLY_TIME)


func request_rejoin() -> bool:
	if phase != Phase.DISENGAGED:
		return false
	phase = Phase.REJOIN_INVITATION
	_ask(Prompt.REJOIN, "Would you like to try again?", maxf(INVITATION_REPLY_TIME, _settle_at - age))
	return true


func is_disengaged() -> bool:
	return phase in [Phase.DISENGAGED, Phase.REJOIN_INVITATION]


func affirm() -> void:
	if phase in [Phase.ACTIVE, Phase.REST, Phase.DISENGAGED] and _prompt == Prompt.NONE:
		var words := "I like being close to you." if phase == Phase.ACTIVE else "Take your time. I’m here."
		_ask(Prompt.AFFIRM, words, 0.90)


func kiss() -> bool:
	if phase == Phase.ACTIVE and age - _kiss_at >= KISS_LENGTH:
		_kiss_at = age
		return true
	return false


func cycle_hand(hand: int) -> void:
	if phase != Phase.ACTIVE:
		return
	hands[hand] = ((int(hands[hand]) + 1) % Hand.size()) as Hand
	joined[hand] = false
	_offer_at[hand] = INF
	if hands[hand] == Hand.OFFER:
		_offer_at[hand] = age + 0.86
		if _prompt == Prompt.NONE:
			_say(Speaker.LLEM, "Would you like to hold my hand?")
	elif hand == 1 and hands[hand] == Hand.WIDE and partner_agreed and _prompt == Prompt.NONE:
		_say(Speaker.AIA, "That gives my shoulder more room. Thanks.")


func advance(delta: float, movement_pace: float, depth: float = 0.5, angle: float = 0.0,
		grip: Vector2 = Vector2.ZERO, has_motion_input: bool = false, shift: Vector2 = Vector2.ZERO) -> void:
	if phase == Phase.COMPLETE:
		return
	age = minf(age + delta, LENGTH)
	if age >= LENGTH:
		_complete()
		return

	if not partner_paused and age >= PARTNER_PAUSE_AT:
		partner_paused = true
		_gesture_until = age + 3.2
		var request := "Could we pause for a breath?" if phase == Phase.ACTIVE else "Could we take another breath?"
		_take_rest(request, MIN_REST, Phase.DISENGAGED if is_disengaged() else Phase.REST)

	_depth = depth
	_angle = angle
	if phase == Phase.ACTIVE:
		if not _lost_contact(delta, shift):
			_update_active(delta, movement_pace, grip, has_motion_input)
	else:
		pace = 0.0
		comfort = move_toward(comfort, 0.54, delta * 0.65)
		arousal = move_toward(arousal, BASE_AROUSAL, delta * AROUSAL_REST_RECOVERY)
		if age >= 30.0 and phase == Phase.REST and _prompt == Prompt.NONE and not _spoken_idle:
			_spoken_idle = true
			_say(Speaker.AIA, "We can stay like this.")

	if age >= _reply_at:
		_answer()


func climax_weight() -> float:
	if phase != Phase.ACTIVE or _climax_interrupted or age - climax_at >= CLIMAX_CUE_LENGTH:
		return 0.0
	var elapsed := age - climax_at
	return smoothstep(0.0, 0.65, elapsed) * (1.0 - smoothstep(1.35, CLIMAX_CUE_LENGTH, elapsed))


func kiss_weight() -> float:
	if phase != Phase.ACTIVE or age - _kiss_at >= KISS_LENGTH:
		return 0.0
	var elapsed := age - _kiss_at
	return smoothstep(0.0, 0.48, elapsed) * (1.0 - smoothstep(1.10, KISS_LENGTH, elapsed))


func holding_up_hand() -> bool:
	return phase != Phase.ACTIVE and phase != Phase.COMPLETE and age < _gesture_until


func alignment_fit() -> float:
	var depth_fit := 1.0 - smoothstep(DEPTH_ERROR_BAND.x, DEPTH_ERROR_BAND.y, absf(_depth - preferred_depth()))
	var yaw_fit := 1.0 - smoothstep(YAW_ERROR_BAND.x, YAW_ERROR_BAND.y, absf(_angle - preferred_yaw()))
	return minf(depth_fit, yaw_fit)


func grip_comfortable() -> bool:
	return _firm_hand < 0 and _light_hand < 0


func advice_followed(request: Advice, grip: Vector2) -> bool:
	match request:
		Advice.PACE:
			return pace <= COMFORT_PACE.y
		Advice.FASTER:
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


func _lost_contact(delta: float, shift: Vector2) -> bool:
	var contact_offset := Vector3(shift.x, maxf(shift.y, 0.0), _angle - preferred_yaw()) / CONTACT_LIMITS
	var cause := ContactLoss.NONE
	if _depth <= WITHDRAWAL_DEPTH:
		cause = ContactLoss.WITHDRAWAL
	elif contact_offset.length_squared() >= 1.0:
		cause = ContactLoss.MISALIGNMENT
	_contact_loss_time = 0.0 if cause == ContactLoss.NONE else _contact_loss_time + delta
	if _contact_loss_time < CONTACT_LOSS_HOLD:
		return false
	contact_loss = cause
	_gesture_until = age + 1.6
	_take_rest("You slipped out. Let’s line up again.", REJOIN_SETTLE_TIME, Phase.DISENGAGED)
	return true


func _update_active(delta: float, movement_pace: float, grip: Vector2, has_motion_input: bool) -> void:
	if has_motion_input or movement_pace > MIN_MOVING_PACE:
		_idle = 0.0
		_idle_limit = IDLE_BEFORE_PAUSE
	else:
		_idle += delta
		if _idle >= _idle_limit:
			_take_rest("We can rest here for a moment.", 0.9)
			return
	pace = move_toward(pace, movement_pace, delta * PACE_FOLLOW_RATE)
	var pace_ok := pace >= COMFORT_PACE.x and pace <= COMFORT_PACE.y
	var fit := alignment_fit()
	var previous_dialogue := dialogue_revision
	_update_hands(grip)
	var grip_ok := grip_comfortable()
	var right_space := needs_right_space()
	relaxed = pace_ok and fit > COMFORT_FIT_MIN and grip_ok and not right_space
	var desired_comfort := 0.90 if relaxed else lerpf(0.70, 0.21, smoothstep(COMFORT_PACE.y, 1.0, pace))
	desired_comfort = minf(desired_comfort, lerpf(0.27, 0.96, fit))
	if right_space or not grip_ok:
		desired_comfort = minf(desired_comfort, 0.64)
	comfort = move_toward(comfort, desired_comfort, delta * 0.52)

	if relaxed:
		_comfortable_motion += delta
	else:
		_comfortable_motion = maxf(0.0, _comfortable_motion - delta * RELAXED_TIME_LOSS)

	var stressed := pace > STRESS_PACE or fit < STRESS_FIT or not grip_ok or right_space
	_strain = move_toward(_strain, 1.0 if stressed else 0.0, delta * STRAIN_RATE)
	var slow := _moving_slowly() and _within_depth_range() and _within_yaw_range() and grip_ok and not right_space
	_slow_motion = _slow_motion + delta if slow else 0.0
	if _prompt == Prompt.NONE and age >= _next_feedback_at and (_strain >= 1.0 or _slow_motion >= SLOW_FEEDBACK_HOLD):
		_give_feedback()
		_next_feedback_at = age + (3.2 if not grip_ok else 6.5)

	if partner_agreed and age >= EARLIEST_CLIMAX and _comfortable_motion >= RELAXED_SECONDS_REQUIRED and climax_at == -INF:
		climax_at = age
		if _prompt == Prompt.NONE:
			_say(Speaker.AIA, "Right there. Give me a second.")

	var can_acknowledge := dialogue_revision == previous_dialogue and _prompt == Prompt.NONE and grip_ok and not right_space
	can_acknowledge = can_acknowledge and pace <= COMFORT_PACE.y and age - climax_at >= CLIMAX_CUE_LENGTH
	_update_alignment_confirmation(delta, can_acknowledge)

	var change := pace * AROUSAL_PACE_GAIN - AROUSAL_PACE_DRAG if pace > 0.16 else -AROUSAL_IDLE_RECOVERY
	arousal = clampf(arousal + delta * change, BASE_AROUSAL, MAX_PACE_AROUSAL)
	if arousal >= FINISH_COMMIT_AROUSAL:
		finish_committed = true
	if finish_committed:
		var approaching := smoothstep(LENGTH - FINISH_RAMP_TIME, LENGTH, age)
		arousal = maxf(arousal, approaching)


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
	if can_speak and _alignment_recovery_time >= ALIGNMENT_CONFIRM_HOLD and age - alignment_confirmed_at >= ALIGNMENT_CONFIRM_COOLDOWN:
		_alignment_pending = false
		alignment_confirmed_at = age
		_next_feedback_at = maxf(_next_feedback_at, age + 2.6)
		_say(Speaker.AIA, "That feels better.")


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
				_cancel_prompt()
				_ask_for_gentler_grip(hand)
				_next_feedback_at = age + 5.0
		elif joined[hand] and strength < light:
			_light_hand = hand
		if not joined[hand] and age >= _offer_at[hand] and _prompt == Prompt.NONE:
			_offer_at[hand] = INF
			if comfort >= 0.51 and strength <= firm:
				joined[hand] = true
				_say(Speaker.AIA, "Yes. I’d like that.")
				_next_feedback_at = minf(_next_feedback_at, age + 1.20)
			else:
				_say(Speaker.AIA, "I’d rather keep my hand here.")


func needs_right_space() -> bool:
	return partner_agreed and hands[1] == Hand.SHOULDER


func preferred_depth() -> float:
	return RESUME_DEPTH if partner_agreed else START_DEPTH


func preferred_yaw() -> float:
	return RESUME_YAW if partner_agreed else START_YAW


func _give_feedback() -> void:
	if _firm_hand >= 0:
		_ask_for_gentler_grip(_firm_hand)
	elif _light_hand == 0:
		_say(Speaker.AIA, "A little firmer with your left hand, please.", Advice.LEFT_FIRMER)
	elif _light_hand == 1:
		_say(Speaker.AIA, "A little firmer with your right hand, please.", Advice.RIGHT_FIRMER)
	elif climax_weight() > 0.1:
		_say(Speaker.AIA, "Give me a second. I’m breathing.")
	elif pace > COMFORT_PACE.y:
		_say(Speaker.AIA, "A gentler pace would feel better.", Advice.PACE)
	elif _depth > preferred_depth() + FEEDBACK_DEEP_ERROR:
		_say(Speaker.AIA, "Could you keep it a little shallower?", Advice.DEPTH)
	elif _depth < preferred_depth() - FEEDBACK_SHALLOW_ERROR:
		_say(Speaker.AIA, "A little deeper would feel good.", Advice.DEPTH)
	elif not _within_yaw_range():
		var direction := "Could you turn a little to your right?" if _angle < preferred_yaw() else "Could you turn a little to your left?"
		_say(Speaker.AIA, direction, Advice.YAW)
	elif needs_right_space():
		_say(Speaker.AIA, "Could you brace a little wider on your right?", Advice.WIDER_RIGHT)
	elif _moving_slowly():
		_say(Speaker.AIA, "A little faster would feel good.", Advice.FASTER)
	elif joined[0] or joined[1]:
		_say(Speaker.AIA, "That hold feels good.")
	elif pace >= COMFORT_PACE.x:
		_say(Speaker.AIA, "That pace feels good to me.")
	else:
		_say(Speaker.AIA, "I’m comfortable here. Take your time.")


func _ask_for_gentler_grip(hand: int) -> void:
	if hand == 0:
		_say(Speaker.AIA, "Softer with your left hand, please.", Advice.LEFT_GENTLER)
	else:
		_say(Speaker.AIA, "Softer with your right hand, please.", Advice.RIGHT_GENTLER)


func _take_rest(message: String, wait: float, next_phase: Phase = Phase.REST) -> void:
	phase = next_phase
	pace = 0.0
	relaxed = false
	_strain = 0.0
	_slow_motion = 0.0
	_alignment_outside_time = 0.0
	_alignment_recovery_time = 0.0
	_alignment_pending = false
	_contact_loss_time = 0.0
	_comfortable_motion = 0.0
	_climax_interrupted = climax_at > -INF
	_settle_at = age + wait
	_cancel_prompt()
	_release_hands()
	_say(Speaker.AIA, message)


func _ask(prompt: Prompt, message: String, wait: float) -> void:
	_prompt = prompt
	_reply_at = age + wait
	_say(Speaker.LLEM, message)


func _answer() -> void:
	var prompt := _prompt
	_cancel_prompt()
	match prompt:
		Prompt.CONTINUE, Prompt.REJOIN:
			var rejoining := prompt == Prompt.REJOIN
			if age < _settle_at:
				phase = Phase.DISENGAGED if rejoining else Phase.REST
				_say(Speaker.AIA, "I’d like another moment.")
				return
			phase = Phase.ACTIVE
			_idle = 0.0
			_idle_limit = IDLE_BEFORE_PAUSE
			if partner_paused:
				partner_agreed = true
			_next_feedback_at = age + 2.6
			if rejoining:
				contact_loss = ContactLoss.NONE
				_depth = preferred_depth()
				_angle = preferred_yaw()
				_say(Speaker.AIA, "Yes. Let’s go gently.")
			else:
				_say(Speaker.AIA, "Yes. Let’s go a little slower.")
		Prompt.CHECK_IN:
			_give_feedback()
			_next_feedback_at = age + 6.5
		Prompt.AFFIRM:
			var response := "I like hearing that." if phase == Phase.ACTIVE else "Thank you for giving me space."
			_say(Speaker.AIA, response)


func _cancel_prompt() -> void:
	_prompt = Prompt.NONE
	_reply_at = INF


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
	phase = Phase.COMPLETE
	pace = 0.0
	relaxed = false
	arousal = 0.0
	_cancel_prompt()
	_release_hands()
	_say(Speaker.AIA, "Let’s stop here.")


func _say(who: Speaker, message: String, request: Advice = Advice.NONE) -> void:
	speaker = who
	line = message
	advice = request
	if request in [Advice.DEPTH, Advice.YAW]:
		_alignment_pending = true
	dialogue_revision += 1
