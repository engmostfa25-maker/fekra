#!/usr/bin/env python3
"""Extract the mark animation from the clip as his own ink, ready for the app.

The drawing is kept as filled shapes, not as centre lines. A centre line loses
this drawing: the tie is hatched, the head is dozens of overlapping loops, the
collar is solid ink, so thinning gives beads and ladders instead of ink. Here
every outline is the edge of ink he actually put down, so the hatching, the
weight and the loop pile survive, and it scales to any screen.

    python3 tool/intro_extract.py <clip.mp4> <out.json> [t0,t1,...] [--eps 0.9]

Each keyframe: {"t": seconds, "w": px, "h": px, "polys": [[x,y, x,y, ...], ...]}
in the clip's own pixel space. Holes are separate polygons; fill with the
even-odd rule so the ring's hole stays a hole.
"""
import json
import os
import subprocess
import sys
import tempfile

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
from PIL import Image
from scipy import ndimage


_PAD = 3


def otsu(gray):
    hist, _ = np.histogram(gray, bins=256, range=(0, 256))
    total = hist.sum()
    sum_all = np.dot(np.arange(256), hist)
    sum_b = 0.0
    w_b = 0.0
    best, best_t = -1.0, 128
    for t in range(256):
        w_b += hist[t]
        if w_b == 0:
            continue
        w_f = total - w_b
        if w_f == 0:
            break
        sum_b += t * hist[t]
        m_b = sum_b / w_b
        m_f = (sum_all - sum_b) / w_f
        var = w_b * w_f * (m_b - m_f) ** 2
        if var > best:
            best, best_t = var, t
    return best_t


def rdp(points, eps):
    if len(points) < 3:
        return points
    a = np.array(points[0], float)
    b = np.array(points[-1], float)
    ab = b - a
    n = np.linalg.norm(ab)
    if n == 0:
        d = [float(np.linalg.norm(np.array(p, float) - a)) for p in points]
    else:
        d = [abs(float(np.cross(ab, np.array(p, float) - a))) / n for p in points]
    i = int(np.argmax(d))
    if d[i] > eps:
        return rdp(points[: i + 1], eps)[:-1] + rdp(points[i:], eps)
    return [points[0], points[-1]]


def ink_polys(gray, eps=0.9, min_area=12.0):
    """His ink as filled outlines, holes included."""
    thr = otsu(gray)
    mask = gray < thr
    # No morphological close: closing fused the dense loops of the head and
    # sealed the ring's hole, which turned his ring into a white disc and his
    # strokes into blobs. The ink is traced as it is.
    #
    # Pad with background before tracing: ink that runs off the frame (his feet
    # and arms do) then closes along the padding instead of across the drawing,
    # which is what painted white triangles over the figure.
    padded = np.zeros((mask.shape[0] + 2 * _PAD, mask.shape[1] + 2 * _PAD), bool)
    padded[_PAD:_PAD + mask.shape[0], _PAD:_PAD + mask.shape[1]] = mask
    fig = plt.figure()
    ax = fig.add_subplot(111)
    cs = ax.contour(padded.astype(float), levels=[0.5])
    segs = cs.allsegs[0]
    plt.close(fig)
    polys = []
    for s in segs:
        if len(s) < 3:
            continue
        x = s[:, 0]
        y = s[:, 1]
        area = abs(0.5 * (np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))))
        if area < min_area:
            continue
        closed = list(zip((x - _PAD).tolist() + (x[:1] - _PAD).tolist(),
                          (y - _PAD).tolist() + (y[:1] - _PAD).tolist()))
        simp = rdp(closed, eps)
        flat = []
        for px, py in simp:
            flat += [round(px, 1), round(py, 1)]
        if len(flat) >= 6:
            polys.append(flat)
    polys.sort(key=lambda p: (p[1], p[0]))
    return polys, thr


def frame_at(clip, t, out_png):
    subprocess.run(["ffmpeg", "-v", "error", "-ss", str(t), "-i", clip,
                    "-frames:v", "1", "-y", out_png], check=True)
    return Image.open(out_png).convert("L")


def main():
    clip = sys.argv[1]
    out = sys.argv[2]
    times = [float(x) for x in (sys.argv[3].split(",") if len(sys.argv) > 3 and not sys.argv[3].startswith("--")
                                else "0,1,2,3,4,5,6,7,8,9.9")]
    eps = 0.9
    if "--eps" in sys.argv:
        eps = float(sys.argv[sys.argv.index("--eps") + 1])
    tmp = tempfile.mkdtemp()
    frames = []
    total = 0
    for i, t in enumerate(times):
        im = frame_at(clip, t, os.path.join(tmp, f"f{i}.png"))
        polys, thr = ink_polys(np.array(im), eps=eps)
        pts = sum(len(p) // 2 for p in polys)
        total += pts
        frames.append({"t": t, "w": im.size[0], "h": im.size[1], "polys": polys})
        print(f"t={t:>4}  threshold={thr:>3}  polys={len(polys):>3}  points={pts:>5}", file=sys.stderr)
    json.dump({"frames": frames}, open(out, "w"), separators=(",", ":"))
    print(f"wrote {out}: {os.path.getsize(out)} bytes, {total} points, {len(frames)} frames", file=sys.stderr)


if __name__ == "__main__":
    main()
