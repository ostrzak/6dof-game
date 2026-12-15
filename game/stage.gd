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
var _cycle := 0.0
var _follow := 0.0
var _soften := 0.0
var _withdraw := 0.0
var _fingers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _mood := 0.0
var _attention := 0.0
var _shadow: MeshInstance3D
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
	_cycle = 0.0
	_follow = 0.0
	_soften = 0.0
	_withdraw = 0.0
	_mood = 0.0
	_attention = 0.0
	_hand_contact = [0.0, 0.0]
	_body_touch = [0.0, 0.0]
	_touch_pose = (_touch_pose + randi_range(1, AIA_TOUCH_POSES.size() - 1)) % AIA_TOUCH_POSES.size()


func pose(delta: float, motion: Motion, encounter: Encounter, grip: Vector2,
		voice: Vector2 = Vector2.ZERO, voiced_breath: Vector2 = Vector2.ZERO) -> void:
	var active := encounter.phase == Encounter.Phase.ACTIVE
	var climax := encounter.climax_weight()
	_clock += delta
	var blend := 1.0 if delta == 0.0 else 1.0 - exp(-10.0 * delta)
	_kiss = lerpf(_kiss, encounter.kiss_weight(), blend)
	var kiss := _kiss
	_separation = move_toward(_separation, 0.0 if active else 1.0, delta * 2.1)
	_pose_offset = motion.offset if active else _pose_offset.lerp(motion.offset, blend)
	_pose_yaw = -motion.yaw if active else lerpf(_pose_yaw, -motion.yaw, blend)
	_gesture = move_toward(_gesture, 1.0 if encounter.holding_up_hand() else 0.0, delta * 2.5)

	# Aia follows with a slight delay, so a change of pace has a visible
	# response independent of the next spoken turn.
	_follow = lerpf(_follow, motion.local_offset().z, 1.0 - exp(-delta * 7.5))
	_soften = lerpf(_soften, encounter.warmth, blend * 0.62)
	_withdraw = lerpf(_withdraw, encounter.tension, blend * 0.7)
	var responding := encounter.age - encounter.positive_at
	var nod := sin(responding * 7.0) * sin(PI * responding / 0.94) if responding < 0.94 else 0.0
	var smile := 1.0 - smoothstep(0.7, 2.4, responding)
	var speaking := encounter.age < encounter.speech_until
	var listening := speaking and encounter.speaker == Encounter.Speaker.LLEM
	_attention = lerpf(_attention, 1.0 if listening else 0.0, blend)
	_mood = lerpf(_mood, clampf(0.85 * _soften + smile + kiss, 0.0, 1.0), blend)
	_cycle += delta * (1.67 + 1.7 * encounter.pace + 0.19 * sin(0.51 * _clock))
	var breath := sin(_cycle) * 0.014 + voiced_breath.x * 0.030
	var eased := smoothstep(0.0, 1.0, _separation)
	var tension := maxf(_withdraw, 1.0 - smoothstep(0.25, 0.70, encounter.comfort))
	var follow := clampf(_follow * 0.38, -0.041, 0.041) * _soften
	var lean := (_soften * 0.054 + 0.015 * smile + 0.028 * _attention) * (1.0 - kiss)
	var ease_y := 0.022 + lean + breath + climax * 0.068
	var woman_hips := Vector3(0.0, 0.706 - follow * 0.34, 0.27 - tension * 0.035 + follow)
	var woman_shoulders := Vector3(0.0, 0.728 + ease_y + kiss * 0.055,
		-0.62 - tension * 0.040 + lean * 0.40 + follow * 0.35)
	var woman_head := Vector3(
		0.011 + eased * 0.065 + tension * 0.061,
		0.835 + breath * 0.54 + climax * 0.034 + kiss * 0.078 + lean * 1.23 + nod * 0.019,
		-0.905 - tension * 0.019 + kiss * 0.041 + lean * 0.92 + follow * 0.45
	)
	var gaze := Vector3(0.36 + eased * 0.15 + tension * 0.40 - _attention * 0.15,
		0.92 + eased * 0.12, 0.39 - eased * 0.25 + nod * 0.28 + lean * 1.54 - tension * 0.31)
	gaze = gaze.lerp(Vector3(0.12, 1.0, 0.07), kiss)
	var blink := smoothstep(0.0, 0.095, absf(fposmod(_clock + 2.3 + sin(_clock * 0.74) * 0.4, 4.85) - 0.10))
	var eyes := blink * (1.0 - maxf(climax, kiss)) * (1.0 - _mood * 0.30)
	aia.pose_body(woman_hips, woman_shoulders, woman_head, gaze, Vector3.FORWARD, Vector3.RIGHT, eyes)
	aia.expression(_mood, tension, maxf(voice.x, climax * 0.40) * (1.0 - kiss), -tension)

	var pivot := Vector3(0.0, 1.006 + eased * 0.27, 0.36 + eased * 0.24)
	var man_hips := pivot + _pose_offset + Vector3(0, 0.065, 0.09) * (1.0 - smoothstep(0.0, 0.18, encounter.age))
	var man_breath := 0.012 * sin(_cycle * 0.92 + 1.36) + voiced_breath.y * 0.020
	var man_right := Vector3.RIGHT.rotated(Vector3.UP, _pose_yaw)
	var lift := sin(motion.inclination)
	var man_shoulders := pivot + Vector3(0, 0.083 + 0.72 * lift + man_breath,
		-0.98 * cos(motion.inclination) + eased * 0.35).rotated(Vector3.UP, _pose_yaw)
	man_shoulders += Vector3(motion.body.x * 0.10, 0, motion.body.y * 0.12).rotated(Vector3.UP, _pose_yaw)
	man_shoulders = man_shoulders.lerp(Vector3(0.031, 1.23, -0.66), kiss)
	_place_hands(encounter, grip.y, woman_head, eased, blend)
	# Keep both wrists in reach, even when yaw and lift are at opposite limits.
	for iteration in 4:
		for index in 2:
			var anchor := _wrists[index] - man_right * (index * 2 - 1) * 0.235
			man_shoulders = anchor + (man_shoulders - anchor).limit_length(llem.arm_reach_limit())
	var man_head := man_shoulders + Vector3(0.0, 0.016 + eased * 0.031, -0.213).rotated(Vector3.UP, _pose_yaw)
	man_head = man_head.lerp(woman_head + Vector3(0.028, 0.221, 0.043), kiss)
	var man_gaze := (woman_head - man_head).normalized()
	var gaze_blend := 0.34 - _attention * 0.2
	man_gaze = man_gaze.lerp(Vector3(0.02, -0.78, -0.62), gaze_blend * (1.0 - kiss))
	llem.pose_body(man_hips, man_shoulders, man_head, man_gaze, Vector3.FORWARD,
		man_right, (1.0 - kiss) * smoothstep(0.0, 0.095, absf(fposmod(_clock + 1.7, 5.3) - 0.11)), true)
	llem.expression(_mood * 0.7, tension * 0.3, voice.y * (1.0 - kiss), 0.0)
	_shadow.position.x = _pose_offset.x * 0.4
	_shadow.position.z = _pose_offset.z * 0.4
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


