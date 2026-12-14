extends RefCounted

const FONT := preload("res://assets/NotoSans-Regular.ttf")
const INK := Color("#fff3e7")
const MUTED := Color("#e0c3cb")
const ACCENT := Color("#f6bc9d")
const EDGE := Color("#805b6d")


static func box(fill: Color, edge: Color, radius: int = 9, border: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(border)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style


static func make() -> Theme:
	var theme := Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 17
	for type in [&"Button", &"OptionButton"]:
		theme.set_stylebox(&"normal", type, box(Color("#412d3f"), EDGE))
		theme.set_stylebox(&"hover", type, box(Color("#52364a"), ACCENT))
		theme.set_stylebox(&"pressed", type, box(Color("#674456"), ACCENT))
		theme.set_stylebox(&"focus", type, box(Color.TRANSPARENT, ACCENT, 9, 2))
		for color_name in [&"font_color", &"font_hover_color", &"font_focus_color", &"font_pressed_color"]:
			theme.set_color(color_name, type, INK)
	theme.set_stylebox(&"panel", &"PopupMenu", box(Color("#352437"), EDGE))
	theme.set_stylebox(&"hover", &"PopupMenu", box(Color("#674456"), Color.TRANSPARENT, 4))
	theme.set_color(&"font_color", &"PopupMenu", INK)
	theme.set_color(&"font_hover_color", &"PopupMenu", INK)
	return theme
