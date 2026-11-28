extends SceneTree
## Asset authoring only: run from an isolated project with UAL1_Standard.fbx imported.
## Writes gait.tres in that project. See assets/README.md for provenance.

const BONES: Array[String] = ["pelvis", "thigh_l", "calf_l", "foot_l", "ball_l",
	"thigh_r", "calf_r", "foot_r", "ball_r"]


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	var source: PackedScene = load("res://UAL1_Standard.fbx") as PackedScene
	if source == null:
		quit(1)
		return
	var rig: Node = source.instantiate()
	root.add_child(rig)
	var skeleton: Skeleton3D = rig.get_node("Armature/Skeleton3D")
	var animator: AnimationPlayer = rig.get_node("AnimationPlayer")
	var library := AnimationLibrary.new()
	for clip: String in ["Idle", "Walk"]:
		var source_clip := StringName("Armature|" + clip)
		var output := Animation.new()
		output.length = animator.get_animation(source_clip).length
		output.loop_mode = Animation.LOOP_LINEAR
		var frames: int = roundi(output.length * 24.0)
		for bone: String in BONES:
			var track: int = output.add_track(Animation.TYPE_POSITION_3D)
			output.track_set_path(track, NodePath(bone))
		animator.play(source_clip)
		for frame: int in range(frames + 1):
			var time: float = output.length * frame / frames
			animator.seek(time, true)
			skeleton.force_update_all_bone_transforms()
			for track: int in BONES.size():
				var bone: int = skeleton.find_bone(BONES[track])
				var joint: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
				output.position_track_insert_key(track, time, joint)
		library.add_animation(clip.to_lower(), output)
		print(clip, " pelvis ", output.track_get_key_value(0, 0), " toes ", output.track_get_key_value(4, 0))
	quit(0 if ResourceSaver.save(library, "res://gait.tres") == OK else 1)
