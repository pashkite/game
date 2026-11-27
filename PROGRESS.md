# PROGRESS.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> 최종 갱신: 2026-11-27 (v1.0.0 전체 구현·검증·Android APK/AAB 빌드 및 CI/CD 완료)

## 1. 현재 개발 단계

- **현재 단계**: **Phase 0–12 전체 완료 (`v1.0.0` Release Candidate 빌드 및 4중 Android 검증 완료)**
- **공식 명칭**: `강철의 왕국 : 대장장이 키우기` / `Kingdom of Steel: Idle Blacksmith` (`com.kingdomofsteel.idleblacksmith`)
- **엔진 / 플랫폼**: Godot `4.6.3-stable` (GDScript, `gl_compatibility` OpenGL ES 3.0, `CPUParticles2D` 전용) · Android ARM64 (`arm64-v8a`, `minSdk 24`, `targetSdk 36`, 16 KB ELF 페이지 정렬)

## 2. 완료된 작업 (검증 완료)

- **Phase 0 개발 환경 및 자동화**:
  - `scripts/setup-env.sh` 및 `/home/antigravity/env-setup.sh` 멱등성 2회 연속 실행 통과
  - Godot `4.6.3-stable`, 동일 버전 Export Templates(35개), OpenJDK 17, Android SDK (`android-36`, `build-tools;36.1.0`, `cmdline-tools`), `bundletool 1.18.3`, Gradle GCS Maven 미러, 로컬 디버그 키스토어(저장소 외부), SIL OFL 1.1 한국어 폰트(`Pretendard`, `GowunBatang-Bold`) 구성 완료
- **Phase 1 스튜디오 설계 문서 (12종 완비)**:
  - `PROJECT.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md`, `DEVELOPMENT_PLAN.md`, `TEST_INFRA.md`, `CONTENT_CATALOG.md`, `BALANCE_DESIGN.md`, `ASSET_LICENSES.md`, `BUILD_GUIDE.md`, `TEST_REPORT.md`, `CHANGELOG.md`, `docs/STORE_DESCRIPTION.md`
- **Phase 2–7 & 10 순수 `RefCounted` 6계층 비순환 코어 시뮬레이션 (`core/`, 29개 스크립트)**:
  - Layer 0 (`core/foundation/`): `GameEnums`, `BigNumber`(`1e600+` 정밀 연산 및 NaN/Inf/0-나눗셈 가드, 한/영 축약 포맷), `DeterministicRNG`, `DomainEventBus`, `ModifierMath`, `Loc`(개발용 CSV + Android APK/AAB 컴파일 `.translation` O(1) 네이티브 폴백)
  - Layer 1 (`core/data/`, `core/state/`): `CatalogRepository`, `DataIntegrityValidator`, `GameState`, `ModifierAggregator`(소유 패시브 동일 아이템 최고 1개만 발동, `%p` vs 곱연산 상대감소, 상한 캡, 도감 영구 효과 분리)
  - Layer 2 (`core/economy/`, `core/inventory/`, `core/persistence/`): `EconomyLedger`, `EconomyEngine`, `InventoryEngine`(초과 보관함, 자동 분해/판매, 소유 패시브 오판매 확인 가드), `CodexAndSetEngine`(영구 도감 vs 보유/장착 27세트 분리), `SaveSerializer`(정규화 SHA-256 체크섬), `SaveMigrator`, `SaveManager`(3슬롯, 자동 백업·복구, Base64 내보내기/가져오기, 안전 초기화)
  - Layer 3 (`core/domains/*/` — 형제 도메인 간 직접 참조 0건 검증):
    - `blacksmith/`: `EnhancementCalculator`, `AutoEnhanceRunner`(5종 중단 조건), `BlacksmithEngine`(제작·일반/안전/위험/자동 강화·재련·각성·초월·분해·특별주문·6단계 시설 진화)
    - `adventurer/`: `CombatSimulator`(1x/2x/4x 배속, 부상/질병/피로 상태이상), `ExpeditionEngine`, `GuildEngine`(22개 직업, 64개 특성, 32개 던전, 84종 몬스터, 24종 보스)
    - `caravan/`: `MarketSimulator`(변동 시세 클램핑, 아비트라지 방지), `CaravanEngine`(22개 교역도시, 4티어 수송, 지점, 경매·왕실 납품, 자동 무역)
    - `hospital/`: `MedicalAccountingGuard`(외부 수익 0원 엄격 내부 회계 가드), `HospitalEngine`(15종 의료 경영 기능, 부상·질병·피로 치료)
    - `augment/`: `SynergyEvaluator`(24종 시너지), `RuleHookRegistry`(14종+ 규칙 변형 훅), `AugmentEngine`(6개 분야 × 4티어 162종 증강 3택 1)
    - `territory/`: `SpecializationScorer`(5대 국가 특화 자동 평가), `KingdomEngine`(국보 지정, 세율/법령/외교, 선택적 가문 계승), `TerritoryAndRealmEngine`(56종 건물, 11단계 가산 성장)
  - Layer 4 (`core/meta/`): `StageProgressionEngine`, `WorldAndQuestEngine`(160 퀘스트, 108 업적, 108 연구 DAG, 54 세계 이벤트), `TutorialEngine`(스킵 가능 7단계 가이드), `AutomationDirector`(8명 자동화 관리자), `OfflineSimulator`(타임스탬프 델타 48매크로 슬라이스, `<100ms`, `claim_nonce` 중복 수령 차단), `GameSession`(weakref 이벤트 연결 + `dispose()` 누수 0건)
