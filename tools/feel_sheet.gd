extends SceneTree
## Contact sheet: same input, pose and camera samples for every tuning pass.
const Shore := preload("res://scenes/shore.gd")
const Stage := preload("res://scenes/shore.tscn")
const FRAMES := [0, 4, 8, 10, 12, 16, 22, 27, 33, 40, 50, 62]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shore: Shore = Stage.instantiate()
	root.add_child(shore)
	shore.duel._rng.seed = 17
	shore.duel.rematch()
	shore.arrived = true
	shore.hud.start()
	shore.duel.player.at = Vector2(0, 1.22)
	shore.duel.rival.at = Vector2(0, -1.22)
	shore.duel.rival.shield = 0
	shore._reset_view()
	var sheet := Image.create_empty(1440, 1080, false, Image.FORMAT_RGBA8)
	for tick in range(63):
		if tick == 1:
			Input.action_press("advance")
			Input.action_press("swing")
		if tick == 9:
			Input.action_release("advance")
			Input.action_press("circle_right")
		if tick == 28:
			Input.action_release("swing")
			Input.action_release("circle_right")
			Input.action_press("retreat")
		if tick == 46:
			Input.action_release("retreat")
		await RenderingServer.frame_post_draw
		if tick in FRAMES:
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGBA8)
			image.resize(480, 270, Image.INTERPOLATE_LANCZOS)
			var index := FRAMES.find(tick)
			sheet.blit_rect(image, Rect2i(0, 0, 480, 270), Vector2i(index % 3 * 480, floori(index / 3.0) * 270))
	var path := "user://feel.png"
	print(ProjectSettings.globalize_path(path))
	quit(sheet.save_png(path))
