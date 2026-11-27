# E2E Test Infrastructure — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> **Authoritative Requirements**: `/home/antigravity/pashkite/game/.agents/teamwork/ORIGINAL_REQUEST.md` (§§1–32 + official bilingual title follow-ups) and `/home/antigravity/pashkite/game/PROJECT.md` (§ Feature Inventory & § Interface Contracts).
> **Ownership**: Owned exclusively by the **E2E Testing Track**. All E2E tests are strictly **opaque-box** and **requirement-driven** — decomposed by user-facing requirement feature area, never by implementation milestones.

---

## 1. Official Branding & Test Environment Contract

- **Official Korean Title (Primary)**: `강철의 왕국 : 대장장이 키우기`
- **Official English Title (Secondary)**: `Kingdom of Steel: Idle Blacksmith`
- **Android Package ID**: `com.kingdomofsteel.idleblacksmith`
- **Legacy Draft Title Policy**: Working draft names from the initial prompt MUST NOT appear in player-facing UI, localization CSVs, `project.godot`, `export_presets.cfg`, logos, Android metadata, or user-facing docs. Enforced automatically by `T1-CORE-03`, `T2-BRAND-01`, `T3-M6-01`, `T4-W09`, and `T4-W10`.
- **Target Engine**: Godot `4.6.3-stable` + GDScript (`gl_compatibility` renderer, `CPUParticles2D` ONLY — zero `GPUParticles2D`).
- **Portrait Mobile Spec**: `1080×1920` base viewport, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`, `DisplayServer.get_display_safe_area()`, multi-ratio checks at `720×1280`, `1080×1920`, and `1080×2400` in both `ko` and `en`.
- **Host Verification Toolchain Notes**:
  - Headless logic/data/save/balance tests: `godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- ...`
  - Visual/portrait tests on headless Linux: `DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 ...` (Note: `Xvfb :99` runs at `1280×1024`, so portrait checks at `720×1280`, `1080×1920`, `1080×2400` evaluate inside offscreen `SubViewport`s or scaled `<=1024 px`-tall windows such as `540×960`).
  - Android verification tools (`aapt2`, `apksigner`, `zipalign -c -P 16`): dynamically resolved from `PATH` or the highest installed semver under `${ANDROID_HOME:-/opt/android-sdk}/build-tools/*/`. `bundletool` resolved from `PATH` or standard `.jar` install paths via `java -jar`.
  - **Honest Physical-Device Caveat (§26 L922)**: This host has no `/dev/kvm`, `/dev/dri`, or attached physical Android devices. Structural APK/AAB, signature, 16 KB ELF alignment, and Xvfb software-GL visual checks are verified directly; physical-device FPS/RAM/thermals are NOT claimed as measured on hardware.

---

## 2. Opaque-Box Boundary & Public Entry Points

E2E tests NEVER import private internal helpers or mutate internal engine fields directly. Every interaction crosses documented public boundaries (`PROJECT.md § Interface Contracts`):

1. **Headless Game Session Facade**: `res://core/meta/game_session.gd`
   - `GameSession.create_new(catalog_dir: String = "res://data", seed: int = 12345, save_dir: String = "user://saves") -> GameSession`
   - `session.tick(dt_sec: float) -> void`
   - `session.resume_offline(now_unix_sec: int) -> Dictionary` *(returns `OfflineReport`)*
   - All **17 public domain facades** on `session`: `state`, `catalog`, `modifiers`, `economy`, `inventory`, `codex`, `blacksmith`, `guild`, `caravan`, `hospital`, `augments`, `territory`, `stages`, `world`, `tutorial`, `automation`, `saves`.
2. **Public Layer 0–3 Contracts**: `BigNumber`, `DeterministicRNG`, `DomainEventBus` (17 canonical events), `Loc`, `CatalogRepository`, `DataIntegrityValidator`, `ModifierAggregator`, `EconomyEngine` + `EconomyLedger`, `InventoryEngine`, `CodexAndSetEngine`, `SaveManager` + `SaveMigrator`, `BlacksmithEngine` (17 methods), `GuildAndCombatEngine` (7 methods), `CaravanEngine` (10 methods), `HospitalEngine` (11 methods), `AugmentEngine` (5 methods), `TerritoryAndRealmEngine` (10 methods).
3. **Universal `Result` Contract**: Every fallible command returns a `Dictionary` or typed `CommandResult` (`RefCounted`) exposing `{ "ok": bool, "code": String, "message_key": String, "data": Variant }`.
4. **Public Artifacts, Data & CLI Entry Points**:
   - All 18 `res://data/*.json` catalogs & 6 `res://assets/localization/*.csv` files
   - `res://project.godot`, `res://export_presets.cfg`, `res://default_bus_layout.tres`
   - `res://assets/art/**`, `res://assets/audio/**`, `res://assets/fonts/**`, `res://shaders/**`, `res://scenes/**`, `res://scripts/ui/**`, `res://runtime/**`
   - CLI runners: `tests/run_tests.gd`, `tests/validators/run_data_validator.gd`, `tests/sim/run_balance_sim.gd`, `tools/asset_pipeline/validate_assets.py`
   - All 12 §29 root docs, `docs/STORE_DESCRIPTION.md`, `docs/screenshots/*`
   - Android deliverables: `dist/KingdomOfSteel-arm64-debug.apk` & `dist/KingdomOfSteel-release-unsigned.aab`.

---

## 3. Pre-Implementation Syntax Safety & Loud-Failure Policy

Because the E2E suite is authored concurrently with M1–M6, it enforces two simultaneous invariants:

1. **Zero Parse/Compile Errors in Godot `4.6.3-stable` Before M2–M6 Exist**:
   - No E2E script may use static `preload(...)` on paths outside `res://tests/e2e/`.
   - No E2E script may use unbuilt `class_name` type annotations (`GameSession`, `BigNumber`, `GameEnums`, etc.) or bare Autoload identifiers.
   - All Implementation Track scripts, constants, enums, static functions, methods, and scenes are accessed dynamically via `tests/e2e/helpers/e2e_loader.gd` (`ResourceLoader.exists()` + `load()` + `get_script_method_list()` + `get_script_constant_map()` + `callv()`).
   - Polymorphic containers (`Dictionary` vs `RefCounted`) are read safely via `E2ELoader.read_field()` and `E2ELoader.unwrap_result()`.
2. **Loud Failure on Execution — ZERO Silent Passes & ZERO Silent Skips**:
   - Whenever an entrypoint script, facade, constant, method, catalog, scene, asset, or APK/AAB is missing during `--tier=1|2|3|4|all`, `E2ELoader` immediately records a failing assertion (`MISSING_ENTRYPOINT`, `MISSING_FACADE`, `MISSING_METHOD`, `MISSING_SCENE`, etc.).
   - Every executed test MUST execute `>= 1` real assertion (`ctx.assertions > 0`); any test completing with `0` assertions automatically fails with `ZERO_ASSERTIONS`.
   - Tests NEVER create mock/stub game engines inside `tests/e2e/` and NEVER return pass when a contract is absent.

---

## 4. Runner CLI Contract (`tests/e2e/run_e2e.gd`)

### Supported Invocation Modes
Flags are parsed from BOTH `OS.get_cmdline_user_args()` (after `--`) AND `OS.get_cmdline_args()` (plus `E2E_TIER` environment fallback):

```bash
# 1. Parse/instantiate validation of all E2E harness + Tier 1–4 suite scripts (works even before M2–M6 exist)
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --syntax-check

# 2. Deterministic sorted inventory of all discovered E2E tests
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --list

# 3. Execute a specific tier (1, 2, 3, 4) or all tiers
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=1
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=2
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=3
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=4
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=all

# 4. Optional substring filter & machine-readable JSON output
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=2 --filter=T2-PAS --json=/tmp/e2e_report.json
```

### Strict Exit-Code & Godot 4 `--headless` Guard
- `--syntax-check` exits `0` ONLY IF every helper and suite script loads and instantiates cleanly, every test descriptor is well-formed, and `total_tests > 0`, emitting `E2E_SYNTAX_CHECK status=PASS suites=<S> tests=<N>`. Otherwise exits `1`.
- `--list` exits `0` ONLY IF `total_tests > 0` and prints deterministic sorted IDs + `E2E_LIST_COMPLETE suites=<S> tests=<N>`.
- `--tier=<1|2|3|4|all>` exits `0` ONLY IF `executed > 0`, `failed == 0`, `skipped == 0`, and `assertions > 0`, emitting `E2E_RUN_COMPLETE status=PASS tier=<t> executed=<E> passed=<P> failed=<F> assertions=<A>`. Any unknown `--tier` value or invalid flag exits `1`.
- **Godot 4 `--headless` Exit-0 Trap Mitigation**: Callers verifying CLI runs MUST check ALL THREE: (1) process exit code `== 0`, (2) output contains `E2E_SYNTAX_CHECK status=PASS` or `E2E_RUN_COMPLETE status=PASS`, AND (3) stdout+stderr contain zero `SCRIPT ERROR:` or `Parse Error:` lines.

---

## 5. E2E Harness & Suite Architecture (`tests/e2e/`)

### 5.1 Shared Harness Modules (5 Files)
| File | Role |
|---|---|
| `tests/e2e/run_e2e.gd` | `SceneTree` CLI runner, auto-discovery of `tier{1..4}_*/t*.gd`, CLI parser, `--syntax-check`/`--list`/`--tier` execution, strict exit code, JSON report writer |
| `tests/e2e/helpers/e2e_context.gd` | Per-test `E2EContext` (`RefCounted`): typed assertion primitives, failure collection, isolated `user://e2e_tmp/<id>_<usec>` save dir manager, temporary node tracker & deterministic `cleanup()` |
| `tests/e2e/helpers/e2e_loader.gd` | Syntax-safe dynamic contract loader (`require_script`, `require_scene`, `require_static_call`, `require_call`, `require_facade`, `require_const`, `require_enum_val`, `read_field`, `unwrap_result`, `create_session`, `create_big_number`) |
| `tests/e2e/helpers/e2e_fixtures.gd` | Dynamic opaque-box catalog selectors (`load_json_file`, `extract_catalog_records`, recipe/item/passive/set/augment/dungeon/city/building resolvers), synthetic `v1` save fixtures, corrupted `.sav` payload generators |
| `tests/e2e/helpers/e2e_artifacts.gd` | Disk/asset/audio/localization/UI/doc/Android inspectors (recursive file walker, `_`-dir check, CSV + `{placeholder}` parser, PNG decode & blank/hash check, WAV PCM RMS dBFS, OGG header/import check, legacy-title/emoji/`GPUParticles2D` scanner, Android `aapt2`/`apksigner`/`zipalign -P 16`/`bundletool` & 16 KB ELF inspector) |

