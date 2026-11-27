# PROGRESS.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> 최종 갱신: 2026-11-27 (Phase 0–1 기준선 커밋 및 Phase 2 착수)

## 1. 현재 개발 단계

- **현재 단계**: Phase 0(환경 구성) 및 Phase 1(설계 문서) 완료 → **Phase 2(코어 엔진 기반·데이터·저장·경제 시스템) 진행 착수**
- **공식 명칭**: `강철의 왕국 : 대장장이 키우기` / `Kingdom of Steel: Idle Blacksmith` (`com.kingdomofsteel.idleblacksmith`)

## 2. 완료된 작업 (검증 완료)

- **Phase 0 개발 환경 및 프로젝트 골격**:
  - `scripts/setup-env.sh` 및 `/home/antigravity/env-setup.sh` 멱등성 2회 연속 실행 검증 통과
  - Godot `4.6.3-stable` + 동일 버전 Export Templates(35개 파일) 설치 완료
  - OpenJDK 17, Android SDK (`platforms;android-36`, `build-tools;36.1.0`, `cmdline-tools`), `bundletool 1.18.3` 설치 완료
  - Gradle GCS Maven Central 미러(`~/.gradle/init.d/maven-mirror.gradle`) 및 메모리 설정 구성 완료
  - 로컬 Android 디버그 키스토어(`~/.android/debug.keystore`, 저장소 외부) 및 Godot 4.6 Android Export 설정 구성 완료
  - 한국어 번들 폰트(SIL OFL 1.1) 확보: `assets/fonts/Pretendard-{Regular,SemiBold,Bold}.otf`, `GowunBatang-Bold.ttf` + 라이선스 원문
  - `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `tools/setup_android_template.sh`, `scenes/main/boot_smoke.*` 구성
  - 헤드리스 프로젝트 임포트/부팅 및 초기 스모크 ARM64 APK 빌드(`aapt2`, `apksigner`, `zipalign -c -P 16 4`) 1차 검증 통과
- **Phase 1 스튜디오 설계 문서**:
  - `PROJECT.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md`, `DEVELOPMENT_PLAN.md`, `TEST_INFRA.md` 작성 완료

## 3. 진행 중인 작업

- Phase 2: 6계층 비순환 순수 `RefCounted` 코어 엔진(Layer 0–2) 및 헤드리스 테스트 러너(`tests/run_tests.gd`) 구현

## 4. 남은 작업

- [ ] Phase 2: Layer 0(`GameEnums`, `BigNumber`, `DeterministicRNG`, `DomainEventBus`, `ModifierMath`, `Loc`), Layer 1(`CatalogRepository`, `DataIntegrityValidator`, `GameState`, `ModifierAggregator`), Layer 2(`EconomyEngine`, `EconomyLedger`, `InventoryEngine`, `CodexAndSetEngine`, `SaveManager`, `SaveSerializer`, `SaveMigrator`) 구현 및 유닛 테스트
- [ ] Phase 3: 대장간 시스템(`BlacksmithEngine`, `EnhancementCalculator`, `AutoEnhanceRunner`), 소유 패시브 21종, 세트/도감
- [ ] Phase 4: 모험가/길드/전투/던전(`GuildEngine`, `CombatSimulator`, `ExpeditionEngine`)
- [ ] Phase 5: 상단(`CaravanEngine`, `MarketSimulator`), 병원(`HospitalEngine`, `MedicalAccountingGuard`), 증강(`AugmentEngine`, `SynergyEvaluator`, `RuleHookRegistry`)
- [ ] Phase 6–7 & 10: 영토/왕국/제국(`TerritoryEngine`, `KingdomEngine`, `SpecializationScorer`), 11단계 성장, 세계 이벤트/퀘스트/연구/업적, 튜토리얼, 8명 자동화 관리자, 오프라인 시뮬레이터, `GameSession`
- [ ] Phase 9: 18개 JSON 카탈로그(§23 목표 수량 전수 달성) + 6개 한/영 로컬라이제이션 CSV + 6전략 9체크포인트 `BalanceSimulator` + `CONTENT_CATALOG.md`, `BALANCE_DESIGN.md`
- [ ] Phase 8: 40개 그래픽 카테고리 + 4 BGM + 16 SFX + 5 셰이더 + `validate_assets.py` + `ASSET_LICENSES.md` + 29개 모바일 세로 UI 화면 + 살아있는 아이소메트릭 세계/6단계 대장간 + Xvfb 다비율 스크린샷 검증
- [ ] Phase 11–12: 통합/E2E 4-Tier 테스트, 성능 프로파일링, `tools/build_android.sh`, GitHub Actions CI/CD(`.github/workflows/ci-android-build.yml`), 최종 ARM64 APK + Play용 무서명 AAB 빌드 및 4중 검증

## 5. 최근 테스트 결과

- `scripts/setup-env.sh` 2회 연속 멱등 실행: **PASS** (exit 0)
- `godot --headless --path . --import --quit` 및 부팅 스모크: **PASS** (exit 0)
- 스모크 ARM64 디버그 APK 빌드 및 `aapt2`/`apksigner`/`zipalign -c -P 16 4` 검증: **PASS** (앱 아이콘 미지정 경고 1건 — Phase 8 아트 파이프라인에서 해소 예정)
- 핵심 게임플레이/도메인 테스트: 미구현 (Phase 2부터 작성 및 실행)

## 6. 발견된 문제

- 현재 프로젝트 아이콘(`application/config/icon` 및 Adaptive Icon)이 미생성 상태여서 스모크 APK 빌드 시 경고 1건 출력됨 → Phase 8 아트 파이프라인에서 공식 앱 아이콘 및 적응형 아이콘 생성·연결 예정.
- 본 클라우드 VM에는 `/dev/kvm` 및 `/dev/dri`가 없어 안드로이드 에뮬레이터 실행 및 물리 기기 FPS/RAM 실측이 불가함 → 시각 검증은 `Xvfb :99` 소프트웨어 OpenGL3로 수행하고, 물리 기기 성능은 미측정으로 정직하게 기록함.

## 7. 다음 작업

1. Phase 0–1 기준선 및 문서를 `pashkite/game`의 `main` 브랜치에 최초 커밋 및 푸시
2. Phase 2(Layer 0–2 순수 `RefCounted` 코어 엔진 + `tests/run_tests.gd` + 유닛 테스트) 구현, 실행 검증 및 커밋/푸시

## 8. 필요한 기술적 의사결정

- 모든 핵심 의사결정(Godot 4.6.3-stable, `gl_compatibility`, `CPUParticles2D` 전용, 6계층 비순환 `RefCounted`, Gradle GCS Maven 미러, `BigNumber` 지수/가수 표현, `Pretendard`+`GowunBatang` OFL 번들 폰트)은 `PROJECT.md` 및 `TECHNICAL_DESIGN.md`에 확정됨.
