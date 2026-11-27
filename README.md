# 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

작은 목조 대장간에서 시작해 장비 제작·강화, 소유 패시브 수집, 모험가 길드, 상단 무역, 병원 경영, 증강 전략 빌드를 거쳐 마을·도시·영지·왕국·제국·초월 문명으로 성장하는 **네이티브 모바일 세로형 방치형 판타지 경영 RPG**입니다.

- **공식 한국어 제목**: `강철의 왕국 : 대장장이 키우기`
- **공식 영어 제목**: `Kingdom of Steel: Idle Blacksmith`
- **Android 패키지 ID**: `com.kingdomofsteel.idleblacksmith` (`v1.0.0`, `versionCode 1`)
- **엔진 / 렌더러**: Godot `4.6.3-stable` (GDScript, `gl_compatibility` OpenGL ES 3.0, `CPUParticles2D` 전용)
- **타깃 플랫폼**: Android ARM64 (`arm64-v8a`), `minSdk 24`, `targetSdk 36`, 16 KB ELF 페이지 정렬, 세로형 (`1080×1920` 기준, `DisplayServer.get_display_safe_area()` 대응)
- **정책**: 싱글 플레이, 완전 오프라인 플레이(오프라인 성장 8시간 기본 → 최대 72시간), 광고/인앱 결제 없음, 외부 서버/개인정보 수집 없음

## 실제 렌더링 스크린샷 (Xvfb OpenGL3 세로형 캡처)

| 타이틀 (`KO`) | 대장간 제작 (`KO`) | 강화·확률 투명성 (`KO`) |
|---|---|---|
| ![Title](./docs/screenshots/01_title_ko.png) | ![Forge Craft](./docs/screenshots/02_forge_craft_ko.png) | ![Forge Enhance](./docs/screenshots/03_forge_enhance_ko.png) |

| 전투 아레나 (`KO`) | 무역 지도 (`KO`) | 살아있는 영토 (`KO`) |
|---|---|---|
| ![Battle Arena](./docs/screenshots/04_adventure_arena_ko.png) | ![Trade Map](./docs/screenshots/05_business_trademap_ko.png) | ![Living Realm](./docs/screenshots/06_territory_world_ko.png) |

| 도감·소유 패시브 (`KO`) | 증강 3택 모달 (`KO`) | 영어 모드 (`EN`) |
|---|---|---|
| ![Codex](./docs/screenshots/07_bag_codex_ko.png) | ![Augment Modal](./docs/screenshots/08_augment_modal_ko.png) | ![English Mode](./docs/screenshots/09_forge_craft_en.png) |

## 핵심 게임플레이 및 콘텐츠 규모

- **대장장이·장비·소유 패시브**: 장비 320종(9개 분류 36개 세부종), 재료 110종, 레시피 332종, 소유 패시브 88종(21개 효과군, 동일 아이템 최고 강화 1개만 적용, +15/+20 마일스톤, 오판매 방지 경고 가드), 일반/안전/위험/자동 강화(5종 중단 조건 및 실시간 확률 공개), 보유/장착 27세트 + 영구 도감
- **모험가 길드·자동 전투**: 22개 직업, 64개 특성, 32개 던전, 84종 몬스터, 24종 보스, 1x/2x/4x 배속, 부상·질병·피로 상태이상
- **상단 무역 & 병원 경영**: 22개 교역도시, 4티어 수송, 시세 변동·지점·경매·왕실 납품·자동화, 15종 병원 의료 기능(외부 수익 0원 엄격 내부 회계)
- **증강 전략 빌드 & 11단계 국가 성장**: 6개 분야 × 4티어 162종 증강 + 24종 시너지 + 14종 규칙 변형 훅, 56종 건물, 108종 연구 DAG, 160종 퀘스트, 108종 업적, 54종 세계 이벤트, 국보 지정, 5대 국가 특화, 8명 자동화 관리자, 오프라인 시뮬레이터
- **비주얼 & 사운드**: 648개 2D 아트 PNG(8종 핸드페인팅 히어로 배경/아이콘 포함), 4종 루핑 OGG BGM, 16종 WAV SFX, 5종 OpenGL ES 3.0 셰이더, 한/영 2,941키 100% 패리티

