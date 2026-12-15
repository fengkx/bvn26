"""Check the distributed kit against the actual loader fixtures and template."""

import copy
import json
from pathlib import Path
import sys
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
        for name, source in [("naiwa", ROOT / "godot/mods/naiwa"), ("starbot", SKILL / "assets/starter")]:
            with self.subTest(name=name):
                self.assertEqual(pack(source), (ROOT / f"examples/{name}.bvnchar").read_bytes())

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
