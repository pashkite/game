# TEST_REPORT.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> 최종 갱신: 2026-11-27 (`v1.0.0` 전체 검증 완료 기록)

## 1. 전체 검증 게이트 요약

| # | 검증 항목 | 실행 명령 | 결과 | 핵심 측정 수치 |
|---|---|---|---|---|
| 1 | 개발 환경 멱등 구성 | `bash scripts/setup-env.sh` (2회 연속) | **PASS** | 2차 실행 재설치 0건, exit 0 |
| 2 | 아트·오디오·해시 무결성 | `python3 tools/asset_pipeline/validate_assets.py` | **PASS** | 648 PNG, 전설+/소유 패시브 165종 고유 SHA-256, 적응형 아이콘 안전영역/불투명도 PASS, 4 BGM + 16 SFX, 0 errors |
| 3 | Godot 헤드리스 에셋 임포트 | `godot --headless --path . --import --quit` | **PASS** | ETC2/ASTC 임포트 및 전역 클래스 캐시 정상, 0 errors |
| 4 | 데이터·로컬라이제이션·에셋 교차 검증 | `godot --headless --path . --script res://tests/validators/run_data_validator.gd -- --check-assets` | **PASS** | 18 카탈로그 §23 기준 초과 달성, 2,941 KO / 2,941 EN 키 100% 일치, 레거시 명칭 유출 0건, 0 errors |
| 5 | 유닛·통합 테스트 스위트 | `godot --headless --path . --script res://tests/run_tests.gd` | **PASS** | **3 suites · 13 tests · 538/538 assertions PASS** · 0 leaks |
| 6 | 6전략 9체크포인트 밸런스 시뮬레이션 | `godot --headless --path . --script res://tests/sim/run_balance_sim.gd` | **PASS** | 6전략 × 9체크포인트, 정체 0건, 아비트라지 0건, NaN/Inf 0건, 7d/90d 격차 `<1.5x` |
| 7 | Opaque-Box E2E 테스트 | `godot --headless --path . --script res://tests/e2e/run_e2e.gd` | **PASS** | **31/31 assertions PASS** (Stage 1→11, 5대 예외, 국보, 가문 계승, 0 leaks) |
| 8 | Xvfb OpenGL3 실렌더 시각 QA + 다비율 | `DISPLAY=:99 LIBGL_ALWAYS_SOFTWARE=1 godot --audio-driver Dummy --rendering-driver opengl3 ... -- --capture-qa` | **PASS** | 9화면 캡처 완료(`docs/screenshots/01..09.png`), 3개 화면비(`540×960`, `1080×1920`, `1080×2400`) PASS, 노드 `145–397` (`<1500`), 드로우콜 `36–100` (`<200`) |
| 9 | Android ARM64 APK + Play용 무서명 AAB | `bash tools/build_android.sh` | **PASS** | APK `101.2 MB` / AAB `50.2 MB` (`<150 MB`), `aapt2`, `apksigner v2`, `zipalign -c -P 16 4`, `bundletool validate`, `build-apks --mode=universal`, JSON 18/18 & Translation 12/12 전부 PASS |

## 2. 유닛 및 통합 테스트 상세 (`tests/run_tests.gd`)

