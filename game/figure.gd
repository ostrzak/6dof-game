extends Node3D

const Shapes := preload("res://game/shapes.gd")
const Appearance := preload("res://game/appearance.gd")
const ARM_END_MARGIN := 0.012
const AIA_UPPER_ARM := 0.332
const AIA_FOREARM := 0.285
const LLEM_UPPER_ARM := 0.430
const LLEM_FOREARM := 0.385
const PENIS_LENGTH := 0.166
const PENIS_RADIUS := 0.022
const PENIS_ATTACHMENT := Vector3(0.0, -0.47, 0.65)
const LIMB_PROFILE: Array[Vector3] = [
	Vector3(-0.57, 0.10, 0.10), Vector3(-0.48, 0.81, 0.82), Vector3(-0.30, 1.0, 0.97),
	Vector3(0.10, 0.90, 0.92), Vector3(0.40, 0.70, 0.71), Vector3(0.50, 0.54, 0.55),
	Vector3(0.57, 0.10, 0.10)
]
const AIA_BODY_PROFILE: Array[Vector3] = [
	Vector3(-0.64, 0.025, 0.030), Vector3(-0.52, 0.75, 0.86), Vector3(-0.35, 1.0, 0.98),
	Vector3(-0.11, 0.77, 0.80), Vector3(0.10, 0.85, 0.89), Vector3(0.34, 1.10, 1.02),
	Vector3(0.47, 1.02, 0.86), Vector3(0.55, 0.61, 0.60), Vector3(0.61, 0.07, 0.07)
]
const LLEM_BODY_PROFILE: Array[Vector3] = [
	Vector3(-0.64, 0.025, 0.030), Vector3(-0.52, 0.64, 0.73), Vector3(-0.35, 0.86, 0.91),
	Vector3(-0.11, 0.87, 0.86), Vector3(0.10, 0.98, 0.93), Vector3(0.34, 1.10, 1.02),
	Vector3(0.47, 1.04, 0.86), Vector3(0.55, 0.61, 0.60), Vector3(0.61, 0.07, 0.07)
]
const BREAST_PROFILE: Array[Vector3] = [
	Vector3(-1.0, 0.025, 0.030), Vector3(-0.84, 0.56, 0.58),
	Vector3(-0.56, 0.86, 0.89), Vector3(-0.18, 1.0, 1.0),
	Vector3(0.20, 0.97, 0.92), Vector3(0.60, 0.74, 0.66),
	Vector3(0.87, 0.43, 0.36), Vector3(1.0, 0.025, 0.030)
]
const PENIS_PROFILE: Array[Vector3] = [
	Vector3(-0.50, 0.80, 0.80), Vector3(-0.32, 1.0, 0.97),
	Vector3(0.09, 0.90, 0.91), Vector3(0.24, 0.79, 0.81),
	Vector3(0.31, 0.99, 0.96), Vector3(0.41, 0.87, 0.82),
	Vector3(0.48, 0.45, 0.44), Vector3(0.50, 0.04, 0.04)
]

static var _aia_torso_mesh: ArrayMesh
static var _breast_mesh: ArrayMesh
static var _llem_torso_meshes: Dictionary = {}

var torso: MeshInstance3D
var neck: MeshInstance3D
var head := Node3D.new()

var _skin: StandardMaterial3D
var _hair: StandardMaterial3D
var _lid: StandardMaterial3D
var _lips: StandardMaterial3D
var _limb_mesh: ArrayMesh
var _breasts: Array[MeshInstance3D] = []
var _penis: MeshInstance3D
var _upper_arms: Array[MeshInstance3D] = []
var _forearms: Array[MeshInstance3D] = []
var _shoulders: Array[MeshInstance3D] = []
var _elbows: Array[MeshInstance3D] = []
var _hands: Array[MeshInstance3D] = []
var _fingers: Array[MeshInstance3D] = []
var _thighs: Array[MeshInstance3D] = []
var _shins: Array[MeshInstance3D] = []
var _knees: Array[MeshInstance3D] = []
var _feet: Array[MeshInstance3D] = []
var _lids: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _brows: Array[MeshInstance3D] = []
var _smile: Array[MeshInstance3D] = []
var _mouth: MeshInstance3D
var _lip: MeshInstance3D
var _irises: Array[MeshInstance3D] = []
var _hair_styles: Array[Node3D] = []
var _upper := false
var _weight := 1.0


