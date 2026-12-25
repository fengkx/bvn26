---
name: bvn-character
description: Create, tune, validate and package original fighters for the BVN 2.6 Godot local character mod loader. Use for .bvnchar files, playable character mods, sprite atlases, move timing, custom super portraits and attack animations, including requests like 制作类似奶蛙的角色 Mod. Requires no game checkout to build.
---

# Build a playable fighter

Work from this folder or resolve scripts relative to it. Use a fresh output directory outside the skill. Python 3.9+ and Pillow are sufficient. Use an available environment or install Pillow in a project virtual environment. On Windows substitute py for python3.

1. Identify the character's silhouette, signature gesture, attack theme and user-supplied assets. For an underspecified original, choose a coherent design. Use v2 for simple atlases or v3 for custom timing, hitboxes, throws, audio and additional artwork. For an existing v1 pack preserve format unless migrating deliberately. See [format and move map](references/authoring.md).
2. Run the commands below using an original ID and name. Inspect [the template](assets/starter/fighter.json) and its sibling atlas. Keep the starter intact. Replace the artwork, including portraits and effects, for a new character. Changing the name alone is a smoke test.
3. Design anticipation, contact and recovery. Plan a distinct normal, special and super. Read [catalog.json](references/catalog.json) for the actual labels, relative frames, shared keys and base damage. Keep effects aligned to contact windows. Distinguish visual effects from collision. Preserve template controls and costs. For v3, inspect the fields section of catalog.json and check that skips preserve required frame events. Only built-in declarative operations are supported.
4. Inspect at gameplay scale against light and dark backgrounds. Check facing, foot alignment, crop, alpha and readability of idle, hurt, guard, jump, attack and super. Compare the poses at the first and last active frames. Remove references to unused art.
5. Run check and pack after edits. Resolve all errors. Deliver the .bvnchar, editable fighter.json, atlas.png and referenced asset files, controls, import instructions, and what was verified. If a compatible build is available, test the actual package in local Versus, selecting both sides, landing a hit, missing, blocking, using a super and returning to the roster. Otherwise clearly mark gameplay untested.

~~~sh
python3 scripts/character.py init ../mochi --id studio.mochi --name Mochi
python3 scripts/character.py check ../mochi
python3 scripts/character.py pack ../mochi ../mochi.bvnchar
~~~

In the Web game open 角色 Mod in the main menu, choose 从本机导入 .bvnchar, then 应用. Choose any local mode from the menu. Use the original character grid. Enabled packs appear in a dedicated MOD row at the upper right, in list order from right to left. No built-in character is required. Tap a portrait to move the cursor, then tap the highlighted portrait to confirm, first P1 then P2 when available. The built-in example is opt-in. Remove an older local package before importing the same ID again. 全不选 followed by 应用 disables all mods. In the native desktop build import on any local character screen and click the portrait for the active side. In VS MODE you can also right-click for P2. Keyboard users navigate and confirm with the original controls. Packaging never requires editing the game or installing this skill on the player's machine.
