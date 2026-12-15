extends RefCounted

const DEADZONE := 0.12
const TURN_LIMIT := deg_to_rad(25.0)
const START_ANGLE := deg_to_rad(24.0)
const START_TRIGGER := 0.12
const FULL_PACE_SPEED := 0.48
const RESPONSE := 27.1

var yaw := 0.0
var inclination := START_ANGLE
var body := Vector2.ZERO
var thrust := 0.0
var has_input := false
var _outward_speed := 0.0
var _armed := false
var offset: Vector3:
	get:
		return local_offset().rotated(Vector3.UP, -yaw)


func reset() -> void:
	yaw = 0.0
	inclination = START_ANGLE
	body = Vector2.ZERO
	thrust = 0.0
	has_input = false
	_outward_speed = 0.0
	_armed = false


func depth() -> float:
	return clampf(0.22 + 0.56 * thrust - 0.22 * body.y, 0.0, 1.0)


func local_offset() -> Vector3:
	# Rotation about the hip shifts the pelvis, independently of torso travel.
	var pitch := (thrust - 0.5) * 0.68
	return Vector3(0.16 * body.x, 0.026 * (1.0 - cos(pitch)) - 0.035 * sin(pitch),
		0.12 * body.y - 0.31 * sin(pitch))


func outward_speed() -> float:
	return _outward_speed


func step(delta: float, left: Vector2, right: Vector2, keys_left: Vector2,
		keys_right: Vector2, can_move: bool, trigger: float = 0.0) -> float:
	if not can_move or delta <= 0.0:
		_outward_speed = 0.0
		has_input = false
		return 0.0
	var old := local_offset()
	var old_depth := depth()
	var plane := (_deadzone(left, DEADZONE) + keys_left).clampf(-1.0, 1.0)
	var rates := (_deadzone(right, 0.15) + keys_right).clampf(-1.0, 1.0)
	var blend := 1.0 - exp(-RESPONSE * delta)
	body = body.lerp(plane, blend)
	thrust = lerpf(thrust, clampf(trigger, 0.0, 1.0), blend)
	yaw = clampf(yaw + rates.x * deg_to_rad(48.0) * delta, -TURN_LIMIT, TURN_LIMIT)
	inclination = clampf(inclination - rates.y * deg_to_rad(35.0) * delta,
		deg_to_rad(8.0), deg_to_rad(42.0))
	# Only a real outward crossing can disengage. Rearm inside the range
	# so a held input during a rejoin cannot cause a second immediate slip.
	_outward_speed = 0.0
	if depth() > 0.15:
		_armed = true
	if _armed and trigger < 0.08 and plane.y > 0.82 and body.y > 0.82:
		_outward_speed = maxf(0.0, (old_depth - depth()) * 0.45 / delta)
		if depth() <= 0.04:
			_armed = false
	var speed := old.distance_to(local_offset()) / delta
	has_input = speed > 0.013 or rates.length() > 0.04
	return minf(speed / FULL_PACE_SPEED, 1.0)


func _deadzone(stick: Vector2, zone: float) -> Vector2:
	return stick.sign() * ((stick.abs() - Vector2.ONE * zone) / (1.0 - zone)).clampf(0.0, 1.0)
