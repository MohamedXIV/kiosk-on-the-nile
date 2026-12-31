#!/usr/bin/env python3
"""
Top-Down Pixel-Art + Aseprite Animation + PBR-lite Map Builder for Tea Workbench.
1. Snaps generated pixel-art hero assets to crisp pixel grids (336x189 counter, 96x96 kettle, 64x64 cup).
2. Invokes Aseprite CLI (--batch --script tools/aseprite_tea_anim.lua) to author editable .aseprite files
   and export crisp animated pixel-art spritesheets (kettle, cup fill, flame ring, rising steam).
3. Generates exact 1:1 pixel-art Normal + Packed Mask (R=AO, G=Spec, B=Emissive) maps for relighting.
"""
import os
import subprocess
import numpy as np
from PIL import Image, ImageFilter

SRC_GEN = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
OUT_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/tea"
ASE_SRC = os.path.join(OUT_DIR, "src")
ASEPRITE_BIN = "/home/spark/.local/bin/aseprite"
LUA_SCRIPT = "/working_dir/c_b4e173c893db9b82/repo/tools/aseprite_tea_anim.lua"


def flood_remove_white(img: Image.Image, threshold: int = 236) -> Image.Image:
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape
    if np.mean(arr[:, :, 3] < 128) > 0.15:
        return rgba
    rgb = arr[:, :, :3].astype(np.int16)
    is_white = (rgb[:, :, 0] >= threshold) & (rgb[:, :, 1] >= threshold) & (rgb[:, :, 2] >= threshold)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_white[0, x]: stack.append((0, x))
        if is_white[h - 1, x]: stack.append((h - 1, x))
    for y in range(h):
        if is_white[y, 0]: stack.append((y, 0))
        if is_white[y, w - 1]: stack.append((y, w - 1))
    while stack:
        y, x = stack.pop()
        if y < 0 or y >= h or x < 0 or x >= w or visited[y, x] or not is_white[y, x]:
            continue
        visited[y, x] = True
        stack.extend([(y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)])
    arr[visited, 3] = 0
    return Image.fromarray(arr, mode="RGBA")


def pixel_snap(img: Image.Image, size: tuple[int, int], crisp_alpha: bool = True) -> Image.Image:
    # Box/Area downsample to true pixel grid, then harden alpha for crisp pixel art edges
    small = img.resize(size, Image.Resampling.BOX)
    if crisp_alpha:
        arr = np.array(small.convert("RGBA"), dtype=np.uint8)
        arr[:, :, 3] = np.where(arr[:, :, 3] >= 120, 255, 0).astype(np.uint8)
        return Image.fromarray(arr, mode="RGBA")
    return small.convert("RGBA")