- **Phase 9 풀 스케일 콘텐츠 카탈로그 & 한/영 로컬라이제이션**:
  - `data/*.json` 18종 카탈로그 (§23 목표 전수 초과 달성: 장비 320, 소유 패시브 88, 재료 110, 레시피 332, 세트 27, 증강 162, 시너지 24, 직업 22, 특성 64, 몬스터 84, 보스 24, 던전 32, 지역 22, 교역도시 22, 건물 56, 연구 108, 업적 108, 퀘스트 160, 세계 이벤트 54, 성장 단계 11)
  - `assets/localization/*.csv` 6종 + 컴파일 `.{ko,en}.translation` 12종 (**2,941 KO / 2,941 EN 키 100% 패리티**)
- **Phase 8A/8B 아트·오디오·셰이더·모바일 세로 UI & 살아있는 세계**:
  - 648개 PNG 리소스(8종 핸드페인팅 히어로 일러스트 포함: 타이틀/스플래시/적응형 앱 아이콘/6단계 대장간/영토 계곡/전투 아레나/무역·왕국 지도, 전설+/소유 패시브 165종 고유 SHA-256 해시), 4종 루핑 `.ogg` BGM, 16종 모노 `.wav` SFX, 5종 `gl_compatibility` 셰이더
  - `runtime/` 4종 Autoload(`SettingsManager`, `AssetRegistry`, `AudioManager`, `GameApp`) 및 `scenes/main/main_shell.tscn` 5탭 세로형 모바일 UI, 살아있는 대장간/영토/전투 캔버스, `DisplayServer.get_display_safe_area()` 대응, 접근성(연출 줄이기/절전 30 FPS) 및 한/영 실시간 전환
- **Phase 11–12 자동 검증·시각 QA·Android APK/AAB 빌드·GitHub Actions CI/CD**:
  - 6대 자동 검증 게이트 전부 PASS + Xvfb OpenGL3 실렌더 9화면 시각 QA 및 3종 세로 화면비(`540×960`, `1080×1920`, `1080×2400`) 검증 PASS
  - `tools/build_android.sh`를 통한 최종 ARM64 디버그 APK(`101.2 MB`) + Google Play용 무서명 AAB(`50.2 MB`) 생성 및 4중 정적 검증(`aapt2`, `apksigner`, `zipalign -c -P 16 4`, `bundletool` + 패키징 JSON 18/18 & Translation 12/12 감사) PASS
  - `.github/workflows/ci-android-build.yml` 구성 완료(자동 테스트, 데이터/에셋 검증, APK/AAB 빌드, 아티팩트 업로드, `v*` 태그 및 수동 프리릴리즈 배포)

## 3. 진행 중인 작업

- 없음 (`v1.0.0` 범위 완료 및 `pashkite/game` 저장소 커밋/푸시 진행 완료).

## 4. 남은 작업 (추후 v1.1+ 확장 및 실기기 검증 항목)

