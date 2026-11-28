# Animation source

`gait.tres` contains retargeted joint-position tracks from **Quaternius, Universal Animation Library 1 Standard**, licensed [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). See the [author's pack page](https://quaternius.com/packs/universalanimationlibrary.html). The source used here was `UAL1_Standard.fbx` from [this mirror revision](https://github.com/IAFahim/quaternius.universalAnimationLibrary.standard/tree/8456155dbae7eb861f553a2341871ccae633c857), SHA-256 `05b7912f6926eb023b3bf5133012dca1ee27e41f453909857e1d471e9eacef12`.

Both fighters share the in-house rigid-part humanoid in `scenes/fighter_view.gd`. Its lower body uses the library's Idle and Walk; retreat reverses Walk, sidesteps rotate and blend the gait, and arrival reuses Walk. Upper-body guard, windup, extension and recovery are authored for the Duel. The mannequin and unused source clips are not shipped in the project.

To rebake, put the FBX and `tools/bake_quaternius_gait.gd` at the root of a separate Godot 4.7.2 Standard project. Import with Godot's default FBX importer, then run `godot --headless --path <temp-project> --script res://bake_quaternius_gait.gd` and copy the resulting `gait.tres` here. The FBX is not required to run Holmgang.
