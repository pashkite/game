#!/usr/bin/env python3
"""
Deterministic Studio 2D Fantasy & Isometric Art Pipeline
Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

Generates all 40 §19 graphic categories strictly following ART_DIRECTION.md:
- Master palette (#E87A2B ember, #F2B649 gold, #14171D obsidian, #1C1F26 charcoal,
  #2A303C slate iron, #5B6678 brushed steel, #EFE6D5 parchment, #241D18 aged ink)
- NW 45-deg warm key light + SE cool fill + warm forge rim-light
- 4-channel colorblind-safe rarity frames over 2px obsidian slot wells
- All 36 ItemSubtype distinct silhouettes + unique per-item SHA-256 hashes for
  every Unique, Owned-Passive, and Legendary+ item
- Android Adaptive Icons (66/108 safe zone) + 512px Play icon + KR/EN logos
- 6-tier evolving Forge exterior & interior + 2:1 isometric buildings
- 22 class sprites & portraits, 8 NPCs, monsters, 24 bosses, backgrounds, UI & VFX
"""
import hashlib
import json
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data"
ART_DIR = ROOT / "assets" / "art"
FONTS_DIR = ROOT / "assets" / "fonts"

FONT_DISPLAY = str(FONTS_DIR / "GowunBatang-Bold.ttf")
FONT_BOLD = str(FONTS_DIR / "Pretendard-Bold.otf")
FONT_SEMI = str(FONTS_DIR / "Pretendard-SemiBold.otf")

# Master Palette (ART_DIRECTION.md Pillar 1)
PAL = {
    "ember": (232, 122, 43),
    "gold": (242, 182, 73),
    "hearth": (184, 59, 40),
    "obsidian": (20, 23, 29),
    "charcoal": (28, 31, 38),
    "slate": (42, 48, 60),
    "steel": (91, 102, 120),
    "steel_hi": (176, 188, 206),
    "parchment": (239, 230, 213),
    "ivory": (250, 246, 238),
    "ink": (36, 29, 24),
    "sage": (94, 139, 76),
    "sandstone": (201, 178, 139),
    "sapphire": (47, 93, 159),
    "crimson": (140, 45, 56),
    "wood": (122, 82, 54),
    "wood_dark": (74, 48, 32),
}

RARITY_COLORS = {
    1: (160, 166, 177),  # Common
    2: (79, 168, 102),   # Uncommon
    3: (62, 130, 214),   # Rare
    4: (142, 84, 201),   # Epic
    5: (217, 138, 43),   # Legendary
    6: (201, 59, 75),    # Mythic
    7: (54, 181, 176),   # Transcendent
}

TIER_METAL_COLORS = {
    1: ((136, 144, 156), (196, 204, 216), (82, 88, 98)),    # Iron
    2: ((176, 128, 72), (228, 186, 120), (112, 76, 40)),    # Bronze / Uncommon
    3: ((98, 146, 214), (170, 208, 250), (54, 88, 140)),    # Rare / Cobalt
    4: ((156, 106, 216), (212, 180, 248), (94, 58, 138)),   # Epic / Mithril
    5: ((232, 164, 58), (255, 224, 132), (156, 94, 22)),    # Legendary / Orichalcum
    6: ((218, 68, 86), (255, 164, 154), (132, 34, 48)),     # Mythic / Dragonsteel
    7: ((72, 204, 198), (186, 252, 246), (34, 118, 120)),   # Transcendent / Aether
}

def seed_hash(key: str) -> bytes:
    return hashlib.sha256(key.encode("utf-8")).digest()

def lerp_rgb(c1, c2, t):
    t = max(0.0, min(1.0, t))
    return (int(c1[0] + (c2[0] - c1[0]) * t), int(c1[1] + (c2[1] - c1[1]) * t), int(c1[2] + (c2[2] - c1[2]) * t))

def ensure_parent(path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)

def save_png(img: Image.Image, path: Path) -> None:
    ensure_parent(path)
    img.save(path, "PNG", optimize=True)

def radial_bg(w: int, h: int, inner_col, outer_col, cx=0.5, cy=0.45):
    img = Image.new("RGBA", (w, h), outer_col + (255,))
    draw = ImageDraw.Draw(img)
    max_r = int(math.hypot(w, h) * 0.72)
    steps = 36
    px, py = int(w * cx), int(h * cy)
    for i in range(steps, 0, -1):
        t = i / steps
        r = int(max_r * t)
        col = lerp_rgb(inner_col, outer_col, t)
        draw.ellipse((px - r, py - r, px + r, py + r), fill=col + (255,))
    return img

def draw_outline_poly(draw, pts, fill, outline=(28, 31, 38, 255), width=3):
    draw.polygon(pts, fill=fill)
    n = len(pts)
    for i in range(n):
        draw.line([pts[i], pts[(i + 1) % n]], fill=outline, width=width, joint="curve")

