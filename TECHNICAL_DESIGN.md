# TECHNICAL_DESIGN.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

- **공식 한국어 제목 (Primary)**: `강철의 왕국 : 대장장이 키우기`
- **공식 영어 제목 (Secondary)**: `Kingdom of Steel: Idle Blacksmith`
- **Android 패키지 ID**: `com.kingdomofsteel.idleblacksmith`
- **상위 계약 문서**: [PROJECT.md](./PROJECT.md), [GAME_DESIGN.md](./GAME_DESIGN.md), [ART_DIRECTION.md](./ART_DIRECTION.md), [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md)
- **문서 상태**: Phase 1 (M1b) 기술 설계서 (v1.0 — 2026-11-27)

---

## 1. 기술 개요, 브랜딩 메타데이터 및 플랫폼 기준선

### 1.1 공식 앱 메타데이터 및 정책
- **공식 제목**: 한국어(기본) `강철의 왕국 : 대장장이 키우기` / 영어(보조) `Kingdom of Steel: Idle Blacksmith`
- **`project.godot` 잠금 설정**:
  - `application/config/name = "강철의 왕국 : 대장장이 키우기"`
  - `application/config/name_localized = { "ko": "강철의 왕국 : 대장장이 키우기", "en": "Kingdom of Steel: Idle Blacksmith" }`
  - `internationalization/locale/fallback = "ko"`
  - `audio/buses/default_bus_layout = "res://default_bus_layout.tres"`
- **브랜딩 위생 규칙**: 플레이어 노출 UI, 로컬라이제이션 CSV, 로고, Android 매니페스트 및 모든 스튜디오 문서에서 구 가제(legacy draft working titles) 출현을 `0`건으로 통제한다.
- **실행 정책**: 싱글 플레이, 오프라인 우선(기본 플레이에 인터넷 불필요), v1 광고·인앱 결제(IAP) 미포함, 불필요한 권한 및 개인정보(PII) 미수집.

### 1.2 엔진, 렌더러, 파티클 및 세로 화면 안전 영역
- **엔진 및 언어**: **Godot `4.6.3-stable`** + GDScript (`4.5.2-stable`은 Mesa `llvmpipe` 소프트웨어 렌더링 회귀 발생 시에만 검증된 폴백으로 허용). 에디터 설정은 버전별 경로 `~/.config/godot/editor_settings-4.6.tres`에 고정한다.
- **렌더러 잠금**: 데스크톱 및 모바일 공통 **`gl_compatibility`** (OpenGL ES 3.0) 사용 (`rendering/renderer/rendering_method = "gl_compatibility"`, `rendering/renderer/rendering_method.mobile = "gl_compatibility"`). 보급형·중급형 Android GPU(Adreno 610, Mali-G52 등) 안정성과 CI `Xvfb :99` Mesa `llvmpipe` 결정론적 시각 검증을 동시에 보장한다.
- **파티클 절대 금지 규칙**: 모든 2D 파티클은 **`CPUParticles2D` 전용**으로 구현한다. **`GPUParticles2D`는 절대 금지**한다(`gl_compatibility` OpenGL ES 3.0에는 컴퓨트 셰이더가 없어 오류 없이 무음 실패하며 화면에 표시되지 않음).
- **세로 화면 및 안전 영역(Safe Area)**:
  - 세로 방향 고정(`display/window/handheld/orientation = "portrait"`, Android `screen/orientation = 1`).
  - 기준 가상 해상도 **`1080×1920`**, `stretch/mode = "canvas_items"`, `stretch/aspect = "expand"`.
  - 루트 셸 `SafeAreaRoot`는 `_ready()`와 뷰포트 `size_changed` 시그널마다 `DisplayServer.get_display_safe_area()`를 조회해 노치·펀치홀·하단 제스처 바 인셋을 가상 좌표계 마진으로 변환 적용한다(`16:9` `720×1280`, `9:16` `1080×1920`, `20:9` `1080×2400`, 태블릿 비율 전수 대응).
  - 터치 타깃 최소 규격: **`>= 48 dp`** (`1080×1920` 가상 캔버스 기준 **`>= 108×108 px`**, 주요 CTA 높이 `124–144 px`, 인접 버튼 간격 `>= 16 px`, 파괴적 버튼 간격 `>= 24 px`).

### 1.3 Android ARM64 빌드 및 호스트 툴체인 구성
- **ABI 및 SDK 레벨**:
  - 아키텍처: ARM64 **`arm64-v8a` 전용** (`armeabi-v7a = false`, `x86 = false`, `x86_64 = false`).
  - SDK 설정: **`minSdk = 24`**, **`compileSdk = 36`**, **`targetSdk = 36`**, `build-tools;36.1.0`, **`bundletool 1.18.3`**.
  - **16 KB ELF 페이지 정렬**: Godot `4.6.3-stable` NDK r29 프리빌트 `libgodot_android.so`로 네이티브 지원하며, `zipalign -c -P 16 -v 4` 및 `readelf -l`로 검증한다.
- **내보내기 프리셋 (`export_presets.cfg`)**:
  - Preset 0 `"Android APK"`: `package/unique_name = "com.kingdomofsteel.idleblacksmith"`, `package/name = "강철의 왕국 : 대장장이 키우기"`, `gradle_build/use_gradle_build = true`, `gradle_build/export_format = 0`, 디버그 키스토어(`~/.local/share/godot/keystores/debug.keystore`, 저장소 외부) 서명 → 최종 산출물 `dist/KingdomOfSteel-arm64-debug.apk`.
  - Preset 1 `"Android AAB"`: 동일 패키지/ARM64/SDK 24..36/세로 설정, `gradle_build/export_format = 1`, `package/signed = false`(임의 릴리즈 키스토어 시크릿 생성 금지) → 최종 산출물 `dist/KingdomOfSteel-release-unsigned.aab`.
- **JDK 및 Gradle 호스트 안전장치**:
  - **OpenJDK 17** (`/usr/lib/jvm/java-17-openjdk-amd64`)을 `~/.config/godot/editor_settings-4.6.tres`의 Java SDK 경로로 지정하고 Android SDK 경로(`/opt/android-sdk`)와 디버그 키스토어 경로를 함께 설정한다.
  - **`~/.gradle/init.d/maven-mirror.gradle`**: 호스트 환경에서 `repo1.maven.org`가 HTTP 429를 반환하므로, `settingsEvaluated`(`pluginManagement` + `dependencyResolutionManagement`)와 `allprojects`(`buildscript.repositories` + `repositories`) 양쪽에서 `repo1.maven.org` 및 `repo.maven.apache.org`를 Google 공식 GCS Maven Central 미러(`https://maven-central.storage-download.googleapis.com/maven2/`)로 리다이렉트한다.
  - **`~/.gradle/gradle.properties`**: `org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m` 및 `org.gradle.daemon=false` 고정.
  - **헤드리스 Android 템플릿 준비 (`tools/setup_android_template.sh`)**: `~/.local/share/godot/export_templates/4.6.3.stable/android_source.zip`을 gitignore 대상 `android/build/`에 멱등 압축 해제하고 `chmod +x android/build/gradlew`, `android/.build_version`(`4.6.3.stable`), `android/build/.gdignore`를 생성한다.
- **파일시스템 명명 제약**: 모든 ID와 `res://` 경로는 엄격한 소문자 `snake_case`를 사용하며, **언더스코어(`_`)로 시작하는 디렉터리를 절대 생성하지 않는다**(Android Gradle 패키징 시 `_` 접두사 디렉터리가 자동 제외됨).

---

## 2. 엄격한 비순환 6계층 아키텍처 및 순수 `RefCounted` 규칙

