# Surface tiles

`surfaces/` contains original 128×128 repeating albedo tiles for schist, ash grain, and woven wool. Rebuild with `python tools/bake_surface_tiles.py` (Pillow); only the PNGs are needed by Godot. Clothing uses bind-pose UVs so the weave moves with the rig. The island, shield furniture, and axe blades are modeled in code.

# Combat motion capture

`combat_tracks.gd` adapts [Open Motion Project by ACCAD/The Ohio State University](https://accad.osu.edu/research/motion-lab/mocap-system-and-data), [CC BY 3.0 Unported](https://creativecommons.org/licenses/by/3.0/). The seven Male2 takes are E8 Bounce, E4 QuickAdvance, E6 QuickRetreat, E9/E10 SideStepLeft/Right, E4 CrossRight and E1 JabLeft. The bake solves joint positions, trims and detrends the recordings, converts axes and units, and extracts relative body movement and foot lift. The default cel fighters retime and blend these tracks with the authored combat poses. The weapons themselves were not captured.

To regenerate, extract [Male2_bvh.zip](https://accad.osu.edu/sites/accad.osu.edu/files/Male2_bvh.zip) and run `python tools/bake_combat.py PATH_TO_EXTRACTED_FOLDER` with NumPy installed. Godot only needs the baked script. See [capture research](../docs/combat-motion-capture.md) for the archive digest and take details.

# Animation source

`gait.tres` contains retargeted joint-position tracks from **Quaternius, Universal Animation Library 1 Standard**, licensed [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). See the [author's pack page](https://quaternius.com/packs/universalanimationlibrary.html). The source used here was `UAL1_Standard.fbx` from [this mirror revision](https://github.com/IAFahim/quaternius.universalAnimationLibrary.standard/tree/8456155dbae7eb861f553a2341871ccae633c857), SHA-256 `05b7912f6926eb023b3bf5133012dca1ee27e41f453909857e1d471e9eacef12`.

Both fighters now use the same in-house skinned humanoid bind skeleton and pose code (`scenes/humanoid_skin.gd`, `scenes/skinned_fighter_view.gd`). The skinned pelvis samples the existing Idle and Walk tracks in place. In-house foot placement handles arrival, advancing, retreating, and circling by planting one boot in world space while the other steps. Guard, swing, impact reactions, and recovery are authored in-house. The mannequin and unused source clips are not shipped in the project.

`scenes/fighter_view.gd` retains the rigid-part view for comparison, including its reversed Walk for retreats and rotated Walk for sidesteps.

To rebake, put the FBX and `tools/bake_quaternius_gait.gd` at the root of a separate Godot 4.7.2 Standard project. Import with Godot's default FBX importer, then run `godot --headless --path <temp-project> --script res://bake_quaternius_gait.gd` and copy the resulting `gait.tres` here. The FBX is not required to run Holmgang.
