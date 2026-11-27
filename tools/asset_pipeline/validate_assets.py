#!/usr/bin/env python3
"""
Automated Asset, Localization, Audio & Visual Uniqueness Validator
Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)
"""
import csv
import hashlib
import json
import math
import subprocess
import sys
import wave
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data"
ART_DIR = ROOT / "assets" / "art"
AUDIO_DIR = ROOT / "assets" / "audio"
LOC_DIR = ROOT / "assets" / "localization"

BANNED_LEGACY = ["From Anvil to Throne", "모루에서 왕좌까지"]

def exact_case_exists(rel_path: str) -> bool:
    p = ROOT
    for part in Path(rel_path).parts:
        if not p.exists() or not p.is_dir():
            return False
        names = {child.name for child in p.iterdir()}
        if part not in names:
            return False
        p = p / part
    return p.is_file()

def sha256_file(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()

def main():
    errors = []

    # 1. Verify zero underscore-prefixed project directories (Android Gradle exclusion hazard)
    for d in ROOT.rglob("*"):
        if d.is_dir() and not any(x in d.parts for x in (".git", ".godot", ".agents", "__pycache__", "android")):
            if d.name.startswith("_"):
                errors.append(f"Underscore-prefixed directory forbidden: {d.relative_to(ROOT)}")

    # 2. Verify all asset paths referenced in all 18 data/*.json exist on disk with exact case
    referenced_pngs = set()
    for jf in sorted(DATA_DIR.glob("*.json")):
        raw = json.loads(jf.read_text(encoding="utf-8"))
        entries = raw if isinstance(raw, list) else raw.get("entries", [])
        for e in entries:
            if not isinstance(e, dict):
                continue
            for field in ("icon_path", "sprite_sheet", "portrait_path", "background_path"):
                val = e.get(field, "")
                if val:
                    rel = val.replace("res://", "")
                    if not exact_case_exists(rel):
                        errors.append(f"Missing/wrong-case asset {val} referenced in {jf.name}:{e.get('id')}")
                    else:
                        referenced_pngs.add(rel)
            for tp in e.get("tier_sprites", []):
                rel = tp.replace("res://", "")
                if not exact_case_exists(rel):
                    errors.append(f"Missing tier_sprite {tp} in {jf.name}:{e.get('id')}")
                else:
                    referenced_pngs.add(rel)

    # 3. Verify PNG integrity & non-blank pixel variance on all assets/art/**/*.png
    png_files = sorted(ART_DIR.rglob("*.png"))
    if len(png_files) < 400:
        errors.append(f"Expected >= 400 studio art PNGs, found {len(png_files)}")
    for pf in png_files:
        try:
            with Image.open(pf) as im:
                im = im.convert("RGBA")
                arr = np.asarray(im, dtype=np.float32)
                if arr.shape[0] < 16 or arr.shape[1] < 16:
                    errors.append(f"Image too small: {pf.relative_to(ROOT)}")
                if float(np.std(arr[:, :, :3])) < 1.0:
                    errors.append(f"Blank/flat image detected: {pf.relative_to(ROOT)}")
        except Exception as exc:
            errors.append(f"Corrupt PNG {pf.relative_to(ROOT)}: {exc}")

    # 4. Verify Android Adaptive Icon 66/108 safe zone & opaque background
    fg_p = ART_DIR / "branding" / "adaptive_fg_432.png"
    bg_p = ART_DIR / "branding" / "adaptive_bg_432.png"
    if not fg_p.exists() or not bg_p.exists():
        errors.append("Missing Android adaptive icon foreground/background")
    else:
        bg_arr = np.asarray(Image.open(bg_p).convert("RGBA"))
        if int(bg_arr[:, :, 3].min()) < 255:
            errors.append("adaptive_bg_432.png must be 100% opaque")
        fg_arr = np.asarray(Image.open(fg_p).convert("RGBA"))
        # Outer 60px ring outside safe zone must remain transparent
        outer_alpha = max(
            int(fg_arr[:60, :, 3].max()),
            int(fg_arr[-60:, :, 3].max()),
            int(fg_arr[:, :60, 3].max()),
            int(fg_arr[:, -60:, 3].max()),
        )
        if outer_alpha > 0:
            errors.append(f"adaptive_fg_432.png violates safe zone (outer alpha={outer_alpha})")

    # 5. Verify UNIQUE SHA-256 PNG hash for EVERY Unique / Owned-Passive / Legendary+ item!
    items = json.loads((DATA_DIR / "items.json").read_text(encoding="utf-8"))
    special_hashes = {}
    for it in items:
        is_special = bool(it.get("unique", False)) or ("owned_passive" in it) or int(it.get("rarity_rank", 1)) >= 5
        if not is_special:
            continue
        p = ROOT / it["icon_path"].replace("res://", "")
        if not p.exists():
            continue
        h = sha256_file(p)
        if h in special_hashes:
            errors.append(f"Duplicate SHA-256 icon hash between special items '{special_hashes[h]}' and '{it['id']}'")
        special_hashes[h] = it["id"]

    # 6. Verify 4 BGM (.ogg) & >=12 SFX (.wav) exist and have non-silent RMS > -40 dBFS
    req_bgms = ["bgm_main.ogg", "bgm_forge.ogg", "bgm_adventure.ogg", "bgm_kingdom.ogg"]
    for b in req_bgms:
        bp = AUDIO_DIR / "bgm" / b
        if not bp.exists() or bp.stat().st_size < 4096:
            errors.append(f"Missing or tiny BGM: {b}")
        else:
            # Verify readable audio via ffprobe
            r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "default=nw=1:nk=1", str(bp)], capture_output=True, text=True)
            if r.returncode != 0 or float(r.stdout.strip() or 0) < 5.0:
                errors.append(f"Invalid or short BGM {b}: {r.stdout.strip()}")

    sfx_files = sorted((AUDIO_DIR / "sfx").glob("*.wav"))
    if len(sfx_files) < 12:
        errors.append(f"Expected >= 12 SFX wav files, found {len(sfx_files)}")
    for sf in sfx_files:
        with wave.open(str(sf), "rb") as wf:
            frames = np.frombuffer(wf.readframes(wf.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
            rms = float(np.sqrt(np.mean(frames ** 2))) if len(frames) else 0.0
            dbfs = 20.0 * math.log10(max(rms, 1e-9))
            if dbfs < -40.0:
                errors.append(f"Silent SFX {sf.name}: RMS={dbfs:.1f} dBFS")

    # 7. Localization CSV parity & zero legacy title check
    loc_keys_total = 0
    for cf in sorted(LOC_DIR.glob("*.csv")):
        with open(cf, "r", encoding="utf-8") as f:
            reader = csv.DictReader(f)
            for row in reader:
                loc_keys_total += 1
                ko, en = row.get("ko", ""), row.get("en", "")
                if not ko.strip() or not en.strip():
                    errors.append(f"Empty ko/en translation in {cf.name}:{row.get('keys')}")
                for bad in BANNED_LEGACY:
                    if bad in ko or bad in en:
                        errors.append(f"Legacy banned title '{bad}' found in {cf.name}:{row.get('keys')}")

    print(f"[validate_assets] Checked {len(png_files)} PNGs ({len(special_hashes)} unique Legendary+/Passive SHA-256 hashes), "
          f"{len(req_bgms)} BGM, {len(sfx_files)} SFX, {loc_keys_total} loc keys.")
    if errors:
        print(f"[validate_assets] FAILED with {len(errors)} error(s):")
        for e in errors[:30]:
            print(f"  - {e}")
        sys.exit(1)
    print("[validate_assets] PASS (0 errors)")

if __name__ == "__main__":
    main()
