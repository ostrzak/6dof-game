extends RefCounted

enum Mode { TILT, SWEEP }

const DEADZONE := 0.135
const TRAVEL := Vector3(0.20, 0.13, 0.26)
const TURN_LIMIT := PI / 7.0
const STICK_TRAVEL := Vector3(0.205, 0.14, 0.24)
const STICK_TURN := 0.50
const TILT_SPEED := Vector3(0.38, 0.265, 0.55)
const TILT_TURN := 1.18
const KEY_TRAVEL := Vector3(0.28, 0.22, 0.335)
const KEY_TURN := 0.92
const RESPONSE := 34.0
const FULL_PACE_SPEED := 0.48
const TURN_DISTANCE_PER_RADIAN := 0.035

var mode := Mode.TILT
# One fixed origin. No world-space position is ever fed into the integrator.
# Yaw rotates the whole local travel box, including its limits and velocity.
var offset: Vector3:
	get:
		return _local.rotated(Vector3.UP, -yaw)
var _local := Vector3.ZERO
var yaw := 0.0
var has_input := false

# Integrate the commanded travel first. A short position filter preserves even
# a one-tick flick and never builds up extra distance against a travel limit.
var _target := Vector3.ZERO
var _target_yaw := 0.0
var _outward_speed := 0.0
var _previous_left := Vector2.ZERO
var _previous_right := Vector2.ZERO
var _primed := false


func reset() -> void:
	align_to(0.5, 0.0)
	_primed = false
	has_input = false


func prime_sticks() -> void:
	_primed = false


func align_to(depth_target: float, yaw_target: float) -> void:
	yaw = yaw_target
	var fore_aft := (0.5 - depth_target) * (2.0 * TRAVEL.z)
	_local = Vector3(0.0, 0.0, fore_aft)
	_target_yaw = yaw
	_target = _local
	_outward_speed = 0.0


func local_offset() -> Vector3:
	return _local


func depth() -> float:
	return clampf(0.5 - local_offset().z / (2.0 * TRAVEL.z), 0.0, 1.0)


func outward_speed() -> float:
	return _outward_speed


func step(delta: float, left: Vector2, right: Vector2, keys_left: Vector2,
		keys_right: Vector2, can_move: bool) -> float:
	if delta <= 0.0:
		return 0.0
	left = _deadzone(left)
	right = _deadzone(right)
	if not _primed:
		_previous_left = left
		_previous_right = right
		_primed = true

	var travel := Vector3(keys_right.x, -keys_left.y, keys_right.y) * KEY_TRAVEL * delta
	var turn := keys_left.x * KEY_TURN * delta
	if mode == Mode.TILT:
		# A quick onset adds a small impulse. A steady tilt then drives at a
		# predictable speed. Letting go cannot generate a counterstroke.
		var flick_left := _sweep(left, _previous_left)
		var flick_right := _sweep(right, _previous_right)
		var tilt := Vector3(right.x - flick_right.x, flick_left.y - left.y, right.y - flick_right.y)
		travel += tilt * TILT_SPEED * delta
		travel += Vector3(flick_right.x, -flick_left.y, flick_right.y) * STICK_TRAVEL * 0.15
		turn += (left.x - flick_left.x) * TILT_TURN * delta + flick_left.x * STICK_TURN * 0.13
		_previous_left = left
		_previous_right = right
	else:
		# Keep a small hysteresis on the return stroke. A few ADC counts of
		# noise around a held angle should never ratchet the body forward.
		var dl := _sweep(left, _previous_left)
		var dr := _sweep(right, _previous_right)
		travel += Vector3(dr.x, -dl.y, dr.y) * STICK_TRAVEL
		turn += dl.x * STICK_TURN
		_previous_left = _track_high(left, _previous_left)
		_previous_right = _track_high(right, _previous_right)
	has_input = travel.length() > 0.013 * delta or absf(turn) > 0.045 * delta
	if not can_move:
		align_to(0.5, 0.0)
		return 0.0

	var blend := 1.0 - exp(-RESPONSE * delta)
	var previous_yaw := yaw
	_target_yaw = clampf(_target_yaw + turn, -TURN_LIMIT, TURN_LIMIT)
	yaw = lerpf(yaw, _target_yaw, blend)

	var old := _local
	var requested := _target + travel
	_target = requested.clamp(-TRAVEL, TRAVEL)
	_local = _local.lerp(_target, blend)
	# Count the edge-crossing tick but never a sustained push into a hard stop.
	_outward_speed = maxf(0.0, (requested.z - old.z) * blend / delta) if _local.z > old.z else 0.0
	var distance := (_local - old).length() + absf(yaw - previous_yaw) * TURN_DISTANCE_PER_RADIAN
	if distance < 0.000001:
		_outward_speed = 0.0
		has_input = false
	return minf(distance / delta / FULL_PACE_SPEED, 1.0)


func _deadzone(stick: Vector2) -> Vector2:
	# Separate axes let a player move straight without nudging the other axis.
	var magnitude := ((stick.abs() - Vector2.ONE * DEADZONE) / (1.0 - DEADZONE)).clampf(0.0, 1.0)
	return stick.sign() * magnitude


func _sweep(current: Vector2, previous: Vector2) -> Vector2:
	return current.sign() * (current.abs() - (current.sign() * previous).maxf(0.0)).maxf(0.0)


func _track_high(current: Vector2, previous: Vector2) -> Vector2:
	return current.sign() * (current.sign() * previous).clamp(current.abs(), current.abs() + Vector2.ONE * 0.018)
