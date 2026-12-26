extends SceneTree
## Drive real input through the rules and compare both skinned poses at the same world positions.
const View := preload("res://scenes/skinned_fighter_view.gd")
const Rules := preload("res://rules/duel.gd")
const DT := 1.0 / 60.0
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for side: int in [0, -1, 1]:
		_case(side)
	quit(int(failed))

func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		failed = true

func _case(side: int) -> void:
	var duel := Rules.new()
	duel.player.at = Vector2(0, 3.7)
	duel.rival.at = Vector2(0, -1.0)
	duel.rival.phase = Rules.Phase.INTERRUPTED
	duel.rival.elapsed = -5.0
	var views: Array[View] = []
	for combined: bool in [false, true]:
		var v := View.new()
		root.add_child(v)
		v.build(Color.BLUE, Color.WHITE, false)
		v.reset_pose()
		v._combined = combined
		views.append(v)
	var b := views[1]
	var airborne: View.LegPose
	var support: View.LegPose
	var plant: Vector3
	var accepted := -1
	var overlap := 0
	var release_tick := roundi(Rules.WINDUP / DT) - 1
	var previous_hand := Vector3.ZERO
	for tick: int in 80:
		var click := accepted < 0 and tick > 0 and (side == 0 or (b._swing_leg != null and b._step_elapsed / b._step_duration < 0.5 and ((side < 0) == (b._swing_leg == b._left_leg))))
		if click:
			accepted = tick
			airborne = b._swing_leg
			support = b._left_leg if airborne == b._right_leg else b._right_leg
			plant = support.planted_at
		var before := duel.player.at
		duel.step(Vector2.UP if tick > 0 and (side != 0 or click) else Vector2.ZERO, click, false, DT)
		for v: View in views:
			v.position = Vector3(duel.player.at.x, 0, duel.player.at.y)
			v.pose(duel.player, DT, false)
		if click and airborne != null:
			_check(b._swing_leg == airborne, "Did not inherit airborne boot")
		# Only the inherited flight owns this plant, not the next stride of the same leg.
		if accepted >= 0 and b._swing_leg != airborne:
			airborne = null
		if accepted >= 0 and airborne != null:
			_check(b.to_global(support.ankle).distance_to(plant) < 0.001, "Support boot slipped")
		var hand := b._skeleton.get_bone_global_pose(View.B.AXE_HAND).origin
		if accepted >= 0 and absi(tick - accepted - release_tick) <= 2 and hand.z < previous_hand.z and before != duel.player.at:
			overlap += 1
		previous_hand = hand
		if accepted >= 0 and tick - accepted == release_tick:
			var baseline := views[0]._skeleton.get_bone_global_pose(View.B.AXE_HAND).origin
			_check(hand.z < baseline.z - 0.025, "No earlier hand release in moving pose")
		if accepted >= 0 and tick - accepted >= 24:
			break
	_check(accepted >= 0 and overlap >= 2, "No sustained overlap of hand release and body travel")
	print("Entry ", side, ": click tick ", accepted, ", overlapping samples ", overlap)
	for v: View in views:
		v.free()
