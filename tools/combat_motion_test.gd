extends SceneTree
## Verify captured lift, ground contact and attack rotation on the playable rig.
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
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var fighter := Rules.Fighter.new()
		var peak_lift := 0.0
		var plant_error := 0.0
		view.reset_pose()
		view.position = Vector3.ZERO
		for tick in 60:
			fighter.motion = direction * 2.5
			view.position += Vector3(fighter.motion.x, 0, fighter.motion.y) * DT
			view.pose(fighter, DT, false)
			for leg: View.LegPose in [view._left_leg, view._right_leg]:
				if leg == view._swing_leg:
					peak_lift = maxf(peak_lift, leg.ankle.y - 0.096)
				else:
					plant_error = maxf(plant_error, view.to_global(leg.ankle).distance_to(leg.planted_at))
		print("%s: peak lift %.3fm, plant error %.3fm" % [direction, peak_lift, plant_error])
		failed = failed or peak_lift < 0.06 or peak_lift > 0.16 or plant_error > 0.001
	for kind: int in [Rules.Attack.AXE, Rules.Attack.SHOVE, Rules.Attack.SLAM]:
		var fighter := Rules.Fighter.new()
		fighter.start_swing(Vector2.UP, -1.0, kind)
		view.reset_pose()
		for tick in range(1, 14):
			fighter.elapsed = tick * DT
			if fighter.elapsed >= Rules.WINDUP:
				fighter.phase = Rules.Phase.ACTIVE
				fighter.elapsed -= Rules.WINDUP
			view.pose(fighter, DT, false)
		var yaw := rad_to_deg(view._capture.yaw)
		print("%s: captured hip rotation %.1f degrees" % [Rules.Attack.keys()[kind], yaw])
		var drive := yaw if kind == Rules.Attack.AXE else -yaw
		failed = failed or drive < 2.0 or drive > 20.0
		for tick in 15:
			view.pose(fighter, DT, true)
		failed = failed or absf(view._capture._strike_yaw) > 0.001
	view.free()
	quit(int(failed))
