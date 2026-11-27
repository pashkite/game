# Project: 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> **Authoritative User Specification**: `/home/antigravity/pashkite/game/.agents/teamwork/ORIGINAL_REQUEST.md` (including Follow-ups 2026-11-27T11:31:50Z and 2026-11-27T11:33:58Z).

## Official Branding & Target Platform
- **Official Korean Title (Primary)**: `강철의 왕국 : 대장장이 키우기`
- **Official English Title (Secondary)**: `Kingdom of Steel: Idle Blacksmith`
- **Android Package ID**: `com.kingdomofsteel.idleblacksmith`
- **Legacy Draft Name Policy**: Legacy working titles (`From Anvil to Throne` / `모루에서 왕좌까지`) MUST NOT appear in player-facing UI, localization CSVs, logos, Android metadata, or user-facing docs.
- **Engine & Language**: **Godot `4.6.3-stable`** + GDScript (`4.5.2-stable` verified fallback only if `llvmpipe` regression occurs).
- **Renderer & Particles**: **`gl_compatibility`** (OpenGL ES 3.0) for desktop & mobile; **`CPUParticles2D` ONLY** (never `GPUParticles2D`, which fails silently in `gl_compatibility`).
- **Target Platform**: Native Android ARM64 (`arm64-v8a`), `minSdk 24`, `compileSdk 36`, `targetSdk 36`, 16 KB ELF page alignment (`zipalign -P 16` + `gradle_build/compress_native_libraries=false` for `min_sdk="24"`), portrait orientation (`display/window/handheld/orientation = 1` integer in Godot 4.6.3 — note `screen/orientation` is not a valid `export_presets.cfg` key; `1080×1920` base, `stretch/mode="canvas_items"`, `stretch/aspect="expand"`, `DisplayServer.get_display_safe_area()`).
- **Host Provisioning Safeguards (Verified in Survey & M1a)**:
  - `repo1.maven.org` returns HTTP 429 from this host → MUST install `~/.gradle/init.d/maven-mirror.gradle` redirecting to Google's official GCS Maven Central mirror (`https://maven-central.storage-download.googleapis.com/maven2/`).
  - Use **OpenJDK 17** (`/usr/lib/jvm/java-17-openjdk-amd64`) for Godot Android Gradle exports; configure `~/.config/godot/editor_settings-4.6.tres` (version-scoped path).
  - Configure `~/.gradle/gradle.properties` with `org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m` and `org.gradle.daemon=false`.
  - Android SDK pre-installed at `/opt/android-sdk` (platforms 34/35/36, licenses accepted); add `build-tools;36.1.0` + `bundletool 1.18.3`.
  - No `/dev/kvm` or `/dev/dri` → visual QA runs on existing `Xvfb :99` with `LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3`; physical Android hardware FPS/RAM MUST be reported honestly as unmeasured on physical device.
  - Bundled OFL 1.1 Korean fonts: **`Pretendard-{Regular,SemiBold,Bold}.otf`** (full Hangul — note `PretendardStd` has 0 Hangul glyphs!) + **`GowunBatang-Bold.ttf`** (medieval display serif) in `assets/fonts/` (never copy raw 92 MB system `.ttc` files).
  - Never name any project directory starting with `_` (excluded by Android Gradle builds).

---

## Architecture

Strictly acyclic 6-layer Godot 4 GDScript architecture decoupling pure simulation logic from Godot scene/UI presentation and supporting fast deterministic headless testing, 9-checkpoint balance simulation, and identical online/offline execution:

```text
Layer 0 (Foundation — pure RefCounted, zero Node/Autoload refs):
  GameEnums | BigNumber | DeterministicRNG | DomainEventBus | ModifierMath | Loc (CSV-backed)
                                      │
                                      ▼
Layer 1 (Catalogs & State — pure RefCounted):
  CatalogRepository ◄── DataIntegrityValidator
        │
        ▼
  GameState ◄── ModifierAggregator (caps, relative vs %p, same-item max-only, Codex vs Owned separation)
                                      │
                                      ▼
Layer 2 (Core Services — pure RefCounted):
  EconomyEngine + EconomyLedger | InventoryEngine | CodexAndSetEngine | SaveManager + SaveSerializer + SaveMigrator
                                      │
                                      ▼
Layer 3 (Independent Domain Engines — ZERO cross-imports between siblings; coordinate via GameState + Layer 2 + DomainEventBus):
  BlacksmithEngine | GuildAndCombatEngine | CaravanEngine | HospitalEngine | AugmentEngine | TerritoryAndRealmEngine
                                      │
                                      ▼
Layer 4 (Meta & Session Facade — pure RefCounted):
  StageProgressionEngine | WorldAndQuestEngine | TutorialEngine | AutomationDirector | OfflineSimulator
                                      │
                                      ▼
                                 GameSession (public opaque-box entry point wiring all domains + SaveManager)
                                 /         \
                                ▼           ▼
Layer 5 (Presentation & QA):
  runtime/ (Autoload bridges) + scenes/ (SafeAreaShell, 5-tab nav, 29 screens, living isometric world, CPUParticles2D VFX)
  tests/ (unit, integration, validators, 6-strategy BalanceSimulator, UI layout & Xvfb screenshot QA, opaque-box E2E)
```