### 2.1 순수 `RefCounted` 분리 원칙 (정적 AST 테스트로 강제)
- **`core/` 하위 모든 `.gd` 파일(Layer 0–4)은 반드시 `RefCounted`를 상속**해야 하며(내부 클래스 포함), `Node`, `SceneTree`, `Control`, `Node2D`, `Autoload`, `get_tree()`, `Engine.get_main_loop()`에 대한 참조를 **단 1건도 포함할 수 없다**.
- 모든 의존성은 `_init(...)` 생성자 주입으로 전달한다. 이를 통해 (1) 1초 이내 결정론적 헤드리스 테스트, (2) 6전략 9체크포인트 `BalanceSimulator` 고속 실행, (3) 온라인과 100% 동일한 오프라인 `<100ms` 시뮬레이션, (4) Layer 3 형제 엔진 병렬 개발을 달성한다.

### 2.2 비순환 6계층 의존성 DAG
계층 `i`는 오직 `< i` 계층에만 의존하며, **Layer 3 형제 도메인 엔진 간 직접 교차 임포트는 0건**으로 금지한다. 도메인 간 협력은 `GameState`, `ModifierAggregator`, Layer 2 서비스 및 `DomainEventBus`를 통해서만 수행한다.

```text
Layer 0 (Foundation — 순수 RefCounted, Node/Autoload 참조 0건):
  core/foundation/: game_enums.gd | big_number.gd | deterministic_rng.gd | domain_event_bus.gd | modifier_math.gd | loc.gd
                                              │
                                              ▼
Layer 1 (Catalogs & State — 순수 RefCounted):
  core/data/:  catalog_repository.gd ◄── data_integrity_validator.gd | defs/*.gd
  core/state/: game_state.gd ◄── modifier_aggregator.gd | sub_states/*.gd
                                              │
                                              ▼
Layer 2 (Core Services — 순수 RefCounted):
  core/economy/:     economy_engine.gd + economy_ledger.gd
  core/inventory/:   inventory_engine.gd + codex_set_engine.gd
  core/persistence/: save_manager.gd + save_serializer.gd + save_migrator.gd
                                              │
                                              ▼
Layer 3 (Independent Domain Engines — 형제 간 교차 임포트 0건):
  core/domains/blacksmith/: blacksmith_engine.gd | enhancement_calculator.gd | auto_enhance_runner.gd
  core/domains/adventurer/: guild_engine.gd | combat_simulator.gd | expedition_engine.gd
  core/domains/caravan/:    caravan_engine.gd | market_simulator.gd
  core/domains/hospital/:   hospital_engine.gd | medical_accounting_guard.gd
  core/domains/augment/:    augment_engine.gd | synergy_evaluator.gd | rule_hook_registry.gd
  core/domains/territory/:  territory_engine.gd | kingdom_engine.gd | specialization_scorer.gd
                                              │
                                              ▼
Layer 4 (Meta & Session Facade — 순수 RefCounted):
  core/meta/: stage_progression_engine.gd | world_quest_engine.gd | tutorial_engine.gd
              automation_director.gd | offline_simulator.gd | game_session.gd (공개 진입점)
                                         /        \
                                        ▼          ▼
Layer 5 (Presentation, Runtime & QA):
  runtime/ (얇은 Autoload 브리지: game_app.gd, audio_manager.gd, settings_manager.gd, asset_registry.gd)
  scenes/ + scripts/ui/ + shaders/ (SafeAreaShell, 5탭/29화면, 살아있는 아이소메트릭 세계, CPUParticles2D VFX)
  tests/ (unit, integration, validators, sim, ui, 독립 e2e) + tools/
```

### 2.3 표준 프로젝트 디렉터리 구조 (`PROJECT.md` 일치)
```text
/home/antigravity/pashkite/game/
├── project.godot                       # 공식 KR/EN 제목, gl_compatibility, 1080x1920 세로, ETC2/ASTC
├── export_presets.cfg                  # Android ARM64 APK(디버그 서명) + AAB(Play 무서명 릴리즈, targetSdk 36)
├── default_bus_layout.tres             # Master -> BGM, SFX 버스
├── .gitignore                          # .godot/, android/build/, *.keystore, .agents/, build/, *.tmp 제외
├── PROJECT.md                          # 글로벌 범위·아키텍처·마일스톤 계약
├── TEST_INFRA.md                       # E2E 테스트 인프라 인덱스 (E2E 트랙 소유)
├── TEST_READY.md                       # E2E 준비 완료 신호 (E2E 트랙 소유)
├── README.md                           # §29 문서 1
├── GAME_DESIGN.md                      # §29 문서 2
├── TECHNICAL_DESIGN.md                 # §29 문서 3
├── ART_DIRECTION.md                    # §29 문서 4
├── CONTENT_CATALOG.md                  # §29 문서 5
├── BALANCE_DESIGN.md                   # §29 문서 6
├── ASSET_LICENSES.md                   # §29 문서 7
├── DEVELOPMENT_PLAN.md                 # §29 문서 8
├── PROGRESS.md                         # §29 문서 9 (8개 필수 섹션)
├── TEST_REPORT.md                      # §29 문서 10
├── BUILD_GUIDE.md                      # §29 문서 11
├── CHANGELOG.md                        # §29 문서 12
├── docs/
│   ├── STORE_DESCRIPTION.md            # 한·영 스토어 소개문
│   └── screenshots/                    # 실렌더링 세로 스크린샷 (ko/en)
├── core/                               # 순수 RefCounted GDScript (Node/Scene/Autoload 참조 0건)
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
├── data/                               # 18개 JSON 카탈로그 (17개 §23 목표 + stages)
│   ├── items.json                      # 300+ 장비 및 도구 (80+ 소유 패시브 포함)
│   ├── materials.json                  # 100+ 제작 재료
│   ├── recipes.json                    # 제작, 제련, 합성, 치료제 레시피
│   ├── sets.json                       # 20+ 착용 및 소유 세트
│   ├── augments.json                   # 150+ 증강 및 시너지
│   ├── classes.json                    # 20+ 직업
│   ├── traits.json                     # 60+ 특성
│   ├── monsters.json                   # 80+ 몬스터
│   ├── bosses.json                     # 20+ 보스
│   ├── dungeons.json                   # 30+ 던전
│   ├── regions.json                    # 20+ 탐험 지역
│   ├── trade_cities.json               # 20+ 무역 도시 및 경로
│   ├── buildings.json                  # 50+ 건축물 및 시각 진화 메타데이터
│   ├── research.json                   # 100+ 연구 항목
│   ├── achievements.json               # 100+ 업적
│   ├── quests.json                     # 150+ 메인/일일/주간/특별 퀘스트
│   ├── world_events.json               # 50+ 세계 이벤트
│   └── stages.json                     # 11단계 성장 및 복합 해금 조건
├── assets/
│   ├── art/                            # branding/, icons/, characters/, monsters/, bosses/, npcs/, buildings/, backgrounds/, ui/, vfx/, atlases/
│   ├── audio/                          # bgm/ (4 루핑 .ogg), sfx/ (12+ 모노 .wav)
│   ├── fonts/                          # PretendardStd-{Regular,SemiBold,Bold}.otf, GowunBatang-Bold.ttf
│   └── localization/                   # ui.csv, items.csv, world.csv, augments.csv, quests.csv, narrative.csv
├── shaders/                            # forge_fire, day_night_tint, rarity_shimmer, flag_wave, weather_overlay
├── runtime/                            # 얇은 Autoload 브리지 (game_app.gd, audio_manager.gd, settings_manager.gd, asset_registry.gd)
├── scenes/
│   ├── main/                           # BootSplash, TitleScreen, MainShell (SafeAreaRoot + TopHUD + 5탭 BottomBar)
│   ├── ui/                             # theme/kingdom_theme.tres, components/, screens/ (29개 화면), modals/
│   ├── world/                          # ForgeInterior (6단계), VillageWorld, CityWorld, TerritoryMap, BattleArena, TradeMap
│   └── vfx/                            # 필수 11종 애니메이션 씬 (CPUParticles2D 전용)
├── scripts/ui/                         # 화면 및 위젯 컨트롤러 스크립트
├── tools/
│   ├── setup_android_template.sh       # Godot 4.6.3 android_source.zip -> android/build/ 멱등 압축 해제
│   ├── build_android.sh                # 헤드리스 재임포트 + APK/AAB Export + aapt2/apksigner/zipalign/bundletool 검증
│   ├── capture_smoke.gd                # Xvfb 세로 스크린샷 캡처 헬퍼
│   └── asset_pipeline/                 # 결정론적 SVG/Pillow 아트, MIDI/FluidSynth/SoX 음향, 아틀라스 패커, validate_assets.py
├── tests/
│   ├── run_tests.gd                    # 구현 트랙 CLI 테스트 러너
│   ├── unit/                           # M1-M3 유닛 테스트
│   ├── integration/                    # M4-M6 통합 테스트
│   ├── validators/                     # DataIntegrityValidator & 콘텐츠 규모 테스트
│   ├── sim/                            # 6전략 9체크포인트 BalanceSimulator
│   ├── ui/                             # 세로 배치, 안전 영역, 터치 타깃, 한/영 스크린샷 감사
│   └── e2e/                            # 독립 E2E 트랙 소유 (run_e2e.gd + tier1..tier4) + M7 tier5
└── dist/                               # 최종 설치용 ARM64 APK + Play용 무서명 AAB + 검증 로그
```

