extends Node3D

const Shapes := preload("res://game/shapes.gd")
const Figure := preload("res://game/figure.gd")
const Appearance := preload("res://game/appearance.gd")
const Motion := preload("res://game/motion.gd")
const Encounter := preload("res://game/encounter.gd")
const MATTRESS := 0.615
const TOUCH_FINGER_LENGTH := 0.116
enum ArmTarget { FOREARM, UPPER_ARM }
const AIA_TOUCH_POSES: Array[Vector2i] = [
	Vector2i(ArmTarget.FOREARM, ArmTarget.FOREARM),
	Vector2i(ArmTarget.UPPER_ARM, ArmTarget.FOREARM),
	Vector2i(ArmTarget.FOREARM, ArmTarget.UPPER_ARM),
]

var aia := Figure.new()
var llem := Figure.new()

var _separation := 0.0
var _pose_offset := Vector3.ZERO
var _pose_yaw := 0.0
var _gesture := 0.0
var _kiss := 0.0
var _clock := 0.0
var _wrists: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _hand_contact: Array[float] = [0.0, 0.0]
var _touch_pose := randi_range(0, AIA_TOUCH_POSES.size() - 1)
var _body_touch: Array[float] = [0.0, 0.0]
var _touch_frames: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]


func _ready() -> void:
	_build_room()
	add_child(aia)
	aia.build(false, Appearance.new(false))
	add_child(llem)
	llem.build(true, Appearance.new(true))


func reset_pose() -> void:
	_separation = 0.0
	_pose_offset = Vector3.ZERO
	_pose_yaw = 0.0
	_gesture = 0.0
	_kiss = 0.0
	_clock = 0.0
	_hand_contact = [0.0, 0.0]
	_body_touch = [0.0, 0.0]
	_touch_pose = (_touch_pose + randi_range(1, AIA_TOUCH_POSES.size() - 1)) % AIA_TOUCH_POSES.size()


func pose(delta: float, motion: Motion, encounter: Encounter, grip: Vector2) -> void:
	var active := encounter.phase == Encounter.Phase.ACTIVE
	var climax := encounter.climax_weight()
	_clock += delta
	var blend := 1.0 if delta == 0.0 else 1.0 - exp(-10.0 * delta)
	_kiss = lerpf(_kiss, encounter.kiss_weight(), blend)
	var kiss := _kiss
	_separation = move_toward(_separation, 0.0 if active else 1.0, delta * 2.1)
	_pose_offset = _pose_offset.lerp(motion.offset, blend)
	_pose_yaw = lerpf(_pose_yaw, -motion.yaw, blend)
	_gesture = move_toward(_gesture, 1.0 if encounter.holding_up_hand() else 0.0, delta * 2.5)

	var breath := sin(_clock * 2.05) * 0.012
	var eased := smoothstep(0.0, 1.0, _separation)
	var tension := 1.0 - smoothstep(0.25, 0.70, encounter.comfort)
	var ease_y := 0.032 * encounter.comfort + breath + climax * 0.068
	var woman_hips := Vector3(0.0, 0.738, 0.27 - tension * 0.035)
	var woman_shoulders := Vector3(0.0, 0.752 + ease_y + kiss * 0.055, -0.62 - tension * 0.022)
	var woman_head := Vector3(
		0.011 + eased * 0.065 + tension * 0.032,
		0.794 + breath * 0.5 + climax * 0.036 + kiss * 0.098,
		-0.94 - tension * 0.027 + kiss * 0.041
	)
	var gaze := Vector3(0.04 + eased * 0.25 + tension * 0.24, 0.89 + eased * 0.12, 0.42 - eased * 0.25)
	gaze = gaze.lerp(Vector3(0.12, 1.0, 0.07), kiss)
	var blink := 0.28 if fposmod(_clock + 2.3, 5.2) < 0.16 else 1.0
	aia.pose_body(woman_hips, woman_shoulders, woman_head, gaze, Vector3.FORWARD,
		Vector3.RIGHT, blink - maxf(climax, kiss) * 0.68)

	var man_hips := Vector3(0.0, 1.051 + eased * 0.27, 0.36 + eased * 0.24) + _pose_offset
	var man_shoulders := Vector3(0.0, 1.446 + breath + eased * 0.25, -0.55 + eased * 0.44)
	man_shoulders = (man_shoulders - man_hips).rotated(Vector3.UP, _pose_yaw) + man_hips
	man_shoulders += _pose_offset * 0.55
	man_shoulders = man_shoulders.lerp(Vector3(0.031, 1.23, -0.66), kiss)
	var man_head := man_shoulders + Vector3(0.0, 0.026 + eased * 0.031, -0.236).rotated(Vector3.UP, _pose_yaw)
	man_head = man_head.lerp(woman_head + Vector3(0.028, 0.221, 0.033), kiss)
	var man_gaze := (woman_head - man_head).normalized()
	var gaze_blend := 0.23 if encounter.speaker == Encounter.Speaker.LLEM else 0.48
	man_gaze = man_gaze.lerp(Vector3(0.02, -0.78, -0.62), gaze_blend * (1.0 - kiss))
	var man_right := Vector3.RIGHT.rotated(Vector3.UP, _pose_yaw)
	llem.pose_body(man_hips, man_shoulders, man_head, man_gaze, Vector3.FORWARD,
		man_right, 1.0 - kiss * 0.70, true)
	var pelvis_contact := aia.torso.transform * Vector3(0.0, -0.51, 0.70)
	llem.pose_penis(pelvis_contact, eased)

	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		var knee := Vector3(side * (0.578 + eased * 0.055), 1.01 - eased * 0.13 + tension * 0.049, 0.63)
		var ankle := Vector3(side * 0.682, MATTRESS + 0.05, 0.99 + eased * 0.10)
		aia.pose_leg(index, woman_hips + Vector3(side * 0.15, 0.0, 0.04), knee, ankle, 0.08)
		var man_knee := Vector3(side * 0.344, MATTRESS + 0.090, 0.63 + eased * 0.09)
		var man_ankle := Vector3(side * 0.319, MATTRESS + 0.053, 1.13 + eased * 0.06)
		llem.pose_leg(index, man_hips + man_right * side * 0.146, man_knee, man_ankle, 0.16)

		_pose_arms(index, side, encounter, grip[index], eased, kiss, blend,
			woman_shoulders, man_shoulders, man_right)


