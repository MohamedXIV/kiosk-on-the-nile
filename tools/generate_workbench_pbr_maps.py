#!/usr/bin/env python3
"""
Reusable PBR-lite 2D Workbench Map Generator for Kiosk on the Nile.
Converts hand-painted Albedo art into mobile-optimized:
  - *_albedo.png  (clean alpha, mobile-friendly resolution)
  - *_normal.png  (multi-scale tangent-space normal map for 2D relighting)
  - *_mask.png    (packed R=AO, G=Specularity/Metallic, B=Emissive)
"""
import os
import sys
import numpy as np
from PIL import Image, ImageFilter

SRC_DIR = "/working_dir/c_b4e173c893db9b82/user_uploaded_files/ttl=63d/tool_generated"
OUT_DIR = "/working_dir/c_b4e173c893db9b82/repo/assets/ui/workbench/tea"

ASSETS = [
    {
        "name": "tea_counter",
        "src": os.path.join(SRC_DIR, "watermarked_img_2115396082937073062.jpg"),
        "size": (640, 360),
        "remove_white_bg": False,
        "normal_strength": 2.4,
        "emissive_spot": (0.168, 0.710, 0.055, 0.032),  # brass gas burner center ring
        "base_spec": 0.22,
    },
    {
        "name": "tea_kettle",
        "src": os.path.join(SRC_DIR, "watermarked_img_3205713926951659346.png"),
        "size": (256, 256),
        "remove_white_bg": True,
        "normal_strength": 3.0,
        "emissive_spot": None,
        "base_spec": 0.78,  # hammered brass metallic sheen
    },
    {
        "name": "tea_cup",
        "src": os.path.join(SRC_DIR, "watermarked_img_1148142955978927493.png"),
        "size": (256, 256),
        "remove_white_bg": True,
        "normal_strength": 2.6,
        "emissive_spot": None,
        "base_spec": 0.85,  # clear ribbed glass + brass saucer
    },
]


def flood_remove_white_bg(img: Image.Image, threshold: int = 242) -> Image.Image:
    """Removes exterior near-white background via border flood-fill while preserving interior white glass highlights."""
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape
    # Check if already has meaningful transparency
    if np.mean(arr[:, :, 3] < 128) > 0.15:
        return rgba

    rgb = arr[:, :, :3].astype(np.int16)
    is_white = (rgb[:, :, 0] >= threshold) & (rgb[:, :, 1] >= threshold) & (rgb[:, :, 2] >= threshold)
    visited = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        if is_white[0, x]:
            stack.append((0, x))
        if is_white[h - 1, x]:
            stack.append((h - 1, x))
    for y in range(h):
        if is_white[y, 0]:
            stack.append((y, 0))
        if is_white[y, w - 1]:
            stack.append((y, w - 1))

    while stack:
        y, x = stack.pop()
        if y < 0 or y >= h or x < 0 or x >= w or visited[y, x] or not is_white[y, x]:
            continue
        visited[y, x] = True
        stack.append((y - 1, x))
        stack.append((y + 1, x))
        stack.append((y, x - 1))
        stack.append((y, x + 1))

    alpha = arr[:, :, 3].copy()
    alpha[visited] = 0
    # Soft 1px anti-aliased edge feathering
    alpha_img = Image.fromarray(alpha, mode="L").filter(ImageFilter.GaussianBlur(radius=0.8))
    alpha_soft = np.array(alpha_img, dtype=np.uint8)
    alpha_soft[visited] = np.minimum(alpha_soft[visited], 40)
    arr[:, :, 3] = alpha_soft
    return Image.fromarray(arr, mode="RGBA")


def generate_maps(cfg: dict) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    img = Image.open(cfg["src"]).convert("RGBA")
    if cfg["remove_white_bg"]:
        img = flood_remove_white_bg(img, threshold=238)
    img = img.resize(cfg["size"], Image.Resampling.LANCZOS)

    albedo_path = os.path.join(OUT_DIR, f"{cfg['name']}_albedo.png")
    img.save(albedo_path, optimize=True)

    arr = np.array(img, dtype=np.float32) / 255.0
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    lum = 0.299 * r + 0.587 * g + 0.114 * b

    # Multi-scale height approximation (fine detail + medium bevel)
    lum_u8 = np.clip(lum * 255.0, 0, 255).astype(np.uint8)
    blur_sm = np.array(Image.fromarray(lum_u8).filter(ImageFilter.GaussianBlur(radius=1.2)), dtype=np.float32) / 255.0
    blur_md = np.array(Image.fromarray(lum_u8).filter(ImageFilter.GaussianBlur(radius=4.0)), dtype=np.float32) / 255.0
    blur_lg = np.array(Image.fromarray(lum_u8).filter(ImageFilter.GaussianBlur(radius=10.0)), dtype=np.float32) / 255.0
    height = 0.55 * blur_sm + 0.30 * blur_md + 0.15 * blur_lg

    # Sobel gradients -> tangent-space normal map
    gy, gx = np.gradient(height)
    strength = float(cfg["normal_strength"])
    nx = -gx * strength * 4.5
    ny = -gy * strength * 4.5
    nz = np.ones_like(nx)
    norm = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6
    nx /= norm
    ny /= norm
    nz /= norm

    normal_rgb = np.stack([
        np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255),
        np.clip(a * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    normal_path = os.path.join(OUT_DIR, f"{cfg['name']}_normal.png")
    Image.fromarray(normal_rgb, mode="RGBA").save(normal_path, optimize=True)

    # Packed Mask: R = AO, G = Specularity, B = Emissive
    # AO: cavities where local luminance is darker than broader neighborhood
    cavity = np.clip((blur_lg - blur_sm) * 2.2, 0.0, 0.55)
    ao = np.clip(1.0 - cavity, 0.42, 1.0)

    # Specularity: warm brass/gold (r > g > b) + bright glass highlights get strong spec
    is_brass = np.clip((r - b) * 2.0, 0.0, 1.0) * np.clip(lum * 1.4, 0.0, 1.0)
    is_glass = np.clip((b - r * 0.75) * 2.4 + lum * 0.6, 0.0, 1.0)
    spec = np.clip(cfg["base_spec"] * 0.55 + is_brass * 0.55 + is_glass * 0.35, 0.05, 1.0)

    # Emissive: burner ring spot on counter
    h_px, w_px = lum.shape
    emissive = np.zeros_like(lum)
    if cfg["emissive_spot"] is not None:
        cx, cy, rx, ry = cfg["emissive_spot"]
        yy, xx = np.mgrid[0:h_px, 0:w_px]
        dx = (xx / float(w_px) - cx) / rx
        dy = (yy / float(h_px) - cy) / ry
        dist2 = dx * dx + dy * dy
        emissive = np.clip(np.exp(-dist2 * 1.6), 0.0, 1.0)

    mask_rgba = np.stack([
        np.clip(ao * 255.0, 0, 255),
        np.clip(spec * 255.0, 0, 255),
        np.clip(emissive * 255.0, 0, 255),
        np.clip(a * 255.0, 0, 255),
    ], axis=-1).astype(np.uint8)
    mask_path = os.path.join(OUT_DIR, f"{cfg['name']}_mask.png")
    Image.fromarray(mask_rgba, mode="RGBA").save(mask_path, optimize=True)
    print(f"Generated {cfg['name']}: albedo={os.path.getsize(albedo_path)//1024}KB normal={os.path.getsize(normal_path)//1024}KB mask={os.path.getsize(mask_path)//1024}KB")


if __name__ == "__main__":
    for c in ASSETS:
        generate_maps(c)