func build(is_upper: bool, appearance: Appearance) -> void:
	_upper = is_upper
	_skin = Shapes.matte(Color.WHITE, 0.76)
	_hair = Shapes.matte(Color.WHITE, 0.68)
	_lid = Shapes.matte(Color.WHITE)
	_lips = Shapes.matte(Color.WHITE)
	_limb_mesh = Shapes.profile(LIMB_PROFILE)
	var body_mesh := _llem_body_mesh(appearance.weight) if is_upper else _aia_body_mesh()
	torso = Shapes.solid(self, body_mesh, _skin)
	if is_upper:
		_penis = Shapes.solid(self, Shapes.profile(PENIS_PROFILE), _skin)
	else:
		if _breast_mesh == null:
			_breast_mesh = Shapes.profile(BREAST_PROFILE, 5, 44)
		for index in 2:
			_breasts.append(Shapes.solid(torso, _breast_mesh, _skin))
	neck = Shapes.solid(self, _limb_mesh, _skin)
	add_child(head)
	_build_head()
	for side in [-1.0, 1.0]:
		_upper_arms.append(Shapes.solid(self, _limb_mesh, _skin))
		_forearms.append(Shapes.solid(self, _limb_mesh, _skin))
		_shoulders.append(Shapes.ball(self, Vector3.ZERO, Vector3.ONE, _skin))
		var elbow_width := 0.058 if is_upper else 0.046
		_elbows.append(Shapes.ball(self, Vector3.ZERO, Vector3.ONE * elbow_width, _skin))
		var hand := Shapes.ball(self, Vector3.ZERO, Vector3(0.047, 0.079, 0.032), _skin)
		_hands.append(hand)
		Shapes.ball(hand, Vector3(side * 0.71, -0.22, 0.16),
			Vector3(0.42, 0.71, 0.48), _skin)
		for finger in 4:
			_fingers.append(Shapes.ball(hand, Vector3((finger - 1.5) * 0.44, 0.82, 0.04),
				Vector3(0.19, 0.43 - absf(finger - 1.5) * 0.057, 0.31), _skin))
		_thighs.append(Shapes.solid(self, _limb_mesh, _skin))
		_shins.append(Shapes.solid(self, _limb_mesh, _skin))
		_knees.append(Shapes.ball(self, Vector3.ZERO, Vector3(0.091, 0.085, 0.091), _skin))
		_feet.append(Shapes.ball(self, Vector3.ZERO, Vector3(0.067, 0.055, 0.139), _skin))
	apply_appearance(appearance)


func apply_appearance(appearance: Appearance) -> void:
	var skin: Color = Appearance.SKIN_COLORS[appearance.skin]
	_skin.albedo_color = skin
	_hair.albedo_color = Appearance.HAIR_COLORS[appearance.hair_color]
	_lid.albedo_color = skin.lerp(Color("#39252d"), 0.63)
	_lips.albedo_color = skin.lerp(Color("#71373d"), 0.58)
	_weight = Appearance.WEIGHT_SCALES[appearance.weight]
	if _upper:
		torso.mesh = _llem_body_mesh(appearance.weight)
	else:
		_fit_breasts(appearance.weight)
	for index in _hair_styles.size():
		_hair_styles[index].visible = index == appearance.style


func _fit_breasts(weight: int) -> void:
	var size := Appearance.AIA_BREAST_SIZES[weight]
	var spread := 0.414 + (size.x - 0.32) * 0.36
	var height := 0.25 - (size.y - 0.108) * 0.87
	var depth := 0.70 + (size.z - 0.37) * 0.14
	for index in _breasts.size():
		var side := -1.0 if index == 0 else 1.0
		var breast := _breasts[index]
		breast.position = Vector3(side * spread, height, depth)
		breast.rotation = Vector3(-0.08, side * 0.18, -side * 0.08)
		breast.scale = size


