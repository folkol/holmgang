# Make the advancing swing read as one gesture

**Finding:** The simulation already overlaps the step and swing. The likely visual problem is *where the movement is concentrated*: most of the advance happens while the axe is still drawing back, and a walking foot already in flight can land on its old schedule. Starting both systems on the same tick doesn’t give them a shared accent. This is a code-based diagnosis, not a new observed playtest result.

## What the current pose does

Timeline from `rules/duel.gd` (`_step_travel`, `_advance_swing`) and `scenes/skinned_fighter_view.gd` (`_windup`, `_release`, `_step_gait`), measured from fresh attack acceptance. Rounded continuous-curve values; actual frames are quantized at 60 Hz. Travel percentages refer only to the unclipped **committed component**, not held steering or the boot.

| Time | Committed advance | Upper-body action |
| --- | --- | --- |
| 138 ms | Halfway through the normal curve; already 75% on the coasting curve | Still loading |
| 190 ms | 77% normal / 90% coasting | Load ends; forward release starts from zero curve speed |
| 235 ms | 94% / 98% | Active begins; release curve only ~11% through |
| 275 ms | Finished | Release curve ~34% through |
| 320 ms | Finished | Peak simulated reach (not a universal contact time) |

The 275 ms boot schedule applies only when the attack starts a new straight step. If a foot is already airborne, `_step_gait` consumes the new attack-step ID but retains that foot’s cadence. Lateral motion may not enter the attack-step path at all. Meanwhile `_pose_body` adds a keyed weight offset to the locomotion pelvis; hip turn, chest target, hand and wrist mostly sample the same keyed blend. The torso has smoothing and the hand already follows a bowed path. Adding more smoothing or another bob is unlikely to fix the missing relationship between the supporting foot and that upper-body arc.

## What to borrow from animation research

- **Overlap the parts, not just the state labels.** John Lasseter’s [*Principles of Traditional Animation Applied to 3D Computer Animation*](https://doi.org/10.1145/37402.37407) distinguishes anticipation, timing, and follow-through/overlapping action. For our silhouette: avoid a succession of poses where everything arrives or changes direction together. Let the belt start traveling out of the load while the sleeve and axe are still finishing their previous arc. That describes an animation choice, not a historical technique.
- **Keep track of the foot that is actually supporting the pose.** Rune Skovbo Johansen’s [locomotion thesis and motion-analysis demonstrations](https://runevision.com/thesis/) visualize footbase trajectories rather than treating a walk as just an elapsed clip time. The useful idea here is modest: the same click during left support and right support needs different lower-body poses. We already know which boot is planted; no new asset pack or learned controller is necessary to test this.
- **Treat the plant as a constraint, not a pose to blend away.** Kovar, Schreiner & Gleicher’s [*Footskate Cleanup for Motion Capture Editing*](https://research.cs.wisc.edu/graphics/Gallery/kovar.vol/Cleanup/) illustrates the discontinuities caused by independently applying IK as a plant turns on or off, and smooths corrections around those transitions. Preserve the existing world-space boot anchor; reshape the free foot’s remaining path continuously. More exaggerated upper-body motion is only useful if it doesn’t drag the supporting boot.

None of these sources specifies a correct touchdown frame for an axe animation. The timing below is an A/B proposal for this cartoon rig.

## Smallest useful experiment: pose only

1. **Keep the existing render as A.** In B, at fresh swing acceptance, retain the support boot, current free-foot position and velocity, and the incoming pelvis pose. Use attack age as a shared timeline, not as one blend weight for every joint. If a foot is already almost down, finish its plant and transfer weight onto it; don’t pop it back into the air to replay an ideal step.
2. **Move the visible release into the traveling part of the step.** Try beginning the chest’s turn out of the load around 130–150 ms instead of 190 ms; let the hand round its arc slightly later. Keep the crest/contact silhouette tied to the existing active window. At touchdown the belt should still be carrying across the stance and the axe should already be visibly moving out, not waiting above the shoulder. Let the trailing shoulder and elbow settle into recovery instead of resetting them with the foot. Those offsets are starting values, not extra input delay.
3. **Scale to the travel that really happened.** Use achieved displacement and support side for the pelvis shift and free-foot target, not a promise of 0.30 m. At minimum gap or the island edge, show a small weight transfer rather than a long phantom stride. While circling or retreating, keep the actual gait; don’t force a left-foot forward plant. A chain inherits the outgoing pose, not another advance. A block or interruption checks the upper arc while an airborne boot settles without teleporting.
4. **Only if B still looks sequential**, try C: redistribute the existing committed displacement later across release. That changes when range opens, even at the same total distance, and is a separate rules experiment. Don’t mix it into the first comparison. A whole-body authored clip is another fallback if the silhouettes themselves remain weak; preview it in place with foot-contact markers before contemplating root motion.

## Trying the implemented comparison

B is the default skinned view. Append `-- --separate-step-pose` to the normal launch command for A: the same rules and advancing displacement, with the earlier animation. This is **not** `--planted-swings`, which changes the simulation. `tools/combined_pose_test.gd` exercises fresh input from rest and while either boot is airborne, comparing early hand travel against A and checking the support anchor. The rigid view is unchanged.

## How to judge it

Record A and B from the same duel camera, with identical inputs and starting positions. First run W + click from rest, then click midway through a walking step on each foot. Watch at game speed without the HUD: does it read as one traveling gesture? Then inspect every second physics tick from load through early recovery in a side view, tracing the planted ankle, belt, chest, hand and axe edge. Look for several consecutive frames with **both** visible body travel and outward hand travel, no pause at the old load pose, no support-boot slide and no velocity reversal of a nearly landed foot. Don’t require touchdown and impact to coincide: contact varies with range and may not occur at all.

Repeat with a miss, a checked swing, a clipped step, and D through a two-click chain into S. For pose-only B, acceptance/contact/recovery ticks, root trajectory, fixed world aim, shield readability, and the edge-leading check in `tools/axe_edge_test.gd` should remain unchanged. If frame traces improve but the full-speed chase view still reads as two actions, reject B rather than declaring success from the curves alone.