def gen_pbr_maps(albedo_path: str, normal_path: str, mask_path: str, normal_strength: float, base_spec: float, emissive_spot=None) -> None:
    img = Image.open(albedo_path).convert("RGBA")
    arr = np.array(img, dtype=np.float32) / 255.0
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Gentle low-frequency form height (avoids embossing dark 1px pixel-art outlines)
    lum_u8 = np.clip(lum * 255.0, 0, 255).astype(np.uint8)
    blur_sm = np.array(Image.fromarray(lum_u8).filter(ImageFilter.GaussianBlur(radius=1.6)), dtype=np.float32) / 255.0
    blur_lg = np.array(Image.fromarray(lum_u8).filter(ImageFilter.GaussianBlur(radius=5.0)), dtype=np.float32) / 255.0
    height = 0.45 * blur_sm + 0.55 * blur_lg

    gy, gx = np.gradient(height)
    nx = -gx * normal_strength * 1.45
    ny = -gy * normal_strength * 1.45
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= norm; ny /= norm; nz /= norm

    normal_rgba = np.stack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip(a * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    Image.fromarray(normal_rgba, mode="RGBA").save(normal_path, optimize=True)

    cavity = np.clip((blur_lg - blur_sm) * 1.15, 0.0, 0.28)
    ao = np.clip(1.0 - cavity, 0.72, 1.0)
    is_brass = np.clip((r - b) * 2.2, 0.0, 1.0) * np.clip(lum * 1.3, 0.0, 1.0)
    is_glass = np.clip((b - r * 0.8) * 2.4 + lum * 0.5, 0.0, 1.0)
    spec = np.clip(base_spec * 0.5 + is_brass * 0.5 + is_glass * 0.3, 0.06, 1.0)

    h_px, w_px = lum.shape
    emissive = np.zeros_like(lum)
    if emissive_spot is not None:
        cx, cy, rx, ry = emissive_spot
        yy, xx = np.mgrid[0:h_px, 0:w_px]
        dx = (xx / float(w_px) - cx) / rx
        dy = (yy / float(h_px) - cy) / ry
        emissive = np.clip(np.exp(-(dx * dx + dy * dy) * 1.5), 0.0, 1.0)

    mask_rgba = np.stack([
        np.clip(ao * 255.0, 0, 255),
        np.clip(spec * 255.0, 0, 255),
        np.clip(emissive * 255.0, 0, 255),
        np.clip(a * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    Image.fromarray(mask_rgba, mode="RGBA").save(mask_path, optimize=True)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(ASE_SRC, exist_ok=True)

    # 1. Pixel-snap top-down counter (336x189), kettle (96x96), cup (64x64)
    counter = pixel_snap(Image.open(os.path.join(SRC_GEN, "watermarked_img_16485385983105547195.jpg")), (336, 189), crisp_alpha=False)
    counter_path = os.path.join(OUT_DIR, "tea_counter_albedo.png")
    counter.save(counter_path, optimize=True)

    kettle = pixel_snap(flood_remove_white(Image.open(os.path.join(SRC_GEN, "watermarked_img_2698635526729883746.png"))), (96, 96), crisp_alpha=True)
    kettle.save(os.path.join(ASE_SRC, "tea_kettle_base.png"), optimize=True)
    kettle.save(os.path.join(OUT_DIR, "tea_kettle_albedo.png"), optimize=True)

    cup = pixel_snap(flood_remove_white(Image.open(os.path.join(SRC_GEN, "watermarked_img_16200879499283441307.png"))), (64, 64), crisp_alpha=True)
    cup.save(os.path.join(ASE_SRC, "tea_cup_base.png"), optimize=True)
    cup.save(os.path.join(OUT_DIR, "tea_cup_albedo.png"), optimize=True)

    elec_counter = pixel_snap(Image.open(os.path.join(SRC_GEN, "watermarked_img_8892838066856160827.jpg")), (336, 189), crisp_alpha=False)
    elec_counter_path = os.path.join(OUT_DIR, "tea_electric_counter_albedo.png")
    elec_counter.save(elec_counter_path, optimize=True)

    elec_kettle = pixel_snap(flood_remove_white(Image.open(os.path.join(SRC_GEN, "watermarked_img_5411311090022989312.png"))), (96, 96), crisp_alpha=True)
    elec_kettle.save(os.path.join(ASE_SRC, "electric_kettle_base.png"), optimize=True)

    # 2. Run Aseprite CLI to author .aseprite sources + animated pixel-art spritesheets!
    cmd = [
        ASEPRITE_BIN, "-b",
        "--script-param", f"out_dir={OUT_DIR}",
        "--script-param", f"src_dir={ASE_SRC}",
        "--script", LUA_SCRIPT,
    ]
    print("Running Aseprite CLI:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    # 3. Generate exact 1:1 pixel-art Normal + Packed Mask maps for counter & animated sheets
    gen_pbr_maps(counter_path, os.path.join(OUT_DIR, "tea_counter_normal.png"), os.path.join(OUT_DIR, "tea_counter_mask.png"),
                 normal_strength=1.8, base_spec=0.22, emissive_spot=(0.185, 0.640, 0.065, 0.085))
    gen_pbr_maps(os.path.join(OUT_DIR, "tea_kettle_sheet.png"), os.path.join(OUT_DIR, "tea_kettle_sheet_normal.png"), os.path.join(OUT_DIR, "tea_kettle_sheet_mask.png"),
                 normal_strength=2.4, base_spec=0.78)
    gen_pbr_maps(os.path.join(OUT_DIR, "tea_cup_sheet.png"), os.path.join(OUT_DIR, "tea_cup_sheet_normal.png"), os.path.join(OUT_DIR, "tea_cup_sheet_mask.png"),
                 normal_strength=2.0, base_spec=0.82)
    # Keep single-frame normal/mask synced for backward compatibility
    gen_pbr_maps(os.path.join(OUT_DIR, "tea_kettle_albedo.png"), os.path.join(OUT_DIR, "tea_kettle_normal.png"), os.path.join(OUT_DIR, "tea_kettle_mask.png"),
                 normal_strength=2.4, base_spec=0.78)
    gen_pbr_maps(os.path.join(OUT_DIR, "tea_cup_albedo.png"), os.path.join(OUT_DIR, "tea_cup_normal.png"), os.path.join(OUT_DIR, "tea_cup_mask.png"),
                 normal_strength=2.0, base_spec=0.82)

    gen_pbr_maps(elec_counter_path, os.path.join(OUT_DIR, "tea_electric_counter_normal.png"), os.path.join(OUT_DIR, "tea_electric_counter_mask.png"),
                 normal_strength=1.7, base_spec=0.22, emissive_spot=None)
    gen_pbr_maps(os.path.join(OUT_DIR, "electric_kettle_sheet.png"), os.path.join(OUT_DIR, "electric_kettle_sheet_normal.png"), os.path.join(OUT_DIR, "electric_kettle_sheet_mask.png"),
                 normal_strength=2.2, base_spec=0.72)
    print("Aseprite pixel-art workbench build complete!")


if __name__ == "__main__":
    main()
