# Portable character contract

Use the BVN 2.6 Godot build with the current mod loader. All local modes are supported. The in-session roster accepts eight packs including the built-in example. For v1 and v2 the CLI consumes exactly fighter.json and atlas.png. A package is a little-endian uint32 header length, UTF-8 JSON (up to 65536 bytes) then PNG (up to 4194304 bytes). All versions are data only. Never rename a zip to .bvnchar.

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

## V3

Run `python3 scripts/character.py init ../comet --format v3 --id studio.comet --name Comet` for an editable example. See [move recipes](recipes.md) for tuning, grab timing and sound. Use `python3 scripts/character.py moves zh2` for the available window and template damage.

Set format to bvn26.character.v3, grid to 4 or 8 and assets to a list of up to 24 simple PNG and WAV filenames beside fighter.json. Omit atlas.png from assets. The CLI writes the same length-prefixed JSON, then atlas.png and each asset in list order, each preceded by a little-endian uint32 byte length. WAV input must be mono PCM16 at 22050 Hz, at most 10 seconds. The pack stores raw PCM. Total limit 16 MiB, PNG limit 4 MiB per file, extra PNG sides up to 4096 and total pixels at most 14680064.

Consult the fields section of catalog.json for all supported properties. A trailing question mark denotes an optional key. Arrays are tuples, list means 1–64 entries, numeric ranges are inclusive. All ages refer to the original local action timeline.

- moves maps pose labels to move objects. skip contains ordered [from, to] forward jumps. transition is [age, target] for a later configured action or 站立. Check costs, freeze release, movement, cancels and hit events before jumping.
- hits maps attack keys to hit objects. box is [left, top, width, height] relative to feet, forward and down positive. window is [label, first, exclusive end] within the action. It must intersect a live interval for this key and label. Only overlapping frames can hit. Other labels sharing this key lose its hit when a window is specified. impulse is [horizontal, vertical]. disabled suppresses the source attack.
- grab has [open, close) active frames, a release frame and end frame, reach [start, end, initial x, final x], box relative to the moving origin, pull distance, stun in milliseconds, damage [catch, throw] and impulse. The optional tether uses a 2×2 tip sheet, 4×1 base, pivots and edge coordinates in thousandths of a tile, and pixel anchors.
- audio uses [age, wav filename] pairs. mute_template suppresses template audio. cutins maps super labels to [png filename, columns, rows, cell, inset]. sprite uses [age, cell] keys on a one-row sheet. beam and marker reference hit boxes. wave uses [time offset, x, y, switch age, initial radius, final radius]. shower uses a particle sheet and references a hit box. replace_effects hides template effects. impact selects a contact effect globally or per hit.

## V1 compatibility

Plain v1 uses a 4×4 atlas and no portraits or overlays. Old preset-dependent packages need migration. Replace style, cutin, giant_hand and laugh_actions with explicit v3 data and assets.