---

## 3. 계층별 모듈 인터페이스 계약 (`PROJECT.md` 및 `SCOPE.md` 원문 일치)

### 3.1 표준 `Result` 패턴
실패 가능한 모든 명령 메서드는 예외를 던져 엔진을 중단시키지 않고 아래 스키마의 `Dictionary`(또는 동일 키를 노출하는 `CommandResult` RefCounted)를 반환한다.
```gdscript
{ "ok": bool, "code": String, "message_key": String, "data": Variant }
```

### 3.2 Layer 0 — Foundation (`core/foundation/`)
1. **`GameEnums`** (`core/foundation/game_enums.gd`):
   - `Stage`: 11단계 (`STAGE_01_FORGE` .. `STAGE_11_TRANSCENDENT`).
   - `Rarity`: 7개 기본 희귀도(`COMMON`, `UNCOMMON`, `RARE`, `EPIC`, `LEGENDARY`, `MYTHIC`, `TRANSCENDENT`) + 데이터 기반 상위 확장 가능(`rarity_rank: int`).
   - `ItemCategoryGroup` (9개 그룹) 및 `ItemSubtype` (36개 구체 타입 — [GAME_DESIGN.md](./GAME_DESIGN.md) 및 [ART_DIRECTION.md](./ART_DIRECTION.md)와 100% 동일):
     - `weapon` (6): `sword`, `spear`, `axe`, `bow`, `dagger`, `staff`
     - `armor` (5): `helmet`, `chest_armor`, `shield`, `gloves`, `boots`
     - `accessory` (3): `ring`, `necklace`, `amulet`
     - `craft_gather_tool` (4): `hammer`, `anvil`, `pickaxe`, `fishing_rod`
     - `farm_build_tool` (4): `farming_sickle`, `farming_plow`, `build_chisel`, `build_masonry_tool`
     - `medical_alchemy_tool` (4): `medical_scalpel`, `medical_mortar`, `alchemy_alembic`, `alchemy_crucible`
     - `transport_part` (4): `cart_part`, `wagon_part`, `ship_part`, `arcane_transport_core`
     - `royal_regalia` (4): `crown`, `scepter`, `royal_seal`, `sovereign_banner`
     - `relic_special` (2): `ancient_relic`, `special_artifact`
   - `EnhanceMode`: `NORMAL`, `SAFE`, `RISKY`.
   - `EnhanceOutcome`: `SUCCESS`, `MAINTAIN`, `DOWNGRADE`, `DESTROY`.
   - `StatId`: 21개 소유 패시브 효과 유형 + 4개 예시 특화 하위 스탯 + 전투/경제/영토 파생 스탯 전수.
   - `ModLayer`: `OWNED_PASSIVE`, `CODEX_PERMANENT`, `EQUIPPED_SET`, `OWNED_SET`, `AUGMENT`, `RESEARCH`, `TERRITORY`, `EQUIPPED_GEAR`.
   - `Domain`: `BLACKSMITH`, `ADVENTURER`, `CARAVAN`, `HOSPITAL`, `TERRITORY`, `KINGDOM` (6개 독립 증강 트랙).
   - `ResourceId`: `gold`, `minerals`, `wood`, `food`, `herbs`, `mana_stones`, `research_points`, `fame`, `influence` (9대 핵심 자원).
   - `Affliction`: `INJURY`, `POISON`, `FRACTURE`, `CURSE`, `EXHAUSTION` (5종 병원 연계 상태 이상).
   - `AugmentTier`: `SILVER`, `GOLD`, `PRISMATIC`, `MYTHIC` (4등급).
   - `EventName`: 아래 17개 표준 이벤트 상수 전수.
2. **`BigNumber`** (`core/foundation/big_number.gd`):
   - `from_float`, `from_int`, `from_string`, `from_dict`, `zero`, `one`, `add`, `sub`, `mul`, `div`, `cmp`, `gte`, `lte`, `gt`, `lt`, `eq`, `is_zero`, `is_negative`, `is_valid`, `clamp_min_zero`, `to_dict`, `to_float_clamped`, `format(locale: String) -> String`.
3. **`DeterministicRNG`** (`core/foundation/deterministic_rng.gd`):
   - `next_float() -> float`, `next_int_range(lo: int, hi: int) -> int`, `roll_chance(p: float) -> bool`, `weighted_pick(weights: Array) -> int`, `shuffle(arr: Array) -> Array`, `to_dict() -> Dictionary`, `from_dict(d: Dictionary) -> void`.
4. **`DomainEventBus`** (`core/foundation/domain_event_bus.gd`):
   - 메서드: `subscribe(event_name: String, callable: Callable) -> void`, `unsubscribe(event_name: String, callable: Callable) -> void`, `emit_event(event_name: String, payload: Dictionary) -> void`, `get_history() -> Array`, `clear() -> void`.
   - **17개 표준 이벤트 상수**: `ITEM_CRAFTED`, `ITEM_ENHANCED`, `ITEM_DISPOSED`, `ITEM_ACQUIRED`, `ADVENTURER_AFFLICTED`, `EXPEDITION_COMPLETED`, `PATIENT_HEALED`, `TRADE_COMPLETED`, `AUGMENT_OFFERED`, `AUGMENT_SELECTED`, `BUILDING_UPGRADED`, `STAGE_UNLOCKED`, `WORLD_EVENT_STARTED`, `WORLD_EVENT_ENDED`, `QUEST_COMPLETED`, `ACHIEVEMENT_UNLOCKED`, `CHRONICLE_RECORDED`.
5. **`ModifierMath`** (`core/foundation/modifier_math.gd`):
   - `%p` 가산과 곱연산 상대 감소(`1.0 - prod(1.0 - r_i)`) 분리 합성 함수 및 강화 4결과 확률 정규화 헬퍼(`sum == 1.0`).
6. **`Loc`** (`core/foundation/loc.gd`):
   - `load_csv(path: String)`, `load_directory(dir: String)`, `set_locale(locale: String)` (`"ko"` | `"en"`), `t(key: String) -> String`, `fmt(key: String, params: Dictionary) -> String`, `fmt_num(bn: BigNumber) -> String`.

