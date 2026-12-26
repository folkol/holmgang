# Combat capture for Holmgang

**Start with Ohio State for feet and balance. Audition Kubold for armed attacks.** The first is actual data we can put in a public repo with credit. The second is a strong catalog match, not a verified axe performance. I did not find a confirmed open-license one-handed axe and round-shield capture.

## Downloaded and checked: ACCAD Open Motion Project

[Ohio State’s Motion Lab](https://accad.osu.edu/research/motion-lab/mocap-system-and-data) publishes both marker recordings and solved skeletons. Download [Male2_bvh.zip](https://accad.osu.edu/sites/accad.osu.edu/files/Male2_bvh.zip) (7,242,625 bytes; SHA-256 `f30dc56f8557d4b9f1bd6b8b0c4218c076471de0a9c1a20f3bc4a8b776cc14b1`). Use full filenames: **E4 is both a cross and an advance** in different categories.

These are measurements from that ZIP, not labels inferred from a video. I checked the frame counts, channel counts and finite numeric samples for these takes. All have 69 channels at approximately 30 Hz. The skeleton has a translating Hips root, spine chain, shoulders, hands, feet and toe bases. Read the channel order from the file (root positions XYZ then rotations ZXY). No weapon or shield channels. Seven takes now drive the [cel fighter's body layer](../scenes/combat_motion.gd). [Bake and credits](../assets/README.md#combat-motion-capture). The other takes remain candidates, not dependencies.

| Files within the ZIP (add `Male2_` and `.bvh`) | Frames | What to audition |
|---|---:|---|
| `E4_QuickAdvance`, `E6_QuickRetreat` | 113 / 162 | Push-off, lead-foot plant, rear-foot catch-up |
| `E9_SideStepLeft`, `E10_SideStepRight` | 69 / 59 | Lateral weight transfer while circling |
| `E19_DodgeLeft`, `E20_DodgeRight` | 78 / 85 | Compare evasive torso movement with the sidesteps |
| `E8_Bounce` | 227 | Find a quiet repeatable guard cycle |
| `E4_CrossRight`, `E6_HookRight` | 74 / 78 | Compare hip, shoulder and hand timing, not axe trajectory |
| `E1_JabLeft`, `E15_BlockLeftMiddle` | 101 / 70 | Shield-side reach and return; neither is a shield bash |

For finer timing, I decoded the [quick advance](https://accad.osu.edu/sites/accad.osu.edu/files/MartialArtsWalksTurns_c3d.zip), [right cross](https://accad.osu.edu/sites/accad.osu.edu/files/Male2MartialArtsPunches_c3d.zip) and [stance switch with bounce](https://accad.osu.edu/sites/accad.osu.edu/files/Male2MartialArtsStances_c3d.zip) with `ezc3d`: 448, 294 and 588 frames respectively, 41 markers at 120 Hz. Some marker coordinates are missing. Use BVH for playback; use C3D only if the question needs sub-frame timing or independent marker checks.

**Credit:** “Open Motion Project by [ACCAD/The Ohio State University](https://accad.osu.edu/research/motion-lab/mocap-system-and-data), [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/).” The license permits sharing and adaptation including commercial use. Retain the credit and links, identify the takes, and describe edits when distributing adaptations. Apply this to the university's own files, not unrelated data linked from the page.

## Armed options — catalog checked, files not acquired

- **[Kubold Sword & Shield Animset Pro](https://www.kubold.com/downloads)** is the first pack to audition. The [author’s UE4 v1.0 clip list](https://www.kubold.com/s/SwordAndShieldAnimsetProUE4_List.pdf) includes `Sword_Attack_Rd_fast`, `Sword_Attack_Sp_U_fast`, `Sword_Attack_Combo_LL_fast`, `Sword_Counter_Sheildbash` (spelling in PDF), shield hits and directional dodges. The list describes fast player attacks with impact in 0.25 s or less. That is close enough to test against our ~0.20 s first hit, not a guarantee of matching contact. [Kubold describes the store as mocap](https://www.kubold.com/store); the list doesn't establish which takes were edited or whether the bash uses the face or rim. Check the preview for a loaded rear foot, shield clearance and a chopping rather than thrusting arc. One bash is not two shield techniques.
- **Acquisition gate:** [Kubold’s Unreal FAQ](https://www.kubold.com/unreal-faq-2) describes zipped source FBX under `SourceFiles`. Confirm the current listing includes that format and a compatible license **before purchase**; I verified the historical list, not current availability. [Fab Standard](https://www.fab.com/eula) permits compatible tools and distribution incorporated into a project, not standalone redistribution. Avoid Reference-Only. Keep commercial sources and reusable baked clips out of public Git, including test fixtures.
- **[MoCap Central Longsword Vol 2](https://www.mocapcentral.com/resources/longsword-vol-2)** explicitly advertises 423 captured HEMA animations, both lead feet, starts, stops, pivots, counters and FBX at 30 fps with root motion. Good reference for how stance flows into attacks; two-handed grip is a poor match for a shield carrier. Not my first purchase. [Vendor license](https://www.mocapcentral.com/legal/eula).
- **Skip [Ubisoft LaFAN1](https://github.com/ubisoft/ubisoft-laforge-animation-dataset)** for game assets despite its fight sequences. CC BY-NC-ND is a poor fit for shipping edited clips or a potential commercial release.

## Implemented movement

The [pose probe](../tools/combat_motion_test.gd) checks foot lift, ground contact and hip rotation. The implementation uses offline BVH forward kinematics directly rather than converting to a second rig. It blends relative hip and shoulder motion from a cross and jab into the authored strikes. Live foot placement drives playback of the matching directional step; the clip does not choose when or where to plant.

## Original experiment plan, no purchase

1. Preview `QuickAdvance`, `QuickRetreat` and `CrossRight` on a plain skeleton. Mark actual movement onset, contact/maximum extension, foot plants and recovery. The table gives whole recordings, not attack durations. Don’t compress a four-second take into a 200 ms swing.
2. Adapt the [existing offline gait bake](../tools/bake_quaternius_gait.gd) after converting BVH to a supported rig. Extract pelvis relative to ground travel, chest relative to pelvis, and hand/ankle targets scaled to the fighter. Preserve vertical bob and lateral shift. Let [Duel](../rules/duel.gd) own displacement; applying captured root travel too would double the lunge. Use the existing [foot placement and limb solver](../scenes/skinned_fighter_view.gd).
3. Compare the same replay with and without captured body tracks using [contact sheets](../tools/feel_sheet.gd), [stride](../tools/cel_stride_test.gd), [axe](../tools/axe_pose_test.gd) and [shield](../tools/shield_pose_test.gd) checks. Look for planted-foot drift, an axe landing with its edge, and guard recovery without snapping. The current 5/7/8-tick hip/chest/hand sequence is an authored baseline, not a target the capture must imitate.