---

## Code Layout

All source code, data, art, audio, tests, and docs live under `/home/antigravity/pashkite/game/` (NEVER inside `.agents/teamwork/`):

```text
/home/antigravity/pashkite/game/
├── project.godot                       # Official KR/EN titles, gl_compatibility, 1080x1920 portrait, ETC2/ASTC
├── export_presets.cfg                  # Android ARM64 APK (debug-signed) + AAB (unsigned Play release, targetSdk 36)
├── default_bus_layout.tres             # Master -> BGM, SFX buses
├── .gitignore                          # Excludes .godot/, android/build/, *.keystore, .agents/
├── PROJECT.md                          # Living project scope & milestone index (Project Orchestrator)
├── TEST_INFRA.md                       # E2E test infrastructure index (E2E Testing Orchestrator)
├── TEST_READY.md                       # E2E readiness signal (E2E Testing Orchestrator)
├── README.md                           # §29 Doc 1 (KR/EN overview, APK path, install/build guide)
├── GAME_DESIGN.md                      # §29 Doc 2
├── TECHNICAL_DESIGN.md                 # §29 Doc 3
├── ART_DIRECTION.md                    # §29 Doc 4
├── CONTENT_CATALOG.md                  # §29 Doc 5
├── BALANCE_DESIGN.md                   # §29 Doc 6
├── ASSET_LICENSES.md                   # §29 Doc 7
├── DEVELOPMENT_PLAN.md                 # §29 Doc 8
├── PROGRESS.md                         # §29 Doc 9 (8 mandatory sections)
├── TEST_REPORT.md                      # §29 Doc 10
├── BUILD_GUIDE.md                      # §29 Doc 11
├── CHANGELOG.md                        # §29 Doc 12
├── docs/
│   ├── STORE_DESCRIPTION.md            # KR & EN store descriptions (§30 #13)
│   └── screenshots/                    # Real rendered portrait screenshots in KR & EN (§30 #11)
├── core/                               # Pure RefCounted GDScript (ZERO Node/Scene/Autoload refs)
│   ├── foundation/                     # game_enums.gd, big_number.gd, deterministic_rng.gd, domain_event_bus.gd, modifier_math.gd, loc.gd
│   ├── data/                           # catalog_repository.gd, data_integrity_validator.gd, defs/*.gd
│   ├── state/                          # game_state.gd, modifier_aggregator.gd, sub_states/*.gd
│   ├── economy/                        # economy_engine.gd, economy_ledger.gd
│   ├── inventory/                      # inventory_engine.gd, codex_set_engine.gd
│   ├── persistence/                    # save_manager.gd, save_serializer.gd, save_migrator.gd
│   ├── domains/
│   │   ├── blacksmith/                 # blacksmith_engine.gd, enhancement_calculator.gd, auto_enhance_runner.gd
│   │   ├── adventurer/                 # guild_engine.gd, combat_simulator.gd, expedition_engine.gd
│   │   ├── caravan/                    # caravan_engine.gd, market_simulator.gd
│   │   ├── hospital/                   # hospital_engine.gd, medical_accounting_guard.gd
│   │   ├── augment/                    # augment_engine.gd, synergy_evaluator.gd, rule_hook_registry.gd
│   │   └── territory/                  # territory_engine.gd, kingdom_engine.gd, specialization_scorer.gd
│   └── meta/                           # stage_progression_engine.gd, world_quest_engine.gd, tutorial_engine.gd,
│                                       # automation_director.gd, offline_simulator.gd, game_session.gd
├── data/                               # 18 JSON catalogs covering all 17 §23 targets + stages
│   ├── items.json                      # 300+ gear & tools (incl. 80+ owned passives)
│   ├── materials.json                  # 100+ materials
│   ├── recipes.json                    # Craft, smelt, synth, medicine recipes
│   ├── sets.json                       # 20+ equipped & owned sets
│   ├── augments.json                   # 150+ augments + synergies
│   ├── classes.json                    # 20+ classes
│   ├── traits.json                     # 60+ traits
│   ├── monsters.json                   # 80+ monsters
│   ├── bosses.json                     # 20+ bosses
│   ├── dungeons.json                   # 30+ dungeons
│   ├── regions.json                    # 20+ regions
│   ├── trade_cities.json               # 20+ trade cities & routes
│   ├── buildings.json                  # 50+ buildings + visual tier metadata
│   ├── research.json                   # 100+ research nodes
│   ├── achievements.json               # 100+ achievements
│   ├── quests.json                     # 150+ main/daily/weekly/special quests
│   ├── world_events.json               # 50+ world events
│   └── stages.json                     # 11 growth stages & compound unlock predicates
├── assets/
│   ├── art/                            # branding/, icons/, characters/, monsters/, bosses/, npcs/, buildings/, backgrounds/, ui/, vfx/, atlases/
│   ├── audio/                          # bgm/ (4 looping .ogg), sfx/ (12+ trimmed mono .wav)
│   ├── fonts/                          # Pretendard-{Regular,SemiBold,Bold}.otf, GowunBatang-Bold.ttf
│   └── localization/                   # ui.csv, items.csv, world.csv, augments.csv, quests.csv, narrative.csv
├── shaders/                            # forge_fire, day_night_tint, rarity_shimmer, flag_wave, weather_overlay
├── runtime/                            # Thin Godot Node/Autoload bridges (game_app.gd, audio_manager.gd, settings_manager.gd, asset_registry.gd)
├── scenes/
│   ├── main/                           # BootSplash, TitleScreen, MainShell (SafeAreaRoot + TopHUD + 5-Tab BottomBar)
│   ├── ui/                             # theme/kingdom_theme.tres, components/, screens/ (all 29 §21 screens), modals/
│   ├── world/                          # ForgeInterior (6 tiers), VillageWorld, CityWorld, TerritoryMap, BattleArena, TradeMap
│   └── vfx/                            # All 11 §22 animation scenes (CPUParticles2D only)
├── scripts/ui/                         # Screen & widget controller scripts
├── tools/
│   ├── setup_android_template.sh       # Extracts Godot 4.6.3 android_source.zip cleanly into android/build/
│   ├── build_android.sh                # Headless reimport + APK/AAB export + aapt2/apksigner/zipalign/bundletool verification
│   ├── capture_smoke.gd                # Xvfb portrait screenshot capture helper
│   └── asset_pipeline/                 # Deterministic SVG/Pillow art gen, MIDI/FluidSynth/SoX audio gen, atlas packer, validate_assets.py
├── tests/
│   ├── run_tests.gd                    # Implementation Track CLI runner (fails on non-zero, ERROR:, SCRIPT ERROR:, or 0 tests)
│   ├── unit/                           # M1–M3 unit suites
│   ├── integration/                    # M4 integration suites
│   ├── validators/                     # DataIntegrityValidator & content-scale tests
│   ├── sim/                            # 6-strategy 9-checkpoint BalanceSimulator
│   ├── ui/                             # Portrait layout, safe-area, touch-target, KR/EN screenshot audits
│   └── e2e/                            # Owned EXCLUSIVELY by E2E Testing Track (run_e2e.gd + tier1..tier4) + M7 tier5
└── dist/                               # Final installable ARM64 APK + Play-ready unsigned AAB + verification logs
```

