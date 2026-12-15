extends Control

signal title_requested

const Encounter := preload("res://game/encounter.gd")
const MenuStyle := preload("res://game/menu_style.gd")
const LearningLinks := preload("res://game/learning_links.gd")
const LESSON_SIZE := Vector2(700, 426)
const SANS := preload("res://assets/NotoSans-Regular.ttf")
const BOLD := preload("res://assets/NotoSans-Bold.ttf")
const SERIF := preload("res://assets/NotoSerif-Regular.ttf")
const INK := Color("#fff3e7")
const MUTED := Color("#e0c3cb")
const ACCENT := Color("#f6bc9d")
const EDGE := Color("#7d5667")
const PANEL := Color("#251a25e8")

var pad := false:
	set(value):
		if pad != value:
			pad = value
			queue_redraw()
var playstation := false:
	set(value):
		if playstation != value:
			playstation = value
			queue_redraw()
var _ready_pose := false
var _placement := ""
var _hint := ""
var _caption_opacity := 0.0
var _waiting := false
var _phase := Encounter.Phase.ACTIVE
var _speaker := Encounter.Speaker.AIA
var _line := ""
var _top_shade: GradientTexture2D
var _bottom_shade: GradientTexture2D
var _gallery: Button
var _back: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = MenuStyle.make()
	_top_shade = _shade(Color("#18131ee6"), Color("#21152100"))
	_bottom_shade = _shade(Color("#21152100"), Color("#17121dfc"))
	_gallery = _lesson_button("Manhood photo gallery")
	_gallery.pressed.connect(LearningLinks.open.bind(LearningLinks.MANHOOD, _gallery))
	_back = _lesson_button("Title screen")
	_back.pressed.connect(func() -> void: title_requested.emit())
	_gallery.focus_neighbor_right = _gallery.get_path_to(_back)
	_back.focus_neighbor_left = _back.get_path_to(_gallery)
	resized.connect(_place_lesson_buttons)
	_place_lesson_buttons()


func display(encounter: Encounter, release_first: bool = false) -> void:
	var last := _phase
	var old_hint := _hint
	var old_opacity := _caption_opacity
	var placement: String = ["", "Hand", "Breast", "Buttock"][encounter.hands[1]]
	if encounter.withdrawn:
		placement = "Released"
	var changed := _placement != placement or _ready_pose != encounter.ready or _line != encounter.line or _speaker != encounter.speaker
	_placement = placement
	_ready_pose = encounter.ready
	_phase = encounter.phase
	_speaker = encounter.speaker
	_line = encounter.line
	_waiting = encounter.waiting_to_speak()
	_hint = _control_hint(encounter)
	if release_first and encounter.ready:
		_hint = _button_name("Release E first", "Release RT first", "Release R2 first")
	var until := maxf(encounter.speech_until + 0.55, encounter.spoken_at + 2.25)
	_caption_opacity = 1.0 - smoothstep(until, until + 0.40, encounter.age)
	if encounter.advice != Encounter.Advice.NONE and encounter.request == encounter.advice:
		_caption_opacity = 1.0
	if _phase != last:
		_gallery.visible = _phase == Encounter.Phase.COMPLETE
		_back.visible = _gallery.visible
		if _gallery.visible:
			_gallery.text = "Manhood photo gallery"
			_back.grab_focus()
	if changed or _phase != last or _hint != old_hint or _caption_opacity != old_opacity:
		queue_redraw()


func _button_name(key: String, xbox: String, ps: String = "") -> String:
	if not pad:
		return key
	return ps if playstation and not ps.is_empty() else xbox


func _control_hint(encounter: Encounter) -> String:
	if _waiting:
		return "Check-in queued" if encounter.pending_check_in() else "Llem is listening"
	match _phase:
		Encounter.Phase.DISENGAGED:
			return "Out of contact"
		Encounter.Phase.REJOIN_INVITATION:
			return "Waiting for Aia’s answer"
	match encounter.request:
		Encounter.Advice.RIGHT_GENTLER, Encounter.Advice.RIGHT_FIRMER:
			return _button_name("Tap Q", "LT", "L2") + "    Adjust right-hand pressure"
		Encounter.Advice.YAW:
			return _button_name("A / D", "Right stick") + "    Turn left or right"
		Encounter.Advice.DEPTH:
			return _button_name("E + arrows", "RT + left stick", "R2 + left stick") + "    Adjust depth"
		Encounter.Advice.PACE, Encounter.Advice.FASTER:
			return _button_name("E", "RT", "R2") + "    Change your rhythm"
	if _ready_pose:
		return _button_name("Hold E", "Press RT lightly", "Press R2 lightly") + "    Begin"
	if encounter.age < 8.0:
		return _button_name("Arrows    Move      ·      W A S D    Set posture", "Left stick    Move      ·      Right stick    Set posture")
	return ""


