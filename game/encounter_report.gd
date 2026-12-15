extends RefCounted

const Encounter := preload("res://game/encounter.gd")
const Motion := preload("res://game/motion.gd")
const OUTPUT_DIR := "user://encounter_reports"
const SAMPLE_INTERVAL := 0.10
const CORRECTION_HOLD := Encounter.CORRECTION_HOLD
const SAMPLE_COLUMNS := [
	"time_s", "phase", "x", "y", "z", "yaw_rad", "depth", "pace",
	"target_yaw_rad", "target_depth", "alignment_fit", "comfort", "relaxed",
	"left_grip", "right_grip", "left_hand_mode", "right_hand_mode",
	"holding_left", "holding_right", "motion_input",
]

var _events: Array[Dictionary] = []
var _samples: Array[Array] = []
var _actions: Dictionary = {}
var _next_sample := 0.0
var _last_phase := Encounter.Phase.ACTIVE
var _last_offset := Vector3.ZERO
var _last_yaw := 0.0
var _steering := Motion.Mode.TILT
var _dialogue_revision := -1
var _pending := Encounter.Advice.NONE
var _issued_at := 0.0
var _requests := 0
var _resolved := 0
var _latency_total := 0.0
var _resume_agreements := 0
var _rejoin_agreements := 0
var _disengagements := 0
var _last_disengagement_at := 0.0
var _alignment_confirmations := 0
var _last_alignment_confirmation := -INF
var _active := 0.0
var _rest := 0.0
var _disengaged := 0.0
var _moving := 0.0
var _relaxed := 0.0
var _paused_input := 0.0
var _grip_outside := 0.0
var _right_space_needed := 0.0
var _fast := 0.0
var _slow := 0.0
var _distance := 0.0
var _turn_travel := 0.0
var _pace_total := 0.0
var _depth_error_total := 0.0
var _yaw_error_total := 0.0


func record_action(action: String, encounter: Encounter) -> void:
	_actions[action] = int(_actions.get(action, 0)) + 1
	_events.append({
		"type": action,
		"time_s": _number(encounter.age),
		"phase": _phase_name(encounter.phase),
	})


func record_step(delta: float, encounter: Encounter, motion: Motion, grip: Vector2, motion_input: bool) -> void:
	if delta <= 0.0:
		return
	_steering = motion.mode
	var active := encounter.phase == Encounter.Phase.ACTIVE
	var paused := not active and encounter.phase != Encounter.Phase.COMPLETE
	if active:
		_active += delta
		_moving += delta if encounter.pace > Encounter.MIN_MOVING_PACE else 0.0
		_relaxed += delta if encounter.relaxed else 0.0
		_grip_outside += 0.0 if encounter.grip_comfortable() else delta
		_right_space_needed += delta if encounter.needs_right_space() else 0.0
		_fast += delta if encounter.pace > Encounter.COMFORT_PACE.y else 0.0
		_slow += delta if encounter.pace > Encounter.MIN_MOVING_PACE and encounter.pace < Encounter.COMFORT_PACE.x else 0.0
		_pace_total += encounter.pace * delta
		_depth_error_total += absf(motion.depth() - encounter.preferred_depth()) * delta
		_yaw_error_total += absf(motion.yaw - encounter.preferred_yaw()) * delta
		if _last_phase == Encounter.Phase.ACTIVE:
			_distance += motion.offset.distance_to(_last_offset)
			_turn_travel += absf(motion.yaw - _last_yaw)
	elif paused:
		_rest += delta
		_paused_input += delta if motion_input else 0.0
		_disengaged += delta if encounter.is_disengaged() else 0.0

	if encounter.phase != _last_phase:
		_record_phase(encounter, motion)
	_last_phase = encounter.phase
	_last_offset = motion.offset
	_last_yaw = motion.yaw
	_record_dialogue(encounter)
	if encounter.alignment_confirmed_at > _last_alignment_confirmation:
		_last_alignment_confirmation = encounter.alignment_confirmed_at
		_alignment_confirmations += 1
		_events.append({"type": "alignment_confirmed", "time_s": _number(_last_alignment_confirmation),
			"fit": _number(encounter.alignment_fit())})

	if _pending != Encounter.Advice.NONE:
		if encounter.is_disengaged():
			_finish_advice("disengaged", encounter.age)
		elif not active:
			_finish_advice("paused" if paused else "completed", encounter.age)
		elif encounter.request == Encounter.Advice.NONE:
			_finish_advice(encounter.request_outcome, encounter.age)

	if encounter.age + 0.000001 >= _next_sample:
		_next_sample = (floorf((encounter.age + 0.000001) / SAMPLE_INTERVAL) + 1.0) * SAMPLE_INTERVAL
		_samples.append([
			_number(encounter.age), _phase_name(encounter.phase),
			_number(motion.offset.x), _number(motion.offset.y), _number(motion.offset.z),
			_number(motion.yaw), _number(motion.depth()), _number(encounter.pace),
			_number(encounter.preferred_yaw()), _number(encounter.preferred_depth()),
			_number(encounter.alignment_fit()), _number(encounter.comfort), encounter.relaxed,
			_number(grip.x), _number(grip.y),
			str(Encounter.Hand.keys()[encounter.hands[0]]).to_lower(),
			str(Encounter.Hand.keys()[encounter.hands[1]]).to_lower(),
			encounter.joined[0], encounter.joined[1], motion_input,
		])


