# ASSET_LICENSES.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

모든 그래픽·음향·폰트·데이터 리소스의 출처와 라이선스를 투명하게 기록합니다. 상용 게임의 리소스 무단 복제나 유료 에셋은 단 1건도 사용하지 않았습니다.

## 1. 번들 폰트 (SIL Open Font License 1.1)

| 파일 | 폰트명 | 저작권자 / 출처 | 라이선스 | 비고 |
|---|---|---|---|---|
| `assets/fonts/Pretendard-Regular.otf` | Pretendard Regular | Kil Hyung-jin (orioncactus/pretendard) | SIL OFL 1.1 (`assets/fonts/OFL_Pretendard.txt`) | 완성형 한글 11,172자 수록 |
| `assets/fonts/Pretendard-SemiBold.otf` | Pretendard SemiBold | Kil Hyung-jin (orioncactus/pretendard) | SIL OFL 1.1 (`assets/fonts/OFL_Pretendard.txt`) | 완성형 한글 11,172자 수록 |
| `assets/fonts/Pretendard-Bold.otf` | Pretendard Bold | Kil Hyung-jin (orioncactus/pretendard) | SIL OFL 1.1 (`assets/fonts/OFL_Pretendard.txt`) | 완성형 한글 11,172자 수록 |
| `assets/fonts/GowunBatang-Bold.ttf` | Gowun Batang Bold | Yanghee Ryu (yangheeryu/Gowun-Batang) | SIL OFL 1.1 (`assets/fonts/OFL_GowunBatang.txt`) | 중세 판타지 세리프 디스플레이용 |

## 2. 그래픽 리소스 (648개 PNG, 100% 자체 제작)

- 생성 파이프라인: `tools/asset_pipeline/generate_art.py` (Pillow / NumPy 기반 결정론적 스튜디오 2D 판타지·아이소메트릭 렌더링)
- 저작권 및 라이선스: 프로젝트 자체 창작물 (상업적 사용·수정·배포 완전 허용, 외부 저작물 미포함)
- 포함 항목: 공식 한/영 게임 로고, 512px/192px 앱 아이콘, Android Adaptive Icon (`adaptive_fg_432.png` / `adaptive_bg_432.png`), 스플래시/타이틀 배경, 320종 장비·도구 아이콘(고유·소유 패시브·전설 이상 165종 개별 SHA-256 유일), 110종 재료 아이콘, 22종 직업 스프라이트 및 초상화, 8명 관리자 NPC 초상화, 몬스터 및 24종 보스 디자인, 6단계 대장간 내/외부, 아이소메트릭 건축물, 지역/던전/무역 지도/전투장 배경, 24종 증강 문장, 스킬·상태이상 아이콘, 4채널 색약 안전 희귀도 프레임, UI 9-Slice 패널/버튼, VFX 스프라이트.

## 3. 사운드 리소스 (4종 BGM `.ogg` + 16종 SFX `.wav`, 100% 자체 합성)

- 생성 파이프라인: `tools/asset_pipeline/generate_audio.py` (NumPy 기반 절차적 화성/물리 음향 합성 + FFmpeg Ogg Vorbis 마스터링)
- 저작권 및 라이선스: 프로젝트 자체 창작물 (외부 상용 음원 미포함)

## 4. 셰이더 및 엔진

- `shaders/*.gdshader` 5종: 프로젝트 자체 작성 (`gl_compatibility` GLES3 전용)
- 게임 엔진: Godot Engine `4.6.3-stable` (MIT License)
