extends SceneTree
## Render the same shore from several bearings, including looking across it
## with the camera offshore. Run without --headless.
const Shore := preload("res://scenes/shore.gd")
const Stage := preload("res://scenes/shore.tscn")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shore: Shore = Stage.instantiate()
	root.add_child(shore)
	shore.set_process(false)
	shore.set_physics_process(false)
	shore.hud.start()
	shore.hud.present(shore.duel, "")
	var sheet := Image.create_empty(1440, 1215, false, Image.FORMAT_RGBA8)
	var failed := false
	var coast_offsets: Array[float] = [0.0, 4.38, -4.38]
	var panorama := shore.get_node("FarCoast") as MeshInstance3D
	var original := panorama.global_transform
	for i in 6:
		var bearing := i * TAU / 6
		var axis := Vector2(sin(bearing), cos(bearing))
		var coast := axis.rotated(-1.16) * coast_offsets[i % 3]
		shore.duel.player.at = coast + axis * 1.08
		shore.duel.rival.at = coast - axis * 1.08
		shore._reset_view()
		shore.camera_bearing += bearing
		shore._place_camera()
		var camera := shore.camera
		if not panorama.global_transform.is_equal_approx(original):
			printerr("Distant shore moved with the camera")
			failed = true
		var forward := -camera.global_basis.z
		forward.y = 0
		var horizon := camera.unproject_position(camera.position + forward * 100).y
		var far_bank := camera.unproject_position(forward.normalized() * 5.6).y
		print("%d°: horizon %.0fpx, far bank %.0fpx" % [i*60, horizon, far_bank])
		failed = failed or horizon < 120 or far_bank < horizon + 72
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		frame.resize(720,405,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(frame,Rect2i(0,0,720,405),Vector2i(i%2*720,floori(i/2.0)*405))
	var path := "user://holme-views.png"
	print(ProjectSettings.globalize_path(path))
	var error := sheet.save_png(path)
	quit(int(failed or error != OK))
