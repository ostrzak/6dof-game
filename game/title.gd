extends Control

const Controller := preload("res://game/controller.gd")

signal start_requested

const Appearance := preload("res://game/appearance.gd")
const LearningLinks := preload("res://game/learning_links.gd")
const MenuStyle := preload("res://game/menu_style.gd")
const SERIF := preload("res://assets/NotoSerif-Regular.ttf")
const TOGETHER := preload("res://assets/together.svg")
const BOLD := preload("res://assets/NotoSans-Bold.ttf")
const INTRO := "Porn can make sex look intense, even aggressive. Sex can be energetic and tender. Listen to each other and talk about what feels good."
const CONTROLS := [
	["Thrust  ·  press lightly to start", "RT  ·  R2", "Hold / release E"],
	["Sway  /  move forward or back", "Left stick", "Arrow keys"],
	["Raise or lower chest  /  turn", "Right stick", "W/S  /  A/D"],
	["Right hand  ·  hand, breast, buttock", "LB  ·  L1", "C"],
	["Squeeze with the right hand", "LT  ·  L2", "Tap Q"],
	["Check in with Aia", "A  ·  Cross", "Space"],
	["Say something kind", "X  ·  Square", "F"],
	["Kiss", "Y  ·  Triangle", "K"],
	["Ask to rejoin after slipping out", "B  ·  Circle", "J"],
	["Restart the scene", "Hold Menu / Options", "R"],
]
const RESOURCES := [
	["Consent and boundaries", "RAINN’s guide to checking in and respecting each other’s boundaries.", LearningLinks.CONSENT],
	["Penis size review", "The study behind the measurements on the anatomy card.", LearningLinks.SIZE_REVIEW],
	["Manhood photo feature", "Laura Dodsworth’s portraits and interviews on body variation.", LearningLinks.MANHOOD],
]

enum Page { MENU, APPEARANCE, CONTROLS, LINKS, CONSENT }
enum Field { SKIN, STYLE, COLOR, WEIGHT }

var appearances: Array[Appearance] = [Appearance.new(false), Appearance.new(true)]
var mapping := false
var _axes_label: Label
var _map_button: Button
var page := Page.MENU

var _layout := Control.new()
var _pages: Array[Control] = []
var _entry_focus: Array[Control] = []
var _menu_buttons: Array[Button] = []
var _options: Array[OptionButton] = []
var _background: GradientTexture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = MenuStyle.make()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#392539"), Color("#201520")])
	_background = GradientTexture2D.new()
	_background.gradient = gradient
	_background.fill_to = Vector2.RIGHT
	_background.width = 256
	_background.height = 2

	add_child(_layout)
	_layout.size = Vector2(1280, 720)
	_layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_center)
	_center()
	_build_menu()
	_build_appearance()
	_build_controls()
	_build_links()
	_build_consent()
	_show_page(Page.MENU)


func open() -> void:
	show()
	_show_page(Page.MENU, true)


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and page != Page.MENU and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_show_page(Page.MENU)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#241823"))
	draw_texture_rect(_background, Rect2(_layout.position, _layout.size), false)


func _center() -> void:
	_layout.position = (size - _layout.size) * 0.5
	queue_redraw()


func _build_menu() -> void:
	var panel := _new_page()
	var artwork := TextureRect.new()
	artwork.texture = TOGETHER
	artwork.position = Vector2(510, 0)
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(artwork)
	var title := _label(panel, "Sex degrees\nof freedom", Rect2(73, 37, 540, 181),
		68, MenuStyle.INK, SERIF)
	title.add_theme_constant_override("line_spacing", -7)
	var intro := _label(panel, INTRO, Rect2(78, 239, 467, 124), 19, MenuStyle.MUTED, MenuStyle.FONT, true)
	intro.add_theme_constant_override("line_spacing", 4)

	for words in ["Start scene", "Appearance", "Controls", "Useful links"]:
		var index := _menu_buttons.size()
		var button := _button(panel, words, Rect2(77, 382 + index * 61, 425, 49))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_font_size_override("font_size", 19)
		_menu_buttons.append(button)

	var start := _menu_buttons[0]
	start.add_theme_stylebox_override("normal", MenuStyle.box(MenuStyle.ACCENT, MenuStyle.ACCENT))
	start.add_theme_stylebox_override("hover", MenuStyle.box(Color("#ffd0b5"), MenuStyle.INK))
	start.add_theme_stylebox_override("pressed", MenuStyle.box(Color("#df9d80"), MenuStyle.INK))
	start.add_theme_stylebox_override("focus", MenuStyle.box(Color.TRANSPARENT, MenuStyle.INK, 9, 3))
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		start.add_theme_color_override(state, Color("#261825"))
	start.pressed.connect(_show_page.bind(Page.CONSENT))
	_menu_buttons[1].pressed.connect(_show_page.bind(Page.APPEARANCE))
	_menu_buttons[2].pressed.connect(_show_page.bind(Page.CONTROLS))
	_menu_buttons[3].pressed.connect(_show_page.bind(Page.LINKS))
	_wire_vertical(_menu_buttons)
	_entry_focus.append(start)
	_label(panel, "D-pad or arrows to move  ·  A or Enter to select",
		Rect2(78, 642, 440, 30), 14, MenuStyle.MUTED)
	_label(panel, "Controller build  ·  0.4", Rect2(78, 673, 440, 24), 13, MenuStyle.MUTED)


