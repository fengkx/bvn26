# Portable character contract

Use the BVN 2.6 Godot build with the v2 mod loader. All local modes are supported. The in-session roster accepts eight packs including the built-in example. The CLI consumes exactly fighter.json and atlas.png. A package is a little-endian uint32 header length, UTF-8 JSON (up to 65536 bytes) then PNG (up to 4194304 bytes). No executable code, external resources or audio. Never rename a zip to .bvnchar.

## V2

- Required fields are format "bvn26.character.v2", template "minren", id matching [a-z][a-z0-9_.-]{0,47}, name (1–16 characters, single line), size (32–128 integer, displayed cell side), poses, attacks. Avoid example.naiwa and demo.starbot for new IDs.
- RGBA square atlas, side divisible by 8 and at most 2048. Use 1024 for 128px cells. Number left to right, top to bottom, 0–63. Face right, feet at bottom center. The game mirrors automatically. Starter cells 0–7 idle/walk/dash/jump/guard/hurt/down/crouch, 8–15 strike/slide/rise/focus/spin/cheer/windup/punch, 16–18 cut-ins, 19–22 star effects. Remaining cells free.
- poses maps exact action labels to 1–64 cell indices. 站立 required. Its first cell is the selection and HUD portrait. Missing actions fall back to the idle sequence. For label age t (zero-based, 30 Hz), index = floor(t * sequence length / label frames). Repeats hold a pose. Transitions can interrupt playback.
- attacks may be {}. Each override requires integer damage 0–500, integer reach 0–80 (forward extension only), effect spark (gold spark), beam (green beam), ring (gold rings) or none. Keys affect every label sharing the attack. Damage is per contact before game rules.
- Optional portraits maps any of 必杀, 上必杀, 超必杀 to one cell per key. Missing entries use idle. Triggered by existing banner events.
- Optional overlays maps a defined pose label to at most eight simultaneous tracks. Each track requires integer start (0–600 within label), step (1–30 frames per cell), x and y (−400 to 400, center relative to feet, forward positive x, up negative y), size (1–256 square side), cells (1–64 indices). At age t use floor((t-start)/step) if in range. Tracks follow the fighter, end on interruption and freeze with the action. They never hit independently. Example from the starter, a flash on 砍1 at ages 4, 5, 6.

~~~json
{"砍1":[{"start":4,"step":1,"x":32,"y":-21,"size":26,"cells":[19,20,21]}]}
~~~

## Controls and timing

catalog.json lists nominal label lengths and hits as [attack key, first age, last age] inclusive. Empty hits means no configurable window listed. This is not a promise of continuous or repeated damage. For example 砍1 lasts 17 frames. [7,8,8,8,0] displays 8 at age 4. Both 砍1 and 砍2 use k1. A combo may leave a label early.

| P1 | Labels | Keys |
|---|---|---|
| J chain | 砍1 砍2 砍3 砍4 | k1 k1 k2 k3 |
| air J / U | 跳砍 / 跳招 跳招2 跳招3 | tk / tz |
| down J / up J | 砍技1 砍技12 / 砍技2 | kj1 / kj21 kj2 |
| U / down U / up U | 招1 / 招2 / 招3 | zh1 / zh2 / zh3 zh32 |
| I | 必杀 必杀1 必杀0 | bs1 bs3 bs |
| up I | 上必杀 | sbs sbs2 |
| down I | 超必杀 螺旋手里剑1 超必杀2 | cbs1 cbs2 cbs3 cbs |
| O | 招换 | selected helper |

## V1 compatibility

Use bvn26.character.v1 and a 4×4 atlas (0–15). No portraits or overlays. Optional style and cutin accept the built-in naiwa preset, giant_hand is a boolean, laugh_actions lists defined poses. These reuse game-specific art, sounds or logic. Omit all four for independent art. Migration requires moving each old cell to its matching index in the new grid, removing preset fields and changing format. Legacy games cannot load v2.
