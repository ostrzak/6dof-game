extends AudioStreamPlayer

const Encounter := preload("res://game/encounter.gd")
const DIRECTORY := "res://assets/voices/"
const FIRST_BREATH_AT := 20.0
const BREATH_FILES := ["aia_quiet_breath", "llem_exhale", "aia_sigh"]
const DIALOGUE := {
	"I’m ready. Let’s start gently.": "aia_start",
	"Could we pause for a breath?": "aia_pause",
	"Could we take another breath?": "aia_another_breath",
	"We can rest here for a moment.": "aia_rest",
	"We can stay like this.": "aia_stay",
	"I’d like another moment.": "aia_another_moment",
	"Yes. Let’s go a little slower.": "aia_resume_slow",
	"Yes. Let’s go gently.": "aia_resume_gently",
	"Let’s stop here.": "aia_stop",
	"You slipped out. Let’s line up again.": "aia_line_up",
	"A gentler pace would feel better.": "aia_slower",
	"A little faster would feel good.": "aia_faster",
	"That pace feels good to me.": "aia_pace_good",
	"Could you keep it a little shallower?": "aia_shallower",
	"A little deeper would feel good.": "aia_deeper",
	"Could you turn a little to your right?": "aia_right",
	"Could you turn a little to your left?": "aia_left",
	"I’m comfortable here. Take your time.": "aia_comfortable",
	"That feels better.": "aia_better",
	"Could you brace a little wider on your right?": "aia_wider",
	"That gives my shoulder more room. Thanks.": "aia_more_room",
	"Yes. I’d like that.": "aia_accept_hand",
	"I’d rather keep my hand here.": "aia_decline_hand",
	"That hold feels good.": "aia_hold_good",
	"Softer with your left hand, please.": "aia_softer_left",
	"Softer with your right hand, please.": "aia_softer_right",
	"A little firmer with your left hand, please.": "aia_firmer_left",
	"A little firmer with your right hand, please.": "aia_firmer_right",
	"Right there. Give me a second.": "aia_give_second",
	"Give me a second. I’m breathing.": "aia_breathing",
	"I like hearing that.": "aia_like_hearing",
	"Thank you for giving me space.": "aia_space",
	"How does this feel?": "llem_check",
	"Would you like to continue?": "llem_continue",
	"Would you like to try again?": "llem_try_again",
	"I like being close to you.": "llem_close",
	"Take your time. I’m here.": "llem_time",
	"Would you like to hold my hand?": "llem_offer_hand",
}

var _breaths: Array[AudioStream] = []
var _queued: AudioStream
var _phase := Encounter.Phase.ACTIVE
var _revision := -1
var _breath_index := 0
var _next_breath_at := FIRST_BREATH_AT
var _playing_breath := false


func _ready() -> void:
	for filename in BREATH_FILES:
		var breath := clip(filename)
		if breath != null:
			_breaths.append(breath)


static func clip(filename: String) -> AudioStream:
	if filename.is_empty():
		return null
	var path := DIRECTORY + filename + ".wav"
	return load(path) as AudioStream if ResourceLoader.exists(path) else null


func reset() -> void:
	clear_voice()
	_phase = Encounter.Phase.ACTIVE
	_revision = -1
	_breath_index = 0
	_next_breath_at = FIRST_BREATH_AT


func clear_voice() -> void:
	stop()
	_queued = null
	_playing_breath = false


func present(encounter: Encounter, peak_playing: bool) -> void:
	var active := encounter.phase == Encounter.Phase.ACTIVE
	var interrupt := encounter.phase != _phase and encounter.phase in [
		Encounter.Phase.REST, Encounter.Phase.DISENGAGED, Encounter.Phase.COMPLETE,
	]
	_phase = encounter.phase
	if encounter.dialogue_revision != _revision:
		_revision = encounter.dialogue_revision
		if interrupt or _playing_breath:
			clear_voice()
		_queued = clip(DIALOGUE.get(encounter.line, ""))
	if peak_playing:
		if _playing_breath:
			clear_voice()
		return
	if playing:
		return
	if _queued != null:
		stream = _queued
		_queued = null
		_playing_breath = false
		volume_db = -4.0
		play()
	elif active and not _breaths.is_empty() and encounter.age >= _next_breath_at and encounter.relaxed:
		stream = _breaths[_breath_index]
		_breath_index = (_breath_index + 1) % _breaths.size()
		_next_breath_at = encounter.age + 22.0 + _breath_index * 2.0
		_playing_breath = true
		volume_db = -12.0
		play()
