extends "res://scenes/skinned_fighter_view.gd"
## Same gait, IK and exchange timing as the skinned view. All gear is bone-mounted.
const Raider := preload("res://scenes/raider_skin.gd")
const Motion := preload("res://scenes/combat_motion.gd")
var _capture := Motion.new()
var _spark := Node2D.new()
var _trail := ImmediateMesh.new()
var _history: Array[Vector3] = []
var _ages: Array[float] = []

func build(_coat: Color, _marking: Color, rival: bool) -> void:
	_stance_depth = 0.59
	_running_step = 0.091
	add_child(_skeleton)
	Raider.new().dress(_skeleton, rival)
	_axe = Node3D.new()
	_shield = Node3D.new()
	_attach(_axe, B.AXE_HAND)
	_attach(_shield, B.SHIELD_HAND)
	_shield.position = Vector3(-0.02, -0.02, -0.124)
	_disc(0.422, 0.118, 0, Raider.INK)
	for side: int in [-1, 1]:
		_disc(0.402, 0.018, side*0.06, Raider.GOLD)
		_disc(0.363, 0.022, side*0.07, Color("982e38" if rival else "166586"))
		_compass(side)
		_disc(0.155, 0.056, side*0.097, Raider.INK)
		var boss := SphereMesh.new()
		boss.radius = 0.132
		boss.height = 0.264
		var cap := MeshKit.make(_shield, boss, Vector3.BACK * side * 0.097, Color.WHITE)
		cap.scale.z = 0.65
		cap.material_override = Raider.cel(Raider.IRON, 0.005)
	var haft := MeshKit.cylinder(_axe,0.041,0.96,Vector3.UP*0.238,Color.WHITE,12)
	haft.material_override = Raider.cel(Raider.BOOT,0.009)
	for y: float in [-0.212,0.146,0.493,0.72]:
		MeshKit.cylinder(_axe,0.056,0.05,Vector3.UP*y,Color.WHITE,12).material_override = Raider.cel(Raider.GOLD,0.007)
	_axe_head()
	var blade := _axe.get_child(-1) as MeshInstance3D
	blade.scale = Vector3(1.59,1.58,1.49)
	blade.position.y = -0.18
	blade.material_override = Raider.cel(Color.WHITE,0.006)
	add_child(_spark)
	_spark.draw.connect(_draw_spark)
	var stroke := MeshInstance3D.new()
	stroke.mesh = _trail
	stroke.top_level = true
	stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stroke.material_override = paint
	add_child(stroke)

func _compass(side: int) -> void:
	var emblem := SurfaceTool.new()
	emblem.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.BACK * side * 0.085
	var points := PackedVector3Array()
	var radii := [0.34, 0.166, 0.285, 0.166]
	for i in range(16):
		points.append(center + Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 16) * radii[i % 4])
	for i in range(16):
		var tip := points[i]
		var next := points[(i + 1) % 16]
		emblem.set_color(Raider.IVORY if i % 2 else Raider.GOLD)
		emblem.add_vertex(center)
		emblem.add_vertex(next if side > 0 else tip)
		emblem.add_vertex(tip if side > 0 else next)
	emblem.generate_normals()
	var inlay := MeshKit.make(_shield, emblem.commit(), Vector3.ZERO, Color.WHITE)
	inlay.material_override = Raider.cel(Color.WHITE, 0.0)

func _disc(radius: float, thickness: float, z: float, color: Color) -> MeshInstance3D:
	var disc := MeshKit.cylinder(_shield,radius,thickness,Vector3.BACK*z,Color.WHITE)
	disc.rotation.x = PI/2
	disc.material_override = Raider.cel(color,0.008 if radius > 0.41 else 0.0)
	return disc

func reset_pose() -> void:
	super.reset_pose()
	_capture = Motion.new()
	_history.clear()
	_ages.clear()
	_trail.clear_surfaces()
	_spark.hide()

func flash(impact: Rules.Impact) -> void:
	if impact == Rules.Impact.MISS:
		return
	_flashed_impact = impact
	_pulse_time = 0.19
	if impact == Rules.Impact.CUT or impact == Rules.Impact.PUSH:
		_hit_age = 0.0

func _update_pulse(delta: float) -> void:
	_pulse_time = maxf(0.0, _pulse_time - delta)
	_spark.visible = _pulse_time > 0.0
	if _spark.visible:
		_spark.queue_redraw()

