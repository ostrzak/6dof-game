extends RefCounted

# Map each logical Godot axis to a physical axis, direction and resting value.
const STEPS := ["Left stick right", "Left stick down", "Right stick right",
	"Right stick down", "Left trigger", "Right trigger"]
var device := -1
var _axes := [0, 1, 2, 3, 4, 5]
var _scale := PackedFloat32Array([1, 1, 1, 1, 1, 1])
var _zero := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var _pending := []
var _rest := PackedFloat32Array()
var _waiting := false
var message := ""


func sample() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for i in 6:
		values.append(Input.get_joy_axis(device, i as JoyAxis) if device >= 0 else 0.0)
	return values


func read(raw: PackedFloat32Array) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	for i in 6:
		var value := (raw[_axes[i]] - _zero[i]) * _scale[i]
		result.append(clampf(value, -1.0 if i < 4 else 0.0, 1.0))
	return result


func calibrate(rest: PackedFloat32Array) -> void:
	_pending.clear()
	_rest = rest.duplicate()
	_waiting = false
	message = STEPS[0]


func update(raw: PackedFloat32Array) -> void:
	if message.is_empty():
		return
	var strongest := 0.0
	var axis := 0
	for i in 6:
		var change := absf(raw[i] - _rest[i])
		if change > strongest:
			strongest = change
			axis = i
	if _waiting:
		if strongest < 0.20:
			_waiting = false
			message = STEPS[_pending.size()]
		return
	if strongest < 0.72:
		return
	for entry in _pending:
		if entry.x == axis:
			message = "Axis already used. Try " + STEPS[_pending.size()]
			return
	var direction := signf(raw[axis] - _rest[axis])
	_pending.append(Vector2(axis, direction))
	if _pending.size() < 6:
		message = "Release to continue"
		_waiting = true
		return
	for i in 6:
		_axes[i] = int(_pending[i].x)
		_zero[i] = _rest[_axes[i]] if i >= 4 else 0.0
		_scale[i] = 1.0 / (_pending[i].y - _zero[i])
	message = ""
