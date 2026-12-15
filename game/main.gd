extends Node

const Controller := preload("res://game/controller.gd")
const Encounter := preload("res://game/encounter.gd")
const Motion := preload("res://game/motion.gd")
const Stage := preload("res://game/stage.gd")
const Hud := preload("res://game/hud.gd")
const Title := preload("res://game/title.gd")
const EncounterReport := preload("res://game/encounter_report.gd")
const Speech := preload("res://game/speech.gd")
const Voiceover := preload("res://game/voiceover.gd")
const PEAK_BREATH := preload("res://assets/aia-breath.wav")

const RESTART_HOLD := 0.80
const RUMBLE_INTERVAL := 0.072
const PRESSURE_STEPS := [0.0, 0.18, 0.43, 0.72, 0.91]

var encounter := Encounter.new()
var motion := Motion.new()
var stage := Stage.new()
var hud := Hud.new()
var title := Title.new()

var _voiceover := Voiceover.new()
var _climax_audio := AudioStreamPlayer.new()
var _played_climax_at := -INF
var _pad := -1
var _controller := Controller.new()
var _hold := 0.0
var _restart_latched := false
var _rumble_in := 0.0
var _rumbling := false
var _grip := Vector2.ZERO
var _keyboard_pressure := 0
var _keyboard_thrust := 0.0
var _trigger_ready := false
var _focused := true
var _starting := false
var _report: EncounterReport


func _ready() -> void:
	Input.set_use_accumulated_input(false)
	add_child(stage)
	var overlay := CanvasLayer.new()
	add_child(overlay)
	overlay.add_child(hud)
	overlay.add_child(title)
	title.start_requested.connect(begin)
	hud.title_requested.connect(show_title)
	add_child(_voiceover)
	var release := Speech.clip("aia_release")
	_climax_audio.stream = release if release != null else PEAK_BREATH
	_climax_audio.volume_db = -6.0
	add_child(_climax_audio)
	Input.joy_connection_changed.connect(_joy_changed)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		_set_pad(pads[0])
	show_title()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		hud.pad = false
	elif event is InputEventJoypadMotion:
		var is_stick: bool = event.axis <= JOY_AXIS_RIGHT_Y
		if not title.mapping and (_pad < 0 or _pad == event.device or title.visible) and absf(event.axis_value) > Motion.DEADZONE and (is_stick or event.axis_value > 0.0):
			_set_pad(event.device)
	elif event is InputEventJoypadButton and event.pressed and not title.mapping:
		_set_pad(event.device)


func _physics_process(delta: float) -> void:
	if title.visible:
		if title.page == Title.Page.CONTROLS:
			title.show_axes(_controller)
		return
	if _starting:
		_starting = false
		return
	if not _focused:
		step(delta, Vector2.ZERO, Vector2.ZERO)
		return
	if encounter.phase == Encounter.Phase.COMPLETE and Input.is_action_just_pressed("ui_cancel"):
		show_title()
		return
	if _restart_requested(delta):
		restart()
		return

	var axes := _controller.read(_controller.sample())
	var trigger := axes[JOY_AXIS_TRIGGER_RIGHT]
	_keyboard_thrust = move_toward(_keyboard_thrust, Input.get_action_strength("thrust"), delta * 2.4)
	trigger = maxf(trigger, _keyboard_thrust)
	if encounter.ready:
		if trigger < 0.08 and not Input.is_action_pressed("thrust"):
			_trigger_ready = true
		if not _trigger_ready:
			trigger = 0.0
	elif Input.is_action_just_pressed("check_in"):
		if encounter.check_in():
			_record_action("check_in")
	elif Input.is_action_just_pressed("affirm"):
		if encounter.affirm():
			_record_action("kind_words")
	elif Input.is_action_just_pressed("kiss"):
		if encounter.kiss():
			_record_action("kiss")
	elif Input.is_action_just_pressed("rejoin"):
		if encounter.request_rejoin():
			_record_action("rejoin_invitation")

	if encounter.phase == Encounter.Phase.ACTIVE:
		if Input.is_action_just_pressed("right_hand"):
			encounter.cycle_hand(1)
			_record_action("move_right_hand")

	var left := Vector2(axes[JOY_AXIS_LEFT_X], axes[JOY_AXIS_LEFT_Y])
	var right := Vector2(axes[JOY_AXIS_RIGHT_X], axes[JOY_AXIS_RIGHT_Y])
	var plane := Input.get_vector("shift_left", "shift_right", "shift_forward", "shift_back")
	var angles := Input.get_vector("turn_left", "turn_right", "lift", "lower")
	var pressure := axes[JOY_AXIS_TRIGGER_LEFT]
	if pressure < 0.04:
		pressure = 0.0
	if pressure > 0.0:
		_keyboard_pressure = 0
	elif Input.is_action_just_pressed("squeeze"):
		_keyboard_pressure = (_keyboard_pressure + 1) % PRESSURE_STEPS.size()
	step(delta, left, right, plane, angles, Vector2(maxf(pressure, PRESSURE_STEPS[_keyboard_pressure]), trigger))


