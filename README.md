# Holmgang — the first Duel

Open `project.godot` in **Godot 4.7.2 Standard** on Windows and press **F6** with `scenes/shore.tscn` open, or **F5** from anywhere in the project. You can also run `godot --path .` (use the path to the Godot executable if it isn't on `PATH`). The game uses typed GDScript and Compatibility. No .NET or export templates are needed.

| Input | Action |
| --- | --- |
| W / S | Advance toward / retreat from the rival |
| A / D | Circle left / right |
| Left mouse | Axe swing; hold for alternating swings. Left wins if both buttons are down. |
| Right mouse | Shove up close (within 1.85 m), shield slam farther out; hold to repeat. Requires an intact shield. |
| Neither button | Block automatically when ready, even while moving, if the shield and its arm are usable. |
| Enter or click **Rematch** | Start a fresh Duel after victory or defeat |

Each attack spends energy from its own arm. Blocks spend shield-arm energy too. An idle arm recovers even while the other attacks; an exhausted arm needs to recover to 75 before it can act again. Release both buttons to defend rather than waiting for another swing.

After the brief arrival, watch the rival's axe. A block buys a reply, but the rival may raise its own shield. Stepping just out of reach can leave a better opening; backing away too far costs time. Cuts drain HP over time, so you don't always need another swing.

## Measure the feel

```sh
godot --headless --path . -s tools/feel_test.gd
godot --path . --fixed-fps 60 -s tools/feel_sheet.gd
godot --path . -- --trace-feel
```

- **Timing probes** run the real rules at 60 Hz. At 2 m the first hit went from 283 to 167 ms, follow-up start from 583 to 350 ms, and exhausted start-to-start from 2450 to 1350 ms. A lateral reversal takes 50 ms instead of flipping in a single tick. The ranges in `tools/feel_test.gd` are tuning targets, not a score for fun or hardware latency.
- **Contact sheet** renders `user://feel.png` from a seeded step-in, swing, circle and retreat against an unshielded rival. Read left to right at the frame indices in `tools/feel_sheet.gd`. Look for planted feet, readable anticipation, blade/spark alignment and recoil. Use `--fixed-fps 60` for this comparison, **not** to measure performance.
- **Live recording** is optional. Play normally with `--trace-feel`; each bout saves a local `feel-*.csv` under `%APPDATA%/Godot/app_userdata/Holmgang/`. It pairs movement, held attacks and pre-step button buffers with post-step speeds, spacing, phases, locks, energy and wounds. The console reports frame intervals on finish or exit. For tuning, point the agent at a trace rather than describing every exchange. No upload or raw keystroke logging.

## Compare fighter animation on Windows

```sh
godot --path . --resolution 1280x720 --max-fps 60
godot --path . --resolution 1280x720 --max-fps 60 -- --skinned-fighters
godot --path . --resolution 1280x720 --max-fps 60 -- --rigid-fighters
```

The default is the illustrated fjord with articulated cutout fighters. The other two commands retain the previous skinned and rigid views. All three use the same Duel, controls, and camera. See the [hands-on A/B checklist](docs/first-duel.md#hands-on-windows-ab).

## Rendered playtest

```sh
godot --path . --script res://tools/shore_playtest.gd --resolution 1280x720 --max-fps 60
```

Run **without** `--headless`. The Windows console executable preserves the output. The script sends keyboard and mouse events through Godot's input map and clicks the actual Rematch button; it does not change fighter state to force results. It captures arrival, exchanges, both results and both rematches, plus shoreline framing, shield break, and stacked bleed. The output gives the run's capture directory under `%APPDATA%/Godot/app_userdata/Holmgang/shore-playtest/duel`. Append `-- --rigid-fighters` to exercise the baseline with the same script. The test drives Godot events, not Windows device delivery, and its timings include frame readback rather than measuring uncapped performance.

See [Duel tuning and verification](docs/first-duel.md) and [animation provenance](assets/README.md).
