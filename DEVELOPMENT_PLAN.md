# DEVELOPMENT_PLAN.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

- **공식 한국어 제목 (Primary)**: `강철의 왕국 : 대장장이 키우기`
- **공식 영어 제목 (Secondary)**: `Kingdom of Steel: Idle Blacksmith`
- **Android 패키지 ID**: `com.kingdomofsteel.idleblacksmith`
- **엔진 / 렌더러 / 파티클 기준선**: Godot `4.6.3-stable` + GDScript (`4.5.2-stable` 검증 폴백), `gl_compatibility` (OpenGL ES 3.0), `CPUParticles2D` 전용 (`GPUParticles2D` 사용 금지)
- **타깃 플랫폼**: Android 네이티브 ARM64 (`arm64-v8a`, `minSdk 24`, `compileSdk 36`, `targetSdk 36`, 16 KB ELF 페이지 정렬), 세로형 `1080×1920` (추후 iOS 확장 가능)
- **상위 기준 문서**: [PROJECT.md](./PROJECT.md), [GAME_DESIGN.md](./GAME_DESIGN.md), [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md), [ART_DIRECTION.md](./ART_DIRECTION.md)
- **문서 상태**: Phase 1 (M1b) 초기 스튜디오 개발 계획서 (v1.0 — 2026-11-27)

---

## 1. 프로젝트 실행 전략 및 핵심 원칙

### 1.1 스튜디오 실행 목표
**강철의 왕국 : 대장장이 키우기** (*Kingdom of Steel: Idle Blacksmith*)는 작은 대장간에서 출발해 장비 제작·강화, 소유 패시브 수집, 모험가 길드, 상단 무역, 의료 병원 경영, 증강 빌드, 마을·도시·영지·왕국·제국·초월 시대 건설까지 유기적으로 확장되는 싱글 플레이 오프라인 우선 모바일 판타지 방치형 경영 RPG다. 본 계획서는 단편적인 기술 시연이나 프로토타입이 아닌, 실제 안드로이드 스마트폰에 설치해 장기간 플레이할 수 있는 상용 수준의 완제품을 A부터 Z까지 완성하기 위한 전체 공정·역할·품질 게이트를 정의한다.

### 1.2 매 단계 실행 가능 유지 불변식 (Runnable-at-Every-Phase Invariant)
- **매 Phase 및 마일스톤 종료 시 실행 가능 상태 보장**: 모든 Phase(`Phase 0`~`Phase 12`)와 마일스톤(`M1`~`M7`)은 종료 시점에 저장소가 클린하게 부팅되고, 해당 시점까지의 자동화 헤드리스 테스트가 `0` 오류로 통과하는 실행 가능 상태를 유지한다.
- **무음 오류 금지(Silent-Exit-0 차단)**: Godot `--headless` 실행기가 `ERROR:` 또는 `SCRIPT ERROR:`를 출력하고도 종료 코드 `0`을 반환할 수 있는 특성을 고려해, 모든 테스트 게이트는 (1) 비정상 종료 코드, (2) `ERROR:`/`SCRIPT ERROR:` 로그 출력, (3) 단언 실패, (4) 실행된 테스트 수 `0` 중 하나라도 발생하면 즉시 실패 처리한다.
- **공식 브랜딩 무결성**: 모든 코드, 설정, CSV 로컬라이제이션, 로고, Android 메타데이터 및 스튜디오 문서 전반에 공식 한·영 제목(`강철의 왕국 : 대장장이 키우기` / `Kingdom of Steel: Idle Blacksmith`)과 패키지 ID(`com.kingdomofsteel.idleblacksmith`)만 사용하며, 구 가제(legacy draft working titles)는 어떤 형태로도 잔존시키지 않는다.

### 1.3 프로토타입 중단 금지 및 정직성 원칙
- **프로토타입 종료 금지**: 기본 대장간 루프나 핵심 수직 슬라이스 완성 시점에서 작업을 멈추지 않고, 17개 대규모 콘텐츠 목표, 40개 그래픽 카테고리, 4종 BGM 및 12종 SFX, 29개 모바일 UI 화면, 살아있는 아이소메트릭 세계, 6전략 9체크포인트 밸런스 검증, 성능 최적화, Android ARM64 APK/AAB 빌드 및 최종 품질 검수까지 전 과정을 완료한다.
- **엄격한 정직성 원칙**:
  - 구현하지 않은 기능을 구현 완료로 보고하지 않는다.
  - 실행하지 않은 테스트를 검증 완료로 보고하지 않는다.
  - 현재 개발 호스트에 `/dev/kvm`, `/dev/dri` 및 연결된 물리 안드로이드 기기가 없으므로, CI/Linux 헤드리스 시뮬레이션·`Xvfb :99`(`llvmpipe`) 스크린샷·정적 APK/AAB 검증 결과와 **실제 물리 안드로이드 기기에서 미측정된 FPS/RAM/발열 지표**를 항상 투명하게 구분 보고한다.
- **무료·오프라인·무과금(v1) 원칙**: 유료 API·유료 에셋·유료 서버·구독을 요구하지 않으며, v1에는 광고와 인앱 결제(IAP)를 포함하지 않는다. 배포용 서명 키스토어 시크릿은 임의 생성하거나 저장소에 커밋하지 않는다.

---

## 2. 전체 13단계(Phase 0–12) → 마일스톤(M1–M7 + E2E) 매핑 및 의존성

`PROJECT.md`에 확정된 41개 마스터 기능 인벤토리는 누락 없이 아래 7개 구현 마일스톤(`M1`~`M7`)과 독립 블랙박스 `E2E Track`에 100% 배정되며, 원 요구사항의 13개 개발 단계(`Phase 0`~`Phase 12`)를 순차·병렬 혼합 공정으로 연결한다.

