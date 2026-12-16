#!/usr/bin/env python3
"""Read-only reference-flight checks. Run from the project root:

    python3 Checks/verify_reference_flights.py

Requires Pillow (python3 -m pip install Pillow). No image or report is written.
Sheets are 4x4, row-major, with sixteen 400x400 frames. Image comparisons
use downsampled RGB MAE, avoiding false differences from JPEG compression.
Placeholder checks are numerical guards (blank/low-detail/missing milk), not
semantic recognition: screenshots still need human review for artistic quality.
"""

import argparse
import itertools
import sys
from pathlib import Path

try:
    from PIL import Image, ImageChops, ImageStat
except ImportError:
    print("ERROR: Pillow is required; run: python3 -m pip install Pillow", file=sys.stderr)
    raise SystemExit(2)


EXPECTED_ASSETS = {
    "RefHearts", "RefLeaf", "RefPhoenix", "RefRippleTulip",
    "RefSwan", "RefTulip", "RefWheat", "RefWhiteHeart",
}
THUMB_SIZE = (96, 96)
ADJACENT_MAE_MIN = 1.5  # RGB units out of 255, after downsampling.
FIRST_LAST_MAE_MIN = 5.0
FINAL_MAE_MAX = 12.0
DISTINCT_FINAL_MAE_MIN = 3.0


def thumb(image):
    return image.convert("RGB").resize(THUMB_SIZE, Image.Resampling.LANCZOS)


def center(image):
    width, height = image.size
    return image.crop((int(width * 0.18), int(height * 0.18),
                       int(width * 0.82), int(height * 0.82)))


def mae(a, b):
    return sum(ImageStat.Stat(ImageChops.difference(a, b)).mean) / 3.0


def placeholder_reasons(image, completed=False):
    """Allow a plain coffee opening, but reject flat/empty tiles and blank finals."""
    sample = thumb(image)
    stats = ImageStat.Stat(sample)
    reasons = []
    if max(stats.stddev) < 8.0:
        reasons.append("flat/low-contrast image")
    if sample.convert("L").entropy() < 2.5:
        reasons.append("very low image detail")
    if len(sample.getcolors(THUMB_SIZE[0] * THUMB_SIZE[1]) or []) < 32:
        reasons.append("too few colors (possible placeholder)")
    if completed:
        core = thumb(center(image))
        pixels = list(core.getdata())
        milk = sum(1 for r, g, b in pixels if min(r, g, b) >= 150 and max(r, g, b) - min(r, g, b) < 75)
        coffee = sum(1 for r, g, b in pixels if r > g + 8 and g > b + 5)
        if milk / len(pixels) < 0.02:
            reasons.append("completed cup lacks a visible milk pattern")
        if coffee / len(pixels) < 0.05:
            reasons.append("completed cup lacks a visible coffee background")
        if max(ImageStat.Stat(core).stddev) < 12.0:
            reasons.append("completed cup center is nearly uniform")
    return reasons


def load_jpg(file, size, errors):
    if not file.is_file():
        errors.append(f"Missing JPG: {file}")
        return None
    try:
        with Image.open(file) as source:
            if source.format != "JPEG":
                errors.append(f"{file.name}: not actual JPEG data ({source.format})")
            if source.size != size:
                errors.append(f"{file.name}: expected {size}, found {source.size}")
                return None
            source.load()  # Validate compressed data, not merely the file header.
            return source.convert("RGB")
    except (OSError, ValueError) as exc:
        errors.append(f"Cannot decode {file}: {exc}")
        return None