- [ ] **실제 Android 물리 스마트폰 실측 QA**: 실제 ARM64 스마트폰에 `dist/KingdomOfSteel-arm64-debug.apk` 설치 후 실기기 FPS, 메모리(RAM), 배터리 소모, 터치 조작감, 60분 장시간 플레이 검증 수행 (클라우드 VM에 `/dev/kvm`, `/dev/dri` 미존재로 본 세션에서는 미수행)
- [ ] **Google Play 공식 업로드 서명**: 배포 승인 시 사용자 보유 공식 업로드 키스토어로 `dist/KingdomOfSteel-release-unsigned.aab` 외부 서명
- [ ] **v1.1+ post-launch 확장 후보**: 신규 지역·심연 던전 확장팩, 다크/고대비 추가 테마, 사용자 클라우드 백업(선택적), iOS Export 프리셋 확장

## 5. 최근 테스트 결과

- `python3 tools/asset_pipeline/validate_assets.py`: **PASS** (648 PNG, 165 고유 전설+/소유 패시브 해시, 적응형 아이콘 안전영역/불투명도, 오디오 20종, 0 errors)
- `godot --headless --path . --script res://tests/validators/run_data_validator.gd -- --check-assets`: **PASS** (18 카탈로그, 2,941 KO/EN 키 100% 일치, 0 errors)
- `godot --headless --path . --script res://tests/run_tests.gd`: **PASS** (3 suites, 13 tests, **538/538 assertions**, 0 leaks — Android 컴파일 `.translation` 로드 테스트 포함)
- `godot --headless --path . --script res://tests/sim/run_balance_sim.gd`: **PASS** (6전략 × 9체크포인트, 진행 정체 0건, 아비트라지 0건, NaN/Inf 0건, 7d/90d 격차 `<1.5x`)
- `godot --headless --path . --script res://tests/e2e/run_e2e.gd`: **PASS** (**31/31 assertions**, Stage 1→11, 5대 예외 복구, 국보·가문 계승, 0 leaks)
- Xvfb OpenGL3 실렌더 캡처(`docs/screenshots/01..09.png`) 및 다비율 스모크(`540×960`, `1080×1920`, `1080×2400`): **PASS** (노드 `145–397` / 예산 `<1500`, 드로우콜 `36–100` / 예산 `<200`)
- `bash tools/build_android.sh`: **PASS** (`APK 101.2 MB`, `AAB 50.2 MB`, `aapt2`/`apksigner v2`/`zipalign -c -P 16 4`/`bundletool validate`/`build-apks --mode=universal`/`JSON 18 + Translation 12` 전부 PASS)

## 6. 발견된 문제 및 해결 내역

- **해결 완료 — Android APK 내 `.csv` 스트리핑 문제**: Godot 4 Export가 `.csv`를 컴파일 `.{ko,en}.translation`(`OptimizedTranslation`)으로 대체함에 따라, `core/foundation/loc.gd`에 O(1) `Translation.get_message()` 폴백 로더를 구현하고 단위 테스트(`test_07`) 및 APK 내부 12/12 `.translation` 감사로 검증 완료.
- **해결 완료 — `GameModals` 풀스크린 앵커 축소 문제**: `_ready()` 내부에서 `set_anchors_preset()` 호출 시 오프셋이 축소되던 문제를 `set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)`로 수정하고 `08_augment_modal_ko.png` 시각 재검증 완료.
- **환경 제약(정직 기록)**: 본 클라우드 VM은 `/dev/kvm` 및 GPU 하드웨어(`/dev/dri`)가 없어 Android 에뮬레이터 실행 및 물리 기기 FPS/RAM 실측은 미수행 상태입니다.

## 7. 다음 작업

1. GitHub Actions 워크플로(`.github/workflows/ci-android-build.yml`) 실행 결과를 확인하고 생성된 Android APK/AAB 아티팩트를 스마트폰에 설치하여 실기기 플레이 테스트를 진행합니다.
2. 실기기 테스트 피드백을 반영해 필요 시 `v1.0.1` 밸런스/UI 미세 조정 후 Git 태그(`v1.0.0`)로 프리릴리즈를 생성합니다.

## 8. 필요한 기술적 의사결정

- Google Play 공식 배포 및 릴리즈 업로드 키스토어 발급은 사용자 동의 및 서명 키 관리가 필요하므로 자동 실행하지 않고 무서명 AAB(`dist/KingdomOfSteel-release-unsigned.aab`) 상태로 제공합니다.