### 5.2 Standard Suite Contract (Implemented by All 21 Tier Test Scripts)
Every test file under `tier1_features/`, `tier2_boundaries/`, `tier3_pairwise/`, and `tier4_workloads/` uses `extends RefCounted` and exports:
- `func get_suite_name() -> String`
- `func get_tier() -> int` (`1`, `2`, `3`, or `4`)
- `func get_feature_area() -> String`
- `func get_tests() -> Array` returning `Array` of Dictionaries:
  `{ "id": String, "title": String, "domains": Array, "callable": Callable }`
  where `callable` has signature `func(ctx: RefCounted) -> void`.

---

## 6. 4-Tier Directory Layout & Complete Test Inventory (21 Suite Files, 129 Test Cases)

### Tier 1 — Isolated Happy-Path Feature Coverage (`tests/e2e/tier1_features/`, 6 Files, 47 Tests)
| File | Tests | IDs | Feature Areas Covered |
|---|---:|---|---|
| `t1_01_core_economy_inventory_save.gd` | 8 | `T1-CORE-01..08` | BigNumber, RNG/EventBus/Loc, Branding/Offline-only, 18 Catalogs & Validator, Economy/Ledger (9 resources), Inventory/Auto-sell, Save/Slots/Export/Import, Toolchain/Runner |
| `t1_02_blacksmith_passives_codex.gd` | 9 | `T1-FORGE-01..09` | 9 Item Groups & 7+ Rarities, Craft Queue/Batch, Smelt/Synth/Disassemble/Reforge/Enchant/Research/Orders, Enhance Modes/Pity/Preview, Auto-Enhance, Awaken/Transcend/Inherit, 21 Owned Passives + Scaling, Equipped/Owned Sets (`신의 대장장이 세트`), Codex & Provenance |
| `t1_03_adventurers_guild_combat.gd` | 6 | `T1-ADV-01..06` | 15 Attributes / 20+ Classes / 60+ Traits, Multi-Party & Gear, Deterministic Tactical Auto-Combat (1x/2x/4x + summary), All 10 Activities, Combat Rewards & 5 Afflictions, 4 Veteran Appointments |
| `t1_04_caravan_hospital_augments.gd` | 8 | `T1-BIZ-01..05`, `T1-AUG-01..03` | Caravan 14 Features (20+ cities, 4 transports, escorts, auction/royal/overseas/auto), Hospital 15 Features (5 patient groups, staff, meds, tools, surgery/rehab/policy/auto, 4 macro buffs, internal vs external accounting), Augments (6 tracks, 4 tiers, 3-choice dedup, 14 rule-changers, synergies) |
| `t1_05_territory_stages_world_offline.gd` | 8 | `T1-REALM-01..08` | Village (12), City (8) & Fief (9), Kingdom (13 incl. National Treasure) & Empire (7), 5 National Specializations, 11 Additive Stages, Quests/Achievements/Research/Relics/Events/Chronicles, 7-Step Tutorial & 8 Managers, 8h+ Offline Simulator (9 activities) |
| `t1_06_content_art_audio_ui_build.gd` | 8 | `T1-CONT-01`, `T1-BAL-01`, `T1-ART-01`, `T1-AUDIO-01`, `T1-UI-01`, `T1-VFX-01`, `T1-DOC-01`, `T1-BUILD-01` | 17 §23 Content Scale Minimums & KO/EN CSV Parity, BalanceSimulator CLI, 40 §19 Art Categories & `validate_assets.py`, 4 BGM + 12 SFX + Mixer, Portrait 1080×1920 SafeArea & 5 Tabs & 29 Screens, 12 Living + 11 §22 Animations (`CPUParticles2D` only) & Perf Settings, 12 §29 Docs + Store/Screenshots, Android ARM64 APK & Unsigned AAB |

