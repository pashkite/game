# 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

작은 목조 대장간에서 시작해 장비 제작·강화, 소유 패시브 수집, 모험가 길드, 상단 무역, 병원 경영, 증강 전략 빌드를 거쳐 마을·도시·영지·왕국·제국·초월 문명으로 성장하는 **네이티브 모바일 세로형 방치형 판타지 경영 RPG**입니다.

- **공식 한국어 제목**: `강철의 왕국 : 대장장이 키우기`
- **공식 영어 제목**: `Kingdom of Steel: Idle Blacksmith`
- **Android 패키지 ID**: `com.kingdomofsteel.idleblacksmith`
- **엔진 / 렌더러**: Godot `4.6.3-stable` (GDScript, `gl_compatibility` OpenGL ES 3.0, `CPUParticles2D` 전용)
- **타깃 플랫폼**: Android ARM64 (`arm64-v8a`), `minSdk 24`, `targetSdk 36`, 16 KB ELF 페이지 정렬, 세로형 (`1080×1920` 기준, `DisplayServer.get_display_safe_area()` 대응)
- **정책**: 싱글 플레이, 오프라인 기본 지원(오프라인 성장 8시간 기본 → 최대 72시간), v1 광고/인앱 결제 없음, 외부 서버/개인정보 수집 없음

## 주요 문서

| 문서 | 설명 |
|---|---|
| [GAME_DESIGN.md](./GAME_DESIGN.md) | 11단계 성장, 대장장이·소유 패시브·모험가·상단·병원·증강·영토·세계관 전체 기획서 |
| [TECHNICAL_DESIGN.md](./TECHNICAL_DESIGN.md) | 6계층 비순환 순수 `RefCounted` 아키텍처, 수학 불변식, 저장/마이그레이션, CLI 규격 |
| [ART_DIRECTION.md](./ART_DIRECTION.md) | 12대 아트 스타일 기둥, WCAG AA 팔레트, 4채널 색약 안전 등급, 40개 그래픽 카테고리 규격 |
| [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md) | Phase 0–12 및 마일스톤(M1–M7 + E2E) 개발 계획 |
| [PROGRESS.md](./PROGRESS.md) | 현재 개발 단계, 완료/미완료 작업, 테스트 결과, 다음 작업(인수인계 기준 문서) |
| [TEST_REPORT.md](./TEST_REPORT.md) | 자동 테스트, 데이터 무결성, 밸런스 시뮬레이션, 시각 QA, APK/AAB 검증 보고서 |
| [BUILD_GUIDE.md](./BUILD_GUIDE.md) | 클라우드/로컬 개발 환경 구성, 테스트, Android APK/AAB 빌드 및 설치 방법 |
| [CHANGELOG.md](./CHANGELOG.md) | 단계별 변경 이력 |

## 빠른 개발 환경 구성

```bash
bash scripts/setup-env.sh
```

상세한 빌드·테스트·설치 절차는 [BUILD_GUIDE.md](./BUILD_GUIDE.md)를 참고하세요.
