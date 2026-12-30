# 본편 데이터 편집

## 변경 이력

### 2026-12-30 · 본편 4차 표시와 회고 데이터

3차의 분산된 문장을 사건별 본문과 회고로 정리했다. 버전 1 일지에 새로 추가한 선택 필드는 과거 행에서 생략할 수 있다. [4차 결과](../../../docs/CAMPAIGN_PHASE4_RESULTS.md)의 narrative와 campaign_window 검사로 확인한다.

### 2026-12-30 · 자유 여행 C안

| 항목 | 이전 버전 (`5223b2c`) | 이번 버전 |
|---|---|---|
| 구간 설정 | `sizes`에 도착별 사건 수를 배열로 지정 | `trips`에 구간별 여행 횟수를 지정. 4막 ③은 기존 `paths`의 길이를 사용 |
| 2막 구성 | 도입문 5개와 회차별 사건 묶음 | 도입문 `beats` 8개와 두 회차 단위 가중치 `themes` 4개 |
| 연계 처리 | 추가 사건을 같은 행성에 대기시킴 | `reservations`로 남은 여행에 우선 배치. E01~03은 `COMMS`에서 처리 |

[1차 개발 인수인계](../../../docs/CAMPAIGN_PHASE1.md)에 실행과 검증 절차가 있다. 기본 실행은 `game/core/entry.tscn`에서 시작한다. F5에서 새 게임과 개발용 진행 테스트의 저장은 분리된다.

- `main/prologue.json`과 `main/act1.json`부터 `main/act5.json`까지의 파일은 장면 ID, 대사, 선택지, 기본 이동 대상을 정의한다. 기존 ID를 바꾸면 저장 이관이 필요하다. `full_only`는 본편 흐름, `preview_only`는 과거 단독 시험 흐름에서 사용한다. 개발용 메뉴의 막별 시작점은 본편과 같은 진행기를 쓴다.
- `sub/act2.json`, `act3.json`, `act4.json`은 V9 키와 조건을 기준으로 4차 본문과 선택, 항해 기록을 담는다. 각 사건의 body는 도착 상황, post는 조건부 후속 질문, thought는 일지 회고다. options의 label과 log_success, log_failure는 각각 행동과 확정한 결과다. `sub/reference.json`에서 관찰문, E01~03 및 검문을 가져온다. 기획 원본을 바꿔도 자동 동기화되지 않는다.
- `navigation/campaign.json`의 legs는 구간별 배치다. trips는 해당 구간의 여행 완료 목표다. 한 여행에 목적지 사건은 한 건만 배정한다. pool은 추첨 범위, paths는 4막 ③의 고정 순서다. beats는 회차별 도입문, 2막의 themes는 두 회차 단위의 일반 사건 가중치 목록이다. passage는 자동 도착과 비행 모드 추첨, fuel은 사건별 성공과 실패 시 연료 변화, held는 보류 목록이다. 출발 전 나침반에는 navigation/signals.json의 action과 report만 사용한다.
- `navigation/rules.json`에서 기본 후보 수와 막별 재정의, 한도와 비용, 탐험 등급과 보상을 관리한다. 이미 저장된 제시 항로는 유지된다. `navigation/act2.json`과 `act4.json`은 초기 시험 데이터다.
- `map_links.json`은 호출할 때마다 읽는다. Stage Studio 등록 ID를 기존 키의 값으로 입력한다. P-02와 P-03은 등록 필수다. 그 외 빈 키는 15초 임시 맵을 쓴다. 잘못된 ID나 모드는 오류를 표시한다. CROSS-FLAPPY와 CROSS-SHOOTING은 항해 도중, PLANET-RUN은 일반 행성 탐험에 사용한다. 배포본은 다시 내보내야 한다.
- 고정 장면의 memory는 선택을 확정한 뒤 남길 문장이다. 선택별 memory가 있으면 우선한다. 새 일지 행의 thought는 당시의 회고, reply는 동행 중 받은 답이다. 종료 화면은 memory.gd가 실제 행에서 불러온다. 저장의 run.reply는 2막의 대답 번호로 별개다.
- `campaign/passage.gd`에서 구간 진행, 후보 추첨과 엔딩을 처리한다. `campaign/encounters.gd`에서 노출 조건과 인격, 평판, 연계 기록을 처리한다. 여행 횟수는 8 / 2+3 / 2+3+3~4다. reservations는 과거 선택과 획득 기록에서 필요한 연계를 찾아 남은 여행에 배치한다. 선내 통신함 COMMS는 E01~03을 처리하며 별도 항로가 생기지 않는다. 새 사건을 추가할 때 새 액션 키와 노출 조건을 함께 확인한다.
