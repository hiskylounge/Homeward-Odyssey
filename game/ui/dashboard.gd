extends Node2D

const Clock = preload("res://modes/common/action_clock.gd")
const Controls = preload("res://core/controls.gd")
const Settings = preload("res://core/settings.gd")
const RULES = preload("res://data/common.tres")
const ICE := Color("68f2df")
const SOFT := Color("a7bfd7")
const WHITE := Color("f2f8ff")
const DARK := Color("071729")
var weather
const MENU := {
	"weather":["등장 주기","일반형 동시 상한","경로 방해형 동시 상한","타겟형 동시 상한","전체 동시 상한","기본값 불러오기","저장하고 돌아가기"],
	"home":["개별 모드 테스트", "통합 플레이    ·    8단계 예정", "환경 설정", "개발 로그", "패드 진단", "종료"],
	"modes":["공통 판정 테스트", "RUN    ·    04   별똥별 검수", "FLAPPY    ·    04   폐쇄형 협곡", "SHOOTING    ·    03   기계 함선 대응", "뒤로"],
	"run_setup":["속도 타입","테스트 시작","스테이지","최대 시야","점프 아이콘","별똥별 설정","뒤로"],
	"settings":["화면 모드","창 해상도","FPS 표시","뒤로"],
	"setup":["스테이지", "테스트 시작", "뒤로"],
	"pause":["계속하기","테스트 중단"],
	"result":["테스트 목록으로"],
	"log":["뒤로"]
}
const TITLES := {"weather":"RUN    /    별똥별 설정","run_setup":"RUN    /    별똥별 테스트","home":"HOMEWARD","modes":"개별 모드 테스트","settings":"환경 설정","setup":"공통 판정 테스트","log":"개발 로그","pause":"일시정지","result":"테스트 결과"}
var run_lab := preload("res://modes/run/lab.gd").new()
var probe := preload("res://debug/pad_probe.gd").new()
var page := "home"
var index := 0
var scenario := 0
const CASES := ["직접 입력", "목표 1 ms 전 피격", "목표와 동시 피격"]
var settings := Settings.new()
var journal := preload("res://debug/journal.gd").new()
var clock: Clock
var font := SystemFont.new()
var heavy := SystemFont.new()
var ticks := 0
var stick := Vector2.ZERO
var elapsed_ui := 0.0
var hint := ""
var hint_time := 0.0

func _ready():
	Engine.max_fps = 60
	font.font_names = PackedStringArray(["Malgun Gothic","Arial"])
	heavy.font_names = PackedStringArray(["Arial","Malgun Gothic"])
	heavy.font_weight = 800
	var bg := ColorRect.new()
	bg.size = Vector2(1920,1080)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/orbit.gdshader")
	bg.material = mat
	add_child(bg)
	bg.show_behind_parent = true
	settings.read_settings()
	settings.apply(get_window(),false)
	journal.record("시작  /  %s  /  패드 %d대" % [Engine.get_architecture_name(),Input.get_connected_joypads().size()])
	Input.joy_connection_changed.connect(_device)
	add_child(run_lab)
	run_lab.hide()
	if "--meteors" in OS.get_cmdline_user_args():
		run_lab.stage=5
		go("run_setup",1)
	elif "--rain" in OS.get_cmdline_user_args() or "--rain-fast" in OS.get_cmdline_user_args():
		run_lab.stage=5
		run_lab.start("--rain-fast" in OS.get_cmdline_user_args())
	elif "--obstacles" in OS.get_cmdline_user_args():
		run_lab.stage=3
		go("run_setup",1)
	elif "--rocks" in OS.get_cmdline_user_args() or "--rocks-fast" in OS.get_cmdline_user_args():
		run_lab.stage=3
		run_lab.start("--rocks-fast" in OS.get_cmdline_user_args())
	elif "--hills" in OS.get_cmdline_user_args() or "--hills-fast" in OS.get_cmdline_user_args():
		run_lab.stage=1
		run_lab.start("--hills-fast" in OS.get_cmdline_user_args())
	elif "--terrain" in OS.get_cmdline_user_args():
		run_lab.stage=1
		go("run_setup",1)
	elif "--run-normal" in OS.get_cmdline_user_args() or "--run-fast" in OS.get_cmdline_user_args():
		run_lab.start("--run-fast" in OS.get_cmdline_user_args())
	elif "--run" in OS.get_cmdline_user_args():
		go("run_setup",1)
	if "--probe" in OS.get_cmdline_user_args():
		open_probe()