---

## Feature Inventory

Every feature discovered across Survey Explorer 1 and Survey Spec Miners 2 & 3 (covering 100% of `ORIGINAL_REQUEST.md` §§1–32 + Follow-ups) is assigned to a milestone (zero unassigned features).

| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| 1 | Dev Environment & Toolchain | Godot `4.6.3-stable` + templates, OpenJDK 17, Android build-tools `36.1.0`, `bundletool 1.18.3`, Gradle GCS Maven mirror, art/audio CLI & Python pkgs, OFL Korean fonts, Xvfb OpenGL3 & smoke APK/AAB build | M1 | Survey 1, §4, §28 P0 |
| 2 | Official Bilingual Branding & Metadata | Official KR `"강철의 왕국 : 대장장이 키우기"` & EN `"Kingdom of Steel: Idle Blacksmith"`, `com.kingdomofsteel.idleblacksmith`, zero legacy draft title leaks, offline-only no-ads/no-IAP | M1 | Follow-ups, §3, §4 |
| 3 | Studio Design Docs (Initial) | Upfront `DEVELOPMENT_PLAN.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md` (all 12 §18 style pillars), `PROGRESS.md` (8 sections), `CHANGELOG.md` | M1 | Survey 3, §18, §29 |
| 4 | BigNumber Math & Safe Formatting | Mantissa/exponent `BigNumber` preventing overflow/NaN/Inf/precision loss up to `1e600+`, KR (`만/억/조/경/해`) & EN (`K/M/B/T/Qa`) formatting | M1 | Survey 2, §15, §27 |
| 5 | Deterministic RNG, EventBus & Localization Core | Seeded `DeterministicRNG`, typed `DomainEventBus`, CSV-backed `Loc` (`ko` default / `en` secondary with named `{placeholder}` support) | M1 | Survey 2 & 3, §3, §4 |
| 6 | Catalog Repository & Data Integrity Validator | Typed JSON catalog loader & automated `DataIntegrityValidator` checking bad IDs, missing icons, broken recipes, circular refs, orphan sources/sinks, KO/EN parity, scale minimums | M1 | Survey 2 & 3, §23 |
| 7 | Unified GameState & ModifierAggregator | Central state tree & `ModifierAggregator` enforcing same-item max-only rule, relative `%` vs additive `%p` math order, hard caps, and strict Codex permanent vs Owned Passive separation | M1 | Survey 2, §8, §9, §15 |
| 8 | Unified EconomyEngine & Accounting Ledger | All 9 core resources + sub-materials, transactional `try_spend`/`grant`, strict `is_internal` ledger flag (preventing internal double-counting), anti-arbitrage hooks | M1 | Survey 2, §12, §15 |
| 9 | Inventory Engine & Overflow Protection | Capacity-managed inventory, lock/favorite flags, auto-sell/disassemble safety filters (auto-skipping locked/favorited/equipped/National Treasure/owned-passive), pending overflow inbox | M1 | Survey 2, §7, §8, §27 |
| 10 | Save, Backup, Recovery & Migration | All 12 §25 persistence features: auto/manual save, slots, export/import, rotating `.bak1/.bak2`, atomic tmp→checksum→rename, corrupted save auto-recovery, schema migration (`v1→vN`), force-quit hooks, confirmed reset, idempotent offline nonce | M1 | Survey 2, §25, §27 |
| 11 | Headless Test Runner Harness | Pure GDScript `tests/run_tests.gd` failing strictly on non-zero exit, assertion failure, `ERROR:`/`SCRIPT ERROR:`, or 0 executed tests | M1 | Survey 1 & 2, §27 |
| 12 | Blacksmith 9 Item Groups & 7+ Rarities | All 9 category groups (30+ subtypes: weapons, armor, accessories, craft/gather/farm/build/medical/alchemy tools, transport parts, royal regalia, relics) & 7+ rarities (`일반..초월`) with full metadata | M2 | Survey 2, §7 |
| 13 | Equipment Crafting, Smelting & Synthesis | Queued/batch crafting with quality/speed/extra-output modifiers, smelting (`제련`), synthesis (`합성`), disassemble (`분해`), reforge (`재련`), enchant (`마법 부여`), recipe research, special orders | M2 | Survey 2, §7 |
| 14 | Enhancement Modes, Pity & Transparency | Normal, Safe, and explicit opt-in Risky enhancement; 4 outcomes (`Success/Maintain/Downgrade/Destroy` strictly summing to `1.0`); consecutive-fail pity; safety zones; protection items; full `EnhancePreview` breakdown | M2 | Survey 2 & 3, §7, §21 |
| 15 | Auto-Enhance Engine (5 Stop Rules) | Iterative auto-enhance honoring `target_level`, `max_gold_spend`, `max_material_spend`, `allow_risk`, and `stop_on_fail` without overspending | M2 | Survey 2, §7, §27 |
| 16 | Awaken, Transcend & Enhancement Inheritance | Awakening (`각성`), Transcendence (`초월`), and atomic Enhancement Inheritance (`강화 계승`) without duplicating levels | M2 | Survey 2, §7 |
| 17 | Owned Passive System (21 Types + Guards) | 80+ owned-passive items (incl. all 10 §8 reference items) across all 21 effect types, enhancement scaling & +15/+20 milestones, duplicate max-only fallback, immediate removal on disposal, accidental disposal warning guard | M2 | Survey 2, §8, §27 |
| 18 | Equipped Sets, Owned Sets, Codex & Provenance | 20+ Equipped & Owned sets (incl. 신의 대장장이 세트), permanent Codex rewards (first discovery, collection %, enhance milestones), Legendary+ provenance history & National Treasure readiness | M2 | Survey 2, §9, §27 |
| 19 | Individualized Adventurers & Guild Roster | 15 adventurer attributes, 20+ classes, 60+ traits, skills, equipment, fatigue, loyalty, inter-adventurer relationships, feat log, multi-party formation, 4 veteran appointments (Guildmaster/Knight Commander/Governor/General) | M3 | Survey 2, §10, §27 |
| 20 | 10 Expedition Activities & Tactical Auto-Combat | All 10 §10 activities, deterministic auto-combat driven by class/skills/gear/traits/matchups/relationships emitting both playback timeline (1x/2x/4x) and summary; safe normal runs vs warned high-risk expeditions; 5 hospital-linked afflictions (`부상/중독/골절/저주/탈진`) | M3 | Survey 2, §10, §27 |
| 21 | Caravan & Trade Tycoon (14 Features) | Trade routes, 20+ city markets, supply/demand, clamped dynamic prices, 4 transport tiers (`수레→마차→선박→마법`), merchants, adventurer escorts, contracts, auction house, royal supply, rival caravans, overseas branches, international trade, rare exchanges, world event impacts, configurable automation | M3 | Survey 2, §11, §27 |
| 22 | Hospital Tycoon (15 Features & Accounting) | Diagnosis, condition treatment, beds, doctors/priests/alchemists, herbs, medicine crafting, medical tools, surgery, rehab, emergency care, medical research, rare disease/curse cures, external patients, national health policy, automation, 4 macro buffs, strict zero external revenue for internal patients | M3 | Survey 2, §12, §27 |
| 23 | Augment System (6 Tracks, 4 Tiers & Synergies) | 6 independent domain tracks, 3-choice deduplicated rolls across Silver/Gold/Prismatic/Mythic tiers (150+ augments incl. all 14 rule-changing references), augment-augment & augment-passive synergies, no-soft-lock pool fallback | M3 | Survey 2, §13, §27 |
| 24 | Village, City, Fief, Kingdom & Empire/Transcendent | All 49 §14 sub-features across Village (12), City (8), Fief (9), Kingdom (13, incl. National Treasure designation), Empire/Transcendent (7), 50+ buildings with visual evolution signals, and 5 organic national specializations | M4 | Survey 2, §14, §20 |
| 25 | 11-Stage Additive Progression Ladder | All 11 §5 eras (`대장간 → ... → 고대 문명 및 초월 시대`) with compound unlock conditions & structured UI progress output; every prior system stays active and interconnected | M4 | Survey 2, §5, §6 |
| 26 | Worldbuilding, Quests, Research, Events & Optional Legacy | 12 lore pillars & all 15 §17 systems: main/daily/weekly/special quests, 100+ achievements, 100+ research tree nodes, relics, festivals, invasions, disasters, 50+ multi-industry world events, national chronicle, adventurer/gear logs, strictly optional Family Succession | M4 | Survey 2, §17 |
| 27 | Skippable Fault-Tolerant Tutorial | Integrated 7-step early Forge→Adventurer loop playable in minutes, skippable, never repeated, non-soft-locking when skipped mid-flow | M4 | Survey 2, §24 |
| 28 | 8 Hireable Automation Managers & Stop Controls | All 8 §16 managers (Forge/Guild/Caravan/Hospital/Construction/Resource/Treasury/Chancellor) with clear rules and instant pause/stop switches | M4 | Survey 2, §16 |
| 29 | Timestamp-Delta Offline Simulator & GameSession | 8h base expandable offline cap, all 9 offline activities in bounded `<100ms` macro-steps without background services, clock-tamper clamping, atomic anti-duplicate claim nonce, unified `GameSession` facade | M4 | Survey 2, §16, §25, §27 |
| 30 | Full 17-Domain Content Scale & KR/EN Localization | Expand all 17 §23 catalogs to/above exact minimum counts (300+ gear, 100+ mats, 80+ owned passives, 20+ sets, 150+ augments, 20+ classes, 60+ traits, 80+ monsters, 20+ bosses, 30+ dungeons, 20+ regions, 20+ trade cities, 50+ buildings, 100+ research, 100+ achievements, 150+ quests, 50+ world events) with zero hollow cloning + 100% KR/EN CSV localization parity | M5 | Survey 2 & 3, §23, §3 |
| 31 | Multi-Strategy 9-Checkpoint Balance Simulation | Automated `BalanceSimulator` testing ≥6 strategies (Blacksmith/Adventurer/Caravan/Medical/Balanced/Suboptimal-Augment) at First Play, 30m, 1h, 8h, 1d, 3d, 7d, 30d, Long-Term; validates all 10 §15 anti-exploit/anti-stall invariants; generates `BALANCE_DESIGN.md` & `CONTENT_CATALOG.md` | M5 | Survey 2, §15, §29 |
| 32 | 40-Category Original 2D Fantasy & Isometric Art | Deterministic studio art pipeline (`tools/asset_pipeline/`) generating all 40 §19 categories: KR/EN logos, Android Adaptive Icons (`66/108` safe zone) + 512px Play icon, splash/loading/title, 300+ distinct item & 100+ mat icons (unique SHA-256 art for all Unique/Owned-Passive/Legendary+ gear), portraits, class/monster/boss/NPC sprites, 6-tier Forge + evolving isometric buildings, maps/dungeons/regions, augment/skill/status/UI chrome/VFX sheets, zero placeholders/emojis, `ASSET_LICENSES.md` | M5 | Survey 3, §18, §19 |
| 33 | Audio Suite (4 BGM + 12 SFX + Mixer) | 4 looping `.ogg` BGM tracks (Main/Forge/Adventure/Territory) + 12 trimmed mono `.wav` SFX via MIDI/FluidSynth/SoX/scipy synthesis, `AudioManager` dual-crossfade + 8-voice throttled SFX pool, independent BGM/SFX volume sliders | M5 | Survey 1 & 3, §22 |
| 34 | Portrait Mobile UI Shell, 5 Tabs & 29 Screens | Native fantasy mobile UI (anti-dashboard!) in `1080×1920` `canvas_items`+`expand` + `SafeAreaRoot`, `>=48dp` touch targets, progressive 5-tab bottom bar (`대장간/모험/사업/영토/가방`), all 29 §21 screens + 5 modals, colorblind-safe rarity/status coding, full Enhancement Transparency Panel, virtualized inventory/codex grids, zero Korean text clipping | M5 | Survey 3, §21 |
| 35 | Living Isometric World, 6-Tier Forge & 11 Animations | Interactive Village→City→Fief→Kingdom→Empire living world with 6-tier Forge evolution, all 12 §20 living animations (fire, hammer, smoke, citizens, wagons, mining, farm crops, hospital, wall guards, waving flags, day/night, weather), Admire Mode, visual Combat Arena, Trade Map, all 11 §22 animations honoring `reduced_vfx` toggle (`CPUParticles2D` only) | M5 | Survey 3, §20, §22 |
| 36 | Automated Asset & Multi-Ratio Visual Validation | `tools/asset_pipeline/validate_assets.py` (exact case, PNG integrity, zero emoji/placeholders, Legendary+ SHA-256 uniqueness, KR/EN key parity, audio RMS) + Xvfb `opengl3` rendered screenshots across `720×1280`, `1080×1920`, `1080×2400` in both `ko` and `en` | M5 | Survey 1 & 3, §23, §27 |
| 37 | Mobile Performance Optimization (§26) | ETC2/ASTC clean reimport, texture atlases, lazy threaded loading, virtualized lists, dirty-flag UI updates (`<=10 Hz`), pause-on-background, 3-tier Graphics Quality, Battery Saver, 30/60 FPS cap, measured CI budgets (`<200` draw calls, `<1500` nodes, `<100ms` offline calc, `<150 MB` APK/AAB) | M6 | Survey 3, §26 |
| 38 | Complete 12-Document Suite & Release Assets | Finalize all 12 §29 docs (`README.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md`, `CONTENT_CATALOG.md`, `BALANCE_DESIGN.md`, `ASSET_LICENSES.md`, `DEVELOPMENT_PLAN.md`, `PROGRESS.md`, `TEST_REPORT.md`, `BUILD_GUIDE.md`, `CHANGELOG.md`), `docs/STORE_DESCRIPTION.md`, real `docs/screenshots/*`, honest physical-device caveats, clean phased Git history | M6 | Survey 3, §29, §30 |
| 39 | Android ARM64 APK & Play-Ready AAB Build | `tools/build_android.sh` exporting directly installable debug-signed ARM64 APK + Google Play-ready unsigned release AAB (API 36, 16 KB ELF aligned, zero fake signing secrets) verified with `aapt2`, `apksigner`, `zipalign -P 16`, `bundletool validate` & `build-apks` | M6 | Survey 1 & 3, §30 |
| 40 | Opaque-Box E2E Test Suite (Tiers 1–4) | Independent requirement-driven E2E suite (`TEST_INFRA.md` + `tests/e2e/tier1..tier4` + `TEST_READY.md`) covering all 31 §27 domains, 5 exception classes, full Forge→Kingdom journeys, asset/localization/layout/APK/AAB checks | E2E Track | Dual Track, §27, §31 |
| 41 | Final Milestone: Tiers 1–4 E2E Pass, Tier 5 Hardening & Whole-Project Audit | Pass 100% of Tiers 1–4 E2E tests sequentially, complete Tier 5 white-box adversarial hardening loop until zero gaps, pass Whole-Project Forensic Audit & all 16 §31 completion criteria + final verified APK/AAB | M7 | Project Pattern, §31 |

