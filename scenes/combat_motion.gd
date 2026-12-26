extends RefCounted
## Relative ACCAD body motion. No root playback: the duel moves the fighter,
## the live gait chooses the support foot, and weapon keys own the contact arc.
const Clips := preload("res://assets/combat_tracks.gd")
const Rules := preload("res://rules/duel.gd")

var pelvis := Vector3.ZERO
var torso := Vector3.ZERO
var yaw := 0.0
var _bounce_time := 0.0
var _strike_weight := Vector3.ZERO
var _strike_turn := Vector3.ZERO
var _strike_yaw := 0.0

# Add one interpolated sample; return its normalized foot height for the IK.
func _sample(clip: Array, frame: float, amount: float) -> float:
	var at := clampf(frame, 0.0, clip.size() - 1.0)
	var i := mini(int(at), clip.size() - 2)
	var a: Array = clip[i]
	var b: Array = clip[i + 1]
	var t := at - i
	pelvis += (a[0] as Vector3).lerp(b[0], t) * amount
	torso += (a[1] as Vector3).lerp(b[1], t) * amount
	var lower := (a[2] as Vector2).lerp(b[2], t)
	yaw += lower.x * amount
	return lower.y * amount

func step(left: bool, progress: float, direction: Vector2) -> float:
	var sideways := absf(direction.x) / maxf(0.001, absf(direction.x) + absf(direction.y))
	var straight := Clips.ADVANCE_L if left else Clips.ADVANCE_R
	if direction.y > 0.0:
		straight = Clips.RETREAT_L if left else Clips.RETREAT_R
	var lateral := Clips.LEFT_L if left else Clips.LEFT_R
	if direction.x > 0.0:
		lateral = Clips.RIGHT_L if left else Clips.RIGHT_R
	var lift := _sample(straight, progress * (straight.size() - 1), 1.0 - sideways)
	lift += _sample(lateral, progress * (lateral.size() - 1), sideways)
	return lift

# Warp the recorded extension to the existing attack beat, not vice versa.
# Indices relative to the trimmed cross and jab windows, at 30 Hz.
func _strike_frame(fighter: Rules.Fighter, axe: bool) -> float:
	var release := 5.0 if axe else 4.0
	var contact := 12.0 if axe else 9.0
	var follow := 17.0 if axe else 12.0
	match fighter.phase:
		Rules.Phase.WINDUP, Rules.Phase.ACTIVE:
			var age := fighter.elapsed + (Rules.WINDUP if fighter.phase == Rules.Phase.ACTIVE else 0.0)
			var beat := Rules.WINDUP + 0.04
			if age < 0.11:
				return release * age / 0.11
			if age < beat:
				return lerpf(release, contact, (age - 0.11) / (beat - 0.11))
			return lerpf(contact, follow, (age - beat) / (Rules.WINDUP + Rules.ACTIVE - beat))
		Rules.Phase.RECOVERY:
			var end := Clips.CROSS.size() - 1 if axe else Clips.JAB.size() - 1
			return lerpf(follow, end, fighter.elapsed / maxf(0.001, fighter.recovery))
	return 0.0

func begin_frame() -> void:
	pelvis = Vector3.ZERO
	torso = Vector3.ZERO
	yaw = 0.0

func finish_frame(fighter: Rules.Fighter, delta: float, walking: float, spring: float, strike: float) -> void:
	# Step offsets start/end at zero, even when a reversal shortens the step.
	pelvis *= 0.48 * walking
	torso *= 0.66 * walking
	yaw *= 0.58 * walking
	_bounce_time = fposmod(_bounce_time + delta * 24.0, Clips.BOUNCE.size() - 1)
	_sample(Clips.BOUNCE, _bounce_time, 0.54 * spring)
	var base_weight := pelvis
	var base_turn := torso
	var base_yaw := yaw
	begin_frame()
	var axe := fighter.attack == Rules.Attack.AXE
	if strike > 0.0:
		_sample(Clips.CROSS if axe else Clips.JAB, _strike_frame(fighter, axe), strike)
	# Retain the cartoon windup. A cross already turns almost 100 degrees;
	# only layer a fraction of that onto the authored shoulder rotation.
	var blend := 1.0 - exp(-52.0 * delta)
	_strike_weight = _strike_weight.lerp(pelvis * Vector3(0.55, 0.65, 0.28), blend)
	_strike_turn = _strike_turn.lerp(torso * Vector3(0.26, 0.14 if axe else 0.42, 0.32), blend)
	_strike_yaw = lerpf(_strike_yaw, yaw * (0.19 if axe else 0.38), blend)
	pelvis = base_weight + _strike_weight
	torso = base_turn + _strike_turn
	yaw = base_yaw + _strike_yaw
