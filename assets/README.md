# Surface tiles

`surfaces/` contains original 128×128 repeating albedo tiles for schist, ash grain, and woven wool. Rebuild with `python tools/bake_surface_tiles.py` (Pillow); only the PNGs are needed by Godot. Clothing uses bind-pose UVs so the weave moves with the rig. The island, shield furniture, and axe blades are modeled in code.

# Animation source

`gait.tres` contains retargeted joint-position tracks from **Quaternius, Universal Animation Library 1 Standard**, licensed [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). See the [author's pack page](https://quaternius.com/packs/universalanimationlibrary.html). The source used here was `UAL1_Standard.fbx` from [this mirror revision](https://github.com/IAFahim/quaternius.universalAnimationLibrary.standard/tree/8456155dbae7eb861f553a2341871ccae633c857), SHA-256 `05b7912f6926eb023b3bf5133012dca1ee27e41f453909857e1d471e9eacef12`.

Both fighters now use the same in-house skinned humanoid bind skeleton and pose code (`scenes/humanoid_skin.gd`, `scenes/skinned_fighter_view.gd`). The skinned pelvis samples the existing Idle and Walk tracks in place. In-house foot placement handles arrival, advancing, retreating, and circling by planting one boot in world space while the other steps. Guard, swing, impact reactions, and recovery are authored in-house. The mannequin and unused source clips are not shipped in the project.

`scenes/fighter_view.gd` retains the rigid-part view for comparison, including its reversed Walk for retreats and rotated Walk for sidesteps.

To rebake, put the FBX and `tools/bake_quaternius_gait.gd` at the root of a separate Godot 4.7.2 Standard project. Import with Godot's default FBX importer, then run `godot --headless --path <temp-project> --script res://bake_quaternius_gait.gd` and copy the resulting `gait.tres` here. The FBX is not required to run Holmgang.
