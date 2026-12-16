"""Install original XCTest cup screenshots. Pass the xcresulttool export attachments folder."""
import argparse
import json
import shutil
from pathlib import Path

from PIL import Image

assets = Path(__file__).resolve().parents[2] / "Phone/Assets.xcassets"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("folder", type=Path)
parser.add_argument("--christmas", action="store_true", help="Import the Christmas collection capture only")
args = parser.parse_args()
folder = args.folder
catalog = json.loads((assets / "WorkCatalog.dataset/cup.json").read_text())
expected = {work["id"]: work["asset"] for work in catalog if not args.christmas or work.get("collection") == "christmas"}
test = "testCaptureChristmasWorks" if args.christmas else "testCaptureActualRecordedWorks"
shots = {}
for result in json.loads((folder / "manifest.json").read_text()):
    if result["testIdentifier"] != f"LearningTests/{test}()":
        continue
    for attachment in result["attachments"]:
        name = attachment["suggestedHumanReadableName"].partition("_")[0]
        key = name.removeprefix("Sway-work-")
        if key in expected and name.startswith("Sway-work-") and not attachment["isAssociatedWithFailure"]:
            source = folder / attachment["exportedFileName"]
            with Image.open(source) as image:
                if image.format != "PNG" or abs(image.width - image.height) > 3 or image.width < 750:
                    raise ValueError(f"Invalid cup screenshot: {source}")
            shots[key] = source
if shots.keys() != expected.keys():
    raise ValueError(f"Expected one completed cup per work; missing {expected.keys() - shots.keys()}")
for key, source in shots.items():
    shutil.copyfile(source, assets / (expected[key] + ".imageset") / "cup.png")
