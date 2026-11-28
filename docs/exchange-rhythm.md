# Moving exchanges: first playable pass

**Observation:** the previous step fixed W+click but `_move()` still returned before reading held direction on every attack tick. The skinned view also jumped straight to the crest pose on first contact regardless of where the axe was on its path. A shorter timer would fix neither discontinuity.

## Research and interpretation

- [Time-motion analysis of 12 women's World Boxing Championship finals](https://doi.org/10.3390/sports13060187) separates fighting, punching, clinching, non-fighting and referee interruptions. The balance of fighting to non-fighting varied by weight category. Borrow the contrast between a busy exchange and moving without attacking, not a universal beat or a frozen idle timer.
- [A crossover study of ten boxers in simulated matches](https://doi.org/10.1080/17461391.2018.1465599) measured mean interaction blocks of 4.4 ± 0.9 seconds in the placebo condition versus 6.5 ± 1.8 seconds in the caffeine condition. These are *interactions*, not individual actions. Neither study estimates axe timing, shield fatigue, or a correct chain length. The much shorter game bursts below are design choices.
- [Godot's animation-tree guide (filtering and one-shots)](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) describes layering an action on selected tracks without replacing the base animation. Apply that idea to the existing procedural rig: actual travel still drives planted feet, the torso follows weight transfer with lag, the axe follows an arc, and the shield has its own rest and braced poses. No imported attack clip or animation-driven damage is needed.

## Iteration

Move in any direction during windup, release, and recovery. Speed blends down around release and returns during recovery; the strike direction doesn't track a moving target. W+click retains its short committed step. The shield stays forward during ordinary swings; only an active brace blocks. Holding it tires the brace, increasing durability lost **on impact**, not damaging a stationary shield. Letting go recovers the brace; durability doesn't regenerate.

Both sides can link a pair after cuts or misses, or a third when the opponent has at most a quarter of their HP. A checked swing ends the combination. After a full burst, movement returns before the next attack; the rival circles out toward a gap of 2.95 m before approaching again. Ordinary cuts have slow, uncapped cumulative bleed; a clean, centered hit at the crest can end the bout on its own. No automatic finisher or new button this pass.

**Physical playtest:** hold A or D throughout two clicks, then change to S during recovery. Check whether the feet carry the body smoothly, the axe still has a readable direction, and the front shield looks distinct from a braced shield. Then stand off for three opposing exchanges: does the space after a burst invite choosing whether to re-enter, or just feel like waiting for AI? Compare a short brace with holding RMB across exchanges. Tune one of travel speed, reset distance, or brace cost at a time. The boxing papers do not validate these game values.
