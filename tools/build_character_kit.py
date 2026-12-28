"""Build redistributable archives with only the original starter and public tools."""

from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

from pack_character import pack

ROOT = Path(__file__).resolve().parents[1]
SKILL = ROOT / "skills/bvn-character"
FILES = (
    "SKILL.md", "agents/openai.yaml", "scripts/character.py",
    "assets/starter/fighter.json", "assets/starter/atlas.png", "assets/starter/v3.json",
    "references/catalog.json", "references/authoring.md", "references/recipes.md",
)


def build(out=ROOT / "dist"):
    out.mkdir(exist_ok=True)
    example = pack(SKILL / "assets/starter")
    if example != (ROOT / "examples/starbot.bvnchar").read_bytes():
        raise ValueError("Regenerate examples/starbot.bvnchar before distributing")
    for name, prefix in [("bvn-character", ""), ("bvn-mod-kit", "skills/")]:
        with ZipFile(out / f"{name}.zip", "w", compression=ZIP_DEFLATED) as archive:
            for path in FILES:
                archive.write(SKILL / path, f"{prefix}bvn-character/{path}")
            if prefix:
                archive.write(ROOT / "docs/CHARACTER_MODS.md", "docs/CHARACTER_MODS.md")
                archive.writestr("examples/starbot.bvnchar", example)


if __name__ == "__main__":
    build()