### 3.3 Layer 1 — Catalogs & State (`core/data/`, `core/state/`)
1. **`CatalogRepository`** (`core/data/catalog_repository.gd`):
   - `load_from_dir(dir: String) -> Dictionary`, `load_from_dicts(map: Dictionary) -> Dictionary`, 18개 JSON 카탈로그별 타입 안전 조회자(`get_item_def`, `get_material_def`, `get_recipe_def`, `get_set_def`, `get_augment_def`, `get_class_def`, `get_trait_def`, `get_monster_def`, `get_boss_def`, `get_dungeon_def`, `get_region_def`, `get_trade_city_def`, `get_building_def`, `get_research_def`, `get_achievement_def`, `get_quest_def`, `get_world_event_def`, `get_stage_def`).
2. **`DataIntegrityValidator`** (`core/data/data_integrity_validator.gd`):
   - `validate(catalog, loc, options: Dictionary) -> Dictionary` (`schema_only` 모드와 전체 §23 수량 검증 `strict_scale` 모드 지원).
3. **`GameState`** (`core/state/game_state.gd` + `sub_states/*.gd`):
   - 재화, 재료, 인벤토리, `overflow_inbox`, 장착 맵, 도감 영구 기록, 세트 상태, 모험가/파티, 상단, 병원, 증강, 영토/왕국, 성장 단계, 퀘스트/업적/연구/세계 이벤트/연대기, 관리자/자동화, 튜토리얼, `last_saved_unix_sec`, `claim_nonce`, 설정, `save_version`을 통합 보관하며 무손실 `to_dict()` / `from_dict()` 직렬화를 제공한다.
4. **`ModifierAggregator`** (`core/state/modifier_aggregator.gd`):
   - `mark_dirty(domains: Array[int] = []) -> void`
   - `get_effective_stat(stat_id: int, context: Dictionary = {}) -> Dictionary`
   - 필수 반환 키: `{base, flat_pp, rel_inc, rel_red, capped_final, cap_min, cap_max, sources_owned_passive, sources_codex, sources_sets, sources_augments, sources_research, sources_territory}`.

### 3.4 Layer 2 — Core Services (`core/economy/`, `core/inventory/`, `core/persistence/`)
1. **`EconomyEngine` + `EconomyLedger`** (`core/economy/`):
   - `get_balance(resource_id: String) -> BigNumber`
   - `can_afford(costs: Dictionary) -> bool`
   - `try_spend(costs: Dictionary, reason: String, domain: int, is_internal: bool = false) -> Dictionary`
   - `grant(rewards: Dictionary, reason: String, domain: int, is_internal: bool = false) -> Dictionary`
2. **`InventoryEngine`** (`core/inventory/inventory_engine.gd`):
   - `add_item(item: Dictionary) -> Dictionary` (자동 처분 안전 필터 실행 + 용량 초과 시 `state.overflow_inbox` 보관)
   - `claim_overflow_item(uuid: String) -> Dictionary`
   - `set_lock(uuid: String, locked: bool) -> Dictionary`
   - `set_favorite(uuid: String, fav: bool) -> Dictionary`
   - `set_auto_disposal_rules(rules: Dictionary) -> Dictionary`
   - `can_dispose(uuid: String) -> Dictionary` (`{allowed, requires_warning, lost_passives, lost_sets, blocked_reason}`)
   - `remove_item(uuid: String, reason: String, force_confirm_passive: bool = false) -> Dictionary` (동기적으로 `ITEM_DISPOSED` 발행 → `ModifierAggregator`·`CodexAndSetEngine` 즉시 더티 갱신)
3. **`CodexAndSetEngine`** (`core/inventory/codex_set_engine.gd`):
   - 모험가별 `착용 세트` 및 계정 전역 `소유 세트` 판정, 도감 영구 보상(최초 발견, 수집률, 강화 단계 달성) 기록, 전설+ 이력(제작자, 이전 소유자, 처치 보스, 업적) 및 국보 상태 관리.
4. **`SaveManager` + `SaveSerializer` + `SaveMigrator`** (`core/persistence/`):
   - 상수: `CURRENT_SAVE_VERSION: int`
   - `save_slot(slot: int, state: RefCounted) -> Dictionary`
   - `load_slot(slot: int) -> Dictionary`
   - `export_slot(slot: int) -> String`
   - `import_slot(slot: int, payload: String) -> Dictionary`
   - `reset_slot(slot: int, confirmed: bool) -> Dictionary`
   - `SaveMigrator.migrate(dict: Dictionary) -> Dictionary`

### 3.5 Layer 3 — Independent Domain Engines (`core/domains/*/`)
| 엔진 클래스 | 경로 | 표준 공개 메서드 계약 (`PROJECT.md` 원문 일치) |
|---|---|---|
| **`BlacksmithEngine`** | `core/domains/blacksmith/blacksmith_engine.gd` | `preview_enhance(uuid, mode, protection_ids)`, `execute_enhance(uuid, mode, protection_ids)`, `run_auto_enhance(uuid, config)`, `craft(recipe_id, qty)`, `smelt(recipe_id, qty)`, `synthesize(item_uuids)`, `disassemble(uuid, force_confirm)`, `reforge(uuid)`, `enchant(uuid, enchant_id)`, `awaken(uuid)`, `transcend(uuid)`, `inherit_enhance(src_uuid, dst_uuid)`, `set_lock(uuid, locked)`, `set_favorite(uuid, fav)`, `set_auto_disposal_rules(rules)`, `research_recipe(recipe_id)`, `fulfill_special_order(order_id)` |
| **`GuildAndCombatEngine`** | `core/domains/adventurer/guild_engine.gd` *(+ `combat_simulator.gd`, `expedition_engine.gd`)* | `recruit_adventurer(candidate_id)`, `equip_item(adv_id, slot, item_uuid)`, `set_party(party_id, adv_ids)`, `dispatch_party(party_id, activity, target_id, high_risk_confirmed = false)`, `simulate_combat(party_ids, encounter_id, rng)`, `appoint_veteran(adv_id, office_role)`, `tick(dt_sec)` |
| **`CaravanEngine`** | `core/domains/caravan/caravan_engine.gd` *(+ `market_simulator.gd`)* | `tick_markets(dt_sec, active_events)`, `upgrade_transport(vehicle_id)`, `hire_merchant(merchant_id)`, `dispatch_caravan(route_id, cargo, merchant_id, escort_party_id)`, `place_auction_bid(lot_id, amount)`, `fulfill_royal_supply(order_id)`, `open_overseas_branch(city_id)`, `exchange_rare_resource(offer_id)`, `set_automation(cfg)`, `tick(dt_sec)` |
| **`HospitalEngine`** | `core/domains/hospital/hospital_engine.gd` *(+ `medical_accounting_guard.gd`)* | `admit_patient(patient_dict)`, `diagnose_patient(patient_id)`, `emergency_treat(patient_id)`, `upgrade_ward(facility_type)`, `hire_staff(staff_type)`, `craft_medicine(recipe_id, qty)`, `research_medical(node_id)`, `set_health_policy(policy_id)`, `set_automation(cfg)`, `get_macro_bonuses()`, `tick(dt_sec)` |
| **`AugmentEngine`** | `core/domains/augment/augment_engine.gd` *(+ `synergy_evaluator.gd`, `rule_hook_registry.gd`)* | `grant_domain_xp(domain, amount)`, `get_pending_offers()`, `roll_choices(domain)`, `select_augment(offer_id, augment_id)`, `get_active_synergies()` |
| **`TerritoryAndRealmEngine`** | `core/domains/territory/territory_engine.gd` *(+ `kingdom_engine.gd`, `specialization_scorer.gd`)* | `start_construction(building_id, settlement_id)`, `upgrade_building(instance_id)`, `set_tax_rate(rate)`, `set_policy(policy_id, enabled)`, `enact_law(law_id)`, `diplomacy_action(faction_id, action)`, `designate_national_treasure(item_uuid)`, `compute_national_specialization()`, `get_visual_world_snapshot()`, `tick(dt_sec)` |