*(Cross-check verified: All 41 Master Feature Inventory entries have an explicit Milestone assignment; zero unassigned features!)*

---

## Milestones

| # | Name | Scope | Dependencies | Status | Sub-Orchestrator Conv ID |
|---|------|-------|-------------|--------|--------------------------|
| M1 | Environment, Toolchain, Design Docs & Core Foundation | Phases 0, 1, 2 (Godot 4.6.3 + Android SDK 36 + Gradle mirror + art/audio tools + fonts + initial docs + Layer 0–2 core + test harness + smoke APK/AAB) | none | IN_PROGRESS | `3aa2aad7d685fde53619e6f4baa56be8` |
| M2 | Blacksmith, Owned Passives, Sets & Codex | Phase 3 (20 Forge functions, 21 owned passive types + guards, equipped/owned sets, codex, provenance) | M1 | PLANNED | — |
| M3 | Adventurers/Guild, Caravan, Hospital & Augments | Phases 4, 5 (4 parallel sub-milestones: Adventurers/Combat, Caravan, Hospital + accounting, Augments + synergies) | M1 | PLANNED | — |
| M4 | Territory/Realm, World/Quests, 11 Stages, Automation & Offline | Phases 6, 7, 10 (Village→Empire 49 sub-features, 5 specializations, 11 stages, 15 meta systems, tutorial, 8 managers, OfflineSimulator, GameSession) | M1, M2, M3 | PLANNED | — |
| M5 | Full Content Scale, Balance Sim, Art/Audio & Mobile Portrait UI/World | Phases 8, 9 (3 parallel sub-milestones: 17-target content + KR/EN CSV + BalanceSimulator; 40-category art + 16 audio + shaders; 29-screen mobile UI + living isometric world + Xvfb screenshot QA) | M4 | PLANNED | — |
| M6 | Performance Hardening, Studio Docs & Android ARM64 APK/AAB Build | Phases 11, 12 packaging (perf profiling/reimport, all 12 §29 docs + screenshots + store copy, final verified APK + unsigned Play AAB, clean Git commits) | M5 | PLANNED | — |
| M7 | Final Milestone: Tiers 1–4 E2E Pass, Tier 5 Hardening & Whole-Project Audit | Phase 1: Tiers 1→2→3→4 E2E pass after `TEST_READY.md`; Phase 2: Tier 5 adversarial hardening; Whole-Project Forensic Audit & all 16 §31 criteria | M6, E2E Track (`TEST_READY.md`) | PLANNED | — |
| E2E | E2E Testing Track (Opaque-Box Suite) | Independent requirement-driven 4-tier E2E suite (`TEST_INFRA.md`, `tests/e2e/tier1..4`, `TEST_READY.md`) | Starts in parallel with M1 (executes Godot checks once M1 installs Godot 4.6.3) | IN_PROGRESS | `74fe720bf1277c1d690f3711332b6f9b` |

