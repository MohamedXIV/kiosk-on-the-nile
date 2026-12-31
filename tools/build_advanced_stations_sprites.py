#!/usr/bin/env python3
"""
Builds unified 16-bit top-down pixel-art counters, Aseprite-animated hero props,
and gentle form-only PBR-lite Normal & Mask maps for the 3 advanced Kiosk stations:
  - Electric Deep Fryer (assets/ui/workbench/fryer/)
  - Brick & Cast-Iron Oven (assets/ui/workbench/oven/)
  - Shawarma Rotisserie (assets/ui/workbench/shawarma/)
"""
import os
import subprocess
from PIL import Image
from build_tea_aseprite_sprites import flood_remove_white, pixel_snap, gen_pbr_maps, ASEPRITE_BIN

SRC_GEN = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
WB_ROOT = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench"
LUA_SCRIPT = "/working_dir/c_b4e173c893db9b82/repo/tools/aseprite_advanced_stations_anim.lua"

COUNTER_SIZE = (336, 189)
PROP_SIZE = (96, 96)
WRAP_SIZE = (80, 80)


def extract_quadrant(grid_im: Image.Image, qx: int, qy: int, target_size: tuple[int, int]) -> Image.Image:
    w, h = grid_im.size
    hw, hh = w // 2, h // 2
    crop = grid_im.crop((qx * hw, qy * hh, (qx + 1) * hw, (qy + 1) * hh))
    rgba = flood_remove_white(crop, threshold=236)
    bbox = rgba.getbbox()
    if bbox:
        rgba = rgba.crop(bbox)
    # Pad squarely with 6% margin so Aseprite sparkles/bubbles stay inside frame
    side = max(rgba.width, rgba.height)
    pad = int(round(side * 1.14))
    sq = Image.new("RGBA", (pad, pad), (0, 0, 0, 0))
    sq.paste(rgba, ((pad - rgba.width) // 2, (pad - rgba.height) // 2), rgba)
    return pixel_snap(sq, target_size, crisp_alpha=True)


def main() -> None:
    fryer_dir = os.path.join(WB_ROOT, "fryer")
    oven_dir = os.path.join(WB_ROOT, "oven")
    shawarma_dir = os.path.join(WB_ROOT, "shawarma")

    for d in (fryer_dir, oven_dir, shawarma_dir):
        os.makedirs(os.path.join(d, "src"), exist_ok=True)

    # 1. Pixel-snap the 3 clean zero-baked-bins counters to 336x189 + gentle form PBR maps
    counters = [
        ("fryer", fryer_dir, "watermarked_img_8519786551674464535.jpg", (28, 134, 4, 4)),
        ("oven", oven_dir, "watermarked_img_13546592618911793494.jpg", None),
        ("shawarma", shawarma_dir, "watermarked_img_6143490634894765182.jpg", None),
    ]
    for prefix, out_dir, fname, emissive in counters:
        src_path = os.path.join(SRC_GEN, fname)
        im = Image.open(src_path).convert("RGBA")
        snapped = pixel_snap(im, COUNTER_SIZE, crisp_alpha=False)
        albedo_p = os.path.join(out_dir, f"{prefix}_counter_albedo.png")
        snapped.save(albedo_p, optimize=True)
        gen_pbr_maps(
            albedo_p,
            os.path.join(out_dir, f"{prefix}_counter_normal.png"),
            os.path.join(out_dir, f"{prefix}_counter_mask.png"),
            normal_strength=0.82,
            base_spec=0.16,
            emissive_spot=emissive,
        )
        print(f"Built clean {prefix} counter (336x189) + gentle form PBR maps.")

    # 2. Extract the 4 hero props from the unified 2x2 pixel-art grid
    grid_im = Image.open(os.path.join(SRC_GEN, "watermarked_img_16905161490922940413.jpg")).convert("RGB")
    fryer_basket = extract_quadrant(grid_im, 0, 0, PROP_SIZE)
    oven_tray = extract_quadrant(grid_im, 1, 0, PROP_SIZE)
    shawarma_spit = extract_quadrant(grid_im, 0, 1, PROP_SIZE)
    shawarma_wrap = extract_quadrant(grid_im, 1, 1, WRAP_SIZE)

    fryer_basket.save(os.path.join(fryer_dir, "src", "fryer_basket_base.png"), optimize=True)
    oven_tray.save(os.path.join(oven_dir, "src", "oven_tray_base.png"), optimize=True)
    shawarma_spit.save(os.path.join(shawarma_dir, "src", "shawarma_spit_base.png"), optimize=True)

    wrap_p = os.path.join(shawarma_dir, "shawarma_wrap.png")
    shawarma_wrap.save(wrap_p, optimize=True)
    gen_pbr_maps(
        wrap_p,
        os.path.join(shawarma_dir, "shawarma_wrap_normal.png"),
        os.path.join(shawarma_dir, "shawarma_wrap_mask.png"),
        normal_strength=0.88,
        base_spec=0.22,
        emissive_spot=None,
    )

    # 3. Run Aseprite CLI to author editable .aseprite files + 4-frame animated spritesheets
    cmd = [
        ASEPRITE_BIN, "-b",
        "--script-param", f"fryer_out={fryer_dir}",
        "--script-param", f"oven_out={oven_dir}",
        "--script-param", f"shawarma_out={shawarma_dir}",
        "--script", LUA_SCRIPT,
    ]
    print("Running Aseprite CLI:", " ".join(cmd))
    subprocess.run(cmd, check=True)

    # 4. Generate gentle form-only Normal & Mask maps for all 3 animated sheets
    sheets = [
        (fryer_dir, "fryer_basket_sheet", 0.34),
        (oven_dir, "oven_tray_sheet", 0.28),
        (shawarma_dir, "shawarma_spit_sheet", 0.38),
    ]
    for out_dir, name, spec in sheets:
        p = os.path.join(out_dir, f"{name}.png")
        gen_pbr_maps(
            p,
            os.path.join(out_dir, f"{name}_normal.png"),
            os.path.join(out_dir, f"{name}_mask.png"),
            normal_strength=0.92,
            base_spec=spec,
            emissive_spot=None,
        )

    print("All 3 advanced station counters + Aseprite animated sheets + PBR maps built cleanly!")


if __name__ == "__main__":
    main()