func _place_hands(encounter: Encounter, pressure: float, skull: Vector3, eased: float, blend: float) -> void:
	var left := skull + Vector3(-0.15, -0.075, 0.06)
	var right := Vector3(0.54, 0.842, -0.53)
	var fingers := Vector3(0.024, -0.016, -0.126)
	if encounter.withdrawn:
		right = Vector3(0.51, 0.75, -0.29)
	else:
		match encounter.hands[1]:
			Encounter.Hand.BREAST:
				var breast := aia.torso.transform * aia._breasts[1].transform
				right = breast.origin + Vector3(breast.basis.x.length() + 0.045 - 0.012 * pressure,
					breast.basis.z.length() * 0.72, 0.025)
				fingers = Vector3(-0.102, 0.018, -0.063)
			Encounter.Hand.BUTTOCK:
				right = aia.torso.transform * Vector3(0.95, -0.265, 0.04)
				right += Vector3(0.046 - 0.012 * pressure, 0.035, -0.012)
				fingers = Vector3(-0.008, -0.052, 0.117)
	for index in 2:
		var target := left if index == 0 else right
		var tips := Vector3(0.11, -0.041, -0.055) if index == 0 else fingers
		var side := index * 2 - 1
		target = target.lerp(Vector3(side * 0.42, 0.86, -0.28), eased)
		_wrists[index] = _wrists[index].lerp(target, blend)
		_fingers[index] = _fingers[index].lerp(tips, blend)


