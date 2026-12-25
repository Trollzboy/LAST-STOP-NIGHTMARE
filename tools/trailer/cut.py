"""
Puts the film together: pictures, black bars, sound.

    python cut.py main|short PICTURES SOUND.wav OUT.mp4 [--half]

--half makes a small draft, and shows a shot that is not drawn yet with the nearest picture there is.
"""

import argparse
import glob
import os
import subprocess
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import edit  # noqa: E402
import shots  # noqa: E402
import title  # noqa: E402

W, H = 1920, 1080


def picture(job):
    row, i, folder, isDraft = job
    t, seconds = (i + 0.5) / shots.FPS, row["frames"] / shots.FPS
    if row["what"] in shots.SHOTS:
        path = os.path.join(folder, f"{row['what']}_{row['first'] + i:04d}.png")
        if isDraft and not os.path.exists(path):
            there = glob.glob(os.path.join(folder, row["what"] + "_????.png"))
            path = min(there, key=lambda p: abs(int(p[-8:-4]) - row["first"] - i)) if there else None
        c = np.zeros((H, W, 3), np.float32)
        if path:
            im = Image.open(path).convert("RGB")
            if im.size != (W, 804):
                im = im.resize((W, 804), Image.BICUBIC)
            c[138 : 138 + 804] = np.asarray(im, np.float32) / 255
        light = 1.0
        if row.get("fade"):
            light *= title.ease(t, 0, row["fade"])
        if row.get("out"):
            light *= 1 - title.ease(t, seconds - row["out"], seconds)
        c *= light
    else:
        c = title.draw(row, i, shots.FPS)
    noise = np.random.default_rng(i + row["at"]).random(c.shape, np.float32) - 0.5  # so that dark slopes show no steps
    c = (np.clip(c * 255 + noise * (c > 0), 0, 255) + 0.5).astype(np.uint8)
    if isDraft:
        c = c[::2, ::2]
    return c.tobytes()


def main():
    p = argparse.ArgumentParser()
    p.add_argument("cut")
    p.add_argument("pictures")
    p.add_argument("sound")
    p.add_argument("out")
    p.add_argument("--half", action="store_true")
    p.add_argument("--jobs", type=int, default=4)
    o = p.parse_args()
    rows = edit.rows(o.cut)
    jobs = [(row, i, o.pictures, o.half) for row in rows for i in range(row["frames"])]
    size = f"{W // 2}x{H // 2}" if o.half else f"{W}x{H}"
    command = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", size, "-r", str(shots.FPS), "-i", "-"]
    command += ["-i", o.sound, "-map", "0:v", "-map", "1:a", "-vf", "scale=out_color_matrix=bt709:out_range=tv,format=yuv420p"]
    command += ["-c:v", "libx264", "-preset", "veryfast" if o.half else "slow", "-crf", "23" if o.half else "18", "-tune", "grain" if not o.half else "film", "-maxrate", "12M", "-bufsize", "24M"]
    command += ["-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", "-t", str(len(jobs) / shots.FPS), o.out]
    run = subprocess.Popen(command, stdin=subprocess.PIPE)
    with Pool(o.jobs) as pool:
        for data in pool.imap(picture, jobs, chunksize=4):
            run.stdin.write(data)
    run.stdin.close()
    assert run.wait() == 0
    print(o.out, len(jobs), "frames", len(jobs) / shots.FPS, "s")


if __name__ == "__main__":
    main()
