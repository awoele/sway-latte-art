"""Compare gallery covers against the native final frames exported by Checks/RecordedPractice."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageStat


def normalized_image(path):
    with Image.open(path) as image:
        image = image.convert("RGB")
        # A UIKit navigation bar can clip the bottom two device pixels of the square view.
        side = max(image.size)
        if side - min(image.size) > 3:
            raise ValueError(f"{path}: expected a square replay surface")
        square = Image.new("RGB", (side, side), image.getpixel((0, 0)))
        square.paste(image, (0, 0))
        return square.resize((480, 480), Image.Resampling.LANCZOS)


def milk_mask(image, liquid):
    red, green, blue = image.split()
    minimum = ImageChops.darker(ImageChops.darker(red, green), blue)
    return ImageChops.multiply(minimum.point(lambda value: 255 if value > 185 else 0), liquid)


def verify(directory):
    assets = Path(__file__).resolve().parents[2] / "Phone/Assets.xcassets"
    works = json.loads((assets / "WorkCatalog.dataset/cup.json").read_text())
    # Native checks also export the four teaching editions. Never compare one
    # against its historical atlas cover: they intentionally use different pours.
    for key in ("heart", "duotulip", "tulip", "quadtulip"):
        works.append({"id": "Practice_" + key, "asset": "PracticeWork_" + key})
    liquid = Image.new("L", (480, 480))
    # The full replay liquid radius is 0.388 times the 0.84 stage scale.
    ImageDraw.Draw(liquid).ellipse((88, 88, 392, 392), fill=255)
    for work in works:
        cover = normalized_image(assets / (work["asset"] + ".imageset") / "cup.png")
        replay = normalized_image(directory / (work["id"] + ".png"))
        for image in (cover, replay):
            gray = image.convert("L")
            right = ImageStat.Stat(gray.crop((440, 238, 444, 242))).mean[0]
            bottom = ImageStat.Stat(gray.crop((238, 440, 242, 444))).mean[0]
            if right < 150 or bottom > 80:
                raise ValueError(f"{work['id']}: expected the handle at three o’clock")
        a, b = milk_mask(cover, liquid), milk_mask(replay, liquid)
        intersect = ImageChops.darker(a, b).histogram()[255]
        union = ImageChops.lighter(a, b).histogram()[255]
        # Check the handle and framing too. Antialiasing differs between iOS and macOS.
        error = sum(ImageStat.Stat(ImageChops.difference(cover, replay)).mean) / 3
        if union == 0 or intersect / union < 0.92 or error > 2.5:
            raise ValueError(f"{work['id']}: gallery cover differs from its replay")
        print(f"{work['id']}: mask overlap {intersect / union:.3f}, RGB error {error:.2f}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    verify(parser.parse_args().frames)
