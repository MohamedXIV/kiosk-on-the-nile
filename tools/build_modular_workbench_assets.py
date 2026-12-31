#!/usr/bin/env python3
"""
Builds Clean Modular Counters (zero baked ingredient bins!) + Shared 48x48 Modular
Ingredient Bin Spritesheet (empty, tea, sugar, mint, lemon, karkadeh, milk, spice)
with gentle low-frequency form Normal & Packed Mask (R=AO, G=Spec, B=Emissive) maps.
"""
import os
import numpy as np
from PIL import Image, ImageDraw
from build_tea_aseprite_sprites import flood_remove_white, pixel_snap, gen_pbr_maps

SRC_GEN = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
TEA_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/tea"
GAS_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/gas_burner"
SHARED_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/shared"

BIN_SIZE = 48


def crop_bin_from_orig(orig_img: Image.Image, box_norm: tuple[float, float, float, float]) -> Image.Image:
    w, h = orig_img.size
    x0, y0, x1, y1 = box_norm
    crop = orig_img.crop((int(w * x0), int(h * y0), int(w * x1), int(h * y1)))
    return pixel_snap(crop, (BIN_SIZE, BIN_SIZE), crisp_alpha=False)


def build_extra_bin(empty_bin: Image.Image, kind: str) -> Image.Image:
    im = empty_bin.copy().convert("RGBA")
    draw = ImageDraw.Draw(im)
    rng = np.random.default_rng(42 if kind == "karkadeh" else (77 if kind == "milk" else 99))
    # Interior of the 48x48 empty wooden bin is roughly x=[7..40], y=[7..40]
    if kind == "karkadeh":
        # Deep ruby Egyptian hibiscus petals
        draw.rectangle([7, 7, 40, 40], fill=(92, 18, 34, 255))
        colors = [(128, 22, 46, 255), (156, 32, 58, 255), (74, 14, 28, 255), (182, 48, 74, 255)]
        for _ in range(95):
            px = int(rng.integers(8, 38))
            py = int(rng.integers(8, 38))
            c = colors[int(rng.integers(0, len(colors)))]
            draw.ellipse([px, py, px + 3, py + 2], fill=c)
    elif kind == "milk":
        # Creamy white milk with subtle top ceramic rim & foam highlight
        draw.ellipse([9, 9, 38, 38], fill=(214, 206, 194, 255), outline=(66, 46, 34, 255))
        draw.ellipse([12, 12, 35, 35], fill=(246, 242, 234, 255))
        draw.arc([14, 14, 32, 32], start=200, end=310, fill=(255, 255, 255, 255), width=2)
    elif kind == "spice":
        # Warm Egyptian spice blend (cumin / cinnamon / cardamom)
        draw.rectangle([7, 7, 40, 40], fill=(176, 108, 36, 255))
        colors = [(198, 128, 44, 255), (148, 84, 26, 255), (218, 152, 62, 255), (124, 66, 20, 255)]
        for _ in range(110):
            px = int(rng.integers(8, 39))
            py = int(rng.integers(8, 39))
            c = colors[int(rng.integers(0, len(colors)))]
            draw.point((px, py), fill=c)
            draw.point((px + 1, py), fill=c)
        # Tiny wooden spice scoop handle
        draw.line([(26, 26), (36, 14)], fill=(142, 86, 46, 255), width=3)
        draw.ellipse([21, 22, 29, 30], fill=(184, 124, 72, 255), outline=(74, 42, 22, 255))
    return im