---

## Interface Contracts

### 1. Public Opaque-Box Entry Points (Implementation ↔ E2E Testing Track)
- **Headless Game Engine Entry (`core/meta/game_session.gd`)**:
  - `GameSession.create_new(catalog_dir: String = "res://data", seed: int = 12345, save_dir: String = "user://saves") -> GameSession`
  - `session.tick(dt_sec: float) -> void`
  - `session.resume_offline(now_unix_sec: int) -> Dictionary` *(returns `OfflineReport`)*
  - Public domain facades exposed directly on `session`: `session.state`, `session.catalog`, `session.modifiers`, `session.economy`, `session.inventory`, `session.codex`, `session.blacksmith`, `session.guild`, `session.caravan`, `session.hospital`, `session.augments`, `session.territory`, `session.stages`, `session.world`, `session.tutorial`, `session.automation`, `session.saves`
- **CLI Entry Points**:
  - Implementation tests: `godot --headless --path /home/antigravity/pashkite/game --script res://tests/run_tests.gd`
  - E2E tests (owned by E2E Track): `godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd` (supports `--tier=1|2|3|4|all`)
  - Asset/data validation: `python3 tools/asset_pipeline/validate_assets.py` + `godot --headless --path /home/antigravity/pashkite/game --script res://tests/validators/run_data_validator.gd`
  - Balance simulation: `godot --headless --path /home/antigravity/pashkite/game --script res://tests/sim/run_balance_sim.gd`
  - Visual screenshot capture: `DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --windowed --resolution 540x960 --path /home/antigravity/pashkite/game --script res://tests/ui/capture_screens.gd`
  - Android build: `bash tools/build_android.sh` → produces `dist/KingdomOfSteel-arm64-debug.apk` & `dist/KingdomOfSteel-release-unsigned.aab`

