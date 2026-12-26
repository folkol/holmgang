extends SceneTree
## A neutral swing should have a visible step and a sequenced release without
## adding any root travel. These are animation targets, not biomechanical data.
const View := preload("res://scenes/cel_fighter_view.gd")
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var view := View.new()
	root.add_child(view)
	view.build(Color.WHITE, Color.WHITE, false)
	view.reset_pose()
	var fighter := Rules.Fighter.new()
	fighter.guarding = true
	for tick in 20:
		view.pose(fighter, DT, false)
	var rig := view._skeleton
	var front := view._left_leg.ankle
	var rear := view._right_leg.ankle
	var step := 0.0
	var slide := 0.0
	var lean := 0.0
	var peaks := [-INF, -INF, -INF]
	var release := [0, 0, 0]
	fighter.start_swing(Vector2.UP)
	for tick in range(1, 19):
		fighter.elapsed = tick * DT
		if fighter.elapsed >= Rules.WINDUP:
			fighter.phase = Rules.Phase.ACTIVE
			fighter.elapsed -= Rules.WINDUP
		view.pose(fighter, DT, false)
		var hips := rig.get_bone_global_pose(View.B.HIPS)
		var chest := rig.get_bone_global_pose(View.B.CHEST)
		var wrist := rig.get_bone_global_pose(View.B.AXE_HAND)
		var load := [-hips.basis.get_euler().y, -chest.basis.get_euler().y, wrist.origin.z - chest.origin.z]
		for i in 3:
			if load[i] > peaks[i]:
				peaks[i] = load[i]
				release[i] = tick
		step = maxf(step, front.z - view._left_leg.ankle.z)
		slide = maxf(slide, rear.distance_to(view._right_leg.ankle))
		if tick == 13:
			lean = hips.origin.z - rig.get_bone_global_pose(View.B.HEAD).origin.z
	print("Axe: hip/chest/hand end of load (ticks) %s; step %.3fm, support drift %.3fm, lean %.3fm" % [release, step, slide, lean])
	view.free()
	quit(int(not (release[0] < release[1] and release[1] < release[2] and step > 0.07 and slide < 0.01 and lean > 0.12)))
