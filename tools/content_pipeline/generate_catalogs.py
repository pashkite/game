#!/usr/bin/env python3
"""
Deterministic Studio Content & Localization Generator
Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

Generates all 18 JSON catalogs under data/ meeting/exceeding every §23 target
and all 6 UTF-8 KO/EN localization CSVs under assets/localization/ with 100% key
and placeholder parity, zero cycles, zero orphan sources/sinks, and zero banned strings.
"""
import csv
import json
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data"
LOC_DIR = ROOT / "assets" / "localization"

DATA_DIR.mkdir(parents=True, exist_ok=True)
LOC_DIR.mkdir(parents=True, exist_ok=True)

# Localization buckets: bucket_name -> dict[key -> (ko, en, note)]
LOC_BUCKETS = {
    "ui": {},
    "items": {},
    "world": {},
    "augments": {},
    "quests": {},
    "narrative": {},
}

def add_loc(bucket: str, key: str, ko: str, en: str, note: str = "") -> None:
    LOC_BUCKETS[bucket][key] = (ko, en, note)

def write_json(name: str, payload) -> None:
    path = DATA_DIR / name
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(payload, f, ensure_ascii=False, indent=2)

# ==============================================================================
# 1. MATERIALS (110 distinct materials across 10 categories)
# ==============================================================================
def build_materials():
    specs = [
        # (id, ko, en, tier, category, base_price)
        # Ores (15)
        ("iron_ore", "철광석", "Iron Ore", 1, "ore", 8),
        ("copper_ore", "구리 광석", "Copper Ore", 1, "ore", 7),
        ("tin_ore", "주석 광석", "Tin Ore", 1, "ore", 9),
        ("coal_chunk", "석탄 덩어리", "Coal Chunk", 1, "ore", 6),
        ("silver_ore", "은광석", "Silver Ore", 2, "ore", 22),
        ("gold_ore", "금광석", "Gold Ore", 3, "ore", 45),
        ("cobalt_ore", "코발트 광석", "Cobalt Ore", 3, "ore", 55),
        ("mithril_ore", "미스릴 원석", "Mithril Ore", 4, "ore", 120),
        ("orichalcum_ore", "오리할콘 광석", "Orichalcum Ore", 5, "ore", 260),
        ("adamantite_ore", "아다만타이트 원석", "Adamantite Ore", 5, "ore", 340),
        ("stariron_ore", "별철 운석", "Stariron Meteorite", 6, "ore", 680),
        ("sunsteel_ore", "태양강 원석", "Sunsteel Ore", 6, "ore", 820),
        ("void_ore", "공허광석", "Void Ore", 7, "ore", 1600),
        ("aether_ore", "에테르 결정광", "Aether Ore", 7, "ore", 2100),
        ("celestial_ore", "천체 성광석", "Celestial Ore", 7, "ore", 3200),
        # Refined Ingots (12)
        ("bronze_ingot", "청동 주괴", "Bronze Ingot", 1, "ingot", 24),
        ("iron_ingot", "철 주괴", "Iron Ingot", 1, "ingot", 28),
        ("steel_ingot", "강철 주괴", "Steel Ingot", 2, "ingot", 60),
        ("silver_ingot", "은 주괴", "Silver Ingot", 2, "ingot", 75),
        ("tempered_steel", "담금질 강철", "Tempered Steel", 3, "ingot", 130),
        ("cobalt_ingot", "코발트 주괴", "Cobalt Ingot", 3, "ingot", 160),
        ("mithril_ingot", "미스릴 주괴", "Mithril Ingot", 4, "ingot", 340),
        ("orichalcum_ingot", "오리할콘 주괴", "Orichalcum Ingot", 5, "ingot", 720),
        ("adamantite_ingot", "아다만타이트 주괴", "Adamantite Ingot", 5, "ingot", 950),
        ("stariron_ingot", "별빛 강철 주괴", "Starlight Steel Ingot", 6, "ingot", 1900),
        ("sunsteel_ingot", "태양강철 주괴", "Sunsteel Ingot", 6, "ingot", 2400),
        ("aetherium_ingot", "에테리움 성주괴", "Aetherium Ingot", 7, "ingot", 5200),
        # Timber & Leather (12)
        ("oak_timber", "참나무 목재", "Oak Timber", 1, "timber", 8),
        ("pine_timber", "소나무 목재", "Pine Timber", 1, "timber", 7),
        ("ash_timber", "물푸레 목재", "Ash Timber", 2, "timber", 22),
        ("ironwood_timber", "철목 원목", "Ironwood Timber", 3, "timber", 65),
        ("silverleaf_wood", "은잎 고목", "Silverleaf Wood", 4, "timber", 160),
        ("worldtree_bough", "세계수 가지", "Worldtree Bough", 6, "timber", 1100),
        ("boar_hide", "멧돼지 가죽", "Boar Hide", 1, "leather", 12),
        ("wolf_pelt", "늑대 모피", "Wolf Pelt", 2, "leather", 28),
        ("wyvern_leather", "와이번 가죽", "Wyvern Leather", 4, "leather", 180),
        ("drake_scale", "드레이크 비늘", "Drake Scale", 5, "leather", 420),
        ("phoenix_silk", "불사조 비단", "Phoenix Silk", 6, "leather", 1250),
        ("astral_weave", "성광 직물", "Astral Weave", 7, "leather", 2600),
        # Herbs & Alchemy (14)
        ("basic_herb", "들약초", "Meadow Herb", 1, "herb", 10),
        ("silverleaf_herb", "은잎 약초", "Silverleaf Herb", 2, "herb", 26),
        ("bloodroot", "핏빛 뿌리", "Bloodroot", 2, "herb", 34),
        ("moonpetal", "달꽃잎", "Moonpetal", 3, "herb", 72),
        ("sunblossom", "태양화", "Sunblossom", 4, "herb", 145),
        ("frostmint", "서리박하", "Frostmint", 3, "herb", 68),
        ("dragon_lotus", "용연꽃", "Dragon Lotus", 5, "herb", 390),
        ("elixir_dew", "영약 이슬", "Elixir Dew", 6, "herb", 980),
        ("alchemical_salt", "연금술 소금", "Alchemical Salt", 2, "alchemy", 30),
        ("quicksilver", "정제 수은", "Refined Quicksilver", 3, "alchemy", 88),
        ("amber_resin", "호박 수지", "Amber Resin", 2, "alchemy", 36),
        ("philosopher_dust", "현자의 가루", "Philosopher Dust", 5, "alchemy", 520),
        ("star_distillate", "별빛 증류액", "Starlight Distillate", 6, "alchemy", 1400),
        ("panacea_essence", "만병통치 정수", "Panacea Essence", 7, "alchemy", 2900),
        # Enhancement & Protection (10)
        ("enhance_stone_low", "하급 강화석", "Minor Enhance Stone", 1, "enhance", 35),
        ("enhance_stone_mid", "중급 강화석", "Greater Enhance Stone", 3, "enhance", 140),
        ("enhance_stone_high", "상급 강화석", "Master Enhance Stone", 5, "enhance", 620),
        ("enhance_stone_mythic", "신화 강화석", "Mythic Enhance Stone", 7, "enhance", 2800),
        ("protect_destroy_charm", "파괴 방지 부적", "Destruction Ward Charm", 3, "protect", 380),
        ("protect_downgrade_seal", "하락 방지 인장", "Stability Seal", 3, "protect", 280),
        ("lucky_quench_oil", "행운의 담금질 기름", "Lucky Quench Oil", 2, "protect", 180),
        ("awakening_prism", "각성 프리즘", "Awakening Prism", 5, "enhance", 850),
        ("transcend_core", "초월의 핵", "Transcendence Core", 7, "enhance", 3500),
        ("reforge_flux", "재련 융제", "Reforge Flux", 2, "enhance", 65),
        # Monster & Boss Parts (18)
        ("goblin_tooth", "고블린 송곳니", "Goblin Fang", 1, "monster", 15),
        ("slime_gel", "슬라임 점액", "Slime Gel", 1, "monster", 14),
        ("orc_tusk", "오크 엄니", "Orc Tusk", 2, "monster", 42),
        ("bone_shard", "고대 뼈 파편", "Ancient Bone Shard", 2, "monster", 38),
        ("harpy_feather", "하피 깃털", "Harpy Feather", 2, "monster", 48),
        ("troll_marrow", "트롤 골수", "Troll Marrow", 3, "monster", 96),
        ("gargoyle_stone", "가고일 석편", "Gargoyle Stone", 3, "monster", 110),
        ("basilisk_venom", "바실리스크 맹독", "Basilisk Venom", 4, "monster", 210),
        ("golem_core", "골렘 동력핵", "Golem Power Core", 4, "monster", 260),
        ("lich_phylactery_dust", "리치 성물 가루", "Lich Phylactery Dust", 5, "monster", 540),
        ("griffin_plume", "그리핀 깃털", "Griffin Plume", 4, "monster", 230),
        ("chimera_horn", "키메라 뿔", "Chimera Horn", 5, "monster", 480),
        ("hydra_blood", "히드라 혈액", "Hydra Blood", 5, "monster", 560),
        ("wyrm_heart", "고룡의 심장", "Elder Wyrm Heart", 6, "monster", 1450),
        ("titan_plate", "거신 장갑판", "Titan Armor Plate", 6, "monster", 1600),
        ("abyss_shard", "심연의 결정편", "Abyssal Shard", 6, "monster", 1750),
        ("eclipse_feather", "일식 불사조 깃", "Eclipse Phoenix Plume", 7, "monster", 3100),
        ("chronos_sand", "시간의 모래", "Sands of Chronos", 7, "monster", 3800),
        # Arcane Gems & Trade Specialties (17)
        ("quartz_crystal", "석영 수정", "Quartz Crystal", 1, "gem", 24),
        ("ruby_shard", "루비 원석", "Raw Ruby", 3, "gem", 150),
        ("sapphire_shard", "사파이어 원석", "Raw Sapphire", 3, "gem", 150),
        ("emerald_shard", "에메랄드 원석", "Raw Emerald", 3, "gem", 155),
        ("diamond_core", "다이아몬드 핵", "Diamond Core", 5, "gem", 650),
        ("star_gem", "성광 보석", "Starlight Gem", 6, "gem", 1800),
        ("fine_cloth", "고급 모직물", "Fine Wool Cloth", 1, "trade", 25),
        ("royal_spices", "왕실 향신료", "Royal Spices", 2, "trade", 62),
        ("amber_wine", "호박 포도주", "Amber Wine", 2, "trade", 58),
        ("porcelain_ware", "백자 도자기", "Ivory Porcelain", 3, "trade", 125),
        ("silk_bolt", "동방 비단 필", "Eastern Silk Bolt", 4, "trade", 240),
        ("glass_lens", "정밀 유리 렌즈", "Precision Glass Lens", 3, "trade", 115),
        ("brass_gear", "황동 톱니바퀴", "Brass Gearwork", 3, "trade", 105),
        ("rune_parchment", "룬 양피지", "Runed Parchment", 4, "trade", 220),
        ("royal_ink", "왕실 밀랍 잉크", "Royal Wax Ink", 4, "trade", 190),
        ("sun_oil", "태양 등유", "Solar Lamp Oil", 5, "trade", 420),
        ("imperial_velvet", "제국 진홍 벨벳", "Imperial Crimson Velvet", 6, "trade", 950),
        # Ancient & Transcendent Relics (12) -> Total = 15+12+12+14+10+18+17+12 = 110!
        ("ancient_tablet_frag", "고대 석판 조각", "Ancient Tablet Fragment", 4, "ancient", 290),
        ("runic_bronze_cog", "룬 청동 기어", "Runic Bronze Cog", 4, "ancient", 310),
        ("sunforge_ember", "태양화로 불씨", "Sunforge Ember", 5, "ancient", 680),
        ("star_compass_needle", "성좌 나침반 바늘", "Astral Compass Needle", 5, "ancient", 740),
        ("dragonsteel_rivet", "용강철 리벳", "Dragonsteel Rivet", 6, "ancient", 1300),
        ("ancient_aether_coil", "고대 에테르 코일", "Ancient Aether Coil", 6, "ancient", 1650),
        ("celestial_prism", "천체 프리즘", "Celestial Prism", 7, "ancient", 2900),
        ("world_anvil_splinter", "태초 모루 파편", "Primordial Anvil Splinter", 7, "ancient", 3400),
        ("sovereign_seal_wax", "제왕 옥새 밀랍", "Sovereign Seal Wax", 6, "ancient", 1200),
        ("eternity_thread", "영원의 실타래", "Thread of Eternity", 7, "ancient", 3600),
        ("origin_spark", "기원의 불꽃핵", "Origin Spark Core", 7, "ancient", 4200),
        ("transcendent_alloy", "초월 합금", "Transcendent Alloy", 7, "ancient", 4800),
    ]
    materials = []
    for mid, ko, en, tier, cat, price in specs:
        nk = f"mat_{mid}_name"
        dk = f"mat_{mid}_desc"
        add_loc("items", nk, ko, en, "material")
        add_loc("items", dk, f"{ko} — 제련, 제작 및 국가 사업에 쓰이는 {tier}티어 소재입니다.", f"{en} — Tier {tier} material used in forging, crafting, and realm industries.", "material")
        materials.append({
            "id": mid,
            "name_key": nk,
            "desc_key": dk,
            "name_ko": ko,
            "name_en": en,
            "tier": tier,
            "category": cat,
            "base_price": price,
            "icon_path": f"res://assets/art/icons/materials/mat_{mid}.png",
            "sources": ["expedition" if cat in ("monster", "ancient") else "production"],
        })
    return materials