### 3.6 Layer 4 — Meta & Public Opaque-Box Entry Point (`core/meta/game_session.gd`)
구현 트랙 UI와 독립 E2E 트랙이 공통으로 호출하는 최상위 세션 진입점:
- `GameSession.create_new(catalog_dir: String = "res://data", seed: int = 12345, save_dir: String = "user://saves") -> GameSession`
- `session.tick(dt_sec: float) -> void`
- `session.resume_offline(now_unix_sec: int) -> Dictionary` *(반환: `OfflineReport`)*
- **17개 공개 도메인 퍼사드 프로퍼티**:
  `session.state`, `session.catalog`, `session.modifiers`, `session.economy`, `session.inventory`, `session.codex`, `session.blacksmith`, `session.guild`, `session.caravan`, `session.hospital`, `session.augments`, `session.territory`, `session.stages`, `session.world`, `session.tutorial`, `session.automation`, `session.saves`.

---

## 4. 핵심 수학 및 도메인 불변식 규격

### 4.1 `BigNumber` 고정밀 대형 숫자 규격
- **내부 표현**: `mantissa: float` + `exponent: int` (부호 있는 64비트 정수 지수). IEEE-754 `float`의 `1.8e308` 상한을 초과하는 **`1e600+`** 구간에서도 오버플로·정밀도 붕괴 없이 동작한다.
- **정규화 불변식**: `0`은 `(0.0, 0)`으로 유일 표현한다. 모든 비영(non-zero) 유한 값은 `1.0 <= abs(mantissa) < 10.0` 범위로 정규화한다.
- **가감산 정밀도 가드**: `abs(a.exponent - b.exponent) > 15`이면 `pow(10, delta)` 오버플로를 피하고 절대값이 큰 피연산자를 무손실 반환한다.
- **오류 및 안전 가드**: `from_float`/`from_string`은 `NaN`/`Inf` 입력을 거부하며(`is_valid() == false` 또는 안전 0 폴백), `0` 나눗셈 시 크래시 없이 결정론적 오류/안전값을 반환한다. 재화 잔액은 `clamp_min_zero()`로 음수 유입을 차단한다.
- **로케일 포맷팅 (`format(locale: String)`)**:
  - `ko`: `< 10,000` 쉼표 정수 → `만`(`1e4`), `억`(`1e8`), `조`(`1e12`), `경`(`1e16`), `해`(`1e20`) → 초과 시 과학적 표기(`1.23e24`).
  - `en`: `< 1,000` 정수 → `K`(`1e3`), `M`(`1e6`), `B`(`1e9`), `T`(`1e12`), `Qa`(`1e15`) → 초과 시 과학적 표기(`1.23e18`).

### 4.2 `ModifierAggregator` 계산 순서, 중복 제한 및 상한
1. **동일 아이템 소유 패시브 최고값 1개 규칙**: `state.inventory` 및 장착 장비에서 동일 `item_def_id`를 그룹화하여 스탯·마일스톤별 **최대 기여 인스턴스 단 1개만** 적용한다. 최고 강화 사본이 판매/분해/파괴되면 `ITEM_DISPOSED` → `mark_dirty()`를 통해 즉시 차순위 사본으로 폴백(사본이 없으면 `0`)한다.
2. **퍼센트포인트(`%p`) 대 상대 증감(`%`) 계산 순서**:
   ```text
   raw              = max(0.0, base + sum_pp)
   combined_rel_red = 1.0 - prod_i(1.0 - r_i)            # 서로 다른 출처 곱연산 상대 감소 (0 <= r_i < 1)
   raw_inc          = raw * (1.0 + min(cap_rel_inc, sum_rel_inc))
   capped_final     = clamp(raw_inc * (1.0 - min(cap_rel_red, combined_rel_red)), cap_min, cap_max)
   ```
3. **도감 영구 효과 vs 소유 패시브 완전 분리**: `ModLayer.CODEX_PERMANENT`는 `state.codex`만 읽어 아이템 처분 후에도 영구 유지되며, `ModLayer.OWNED_PASSIVE` 및 `ModLayer.OWNED_SET`은 현재 보유 인벤토리·장착 목록만 읽어 처분 즉시 제거된다.
4. **Phase 1 초기 하드 캡 기준선** *(M5a `BalanceSimulator` 검증 후 `BALANCE_DESIGN.md`에 최종 확정 — [GAME_DESIGN.md](./GAME_DESIGN.md)와 수치 100% 통일)*:

| `StatId` | 연산 방식 | Phase 1 초기 하드 캡 | 바닥/최종 제한 |
|---|---|---|---|
| `ENHANCE_SUCCESS_PP` | 가산 `%p` | `+35.0%p` | 최종 성공률 `[0.01, 1.00]` *(안전/천장 100% 예외)* |
| `ENHANCE_DESTROY_REL_RED` | 곱연산 상대 감소 `%` | `90.0%` | 안전 강화·파괴 방지 부적은 `100%` 면역 |
| `ENHANCE_DOWNGRADE_REL_RED` | 곱연산 상대 감소 `%` | `90.0%` | 안전 강화·안전 구간·하락 방지 인장은 `100%` 면역 |
| `ENHANCE_MAT_COST_REL_RED` | 곱연산 상대 감소 `%` | `60.0%` | 최소 `40%` 소모 바닥(0비용 무한 루프 차단) |
| `CRAFT_TIME_REL_RED` / `HEAL_TIME_REL_RED` | 곱연산 상대 감소 `%` | `80.0%` | 최소 `20%` 소요 시간 바닥 |
| `CARAVAN_TIME_REL_RED` | 곱연산 상대 감소 `%` | `70.0%` | 최소 `30%` 이동 시간 바닥 |
| `MED_COST_REL_RED` | 곱연산 상대 감소 `%` | `65.0%` | 최소 `35%` 의료비 바닥 |
| `ADV_INJURY_REL_RED` | 곱연산 상대 감소 `%` | `75.0%` | 최소 `25%` 잔여 위험(무적 방지) |
| `SELL_PRICE_REL_INC` | 가산 상대 증가 `%` | `+120.0%` | 항상 `제작 원가 > 분해/즉시 재판매 차익` 불변식 준수 |
| `OFFLINE_MAX_HOURS_FLAT` | 고정 시간 가산(`+h`) | `+64h` | 기본 `8h`(`28,800s`) → 최대 **`72h`(`259,200s`)** |

### 4.3 강화 4결과 확률 정규화, 보정 및 자동 강화 5대 중단 규칙
1. **확률 정규화 불변식 (`abs(P(success) + P(maintain) + P(downgrade) + P(destroy) - 1.0) < 1e-6`)**:
   - 단계별·희귀도별·모드별 기본 확률 `(base_s, base_m, base_d, base_b)`에서 시작한다.
   - 안전 구간(`+0..+5` 하락·파괴 `0%`, `+5/+10/+15/+20` 하락 바닥) 및 보호 아이템(`파괴 방지 부적`, `하락 방지 인장`)을 우선 반영한다.
   - `ModifierAggregator`의 `%p` 및 상대 감소를 적용해 `P(destroy)`와 `P(downgrade)`를 `[0.0, 1.0]`으로 계산한다.
   - `P(success) = clamp(base_s + passive_pp + augment_pp + pity_bonus, 0.0, 1.0)`를 계산한다(`신의 모루` 증강의 실패→성공 전환 기여분도 `EnhancePreview`에 투명 합산 표시).
   - 잔여 확률 `rem = 1.0 - P(success)`에 대해 `P(destroy) + P(downgrade) > rem`이면 `P(maintain) = 0`으로 두고 초과분을 `P(downgrade)` → `P(destroy)` 우선순위로 축소하여 합이 정확히 `1.0`이 되도록 보장한다. 그렇지 않으면 `P(maintain) = rem - P(downgrade) - P(destroy)`.
