extends SceneTree
## Catch collapsed hips and leg overextension that timing-only probes miss.
const View := preload("res://scenes/cel_fighter_view.gd")
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := View.new()
	root.add_child(view)
	view.build(Color.WHITE, Color.WHITE, false)
	var failed := false
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.RIGHT, Vector2(1, -1).normalized()]:
		var duel := Rules.new()
		duel.player.at = Vector2(0, 1.5)
		duel.rival.at = Vector2(0, -2.0)
		duel.rival.phase = Rules.Phase.INTERRUPTED
		duel.rival.elapsed = -5.0
		view.reset_pose()
		var lowest := INF
		var longest := 0.0
		for tick in range(90):
			var input := Vector2.ZERO
			if tick >= 10 and tick < 30:
				input = direction
			elif tick >= 30 and tick < 50:
				input = -direction
			duel.step(input, false, false, DT)
			var at := duel.player.at
			view.position = Vector3(at.x, 0, at.y)
			var offset := at - duel.rival.at
			view.rotation.y = atan2(offset.x, offset.y)
			view.pose(duel.player, DT, false)
			var hips := view._skeleton.get_bone_global_pose(View.B.HIPS).origin
			lowest = minf(lowest, hips.y)
			longest = maxf(longest, view._left_leg.ankle.distance_to(view._right_leg.ankle))
		print("%s: lowest hips %.2f m, widest stride %.2f m" % [direction, lowest, longest])
		failed = failed or lowest < 0.50 or longest > 1.30
	view.free()
	quit(int(failed))