static func _aia_body_mesh() -> ArrayMesh:
	if _aia_torso_mesh == null:
		_aia_torso_mesh = Shapes.profile(AIA_BODY_PROFILE, 7, 56)
	return _aia_torso_mesh


static func _llem_body_mesh(weight: int) -> ArrayMesh:
	var abdomen: float = Appearance.LLEM_ABDOMEN_DEPTHS[weight]
	if not _llem_torso_meshes.has(abdomen):
		var subdivisions := 6 if abdomen > 0.0 else 3
		var sides := 48 if abdomen > 0.0 else 28
		_llem_torso_meshes[abdomen] = Shapes.profile(LLEM_BODY_PROFILE, subdivisions, sides, abdomen)
	return _llem_torso_meshes[abdomen]


func pose_body(hips: Vector3, shoulders: Vector3, skull: Vector3, gaze: Vector3,
		head_up: Vector3, right: Vector3, eye_open: float, face_down: bool = false) -> void:
	var width := 0.274 if _upper else 0.243
	var depth := 0.158 if _upper else 0.133
	var torso_right := -right if face_down else right
	Shapes.between(torso, hips, shoulders, width * _weight, depth * _weight, torso_right)
	Shapes.between(neck, shoulders, skull, 0.079 * _weight, 0.074 * _weight, right)
	head.transform = Transform3D(Basis.looking_at(gaze, head_up, true), skull)
	head.scale = Vector3.ONE * lerpf(1.0, _weight, 0.26)
	for index in _eyes.size():
		var opening := clampf(eye_open, 0.03, 1.0)
		_eyes[index].scale.y = 0.009 * opening
		_irises[index].scale.y = 0.008 * opening
		_eyes[index].visible = opening > 0.26
		_irises[index].visible = _eyes[index].visible
		_lids[index].visible = not _eyes[index].visible


func expression(soften: float, tension: float, mouth: float, look_side: float) -> void:
	var lift := soften * 0.009 - tension * 0.004
	_lip.position.y = -0.069 - mouth * 0.010
	_mouth.scale = Vector3(0.026 + soften * 0.004 - mouth * 0.008, 0.002 + 0.012 * mouth, 0.007)
	_mouth.position.y = -0.064 - mouth * 0.006
	for index in 2:
		var side := -1.0 if index == 0 else 1.0
		_smile[index].position.y = -0.063 + lift * 0.50
		_smile[index].rotation.z = side * lift * 30.0
		_brows[index].rotation.z = side * (-0.12 - 0.35 * tension + 0.11 * soften)
		_brows[index].position.y = 0.041 + tension * 0.009 + soften * 0.003
		_irises[index].position.x = side * 0.045 + look_side * 0.008


func pose_penis(contact: Vector3, separation: float) -> void:
	var attachment := torso.transform * PENIS_ATTACHMENT
	var pelvis_front := torso.basis.z.normalized()
	var reach := contact - attachment
	var tangent := reach.slide(pelvis_front).limit_length(0.15)
	var toward_partner := (pelvis_front * maxf(reach.dot(pelvis_front), 0.075) + tangent).normalized()
	var direction := toward_partner.slerp(pelvis_front, separation)
	Shapes.between(_penis, attachment, attachment + direction * PENIS_LENGTH,
		PENIS_RADIUS, PENIS_RADIUS, torso.basis.x.normalized())