def verify(assets):
    errors = []
    summaries = []
    if not assets.is_dir():
        return [f"Assets directory does not exist: {assets}"], summaries
    final_dirs = sorted(folder for folder in assets.glob("Ref*.imageset")
                        if not folder.stem.endswith("Steps"))
    names = [folder.stem for folder in final_dirs]
    if len(names) != 8:
        errors.append(f"Expected exactly 8 Ref final image sets, found {len(names)}: {names}")
    for missing in sorted(EXPECTED_ASSETS - set(names)):
        errors.append(f"Missing required final image set: {missing}")
    for unexpected in sorted(set(names) - EXPECTED_ASSETS):
        errors.append(f"Unexpected final image set: {unexpected}")
    sheet_names = {folder.stem for folder in assets.glob("Ref*Steps.imageset")}
    expected_sheets = {name + "Steps" for name in names}
    for orphan in sorted(sheet_names - expected_sheets):
        errors.append(f"Orphan steps image set: {orphan}")

    finals = {}
    last_frames = {}
    for folder in final_dirs:
        name = folder.stem
        final = load_jpg(folder / f"{name}.jpg", (900, 900), errors)
        sheet_name = name + "Steps"
        sheet = load_jpg(assets / f"{sheet_name}.imageset" / f"{sheet_name}.jpg", (1600, 1600), errors)
        if final is not None:
            for reason in placeholder_reasons(final, completed=True):
                errors.append(f"{name} final: {reason}")
            finals[name] = thumb(center(final))
        if sheet is None:
            continue

        frames = [sheet.crop((column * 400, row * 400,
                              (column + 1) * 400, (row + 1) * 400))
                  for row in range(4) for column in range(4)]
        if len(frames) != 16 or any(frame.size != (400, 400) for frame in frames):
            errors.append(f"{sheet_name}: must contain 16 complete 400x400 cells")
            continue
        for number, frame in enumerate(frames, 1):
            for reason in placeholder_reasons(frame, completed=(number == 16)):
                errors.append(f"{sheet_name} frame {number}: {reason}")

        samples = [thumb(center(frame)) for frame in frames]
        first_last = mae(samples[0], samples[-1])
        if first_last <= FIRST_LAST_MAE_MIN:
            errors.append(f"{name}: first/last frames too similar (MAE {first_last:.2f})")
        differences = [mae(a, b) for a, b in zip(samples, samples[1:])]
        changed = sum(value > ADJACENT_MAE_MIN for value in differences)
        if changed < 8:  # A strict majority of the 15 transitions.
            errors.append(f"{name}: only {changed}/15 adjacent transitions differ meaningfully; need >=8")
        last_frames[name] = samples[-1]
        final_distance = None
        if name in finals:
            distances = [mae(sample, finals[name]) for sample in samples]
            final_distance = distances[-1]
            if final_distance > FINAL_MAE_MAX:
                errors.append(f"{name}: last frame not close to final JPG (MAE {final_distance:.2f}, max {FINAL_MAE_MAX})")
            if final_distance > min(distances) + 2.0:
                errors.append(f"{name}: an earlier frame matches final JPG materially better than frame 16")
        summaries.append(f"{name}: 900x900 final; 1600x1600 sheet; 16 cells; "
                         f"first/last MAE={first_last:.2f}; changed={changed}/15; "
                         f"last/final MAE={final_distance:.2f}" if final_distance is not None else
                         f"{name}: incomplete final pair; changed={changed}/15")

    # Compare all 28 pairs, in both the full-size deliverables and sheet endings.
    # Center comparisons avoid cup rims/background masking duplicated artwork.
    for collection, label in ((finals, "final JPGs"), (last_frames, "sheet end frames")):
        for (name_a, image_a), (name_b, image_b) in itertools.combinations(collection.items(), 2):
            distance = mae(image_a, image_b)
            if distance <= DISTINCT_FINAL_MAE_MIN:
                errors.append(f"{label}: {name_a} and {name_b} not distinct (MAE {distance:.2f})")
    return errors, summaries


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--assets", type=Path,
                        default=Path(__file__).resolve().parent.parent / "Phone" / "Assets.xcassets",
                        help="Asset catalog path (default: this project's Phone/Assets.xcassets)")
    args = parser.parse_args()
    errors, summaries = verify(args.assets)
    for summary in summaries:
        print(summary)
    if errors:
        for error in errors:
            print(f"FAIL: {error}", file=sys.stderr)
        print(f"FAIL: {len(errors)} check(s)", file=sys.stderr)
        return 1
    print("PASS: 8 distinct final JPGs and matching 16-frame reference sheets")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
