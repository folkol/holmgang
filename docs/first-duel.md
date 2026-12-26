# First Duel: tuning and verification

Implementation of the [Wayfinder map and resolutions](https://github.com/folkol/holmgang/issues/1). Tuning lives in `rules/duel.gd` and `scenes/shore.gd`; change it against the rendered scenarios, not against a desired combo sequence.

## Tuning

- **Time and spacing.** 60 Hz simulation; 0.88 s walk-in before the first Duel; 3.5 m starting gap on every bout. Player speed tops out at 4.85 m/s, rival at 3.95 m/s. A full backstep holds its pace for 0.22 s, then decelerates to 3.15 m/s by 0.36 s. Time off retreat restores the burst at the same rate. The lateral component is unaffected. Braking is stronger than acceleration; guarding does not slow footwork. The 1.42 m minimum gap keeps the rigs apart. A pure sidestep follows an orbit around the opponent. At the 5.32 m foot limit, radial/diagonal travel loses its outward component and a pure orbit stops at the end of its feasible arc instead of collapsing the gap. The irregular granite shoreline extends beyond that limit, so the duel still plays on level rock.
- **Camera.** Kept the graybox midpoint follow and exponential damping, with an offset of about 66° in the 3D cartoon view (80° in the comparison views) to show the fighters' silhouettes and separate the weapons. Camera distance and height increase smoothly with the gap. In the 3D cartoon view their ratio stays constant to keep the horizon level. `scenes/holme.gd` puts the painted coast on a cylinder beyond the skerries and runs its base below sea level. Only a new Duel resets to the starting composition.
- **Swing.** Ten ticks of windup, eight active, then 0.19 s player / 0.46 s rival recovery on a cut or miss. A swing drops guard and fixes the direction of the strike. W + axe carries a committed step of 0.30 m at close range, scaling up to 1.22 m at the 3.5 m circling distance. Neutral axe adds no travel. Long steps hit in a 0.78 m wide lane. Held directional input steers through attack phases at reduced speed. A block, break, or interruption stops the remaining step. Each swing can make one contact. Reach swells to about 2.47 m at the crest: cramped/early contact is weaker, and contact in the outer band at the crest is strongest. Impact is a continuous product of phase quality and spacing quality, with no random roll or weak-tip rule. The axe pose follows the sim, not the other way around.
- **Chaining.** Click again as a cut or miss follows through. The player can start another full windup after 0.08 s of recovery, with up to 0.19 s of input buffering. The axe circles back into the next load instead of resetting to ready. Each axe attack costs 34 energy. Two swings from full exhaust that arm. Idle arms regain 48/s; an exhausted arm must reach 75 to act again. The other arm can still attack. A shield block or break stops an axe-to-axe chain, but a connected axe can link into a shield attack.
- **Shield attacks.** Within 1.85 m a flat shove pushes the opponent 1.16 m without damage. Farther away, the rim strike steps 0.48 m (1.22 m with W), damages an unguarded target without bleeding, or forces a guarding shield aside for 0.46 s. Switch to axe during recovery to exploit the opening.
- **Interruption.** A direct cut cancels either fighter's remaining windup and puts them in 0.24 s of recoil. A second cut during recoil doesn't extend it. Bleed doesn't interrupt, and attacks that have entered their active phase are not canceled. If both attacks make contact on the same tick, both resolve.
- **Block and initiative.** Each fighter starts with 100 HP and 100 shield. Both sides carry the shield forward. The ready stance blocks automatically when neither attack is pressed and the shield arm is usable. A block costs 18 shield energy. Wear scales from 27 to 42 per full-quality block as that arm tires. The hit that spends the last durability is stopped without a cut. The stopped attacker finishes the swing but retracts in 0.15 s and can't start another axe swing for 0.40 s after impact. This separates the ability to guard from initiative: the defender can start a reply first; the attacker can still recover in time to block it. Glancing cuts cost up to 15 HP and add at most 0.05 HP/s each. Centered cuts normally deal 25–42 HP and add up to 1 HP/s. A centered hit near peak contact quality blends up to 72 HP and 8 HP/s: at full depth, one hit ends a full-health bout in another 3.5 seconds. All bleed adds without a cap. Zero HP ends the bout; simultaneous zero HP is a defeat, not a third result.
- **Rival.** Circles at 3.5 m for 1.15 s unless rushed, then closes and commits from up to 3.18 m. Long entries have a 0.25 s load, lead visible lateral motion and lock aim on commitment. Short swings keep the normal ten-tick load. The rival can follow up inside reach, then backs off and circles for 1.05–1.55 s. Stepping out of reach does not automatically trigger a deeper lunge. See [the exchange-rhythm research and playtest](exchange-rhythm.md). Shield break removes only guard. A small retreat and quick return can catch miss recovery; a big retreat gives it up.
- **Readability.** The default view skins `scenes/raider_skin.gd` to the shared combat skeleton. Stepped shading and an expanded back-face pass give the models dark contours; the axe trail samples the wrist in world space. Anticipation, axe trails, impact bursts and recoil mark the exchange. The view follows the existing simulation phases; it does not move the fighter anchors or time hits. The HUD still shows HP, shield and cumulative bleed; flashes and captions distinguish block, break and cut. A break removes the shield; at zero HP the fighter buckles.

## Hands-on Windows checklist

Launch with Godot 4.7.2 Standard and `--resolution 1280x720 --max-fps 60`. Use a physical keyboard and mouse.

1. **Block and reply.** Advance with W, circle briefly with A/D, then release both buttons to block the rival's swing. Try an LMB reply. Watch the axe and shield first, not the caption. Can you spot the load, see the shield stop the axe, and judge the reply? Try a player swing into the rival's guard as well if it offers one.
2. **Short retreat and punish.** Tap S on the windup to draw a miss; move back in with W and try LMB. Watch whether the axe carries through and whether the recovery looks as long as it feels.
3. **Over-retreat.** Draw another swing and hold S longer. Check both silhouettes, shield markings and recovery at the widest framing. When you try to return, does it look like distance cost you the opening?
4. **Chain two swings.** Start out of reach, swing, then tap LMB again as the first swing follows through. Compare the circular reload to two swings with a pause between them. Try the same after a blocked strike.

For each pass, note *what you saw*, *when you acted*, and *whether the response matched the pose*. If a pose looks ready before the sim permits the action, check the phase and (for a repeat attack after a block) the separate lockout before calling it slow combat. If the cue and the sim agree and the wait still feels wrong, save that beat for later combat tuning. Note foot sliding and frame hitches separately. The rendered input script is a regression check; it cannot answer the feel question.

### Step and swing

Compare neutral LMB, W+LMB from rest, and LMB while already walking. Try just outside stationary reach, against a shield, and against a rival who is already circling. Recheck the short retreat and reply. See [the research and plan](step-and-swing.md).

`godot --headless --path . --script res://tools/duel_step_swing_test.gd` records separate acceptance, motion, outcome, and readiness ticks and checks movement limits, interruption, blocks, chaining, and the rival. The rendered playtest also sends W and LMB together and checks that only the first swing gains travel.

### Tempo and chaining checks

`godot --headless --path . --script res://tools/duel_tempo_test.gd` checks that early retreat can still draw a miss, late retreat at close range gets caught, and only a cut or miss can chain. The rendered playtest also holds LMB in a separate bout to exercise a chain. Neither test decides how the new tempo feels with physical inputs.

### Original rendered comparison runs

The existing `tools/shore_playtest.gd` scenarios passed in both fighter views at 1280×720 and 960×540 on Windows (Godot 4.7.2 Compatibility, RTX 5090). The script captured a guard on both sides, windup, miss recovery at normal and wide framing, shield break, defeat, and both rematches. The widest live gap was about 6.1 m in both views. At the 60 FPS cap all four runs had a 16.7 ms frame-time p95 with capture readback; this is not an uncapped benchmark. A first skinned run had a large frame-time outlier that was not reproduced in the final runs. The physical-input comparison and verdict on feel are still pending.

## Original Windows verification

`tools/shore_playtest.gd` uses the real input mappings in a rendered window. It plays the following sequences without mutating the Duel state:

1. Walk-in → hold guard → reply (including a reply blocked by the rival) → bait misses and punish → victory → Enter rematch.
2. Retreat to the marked shore and circle a committed rival → block until the shield breaks → keep holding guard, take cuts, and swing without a shield → stacked bleed and defeat → click **Rematch** on the result panel.
3. Draw a swing and over-retreat. The camera pulls back during the miss recovery, and returning from that far away gives up the opening.

Rendered runs passed at 1280×720 and 960×540 in Godot 4.7.2 Compatibility on a GeForce RTX 5090. The wide recovery reached about 6.1 m in live play with both fighters still framed. I inspected the PNGs for arrival, both sides' guards, windup, recovery, shore movement, shield break, stacked bleed, both results and the reset HUDs.

The final capped 1280×720 run recorded 16.7 ms p95 and 21.9 ms max with screenshot readback. An earlier cold run recorded a ~179 ms outlier; its cause was not isolated. These are native Godot runs, not exported executables or benchmarks. Scenarios verify the player-side shield break, not a separate rival-shield-break bout. Physical Windows keyboard/mouse delivery, human feel/balance, weaker hardware, and Linux/web delivery are not validated.
