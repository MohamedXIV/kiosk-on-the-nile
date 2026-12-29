"""Generate unified Nile Storybook SVG icon atlases matching assets/ui/nile/items.svg & icons.svg.

Outputs:
  - assets/ui/nile/ui_icons_extra.svg  (384x192, 8x4 of 48x48)
  - assets/ui/nile/items_atlas_v2.svg  (512x576, 8x9 of 64x64)
  - assets/ui/nile/items_svg_manifest.json

Run from repo root:
  python tools/build_nile_svg_icons.py
"""

from __future__ import annotations
import json
from pathlib import Path

OUT_DIR = Path("assets/ui/nile")
OUT_DIR.mkdir(parents=True, exist_ok=True)

# Stitch Tactile Espresso Ink & palette harmonized across all Nile SVG icons
INK = "#201B0C"
S_ITEM = f'stroke="{INK}" stroke-width="2.1" stroke-linejoin="round" stroke-linecap="round"'
S_UI = f'stroke="{INK}" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round"'

# Palette (Stitch Warm Papyrus, Deep Dusk, Nile Teal, Amber Lantern, Mint Tea, Terracotta)
CREAM = "#FFF9EF"
CREAM_HI = "#FFFDF8"
SAND = "#F1E8CF"
SAND_LO = "#D4C29D"
WOOD = "#9E6B3F"
WOOD_HI = "#C89560"
WOOD_DK = "#6B4425"
OLIVE = "#5BB381"
OLIVE_HI = "#7DCA9D"
OLIVE_DK = "#2E6D4B"
NILE = "#1F6E78"
NILE_HI = "#5FAAB3"
NILE_DK = "#124A52"
TERRA = "#A7391D"
TERRA_HI = "#D46444"
TERRA_DK = "#752612"
BRASS = "#F2A93B"
BRASS_HI = "#FFDF9A"
BRASS_DK = "#A8741E"
COPPER = "#c9793f"
COPPER_HI = "#e6a26c"
COPPER_DK = "#874a20"
STEEL = "#9eaead"
STEEL_HI = "#cfd8d7"
STEEL_DK = "#677576"
IRON = "#525558"
IRON_HI = "#75797d"
IRON_DK = "#343638"
BREAD = "#d8a254"
BREAD_HI = "#f4d392"
BREAD_DK = "#9c6a32"
LIVER = "#944d42"
LIVER_HI = "#c58169"
LIVER_DK = "#632b24"
SAUSAGE = "#b55235"
SAUSAGE_HI = "#d97a59"
CHICKEN = "#daa278"
CHICKEN_HI = "#f3c9a4"
TEA = "#b5581d"
TEA_HI = "#de8a3e"
COFFEE = "#66402a"
COFFEE_HI = "#8f6045"
OIL = "#e0bc52"
OIL_HI = "#f7e291"
POTATO = "#d4a455"
POTATO_HI = "#edd088"
ONION = "#c47e85"
ONION_HI = "#ebb9be"
PEPPER = "#6b9448"
PEPPER_HI = "#a5c774"
CHEESE = "#ebc356"
CHEESE_HI = "#fae089"
FUL = "#7d5333"
FUL_HI = "#a6764c"
MILK = "#f5f1e6"
WATER = "#7cc4d9"
WATER_HI = "#c5eef7"
SODA = "#c9443a"
SODA_HI = "#ea7367"
CHILI = "#c9382e"
CHILI_HI = "#eb685a"
FLAME_1 = "#e05a28"
FLAME_2 = "#f2a32c"
FLAME_3 = "#fff09c"


# ---------------------------------------------------------------------------
# Reusable helpers for charming illustrated items (64x64)
# ---------------------------------------------------------------------------
def g_cell(idx: int, cols: int, cell: int, body: str, stroke: str = S_ITEM) -> str:
    x = (idx % cols) * cell
    y = (idx // cols) * cell
    return f'<g transform="translate({x} {y})" {stroke}>{body}</g>'


def gold_seal(cx: float, cy: float, r: float = 5.5, fill: str = BRASS_HI) -> str:
    return (
        f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r:.1f}" '
        f'fill="{fill}" stroke="{BRASS_DK}" stroke-width="1.3"/>'
        f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r*0.58:.1f}" '
        f'fill="none" stroke="{BRASS_DK}" stroke-width="1.0"/>'
        f'<circle cx="{cx:.1f}" cy="{cy:.1f}" r="{r*0.26:.1f}" '
        f'fill="{TERRA}" stroke="none"/>'
    )


def steam(xs=(24, 34, 44), y0=17, h=9) -> str:
    parts = []
    for i, x in enumerate(xs):
        dx = -3 if i % 2 == 0 else 3
        parts.append(
            f'<path d="M{x} {y0} q{dx} {-h*0.45:.1f} 0 {-h:.1f}" '
            f'fill="none" stroke="#fff6e3" stroke-width="2.2" stroke-opacity="0.85"/>'
        )
    return "".join(parts)


def draw_pack(body: str, band: str, label_bg: str, emblem: str, premium: bool = False) -> str:
    trim = f'<path d="M13 13h38v4H13z" fill="{BRASS_HI}"/>' if premium else ""
    badge = gold_seal(49, 14, 5.5) if premium else ""
    return (
        f'<path d="M14 14h36l4 40H10z" fill="{body}"/>'
        f'<path d="M15 16h11l-1 36H12z" fill="#ffffff" fill-opacity="0.16" stroke="none"/>'
        f'<path d="M13 15h38v9H13z" fill="{band}"/>{trim}'
        f'<rect x="18" y="29" width="28" height="17" rx="3" fill="{label_bg}"/>'
        f'{emblem}{badge}'
    )


def draw_sack(body: str, band: str, patch: str, hi: str = "#ffffff") -> str:
    return (
        f'<path d="M22 10h20l-3 11q16 14 14 27-2 8-21 9-19-1-21-9-2-13 14-27z" fill="{body}"/>'
        f'<path d="M24 23q-11 10-10 23" fill="none" stroke="{hi}" stroke-opacity="0.35" stroke-width="3"/>'
        f'<path d="M21 22h22" stroke="{band}" stroke-width="4.5"/>'
        f'<path d="M20 42q12-9 24 0l-3 8H23z" fill="{patch}"/>'
        f'<path d="M26 13l3 5m9-5-3 5" stroke="{hi}" stroke-opacity="0.65"/>'
    )


def draw_bottle(liquid: str, hi: str, cap: str, label_bg: str, motif: str = "") -> str:
    return (
        f'<path d="M25 8h14v11l9 10v24q0 4-4 4H20q-4 0-4-4V29l9-10z" fill="{liquid}"/>'
        f'<path d="M22 29v22" stroke="{hi}" stroke-width="3.5" stroke-opacity="0.7" fill="none"/>'
        f'<path d="M24 8h16v7H24z" fill="{cap}"/>'
        f'<rect x="18" y="32" width="28" height="14" rx="2.5" fill="{label_bg}"/>'
        f'{motif}'
    )


def draw_jar(fill: str, hi: str, lid: str, label_bg: str, dots: str = "") -> str:
    return (
        f'<rect x="16" y="18" width="32" height="36" rx="9" fill="{fill}"/>'
        f'{dots}'
        f'<path d="M22 24v22" stroke="{hi}" stroke-width="3.2" stroke-opacity="0.65" fill="none"/>'
        f'<rect x="19" y="10" width="26" height="9" rx="3" fill="{lid}"/>'
        f'<path d="M23 13h18" stroke="#fff7e6" stroke-opacity="0.55" stroke-width="1.6"/>'
        f'<rect x="17" y="32" width="30" height="12" rx="2" fill="{label_bg}"/>'
    )


