# TEST_REPORT.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> 최종 갱신: 2026-11-27 (Phase 0–1 기준선 검증 기록)

## 1. 환경 및 빌드 스모크 검증 결과

| 항목 | 명령 / 검증 방법 | 결과 | 비고 |
|---|---|---|---|
| 개발 환경 스크립트 멱등성 | `bash scripts/setup-env.sh` 2회 연속 실행 | **PASS** | 2차 실행 시 기존 도구 재설치 0건 |
| Antigravity Setup 스크립트 | `bash /home/antigravity/env-setup.sh` 2회 연속 실행 | **PASS** | `scripts/setup-env.sh` 위임 정상 동작 |
| Godot 4.6.3 헤드리스 임포트/부팅 | `godot --headless --path . --import --quit && godot --headless --path . --quit` | **PASS** | exit 0 |
| 스모크 ARM64 디버그 APK 빌드 | `godot --headless --path . --export-debug "Android APK" ...` | **PASS** | `com.kingdomofsteel.idleblacksmith`, `arm64-v8a`, `targetSdk 36`, `zipalign -c -P 16 4` PASS, `apksigner` PASS (앱 아이콘 미지정 경고 1건) |

## 2. 도메인·통합·밸런스·시각·E2E 테스트 현황

- 아직 구현되지 않은 Phase 2–12 테스트 항목은 **미실행/미검증** 상태이며, 각 단계 구현 직후 실제 실행 결과로 본 문서를 갱신합니다.
- **물리 기기 검증 경계**: 클라우드 Linux VM(`/dev/kvm`, `/dev/dri` 미존재) 환경이므로 실제 Android 하드웨어 기기에서의 FPS/RAM 실측은 미수행 상태입니다.