func _pose_arms(index: int, side: float, encounter: Encounter, grip: float, eased: float,
		kiss: float, blend: float, aia_shoulders: Vector3, man_shoulders: Vector3,
		man_right: Vector3) -> void:
	var shoulder_joint := man_shoulders + side * man_right * 0.235
	var hint := Vector3(side * (0.72 + kiss * 0.07), 0.98 + eased * 0.16, -0.19)
	var axis := _fingers[index].cross(Vector3.UP).normalized()
	llem.reach_arm(index, shoulder_joint, _wrists[index], hint, _fingers[index],
		0.18 if index == 0 else (0.0 if encounter.withdrawn else grip), axis)

	var shoulder := aia_shoulders + Vector3(side * 0.215, -0.014, 0.034)
	_pose_aia_arm(index, side, shoulder, encounter, blend)


func _pose_aia_arm(index: int, side: float, shoulder: Vector3, encounter: Encounter, blend: float) -> void:
	var hand_lift := _gesture if index == 1 else 0.0
	_hand_contact[index] = lerpf(_hand_contact[index], 1.0 if encounter.joined[index] else 0.0, blend)
	var hold := _hand_contact[index]
	var elbow_hint := Vector3(side * 0.62, MATTRESS + 0.10 + hand_lift * 0.18, -0.39)
	var wrist := Vector3(side * 0.57, MATTRESS + 0.052 + hand_lift * 0.41, -0.86)
	wrist = wrist.lerp(_wrists[index] + Vector3(0.021, -0.053, -0.132), hold)
	var finger_offset := Vector3(side * 0.028, 0.006 + hand_lift * 0.13,
		lerpf(-0.114 + hand_lift * 0.06, 0.13, hold))

	var forearm := AIA_TOUCH_POSES[_touch_pose][index] == ArmTarget.FOREARM
	var touch_frame := llem.arm_contact_frame(index, forearm)
	var reach := aia.arm_reach_limit() - 0.012
	if not forearm and shoulder.distance_to(_touch_wrist(touch_frame)) > reach:
		touch_frame = llem.arm_contact_frame(index, true)
	var eligible := encounter.phase == Encounter.Phase.ACTIVE and _clock > 0.30
	eligible = eligible and encounter.hands[index] != Encounter.Hand.PALM and not (index == 1 and encounter.withdrawn)
	eligible = eligible and shoulder.distance_to(_touch_wrist(touch_frame)) <= reach
	if eligible:
		var tracking := 1.0 if _body_touch[index] < 0.01 else minf(blend * 3.2, 1.0)
		_touch_frames[index] = _touch_frames[index].interpolate_with(touch_frame, tracking)
	_body_touch[index] = lerpf(_body_touch[index], 1.0 if eligible else 0.0, blend * 0.60)
	var touch := _body_touch[index] * (1.0 - hold) * (1.0 - hand_lift) * (1.0 - _withdraw * 0.20)
	var contact := _touch_frames[index]
	var slide := contact.basis.y * (0.058 * _mood + 0.036 * _soften * sin(_cycle * 0.73))
	wrist = wrist.lerp(_touch_wrist(contact) + slide, touch)
	finger_offset = finger_offset.lerp(contact.basis.y * TOUCH_FINGER_LENGTH, touch)
	var palm_axis := Vector3.RIGHT.lerp(contact.basis.x, touch)
	aia.reach_arm(index, shoulder, wrist, elbow_hint, finger_offset,
		hold * (0.22 + _soften * 0.31) + touch * (0.1 + 0.33 * _mood), palm_axis)


func _touch_wrist(frame: Transform3D) -> Vector3:
	return frame.origin - frame.basis.y * (0.50 * TOUCH_FINGER_LENGTH)


