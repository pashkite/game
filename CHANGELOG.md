# CHANGELOG.md — 강철의 왕국 : 대장장이 키우기

## [1.0.0] - 2026-11-27

### Added
- **순수 `RefCounted` 6계층 비순환 코어 엔진 (`core/`, 29개 스크립트)**:
  - Layer 0: `GameEnums`, `BigNumber`(`1e600+` 정밀 연산/가드/KO·EN 포맷), `DeterministicRNG`, `DomainEventBus`, `ModifierMath`, `Loc`(CSV + Android APK 컴파일 `.translation` O(1) 네이티브 폴백)
  - Layer 1: `CatalogRepository`, `DataIntegrityValidator`, `GameState`, `ModifierAggregator`(동일 아이템 최고 1개 소유 패시브, `%p`/곱연산 상대감소, 상한 캡, 영구 도감 분리)
  - Layer 2: `EconomyLedger`, `EconomyEngine`, `InventoryEngine`(초과 보관함, 자동 분해/판매, 소유 패시브 오판매 가드), `CodexAndSetEngine`, `SaveSerializer`(정규화 SHA-256), `SaveMigrator`, `SaveManager`(3슬롯, 자동 백업·복구, 내보내기/가져오기, 초기화)
  - Layer 3 (형제 도메인 간 직접 참조 0건): `blacksmith/`, `adventurer/`, `caravan/`, `hospital/`(외부 수익 0원 내부 회계 가드), `augment/`(162 증강 + 24 시너지 + 14+ 규칙 훅), `territory/`(56 건물, 5대 국가 특화, 국보, 선택적 가문 계승)
  - Layer 4: `StageProgressionEngine`(11단계 가산 성장), `WorldAndQuestEngine`, `TutorialEngine`, `AutomationDirector`(8명 관리자), `OfflineSimulator`(48슬라이스, `<100ms`, `claim_nonce`), `GameSession`
- **풀 스케일 데이터 카탈로그 & 로컬라이제이션**:
  - `data/*.json` 18종 카탈로그 (§23 목표 전수 초과 달성: 장비 320, 소유 패시브 88, 재료 110, 레시피 332, 세트 27, 증강 162, 시너지 24, 직업 22, 특성 64, 몬스터 84, 보스 24, 던전 32, 지역 22, 교역도시 22, 건물 56, 연구 108, 업적 108, 퀘스트 160, 세계 이벤트 54, 단계 11)
  - `assets/localization/*.csv` 6종 + 컴파일 `.{ko,en}.translation` 12종 (2,941 KO/EN 키 100% 패리티)
- **아트·오디오·셰이더·네이티브 모바일 세로 UI**:
  - 648개 PNG(8종 핸드페인팅 히어로 일러스트 및 적응형 아이콘 포함, 165종 전설+/소유 패시브 고유 SHA-256 해시), 4종 루핑 OGG BGM, 16종 WAV SFX, 5종 `gl_compatibility` 셰이더
  - `runtime/` 4종 Autoload, `scenes/main/main_shell.tscn` 5탭 모바일 세로 UI, 살아있는 대장간/영토/전투 캔버스, `DisplayServer.get_display_safe_area()` 대응, 접근성(연출 줄이기/절전 30 FPS)
- **자동 검증·시각 QA·Android APK/AAB 빌드·GitHub Actions CI/CD**:
  - `validate_assets.py`, `run_data_validator.gd`, `run_tests.gd`(538/538 단언), `run_balance_sim.gd`(6전략 × 9체크포인트), `run_e2e.gd`(31/31 단언), `tests/ui/capture_screens.gd`(9화면 + 3종 화면비 Xvfb 실렌더 QA)
  - `tools/build_android.sh`, `.github/workflows/ci-android-build.yml`, 최종 ARM64 디버그 APK(`101.2 MB`) & Google Play용 무서명 AAB(`50.2 MB`) 4중 검증 완료
  - 추가 스튜디오 문서: `ASSET_LICENSES.md`, `CONTENT_CATALOG.md`, `BALANCE_DESIGN.md`, `docs/STORE_DESCRIPTION.md`

## [0.1.0-alpha] - 2026-11-27

### Added
- Phase 0: 멱등 개발 환경 자동화 스크립트(`scripts/setup-env.sh`), Godot `4.6.3-stable` 프로젝트 설정(`project.godot`, `export_presets.cfg`, `default_bus_layout.tres`), Android Gradle 템플릿 설치 스크립트(`tools/setup_android_template.sh`), 부트 스모크 씬(`scenes/main/boot_smoke.tscn`), SIL OFL 1.1 한국어 폰트(`Pretendard`, `GowunBatang-Bold`) 번들링.
- Phase 1: 스튜디오 설계 문서 기준선(`PROJECT.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md`, `DEVELOPMENT_PLAN.md`, `TEST_INFRA.md`, `README.md`, `PROGRESS.md`, `BUILD_GUIDE.md`, `TEST_REPORT.md`).
