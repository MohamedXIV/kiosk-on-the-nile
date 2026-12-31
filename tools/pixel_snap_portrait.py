#!/usr/bin/env python3
"""Snap a generated 96x128 painterly portrait to its true integer pixel grid,
strip the flat dark background to 1-bit alpha, quantize to a clean indexed
palette, and export .aseprite + 1x PNG via Aseprite CLI (if available).
"""

import argparse
from collections import deque
import os
import shutil
import subprocess
import tempfile
import numpy as np
from PIL import Image


def detect_grid(arr: np.ndarray, min_px: float = 5.0, max_px: float = 16.0) -> tuple[int, int]:
    h, w, _ = arr.shape
    gx = np.abs(np.diff(arr, axis=1)).mean(axis=(0, 2))
    gy = np.abs(np.diff(arr, axis=0)).mean(axis=(1, 2))
    fx = np.abs(np.fft.rfft(gx - gx.mean()))
    fy = np.abs(np.fft.rfft(gy - gy.mean()))
    freqs_x = np.fft.rfftfreq(len(gx))
    freqs_y = np.fft.rfftfreq(len(gy))

    valid_x = [i for i in range(1, len(freqs_x)) if min_px <= 1.0 / freqs_x[i] <= max_px]
    valid_y = [i for i in range(1, len(freqs_y)) if min_px <= 1.0 / freqs_y[i] <= max_px]
    bx = max(valid_x, key=lambda i: fx[i])
    by = max(valid_y, key=lambda i: fy[i])
    return int(round(w * freqs_x[bx])), int(round(h * freqs_y[by]))


def snap_and_clean(src_path: str, n_colors: int = 26, bg_tolerance: int = 18, pad: int = 3) -> Image.Image:
    img = Image.open(src_path).convert("RGB")
    arr = np.array(img, dtype=np.float32)
    h, w, _ = arr.shape
    nw, nh = detect_grid(arr)

    sx, sy = w / nw, h / nh
    grid = np.zeros((nh, nw, 3), dtype=np.uint8)
    for y in range(nh):
        y0 = int(round((y + 0.25) * sy))
        y1 = max(y0 + 1, int(round((y + 0.75) * sy)))
        for x in range(nw):
            x0 = int(round((x + 0.25) * sx))
            x1 = max(x0 + 1, int(round((x + 0.75) * sx)))
            grid[y, x] = np.median(arr[y0:y1, x0:x1].reshape(-1, 3), axis=0).astype(np.uint8)

    bg_ref = np.median(np.vstack([grid[0, :10], grid[0, -10:], grid[:10, 0]]), axis=0).astype(np.int32)
    visited = np.zeros((nh, nw), dtype=bool)
    bg = np.zeros((nh, nw), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for y in (0, nh - 1):
        for x in range(nw):
            q.append((y, x))
            visited[y, x] = True
    for x in (0, nw - 1):
        for y in range(nh):
            if not visited[y, x]:
                q.append((y, x))
                visited[y, x] = True

    while q:
        cy, cx = q.popleft()
        if np.abs(grid[cy, cx].astype(np.int32) - bg_ref).max() <= bg_tolerance:
            bg[cy, cx] = True
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < nh and 0 <= nx < nw and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))

    fg_pixels = grid[~bg]
    tmp = Image.fromarray(fg_pixels.reshape(1, -1, 3), mode="RGB")
    pal_img = tmp.quantize(colors=n_colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(pal_img.getpalette()[: n_colors * 3], dtype=np.int32).reshape(-1, 3)

    out = np.zeros((nh, nw, 4), dtype=np.uint8)
    fg_coords = np.argwhere(~bg)
    fg_rgb = fg_pixels.astype(np.int32)
    dists = np.sum((fg_rgb[:, None, :] - pal[None, :, :]) ** 2, axis=2)
    mapped = pal[np.argmin(dists, axis=1)].astype(np.uint8)
    for idx, (y, x) in enumerate(fg_coords):
        out[y, x, :3] = mapped[idx]
        out[y, x, 3] = 255

    spr = Image.fromarray(out, mode="RGBA")
    bbox = spr.getbbox()
    if bbox is None:
        return spr
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(nw, bbox[2] + pad)
    y1 = bbox[3]  # flush bottom for dialogue/menu anchoring
    return spr.crop((x0, y0, x1, y1))


def export_aseprite(clean_png: str, out_ase: str, out_1x_png: str, layer_name: str) -> bool:
    ase_bin = shutil.which("aseprite")
    if not ase_bin:
        return False
    lua = f"""
local spr = app.open({clean_png!r})
if not spr then error("Failed to open source PNG") end
spr.layers[1].name = {layer_name!r}
app.command.ChangePixelFormat{{
  format = "indexed",
  dithering = "none",
  rgbmap = "octree",
  fitCriteria = "rgb"
}}
spr:saveAs({out_ase!r})
"""
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as tf:
        tf.write(lua)
        lua_path = tf.name
    try:
        subprocess.run([ase_bin, "-b", "--script", lua_path], check=True)
        subprocess.run([ase_bin, "-b", out_ase, "--save-as", out_1x_png], check=True)
    finally:
        os.unlink(lua_path)
    return True


def main() -> None:
    parser = argparse.ArgumentParser(description="Snap a 96x128 portrait to true pixel grid and export Aseprite.")
    parser.add_argument("input_image", help="Path to generated raw portrait image")
    parser.add_argument("output_dir", help="Directory to write exported files")
    parser.add_argument("character_id", help="Character id (e.g. amgad, nour, dina)")
    parser.add_argument("--colors", type=int, default=26, help="Indexed palette size (default: 26)")
    parser.add_argument("--bg-tolerance", type=int, default=18, help="Background flood-fill RGB tolerance")
    args = parser.parse_args()

    os.makedirs(args.output_dir, exist_ok=True)
    spr = snap_and_clean(args.input_image, n_colors=args.colors, bg_tolerance=args.bg_tolerance)
    out_1x = os.path.join(args.output_dir, f"{args.character_id}_wadjet_avatar_1x.png")
    out_ase = os.path.join(args.output_dir, f"{args.character_id}_wadjet_avatar.aseprite")
    spr.save(out_1x)

    layer_name = f"{args.character_id.capitalize()}_Wadjet_{spr.width}x{spr.height}"
    exported = export_aseprite(out_1x, out_ase, out_1x, layer_name)
    print(f"Saved {out_1x} ({spr.width}x{spr.height}); aseprite_exported={exported}")


if __name__ == "__main__":
    main()