### Tier 2 — Boundary, Corner Cases, 22 Invariants & 5 Exception Classes (`tests/e2e/tier2_boundaries/`, 4 Files, 36 Tests)
| File | Tests | IDs | Boundaries, Invariants & Exceptions Covered |
|---|---:|---|---|
| `t2_01_math_economy_inventory_bounds.gd` | 9 | `T2-MATH-01..02`, `T2-ECON-01..04`, `T2-INV-01..03` | `1e600+`, div-0/NaN/Inf, negative clamp (`EX01`), atomic insufficient funds (`EX03`), anti-arbitrage sweep (`INV09`), Hospital `is_internal => external_revenue == 0` (`INV08`), full inventory `overflow_inbox` (`EX04`, `INV13`), disposal warning & immunity matrix (`INV07`), Caravan price clamps & over-budget |
| `t2_02_forge_passives_enhance_bounds.gd` | 9 | `T2-ENH-01..04`, `T2-PAS-01..05` | Enhance prob sum `== 1.0` across `+0..+30` & overflow (`INV05`), pity ramp/reset & safety zones/protections, Auto-Enhance 5 exact stop rules (`INV06`), Inheritance atomicity & guards (`INV20`), duplicate Owned Passive max-only & immediate fallback (`INV02`), `%p` vs relative `%` order & hard caps (`INV03`), passive removal vs permanent Codex (`INV04`), National Treasure gate & lock (`INV07`), `+15/+20` milestone toggle |
| `t2_03_adventurer_augment_realm_bounds.gd` | 9 | `T2-ADV-01..02`, `T2-AUG-01..02`, `T2-REALM-01..03`, `T2-META-01..02` | Normal zero-permadeath vs High-Risk `high_risk_confirmed` (`INV11`), dual-party/hospitalized/officer guards, Augment 3-choice dedup & invalid ID rejection (`INV10`), Augment pool exhaustion fallback (`<3`), Stage compound unlock `N-1/N` boundary, food/population/tax crisis floor, all 50+ world events `>=2` industries (`INV19`), Tutorial skip at every step `0..6` (`INV15`), optional Family Succession never forced & Manager instant stop (`INV16`) |
| `t2_04_offline_save_layout_asset_bounds.gd` | 9 | `T2-OFF-01..03`, `T2-SAVE-01..03`, `T2-BRAND-01`, `T2-ART-01`, `T2-UI-01` | Backward/forward clock tamper (`INV12`, `EX02`), anti-dup `claim_nonce` & monotonic daily/weekly reset, 7d/30d `<100ms` latency bound, corrupted `.sav` auto-recovery `.bak1`/`.bak2` (`EX05`, `INV14`), unwritable save / bad import / unconfirmed reset safety, `v1→vN` sequential migration, zero legacy title leaks (`INV17`), zero placeholder/emoji/`GPUParticles2D` & unique Legendary+ SHA-256 (`INV18`), `720×1280`/`1080×1920`/`1080×2400` × `ko`/`en` safe-area/`>=48dp`/zero-clipping/`<1500` nodes |