2. **연속 실패 보정 (`pity`)**: 비성공 시도마다 `item.fail_streak += 1`, 성공 시 `0` 초기화.
3. **자동 강화 5대 사전 중단 검사** (각 시도 **실행 전** 검사하여 예산·위험 한도 초과 원천 차단):
   - (1) `target_level` 도달 (`STOP_TARGET_REACHED`),
   - (2) 다음 시도 골드 합계가 `max_gold_spend` 초과 (`STOP_GOLD_LIMIT`),
   - (3) 다음 시도 재료 합계가 `max_material_spend` 초과 (`STOP_MATERIAL_LIMIT`),
   - (4) `allow_risk == false` 상태에서 `P(destroy) > 0` 또는 비허용 하락 구간 진입 (`STOP_RISK_THRESHOLD`),
   - (5) `stop_on_fail` 조건 충족 또는 파괴/자원 부족 (`STOP_ON_FAIL` / `STOP_DESTROYED` / `STOP_INSUFFICIENT_FUNDS`).

### 4.4 병원 엄격 내부 회계 및 경제 차익거래 방지
- **병원 내부 회계 불변식 (`MedicalAccountingGuard` + `EconomyLedger`)**:
  - 모든 `PatientRecord`는 불변 필드 `is_internal: bool`을 가진다(플레이어 모험가·군인·직접 소속 인력 = `true`; 외부 방문객·독립 주민·외국 상인 = `false`).
  - `is_internal == true`인 환자의 약초·치료제·운영비 지출은 `internal_expense`로만 기록되며 **`external_revenue`는 반드시 `BigNumber.zero()`**여야 한다.
- **경제 차익거래(Arbitrage) 방지**:
  - `try_spend`는 모든 비용 항목이 유한·비음수·지불 가능함을 사전 검증한 뒤 단일 트랜잭션으로 차감한다(부분 차감 불가).
  - 모든 제작 가능 아이템에 대해 최대 패시브/증강 적용 시에도 `salvage_value(item) < craft_material_cost(item)`를 강제한다.
  - `MarketSimulator`의 도시별 동적 가격은 정상 수급 변동 구간 **`[0.60x, 1.85x]`**, 전쟁·재난·축제 등 극단적 세계 이벤트 중첩 시에도 절대 하드 클램프 **`[0.50x, 2.50x]`** 내에 묶이며 평균 회귀 감쇠(mean reversion)와 이동 시간을 결합해 무시간 무한 매매 루프를 차단한다.

### 4.5 타임스탬프 델타 `OfflineSimulator` 규격
- **백그라운드 서비스 0개**: 앱 종료 시 상주 서비스나 알람 데몬을 실행하지 않는다.
- **경과 시간 클램프**: `raw_delta = now_unix_sec - state.last_saved_unix_sec`; 시계 역행 방지 및 상한 적용으로 `clamped_delta = clamp(raw_delta, 0, effective_max_offline_cap_sec)` (기본 `28,800s` = 8시간, 연구/증강/패시브로 최대 `259,200s` = 72시간 확장).
- **유한 매크로 스텝 (`< 100 ms`)**: `clamped_delta`를 `N <= 120`개의 균등 매크로 슬라이스로 분할해 9종 오프라인 활동(자원 생산, 장비 제작, 설정된 자동 강화, 모험가 탐험, 무역, 환자 치료, 연구, 건설, 세금 및 사업 수익)을 순수 `RefCounted` 도메인 엔진으로 결정론적 적산한다.
- **단조 일간/주간 리셋 가드**: `last_daily_reset_day_index`와 `last_weekly_reset_week_index`는 오직 `current_index > last_index`일 때만 갱신되어 기기 날짜 되돌리기 악용을 막는다.
- **원자적 `claim_nonce` 중복 방지**: 보상 적용 직전 `claim_nonce`를 대조하고, 보상 지급 + `last_saved_unix_sec = max(last_saved_unix_sec, now_unix_sec)` 갱신 + `claim_nonce` 회전을 단일 `SaveManager.save_slot()` 트랜잭션으로 커밋하여 보상 팝업 도중 강제 종료·재실행 시 중복 지급을 100% 차단한다.

---

## 5. 저장, 백업 복구 및 마이그레이션 아키텍처 (12개 기능 전수)

### 5.1 파일 구조 및 SHA-256 봉투 스키마
- 저장 경로(`user://saves/`): 슬롯별 `slot_<N>.sav`, `slot_<N>.sav.bak1`, `slot_<N>.sav.bak2`, `slot_<N>.sav.tmp` 및 인덱스 `meta_slots.json`.
- 직렬화 봉투(UTF-8 정규 JSON, `BigNumber`는 `{"m": float, "e": int}`):
  ```json
  {
    "save_version": 1,
    "saved_at_unix": 1795694400,
    "claim_nonce": "nonce_hex_uuid",
    "checksum_sha256": "<64-char hex SHA-256 over canonical payload>",
    "payload": { }
  }
  ```

### 5.2 원자적 쓰기, 자동 복구 및 순차 마이그레이션 프로토콜
1. **원자적 쓰기(`save_slot`)**: `payload` 정규 JSON 직렬화 → SHA-256 체크섬 계산 → `slot_<N>.sav.tmp` 쓰기·플러시 → `.tmp` 재오픈 파싱 및 SHA-256 교차 검증 → 기존 `.bak1 → .bak2`, `.sav → .bak1` 순환 → `.tmp → .sav` 원자적 이름 변경. I/O 오류·디스크 부족 시 `.tmp`만 제거하고 기존 `.sav`/`.bak*`는 손상 없이 유지하며 `{ok: false, code: "SAVE_IO_ERROR"}` 반환.
2. **자동 복구(`load_slot`)**: `.sav` → `.bak1` → `.bak2` 순으로 JSON 파싱 + SHA-256 무결성을 검증하며, 손상 감지 시 최신 정상 백업으로 자동 복구하고 `recovered_from_backup = true` 플래그를 UI 토스트에 전달한다.
3. **순차 마이그레이션(`SaveMigrator.migrate`)**: `v1 → v2 → ... → CURRENT_SAVE_VERSION` 순차 변환 함수를 적용해 누락 필드에 안전한 기본값을 주입하면서 기존 장비, `BigNumber` 재화, 도감, 전설 이력, 증강을 100% 보존한다.