| 테스트 스위트 | 테스트 케이스 | 통과 단언 수 | 핵심 검증 내용 |
|---|---|---|---|
| `test_core_foundation.gd` | `test_01_core_pure_refcounted_invariant` | 313 | `core/` 하위 전 스크립트 `RefCounted` 순수성 (`Node`/`SceneTree`/`Autoload` 참조 0건) |
| `test_core_foundation.gd` | `test_02_bignumber_extreme_precision_and_guards` | 15 | `1e600+` 대수 정밀 연산, NaN/Inf/0-나눗셈 방어, 한/영 축약 표기 |
| `test_core_foundation.gd` | `test_03_deterministic_rng_and_serialization` | 6 | 결정적 시드 재현성 및 상태 직렬화 |
| `test_core_foundation.gd` | `test_04_modifier_math_and_probability_normalization` | 6 | `%p` 가산 vs 곱연산 상대감소 및 강화 확률 합계 100% 정규화 |
| `test_core_foundation.gd` | `test_05_modifier_aggregator_owned_passive_max_only_and_caps` | 5 | 동일 아이템 최고 강화 1개만 발동, 상한 캡, +15 마일스톤, 처분 시 차상위 즉시 폴백 |
| `test_core_foundation.gd` | `test_06_loc_fallback_and_named_placeholders` | 3 | 명명 치환자(`{item}`, `{level}`) 및 한국어 폴백 |
| `test_core_foundation.gd` | `test_07_loc_compiled_translation_resources` | 18 | Android APK 컴파일 `.{ko,en}.translation` (`OptimizedTranslation`) 6종 O(1) 조회 |
| `test_persistence_economy.gd` | `test_01_economy_atomic_and_hospital_internal_accounting` | 7 | 원자적 다중 자원 거래 및 병원 외부 수익 0원 내부 회계 불변식 |
| `test_persistence_economy.gd` | `test_02_inventory_overflow_auto_disposal_and_passive_guard` | 17 | 초과 보관함, 자동 처분 규칙, 소유 패시브/잠금/국보 오판매 확인 가드 |
| `test_persistence_economy.gd` | `test_03_save_backup_recovery_migration_export_import_reset` | 19 | SHA-256 체크섬, 손상 시 자동 백업 복구, v1 마이그레이션, Base64 내보내기/가져오기, 안전 초기화 |
| `test_all_domains_integration.gd` | `test_01_layer3_zero_sibling_cross_imports` | 86 | Layer 3 6개 도메인 형제 간 직접 참조 0건 아키텍처 불변식 |
| `test_all_domains_integration.gd` | `test_02_blacksmith_full_features_and_auto_enhance_5_rules` | 18 | 제작·강화 3모드·자동 강화 5중단 조건·재련·각성·초월·특별주문 |
| `test_all_domains_integration.gd` | `test_03_adventurer_hospital_caravan_augment_territory_and_offline` | 25 | 모험가 전투·병원 치료·상단 무역·증강 시너지·영토 건설·오프라인 `claim_nonce` |
| **합계** | **13 tests** | **538 / 538** | **실패 0건 · 메모리/ObjectDB 누수 0건** |

## 3. 6전략 9체크포인트 밸런스 시뮬레이션 결과 (`tests/sim/run_balance_sim.gd`)

| 플레이 전략 | 3분 (초반) | 8시간 (1일차) | 7일 (중반) | 90일 (장기) | 비고 |
|---|---|---|---|---|---|
| `blacksmith` (대장장이 집중) | Stage 3 (`2,094 G`) | Stage 5 (`803.79만 G`) | Stage 6 (`10.42억 G`) | Stage 6 (`131.6억 G`) | 정상 성장 |
| `adventurer` (모험가 집중) | Stage 2 (`2,712 G`) | Stage 5 (`809.46만 G`) | Stage 6 (`11.8억 G`) | Stage 6 (`158.67억 G`) | 정상 성장 |
| `caravan` (상단 집중) | Stage 3 (`3,903 G`) | Stage 5 (`764.53만 G`) | Stage 6 (`11.89억 G`) | Stage 6 (`168.5억 G`) | 수송 티어 용량 상한 정상 |
| `medical` (병원·지원 집중) | Stage 3 (`2,753 G`) | Stage 5 (`651.3만 G`) | Stage 6 (`9.18억 G`) | Stage 6 (`114.97억 G`) | 병원 외부 수익 0원 유지 |
| `balanced` (균형 발전) | Stage 3 (`2,687 G`) | Stage 5 (`732.71만 G`) | Stage 6 (`11.87억 G`) | Stage 6 (`156.06억 G`) | 정상 성장 |
| `suboptimal_augment` (비최적 증강) | Stage 3 (`2,547 G`) | Stage 5 (`638.38만 G`) | Stage 6 (`9.57억 G`) | Stage 6 (`130.75억 G`) | 진행 불능 0건 |

- **검증 결과**: 전 전략 3분 내 첫 제작/강화/전투 루프 도달, 진행 정체 0건, 무한 무역 아비트라지 0건, NaN/Inf 0건, 7일/90일 전략 간 골드 편차 `<1.5x`.

## 4. Xvfb OpenGL3 실렌더 시각 QA 및 성능 예산 측정

