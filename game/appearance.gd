extends RefCounted

const SKIN_NAMES := ["Fair", "Light", "Tan", "Brown", "Deep brown", "Dark"]
const SKIN_COLORS := [
	Color("#f0c4aa"), Color("#d9a084"), Color("#bb8a73"),
	Color("#996150"), Color("#754d40"), Color("#55362e"),
]
const STYLE_NAMES := ["Crop", "Sweep", "Bun"]
const HAIR_NAMES := ["Black", "Dark brown", "Auburn", "Blond", "Silver"]
const HAIR_COLORS := [
	Color("#27212a"), Color("#4b302f"), Color("#8b4436"), Color("#b98852"), Color("#b6a5a9"),
]
const WEIGHT_NAMES := ["Light", "Medium-light", "Medium", "Medium-heavy", "Heavy"]
const WEIGHT_SCALES := [0.83, 0.92, 1.0, 1.10, 1.21]
# Width, height, and depth of each breast in torso coordinates.
const AIA_BREAST_SIZES: Array[Vector3] = [
	Vector3(0.32, 0.108, 0.37),
	Vector3(0.35, 0.119, 0.42),
	Vector3(0.38, 0.133, 0.48),
	Vector3(0.42, 0.148, 0.54),
	Vector3(0.45, 0.163, 0.60),
]
const LLEM_ABDOMEN_DEPTHS := [0.0, 0.0, 0.0, 0.27, 0.51]

var skin: int
var style: int
var hair_color: int
var weight := 2


func _init(is_llem: bool) -> void:
	skin = 2 if is_llem else 3
	style = 0 if is_llem else 2
	hair_color = 1 if is_llem else 0
