"""Create, validate and pack portable BVN characters. Python 3.9+."""

import argparse
from io import BytesIO
import json
from pathlib import Path
import re
import shutil
import struct

ROOT = Path(__file__).resolve().parents[1]
CATALOG = json.loads((ROOT / "references/catalog.json").read_text(encoding="utf8"))
V1, V2 = "bvn26.character.v1", "bvn26.character.v2"


def require(ok, message):
    if not ok:
        raise ValueError(message)


def fields(value, path, keys):
    require(isinstance(value, dict), f"{path}: expected an object")
    unknown = value.keys() - set(keys.split())
    require(not unknown, f"{path}: unknown fields {sorted(unknown)}")


def integer(value, path, low, high):
    require(type(value) is int and low <= value <= high, f"{path}: expected integer {low}..{high}")


def validate(data):
    require(isinstance(data, dict) and data.get("format") in (V1, V2), "format: expected bvn26.character.v1 or v2")
    extended = data["format"] == V2
    extra = "portraits overlays" if extended else "style cutin giant_hand laugh_actions"
    fields(data, "fighter", "format id name template size poses attacks " + extra)
    require(data.get("template") == "minren", "template: expected minren")
    uid, name = data.get("id"), data.get("name")
    require(isinstance(uid, str) and re.fullmatch("[a-z][a-z0-9_.-]{0,47}", uid), "id: use e.g. studio.mochi")
    require(isinstance(name, str) and name.strip() and len(name) <= 16 and len(name.splitlines()) == 1
            and "\n" not in name and "\r" not in name, "name: expected 1..16 characters on one line")
    integer(data.get("size"), "size", 32, 128)
    poses = data.get("poses")
    require(isinstance(poses, dict) and "站立" in poses, "poses: missing 站立")
    used = set()

    def cells(sequence, path):
        require(isinstance(sequence, list) and 1 <= len(sequence) <= 64, f"{path}: expected 1..64 cells")
        for i, cell in enumerate(sequence):
            integer(cell, f"{path}[{i}]", 0, 63 if extended else 15)
            used.add(cell)

    for label, sequence in poses.items():
        require(label in CATALOG["actions"], f"poses.{label}: unknown action, see references/catalog.json")
        cells(sequence, f"poses.{label}")
    require(isinstance(data.get("attacks"), dict), "attacks: expected object")
    for key, hit in data["attacks"].items():
        path = f"attacks.{key}"
        require(key in CATALOG["damage"], f"{path}: unknown attack, see references/catalog.json")
        fields(hit, path, "damage reach effect")
        integer(hit.get("damage"), path + ".damage", 0, 500)
        integer(hit.get("reach"), path + ".reach", 0, 80)
        require(hit.get("effect") in ("spark", "ring", "beam", "none"), path + ".effect: spark/ring/beam/none")
    for key in ("cutin", "style"):
        require(data.get(key, "") in ("", "naiwa"), key + ": unknown preset")
    require(type(data.get("giant_hand", False)) is bool, "giant_hand: expected boolean")
    laughs = data.get("laugh_actions", [])
    require(isinstance(laughs, list) and len(laughs) <= len(CATALOG["actions"])
            and all(isinstance(k, str) and k in poses for k in laughs), "laugh_actions: use defined poses")
    portraits = data.get("portraits", {})
    fields(portraits, "portraits", "必杀 上必杀 超必杀")
    for label, cell in portraits.items():
        cells([cell], "portraits." + label)
    overlays = data.get("overlays", {})
    require(isinstance(overlays, dict), "overlays: expected object")
    for label, tracks in overlays.items():
        require(label in poses, f"overlays.{label}: define this pose first")
        require(isinstance(tracks, list) and len(tracks) <= 8, f"overlays.{label}: expected up to 8 tracks")
        for i, track in enumerate(tracks):
            path = f"overlays.{label}[{i}]"
            fields(track, path, "start step x y size cells")
            integer(track.get("start"), path + ".start", 0, min(600, CATALOG["actions"][label]["frames"] - 1))
            integer(track.get("step"), path + ".step", 1, 30)
            integer(track.get("size"), path + ".size", 1, 256)
            for axis in ("x", "y"):
                integer(track.get(axis), path + "." + axis, -400, 400)
            cells(track.get("cells"), path + ".cells")
    return used


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def pack(source, *, inspect_pixels=True):
    data = json.loads((source / "fighter.json").read_text(encoding="utf-8-sig"), object_pairs_hook=unique)
    used = validate(data)
    header = json.dumps(data, ensure_ascii=False, allow_nan=False).encode()
    image = (source / "atlas.png").read_bytes()
    require(len(header) <= 65536 and len(image) <= 4194304, "Manifest exceeds 64 KiB or PNG exceeds 4 MiB")
    require(len(image) >= 45 and image[:16] == bytes.fromhex("89504e470d0a1a0a0000000d49484452"),
            "atlas.png: missing PNG header")
    width, height = struct.unpack_from(">II", image, 16)
    grid = 8 if data["format"] == V2 else 4
    require(4 <= width <= 2048 and 4 <= height <= 2048, "atlas.png: dimensions outside 4..2048")
    if grid == 8:
        require(height == width and width % grid == 0,
            f"atlas.png: expected square, divisible by {grid}, max 2048")
    if inspect_pixels:
        from PIL import Image
        with Image.open(BytesIO(image)) as png:
            png.verify()
        with Image.open(BytesIO(image)) as png:
            alpha = png.convert("RGBA").getchannel("A")
            w, h = width / grid, height / grid
            for cell in sorted(used):
                x, y = cell % grid * w, cell // grid * h
                require(alpha.crop((x, y, x + w, y + h)).getbbox(), f"atlas.png: empty cell {cell}")
    return struct.pack("<I", len(header)) + header + image


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    for command in ("init", "check", "pack"):
        sub = commands.add_parser(command)
        sub.add_argument("source", type=Path)
        if command == "init":
            sub.add_argument("--id", required=True)
            sub.add_argument("--name", required=True)
        if command == "pack":
            sub.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "init":
            template = ROOT / "assets/starter"
            data = json.loads((template / "fighter.json").read_text(encoding="utf8"))
            data.update(id=args.id, name=args.name)
            validate(data)
            args.source.mkdir(parents=True, exist_ok=False)
            shutil.copyfile(template / "atlas.png", args.source / "atlas.png")
            (args.source / "fighter.json").write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf8")
            print("Created", args.source)
            return
        payload = pack(args.source)
        if args.command == "pack":
            require(args.output.suffix == ".bvnchar", "Output should end in .bvnchar")
            args.output.parent.mkdir(parents=True, exist_ok=True)
            args.output.write_bytes(payload)
        print("OK", len(payload), "bytes")
    except ImportError:
        parser.error("Install Pillow with python3 -m pip install Pillow")
    except (OSError, ValueError, SyntaxError, struct.error) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
