"""Create, validate and pack portable BVN characters. Python 3.9+."""

import argparse
from io import BytesIO
import json
from pathlib import Path
import re
import shutil
import struct
import wave

ROOT = Path(__file__).resolve().parents[1]
CATALOG = json.loads((ROOT / "references/catalog.json").read_text(encoding="utf8"))
V3 = "bvn26.character.v3"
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


def validate_moves(data):
    types = CATALOG["fields"]
    actions = CATALOG["actions"]
    assets = data.get("assets")
    require(isinstance(assets, list) and len(assets) <= 24, "Expected up to 24 assets")
    for name in assets:
        require(isinstance(name, str) and re.fullmatch(r"[a-zA-Z0-9_-]{1,48}\.(png|wav)", name)
                and name != "atlas.png", "Invalid asset name")
    require(len(set(assets)) == len(assets), "Duplicate assets")
    require(type(data.get("grid")) is int and data["grid"] in (4, 8), "Expected grid 4 or 8")
    for section in ("hits", "moves", "cutins"):
        require(isinstance(data.get(section, {}), dict), "Invalid " + section)

    def check(v, rule, path):
        if isinstance(rule, list):
            require(isinstance(v, list) and len(v) == len(rule), path + ": wrong tuple length")
            for i, item in enumerate(rule):
                check(v[i], item, f"{path}[{i}]")
        elif isinstance(rule, dict):
            if "list" in rule:
                require(isinstance(v, list) and 1 <= len(v) <= 64, path + ": expected 1..64 entries")
                for i, item in enumerate(v):
                    check(item, rule["list"], f"{path}[{i}]")
            else:
                fields(v, path, " ".join(key.rstrip("?") for key in rule))
                for key, kind in rule.items():
                    name = key.rstrip("?")
                    if name in v or not key.endswith("?"):
                        check(v.get(name), kind, path + "." + name)
        elif rule in types:
            check(v, types[rule], path)
        elif ":" in rule:
            integer(v, path, *map(int, rule.split(":")))
        elif rule == "bool":
            require(type(v) is bool, path + ": expected boolean")
        else:
            require(isinstance(v, str), path + ": expected string")
            if rule in ("png", "wav"):
                require(v in assets and v.endswith("." + rule), path + ": unknown asset")
            elif rule == "area":
                require("box" in data.get("hits", {}).get(v, {}), path + ": unknown hit box")
            elif rule == "action":
                require(v in actions, path + ": unknown action")
            elif rule == "color":
                require(re.fullmatch("[0-9a-fA-F]{6}", v), path + ": expected RGB hex")
            elif rule == "text":
                require(1 <= len(v) <= 8, path + ": expected 1..8 characters")
            else:
                require(v in rule.split("|"), path + ": invalid option")

    for name in ("mute_template", "replace_effects"):
        check(data.get(name, False), "bool", name)
    check(data.get("impact", "none"), "impact", "impact")
    for label, art in data.get("cutins", {}).items():
        check(art, "cutin", label)
        require(label in ("必杀", "上必杀", "超必杀") and art[3] < art[1] * art[2], "Invalid cutin")
    for key, hit in data.get("hits", {}).items():
        require(key in CATALOG["damage"], "Unknown hit " + key)
        check(hit, "hit", key)
        if "window" in hit:
            label, start, end = hit["window"]
            path = f"hits.{key}.window"
            require(start < end <= actions[label]["frames"], f"{path}: invalid range for {label}")
            require(any(key == attack and start <= last and end > first
                        for attack, first, last in actions[label]["hits"]),
                    f"{path}: no overlap with {label}, run 'moves {key}' for valid windows")
    for label, move in data.get("moves", {}).items():
        require(label in data["poses"], "Missing pose " + label)
        check(move, "move", label)
        frames = actions[label]["frames"]
        last = -1
        for start, end in move.get("skip", []):
            require(last < start < end < frames, label + ": invalid frame skip")
            last = end
        if "transition" in move:
            at, target = move["transition"]
            require(at < frames and (target == "站立" or (target in data["poses"] and actions[target]["start"] > actions[label]["start"])), label + ": invalid transition")
        for at, _ in move.get("audio", []):
            require(at < frames, label + ": audio outside action")
        if "sprite" in move:
            last = -1
            for at, cell in move["sprite"]["keys"]:
                require(last < at < frames and cell < move["sprite"]["columns"], label + ": invalid sprite key")
                last = at
        if "shower" in move:
            fx = move["shower"]
            require(fx["count"] >= fx["rows"] and fx["end"] > fx["impact"] + 3, label + ": invalid shower")
        if "grab" in move:
            g = move["grab"]
            require(g["open"] < g["close"] < g["release"] < g["end"] <= frames
                    and g["reach"][0] < g["reach"][1], label + ": invalid grab timing")