func pose_arm(index: int, shoulder: Vector3, elbow: Vector3, wrist: Vector3,
		fingertips: Vector3, hand_right: Vector3, grip: float = 0.0) -> void:
	var width := 0.090 if _upper else 0.074
	width *= _weight
	Shapes.between(_upper_arms[index], shoulder, elbow, width, width * 0.91)
	Shapes.between(_forearms[index], elbow, wrist, width * 0.78, width * 0.73)
	_shoulders[index].position = shoulder.lerp(elbow, 0.11)
	_shoulders[index].scale = Vector3(0.82, 0.89, 0.76) * width
	_elbows[index].position = elbow
	var joint_width := 0.066 if _upper else 0.053
	_elbows[index].scale = Vector3.ONE * joint_width * _weight
	var hand_scale := lerpf(1.0, _weight, 0.38)
	Shapes.between(_hands[index], wrist, fingertips, 0.052 * hand_scale, 0.035 * hand_scale, hand_right)
	_hands[index].basis.y *= 0.60
	for finger in 4:
		var joint := _fingers[index * 4 + finger]
		joint.position.y = 0.82 - 0.24 * grip
		joint.position.z = 0.04 + 0.45 * grip
		joint.rotation.x = 0.88 * grip


func reach_arm(index: int, shoulder: Vector3, target_wrist: Vector3, elbow_hint: Vector3,
		finger_offset: Vector3, grip: float = 0.0, hand_right: Vector3 = Vector3.RIGHT) -> void:
	var upper_length := LLEM_UPPER_ARM if _upper else AIA_UPPER_ARM
	var forearm_length := LLEM_FOREARM if _upper else AIA_FOREARM
	var reach := target_wrist - shoulder
	var direction := reach.normalized()
	if direction == Vector3.ZERO:
		direction = Vector3.DOWN
	var distance := clampf(reach.length(), upper_length - forearm_length + 0.025,
		arm_reach_limit())
	var elbow_distance := (distance * distance + upper_length * upper_length
		- forearm_length * forearm_length) / (2.0 * distance)
	var bend := (elbow_hint - shoulder).slide(direction).normalized()
	if bend == Vector3.ZERO:
		bend = direction.cross(Vector3.RIGHT).normalized()
	if bend == Vector3.ZERO:
		bend = direction.cross(Vector3.UP).normalized()
	var bend_distance := sqrt(maxf(0.0, upper_length * upper_length - elbow_distance * elbow_distance))
	var elbow := shoulder + direction * elbow_distance + bend * bend_distance
	var wrist := shoulder + direction * distance
	pose_arm(index, shoulder, elbow, wrist, wrist + finger_offset, hand_right, grip)


func arm_reach_limit() -> float:
	var length := LLEM_UPPER_ARM + LLEM_FOREARM if _upper else AIA_UPPER_ARM + AIA_FOREARM
	return length - ARM_END_MARGIN


func arm_contact_frame(index: int, forearm: bool) -> Transform3D:
	var arm := _forearms[index] if forearm else _upper_arms[index]
	var side := -1.0 if index == 0 else 1.0
	var along := -0.07 if forearm else 0.22
	var fingers := -arm.basis.y.normalized()
	var outward := arm.basis.x.normalized() * side
	var surface := arm.position + arm.basis.y * along
	surface += outward * (arm.basis.x.length() * 0.84 + 0.024)
	return Transform3D(Basis(fingers.cross(outward), fingers, outward), surface)


func pose_leg(index: int, hip: Vector3, knee: Vector3, ankle: Vector3, foot_angle: float) -> void:
	var width := (0.139 if _upper else 0.132) * _weight
	Shapes.between(_thighs[index], hip, knee, width, width * 0.91)
	_knees[index].position = knee
	_knees[index].scale = Vector3(0.091, 0.085, 0.091) * _weight
	Shapes.between(_shins[index], knee, ankle, 0.089 * _weight, 0.086 * _weight)
	_feet[index].position = ankle + Vector3(0.0, 0.006, 0.09)
	_feet[index].rotation = Vector3(foot_angle, (index - 0.5) * 0.19, 0.0)