func _pose_arms(index: int, side: float, encounter: Encounter, grip: float, eased: float,
		kiss: float, blend: float, aia_shoulders: Vector3, man_shoulders: Vector3,
		man_right: Vector3) -> void:
	var target := Vector3(side * 0.402, MATTRESS + 0.044, -0.51)
	match encounter.hands[index]:
		Encounter.Hand.WIDE:
			target = Vector3(side * 0.747, MATTRESS + 0.044, -0.37)
		Encounter.Hand.OFFER:
			target = Vector3(side * 0.64, MATTRESS + 0.084, -0.565)
	target = target.lerp(Vector3(side * 0.402, MATTRESS + 0.044, -0.26), eased)
	_wrists[index] = _wrists[index].lerp(target, blend)
	var upper_wrist := _wrists[index]
	var upper_elbow := Vector3(
		lerpf(side * 0.35, upper_wrist.x, 0.52) + kiss * 0.045 * side,
		1.04 + eased * 0.15 - kiss * 0.087,
		lerpf(-0.41 + eased * 0.23, upper_wrist.z, 0.16)
	)
	llem.pose_arm(index, man_shoulders + side * man_right * 0.235,
		upper_elbow, upper_wrist, upper_wrist + Vector3(side * 0.015, -0.006, -0.125),
		Vector3.RIGHT, grip)

	var shoulder := aia_shoulders + Vector3(side * 0.215, -0.014, 0.034)
	_pose_aia_arm(index, side, shoulder, encounter, blend)


