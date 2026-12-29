# Homeward Odyssey 개발 현황과 인수인계

## 변경 이력

### 2026-12-30 · 테스트 회차 보존

| 항목 | 이전 버전 (`96ef8dd`) | 이번 버전 |
|---|---|---|
| 플레이 검토 | 현재 저장의 항해 일지만 조회 | F5에서 회차별 기록을 자동 보존하고, 타이틀과 엔딩에서 조회 |

플레이 결과를 논의할 때는 [플레이 기록 확인 방법](CAMPAIGN_PHASE1.md#플레이-기록으로-테스트-결과-검토하기)을 따른다. Windows에서는 `%APPDATA%\Godot\app_userdata\Homeward Odyssey\campaign\playtests\`의 해당 회차와 기록 번호를 대조한다. 본편은 `_story.txt`, 개발용 진행 테스트는 `_preview.txt`다.

### 2026-12-30 · 자유 여행 C안

| 항목 | 이전 버전 (`5223b2c`) | 이번 버전 |
|---|---|---|
| 완주 기준 | 여행 18~19회, 기본 사건 42~43건 | 여행 21~22회, 목적지마다 사건 1건 |
| 자동 검사 | 검사 7종으로 이전 진행 규칙 확인 | 자유 여행 검사 103개를 포함해 스크립트 8종 통과. 315회 모의 진행에서 7종 결말 확인 |

이후 문서를 갱신할 때는 [문서 갱신 원칙](CAMPAIGN_DECISIONS.md#문서-갱신-원칙)에 따라 이력을 누적하고 이전 버전과의 차이를 요약한다.

> **본편 1차 개발**은 [구현과 회귀 검증](CAMPAIGN_PHASE1.md)에 정리했다. 프롤로그부터 5막, 결말 7종과 결산까지 연결됐다. 자유 여행 C안은 한 행성에 한 사건으로 진행하며 2막 8회, 3막 5회, 4막 8~9회다. 이전 결정은 [본편 결정 기록](CAMPAIGN_DECISIONS.md)을 참고한다. 아래 항목은 작성 당시 상태다.

**시작점**은 저장소 `Homeward-Odyssey`의 `feature/04-5-editor` 브랜치, 코드 기준 커밋 `2c4d80b`다. 문서 작성 당시 Godot 프로젝트 버전은 0.16.0이고 Windows 테스트 엔진은 Godot 4.7.2다. 새 작업을 시작하면 먼저 현재 브랜치와 변경 파일을 대조한다.

## 새 대화에서 읽을 순서

| 작업 | 첫 문서 | 이어서 볼 자료 |
|---|---|---|
| 본편 시작 | [게임 기획](GAME_DESIGN.md) | [진행 흐름·연결 규격](GAME_FLOW.md), [메인 순서](STORY_FLOW.md), [스테이지 제작표](STAGE_PLAN.md), [서브 원본](../기획/Homeward_Odyssey_V9.xlsx) |
| FLAPPY·SHOOTING 개발 | [모드 명세](MODE_SPEC.md) | [제작 도구](STAGE_STUDIO.md), [비행 모델](../game/modes/flight/motion.gd) |
| 맵 제작·교체 | [제작 도구](STAGE_STUDIO.md) | [등록 안내](../game/data/campaign/README.md), [진행 흐름·연결 규격](GAME_FLOW.md) |

## 현재 가능한 것

| 영역 | 구현 및 확인 범위 | 남은 작업 |
|---|---|---|
| RUN | AUTO/FREE, 거리 완주, 경사, 운석, 행성 환경, 위험 지형, 후방 붕괴, 낙하 장애물, 독립 지형과 하단 길을 지원한다. 이동·점멸 발판부터 전체 지도·도약·카메라·기믹 연동까지 4차 작업을 마쳤다. | 본편 맵을 제작하고 실제 동선, 재미, 난이도와 배경에 맞는 표현을 검증한다. |
| FLAPPY | 비행, 운석·게이트·협곡, 편집과 검증, 등록본 실행이 가능하다. | 조작감과 회피 재미, 반복 차이, 환경 기믹과 제작 편의성을 점검한다. |
| SHOOTING | 상승과 발사, 파괴 가능 암석, 포식자와 세 함선 유형, 증원과 혼합 배치, 등록본 실행이 가능하다. | 적 조합과 대응 가능성, 사격의 의미, 스테이지별 차이를 검증한다. |
| Stage Studio | 작업본·승인본·등록본 분리, 맵 ID 조회, 교체와 플레이를 지원한다. | 제작 중 발견한 문제를 보완하고 일반·고속의 실제 승인본을 관리한다. |
| 본편 연결 | `cb4a1c3`에서 승인 맵 등록과 ID 호출, 결과 신호가 도입됐다. 단건 실행이 가능하다. | 사건 진행자, 선택 UI, 자유 여행 후보 구성, 세이브와 로드, 결과 반영, 엔딩 연결이 필요하다. |

**실제 콘텐츠 상태**는 별도로 관리한다. 기준 커밋의 `game/data/campaign/`에는 README만 있고 등록 JSON은 0개다. 개발 PC의 Workshop에 저장된 개인 작업본 수와는 무관하다. V9 선택지의 ‘필드 ID’ 열도 현재 비어 있다. 템플릿 예제나 자동 테스트의 ID를 본편 등록본으로 취급하지 않는다.

## 다음 작업 순서

### 본편 대화

1. 제작자가 완주한 실제 맵 1개를 승인·등록한다. 그 전에도 임시 테스트 레지스트리로 결과 처리와 대화 UI를 개발할 수 있다.
2. 작은 사건 하나로 대화 → 선택 → 등록 맵 실행 → 결과 → 다음 대화까지 연결한다. 플레이 없는 선택 하나도 함께 확인한다.
3. 성공·실패·중단·시작 오류를 구분하고 동일 선택 재시도에서 보상 중복을 막는다. 저장과 재개를 확인한다.
4. 같은 맵을 서로 다른 사건에서 재사용하고, 여러 선택이 같은 사건에 합류하는 경우를 검증한다.
5. 자유 여행을 붙인다. 막별 후보와 필수 사건, 재방문, 고갈 처리, 이동 실패 정책을 정하고 다른 두 모드도 실제 승인본으로 검증한다.

### 모드·툴 대화

1. RUN은 실제 제작한 맵 한 개를 먼저 확인한다. 전체 지도 PNG와 성공·실패 플레이 영상을 함께 보면 지형 설계와 카메라 문제를 구분하기 쉽다.
2. FLAPPY에서 동일 조건의 비교 항로를 만든다. 조작할 이유와 회복 가능성을 먼저 보고 기믹을 늘릴지 결정한다.
3. SHOOTING에서 단일 적과 혼합 배치, 회피만 했을 때와 사격을 활용했을 때를 비교한다. 공통 비행 변경 시 두 모드를 모두 확인한다.

## 작업 경계와 실행

- 본편 쪽은 [진입점](../game/core/entry.gd)과 새 진행 시스템을 담당한다. 모드 쪽은 [편집기](../game/editor/), [모드 구현](../game/modes/)을 담당한다. [공통 플레이어](../game/core/map_player.gd)와 [레지스트리](../game/core/map_registry.gd)는 공유한다.
- 현재 MapPlayer는 `editor/workspace.gd`를 상속하고 RUN도 편집기 코드 일부를 사용한다. 본편 내보내기에서 editor 전체를 제외하면 실행에 필요한 코드가 빠질 수 있다.
- 병행 작업 시 브랜치와 작업 폴더를 분리하는 방식을 권장한다. 공통 파일이나 등록 JSON의 작업 담당을 먼저 정한다. 새 작업 폴더에서도 Godot의 `user://` 경로가 같을 수 있으므로 테스트용 저장 위치는 분리한다.
- [프로젝트](../game/project.godot)를 열고 기본 실행하면 현재는 SHOOTING 단독 장면이 열린다. 제작 도구는 [studio.tscn](../game/editor/studio.tscn)을 직접 실행한다. [내보내기 설정](../game/export_presets.cfg)에서 본편과 Workshop을 구분한다.

## 검증 기록과 재실행

4차에서 통과한 자동 테스트는 `game/tests/`의 passages, platforms, atlas, ledge_effects, ledge_play, ledges, grade, planet, free_preview, danger, campaign 총 11종이다. 32·64비트 제작 도구의 실행도 확인했다. 본편 전체 스토리의 완주나 모든 맵의 재미를 검증했다는 뜻은 아니다.

[등록 테스트](../game/tests/campaign.gd)는 임시 저장소에 여섯 모드·속도 조합을 만들어 등록, 실행, Esc 복귀, 잘못된 ID, 교체 충돌과 독립 보관을 확인한다. 아래는 저장소 루트에서 실행하는 Windows PowerShell 예시다. Godot 실행 파일이 PATH에 없으면 첫 줄에 콘솔 실행 파일의 절대 경로를 넣는다.

```powershell
$engine = "godot"
$previous = $env:APPDATA
try {
    $env:APPDATA = Join-Path $env:TEMP ("campaign-test-" + [guid]::NewGuid())
    New-Item -ItemType Directory -Path $env:APPDATA | Out-Null
    & $engine --headless --path game --quit-after 400 --script res://tests/campaign.gd
    if ($LASTEXITCODE -ne 0) { throw "등록 테스트 실패" }
} finally {
    $env:APPDATA = $previous
}
```

로그에 `CAMPAIGN TEST errors 0`이 있는지 확인한다. 위 명령은 등록 테스트 전용이다. 화면 캡처를 기다리는 다른 테스트는 그래픽 모드에서 실행한다.

## 새 본편 대화에 전달할 문장

> Homeward Odyssey 본편 개발을 이어가자. docs/DEV_STATUS.md부터 읽고 GAME_DESIGN.md와 GAME_FLOW.md, 메인 순서 STORY_FLOW.md, 제작표 STAGE_PLAN.md를 기준으로 현재 코드를 대조해줘. 세 모드는 기존 MapPlayer로 호출하고, 자유 여행과 RUN의 FREE 조작을 구분해줘. V9는 서브 스토리 기준이야. 검토 중인 수치나 엔딩 조건은 확정하지 말고 먼저 한 사건의 선택부터 결과 복귀까지 연결하자. 모드와 제작 도구는 별도 작업에서 관리 중이야.