def draw_oven(body: str, window: str, glow: bool = False, brick: bool = False) -> str:
    knobs = "".join(f'<circle cx="{x}" cy="18" r="2.6" fill="{BRASS_HI}"/>' for x in (22, 32, 42))
    fire = (
        f'<path d="M22 46q4-12 10-5 6-8 10 5z" fill="{FLAME_2}" stroke="none"/>'
        f'<path d="M26 46q3-7 6-3 3-5 6 3z" fill="{FLAME_3}" stroke="none"/>'
        if glow else
        f'<path d="M20 27h24" stroke="#f5ead4" stroke-opacity="0.7" stroke-width="2.5"/>'
    )
    if brick:
        return (
            f'<path d="M10 52V28Q10 10 32 10t22 18v24z" fill="{body}"/>'
            f'<path d="M16 32h32M12 42h40M24 22v10M40 22v10M32 32v10" stroke="{TERRA_DK}" stroke-width="1.4" fill="none"/>'
            f'<path d="M18 52V37q0-11 14-11t14 11v15z" fill="{window}"/>'
            f'{fire}'
            f'<rect x="8" y="49" width="48" height="6" rx="2" fill="{SAND_LO}"/>'
        )
    return (
        f'<rect x="10" y="11" width="44" height="43" rx="5" fill="{body}"/>'
        f'<rect x="12" y="13" width="40" height="4" rx="1.5" fill="#ffffff" fill-opacity="0.3" stroke="none"/>'
        f'<rect x="16" y="25" width="32" height="23" rx="3" fill="{window}"/>'
        f'{fire}{knobs}'
    )


# ---------------------------------------------------------------------------
# 1. 64 Non-Prepared Items (matching content/items.json order)
# ---------------------------------------------------------------------------
ITEM_IDS = [
    "tea_portion", "kebda_portion", "fan", "counter", "kettle", "griddle", "bed", "desk",
    "fridge", "chair", "table", "chicken", "marinade", "oil", "bread", "garlic_sauce",
    "potato", "rotisserie", "fryer", "oven", "radio", "marinating_bowl", "shawarma_filling", "tea_portion_good",
    "tea_portion_premium", "kebda_portion_good", "potato_good", "frying_pan", "cooking_vessel", "onion", "green_pepper", "breadcrumbs",
    "fava_beans", "flour", "eggs", "liver_seasoning", "paper_cup", "paper_plate", "takeaway_wrap", "chili_sauce",
    "cheese", "sugar", "coffee", "coffee_premium", "milk", "gas_burner", "electric_hotplate", "gas_oven",
    "baladi_oven", "stovetop_tea_pot", "ful_pot", "gas_range", "bread_fino", "tahini", "pickles", "sausage",
    "microwave", "retail_chips", "retail_biscuits", "retail_cake", "retail_water", "retail_soda", "snack_shelf", "display_cooler",
]

FOOD_IDS = [
    "tea", "kebda", "shawarma", "potato_fried", "potato_baked", "kebda_pane", "ful", "sausage",
]

TEA_LEAF = (
    f'<path d="M32 42q-12-4-7-10 8 0 7 10m0 0q12-4 7-10-8 0-7 10" fill="{OLIVE_HI}"/>'
    f'<path d="M32 42v3" fill="none"/>'
)
BEAN_MARK = f'<ellipse cx="32" cy="37" rx="5" ry="6.5" fill="{COFFEE}"/><path d="M32 31q-2 6 0 12" stroke="{SAND}" fill="none" stroke-width="1.6"/>'

