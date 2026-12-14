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
	_top_shade = _shade(Color("#211521bd"), Color("#21152100"))
	_bottom_shade = _shade(Color("#21152100"), Color("#211521ed"))
	_gallery = _lesson_button("Manhood photo gallery")
	_gallery.pressed.connect(LearningLinks.open.bind(LearningLinks.MANHOOD, _gallery))
	_back = _lesson_button("Title screen")
	_back.pressed.connect(func() -> void: title_requested.emit())
	_gallery.focus_neighbor_right = _gallery.get_path_to(_back)
	_back.focus_neighbor_left = _back.get_path_to(_gallery)
	resized.connect(_place_lesson_buttons)
	_place_lesson_buttons()


func display(encounter: Encounter) -> void:
	if _phase != encounter.phase or _speaker != encounter.speaker or _line != encounter.line:
		var lesson_started := _phase != Encounter.Phase.COMPLETE and encounter.phase == Encounter.Phase.COMPLETE
		_phase = encounter.phase
		_speaker = encounter.speaker
		_line = encounter.line
		_gallery.visible = _phase == Encounter.Phase.COMPLETE
		_back.visible = _gallery.visible
		if lesson_started:
			_gallery.text = "Manhood photo gallery"
			_back.grab_focus()
		queue_redraw()


func _draw() -> void:
	const MARGIN := 43.0
	draw_texture_rect(_top_shade, Rect2(0, 0, size.x, 170), false)
	draw_texture_rect(_bottom_shade, Rect2(0, size.y - 267.0, size.x, 267.0), false)
	_text(SERIF, "Sex degrees of freedom", Vector2(MARGIN, 78), 44, INK)
	_text(SANS, "Missionary position", Vector2(MARGIN + 2.0, 108), 16, MUTED)

	if _phase == Encounter.Phase.COMPLETE:
		_lesson()
		return

	var guides := Rect2(size.x - MARGIN - 303.0, 41, 303, 178)
	_panel(guides, 13, PANEL)
	_binding(guides.position + Vector2(16, 15), "LS", "Lift and turn", "WASD")
	_binding(guides.position + Vector2(16, 48), "RS", "Shift and depth", "Arrows")
	_binding(guides.position + Vector2(16, 81), "LB / RB", "Move each hand", "Z / C")
	_binding(guides.position + Vector2(16, 114), "LT / RT", "Hand pressure", "Q / E")
	for line_y in [44, 77, 110]:
		draw_line(guides.position + Vector2(16, line_y), guides.position + Vector2(287, line_y), EDGE)
	_text(SANS, "Still sticks pause after a few seconds.", guides.position + Vector2(16, 158), 13, MUTED)

	var caption := Rect2(MARGIN, size.y - 125.0, size.x - 455.0, 85.0)
	_panel(caption, 13, PANEL)
	draw_line(caption.position + Vector2(2, 20), caption.position + Vector2(2, 65), ACCENT, 3.0, true)
	var who := "AIA" if _speaker == Encounter.Speaker.AIA else "LLEM"
	_text(BOLD, who, caption.position + Vector2(21, 29), 13, ACCENT)
	_text(SANS, _line, caption.position + Vector2(21, 63), 24, INK)

	var active := _phase == Encounter.Phase.ACTIVE
	var waiting := _phase in [Encounter.Phase.INVITATION, Encounter.Phase.REJOIN_INVITATION]
	var action_height := 114.0 if active else (48.0 if waiting else 81.0)
	var actions := Rect2(size.x - MARGIN - 303.0, size.y - 66.0 - action_height, 303, action_height)
	_panel(actions, 13, PANEL)
	if waiting:
		_text(SANS, "Waiting for Aia’s answer", actions.position + Vector2(16, 30), 15, INK)
	else:
		if _phase == Encounter.Phase.DISENGAGED:
			_binding(actions.position + Vector2(16, 11), "B / ○", "Ask to rejoin", "J")
		else:
			var check_label := "Ask Aia" if active else "Invite to continue"
			_binding(actions.position + Vector2(16, 11), "A / ×", check_label, "Space")
		_binding(actions.position + Vector2(16, 44), "X / □", "Say something kind", "F")
		if active:
			_binding(actions.position + Vector2(16, 77), "Y / △", "Kiss", "K")
	var restart := "Hold Menu / Options or press R to restart"
	var width := SANS.get_string_size(restart, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_text(SANS, restart, Vector2(size.x - MARGIN - width, size.y - 41.0), 13, MUTED)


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


func _binding(at: Vector2, pad: String, action: String, key: String) -> void:
	_panel(Rect2(at, Vector2(57, 25)), 6, Color("#603e51"), Color("#97677a"))
	var pad_width := BOLD.get_string_size(pad, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_text(BOLD, pad, at + Vector2((57.0 - pad_width) * 0.5, 17.0), 13, INK)
	_text(SANS, action, at + Vector2(70, 18), 15, INK)
	var key_width := SANS.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_text(SANS, key, at + Vector2(270.0 - key_width, 17), 13, MUTED)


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