### Tier 3 — Cross-Feature Pairwise Matrices (`tests/e2e/tier3_pairwise/`, 6 Files, 36 Tests)
| File | Tests | IDs | Pairwise Matrix |
|---|---:|---|---|
| `t3_01_forge_passives_codex_augments.gd` | 6 | `T3-M1-01..06` | Forge × Owned Passives × Sets/Codex × Augments × Auto-Enhance × Inheritance |
| `t3_02_forge_adventurer_hospital.gd` | 6 | `T3-M2-01..06` | Forge Gear/Medical Tools × Adventurer Combat/Afflictions × Hospital Accounting/Macro Buffs |
| `t3_03_caravan_adventurer_events_economy.gd` | 6 | `T3-M3-01..06` | Caravan/Transport × Adventurer Escorts × Multi-Industry World Events × Economy/Diplomacy |
| `t3_04_territory_stages_realm_progression.gd` | 6 | `T3-M4-01..06` | Territory Buildings × 11 Stages × Research Tree × 4 Veterans × National Treasures × 5 Specializations |
| `t3_05_offline_automation_save_migration.gd` | 6 | `T3-M5-01..06` | Offline 9-Activity Parity × 8 Managers × Full-Inventory Loot × Save/Recovery × `v1→vN` Migration |
| `t3_06_localization_ui_assets_perf.gd` | 6 | `T3-M6-01..06` | Live `ko↔en` × 29 Screens × Data/Art/Audio Referential Integrity × Enhance Transparency × Quality/VFX/Audio Pool × 1,000-Item Virtualized Grid |

