# 본편 맵

Stage Studio의 **목록 / 열기 → 본편 관리**에서 승인본을 등록하면 이 폴더에 맵별 JSON 파일이 생긴다. 작업본 저장과 승인본 갱신은 등록본을 변경하지 않는다. 새 승인본을 반영하려면 본편 관리에서 **교체 → 교체 확인**을 누른다. 등록하거나 변경한 JSON 파일도 Git에 커밋한다.

- ID는 모드, 작업 묶음 번호, 속도(N 일반, F 고속)로 구성한다. 예를 들어 `RUN_005_N`은 RUN 5번 묶음의 일반 속도 맵이다. 파일 안의 원본 템플릿 번호와 구분한다.
- 이름을 변경해도 ID는 유지된다. 등록본과 작업 묶음의 원본 UID가 다르면 교체를 중단한다.
- RUN은 전체 검증 시 선택한 AUTO 또는 FREE로 처음부터 완주하고 승인한다. 조작 방식이 저장되지 않은 이전 승인본은 AUTO로 실행한다.
- 편집기에서 프로젝트 경로를 찾지 못하면 **프로젝트 연결**로 `game` 폴더를 지정한다. 사용자의 저장 폴더와 Git 프로젝트 폴더는 별개다.

## 호출

본편 관리에서 ID를 입력하고 Enter를 누른다. 편집기 실행 파일은 연결된 프로젝트의 최신 등록본을 읽는다. Windows 본편 실행 파일에는 내보내기 시점의 등록본이 들어간다. 등록 후 본편을 다시 빌드한다.

```powershell
.\StageStudio_64.exe -- --map-id RUN_005_N
.\HomewardOdyssey_64.exe -- --map-id RUN_005_N
```

스토리에서는 같은 ID를 여러 루트에서 참조할 수 있다. 아래처럼 플레이어를 장면에 추가하고 결과를 받는다.

```gdscript
func start_map(id: String):
    var player = preload("res://core/map_player.gd").new()
    add_child(player)
    player.finished.connect(func(result):
        player.queue_free()
        print(result.map_id, result.success, result.aborted, result.reason, result.seconds))
    var error = player.play_id(id)
    if error:
        player.queue_free()
        push_error(error)
```

`play_id`가 빈 문자열을 반환하면 실행에 성공했다. Esc 중단은 `aborted`로 구분한다. 플레이 중에는 호출한 화면이 같은 입력을 받지 않도록 관리한다.
