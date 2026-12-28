---
name: bvn-character
description: Create, tune, validate, and package playable original characters for the BVN 2.6 Godot local Mod loader. Use for .bvnchar, 角色 Mod 制作, fighter.json, attack timing, hitboxes, atlas art, or custom super portraits.
---

# Build a playable local fighter

Resolve paths relative to this skill directory. Use Python 3.9+ with Pillow in an available environment. On Windows use py if needed. No game checkout is required to build. Keep editable work outside the skill.

## Choose the starting point

- For an existing source folder, back it up, preserve its ID and version unless migration is requested, and check it before editing. The CLI takes a folder containing fighter.json and atlas.png. If only a packaged file is available, ask for the editable files before modifying the original.
- For a new fighter choose a unique stable ID, silhouette, signature gesture and distinct normal, special and super. Use supplied or original artwork. Use v2 for an atlas, damage, reach, overlays and portraits. Use v3 for changes to timing, boxes, throws, sound or extra sheets. Both use the minren controller, costs and button assignments. Do not add game code or character-specific presets.
- Start with the commands below. Omit `--format v3` for v2. The starter art is for testing. Replace the poses, portraits and effects before delivering a distinct character.

~~~sh
python3 scripts/character.py init ../comet --id studio.comet --name Comet --format v3
python3 scripts/character.py moves 招2
python3 scripts/character.py moves k1
~~~

## Design and tune

1. Read [authoring and controls](references/authoring.md) for the atlas map, format and input labels. Draw facing right, feet at bottom center, transparent padding. Inspect idle, guard, hurt, jump, attack and super at gameplay size on light and dark backgrounds. Check both facings, cropping, silhouettes and alpha.
2. Query `moves` by exact action label or attack key before adjusting damage or timing. It lists template values and all labels sharing the key. Check anticipation, contact and recovery separately. Action ages start at zero. The displayed active range includes its last age, while the JSON window excludes its end.
3. For v3 follow [move recipes](references/recipes.md) for a beam, grab, audio or cut-in. Use [catalog.json](references/catalog.json) for supported fields and bounds. Avoid skipping resource costs, controller events or release frames. Align effects with actual contact. Remove unused assets.

## Validate and hand off

~~~sh
python3 scripts/character.py check ../comet
python3 scripts/character.py pack ../comet ../comet.bvnchar
~~~

Fix errors and repeat after the final edit. In a compatible Web build open 角色 Mod → 从本机导入 .bvnchar → 应用. Choose Training or another local mode. The upper-right MOD row follows list order from right to left. Tap to highlight, then tap again to confirm. On desktop native builds import on the character screen. The built-in example is optional. Remove an existing external package before importing another with the same ID. A local copy can override a built-in ID until removed.

Test a hit, whiff, guard, interruption, super, mirror match and return to selection when a compatible game is available. Deliver the .bvnchar, editable source folder with all referenced assets, controls, installation steps and verification results. State explicitly when gameplay was not tested. Local mods are unavailable in online matches, recording and playback.