def validate(data):
    require(isinstance(data, dict) and data.get("format") in (V1, V2, V3), "Unsupported character format")
    extra = "" if data["format"] == V1 else "portraits overlays"
    if data["format"] == V3:
        extra += " grid assets cutins hits moves impact mute_template replace_effects"
    extended = data["format"] == V2 or data.get("grid") == 8
    fields(data, "fighter", "format id name template size poses attacks " + extra)
    require(data.get("template") == CATALOG["template"], f"template: expected {CATALOG['template']}")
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
    if data["format"] == V3:
        validate_moves(data)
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
    grid = data.get("grid", 8 if data["format"] == V2 else 4)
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
    prefix = struct.pack("<I", len(header)) + header
    if data["format"] != V3:
        return prefix + image
    payload = bytearray(prefix)
    pixels = 0
    for name in ["atlas.png"] + data["assets"]:
        path = source / name
        require(not path.is_symlink() and path.stat().st_size <= 4194304, "Invalid asset " + name)
        if name.endswith(".wav"):
            try:
                with wave.open(str(path), "rb") as audio:
                    require(audio.getparams()[:3] == (1, 2, 22050) and 0 < audio.getnframes() <= 220500,
                            name + ": use mono PCM16 22050 Hz, at most 10 seconds")
                    chunk = audio.readframes(audio.getnframes())
                    require(len(chunk) == audio.getnframes() * 2, "Truncated " + name)
            except (wave.Error, EOFError) as exc:
                raise ValueError("Invalid WAV " + name) from exc
        else:
            chunk = image if name == "atlas.png" else path.read_bytes()
            require(len(chunk) >= 45 and chunk[:16] == image[:16], "Invalid PNG " + name)
            w, h = struct.unpack_from(">II", chunk, 16)
            pixels += w * h
            require(4 <= w <= 4096 and 4 <= h <= 4096 and pixels <= 14 * 1024 * 1024, "Image budget exceeded")
            for filename, cols, rows, _, inset in data.get("cutins", {}).values():
                if filename == name:
                    require(min(w / cols, h / rows) > 2 * inset, "Invalid cutin inset")
            if inspect_pixels and name != "atlas.png":
                with Image.open(BytesIO(chunk)) as png:
                    png.verify()
        payload.extend(struct.pack("<I", len(chunk)))
        payload.extend(chunk)
        require(len(payload) <= 16 * 1024 * 1024, "Pack exceeds 16 MiB")
    return bytes(payload)


def starter(uid, name, version):
    folder = ROOT / "assets/starter"
    data = json.loads((folder / "fighter.json").read_text(encoding="utf8"))
    if version == "v3":
        patch = json.loads((folder / "v3.json").read_text(encoding="utf8"))
        for section in ("attacks", "overlays"):
            data[section].update(patch.pop(section))
        data.update(patch)
    data.update(id=uid, name=name)
    validate(data)
    return data


def describe_moves(query):
    rows = []
    for label, action in CATALOG["actions"].items():
        hits = action["hits"]
        if query and query != label and not any(key == query for key, _, _ in hits):
            continue
        rows.append(f"{label} ({action['frames']} frames)")
        for key, first, last in hits:
            window = json.dumps([label, first, last + 1], ensure_ascii=False)
            rows.append(f"  {key}  base damage {CATALOG['damage'][key]}  active {first}..{last}  window {window}")
    require(rows, f"Unknown action or attack key: {query}. Run 'moves' to list all actions.")
    return "\n".join(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    moves = commands.add_parser("moves", help="List actions, template damage and hit windows")
    moves.add_argument("query", nargs="?", help="Exact action label or attack key, e.g. 招2 or k1")
    for command, help_text in (("init", "Create a new fighter folder"), ("check", "Validate a fighter folder"),
                               ("pack", "Validate and write a .bvnchar file")):
        sub = commands.add_parser(command, help=help_text)
        sub.add_argument("source", type=Path)
        if command == "init":
            sub.add_argument("--id", required=True)
            sub.add_argument("--name", required=True)
            sub.add_argument("--format", choices=("v2", "v3"), default="v2",
                             help="Use v3 for a working down+U timing and hitbox example")
        if command == "pack":
            sub.add_argument("output", type=Path)
    args = parser.parse_args()
    try:
        if args.command == "moves":
            print(describe_moves(args.query))
            return
        if args.command == "init":
            data = starter(args.id, args.name, args.format)
            args.source.mkdir(parents=True, exist_ok=False)
            shutil.copyfile(ROOT / "assets/starter/atlas.png", args.source / "atlas.png")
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
