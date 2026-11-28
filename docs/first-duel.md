# First Duel: tuning and verification

Implementation of the [Wayfinder map and resolutions](https://github.com/folkol/holmgang/issues/1). Tuning lives in `rules/duel.gd` and `scenes/shore.gd`; change it against the rendered scenarios, not against a desired combo sequence.

## Tuning

- **Time and spacing.** 60 Hz simulation; 1.85 s walk-in before the first Duel; 3.5 m starting gap on every bout. Player speed is 3.65 m/s, rival up to 2.65 m/s, guard at 68% speed. The 1.42 m minimum gap keeps the rigs apart. A pure sidestep follows an orbit around the opponent. At the marked 5.32 m foot limit, radial/diagonal travel loses its outward component and a pure orbit stops at the end of its feasible arc instead of collapsing the gap. The 5.6 m visible platform leaves a small margin for the feet; the radius is smaller than the original solo graybox to keep both fighters readable.
- **Camera.** Kept the graybox midpoint follow and exponential damping, with an offset of about 58° to show the fighters' silhouettes and separate the weapons. Camera distance and height increase smoothly with the gap. Only a new Duel resets to the starting composition.
- **Swing.** 0.40 s windup, 0.24 s active, then 0.44 s player / 0.73 s rival recovery on a cut or miss. A swing drops guard, locks footwork through recovery and fixes the direction of the strike. Each swing can make one contact. Reach swells to about 2.47 m at the crest: cramped/early contact is weaker, and contact in the outer band at the crest is strongest. Impact is a continuous product of phase quality and spacing quality, with no random roll or weak-tip rule. The axe pose follows the sim, not the other way around.
- **Interruption.** A direct cut cancels either fighter's remaining windup and puts them in 0.24 s of recoil. A second cut during recoil doesn't extend it. Bleed doesn't interrupt, and attacks that have entered their active phase are not canceled. If both attacks make contact on the same tick, both resolve.
- **Block and initiative.** Each fighter starts with 100 HP and 100 shield. Shield wear is up to 38 per block. The hit that spends the last durability is stopped without a cut. The stopped attacker finishes the swing but retracts in 0.22 s and can't start another for 1.14 s after impact. This separates the ability to guard from initiative: the defender can start a reply first; the attacker can still recover in time to block it. Unblocked cuts cost up to 29 HP and add up to 2.5 HP/s of persistent bleed each. Zero HP ends the bout; simultaneous zero HP is a defeat, not a third result.
- **Rival.** Presses into reach, shifts laterally, then commits after a short variable hesitation (0.23–0.43 s after the first swing). After being blocked it often prepares to watch for a reply, but raises guard only after seeing at least 0.12 s of the player's windup. This choice and the approach vary; once a swing begins it isn't revised. Shield break removes only guard. A small retreat and quick return can catch miss recovery; a big retreat gives it up.
- **Readability.** The default fighter view uses a shared skinned humanoid with different shoulder/head silhouettes and vertical vs. horizontal shield marks. A high windup, shield brace and checked axe on block, and low follow-through on a miss show different beats in the same swing. The view follows the existing simulation phases; it does not move the fighter anchors or time hits. The HUD still shows HP, shield and cumulative bleed; flashes and captions distinguish block, break and cut. Break removes the shield mesh; zero HP gets a simple collapse pose. Clothing, skerries and effects are placeholders.

## Hands-on Windows A/B

Launch the project twice from the same Godot 4.7.2 Standard executable, with `--resolution 1280x720 --max-fps 60`. The default view is skinned; append `-- --rigid-fighters` to get the original view. Use physical keyboard and mouse, run both on the same display, and reverse the order on a second pass. Compare the same outcomes rather than expecting the rival to repeat its random choices.

1. **Block and reply.** Advance with W, circle briefly with A/D, then hold RMB for the rival's swing. Release RMB and try an LMB reply. Watch the axe and shield first, not the caption. Can you spot the load, see the shield stop the axe, and judge the reply? Try a player swing into the rival's guard as well if it offers one.
2. **Short retreat and punish.** Tap S on the windup to draw a miss; move back in with W and try LMB. Watch whether the axe carries through and whether the recovery looks as long as it feels.
3. **Over-retreat.** Draw another swing and hold S longer. Check both silhouettes, shield markings and recovery at the widest framing. When you try to return, does it look like distance cost you the opening?

For each pass, note *what you saw*, *when you acted*, and *whether the response matched the pose*. If a pose looks ready before the sim permits the action, check the phase and (for a repeat attack after a block) the separate lockout before calling it slow combat. If the cue and the sim agree in both views and the wait still feels wrong, save that beat for later combat tuning. Note foot sliding and frame hitches separately. The rendered input script is a regression check; it cannot answer the feel question.

### Rendered comparison runs

The existing `tools/shore_playtest.gd` scenarios passed in both fighter views at 1280×720 and 960×540 on Windows (Godot 4.7.2 Compatibility, RTX 5090). The script captured a guard on both sides, windup, miss recovery at normal and wide framing, shield break, defeat, and both rematches. The widest live gap was about 6.1 m in both views. At the 60 FPS cap all four runs had a 16.7 ms frame-time p95 with capture readback; this is not an uncapped benchmark. A first skinned run had a large frame-time outlier that was not reproduced in the final runs. The physical-input comparison and verdict on feel are still pending.

## Original Windows verification

`tools/shore_playtest.gd` uses the real input mappings in a rendered window. It plays the following sequences without mutating the Duel state:

1. Walk-in → hold guard → reply (including a reply blocked by the rival) → bait misses and punish → victory → Enter rematch.
2. Retreat to the marked shore and circle a committed rival → block until the shield breaks → keep holding guard, take cuts, and swing without a shield → stacked bleed and defeat → click **Rematch** on the result panel.
3. Draw a swing and over-retreat. The camera pulls back during the miss recovery, and returning from that far away gives up the opening.

Rendered runs passed at 1280×720 and 960×540 in Godot 4.7.2 Compatibility on a GeForce RTX 5090. The wide recovery reached about 6.1 m in live play with both fighters still framed. I inspected the PNGs for arrival, both sides' guards, windup, recovery, shore movement, shield break, stacked bleed, both results and the reset HUDs.

The final capped 1280×720 run recorded 16.7 ms p95 and 21.9 ms max with screenshot readback. An earlier cold run recorded a ~179 ms outlier; its cause was not isolated. These are native Godot runs, not exported executables or benchmarks. Scenarios verify the player-side shield break, not a separate rival-shield-break bout. Physical Windows keyboard/mouse delivery, human feel/balance, weaker hardware, and Linux/web delivery are not validated.