### 5.3 필수 12개 저장·안정성 기능 매핑
| # | 기능 | 구현 메커니즘 |
|---|---|---|
| 1 | 자동 저장 | 주기적 타이머(60초) + 중요 트랜잭션(강화, 증강 선택, 판매/분해, 모험 완료, 국보 지정) 직후 트리거 |
| 2 | 수동 저장 | 설정/세이브 모달의 즉시 `save_slot` 호출 및 저장 타임스탬프 피드백 |
| 3 | 저장 슬롯 | 다중 독립 슬롯(`slot_0`, `slot_1`, `slot_2`) 및 `meta_slots.json` 요약 프리뷰 |
| 4 | 저장 파일 내보내기 | `export_slot(slot)` — SHA-256 포함 JSON/Base64 이식 문자열 출력 |
| 5 | 저장 파일 가져오기 | `import_slot(slot, payload)` — 파싱·체크섬·스키마 사전 검증 실패 시 기존 슬롯 무변경 롤백 |
| 6 | 백업 저장 | 매 저장마다 `.bak1`/`.bak2` 2중 순환 백업 유지 |
| 7 | 손상된 저장 파일 복구 | `.sav` 손상 시 `.bak1`/`.bak2` 자동 복구 + 복구 알림 |
| 8 | 저장 버전 관리 | `SaveManager.CURRENT_SAVE_VERSION` 봉투 헤더 관리 |
| 9 | 업데이트 시 데이터 마이그레이션 | `SaveMigrator`의 `v1→vN` 순차 무손실 업그레이드 |
| 10 | 앱 강제 종료 대응 | `runtime/game_app.gd`에서 `NOTIFICATION_APPLICATION_PAUSED`, `NOTIFICATION_WM_CLOSE_REQUEST`, `NOTIFICATION_APPLICATION_FOCUS_OUT` 수신 시 즉시 동기 저장 |
| 11 | 진행 상황 초기화 확인 | `reset_slot(slot, confirmed)`는 `confirmed == true` 없이는 거절 + UI 이중 확인 모달 |
| 12 | 오프라인 보상 중복 방지 | 단일 원자 커밋 내 `claim_nonce` 검증·회전 및 `last_saved_unix_sec` 전진 |

---

## 6. 로컬라이제이션, 데이터 카탈로그 및 결정론적 에셋·음향 파이프라인

### 6.1 로컬라이제이션 및 번들 폰트
- **6개 UTF-8 CSV 테이블 (`res://assets/localization/`)**:
  `ui.csv`, `items.csv`, `world.csv`, `augments.csv`, `quests.csv`, `narrative.csv` (컬럼: `keys,ko,en,_notes`, UTF-8 no BOM, LF).
- **문법 대응**: 한국어(SOV)와 영어(SVO) 어순 차이를 안전하게 수용하기 위해 위치 인자 대신 명명된 플레이스홀더(`{item}`, `{level}`, `{rate}`, `{gold}`)를 사용한다. 영어 키 누락 시 빈 문자열 대신 `ko`로 폴백한다.
- **번들 폰트 (`res://assets/fonts/`, SIL OFL 1.1, 합계 ~5–12 MB)**:
  `PretendardStd-Regular.otf`, `PretendardStd-SemiBold.otf`, `PretendardStd-Bold.otf` (UI/수치) + `GowunBatang-Bold.ttf` (중세 판타지 디스플레이 세리프). 원시 시스템 92 MB `.ttc` 파일 복사는 금지한다.

### 6.2 18개 JSON 카탈로그 및 `DataIntegrityValidator`
`data/` 하위의 18개 JSON 파일(`items.json`, `materials.json`, `recipes.json`, `sets.json`, `augments.json`, `classes.json`, `traits.json`, `monsters.json`, `bosses.json`, `dungeons.json`, `regions.json`, `trade_cities.json`, `buildings.json`, `research.json`, `achievements.json`, `quests.json`, `world_events.json`, `stages.json`)은 모든 17개 콘텐츠 규모 목표를 수용한다.

`DataIntegrityValidator`는 다음 8개 무결성 검사를 자동 수행한다:
1. 모든 ID의 유일성 및 소문자 `snake_case` 형식 검증 (`_` 접두사 디렉터리 금지 포함).
2. `icon_path`/`sprite_sheet`/`tier_sprites`의 대소문자 정확 일치 및 디스크 실존 검증(Android `.pck` 대소문자 구분 오류 방지).
3. 레시피 입력 재료·출력 아이템·획득처·드롭 테이블 참조 무결성 검증.
4. **DFS 순환 참조 탐지**: 제작/제련 레시피, 연구 선행 노드(`research.json`), 단계 해금 조건(`stages.json`)의 사이클 `0`건 검증.
5. 9대 핵심 자원 및 100+ 재료의 획득처(Source `>= 1`) 및 사용처(Sink `>= 1`) 전수 검증.
6. 6개 로컬라이제이션 CSV의 한·영 키 100% 패리티 및 `{placeholder}` 집합 일치 검증.
7. 구 가제 문자열, 임시 플레이스홀더(`TODO`/`TBD`), 이모지 아이콘 문자열 `0`건 검증.
8. 엄격 모드(`strict_scale = true`, M5+)에서 17개 콘텐츠 최소 수량 하한 달성 검증.

### 6.3 결정론적 아트·음향 파이프라인 및 VRAM 압축
- **아트 파이프라인 (`tools/asset_pipeline/`)**: 다층 SVG(`rsvg-convert`/`cairosvg`) + 페인터리 셰이딩·AO·프레임 합성(`Pillow` + `numpy`)으로 40개 그래픽 카테고리를 생성하고, 아이콘/소형 스프라이트는 `2 px` 블리드 패딩을 포함한 `1024×1024`/`2048×2048` `AtlasTexture`(`res://assets/art/atlases/`)로 패킹한다.
- **음향 파이프라인**: `midiutil` → `fluidsynth`(`/usr/share/sounds/sf2/FluidR3_GM.sf2`) + `numpy`/`scipy` 물리 합성 SFX → `sox`/`ffmpeg` 마스터링(`-16 LUFS`, 제로 크로싱 루프)으로 4종 루핑 스테레오 `.ogg` BGM 및 12+종 트림 모노 `.wav` SFX를 생성한다.
- **`validate_assets.py`**: PNG RGBA 무결성, 빈 이미지(분산 0) 탐지, 적응형 아이콘 `66/108` 안전 영역 및 불투명 배경 검증, **모든 고유·소유 패시브·전설+(`전설/신화/초월`) 아이템의 개별 SHA-256 해시 유일성**, 오디오 비무음 RMS(`> -40 dBFS`) 및 BGM `loop=true`를 검증한다.
- **ETC2/ASTC 클린 재임포트 가드**: `rendering/textures/vram_compression/import_etc2_astc = true` 설정 후 `.godot/imported/`가 갱신되지 않으면 비압축 텍스처가 패키징되어 RAM이 4–8배 폭증한다. `tools/build_android.sh`는 APK/AAB Export 직전 반드시 클린 헤드리스 `--import` 패스를 실행한다.

---

## 7. 성능 최적화 아키텍처 및 측정 예산 (12대 축)

| # | 최적화 항목 | 구체적 구현 메커니즘 |
|---|---|---|
| 1 | 안정적인 프레임 유지 | `gl_compatibility` GLES3, `CPUParticles2D` 상한, 아틀라스 배칭, 경량 셰이더 |
| 2 | 낮은 메모리 사용량 | ETC2/ASTC VRAM 압축, 대형 배경(최대 `<=2048 px`) 지연 로딩 + LRU 캐시(`AssetRegistry`) |
| 3 | 불필요한 백그라운드 작업 제거 | Android 상주 서비스 0개; `NOTIFICATION_APPLICATION_PAUSED` 시 시뮬레이션 틱·렌더링·오디오 즉시 일시정지 |
| 4 | 효율적인 이미지 압축 | `import_etc2_astc = true` + 빌드 전 클린 `--import` |
| 5 | 텍스처 아틀라스 | 동일 임포트 플래그 공유 `1024×1024`/`2048×2048` 아틀라스로 2D 드로우 콜 배칭 |
| 6 | 리소스 지연 로딩 | `ResourceLoader.load_threaded_request`로 활성 대장간 티어·던전 배경·보스만 온디맨드 로드 |
| 7 | 대량 아이템 목록 최적화 | 인벤토리(300~2,000+ 슬롯)·도감·퀘스트에 재활용 가상화 스크롤 그리드(보이는 행 + 버퍼만 인스턴스화) |
| 8 | 불필요한 화면 갱신 방지 | 이벤트/더티 플래그 기반 UI 갱신을 **`<= 10 Hz`**로 배칭(정적 패널의 매 프레임 `_process` 폴링 금지) |
| 9 | 효율적인 오프라인 계산 | 최대 `120`개 매크로 스텝 적산으로 8시간/7일/30일 경과를 **`< 100 ms`** 내 완료 |
| 10 | 그래픽 품질 설정 | `Low` / `Medium`(기본) / `High` 3단계로 주민 수(`4/10/20`), 파티클 수(`24/60/120`), 셰이더 활성 범위 조절 |
| 11 | 절전 모드 | `battery_saver = true` 시 30 FPS 제한, 날씨·깃발 셰이더 비활성화, 파티클 `<= 16` 제한, 주야간 틴트 1 Hz 갱신 |
| 12 | 프레임 제한 설정 | 사용자 설정 `30 FPS` / `60 FPS`를 `Engine.max_fps`에 즉시 반영 |