### 2. Core Layer Contracts (Layer 0–2 ↔ Layer 3–4)
- **`Result` Pattern**: All fallible commands return `Dictionary` (or typed `CommandResult` RefCounted) with `{ "ok": bool, "code": String, "message_key": String, "data": Variant }`.
- **`BigNumber`** (`core/foundation/big_number.gd`): `from_float`, `from_int`, `from_string`, `from_dict`, `zero`, `one`, `add`, `sub`, `mul`, `div`, `cmp`, `gte`, `lte`, `is_zero`, `is_negative`, `is_valid`, `clamp_min_zero`, `to_dict`, `to_float_clamped`, `format(locale: String) -> String`.
- **`ModifierAggregator`** (`core/state/modifier_aggregator.gd`):
  - `mark_dirty(domains: Array[int] = []) -> void`
  - `get_effective_stat(stat_id: int, context: Dictionary = {}) -> Dictionary` *(returns `{base, flat_pp, rel_inc, rel_red, capped_final, cap_min, cap_max, sources_owned_passive, sources_codex, sources_sets, sources_augments, sources_research, sources_territory}`)*
  - **Strict Math Invariants**:
    1. Duplicate identical `item_def_id` for Owned Passives → ONLY the highest-value instance applies (immediate fallback to second-highest upon disposal).
    2. Percentage-point vs Relative order: `raw = max(0.0, base + sum_pp)`, `combined_rel_red = 1.0 - prod(1.0 - r_i)`, `final = raw * (1.0 - min(cap_rel_red, combined_rel_red))`.
    3. Permanent Codex bonuses live in a strictly separate layer from temporary Owned Passives and never vanish when an item is sold.