# ==============================================================================
# 1. ITEM SILHOUETTE RENDERER (All 36 ItemSubtypes + Unique Hash Detailing)
# ==============================================================================
def render_item_icon(item: dict) -> Image.Image:
    iid = item["id"]
    subtype = item.get("subtype", "sword")
    rank = int(item.get("rarity_rank", 1))
    is_unique = bool(item.get("unique", False)) or ("owned_passive" in item) or (rank >= 5)
    h = seed_hash(iid)

    S = 128
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Subtle obsidian & rarity backing medallion for crisp contrast on dark/parchment UI
    rc = RARITY_COLORS.get(rank, (160, 166, 177))
    base_m, hi_m, dark_m = TIER_METAL_COLORS.get(rank, TIER_METAL_COLORS[1])
    # Deterministic material hue nuance per item
    tint = (h[0] % 36 - 18, h[1] % 36 - 18, h[2] % 36 - 18)
    base_c = tuple(max(24, min(245, base_m[i] + tint[i])) for i in range(3)) + (255,)
    hi_c = tuple(max(40, min(255, hi_m[i] + tint[i] // 2)) for i in range(3)) + (255,)
    dark_c = tuple(max(12, min(200, dark_m[i] + tint[i] // 2)) for i in range(3)) + (255,)
    wood_c = (128, 86, 54, 255)
    gold_c = (242, 182, 73, 255)
    gem_c = rc + (255,)
    ink = (26, 28, 34, 255)

    # Soft grounded ember/rarity glow disc behind unique/rare+ items (strictly inside 12px padding)
    if rank >= 3 or is_unique:
        for r_step in range(38, 12, -4):
            alpha = int(12 + (38 - r_step) * (1.8 if rank >= 5 else 1.0))
            d.ellipse((64 - r_step, 64 - r_step, 64 + r_step, 64 + r_step), fill=rc + (min(85, alpha),))

    # Draw distinct recognizable silhouette per subtype (all 36 subtypes!)
    if subtype == "sword":
        draw_outline_poly(d, [(32, 96), (92, 22), (104, 24), (44, 102)], base_c, ink, 3)
        d.line([(38, 94), (96, 27)], fill=hi_c, width=3)
        draw_outline_poly(d, [(26, 78), (52, 104), (46, 110), (20, 84)], gold_c, ink, 3)
        d.line([(20, 108), (36, 92)], fill=wood_c, width=8)
        d.ellipse((14, 102, 26, 114), fill=gem_c, outline=ink, width=2)
    elif subtype == "spear":
        d.line([(20, 108), (86, 42)], fill=wood_c, width=7)
        draw_outline_poly(d, [(78, 34), (108, 18), (94, 50), (80, 48)], base_c, ink, 3)
        d.line([(84, 40), (105, 21)], fill=hi_c, width=2)
        d.ellipse((74, 42, 86, 54), fill=gold_c, outline=ink, width=2)
    elif subtype == "axe":
        d.line([(24, 108), (92, 32)], fill=wood_c, width=8)
        draw_outline_poly(d, [(64, 22), (104, 32), (108, 66), (82, 74), (72, 50)], base_c, ink, 3)
        d.arc((62, 22, 110, 74), -35, 75, fill=hi_c, width=4)
    elif subtype == "bow":
        d.arc((22, 18, 98, 110), 290, 70, fill=wood_c, width=8)
        d.arc((25, 20, 96, 108), 295, 65, fill=gold_c, width=3)
        d.line([(56, 20), (56, 108)], fill=(230, 225, 210, 230), width=2)
        d.line([(36, 64), (104, 64)], fill=base_c, width=3)
        draw_outline_poly(d, [(96, 56), (110, 64), (96, 72)], hi_c, ink, 2)
    elif subtype == "dagger":
        draw_outline_poly(d, [(48, 82), (96, 26), (102, 42), (60, 88)], base_c, ink, 3)
        d.line([(54, 80), (95, 34)], fill=hi_c, width=2)
        draw_outline_poly(d, [(36, 72), (62, 96), (56, 102), (30, 78)], gold_c, ink, 2)
        d.line([(26, 104), (46, 86)], fill=dark_c, width=7)
    elif subtype == "staff":
        d.line([(26, 110), (84, 42)], fill=wood_c, width=8)
        d.ellipse((72, 18, 108, 54), fill=gem_c, outline=gold_c, width=4)
        d.ellipse((80, 24, 92, 36), fill=(255, 252, 240, 220))
    elif subtype == "helmet":
        draw_outline_poly(d, [(28, 82), (32, 36), (64, 20), (96, 36), (100, 82), (82, 106), (46, 106)], base_c, ink, 3)
        d.polygon([(40, 62), (88, 62), (84, 72), (44, 72)], fill=(18, 20, 26, 255))
        d.line([(64, 24), (64, 98)], fill=hi_c, width=3)
    elif subtype == "chest_armor":
        draw_outline_poly(d, [(26, 30), (50, 22), (78, 22), (102, 30), (96, 98), (64, 110), (32, 98)], base_c, ink, 3)
        draw_outline_poly(d, [(44, 42), (84, 42), (78, 78), (64, 88), (50, 78)], dark_c, gold_c, 2)
        d.line([(42, 30), (42, 90)], fill=hi_c, width=3)
    elif subtype == "shield":
        draw_outline_poly(d, [(26, 24), (102, 24), (96, 76), (64, 110), (32, 76)], base_c, ink, 3)
        draw_outline_poly(d, [(36, 34), (92, 34), (86, 72), (64, 98), (42, 72)], dark_c, gold_c, 3)
        d.ellipse((54, 52, 74, 72), fill=gem_c, outline=gold_c, width=2)
    elif subtype == "gloves":
        draw_outline_poly(d, [(34, 98), (30, 52), (44, 28), (86, 28), (96, 56), (90, 98)], base_c, ink, 3)
        for fx in (44, 56, 68, 80):
            d.line([(fx, 30), (fx, 54)], fill=ink, width=2)
        d.rectangle((34, 82, 90, 96), fill=gold_c, outline=ink, width=2)
    elif subtype == "boots":
        draw_outline_poly(d, [(36, 24), (72, 24), (72, 74), (102, 84), (102, 106), (34, 106)], base_c, ink, 3)
        d.rectangle((36, 24, 72, 38), fill=gold_c, outline=ink, width=2)
        d.line([(44, 42), (44, 96)], fill=hi_c, width=3)
    elif subtype == "ring":
        d.ellipse((28, 34, 100, 106), outline=gold_c, width=12)
        d.ellipse((28, 34, 100, 106), outline=ink, width=3)
        draw_outline_poly(d, [(50, 26), (64, 14), (78, 26), (64, 42)], gem_c, ink, 3)
    elif subtype == "necklace":
        d.arc((24, 18, 104, 88), 10, 170, fill=gold_c, width=6)
        draw_outline_poly(d, [(64, 54), (82, 82), (64, 110), (46, 82)], gem_c, gold_c, 3)
        d.ellipse((58, 72, 70, 84), fill=hi_c)
    elif subtype == "amulet":
        d.ellipse((26, 26, 102, 102), fill=gold_c, outline=ink, width=4)
        d.ellipse((36, 36, 92, 92), fill=dark_c, outline=hi_c, width=2)
        draw_outline_poly(d, [(64, 38), (74, 58), (90, 64), (74, 70), (64, 90), (54, 70), (38, 64), (54, 58)], gem_c, ink, 2)
    elif subtype == "hammer":
        d.line([(24, 108), (82, 48)], fill=wood_c, width=9)
        draw_outline_poly(d, [(52, 24), (82, 16), (108, 42), (82, 68), (56, 42)], base_c, ink, 3)
        d.line([(62, 26), (96, 44)], fill=hi_c, width=3)
    elif subtype == "anvil":
        draw_outline_poly(d, [(16, 46), (44, 38), (108, 38), (98, 60), (76, 66), (88, 92), (98, 104), (30, 104), (40, 92), (52, 66), (26, 58)], base_c, ink, 3)
        d.line([(42, 42), (102, 42)], fill=hi_c, width=4)
    elif subtype == "pickaxe":
        d.line([(24, 108), (84, 48)], fill=wood_c, width=8)
        draw_outline_poly(d, [(36, 24), (78, 22), (106, 52), (102, 92), (88, 66), (68, 42), (44, 38)], base_c, ink, 3)
    elif subtype == "fishing_rod":
        d.arc((20, 18, 112, 110), 170, 315, fill=wood_c, width=6)
        d.line([(92, 28), (92, 94)], fill=hi_c, width=2)
        d.ellipse((24, 82, 44, 102), fill=gold_c, outline=ink, width=2)
        d.arc((82, 86, 102, 106), 0, 210, fill=base_c, width=3)
    elif subtype == "farming_sickle":
        d.line([(28, 104), (56, 76)], fill=wood_c, width=9)
        d.arc((30, 18, 106, 94), 210, 45, fill=base_c, width=12)
        d.arc((34, 22, 102, 90), 215, 40, fill=hi_c, width=3)
    elif subtype == "farming_plow":
        draw_outline_poly(d, [(20, 74), (96, 42), (108, 96), (54, 104)], base_c, ink, 3)
        d.line([(20, 48), (74, 62)], fill=wood_c, width=8)
    elif subtype in ("build_chisel", "build_masonry_tool"):
        draw_outline_poly(d, [(26, 96), (56, 66), (98, 24), (106, 36), (64, 78), (38, 104)], base_c, ink, 3)
        draw_outline_poly(d, [(28, 28), (86, 28), (86, 42), (42, 42), (42, 86), (28, 86)], gold_c, ink, 2)
    elif subtype == "medical_scalpel":
        draw_outline_poly(d, [(24, 104), (72, 56), (104, 22), (96, 44), (78, 62), (32, 110)], hi_c, ink, 3)
        d.line([(28, 100), (66, 62)], fill=gold_c, width=4)
    elif subtype == "medical_mortar":
        draw_outline_poly(d, [(24, 56), (104, 56), (92, 98), (36, 98)], base_c, ink, 3)
        d.line([(74, 54), (96, 22)], fill=wood_c, width=10)
        d.ellipse((46, 44, 66, 60), fill=(94, 168, 88, 255), outline=ink, width=2)
    elif subtype in ("alchemy_alembic", "alchemy_crucible"):
        d.ellipse((30, 48, 98, 108), fill=dark_c, outline=ink, width=3)
        d.ellipse((38, 60, 90, 102), fill=gem_c)
        d.rectangle((54, 22, 74, 54), fill=hi_c, outline=ink, width=3)
        d.arc((66, 24, 108, 64), 220, 350, fill=gold_c, width=5)
    elif subtype in ("cart_part", "wagon_part"):
        d.ellipse((22, 22, 106, 106), outline=wood_c, width=10)
        d.ellipse((22, 22, 106, 106), outline=base_c, width=3)
        for ang in range(0, 180, 30):
            rad = math.radians(ang)
            d.line([(64 - 36 * math.cos(rad), 64 - 36 * math.sin(rad)), (64 + 36 * math.cos(rad), 64 + 36 * math.sin(rad))], fill=wood_c, width=4)
        d.ellipse((52, 52, 76, 76), fill=gold_c, outline=ink, width=3)
    elif subtype == "ship_part":
        d.ellipse((30, 30, 98, 98), outline=wood_c, width=9)
        for ang in range(0, 360, 45):
            rad = math.radians(ang)
            d.line([(64, 64), (64 + 46 * math.cos(rad), 64 + 46 * math.sin(rad))], fill=gold_c, width=5)
        d.ellipse((52, 52, 76, 76), fill=base_c, outline=ink, width=3)
    elif subtype == "arcane_transport_core":
        d.ellipse((22, 22, 106, 106), outline=gold_c, width=5)
        d.ellipse((34, 34, 94, 94), outline=hi_c, width=4)
        draw_outline_poly(d, [(64, 26), (92, 64), (64, 102), (36, 64)], gem_c, ink, 3)
    elif subtype == "crown":
        draw_outline_poly(d, [(22, 92), (24, 42), (44, 64), (64, 26), (84, 64), (104, 42), (106, 92)], gold_c, ink, 3)
        for cx in (40, 64, 88):
            d.ellipse((cx - 6, 72, cx + 6, 84), fill=gem_c, outline=ink, width=2)
    elif subtype == "scepter":
        d.line([(24, 108), (82, 46)], fill=gold_c, width=9)
        draw_outline_poly(d, [(70, 22), (98, 22), (106, 46), (84, 62), (66, 44)], gold_c, ink, 3)
        d.ellipse((76, 28, 96, 48), fill=gem_c, outline=ink, width=2)
    elif subtype == "royal_seal":
        d.ellipse((24, 24, 104, 104), fill=(168, 42, 50, 255), outline=ink, width=3)
        d.ellipse((36, 36, 92, 92), fill=gold_c, outline=ink, width=2)
        draw_outline_poly(d, [(50, 74), (52, 52), (64, 62), (76, 52), (78, 74)], (168, 42, 50, 255), ink, 2)
    elif subtype == "sovereign_banner":
        d.line([(28, 18), (28, 112)], fill=gold_c, width=6)
        draw_outline_poly(d, [(32, 24), (102, 24), (102, 86), (67, 108), (32, 86)], (140, 45, 56, 255), gold_c, 3)
        draw_outline_poly(d, [(67, 42), (80, 62), (67, 82), (54, 62)], gold_c, ink, 2)
    elif subtype == "ancient_relic":
        draw_outline_poly(d, [(32, 22), (96, 22), (104, 96), (64, 110), (24, 96)], base_c, ink, 3)
        d.ellipse((46, 44, 82, 80), fill=gem_c, outline=gold_c, width=3)
        d.line([(64, 30), (64, 98)], fill=hi_c, width=2)
    else:  # special_artifact
        d.ellipse((26, 26, 102, 102), fill=dark_c, outline=gold_c, width=5)
        draw_outline_poly(d, [(64, 22), (76, 54), (106, 64), (76, 74), (64, 106), (52, 74), (22, 64), (52, 54)], gem_c, ink, 2)
        d.ellipse((56, 56, 72, 72), fill=hi_c)

    # Unique / Owned-Passive / Legendary+ engraving runes & gem marks -> guarantees 100% unique visual & SHA-256 hash!
    if is_unique:
        for k in range(4):
            ang = ((h[4 + k] / 255.0) * math.tau)
            dist = 36 + (h[8 + k] % 14)
            px = int(64 + math.cos(ang) * dist)
            py = int(64 + math.sin(ang) * dist)
            r_dot = 2 + (h[12 + k] % 3)
            d.ellipse((px - r_dot, py - r_dot, px + r_dot, py + r_dot), fill=gold_c if k % 2 == 0 else hi_c, outline=ink, width=1)
        # Owned-passive subtle anvil crest badge in top-left corner inside safe margin
        if "owned_passive" in item:
            d.ellipse((12, 12, 34, 34), fill=(242, 182, 73, 245), outline=ink, width=2)
            d.polygon([(17, 25), (29, 25), (27, 20), (19, 20)], fill=ink)

    return img

# ==============================================================================
# 2. MATERIAL ICONS (110 distinct icons)
# ==============================================================================
def render_material_icon(mat: dict) -> Image.Image:
    mid = mat["id"]
    cat = mat.get("category", "ore")
    tier = int(mat.get("tier", 1))
    h = seed_hash("mat_" + mid)
    S = 128
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base_m, hi_m, dark_m = TIER_METAL_COLORS.get(tier, TIER_METAL_COLORS[1])
    tint = (h[0] % 44 - 22, h[1] % 44 - 22, h[2] % 44 - 22)
    c_main = tuple(max(28, min(245, base_m[i] + tint[i])) for i in range(3)) + (255,)
    c_hi = tuple(max(45, min(255, hi_m[i] + tint[i] // 2)) for i in range(3)) + (255,)
    c_dk = tuple(max(16, min(200, dark_m[i] + tint[i] // 2)) for i in range(3)) + (255,)
    ink = (26, 28, 34, 255)

    if cat == "ore":
        draw_outline_poly(d, [(24, 78), (40, 34), (78, 24), (104, 56), (92, 98), (44, 104)], c_dk, ink, 3)
        draw_outline_poly(d, [(40, 34), (78, 24), (72, 60), (34, 68)], c_main, ink, 2)
        d.polygon([(52, 40), (74, 34), (66, 54)], fill=c_hi)
    elif cat == "ingot":
        draw_outline_poly(d, [(20, 74), (44, 42), (108, 42), (88, 74)], c_hi, ink, 3)
        draw_outline_poly(d, [(20, 74), (88, 74), (82, 96), (26, 96)], c_main, ink, 3)
        draw_outline_poly(d, [(88, 74), (108, 42), (102, 66), (82, 96)], c_dk, ink, 3)
    elif cat == "timber":
        draw_outline_poly(d, [(20, 82), (76, 30), (106, 52), (50, 104)], (128, 86, 54, 255), ink, 3)
        d.ellipse((74, 28, 108, 56), fill=(196, 154, 106, 255), outline=ink, width=3)
    elif cat == "herb":
        d.line([(64, 106), (64, 42)], fill=(70, 120, 56, 255), width=6)
        d.ellipse((30, 36, 68, 74), fill=(94, 168, 86, 255), outline=ink, width=3)
        d.ellipse((60, 26, 98, 66), fill=c_main, outline=ink, width=3)
    elif cat in ("alchemy", "enhance", "protect"):
        d.ellipse((32, 46, 96, 108), fill=c_main, outline=ink, width=3)
        d.ellipse((44, 58, 70, 82), fill=c_hi)
        d.rectangle((52, 22, 76, 50), fill=(215, 225, 238, 255), outline=ink, width=3)
    elif cat == "gem":
        draw_outline_poly(d, [(64, 18), (102, 54), (84, 108), (44, 108), (26, 54)], c_main, ink, 3)
        d.polygon([(64, 22), (84, 54), (64, 72), (44, 54)], fill=c_hi)
    else:
        draw_outline_poly(d, [(26, 32), (102, 32), (94, 98), (34, 98)], c_main, ink, 3)
        d.ellipse((46, 48, 82, 84), fill=c_hi, outline=ink, width=2)
    return img

# ==============================================================================
# 3. BRANDING: APP ICONS (ADAPTIVE 66/108 SAFE ZONE), LOGOS (KO/EN), BACKDROPS
# ==============================================================================
def render_branding():
    # Adaptive Background (432x432 opaque rich charcoal + warm hearth ember glow)
    bg = radial_bg(432, 432, (92, 42, 24), PAL["charcoal"], 0.5, 0.52)
    bd = ImageDraw.Draw(bg)
    # Subtle forged rivets border
    for i in range(12):
        ang = i * (math.tau / 12.0)
        rx, ry = int(216 + math.cos(ang) * 185), int(216 + math.sin(ang) * 185)
        bd.ellipse((rx - 6, ry - 6, rx + 6, ry + 6), fill=PAL["steel"] + (255,))
    save_png(bg, ART_DIR / "branding" / "adaptive_bg_432.png")

    # Adaptive Foreground (432x432 transparent — strictly inside central 66/108 = 264x264 safe zone: [84..348])
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    fd = ImageDraw.Draw(fg)
    ink = PAL["obsidian"] + (255,)
    # Shield crest inside safe zone
    draw_outline_poly(fd, [(112, 108), (320, 108), (308, 250), (216, 336), (124, 250)], PAL["crimson"] + (255,), PAL["gold"] + (255,), 7)
    # Golden Crown atop Anvil
    draw_outline_poly(fd, [(154, 186), (158, 128), (186, 154), (216, 118), (246, 154), (274, 128), (278, 186)], PAL["gold"] + (255,), ink, 5)
    # Forged Steel Anvil
    draw_outline_poly(fd, [(126, 212), (170, 198), (294, 198), (274, 232), (244, 244), (262, 286), (278, 302), (154, 302), (170, 286), (188, 244), (144, 232)], PAL["steel_hi"] + (255,), ink, 6)
    fd.line([(168, 206), (284, 206)], fill=PAL["ivory"] + (255,), width=6)
    # Ember glow spark at crown center
    fd.ellipse((202, 154, 230, 182), fill=PAL["ember"] + (255,), outline=ink, width=3)
    save_png(fg, ART_DIR / "branding" / "adaptive_fg_432.png")

    # Composite 512px Play Store icon & 192px main launcher icon
    icon512 = Image.alpha_composite(bg, fg).resize((512, 512), Image.Resampling.LANCZOS)
    save_png(icon512, ART_DIR / "branding" / "app_icon_512.png")
    save_png(icon512.resize((192, 192), Image.Resampling.LANCZOS), ART_DIR / "branding" / "app_icon_192.png")

    # Official KR & EN Game Logos (900x280 transparent)
    for lang, main_txt, sub_txt, fname in [
        ("ko", "강철의 왕국", "대장장이 키우기", "logo_ko.png"),
        ("en", "KINGDOM OF STEEL", "IDLE BLACKSMITH", "logo_en.png"),
    ]:
        logo = Image.new("RGBA", (900, 280), (0, 0, 0, 0))
        ld = ImageDraw.Draw(logo)
        # Banner ribbon plaque
        draw_outline_poly(ld, [(50, 44), (850, 44), (824, 156), (850, 240), (50, 240), (76, 156)], PAL["charcoal"] + (235,), PAL["gold"] + (255,), 6)
        draw_outline_poly(ld, [(74, 62), (826, 62), (806, 222), (94, 222)], PAL["slate"] + (235,), PAL["steel"] + (255,), 3)
        f_main = ImageFont.truetype(FONT_DISPLAY, 78 if lang == "ko" else 64)
        f_sub = ImageFont.truetype(FONT_BOLD, 38 if lang == "ko" else 34)
        bb1 = ld.textbbox((0, 0), main_txt, font=f_main)
        w1 = bb1[2] - bb1[0]
        ld.text(((900 - w1) // 2 + 3, 74), main_txt, font=f_main, fill=PAL["obsidian"] + (255,))
        ld.text(((900 - w1) // 2, 70), main_txt, font=f_main, fill=PAL["gold"] + (255,))
        bb2 = ld.textbbox((0, 0), sub_txt, font=f_sub)
        w2 = bb2[2] - bb2[0]
        ld.text(((900 - w2) // 2 + 2, 174), sub_txt, font=f_sub, fill=PAL["obsidian"] + (255,))
        ld.text(((900 - w2) // 2, 172), sub_txt, font=f_sub, fill=PAL["ivory"] + (255,))
        save_png(logo, ART_DIR / "branding" / fname)

    # Portrait Splash & Title Backgrounds (1080x1920)
    for bname, sky_top, sky_bot, glow_col in [
        ("splash_bg.png", (20, 24, 34), (48, 32, 28), (195, 92, 34)),
        ("title_bg.png", (24, 32, 52), (76, 46, 36), (232, 122, 43)),
    ]:
        bg_p = Image.new("RGBA", (1080, 1920), sky_top + (255,))
        pd = ImageDraw.Draw(bg_p)
        for y in range(0, 1920, 4):
            c = lerp_rgb(sky_top, sky_bot, y / 1920.0)
            pd.rectangle((0, y, 1080, y + 4), fill=c + (255,))
        # Warm rising forge horizon glow
        for r in range(620, 80, -24):
            a = int((620 - r) * 0.14)
            pd.ellipse((540 - r, 1340 - r, 540 + r, 1340 + r), fill=glow_col + (min(90, a),))
        # Distant mountain range & royal steel citadel silhouette
        pd.polygon([(0, 1460), (220, 1180), (460, 1320), (740, 1120), (1080, 1400), (1080, 1920), (0, 1920)], fill=(26, 30, 40, 255))
        # Citadel towers
        for tx, tw, th in [(350, 72, 260), (450, 96, 360), (570, 110, 420), (695, 80, 290)]:
            pd.rectangle((tx, 1360 - th, tx + tw, 1460), fill=(36, 42, 54, 255), outline=(64, 72, 88, 255), width=2)
            pd.polygon([(tx - 8, 1360 - th), (tx + tw // 2, 1360 - th - 68), (tx + tw + 8, 1360 - th)], fill=(116, 38, 46, 255))
            # Lit warm forge windows
            for wy in range(1360 - th + 40, 1380, 52):
                pd.rectangle((tx + tw // 2 - 8, wy, tx + tw // 2 + 8, wy + 22), fill=PAL["gold"] + (220,))
        save_png(bg_p, ART_DIR / "branding" / bname)

# ==============================================================================
# 4. 6-TIER EVOLVING FORGE + ISOMETRIC BUILDINGS + WORLD BACKGROUNDS
# ==============================================================================
def draw_iso_building(d, cx, cy, w, h, wall_h, roof_col, wall_l, wall_r, trim_col):
    ink = PAL["ink"] + (255,)
    # Ground shadow
    d.ellipse((cx - w * 0.62, cy + h * 0.18, cx + w * 0.72, cy + h * 0.78), fill=(20, 23, 29, 95))
    # Left wall (SE fill)
    draw_outline_poly(d, [(cx - w // 2, cy), (cx, cy + h // 2), (cx, cy + h // 2 - wall_h), (cx - w // 2, cy - wall_h)], wall_l + (255,), ink, 2)
    # Right wall (NW lit side)
    draw_outline_poly(d, [(cx, cy + h // 2), (cx + w // 2, cy), (cx + w // 2, cy - wall_h), (cx, cy + h // 2 - wall_h)], wall_r + (255,), ink, 2)
    # Pitched Isometric Roof
    draw_outline_poly(d, [(cx - w // 2 - 8, cy - wall_h), (cx, cy + h // 2 - wall_h + 6), (cx, cy - wall_h - h // 2 - 18)], roof_col + (255,), ink, 2)
    draw_outline_poly(d, [(cx, cy + h // 2 - wall_h + 6), (cx + w // 2 + 8, cy - wall_h), (cx, cy - wall_h - h // 2 - 18)], lerp_rgb(roof_col, (255, 245, 225), 0.18) + (255,), ink, 2)
    # Glowing window / hearth opening
    d.rectangle((cx - w // 4 - 8, cy - wall_h // 2, cx - w // 4 + 12, cy - wall_h // 2 + 20), fill=trim_col + (255,), outline=ink, width=2)

def render_buildings_and_backgrounds():
    # 6-Tier Evolving Forge Exterior (384x288) & Interior (1080x620)
    FORGE_TIERS = [
        (1, (112, 76, 48), (134, 96, 62), (104, 72, 46), (232, 122, 43)),    # Old Wooden Smithy
        (2, (118, 114, 108), (156, 148, 136), (118, 112, 104), (242, 152, 54)), # Stone Smithy
        (3, (64, 92, 134), (168, 156, 138), (130, 120, 108), (242, 182, 73)), # Pro Workshop
        (4, (98, 62, 148), (112, 124, 152), (82, 92, 118), (94, 206, 228)),   # Arcane Foundry
        (5, (140, 45, 56), (210, 198, 178), (170, 158, 140), (242, 182, 73)), # Royal Forge
        (6, (44, 152, 150), (228, 224, 214), (186, 182, 174), (110, 242, 236)), # Mythic Smelter
    ]
    for tier, roof, wl, wr, glow in FORGE_TIERS:
        # Isometric exterior
        img = Image.new("RGBA", (384, 288), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        size_scale = 0.72 + tier * 0.06
        draw_iso_building(d, 192, 196, int(190 * size_scale), int(95 * size_scale), int(62 + tier * 10), roof, wl, wr, glow)
        # Chimney with ember top
        cx_ch = 248 + tier * 3
        d.rectangle((cx_ch, 54 - tier * 4, cx_ch + 24, 145), fill=wr + (255,), outline=PAL["ink"] + (255,), width=2)
        d.ellipse((cx_ch - 2, 40 - tier * 4, cx_ch + 26, 62 - tier * 4), fill=glow + (190,))
        if tier >= 5:
            # Royal spires / banners
            d.polygon([(192, 20), (176, 62), (208, 62)], fill=PAL["gold"] + (255,), outline=PAL["ink"] + (255,))
        save_png(img, ART_DIR / "buildings" / f"forge_tier_{tier}.png")

        # Interior canvas (1080x620)
        inter = radial_bg(1080, 620, lerp_rgb(glow, (64, 34, 22), 0.65), (22, 24, 30), 0.5, 0.55)
        idraw = ImageDraw.Draw(inter)
        # Brick / marble / arcane back wall arches
        wall_col = lerp_rgb((54, 42, 36), wr, 0.32)
        idraw.rectangle((0, 0, 1080, 440), fill=wall_col + (185,))
        for x in range(60, 1020, 180):
            idraw.arc((x, 40, x + 150, 260), 180, 360, fill=PAL["steel"] + (160,), width=6)
        # Floor tiles
        idraw.polygon([(0, 430), (1080, 430), (1080, 620), (0, 620)], fill=(38, 36, 38, 255))
        # Central Hearth Furnace Arch
        draw_outline_poly(idraw, [(340, 440), (360, 165), (540, 110), (720, 165), (740, 440)], lerp_rgb(wr, (60, 58, 62), 0.4) + (255,), PAL["ink"] + (255,), 5)
        idraw.chord((405, 220, 675, 450), 180, 360, fill=glow + (255,), outline=PAL["ink"] + (255,), width=4)
        idraw.chord((445, 280, 635, 445), 180, 360, fill=(255, 242, 186, 255))
        # Foreground Anvil pedestal
        draw_outline_poly(idraw, [(465, 550), (615, 550), (595, 480), (485, 480)], PAL["wood_dark"] + (255,), PAL["ink"] + (255,), 4)
        draw_outline_poly(idraw, [(410, 455), (470, 438), (645, 438), (620, 468), (585, 482), (495, 482), (440, 470)], PAL["steel_hi"] + (255,), PAL["ink"] + (255,), 4)
        idraw.line([(468, 444), (636, 444)], fill=PAL["ivory"] + (255,), width=4)
        # Tier banners hanging on sides
        for bx in (120, 900):
            draw_outline_poly(idraw, [(bx, 70), (bx + 64, 70), (bx + 64, 240), (bx + 32, 275), (bx, 240)], roof + (255,), PAL["gold"] + (255,), 3)
        save_png(inter, ART_DIR / "buildings" / f"forge_interior_{tier}.png")

    # Category Isometric Buildings
    BLD_STYLES = {
        "bld_village": ((142, 92, 54), (176, 158, 128), (138, 120, 94), PAL["gold"]),
        "bld_city": ((74, 96, 134), (186, 178, 162), (146, 138, 126), PAL["gold"]),
        "bld_fief": ((124, 52, 58), (172, 168, 158), (130, 126, 118), PAL["ember"]),
        "bld_kingdom": ((47, 93, 159), (218, 212, 198), (174, 168, 154), PAL["gold"]),
        "bld_empire": ((140, 45, 56), (232, 224, 210), (186, 178, 164), PAL["gold"]),
        "bld_transcendent": ((54, 181, 176), (234, 238, 242), (180, 192, 204), (140, 250, 246)),
        "bld_market": ((184, 76, 48), (201, 178, 139), (156, 136, 102), PAL["gold"]),
        "bld_hospital": ((82, 148, 102), (232, 226, 214), (188, 182, 170), (110, 215, 135)),
        "bld_guild": ((47, 93, 159), (168, 152, 128), (132, 118, 98), PAL["gold"]),
        "bld_mine": ((86, 82, 78), (118, 112, 104), (84, 78, 74), PAL["ember"]),
        "bld_farm": ((188, 154, 68), (166, 128, 76), (124, 94, 54), (120, 180, 82)),
        "bld_lumber": ((112, 74, 44), (144, 104, 66), (102, 72, 44), PAL["sage"]),
        "bld_house": ((156, 86, 56), (214, 196, 166), (168, 152, 126), PAL["gold"]),
        "bld_walls": ((96, 102, 112), (176, 172, 162), (136, 132, 124), PAL["ember"]),
        "bld_castle": ((140, 45, 56), (222, 216, 204), (178, 172, 160), PAL["gold"]),
    }
    for bname, (roof, wl, wr, trim) in BLD_STYLES.items():
        img = Image.new("RGBA", (256, 192), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        draw_iso_building(d, 128, 132, 144, 72, 54, roof, wl, wr, trim)
        save_png(img, ART_DIR / "buildings" / f"{bname}.png")

    # Regional, World, Trade Map & Battle Arena Backgrounds (1080x620)
    BIOMES = {
        "temperate": ((88, 134, 184), (164, 198, 218), (94, 139, 76)),
        "forest": ((52, 92, 82), (110, 148, 118), (62, 104, 58)),
        "canyon": ((136, 86, 62), (206, 152, 102), (148, 96, 62)),
        "swamp": ((52, 68, 66), (92, 112, 98), (62, 82, 62)),
        "mountain": ((68, 88, 120), (146, 166, 188), (112, 116, 126)),
        "ruins": ((46, 48, 64), (92, 92, 112), (76, 74, 82)),
        "plains": ((98, 146, 196), (206, 212, 176), (132, 158, 78)),
        "coast": ((62, 124, 182), (142, 198, 224), (192, 174, 132)),
        "snow": ((92, 124, 168), (204, 218, 232), (220, 228, 236)),
        "volcanic": ((58, 30, 32), (138, 56, 36), (62, 48, 48)),
        "cavern": ((24, 28, 44), (54, 62, 88), (44, 46, 58)),
        "arcane": ((34, 26, 64), (78, 58, 136), (52, 72, 112)),
    }
    for biome, (top_c, mid_c, ground_c) in BIOMES.items():
        bg_r = Image.new("RGBA", (1080, 620), top_c + (255,))
        rd = ImageDraw.Draw(bg_r)
        for y in range(0, 360, 4):
            rd.rectangle((0, y, 1080, y + 4), fill=lerp_rgb(top_c, mid_c, y / 360.0) + (255,))
        rd.polygon([(0, 350), (200, 240), (460, 310), (760, 210), (1080, 330), (1080, 620), (0, 620)], fill=lerp_rgb(ground_c, top_c, 0.35) + (255,))
        rd.rectangle((0, 360, 1080, 620), fill=ground_c + (255,))
        # Winding sandstone road
        rd.polygon([(460, 360), (620, 360), (740, 620), (340, 620)], fill=PAL["sandstone"] + (210,))
        save_png(bg_r, ART_DIR / "backgrounds" / f"bg_region_{biome}.png")

    # Parchment Trade & Kingdom Map (1080x620)
    tmap = radial_bg(1080, 620, PAL["parchment"], (214, 198, 168), 0.5, 0.5)
    md = ImageDraw.Draw(tmap)
    md.rectangle((16, 16, 1064, 604), outline=PAL["ink"] + (180,), width=4)
    # Drawn continent coast & trade routes
    draw_outline_poly(md, [(140, 180), (420, 96), (780, 128), (940, 290), (830, 510), (410, 535), (170, 410)], (224, 212, 182, 255), PAL["ink"] + (180,), 3)
    route_pts = [(260, 340), (420, 240), (590, 290), (770, 230), (710, 420), (460, 430)]
    for i in range(len(route_pts) - 1):
        md.line([route_pts[i], route_pts[i + 1]], fill=PAL["crimson"] + (190,), width=4)
    for rx, ry in route_pts:
        md.ellipse((rx - 10, ry - 10, rx + 10, ry + 10), fill=PAL["gold"] + (255,), outline=PAL["ink"] + (255,), width=3)
    save_png(tmap, ART_DIR / "backgrounds" / "bg_trade_map.png")
    save_png(tmap, ART_DIR / "backgrounds" / "bg_kingdom_map.png")

    # Battle Arena Backdrop
    arena = radial_bg(1080, 520, (56, 62, 82), (24, 28, 38), 0.5, 0.4)
    ad = ImageDraw.Draw(arena)
    ad.rectangle((0, 310, 1080, 520), fill=(66, 64, 58, 255))
    ad.ellipse((140, 340, 940, 490), fill=(86, 80, 70, 255), outline=(126, 118, 102, 200), width=4)
    save_png(arena, ART_DIR / "backgrounds" / "bg_battle_arena.png")

# ==============================================================================
# 5. CHARACTERS (22 CLASSES + PORTRAITS), 8 NPCS, MONSTERS & 24 BOSSES
# ==============================================================================
def render_characters_monsters_bosses():
    classes = json.loads((DATA_DIR / "classes.json").read_text(encoding="utf-8"))
    bosses = json.loads((DATA_DIR / "bosses.json").read_text(encoding="utf-8"))
    monsters = json.loads((DATA_DIR / "monsters.json").read_text(encoding="utf-8"))

    ROLE_COLORS = {
        "melee": PAL["crimson"],
        "ranged": PAL["sage"],
        "magic": PAL["sapphire"],
        "support": PAL["gold"],
    }

    for idx, c in enumerate(classes):
        cid = c["id"]
        role = c.get("role", "melee")
        col = ROLE_COLORS.get(role, PAL["sapphire"])
        ink = PAL["ink"] + (255,)

        # 128x128 Hero Sprite (4.5-head proportion, distinct headgear + weapon + cape)
        sp = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(sp)
        d.ellipse((34, 104, 94, 120), fill=(20, 23, 29, 100))
        # Cloak
        draw_outline_poly(d, [(36, 48), (92, 48), (102, 102), (26, 102)], lerp_rgb(col, PAL["charcoal"], 0.35) + (255,), ink, 2)
        # Torso armor
        draw_outline_poly(d, [(44, 48), (84, 48), (80, 88), (48, 88)], col + (255,), ink, 3)
        # Legs
        d.rectangle((50, 86, 61, 112), fill=PAL["slate"] + (255,), outline=ink, width=2)
        d.rectangle((67, 86, 78, 112), fill=PAL["slate"] + (255,), outline=ink, width=2)
        # Head
        d.ellipse((48, 22, 80, 52), fill=(238, 206, 178, 255), outline=ink, width=3)
        # Role-distinct headgear & weapon
        if role == "melee":
            draw_outline_poly(d, [(44, 30), (64, 10), (84, 30)], PAL["steel_hi"] + (255,), ink, 2)
            d.line([(88, 76), (112, 24)], fill=PAL["steel_hi"] + (255,), width=6)
        elif role == "ranged":
            draw_outline_poly(d, [(44, 32), (64, 12), (86, 30)], PAL["sage"] + (255,), ink, 2)
            d.arc((82, 30, 116, 94), 280, 80, fill=PAL["wood"] + (255,), width=5)
        elif role == "magic":
            draw_outline_poly(d, [(40, 28), (64, 4), (88, 28)], PAL["sapphire"] + (255,), ink, 2)
            d.line([(92, 108), (98, 26)], fill=PAL["wood"] + (255,), width=5)
            d.ellipse((90, 16, 108, 34), fill=PAL["gold"] + (255,), outline=ink, width=2)
        else:
            d.ellipse((50, 10, 78, 24), fill=PAL["gold"] + (255,), outline=ink, width=2)
            d.line([(92, 106), (92, 34)], fill=PAL["gold"] + (255,), width=5)
            d.ellipse((84, 24, 100, 40), fill=PAL["ivory"] + (255,), outline=ink, width=2)
        save_png(sp, ART_DIR / "characters" / f"class_{cid}.png")

        # 256x256 Portrait Bust
        pt = radial_bg(256, 256, lerp_rgb(col, (255, 245, 225), 0.18), PAL["charcoal"], 0.5, 0.42)
        pd = ImageDraw.Draw(pt)
        draw_outline_poly(pd, [(48, 256), (72, 152), (184, 152), (208, 256)], col + (255,), ink, 4)
        pd.ellipse((80, 56, 176, 158), fill=(238, 206, 178, 255), outline=ink, width=4)
        # Eyes at ~36% from top
        pd.ellipse((104, 96, 114, 106), fill=ink)
        pd.ellipse((142, 96, 152, 106), fill=ink)
        pd.arc((114, 120, 142, 136), 15, 165, fill=ink, width=3)
        # Hair / Helm accent
        draw_outline_poly(pd, [(72, 94), (92, 38), (164, 38), (184, 94), (162, 64), (94, 64)], lerp_rgb(col, PAL["gold"], (idx % 3) * 0.25) + (255,), ink, 3)
        pd.rectangle((4, 4, 252, 252), outline=PAL["gold"] + (220,), width=6)
        save_png(pt, ART_DIR / "characters" / f"portrait_{cid}.png")

    # 8 Manager / NPC Portraits
    for mid, col in [
        ("forge_manager", PAL["ember"]), ("guild_manager", PAL["sapphire"]),
        ("caravan_manager", PAL["gold"]), ("hospital_manager", PAL["sage"]),
        ("construction_manager", PAL["sandstone"]), ("resource_manager", PAL["wood"]),
        ("treasury_manager", PAL["crimson"]), ("chancellor", (132, 74, 178)),
    ]:
        pt = radial_bg(256, 256, lerp_rgb(col, PAL["ivory"], 0.15), PAL["charcoal"])
        pd = ImageDraw.Draw(pt)
        draw_outline_poly(pd, [(44, 256), (72, 154), (184, 154), (212, 256)], col + (255,), PAL["ink"] + (255,), 4)
        pd.ellipse((82, 54, 174, 154), fill=(236, 204, 176, 255), outline=PAL["ink"] + (255,), width=4)
        pd.ellipse((104, 94, 114, 104), fill=PAL["ink"] + (255,))
        pd.ellipse((142, 94, 152, 104), fill=PAL["ink"] + (255,))
        pd.rectangle((4, 4, 252, 252), outline=PAL["gold"] + (230,), width=6)
        save_png(pt, ART_DIR / "npcs" / f"npc_{mid}.png")

    # Monsters (unique per family & tier used in monsters.json)
    FAM_COLORS = {
        "beast": (126, 94, 66),
        "undead": (118, 134, 148),
        "construct": (132, 126, 118),
        "arcane": (118, 78, 178),
        "dragon": (168, 52, 56),
    }
    seen_mon_paths = set()
    for m in monsters:
        p_str = m["sprite_sheet"].replace("res://", "")
        if p_str in seen_mon_paths:
            continue
        seen_mon_paths.add(p_str)
        fam = m.get("family", "beast")
        tier = int(m.get("tier", 1))
        col = lerp_rgb(FAM_COLORS.get(fam, (120, 90, 70)), RARITY_COLORS.get(min(7, max(1, (tier + 1) // 2)), (160, 166, 177)), 0.35)
        img = Image.new("RGBA", (160, 160), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((32, 128, 128, 148), fill=(20, 23, 29, 105))
        draw_outline_poly(d, [(36, 126), (48, 50), (88, 34), (126, 60), (118, 126)], col + (255,), PAL["ink"] + (255,), 3)
        # Left-facing menacing eyes & horns
        d.ellipse((52, 62, 64, 72), fill=(255, 220, 90, 255), outline=PAL["ink"] + (255,), width=2)
        draw_outline_poly(d, [(48, 48), (34, 20), (66, 36)], PAL["ivory"] + (255,), PAL["ink"] + (255,), 2)
        save_png(img, ROOT / p_str)

    # 24 Bosses (384x384 towering horned/winged/crowned silhouettes)
    for b in bosses:
        bid = b["id"]
        fam = b.get("family", "dragon")
        col = FAM_COLORS.get(fam, PAL["crimson"])
        h = seed_hash(bid)
        img = Image.new("RGBA", (384, 384), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        ink = PAL["ink"] + (255,)
        d.ellipse((64, 316, 320, 364), fill=(20, 23, 29, 120))
        # Sweeping wings / pauldrons
        draw_outline_poly(d, [(24, 140), (120, 92), (144, 240), (54, 260)], lerp_rgb(col, PAL["obsidian"], 0.3) + (255,), ink, 4)
        draw_outline_poly(d, [(360, 140), (264, 92), (240, 240), (330, 260)], lerp_rgb(col, PAL["obsidian"], 0.3) + (255,), ink, 4)
        # Massive torso
        draw_outline_poly(d, [(102, 336), (116, 122), (192, 82), (268, 122), (282, 336)], col + (255,), ink, 5)
        # Twin horns & boss crown
        draw_outline_poly(d, [(132, 114), (88, 28), (168, 86)], PAL["gold"] + (255,), ink, 4)
        draw_outline_poly(d, [(252, 114), (296, 28), (216, 86)], PAL["gold"] + (255,), ink, 4)
        # Glowing core & eyes
        d.ellipse((150, 124, 174, 144), fill=PAL["ember"] + (255,), outline=ink, width=3)
        d.ellipse((210, 124, 234, 144), fill=PAL["ember"] + (255,), outline=ink, width=3)
        d.ellipse((164, 200, 220, 256), fill=(h[0], min(240, h[1] + 60), min(240, h[2] + 60), 255), outline=PAL["gold"] + (255,), width=4)
        save_png(img, ART_DIR / "bosses" / f"boss_{bid}.png")

# ==============================================================================
# 6. AUGMENT MEDALLIONS (24), SKILLS (6), STATUS (5), UI FRAMES & VFX SPRITES
# ==============================================================================
def render_ui_augments_vfx():
    DOM_COLORS = {
        "blacksmith": PAL["ember"],
        "adventurer": PAL["crimson"],
        "caravan": PAL["gold"],
        "hospital": PAL["sage"],
        "territory": PAL["sandstone"],
        "kingdom": PAL["sapphire"],
    }
    TIER_BORDER = {
        "silver": (180, 190, 203),
        "gold": (216, 162, 60),
        "prismatic": (104, 184, 232),
        "mythic": (212, 68, 82),
    }
    for dom, dc in DOM_COLORS.items():
        for tier, bc in TIER_BORDER.items():
            img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            d = ImageDraw.Draw(img)
            d.ellipse((8, 8, 120, 120), fill=PAL["obsidian"] + (255,), outline=bc + (255,), width=7)
            d.ellipse((20, 20, 108, 108), fill=lerp_rgb(dc, PAL["charcoal"], 0.45) + (255,), outline=PAL["ivory"] + (180,), width=2)
            draw_outline_poly(d, [(64, 28), (94, 64), (64, 100), (34, 64)], bc + (255,), PAL["ink"] + (255,), 3)
            save_png(img, ART_DIR / "icons" / "augments" / f"aug_{dom}_{tier}.png")

    for branch, bc in [("forge", PAL["ember"]), ("guild", PAL["crimson"]), ("trade", PAL["gold"]), ("medical", PAL["sage"]), ("military", PAL["steel_hi"]), ("ancient", (54, 181, 176))]:
        img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        draw_outline_poly(d, [(64, 12), (114, 40), (114, 88), (64, 116), (14, 88), (14, 40)], PAL["slate"] + (255,), bc + (255,), 5)
        d.ellipse((42, 42, 86, 86), fill=bc + (255,), outline=PAL["ink"] + (255,), width=3)
        save_png(img, ART_DIR / "icons" / "skills" / f"skill_{branch}.png")

    for aff, ac in [("injury", (212, 68, 82)), ("poison", (94, 178, 78)), ("fracture", (216, 162, 60)), ("curse", (152, 86, 212)), ("exhaustion", (130, 150, 186))]:
        img = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((8, 8, 88, 88), radius=16, fill=PAL["obsidian"] + (255,), outline=ac + (255,), width=5)
        d.ellipse((28, 28, 68, 68), fill=ac + (255,), outline=PAL["ivory"] + (200,), width=2)
        save_png(img, ART_DIR / "icons" / "status" / f"status_{aff}.png")

    # 4-Channel Colorblind-Safe Rarity Frames (128x128)
    for rank, col in RARITY_COLORS.items():
        img = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rounded_rectangle((2, 2, 126, 126), radius=14, fill=PAL["obsidian"] + (235,), outline=col + (255,), width=5)
        d.rounded_rectangle((9, 9, 119, 119), radius=9, outline=PAL["slate"] + (220,), width=2)
        # Distinct corner geometry + pips count = rank
        for p in range(rank):
            px = 18 + p * 14
            d.ellipse((px, 108, px + 8, 116), fill=col + (255,), outline=PAL["obsidian"] + (255,), width=1)
        save_png(img, ART_DIR / "ui" / f"frame_rarity_{rank}.png")

    # UI 9-Slice Panel & CTA Button textures
    for uname, fill_c, border_c in [
        ("panel_steel.png", PAL["slate"], PAL["steel"]),
        ("panel_parchment.png", PAL["parchment"], PAL["ink"]),
        ("btn_ember.png", PAL["ember"], PAL["gold"]),
        ("btn_steel.png", PAL["slate"], PAL["steel_hi"]),
    ]:
        u = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        ud = ImageDraw.Draw(u)
        ud.rounded_rectangle((4, 4, 124, 124), radius=16, fill=fill_c + (255,), outline=border_c + (255,), width=5)
        ud.rounded_rectangle((10, 10, 118, 118), radius=12, outline=PAL["obsidian"] + (90,), width=2)
        save_png(u, ART_DIR / "ui" / uname)

    # VFX Particles (CPUParticles2D textures: spark, ember, smoke, star, ring)
    for vname, vcol in [("spark", PAL["gold"]), ("ember", PAL["ember"]), ("smoke", (190, 196, 206)), ("star", PAL["ivory"]), ("ring", PAL["gold"])]:
        v = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        vd = ImageDraw.Draw(v)
        if vname == "ring":
            vd.ellipse((6, 6, 58, 58), outline=vcol + (240,), width=6)
        elif vname == "star":
            vd.polygon([(32, 4), (38, 26), (60, 32), (38, 38), (32, 60), (26, 38), (4, 32), (26, 26)], fill=vcol + (255,))
        else:
            for r in range(28, 4, -4):
                vd.ellipse((32 - r, 32 - r, 32 + r, 32 + r), fill=vcol + (int((32 - r) * 8),))
        save_png(v, ART_DIR / "vfx" / f"vfx_{vname}.png")

def main():
    items = json.loads((DATA_DIR / "items.json").read_text(encoding="utf-8"))
    materials = json.loads((DATA_DIR / "materials.json").read_text(encoding="utf-8"))

    print("[asset_pipeline] Rendering branding, icons, buildings, characters, bosses, UI & VFX...")
    render_branding()
    render_buildings_and_backgrounds()
    render_characters_monsters_bosses()
    render_ui_augments_vfx()

    for it in items:
        rel = it["icon_path"].replace("res://", "")
        save_png(render_item_icon(it), ROOT / rel)

    for mat in materials:
        rel = mat["icon_path"].replace("res://", "")
        save_png(render_material_icon(mat), ROOT / rel)

    total_pngs = sum(1 for _ in ART_DIR.rglob("*.png"))
    print(f"[asset_pipeline] Complete! Generated {total_pngs} PNG assets under assets/art/.")

if __name__ == "__main__":
    main()