ITEMS_ART: dict[str, str] = {
    "tea_portion": draw_pack(OLIVE, BRASS, CREAM_HI, TEA_LEAF),
    "tea_portion_good": draw_pack(TERRA, BRASS_HI, CREAM_HI, TEA_LEAF, premium=True),
    "tea_portion_premium": draw_pack(NILE_DK, BRASS, BRASS_HI, TEA_LEAF, premium=True),
    "coffee": draw_pack(COFFEE, SAND, CREAM, BEAN_MARK),
    "coffee_premium": draw_pack("#472a1a", BRASS, BRASS_HI, BEAN_MARK, premium=True),
    "sugar": draw_sack(CREAM_HI, NILE, NILE_HI, "#ffffff"),
    "milk": (
        f'<path d="M18 22h28v32q0 3-3 3H21q-3 0-3-3z" fill="{MILK}"/>'
        f'<path d="M18 22l7-11h14l7 11z" fill="{NILE}"/>'
        f'<rect x="27" y="7" width="10" height="5" rx="1.5" fill="{CREAM_HI}"/>'
        f'<rect x="18" y="34" width="28" height="12" fill="{NILE_HI}"/>'
        f'<ellipse cx="32" cy="40" rx="6" ry="3.5" fill="{MILK}" stroke="none"/>'
    ),
    "oil": draw_bottle(OIL, OIL_HI, OLIVE, CREAM_HI, f'<path d="M32 35q-7 7 0 8 7-1 0-8" fill="{BRASS_DK}" stroke="none"/>'),
    "marinade": draw_bottle(TERRA, TERRA_HI, OLIVE_DK, BRASS_HI, f'<circle cx="32" cy="39" r="3.5" fill="{TERRA}" stroke="none"/>'),
    "chili_sauce": draw_bottle(CHILI, CHILI_HI, BRASS, CREAM_HI, f'<path d="M32 34q-5 6 0 9 5-3 0-9" fill="{CHILI}" stroke="none"/>'),
    "garlic_sauce": draw_jar(CREAM_HI, "#ffffff", NILE, SAND),
    "tahini": draw_jar(SAND, CREAM_HI, TERRA, OLIVE_HI),
    "pickles": draw_jar(
        "#a8c973", "#d8edaf", BRASS, CREAM_HI,
        f'<ellipse cx="26" cy="26" rx="4" ry="5" fill="{OLIVE}"/>'
        f'<ellipse cx="38" cy="28" rx="4" ry="5" fill="{OLIVE_DK}"/>'
        f'<ellipse cx="31" cy="48" rx="5" ry="3.5" fill="{TERRA_HI}"/>'
    ),
    "kebda_portion": (
        f'<path d="M10 30Q17 14 35 20q13-4 20 7 3 12-9 21-15 11-29 0-8-6-7-18" fill="{LIVER}"/>'
        f'<path d="M17 30q10-5 22 1m-20 8q9-3 18 1m4-13 5 6" stroke="{LIVER_HI}" fill="none"/>'
        f'<path d="M16 49q18 7 34-3" stroke="{LIVER_DK}" fill="none"/>'
    ),
    "kebda_portion_good": (
        f'<path d="M10 30Q17 14 35 20q13-4 20 7 3 12-9 21-15 11-29 0-8-6-7-18" fill="{LIVER}"/>'
        f'<path d="M17 30q10-5 22 1m-20 8q9-3 18 1" stroke="{LIVER_HI}" fill="none"/>'
        + gold_seal(49, 15, 6.0)
    ),
    "chicken": (
        f'<path d="M18 21q9-12 21-6 13 7 9 19-4 11-17 11l-8 8q-1 6-7 4-7 2-8-5-3-6 5-7l8-10q-6-7-3-14z" fill="{CHICKEN}"/>'
        f'<path d="M16 47l9-11" stroke="{CREAM_HI}" stroke-width="4.5"/>'
        f'<path d="M25 21q8-6 15-1" stroke="{CHICKEN_HI}" fill="none" stroke-width="2.4"/>'
    ),
    "sausage": (
        f'<path d="M14 23l34-8" stroke="{INK}" stroke-width="14"/>'
        f'<path d="M14 23l34-8" stroke="{SAUSAGE}" stroke-width="10"/>'
        f'<path d="M16 21l28-6.5" stroke="{SAUSAGE_HI}" stroke-width="2.5"/>'
        f'<path d="M14 36l35-8" stroke="{INK}" stroke-width="14"/>'
        f'<path d="M14 36l35-8" stroke="{SAUSAGE}" stroke-width="10"/>'
        f'<path d="M16 34l28-6.5" stroke="{SAUSAGE_HI}" stroke-width="2.5"/>'
        f'<path d="M15 49l33-8" stroke="{INK}" stroke-width="14"/>'
        f'<path d="M15 49l33-8" stroke="{SAUSAGE}" stroke-width="10"/>'
        f'<path d="M17 47l27-6.5" stroke="{SAUSAGE_HI}" stroke-width="2.5"/>'
    ),
    "bread": (
        f'<path d="M8 34q2-15 24-18 22 2 24 18-2 16-24 18Q9 50 8 34z" fill="{BREAD}"/>'
        f'<path d="M11 32q4-13 21-13 17 0 21 13" stroke="{BREAD_HI}" fill="none" stroke-width="2.4"/>'
        f'<path d="m18 29 3 2m12-5 3 2m8 8 2 2m-18 5 3 1m-10-4 2 1" stroke="{BREAD_DK}"/>'
    ),
    "bread_fino": (
        f'<rect x="7" y="22" width="50" height="22" rx="11" fill="{BREAD}"/>'
        f'<path d="M15 27h34" stroke="{BREAD_HI}" stroke-width="3.5" fill="none"/>'
        f'<path d="M21 24l4 10m9-10 4 10m9-10 4 10" stroke="{BREAD_DK}" stroke-width="2.2" fill="none"/>'
    ),
    "potato": (
        f'<path d="M9 34q-3-12 10-16 14-2 19 11t-8 24Q12 55 9 34z" fill="{POTATO}"/>'
        f'<path d="M33 24q15-10 22 3 8 15-5 23-12 8-20-7" fill="{POTATO_HI}"/>'
        f'<path d="m19 25 2 2m-5 15 3 1m28-12 2 2m-8 10 2 1" stroke="{BREAD_DK}"/>'
    ),
    "potato_good": (
        f'<path d="M9 34q-3-12 10-16 14-2 19 11t-8 24Q12 55 9 34z" fill="{POTATO}"/>'
        f'<path d="M33 24q15-10 22 3 8 15-5 23-12 8-20-7" fill="{POTATO_HI}"/>'
        + gold_seal(16, 15, 6.0)
    ),
    "onion": (
        f'<path d="M32 10q-3 11 8 17 16 8 9 20-6 10-17 10T15 47q-7-12 9-20 11-6 8-17z" fill="{ONION}"/>'
        f'<path d="M32 24q-13 9-9 25m9-25q13 9 9 25" stroke="{ONION_HI}" fill="none"/>'
        f'<path d="M28 11l4 8 5-10" stroke="{OLIVE}" fill="none"/>'
    ),
    "green_pepper": (
        f'<path d="M32 20q-14-11-20 2-5 14 4 28 8 12 16 4 9 8 17-4 9-14 4-28-6-13-21-2" fill="{PEPPER}"/>'
        f'<path d="M32 20q-5 10-3 30m3-30q9 9 7 27" stroke="{PEPPER_HI}" fill="none"/>'
        f'<path d="M32 20q-2-10 8-12" stroke="{OLIVE_DK}" stroke-width="5" fill="none"/>'
    ),
    "breadcrumbs": draw_sack(BREAD, TERRA, CREAM_HI, BREAD_HI),
    "flour": draw_sack(MILK, BRASS, SAND, "#ffffff"),
    "liver_seasoning": draw_sack(BRASS, TERRA, LIVER_HI, BRASS_HI),
    "fava_beans": (
        f'<path d="M8 29h48l-5 17q-6 12-19 12T13 46z" fill="{COPPER}"/>'
        f'<ellipse cx="32" cy="29" rx="24" ry="9" fill="{BREAD_HI}"/>'
        f'<g fill="{FUL}"><ellipse cx="20" cy="27" rx="6" ry="4" transform="rotate(20 20 27)"/>'
        f'<ellipse cx="32" cy="30" rx="6" ry="4" transform="rotate(-30 32 30)"/>'
        f'<ellipse cx="43" cy="26" rx="6" ry="4" transform="rotate(25 43 26)"/></g>'
        f'<path d="M14 41q18 6 36 0" stroke="{COPPER_HI}" fill="none"/>'
    ),
    "eggs": (
        f'<path d="M10 35q0-15 11-22 12 7 12 22 0 10-11 10T10 35z" fill="#edd1ae"/>'
        f'<path d="M31 38q0-16 12-22 12 6 12 22 0 10-12 10t-12-10z" fill="{CREAM_HI}"/>'
        f'<path d="M7 43l8 11h36l6-11z" fill="{SAND_LO}"/>'
        f'<path d="M16 45v6m10-6v6m12-6v6m10-6v6" stroke="{WOOD}"/>'
    ),
    "paper_cup": (
        f'<path d="M16 20h32l-4 32q-1 3-4 3H24q-3 0-4-3z" fill="{CREAM_HI}"/>'
        f'<path d="M17.5 31h29l-1.5 11H19z" fill="{NILE}"/>'
        f'<rect x="13" y="13" width="38" height="8" rx="3" fill="{TERRA}"/>'
        f'<path d="M22 25v24" stroke="#ffffff" stroke-opacity="0.7" stroke-width="2.5" fill="none"/>'
    ),
    "paper_plate": (
        f'<ellipse cx="32" cy="35" rx="25" ry="15" fill="{CREAM_HI}"/>'
        f'<ellipse cx="32" cy="35" rx="17" ry="9" fill="{CREAM}" stroke="{SAND_LO}"/>'
        f'<ellipse cx="32" cy="35" rx="10" ry="4.5" fill="{CREAM_HI}" stroke="none"/>'
    ),
    "takeaway_wrap": (
        f'<path d="M14 14h36l4 38H10z" fill="{CREAM}"/>'
        f'<rect x="18" y="18" width="28" height="30" rx="2" fill="{CREAM_HI}" stroke="{SAND_LO}"/>'
        f'<path d="M18 33h28M32 18v30" stroke="{TERRA}" stroke-width="2" fill="none"/>'
        f'<circle cx="32" cy="33" r="4.5" fill="{NILE}"/>'
    ),
    "cheese": (
        f'<path d="M8 33l36-19 12 16v22H8z" fill="{CHEESE}"/>'
        f'<path d="M8 33l36-19 12 16-29 7z" fill="{CHEESE_HI}"/>'
        f'<circle cx="19" cy="43" r="4" fill="{BRASS_DK}"/>'
        f'<circle cx="43" cy="43" r="4.8" fill="{BRASS_DK}"/>'
        f'<circle cx="34" cy="27" r="2.8" fill="{BRASS_DK}"/>'
    ),
    "retail_chips": (
        f'<path d="M16 12h32l3 40H13z" fill="{BRASS}"/>'
        f'<path d="M19 16v32" stroke="{BRASS_HI}" stroke-width="4" fill="none"/>'
        f'<path d="M15 8h34v6H15zM12 50h40v6H12z" fill="{TERRA}"/>'
        f'<ellipse cx="32" cy="32" rx="11" ry="8" fill="{CREAM_HI}"/>'
        f'<circle cx="32" cy="32" r="4.5" fill="{TERRA}" stroke="none"/>'
    ),
    "retail_biscuits": (
        f'<rect x="8" y="21" width="48" height="24" rx="6" fill="{NILE}"/>'
        f'<path d="M12 25h40" stroke="{NILE_HI}" stroke-width="3" fill="none"/>'
        f'<circle cx="32" cy="33" r="8.5" fill="{BREAD}"/>'
        f'<circle cx="29" cy="31" r="1.4" fill="{INK}" stroke="none"/>'
        f'<circle cx="35" cy="31" r="1.4" fill="{INK}" stroke="none"/>'
        f'<circle cx="32" cy="36" r="1.4" fill="{INK}" stroke="none"/>'
    ),
    "retail_cake": (
        f'<rect x="10" y="22" width="44" height="28" rx="9" fill="{TERRA_HI}"/>'
        f'<rect x="10" y="32" width="44" height="9" fill="{CREAM_HI}"/>'
        f'<path d="M16 26h32" stroke="{BRASS_HI}" stroke-width="4" fill="none"/>'
        f'<circle cx="32" cy="18" r="5" fill="{CHILI}"/>'
    ),
    "retail_water": draw_bottle(WATER, WATER_HI, NILE_DK, CREAM_HI, f'<path d="M22 39q5-4 10 0t10 0" stroke="{NILE}" fill="none"/>'),
    "retail_soda": (
        f'<rect x="19" y="13" width="26" height="40" rx="6" fill="{SODA}"/>'
        f'<path d="M23 17v32" stroke="{SODA_HI}" stroke-width="4" fill="none"/>'
        f'<rect x="19" y="28" width="26" height="11" fill="{CREAM_HI}"/>'
        f'<path d="M22 33q5-4 10 0t10 0" stroke="{SODA}" fill="none"/>'
        f'<ellipse cx="32" cy="13" rx="12" ry="3.5" fill="{STEEL_HI}"/>'
    ),
    "shawarma_filling": (
        f'<path d="M11 32h42l-4 18q-2 4-7 4H22q-5 0-7-4z" fill="{STEEL_HI}"/>'
        f'<ellipse cx="32" cy="31" rx="19" ry="9" fill="{CHICKEN}"/>'
        f'<path d="M20 29l6 3m8-5 7 3m-16 5 9-1" stroke="{WOOD}" stroke-width="2.2" fill="none"/>'
        f'<circle cx="40" cy="29" r="3" fill="{PEPPER}" stroke="none"/>'
    ),
    "marinating_bowl": (
        f'<path d="M10 29h44l-5 19q-3 7-17 7T15 48z" fill="{NILE}"/>'
        f'<ellipse cx="32" cy="29" rx="22" ry="8.5" fill="{TERRA_HI}"/>'
        f'<path d="M20 28q12 6 24 0" stroke="{LIVER_DK}" stroke-width="2.2" fill="none"/>'
        f'<path d="M16 40q16 6 32 0" stroke="{NILE_HI}" fill="none"/>'
    ),
    "cooking_vessel": (
        f'<path d="M12 24h40l-3 29H15z" fill="{STEEL}"/>'
        f'<path d="M11 27H5v9h8m38-9h8v9h-8" fill="none" stroke="{WOOD_DK}" stroke-width="4"/>'
        f'<ellipse cx="32" cy="23" rx="22" ry="7" fill="{STEEL_HI}"/>'
        f'<path d="M27 16v-4h10v4" fill="{WOOD}"/>'
        f'<path d="M19 34v13" stroke="#ffffff" stroke-opacity="0.65" stroke-width="2.6" fill="none"/>'
    ),
    "frying_pan": (
        f'<path d="M40 31l18-10" stroke="{INK}" stroke-width="8.5"/>'
        f'<path d="M40 31l18-10" stroke="{WOOD}" stroke-width="4.8"/>'
        f'<circle cx="28" cy="36" r="19" fill="{IRON}"/>'
        f'<circle cx="28" cy="36" r="14.5" fill="{IRON_DK}"/>'
        f'<path d="M17 31a13 13 0 0 1 18-6" stroke="{IRON_HI}" stroke-width="2.5" fill="none"/>'
        f'<path d="M22 44a12 12 0 0 0 14-2" stroke="{STEEL_HI}" stroke-opacity="0.45" stroke-width="1.8" fill="none"/>'
    ),
    "stovetop_tea_pot": (
        f'<path d="M43 26q13 0 11 13-2 9-12 9" fill="none" stroke="{WOOD_DK}" stroke-width="5"/>'
        f'<path d="M18 39L6 21l7-3 12 12z" fill="{STEEL}"/>'
        f'<circle cx="30" cy="36" r="17" fill="{STEEL_HI}"/>'
        f'<path d="M20 30q0 12 6 18" stroke="#ffffff" stroke-opacity="0.7" stroke-width="3.5" fill="none"/>'
        f'<path d="M18 20h24" stroke="{INK}" stroke-width="3"/>'
        f'<circle cx="30" cy="16" r="4" fill="{WOOD}"/>'
    ),
    "kettle": (
        f'<path d="M43 27q12 0 10 12-2 9-12 9" fill="none" stroke="{WOOD_DK}" stroke-width="5"/>'
        f'<path d="M18 40L6 21l7-3 11 12z" fill="{COPPER}"/>'
        f'<circle cx="30" cy="36" r="17" fill="{COPPER}"/>'
        f'<path d="M21 29q-1 13 5 18" stroke="{COPPER_HI}" stroke-width="4" fill="none"/>'
        f'<ellipse cx="30" cy="20" rx="11" ry="3.5" fill="{BRASS}"/>'
        f'<circle cx="30" cy="14" r="3.8" fill="{BRASS_HI}"/>'
    ),
    "ful_pot": (
        f'<path d="M16 48q-6-10 3-20l3-9h20l3 9q9 10 3 20-5 7-16 7t-16-7z" fill="{COPPER}"/>'
        f'<path d="M22 28q-3 12 3 21" stroke="{COPPER_HI}" stroke-width="4" fill="none"/>'
        f'<ellipse cx="32" cy="19" rx="12" ry="4.5" fill="{BRASS}"/>'
        f'<ellipse cx="32" cy="14" rx="5" ry="3" fill="{BRASS_HI}"/>'
    ),
    "griddle": (
        f'<rect x="7" y="21" width="50" height="24" rx="5" fill="{IRON}"/>'
        f'<rect x="11" y="25" width="42" height="16" rx="3" fill="{IRON_DK}"/>'
        f'<path d="M19 25v16M27 25v16M35 25v16M43 25v16" stroke="{IRON_HI}" stroke-width="2.5"/>'
        f'<rect x="4" y="29" width="4" height="8" rx="1.5" fill="{WOOD}"/>'
        f'<rect x="56" y="29" width="4" height="8" rx="1.5" fill="{WOOD}"/>'
    ),
    "gas_burner": (
        f'<rect x="7" y="20" width="50" height="28" rx="6" fill="{STEEL_HI}"/>'
        f'<ellipse cx="30" cy="33" rx="14" ry="9" fill="{IRON_DK}"/>'
        f'<circle cx="30" cy="33" r="6" fill="#46a8e8"/>'
        f'<path d="M30 22v6M30 38v6M16 33h7M37 33h7" stroke="{IRON}" stroke-width="3.2"/>'
        f'<circle cx="49" cy="40" r="4" fill="{BRASS}"/>'
    ),
    "electric_hotplate": (
        f'<rect x="7" y="20" width="50" height="28" rx="6" fill="{CREAM}"/>'
        f'<ellipse cx="30" cy="33" rx="14" ry="9" fill="{IRON}"/>'
        f'<ellipse cx="30" cy="33" rx="9" ry="5.5" fill="{TERRA}" stroke="{FLAME_2}" stroke-width="1.8"/>'
        f'<circle cx="49" cy="40" r="4" fill="{BRASS}"/>'
    ),
    "gas_range": (
        f'<rect x="9" y="10" width="46" height="45" rx="5" fill="{STEEL}"/>'
        f'<ellipse cx="22" cy="18" rx="7.5" ry="4" fill="{IRON}"/>'
        f'<ellipse cx="42" cy="18" rx="7.5" ry="4" fill="{IRON}"/>'
        f'<rect x="15" y="33" width="34" height="16" rx="3" fill="{IRON_DK}"/>'
        f'<path d="M19 36h26" stroke="{CREAM_HI}" stroke-width="2.5"/>'
        f'<circle cx="22" cy="27" r="2.6" fill="{BRASS_HI}"/><circle cx="32" cy="27" r="2.6" fill="{BRASS_HI}"/><circle cx="42" cy="27" r="2.6" fill="{BRASS_HI}"/>'
    ),
    "oven": draw_oven(STEEL_HI, IRON_DK, glow=False),
    "gas_oven": draw_oven(STEEL, IRON_DK, glow=True),
    "baladi_oven": draw_oven(TERRA_HI, IRON_DK, glow=True, brick=True),
    "microwave": (
        f'<rect x="6" y="17" width="52" height="32" rx="5" fill="{CREAM}"/>'
        f'<rect x="11" y="23" width="28" height="20" rx="3" fill="{IRON_DK}"/>'
        f'<path d="M15 28h18" stroke="{NILE_HI}" stroke-opacity="0.4" stroke-width="2.5"/>'
        f'<rect x="44" y="23" width="9" height="8" rx="1.5" fill="{NILE_HI}"/>'
        f'<circle cx="48.5" cy="39" r="4" fill="{BRASS}"/>'
    ),
    "fryer": (
        f'<rect x="10" y="21" width="44" height="33" rx="5" fill="{STEEL}"/>'
        f'<rect x="14" y="24" width="36" height="13" rx="2" fill="{OIL}"/>'
        f'<path d="M18 19h28v13H18z" fill="none" stroke="{STEEL_DK}" stroke-width="2.4"/>'
        f'<path d="M24 19v13M32 19v13M40 19v13M18 25h28" stroke="{STEEL_HI}" stroke-width="1.6"/>'
        f'<path d="M46 19l11-9" stroke="{WOOD}" stroke-width="4"/>'
    ),
    "rotisserie": (
        f'<rect x="12" y="45" width="40" height="9" rx="3" fill="{STEEL_DK}"/>'
        f'<path d="M32 8v38" stroke="{STEEL_HI}" stroke-width="4"/>'
        f'<ellipse cx="32" cy="27" rx="13" ry="15" fill="{CHICKEN}"/>'
        f'<path d="M22 23q10 5 20 0M20 31q12 5 24 0" stroke="{WOOD}" stroke-width="2" fill="none"/>'
        f'<rect x="50" y="13" width="5" height="26" rx="2" fill="{FLAME_1}"/>'
    ),
    "fridge": (
        f'<rect x="17" y="7" width="30" height="50" rx="6" fill="{CREAM}"/>'
        f'<path d="M17 27h30" stroke="{INK}" stroke-width="2.2"/>'
        f'<path d="M23 15v7M23 33v11" stroke="{BRASS_DK}" stroke-width="3.2"/>'
        f'<path d="M42 12v39" stroke="#ffffff" stroke-opacity="0.55" stroke-width="2.5"/>'
    ),
    "display_cooler": (
        f'<rect x="14" y="7" width="36" height="50" rx="5" fill="{NILE}"/>'
        f'<rect x="19" y="13" width="26" height="36" rx="3" fill="{WATER_HI}"/>'
        f'<path d="M19 26h26M19 38h26" stroke="{STEEL_DK}" stroke-width="2"/>'
        f'<rect x="22" y="18" width="6" height="8" rx="1.5" fill="{SODA}"/>'
        f'<rect x="30" y="18" width="6" height="8" rx="1.5" fill="{WATER}"/>'
        f'<rect x="25" y="30" width="6" height="8" rx="1.5" fill="{BRASS}"/>'
        f'<rect x="34" y="30" width="6" height="8" rx="1.5" fill="{OLIVE_HI}"/>'
    ),
    "fan": (
        f'<circle cx="32" cy="27" r="17" fill="#e6f2f0"/>'
        f'<path d="M32 27L32 13M32 27L44 34M32 27L20 34" stroke="{NILE}" stroke-width="6.5"/>'
        f'<circle cx="32" cy="27" r="4.5" fill="{BRASS}"/>'
        f'<path d="M32 44v9M21 54h22" stroke="{STEEL_DK}" stroke-width="3.5"/>'
    ),
    "radio": (
        f'<path d="M42 19L55 8" stroke="{STEEL_HI}" stroke-width="2.4"/>'
        f'<rect x="8" y="21" width="48" height="30" rx="6" fill="{WOOD}"/>'
        f'<path d="M12 25h40" stroke="{WOOD_HI}" stroke-width="2.5"/>'
        f'<circle cx="24" cy="36" r="9.5" fill="{WOOD_DK}" stroke="{BRASS}"/>'
        f'<rect x="38" y="29" width="13" height="6" rx="1.5" fill="{BRASS_HI}"/>'
        f'<circle cx="44.5" cy="42" r="3.5" fill="{BRASS}"/>'
    ),
    "counter": (
        f'<rect x="6" y="19" width="52" height="12" rx="3" fill="{WOOD_HI}"/>'
        f'<rect x="10" y="31" width="44" height="23" rx="2" fill="{WOOD}"/>'
        f'<path d="M32 31v23M22 40h2M40 40h2" stroke="{WOOD_DK}" stroke-width="2.5"/>'
    ),
    "desk": (
        f'<rect x="6" y="20" width="52" height="10" rx="3" fill="{WOOD_HI}"/>'
        f'<rect x="11" y="30" width="7" height="24" fill="{WOOD_DK}"/>'
        f'<rect x="46" y="30" width="7" height="24" fill="{WOOD_DK}"/>'
        f'<rect x="38" y="30" width="14" height="10" rx="1.5" fill="{WOOD}"/>'
    ),
    "table": (
        f'<rect x="6" y="20" width="52" height="10" rx="4" fill="{NILE_HI}"/>'
        f'<path d="M14 30v23M50 30v23" stroke="{NILE_DK}" stroke-width="5"/>'
    ),
    "snack_shelf": (
        f'<rect x="11" y="9" width="42" height="47" rx="3" fill="{WOOD}"/>'
        f'<path d="M13 24h38M13 39h38" stroke="{WOOD_DK}" stroke-width="3.5"/>'
        f'<rect x="17" y="14" width="9" height="10" rx="1.5" fill="{BRASS}"/>'
        f'<rect x="29" y="14" width="9" height="10" rx="1.5" fill="{TERRA}"/>'
        f'<rect x="40" y="14" width="7" height="10" rx="1.5" fill="{NILE_HI}"/>'
        f'<rect x="18" y="29" width="10" height="10" rx="1.5" fill="{OLIVE_HI}"/>'
        f'<rect x="33" y="29" width="10" height="10" rx="1.5" fill="{SODA}"/>'
    ),
    "chair": (
        f'<rect x="17" y="11" width="30" height="20" rx="5" fill="{WOOD_HI}"/>'
        f'<rect x="14" y="31" width="36" height="9" rx="3" fill="{WOOD}"/>'
        f'<path d="M19 40l-2 15M45 40l2 15" stroke="{WOOD_DK}" stroke-width="4.5"/>'
    ),
    "bed": (
        f'<rect x="7" y="28" width="50" height="19" rx="5" fill="{NILE}"/>'
        f'<rect x="28" y="28" width="29" height="19" rx="4" fill="{NILE_HI}"/>'
        f'<rect x="11" y="21" width="16" height="10" rx="4" fill="{CREAM_HI}"/>'
        f'<path d="M9 17v36M55 24v29" stroke="{WOOD_DK}" stroke-width="5"/>'
    ),
}