- **`EconomyEngine`** (`core/economy/economy_engine.gd`):
  - `get_balance(resource_id: String) -> BigNumber`, `can_afford(costs: Dictionary) -> bool`
  - `try_spend(costs: Dictionary, reason: String, domain: int, is_internal: bool = false) -> Dictionary`
  - `grant(rewards: Dictionary, reason: String, domain: int, is_internal: bool = false) -> Dictionary`
  - **Strict Hospital Accounting Rule**: When `is_internal == true`, `EconomyLedger` records internal upkeep/transfer only and MUST record `external_revenue = 0`.
- **`InventoryEngine`** (`core/inventory/inventory_engine.gd`):
  - `add_item(item: Dictionary) -> Dictionary` (runs auto-disposal safely; routes overflow to `state.overflow_inbox` so rare/owned-passive items are never silently dropped)
  - `can_dispose(uuid: String) -> Dictionary` (`{allowed, requires_warning, lost_passives, lost_sets, blocked_reason}`)
  - `remove_item(uuid: String, reason: String, force_confirm_passive: bool = false) -> Dictionary` (emits `ITEM_DISPOSED` → marks `ModifierAggregator` & `CodexAndSetEngine` dirty immediately)
- **`DomainEventBus`** (`core/foundation/domain_event_bus.gd`):
  - Synchronous typed pub/sub (`subscribe(event_name, callable)`, `emit_event(event_name, payload)`): `ITEM_CRAFTED`, `ITEM_ENHANCED`, `ITEM_DISPOSED`, `ITEM_ACQUIRED`, `ADVENTURER_AFFLICTED`, `EXPEDITION_COMPLETED`, `PATIENT_HEALED`, `TRADE_COMPLETED`, `AUGMENT_OFFERED`, `AUGMENT_SELECTED`, `BUILDING_UPGRADED`, `STAGE_UNLOCKED`, `WORLD_EVENT_STARTED`, `WORLD_EVENT_ENDED`, `QUEST_COMPLETED`, `ACHIEVEMENT_UNLOCKED`, `CHRONICLE_RECORDED`.