func _pose_aia_arm(index: int, side: float, shoulder: Vector3, encounter: Encounter, blend: float) -> void:
	var hand_lift := _gesture if index == 1 else 0.0
	_hand_contact[index] = lerpf(_hand_contact[index], 1.0 if encounter.joined[index] else 0.0, blend)
	var hold := _hand_contact[index]
	var elbow_hint := Vector3(side * 0.62, MATTRESS + 0.10 + hand_lift * 0.18, -0.39)
	var wrist := Vector3(side * 0.57, MATTRESS + 0.052 + hand_lift * 0.41, -0.86)
	wrist = wrist.lerp(Vector3(side * 0.61, MATTRESS + 0.080, -0.70), hold)
	var finger_offset := Vector3(side * 0.028, 0.006 + hand_lift * 0.13,
		lerpf(-0.114 + hand_lift * 0.06, 0.13, hold))

	var forearm := AIA_TOUCH_POSES[_touch_pose][index] == ArmTarget.FOREARM
	var touch_frame := llem.arm_contact_frame(index, forearm)
	var reach := aia.arm_reach_limit() - 0.012
	if not forearm and shoulder.distance_to(_touch_wrist(touch_frame)) > reach:
		touch_frame = llem.arm_contact_frame(index, true)
	var eligible := encounter.phase == Encounter.Phase.ACTIVE and _clock > 0.30
	eligible = eligible and encounter.hands[index] != Encounter.Hand.OFFER
	eligible = eligible and shoulder.distance_to(_touch_wrist(touch_frame)) <= reach
	if eligible:
		var tracking := 1.0 if _body_touch[index] < 0.01 else minf(blend * 3.2, 1.0)
		_touch_frames[index] = _touch_frames[index].interpolate_with(touch_frame, tracking)
	_body_touch[index] = lerpf(_body_touch[index], 1.0 if eligible else 0.0, blend * 0.60)
	var touch := _body_touch[index] * (1.0 - hold)
	var contact := _touch_frames[index]
	wrist = wrist.lerp(_touch_wrist(contact), touch)
	finger_offset = finger_offset.lerp(contact.basis.y * TOUCH_FINGER_LENGTH, touch)
	var palm_axis := Vector3.RIGHT.lerp(contact.basis.x, touch)
	aia.reach_arm(index, shoulder, wrist, elbow_hint, finger_offset,
		hold * 0.22 + touch * 0.10, palm_axis)


func _touch_wrist(frame: Transform3D) -> Vector3:
	return frame.origin - frame.basis.y * (0.50 * TOUCH_FINGER_LENGTH)


