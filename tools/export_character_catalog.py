"""Extract author-facing labels and hit windows without distributing game assets."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEMPLATE = ROOT / "godot/generated/fighters/minren"
OUTPUT = ROOT / "skills/bvn-character/references/catalog.json"
RUNTIME = ROOT / "godot/mods/template.json"


def catalog():
    actions = json.loads((TEMPLATE / "fighter.json").read_text(encoding="utf8"))["actions"]
    combat = json.loads((TEMPLATE / "combat.json").read_text(encoding="utf8"))
    attacks = {key: value["damage"] for key, value in combat["attacks"].items()}
    labels = {}
    for group in actions.values():
        for label, frames in group.items():
            start = frames["start_frame"]
            windows = []
            for hit in combat["hitbox_windows"].get(label, []):
                key = hit["instance_name"].removesuffix("atm")
                if key in attacks:
                    windows.append([key, hit["start_frame"] - start, hit["end_frame"] - start])
            labels[label] = dict(start=start, frames=frames["end_frame"] - start + 1, hits=windows)
    rules = json.loads((ROOT / "godot/mods/fields.json").read_text(encoding="utf8"))
    return {"template": TEMPLATE.name, "damage": attacks, "actions": labels, "fields": rules}


if __name__ == "__main__":
    data = catalog()
    OUTPUT.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
    # The game already has fields.json. Only copy the template metadata.
    data.pop("fields")
    RUNTIME.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