func _build_appearance() -> void:
	var panel := _new_page()
	var back := _header(panel, "Appearance")
	_panel(panel, Rect2(66, 155, 1146, 412))
	_label(panel, "Aia", Rect2(418, 182, 308, 49), 26, MenuStyle.ACCENT, SERIF)
	_label(panel, "Llem", Rect2(815, 182, 308, 49), 26, MenuStyle.ACCENT, SERIF)

	var fields := ["Skin tone", "Hairstyle", "Hair colour", "Weight"]
	var choices := [Appearance.SKIN_NAMES, Appearance.STYLE_NAMES, Appearance.HAIR_NAMES, Appearance.WEIGHT_NAMES]
	for field in fields.size():
		var y := 245.0 + field * 71.0
		if field % 2 == 0:
			_panel(panel, Rect2(86, y - 6, 1106, 62), Color("#372638"), Color.TRANSPARENT, 8)
		var label := _label(panel, fields[field], Rect2(103, y, 250, 50), 18, MenuStyle.MUTED)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	for character in appearances.size():
		var x := 418.0 if character == 0 else 815.0
		var appearance := appearances[character]
		var selected := [appearance.skin, appearance.style, appearance.hair_color, appearance.weight]
		for field in fields.size():
			var option := _option(panel, choices[field], Rect2(x, 245.0 + field * 71.0, 340, 50))
			option.select(selected[field])
			option.item_selected.connect(_change_appearance.bind(character, field))
			_options.append(option)

	var row_count := fields.size()
	for index in _options.size():
		var option := _options[index]
		var row := index % row_count
		var adjacent := _options[(index + row_count) % _options.size()]
		var above: Control = back if row == 0 else _options[index - 1]
		var below: Control = back if row == row_count - 1 else _options[index + 1]
		option.focus_neighbor_left = option.get_path_to(adjacent)
		option.focus_neighbor_right = option.get_path_to(adjacent)
		option.focus_neighbor_top = option.get_path_to(above)
		option.focus_neighbor_bottom = option.get_path_to(below)
	back.focus_neighbor_bottom = back.get_path_to(_options[0])
	_entry_focus.append(_options[0])


func _build_controls() -> void:
	var panel := _new_page()
	var back := _header(panel, "Controls")
	_entry_focus.append(back)
	_label(panel, "Set your posture with the right stick. It holds when you let go. The left stick returns to centre. Use RT for the rhythm and add forward or backward movement for more range.",
		Rect2(72, 131, 1115, 68), 19, MenuStyle.INK, MenuStyle.FONT, true)
	_panel(panel, Rect2(66, 207, 1146, 408))
	_label(panel, "Action", Rect2(95, 220, 482, 34), 16, MenuStyle.ACCENT, BOLD)
	_label(panel, "Controller", Rect2(607, 220, 293, 34), 16, MenuStyle.ACCENT, BOLD)
	_label(panel, "Keyboard", Rect2(958, 220, 190, 34), 16, MenuStyle.ACCENT, BOLD)
	for index in CONTROLS.size():
		var y := 260.0 + index * 35.0
		if index % 2 == 0:
			_panel(panel, Rect2(83, y - 2, 1112, 33), Color("#3d293d"), Color.TRANSPARENT, 5)
		var row: Array = CONTROLS[index]
		_label(panel, row[0], Rect2(95, y, 493, 30), 17, MenuStyle.INK)
		_label(panel, row[1], Rect2(607, y, 320, 30), 17, MenuStyle.INK)
		_label(panel, row[2], Rect2(958, y, 230, 30), 17, MenuStyle.INK)
	_map_button = _button(panel, "Map controller", Rect2(66, 631, 200, 44))
	_map_button.pressed.connect(func(): mapping = not mapping)
	_wire_vertical([back, _map_button])
	_axes_label = _label(panel, "", Rect2(285, 618, 930, 68), 16, MenuStyle.ACCENT, BOLD, true)


func show_axes(controller: Controller) -> void:
	var raw := controller.sample()
	if controller.device < 0:
		mapping = false
		_axes_label.text = "No controller detected"
		_map_button.text = "Map controller"
		return
	if mapping:
		if _map_button.text != "Cancel":
			controller.calibrate(raw)
		controller.update(raw)
		mapping = not controller.message.is_empty()
	_map_button.text = "Cancel" if mapping else "Map controller"
	if mapping:
		_axes_label.text = "Move one control fully, then release it.    " + controller.message
		return
	var a := controller.read(raw)
	_axes_label.text = "%s    ·    Release all controls before mapping.\nLeft  %+.2f  %+.2f       Right  %+.2f  %+.2f       LT  %.2f       RT  %.2f" % [
		Input.get_joy_name(controller.device).left(32), a[0], a[1], a[2], a[3], a[4], a[5]]


