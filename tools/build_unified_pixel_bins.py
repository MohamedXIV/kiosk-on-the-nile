#!/usr/bin/env python3
"""
Replaces ALL procedural PIL bins in ingredient_bins_sheet.png (karkadeh, milk, spice,
oil, onion, pepper, beans) with 100% genuine 16-bit top-down pixel art cropped cleanly
from the unified 2x2 sheets, AND extracts pan_food_mix.png for PanWorkspaceArt.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from build_tea_aseprite_sprites import flood_remove_white, pixel_snap, gen_pbr_maps

SRC_GEN = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
SHARED_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/shared"
GAS_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/gas_burner"
BIN_SIZE = 48


def extract_quadrant_bin(grid_img: Image.Image, qx: int, qy: int) -> Image.Image:
    w, h = grid_img.size
    hw, hh = w // 2, h // 2
    quad = grid_img.crop((qx * hw, qy * hh, (qx + 1) * hw, (qy + 1) * hh))
    clean = flood_remove_white(quad, threshold=236)
    bbox = clean.getbbox()
    if bbox:
        clean = clean.crop(bbox)
    snapped = pixel_snap(clean, (44, 44), crisp_alpha=True)
    out = Image.new("RGBA", (BIN_SIZE, BIN_SIZE), (0, 0, 0, 0))
    out.paste(snapped, (2, 2), snapped)
    return out


def extract_pan_food_disk(grid_b: Image.Image) -> Image.Image:
    w, h = grid_b.size
    hw, hh = w // 2, h // 2
    quad = grid_b.crop((hw, hh, w, h))
    clean = flood_remove_white(quad, threshold=236)
    bbox = clean.getbbox()
    if bbox:
        clean = clean.crop(bbox)
    # Trim the outer dark pan rim (keep inner 80% food cluster as crisp circular sprite)
    cw, ch = clean.size
    margin_x, margin_y = int(cw * 0.11), int(ch * 0.11)
    inner = clean.crop((margin_x, margin_y, cw - margin_x, ch - margin_y))
    snapped = pixel_snap(inner, (64, 64), crisp_alpha=False)
    # Circular pixel mask so it nests cleanly inside the cast-iron skillet bowl
    mask = Image.new("L", (64, 64), 0)
    ImageDraw.Draw(mask).ellipse([3, 3, 60, 60], fill=255)
    arr = np.array(snapped, dtype=np.uint8)
    m_arr = np.array(mask, dtype=np.uint8)
    arr[:, :, 3] = np.minimum(arr[:, :, 3], m_arr)
    return Image.fromarray(arr, mode="RGBA")


def main() -> None:
    grid_a = Image.open(os.path.join(SRC_GEN, "watermarked_img_13742008406778716630.jpg")).convert("RGBA")
    grid_b = Image.open(os.path.join(SRC_GEN, "watermarked_img_14259473139923272913.jpg")).convert("RGBA")

    # Keep frames 0..4 (empty, tea, sugar, mint, lemon — already 100% genuine pixel art!)
    sheet_path = os.path.join(SHARED_DIR, "ingredient_bins_sheet.png")
    orig_sheet = Image.open(sheet_path).convert("RGBA")
    frames = [orig_sheet.crop((i * BIN_SIZE, 0, (i + 1) * BIN_SIZE, BIN_SIZE)) for i in range(5)]

    # Replace frames 5..11 with 100% genuine pixel art!
    # 5=karkadeh (B top-right), 6=milk (B bottom-left), 7=spice (B top-left)
    frames.append(extract_quadrant_bin(grid_b, 1, 0)) # 5: karkadeh
    frames.append(extract_quadrant_bin(grid_b, 0, 1)) # 6: milk
    frames.append(extract_quadrant_bin(grid_b, 0, 0)) # 7: spice
    # 8=oil (A top-left), 9=onion (A top-right), 10=pepper (A bottom-left), 11=beans (A bottom-right)
    frames.append(extract_quadrant_bin(grid_a, 0, 0)) # 8: oil
    frames.append(extract_quadrant_bin(grid_a, 1, 0)) # 9: onion
    frames.append(extract_quadrant_bin(grid_a, 0, 1)) # 10: pepper
    frames.append(extract_quadrant_bin(grid_a, 1, 1)) # 11: beans

    new_sheet = Image.new("RGBA", (BIN_SIZE * len(frames), BIN_SIZE), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        new_sheet.paste(fr, (i * BIN_SIZE, 0), fr)
    new_sheet.save(sheet_path, optimize=True)
    gen_pbr_maps(
        sheet_path,
        os.path.join(SHARED_DIR, "ingredient_bins_sheet_normal.png"),
        os.path.join(SHARED_DIR, "ingredient_bins_sheet_mask.png"),
        normal_strength=0.85,
        base_spec=0.14,
        emissive_spot=None,
    )

    # Save crisp 64x64 pixel-art pan food cluster + gentle PBR maps
    food_disk = extract_pan_food_disk(grid_b)
    food_path = os.path.join(GAS_DIR, "pan_food_mix.png")
    food_disk.save(food_path, optimize=True)
    gen_pbr_maps(
        food_path,
        os.path.join(GAS_DIR, "pan_food_mix_normal.png"),
        os.path.join(GAS_DIR, "pan_food_mix_mask.png"),
        normal_strength=0.85,
        base_spec=0.32,
        emissive_spot=None,
    )
    print("Unified 12-frame pixel-art ingredient_bins_sheet.png + pan_food_mix.png complete!")


if __name__ == "__main__":
    main()
