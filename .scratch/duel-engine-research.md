# Engine and renderer for the first Duel

Research for [Which engine and renderer should carry the Duel?](https://github.com/folkol/holmgang/issues/4). Vendor documentation checked 2026-11-28. This is a recommendation, not a benchmark or a recorded decision.

## Scope

The first Duel runs natively on the developer’s Windows 11 PC (Core Ultra 9 285K, RTX 5090). Aim for smooth 60 FPS or better with one visual configuration. The illustrated shore and both fighters’ silhouettes should read clearly in the follow camera. Keep native Linux and desktop web feasible, without exporting or validating either now. See [What must the weakest supported machine deliver?](https://github.com/folkol/holmgang/issues/3).

## Viable stacks

| Stack | Windows now | Linux and desktop web later | Trade-off |
| --- | --- | --- | --- |
| **Godot 4.7.2 Standard / typed GDScript / Compatibility** ([MIT][godot-license]; no revenue cap) | [Native Windows export][godot-win], OpenGL via [Compatibility][godot-render]. This is a smaller renderer feature set, not a measured frame-pacing advantage on the reference PC. | [Native Linux export][godot-linux]; same rendering method and scripts on web via [WebAssembly and WebGL 2][godot-web]. [InputMap][godot-input] gives both input schemes common actions. [Desktop controllers][godot-pads] use SDL 3; [browser gamepads][godot-web] may need a button press before detection and mappings can vary. | Start with authored materials, modest lighting and ordinary depth/height fog. No dependency on volumetric fog, screen-space reflections or other Forward+-only features. Use [standard Godot 4.7.2][godot-release]: the [4.7 Web exporter][godot-web] does not support C# projects or Forward+/Mobile. GDScript supports [gradual typing][godot-gdscript]. |
| **Unity 6.3 LTS / C# / URP Forward** ([Unity Personal][unity-personal]; free subject to eligibility, with a [US$200,000 financial threshold][unity-terms] over the most recent 12 months) | [URP on Direct3D 11][unity-urp] is a viable native Windows starting point. No evidence yet that it runs this Duel more smoothly than Godot. | [Linux Player][unity-platforms] and [URP WebGL 2][unity-urp]; desktop web needs a [compatible 64-bit WebAssembly browser][unity-web]. [Input System][unity-input] covers keyboard, mouse and gamepads, with browser/device mapping differences. | The strongest fallback if C# or a specific animation/asset workflow becomes decisive. Keep Duel code compatible with [Web’s managed-thread restrictions][unity-web-limits] and use the [URP feature subset shared with WebGL][unity-features], not HDRP or experimental WebGPU. |
| **Bevy / Rust / wgpu** ([MIT or Apache 2.0][bevy-home]; no revenue cap) | Native Windows, with [Direct3D 12 available][bevy-wgpu]. Its code-first approach makes the Duel rules easy to express as Rust systems, but leaves more scene and animation integration to the developer. | Native Linux; [3D WebGL 2 is demonstrated][bevy-web] without requiring WebGPU. Keyboard/mouse and gamepad support through Bevy input, with [`bevy_gilrs`][bevy-input] using [gilrs on Windows, Linux and Wasm][gilrs]. Use the WebGL-compatible feature set and verify browser controller mappings when porting. | Best no-fee fallback if Rust is a priority; [Bevy warns of regular API-breaking releases][bevy-maturity]. More tooling and integration work than Godot or Unity for a small, authored 3D Duel. |

**Not shortlisted:** Unreal’s [official packaging targets][unreal-packaging] include Windows and Linux, but not a browser-native build. Remote streaming is not the same deployment path.

## Recommendation

Start with **Godot 4.7.2 Standard, typed GDScript and Compatibility**, including on Windows. For one illustrated arena and two fighters, no identified visual requirement justifies a second renderer path. This keeps materials and lighting authored against one feature set; it does not promise pixel-identical output or identical performance across native and browser drivers. Give Godot’s InputMap common Duel actions for both keyboard/mouse and gamepad. Keep the Duel’s state transitions driven by logical commands and simulation time, not device events, render frames or animation callbacks. Camera, animation and HUD should present outcomes, not decide them. No target needs its own copy of the rules; this does not assume bit-for-bit cross-platform physics. Avoid Windows-only dependencies and do not require threads or rumble for play.

## What would reopen the decision before production?

- **Native Windows frame pacing or input:** A representative standalone Windows build (shore, two animated fighters, follow camera, HUD and rematch) repeatedly dips below the existing 60 FPS aim or exhibits perceptible hitches, camera judder or bad input response with either input scheme. Inspect frame times and profile the cause; simplify effects and fix scheduling or bindings first. Reopen if the remaining problem is attributable to the stack and a like-for-like alternative demonstrably resolves it. This is evidence for reconsideration, not a new formal performance gate.
- **Readability or asset workflow:** A representative asset/animation import or in-camera test shows the needed pose/shield readability cannot be delivered with Compatibility-friendly materials and lighting, or that producing it requires substantial recurring manual rework. Look at the same asset and scene in URP Forward before switching. Don’t move to Forward+ merely for polish: it would require a separate Compatibility art pass for web.
- **Portability blocker discovered in design:** A required dependency or API has no credible Linux/web-compatible substitute, or documented browser input constraints prevent a required control from being expressed. Verify vendor support and look for a replacement before reconsidering the stack. No Linux builds, browser matrix or web profiling are needed to settle this ticket.

[godot-release]: https://godotengine.org/download/archive/4.7.2-stable/
[godot-render]: https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html
[godot-win]: https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_windows.html
[godot-linux]: https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_linux.html
[godot-web]: https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html
[godot-pads]: https://docs.godotengine.org/en/4.7/tutorials/inputs/controllers_gamepads_joysticks.html
[godot-input]: https://docs.godotengine.org/en/4.7/classes/class_inputmap.html
[godot-gdscript]: https://docs.godotengine.org/en/4.7/tutorials/scripting/gdscript/gdscript_basics.html
[unity-urp]: https://docs.unity.com/en-us/engine/6000.3/manual/render-pipelines/universal-render-pipeline/requirements
[unity-platforms]: https://docs.unity.com/en-us/engine/6000.3/manual/get-started/install-and-upgrade/getting-started-installing-unity/system-requirements
[unity-web]: https://docs.unity.com/en-us/engine/6000.3/manual/platform-specific/webgl/intro/browsercompatibility
[unity-web-limits]: https://docs.unity.com/en-us/engine/6000.3/manual/platform-specific/webgl/intro/technical-overview
[unity-input]: https://docs.unity3d.com/Packages/com.unity.inputsystem@1.14/manual/SupportedDevices.html
[unity-features]: https://docs.unity.com/en-us/engine/6000.3/manual/render-pipelines/choose-a-render-pipeline/feature-comparison
[unreal-packaging]: https://dev.epicgames.com/documentation/en-us/unreal-engine/packaging-your-project
[godot-license]: https://godotengine.org/license/
[unity-personal]: https://unity.com/products/unity-personal
[unity-terms]: https://unity.com/legal/editor-terms-of-service/software
[bevy-home]: https://bevy.org/
[bevy-wgpu]: https://docs.rs/bevy/latest/bevy/render/settings/struct.WgpuSettings.html
[bevy-web]: https://bevy.org/examples/3d-rendering/3d-scene/
[bevy-input]: https://docs.rs/bevy/latest/bevy/
[gilrs]: https://docs.rs/gilrs/latest/gilrs/
[bevy-maturity]: https://bevy.org/learn/quick-start/introduction/
