#!/usr/bin/env python3
"""
Builds Aseprite-animated Gas Burner cookware (Frying Pan + Egyptian Ful Pot)
and extends the shared modular ingredient_bins_sheet.png to 12 frames
(adding oil, onion, pepper, beans) with gentle form-only Normal & Mask maps.
"""
import os
import subprocess
import numpy as np
from PIL import Image, ImageDraw
from build_tea_aseprite_sprites import flood_remove_white, pixel_snap, gen_pbr_maps, ASEPRITE_BIN

SRC_GEN = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
GAS_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/gas_burner"
GAS_SRC = os.path.join(GAS_DIR, "src")
SHARED_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/shared"
LUA_SCRIPT = "/working_dir/c_b4e173c893db9b82/repo/tools/aseprite_gas_burner_anim.lua"
BIN_SIZE = 48


def build_savoury_bin(empty_bin: Image.Image, kind: str) -> Image.Image:
    im = empty_bin.copy().convert("RGBA")
    draw = ImageDraw.Draw(im)
    rng = np.random.default_rng(101 if kind == "oil" else (202 if kind == "onion" else (303 if kind == "pepper" else 404)))
    if kind == "oil":
        # Golden Egyptian cooking oil bowl/cruet
        draw.ellipse([10, 10, 37, 37], fill=(194, 146, 42, 255), outline=(68, 46, 22, 255))
        draw.ellipse([13, 13, 34, 34], fill=(236, 188, 66, 255))
        draw.arc([15, 15, 31, 31], start=205, end=310, fill=(255, 240, 178, 255), width=2)
    elif kind == "onion":
        # Crisp sliced onion rings
        draw.rectangle([7, 7, 40, 40], fill=(166, 128, 124, 255))
        for cx, cy, r in [(16, 17, 7), (30, 18, 7), (22, 30, 8), (32, 32, 6), (14, 31, 6)]:
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(246, 238, 234, 255), outline=(146, 78, 102, 255))
            draw.ellipse([cx - r + 2, cy - r + 2, cx + r - 2, cy + r - 2], fill=(228, 212, 216, 255), outline=(182, 118, 138, 255))
    elif kind == "pepper":
        # Bright green sliced peppers
        draw.rectangle([7, 7, 40, 40], fill=(54, 102, 42, 255))
        for cx, cy, r in [(15, 16, 6), (29, 15, 6), (22, 25, 7), (15, 33, 6), (31, 31, 6)]:
            draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(92, 168, 64, 255), outline=(36, 72, 28, 255))
            draw.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(154, 212, 114, 255))
    elif kind == "beans":
        # Golden Egyptian fava beans (Ful)
        draw.rectangle([7, 7, 40, 40], fill=(116, 74, 42, 255))
        colors = [(186, 134, 78, 255), (164, 112, 62, 255), (206, 158, 98, 255), (142, 92, 48, 255)]
        for _ in range(42):
            px = int(rng.integers(9, 36))
            py = int(rng.integers(9, 36))
            c = colors[int(rng.integers(0, len(colors)))]
            draw.ellipse([px, py, px + 5, py + 3], fill=c, outline=(74, 46, 24, 255))
    return im


def main() -> None:
    os.makedirs(GAS_SRC, exist_ok=True)

    # 1. Pixel-snap Frying Pan & Ful Pot to 96x96
    pan = pixel_snap(flood_remove_white(Image.open(os.path.join(SRC_GEN, "watermarked_img_447560518135012792.jpg"))), (96, 96), crisp_alpha=True)
    pan.save(os.path.join(GAS_SRC, "frying_pan_base.png"), optimize=True)

    pot = pixel_snap(flood_remove_white(Image.open(os.path.join(SRC_GEN, "watermarked_img_5942002801963949294.jpg"))), (96, 96), crisp_alpha=True)
    pot.save(os.path.join(GAS_SRC, "ful_pot_base.png"), optimize=True)

    # 2. Run Aseprite CLI to generate editable .aseprite + animated sheets
    cmd = [
        ASEPRITE_BIN, "-b",
        "--script-param", f"out_dir={GAS_DIR}",
        "--script-param", f"src_dir={GAS_SRC}",
        "--script", LUA_SCRIPT,
    ]
    print("Running Aseprite CLI:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    # 3. Generate gentle form-only Normal & Mask maps for pan & pot sheets
    for name, spec in [("frying_pan_sheet", 0.36), ("ful_pot_sheet", 0.52)]:
        p = os.path.join(GAS_DIR, f"{name}.png")
        gen_pbr_maps(
            p,
            os.path.join(GAS_DIR, f"{name}_normal.png"),
            os.path.join(GAS_DIR, f"{name}_mask.png"),
            normal_strength=0.95,
            base_spec=spec,
            emissive_spot=None,
        )

    # 4. Extend shared ingredient_bins_sheet.png from 8 -> 12 frames (oil, onion, pepper, beans)
    sheet_path = os.path.join(SHARED_DIR, "ingredient_bins_sheet.png")
    orig_sheet = Image.open(sheet_path).convert("RGBA")
    empty_bin = orig_sheet.crop((0, 0, BIN_SIZE, BIN_SIZE))
    base_frames = [orig_sheet.crop((i * BIN_SIZE, 0, (i + 1) * BIN_SIZE, BIN_SIZE)) for i in range(8)]
    for k in ["oil", "onion", "pepper", "beans"]:
        base_frames.append(build_savoury_bin(empty_bin, k))

    new_sheet = Image.new("RGBA", (BIN_SIZE * len(base_frames), BIN_SIZE), (0, 0, 0, 0))
    for i, fr in enumerate(base_frames):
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
    print(f"Gas burner Aseprite cookware + {len(base_frames)}-frame shared bin sheet complete!")


if __name__ == "__main__":
    main()
