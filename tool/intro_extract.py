#!/usr/bin/env python3
"""Extract the ink strokes from the mark animation clip into a path file.

The strokes are the user's own: the clip's ink is thresholded, thinned to a
one-pixel skeleton, walked into polylines and simplified. Nothing is redrawn.

    python3 tool/intro_extract.py <clip.mp4> <out.json> [t0,t1,...]

Each keyframe records, in the clip's own pixel space:
  strokes: [[x,y, x,y, ...], ...]   polylines in reading order
  width:   average ink width in px at that frame
"""
import json
import subprocess
import sys
import tempfile
import os

import numpy as np
from PIL import Image


def zhang_suen(img):
    I = img.astype(np.uint8).copy()
    changed = True
    while changed:
        changed = False
        for step in (0, 1):
            P = np.pad(I, 1)
            p2 = P[:-2, 1:-1]; p3 = P[:-2, 2:]; p4 = P[1:-1, 2:]; p5 = P[2:, 2:]
            p6 = P[2:, 1:-1]; p7 = P[2:, :-2]; p8 = P[1:-1, :-2]; p9 = P[:-2, :-2]
            B = p2 + p3 + p4 + p5 + p6 + p7 + p8 + p9
            seq = [p2, p3, p4, p5, p6, p7, p8, p9, p2]
            A = sum(((seq[i] == 0) & (seq[i + 1] == 1)).astype(np.uint8) for i in range(8))
            if step == 0:
                cond = (I == 1) & (B >= 2) & (B <= 6) & (A == 1) & ((p2 * p4 * p6) == 0) & ((p4 * p6 * p8) == 0)
            else:
                cond = (I == 1) & (B >= 2) & (B <= 6) & (A == 1) & ((p2 * p4 * p8) == 0) & ((p2 * p6 * p8) == 0)
            if cond.any():
                I[cond] = 0
                changed = True
    return I


NBRS = [(-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1)]


def trace(skel, min_len=6):
    """Walk a one-pixel skeleton into polylines."""
    pts = {(int(y), int(x)) for y, x in np.argwhere(skel)}
    used = set()
    lines = []

    def neighbours(p):
        return [(p[0] + dy, p[1] + dx) for dy, dx in NBRS if (p[0] + dy, p[1] + dx) in pts]

    def walk(start, prev=None):
        line = [start]
        used.add(start)
        cur = start
        came = prev
        while True:
            nxt = [n for n in neighbours(cur) if n != came and n not in used]
            if not nxt:
                break
            # prefer the neighbour that keeps the direction of travel
            if len(nxt) > 1 and len(line) >= 2:
                dy = line[-1][0] - line[-2][0]
                dx = line[-1][1] - line[-2][1]
                nxt.sort(key=lambda n: abs((n[0] - cur[0]) - dy) + abs((n[1] - cur[1]) - dx))
            came = cur
            cur = nxt[0]
            used.add(cur)
            line.append(cur)
            if len(neighbours(cur)) == 1:
                break
        return line

    # start from endpoints first so long strokes come out in one piece
    ends = [p for p in pts if len(neighbours(p)) == 1]
    for e in ends:
        if e in used:
            continue
        line = walk(e)
        if len(line) >= min_len:
            lines.append(line)
    for p in sorted(pts):
        if p in used:
            continue
        line = walk(p)
        if len(line) >= min_len:
            lines.append(line)
    return lines


def rdp(points, eps=1.1):
    if len(points) < 3:
        return points
    a = np.array(points[0], float)
    b = np.array(points[-1], float)
    ab = b - a
    n = np.linalg.norm(ab)
    if n == 0:
        d = [np.linalg.norm(np.array(p, float) - a) for p in points]
    else:
        d = [abs(np.cross(ab, np.array(p, float) - a)) / n for p in points]
    i = int(np.argmax(d))
    if d[i] > eps:
        left = rdp(points[: i + 1], eps)
        right = rdp(points[i:], eps)
        return left[:-1] + right
    return [points[0], points[-1]]


def frame_at(clip, t, out_png):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-ss", str(t), "-i", clip, "-frames:v", "1", "-y", out_png],
        check=True,
    )
    return Image.open(out_png).convert("L")


def main():
    clip = sys.argv[1]
    out = sys.argv[2]
    times = [float(x) for x in (sys.argv[3].split(",") if len(sys.argv) > 3 else
                                ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9.9"])]
    frames = []
    tmp = tempfile.mkdtemp()
    for i, t in enumerate(times):
        png = os.path.join(tmp, f"f{i}.png")
        im = frame_at(clip, t, png)
        a = np.array(im)
        mask = a < 110
        if not mask.any():
            frames.append({"t": t, "strokes": [], "width": 0})
            continue
        sk = zhang_suen(mask)
        lines = trace(sk)
        total = sum(len(l) for l in lines)
        width = float(mask.sum()) / max(total, 1)
        strokes = []
        for line in lines:
            simp = rdp([(int(x), int(y)) for y, x in line])
            flat = []
            for x, y in simp:
                flat += [x, y]
            if len(flat) >= 4:
                strokes.append(flat)
        strokes.sort(key=lambda s: (s[1], s[0]))
        frames.append({"t": t, "w": im.size[0], "h": im.size[1],
                       "width": round(width, 2), "strokes": strokes})
        print(f"t={t:>4}  strokes={len(strokes):>3}  points={sum(len(s)//2 for s in strokes):>5}  ink_width={width:.2f}", file=sys.stderr)
    json.dump({"frames": frames}, open(out, "w"), separators=(",", ":"))
    print(f"wrote {out} ({os.path.getsize(out)} bytes)", file=sys.stderr)


if __name__ == "__main__":
    main()