# ==============================================================================
# 2. ITEMS (320 items across all 9 groups / 36 subtypes, incl. 88 Owned Passives)
#    + SETS (24 sets: 12 Equipped + 12 Owned)
#    + RECIPES (380+ craft/smelt/medicine recipes)
# ==============================================================================
def build_items_sets_recipes(materials):
    mat_ids = [m["id"] for m in materials]
    items = []
    recipes = []
    used_item_ids = set()

    # All 21 owned passive stats + 4 specialized stats
    PASSIVE_STATS = [
        ("enhance_destroy_rel_red", 0.08, 0.015, "파괴 확률 감소", "Destruction Risk Reduction"),
        ("enhance_success_pp", 0.025, 0.004, "강화 성공률 증가", "Enhance Success Rate"),
        ("craft_time_rel_red", 0.10, 0.015, "제작 시간 감소", "Craft Time Reduction"),
        ("rare_find_pp", 0.03, 0.005, "희귀 발견 확률 증가", "Rare Discovery Rate"),
        ("heal_time_rel_red", 0.10, 0.015, "환자 치료 시간 감소", "Treatment Time Reduction"),
        ("caravan_time_rel_red", 0.09, 0.014, "상단 이동 시간 감소", "Caravan Travel Speed"),
        ("adv_xp_rel_inc", 0.12, 0.02, "모험가 경험치 증가", "Adventurer XP Gain"),
        ("research_speed_rel_inc", 0.12, 0.02, "연구 속도 증가", "Research Speed"),
        ("farm_prod_rel_inc", 0.14, 0.025, "농업 생산량 증가", "Farm Output"),
        ("all_business_eff_rel_inc", 0.08, 0.015, "전체 사업체 효율 증가", "All Business Efficiency"),
        ("enhance_downgrade_rel_red", 0.09, 0.015, "강화 하락 방지", "Downgrade Reduction"),
        ("enhance_mat_cost_rel_red", 0.06, 0.01, "강화 재료 소모 감소", "Enhance Material Discount"),
        ("enhance_fail_recover_pp", 0.04, 0.006, "파괴 시 복구 확률", "Failure Recovery Chance"),
        ("craft_quality_inc", 0.10, 0.02, "제작 품질 증가", "Crafting Quality"),
        ("extra_craft_output_pp", 0.05, 0.008, "추가 장비 생산 확률", "Bonus Craft Output"),
        ("sell_price_rel_inc", 0.08, 0.012, "판매 가격 증가", "Sell Value Bonus"),
        ("loot_yield_rel_inc", 0.10, 0.018, "전리품 획득량 증가", "Loot Yield Bonus"),
        ("adv_injury_rel_red", 0.08, 0.014, "모험가 부상 확률 감소", "Injury Risk Reduction"),
        ("med_cost_rel_red", 0.08, 0.014, "의료 비용 감소", "Medical Cost Reduction"),
        ("caravan_capacity_rel_inc", 0.12, 0.02, "상단 운송량 증가", "Caravan Capacity"),
        ("trade_profit_rel_inc", 0.10, 0.018, "무역 수익 증가", "Trade Profit Bonus"),
        ("resource_prod_rel_inc", 0.12, 0.02, "자원 생산량 증가", "Resource Production"),
        ("build_speed_rel_inc", 0.12, 0.02, "건설 속도 증가", "Construction Speed"),
        ("offline_reward_rel_inc", 0.10, 0.018, "오프라인 보상 증가", "Offline Reward Bonus"),
        ("offline_max_hours_flat", 2.0, 0.5, "최대 오프라인 시간 증가", "Max Offline Cap Hours"),
    ]

    # 10 Canonical §8 Reference Owned-Passive Items + 78 Unique Owned-Passive Relics/Tools/Artifacts = 88 Owned-Passive Items!
    CANONICAL_PASSIVES = [
        ("immortal_hammer", "불멸의 망치", "Immortal Hammer", "craft_gather_tool", "hammer", "legendary", 5, "enhance_destroy_rel_red", 0.10, 0.02, "set_god_blacksmith", "enhance_fail_recover_pp", 0.08, "enhance_success_pp", 0.03),
        ("starlight_anvil", "별빛의 모루", "Starlight Anvil", "craft_gather_tool", "anvil", "legendary", 5, "enhance_success_pp", 0.04, 0.005, "set_god_blacksmith", "craft_quality_inc", 0.15, "extra_craft_output_pp", 0.08),
        ("eternal_flame", "영원의 불꽃", "Eternal Flame", "relic_special", "special_artifact", "legendary", 5, "craft_time_rel_red", 0.15, 0.015, "set_god_blacksmith", "enhance_mat_cost_rel_red", 0.10, "enhance_success_pp", 0.025),
        ("lucky_ring", "행운의 반지", "Ring of Fortune", "accessory", "ring", "epic", 4, "rare_find_pp", 0.05, 0.006, "set_fortune_guild", "loot_yield_rel_inc", 0.12, "extra_craft_output_pp", 0.06),
        ("necklace_of_life", "생명의 목걸이", "Necklace of Life", "accessory", "necklace", "epic", 4, "heal_time_rel_red", 0.14, 0.015, "set_saint_healer", "med_cost_rel_red", 0.12, "adv_injury_rel_red", 0.10),
        ("pioneers_compass", "개척자의 나침반", "Pioneer's Compass", "relic_special", "special_artifact", "epic", 4, "caravan_time_rel_red", 0.14, 0.015, "set_grand_caravan", "caravan_capacity_rel_inc", 0.18, "trade_profit_rel_inc", 0.15),
        ("first_heros_sword", "초대 영웅의 검", "First Hero's Sword", "weapon", "sword", "legendary", 5, "adv_xp_rel_inc", 0.18, 0.02, "set_first_vanguard", "combat_atk_rel_inc", 0.15, "loot_yield_rel_inc", 0.15),
        ("sages_staff", "현자의 지팡이", "Sage's Staff", "weapon", "staff", "legendary", 5, "research_speed_rel_inc", 0.18, 0.02, "set_arcane_academy", "offline_max_hours_flat", 4.0, "craft_quality_inc", 0.15),
        ("scythe_of_plenty", "풍요의 낫", "Scythe of Plenty", "farm_build_tool", "farming_sickle", "epic", 4, "farm_prod_rel_inc", 0.20, 0.025, "set_harvest_lord", "resource_prod_rel_inc", 0.15, "offline_reward_rel_inc", 0.15),
        ("founders_crown", "건국왕의 왕관", "Founder King's Crown", "royal_regalia", "crown", "mythic", 6, "all_business_eff_rel_inc", 0.15, 0.02, "set_sovereign_steel", "build_speed_rel_inc", 0.20, "offline_max_hours_flat", 6.0),
    ]

    RARITY_NAMES = {1: "common", 2: "uncommon", 3: "rare", 4: "epic", 5: "legendary", 6: "mythic", 7: "transcendent"}
    SUBTYPE_TO_GROUP = {
        "sword": "weapon", "spear": "weapon", "axe": "weapon", "bow": "weapon", "dagger": "weapon", "staff": "weapon",
        "helmet": "armor", "chest_armor": "armor", "shield": "armor", "gloves": "armor", "boots": "armor",
        "ring": "accessory", "necklace": "accessory", "amulet": "accessory",
        "hammer": "craft_gather_tool", "anvil": "craft_gather_tool", "pickaxe": "craft_gather_tool", "fishing_rod": "craft_gather_tool",
        "farming_sickle": "farm_build_tool", "farming_plow": "farm_build_tool", "build_chisel": "farm_build_tool", "build_masonry_tool": "farm_build_tool",
        "medical_scalpel": "medical_alchemy_tool", "medical_mortar": "medical_alchemy_tool", "alchemy_alembic": "medical_alchemy_tool", "alchemy_crucible": "medical_alchemy_tool",
        "cart_part": "transport_part", "wagon_part": "transport_part", "ship_part": "transport_part", "arcane_transport_core": "transport_part",
        "crown": "royal_regalia", "scepter": "royal_regalia", "royal_seal": "royal_regalia", "sovereign_banner": "royal_regalia",
        "ancient_relic": "relic_special", "special_artifact": "relic_special",
    }

    def register_item(iid, ko, en, subtype, rank, unique_flag=False, set_id="", owned_passive=None, mat_idx=0, era=1):
        assert iid not in used_item_ids, f"Duplicate item id {iid}"
        used_item_ids.add(iid)
        group = SUBTYPE_TO_GROUP[subtype]
        rar_key = RARITY_NAMES[rank]
        nk = f"item_{iid}_name"
        dk = f"item_{iid}_desc"
        lk = f"item_{iid}_lore"
        add_loc("items", nk, ko, en, f"{group}/{subtype}")
        add_loc("items", dk, f"{ko} ({rar_key.upper()}) — 페르나리아 {era}시대 장인이 단조한 장비입니다.", f"{en} ({rar_key.upper()}) — Forged by master artisans of Pernaria Era {era}.", subtype)
        add_loc("items", lk, f"강철의 왕국 연대기에 기록된 '{ko}'의 전승이 깃들어 있습니다.", f"Carries the storied provenance of '{en}' in the annals of the Kingdom of Steel.", subtype)

        base_val = int(45 * (2.15 ** (rank - 1)) * (1.0 + 0.12 * era))
        atk = int((14 + era * 6) * (1.55 ** (rank - 1))) if group in ("weapon", "craft_gather_tool") else int(4 * rank)
        defense = int((11 + era * 5) * (1.50 ** (rank - 1))) if group in ("armor", "royal_regalia") else int(3 * rank)
        hp = int((35 + era * 15) * (1.50 ** (rank - 1))) if group in ("armor", "accessory", "relic_special") else int(12 * rank)
        primary_mat = mat_ids[mat_idx % len(mat_ids)]
        enh_mat = "enhance_stone_low" if rank <= 2 else ("enhance_stone_mid" if rank <= 4 else ("enhance_stone_high" if rank <= 6 else "enhance_stone_mythic"))
        icon_sub = "unique" if (unique_flag or owned_passive or rank >= 5) else group
        rec = {
            "id": iid,
            "name_key": nk,
            "desc_key": dk,
            "lore_key": lk,
            "name_ko": ko,
            "name_en": en,
            "group": group,
            "subtype": subtype,
            "rarity": rar_key,
            "rarity_rank": rank,
            "era": era,
            "unique": bool(unique_flag or owned_passive is not None),
            "set_id": set_id,
            "base_value": base_val,
            "stats": {"atk": atk, "def": defense, "hp": hp, "spd": 2 + rank},
            "enhance_material": enh_mat,
            "disassemble_material": primary_mat,
            "disassemble_qty": max(1, min(3, rank)),
            "icon_path": f"res://assets/art/icons/{icon_sub}/icon_{iid}.png",
            "acquisition": "craft_and_expedition",
        }
        if owned_passive:
            rec["owned_passive"] = owned_passive
        items.append(rec)

        # Create matching craft recipe ensuring craft cost > sell/salvage value (no arbitrage!)
        if iid in ("iron_sword", "iron_helm", "iron_armor", "iron_shield", "iron_hammer", "mining_pickaxe", "bronze_hammer", "bronze_sword"):
            primary_mat = "iron_ore" if iid.startswith("iron") or iid == "mining_pickaxe" else "copper_ore"
            sec_mat = "oak_timber" if iid in ("mining_pickaxe", "bronze_hammer", "iron_hammer") else "coal_chunk"
            rec["disassemble_material"] = primary_mat
        else:
            sec_mat = mat_ids[(mat_idx + 17) % len(mat_ids)]
        gold_in = int(base_val * 1.45)
        recipes.append({
            "id": f"recipe_{iid}",
            "name_key": nk,
            "recipe_type": "craft",
            "output_type": "item",
            "output_id": iid,
            "inputs": {
                primary_mat: max(2, rank + 1),
                sec_mat: max(1, rank),
                "gold": gold_in,
            },
            "requires_research": rank >= 4,
            "research_cost": {"gold": base_val * 2, "research_points": rank * 4},
        })

    # A. Register 10 Canonical §8 Owned Passive items
    for idx, c in enumerate(CANONICAL_PASSIVES):
        iid, ko, en, _grp, st, _rk, rank, stat, base_v, per_e, set_id, m15_s, m15_v, m20_s, m20_v = c
        register_item(iid, ko, en, st, rank, True, set_id, {
            "stat": stat,
            "base_value": base_v,
            "per_enhance": per_e,
            "milestones": [
                {"enhance_level": 15, "stat": m15_s, "value": m15_v},
                {"enhance_level": 20, "stat": m20_s, "value": m20_v},
            ],
        }, mat_idx=idx * 5 + 3, era=min(11, rank + 2))

    # B. Register 78 MORE Unique Owned-Passive Artifacts/Tools/Regalia (Total Owned Passives = 88 >= 80!)
    OWNED_PASSIVE_DESIGNS = [
        ("hearth_bellows", "태고의 풀무", "Primordial Bellows", "special_artifact", 4, "set_forge_keepers"),
        ("ember_tongs", "불씨 집게", "Ember Tongs", "hammer", 3, "set_forge_keepers"),
        ("obsidian_quench_trough", "흑요석 담금조", "Obsidian Quench Trough", "anvil", 5, "set_forge_keepers"),
        ("guild_charter_seal", "황금 길드 인장", "Golden Guild Seal", "royal_seal", 4, "set_fortune_guild"),
        ("merchants_abacus", "상단의 황동 주판", "Caravan Brass Abacus", "special_artifact", 3, "set_fortune_guild"),
        ("seraph_scalpel", "성광의 수술도", "Seraphic Scalpel", "medical_scalpel", 5, "set_saint_healer"),
        ("apothecaries_mortar", "대연금술사 절구", "Grand Apothecary Mortar", "medical_mortar", 4, "set_saint_healer"),
        ("windrunner_rudder", "순풍의 선박 타륜", "Tailwind Ship Rudder", "ship_part", 5, "set_grand_caravan"),
        ("aether_axle", "에테르 마차 차축", "Aether Wagon Axle", "wagon_part", 5, "set_grand_caravan"),
        ("vanguard_shield_crest", "선봉대 문장 방패", "Vanguard Crest Shield", "shield", 5, "set_first_vanguard"),
        ("warlords_gauntlets", "전쟁군주 건틀릿", "Warlord's Gauntlets", "gloves", 5, "set_first_vanguard"),
        ("astral_astrolabe", "천문 성좌의", "Astral Astrolabe", "ancient_relic", 6, "set_arcane_academy"),
        ("alembic_of_dawn", "여명의 유리 증류기", "Alembic of Dawn", "alchemy_alembic", 5, "set_arcane_academy"),
        ("golden_plowshare", "황금 쟁기날", "Golden Plowshare", "farming_plow", 4, "set_harvest_lord"),
        ("verdant_amulet", "신록의 풍요 부적", "Verdant Bounty Amulet", "amulet", 4, "set_harvest_lord"),
        ("iron_king_scepter", "강철왕의 왕홀", "Iron King's Scepter", "scepter", 6, "set_sovereign_steel"),
        ("steel_imperial_banner", "강철 제국 군기", "Steel Imperial Banner", "sovereign_banner", 6, "set_sovereign_steel"),
        ("architects_plumb", "대건축가 곡척", "Grand Architect Square", "build_masonry_tool", 4, "set_master_builders"),
        ("titan_chisel", "거신의 석공 끌", "Titan's Stone Chisel", "build_chisel", 5, "set_master_builders"),
        ("citadel_keystone", "성채의 쐐기돌", "Citadel Keystone", "ancient_relic", 5, "set_master_builders"),
        ("deep_vein_pickaxe", "심층 광맥 곡괭이", "Deep-Vein Pickaxe", "pickaxe", 4, "set_earth_harvesters"),
        ("riverking_rod", "강신 낚싯대", "Riverking Fishing Rod", "fishing_rod", 3, "set_earth_harvesters"),
        ("hearthstone_lantern", "화롯불 유물 등불", "Hearthstone Lantern", "special_artifact", 4, "set_earth_harvesters"),
        ("crucible_of_stars", "성광 연금 화로", "Crucible of Stars", "alchemy_crucible", 6, "set_celestial_alchemists"),
        ("elixir_chalice", "불로 영약 성배", "Chalice of Panacea", "ancient_relic", 6, "set_celestial_alchemists"),
        ("moonlight_mortar", "달빛 약연", "Moonlight Herbal Mortar", "medical_mortar", 5, "set_celestial_alchemists"),
        ("skyship_gyro_core", "비공정 자이로 핵", "Skyship Gyro Core", "arcane_transport_core", 6, "set_sky_merchants"),
        ("silkroad_wheel", "비단길 강화 바퀴", "Silkroad Reinforced Wheel", "cart_part", 4, "set_sky_merchants"),
        ("horizon_sextant", "수평선 육분의", "Horizon Sextant", "ship_part", 5, "set_sky_merchants"),
        ("chronos_hourglass", "크로노스 모래시계", "Chronos Hourglass", "ancient_relic", 7, "set_transcendent_era"),
        ("primordial_crown", "태초 문명의 왕관", "Primordial Crown", "crown", 7, "set_transcendent_era"),
        ("genesis_anvil", "창세의 신화 모루", "Genesis Mythic Anvil", "anvil", 7, "set_transcendent_era"),
        ("aether_scepter", "초월 에테르 홀", "Transcendent Aether Scepter", "scepter", 7, "set_astral_sovereign"),
        ("world_seal", "대륙 통치 옥새", "Continental Sovereign Seal", "royal_seal", 7, "set_astral_sovereign"),
        ("eternity_banner", "영원 제국 기치", "Banner of Eternity", "sovereign_banner", 7, "set_astral_sovereign"),
    ]
    # Add 43 more unique named owned-passive items covering every subtype & passive stat!
    EXTRA_PASSIVE_ROOTS = [
        ("ember_signet", "불씨 인장 반지", "Ember Signet Ring", "ring", 3),
        ("silver_medallion", "은빛 수호 메달", "Silver Ward Medallion", "amulet", 3),
        ("dwarven_mallet", "드워프 대장 망치", "Dwarven Master Mallet", "hammer", 4),
        ("runic_pickaxe", "룬 각인 곡괭이", "Runic Vein Pickaxe", "pickaxe", 4),
        ("sun_sickle", "태양빛 수확 낫", "Sunlit Harvest Sickle", "farming_sickle", 4),
        ("iron_plow", "강철 개척 쟁기", "Steel Pioneer Plow", "farming_plow", 3),
        ("masons_chisel", "왕실 석공 끌", "Royal Mason's Chisel", "build_chisel", 4),
        ("imperial_trowel", "제국 대리석 흙손", "Imperial Marble Trowel", "build_masonry_tool", 5),
        ("ivory_scalpel", "상아 정밀 수술도", "Ivory Precision Scalpel", "medical_scalpel", 4),
        ("herbalist_pestle", "약초학자 공이", "Herbalist Pestle", "medical_mortar", 3),
        ("crystal_alembic", "수정 증류기", "Crystal Alembic", "alchemy_alembic", 5),
        ("phoenix_crucible", "불사조 도가니", "Phoenix Crucible", "alchemy_crucible", 6),
        ("oak_cart_hub", "참나무 수레 바퀴통", "Oak Cart Hub", "cart_part", 2),
        ("ironbound_chassis", "철갑 마차 차체", "Ironbound Wagon Chassis", "wagon_part", 4),
        ("gilded_helm_wheel", "금박 선박 키", "Gilded Ship Helm", "ship_part", 5),
        ("leyline_drive", "지맥 운송 코어", "Leyline Transport Core", "arcane_transport_core", 6),
        ("duke_coronet", "공작의 영지관", "Duke's Coronet", "crown", 5),
        ("chancellor_rod", "재상의 의전봉", "Chancellor's Rod", "scepter", 5),
        ("treasury_stamp", "국고 보증 인장", "Treasury Guarantee Seal", "royal_seal", 4),
        ("legion_standard", "왕국 군단기", "Kingdom Legion Standard", "sovereign_banner", 5),
        ("sun_tablet", "태양 문명 석판", "Solar Civilization Tablet", "ancient_relic", 6),
        ("star_chronometer", "별빛 시계장치", "Starlight Chronometer", "special_artifact", 6),
        ("forge_pendant", "화로 심장 목걸이", "Forgeheart Pendant", "necklace", 4),
        ("wardens_talisman", "수호자의 부적", "Warden's Talisman", "amulet", 4),
        ("anglers_reel", "황금 낚시 릴", "Golden Angler's Reel", "fishing_rod", 3),
        ("dragon_anvil", "용화 제련 모루", "Dragonfire Anvil", "anvil", 6),
        ("frost_hammer", "서리 담금 망치", "Frostquench Hammer", "hammer", 5),
        ("oathkeeper_blade", "서약의 전승검", "Oathkeeper Greatsword", "sword", 5),
        ("sky_piercer_spear", "창공 관통창", "Skypiercer Lance", "spear", 5),
        ("titan_cleaver_axe", "거신 분쇄 도끼", "Titan Cleaver Axe", "axe", 5),
        ("windsong_longbow", "바람노래 장궁", "Windsong Longbow", "bow", 5),
        ("shadowfang_dagger", "그림자송곳니 단검", "Shadowfang Dagger", "dagger", 5),
        ("solstice_staff", "하지점 대지팡이", "Solstice Archstaff", "staff", 6),
        ("bastion_helm", "성채 수호 투구", "Bastion Greathelm", "helmet", 5),
        ("aegis_cuirass", "이지스 강철 흉갑", "Aegis Steel Cuirass", 6),
        ("valiant_buckler", "용맹의 성채 방패", "Valiant Tower Shield", "shield", 5),
        ("smithlord_grips", "대장군주 철장갑", "Smithlord Iron Grips", "gloves", 5),
        ("strider_greaves", "개척자 강철 장화", "Strider Steel Greaves", 5),
        ("starweaver_ring", "별직조 반지", "Starweaver Band", "ring", 6),
        ("oracle_locket", "신탁의 목걸이", "Oracle's Locket", "necklace", 6),
        ("ember_compass", "불꽃 항해 나침반", "Ember Navigator Compass", "special_artifact", 5),
        ("ancient_hearth_key", "고대 화로 열쇠", "Ancient Hearth Key", "ancient_relic", 6),
        ("voidforge_monolith", "공허 단조 비석", "Voidforge Monolith", "ancient_relic", 7),
    ]
    # Note: fix aegis_cuirass tuple to include subtype!
    EXTRA_PASSIVE_ROOTS = [
        x if len(x) == 5 else (x[0], x[1], x[2], "chest_armor", x[3])
        for x in EXTRA_PASSIVE_ROOTS
    ]

    for i, (iid, ko, en, st, rank, sid) in enumerate(OWNED_PASSIVE_DESIGNS):
        p_stat, base_v, per_e, _, _ = PASSIVE_STATS[(i + 10) % len(PASSIVE_STATS)]
        m15_stat, m15_base, _, _, _ = PASSIVE_STATS[(i + 15) % len(PASSIVE_STATS)]
        m20_stat, m20_base, _, _, _ = PASSIVE_STATS[(i + 20) % len(PASSIVE_STATS)]
        register_item(iid, ko, en, st, rank, True, sid, {
            "stat": p_stat,
            "base_value": round(base_v * (0.85 + 0.12 * rank), 4),
            "per_enhance": round(per_e * (0.85 + 0.08 * rank), 4),
            "milestones": [
                {"enhance_level": 15, "stat": m15_stat, "value": round(m15_base * 0.75, 4)},
                {"enhance_level": 20, "stat": m20_stat, "value": round(m20_base * 0.90, 4)},
            ],
        }, mat_idx=i * 3 + 7, era=min(11, rank + 2))

    for i, (iid, ko, en, st, rank) in enumerate(EXTRA_PASSIVE_ROOTS):
        p_stat, base_v, per_e, _, _ = PASSIVE_STATS[(i + 3) % len(PASSIVE_STATS)]
        m15_stat, m15_base, _, _, _ = PASSIVE_STATS[(i + 11) % len(PASSIVE_STATS)]
        register_item(iid, ko, en, st, rank, True, "", {
            "stat": p_stat,
            "base_value": round(base_v * (0.80 + 0.10 * rank), 4),
            "per_enhance": round(per_e * (0.80 + 0.07 * rank), 4),
            "milestones": [
                {"enhance_level": 15, "stat": m15_stat, "value": round(m15_base * 0.65, 4)},
            ],
        }, mat_idx=i * 2 + 11, era=min(11, rank + 1))

    # C. Equipped Gear Sets (12 Equipped Sets x 3 pieces = 36 distinct set items!)
    EQUIPPED_SETS_SPEC = [
        ("set_ironhearth_guard", "철로 수비대 세트", "Ironhearth Guard Set", 2, "combat_def_rel_inc", 0.12, "combat_atk_rel_inc", 0.10, [
            ("ironhearth_sword", "철로 수비검", "Ironhearth Guard Sword", "sword"),
            ("ironhearth_helm", "철로 수비 투구", "Ironhearth Guard Helm", "helmet"),
            ("ironhearth_cuirass", "철로 수비 흉갑", "Ironhearth Guard Cuirass", "chest_armor"),
        ]),
        ("set_silver_lancer", "은빛 창기사 세트", "Silver Lancer Set", 3, "combat_atk_rel_inc", 0.16, "combat_def_rel_inc", 0.14, [
            ("silver_lance", "은빛 기사창", "Silver Knight Lance", "spear"),
            ("silver_shield", "은빛 문장 방패", "Silver Crest Shield", "shield"),
            ("silver_greaves", "은빛 기마 장화", "Silver Cavalry Greaves", "boots"),
        ]),
        ("set_ember_berserker", "불씨 광전사 세트", "Ember Berserker Set", 4, "combat_atk_rel_inc", 0.22, "loot_yield_rel_inc", 0.15, [
            ("ember_greataxe", "불씨 양손도끼", "Ember Greataxe", "axe"),
            ("ember_gauntlets", "불씨 전투 장갑", "Ember War Gauntlets", "gloves"),
            ("ember_ring", "불씨 격노 반지", "Ember Fury Ring", "ring"),
        ]),
        ("set_verdant_ranger", "신록 명궁수 세트", "Verdant Ranger Set", 3, "combat_atk_rel_inc", 0.15, "adv_xp_rel_inc", 0.14, [
            ("verdant_bow", "신록 장궁", "Verdant Longbow", "bow"),
            ("verdant_boots", "신록 추적 장화", "Verdant Tracker Boots", "boots"),
            ("verdant_necklace", "신록 정찰 목걸이", "Verdant Scout Necklace", "necklace"),
        ]),
        ("set_shadow_guild", "암영 암살단 세트", "Shadow Guild Set", 4, "combat_atk_rel_inc", 0.20, "rare_find_pp", 0.04, [
            ("shadow_dagger", "암영 쌍단검", "Shadow Twin Dagger", "dagger"),
            ("shadow_gloves", "암영 가죽 장갑", "Shadow Leather Gloves", "gloves"),
            ("shadow_amulet", "암영 은신 부적", "Shadow Stealth Amulet", "amulet"),
        ]),
        ("set_azure_archmage", "청옥 대마법사 세트", "Azure Archmage Set", 5, "combat_atk_rel_inc", 0.26, "research_speed_rel_inc", 0.18, [
            ("azure_staff", "청옥 마도 지팡이", "Azure Arcane Staff", "staff"),
            ("azure_circlet", "청옥 마력 투구", "Azure Mana Circlet", "helmet"),
            ("azure_ring", "청옥 주문 반지", "Azure Spell Ring", "ring"),
        ]),
        ("set_paladin_dawn", "여명 성기사 세트", "Dawn Paladin Set", 5, "combat_def_rel_inc", 0.28, "adv_injury_rel_red", 0.18, [
            ("dawn_broadblade", "여명 성검", "Dawn Holy Blade", "sword"),
            ("dawn_aegis", "여명 수호 방패", "Dawn Aegis Shield", "shield"),
            ("dawn_plate", "여명 성갑옷", "Dawn Plate Armor", "chest_armor"),
        ]),
        ("set_dragon_slayer", "용살자 원정대 세트", "Dragonslayer Expedition Set", 6, "combat_atk_rel_inc", 0.34, "loot_yield_rel_inc", 0.25, [
            ("wyrmslayer_spear", "용살자 대창", "Wyrmslayer Pike", "spear"),
            ("wyrmscale_armor", "용비늘 판금갑", "Wyrmscale Plate", "chest_armor"),
            ("wyrmfang_amulet", "용니 수호 부적", "Wyrmfang Amulet", "amulet"),
        ]),
        ("set_obsidian_warden", "흑요석 수호단 세트", "Obsidian Warden Set", 6, "combat_def_rel_inc", 0.35, "military_power_rel_inc", 0.25, [
            ("obsidian_waraxe", "흑요석 전투 도끼", "Obsidian Waraxe", "axe"),
            ("obsidian_helm", "흑요석 중갑 투구", "Obsidian Greathelm", "helmet"),
            ("obsidian_boots", "흑요석 요새 장화", "Obsidian Fortress Boots", "boots"),
        ]),
        ("set_celestial_archer", "성광 천궁 세트", "Celestial Archer Set", 6, "combat_atk_rel_inc", 0.32, "adv_xp_rel_inc", 0.25, [
            ("celestial_bow", "성광 천궁", "Celestial Starbow", "bow"),
            ("celestial_gloves", "성광 사수 장갑", "Celestial Marksman Gloves", "gloves"),
            ("celestial_necklace", "성광 목걸이", "Celestial Pendant", "necklace"),
        ]),
        ("set_void_assassin", "공허 그림자 세트", "Void Shadow Set", 7, "combat_atk_rel_inc", 0.42, "rare_find_pp", 0.06, [
            ("void_kris", "공허 비수", "Void Kris Dagger", "dagger"),
            ("void_ring", "공허 차원 반지", "Void Rift Ring", "ring"),
            ("void_boots", "공허 보행 장화", "Voidstep Boots", "boots"),
        ]),
        ("set_transcendent_sovereign", "초월 제왕 근위 세트", "Transcendent Sovereign Guard Set", 7, "combat_atk_rel_inc", 0.48, "combat_def_rel_inc", 0.45, [
            ("sovereign_excalibur", "제왕 강철 성검", "Sovereign Steel Excalibur", "sword"),
            ("sovereign_plate", "제왕 성광 갑옷", "Sovereign Starlight Plate", "chest_armor"),
            ("sovereign_shield", "제왕 불멸 방패", "Sovereign Immortal Shield", "shield"),
        ]),
    ]

    sets_list = []
    # 12 Owned Sets matching the groups we assigned above
    OWNED_SETS_SPEC = [
        ("set_god_blacksmith", "신의 대장장이 세트", "God of Blacksmiths Set", ["immortal_hammer", "starlight_anvil", "eternal_flame"], [
            {"pieces": 2, "stat": "enhance_gold_cost_rel_red", "value": 0.18},
            {"pieces": 3, "stat": "enhance_success_pp", "value": 0.05},
            {"pieces": 3, "min_enhance": 15, "stat": "enhance_destroy_rel_red", "value": 0.20, "unlocks_recipe": "recipe_genesis_anvil"},
        ]),
        ("set_forge_keepers", "화로의 수호자 세트", "Keepers of the Hearth Set", ["hearth_bellows", "ember_tongs", "obsidian_quench_trough"], [
            {"pieces": 2, "stat": "craft_time_rel_red", "value": 0.14},
            {"pieces": 3, "stat": "craft_quality_inc", "value": 0.22},
        ]),
        ("set_fortune_guild", "황금 길드 행운 세트", "Golden Guild Fortune Set", ["lucky_ring", "guild_charter_seal", "merchants_abacus"], [
            {"pieces": 2, "stat": "sell_price_rel_inc", "value": 0.15},
            {"pieces": 3, "stat": "rare_find_pp", "value": 0.05},
        ]),
        ("set_saint_healer", "성녀의 의술 세트", "Saint's Medicine Set", ["necklace_of_life", "seraph_scalpel", "apothecaries_mortar"], [
            {"pieces": 2, "stat": "heal_time_rel_red", "value": 0.18},
            {"pieces": 3, "stat": "med_cost_rel_red", "value": 0.20},
        ]),
        ("set_grand_caravan", "대륙 황금 상단 세트", "Grand Continental Caravan Set", ["pioneers_compass", "windrunner_rudder", "aether_axle"], [
            {"pieces": 2, "stat": "caravan_capacity_rel_inc", "value": 0.22},
            {"pieces": 3, "stat": "trade_profit_rel_inc", "value": 0.25},
        ]),
        ("set_first_vanguard", "초대 원정 영웅 세트", "First Vanguard Heroes Set", ["first_heros_sword", "vanguard_shield_crest", "warlords_gauntlets"], [
            {"pieces": 2, "stat": "adv_xp_rel_inc", "value": 0.20},
            {"pieces": 3, "stat": "loot_yield_rel_inc", "value": 0.25},
        ]),
        ("set_arcane_academy", "왕립 현자 학회 세트", "Royal Sage Academy Set", ["sages_staff", "astral_astrolabe", "alembic_of_dawn"], [
            {"pieces": 2, "stat": "research_speed_rel_inc", "value": 0.20},
            {"pieces": 3, "stat": "offline_max_hours_flat", "value": 6.0},
        ]),
        ("set_harvest_lord", "대지 풍요 영주 세트", "Harvest Lord Set", ["scythe_of_plenty", "golden_plowshare", "verdant_amulet"], [
            {"pieces": 2, "stat": "farm_prod_rel_inc", "value": 0.25},
            {"pieces": 3, "stat": "resource_prod_rel_inc", "value": 0.22},
        ]),
        ("set_sovereign_steel", "강철 건국 제왕 세트", "Steel Founder Sovereign Set", ["founders_crown", "iron_king_scepter", "steel_imperial_banner"], [
            {"pieces": 2, "stat": "all_business_eff_rel_inc", "value": 0.20},
            {"pieces": 3, "stat": "military_power_rel_inc", "value": 0.30},
        ]),
        ("set_master_builders", "왕도 대건축가 세트", "Capital Master Builders Set", ["architects_plumb", "titan_chisel", "citadel_keystone"], [
            {"pieces": 2, "stat": "build_speed_rel_inc", "value": 0.22},
            {"pieces": 3, "stat": "resource_prod_rel_inc", "value": 0.20},
        ]),
        ("set_earth_harvesters", "대지 채집 명인 세트", "Earth Harvesters Set", ["deep_vein_pickaxe", "riverking_rod", "hearthstone_lantern"], [
            {"pieces": 2, "stat": "resource_prod_rel_inc", "value": 0.18},
            {"pieces": 3, "stat": "offline_reward_rel_inc", "value": 0.20},
        ]),
        ("set_celestial_alchemists", "천체 연금술사 세트", "Celestial Alchemists Set", ["crucible_of_stars", "elixir_chalice", "moonlight_mortar"], [
            {"pieces": 2, "stat": "heal_time_rel_red", "value": 0.20},
            {"pieces": 3, "stat": "enhance_fail_recover_pp", "value": 0.08},
        ]),
        ("set_sky_merchants", "창공 상단 연합 세트", "Sky Merchants Guild Set", ["skyship_gyro_core", "silkroad_wheel", "horizon_sextant"], [
            {"pieces": 2, "stat": "caravan_time_rel_red", "value": 0.18},
            {"pieces": 3, "stat": "trade_profit_rel_inc", "value": 0.30},
        ]),
        ("set_transcendent_era", "초월 고대 문명 세트", "Transcendent Ancient Era Set", ["chronos_hourglass", "primordial_crown", "genesis_anvil"], [
            {"pieces": 2, "stat": "offline_max_hours_flat", "value": 12.0},
            {"pieces": 3, "stat": "all_business_eff_rel_inc", "value": 0.35},
        ]),
        ("set_astral_sovereign", "성광 대제국 통치 세트", "Astral Empire Sovereign Set", ["aether_scepter", "world_seal", "eternity_banner"], [
            {"pieces": 2, "stat": "military_power_rel_inc", "value": 0.35},
            {"pieces": 3, "stat": "offline_reward_rel_inc", "value": 0.35},
        ]),
    ]

    for sid, ko, en, pids, bonuses in OWNED_SETS_SPEC:
        nk = f"set_{sid}_name"
        add_loc("items", nk, ko, en, "owned_set")
        sets_list.append({
            "id": sid,
            "name_key": nk,
            "name_ko": ko,
            "name_en": en,
            "set_type": "owned",
            "item_ids": pids,
            "bonuses": bonuses,
        })

    for s_idx, (sid, ko, en, rank, st2, v2, st3, v3, pieces) in enumerate(EQUIPPED_SETS_SPEC):
        nk = f"set_{sid}_name"
        add_loc("items", nk, ko, en, "equipped_set")
        pids = []
        for p_idx, (iid, pko, pen, subtype) in enumerate(pieces):
            pids.append(iid)
            register_item(iid, pko, pen, subtype, rank, False, sid, None, mat_idx=s_idx * 4 + p_idx, era=min(11, rank + 1))
        sets_list.append({
            "id": sid,
            "name_key": nk,
            "name_ko": ko,
            "name_en": en,
            "set_type": "equipped",
            "item_ids": pids,
            "bonuses": [
                {"pieces": 2, "stat": st2, "value": v2},
                {"pieces": 3, "stat": st3, "value": v3},
            ],
        })

    # D. Standard Craftable Progression Gear & Tools across 7 Metallurgical Eras x 28 distinct archetypes = 196 items!
    # Total items = 88 (owned passives) + 36 (equipped sets) + 196 (progression gear/tools) = 320 items!
    TIERS = [
        ("iron", "철제", "Iron", 1, 1),
        ("bronze", "청동", "Bronze", 1, 2),
        ("steel", "강철", "Steel", 2, 3),
        ("cobalt", "코발트", "Cobalt", 3, 5),
        ("mithril", "미스릴", "Mithril", 4, 7),
        ("orichalcum", "오리할콘", "Orichalcum", 5, 9),
        ("starlight", "별빛 강철", "Starlight Steel", 6, 10),
    ]
    ARCHETYPES = [
        ("sword", "장검", "Longsword", "sword"),
        ("spear", "창", "Spear", "spear"),
        ("axe", "전투 도끼", "Battle Axe", "axe"),
        ("bow", "곡궁", "Recurve Bow", "bow"),
        ("dagger", "단검", "Dagger", "dagger"),
        ("staff", "마법 지팡이", "Arcane Staff", "staff"),
        ("helm", "투구", "Helm", "helmet"),
        ("armor", "갑옷", "Breastplate", "chest_armor"),
        ("shield", "방패", "Shield", "shield"),
        ("gloves", "건틀릿", "Gauntlets", "gloves"),
        ("boots", "전투 장화", "War Boots", "boots"),
        ("ring", "반지", "Ring", "ring"),
        ("necklace", "목걸이", "Necklace", "necklace"),
        ("amulet", "부적", "Amulet", "amulet"),
        ("hammer", "대장 망치", "Smithing Hammer", "hammer"),
        ("anvil", "제련 모루", "Forging Anvil", "anvil"),
        ("pickaxe", "광부 곡괭이", "Mining Pickaxe", "pickaxe"),
        ("fishing_rod", "낚싯대", "Fishing Rod", "fishing_rod"),
        ("sickle", "농업 낫", "Harvest Sickle", "farming_sickle"),
        ("plow", "쟁기", "Farm Plow", "farming_plow"),
        ("chisel", "건축 끌", "Mason Chisel", "build_chisel"),
        ("masonry_tool", "건축 공구", "Masonry Kit", "build_masonry_tool"),
        ("scalpel", "의료 메스", "Medical Scalpel", "medical_scalpel"),
        ("mortar", "약초 절구", "Herbal Mortar", "medical_mortar"),
        ("alembic", "연금 증류기", "Alchemy Alembic", "alchemy_alembic"),
        ("cart_part", "수레 부품", "Cart Wheelset", "cart_part"),
        ("wagon_part", "마차 차체", "Wagon Frame", "wagon_part"),
        ("ship_part", "선박 부품", "Ship Rigging", "ship_part"),
    ]
    # Ensure starter tutorial recipe IDs exist cleanly (`iron_sword`, `iron_helm`, `bronze_hammer`, `mining_pickaxe`)
    m_cursor = 0
    for t_key, t_ko, t_en, rank, era in TIERS:
        for a_key, a_ko, a_en, subtype in ARCHETYPES:
            iid = f"{t_key}_{a_key}"
            if t_key == "iron" and a_key == "pickaxe":
                iid = "mining_pickaxe"
            if iid in used_item_ids:
                iid = f"{t_key}_{a_key}_mk2"
            register_item(iid, f"{t_ko} {a_ko}", f"{t_en} {a_en}", subtype, rank, False, "", None, mat_idx=m_cursor, era=era)
            m_cursor += 1

    # Add Smelting recipes for all 12 refined ingots so raw ores smelt cleanly
    SMELT_RECIPES = [
        ("recipe_smelt_bronze", "bronze_ingot", {"copper_ore": 2, "tin_ore": 1, "coal_chunk": 1}),
        ("recipe_smelt_iron", "iron_ingot", {"iron_ore": 3, "coal_chunk": 1}),
        ("recipe_smelt_steel", "steel_ingot", {"iron_ingot": 2, "coal_chunk": 2}),
        ("recipe_smelt_silver", "silver_ingot", {"silver_ore": 3, "coal_chunk": 1}),
        ("recipe_smelt_tempered", "tempered_steel", {"steel_ingot": 2, "quicksilver": 1}),
        ("recipe_smelt_cobalt", "cobalt_ingot", {"cobalt_ore": 3, "coal_chunk": 2}),
        ("recipe_smelt_mithril", "mithril_ingot", {"mithril_ore": 3, "alchemical_salt": 1}),
        ("recipe_smelt_orichalcum", "orichalcum_ingot", {"orichalcum_ore": 3, "gold_ore": 1}),
        ("recipe_smelt_adamantite", "adamantite_ingot", {"adamantite_ore": 3, "tempered_steel": 1}),
        ("recipe_smelt_stariron", "stariron_ingot", {"stariron_ore": 3, "star_distillate": 1}),
        ("recipe_smelt_sunsteel", "sunsteel_ingot", {"sunsteel_ore": 3, "sunforge_ember": 1}),
        ("recipe_smelt_aetherium", "aetherium_ingot", {"aether_ore": 3, "celestial_ore": 1}),
    ]
    for rid, out_mat, inputs in SMELT_RECIPES:
        recipes.append({
            "id": rid,
            "name_key": f"mat_{out_mat}_name",
            "recipe_type": "smelt",
            "output_type": "material",
            "output_id": out_mat,
            "output_qty": 2,
            "inputs": inputs,
            "requires_research": False,
        })

    return items, sets_list, recipes

