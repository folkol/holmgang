extends SceneTree
## Measure the posed shield, not just the input or the attack's reach.
const View := preload("res://scenes/cel_fighter_view.gd")
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for gap: float in [1.65, 1.96, 2.45]:
		var view := View.new()
		root.add_child(view)
		view.build(Color.WHITE, Color.WHITE, false)
		view.reset_pose()
		var duel := Rules.new()
		duel.player.at = Vector2.DOWN * gap
		duel.rival.at = Vector2.ZERO
		duel.rival.phase = Rules.Phase.INTERRUPTED
		duel.rival.elapsed = -2.0
		var initial: Transform3D
		var drift := 0.0
		var tilt := 0.0
		for tick in range(-20, 24):
			duel.step(Vector2.ZERO, false, tick == 0, DT)
			view.position.z = duel.player.at.y
			view.pose(duel.player, DT, false)
			var rig := view._skeleton
			var shield := rig.get_bone_global_pose(View.B.SHIELD_HAND) * view._shield.transform
			if tick < 0:
				initial = shield
				continue
			drift = maxf(drift, rad_to_deg(initial.basis.z.angle_to(shield.basis.z)))
			tilt = maxf(tilt, absf(shield.basis.z.y))
			if duel.event_id > 0:
				var lean := rig.get_bone_global_pose(View.B.HIPS).origin.z - rig.get_bone_global_pose(View.B.HEAD).origin.z
				var travel := initial.origin - shield.origin
				print("%.2fm: face turn %.1f°, tilt %.1f°, forward %.2fm, head ahead of hips %.2fm" % [gap, drift, rad_to_deg(asin(tilt)), travel.z, lean])
				if gap <= Rules.SHOVE_RANGE:
					failed = failed or drift > 3 or travel.z < 0.34 or absf(travel.x) > 0.10
				else:
					failed = failed or tilt > 0.25 or shield.basis.x.z < 0.85 or lean < 0.21
				break
		failed = failed or duel.event_id == 0
		view.free()
	quit(int(failed))