func _build_links() -> void:
	var panel := _new_page()
	var back := _header(panel, "Useful links")
	var focus: Array[Button] = [back]
	for index in RESOURCES.size():
		var resource: Array = RESOURCES[index]
		var y := 150.0 + index * 131.0
		_panel(panel, Rect2(66, y, 1146, 111))
		_label(panel, resource[0], Rect2(96, y + 18, 826, 38), 24, MenuStyle.INK, BOLD)
		_label(panel, resource[1], Rect2(96, y + 62, 826, 31), 17, MenuStyle.MUTED)
		var link := _button(panel, "Open link", Rect2(1011, y + 32, 170, 47))
		link.pressed.connect(LearningLinks.open.bind(resource[2], link))
		focus.append(link)
	_label(panel, "Links open in your default browser.", Rect2(72, 574, 580, 33), 16, MenuStyle.MUTED)
	_wire_vertical(focus)
	_entry_focus.append(focus[1])


func _build_consent() -> void:
	var page_control := _new_page()
	_panel(page_control, Rect2(300, 127, 680, 466))
	_label(page_control, "Consent comes first", Rect2(340, 163, 600, 70), 43, MenuStyle.INK, SERIF)
	_label(page_control, "Aia and Llem have freely agreed to sex and kissing in this scene.",
		Rect2(343, 253, 586, 58), 21, MenuStyle.INK, MenuStyle.FONT, true)
	_label(page_control, "Consent is mutual and can change at any time. Either person can pause or stop.",
		Rect2(343, 327, 586, 62), 21, MenuStyle.MUTED, MenuStyle.FONT, true)
	_label(page_control, "Listen to what your partner says. If you’re unsure, stop and check in. Respect the answer.",
		Rect2(343, 405, 586, 62), 21, MenuStyle.MUTED, MenuStyle.FONT, true)
	var begin_button := _button(page_control, "Begin scene", Rect2(343, 511, 175, 47))
	var back := _button(page_control, "Back", Rect2(535, 511, 125, 47))
	begin_button.pressed.connect(func() -> void: start_requested.emit())
	back.pressed.connect(_show_page.bind(Page.MENU))
	begin_button.focus_neighbor_right = begin_button.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(begin_button)
	_wire_vertical([begin_button, back])
	_entry_focus.append(begin_button)


func _new_page() -> Control:
	var panel := Control.new()
	panel.size = _layout.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.hide()
	_layout.add_child(panel)
	_pages.append(panel)
	return panel


func _header(parent: Control, heading: String) -> Button:
	_label(parent, heading, Rect2(66, 63, 802, 66), 48, MenuStyle.INK, SERIF)
	var back := _button(parent, "Back", Rect2(1083, 70, 127, 46))
	back.pressed.connect(_show_page.bind(Page.MENU))
	return back


func _show_page(next: Page, start_focused: bool = false) -> void:
	mapping = false
	_map_button.text = "Map controller"
	var previous := page
	page = next
	for index in _pages.size():
		_pages[index].visible = index == page
	var target := _entry_focus[page]
	if page == Page.MENU and not start_focused and previous < _menu_buttons.size():
		target = _menu_buttons[previous]
	target.grab_focus()


func _label(parent: Control, words: String, rect: Rect2, pixels: int, color: Color,
		font: Font = MenuStyle.FONT, wrap: bool = false) -> Label:
	var label := Label.new()
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = words
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", pixels)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label


func _button(parent: Control, words: String, rect: Rect2) -> Button:
	var button := Button.new()
	button.text = words
	parent.add_child(button)
	button.position = rect.position
	button.size = rect.size
	return button


func _panel(parent: Control, rect: Rect2, color: Color = Color("#302031"),
		edge: Color = Color("#705064"), radius: int = 17) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", MenuStyle.box(color, edge, radius))
	parent.add_child(panel)
	panel.position = rect.position
	panel.size = rect.size


func _option(parent: Control, entries: Array, rect: Rect2) -> OptionButton:
	var option := OptionButton.new()
	option.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for value in entries:
		option.add_item(value)
	parent.add_child(option)
	option.position = rect.position
	option.size = rect.size
	return option


func _wire_vertical(items: Array) -> void:
	for index in items.size():
		var control: Control = items[index]
		var previous: Control = items[posmod(index - 1, items.size())]
		var next: Control = items[(index + 1) % items.size()]
		control.focus_neighbor_top = control.get_path_to(previous)
		control.focus_neighbor_bottom = control.get_path_to(next)
		control.focus_previous = control.get_path_to(previous)
		control.focus_next = control.get_path_to(next)


func _change_appearance(value: int, character: int, field: Field) -> void:
	var appearance := appearances[character]
	match field:
		Field.SKIN:
			appearance.skin = value
		Field.STYLE:
			appearance.style = value
		Field.COLOR:
			appearance.hair_color = value
		Field.WEIGHT:
			appearance.weight = value