func _build_room() -> void:
	var world := WorldEnvironment.new()
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("#654d63")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#e0c3d6")
	atmosphere.ambient_light_energy = 0.43
	world.environment = atmosphere
	add_child(world)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.35
	camera.position = Vector3(5.55, 3.73, -3.72)
	add_child(camera)
	camera.look_at(Vector3(-0.05, 0.81, 0.02))
	camera.current = true

	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffe4ca")
	key.light_energy = 1.04
	key.rotation_degrees = Vector3(-51.0, -28.0, 8.0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 15.0
	key.shadow_normal_bias = 0.62
	add_child(key)

	var fill := OmniLight3D.new()
	fill.light_color = Color("#e8bfd0")
	fill.light_energy = 0.85
	fill.omni_range = 6.4
	fill.position = Vector3(-1.9, 2.75, -1.4)
	add_child(fill)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(32.0, 32.0)
	var floor_piece := Shapes.solid(self, floor_mesh, Shapes.matte(Color("#745760")))
	floor_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wall := Shapes.matte(Color("#685064"))
	_build_wall(Vector3(-3.17, 2.06, 0.0), Vector3(0.22, 4.2, 12.0), wall)
	_build_wall(Vector3(0.0, 2.06, 3.62), Vector3(10.0, 4.2, 0.22), wall)
	var trim := Shapes.matte(Color("#806575"))
	_build_wall(Vector3(-3.035, 0.068, 0.0), Vector3(0.07, 0.16, 12.0), trim)
	_build_wall(Vector3(0.0, 0.068, 3.49), Vector3(10.0, 0.16, 0.07), trim)

	var rug := Shapes.cylinder(self, Vector3(-0.11, 0.015, 0.14), 2.22, 2.22, 0.027,
		Shapes.matte(Color("#563944")))
	rug.scale.z = 1.17
	rug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rug_inlay := Shapes.cylinder(self, Vector3(-0.11, 0.030, 0.14), 2.17, 2.17, 0.010,
		Shapes.matte(Color("#66434e")))
	rug_inlay.scale.z = 1.17
	rug_inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var frame := Shapes.matte(Color("#734a50"))
	var upholstery := Shapes.matte(Color("#af7e7c"))
	var sheet := Shapes.matte(Color("#c5b5ad"))
	var pillow := Shapes.matte(Color("#cdb1ac"))
	var throw := Shapes.matte(Color("#9c6773"))
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			Shapes.cylinder(self, Vector3(side * 0.99, 0.13, end * 1.38), 0.086, 0.056, 0.24, frame)
	Shapes.rounded_box(self, Vector3(0.0, 0.285, 0.0), Vector3(2.28, 0.28, 3.38), 0.10, frame)
	Shapes.rounded_box(self, Vector3(0.0, 0.438, 0.0), Vector3(2.20, 0.15, 3.28), 0.064, upholstery)
	Shapes.rounded_box(self, Vector3(0.0, 0.537, 0.0), Vector3(2.17, 0.156, 3.25), 0.071, sheet)
	Shapes.rounded_box(self, Vector3(0.0, 0.493, -1.692), Vector3(2.27, 0.64, 0.22), 0.10, upholstery)
	Shapes.rounded_box(self, Vector3(0.018, 0.668, -1.171), Vector3(0.99, 0.155, 0.63), 0.075, pillow)
	var side_pillow := Shapes.rounded_box(self, Vector3(-0.823, 0.660, -1.204),
		Vector3(0.39, 0.139, 0.54), 0.063, throw)
	side_pillow.rotation.y = -0.24
	Shapes.rounded_box(self, Vector3(0.0, 0.622, 1.431), Vector3(2.19, 0.046, 0.40), 0.020, throw)
	Shapes.rounded_box(self, Vector3(0.0, 0.646, 1.552), Vector3(2.19, 0.038, 0.15), 0.017, pillow)
	for side in [-1.0, 1.0]:
		Shapes.rounded_box(self, Vector3(side * 1.082, 0.534, 1.43),
			Vector3(0.036, 0.20, 0.395), 0.016, throw)

	_build_details(frame, pillow, throw)


func _build_wall(point: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := Shapes.solid(self, mesh, material, point)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_details(frame: Material, paper: Material, clay: Material) -> void:
	var pedestal := Vector3(-1.62, 0.0, -1.33)
	Shapes.cylinder(self, pedestal + Vector3(0.0, 0.08, 0.0), 0.31, 0.34, 0.11, frame)
	Shapes.cylinder(self, pedestal + Vector3(0.0, 0.34, 0.0), 0.17, 0.24, 0.52, frame)
	Shapes.cylinder(self, pedestal + Vector3(0.0, 0.62, 0.0), 0.36, 0.36, 0.09, frame)
	var book := Shapes.rounded_box(self, pedestal + Vector3(0.11, 0.700, 0.065),
		Vector3(0.29, 0.065, 0.22), 0.012, clay)
	book.rotation.y = 0.24
	var pages := Shapes.rounded_box(self, pedestal + Vector3(0.123, 0.704, 0.064),
		Vector3(0.27, 0.032, 0.20), 0.012, paper)
	pages.rotation.y = 0.24

	var lamp := pedestal + Vector3(-0.10, 0.0, -0.11)
	var metal := Shapes.matte(Color("#a37b68"), 0.54)
	Shapes.cylinder(self, lamp + Vector3(0.0, 0.681, 0.0), 0.126, 0.14, 0.038, metal)
	Shapes.cylinder(self, lamp + Vector3(0.0, 0.850, 0.0), 0.017, 0.020, 0.325, metal)
	var shade := Shapes.matte(Color("#ead2b1"))
	shade.emission_enabled = true
	shade.emission = Color("#f4ac59")
	shade.emission_energy_multiplier = 0.16
	Shapes.cylinder(self, lamp + Vector3(0.0, 1.057, 0.0), 0.155, 0.248, 0.269, shade)

	var vase := Vector3(-2.41, 0.0, 1.30)
	var ceramic := Shapes.matte(Color("#c58c86"))
	Shapes.ball(self, vase + Vector3.UP * 0.24, Vector3(0.24, 0.27, 0.23), ceramic)
	Shapes.cylinder(self, vase + Vector3.UP * 0.47, 0.104, 0.123, 0.16, ceramic)
	var branch := Shapes.matte(Color("#a09b80"))
	for point in [Vector3(-0.27, 1.36, 0.07), Vector3(0.16, 1.52, -0.18), Vector3(0.25, 1.28, 0.16)]:
		var stem := Shapes.cylinder(self, Vector3.ZERO, 0.006, 0.015, 1.0, branch)
		Shapes.between(stem, vase + Vector3.UP * 0.52, vase + point, 1.0, 1.0)
		for index in 3:
			var leaf_point: Vector3 = vase + Vector3(0.0, 0.58, 0.0).lerp(point, 0.52 + index * 0.17)
			var leaf := Shapes.ball(self, leaf_point, Vector3(0.113, 0.029, 0.053), branch)
			leaf.rotation.z = 0.48 if index % 2 == 0 else -0.54