func _build_head() -> void:
	var sclera := Shapes.matte(Color("#d1bbb5"), 0.62)
	var iris := Shapes.matte(Color("#39262c"), 0.53)
	var width := 0.122 if _upper else 0.111
	var jaw := width * (0.90 if _upper else 0.77)
	var head_profile: Array[Vector3] = [
		Vector3(-0.151, 0.021, 0.032), Vector3(-0.124, jaw * 0.63, 0.081),
		Vector3(-0.083, jaw, 0.104), Vector3(-0.025, width, 0.115),
		Vector3(0.038, width, 0.123), Vector3(0.104, width * 0.88, 0.111),
		Vector3(0.145, width * 0.52, 0.069), Vector3(0.155, 0.012, 0.016)
	]
	Shapes.solid(head, Shapes.profile(head_profile), _skin)
	_build_hair(width)

	for side in [-1.0, 1.0]:
		Shapes.ball(head, Vector3(side * width * 0.96, -0.005, -0.007),
			Vector3(0.025, 0.040, 0.024), _skin)
		Shapes.ball(head, Vector3(side * width * 1.05, -0.003, 0.010),
			Vector3(0.009, 0.022, 0.009), _lips)
		var eye_point := Vector3(side * 0.046, 0.019, 0.108 if _upper else 0.105)
		var eye_shape := Shapes.ball(head, eye_point, Vector3(0.021, 0.008, 0.009), sclera)
		eye_shape.rotation.z = side * 0.09
		_eyes.append(eye_shape)
		_irises.append(Shapes.ball(head, eye_point + Vector3(-0.002, 0.0, 0.008),
			Vector3(0.007, 0.007, 0.0035), iris))
		_lids.append(Shapes.ball(head, eye_point + Vector3(0.0, 0.0, 0.009), Vector3(0.019, 0.003, 0.0038), _lid))
		_brows.append(Shapes.ball(head, eye_point + Vector3(0.0, 0.023, 0.001),
			Vector3(0.026, 0.005, 0.008), _lid))
		_smile.append(Shapes.ball(head, Vector3(side * 0.016, -0.063, 0.108),
			Vector3(0.019, 0.004, 0.008), _lips))

	Shapes.ball(head, Vector3(0.0, 0.004, 0.115), Vector3(0.017, 0.032, 0.018), _skin)
	Shapes.ball(head, Vector3(0.0, -0.022, 0.126), Vector3(0.021, 0.015, 0.018), _skin)
	_lip = Shapes.ball(head, Vector3(0.0, -0.069, 0.106), Vector3(0.026, 0.006, 0.008), _lips)
	_mouth = Shapes.ball(head, Vector3(0.0, -0.064, 0.111), Vector3(0.024, 0.002, 0.007), iris)


func _build_hair(width: float) -> void:
	for index in Appearance.STYLE_NAMES.size():
		var style := Node3D.new()
		head.add_child(style)
		_hair_styles.append(style)
		Shapes.ball(style, Vector3(0.0, 0.063, -0.040),
			Vector3(width * 1.05, 0.115, 0.119), _hair)
		Shapes.ball(style, Vector3(0.0, -0.003, -0.073),
			Vector3(width * 0.96, 0.111, 0.079), _hair)
		Shapes.ball(style, Vector3(0.0, 0.117, -0.013),
			Vector3(width * 0.99, 0.061, 0.115), _hair)
		match index:
			0:
				Shapes.ball(style, Vector3(-0.020, 0.109, -0.010),
					Vector3(width * 0.90, 0.063, 0.105), _hair).rotation.z = 0.12
			1:
				Shapes.ball(style, Vector3(-0.032, 0.110, 0.015),
					Vector3(width * 0.92, 0.078, 0.113), _hair).rotation.z = 0.33
				Shapes.ball(style, Vector3(-0.093, 0.062, 0.048),
					Vector3(0.056, 0.060, 0.066), _hair).rotation.z = -0.50
			2:
				Shapes.ball(style, Vector3(-0.075, 0.004, -0.133),
					Vector3(0.083, 0.093, 0.089), _hair)
				Shapes.ball(style, Vector3(0.038, 0.110, -0.019),
					Vector3(width * 0.78, 0.066, 0.104), _hair).rotation.z = 0.31
