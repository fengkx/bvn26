"""Check the distributed kit against the actual loader fixtures and template."""

import copy
import json
from pathlib import Path
import sys
import struct
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
SKILL = ROOT / "skills/bvn-character"
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(SKILL / "scripts"))
from character import CATALOG, unique, validate
from export_character_catalog import catalog
from pack_character import pack


class CharacterPackTests(unittest.TestCase):
    def setUp(self):
        self.starter = json.loads((SKILL / "assets/starter/fighter.json").read_text(encoding="utf8"))

    def test_catalog_matches_template(self):
        self.assertEqual(CATALOG, catalog())
        self.assertEqual(CATALOG["actions"]["砍1"]["hits"], [["k1", 4, 6]])

    def test_example_round_trips(self):
        self.assertEqual(pack(SKILL / "assets/starter"), (ROOT / "examples/starbot.bvnchar").read_bytes())
        self.assertEqual(pack(ROOT / "examples/naiwa"), (ROOT / "godot/mods/builtin/naiwa.bvnchar").read_bytes())

    def test_independent_move_pack(self):
        spec = dict(self.starter, format="bvn26.character.v3", grid=8, assets=[], id="test.orbit")
        spec["moves"] = {"砍1": {"skip": [[1, 3]], "beam": {"origin": [8, -31], "hit": "k1", "color": "dd4466"}}}
        spec["hits"] = {"k1": {"box": [0, -36, 82, 12], "window": ["砍1", 4, 7]}}
        with tempfile.TemporaryDirectory() as folder:
            source = Path(folder)
            (source / "fighter.json").write_text(json.dumps(spec))
            image = (SKILL / "assets/starter/atlas.png").read_bytes()
            (source / "atlas.png").write_bytes(image)
            data = pack(source)
            offset = 4 + struct.unpack_from("<I", data)[0]
            self.assertEqual(json.loads(data[4:offset]), spec)
            self.assertEqual(data[offset:], struct.pack("<I", len(image)) + image)

    def test_invalid_v3_data(self):
        spec = json.loads((ROOT / "examples/naiwa/fighter.json").read_text())
        for override in [
            {"assets": ["../fan.wav"]}, {"assets": ["voice.gd"]}, {"grid": 16},
            {"moves": {"砍1": {"skip": [[1, 17]]}}}, {"moves": {"砍1": {"skip": [[3, 2]]}}},
            {"moves": {"招2": {"audio": [[0, "missing.wav"]]}}},
            {"moves": {"招2": {"transition": [4, "招1"]}}},
            {"moves": {"招1": {"grab": dict(spec["moves"]["招1"]["grab"], release=2)}}},
            {"moves": {"站立": {"script": "run"}}}, {"hits": {"zh2": {"box": [0, 0, 0, 32]}}},
            {"hits": {"zh2": {"window": ["招2", 11, 11]}}}, {"cutins": {"必杀": ["sky.png", 1, 1, 1, 0]}},
        ]:
            with self.subTest(override=override), self.assertRaises(ValueError):
                validate({**spec, **override})

    def test_plain_v1_still_loads(self):
        spec = dict(self.starter, format="bvn26.character.v1", poses={"站立": [0]})
        spec.pop("overlays")
        spec.pop("portraits")
        self.assertEqual(validate(spec), {0})

    def test_invalid_tracks(self):
        for field, value in (("step", 0), ("x", True), ("cells", [64]), ("start", 17), ("cell", 3)):
            with self.subTest(field=field):
                spec = copy.deepcopy(self.starter)
                spec["overlays"]["砍1"][0][field] = value
                with self.assertRaisesRegex(ValueError, "overlays.砍1"):
                    validate(spec)

    def test_invalid_manifest(self):
        for key, value in (("style", "naiwa"), ("poses", {"站立": [False]}),
                           ("attacks", {"k1atm": {}}), ("portraits", {"砍1": 0}),
                           ("id", "../escape"), ("overlays", {"missing": []})):
            with self.subTest(key=key), self.assertRaises(ValueError):
                validate({**self.starter, key: value})

    def test_duplicate_keys(self):
        with self.assertRaisesRegex(ValueError, "Duplicate JSON key"):
            json.loads('{"k1": 1, "k1": 2}', object_pairs_hook=unique)
