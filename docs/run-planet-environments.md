# RUN 행성 환경 5종

RunCrust는 35,500px 비교 코스에서 중력, 강풍, 빙판, 간헐천, 균열을 조합하는 빌드다. Stage Studio의 저장 맵과 분리되어 있다. 처마는 제외했다.

## 실행과 내보내기

Godot 4.7.2에서 game/project.godot을 열고 modes/run/comparison/main.tscn을 실행한다. Windows에서는 RunCompare x86_64 또는 RunCompare x86_32 프리셋으로 내보낸다. 기본 실행 장면과 다르므로 d_compare 기능 태그를 유지한다.

| 입력 | 기능 |
|---|---|
| 1 / 2 / 3, Tab | 전체 코스 중력 선택, 같은 구간에서 다음 중력으로 전환 |
| F1~F7, R, N | 구간 선택, 같은 패턴 재시작, 새 패턴 |
| A/D 또는 방향키, Space | 이동, 점프와 이단 점프 |
| F9, W | 세 중력 배율과 풍속 및 주기 설정, 바람 유형 변경 |
| I, [ 및 ] | 빙판 범위, 제동 시간 |
| G, 쉼표와 마침표 | 분출 범위, 분출 초기 속도 |
| C, − 및 + | 균열 길이, 접촉 후 붕괴 시간 |
| M, F8 | 운석 유형, 상시형 운석 설정 |

## 구조와 검증

- modes/run/comparison/route.gd에서 코스와 환경을 구성한다. 중력에 따라 도약 높이와 상승 시간을 함께 조절해 초기 속도를 유지한다.
- modes/run/free_run.gd에서 이동 속도와 바람을 합친 방향으로 벽 충돌을 처리한다.
- main.gd와 view.gd는 재시작과 표시를, panel.gd와 wind_panel.gd는 운석과 행성 설정을 담당한다.
- game 폴더에서 godot --headless --script res://tests/d_course.gd를 실행한다. d_wind, d_ice, d_jet, d_crust도 같은 방식이다. d_ui.gd는 그래픽 환경에서 실행한다. 테스트가 설정을 저장하므로 별도의 사용자 데이터 경로를 사용한다.

검증은 기본 조합 기준이다. 높은 중력과 강한 역풍 등 사용자 조합에 따라 일부 절벽을 건널 수 없을 수 있다.