- **`SaveManager`** (`core/persistence/save_manager.gd`):
  - `CURRENT_SAVE_VERSION: int`
  - `save_slot(slot: int, state: RefCounted) -> Dictionary` (atomic write `.tmp` → SHA-256 checksum verify → rotate `.bak1`/`.bak2` → rename)
  - `load_slot(slot: int) -> Dictionary` (validates checksum, auto-recovers newest valid backup on corruption, invokes `SaveMigrator.migrate(dict)` sequentially `v1→vN`)
  - `export_slot(slot: int) -> String` / `import_slot(slot: int, payload: String) -> Dictionary` / `reset_slot(slot: int, confirmed: bool) -> Dictionary`

### 3. Domain Engine Contracts (Layer 3)
- **`BlacksmithEngine`**: `preview_enhance(uuid, mode, protection_ids)`, `execute_enhance(uuid, mode, protection_ids)`, `run_auto_enhance(uuid, config)`, `craft(recipe_id, qty)`, `smelt(recipe_id, qty)`, `synthesize(item_uuids)`, `disassemble(uuid, force_confirm)`, `reforge(uuid)`, `enchant(uuid, enchant_id)`, `awaken(uuid)`, `transcend(uuid)`, `inherit_enhance(src_uuid, dst_uuid)`, `set_lock(uuid, locked)`, `set_favorite(uuid, fav)`, `set_auto_disposal_rules(rules)`, `research_recipe(recipe_id)`, `fulfill_special_order(order_id)`.
- **`GuildAndCombatEngine`**: `recruit_adventurer(candidate_id)`, `equip_item(adv_id, slot, item_uuid)`, `set_party(party_id, adv_ids)`, `dispatch_party(party_id, activity, target_id, high_risk_confirmed = false)`, `simulate_combat(party_ids, encounter_id, rng)`, `appoint_veteran(adv_id, office_role)`, `tick(dt_sec)`.
- **`CaravanEngine`**: `tick_markets(dt_sec, active_events)`, `upgrade_transport(vehicle_id)`, `hire_merchant(merchant_id)`, `dispatch_caravan(route_id, cargo, merchant_id, escort_party_id)`, `place_auction_bid(lot_id, amount)`, `fulfill_royal_supply(order_id)`, `open_overseas_branch(city_id)`, `exchange_rare_resource(offer_id)`, `set_automation(cfg)`, `tick(dt_sec)`.
- **`HospitalEngine`**: `admit_patient(patient_dict)`, `diagnose_patient(patient_id)`, `emergency_treat(patient_id)`, `upgrade_ward(facility_type)`, `hire_staff(staff_type)`, `craft_medicine(recipe_id, qty)`, `research_medical(node_id)`, `set_health_policy(policy_id)`, `set_automation(cfg)`, `get_macro_bonuses()`, `tick(dt_sec)`.
- **`AugmentEngine`**: `grant_domain_xp(domain, amount)`, `get_pending_offers()`, `roll_choices(domain)`, `select_augment(offer_id, augment_id)`, `get_active_synergies()`.
- **`TerritoryAndRealmEngine`**: `start_construction(building_id, settlement_id)`, `upgrade_building(instance_id)`, `set_tax_rate(rate)`, `set_policy(policy_id, enabled)`, `enact_law(law_id)`, `diplomacy_action(faction_id, action)`, `designate_national_treasure(item_uuid)`, `compute_national_specialization()`, `get_visual_world_snapshot()`, `tick(dt_sec)`.

### 4. Asset, Audio & Localization Conventions (Data ↔ Presentation)
- All IDs and asset paths MUST use strict lowercase `snake_case`.
- Every entity JSON uses explicit `icon_path`/`sprite_sheet`/`tier_sprites` (`res://assets/art/...`) and `name_key`/`desc_key`/`lore_key` pointing into `assets/localization/*.csv`.
- All Unique, Owned-Passive, and Legendary+ (`전설/신화/초월`) items MUST have distinct SHA-256 icon PNG hashes (zero clones, zero emojis, zero placeholder rectangles).
- All 12 §20 living world animations and 11 §22 animations MUST use `CPUParticles2D` / `Tween` / `AnimationPlayer` / `gl_compatibility` shaders and obey `reduced_vfx`, `graphics_quality`, and `battery_saver` settings.