func _device(id:int, connected:bool):
	if page=="probe":
		probe.reset(id if connected else -1)
	stick = Vector2.ZERO
	journal.record("패드 %d  %s" % [id,Input.get_joy_name(id) if connected else "연결 종료"])

func _process(delta):
	elapsed_ui += delta
	hint_time -= delta
	queue_redraw()

func _physics_process(_delta):
	if page == "run":
		run_lab.tick(_delta)
		return
	if page != "play":
		return
	# Distribute fractional microseconds without accumulating rounding error.
	var rate := Engine.physics_ticks_per_second
	var previous := roundi(ticks * 1000000.0 / rate)
	ticks += 1
	var contact := -1 if scenario == 0 else clock.target - (1000 if scenario == 1 else 0)
	clock.advance(roundi(ticks * 1000000.0 / rate)-previous,contact,"예약 피격")

func go(next:String, selected:=0):
	page = next
	index = selected
	hint_time = 0.0
	queue_redraw()

func start():
	clock = Clock.new("LAB_0%d" % (scenario+1),RULES)
	clock.finished.connect(_finish)
	ticks = 0
	journal.record("%s  시작  /  %s" % [clock.stage_id,CASES[scenario]])
	go("play")

func _finish(result:Dictionary):
	journal.record("%s  %s  %.3f s  %s" % [result.stage_id,"성공" if result.success else "실패",clock.elapsed / 1e6,clock.failure_reason])
	go("result")

func _input(e:InputEvent):
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F2 and page=="home":
		open_probe()
		return
	if page=="probe":
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,KEY_ENTER]:
			go("home",4)
		elif e is InputEventJoypadButton or e is InputEventJoypadMotion:
			if e.device!=probe.device:
				if not e is InputEventJoypadButton or not e.pressed:
					return
				probe.reset(e.device)
			if e is InputEventJoypadButton and e.pressed and e.button_index==JOY_BUTTON_BACK:
				go("home",4)
				return
			if probe.receive(e,Controls.nintendo(e.device))>=0:
				journal.record("패드 %d  %s" % [e.device,probe.last])
		return
	if page=="run_setup" and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F2:
		open_weather()
		return
	if page=="run_setup" and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F4,KEY_F9] and run_lab.stage>0:
		run_lab.start(run_lab.fast)
		run_lab.shortcut(e.keycode)
		return
	if page=="run" and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_F3,KEY_F4,KEY_F5,KEY_F6,KEY_F7,KEY_F8,KEY_F9,KEY_F10]:
		run_lab.shortcut(e.keycode)
		return
	var playing := page=="play"
	if page=="run":
		playing = not run_lab.sim.clock.paused and run_lab.sim.clock.result.is_empty()
	var cmd := Controls.command(e,playing)
	if e is InputEventJoypadMotion:
		if e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:
			return
		var axis:int = e.axis
		if absf(e.axis_value)<0.33:
			stick[axis]=0
		if absf(e.axis_value)<0.65 or stick[axis]!=0:
			return
		stick[axis]=signf(e.axis_value)
		cmd = ("left" if e.axis_value<0 else "right") if axis==0 else ("up" if e.axis_value<0 else "down")
	elif e.is_pressed() and not e.is_echo():
		for direction in ["up","down","left","right"]:
			if e.is_action_pressed("ui_"+direction):
				cmd = direction
	if cmd!="":
		handle(cmd)
		get_viewport().set_input_as_handled()