func _draw() -> void:
	draw_texture_rect(_top_shade, Rect2(0, 0, size.x, 130), false)
	draw_texture_rect(_bottom_shade, Rect2(0, size.y - 228.0, size.x, 228.0), false)
	if _phase == Encounter.Phase.COMPLETE:
		_lesson()
		return

	if not _hint.is_empty():
		var length := SANS.get_string_size(_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_panel(Rect2(31, 26, length + 40.0, 44), 22, Color("#1c1725d6"), Color("#ffdfcf44"))
		_text(SANS, _hint, Vector2(51, 54), 17, INK)
	var restart := _button_name("R", "Hold Menu", "Hold Options") + "   Restart"
	var width := SANS.get_string_size(restart, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	_text(SANS, restart, Vector2(size.x - 39 - width, 54), 15, INK)

	if not _ready_pose and _caption_opacity > 0.0:
		var who := "A I A" if _speaker == Encounter.Speaker.AIA else "L L E M"
		var accent := ACCENT if _speaker == Encounter.Speaker.AIA else Color("#a7e1df")
		var at := Vector2(size.x * 0.5, size.y - 130)
		var who_width := BOLD.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		for side in [-1, 1]:
			var edge := at + Vector2((who_width * 0.5 + 14.0) * side, -6.0)
			draw_line(edge, edge + Vector2(side * 40, 0.0), Color(accent, 0.6 * _caption_opacity), 1.5, true)
		_center_text(BOLD, who, at.y, 16, Color(accent, _caption_opacity))
		_center_text(SANS, _line, at.y + 40.0, 28, Color(INK, _caption_opacity))

	_draw_controls()


func _center_text(font: Font, value: String, y: float, pixels: int, color: Color) -> void:
	var at := Vector2(0.0, y)
	draw_string_outline(font, at + Vector2(0, 1), value, HORIZONTAL_ALIGNMENT_CENTER, size.x,
		pixels, 4, Color("#150f1a", 0.47 * color.a))
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_CENTER, size.x, pixels, color)


func _draw_controls() -> void:
	var bindings := []
	if _ready_pose:
		bindings = [[_button_name("C", "LB", "L1"), _placement], [_button_name("E", "RT", "R2"), "Begin"]]
	elif _phase == Encounter.Phase.ACTIVE:
		bindings = [
			[_button_name("Space", "A", "Cross"), "Ask"],
			[_button_name("F", "X", "Square"), "Be kind"],
			[_button_name("K", "Y", "Triangle"), "Kiss"],
			[_button_name("C", "LB", "L1"), _placement],
			[_button_name("Q", "LT", "L2"), "Squeeze"],
			[_button_name("E", "RT", "R2"), "Thrust"],
		]
	elif _phase == Encounter.Phase.DISENGAGED:
		bindings.append([_button_name("J", "B", "Circle"), "Ask to rejoin"])
		bindings.append([_button_name("F", "X", "Square"), "Be kind"])
	else:
		return
	var cursor := 0.0
	for item: Array in bindings:
		var key_width := BOLD.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var text_width := SANS.get_string_size(item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		item.append(maxf(28.0, key_width + 19.0))
		item.append(text_width)
		cursor += item[2] + text_width + 47.0
	cursor = (size.x - cursor + 37.0) / 2.0
	for item: Array in bindings:
		var at := Vector2(roundf(cursor), size.y - 54)
		var rect := Rect2(at, Vector2(item[2], 28))
		_panel(rect, 8, Color("#473647cb"), Color("#ecceca80"))
		draw_string(BOLD, at + Vector2(0, 19.5), item[0], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 14, INK)
		_text(SANS, item[1], at + Vector2(item[2] + 10, 20), 16, INK)
		cursor += item[2] + item[3] + 47.0


func _lesson() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#1c111c63"))
	var card := Rect2((size - LESSON_SIZE) * 0.5, LESSON_SIZE)
	_panel(Rect2(card.position + Vector2(0, 8), card.size), 19, Color("#160d1670"), Color.TRANSPARENT)
	_panel(card, 19, Color("#2d1f2e"))
	var at := card.position + Vector2(37, 0)
	_text(BOLD, "AVERAGE ERECT LENGTH", at + Vector2(0, 55), 15, ACCENT)
	_text(SERIF, "13.1 CM", at + Vector2(0, 131), 66, INK)
	_text(BOLD, "11.5–14.6 cm", at + Vector2(0, 177), 24, ACCENT)
	_text(SANS, "About two thirds of erect lengths in the study’s model.", at + Vector2(0, 207), 19, INK)
	_text(SANS, "Shape, girth, and glans size vary from person to person.", at + Vector2(0, 244), 19, INK)
	_text(SANS, "Size is only part of sex. Ask each other what feels good.", at + Vector2(0, 271), 19, INK)
	_text(SANS, "Veale et al. · BJU International · 2015", at + Vector2(0, 301), 14, MUTED)
	draw_line(at + Vector2(0, 321), at + Vector2(626, 321), EDGE)
	_text(SANS, "Hold Menu / Options or press R to restart", at + Vector2(0, 403), 13, MUTED)


func _lesson_button(words: String) -> Button:
	var button := Button.new()
	button.text = words
	button.hide()
	add_child(button)
	return button


func _place_lesson_buttons() -> void:
	var origin := (size - LESSON_SIZE) * 0.5 + Vector2(37, 337)
	_gallery.position = origin
	_gallery.size = Vector2(248, 40)
	_back.position = origin + Vector2(263, 0)
	_back.size = Vector2(140, 40)


func _text(font: Font, value: String, at: Vector2, pixels: int, color: Color) -> void:
	draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _panel(rect: Rect2, radius: int, color: Color, edge: Color = EDGE) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.border_color = edge
	draw_style_box(box, rect)


func _shade(first: Color, last: Color) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([first, last])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 2
	texture.height = 256
	texture.fill_from = Vector2(0.0, 0.0)
	texture.fill_to = Vector2(0.0, 1.0)
	return texture
