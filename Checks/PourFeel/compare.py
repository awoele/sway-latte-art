"""Compose synchronized 12 fps snapshots produced by Checks/PourFeel/main.swift."""
import csv
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageChops

source, destination = map(Path, sys.argv[1:])
modes = ("before", "angle", "still", "slow")
labels = ("上一版 · 固定方向", "连续调向", "定点落沫", "实时半速")
with (source / "before.csv").open() as f:
    reference = list(csv.DictReader(f))
tables = {}
for mode in modes:
    with (source / (mode + ".csv")).open() as f:
        tables[mode] = list(csv.DictReader(f))
    assert [r["frame"] for r in tables[mode]] == [r["frame"] for r in reference]

font_path = "/System/Library/Fonts/Hiragino Sans GB.ttc"
title_font = ImageFont.truetype(font_path, 22)
meta_font = ImageFont.truetype(font_path, 16)
frames = []
for n, row in enumerate(reference):
    index = int(row["frame"])
    canvas = Image.new("RGB", (632, 727), "#191f29")
    draw = ImageDraw.Draw(canvas)
    for j, mode in enumerate(modes):
        x, y = 10 + 316 * (j % 2), 8 + 347 * (j // 2)
        entry = tables[mode][n]
        file = f"{mode}-{index:04}.png"
        with Image.open(source / file) as shot:
            canvas.paste(shot.convert("RGB"), (x, y + 34))
            if mode == "before":
                with Image.open(source / file.replace("before", "default")) as same:
                    delta = ImageChops.difference(shot.convert("RGB"), same.convert("RGB"))
                    assert max(high for _, high in delta.getextrema()) <= 1
                    assert sum(sum(delta.histogram()[c*256+1:(c+1)*256]) for c in range(3)) <= 6
        draw.text((x + 5, y), labels[j], font=title_font, fill="#f6eddf")
        metric = f"{float(entry['ml']):.1f} mL"
        if mode == "angle":
            metric = f"{float(entry['angleDegrees']):.0f}°    " + metric
        draw.text((x + 295, y + 6), metric, anchor="rt", font=meta_font, fill="#ddd1bd")
    seconds = float(row["wallSeconds"])
    draw.line((14, 693, 618, 693), fill="#414852")
    draw.text((19, 699), "同一条大白心轨迹", font=meta_font, fill="#eee3d2")
    draw.text((612, 699), f"{seconds:.2f} s", font=meta_font, fill="#eee3d2", anchor="rt")
    frames.append(canvas)

# Shared palette keeps the crema and lettering stable through the whole comparison.
atlas = Image.new("RGB", (158 * 5, 182 * 4))
for j in range(20):
    atlas.paste(frames[round(j * (len(frames)-1)/19)].resize((158,182)), ((j%5)*158,(j//5)*182))
palette = atlas.quantize(colors=256)
frames = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
times = [round(float(r["wallSeconds"]) * 100) for r in reference]
delays = [10 * (b - a) for a, b in zip(times, times[1:])] + [1400]
frames[0].save(destination, save_all=True, append_images=frames[1:], duration=delays,
               loop=0, optimize=False, disposal=1)
with Image.open(destination) as gif:
    assert gif.n_frames == len(reference) and gif.info["loop"] == 0
    gif.seek(gif.n_frames-1)
    print(destination.name, gif.size, gif.n_frames, sum(delays), destination.stat().st_size)
