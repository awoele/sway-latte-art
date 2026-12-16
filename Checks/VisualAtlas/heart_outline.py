"""Check a left-pointing white heart, or a pair of hearts, in a final replay frame."""
from itertools import groupby
from statistics import median

from PIL import Image


def check_heart_outline(path, pair=False):
    with Image.open(path) as frame:
        image = frame.convert("RGB").transpose(Image.Transpose.ROTATE_270)  # Inspect in the pourer's coordinate system.
    image.thumbnail((500, 500), Image.Resampling.LANCZOS)
    width, height = image.size
    pixels = image.load()
    radius = 0.315 * min(width, height)
    edges = []
    for y in range(height):
        # Sample only the liquid. The porcelain rim is also nearly white.
        row = [x for x in range(width)
               if (x - width / 2) ** 2 + (y - height / 2) ** 2 < radius ** 2
               and min(pixels[x, y]) > 185]
        edges.append((row[0], row[-1]) if row else None)
    shapes = [list(group) for filled, group in groupby(edges, key=bool) if filled]
    shapes = [shape for shape in shapes if len(shape) > 3]
    if len(shapes) != (2 if pair else 1):
        raise ValueError("Hearts must be separated by visible coffee")
    for shape in shapes:
        if len(shape) < height * (0.09 if pair else 0.18):
            raise ValueError("Missing full-size white heart")
        check_shoulders_and_tip(shape)


def check_shoulders_and_tip(edges):
    left, right = zip(*edges)
    span = max(right) - min(left)
    count = len(right)
    middle = range(round(count * 0.4), round(count * 0.6))
    notch = min(middle, key=right.__getitem__)
    shoulders = [max(right[:middle.start]), max(right[middle.stop:])]
    if min(shoulders) - right[notch] < span * 0.10:
        raise ValueError("Missing notch between the two shoulders")
    # A third plume appears as a local peak between two central valleys.
    for row in middle:
        left_valley = min(right[middle.start:row + 1])
        right_valley = min(right[row:middle.stop])
        if right[row] - max(left_valley, right_valley) > 0.065 * span:
            raise ValueError("Extra plume in the central notch")
    tip = min(middle, key=left.__getitem__)
    top_shoulder = median(left[:count // 4])
    lower_shoulder = median(left[-(count // 4):])
    if min(top_shoulder, lower_shoulder) - left[tip] < span * 0.18:
        raise ValueError("Missing leftward tip on the middle axis")
