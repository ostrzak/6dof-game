extends AudioStreamPlayer

const Encounter := preload("res://game/encounter.gd")
const Speech := preload("res://game/speech.gd")
const AIA_BREATHS := ["aia_quiet_breath", "aia_exhale", "aia_inhale", "aia_sigh", "aia_ah", "aia_quick"]
const LLEM_BREATHS := ["llem_exhale", "llem_breath", "llem_quiet"]

var mouth := 0.0
var breath := 0.0
var who := Encounter.Speaker.AIA
var _revision := -1
var _next_breath_at := 0.0
var _last_breath := ""
var _last_response := -INF
var _playing_breath := false
var _last_age := 0.0


func _ready() -> void:
	Speech.warm_up()


func reset() -> void:
	clear_voice()
	_revision = -1
	_next_breath_at = 2.55
	_last_breath = ""
	_last_response = -INF
	_last_age = 0.0


func clear_voice() -> void:
	stop()
	mouth = 0.0
	breath = 0.0
	_playing_breath = false


func present(encounter: Encounter, peak_playing: bool) -> void:
	var dt := maxf(encounter.age - _last_age, 0.0)
	_last_age = encounter.age
	var active := encounter.phase == Encounter.Phase.ACTIVE
	if encounter.dialogue_revision != _revision:
		_revision = encounter.dialogue_revision
		# The encounter has already waited for the preceding recording. Urgent
		# interruptions replace it immediately and cannot leave stale replies.
		clear_voice()
		who = encounter.speaker
		stream = Speech.for_line(encounter.line, who == Encounter.Speaker.LLEM)
		if stream != null:
			volume_db = -3.2 if who == Encounter.Speaker.AIA else -4.7
			pitch_scale = 1.0
			play()
		_next_breath_at = maxf(_next_breath_at, encounter.speech_until + randf_range(0.28, 0.50))
	if peak_playing or encounter.peak_active():
		_next_breath_at = encounter.age + 1.8
		if playing:
			clear_voice()
		return
	if _playing_breath and (not active or encounter.tension > 0.55):
		clear_voice()
	if not playing and active and encounter.age >= _next_breath_at and encounter._can_talk(0.25):
		_try_breath(encounter)
	var opening := 0.0
	var breathing := 0.0
	if playing:
		# Only one voice is mixed at a time. Follow the actual sound envelope
		# (including gaps between syllables) rather than looping a talking pose.
		var db := AudioServer.get_bus_peak_volume_left_db(0, 0)
		opening = smoothstep(-39.0, -9.0, db)
		if _playing_breath:
			var progress := clampf(get_playback_position() / stream.get_length(), 0.0, 1.0)
			breathing = sin(progress * PI)
			opening *= 0.5
	mouth = lerpf(mouth, opening, 1.0 - exp(-dt * 27.0))
	breath = lerpf(breath, breathing, 1.0 - exp(-dt * 12.0))


func _try_breath(encounter: Encounter) -> void:
	if encounter.tension > 0.25 or encounter.age < encounter.speech_until + 0.25 or encounter.kiss_weight() > 0.0:
		return
	var happy := encounter.warmth > 0.62 and encounter.relaxed
	var reaction := encounter.age - encounter.positive_at < 5.2 and _last_response != encounter.positive_at
	var first := _last_breath.is_empty()
	if not first and not happy and not reaction:
		return
	var filename: String
	if first:
		filename = "aia_sigh"
	elif reaction and randf() < 0.42:
		var playful := encounter.line in ["You make me smile.", "I love that kiss.", "That was sweet.", "Me too."]
		var cues := ["aia_laugh", "aia_chuckle", "llem_smiling"] if playful else ["aia_hum", "aia_soft_yes"]
		cues.erase(_last_breath)
		filename = cues.pick_random()
	else:
		var options := LLEM_BREATHS.duplicate() if randf() < 0.22 else AIA_BREATHS.duplicate()
		options.erase(_last_breath)
		filename = options.pick_random()
	_last_response = encounter.positive_at
	_last_breath = filename
	_next_breath_at = encounter.age + randf_range(3.2, 5.3) - encounter.pace * 0.7
	who = Encounter.Speaker.LLEM if filename.begins_with("llem_") else Encounter.Speaker.AIA
	stream = Speech.clip(filename)
	if stream != null:
		_playing_breath = true
		pitch_scale = randf_range(0.975, 1.025)
		volume_db = -3.0 if filename == "aia_quiet_breath" else (-8.0 if happy else -11.0)
		play()