### 7.1 목표 성능 예산 및 정직한 측정 경계
| 지표 | 목표 예산 | 측정 방식 (CI 환경 vs 물리 기기 구분) |
|---|---|---|
| 프레임 타임 (60 / 30 FPS) | `< 16.6 ms` / `< 33.3 ms` | **물리 Android 기기 실측 불가(미측정으로 정직 공시)**; CI에서는 씬 복잡도·노드/드로우 콜 예산 검증 |
| 프레임당 2D 드로우 콜 | `< 200` | CI Godot 성능 모니터(`Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME`) 실측 |
| 활성 씬 노드 수 | `< 1,500` | CI 가상화 그리드 스트레스 테스트(`Performance.OBJECT_NODE_COUNT`) 실측 |
| 상주 RAM 목표 | `< 300 MB` | CI 헤드리스/Xvfb 메모리 프로파일 참조 + **물리 Android 기기 실측은 미측정으로 명시** |
| APK / AAB 패키지 크기 | `< 150 MB` | `dist/KingdomOfSteel-arm64-debug.apk` 및 `.aab` 실파일 바이트 계측 |
| 오프라인 시뮬레이션 지연 | `< 100 ms` (8h/7d/30d) | CI 헤드리스 `Time.get_ticks_usec()` 실측 |

---

## 8. QA, 테스트 아키텍처 및 공식 CLI 진입점

### 8.1 이중 트랙 테스트 구조
- **구현 트랙 (`tests/run_tests.gd`)**: `tests/unit/`, `tests/integration/`, `tests/validators/`, `tests/sim/`, `tests/ui/`를 마일스톤별로 실행한다.
- **독립 Opaque-Box E2E 트랙 (`tests/e2e/run_e2e.gd`)**: `TEST_INFRA.md`와 `tests/e2e/tier1..tier4`로 구성되며 공개 `GameSession` 인터페이스, CLI, 에셋/로컬라이제이션, Xvfb 레이아웃, APK/AAB 산출물을 요구사항 기준으로 독립 검증한다. `M7`에서는 Tiers 1–4 100% 통과 후 Tier 5 화이트박스 적대적 하드닝을 수행한다.
- **31개 테스트 도메인 및 5개 예외 클래스**: [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md) §5.1에 매핑된 31개 전 도메인(강화~모바일 화면 배치)과 5개 예외 클래스(비정상 입력, 장시간 방치, 자원 부족, 인벤토리 가득 참, 저장 실패)를 자동화 회귀 스위트에 통합한다.

### 8.2 Godot 헤드리스 무음 종료(Exit-0) 방지 및 Xvfb 다비율 시각 QA
- **무음 오류 차단**: 모든 테스트 CLI 실행기는 표준 출력·표준 에러를 수집하여 (1) `exit_code != 0`, (2) `ERROR:` 문자열 포함, (3) `SCRIPT ERROR:` 문자열 포함, (4) 실패 단언 `> 0`, (5) 실행 테스트 수 `== 0` 중 하나라도 해당하면 즉시 실패(`exit 1`)한다.
- **Xvfb 다비율·이중언어 시각 QA**: `DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3` 환경에서 **`720×1280`**, **`1080×1920`**, **`1080×2400`** 3개 비율 × **`ko`/`en`** 2개 언어로 핵심 화면을 실렌더링 캡처하고, (1) 비공백 픽셀 분산, (2) `Label`/`Button`의 `get_minimum_size().x <= size.x`(한글·영문 잘림 0건), (3) 인터랙티브 컨트롤 `>= 108×108 px` 터치 영역, (4) `SafeAreaRoot` 경계 침범 0건을 자동 감사한다.

### 8.3 표준 CLI 진입점 (`PROJECT.md` 원문 일치)
```bash
# 1. 구현 트랙 헤드리스 테스트 실행
godot --headless --path /home/antigravity/pashkite/game --script res://tests/run_tests.gd

# 2. 독립 E2E 테스트 실행 (--tier=1|2|3|4|all)
godot --headless --path /home/antigravity/pashkite/game --script res://tests/e2e/run_e2e.gd -- --tier=all

# 3. 에셋 및 데이터 무결성 검증
python3 tools/asset_pipeline/validate_assets.py
godot --headless --path /home/antigravity/pashkite/game --script res://tests/validators/run_data_validator.gd

# 4. 6전략 9체크포인트 자동 밸런스 시뮬레이션
godot --headless --path /home/antigravity/pashkite/game --script res://tests/sim/run_balance_sim.gd

# 5. Xvfb 소프트웨어 OpenGL3 세로 스크린샷 캡처
DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --rendering-driver opengl3 --windowed --resolution 540x960 --path /home/antigravity/pashkite/game --script res://tests/ui/capture_screens.gd

# 6. Android ARM64 APK 및 Play용 무서명 AAB 빌드 + 패키지 검증
bash tools/build_android.sh
```

---

## 9. 보안, 개인정보 보호 및 릴리즈 빌드 무결성

- **개인정보 및 네트워크 제로 정책**: 외부 서버 연동·계정 로그인·분석 SDK·광고 SDK·IAP SDK를 포함하지 않으며, Android 매니페스트에 불필요한 권한(위치, 연락처, 카메라, 마이크, 외부 공용 저장소 등)을 일절 요청하지 않는다.
- **키스토어 시크릿 격리**: `.gitignore`에 `*.keystore`, `*.jks`, `.godot/`, `android/build/`, `.agents/`, `build/`, `*.tmp`를 명시 차단한다. 테스트용 디버그 APK는 저장소 외부 `~/.local/share/godot/keystores/debug.keystore`로 서명하며, Google Play 배포용 `dist/KingdomOfSteel-release-unsigned.aab`는 무서명(`package/signed = false`)으로 산출하고 사용자 보유 공식 업로드 키로 외부 서명하는 명령을 `BUILD_GUIDE.md`에 안내한다.
- **패키지 4중 정적 검증 (`tools/build_android.sh`)**:
  1. `aapt2 dump badging dist/KingdomOfSteel-arm64-debug.apk`: 패키지명 `com.kingdomofsteel.idleblacksmith`, `sdkVersion:'24'`, `targetSdkVersion:'36'`, `native-code: 'arm64-v8a'`, 공식 라벨 확인.
  2. `apksigner verify --verbose dist/KingdomOfSteel-arm64-debug.apk`: APK 서명 유효성 검증.
  3. `zipalign -c -P 16 -v 4 dist/KingdomOfSteel-arm64-debug.apk`: 16 KB ELF 페이지 정렬 검증.
  4. `bundletool validate --bundle=dist/KingdomOfSteel-release-unsigned.aab`, `bundletool dump manifest`, `bundletool build-apks --mode=universal`: Play AAB 구조·매니페스트(`minSdkVersion=24`, `targetSdkVersion=36`, 세로 고정) 및 유니버설 APK 생성 가능성 검증.