func save(reason: String, elapsed: float) -> String:
	_finish_advice(reason, elapsed)
	var directory := ProjectSettings.globalize_path(OUTPUT_DIR)
	var created := DirAccess.make_dir_recursive_absolute(directory)
	if created != OK and created != ERR_ALREADY_EXISTS:
		push_warning("Could not create the encounter report directory.")
		return ""
	var name := "encounter-%d-%d-%d.json" % [
		int(Time.get_unix_time_from_system()), OS.get_process_id(), Time.get_ticks_msec()
	]
	var path := directory.path_join(name)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write an encounter report.")
		return ""
	file.store_string(JSON.stringify(snapshot(reason, elapsed)))
	var write_error := file.get_error()
	file.close()
	if write_error != OK or DirAccess.rename_absolute(temporary, path) != OK:
		push_warning("Could not save an encounter report.")
		return ""
	return path


func snapshot(reason: String, elapsed: float) -> Dictionary:
	return {
		"schema_version": 2,
		"steering": str(Motion.Mode.keys()[_steering]).to_lower(),
		"end_reason": reason,
		"elapsed_s": _number(elapsed),
		"sample_columns": SAMPLE_COLUMNS,
		"samples": _samples,
		"events": _events,
		"actions": _actions,
		"summary": {
			"active_s": _number(_active),
			"paused_s": _number(_rest),
			"disengaged_s": _number(_disengaged),
			"moving_s": _number(_moving),
			"comfortable_movement_s": _number(_relaxed),
			"comfortable_fraction_of_moving_time": _ratio(_relaxed, _moving),
			"paused_motion_input_s": _number(_paused_input),
			"grip_outside_range_s": _number(_grip_outside),
			"right_space_needed_s": _number(_right_space_needed),
			"above_comfortable_pace_s": _number(_fast),
			"below_comfortable_pace_s": _number(_slow),
			"movement_distance": _number(_distance),
			"turn_travel_rad": _number(_turn_travel),
			"mean_active_pace": _ratio(_pace_total, _active),
			"mean_active_depth_error": _ratio(_depth_error_total, _active),
			"mean_active_yaw_error_rad": _ratio(_yaw_error_total, _active),
			"resume_agreements": _resume_agreements,
			"rejoin_agreements": _rejoin_agreements,
			"disengagements": _disengagements,
			"alignment_confirmations": _alignment_confirmations,
			"feedback_requests": _requests,
			"feedback_resolved": _resolved,
			"feedback_resolution_fraction": _ratio(_resolved, _requests),
			"mean_feedback_response_s": _ratio(_latency_total, _resolved),
		},
	}


func _record_phase(encounter: Encounter, motion: Motion) -> void:
	var age := _number(encounter.age)
	_events.append({"type": "phase", "phase": _phase_name(encounter.phase), "time_s": age})
	if encounter.phase == Encounter.Phase.DISENGAGED and _last_phase == Encounter.Phase.ACTIVE:
		_disengagements += 1
		_last_disengagement_at = encounter.age
		var local := motion.local_offset()
		_events.append({"type": "disengaged", "time_s": age,
			"cause": "withdrawal", "outward_speed": _number(motion.outward_speed()), "arousal": _number(encounter.arousal),
			"depth": _number(motion.depth()), "yaw_rad": _number(motion.yaw),
			"lateral": _number(local.x), "lift": _number(local.y)})
	elif encounter.phase == Encounter.Phase.ACTIVE:
		if _last_phase == Encounter.Phase.REJOIN_INVITATION:
			_resume_agreements += 1
			_rejoin_agreements += 1
			_events.append({"type": "rejoined", "time_s": age,
				"latency_s": _number(encounter.age - _last_disengagement_at)})


func _record_dialogue(encounter: Encounter) -> void:
	if encounter.dialogue_revision == _dialogue_revision:
		return
	_dialogue_revision = encounter.dialogue_revision
	_events.append({
		"type": "dialogue",
		"time_s": _number(encounter.age),
		"speaker": "aia" if encounter.speaker == Encounter.Speaker.AIA else "llem",
		"line": encounter.line,
		"advice": _advice_name(encounter.advice),
		"rhythm": _number(encounter.rhythm),
		"pace_goal": _number(encounter.pace_goal) if encounter.pace_goal > 0.0 else null,
	})
	if encounter.advice != Encounter.Advice.NONE and encounter.advice != _pending:
		_finish_advice("superseded", encounter.age)
		_pending = encounter.advice
		_issued_at = encounter.age
		_requests += 1


func _finish_advice(outcome: String, age: float) -> void:
	if _pending == Encounter.Advice.NONE:
		return
	var elapsed := age - _issued_at
	if outcome == "resolved":
		_resolved += 1
		_latency_total += elapsed
	_events.append({
		"type": "feedback_response",
		"time_s": _number(age),
		"advice": _advice_name(_pending),
		"outcome": outcome,
		"latency_s": _number(elapsed),
	})
	_pending = Encounter.Advice.NONE


func _phase_name(value: Encounter.Phase) -> String:
	return str(Encounter.Phase.keys()[value]).to_lower()


func _advice_name(value: Encounter.Advice) -> String:
	return str(Encounter.Advice.keys()[value]).to_lower()


func _ratio(total: float, denominator: float) -> Variant:
	return _number(total / denominator) if denominator > 0.0 else null


func _number(value: float) -> float:
	return snappedf(value, 0.0001)
