# Holmgang — the first Duel

Open `project.godot` in **Godot 4.7.2 Standard** on Windows and press **F6** with `scenes/shore.tscn` open, or **F5** from anywhere in the project. You can also run `godot --path .` (use the path to the Godot executable if it isn't on `PATH`). The game uses typed GDScript and Compatibility. No .NET or export templates are needed.

| Input | Action |
| --- | --- |
| W / S | Advance toward / retreat from the rival |
| A / D | Circle left / right |
| Left mouse | Swing once; hold W to step into a fresh swing |
| Hold right mouse | Guard if your shield is intact |
| Enter or click **Rematch** | Start a fresh Duel after victory or defeat |

After the brief arrival, watch the rival's axe. A block buys a reply, but the rival may raise its own shield. Stepping just out of reach can leave a better opening; backing away too far costs time. Cuts drain HP over time, so you don't always need another swing.

## Compare fighter animation on Windows

```sh
godot --path . --resolution 1280x720 --max-fps 60
godot --path . --resolution 1280x720 --max-fps 60 -- --rigid-fighters
```

The first command uses the shared skinned rig; the second shows the original rigid fighters. Both use the same Duel, controls, and camera. See the [hands-on A/B checklist](docs/first-duel.md#hands-on-windows-ab).

## Rendered playtest

```sh
godot --path . --script res://tools/shore_playtest.gd --resolution 1280x720 --max-fps 60
```

Run **without** `--headless`. The Windows console executable preserves the output. The script sends keyboard and mouse events through Godot's input map and clicks the actual Rematch button; it does not change fighter state to force results. It captures arrival, exchanges, both results and both rematches, plus shoreline framing, shield break, and stacked bleed. The output gives the run's capture directory under `%APPDATA%/Godot/app_userdata/Holmgang/shore-playtest/duel`. Append `-- --rigid-fighters` to exercise the baseline with the same script. The test drives Godot events, not Windows device delivery, and its timings include frame readback rather than measuring uncapped performance.

See [Duel tuning and verification](docs/first-duel.md) and [animation provenance](assets/README.md).