> **공정 재배치 근거(Phase 10 선행 검증 및 Phase 8/9 병렬화)**:
> `Phase 10(자동화 및 오프라인 성장)`의 순수 시뮬레이션 로직(`AutomationDirector`, `OfflineSimulator`, `GameSession`)을 `M4`에서 조기 통합함으로써, `M5a(Phase 9 밸런스 시뮬레이션)`와 `M5c(Phase 8 UI/UX)`가 가짜 목업이 아닌 실제 통합 `GameSession` 위에서 직접 검증되도록 설계했다. 이후 `M6(Phase 11)`와 `M7(Phase 12)`에서 전체 UI·저장·APK 패키지와 결합된 최종 오프라인/자동화 종단 검증을 재수행한다.

| 원 단계 | 단계명 | 마일스톤 / 서브 마일스톤 | 선행 의존성 | 핵심 산출물 및 종료 게이트 |
|---|---|---|---|---|
| **Phase 0** | 개발 환경 조사 및 구축 | **M1 → M1a** *(M1b·E2E와 병렬)* | 없음 | Godot `4.6.3-stable` + Export Templates, OpenJDK 17(`/usr/lib/jvm/java-17-openjdk-amd64`), Android `build-tools;36.1.0`, `bundletool 1.18.3`, `~/.gradle/init.d/maven-mirror.gradle`(Google GCS Maven 미러), `~/.gradle/gradle.properties`, `~/.config/godot/editor_settings-4.6.tres`, 아트/오디오 CLI·Python 도구, OFL 한글 폰트 4종(`PretendardStd` 3종 + `GowunBatang-Bold`), `.gitignore`, `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `tools/setup_android_template.sh`, Xvfb `opengl3` 세로 스크린샷 및 검증된 스모크 APK/AAB 게이트 |
| **Phase 1** | 상세 기획, 아트 스타일 가이드, 기술 설계 | **M1 → M1b** *(M1a·E2E와 병렬)* | 없음 | 초기 스튜디오 핵심 설계 문서 6종: [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md), [GAME_DESIGN.md](./GAME_DESIGN.md), [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md), [ART_DIRECTION.md](./ART_DIRECTION.md), [PROGRESS.md](./PROGRESS.md)(8개 필수 섹션), [CHANGELOG.md](./CHANGELOG.md). 구 가제 0건, 교차 수치·인터페이스 100% 정합, 깨진 링크 0건 게이트 |
| **Phase 2** | 게임 엔진 기반, 데이터 구조, 저장, 경제 시스템 | **M1 → M1c** | **M1a** | `core/` Layer 0–2 순수 `RefCounted` 핵심 엔진(`foundation/`, `data/`, `state/`, `economy/`, `inventory/inventory_engine.gd`, `persistence/`), `tests/run_tests.gd` 및 `tests/unit/test_m1_*.gd` 전체 통과, `core/` 내 `Node`/`SceneTree`/`Autoload` 참조 0건 AST 검증 게이트 |
| **Phase 3** | 대장간, 제작, 강화, 소유 패시브, 인벤토리 | **M2** *(M3a–d와 병렬)* | **M1** | `core/domains/blacksmith/*`, `core/inventory/codex_set_engine.gd`: 9개 아이템군(36개 세부 타입), 7+ 희귀도, 대장간 20개 기능, 4결과 확률 정규화(`sum==1.0`), 5종 자동강화 중단, 21종 소유 패시브 + 동일 아이템 최고값 1개 적용 + 처분 즉시 제거/경고 가드, 착용/소유 세트(`신의 대장장이 세트` 포함), 도감 영구 보상 분리, 전설+ 이력. 테스트 도메인 #1–9, #13–15 통과 |
| **Phase 4** | 모험가, 전투, 던전, 길드 | **M3 → M3a** *(M2·M3b–d와 병렬)* | **M1** | `core/domains/adventurer/*`: 15개 모험가 속성, 20+ 직업, 60+ 특성, 다중 파티, 10종 활동, 시각 타임라인(1x/2x/4x)+요약 겸용 결정론적 자동 전투, 병원 연계 5종 상태 이상, 4종 베테랑 보직, 안전 일반 탐험 vs 확인 기반 고위험 원정. 테스트 도메인 #16–19 통과 |
| **Phase 5** | 상단, 병원, 증강 | **M3 → M3b, M3c, M3d** *(3개 병렬 서브트랙)* | **M1** | **M3b(`caravan/`)**: 상단 14개 기능, 4단계 운송 수단, `[0.60x, 1.85x]` 정상 / `[0.50x, 2.50x]` 극한 클램프 시장 시뮬레이션, 5종 세계 이벤트 연동, 자동화. **M3c(`hospital/`)**: 병원 15개 기능, 4대 거시 버프, 자동화, `MedicalAccountingGuard` 내부 환자 외부 수익 `0` 불변식. **M3d(`augment/`)**: 6개 독립 도메인 트랙, 3지선다 중복 방지, 4등급, 규칙 변경 증강 14종+ 및 시너지, 소프트락 방지. 테스트 도메인 #10–12, #20–21 통과 |
| **Phase 6** | 마을, 도시, 영지 | **M4 (Part A — 영토)** | **M1** *(통합: M2, M3)* | `core/domains/territory/territory_engine.gd`: 마을(12) + 도시(8) + 영지(9) = 29개 하위 기능, 50+ 건축물 시각 진화 메타데이터, 식량/인구/세금/치안/만족도/귀족 세력 관계 연동. 테스트 도메인 #23–24 통과 |
| **Phase 7** | 국가, 제국, 후반 콘텐츠 | **M4 (Part B — 국가·메타)** | **M1, M2, M3** | `kingdom_engine.gd`, `specialization_scorer.gd`, `stage_progression_engine.gd`, `world_quest_engine.gd`: 왕국(13, 국보 지정 포함) + 제국/초월(7) = 20개 하위 기능(영토 총 49개 완성), 5종 자연 형성 국가 특화, 11단계 가산 성장 사다리, 12대 세계관 및 15종 메타 콘텐츠(선택적 가문 계승 포함). 테스트 도메인 #22, #25 통과 |
| **Phase 10** | 자동화 및 오프라인 성장 검증 | **M4 (Part C — 방치·세션 통합)** | **M1, M2, M3** | `tutorial_engine.gd`(7단계 건너뛰기 가능 무중단 튜토리얼), `automation_director.gd`(8명 고용 가능 관리자 + 즉시 중단 스위치), `offline_simulator.gd`(기본 8시간~최대 72시간 확장, 9종 오프라인 활동, `<100ms` 매크로 스텝, 시계 역행/변조 클램프, 원자적 `claim_nonce`), 통합 퍼사드 `game_session.gd`(17개 공개 도메인 프로퍼티). 테스트 도메인 #26–29 통과 |
| **Phase 9** | 콘텐츠 확장 및 밸런스 조정 | **M5 → M5a** *(M5b·M5c와 병렬)* | **M4** | 18개 `data/*.json` 카탈로그를 17개 콘텐츠 최소 목표 수량 이상으로 확장(무의미한 숫자 복제 금지), 6개 `assets/localization/*.csv` 한·영 100% 패리티 및 `{placeholder}` 일치, `DataIntegrityValidator` 엄격 모드 통과, 6전략 × 9체크포인트 `BalanceSimulator` 실행으로 10대 경제 불변식 검증 및 `BALANCE_DESIGN.md`·`CONTENT_CATALOG.md` 생성 |
| **Phase 8** | 전체 그래픽 리소스, UI/UX, 애니메이션, 사운드 완성 | **M5 → M5b, M5c** *(M5a와 병렬)* | **M4** | **M5b(아트/오디오/셰이더)**: `tools/asset_pipeline/`, 40개 그래픽 카테고리 전량 제작(고유/소유 패시브/전설+ 개별 SHA-256 아이콘, 적응형 앱 아이콘 `66/108` 안전 영역, 임시 사각형/이모지 0건), 4종 `.ogg` BGM + 12+종 `.wav` SFX, `gl_compatibility` 셰이더 5종, `validate_assets.py` 통과, `ASSET_LICENSES.md` 작성. **M5c(UI/세계/연출)**: `runtime/` 오토로드 브리지, `SafeAreaRoot` + 5탭 하단 메뉴 + 29개 화면 + 5개 모달(안티 대시보드 준수, `>=48dp` 터치 영역, 색약 안전 4채널 코딩, 강화 투명성 패널), 6단계 대장간 및 12종 살아있는 세계 애니메이션, 11종 게임플레이 애니메이션(`CPUParticles2D` 전용, `reduced_vfx` 지원), Xvfb `720×1280`·`1080×1920`·`1080×2400` 한/영 스크린샷 QA(테스트 도메인 #31 통과) |
| **Phase 11** | 통합 테스트 및 성능 최적화 | **M6 (Part A — 최적화·통합)** | **M5** | 성능 최적화 12대 축 적용(ETC2/ASTC 클린 `--import`, 텍스처 아틀라스, 지연 스레드 로딩, 가상화 인벤토리/도감 그리드, `<=10 Hz` 더티 플래그 UI, 백그라운드 정지, 3단계 그래픽 품질, 절전 모드, 30/60 FPS 제한), CI 프로파일링 예산 검증(`<200` 드로우 콜, `<1,500` 활성 노드, `<100ms` 오프라인 계산, `<150 MB` APK/AAB), 31개 테스트 도메인 + 5개 예외 클래스 전체 통합 회귀 통과 |
| **Phase 12** | 안드로이드 빌드 및 최종 품질 검수 | **M6 (Part B — 문서·빌드)** → **M7 (최종 검수)** | **M5** → **M6** → **M7** *(E2E `TEST_READY.md` 대기)* | **M6**: 12종 프로젝트 문서 최종 완성(`README.md`, `TEST_REPORT.md`, `BUILD_GUIDE.md` 등), `docs/STORE_DESCRIPTION.md`, 실렌더링 `docs/screenshots/*`, `tools/build_android.sh`로 `dist/KingdomOfSteel-arm64-debug.apk` 및 `dist/KingdomOfSteel-release-unsigned.aab` 빌드 및 `aapt2`/`apksigner`/`zipalign -P 16`/`bundletool` 검증. **M7**: 독립 E2E 스위트 Tiers 1→2→3→4 순차 100% 통과 → Tier 5 화이트박스 적대적 하드닝 루프(결함 0건까지 반복) → 전체 프로젝트 포렌식 감사 및 16개 완료 기준 최종 판정 |
| **전 단계 병렬** | 독립 블랙박스 E2E 테스트 트랙 | **E2E Track** | M1과 병렬 착수 *(Godot 실행은 M1a 이후)* | 요구사항 기반 독립 4계층 E2E 스위트(`TEST_INFRA.md`, `tests/e2e/run_e2e.gd`, `tests/e2e/tier1..4`, `TEST_READY.md`): 31개 테스트 도메인, 5개 예외 클래스, 대장간→왕국 전체 여정, 에셋/로컬라이제이션/화면 배치/APK·AAB 검증을 구현 코드 내부에 의존하지 않는 Opaque-Box 관점으로 검증 |

### 2.1 마일스톤 의존성 그래프

```text
Wave 1: [ M1a (Phase 0: 툴체인/스캐폴드) ] ∥ [ M1b (Phase 1: 초기 설계 문서 6종) ] ∥ [ E2E Track (독립 테스트 인프라) ]
                        │                                                                         │
                        ▼                                                                         │
Wave 2: [ M1c (Phase 2: Layer 0-2 순수 RefCounted 핵심 엔진 + 테스트 러너) ]                        │
                        │                                                                         │
                        ├──────────┬──────────┬──────────┬──────────┐                             │
                        ▼          ▼          ▼          ▼          ▼                             │
Wave 3:              [ M2 ]    [ M3a ]    [ M3b ]    [ M3c ]    [ M3d ]                           │
                   (대장간/패시브)(모험가/전투)  (상단)     (병원)     (증강)                           │
                        └──────────┴──────────┴──────────┴──────────┘                             │
                                              │                                                   │
                                              ▼                                                   │
Wave 4: [ M4 (Phases 6, 7, 10: 마을→제국/초월, 11단계, 세계관/메타, 튜토리얼, 8관리자, 오프라인, GameSession) ]
                                              │                                                   │
                              ┌───────────────┼───────────────┐                                   │
                              ▼               ▼               ▼                                   │
Wave 5:                    [ M5a ]         [ M5b ]         [ M5c ]                                │
                        (17카탈로그/밸런스)  (40아트/16음향)  (29UI/세계/Xvfb)                        │
                              └───────────────┼───────────────┘                                   │
                                              ▼                                                   │
Wave 6: [ M6 (Phases 11-12 패키징: §26 최적화, 12종 문서, 최종 ARM64 APK + 무서명 Play AAB) ]       │
                                              │                                                   │
                                              └───────────────────────────┬───────────────────────┘
                                                                          ▼ (TEST_READY.md 합류)
Wave 7: [ M7 (최종 검수: Tiers 1-4 E2E 100% 통과 → Tier 5 적대적 하드닝 → 포렌식 감사 & §31 16개 완료 기준) ]
```

---

## 3. 스튜디오 개발팀 22개 역할 매핑

원 요구사항의 22개 전문 스튜디오 역할을 단계·마일스톤·구체적 책임 산출물 단위로 명확히 배정하며, 아트 스타일·코드 구조·데이터 규격·경제 시스템의 단일 통일성을 유지한다.

| # | 스튜디오 역할 | 주요 참여 단계 | 담당 마일스톤 | 구체적 책임 범위 및 핵심 산출물 |
|---|---|---|---|---|
| 1 | **게임 디렉터** | Phase 1, 8, 9, 12 | M1b, M5, M6, M7 | 게임 정체성 및 4대 핵심 필러 총괄, [GAME_DESIGN.md](./GAME_DESIGN.md) 승인, 안티 대시보드·복제 방지 거버넌스, 16개 최종 완료 기준 판정 |
| 2 | **총괄 프로듀서** | Phase 0–12 전 단계 | M1–M7, E2E | [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md), [PROGRESS.md](./PROGRESS.md), [CHANGELOG.md](./CHANGELOG.md) 관리, 마일스톤 의존성·병렬 작업 조율 및 순차 Git 커밋 통제 |
| 3 | **시스템 기획자** | Phase 1, 3–7, 10 | M1b, M2, M3, M4 | 11단계 가산 성장 구조, 대장간 20개 기능, 소유 패시브 21종/세트/도감, 모험가/상단/병원/증강/영토 49개 하위 기능 및 자동화 규칙 설계 |
| 4 | **경제 및 밸런스 기획자** | Phase 1, 2, 5, 9 | M1b, M1c, M5a, M6 | 9대 핵심 자원 수급·소모 매트릭스, 10대 밸런스 붕괴 방지 불변식, 병원 내부 회계 규칙, 6전략 9체크포인트 `BalanceSimulator` 및 `BALANCE_DESIGN.md` |
| 5 | **콘텐츠 기획자** | Phase 1, 3–7, 9 | M1b, M2–M4, M5a | 18개 `data/*.json` 카탈로그를 17개 최소 규모 목표 이상으로 구축(비복제 분류 체계 준수), `CONTENT_CATALOG.md` 작성 |
| 6 | **세계관 및 시나리오 작가** | Phase 1, 7, 9, 12 | M1b, M4, M5a, M6 | 페르나리아 대륙 12대 세계관, 15종 메타 내러티브(연대기·장비 역사·선택적 가문 계승), 6개 한·영 로컬라이제이션 CSV, `docs/STORE_DESCRIPTION.md` |
| 7 | **게임 엔진 개발자** | Phase 0, 2, 11 | M1a, M1c, M6 | Godot `4.6.3-stable` 환경 구성, `project.godot`, Layer 0–1 기반(`BigNumber`, `DeterministicRNG`, `DomainEventBus`, `ModifierMath`, `Loc`, `ModifierAggregator`), `runtime/` 오토로드 브리지 |
| 8 | **게임 시스템 개발자** | Phase 3, 5–7, 10 | M2, M3b–d, M4 | `BlacksmithEngine`, `CaravanEngine`, `HospitalEngine`, `AugmentEngine`, `TerritoryAndRealmEngine`, `StageProgressionEngine`, `WorldAndQuestEngine`, `TutorialEngine`, `AutomationDirector`, `OfflineSimulator`, `GameSession` |
| 9 | **전투 시스템 개발자** | Phase 4, 8 | M3a, M5c | `GuildEngine`, `CombatSimulator`(결정론적 시각 타임라인 + 간소화 요약), `ExpeditionEngine`, 10종 모험가 활동, 5종 병원 연계 상태 이상, `BattleArena` 연출 |
| 10 | **모바일 UI/UX 디자이너** | Phase 1, 8, 11 | M1b, M5c, M6 | 세로형 `SafeAreaRoot`, 점진적 해금 5탭 하단 네비게이션, 29개 화면 + 5개 모달, `>=48dp`(`>=108×108 px`) 터치 규격, 색약 안전 4채널 UI, 강화 확률 투명성 패널, 한글 잘림 0건 설계 |
| 11 | **아트 디렉터** | Phase 1, 8, 12 | M1b, M5b, M6 | [ART_DIRECTION.md](./ART_DIRECTION.md)(12대 스타일 기둥, WCAG AA 검증 팔레트, 45° NW 조명), 안티 패턴 QA 거부 기준 집행, 실제 화면 기반 비주얼 검수 |
| 12 | **아이템 디자이너** | Phase 8, 9 | M5b | 300+ 장비·도구 아이콘(9군 36세부 타입 고유 실루엣), 100+ 재료 아이콘, 80+ 소유 패시브·고유·전설+ 개별 SHA-256 독창 아이콘 및 유물 |
| 13 | **캐릭터 디자이너** | Phase 8 | M5b | 모험가 초상화(`256×256`), 20+ 직업별 스프라이트(`128×128`, 64px 실루엣 테스트 통과), 주요 NPC·8명 관리자 초상화, 마을 주민·경비병 |
| 14 | **몬스터 디자이너** | Phase 8 | M5b | 80+ 몬스터 스프라이트(좌향 통일, 8개 바이옴 계열) 및 20+ 대형 보스 디자인(`384×384`~`512×512`) |
| 15 | **건축물 및 환경 디자이너** | Phase 8 | M5b, M5c | 6단계 대장간 내·외부(`낡은 목조 대장간`→`신화급 제련 시설`), 50+ 아이소메트릭 3–4단계 진화 건축물, 마을·도시·영지·왕국 지도, 30+ 던전 및 20+ 지역 배경 |
| 16 | **애니메이터** | Phase 8 | M5b, M5c | 필수 11종 게임플레이 애니메이션 및 12종 살아있는 세계 애니메이션(`AnimationPlayer`/`Tween`/스프라이트 시트, `reduced_vfx` 대체 모션 포함) |
| 17 | **시각 효과 디자이너** | Phase 8 | M5b, M5c | 등급별 강화 연출·전투·건축·날씨 VFX를 **`CPUParticles2D` 전용** 및 `gl_compatibility` 호환 셰이더 5종(`forge_fire`, `day_night_tint`, `rarity_shimmer`, `flag_wave`, `weather_overlay`)으로 구현 |
| 18 | **사운드 디자이너** | Phase 8 | M5b | MIDI/FluidSynth/SoX/scipy 파이프라인으로 루핑 `.ogg` BGM 4종 + 모노 `.wav` SFX 12+종 제작, `default_bus_layout.tres`, `AudioManager` 크로스페이드/8보이스 풀링, `ASSET_LICENSES.md` 기록 |
| 19 | **데이터 및 저장 시스템 개발자** | Phase 2, 9, 10 | M1c, M4, M5a | `CatalogRepository`, `DataIntegrityValidator`(순환 참조 DFS 포함), `GameState`, `SaveManager`/`SaveSerializer`/`SaveMigrator`(12개 저장 기능, 원자적 SHA-256 저장, `v1→vN` 마이그레이션, `claim_nonce`) |
| 20 | **성능 최적화 담당자** | Phase 8, 11 | M5c, M6 | 12대 성능 최적화 구현(ETC2/ASTC 클린 재임포트, 텍스처 아틀라스, 스레드 지연 로딩, 가상화 리스트, `<=10 Hz` UI 더티 갱신, 품질/절전/FPS 제한, CI 프로파일링 측정) |
| 21 | **QA 및 자동 테스트 담당자** | Phase 2–12 | M1c–M7, E2E | `tests/run_tests.gd`, 31개 자동화 테스트 도메인 + 5개 예외 클래스, `validate_assets.py`, Xvfb 다비율(720×1280/1080×1920/1080×2400) 한/영 시각 QA, 독립 E2E 스위트 + M7 Tier 5 하드닝, `TEST_REPORT.md` |
| 22 | **안드로이드 빌드 및 배포 담당자** | Phase 0, 12 | M1a, M6, M7 | Android SDK 36 + OpenJDK 17 + Gradle GCS 미러 구성, `export_presets.cfg`, `tools/setup_android_template.sh`, `tools/build_android.sh`, ARM64 디버그 APK 및 Play용 무서명 AAB(16 KB 정렬) 검증, `BUILD_GUIDE.md` |

---

## 4. 병렬 워크스트림, 배타적 파일 소유권 및 단계적 Git 커밋 규율

### 4.1 7개 실행 웨이브(Parallel Waves)
다중 에이전트 병렬 작업 효율을 극대화하면서 병합 충돌을 원천 차단하기 위해, 모든 병렬 서브 마일스톤은 **상호 배타적(Disjoint) 파일 쓰기 소유권**을 갖는다.

1. **Wave 1 (3-Way 병렬)**:
   - `M1a`: 호스트 툴체인 + `.gitignore`, `project.godot`, `export_presets.cfg`, `default_bus_layout.tres`, `assets/fonts/*`, `tools/setup_android_template.sh`, `tools/capture_smoke.gd`, `scenes/main/boot_smoke.*`
   - `M1b`: 루트 설계 문서 6종(`DEVELOPMENT_PLAN.md`, `GAME_DESIGN.md`, `TECHNICAL_DESIGN.md`, `ART_DIRECTION.md`, `PROGRESS.md`, `CHANGELOG.md`)
   - `E2E Track`: `TEST_INFRA.md`, `tests/e2e/*`, `TEST_READY.md`
2. **Wave 2 (단일 기반)**:
   - `M1c`: `core/foundation/*`, `core/data/*`, `core/state/*`, `core/economy/*`, `core/inventory/inventory_engine.gd`, `core/persistence/*`, `tests/run_tests.gd`, `tests/unit/test_m1_*.gd`
3. **Wave 3 (5-Way 병렬 — Layer 3 형제 도메인 간 교차 임포트 0건)**:
   - `M2`: `core/domains/blacksmith/*`, `core/inventory/codex_set_engine.gd`, `tests/unit/test_m2_*.gd`
   - `M3a`: `core/domains/adventurer/*`, `tests/unit/test_m3a_*.gd`
   - `M3b`: `core/domains/caravan/*`, `tests/unit/test_m3b_*.gd`
   - `M3c`: `core/domains/hospital/*`, `tests/unit/test_m3c_*.gd`
   - `M3d`: `core/domains/augment/*`, `tests/unit/test_m3d_*.gd`
4. **Wave 4 (메타·세션 통합)**:
   - `M4`: `core/domains/territory/*`, `core/meta/*`, `tests/integration/test_m4_*.gd`
5. **Wave 5 (3-Way 병렬)**:
   - `M5a`: `data/*.json`, `assets/localization/*.csv`, `tests/validators/*`, `tests/sim/*`, `CONTENT_CATALOG.md`, `BALANCE_DESIGN.md`
   - `M5b`: `tools/asset_pipeline/*`, `assets/art/*`, `assets/audio/*`, `shaders/*`, `ASSET_LICENSES.md`
   - `M5c`: `runtime/*`, `scenes/*`, `scripts/ui/*`, `tests/ui/*`
6. **Wave 6 (최적화·문서·패키징)**:
   - `M6`: 성능 프로파일링/ETC2-ASTC 재임포트, `tools/build_android.sh`, `dist/*`, `docs/STORE_DESCRIPTION.md`, `docs/screenshots/*`, `README.md`, `TEST_REPORT.md`, `BUILD_GUIDE.md` 및 전 문서 최종 갱신
7. **Wave 7 (독립 E2E 통과 & 적대적 하드닝)**:
   - `M7`: `TEST_READY.md` 확인 후 Tiers 1→2→3→4 E2E 순차 통과 → Tier 5 화이트박스 적대적 테스트 및 수정 루프 → 최종 포렌식 감사 & APK/AAB 재검증

### 4.2 공유 파일 합류 및 순차 Git 커밋 규율
- **공유 통합 파일 보호**: `GameSession`, `PROGRESS.md`, `CHANGELOG.md`, `PROJECT.md`는 병렬 워커가 동시에 편집하지 않고, 마일스톤 합류 게이트에서 오케스트레이터가 순차 갱신한다.
- **`.gitignore` 최우선 커밋**: `.godot/`, `android/build/`, `*.keystore`, `.agents/`, `build/`, `*.tmp`를 차단하는 `.gitignore`를 최초 커밋에 포함하여 임시 산출물·에이전트 메타데이터·키스토어 유출을 원천 방지한다.
- **병렬 커밋 금지**: 개별 병렬 구현 워커는 `git add`/`git commit`을 직접 수행하지 않는다. 상위 서브 오케스트레이터가 게이트 통과 후 순차적으로(예: M1 Commit 1 = M1a 스캐폴드 → Commit 2 = M1b 설계 문서 6종 → Commit 3 = M1c 핵심 엔진 + 테스트 결과 반영 `PROGRESS.md`/`CHANGELOG.md`) 스테이징·커밋한다.
- **작업 트리 청결 유지**: 모든 커밋 직후 `git status`가 깨끗해야 하며, `.agents/teamwork/` 내부에는 소스 코드·스크립트·테스트·게임 데이터를 절대 배치하지 않는다.

---

## 5. 품질 관리(QA), 문서, 최종 산출물 및 완료 기준 체크리스트

### 5.1 31개 자동화 테스트 도메인 및 5개 예외 클래스 매핑
모든 테스트는 `tests/run_tests.gd`(구현 트랙)와 `tests/e2e/run_e2e.gd`(독립 E2E 트랙)에서 자동 실행된다.

| 마일스톤 | 대상 테스트 도메인 (31개 전수) | 스위트 위치 |
|---|---|---|
| **M1c** | **#27** 저장 및 불러오기, **#28** 저장 복구, **#29** 데이터 마이그레이션, **#30** 대형 숫자 계산 *(+ #5/#6/#7/#14/#22 기반 유닛 테스트)* | `tests/unit/test_m1_*.gd` |
| **M2** | **#1** 강화 성공 및 실패, **#2** 파괴 확률, **#3** 연속 실패 보정, **#4** 자동 강화 중단 조건, **#5** 아이템 소유 패시브, **#6** 동일 아이템 중첩 제한, **#7** 장비 판매 후 패시브 제거, **#8** 세트 효과, **#9** 도감 보상, **#13** 장비 제작, **#14** 인벤토리, **#15** 자동 판매 | `tests/unit/test_m2_*.gd` |
| **M3** | **#10** 증강 선택, **#11** 증강 중복 처리, **#12** 증강 시너지, **#16** 모험가 파티 편성, **#17** 자동 전투, **#18** 전투 보상, **#19** 모험가 부상, **#20** 병원 치료, **#21** 상단 무역 | `tests/unit/test_m3*.gd` |
| **M4** | **#22** 경제 순환, **#23** 시설 건설, **#24** 마을 성장, **#25** 국가 해금, **#26** 오프라인 보상 | `tests/integration/test_m4_*.gd` |
| **M5c / M6** | **#31** 모바일 화면 배치 *(Xvfb `720×1280`, `1080×1920`, `1080×2400` KO/EN 실렌더링 스크린샷, 잘림 0건, 터치 `>=108×108 px` 감사)* | `tests/ui/*`, `tests/integration/*` |
| **전 마일스톤 / E2E / M7** | **필수 5개 예외 클래스 전수 검증**: (1) **비정상 입력**(음수/NaN/Inf/잘못된 ID/빈 문자열), (2) **장시간 방치**(7일/30일/365일 및 시계 역행·점프), (3) **자원 부족**(원자적 롤백 및 무손실 실패), (4) **인벤토리 가득 참**(`overflow_inbox` 우회 및 소유 패시브 유실 방지), (5) **저장 실패**(쓰기 오류 시 기존 `.sav`/`.bak` 보존) | `tests/unit/`, `tests/integration/`, `tests/e2e/tier1..4` |

### 5.2 필수 프로젝트 문서 12종 생명주기
| # | 문서 파일명 | 최초 생성 | 갱신·최종화 | 핵심 역할 |
|---|---|---|---|---|
| 1 | `README.md` | M6 | M6, M7 | 한·영 프로젝트 소개, 최종 APK 위치, 설치·실행·빌드 안내 |
| 2 | [GAME_DESIGN.md](./GAME_DESIGN.md) | **M1b** | M5, M6 | 전체 게임 시스템·규칙·수식·세계관·콘텐츠 분류 체계·튜토리얼 |
| 3 | [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md) | **M1b** | M6 | 6계층 순수 `RefCounted` 아키텍처, 인터페이스 계약, 저장/성능/QA/Android 설계 |
| 4 | [ART_DIRECTION.md](./ART_DIRECTION.md) | **M1b** | M5, M6 | 12대 스타일 기둥, 6단계 대장간·건물 진화, 12종 살아있는 세계, 40개 에셋 규격 |
| 5 | `CONTENT_CATALOG.md` | M5a | M6 | 17개 콘텐츠 규모 목표 대비 실수량·출처·분포 전체 목록 |
| 6 | `BALANCE_DESIGN.md` | M5a | M6 | 6전략 × 9체크포인트 시뮬레이션 실측 데이터 및 튜닝 근거 |
| 7 | `ASSET_LICENSES.md` | M5b | M6 | 엔진·폰트(SIL OFL 1.1)·사운드폰트·자체 제작 에셋 라이선스 및 출처 기록 |
| 8 | [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md) | **M1b** | M6 | Phase 0–12 공정, 22개 역할, 병렬 전략, QA/배포 체크리스트 |
| 9 | [PROGRESS.md](./PROGRESS.md) | **M1b** | 매 마일스톤 | 8개 필수 섹션 기반 정직한 실시간 개발 진척 및 테스트 현황 |
| 10 | `TEST_REPORT.md` | M6 | M6, M7 | 31개 테스트 도메인, 5개 예외 클래스, E2E Tiers 1–4, Tier 5 하드닝 및 Xvfb QA 결과 |
| 11 | `BUILD_GUIDE.md` | M6 | M6, M7 | 로컬/CI 재현 빌드, `tools/build_android.sh`, 외부 키스토어 Play 서명·업데이트 절차 |
| 12 | [CHANGELOG.md](./CHANGELOG.md) | **M1b** | 매 마일스톤 | 마일스톤별 변경 이력 및 아키텍처 결정 기록 |

### 5.3 최종 결과물 17종 체크리스트
| # | 최종 결과물 | 저장소 경로 / 산출물 위치 | 목표 마일스톤 |
|---|---|---|---|
| 1 | 전체 게임 프로젝트 원본 | `/home/antigravity/pashkite/game/` (클린 Git 이력) | M1–M7 |
| 2 | 안드로이드에 직접 설치 가능한 APK | `dist/KingdomOfSteel-arm64-debug.apk` (디버그 서명, ARM64, 16 KB 정렬) | M6, M7 |
| 3 | Google Play 배포용 AAB(또는 서명 전 배포용 빌드) | `dist/KingdomOfSteel-release-unsigned.aab` (무서명 릴리즈, `targetSdk 36`, 임의 시크릿 없음) | M6, M7 |
| 4 | 전체 그래픽 리소스 | `assets/art/` (40개 카테고리 전량, 임시 사각형/이모지 0건) | M5b |
| 5 | 전체 사운드 리소스 | `assets/audio/bgm/` (4종 `.ogg`) + `assets/audio/sfx/` (12+종 `.wav`) | M5b |
| 6 | 게임 기획 문서 | [GAME_DESIGN.md](./GAME_DESIGN.md), [ART_DIRECTION.md](./ART_DIRECTION.md), [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md) | M1b, M6 |
| 7 | 기술 문서 | [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md) | M1b, M6 |
| 8 | 콘텐츠 데이터 | `data/*.json` (18개 카탈로그), `assets/localization/*.csv` (6개 테이블), `CONTENT_CATALOG.md` | M5a |
| 9 | 밸런스 검증 결과 | `BALANCE_DESIGN.md` + `tests/sim/` 시뮬레이션 리포트 | M5a, M6 |
| 10 | 테스트 결과 | `TEST_REPORT.md` + `tests/` 전체 로그 | M6, M7 |
| 11 | 게임 스크린샷 | `docs/screenshots/` (한/영 및 다비율 실렌더링 PNG) | M5c, M6 |
| 12 | 앱 아이콘 | `assets/art/branding/app_icon_{fg,bg,mono,play_512}.png` (`66/108` 안전 영역 준수) | M5b |
| 13 | 게임 소개문 | `docs/STORE_DESCRIPTION.md` (한국어·영어 스토어 소개문) | M6 |
| 14 | 실행 및 설치 방법 | `README.md` (최종 APK 경로 및 `adb install`/직접 설치 안내) | M6 |
| 15 | 빌드 및 업데이트 방법 | `BUILD_GUIDE.md` (재빌드·외부 서명·버전 업그레이드·세이브 마이그레이션 안내) | M6 |
| 16 | 알려진 문제와 미완료 사항 | [PROGRESS.md](./PROGRESS.md) 및 `README.md` 내 정직한 공시(물리 기기 미측정 포함) | M1b, M6, M7 |
| 17 | 외부 리소스 라이선스 기록 | `ASSET_LICENSES.md` | M5b, M6 |

### 5.4 최종 완료 기준 16개 (M7 최종 통과 게이트)
`M7`은 아래 16개 조건을 모두 객관적 증거(테스트 로그, 시뮬레이션 수치, Xvfb 실렌더링 스크린샷, `aapt2`/`apksigner`/`zipalign`/`bundletool` 출력)로 충족해야 완료로 판정한다.

1. 실제 안드로이드 앱(ARM64 APK/AAB)으로 패키징·서명·정렬 검증되며 실행 가능한 구성을 갖춘다 *(단, 물리 안드로이드 기기 실측 불가 환경의 한계는 정직하게 병기)*.
2. 대장간(Stage 1)에서 시작하여 국가 건설(Stage 9) 및 제국/초월 시대(Stage 10–11)까지 실제 플레이 경로로 도달할 수 있다.
3. 장비 제작 및 강화(일반/안전/위험/자동 강화, 보정, 안전 구간, 투명성 패널)가 정상 작동한다.
4. 아이템 소유 패시브(21종 효과, 동일 아이템 최고값 1개 규칙, 상대/%p 구분, 처분 즉시 제거 및 경고)가 실제로 적용된다.
5. 증강 선택(6트랙/4등급/규칙 변경/시너지)에 따라 전략과 국가 성장 양상이 의미 있게 달라지며 소프트락이 발생하지 않는다.
6. 모험가, 상단, 병원이 서로 유기적으로 연결되며 병원 내부 환자 외부 수익 `0` 규칙이 지켜진다.
7. 대장간 6단계 및 마을→도시→영지→왕국 건축물과 12종 환경 애니메이션이 시각적으로 발전한다.
8. 오프라인 상태에서도 백그라운드 서비스 없이 타임스탬프 기반으로 9종 활동이 정상 성장하고 중복 보상이 차단된다.
9. 저장·불러오기·백업 복구·버전 마이그레이션·내보내기/가져오기·초기화 확인이 안정적으로 작동한다.
10. 실제 제작된 아이템, 캐릭터, 건축물, 몬스터, 보스, 환경, UI 디자인이 40개 카테고리에 걸쳐 적용되어 있다.
11. 핵심 화면에 임시 사각형, 이모지 대체 아이콘, 깨진 이미지, 작동하지 않는 버튼이 전혀 없다.
12. 심각한 진행 불가(소프트락/크래시/NaN) 버그가 없다.
13. 게임 경제(무한 골드/재료 차단, 인플레이션 제어, 6전략 밸런스)가 정상적으로 유지된다.
14. 모바일 세로형 UI가 대시보드 형태가 아닌 네이티브 게임 감각으로 자연스럽고 한 손 조작에 편리하며 한글 잘림이 없다.
15. 17개 규모 콘텐츠, 도감/세트/전설 이력/국보 지정/선택적 가문 계승 등 장기간 플레이할 동기가 존재한다.
16. 전체 프로젝트 원본과 검증된 최종 APK/AAB 빌드 결과물 및 12종 문서가 완비되어 제공된다.

---

## 6. 기술 리스크 등록부 및 선제 대응 전략

| # | 리스크 항목 | 영향도 | 선제 엔지니어링 대응 방안 | 검증 게이트 |
|---|---|---|---|---|
| R1 | 호스트에서 `repo1.maven.org` HTTP 429 차단으로 Android Gradle 빌드 실패 | 치명 | `~/.gradle/init.d/maven-mirror.gradle` 설치로 `settingsEvaluated` 및 `allprojects` 저장소를 Google 공식 GCS Maven Central 미러(`https://maven-central.storage-download.googleapis.com/maven2/`)로 리다이렉트 | M1a·M6 실제 APK/AAB 빌드 성공 |
| R2 | `gl_compatibility`(GLES3) 환경에서 `GPUParticles2D` 무음 실패(파티클 미표시) | 높음 | 프로젝트 전역 **`CPUParticles2D` 전용** 규칙 고정, `GPUParticles2D` 사용 금지 및 정적 검증기 검사 | M5b·M5c `validate_assets.py` + Xvfb 실렌더링 |
| R3 | Godot `--headless` 실행 시 `SCRIPT ERROR:` 발생 후 종료 코드 `0` 반환 | 높음 | `tests/run_tests.gd` 및 모든 CLI 래퍼가 stdout+stderr의 `ERROR:`/`SCRIPT ERROR:` 및 `0` 테스트 실행 시 강제 비정상 종료 | M1c–M7 전 테스트 게이트 |
| R4 | 개발 호스트에 `/dev/kvm`, `/dev/dri` 및 물리 Android 기기 부재 | 중간 | `Xvfb :99` + Mesa `llvmpipe`(`--rendering-driver opengl3`) 다비율 KO/EN 실렌더링 스크린샷 QA + `aapt2`/`apksigner`/`zipalign -P 16`/`bundletool` 검증으로 최대 검증하고, 실기기 미측정 항목을 문서에 정직 공시 | M1a, M5c, M6, M7 |
| R5 | 원시 시스템 CJK `.ttc`(92 MB) 번들 시 APK/AAB 용량 비대화 | 중간 | 시스템 `.ttc` 복사 금지; SIL OFL 1.1 `PretendardStd-{Regular,SemiBold,Bold}.otf` + `GowunBatang-Bold.ttf`(~5–12 MB)만 번들하고 ETC2/ASTC 클린 `--import` 적용 | M1a 폰트 크기 검증, M6 `<150 MB` 게이트 |
| R6 | Android Gradle이 `_` 접두사 디렉터리를 APK/AAB에서 누락 | 높음 | 모든 디렉터리명을 소문자 `snake_case`로 통일하고 `_` 시작 디렉터리 생성 전면 금지 + `DataIntegrityValidator` 검사 | M1a–M6 정적 검사 + `bundletool` 검사 |
| R7 | 11단계 장기 성장 중 경제 정체, 무한 골드 차익거래 또는 증강 소프트락 | 높음 | `ModifierAggregator` 상한·중복 제한, `EconomyLedger` 내부 회계 가드, `MarketSimulator` 가격 클램프, 분해가<제작가 불변식, 6전략 × 9체크포인트 `BalanceSimulator` 자동 검증 | M1c–M4 유닛/통합, M5a 밸런스 시뮬레이션 |
| R8 | OpenJDK 21 기본 환경과 Godot 4 Android Gradle 빌드 호환성 충돌 | 높음 | OpenJDK 17(`/usr/lib/jvm/java-17-openjdk-amd64`) 설치 및 `~/.config/godot/editor_settings-4.6.tres` 명시 지정, `~/.gradle/gradle.properties` 힙(`-Xmx2048m`)·데몬 비활성화 고정 | M1a·M6 Gradle 빌드 성공 |
