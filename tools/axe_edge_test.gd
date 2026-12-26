extends SceneTree
## Compare the direction of the modeled cutting edge with head travel during release.
const Rules := preload("res://rules/duel.gd")
const Skinned := preload("res://scenes/skinned_fighter_view.gd")
const Rigid := preload("res://scenes/fighter_view.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok := true
	for mode: String in ["planted", "advancing", "rigid"]:
		var script: Script = Rigid if mode == "rigid" else Skinned
		var view = script.new()
		root.add_child(view)
		view.build(Color.BLUE, Color.WHITE, false)
		view.reset_pose()
		var fighter := Rules.Fighter.new()
		fighter.start_swing(Vector2.UP)
		var head: MeshInstance3D = view._axe.get_child(-1)
		var prev := Vector3.ZERO
		var scores: Array[float] = []
		var release := floori(Rules.WINDUP * 60.0)
		for tick: int in range(release + 4):
			var elapsed := tick / 60.0
			fighter.phase = Rules.Phase.WINDUP if elapsed < Rules.WINDUP else Rules.Phase.ACTIVE
			fighter.elapsed = elapsed if elapsed < Rules.WINDUP else elapsed - Rules.WINDUP
			if mode == "advancing":
				fighter.stepped_this_tick = elapsed < Rules.STEP_TIME
				fighter.motion = Vector2.UP if fighter.stepped_this_tick else Vector2.ZERO
				view.position.z += fighter.motion.y / 60.0
			view.pose(fighter, 1.0 / 60.0, false)
			if script == Skinned:
				view._skeleton.force_update_all_bone_transforms()
				(view._axe.get_parent() as BoneAttachment3D).on_skeleton_update()
			var eye := head.to_global(Vector3.UP * 0.53)
			if tick > release:
				scores.append((eye-prev).normalized().dot(head.global_basis.x.normalized()))
			prev = eye
		print(mode, " ", script.resource_path, " edge/travel alignment: ", scores)
		ok = ok and scores.min() > 0.45
		view.free()
	quit(0 if ok else 1)
