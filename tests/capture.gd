extends SceneTree

const Main := preload("res://game/main.gd")
const Encounter := preload("res://game/encounter.gd")
const Title := preload("res://game/title.gd")
const SCENE := preload("res://game/main.tscn")
const DT := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		printerr("Pass an absolute output directory after --.")
		quit(2)
		return

	var output := arguments[0]
	var game: Main = SCENE.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await _capture(output.path_join("menu.png"))
	game.title._show_page(Title.Page.APPEARANCE)
	await _capture(output.path_join("appearance.png"))
	game.title._show_page(Title.Page.CONTROLS)
	await _capture(output.path_join("controls.png"))
	game.title._show_page(Title.Page.LINKS)
	await _capture(output.path_join("links.png"))
	game.title._show_page(Title.Page.CONSENT)
	await _capture(output.path_join("consent.png"))
	game.begin()
	game.hud.pad = true
	game.stage._touch_pose = 2
	for frame in 240:
		var stroke := sin(frame * DT * TAU * 0.76) * 0.50
		game.step(DT, Vector2(0.0, -0.08), Vector2(0.0, stroke))
	game.encounter.check_in()
	for frame in 135:
		game.step(DT, Vector2.ZERO, Vector2(0.0, sin(frame * DT * TAU * 0.76) * 0.5))
	await _capture(output.path_join("aia-reaches.png"))

	while game.encounter.age < 14.95:
		var stroke := sin(game.encounter.age * TAU * 0.76) * 0.54
		game.step(DT, Vector2.ZERO, Vector2(0.0, stroke))
	await _capture(output.path_join("partner-feedback.png"))

	while game.encounter.age < Encounter.LENGTH:
		game.step(DT, Vector2.ZERO, Vector2.ZERO)
		if game.encounter.phase == Encounter.Phase.COMPLETE:
			break
	await _capture(output.path_join("lesson.png"))

	game.restart()
	game.encounter.cycle_hand(0)
	game.encounter.cycle_hand(0)
	for frame in 430:
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0.16, 0.0))
	await _capture(output.path_join("hand-hold.png"))
	quit(1 if _failed else 0)


func _capture(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(path)
	if result != OK:
		_failed = true
		printerr(error_string(result), " while saving ", path)
	else:
		print("Captured ", path)
