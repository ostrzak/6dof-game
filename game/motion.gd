extends RefCounted

const DEADZONE := 0.16
const TRAVEL := Vector3(0.20, 0.13, 0.26)
const TURN_LIMIT := PI / 7.0
const STICK_TRAVEL := Vector3(0.23, 0.17, 0.28)
const STICK_TURN := 0.54
const KEY_TRAVEL := Vector3(0.29, 0.22, 0.35)
const KEY_TURN := 0.92
const RESPONSE := 20.0
const FULL_PACE_SPEED := 0.48
const TURN_DISTANCE_PER_RADIAN := 0.035

var offset := Vector3.ZERO
var yaw := 0.0
var has_input := false

var _velocity := Vector3.ZERO
var _turn_velocity := 0.0
var _previous_left := Vector2.ZERO
var _previous_right := Vector2.ZERO
var _primed := false


func reset() -> void:
	offset = Vector3.ZERO
	yaw = 0.0
	_velocity = Vector3.ZERO
	_turn_velocity = 0.0
	_primed = false
	has_input = false


func prime_sticks() -> void:
	_primed = false


func align_to(depth_target: float, yaw_target: float) -> void:
	yaw = yaw_target
	var fore_aft := (0.5 - depth_target) * (2.0 * TRAVEL.z)
	offset = Vector3(0.0, 0.0, fore_aft).rotated(Vector3.UP, -yaw)


func local_offset() -> Vector3:
	return offset.rotated(Vector3.UP, yaw)


func depth() -> float:
	return clampf(0.5 - local_offset().z / (2.0 * TRAVEL.z), 0.0, 1.0)


func outward_speed() -> float:
	# Use velocity before the travel clamp so a fast stroke reaching the limit can still register.
	return maxf(_velocity.rotated(Vector3.UP, yaw).z, 0.0)


func step(delta: float, left: Vector2, right: Vector2, keys_left: Vector2,
		keys_right: Vector2, can_move: bool) -> float:
	left = _deadzone(left)
	right = _deadzone(right)
	if not _primed:
		_previous_left = left
		_previous_right = right
		_primed = true

	var left_rate := _stick_rate(left, _previous_left, delta)
	var right_rate := _stick_rate(right, _previous_right, delta)
	_previous_left = left
	_previous_right = right
	has_input = (
		left_rate.length_squared() > 0.09 or right_rate.length_squared() > 0.09
		or keys_left != Vector2.ZERO or keys_right != Vector2.ZERO
	)
	if not can_move:
		offset = Vector3.ZERO
		yaw = 0.0
		_velocity = Vector3.ZERO
		_turn_velocity = 0.0
		return 0.0

	var blend := 1.0 - exp(-RESPONSE * delta)
	var target_turn := left_rate.x * STICK_TURN + keys_left.x * KEY_TURN
	_turn_velocity = lerpf(_turn_velocity, clampf(target_turn, -3.4, 3.4), blend)
	var previous_yaw := yaw
	yaw = clampf(yaw + _turn_velocity * delta, -TURN_LIMIT, TURN_LIMIT)

	var stick_velocity := Vector3(right_rate.x, -left_rate.y, right_rate.y) * STICK_TRAVEL
	var key_velocity := Vector3(keys_right.x, -keys_left.y, keys_right.y) * KEY_TRAVEL
	var target_velocity := (stick_velocity + key_velocity).limit_length(1.75)
	target_velocity = target_velocity.rotated(Vector3.UP, -yaw)
	_velocity = _velocity.lerp(target_velocity, blend)
	var previous_offset := offset
	offset = (offset + _velocity * delta).clamp(-TRAVEL, TRAVEL)
	var distance := (offset - previous_offset).length()
	distance += absf(yaw - previous_yaw) * TURN_DISTANCE_PER_RADIAN
	return minf(distance / delta / FULL_PACE_SPEED, 1.0)


func _deadzone(stick: Vector2) -> Vector2:
	# A per-axis deadzone keeps a straight stroke straight when the other axis recenters.
	return Vector2(_deadzone_axis(stick.x), _deadzone_axis(stick.y))


func _deadzone_axis(axis: float) -> float:
	return signf(axis) * clampf((absf(axis) - DEADZONE) / (1.0 - DEADZONE), 0.0, 1.0)


func _stick_rate(stick: Vector2, previous: Vector2, delta: float) -> Vector2:
	return Vector2(
		_outward_delta(stick.x, previous.x),
		_outward_delta(stick.y, previous.y)
	) / delta


func _outward_delta(axis: float, previous: float) -> float:
	# Recentering lets the pose settle. Moving outward on either side starts a new stroke.
	var same_side := signf(axis) == signf(previous)
	var earlier_deflection := absf(previous) if same_side else 0.0
	return signf(axis) * maxf(absf(axis) - earlier_deflection, 0.0)