func _build_room() -> void:
	var world := WorldEnvironment.new()
	var atmosphere := Environment.new()
	atmosphere.background_mode = Environment.BG_COLOR
	atmosphere.background_color = Color("#654d63")
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color("#e8dced")
	atmosphere.ambient_light_energy = 0.55
	world.environment = atmosphere
	add_child(world)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.42
	camera.position = Vector3(6.38, 3.13, -2.52)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.91, -0.03))
	camera.current = true

	var key := DirectionalLight3D.new()
	key.light_color = Color("#ffede4")
	key.light_energy = 0.66
	key.rotation_degrees = Vector3(-48.0, 61.0, 0.0)
	key.shadow_enabled = true
	key.directional_shadow_max_distance = 15.0
	key.shadow_normal_bias = 0.66
	key.shadow_opacity = 0.55
	add_child(key)

	var fill := OmniLight3D.new()
	fill.light_color = Color("#ffb591")
	fill.light_energy = 0.8
	fill.omni_range = 6.4
	fill.position = Vector3(-1.9, 2.75, -1.4)
	add_child(fill)

	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(32.0, 32.0)
	var floor_piece := Shapes.solid(self, floor_mesh, Shapes.matte(Color("#503844")))
	floor_piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var wall := Shapes.matte(Color("#3c354e"))
	_build_wall(Vector3(-3.17, 2.06, 0.0), Vector3(0.22, 4.2, 12.0), wall)
	_build_wall(Vector3(0.0, 2.06, 3.62), Vector3(10.0, 4.2, 0.22), wall)
	var trim := Shapes.matte(Color("#46384c"))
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
	var upholstery := Shapes.matte(Color("#745067"))
	var sheet := Shapes.matte(Color("#62818b"))
	var pillow := Shapes.matte(Color("#c8b3a5"))
	var throw := Shapes.matte(Color("#ae6261"))
	for side in [-1.0, 1.0]:
		for end in [-1.0, 1.0]:
			Shapes.cylinder(self, Vector3(side * 0.99, 0.13, end * 1.38), 0.086, 0.056, 0.24, frame)
	Shapes.rounded_box(self, Vector3(0.0, 0.285, 0.0), Vector3(2.28, 0.28, 3.38), 0.10, frame)
	Shapes.rounded_box(self, Vector3(0.0, 0.438, 0.0), Vector3(2.20, 0.15, 3.28), 0.064, upholstery)
	Shapes.rounded_box(self, Vector3(0.0, 0.537, 0.0), Vector3(2.17, 0.156, 3.25), 0.071, sheet)
	Shapes.rounded_box(self, Vector3(0.0, 0.493, -1.692), Vector3(2.27, 0.64, 0.22), 0.10, upholstery)
	Shapes.rounded_box(self, Vector3(0.018, 0.674, -1.113), Vector3(0.99, 0.155, 0.72), 0.075, pillow)
	var side_pillow := Shapes.rounded_box(self, Vector3(-0.823, 0.660, -1.204),
		Vector3(0.39, 0.139, 0.54), 0.063, throw)
	side_pillow.rotation.y = -0.24
	Shapes.rounded_box(self, Vector3(0.0, 0.622, 1.431), Vector3(2.19, 0.046, 0.40), 0.020, throw)
	Shapes.rounded_box(self, Vector3(0.0, 0.646, 1.552), Vector3(2.19, 0.038, 0.15), 0.017, pillow)
	for side in [-1.0, 1.0]:
		Shapes.rounded_box(self, Vector3(side * 1.082, 0.534, 1.43),
			Vector3(0.036, 0.20, 0.395), 0.016, throw)

	_build_details(frame, pillow, throw)
	_shadow = _contact_shadow(Vector2(1.59, 2.72), Vector3(0.0, MATTRESS + 0.001, 0.0), 0.71)
	_contact_shadow(Vector2(3.65, 4.61), Vector3(0.0, 0.05, 0.0), 0.84)
	_contact_shadow(Vector2(0.82, 0.82), Vector3(-2.35, 0.013, 2.65), 0.63)
	# Slim piping along the folded cover and the pillow edge.
	for edge in [1.268, 1.29, 1.503]:
		Shapes.rounded_box(self, Vector3(0, 0.648 if edge < 1.4 else 0.666, edge),
			Vector3(2.16, 0.005, 0.009), 0.002, pillow if edge < 1.4 else throw)


func _contact_shadow(footprint: Vector2, at: Vector3, opacity: float) -> MeshInstance3D:
	var color := Color("#201428", opacity)
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 1.0)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, 0.36, 0.75, 1.0])
	texture.gradient.colors = PackedColorArray([color, Color(color, opacity * 0.8), Color(color, opacity * 0.16), Color(color, 0.0)])
	var material := Shapes.matte(Color.WHITE)
	material.albedo_texture = texture
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var mesh := PlaneMesh.new()
	mesh.size = footprint
	var piece := Shapes.solid(self, mesh, material, at)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece


func _build_wall(point: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var piece := Shapes.solid(self, mesh, material, point)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_details(frame: Material, paper: Material, clay: Material) -> void:
	var pedestal := Vector3(-1.40, 0.0, -1.26)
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
	shade.emission_energy_multiplier = 0.65
	Shapes.cylinder(self, lamp + Vector3(0.0, 1.057, 0.0), 0.155, 0.248, 0.269, shade)

	var glow := OmniLight3D.new()
	glow.position = lamp + Vector3(0.0, 1.05, 0.0)
	glow.light_color = Color("#ffc18c")
	glow.light_energy = 1.13
	glow.omni_range = 2.75
	add_child(glow)
	var vase := Vector3(-2.35, 0.0, 2.65)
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