### Tier 4 — Real-World Multi-Feature End-User Workloads (`tests/e2e/tier4_workloads/`, 5 Files, 10 Workloads)
| File | Workloads | IDs | End-to-End Application Scenario |
|---|---:|---|---|
| `t4_01_onboarding_to_guild_journey.gd` | 2 | `T4-W01`, `T4-W02` | Fresh-player 0m→30m Forge→Guild onboarding; Veteran mid-flow skip rush to `신의 대장장이 세트`, Caravan & Hospital |
| `t4_02_forge_to_kingdom_empire_campaign.gd` | 2 | `T4-W03`, `T4-W04` | Complete Stage 1→11 Forge→Village→City→Fief→Kingdom→Empire campaign + National Treasure; 3 divergent national specializations (Military vs Commercial vs Medical/Civic) |
| `t4_03_long_term_idle_resilience_workload.gd` | 2 | `T4-W05`, `T4-W06` | 30-day hybrid commuter offline/online playthrough (60 check-ins, 8 managers, clock tamper, loot floods); Crash/corruption `.bak1` recovery + `v1→vN` migration + export/import device transfer |
| `t4_04_balance_economy_stress_workload.gd` | 2 | `T4-W07`, `T4-W08` | 6-strategy × 9-checkpoint balance parity (incl. Suboptimal Augment no-soft-lock & `1e600+`); 1,000-item world-shock economy torture verifying zero arbitrage & internal accounting |
| `t4_05_visual_ui_docs_android_release.gd` | 2 | `T4-W09`, `T4-W10` | Full bilingual portrait UI (`720×1280`/`1080×1920`/`1080×2400`), 40 art categories, 17 scale minimums, 16 audio cues, 23 animations; Full Android ARM64 Debug APK & Unsigned Play AAB (`aapt2`/`apksigner`/`zipalign -P 16`/16 KB ELF/`bundletool`), 12 §29 docs & all 16 §31 gates |

---

## 7. Zero-Gap Requirement Coverage Guarantee

| Requirement Dimension | Required | Covered (Tiers 1–4) | Gaps |
|---|---:|---:|---:|
| Master Feature Inventory (`PROJECT.md` `F01..F41`) | 41 | 41 | 0 |
| §27 Mandatory Test Domains (`ORIGINAL_REQUEST.md` L930–960, `D01..D31`) | 31 | 31 | 0 |
| §27 Mandatory Exception Classes (L970, `EX01..EX05`) | 5 | 5 | 0 |
| Critical Invariants (`INV01..INV22`) | 22 | 22 | 0 |
| §23 Content Scale Minimums (`CS01..CS17`) | 17 | 17 | 0 |
| §19 Art Categories (`ART01..ART40`) + Unique Legendary+ SHA-256 | 40 | 40 | 0 |
| §22 Audio (`4` BGM + `12` SFX) & Animations (`11` §22 + `12` §20 Living) | 39 | 39 | 0 |
| §21 Portrait Screens (`SCR01..29`) + 5 Bottom Tabs + 8 UI/UX Rules | 42 | 42 | 0 |
| §30 Android ARM64 APK/AAB Checks (`AND01..10`) + §29 Docs (`DOC01..12`) + §31 Gates (`GATE01..16`) | 38 | 38 | 0 |