| 캡처 화면 / 뷰포트 | 해상도 | 활성 노드 수 (예산 `<1,500`) | 드로우콜 (예산 `<200`) | 시각 검수 결과 |
|---|---|---|---|---|
| `01_title_ko.png` (타이틀) | `540×960` | 217 | 100 | **PASS** (공식 한국어 로고, 핸드페인팅 배경, 터치 CTA) |
| `02_forge_craft_ko.png` (대장간 제작) | `540×960` | 217 | 92 | **PASS** (살아있는 대장간 캔버스, 이모지 0건) |
| `03_forge_enhance_ko.png` (강화/확률) | `540×960` | 145 | 68 | **PASS** (2×2 확률 투명성 그리드 + 소유 패시브 표시) |
| `04_adventure_arena_ko.png` (전투 아레나) | `540×960` | 194 | 76 | **PASS** (1x/2x/4x 배속, 한국어 전리품 표기) |
| `05_business_trademap_ko.png` (무역 지도) | `540×960` | 236 | 63 | **PASS** (고품질 양피지 지도 + 도시 시세 목록) |
| `06_territory_world_ko.png` (살아있는 영토) | `540×960` | 313 | 86 | **PASS** (아이소메트릭 건물, 순찰 영웅·상단 마차·깃발 셰이더) |
| `07_bag_codex_ko.png` (도감·소유 패시브) | `540×960` | 325 | 36 | **PASS** (영구 도감 vs 현재 보유 패시브 명확 분리) |
| `08_augment_modal_ko.png` (증강 3택 모달) | `540×960` | 351 | 62 | **PASS** (중앙 오버레이, 티어별 색상·아이콘·선택 CTA) |
| `09_forge_craft_en.png` (영어 전환 QA) | `540×960` | 397 | 96 | **PASS** (HUD·버튼·레시피·탭 100% 영어 전환, 한글 잔여 0건) |
| 다비율 스모크 (`9:16` / `20:9`) | `1080×1920`, `1080×2400` | 397 | 65 | **PASS** (5개 탭 순회 오류 0건) |

## 5. Android APK / AAB 4중 정적 검증 (`dist/build_verification.log`)

- **APK**: `dist/KingdomOfSteel-arm64-debug.apk` — **`106,087,944 bytes` (101.2 MB)** (`< 150 MB` 예산 PASS)
  - `aapt2 dump badging`: `package='com.kingdomofsteel.idleblacksmith'`, `versionCode='1'`, `versionName='1.0.0'`, `minSdkVersion='24'`, `targetSdkVersion='36'`, `native-code='arm64-v8a'`, `application-label-ko='강철의 왕국 : 대장장이 키우기'`, `application-label-en='Kingdom of Steel: Idle Blacksmith'` (아이콘 미지정 경고 0건)
  - `apksigner verify`: **PASS** (APK Signature Scheme v2, RSA 2048 로컬 디버그 키스토어)
  - `zipalign -c -P 16 4`: **PASS** (Android 15+ 16 KB ELF 페이지 정렬 준수)
  - 패키징 감사: `data/*.json` **18/18** + `assets/localization/*.{ko,en}.translation` **12/12** + 5종 `.gdshader` + 29종 `.gdc` 코어 스크립트 전수 포함 확인
- **AAB**: `dist/KingdomOfSteel-release-unsigned.aab` — **`52,614,818 bytes` (50.2 MB)**
  - `bundletool validate`: **PASS**
  - `bundletool dump manifest`: `package="com.kingdomofsteel.idleblacksmith"`, `minSdkVersion="24"`, `targetSdkVersion="36"`, `screenOrientation="1"` (세로 고정)
  - `bundletool build-apks --mode=universal`: **PASS** (`99 MB` 유니버설 APKS 생성 확인)

## 6. 검증 범위 및 정직한 한계 고지

- **물리 기기 성능 미실측**: 본 클라우드 개발 VM(Ubuntu 24.04 x86_64)에는 `/dev/kvm` 및 하드웨어 GPU(`/dev/dri`)가 제공되지 않아 Android 에뮬레이터 실행 및 **실제 Android 스마트폰 하드웨어에서의 실시간 FPS·RAM·발열·터치 레이턴시 실측은 수행하지 못했습니다**. 실제 Android 단말기에서 `dist/KingdomOfSteel-arm64-debug.apk`를 설치해 최종 실기기 확인이 필요합니다.