func step(delta: float, left: Vector2, right: Vector2, left_keys: Vector2 = Vector2.ZERO,
		right_keys: Vector2 = Vector2.ZERO, triggers: Vector2 = Vector2.ZERO) -> void:
	if encounter.ready and triggers.y >= Motion.START_TRIGGER:
		encounter.ready = false
		_voiceover.present(encounter, false)
	var before := encounter.age
	var was_active := encounter.phase == Encounter.Phase.ACTIVE
	var movement_pace := motion.step(delta, left, right, left_keys, right_keys, was_active, triggers.y)
	var motion_input := motion.has_input
	_grip.y = move_toward(_grip.y, triggers.x, delta * 3.6)
	if encounter.ready:
		stage.pose(delta, motion, encounter, _grip)
		hud.display(encounter, not _trigger_ready)
		return
	encounter.advance(delta, movement_pace, motion.depth(), motion.yaw, _grip, motion_input, motion.outward_speed())
	var active := encounter.phase == Encounter.Phase.ACTIVE
	if not active:
		_grip = Vector2.ZERO
		_keyboard_pressure = 0

	if _report != null:
		_report.record_step(encounter.age - before, encounter, motion, _grip, motion_input)
		if encounter.phase == Encounter.Phase.COMPLETE:
			_save_report("completed")
	if was_active and not active:
		motion.reset()
		motion.yaw = encounter.preferred_yaw()
	_update_audio(active)
	var actor := Vector2.RIGHT if _voiceover.who == Encounter.Speaker.AIA else Vector2.DOWN
	stage.pose(delta, motion, encounter, _grip, actor * _voiceover.mouth, actor * _voiceover.breath)
	hud.display(encounter, not _trigger_ready)
	_update_rumble(delta)


func begin() -> void:
	stage.aia.apply_appearance(title.appearances[0])
	stage.llem.apply_appearance(title.appearances[1])
	title.hide()
	stage.show()
	hud.show()
	_starting = true
	restart()


func show_title() -> void:
	_save_report("returned_to_title")
	stage.hide()
	hud.hide()
	_voiceover.clear_voice()
	_climax_audio.stop()
	_stop_rumble()
	title.open()


func restart() -> void:
	_save_report("restarted")
	encounter = Encounter.new()
	encounter.ready = true
	_trigger_ready = _controller.read(_controller.sample())[JOY_AXIS_TRIGGER_RIGHT] < 0.08 and not Input.is_action_pressed("thrust")
	_keyboard_thrust = 0.0
	_report = EncounterReport.new()
	motion.reset()
	stage.reset_pose()
	_grip = Vector2.ZERO
	_keyboard_pressure = 0
	stage.pose(0.0, motion, encounter, _grip)
	_voiceover.reset()
	_climax_audio.stop()
	_played_climax_at = -INF
	_stop_rumble()
	hud.display(encounter, not _trigger_ready)


func _exit_tree() -> void:
	_stop_rumble()
	_voiceover.clear_voice()
	_climax_audio.stop()
	_save_report("closed")


func _record_action(action: String) -> void:
	if _report != null:
		_report.record_action(action, encounter)


func _save_report(reason: String) -> void:
	if _report == null:
		return
	if encounter.age > 0.0:
		_report.save(reason, encounter.age)
	_report = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		_focused = false
		_hold = 0.0
		_voiceover.clear_voice()
		_climax_audio.stop()
		_stop_rumble()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_focused = true


func _restart_requested(delta: float) -> bool:
	var held := _pad >= 0 and Input.is_joy_button_pressed(_pad, JOY_BUTTON_START)
	if held:
		_hold += delta
	else:
		_hold = 0.0
		_restart_latched = false
	if _hold >= RESTART_HOLD and not _restart_latched:
		_restart_latched = true
		return true
	return Input.is_action_just_pressed("restart_scene")


func _joy_changed(device: int, connected: bool) -> void:
	if connected and _pad < 0:
		_set_pad(device)
	elif not connected and _pad == device:
		var pads := Input.get_connected_joypads()
		_set_pad(-1 if pads.is_empty() else pads[0])


func _set_pad(device: int) -> void:
	hud.pad = device >= 0
	if _pad != device:
		_stop_rumble()
		_pad = device
		_controller = Controller.new()
		_controller.device = device
		title.mapping = false
		var device_name := Input.get_joy_name(device).to_lower() if device >= 0 else ""
		hud.playstation = "playstation" in device_name or "dualshock" in device_name or "dualsense" in device_name or "ps4" in device_name or "ps5" in device_name
		_hold = 0.0
		_restart_latched = false


func _update_audio(active: bool) -> void:
	if encounter.climax_at > _played_climax_at:
		_played_climax_at = encounter.climax_at
		if active and _focused:
			_climax_audio.play()
	if _climax_audio.playing and not encounter.peak_active():
		_climax_audio.stop()
	if _focused:
		_voiceover.present(encounter, _climax_audio.playing)


func _update_rumble(delta: float) -> void:
	var strengths := encounter.rumble()
	if not _focused or _pad < 0 or strengths == Vector2.ZERO:
		_stop_rumble()
		return
	_rumble_in -= delta
	if _rumble_in <= 0.0:
		_rumble_in = RUMBLE_INTERVAL
		Input.start_joy_vibration(_pad, strengths.x, strengths.y, RUMBLE_INTERVAL * 2.0)
		_rumbling = true


func _stop_rumble() -> void:
	if _pad >= 0 and _rumbling:
		Input.stop_joy_vibration(_pad)
	_rumble_in = 0.0
	_rumbling = false
