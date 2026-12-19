"""Detect missing translations in the checked-in app catalogs."""
import json
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "GettingBetter"
catalog = json.loads((root/"Localizable.xcstrings").read_text())["strings"]
for item in [*catalog.values(), *json.loads((root/"InfoPlist.xcstrings").read_text())["strings"].values()]:
    for lang in ("en","es"):
        assert item["localizations"][lang]["stringUnit"]["value"]
for file in root.rglob("*.swift"):
    for key in re.findall(r'(?:\bL\(|title:|intro:|phone\()\s*"([^"]+)"',file.read_text()):
        assert key in catalog, (file.name,key)
print(f"English and Spanish catalog check passed for {len(catalog)} app keys")