func _draw_spark() -> void:
	var camera := get_viewport().get_camera_3d()
	var cut := _flashed_impact == Rules.Impact.CUT
	var center := to_global(Vector3(0,1.3,-0.28)) if cut or not _shield.visible else _shield.global_position
	var k := 1.0 - _pulse_time/0.19
	var strength := sin(PI*sqrt(k))
	var tint := Color("ff5343" if cut else "ffcf48")
	var origin := camera.unproject_position(center)
	var scale_px := origin.distance_to(camera.unproject_position(center+Vector3.UP))
	for i in 11:
		var ray := Vector2.RIGHT.rotated(TAU*i/11)
		var width := ray.orthogonal()*strength*scale_px*0.059
		var p := origin+ray*scale_px*k*0.51
		_spark.draw_colored_polygon([p-width,p+width,p+ray*strength*scale_px*(0.43 if i%2 else 0.24)], tint if i%2 else Color.WHITE)

# At sprint speed, a reversal can carry the body beyond a planted ankle
# before the other boot lands. Release the trailing toe rather than pulling
# the pelvis down to the ground. Normal steps keep their world-space plant.
func _place_leg(leg: LegPose, side: float, progress: float, lift: float, heading: float) -> void:
	if leg == _swing_leg:
		var height := _capture.step(side < 0, progress, _gait_lean)
		lift = lerpf(lift, height * _step_height, 0.72 * _walk_weight)
	super._place_leg(leg, side, progress, lift, heading)
	var hip := Vector2(0.115 * side, 0.0)
	var offset := Vector2(leg.ankle.x, leg.ankle.z) - hip
	var reach := 0.43
	if offset.length() <= reach:
		return
	var toe := hip + offset.limit_length(reach)
	leg.ankle.x = toe.x
	leg.ankle.z = toe.y
	leg.knee.z = toe.y - 0.24
	if leg != _swing_leg:
		leg.planted_at = to_global(leg.ankle)
		leg.foot = leg.foot.rotated(Vector3.RIGHT, -0.37 * smoothstep(0.0, 0.09, offset.length() - reach))

func _pose_body(recoil: float, flinch: float, delta: float, weight: Vector3, turn: Vector3, fighter: Rules.Fighter) -> void:
	var spring := (1.0 - _walk_weight) * (1.0 - _mix if _from == Key.READY else 0.0)
	weight.y -= 0.07
	turn.x -= 0.12
	if _to == Key.READY and _from != Key.READY:
		spring = (1.0 - _walk_weight) * _mix
	var strike := 1.0 - _check_blend
	if _from == Key.CHECK or (_from == Key.READY and _to == Key.READY):
		strike = 0.0 # Checked recovery or settled duel: no further drive.
	_capture.finish_frame(fighter, delta, _walk_weight, spring, strike)
	weight += _capture.pelvis
	turn += _capture.torso
	_hip_turn += _capture.yaw
	super._pose_body(recoil, flinch, delta, weight, turn, fighter)

func pose(fighter: Rules.Fighter, delta: float, settled: bool) -> void:
	_capture.begin_frame()
	super.pose(fighter,delta,settled)
	# Trace the modeled blade in world space, not a screen-aligned canned arc.
	_trail.clear_surfaces()
	for i in _ages.size():
		_ages[i] += delta
	while not _ages.is_empty() and _ages[0] > 0.085:
		_ages.pop_front()
		_history.pop_front()
	var releasing := fighter.phase == Rules.Phase.ACTIVE or (fighter.phase == Rules.Phase.WINDUP and fighter.elapsed > 0.065)
	if not settled and releasing and fighter.attack != Rules.Attack.SHOVE:
		# Read the current bone pose before BoneAttachment3D updates.
		var rim := fighter.attack == Rules.Attack.SLAM
		var bone := B.SHIELD_HAND if rim else B.AXE_HAND
		var wrist := _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
		var edge := _shield.transform * (Vector3.LEFT * 0.42) if rim else _axe.transform * (Vector3.UP * 0.72)
		_history.append(wrist * edge)
		_ages.append(0.0)
	if _history.size() < 2:
		return
	_trail.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var pivot := to_global(Vector3(0,1.24,0))
	for i in _history.size():
		var amount := 1.0 - _ages[i]/0.085
		_trail.surface_set_color(Color(1,0.99,0.78,amount))
		_trail.surface_add_vertex(_history[i])
		_trail.surface_set_color(Color(1,0.62,0.11,amount*0.13))
		_trail.surface_add_vertex(_history[i].lerp(pivot,0.19*amount))
	_trail.surface_end()