func open_weather():
	if run_lab.stage<5:
		notice("06~08 스테이지에서 설정할 수 있어요.")
		return
	weather=run_lab.Weather.new(run_lab.stage,run_lab.fast)
	go("weather")

func handle(cmd:String):
	if cmd=="screen":
		settings.fullscreen = not settings.fullscreen
		save_screen()
		return
	if page=="run":
		run_lab.command(cmd)
		return
	if page=="play":
		if cmd=="pause":
			clock.paused = true
			journal.record("일시정지  %.3f s" % (clock.elapsed/1e6))
			go("pause")
		elif cmd=="action":
			if clock.elapsed < clock.safety or scenario!=0:
				notice("입력 확인  ·  모의 피격 비활성")
			else:
				clock.advance(0,clock.elapsed,"직접 입력")
		return
	if cmd in ["up","down"]:
		index = wrapi(index+(1 if cmd=="down" else -1),0,MENU[page].size())
		hint_time = 0
	elif cmd=="back" or (cmd=="pause" and page=="pause"):
		match page:
			"pause": resume()
			"home": index=5
			"weather": go("run_setup",5)
			"run_setup": go("modes",1)
			"setup","result": go("modes")
			"settings": go("home",2)
			"log": go("home",3)
			_: go("home")
	elif cmd in ["left","right","ok"]:
		var step := -1 if cmd=="left" else 1
		if page=="weather":
			if index<5: weather.change(index,step)
			elif cmd=="ok" and index==5: weather.values=weather.defaults.duplicate()
			elif cmd=="ok":
				if weather.save():
					go("run_setup",1)
					notice("별똥별 설정을 저장했어요.")
				else: notice("설정 저장 실패")
		elif page=="run_setup" and index==0:
			run_lab.fast = not run_lab.fast
		elif page=="run_setup" and index==2:
			run_lab.stage=wrapi(run_lab.stage+step,0,run_lab.names.size())
		elif page=="run_setup" and index==3:
			run_lab.limit_index=wrapi(run_lab.limit_index+step,0,3)
		elif page=="run_setup" and index==4:
			run_lab.icons = not run_lab.icons
		elif page=="setup" and index==0:
			scenario=wrapi(scenario+step,0,CASES.size())
		elif page=="settings" and index<3:
			match index:
				0: settings.fullscreen=not settings.fullscreen
				1: settings.size_index=wrapi(settings.size_index+step,0,Settings.SIZES.size())
				2: settings.show_fps=not settings.show_fps
			save_screen()
		elif cmd=="ok":
			choose()

func notice(message:String):
	hint=message
	hint_time=1.5

func save_screen():
	if settings.apply(get_window())!=OK:
		notice("설정 저장 실패")
	journal.record("화면 설정  %s  %s" % ["전체" if settings.fullscreen else "창",Settings.SIZES[settings.size_index]])

func resume():
	clock.paused=false
	journal.record("계속하기")
	go("play")

func choose():
	match page:
		"home":
			match index:
				0: go("modes")
				1: notice("통합 플레이는 8단계에서 연결합니다.")
				2: go("settings")
				3: go("log")
				4: open_probe()
				5: get_tree().quit()
		"modes":
			if index==0: go("setup",1)
			elif index==1: go("run_setup",1)
			elif index==2: get_tree().change_scene_to_file("res://modes/flappy/flight.tscn")
			elif index==3: get_tree().change_scene_to_file("res://modes/shooting/shooting.tscn")
			elif index==4: go("home")
		"run_setup":
			if index==1: run_lab.start(run_lab.fast)
			elif index==5: open_weather()
			else: go("modes",1)
		"setup":
			if index==1: start()
			else: go("modes")
		"pause":
			if index==0: resume()
			else:
				journal.record("테스트 중단")
				go("modes")
		"settings": go("home",2)
		"log": go("home",3)
		"result": go("modes")