# ---------------------------------------------------------------------------
# 2. 8 Cooked Egyptian Dishes (Row 8, y=512..576, 64x64 each)
# ---------------------------------------------------------------------------
FOODS_ART: dict[str, str] = {
    "tea": (
        f'<ellipse cx="32" cy="52" rx="22" ry="6.5" fill="{CREAM_HI}"/>'
        f'<rect x="18" y="19" width="28" height="31" rx="4" fill="#d7edf0"/>'
        f'<rect x="20" y="28" width="24" height="20" rx="2" fill="{TEA}"/>'
        f'<rect x="22" y="28" width="5.5" height="19" fill="{TEA_HI}" stroke="none"/>'
        f'<rect x="20" y="25" width="24" height="4" fill="{TEA_HI}" stroke="none"/>'
        f'<path d="M38 35l10-25" stroke="{BRASS_HI}" stroke-width="3.2"/>'
        f'<path d="M24 21q-4-3-1-7 5 1 1 7" fill="{OLIVE_HI}" stroke="{OLIVE_DK}" stroke-width="1.2"/>'
        + steam((26, 35), 14, 7)
    ),
    "kebda": (
        f'<ellipse cx="32" cy="50" rx="23" ry="6" fill="{CREAM}"/>'
        f'<rect x="9" y="28" width="46" height="22" rx="11" fill="{BREAD}"/>'
        f'<path d="M13 33h38" stroke="{BREAD_HI}" stroke-width="3" fill="none"/>'
        f'<ellipse cx="32" cy="29" rx="18" ry="8" fill="{LIVER}"/>'
        f'<ellipse cx="22" cy="28" rx="5.5" ry="3.5" fill="{PEPPER_HI}"/>'
        f'<ellipse cx="39" cy="26" rx="5.5" ry="3.5" fill="{PEPPER}"/>'
        f'<circle cx="46" cy="30" r="4.5" fill="{BRASS_HI}"/>'
        + steam((25, 39), 18, 7)
    ),
    "shawarma": (
        f'<ellipse cx="32" cy="51" rx="23" ry="6" fill="{CREAM_HI}"/>'
        f'<path d="M10 34l38-15q8 0 8 10t-8 12L12 50z" fill="{BREAD_HI}"/>'
        f'<path d="M14 48l34-13" stroke="{BREAD_DK}" stroke-width="1.8"/>'
        f'<ellipse cx="14" cy="40" rx="8" ry="10" fill="{CHICKEN}"/>'
        f'<path d="M10 38q4-4 8 0" stroke="{CREAM_HI}" stroke-width="3" fill="none"/>'
        f'<circle cx="15" cy="42" r="2.2" fill="{PEPPER_HI}" stroke="none"/>'
        f'<path d="M24 31l16-6" stroke="{CREAM_HI}" stroke-width="3" fill="none"/>'
        f'<path d="M28 24l18 22H26z" fill="{CREAM_HI}" fill-opacity="0.9"/>'
    ),
    "potato_fried": (
        f'<ellipse cx="32" cy="49" rx="24" ry="8" fill="{CREAM_HI}"/>'
        f'<rect x="15" y="21" width="7" height="27" rx="2.5" fill="{POTATO_HI}" transform="rotate(-12 18 34)"/>'
        f'<rect x="23" y="16" width="7" height="32" rx="2.5" fill="{OIL}" transform="rotate(-4 26 32)"/>'
        f'<rect x="32" y="14" width="7" height="34" rx="2.5" fill="{POTATO_HI}" transform="rotate(5 35 31)"/>'
        f'<rect x="41" y="20" width="7" height="28" rx="2.5" fill="{OIL}" transform="rotate(14 44 34)"/>'
        f'<path d="M16 42h32l-4 10H20z" fill="{TERRA}"/>'
    ),
    "potato_baked": (
        f'<path d="M9 32h46l-5 19q-3 5-18 5T14 51z" fill="{TERRA}"/>'
        f'<ellipse cx="24" cy="31" rx="12" ry="8" fill="{POTATO}"/>'
        f'<ellipse cx="40" cy="31" rx="12" ry="8" fill="{POTATO_HI}"/>'
        f'<circle cx="29" cy="27" r="2.8" fill="{OLIVE_HI}" stroke="none"/>'
        f'<circle cx="38" cy="29" r="2.8" fill="{BRASS_HI}" stroke="none"/>'
        + steam((24, 38), 19, 8)
    ),
    "kebda_pane": (
        f'<ellipse cx="32" cy="50" rx="23" ry="6" fill="{CREAM}"/>'
        f'<rect x="9" y="30" width="46" height="20" rx="10" fill="{BREAD}"/>'
        f'<rect x="15" y="20" width="34" height="16" rx="7" fill="{BRASS}"/>'
        f'<path d="M20 24h24" stroke="{BRASS_HI}" stroke-width="3" fill="none"/>'
        f'<path d="M18 33q14 5 28 0" stroke="{PEPPER_HI}" stroke-width="3.2" fill="none"/>'
        + steam((26, 38), 15, 7)
    ),
    "ful": (
        f'<ellipse cx="32" cy="41" rx="25" ry="14" fill="{CREAM_HI}"/>'
        f'<ellipse cx="32" cy="37" rx="18" ry="10" fill="{FUL}"/>'
        f'<ellipse cx="27" cy="35" rx="7" ry="3.5" fill="{OIL_HI}" stroke="none"/>'
        f'<path d="M22 39q10 5 20 0" stroke="{CREAM_HI}" stroke-width="2" fill="none"/>'
        f'<ellipse cx="44" cy="32" rx="6" ry="5" fill="{BRASS_HI}"/>'
        f'<circle cx="22" cy="33" r="2.2" fill="{OLIVE_HI}" stroke="none"/>'
        + steam((26, 36), 21, 8)
    ),
    "sausage": (
        f'<ellipse cx="32" cy="50" rx="23" ry="6" fill="{CREAM}"/>'
        f'<rect x="9" y="29" width="46" height="21" rx="10" fill="{BREAD_HI}"/>'
        f'<ellipse cx="21" cy="29" rx="8" ry="6.5" fill="{SAUSAGE}"/>'
        f'<ellipse cx="32" cy="27" rx="8" ry="6.5" fill="{SAUSAGE_HI}"/>'
        f'<ellipse cx="43" cy="29" rx="8" ry="6.5" fill="{SAUSAGE}"/>'
        f'<circle cx="26" cy="33" r="3" fill="{PEPPER_HI}" stroke="none"/>'
        f'<circle cx="38" cy="33" r="3" fill="{CHILI_HI}" stroke="none"/>'
        + steam((26, 38), 16, 7)
    ),
}