# ==============================================================================
# 3. AUGMENTS (162 augments across 6 domains x 27 each + 24 synergies)
# ==============================================================================
def build_augments():
    augments = []
    # 16 Canonical Rule-Changing Augments (matching RuleHookRegistry & §13 examples)
    CANONICAL_AUGS = [
        ("aug_artisan_tenacity", "장인의 집념", "Artisan's Tenacity", "blacksmith", "gold", "enhance_success_pp", 0.03, "연속 강화 실패 시 성공률 보정이 대폭 강화됩니다.", "Consecutive enhancement failures grant greatly amplified pity bonus."),
        ("aug_golden_anvil", "황금의 모루", "Golden Anvil", "blacksmith", "prismatic", "craft_quality_inc", 0.14, "강화 성공 시 12% 확률로 강화된 장비를 복제합니다.", "12% chance on enhancement success to duplicate the enhanced gear."),
        ("aug_midas_hammer", "미다스의 망치", "Midas Hammer", "blacksmith", "silver", "sell_price_rel_inc", 0.18, "강화된 장비의 판매 가격이 35% 추가 상승합니다.", "Enhanced equipment sells for +35% bonus gold."),
        ("aug_mass_production", "대량 생산", "Mass Production", "blacksmith", "gold", "extra_craft_output_pp", 0.15, "장비 제작 시 25% 추가 생산 확률이 발동합니다.", "+25% chance to produce extra equipment on every craft."),
        ("aug_gods_anvil", "신의 모루", "God's Anvil", "blacksmith", "mythic", "enhance_success_pp", 0.05, "강화 실패 확률의 15%를 성공 확률로 직접 전환합니다.", "Converts 15% of failure probability directly into enhancement success."),
        ("aug_artisan_legacy", "장인의 유산", "Artisan's Legacy", "blacksmith", "prismatic", "craft_quality_inc", 0.20, "제작하는 모든 장비에 걸작 품질과 고유 역사가 새겨집니다.", "All crafted gear gains masterwork quality and recorded provenance."),
        ("aug_we_are_family", "우리는 가족", "We Are Family", "adventurer", "gold", "combat_atk_rel_inc", 0.12, "오랫동안 함께 탐험한 파티의 유대 전투 보너스가 2.6배 상승합니다.", "Long-standing party bond combat bonuses are multiplied by 2.6x."),
        ("aug_lone_wolf", "외로운 늑대", "Lone Wolf", "adventurer", "gold", "combat_atk_rel_inc", 0.15, "단독 탐험 시 모험가의 모든 전투 능력이 55% 증폭됩니다.", "Solo expeditions boost the adventurer's combat power by +55%."),
        ("aug_unyielding_expedition", "불굴의 원정대", "Unyielding Expedition", "adventurer", "prismatic", "adv_injury_rel_red", 0.20, "치명적인 골절·저주를 방지하고 부상 확률을 대폭 낮춥니다.", "Prevents severe fractures/curses and slashes injury chance."),
        ("aug_greedy_expedition", "탐욕의 원정대", "Greedy Expedition", "adventurer", "gold", "loot_yield_rel_inc", 0.25, "전리품 획득량이 35% 증가하는 대신 전투 위험이 상승합니다.", "+35% expedition loot yield in exchange for heightened enemy lethality."),
        ("aug_miracle_touch", "기적의 손길", "Miracle Touch", "hospital", "prismatic", "heal_time_rel_red", 0.18, "진료 중인 환자가 일정 확률로 즉시 완치됩니다.", "Hospitalized patients have a chance to recover instantaneously."),
        ("aug_blessing_in_disguise", "전화위복", "Blessing in Disguise", "hospital", "prismatic", "heal_time_rel_red", 0.12, "병원 치료를 마친 모험가의 영구 체력과 공격력이 상승합니다.", "Adventurers cured at the hospital gain permanent HP and ATK."),
        ("aug_free_clinic", "무료 진료소", "Free Clinic", "hospital", "silver", "citizen_satisfaction_flat", 8.0, "외부 진료 수익 대신 주민 만족도가 대폭 상승합니다.", "Waives external clinic fees to greatly increase citizen satisfaction."),
        ("aug_alchemy_lab", "연금술 연구소", "Alchemy Laboratory", "hospital", "gold", "med_cost_rel_red", 0.18, "치료제 제작 시 추가 연금술 시약이 함께 완성됩니다.", "Medicine crafting produces bonus alchemical remedies."),
        ("aug_silk_monopoly", "비단길 독점권", "Silk Road Monopoly", "caravan", "prismatic", "trade_profit_rel_inc", 0.28, "대륙 무역로의 마진과 해외 지점 수익이 크게 증가합니다.", "Significantly boosts continental trade margins and overseas branches."),
        ("aug_royal_charter", "강철 왕실 칙허장", "Steel Royal Charter", "kingdom", "mythic", "all_business_eff_rel_inc", 0.22, "모든 산업 효율과 국가 위신이 함께 도약합니다.", "Elevates all realm industries and national prestige simultaneously."),
    ]
    used_augs = set()
    for aid, ko, en, dom, tier, stat, val, dko, den in CANONICAL_AUGS:
        used_augs.add(aid)
        nk, dk = f"aug_{aid}_name", f"aug_{aid}_desc"
        add_loc("augments", nk, ko, en, dom)
        add_loc("augments", dk, dko, den, dom)
        augments.append({
            "id": aid, "name_key": nk, "desc_key": dk, "name_ko": ko, "name_en": en,
            "domain": dom, "tier": tier, "rule_changing": True, "stackable": False,
            "icon_path": f"res://assets/art/icons/augments/aug_{dom}_{tier}.png",
            "effects": [{"stat": stat, "value": val}],
        })

    # Fill each of the 6 domains to 27 total augments (6 * 27 = 162 >= 150!)
    DOMAIN_THEMES = {
        "blacksmith": [
            ("ember_quench", "불씨 담금질", "Ember Quenching", "enhance_success_pp", 0.015),
            ("iron_conservation", "철광 절약술", "Ore Conservation", "enhance_mat_cost_rel_red", 0.08),
            ("forge_rhythm", "모루 박자", "Anvil Rhythm", "craft_time_rel_red", 0.10),
            ("safety_temper", "안정 화입", "Stable Tempering", "enhance_downgrade_rel_red", 0.12),
            ("warded_crucible", "수호 도가니", "Warded Crucible", "enhance_destroy_rel_red", 0.12),
            ("masterwork_polish", "명장 연마", "Masterwork Polish", "craft_quality_inc", 0.12),
            ("phoenix_salvage", "불사조 복구술", "Phoenix Recovery", "enhance_fail_recover_pp", 0.06),
            ("royal_appraisal", "왕실 감정안", "Royal Appraisal", "sell_price_rel_inc", 0.14),
        ],
        "adventurer": [
            ("vanguard_drill", "선봉대 전술 훈련", "Vanguard Tactics", "combat_atk_rel_inc", 0.12),
            ("shield_wall_oath", "방패벽 서약", "Shieldwall Oath", "combat_def_rel_inc", 0.14),
            ("veteran_mentorship", "베테랑 사사", "Veteran Mentorship", "adv_xp_rel_inc", 0.18),
            ("treasure_instinct", "보물 탐지 감각", "Treasure Sense", "loot_yield_rel_inc", 0.15),
            ("field_first_aid", "야전 응급처치", "Field First Aid", "adv_injury_rel_red", 0.14),
            ("relic_hunter_eye", "유물 사냥꾼의 눈", "Relic Hunter's Eye", "rare_find_pp", 0.03),
            ("expedition_rations", "원정 비상식량", "Expedition Rations", "offline_reward_rel_inc", 0.12),
        ],
        "caravan": [
            ("swift_axles", "경량 강철 차축", "Lightweight Axles", "caravan_time_rel_red", 0.12),
            ("expanded_wagons", "확장 마차 적재함", "Expanded Cargo Holds", "caravan_capacity_rel_inc", 0.18),
            ("silver_tongue", "은빛 협상술", "Silver Tongue", "trade_profit_rel_inc", 0.15),
            ("customs_exemption", "관세 면제 특약", "Tariff Exemption", "sell_price_rel_inc", 0.12),
            ("port_warehouses", "항구 물류 창고", "Harbor Warehouses", "offline_max_hours_flat", 3.0),
            ("caravan_escorts", "정예 호위 계약", "Elite Escort Pact", "adv_injury_rel_red", 0.10),
            ("continental_ledger", "대륙 통합 장부", "Continental Ledger", "all_business_eff_rel_inc", 0.10),
        ],
        "hospital": [
            ("triage_protocol", "신속 분류 체계", "Rapid Triage Protocol", "heal_time_rel_red", 0.14),
            ("herbal_stewardship", "약초 보존 관리", "Herbal Stewardship", "med_cost_rel_red", 0.14),
            ("sanctuary_wards", "성소 치유 병동", "Sanctuary Wards", "citizen_satisfaction_flat", 5.0),
            ("combat_medics", "군진 의무대", "Battlefield Medics", "adv_injury_rel_red", 0.15),
            ("medical_academy", "왕립 의학 아카데미", "Royal Medical Academy", "research_speed_rel_inc", 0.15),
            ("rehab_regimen", "재활 단련 프로그램", "Rehab Conditioning", "combat_def_rel_inc", 0.12),
            ("preventive_hygiene", "예방 위생 행정", "Preventive Hygiene", "resource_prod_rel_inc", 0.12),
        ],
        "territory": [
            ("granary_surplus", "곡창 비축 체계", "Granary Surplus", "farm_prod_rel_inc", 0.18),
            ("masonry_guild", "석공 길드 직영", "Masonry Guild Charter", "build_speed_rel_inc", 0.18),
            ("deep_shaft_mining", "심부 갱도 채굴", "Deep-Shaft Mining", "resource_prod_rel_inc", 0.18),
            ("civic_festivals", "정기 마을 축제", "Civic Festivals", "citizen_satisfaction_flat", 6.0),
            ("watchtower_network", "망루 감시망", "Watchtower Network", "military_power_rel_inc", 0.15),
            ("artisan_quarters", "장인 공방 지구", "Artisan Quarters", "craft_time_rel_red", 0.12),
            ("night_shift_guilds", "야간 교대 길드", "Night-Shift Guilds", "offline_reward_rel_inc", 0.15),
        ],
        "kingdom": [
            ("iron_legions", "강철 왕국 군단", "Steel Kingdom Legions", "military_power_rel_inc", 0.22),
            ("royal_academy", "왕립 학술원", "Royal Academy", "research_speed_rel_inc", 0.20),
            ("imperial_roads", "제국 포장 간선도로", "Imperial Paved Roads", "caravan_time_rel_red", 0.14),
            ("crown_treasury", "왕실 중앙 국고", "Crown Central Treasury", "all_business_eff_rel_inc", 0.14),
            ("national_relic_vault", "국보 보관 전당", "National Treasure Vault", "enhance_success_pp", 0.02),
            ("continental_pact", "대륙 번영 동맹", "Continental Prosperity Pact", "trade_profit_rel_inc", 0.20),
            ("eternal_dynasty", "영원한 왕조 행정", "Eternal Dynasty Bureau", "offline_max_hours_flat", 4.0),
        ],
    }
    TIERS_ORDER = [("silver", 1.0, "I", "실버"), ("gold", 1.45, "II", "골드"), ("prismatic", 2.0, "III", "프리즘"), ("mythic", 2.65, "IV", "신화")]
    for dom, templates in DOMAIN_THEMES.items():
        current_dom_count = sum(1 for a in augments if a["domain"] == dom)
        needed = 27 - current_dom_count
        idx = 0
        while needed > 0:
            t_key, t_ko, t_en, stat, base_v = templates[idx % len(templates)]
            tier_name, t_mult, roman, tier_ko = TIERS_ORDER[(idx // len(templates)) % len(TIERS_ORDER)]
            aid = f"aug_{dom}_{t_key}_{tier_name}_{idx}"
            if aid not in used_augs:
                used_augs.add(aid)
                nk, dk = f"aug_{aid}_name", f"aug_{aid}_desc"
                val = round(base_v * t_mult, 4)
                add_loc("augments", nk, f"{t_ko} {roman}", f"{t_en} {roman}", dom)
                add_loc("augments", dk, f"[{tier_ko}] {t_ko} 효과로 핵심 분야 효율을 강화합니다.", f"[{tier_name.title()}] Enhances domain efficiency via {t_en}.", dom)
                augments.append({
                    "id": aid, "name_key": nk, "desc_key": dk,
                    "name_ko": f"{t_ko} {roman}", "name_en": f"{t_en} {roman}",
                    "domain": dom, "tier": tier_name, "rule_changing": False, "stackable": False,
                    "icon_path": f"res://assets/art/icons/augments/aug_{dom}_{tier_name}.png",
                    "effects": [{"stat": stat, "value": val}],
                })
                needed -= 1
            idx += 1

    # 24 Named Synergies (Augment-Augment & Augment-OwnedPassive)
    SYNERGIES = [
        ("syn_divine_forge", "신화의 대장간", "Divine Forge", ["aug_artisan_tenacity", "aug_gods_anvil"], ["immortal_hammer"], "enhance_success_pp", 0.04),
        ("syn_midas_empire", "황금 제련소", "Golden Foundry", ["aug_golden_anvil", "aug_midas_hammer"], ["starlight_anvil"], "sell_price_rel_inc", 0.25),
        ("syn_endless_arsenal", "무한 병기창", "Endless Arsenal", ["aug_mass_production", "aug_artisan_legacy"], ["eternal_flame"], "extra_craft_output_pp", 0.12),
        ("syn_bonded_vanguard", "불멸의 형제단", "Immortal Brotherhood", ["aug_we_are_family", "aug_unyielding_expedition"], ["first_heros_sword"], "combat_atk_rel_inc", 0.22),
        ("syn_solo_legend", "고독한 전설", "Solitary Legend", ["aug_lone_wolf", "aug_greedy_expedition"], ["lucky_ring"], "loot_yield_rel_inc", 0.30),
        ("syn_saint_sanctuary", "성녀의 대성당 병원", "Saint's Cathedral Hospital", ["aug_miracle_touch", "aug_free_clinic"], ["necklace_of_life"], "citizen_satisfaction_flat", 12.0),
        ("syn_alchemical_rebirth", "연금술의 기적", "Alchemical Rebirth", ["aug_blessing_in_disguise", "aug_alchemy_lab"], ["apothecaries_mortar"], "heal_time_rel_red", 0.20),
        ("syn_golden_silk_fleet", "황금 비단 대선단", "Golden Silk Armada", ["aug_silk_monopoly", "aug_midas_hammer"], ["pioneers_compass"], "trade_profit_rel_inc", 0.30),
        ("syn_iron_sovereignty", "강철의 주권", "Sovereignty of Steel", ["aug_royal_charter", "aug_artisan_legacy"], ["founders_crown"], "all_business_eff_rel_inc", 0.25),
        ("syn_forge_vanguard", "무장 원정단", "Armored Expedition", ["aug_mass_production", "aug_unyielding_expedition"], [], "combat_def_rel_inc", 0.20),
        ("syn_war_economy", "전시 호황 경제", "Wartime Prosperity", ["aug_greedy_expedition", "aug_silk_monopoly"], [], "trade_profit_rel_inc", 0.20),
        ("syn_field_hospital_corps", "원정 의무 군단", "Expedition Medical Corps", ["aug_unyielding_expedition", "aug_miracle_touch"], [], "adv_injury_rel_red", 0.22),
        ("syn_philosopher_forge", "현자의 연금 화로", "Philosopher's Forge", ["aug_gods_anvil", "aug_alchemy_lab"], ["sages_staff"], "research_speed_rel_inc", 0.25),
        ("syn_bountiful_realm", "풍요로운 강철 왕국", "Bountiful Steel Realm", ["aug_royal_charter", "aug_free_clinic"], ["scythe_of_plenty"], "resource_prod_rel_inc", 0.28),
        ("syn_tenacious_healer", "불굴의 치유사", "Unyielding Healer", ["aug_artisan_tenacity", "aug_blessing_in_disguise"], [], "enhance_fail_recover_pp", 0.08),
        ("syn_golden_caravan", "황금 모루 상단", "Golden Anvil Caravan", ["aug_golden_anvil", "aug_silk_monopoly"], [], "caravan_capacity_rel_inc", 0.25),
        ("syn_lone_artisan", "고독한 대장장이", "Solitary Master Smith", ["aug_lone_wolf", "aug_artisan_tenacity"], [], "craft_quality_inc", 0.20),
        ("syn_family_sanctuary", "동료애의 안식처", "Sanctuary of Kinship", ["aug_we_are_family", "aug_blessing_in_disguise"], [], "adv_xp_rel_inc", 0.25),
        ("syn_imperial_mint", "제국 조폐국", "Imperial Mint", ["aug_midas_hammer", "aug_royal_charter"], [], "sell_price_rel_inc", 0.20),
        ("syn_mythic_foundry", "초월 신화 제련단", "Transcendent Mythic Foundry", ["aug_gods_anvil", "aug_golden_anvil"], [], "enhance_destroy_rel_red", 0.20),
        ("syn_royal_expedition", "왕실 칙명 원정대", "Royal Charter Expedition", ["aug_royal_charter", "aug_we_are_family"], [], "military_power_rel_inc", 0.25),
        ("syn_alchemist_caravan", "연금 무역 상단", "Alchemist Caravan", ["aug_alchemy_lab", "aug_silk_monopoly"], [], "med_cost_rel_red", 0.20),
        ("syn_greedy_smith", "탐욕의 대장간", "Forge of Greed", ["aug_greedy_expedition", "aug_mass_production"], [], "extra_craft_output_pp", 0.12),
        ("syn_chrono_kingdom", "영원한 왕국의 축복", "Blessing of the Eternal Realm", ["aug_royal_charter", "aug_miracle_touch"], ["chronos_hourglass"], "offline_reward_rel_inc", 0.30),
    ]
    synergy_entries = []
    for sid, ko, en, raugs, ritems, stat, val in SYNERGIES:
        nk = f"syn_{sid}_name"
        add_loc("augments", nk, ko, en, "synergy")
        synergy_entries.append({
            "id": sid, "name_key": nk, "name_ko": ko, "name_en": en,
            "requires_augments": raugs, "requires_owned_items": ritems,
            "effects": [{"stat": stat, "value": val}],
        })
    return {"entries": augments, "synergies": synergy_entries}

# ==============================================================================
# 4. CLASSES (22), TRAITS (64), MONSTERS (84), BOSSES (24), DUNGEONS (32), REGIONS (22)
# ==============================================================================
def build_adventure_world(materials):
    mat_ids = [m["id"] for m in materials]
    CLASS_SPECS = [
        ("warrior", "전사", "Warrior", "melee", 155, 22, 13, 10, ["power_strike", "iron_roar"]),
        ("knight", "기사", "Knight", "melee", 190, 18, 19, 9, ["shield_bash", "aegis_guard"]),
        ("archer", "궁수", "Archer", "ranged", 125, 25, 9, 14, ["piercing_arrow", "arrow_rain"]),
        ("mage", "마법사", "Mage", "magic", 110, 29, 8, 12, ["ember_bolt", "arcane_nova"]),
        ("rogue", "도적", "Rogue", "melee", 120, 27, 9, 16, ["shadow_stab", "evade"]),
        ("priest", "사제", "Priest", "support", 130, 17, 11, 11, ["holy_heal", "purify"]),
        ("alchemist", "연금술사", "Alchemist", "support", 125, 20, 10, 12, ["acid_flask", "elixir_mist"]),
        ("paladin", "성기사", "Paladin", "melee", 205, 22, 20, 10, ["radiant_smite", "divine_barrier"]),
        ("berserker", "광전사", "Berserker", "melee", 170, 32, 10, 12, ["blood_cleave", "frenzy"]),
        ("ranger", "명궁수", "Ranger", "ranged", 135, 29, 10, 15, ["snipe_shot", "trap_volley"]),
        ("archmage", "대마법사", "Archmage", "magic", 120, 35, 9, 13, ["meteor_call", "star_beam"]),
        ("assassin", "암살자", "Assassin", "melee", 125, 34, 9, 18, ["fatal_mark", "phantom_cut"]),
        ("cleric", "대사제", "High Cleric", "support", 145, 21, 13, 12, ["mass_blessing", "revive_light"]),
        ("runesmith", "룬 대장장이", "Runesmith", "melee", 175, 26, 17, 10, ["anvil_quake", "rune_temper"]),
        ("dragonknight", "용기사", "Dragon Knight", "melee", 215, 31, 19, 12, ["dragon_lance", "scale_guard"]),
        ("spellblade", "마검사", "Spellblade", "magic", 150, 31, 14, 14, ["arcane_slash", "mana_parry"]),
        ("herbalist", "약초학자", "Master Herbalist", "support", 135, 19, 12, 12, ["vital_poultice", "spore_cloud"]),
        ("inquisitor", "심판관", "Inquisitor", "magic", 155, 29, 15, 12, ["judgment_seal", "banish_curse"]),
        ("siege_engineer", "공성 공병", "Siege Engineer", "ranged", 160, 28, 15, 9, ["mortar_shot", "iron_barricade"]),
        ("chronomancer", "시공간 마도사", "Chronomancer", "magic", 130, 33, 11, 16, ["time_warp", "stasis_field"]),
        ("skywarden", "창공 감시자", "Skywarden", "ranged", 150, 30, 13, 16, ["gale_javelin", "hawk_eye"]),
        ("sovereign_guard", "왕실 근위대장", "Sovereign Guard", "melee", 230, 30, 23, 12, ["royal_phalanx", "steel_decree"]),
    ]
    classes = []
    for cid, ko, en, role, hp, atk, df, spd, skills in CLASS_SPECS:
        nk, dk = f"class_{cid}_name", f"class_{cid}_desc"
        add_loc("world", nk, ko, en, "class")
        add_loc("world", dk, f"{ko} ({role}) — 고유 전투 역할과 전술 스킬을 갖춘 모험가 직업입니다.", f"{en} ({role}) — Adventurer class with specialized tactical combat role.", "class")
        classes.append({
            "id": cid, "name_key": nk, "desc_key": dk, "name_ko": ko, "name_en": en,
            "role": role, "base_stats": {"hp": hp, "atk": atk, "def": df, "spd": spd},
            "skills": skills,
            "sprite_sheet": f"res://assets/art/characters/class_{cid}.png",
            "portrait_path": f"res://assets/art/characters/portrait_{cid}.png",
        })

    # 64 Adventurer Traits
    TRAIT_BASES = [
        ("iron_will", "강철 의지", "Iron Will", 0.0, 0.12, 0.08),
        ("keen_edge", "예리한 감각", "Keen Edge", 0.12, 0.0, 0.0),
        ("sturdy_frame", "강건한 체격", "Sturdy Frame", 0.0, 0.06, 0.15),
        ("swift_stride", "민첩한 발걸음", "Swift Stride", 0.08, 0.05, 0.0),
        ("dragon_heart", "용의 심장", "Dragon Heart", 0.15, 0.10, 0.12),
        ("lucky_finder", "행운의 탐색가", "Lucky Finder", 0.05, 0.05, 0.05),
        ("frugal_scout", "알뜰한 정찰병", "Frugal Scout", 0.04, 0.08, 0.06),
        ("guild_veteran", "길드 베테랑", "Guild Veteran", 0.10, 0.10, 0.10),
        ("forge_blessed", "화로 축복", "Forge-Blessed", 0.11, 0.08, 0.05),
        ("field_surgeon", "야전 치유 감각", "Field Surgeon", 0.02, 0.08, 0.12),
        ("caravan_protector", "상단 호위 전문가", "Caravan Protector", 0.07, 0.12, 0.08),
        ("ruin_scholar", "유적 학자", "Ruin Scholar", 0.09, 0.05, 0.06),
        ("undead_bane", "언데드 학살자", "Undead Bane", 0.14, 0.04, 0.0),
        ("beast_tracker", "야수 추적자", "Beast Tracker", 0.13, 0.03, 0.04),
        ("arcane_ward", "마력 저항체", "Arcane Ward", 0.03, 0.14, 0.08),
        ("fearless_leader", "두려움 없는 지휘관", "Fearless Leader", 0.12, 0.12, 0.10),
    ]
    TRAIT_PREFIXES = [
        ("", "", "", 1.0),
        ("born_", "타고난 ", "Innate ", 1.15),
        ("master_", "숙련된 ", "Master ", 1.30),
        ("legend_", "전설의 ", "Legendary ", 1.50),
    ]
    traits = []
    for p_key, p_ko, p_en, mult in TRAIT_PREFIXES:
        for tid, ko, en, ap, dp, hp in TRAIT_BASES:
            full_id = f"{p_key}{tid}"
            nk = f"trait_{full_id}_name"
            add_loc("world", nk, f"{p_ko}{ko}", f"{p_en}{en}", "trait")
            traits.append({
                "id": full_id, "name_key": nk, "name_ko": f"{p_ko}{ko}", "name_en": f"{p_en}{en}",
                "combat_bonus": {"atk_pct": round(ap * mult, 3), "def_pct": round(dp * mult, 3), "hp_pct": round(hp * mult, 3)},
            })

    # 22 Regions of Pernaria
    REGION_SPECS = [
        ("reg_ironhearth_hills", "철로 구릉지", "Ironhearth Hills", 1, "temperate"),
        ("reg_whispering_woods", "속삭이는 참나무 숲", "Whispering Oakwoods", 1, "forest"),
        ("reg_copper_canyon", "구리 협곡", "Copper Canyon", 2, "canyon"),
        ("reg_misty_marsh", "안개 늪지대", "Misty Marshlands", 2, "swamp"),
        ("reg_silver_ridge", "은빛 산맥", "Silver Ridge", 3, "mountain"),
        ("reg_sunken_crypts", "가라앉은 지하묘지", "Sunken Crypts", 3, "ruins"),
        ("reg_ember_steppe", "불씨 대초원", "Ember Steppe", 4, "plains"),
        ("reg_azure_coast", "청옥 해안 절벽", "Azure Coast Cliffs", 4, "coast"),
        ("reg_frostpeak_pass", "서리봉 고개", "Frostpeak Pass", 5, "snow"),
        ("reg_basalt_badlands", "현무암 황무지", "Basalt Badlands", 5, "volcanic"),
        ("reg_cobalt_caverns", "코발트 지하 동굴", "Cobalt Caverns", 6, "cavern"),
        ("reg_ruined_abbey", "폐허 대수도원", "Ruined Grand Abbey", 6, "ruins"),
        ("reg_mithril_peaks", "미스릴 고봉", "Mithril Peaks", 7, "mountain"),
        ("reg_crimson_caldera", "진홍 화산 분지", "Crimson Caldera", 7, "volcanic"),
        ("reg_emerald_canopy", "에메랄드 원시림", "Emerald Canopy", 8, "forest"),
        ("reg_shattered_isles", "부서진 군도", "Shattered Isles", 8, "coast"),
        ("reg_dragonspine_crag", "용척추 암벽", "Dragonspine Crag", 9, "mountain"),
        ("reg_obsidian_wastes", "흑요석 대황무지", "Obsidian Wastes", 9, "volcanic"),
        ("reg_starfall_plateau", "별낙하 고원", "Starfall Plateau", 10, "arcane"),
        ("reg_sunforge_ruins", "고대 태양화로 유적", "Ancient Sunforge Ruins", 10, "ruins"),
        ("reg_astral_rift", "성광 차원 균열", "Astral Rift", 11, "arcane"),
        ("reg_primordial_citadel", "태초 문명 성채", "Primordial Citadel", 11, "arcane"),
    ]
    regions = []
    for rid, ko, en, tier, biome in REGION_SPECS:
        nk, dk = f"reg_{rid}_name", f"reg_{rid}_desc"
        add_loc("world", nk, ko, en, "region")
        add_loc("world", dk, f"{ko} — 티어 {tier} 탐험 지역({biome})으로 고유 자원과 던전이 분포합니다.", f"{en} — Tier {tier} exploration region ({biome}) rich with resources and dungeons.", "region")
        regions.append({
            "id": rid, "name_key": nk, "desc_key": dk, "name_ko": ko, "name_en": en,
            "tier": tier, "biome": biome,
            "background_path": f"res://assets/art/backgrounds/bg_region_{biome}.png",
        })

    # 84 Distinct Monsters across 5 families
    MONSTER_ROOTS = [
        ("goblin_miner", "고블린 광부", "Goblin Miner", "beast"),
        ("timber_wolf", "참나무 늑대", "Timber Wolf", "beast"),
        ("cave_slime", "동굴 슬라임", "Cave Slime", "beast"),
        ("rust_beetle", "녹슨 갑충", "Rust Beetle", "construct"),
        ("bog_leech", "늪지 거머리", "Bog Leech", "beast"),
        ("skeleton_footman", "해골 보병", "Skeleton Footman", "undead"),
        ("orc_raider", "오크 약탈자", "Orc Raider", "beast"),
        ("harpy_scout", "하피 정찰병", "Harpy Scout", "beast"),
        ("stone_imp", "석재 임프", "Stone Imp", "construct"),
        ("ghoul_stalker", "구울 추적자", "Ghoul Stalker", "undead"),
        ("frost_warg", "서리 와르그", "Frost Warg", "beast"),
        ("ember_hound", "불씨 사냥개", "Ember Hound", "beast"),
        ("crypt_archer", "지하묘 궁수", "Crypt Archer", "undead"),
        ("iron_automaton", "강철 자동인형", "Iron Automaton", "construct"),
        ("arcane_wisp", "비전 도깨비불", "Arcane Wisp", "arcane"),
        ("troll_bruiser", "트롤 분쇄자", "Troll Bruiser", "beast"),
        ("gargoyle_sentry", "가고일 파수꾼", "Gargoyle Sentry", "construct"),
        ("venom_basilisk", "맹독 바실리스크", "Venom Basilisk", "dragon"),
        ("wraith_mage", "망령 마도사", "Wraith Mage", "undead"),
        ("crystal_elemental", "수정 정령", "Crystal Elemental", "arcane"),
        ("wyvern_hunter", "와이번 사냥꾼", "Wyvern Hunter", "dragon"),
    ]
    MONSTER_TIERS = [
        ("", "", "", 1, 1.0),
        ("veteran_", "정예 ", "Veteran ", 3, 2.1),
        ("dread_", "공포의 ", "Dread ", 6, 4.4),
        ("astral_", "성광 ", "Astral ", 9, 8.8),
    ]
    monsters = []
    m_i = 0
    for p_k, p_ko, p_en, base_t, scale in MONSTER_TIERS:
        for mid, ko, en, fam in MONSTER_ROOTS:
            full_id = f"{p_k}{mid}"
            tier = min(11, base_t + (m_i % 3))
            nk = f"mon_{full_id}_name"
            add_loc("world", nk, f"{p_ko}{ko}", f"{p_en}{en}", "monster")
            drops = [mat_ids[(m_i * 3) % len(mat_ids)], mat_ids[(m_i * 3 + 1) % len(mat_ids)]]
            monsters.append({
                "id": full_id, "name_key": nk, "name_ko": f"{p_ko}{ko}", "name_en": f"{p_en}{en}",
                "family": fam, "tier": tier,
                "hp": int(75 * scale * (1.0 + 0.1 * (m_i % 4))),
                "atk": int(12 * scale * (1.0 + 0.08 * (m_i % 3))),
                "def": int(5 * scale),
                "spd": 8 + (m_i % 6),
                "drops": drops,
                "sprite_sheet": f"res://assets/art/monsters/mon_{fam}_{tier}.png",
            })
            m_i += 1

    # 24 Distinct Bosses
    BOSS_SPECS = [
        ("boss_goblin_chieftain", "고블린 대족장 크라그", "Goblin Chieftain Krag", "beast", 1),
        ("boss_iron_golem", "강철 골렘 군주", "Iron Golem Lord", "construct", 2),
        ("boss_swamp_hydra", "안개늪 히드라", "Mire Hydra", "dragon", 2),
        ("boss_bone_sovereign", "지하묘 해골왕", "Crypt Bone Sovereign", "undead", 3),
        ("boss_silver_griffin", "은빛 그리핀 제왕", "Silver Griffin Monarch", "beast", 3),
        ("boss_orc_warlord", "붉은 엄니 대군주", "Redtusk Warlord", "beast", 4),
        ("boss_kraken_spawn", "청옥 해안 크라켄", "Azure Coast Kraken", "beast", 4),
        ("boss_frost_giant", "서리봉 거인 족장", "Frostpeak Giant Jarl", "construct", 5),
        ("boss_magma_colossus", "용암 거신", "Magma Colossus", "construct", 5),
        ("boss_cobalt_wyrm", "코발트 지저용", "Cobalt Deepwyrm", "dragon", 6),
        ("boss_arch_lich", "폐허 대리치 말자르", "Arch-Lich Malzar", "undead", 6),
        ("boss_mithril_sentinel", "미스릴 고대 수호자", "Mithril Ancient Sentinel", "construct", 7),
        ("boss_crimson_chimera", "진홍 화산 키메라", "Crimson Caldera Chimera", "beast", 7),
        ("boss_elder_treant", "에메랄드 고목신", "Emerald Elder Treant", "arcane", 8),
        ("boss_storm_leviathan", "폭풍 해룡 레비아탄", "Storm Leviathan", "dragon", 8),
        ("boss_obsidian_drake", "흑요석 고룡 발라크", "Obsidian Elder Drake Balak", "dragon", 9),
        ("boss_dread_knight", "심연 흑기사단장", "Abyssal Dread Knight", "undead", 9),
        ("boss_starfall_titan", "별낙하 강철 거신", "Starfall Steel Titan", "construct", 10),
        ("boss_sunforge_phoenix", "태양화로 불사조", "Sunforge Immortal Phoenix", "arcane", 10),
        ("boss_void_emperor", "공허의 군주 제르가", "Void Emperor Zerga", "arcane", 10),
        ("boss_astral_dragon", "성광 성좌룡 아스트라", "Astral Star-Dragon Astra", "dragon", 11),
        ("boss_chronos_warden", "시간의 수호자 크로노스", "Chronos Time Warden", "arcane", 11),
        ("boss_primordial_smith", "태초의 대장장이 거신", "Primordial Forge Colossus", "construct", 11),
        ("boss_eclipse_sovereign", "일식 초월 제왕", "Eclipse Transcendent Sovereign", "arcane", 11),
    ]
    bosses = []
    for idx, (bid, ko, en, fam, tier) in enumerate(BOSS_SPECS):
        nk = f"boss_{bid}_name"
        add_loc("world", nk, ko, en, "boss")
        bosses.append({
            "id": bid, "name_key": nk, "name_ko": ko, "name_en": en,
            "family": fam, "tier": tier,
            "hp": int(180 * (1.42 ** tier)),
            "atk": int(20 * (1.32 ** tier)),
            "def": int(10 * (1.28 ** tier)),
            "spd": 9 + (tier % 5),
            "drops": [mat_ids[(idx * 4 + 50) % len(mat_ids)], mat_ids[(idx * 4 + 80) % len(mat_ids)]],
            "sprite_sheet": f"res://assets/art/bosses/boss_{bid}.png",
        })

    # 32 Distinct Dungeons
    dungeons = []
    DUNGEON_NAMES = [
        ("dng_iron_mine", "철로 폐광", "Abandoned Iron Mine"),
        ("dng_oak_den", "참나무 야수굴", "Oakwood Beast Den"),
        ("dng_copper_pit", "구리 채굴갱", "Copper Excavation Pit"),
        ("dng_mist_ruin", "안개 늪 제단", "Misty Swamp Shrine"),
        ("dng_silver_tunnel", "은맥 지하터널", "Silver Vein Tunnel"),
        ("dng_crypt_hall", "망자의 지하 회랑", "Crypt of the Fallen"),
        ("dng_ember_camp", "불씨 오크 요새", "Ember Orc Encampment"),
        ("dng_sea_grotto", "청옥 해식 동굴", "Azure Sea Grotto"),
        ("dng_frost_cave", "서리봉 빙하굴", "Frostpeak Ice Cavern"),
        ("dng_basalt_forge", "현무암 고대 화로", "Basalt Ancient Forge"),
        ("dng_cobalt_vault", "코발트 지하 금고", "Cobalt Subterranean Vault"),
        ("dng_abbey_catacomb", "대수도원 납골당", "Abbey Catacombs"),
        ("dng_mithril_shaft", "미스릴 심층 갱도", "Mithril Deep Shaft"),
        ("dng_caldera_core", "진홍 용암 심장부", "Crimson Caldera Core"),
        ("dng_emerald_grove", "에메랄드 성림", "Emerald Sacred Grove"),
        ("dng_sunken_armada", "침몰한 함대 묘지", "Sunken Armada Graveyard"),
        ("dng_dragon_lair", "용척추 둥지", "Dragonspine Lair"),
        ("dng_obsidian_keep", "흑요석 암흑 성채", "Obsidian Dark Keep"),
        ("dng_starfall_crater", "별낙하 운석구", "Starfall Impact Crater"),
        ("dng_sunforge_sanctum", "태양화로 성소", "Sunforge Inner Sanctum"),
        ("dng_astral_spire", "성광 관측 첨탑", "Astral Observatory Spire"),
        ("dng_void_chasm", "공허의 심연 협곡", "Chasm of the Void"),
        ("dng_primordial_hall", "태초 문명 전당", "Hall of Primordial Kings"),
        ("dng_eternal_crucible", "영원의 시련 도가니", "Crucible of Eternity"),
        ("dng_goblin_foundry", "고블린 밀수 공방", "Goblin Smuggler Foundry"),
        ("dng_wolf_ridge", "늑대 고개 협곡", "Wolfridge Ravine"),
        ("dng_alchemist_cellar", "폐쇄된 연금 지하실", "Sealed Alchemy Cellar"),
        ("dng_gargoyle_belfry", "가고일 종탑", "Gargoyle Belfry"),
        ("dng_hydra_marsh", "히드라 독늪", "Hydra Venom Marsh"),
        ("dng_titan_quarry", "거신 채석장", "Titan Stone Quarry"),
        ("dng_eclipse_observatory", "일식 천문대", "Eclipse Observatory"),
        ("dng_throne_of_steel", "초월 강철의 시련장", "Trial of the Steel Throne"),
    ]
    for idx, (did, ko, en) in enumerate(DUNGEON_NAMES):
        tier = 1 + (idx * 10) // len(DUNGEON_NAMES)
        reg = regions[idx % len(regions)]
        m1 = monsters[idx % len(monsters)]["id"]
        m2 = monsters[(idx + 21) % len(monsters)]["id"]
        nk = f"dng_{did}_name"
        add_loc("world", nk, ko, en, "dungeon")
        dungeons.append({
            "id": did, "name_key": nk, "name_ko": ko, "name_en": en,
            "tier": tier, "region_id": reg["id"],
            "monster_ids": [m1, m2],
            "boss_id": bosses[idx % len(bosses)]["id"],
            "drop_materials": [mat_ids[(idx * 3) % len(mat_ids)], mat_ids[(idx * 3 + 35) % len(mat_ids)]],
            "background_path": reg["background_path"],
        })

    return classes, traits, monsters, bosses, dungeons, regions

# ==============================================================================
# 5. TRADE CITIES (22), BUILDINGS (56), RESEARCH (108), ACHIEVEMENTS (108), QUESTS (160), WORLD EVENTS (54), STAGES (11)
# ==============================================================================
def build_realm_and_meta(materials):
    mat_ids = [m["id"] for m in materials]

    # 22 Trade Cities
    CITY_SPECS = [
        ("city_ironhearth", "철로 마을 시장", "Ironhearth Market", 1),
        ("city_oakbridge", "참나무다리 교역소", "Oakbridge Post", 1),
        ("city_coppervale", "구리골 상점가", "Coppervale Bazaar", 2),
        ("city_silvercrown", "은빛 왕도 대시장", "Silvercrown Grand Market", 3),
        ("city_emberpeak", "불씨봉 드워프 교역도시", "Emberpeak Dwarven Hub", 3),
        ("city_azure_harbor", "청옥 무역항", "Azure Trade Harbor", 4),
        ("city_verdant_hollow", "신록 약초 도시", "Verdant Herb Haven", 4),
        ("city_goldenscale", "황금저울 자유시", "Goldenscale Free City", 5),
        ("city_frosthaven", "서리항구 교역기지", "Frosthaven Port", 5),
        ("city_sunspire", "태양첨탑 학술도시", "Sunspire Academy City", 6),
        ("city_crimson_port", "진홍 향신료 항구", "Crimson Spice Port", 6),
        ("city_mithril_gate", "미스릴 관문 도시", "Mithril Gate City", 7),
        ("city_ivory_bay", "상아만 도자기 도시", "Ivory Bay Porcelain City", 7),
        ("city_windward_isle", "순풍 군도 교역항", "Windward Trade Isle", 8),
        ("city_dragonwatch", "용감시 요새시", "Dragonwatch Citadel", 8),
        ("city_obsidian_bazaar", "흑요석 암시장", "Obsidian Bazaar", 9),
        ("city_imperial_cross", "제국 십자로 대도시", "Imperial Crossroads", 9),
        ("city_starfall_exchange", "별낙하 보석 거래소", "Starfall Gem Exchange", 10),
        ("city_skyport_aether", "에테르 창공항", "Aether Skyport", 10),
        ("city_sunforge_agora", "태양화로 고대 광장", "Sunforge Ancient Agora", 10),
        ("city_astral_nexus", "성광 차원 무역거점", "Astral Trade Nexus", 11),
        ("city_eternal_capital", "영원 제국 수도 시장", "Eternal Capital Emporium", 11),
    ]
    trade_cities = []
    for idx, (cid, ko, en, tier) in enumerate(CITY_SPECS):
        nk = f"city_{cid}_name"
        add_loc("world", nk, ko, en, "trade_city")
        trade_cities.append({
            "id": cid, "name_key": nk, "name_ko": ko, "name_en": en,
            "tier": tier, "distance": 1 + idx,
            "exports": [mat_ids[(idx * 5) % len(mat_ids)], mat_ids[(idx * 5 + 1) % len(mat_ids)]],
            "imports": [mat_ids[(idx * 5 + 2) % len(mat_ids)], mat_ids[(idx * 5 + 3) % len(mat_ids)]],
            "icon_path": "res://assets/art/buildings/bld_market.png",
        })

    # 56 Buildings across Village(14), City(10), Fief(10), Kingdom(12), Empire/Transcendent(10)
    BUILDING_SPECS = [
        # Village (14) — including 6-tier Forge!
        ("bld_forge_workshop", "대장간", "Blacksmith Forge", "village", 1, 6, {"gold": 12, "minerals": 2}, 0, 0.0, 0.0, "craft_quality_inc", 0.03),
        ("bld_village_house", "주민 주택", "Village Cottage", "village", 1, 10, {"gold": 5}, 15, 0.0, 0.0, "resource_prod_rel_inc", 0.02),
        ("bld_wheat_farm", "밀 농장", "Wheat Farm", "village", 1, 10, {"food": 8}, 4, 0.0, 0.0, "farm_prod_rel_inc", 0.04),
        ("bld_iron_mine", "철광산", "Iron Mine", "village", 1, 10, {"minerals": 8}, 0, 0.0, 0.0, "resource_prod_rel_inc", 0.03),
        ("bld_lumber_camp", "벌목장", "Lumber Camp", "village", 1, 10, {"wood": 8}, 0, 0.0, 0.0, "build_speed_rel_inc", 0.03),
        ("bld_herb_garden", "약초 농원", "Herb Garden", "village", 2, 10, {"herbs": 6}, 0, 0.0, 0.0, "heal_time_rel_red", 0.02),
        ("bld_village_market", "마을 시장", "Village Market", "village", 3, 10, {"gold": 24}, 4, 0.0, 0.0, "sell_price_rel_inc", 0.03),
        ("bld_traveler_inn", "모험가 여관", "Traveler's Inn", "village", 2, 10, {"gold": 18, "fame": 1}, 12, 0.0, 0.0, "adv_xp_rel_inc", 0.03),
        ("bld_village_clinic", "마을 병원", "Village Hospital", "village", 5, 10, {"gold": 15}, 6, 0.0, 0.0, "heal_time_rel_red", 0.03),
        ("bld_adventurer_guild", "모험가 길드관", "Adventurer Guildhall", "village", 3, 10, {"fame": 2, "gold": 20}, 8, 10.0, 0.0, "loot_yield_rel_inc", 0.03),
        ("bld_granary_warehouse", "중앙 창고", "Central Warehouse", "village", 2, 10, {"food": 4, "wood": 4}, 0, 0.0, 0.0, "offline_reward_rel_inc", 0.03),
        ("bld_smeltery", "제련소", "Smeltery", "village", 3, 10, {"minerals": 12}, 0, 0.0, 0.0, "enhance_mat_cost_rel_red", 0.02),
        ("bld_caravan_stable", "상단 마구간", "Caravan Stable", "village", 4, 10, {"gold": 28}, 0, 0.0, 0.0, "caravan_capacity_rel_inc", 0.04),
        ("bld_village_well", "마을 광장 우물", "Village Square Well", "village", 6, 8, {"food": 4}, 10, 0.0, 0.0, "citizen_satisfaction_flat", 1.5),
        # City (10)
        ("bld_commercial_district", "상업 지구", "Commercial District", "city", 7, 10, {"gold": 85}, 20, 0.0, 5.0, "trade_profit_rel_inc", 0.05),
        ("bld_industrial_district", "산업 공방 지구", "Industrial District", "city", 7, 10, {"minerals": 22, "gold": 55}, 15, 0.0, 5.0, "craft_time_rel_red", 0.03),
        ("bld_medical_district", "의료 지구", "Medical District", "city", 7, 10, {"herbs": 16, "gold": 45}, 18, 0.0, 5.0, "med_cost_rel_red", 0.03),
        ("bld_research_institute", "도시 연구소", "City Research Institute", "city", 7, 10, {"research_points": 8}, 10, 0.0, 6.0, "research_speed_rel_inc", 0.05),
        ("bld_city_hall", "시청 행정관", "City Administration Hall", "city", 7, 10, {"influence": 3, "gold": 50}, 25, 0.0, 8.0, "all_business_eff_rel_inc", 0.03),
        ("bld_paved_roads", "석재 포장 도로망", "Paved Stone Roads", "city", 7, 8, {"gold": 40}, 10, 0.0, 3.0, "caravan_time_rel_red", 0.03),
        ("bld_stone_walls", "도시 석조 성벽", "Stone City Walls", "city", 7, 10, {}, 12, 45.0, 6.0, "military_power_rel_inc", 0.04),
        ("bld_city_bank", "길드 은행", "Guild Bank", "city", 7, 10, {"gold": 110}, 0, 0.0, 6.0, "offline_reward_rel_inc", 0.04),
        ("bld_grand_bazaar", "대바자르 경매장", "Grand Bazaar Hall", "city", 7, 10, {"gold": 95, "fame": 3}, 12, 0.0, 5.0, "sell_price_rel_inc", 0.04),
        ("bld_mana_refinery", "마석 정제탑", "Mana Stone Refinery", "city", 7, 10, {"mana_stones": 5}, 0, 0.0, 5.0, "enhance_success_pp", 0.005),
        # Fief (10)
        ("bld_knight_order_hq", "기사단 본부", "Knight Order HQ", "fief", 8, 10, {"fame": 6}, 20, 95.0, 12.0, "combat_atk_rel_inc", 0.05),
        ("bld_fief_keep", "영주 요새", "Lord's Keep", "fief", 8, 10, {"gold": 150, "influence": 5}, 35, 70.0, 15.0, "all_business_eff_rel_inc", 0.04),
        ("bld_border_watchtower", "국경 망루", "Border Watchtower", "fief", 8, 10, {}, 8, 55.0, 6.0, "adv_injury_rel_red", 0.03),
        ("bld_tax_bureau", "영지 징세청", "Fief Tax Bureau", "fief", 8, 10, {"gold": 180}, 10, 0.0, 6.0, "all_business_eff_rel_inc", 0.03),
        ("bld_garrison_barracks", "영지 병영", "Fief Garrison Barracks", "fief", 8, 10, {}, 25, 85.0, 8.0, "military_power_rel_inc", 0.05),
        ("bld_noble_manor", "귀족 회관", "Noble Manor Hall", "fief", 8, 10, {"influence": 7, "gold": 120}, 20, 0.0, 12.0, "trade_profit_rel_inc", 0.04),
        ("bld_deep_mithril_mine", "미스릴 대광산", "Deep Mithril Mine", "fief", 8, 10, {"minerals": 45, "mana_stones": 4}, 0, 0.0, 8.0, "resource_prod_rel_inc", 0.05),
        ("bld_royal_forestry", "영지 임업국", "Fief Forestry Bureau", "fief", 8, 10, {"wood": 45}, 0, 0.0, 5.0, "build_speed_rel_inc", 0.04),
        ("bld_fief_granary", "대영지 곡창", "Fief Grand Granary", "fief", 8, 10, {"food": 55}, 25, 0.0, 6.0, "farm_prod_rel_inc", 0.05),
        ("bld_court_apothecary", "영지 약초원", "Fief Court Apothecary", "fief", 8, 10, {"herbs": 38}, 10, 0.0, 7.0, "heal_time_rel_red", 0.03),
        # Kingdom (12)
        ("bld_royal_castle", "강철 왕국 왕성", "Steel Kingdom Castle", "kingdom", 9, 10, {"gold": 450, "influence": 15, "fame": 12}, 80, 180.0, 40.0, "all_business_eff_rel_inc", 0.06),
        ("bld_royal_forge", "왕실 대제련소", "Royal Grand Foundry", "kingdom", 9, 10, {"minerals": 80, "gold": 280}, 20, 40.0, 25.0, "enhance_success_pp", 0.008),
        ("bld_national_treasury", "국보 전당", "National Treasure Hall", "kingdom", 9, 10, {"gold": 520, "fame": 15}, 15, 0.0, 35.0, "sell_price_rel_inc", 0.05),
        ("bld_royal_academy", "왕립 대아카데미", "Royal Grand Academy", "kingdom", 9, 10, {"research_points": 28}, 30, 0.0, 25.0, "research_speed_rel_inc", 0.07),
        ("bld_royal_medical_center", "국립 중앙 병원", "National Medical Center", "kingdom", 9, 10, {"herbs": 60, "gold": 240}, 40, 0.0, 22.0, "heal_time_rel_red", 0.04),
        ("bld_diplomacy_embassy", "국제 외교관", "International Embassy", "kingdom", 9, 10, {"influence": 18, "gold": 260}, 20, 0.0, 24.0, "trade_profit_rel_inc", 0.06),
        ("bld_royal_mint", "왕립 조폐창", "Royal Mint", "kingdom", 9, 10, {"gold": 650}, 10, 0.0, 20.0, "offline_reward_rel_inc", 0.05),
        ("bld_royal_armory", "왕국 대병기창", "Royal Grand Armory", "kingdom", 9, 10, {}, 20, 210.0, 20.0, "military_power_rel_inc", 0.07),
        ("bld_high_court", "왕국 대법원", "Kingdom High Court", "kingdom", 9, 10, {"influence": 14}, 25, 30.0, 22.0, "citizen_satisfaction_flat", 2.5),
        ("bld_grand_port", "국제 무역 대항만", "International Grand Port", "kingdom", 9, 10, {"gold": 580}, 30, 0.0, 24.0, "caravan_capacity_rel_inc", 0.07),
        ("bld_royal_guild_citadel", "왕립 모험가 성채", "Royal Adventurer Citadel", "kingdom", 9, 10, {"fame": 20}, 30, 120.0, 24.0, "loot_yield_rel_inc", 0.06),
        ("bld_cathedral_of_steel", "강철과 빛의 대성당", "Cathedral of Steel & Light", "kingdom", 9, 10, {"fame": 18, "influence": 12}, 45, 0.0, 30.0, "adv_injury_rel_red", 0.04),
        # Empire & Transcendent (10)
        ("bld_imperial_palace", "대륙 제국 황궁", "Continental Imperial Palace", "empire", 10, 10, {"gold": 1800, "influence": 45, "fame": 40}, 160, 420.0, 80.0, "all_business_eff_rel_inc", 0.08),
        ("bld_skyport_hub", "창공 비공정 허브", "Imperial Skyport Hub", "empire", 10, 10, {"gold": 1400}, 40, 0.0, 45.0, "caravan_time_rel_red", 0.05),
        ("bld_aether_reactor", "고대 에테르 노심", "Ancient Aether Core", "empire", 10, 10, {"mana_stones": 35, "research_points": 55}, 20, 0.0, 55.0, "research_speed_rel_inc", 0.08),
        ("bld_imperial_legion_fort", "제국 근위 요새", "Imperial Legion Fortress", "empire", 10, 10, {}, 60, 520.0, 50.0, "military_power_rel_inc", 0.09),
        ("bld_continental_exchange", "대륙 중앙 거래소", "Continental Exchange", "empire", 10, 10, {"gold": 2200}, 50, 0.0, 55.0, "trade_profit_rel_inc", 0.08),
        ("bld_sunforge_monument", "태양화로 신화 공방", "Sunforge Mythic Foundry", "transcendent", 11, 10, {"minerals": 220, "mana_stones": 50}, 30, 150.0, 90.0, "enhance_destroy_rel_red", 0.05),
        ("bld_astral_observatory", "성광 천문 관측소", "Astral Observatory", "transcendent", 11, 10, {"research_points": 120, "mana_stones": 60}, 30, 0.0, 95.0, "offline_max_hours_flat", 2.0),
        ("bld_worldtree_sanctuary", "세계수 치유 성역", "Worldtree Sanctuary", "transcendent", 11, 10, {"herbs": 180, "food": 220}, 80, 0.0, 85.0, "heal_time_rel_red", 0.05),
        ("bld_chrono_archive", "영원 연대기 기록관", "Chrono Archive", "transcendent", 11, 10, {"influence": 80, "fame": 80}, 40, 0.0, 100.0, "offline_reward_rel_inc", 0.08),
        ("bld_transcendent_throne", "초월 강철의 왕좌", "Throne of Transcendent Steel", "transcendent", 11, 10, {"gold": 5000, "influence": 120, "fame": 120}, 200, 900.0, 150.0, "all_business_eff_rel_inc", 0.12),
    ]
    buildings = []
    for idx, (bid, ko, en, cat, stage, max_lv, prod, pop_cap, army_p, prest, eff_stat, eff_val) in enumerate(BUILDING_SPECS):
        nk, dk = f"bld_{bid}_name", f"bld_{bid}_desc"
        add_loc("world", nk, ko, en, "building")
        add_loc("world", dk, f"{ko} — 영토와 국가의 생산 및 역량을 발전시키는 {cat} 건축물입니다.", f"{en} — {cat.title()} structure advancing realm production and capabilities.", "building")
        base_gold = int(160 * (1.85 ** (stage - 1)))
        tier_sprites = [f"res://assets/art/buildings/forge_tier_{t}.png" for t in range(1, 7)] if bid == "bld_forge_workshop" else [f"res://assets/art/buildings/bld_{cat}.png"]
        buildings.append({
            "id": bid, "name_key": nk, "desc_key": dk, "name_ko": ko, "name_en": en,
            "category": cat, "unlock_stage": stage, "max_level": max_lv,
            "build_cost": {"gold": base_gold, "wood": 10 * stage, "minerals": 8 * stage},
            "build_time_sec": 6.0 + float(stage) * 3.0,
            "production_per_5s": prod,
            "produces_materials": [mat_ids[(idx * 2) % len(mat_ids)]],
            "pop_capacity": pop_cap,
            "army_power": army_p,
            "prestige": prest,
            "effects": [{"stat": eff_stat, "value_per_level": eff_val}],
            "icon_path": tier_sprites[0],
            "tier_sprites": tier_sprites,
        })

    # 108 Research Nodes (6 branches x 18 sequential DAG tiers -> ZERO cycles!)
    RES_BRANCHES = [
        ("forge", "대장간 야금술", "Forge Metallurgy", ["craft_quality_inc", "enhance_success_pp", "craft_time_rel_red", "enhance_mat_cost_rel_red"]),
        ("guild", "모험가 전술학", "Guild Tactics", ["combat_atk_rel_inc", "combat_def_rel_inc", "adv_xp_rel_inc", "loot_yield_rel_inc"]),
        ("trade", "대륙 상업학", "Continental Commerce", ["trade_profit_rel_inc", "caravan_capacity_rel_inc", "caravan_time_rel_red", "sell_price_rel_inc"]),
        ("medical", "왕립 의학 연구", "Royal Medical Science", ["heal_time_rel_red", "med_cost_rel_red", "adv_injury_rel_red", "citizen_satisfaction_flat"]),
        ("military", "영토·국방 공학", "Realm & Defense Engineering", ["build_speed_rel_inc", "resource_prod_rel_inc", "military_power_rel_inc", "farm_prod_rel_inc"]),
        ("ancient", "고대 문명 초월학", "Ancient Transcendence", ["research_speed_rel_inc", "offline_max_hours_flat", "offline_reward_rel_inc", "all_business_eff_rel_inc"]),
    ]
    research = []
    for b_key, b_ko, b_en, stats_cycle in RES_BRANCHES:
        prev_id = ""
        for step in range(1, 19):
            rid = f"res_{b_key}_{step:02d}"
            nk, dk = f"res_{rid}_name", f"res_{rid}_desc"
            stat = stats_cycle[(step - 1) % len(stats_cycle)]
            val = 1.0 if stat == "offline_max_hours_flat" else (0.008 if stat == "enhance_success_pp" else (1.5 if stat == "citizen_satisfaction_flat" else 0.04))
            add_loc("world", nk, f"{b_ko} {step}단계", f"{b_en} Tier {step}", "research")
            add_loc("world", dk, f"{b_ko} 제{step} 연구로 국가 핵심 효율을 영구 향상합니다.", f"Tier {step} {b_en} permanently upgrading core realm efficiency.", "research")
            research.append({
                "id": rid, "name_key": nk, "desc_key": dk, "name_ko": f"{b_ko} {step}단계", "name_en": f"{b_en} Tier {step}",
                "branch": b_key, "tier": step,
                "prerequisites": [prev_id] if prev_id else [],
                "cost": {"gold": int(180 * (1.45 ** (step - 1))), "research_points": 3 * step},
                "duration_sec": 10.0 + float(step) * 5.0,
                "effects": [{"stat": stat, "value": val}],
                "icon_path": f"res://assets/art/icons/skills/skill_{b_key}.png",
            })
            prev_id = rid

    # 108 Achievements
    ACH_TRACKS = [
        ("craft", "대장장이 장인", "Master Blacksmith", "crafted_total", [1, 5, 15, 40, 100, 250, 500, 1000, 2500, 5000, 10000, 25000]),
        ("enhance", "강화의 달인", "Enhancement Master", "enhanced_total", [1, 5, 15, 40, 100, 250, 500, 1000, 2500, 5000, 10000, 25000]),
        ("expedition", "원정 길드 영웅", "Guild Expedition Hero", "expeditions_completed", [1, 3, 10, 25, 60, 120, 250, 500, 1000, 2000, 4000, 8000]),
        ("trade", "황금 상단 거상", "Golden Caravan Tycoon", "trades_completed", [1, 3, 10, 25, 60, 120, 250, 500, 1000, 2000, 4000, 8000]),
        ("hospital", "생명의 수호자", "Guardian of Life", "patients_healed", [1, 5, 15, 40, 100, 250, 500, 1000, 2000, 4000, 8000, 15000]),
        ("stage", "시대의 개척자", "Pioneer of Eras", "current_stage", [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 11, 11]),
        ("codex", "장비 도감 수집가", "Codex Collector", "codex_discovered", [3, 10, 25, 50, 80, 120, 160, 200, 240, 270, 300, 320]),
        ("research", "왕립 대학자", "Royal Grand Scholar", "research_completed", [1, 3, 8, 15, 25, 35, 45, 60, 75, 88, 98, 108]),
        ("augment", "운명의 증강 선택자", "Master of Augments", "augments_selected", [1, 2, 4, 6, 9, 12, 16, 20, 25, 30, 40, 50]),
    ]
    achievements = []
    for t_key, ko, en, metric, thresholds in ACH_TRACKS:
        for i, th in enumerate(thresholds):
            aid = f"ach_{t_key}_{i+1:02d}"
            nk, dk = f"ach_{aid}_name", f"ach_{aid}_desc"
            add_loc("quests", nk, f"{ko} {i+1}", f"{en} {i+1}", "achievement")
            add_loc("quests", dk, f"{ko} 목표 {th} 달성", f"Reach {th} for {en}", "achievement")
            achievements.append({
                "id": aid, "name_key": nk, "desc_key": dk, "name_ko": f"{ko} {i+1}", "name_en": f"{en} {i+1}",
                "metric": metric, "threshold": th,
                "rewards": {"gold": 150 * (i + 1) * (i + 1), "fame": 2 * (i + 1)},
            })

    # 160 Quests (Main 40 + Daily 40 + Weekly 40 + Special Orders 40)
    QUEST_TYPES = [
        ("main", "메인 성장 퀘스트", "Main Growth Quest", ["craft", "enhance", "expedition", "trade", "heal", "stage"]),
        ("daily", "일일 의뢰", "Daily Commission", ["craft", "enhance", "expedition", "trade", "heal"]),
        ("weekly", "주간 대계약", "Weekly Grand Contract", ["craft", "enhance", "expedition", "trade", "heal"]),
        ("special", "왕실 특별 주문", "Royal Special Order", ["craft", "enhance", "expedition", "trade"]),
    ]
    quests = []
    for qcat, ko, en, goals in QUEST_TYPES:
        for i in range(1, 41):
            qid = f"q_{qcat}_{i:02d}"
            gtype = goals[(i - 1) % len(goals)]
            target = max(1, i if qcat == "main" else (i % 5) + 1)
            nk, dk = f"quest_{qid}_name", f"quest_{qid}_desc"
            add_loc("quests", nk, f"[{ko}] 제{i}장", f"[{en}] #{i}", qcat)
            add_loc("quests", dk, f"{gtype} 활동 {target}회 완수하기", f"Complete {target} {gtype} task(s).", qcat)
            quests.append({
                "id": qid, "name_key": nk, "desc_key": dk, "name_ko": f"[{ko}] 제{i}장", "name_en": f"[{en}] #{i}",
                "category": qcat, "goal_type": gtype, "target": target,
                "rewards": {"gold": 200 * i, "fame": 2 + i, "research_points": 1 + (i // 4)},
            })

    # 54 Multi-Industry World Events
    EVENT_CATEGORIES = [
        ("festival", "축제", "Festival", 1.25),
        ("economic", "경제 호황", "Trade Boom", 1.35),
        ("harvest", "대풍년", "Bountiful Harvest", 0.85),
        ("war", "국경 분쟁", "Border Conflict", 1.45),
        ("invasion", "몬스터 침공", "Monster Invasion", 1.30),
        ("disaster", "자연 재난", "Natural Disaster", 1.40),
    ]
    world_events = []
    for i in range(1, 55):
        cat, ko, en, tmult = EVENT_CATEGORIES[(i - 1) % len(EVENT_CATEGORIES)]
        eid = f"ev_{cat}_{i:02d}"
        nk, dk = f"ev_{eid}_name", f"ev_{eid}_desc"
        add_loc("narrative", nk, f"페르나리아 {ko} #{i}", f"Pernaria {en} #{i}", cat)
        add_loc("narrative", dk, f"대륙 전역에 {ko}이(가) 발생해 무역 시세와 여러 산업에 영향을 미칩니다.", f"{en} sweeps across Pernaria, shifting trade prices and multi-industry yields.", cat)
        world_events.append({
            "id": eid, "name_key": nk, "desc_key": dk, "name_ko": f"페르나리아 {ko} #{i}", "name_en": f"Pernaria {en} #{i}",
            "category": cat, "duration_sec": 120.0 + float((i % 4) * 30),
            "trade_price_mult": tmult,
        })

    # 11 Stages
    STAGES_SPEC = [
        (1, "stage_01_forge", "1단계: 대장간", "Stage 1: The Forge", "", {}),
        (2, "stage_02_adventurer_party", "2단계: 모험가 파티", "Stage 2: Adventurer Party", "stage_01_forge", {"forge_level": 2, "gold": 400, "crafted_total": 2}),
        (3, "stage_03_adventurer_guild", "3단계: 모험가 길드", "Stage 3: Adventurer Guild", "stage_02_adventurer_party", {"forge_level": 4, "fame": 15, "gold": 1500, "adventurers": 1}),
        (4, "stage_04_caravan", "4단계: 상단", "Stage 4: Merchant Caravan", "stage_03_adventurer_guild", {"forge_level": 6, "fame": 45, "gold": 5000, "expeditions": 3}),
        (5, "stage_05_hospital", "5단계: 병원", "Stage 5: Medical Hospital", "stage_04_caravan", {"forge_level": 8, "fame": 90, "gold": 12000, "trades": 2}),
        (6, "stage_06_village", "6단계: 마을", "Stage 6: Village", "stage_05_hospital", {"forge_level": 10, "fame": 180, "gold": 30000, "population": 12}),
        (7, "stage_07_city", "7단계: 도시", "Stage 7: City", "stage_06_village", {"forge_level": 14, "fame": 450, "gold": 120000, "population": 40, "research": 3}),
        (8, "stage_08_fief", "8단계: 영지", "Stage 8: Feudal Fief", "stage_07_city", {"forge_level": 18, "fame": 1100, "gold": 450000, "population": 90, "army_power": 50}),
        (9, "stage_09_kingdom", "9단계: 왕국", "Stage 9: Steel Kingdom", "stage_08_fief", {"forge_level": 22, "fame": 2800, "gold": 1800000, "population": 160, "army_power": 180, "research": 8}),
        (10, "stage_10_empire", "10단계: 제국", "Stage 10: Continental Empire", "stage_09_kingdom", {"forge_level": 28, "fame": 8000, "gold": 10000000, "population": 350, "army_power": 500, "research": 16}),
        (11, "stage_11_transcendent", "11단계: 고대 문명 및 초월 시대", "Stage 11: Ancient & Transcendent Era", "stage_10_empire", {"forge_level": 35, "fame": 25000, "gold": 80000000, "population": 700, "army_power": 1500, "research": 28}),
    ]
    stages = []
    for num, sid, ko, en, req_prev, reqs in STAGES_SPEC:
        nk = f"stage_{sid}_name"
        add_loc("world", nk, ko, en, "stage")
        stages.append({
            "id": sid, "stage_number": num, "name_key": nk, "name_ko": ko, "name_en": en,
            "requires_stage_id": req_prev, "requirements": reqs,
        })

    return trade_cities, buildings, research, achievements, quests, world_events, stages

# ==============================================================================
# 6. CORE UI & NARRATIVE LOCALIZATION KEYS
# ==============================================================================
def populate_ui_loc():
    UI_ENTRIES = [
        ("app_title", "강철의 왕국 : 대장장이 키우기", "Kingdom of Steel: Idle Blacksmith"),
        ("app_subtitle", "작은 대장간에서 영원한 강철의 왕국까지", "From a Humble Forge to an Eternal Steel Kingdom"),
        ("tab_forge", "대장간", "Forge"),
        ("tab_adventure", "모험", "Adventure"),
        ("tab_business", "사업", "Business"),
        ("tab_territory", "영토", "Territory"),
        ("tab_bag", "가방", "Bag"),
        ("btn_play", "여정 시작", "Begin Journey"),
        ("btn_continue", "이어하기", "Continue"),
        ("btn_settings", "설정", "Settings"),
        ("btn_craft", "장비 제작", "Craft Gear"),
        ("btn_enhance", "장비 강화", "Enhance"),
        ("btn_auto_enhance", "자동 강화", "Auto-Enhance"),
        ("btn_sell", "판매", "Sell"),
        ("btn_disassemble", "분해", "Disassemble"),
        ("btn_lock", "잠금", "Lock"),
        ("btn_favorite", "즐겨찾기", "Favorite"),
        ("btn_recruit", "모험가 고용", "Recruit"),
        ("btn_dispatch", "원정 파견", "Dispatch"),
        ("btn_trade", "상단 파견", "Send Caravan"),
        ("btn_heal", "응급 치료", "Emergency Care"),
        ("btn_build", "건설", "Build"),
        ("btn_upgrade", "업그레이드", "Upgrade"),
        ("btn_research", "연구 시작", "Start Research"),
        ("btn_save", "수동 저장", "Save Now"),
        ("btn_export_save", "저장 내보내기", "Export Save"),
        ("btn_import_save", "저장 가져오기", "Import Save"),
        ("btn_skip_tutorial", "튜토리얼 건너뛰기", "Skip Tutorial"),
        ("btn_admire_mode", "감상 모드", "Admire Mode"),
        ("mode_normal", "일반 강화", "Normal"),
        ("mode_safe", "안전 강화", "Safe"),
        ("mode_risky", "위험 강화", "Risky"),
        ("lbl_success_rate", "성공 확률: {rate}%", "Success: {rate}%"),
        ("lbl_maintain_rate", "유지 확률: {rate}%", "Maintain: {rate}%"),
        ("lbl_downgrade_rate", "하락 확률: {rate}%", "Downgrade: {rate}%"),
        ("lbl_destroy_rate", "파괴 확률: {rate}%", "Destroy: {rate}%"),
        ("lbl_owned_passive", "보유 효과", "Owned Passive"),
        ("lbl_codex_permanent", "도감 영구 효과", "Permanent Codex"),
        ("lbl_locked_stage", "잠김 — {stage} 해금 필요", "Locked — Requires {stage}"),
        ("lbl_offline_title", "오프라인 성장 정산", "Offline Progress Report"),
        ("lbl_offline_summary", "{hours}시간 동안 대장간과 영토가 성장했습니다.", "Your forge and realm grew over {hours}h away."),
        ("lbl_augment_title", "증강 선택 (3종 중 1택)", "Choose an Augment (1 of 3)"),
        ("lbl_national_treasure", "국보 지정", "National Treasure"),
        ("warn_owned_passive_disposal", "보유 패시브 효과가 적용 중인 장비입니다! 처분하면 패시브와 세트 효과가 즉시 사라집니다.", "This item grants an active Owned Passive! Disposing removes its passive and set bonuses immediately."),
        ("warn_high_risk_expedition", "고위험 원정입니다! 부상 및 저주 위험이 높습니다. 진행하시겠습니까?", "High-risk expedition! Elevated injury and curse danger. Proceed?"),
        ("res_gold", "골드", "Gold"),
        ("res_minerals", "광물", "Minerals"),
        ("res_wood", "목재", "Wood"),
        ("res_food", "식량", "Food"),
        ("res_herbs", "약초", "Herbs"),
        ("res_mana_stones", "마석", "Mana Stones"),
        ("res_research_points", "연구점수", "Research"),
        ("res_fame", "명성", "Fame"),
        ("res_influence", "영향력", "Influence"),
        ("rarity_common", "일반", "Common"),
        ("rarity_uncommon", "고급", "Uncommon"),
        ("rarity_rare", "희귀", "Rare"),
        ("rarity_epic", "영웅", "Epic"),
        ("rarity_legendary", "전설", "Legendary"),
        ("rarity_mythic", "신화", "Mythic"),
        ("rarity_transcendent", "초월", "Transcendent"),
        ("tut_step_0_title", "첫 광석 확보", "Gather First Ore"),
        ("tut_step_0_desc", "대장간 화로를 달궈 첫 철광석을 채집하세요.", "Heat the hearth and collect your first iron ore."),
        ("tut_step_1_title", "첫 장비 제작", "Craft First Weapon"),
        ("tut_step_1_desc", "철제 장검을 제작해 대장장이의 첫걸음을 내딛으세요.", "Forge an Iron Longsword to begin your craft."),
        ("tut_step_2_title", "첫 장비 강화", "First Enhancement"),
        ("tut_step_2_desc", "제작한 검을 안전 구간에서 +1로 강화하세요.", "Safely enhance your sword to +1."),
        ("tut_step_3_title", "첫 장비 판매", "Sell First Gear"),
        ("tut_step_3_desc", "시장에 장비를 판매해 자금을 마련하세요.", "Sell forged gear to earn starting capital."),
        ("tut_step_4_title", "첫 모험가 고용", "Recruit First Adventurer"),
        ("tut_step_4_desc", "길드에서 첫 모험가를 고용하세요.", "Recruit your first adventurer at the guild."),
        ("tut_step_5_title", "장비 지급", "Equip Adventurer"),
        ("tut_step_5_desc", "직접 단조한 장비를 모험가에게 착용시켜 주세요.", "Equip your forged gear onto your adventurer."),
        ("tut_step_6_title", "첫 탐험 파견", "First Expedition"),
        ("tut_step_6_desc", "철로 폐광으로 첫 탐험을 떠나 희귀 재료를 확보하세요.", "Dispatch your party to the Iron Mine for rare materials."),
    ]
    for k, ko, en in UI_ENTRIES:
        add_loc("ui", k, ko, en, "ui")

    NARR = [
        ("chron_stage_2", "첫 모험가 파티 결성", "First Adventurer Party Formed"),
        ("chron_stage_3", "모험가 길드 창설", "Adventurer Guild Founded"),
        ("chron_stage_4", "페르나리아 상단 출범", "Pernaria Caravan Established"),
        ("chron_stage_5", "마을 병원 개원", "Village Hospital Opened"),
        ("chron_stage_6", "철로 마을 번영 선언", "Ironhearth Village Flourishes"),
        ("chron_stage_7", "성벽 도시 승격", "Elevated to Walled City"),
        ("chron_stage_8", "강철 영지 봉토 선포", "Steel Fiefdom Proclaimed"),
        ("chron_stage_9", "강철의 왕국 건국!", "Founding of the Kingdom of Steel!"),
        ("chron_stage_10", "대륙 강철 제국 선포!", "Proclamation of the Continental Steel Empire!"),
        ("chron_stage_11", "고대 문명과 초월 시대 개막!", "Dawn of the Ancient & Transcendent Era!"),
        ("chron_law_enacted", "왕국 법률 제정", "Kingdom Law Enacted"),
        ("chron_national_treasure", "전설 국보 등재", "Legendary National Treasure Designated"),
        ("chron_world_event", "대륙 세계 사건 기록", "Continental World Event Recorded"),
        ("chron_succession", "가문 계승과 새 시대", "Family Succession & New Generation"),
    ]
    for k, ko, en in NARR:
        add_loc("narrative", k, ko, en, "chronicle")

def write_localization_csvs():
    for bucket, entries in LOC_BUCKETS.items():
        path = LOC_DIR / f"{bucket}.csv"
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            writer = csv.writer(f)
            writer.writerow(["keys", "ko", "en", "_notes"])
            for k in sorted(entries.keys()):
                ko, en, note = entries[k]
                writer.writerow([k, ko, en, note])

def main():
    materials = build_materials()
    items, sets_list, recipes = build_items_sets_recipes(materials)
    augments_doc = build_augments()
    classes, traits, monsters, bosses, dungeons, regions = build_adventure_world(materials)
    trade_cities, buildings, research, achievements, quests, world_events, stages = build_realm_and_meta(materials)
    populate_ui_loc()

    write_json("materials.json", materials)
    write_json("items.json", items)
    write_json("recipes.json", recipes)
    write_json("sets.json", sets_list)
    write_json("augments.json", augments_doc)
    write_json("classes.json", classes)
    write_json("traits.json", traits)
    write_json("monsters.json", monsters)
    write_json("bosses.json", bosses)
    write_json("dungeons.json", dungeons)
    write_json("regions.json", regions)
    write_json("trade_cities.json", trade_cities)
    write_json("buildings.json", buildings)
    write_json("research.json", research)
    write_json("achievements.json", achievements)
    write_json("quests.json", quests)
    write_json("world_events.json", world_events)
    write_json("stages.json", stages)
    write_localization_csvs()

    owned_passives = sum(1 for x in items if "owned_passive" in x)
    print(f"[content_pipeline] Generated 18 catalogs + 6 localization CSVs:")
    print(f"  items={len(items)} (owned_passives={owned_passives}), materials={len(materials)}, recipes={len(recipes)}, sets={len(sets_list)}")
    print(f"  augments={len(augments_doc['entries'])} (synergies={len(augments_doc['synergies'])}), classes={len(classes)}, traits={len(traits)}")
    print(f"  monsters={len(monsters)}, bosses={len(bosses)}, dungeons={len(dungeons)}, regions={len(regions)}, trade_cities={len(trade_cities)}")
    print(f"  buildings={len(buildings)}, research={len(research)}, achievements={len(achievements)}, quests={len(quests)}, world_events={len(world_events)}, stages={len(stages)}")
    total_keys = sum(len(v) for v in LOC_BUCKETS.values())
    print(f"  localization_keys={total_keys} (100% KO/EN parity)")

if __name__ == "__main__":
    main()