## 빠른 실행, 테스트 및 Android 빌드

```bash
# 1. 개발 환경 원클릭 초기화 (멱등 실행)
bash scripts/setup-env.sh

# 2. 전체 자동 검증 (에셋 · 데이터 · 유닛/통합 538단언 · 6전략 밸런스 · E2E 31단언)
python3 tools/asset_pipeline/validate_assets.py
godot --headless --path . --import --quit
godot --headless --path . --script res://tests/validators/run_data_validator.gd -- --check-assets
godot --headless --path . --script res://tests/run_tests.gd
godot --headless --path . --script res://tests/sim/run_balance_sim.gd
godot --headless --path . --script res://tests/e2e/run_e2e.gd

# 3. Android ARM64 APK + Play용 무서명 AAB 빌드 및 4중 검증
bash tools/build_android.sh
```

- 로컬 빌드 결과물: `dist/KingdomOfSteel-arm64-debug.apk` (스마트폰 직접 설치용, `101.2 MB`) 및 `dist/KingdomOfSteel-release-unsigned.aab` (Google Play 업로드용 무서명 번들, `50.2 MB`)
- GitHub Actions 자동 빌드: `.github/workflows/ci-android-build.yml`이 `main` 푸시, PR, 수동 실행(`workflow_dispatch`)마다 전체 검증 후 다운로드 가능한 APK/AAB 아티팩트를 생성하며, `v*` 태그 또는 수동 프리릴리즈 옵션 선택 시 GitHub Releases에 등록합니다.

## 스튜디오 문서 인덱스

| 문서 | 설명 |
|---|---|
| [PROJECT.md](./PROJECT.md) | 프로젝트 비전, 아키텍처 핵심 결정 및 완료 기준 |
| [GAME_DESIGN.md](./GAME_DESIGN.md) | 11단계 성장 및 전 도메인 상세 기획서 |
| [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md) | 6계층 비순환 순수 `RefCounted` 아키텍처, 수학 불변식, 저장/마이그레이션 |
| [ART_DIRECTION.md](./ART_DIRECTION.md) | 아트 디렉션, WCAG AA 팔레트, 색약 안전 4채널 등급, 40개 그래픽 규격 |
| [CONTENT_CATALOG.md](./CONTENT_CATALOG.md) | 18종 카탈로그 규모, 스키마 및 2,941키 로컬라이제이션 명세 |
| [BALANCE_DESIGN.md](./BALANCE_DESIGN.md) | 6전략 9체크포인트 경제·성장 곡선 및 상한 캡 설계 |
| [ASSET_LICENSES.md](./ASSET_LICENSES.md) | 폰트(SIL OFL 1.1), 아트, 오디오 및 오픈소스 도구 라이선스 명세 |
| [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md) | Phase 0–12 마일스톤 및 검증 게이트 |
| [PROGRESS.md](./PROGRESS.md) | 완료 상태, 검증 지표, 환경 한계 및 후속 로드맵 |
| [TEST_REPORT.md](./TEST_REPORT.md) | 전체 자동 테스트, 밸런스, 시각 QA 및 Android 4중 검증 실측 보고서 |
| [BUILD_GUIDE.md](./BUILD_GUIDE.md) | 환경 구성, 로컬/CI Android APK·AAB 빌드 및 스마트폰 설치 가이드 |
| [CHANGELOG.md](./CHANGELOG.md) | 버전별 변경 이력 |
| [docs/STORE_DESCRIPTION.md](./docs/STORE_DESCRIPTION.md) | Google Play 한/영 스토어 소개 문구 |