def main() -> None:
    os.makedirs(TEA_DIR, exist_ok=True)
    os.makedirs(GAS_DIR, exist_ok=True)
    os.makedirs(SHARED_DIR, exist_ok=True)

    # 1. Clean Electric Kettle Counter (NO baked ingredient bins!)
    elec_clean = pixel_snap(
        Image.open(os.path.join(SRC_GEN, "watermarked_img_12245843281083297767.jpg")),
        (336, 189),
        crisp_alpha=False,
    )
    elec_path = os.path.join(TEA_DIR, "tea_electric_counter_albedo.png")
    elec_clean.save(elec_path, optimize=True)
    gen_pbr_maps(
        elec_path,
        os.path.join(TEA_DIR, "tea_electric_counter_normal.png"),
        os.path.join(TEA_DIR, "tea_electric_counter_mask.png"),
        normal_strength=1.0,
        base_spec=0.16,
        emissive_spot=None,
    )

    # 2. Clean Gas Burner Counter (NO baked ingredient bins — shared for stovetop tea & gas_burner pan/pot!)
    gas_clean = pixel_snap(
        Image.open(os.path.join(SRC_GEN, "watermarked_img_11511043291737240412.jpg")),
        (336, 189),
        crisp_alpha=False,
    )
    for out_dir, fname in [(GAS_DIR, "gas_counter"), (TEA_DIR, "tea_counter")]:
        p = os.path.join(out_dir, f"{fname}_albedo.png")
        gas_clean.save(p, optimize=True)
        gen_pbr_maps(
            p,
            os.path.join(out_dir, f"{fname}_normal.png"),
            os.path.join(out_dir, f"{fname}_mask.png"),
            normal_strength=1.0,
            base_spec=0.18,
            emissive_spot=(0.185, 0.74, 0.08, 0.12),
        )

    # 3. Modular 48x48 Ingredient Bins Spritesheet (8 frames: empty, tea, sugar, mint, lemon, karkadeh, milk, spice)
    empty_raw = flood_remove_white(
        Image.open(os.path.join(SRC_GEN, "watermarked_img_8705242335181285123.jpg")),
        threshold=238,
    )
    # Trim transparent margins cleanly so the wooden box fills 46x46 inside 48x48
    bbox = empty_raw.getbbox()
    if bbox:
        empty_raw = empty_raw.crop(bbox)
    empty_box = pixel_snap(empty_raw, (44, 44), crisp_alpha=True)
    empty_bin = Image.new("RGBA", (BIN_SIZE, BIN_SIZE), (0, 0, 0, 0))
    empty_bin.paste(empty_box, (2, 2), empty_box)

    # Extract crisp Tea, Sugar, Mint, Lemon fills from the earlier verified electric counter image
    orig_bins_img = Image.open(os.path.join(SRC_GEN, "watermarked_img_8892838066856160827.jpg")).convert("RGBA")
    # In watermarked_img_8892838066856160827.jpg, the 4 square bins sit at y=[0.205..0.485]
    # and x=[0.350..0.485], [0.499..0.634], [0.648..0.783], [0.798..0.933]
    bin_boxes = {
        "tea": (0.350, 0.210, 0.486, 0.485),
        "sugar": (0.499, 0.210, 0.635, 0.485),
        "mint": (0.648, 0.210, 0.784, 0.485),
        "lemon": (0.798, 0.210, 0.934, 0.485),
    }

    frames = [empty_bin]
    for k in ["tea", "sugar", "mint", "lemon"]:
        crop = crop_bin_from_orig(orig_bins_img, bin_boxes[k])
        # Paste cleanly inside 48x48 with 2px transparent margin matching empty_bin
        f = Image.new("RGBA", (BIN_SIZE, BIN_SIZE), (0, 0, 0, 0))
        inner = crop.resize((44, 44), Image.Resampling.BOX)
        f.paste(inner, (2, 2))
        frames.append(f)

    for extra_k in ["karkadeh", "milk", "spice"]:
        frames.append(build_extra_bin(empty_bin, extra_k))

    sheet = Image.new("RGBA", (BIN_SIZE * len(frames), BIN_SIZE), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * BIN_SIZE, 0), fr)

    sheet_path = os.path.join(SHARED_DIR, "ingredient_bins_sheet.png")
    sheet.save(sheet_path, optimize=True)
    gen_pbr_maps(
        sheet_path,
        os.path.join(SHARED_DIR, "ingredient_bins_sheet_normal.png"),
        os.path.join(SHARED_DIR, "ingredient_bins_sheet_mask.png"),
        normal_strength=0.85,
        base_spec=0.14,
        emissive_spot=None,
    )
    print(f"Built clean modular counters + {len(frames)}-frame ingredient_bins_sheet.png!")


if __name__ == "__main__":
    main()