# ---------------------------------------------------------------------------
# 3. 31 Extra UI Icons (ui_icons_extra.svg: 384x192, 8x4 of 48x48)
# ---------------------------------------------------------------------------
EXTRA_UI_KEYS = [
    "pause", "play", "save", "close", "check", "mute", "sound", "dawn",
    "morning", "noon", "evening", "night", "flame_off", "flame_low", "flame_med", "flame_high",
    "cut", "stir", "pour", "sparkle", "warn", "info", "walls", "floor",
    "decor", "camera", "cat_all", "cat_ingredient", "cat_prepared", "cat_equipment", "arrow_swap",
]

EXTRA_UI_ART: dict[str, str] = {
    "pause": f'<rect x="12" y="10" width="9" height="28" rx="3" fill="{INK}"/><rect x="27" y="10" width="9" height="28" rx="3" fill="{INK}"/>',
    "play": f'<path d="M15 9l24 15-24 15z" fill="{OLIVE}"/>',
    "save": (
        f'<rect x="9" y="9" width="30" height="30" rx="4" fill="{NILE}"/>'
        f'<rect x="15" y="9" width="18" height="12" rx="1.5" fill="{CREAM_HI}"/>'
        f'<rect x="27" y="11" width="4" height="7" fill="{NILE_DK}" stroke="none"/>'
        f'<rect x="15" y="27" width="18" height="12" rx="1.5" fill="{CREAM}"/>'
    ),
    "close": f'<path d="M13 13l22 22M35 13L13 35" stroke="{TERRA}" stroke-width="5"/>',
    "check": f'<path d="M10 25l9 10 19-22" fill="none" stroke="{OLIVE}" stroke-width="5.2"/>',
    "mute": (
        f'<path d="M9 19h8l10-8v26l-10-8H9z" fill="{STEEL_HI}"/>'
        f'<path d="M32 19l9 10M41 19l-9 10" stroke="{TERRA}" stroke-width="3.6"/>'
    ),
    "sound": (
        f'<path d="M9 19h8l10-8v26l-10-8H9z" fill="{STEEL_HI}"/>'
        f'<path d="M33 17q5 7 0 14M38 12q8 12 0 24" fill="none" stroke="{NILE}" stroke-width="3"/>'
    ),
    "dawn": (
        f'<path d="M10 30h28" stroke="{NILE}" stroke-width="3"/>'
        f'<path d="M15 30a9 9 0 0 1 18 0z" fill="{TERRA_HI}"/>'
        f'<path d="M24 11v6M12 19l4 4M36 19l-4 4" stroke="{BRASS}" stroke-width="2.6"/>'
    ),
    "morning": (
        f'<circle cx="24" cy="24" r="9" fill="{BRASS_HI}"/>'
        f'<path d="M24 8v4M24 36v4M8 24h4M36 24h4M12.5 12.5l3 3M32.5 32.5l3 3M35.5 12.5l-3 3M15.5 32.5l-3 3" stroke="{BRASS}" stroke-width="2.6"/>'
    ),
    "noon": (
        f'<circle cx="24" cy="24" r="10.5" fill="{BRASS}"/>'
        f'<circle cx="24" cy="24" r="7" fill="{BRASS_HI}" stroke="none"/>'
        f'<path d="M24 6v4M24 38v4M6 24h4M38 24h4M11 11l3 3M34 34l3 3M37 11l-3 3M14 34l-3 3" stroke="{TERRA_HI}" stroke-width="2.8"/>'
    ),
    "evening": (
        f'<path d="M9 32h30" stroke="{NILE_DK}" stroke-width="3"/>'
        f'<path d="M14 32a10 10 0 0 1 20 0z" fill="{TERRA}"/>'
        f'<path d="M16 37h16" stroke="{BRASS_HI}" stroke-width="2.4"/>'
    ),
    "night": (
        f'<path d="M29 11a13 13 0 1 0 8 23 11 11 0 0 1-8-23z" fill="{BRASS_HI}"/>'
        f'<circle cx="34" cy="14" r="2.2" fill="{BRASS_HI}" stroke="none"/>'
        f'<circle cx="39" cy="21" r="1.4" fill="{CREAM_HI}" stroke="none"/>'
    ),
    "flame_off": f'<path d="M24 12q10 11 10 19a10 10 0 0 1-20 0q0-8 10-19z" fill="{STEEL_HI}"/>',
    "flame_low": (
        f'<path d="M24 20q8 8 8 13a8 8 0 0 1-16 0q0-5 8-13z" fill="{FLAME_1}"/>'
        f'<path d="M24 26q4 4 4 7a4 4 0 0 1-8 0q0-3 4-7z" fill="{FLAME_3}" stroke="none"/>'
    ),
    "flame_med": (
        f'<path d="M24 12q10 11 10 18a10 10 0 0 1-20 0q0-7 10-18z" fill="{FLAME_1}"/>'
        f'<path d="M24 21q6 6 6 10a6 6 0 0 1-12 0q0-4 6-10z" fill="{FLAME_2}" stroke="none"/>'
        f'<path d="M24 27q3 3 3 6a3 3 0 0 1-6 0q0-3 3-6z" fill="{FLAME_3}" stroke="none"/>'
    ),
    "flame_high": (
        f'<path d="M24 7q13 13 13 22a13 13 0 0 1-26 0q0-9 13-22z" fill="{FLAME_1}"/>'
        f'<path d="M24 16q8 9 8 14a8 8 0 0 1-16 0q0-5 8-14z" fill="{FLAME_2}" stroke="none"/>'
        f'<path d="M24 25q4 4 4 7a4 4 0 0 1-8 0q0-3 4-7z" fill="{FLAME_3}" stroke="none"/>'
    ),
    "cut": (
        f'<path d="M10 38l11-11" stroke="{WOOD}" stroke-width="6"/>'
        f'<path d="M18 25l19-16 4 6-14 17z" fill="{STEEL_HI}"/>'
    ),
    "stir": (
        f'<ellipse cx="24" cy="31" rx="14" ry="8" fill="none" stroke="{NILE}" stroke-width="3"/>'
        f'<path d="M24 31L36 10" stroke="{WOOD}" stroke-width="4"/>'
        f'<ellipse cx="22" cy="31" rx="5.5" ry="3.2" fill="{STEEL_HI}"/>'
    ),
    "pour": (
        f'<path d="M10 15h17v13q0 4-4 4H14q-4 0-4-4z" fill="{COPPER}"/>'
        f'<path d="M27 21l9 4v14" fill="none" stroke="{TEA}" stroke-width="3.5"/>'
        f'<ellipse cx="36" cy="40" rx="5" ry="2.6" fill="{TEA}"/>'
    ),
    "sparkle": (
        f'<path d="M17 26l-3 15 6-3 4 4 1-14z" fill="{TERRA}"/>'
        f'<path d="M31 26l3 15-6-3-4 4-1-14z" fill="{TERRA_HI}"/>'
        f'<circle cx="24" cy="19" r="11.5" fill="{BRASS}" stroke="{BRASS_DK}" stroke-width="2.2"/>'
        f'<circle cx="24" cy="19" r="7.5" fill="{BRASS_HI}" stroke="{BRASS_DK}" stroke-width="1.2"/>'
        f'<path d="M24 23.2c-4.2-2.6-5.2-5.6-3.1-7.2 1.3-1 2.5-.2 3.1.9.6-1.1 1.8-1.9 3.1-.9 2.1 1.6 1.1 4.6-3.1 7.2z" fill="{TERRA}" stroke="none"/>'
    ),
    "warn": (
        f'<path d="M24 9l16 29H8z" fill="{BRASS_HI}"/>'
        f'<path d="M24 19v9" stroke="{INK}" stroke-width="3.4"/>'
        f'<circle cx="24" cy="33" r="2.2" fill="{INK}" stroke="none"/>'
    ),
    "info": (
        f'<circle cx="24" cy="24" r="15" fill="{NILE}"/>'
        f'<circle cx="24" cy="15.5" r="2.4" fill="{CREAM_HI}" stroke="none"/>'
        f'<path d="M24 22v11" stroke="{CREAM_HI}" stroke-width="3.6"/>'
    ),
    "walls": (
        f'<rect x="9" y="12" width="30" height="24" rx="2" fill="{SAND}"/>'
        f'<path d="M9 20h30M9 28h30M24 12v8M16 20v8M32 20v8M24 28v8" stroke="{TERRA}" stroke-width="2"/>'
    ),
    "floor": (
        f'<rect x="9" y="9" width="15" height="15" fill="{NILE_HI}"/><rect x="24" y="9" width="15" height="15" fill="{CREAM_HI}"/>'
        f'<rect x="9" y="24" width="15" height="15" fill="{CREAM_HI}"/><rect x="24" y="24" width="15" height="15" fill="{NILE_HI}"/>'
    ),
    "decor": (
        f'<rect x="11" y="18" width="26" height="14" rx="4" fill="{NILE_HI}"/>'
        f'<rect x="9" y="26" width="30" height="10" rx="3" fill="{WOOD}"/>'
        f'<path d="M13 36v5M35 36v5" stroke="{WOOD_DK}" stroke-width="3.5"/>'
    ),
    "camera": (
        f'<rect x="8" y="15" width="32" height="23" rx="5" fill="{IRON}"/>'
        f'<path d="M16 15l4-5h8l4 5z" fill="{IRON_HI}"/>'
        f'<circle cx="24" cy="26.5" r="7.5" fill="{NILE_HI}"/>'
        f'<circle cx="21.5" cy="24" r="2" fill="#ffffff" stroke="none"/>'
    ),
    "cat_all": (
        f'<rect x="9" y="9" width="13" height="13" rx="3" fill="{BRASS}"/>'
        f'<rect x="26" y="9" width="13" height="13" rx="3" fill="{TERRA_HI}"/>'
        f'<rect x="9" y="26" width="13" height="13" rx="3" fill="{NILE_HI}"/>'
        f'<rect x="26" y="26" width="13" height="13" rx="3" fill="{OLIVE_HI}"/>'
    ),
    "cat_ingredient": (
        f'<path d="M24 16q-10-8-14 2-4 10 3 19 6 8 11 2 6 6 12-2 7-9 3-19-4-10-15-2" fill="{PEPPER}"/>'
        f'<path d="M24 16q-1-7 6-8" stroke="{OLIVE_DK}" stroke-width="3.5" fill="none"/>'
    ),
    "cat_prepared": (
        f'<ellipse cx="24" cy="31" rx="16" ry="9" fill="{CREAM_HI}"/>'
        f'<ellipse cx="24" cy="25" rx="11" ry="7" fill="{BREAD}"/>'
        f'<path d="M18 15q-2-3 0-6M29 14q-2-3 0-6" stroke="{WOOD}" stroke-width="2" fill="none"/>'
    ),
    "cat_equipment": (
        f'<path d="M31 25l10-7" stroke="{WOOD}" stroke-width="4.5"/>'
        f'<circle cx="21" cy="28" r="12" fill="{IRON}"/>'
        f'<circle cx="21" cy="28" r="8.5" fill="{IRON_DK}"/>'
    ),
    "arrow_swap": (
        f'<path d="M10 18h27l-6-6M37 18l-6 6" fill="none" stroke="{NILE}" stroke-width="3.2"/>'
        f'<path d="M38 30H11l6-6M11 30l6 6" fill="none" stroke="{TERRA}" stroke-width="3.2"/>'
    ),
}


