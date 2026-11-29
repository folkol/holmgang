extends SceneTree
## Compare the direction of the modeled cutting edge with head travel during release.
const Rules := preload("res://rules/duel.gd")
const Skinned := preload("res://scenes/skinned_fighter_view.gd")
const Rigid := preload("res://scenes/fighter_view.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var ok := true
	for script: Script in [Skinned, Rigid]:
		var view = script.new()
		root.add_child(view)
		view.build(Color.BLUE, Color.WHITE, false)
		view.reset_pose()
		var fighter := Rules.Fighter.new()
		fighter.start_swing(Vector2.UP)
		var head: MeshInstance3D = view._axe.get_child(-1)
		var prev := Vector3.ZERO
		var scores: Array[float] = []
		for tick: int in 19:
			var elapsed := tick / 60.0
			fighter.phase = Rules.Phase.WINDUP if elapsed < Rules.WINDUP else Rules.Phase.ACTIVE
			fighter.elapsed = elapsed if elapsed < Rules.WINDUP else elapsed - Rules.WINDUP
			view.pose(fighter, 1.0 / 60.0, false)
			if script == Skinned:
				view._skeleton.force_update_all_bone_transforms()
				(view._axe.get_parent() as BoneAttachment3D).on_skeleton_update()
			var eye := head.to_global(Vector3.UP * 0.53)
			if tick in [15, 16, 17]:
				scores.append((eye-prev).normalized().dot(head.global_basis.x.normalized()))
			prev = eye
		print(script.resource_path, " edge/travel alignment: ", scores)
		ok = ok and scores.min() > 0.45
		view.free()
	quit(0 if ok else 1)
