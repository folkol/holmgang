# Holmgang — the first Duel

Open `project.godot` in **Godot 4.7.2 Standard** on Windows and press **F6** with `scenes/shore.tscn` open, or **F5** from anywhere in the project. You can also run `godot --path .` (use the path to the Godot executable if it isn't on `PATH`). The game uses typed GDScript and Compatibility. No .NET or export templates are needed.

| Input | Action |
| --- | --- |
| W / S | Advance toward / retreat from the rival |
| A / D | Circle left / right |
| Left mouse | Axe swing; hold for alternating swings. Left wins if both buttons are down. |
| Right mouse | Shove within 1.85 m, strike with the shield rim farther out. Requires an intact shield. |
| W + attack | Lunge into range. Release W after committing if you don't want to keep advancing. |
| Neither button | Block automatically when ready, even while moving, if the shield and its arm are usable. |
| Enter or click **Rematch** | Start a fresh Duel after victory or defeat |

Each attack spends energy from its own arm. Blocks spend shield-arm energy too. An idle arm recovers even while the other attacks; an exhausted arm needs to recover to 75 before it can act again. Release both buttons to defend rather than waiting for another swing.

Circle outside reach. When the rival loads up for a rush, tap S or change direction with A/D. The rival leads predictable movement but can't steer a committed lunge. Holding S gives up ground until you hit the shore.

Try W + right mouse, then switch to left mouse as the rim connects. A rim strike can open guard for 0.46 s. Switch back to right mouse after an axe hit or block to shove off up close, then back out while the rival resets. Centered axe hits now take roughly a third of a health bar or more; grazes still do little damage. Cuts keep bleeding.

## Measure the feel

```sh
godot --headless --path . -s tools/feel_test.gd
godot --headless --path . -s tools/cel_stride_test.gd
godot --headless --path . -s tools/combat_motion_test.gd
godot --headless --path . -s tools/axe_pose_test.gd
godot --headless --path . -s tools/shield_pose_test.gd
godot --headless --path . -s tools/pursuit_test.gd
godot --headless --path . -s tools/exchange_test.gd
godot --path . --fixed-fps 60 -s tools/feel_sheet.gd
godot --path . -- --trace-feel
```

- **Timing probes** run the real rules at 60 Hz. At 2 m the first hit went from 283 to 200 ms, follow-up start from 583 to 383 ms, and exhausted start-to-start from 2450 to 1383 ms. A lateral reversal takes 50 ms instead of flipping in a single tick. The ranges in `tools/feel_test.gd` are tuning targets, not a score for fun or hardware latency.
- **Stride probe** checks the 3D skeleton through sprints, turns and reversals. It reports the lowest pelvis height and widest ankle separation to catch unnatural splits even when movement speed passes.
- **Pose probes** measure when the hips, chest and hand reverse out of the axe windup, front-foot travel, support-foot drift, shield angle and forward lean. They check authored constraints, not historical accuracy. See [animation sources](assets/README.md) and [the research behind overlapping motion](docs/combined-step-and-swing.md#what-to-borrow-from-animation-research).
- **Pursuit and exchange probes** check escape and re-entry, repeated dodges versus running out of room, predictable circling, damage and the rim-to-axe follow-up.
- **Contact sheet** renders `user://feel.png` from a seeded step-in, swing, circle and retreat against an unshielded rival. Read left to right at the frame indices in `tools/feel_sheet.gd`. Look for planted feet, readable anticipation, blade/spark alignment and recoil. Append `-- --shield` to compare shove and rim poses in `user://shield.png`. Use `--fixed-fps 60` for this comparison, **not** to measure performance.
- **Live recording** is optional. Play normally with `--trace-feel`; each bout saves a local `feel-*.csv` under `%APPDATA%/Godot/app_userdata/Holmgang/`. It pairs movement, held attacks and pre-step button buffers with post-step speeds, spacing, phases, locks, energy and wounds. The console reports frame intervals on finish or exit. For tuning, point the agent at a trace rather than describing every exchange. No upload or raw keystroke logging.

## Play on Windows

```sh
godot --path . --resolution 1280x720 --max-fps 60
```

The cel-shaded fighters blend [Ohio State martial arts captures](assets/README.md#combat-motion-capture) into guard, steps and attacks. The sea, skerries, ship and distant coast stay in world space while you circle. Ultrawide windows show more scenery to the sides. See the [hands-on checklist](docs/first-duel.md#hands-on-windows-checklist).

## Rendered playtest

Run `godot --path . -s tools/holme_views.gd` to check the horizon from six camera angles, including both sides of the shore. It writes `user://holme-views.png` for visual comparison.

```sh
godot --path . --script res://tools/shore_playtest.gd --resolution 1280x720 --max-fps 60
```

Run **without** `--headless`. The Windows console executable preserves the output. The script sends keyboard and mouse events through Godot's input map and clicks the actual Rematch button; it does not change fighter state to force results. It captures arrival, exchanges, both results and both rematches, plus shoreline framing, shield break, and stacked bleed. The output gives the run's capture directory under `%APPDATA%/Godot/app_userdata/Holmgang/shore-playtest/duel`. The test drives Godot events, not Windows device delivery, and its timings include frame readback rather than measuring uncapped performance.

See [Duel tuning and verification](docs/first-duel.md) and [animation provenance](assets/README.md).
