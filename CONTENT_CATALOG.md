# CONTENT_CATALOG.md — 강철의 왕국 : 대장장이 키우기 (Kingdom of Steel: Idle Blacksmith)

> 자동 검증 기준: `tests/validators/run_data_validator.gd -- --check-assets` (**0 errors, strict_scale=true, check_assets=true**)

## 1. §23 콘텐츠 제작 규모 달성 현황 (전 항목 목표 초과 달성)

| # | 콘텐츠 분류 | 데이터 파일 | 목표 최소치 | 실제 구현 수량 | 달성 여부 |
|---|---|---|---|---|---|
| 1 | 장비 및 도구 (9군 36세부 타입) | `data/items.json` | 300+ | **320** | PASS |
| 2 | 제작 재료 (10개 카테고리, 소스/싱크 100% 검증) | `data/materials.json` | 100+ | **110** | PASS |
| 3 | 소유 패시브 장비 (21개 효과 유형 + +15/+20 마일스톤) | `data/items.json` | 80+ | **88** | PASS |
| 4 | 장비 세트 (착용 세트 12 + 소유 세트 15) | `data/sets.json` | 20+ | **27** | PASS |
| 5 | 증강 (6대 트랙 × 4등급 + 24종 시너지) | `data/augments.json` | 150+ | **162** (+24 시너지) | PASS |
| 6 | 모험가 직업 | `data/classes.json` | 20+ | **22** | PASS |
| 7 | 모험가 특성 | `data/traits.json` | 60+ | **64** | PASS |
| 8 | 몬스터 | `data/monsters.json` | 80+ | **84** | PASS |
| 9 | 보스 | `data/bosses.json` | 20+ | **24** | PASS |
| 10 | 던전 | `data/dungeons.json` | 30+ | **32** | PASS |
| 11 | 탐험 지역 | `data/regions.json` | 20+ | **22** | PASS |
| 12 | 무역 도시 | `data/trade_cities.json` | 20+ | **22** | PASS |
| 13 | 건축물 (마을~초월, 6단계 대장간 진화 포함) | `data/buildings.json` | 50+ | **56** | PASS |
| 14 | 연구 항목 (6분과 무순환 DAG) | `data/research.json` | 100+ | **108** | PASS |
| 15 | 업적 | `data/achievements.json` | 100+ | **108** | PASS |
| 16 | 퀘스트 및 의뢰 (메인/일일/주간/특별주문) | `data/quests.json` | 150+ | **160** | PASS |
| 17 | 세계 이벤트 (축제/경제/풍년/전쟁/침공/재난) | `data/world_events.json` | 50+ | **54** | PASS |
| — | 제작·제련 레시피 | `data/recipes.json` | — | **332** | PASS |
| — | 11단계 성장 사다리 | `data/stages.json` | 11 | **11** | PASS |
| — | 한·영 로컬라이제이션 키 (`assets/localization/*.csv`) | 6개 CSV | 100% 패리티 | **2,941** (ko/en 100%) | PASS |

## 2. 대표 소유 패시브 10종 및 신의 대장장이 세트

- `immortal_hammer` (불멸의 망치): 파괴 확률 상대 감소 + +15 복구 확률 / +20 성공률 +3%p (`set_god_blacksmith`)
- `starlight_anvil` (별빛의 모루): 강화 성공률 %p 증가 + +15 품질 / +20 추가 생산 (`set_god_blacksmith`)
- `eternal_flame` (영원의 불꽃): 제작 시간 상대 감소 + +15 재료 절감 / +20 성공률 (`set_god_blacksmith`)
- `lucky_ring` (행운의 반지), `necklace_of_life` (생명의 목걸이), `pioneers_compass` (개척자의 나침반), `first_heros_sword` (초대 영웅의 검), `sages_staff` (현자의 지팡이), `scythe_of_plenty` (풍요의 낫), `founders_crown` (건국왕의 왕관) 외 78종 고유 소유 패시브 장비.
- 모든 고유·소유 패시브·전설 이상 아이템 165종은 `validate_assets.py`에서 **개별 SHA-256 아이콘 해시 유일성 100%** 를 검증 통과했습니다.
