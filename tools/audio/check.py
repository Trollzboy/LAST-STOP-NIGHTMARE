"""Measures the finished files in assets/audio: python check.py [--pictures FOLDER]

It decodes every file and fails when a loop has a seam, when something is too loud or clips, when a file is not
what levels.json says, or when the versions of one sound are too alike or differ too much in loudness.
"""
import functools
import json
import os
import re
import sys

import numpy as np

from lib import HERE, SR, band, decode, loudness, sharpness

FOLDER = os.path.join(HERE, "..", "..", "assets", "audio")


@functools.cache
def load(name):
    return decode(os.path.join(FOLDER, name + ".ogg"))


def part(level):
    """One sound out of a longer file."""
    whole, at = load(level["file"]), round(level["from"] * SR)
    return whole[:, at : at + round(level["seconds"] * SR)]


def seam(x):
    """How much the join of a loop stands out from the rest of it: 1 is the largest step found elsewhere."""
    worst = 0
    for one in x:
        joined = np.concatenate([one[-4096:], one[:4096]])
        for low in (None, 3000):  # a click is most easily heard in the high tones
            whole = band(one, low, None) if low else one
            part = band(joined, low, None) if low else joined
            usual = np.quantile(np.abs(np.diff(whole[4096:-4096])), 0.9999)
            worst = max(worst, np.abs(np.diff(part))[4096 - 24 : 4096 + 24].max() / usual)
    return worst


def main():
    levels = json.load(open(os.path.join(FOLDER, "levels.json")))
    files = {f[:-4] for f in os.listdir(FOLDER) if f.endswith(".ogg")}
    wrong = [f"{name}: no file" for name, level in levels.items() if level.get("file", name) not in files]
    wrong += [f"{name}: not in levels.json" for name in files if name not in levels]
    size, sounds = 0, {}
    for name, level in levels.items():
        x = part(level) if "file" in level else load(name)
        sounds[name] = x
        size += 0 if "file" in level else os.path.getsize(os.path.join(FOLDER, name + ".ogg"))
        seconds, peak = x.shape[1] / SR, 20 * np.log10(np.abs(x).max())
        loud = loudness(x) if level["loop"] else loudness(x, 0.2)
        note = ""
        # What is left of it on the speaker of a phone, which plays next to nothing below 300 Hz.
        small = band(x, 300, None, 4)
        phone = (loudness(small) if level["loop"] else loudness(small, 0.2)) - loud
        # The encoder may round a short sound up a little. A loop has to be exact.
        if abs(seconds - level["seconds"]) > (0.0005 if level["loop"] else 0.03):
            wrong.append(f"{name}: {seconds:.3f} seconds long, not {level['seconds']}")
        if peak > -0.3:
            wrong.append(f"{name}: peak {peak:.1f} dB")
        if abs(loud - level["loudness"]) > 0.7:
            wrong.append(f"{name}: loudness {loud:.1f}, not {level['loudness']}")
        if abs(x.mean()) > 0.01:
            wrong.append(f"{name}: not centred")
        if level["loop"]:
            s = seam(x)
            note = f"seam {s:.2f}"
            if s > 1.2:
                wrong.append(f"{name}: the join can be heard ({s:.2f})")
        else:
            start, end = np.abs(x[:, :8]).max(), np.abs(x[:, -8:]).max()
            note = f"first {start:.3f} last {end:.3f}"
            if start > 0.12 or end > 0.01:
                wrong.append(f"{name}: starts or ends with a click ({start:.3f}, {end:.3f})")
        print(f"{name:14s} {seconds:6.2f} s  {loud:6.1f} LUFS  peak {peak:5.1f}  on a phone {phone:5.1f}  {note}")

    families = {}
    for name in levels:
        if re.search(r"\d$", name):
            families.setdefault(name[:-1], []).append(name)
    for family, names in families.items():
        if family.startswith("Step"):  # heard all night: one that clicks more than the others would be noticed
            sharp = [sharpness(sounds[name][0]) for name in names]
            if max(sharp) > -30 and max(sharp) - min(sharp) > 2:
                wrong.append(f"{family}: not equally sharp ({', '.join(f'{s:.1f}' for s in sharp)})")
        for i, a in enumerate(names):
            for b in names[i + 1 :]:
                n = min(sounds[a].shape[1], sounds[b].shape[1])
                x, y = sounds[a][0][:n], sounds[b][0][:n]
                full = np.fft.irfft(np.fft.rfft(x, 2 * n) * np.conj(np.fft.rfft(y, 2 * n)))
                alike = np.abs(full).max() / np.sqrt((x**2).sum() * (y**2).sum())
                if alike > 0.9:
                    wrong.append(f"{a} and {b} are nearly the same ({alike:.2f})")
    print(f"\n{len(levels)} sounds, {size / 1e6:.1f} MB")
    for line in wrong:
        print("WRONG", line)
    if "--pictures" in sys.argv:
        pictures(sounds, levels, sys.argv[sys.argv.index("--pictures") + 1])
    sys.exit(1 if wrong else 0)


def pictures(sounds, levels, folder):
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    names = sorted(levels, key=lambda n: (not levels[n]["loop"], n))
    for page in range(0, len(names), 20):
        fig, axes = plt.subplots(4, 5, figsize=(20, 12))
        for ax in axes.flat:
            ax.axis("off")
        for ax, name in zip(axes.flat, names[page : page + 20]):
            ax.axis("on")
            x = sounds[name].mean(axis=0)
            ax.specgram(x + 1e-9, NFFT=2048 if len(x) > 40000 else 512, Fs=SR, noverlap=256, vmin=-140, vmax=-40, cmap="magma")
            ax.set_yscale("symlog", linthresh=200)
            ax.set_ylim(30, 16000)
            ax.set_title(f"{name}  {len(x) / SR:.2f} s", fontsize=10)
        fig.tight_layout()
        fig.savefig(os.path.join(folder, f"sounds-{page // 20 + 1}.png"), dpi=70)
        plt.close(fig)


if __name__ == "__main__":
    main()