func label(x:float,y:float,s:String,size:=30,color:=WHITE,bold:=false):
	draw_string(heavy if bold else font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func box(x:float,y:float,w:float,h:float,c:Color):
	draw_rect(Rect2(x,y,w,h),c)

func ship(p:Vector2):
	draw_set_transform(p,0,Vector2.ONE*1.4)
	draw_colored_polygon(PackedVector2Array([Vector2(-48,-6),Vector2(-100-9*sin(elapsed_ui*14),0),Vector2(-48,6)]),ICE)
	draw_colored_polygon(PackedVector2Array([Vector2(-54,-26),Vector2(65,2),Vector2(-46,21),Vector2(-33,0)]),WHITE)
	draw_colored_polygon(PackedVector2Array([Vector2(-44,19),Vector2(64,2),Vector2(-12,1)]),Color("5f86ab"))
	draw_colored_polygon(PackedVector2Array([Vector2(-16,-3),Vector2(22,-3),Vector2(-9,-11)]),DARK)
	draw_set_transform(Vector2.ZERO)

func _draw():
	if page=="run":
		return
	label(112,86,"H O    /    0 2     +     RUN LAB",22,ICE,true)
	if settings.show_fps:
		label(1600,86,"%d FPS" % Engine.get_frames_per_second(),23,WHITE,true)
	label(1750,86,"v"+str(ProjectSettings.get_setting("application/config/version")),23,SOFT)
	box(112,122,1696,2,Color("a1cce134"))
	if page=="probe":
		draw_probe()
		return
	if page=="play":
		draw_play()
	else:
		ship(Vector2(1280,477+sin(elapsed_ui)*7))
		draw_menu()
	box(112,962,1696,2,Color("a1cce134"))
	var help := "↑ ↓  이동       ← →  변경       Enter / A  선택       Esc / B  뒤로       F11  화면 모드"
	if page=="play":
		help="Space / A  모의 피격       Esc / +  일시정지       F11  화면 모드"
	label(112,1021,help,25,SOFT)
	if hint_time>0:
		label(115,937,hint,26,ICE)

func draw_menu():
	var y := 402
	if page=="home":
		label(105,269,"HOMEWARD",101,WHITE,true)
		label(106,368,"ODYSSEY",101,ICE,true)
	else:
		label(108,255,TITLES[page],60,WHITE,true)
		y=338
	match page:
		"run_setup":
			label(114,349,run_lab.descriptions[run_lab.stage],28,SOFT)
			label(114,407,"F2   별똥별 설정     F3   궤적     F4   지난 기록     F9   실패 분포" if run_lab.stage>0 else "Space / A   점프      F3   궤적 보기      F5   기록 저장",26,SOFT)
			y=424
		"weather":
			label(114,344,weather.id+"     /     ← → 조절     ·     Esc 취소",28,ICE)
			label(114,393,"유형별 0은 끄기  ·  전체 자동은 유형별 상한의 합  ·  회피 검사 적용",23,SOFT)
			y=424
		"setup":
			label(114,345,"카운트다운 %d초   /   안전 구간 %d초   /   목표 %d초" % [RULES.countdown_seconds,RULES.safety_seconds,RULES.target_seconds],28,SOFT)
			label(114,402,"직접 입력은 안전 구간 이후 Space / A로 실패를 시험합니다.",26,SOFT)
			label(114,452,"예약 피격은 목표 시점의 성공 우선 규칙을 자동 시험합니다.",26,SOFT)
			y=530
		"result","pause":
			label(114,368,"%s     %.3f s     /     %.4f%%" % [clock.stage_id,maxf(0,clock.elapsed/1e6),clock.progress()*100],34,SOFT)
			if page=="result":
				label(114,462,"성공   ·   목표 시간 도달" if clock.result.success else "실패   ·   "+clock.failure_reason,38,ICE)
			y=532
		"log":
			for i in journal.lines.size():
				label(115,319+i*38,journal.lines[i],24,SOFT)
			y=795
		"settings":
			label(115,735,"창 해상도는 창 모드에서 적용됩니다.",25,SOFT)
	for i in MENU[page].size():
		var selected:bool = i==index
		var row:String = MENU[page][i]
		var value := ""
		if page=="run_setup":
			if i==0:
				var data = run_lab.COURSE
				value = ("고속    %.0f px/s" % (data.base_speed*data.fast_ratio)) if run_lab.fast else ("일반    %.0f px/s" % data.base_speed)
			if i==2: value=run_lab.names[run_lab.stage]
			if i==3: value="%.1f ×" % run_lab.limits[run_lab.limit_index]
			if i==4: value="ON" if run_lab.icons else "OFF"
		if page=="weather" and i<5:
			var n=weather.values[weather.KEYS[i]]
			value="%.2f 초" % n if i==0 else ("자동" if i==4 and n==0 else "%d 개"%n)
		if page=="run_setup" and i==5: value="F2   ·   06 ~ 08"
		if page=="setup" and i==0:
			value=CASES[scenario]
		if page=="settings":
			match i:
				0: value="전체 화면" if settings.fullscreen else "창 모드"
				1: value="%d × %d" % [Settings.SIZES[settings.size_index].x,Settings.SIZES[settings.size_index].y]
				2: value="ON" if settings.show_fps else "OFF"
		var ink := DARK if selected else (SOFT if "예정" in row else WHITE)
		var compact:=page in ["weather","run_setup"]
		box(112,y,794,64 if compact else 74,ICE if selected else Color("132942cc"))
		label(144,y+48,row,29,ink)
		if value!="": label(500,y+48,value,28,ink)
		if selected: label(850,y+48,"›",37,DARK,true)
		y+=71 if compact else 82

func draw_play():
	var t := clock.elapsed/1e6
	var phase := "피격 대기" if scenario else "직접 입력 가능"
	if clock.elapsed<0: phase="카운트다운"
	elif clock.elapsed<clock.safety: phase="안전 구간"
	label(112,237,clock.stage_id+"    /    "+CASES[scenario],30,ICE)
	label(112,356,phase,56,WHITE,true)
	label(112,485,"%.3f" % t+" s",82,WHITE,true)
	label(112,566,"목표 %d초     ·     %.2f%%" % [RULES.target_seconds,clock.progress()*100],32,SOFT)
	ship(Vector2(208+clock.progress()*1480,735+sin(elapsed_ui*2)*7))
	box(112,819,1696,10,Color("365270"))
	box(112,819,1696*clock.progress(),10,ICE)

func open_probe():
	var ids:=Input.get_connected_joypads()
	probe.reset(-1 if ids.is_empty() else ids[0])
	journal.record("패드 진단  %s  /  %d대" % [Engine.get_architecture_name(),ids.size()])
	go("probe")

func draw_probe():
	label(108,242,"패드 진단",56,WHITE,true)
	var id:=probe.device
	var ids:=Input.get_connected_joypads()
	if not id in ids and not ids.is_empty():
		probe.reset(ids[0])
		id=probe.device
	var name:="인식된 패드가 없습니다. 패드 연결을 확인하세요."
	if id in ids:
		name=Input.get_joy_name(id)+("   /   Nintendo" if Controls.nintendo(id) else "   /   표준")
	label(112,320,name,30,ICE)
	label(112,385,"입력 확인   %d / 11      ·      %s" % [probe.seen.size(),probe.last],27,WHITE)
	for i in probe.NAMES.size():
		var column:=0 if i<3 else (1 if i<7 else 2)
		var row:=i if i<3 else (i-3)%4
		var x:=112+column*350
		var y:=442+row*95
		box(x,y,325,78,ICE if probe.seen.has(i) else Color("132942ee"))
		label(x+23,y+51,probe.NAMES[i],29,DARK if probe.seen.has(i) else WHITE)
	label(112,858,"A → 확인 / 액션     B → 취소     + → 일시정지",27,WHITE)
	label(112,908,"십자키와 왼쪽 스틱을 각각 네 방향으로 움직이세요.",25,SOFT)
	label(112,1018,"Esc / Enter / 패드 −   뒤로          %s     ·     연결 %d대" % [Engine.get_architecture_name(),ids.size()],25,SOFT)
