"""Check the distributed kit against the actual loader fixtures and template."""

import copy
from importlib.util import find_spec
import json
from pathlib import Path
import posixpath
import re
import struct
import subprocess
import sys
import tempfile
import unittest
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
SKILL = ROOT / "skills/bvn-character"
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(SKILL / "scripts"))
from build_character_kit import build
from character import CATALOG, describe_moves, starter, unique, validate
from export_character_catalog import RUNTIME, catalog
from pack_character import pack


class CharacterPackTests(unittest.TestCase):
    def setUp(self):
        self.starter = json.loads((SKILL / "assets/starter/fighter.json").read_text(encoding="utf8"))

    def test_catalog_matches_template(self):
        self.assertEqual(CATALOG, catalog())
        runtime = json.loads(RUNTIME.read_text(encoding="utf8"))
        self.assertEqual(runtime, {k: v for k, v in CATALOG.items() if k != "fields"})
        self.assertEqual(CATALOG["actions"]["砍1"]["hits"], [["k1", 4, 6]])

    def test_shared_key_and_exclusive_end(self):
        rows = describe_moves("k1")
        self.assertIn('["砍1", 4, 7]', rows)
        self.assertIn('["砍2", 4, 8]', rows)
        self.assertNotIn("砍3", rows)
        self.assertIn('["招2", 9, 46]', describe_moves("招2"))
        with self.assertRaisesRegex(ValueError, "Unknown action"):
            describe_moves("missing")

    def test_hit_windows_must_intersect_a_template_hit(self):
        data = starter("test.orbit", "Orbit", "v3")
        for window in (["招1", 11, 15], ["招2", 0, 9], ["招2", 46, 48]):
            with self.subTest(window=window), self.assertRaisesRegex(ValueError, "hits.zh2.window"):
                data["hits"]["zh2"]["window"] = window
                validate(data)
        for window in (["招2", 9, 10], ["招2", 45, 46]):
            data["hits"]["zh2"]["window"] = window
            validate(data)

    def test_starter_and_recipe(self):
        self.assertEqual(starter(self.starter["id"], self.starter["name"], "v2"), self.starter)
        data = starter("test.orbit", "Orbit", "v3")
        self.assertEqual(data["moves"]["招2"]["beam"]["hit"], "zh2")
        self.assertEqual(data["attacks"]["k1"], self.starter["attacks"]["k1"])
        recipe = (SKILL / "references/recipes.md").read_text(encoding="utf8")
        grab = json.loads(recipe.split("~~~json")[1].split("~~~")[0])
        for section in ("moves", "hits"):
            data[section].update(grab[section])
        validate(data)

    @unittest.skipUnless(find_spec("PIL"), "Standalone CLI requires Pillow")
    def test_extracted_archives_build_without_a_checkout(self):
        with tempfile.TemporaryDirectory() as folder:
            out = Path(folder)
            build(out)
            for name, prefix in (("bvn-character", ""), ("bvn-mod-kit", "skills")):
                dest = out / name
                with ZipFile(out / (name + ".zip")) as archive:
                    archive.extractall(dest)
                    for path in archive.namelist():
                        if path.endswith(".md"):
                            doc = archive.read(path).decode("utf8")
                            for link in re.findall(r"\]\(([^)#]+)\)", doc):
                                target = posixpath.normpath(posixpath.join(posixpath.dirname(path), link))
                                self.assertIn(target, archive.namelist(), path)
                skill = dest / prefix / "bvn-character"

                def run(*args):
                    return subprocess.check_output(
                        [sys.executable, "-E", "-X", "utf8", "scripts/character.py", *args],
                        cwd=skill, encoding="utf8")

                run("init", "../comet", "--format", "v3", "--id", "studio.comet", "--name", "彗星")
                self.assertIn('["招2", 9, 46]', run("moves", "zh2"))
                run("check", "../comet")
                run("pack", "../comet", "../comet.bvnchar")
                payload = (skill.parent / "comet.bvnchar").read_bytes()
                self.assertEqual(payload, pack(skill.parent / "comet"))
                end = 4 + struct.unpack_from("<I", payload)[0]
                self.assertEqual(json.loads(payload[4:end]), starter("studio.comet", "彗星", "v3"))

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