def build_extra_ui_svg() -> None:
    cols, cell = 8, 48
    rows = 4
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{cols*cell}" height="{rows*cell}" viewBox="0 0 {cols*cell} {rows*cell}">']
    for i, key in enumerate(EXTRA_UI_KEYS):
        parts.append(g_cell(i, cols, cell, EXTRA_UI_ART[key], S_UI))
    parts.append("</svg>\n")
    (OUT_DIR / "ui_icons_extra.svg").write_text("".join(parts), encoding="utf-8")
    print(f"WROTE ui_icons_extra.svg ({len(EXTRA_UI_KEYS)} icons, {cols*cell}x{rows*cell})")


def build_items_svg() -> None:
    cols, cell = 8, 64
    rows = 9
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{cols*cell}" height="{rows*cell}" viewBox="0 0 {cols*cell} {rows*cell}">']
    items_manifest: dict[str, list[int]] = {}
    foods_manifest: dict[str, list[int]] = {}

    for i, item_id in enumerate(ITEM_IDS):
        parts.append(g_cell(i, cols, cell, ITEMS_ART[item_id], S_ITEM))
        items_manifest[item_id] = [(i % cols) * cell, (i // cols) * cell, cell, cell]

    for i, food_id in enumerate(FOOD_IDS):
        idx = 64 + i
        parts.append(g_cell(idx, cols, cell, FOODS_ART[food_id], S_ITEM))
        foods_manifest[food_id] = [(idx % cols) * cell, (idx // cols) * cell, cell, cell]

    parts.append("</svg>\n")
    (OUT_DIR / "items_atlas_v2.svg").write_text("".join(parts), encoding="utf-8")

    manifest = {
        "version": 2,
        "items_atlas": "res://assets/ui/nile/items_atlas_v2.svg",
        "extra_ui_atlas": "res://assets/ui/nile/ui_icons_extra.svg",
        "cell_size": [cell, cell],
        "columns": cols,
        "items": items_manifest,
        "foods": foods_manifest,
        "ui_extra": {k: [(i % 8) * 48, (i // 8) * 48, 48, 48] for i, k in enumerate(EXTRA_UI_KEYS)},
    }
    (OUT_DIR / "items_svg_manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"WROTE items_atlas_v2.svg ({len(items_manifest)} items + {len(foods_manifest)} foods, {cols*cell}x{rows*cell})")


def build_clock_svg() -> None:
    """Stitch 64x64 Sun-and-Nile circular clock dial (Dusk sky, Nile wave, dashed amber arc, Espresso Ink rim)."""
    svg = (
        '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
        '<defs>'
        '<clipPath id="dialClip"><circle cx="32" cy="31" r="27"/></clipPath>'
        '</defs>'
        # Tactile 2px bottom Espresso Ink shadow rim
        '<circle cx="32" cy="33" r="29" fill="#201B0C"/>'
        # Outer Espresso Ink ring + Deep Corniche Dusk sky disc
        '<circle cx="32" cy="31" r="28.5" fill="#1D303A" stroke="#201B0C" stroke-width="2.5"/>'
        '<g clip-path="url(#dialClip)">'
        # Subtle upper dusk sky zenith glow
        '<circle cx="32" cy="18" r="22" fill="#243A45" fill-opacity="0.65"/>'
        # Dashed Amber Lantern sun arc across the sky
        '<path d="M10 38 A24 24 0 0 1 54 38" fill="none" stroke="#F2A93B" stroke-width="2.2" stroke-dasharray="4 3" stroke-linecap="round"/>'
        # Emblematic Sun disc perched along the arc with Espresso Ink outline
        '<circle cx="44" cy="20" r="6" fill="#F2A93B" stroke="#201B0C" stroke-width="2"/>'
        '<circle cx="42.5" cy="18.5" r="1.8" fill="#FFDF9A"/>'
        # Nile River wave band across lower dial
        '<path d="M4 40 Q18 35 32 40 T60 40 L60 60 L4 60 Z" fill="#1F6E78" stroke="#201B0C" stroke-width="2" stroke-linejoin="round"/>'
        # Gentle shimmering Nile water highlight
        '<path d="M12 45 Q22 42 32 45 T52 45" fill="none" stroke="#8BD2DD" stroke-width="1.6" stroke-linecap="round" stroke-opacity="0.75"/>'
        '<path d="M18 51 Q26 49 34 51 T48 51" fill="none" stroke="#8BD2DD" stroke-width="1.3" stroke-linecap="round" stroke-opacity="0.5"/>'
        '</g>'
        # Crisp outer rim and subtle brass cardinal ticks
        '<circle cx="32" cy="31" r="28.5" fill="none" stroke="#201B0C" stroke-width="2.5"/>'
        '<circle cx="32" cy="5.5" r="1.8" fill="#F2A93B" stroke="#201B0C" stroke-width="1"/>'
        '<path d="M6.5 31h3M54.5 31h3" stroke="#FDF4DC" stroke-width="1.6" stroke-linecap="round" stroke-opacity="0.65"/>'
        '</svg>\n'
    )
    (OUT_DIR / "clock.svg").write_text(svg, encoding="utf-8")
    print("WROTE clock.svg (64x64 Stitch Sun-and-Nile dial)")


if __name__ == "__main__":
    build_clock_svg()
    build_extra_ui_svg()
    build_items_svg()
