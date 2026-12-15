extends SceneTree

const Appearance := preload("res://game/appearance.gd")
const Encounter := preload("res://game/encounter.gd")
const Main := preload("res://game/main.gd")
const MAIN_SCENE := preload("res://game/main.tscn")
const FAIR_SKIN := 0
const DT := 1.0 / 60.0
const SAMPLE_FRAME := 18 * 60


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not DirAccess.dir_exists_absolute(args[0]):
		printerr("Pass an existing absolute output directory after --.")
		quit(2)
		return

	var game: Main = MAIN_SCENE.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var aia := game.title.appearances[0]
	var llem := game.title.appearances[1]
	aia.skin = FAIR_SKIN
	llem.skin = FAIR_SKIN
	game.begin()

	for frame in SAMPLE_FRAME:
		var stroke := sin(frame * DT * TAU * 0.76) * 0.62
		game.step(DT, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0.5 + stroke * 0.42))

	var camera := root.get_camera_3d()
	if camera == null or not game.stage.is_ancestor_of(camera) or game.encounter.phase != Encounter.Phase.ACTIVE:
		printerr("Expected the gameplay camera and active motion.")
		quit(1)
		return

	var captured := 0
	for aia_weight in Appearance.WEIGHT_NAMES.size():
		aia.weight = aia_weight
		game.stage.aia.apply_appearance(aia)
		for llem_weight in Appearance.WEIGHT_NAMES.size():
			llem.weight = llem_weight
			game.stage.llem.apply_appearance(llem)
			# Refit the figures to the same pose without advancing the encounter.
			game.stage.pose(0.0, game.motion, game.encounter, Vector2.ZERO)
			await process_frame
			await RenderingServer.frame_post_draw
			await process_frame
			await RenderingServer.frame_post_draw
			var filename := "aia-%02d_llem-%02d.png" % [aia_weight + 1, llem_weight + 1]
			var result := root.get_texture().get_image().save_png(args[0].path_join(filename))
			if result != OK:
				printerr("Could not save ", filename, " (", error_string(result), ")")
				quit(1)
				return
			captured += 1

	print("Captured %d Fair-skin weight pairings from the gameplay camera at %.2f seconds." % [
		captured, game.encounter.age
	])
	quit()
