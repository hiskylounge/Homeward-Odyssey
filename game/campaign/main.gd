extends Node
const Outline=preload("res://campaign/outline.gd")
const ChapterView = preload("res://campaign/chapter_view.gd")
const Journey = preload("res://campaign/journey.gd")
const Player = preload("res://core/map_player.gd")
const Registry = preload("res://core/map_registry.gd")
const Trial = preload("res://campaign/trial_registry.gd")
const MAP_LINKS = "res://data/story/map_links.json"
const PlayRecord=preload("res://campaign/play_record.gd")
const EXPLORE=-1
const PLANET_RUN={"key":"PLANET-RUN","mode":"RUN","label":"일반 행성 탐험"}
var record=PlayRecord.new()
var registry=Registry.new()
var links_path=MAP_LINKS
var trip
var active
var page
var stack
var generation=0
var first
var font=SystemFont.new()

func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	title()

func _draw_background(canvas):
	var rng=RandomNumberGenerator.new()
	rng.seed=73
	for i in 210:
		canvas.draw_circle(Vector2(rng.randf()*1920,rng.randf()*1080),rng.randf_range(0.6,2.1),Color(0.7,0.8,1,rng.randf_range(.1,.65)))
	for i in 3:
		canvas.draw_arc(Vector2(1760,890),400+i*110,0,TAU,160,Color("3c4261"),2,true)

func label(value,size,color):
	var line=Label.new()
	line.text=value
	line.add_theme_font_override("font",font)
	line.add_theme_font_size_override("font_size",size)
	line.add_theme_color_override("font_color",Color(color))
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(line)
	return line

func screen(tag,heading,body):
	generation+=1
	if page:
		page.hide()
		page.queue_free()
	first=null
	page=ColorRect.new()
	page.color=Color("101328")
	page.size=Vector2(1920,1080)
	add_child(page)
	page.draw.connect(_draw_background.bind(page))
	stack=VBoxContainer.new()
	page.add_child(stack)
	stack.position=Vector2(178,120)
	stack.size=Vector2(1510,0)
	stack.add_theme_constant_override("separation",18)
	label(tag,25,"85dfda")
	label(heading,62,"f1eeff")
	label(body,32,"c2c8e3").custom_minimum_size.y=126

func option(value,callback,blocked=false):
	var button=Button.new()
	button.text=value
	button.disabled=blocked
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_override("font",font)
	button.add_theme_font_size_override("font_size",29)
	button.custom_minimum_size.y=72
	for key in ["normal","hover","pressed","focus"]:
		var style=StyleBoxFlat.new()
		style.bg_color=Color("242942") if key=="normal" else Color("343c60")
		style.content_margin_left=26
		style.border_width_left=4
		style.border_color=Color("81e2d8") if key=="focus" else Color("556282")
		if key=="focus": style.draw_center=false
		button.add_theme_stylebox_override(key,style)
	stack.add_child(button)
	button.pressed.connect(invoke.bind(generation,callback))
	if not first and not blocked:
		first=button
		button.grab_focus()

func invoke(token,callback):
	if token==generation and not active: callback.call()

func title():
	trip=Journey.new()
	screen("HOMEWARD    /    ODYSSEY","귀로","항해 기록은 장면을 진행할 때 자동으로 저장됩니다.")
	if trip.source.error:
		label(trip.source.error,26,"ffc58a")
		option("데이터 다시 읽기",title)
		option("종료",func(): get_tree().quit())
		return
	var exists=FileAccess.file_exists(trip.path)
	if trip.restore():
		option("이어하기     ·     "+trip.book[trip.state.node].title,resume_trip)
		option("항해 일지",history.bind(0,true))
	elif exists:
		label("저장 파일을 읽을 수 없습니다. 새 게임을 시작하면 기존 기록을 덮어씁니다.",24,"ffc58a")
	option("새 게임",confirm_new if exists else begin.bind("P01"))
	if OS.is_debug_build():
		option("개발용 진행 테스트",trials)
		option("플레이 기록    ·    회차별 보기",play_records.bind(title))
	option("종료",func(): get_tree().quit())

func play_records(back,selected=""):
	if not OS.is_debug_build(): return
	var files=PlayRecord.files()
	var index=files.find(selected) if selected else 0
	var caption="아직 기록이 없습니다. 본편이나 개발용 진행 테스트를 시작하면 회차별로 기록합니다."
	if index<0:
		caption="이 회차의 상세 기록을 찾을 수 없습니다. 다른 회차는 전체 기록에서 볼 수 있습니다."
	elif files:
		var mode="본편" if files[index].ends_with("_story.txt") else "개발용 진행 테스트"
		caption="%s    ·    %s    ·    %d / %d회차    ·    최신순"%[mode,files[index],index+1,files.size()]
	screen("HOMEWARD    /    PLAYTEST","플레이 기록",caption)
	stack.position=Vector2(126,56)
	stack.size=Vector2(1660,0)
	stack.add_theme_constant_override("separation",10)
	stack.get_child(1).add_theme_font_size_override("font_size",46)
	stack.get_child(2).custom_minimum_size.y=48
	if index<0 and files:
		option("전체 기록 보기",play_records.bind(back))
	elif files:
		var text=RichTextLabel.new()
		text.custom_minimum_size.y=485
		text.selection_enabled=true
		text.add_theme_font_override("normal_font",font)
		text.add_theme_font_size_override("normal_font_size",25)
		var report=FileAccess.get_file_as_string(PlayRecord.ROOT.path_join(files[index]))
		var blocks=report.split("\n[#")
		blocks.reverse()
		for i in blocks.size()-1:
			var heading=blocks[i].get_slice("\n",0)
			text.push_color(Color("85dfda"))
			text.add_text("[#"+heading)
			text.pop()
			text.add_text(blocks[i].substr(heading.length())+"\n")
		if blocks.size()==1: text.add_text("기록을 읽을 수 없습니다.")
		stack.add_child(text)
		if index+1<files.size(): option("이전 회차",play_records.bind(back,files[index+1]))
		if index>0: option("다음 회차",play_records.bind(back,files[index-1]))
		option("기록 폴더 열기",func(): OS.shell_open(ProjectSettings.globalize_path(PlayRecord.ROOT)))
	option("돌아가기",back)

func resume_trip():
	record.begin(trip,true)
	show_scene()

func confirm_new():
	screen("HOMEWARD    /    ODYSSEY","새 항해","기존 본편 저장 기록을 덮어쓸까요?")
	option("돌아가기",title)
	option("처음부터 시작",begin.bind("P01"))

func trials():
	if not OS.is_debug_build(): return
	trip=Journey.new(true)
	screen("DEVELOPMENT    /    본편 저장과 분리","진행 테스트","구간 선택 시 시험 기록만 초기화됩니다. 조작 구간은 직접 플레이하거나 결과를 모의 처리할 수 있습니다.")
	stack.add_theme_constant_override("separation",10)
	stack.get_child(2).custom_minimum_size.y=94
	if trip.restore(): option("시험 이어하기     ·     "+trip.book[trip.state.node].title,resume_trip)
	for row in [["P01","프롤로그부터 엔딩까지"],["A1-01","1막    고독한 우주"]]:
		option(row[1],begin.bind(row[0]))
	option("2막    동행 선택과 항해",equipment_trial)
	option("3막    자유 여행 ① · 조사 · 자유 여행 ②",later_trial.bind("A3-01"))
	option("4막    자유 여행 ① · ② · ③",later_trial.bind("A4-01"))
	option("4막    귀환 항로별 확인",late_routes)
	option("타이틀",title)

func equipment_trial():
	screen("TEST    /    2막","처음 발견한 장치","프롤로그에서 얻은 장치 한 개를 선택합니다. 이후에는 본편과 같은 규칙을 따릅니다.")
	for i in trip.arc.cfg.gear.size():
		var gear=trip.arc.cfg.gear[i]
		option(trip.arc.cfg.gear_names[i],begin.bind("A2-01",{gear:true,"initial_system":gear}))
	option("돌아가기",trials)

func later_trial(node):
	screen("TEST    /    자유 여행","동행 상태","나침반과 연료 5개로 시작합니다. 이전 막의 사건 기록과 성향 점수는 비어 있습니다.")
	option("동행 중",chapter_start.bind(node,"A"))
	option("미합류",chapter_start.bind(node,"C"))
	option("돌아가기",trials)

func late_routes():
	screen("TEST    /    4막 ③","귀환 항로","군체 통과 직후부터 시작합니다. 나침반과 연료 5개가 있으며 이전 막의 사건 기록은 없습니다.")
	option("A    동료의 도움으로 좌표 확보    ·    3회",chapter_start.bind("A4-11","A"))
	option("B    동행 후 혼자 탈출    ·    4회",chapter_start.bind("A4-11","B"))
	option("C    처음부터 단독 항해    ·    4회",chapter_start.bind("A4-11","C"))
	option("돌아가기",trials)

func chapter_start(node,path):
	if not trip.preview: return
	if trip.chapter_start(node,path):
		record.begin(trip)
		show_scene()
	else: label(trip.problem,26,"ffc58a")

func route_trials():
	screen("DEVELOPMENT    /    4막","자유 여행","동행 여부에 따라 두 번째 항로에서 사건 선택지가 달라집니다.")
	for id in ["NAV","NAV2"]:
		for joined in [true,false]:
			var nameplate = "① 첫 대면 전" if id=="NAV" else "② 기계 행성으로"
			option(nameplate+("    /    동행 중" if joined else "    /    미합류"),begin.bind(id,{"joined":joined,"together":joined}))
	option("돌아가기",trials)

func begin(id,flags={}):
	if trip.start(id,flags):
		record.begin(trip)
		show_scene()
	else: label(trip.problem,26,"ffc58a")

func show_scene(note="",offset=0,retry=false):
	var state=trip.state
	if record.warning: note+="  "+record.warning
	if state.has("run") and state.node!="A2-01":
		show_passage(note,offset)
		return
	var scene=trip.book[state.node]
	var tag=("TEST    /    " if trip.preview else "")+"HOMEWARD    /    "+state.node
	if trip.voyage.routes.has(state.node):
		tag+="    ·    %d / %d"%[state.visited.size(),trip.voyage.routes[state.node].count]
		if state.flags.has("joined"): tag+="    ·    동행 중" if state.flags.joined else "    ·    미합류"
	if state.has("fuel"): tag+="    ·    연료 %d / %d"%[state.fuel,trip.voyage.policy.fuel_trial.capacity]
	var body=scene.body
	if state.node in ["P02","P03-RUN"]: body+="\n이동  ← → 또는 A D      /      점프  Space      /      공중에서 한 번 더 누르면 이단 점프"
	if state.flags.get("stabilizer",false): body=scene.get("stable",body)
	if scene.has("view"):
		var chapter="2막    /    만남" if state.node=="A2-01" else "1막    /    고독한 우주      ·      %s / 13"%state.node.right(2)
		tag=("TEST    /    " if trip.preview else "")+chapter
		if state.flags.has("initial_system"):
			for device in trip.book["P03-OPEN"].options:
				if state.flags.get(device.system,false): tag+="      ·      "+device.label
	if state.node=="NAV_ACT2":
		body="성간 나침반으로 항로를 선택한다." if state.flags.compass else "나침반이 없다. 미확인 항로로 자동 출발한다."
		if state.flags.compass and state.costs.values().min()>state.fuel:
			body="연료가 부족합니다. 일반 행성에서 연료를 확보할 수 있습니다." if trip.can_explore() else "출발할 수 있는 항로가 없습니다. 구조 분기 연결 전까지 시험을 중지합니다."
	if state.message: body=state.message+"\n"+body
	if scene.options.is_empty() and not trip.voyage.routes.has(state.node): body+="\n현재 연결된 구간은 여기까지입니다."
	screen(tag,scene.title,body)
	if scene.has("view"):
		page.add_child(ChapterView.new(scene.view))
		stack.position=Vector2(178,490)
		stack.add_theme_constant_override("separation",10)
		stack.get_child(1).add_theme_font_size_override("font_size",47)
		stack.get_child(2).custom_minimum_size.y=98
	if note: label(note,26,"ffc58a")
	var options=trip.options()
	if trip.preview and not state.flags.has("joined") and options.size()==1 and trip.voyage.routes.get(options[0].target,{}).get("requires_companion_state",false):
		option("시험 동행 상태 선택",route_trials)
		options=[]
	var end=mini(offset+4,options.size())
	for i in range(offset,end):
		var opt=options[i]
		var caption="다시 도전한다" if retry else opt.label
		if opt.has("hint"): caption+="     ·     "+opt.hint
		if opt.mode: caption+="     /     "+opt.mode
		option(caption,choose.bind(i),opt.get("blocked",false))
	if options.size()>4:
		option("다른 후보 보기    ·    %d / %d"%[offset/4+1,ceili(options.size()/4.0)],show_scene.bind("",end%options.size()))
	if trip.can_explore():
		option("일반 행성 탐험    /    RUN    ·    1회 가능",choose.bind(EXPLORE))
	option("항해 기록",history.bind(0))
	option("타이틀",title)

func history(offset,from_title=false):
	var logbook=trip.state.log
	screen("HOMEWARD    /    LOG","항해 기록","최근 선택부터 표시합니다." if logbook else "아직 기록된 선택이 없습니다.")
	stack.position.y=70
	stack.add_theme_constant_override("separation",10)
	stack.get_child(2).custom_minimum_size.y=60
	for i in range(offset,mini(offset+5,logbook.size())):
		var row=logbook[-1-i]
		label(row.node+"   ·   "+row.choice+("   /   "+row.result if row.result else ""),24,"d9dffa")
	if offset+5<logbook.size(): option("이전 기록",history.bind(offset+5,from_title))
	if offset>0: option("최근 기록",history.bind(offset-5,from_title))
	if OS.is_debug_build():
		option("플레이 기록",play_records.bind(history.bind(offset,from_title),PlayRecord.filename(trip.state)))
	option("복귀",title if from_title else show_scene)

func planet_trial():
	var planet=trip.voyage.policy.exploration.resources[int(trip.state.planet)]
	var cfg=trip.voyage.policy.exploration
	var bands=["시작 0"]
	for j in cfg.thresholds.size():
		bands.append("%d%%  +%d"%[cfg.thresholds[j],planet.rewards[j+1]])
	screen("TEST    /    PLANET-RUN","일반 행성 탐험","자원 %s    ·    %s\n착륙 비용 없음    ·    탐험 종료 후 재진입 불가    ·    다음 항로로 출발하면 이 행성을 떠납니다."%[planet.name,"    /    ".join(bands)])
	option("시험 맵 실행",launch.bind(EXPLORE,"RUN_TRIAL",Trial.new()))
	option("등록 맵 실행",launch_registered.bind(EXPLORE,PLANET_RUN))
	option("진행도별 결과 시험",planet_samples)
	option("돌아가기",show_scene)

func planet_samples():
	screen("TEST    /    PLANET-RUN","진행도별 결과 시험","모의 결과도 시험 기록에 반영됩니다.")
	for percent in [0]+trip.voyage.policy.exploration.thresholds:
		option("%d%%    /    "%percent+("완주" if percent==100 else "실패"),finish_planet.bind(percent==100,float(percent),100.0))
	option("돌아가기",planet_trial)

func finish_planet(success,seconds,duration,details=""):
	var before=record.capture(trip,EXPLORE)
	var saved=trip.explore(success,seconds,duration)
	if not details: details="진행도 모의 처리"
	record.write(trip,before,"행성 탐험" if saved else "탐험 미반영",details if saved else trip.problem)
	show_scene("" if saved else trip.problem)

func choose(i):
	if active: return
	if i==EXPLORE:
		if not trip.can_explore(): return
		if trip.preview: planet_trial()
		else: launch_registered(i,PLANET_RUN)
		return
	var opt=trip.options()[i]
	if opt.mode=="":
		apply_choice(i)
		return
	if trip.preview:
		if opt.has("fallback"):
			screen("TEST    /    "+opt.key,opt.mode,opt.label+"\n본편에 등록된 맵을 실행합니다. 연결 항목이 비어 있으면 임시 맵으로 진행합니다.")
			option("플레이 시작",launch_registered.bind(i,opt))
		else:
			screen("TEST    /    "+opt.key,opt.mode,opt.label+"\n시험 맵은 연습용입니다. 등록 맵은 본편에 연결한 맵을 사용합니다. 진행 기록은 시험용으로 저장됩니다.")
			option("시험 맵 실행",launch.bind(i,opt.mode+"_TRIAL",Trial.new()))
			option("등록 맵 실행",launch_registered.bind(i,opt))
		option("성공 결과 모의 처리",apply_choice.bind(i))
		option("실패 결과 모의 처리",apply_choice.bind(i,false))
		option("돌아가기",show_scene)
		return
	launch_registered(i,opt)

func map_error(i,message):
	record.write(trip,record.capture(trip,i),"맵 실행 오류",message)
	show_scene(message)

func launch_registered(i,opt):
	# Read at launch time so a newly registered link works without restarting F5.
	var file=FileAccess.open(links_path,FileAccess.READ)
	if not file:
		map_error(i,"맵 연결 파일을 열 수 없습니다.  "+links_path)
		return
	var links=JSON.new()
	if links.parse(file.get_as_text())!=OK:
		map_error(i,"map_links.json  ·  %d행  ·  %s" % [links.get_error_line(),links.get_error_message()])
		return
	if not links.data is Dictionary:
		map_error(i,"map_links.json의 최상위 값은 JSON 객체여야 합니다.")
		return
	var id=links.data.get(opt.key,"")
	if not id is String:
		map_error(i,"map_links.json  ·  "+opt.key+"의 맵 ID는 문자열이어야 합니다.")
		return
	id=id.strip_edges()
	if id=="":
		if not opt.key in ["P-02","P-03"]:
			launch(i,opt.mode+"_TRIAL",Trial.new(opt.get("fallback",{})))
			return
		map_error(i,"등록 맵 연결 대기    ·    "+opt.key+"    /    "+opt.mode+"    ·    현재 위치가 저장되었습니다.")
		return
	launch(i,id,registry)

func launch(i,id,store):
	if active: return
	if i==EXPLORE and not trip.can_explore(): return
	var opt=PLANET_RUN if i==EXPLORE else trip.options()[i]
	if id.get_slice("_",0)!=opt.mode or (store==registry and not Registry.valid_id(id)):
		map_error(i,"맵 번호와 모드를 확인하세요.  "+id)
		return
	generation+=1
	page.hide()
	var player=Player.new()
	active=player
	add_child(player)
	player.finished.connect(returned.bind(player,id,trip.state.node,i),CONNECT_ONE_SHOT)
	var problem=player.play_id(id,store)
	if problem:
		player.queue_free()
		active=null
		map_error(i,problem)
	else:
		record.write(trip,{},"맵 시작",id+"  ·  "+opt.label)

# TEMP: remove this handler after campaign flow testing.
func _input(event):
	if not OS.is_debug_build() or not active or not active.playing: return
	if not event is InputEventKey or event.keycode not in [KEY_ENTER,KEY_KP_ENTER]: return
	get_viewport().set_input_as_handled()
	if not event.pressed or event.echo: return
	# Use MapPlayer's normal completion path, including exploration rewards.
	if active.d.mode==0:
		active.model.clock.result={"success":true}
	else:
		active.model.outcome="success"
	active.set_meta("instant_clear",true)
	active.back()

func returned(result,player,id,origin,i):
	if not is_instance_valid(player) or player!=active: return
	active=null
	var method="Enter 즉시 클리어" if player.has_meta("instant_clear") else "직접 플레이"
	var details="맵  "+id+" · "+method
	if typeof(result.get("seconds")) in [TYPE_FLOAT,TYPE_INT]: details+=" · %.2f초"%result.seconds
	if not result.get("aborted",false):
		details+=" · 성공" if result.get("success",false) else " · 실패"
	if result.get("reason","") not in ["","success"]: details+=" · "+str(result.reason)
	player.queue_free()
	if result.get("map_id")!=id or origin!=trip.state.node or not result.get("success") is bool or not result.get("aborted") is bool:
		record.write(trip,{},"결과 불일치",details)
		show_scene.call_deferred("요청과 결과가 달라 진행을 보류했습니다.")
	elif result.aborted:
		record.write(trip,record.capture(trip,i),"Esc 중단",details)
		show_scene.call_deferred("플레이 중단   ·   진행 상태를 유지합니다.")
	elif i==EXPLORE:
		if player.model.clock.result.is_empty() or typeof(result.get("seconds")) not in [TYPE_FLOAT,TYPE_INT]:
			record.write(trip,record.capture(trip,i),"탐험 결과 오류",details)
			show_scene.call_deferred("탐험 결과를 확인할 수 없습니다.")
		else:
			finish_planet.call_deferred(result.success,result.seconds,player.d.duration,details)
	else:
		apply_choice.call_deferred(i,result.success,details)

func apply_choice(i,success=true,details=""):
	var before=record.capture(trip,i)
	if before and not details and trip.options()[i].mode:
		details="성공 모의 처리" if success else "실패 모의 처리"
	if not success and (trip.state.node.begins_with("A1-") or trip.state.node in ["P02","P03-RUN"]):
		record.write(trip,before,"실패 · 재도전",details)
		show_scene("이 구간의 처음부터 다시 도전할 수 있습니다.",0,true)
		return
	if not success and not trip.state.has("run") and not trip.options()[i].has("port"):
		record.write(trip,before,"실패 · 미확정",details)
		show_scene("플레이 실패   ·   결과 미확정")
		return
	var origin=trip.state.node
	if not trip.resolve(origin,i,success):
		record.write(trip,before,"진행 보류",trip.problem)
		show_scene(trip.problem)
		return
	record.write(trip,before,"맵 결과" if details else "선택",details)
	if origin=="P03-FOUND":
		look_up()
	else:
		show_scene()

func look_up():
	screen("","","")
	stack.hide()
	page.draw.connect(draw_horizon.bind(page))
	var token=generation
	await get_tree().create_timer(trip.book[trip.state.node].hold_seconds).timeout
	if token==generation and not active and trip.state.node=="P03-RUN":
		launch_registered(0,trip.options()[0])

# Temporary silent cut. Replace only this drawing when the panorama is ready.
func draw_horizon(canvas):
	for i in 64:
		var tint=Color("18142f").lerp(Color("de9baf"),pow(i/63.0,2.4))
		canvas.draw_rect(Rect2(0,i*10,1920,10),tint)
	var rng=RandomNumberGenerator.new()
	rng.seed=210
	for i in 100:
		canvas.draw_rect(Rect2(rng.randi_range(0,1920),rng.randi_range(0,410),3,3),Color("efddff90"))
	canvas.draw_circle(Vector2(780,450),68,Color("ffdec8"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,520),Vector2(220,555),Vector2(370,470),Vector2(410,480),Vector2(590,576),Vector2(980,594),Vector2(1310,540),Vector2(1530,580),Vector2(1740,455),Vector2(1920,535),Vector2(1920,1080),Vector2(0,1080)]),Color("87648e"))
	# Broken rear fin, hull and cockpit above the distant ridge.
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(960,592),Vector2(989,565),Vector2(971,503),Vector2(999,512),Vector2(1050,554),Vector2(1130,554),Vector2(1150,534),Vector2(1196,534),Vector2(1230,552),Vector2(1290,566),Vector2(1310,578),Vector2(1250,600),Vector2(1040,630)]),Color("29213f"))
	canvas.draw_line(Vector2(1132,561),Vector2(1120,506),Color("29213f"),5)
	canvas.draw_line(Vector2(1168,541),Vector2(1196,541),Color("e6ac98"),4)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,582),Vector2(360,620),Vector2(740,655),Vector2(1260,574),Vector2(1580,604),Vector2(1920,555),Vector2(1920,1080),Vector2(0,1080)]),Color("563e70"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,658),Vector2(290,696),Vector2(595,793),Vector2(1180,708),Vector2(1450,718),Vector2(1920,851),Vector2(1920,1080),Vector2(0,1080)]),Color("392b56"))
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(0,925),Vector2(300,842),Vector2(650,880),Vector2(900,960),Vector2(1420,885),Vector2(1920,800),Vector2(1920,1080),Vector2(0,1080)]),Color("231c3c"))

func show_passage(note,offset):
	var s=trip.state
	var r=s.run
	var scene=trip.arc.present(s)
	var tag=("TEST    /    " if trip.preview else "")+["","","2막   만남","3막   의문과 불안","4막   진실과 갈등","5막   귀환"][int(r.act)]
	if s.has("fuel"):
		tag+="      ·      연료 %d / %d      ·      자유 여행 완료 %d회"%[s.fuel,trip.arc.cfg.capacity,r.completed]
		tag+="      ·      동행 중" if s.flags.together else "      ·      단독"
	if s.node=="COMMS" or s.node in ["E01","E02","E03"]: tag+="      ·      선내 교신"
	if trip.arc.cfg.legs.has(s.node): tag+="      ·      "+trip.book[s.node].title
	if s.node=="SUMMARY": tag="HOMEWARD    /    항해 결산"
	elif s.node.begins_with("END-"): tag="HOMEWARD    /    에필로그"
	screen(tag,scene.title,scene.body)
	stack.position=Vector2(126,72)
	stack.size=Vector2(1220,1000)
	stack.add_theme_constant_override("separation",12)
	stack.get_child(1).add_theme_font_size_override("font_size",49)
	stack.get_child(2).custom_minimum_size.y=100
	page.add_child(Outline.new(scene.icon))
	if s.message and s.node!="SUMMARY": label(s.message,24,"ffcf93")
	if note: label(note,24,"ffcf93")
	if s.node=="SUMMARY":
		option("새로운 여행",trials if trip.preview else confirm_new)
	var opts=trip.options()
	var help=[]
	if opts.any(func(o):return o.mode=="RUN") or trip.can_explore(): help.append("RUN   점프 두 번 가능")
	if opts.any(func(o):return o.mode=="FLAPPY"): help.append("FLAPPY   상승")
	if opts.any(func(o):return o.mode=="SHOOTING"): help.append("SHOOTING   상승과 발사")
	if help: label("Space    /    "+"      ·      ".join(help),22,"a7dedb")
	var end=mini(offset+4,opts.size())
	for i in range(offset,end):
		var o=opts[i]
		var caption=o.label
		if o.has("hint"): caption+="   ·   "+o.hint
		if o.mode: caption+="    /    "+o.mode
		option(caption,choose.bind(i),o.get("blocked",false))
	if opts.size()>4: option("다른 선택지",show_scene.bind("",end%opts.size()))
	if trip.can_explore():
		var resource=trip.voyage.policy.exploration.resources[int(s.planet)]
		option("행성 탐험    /    RUN    ·    자원 %s    ·    최대 +%d    ·    1회"%[resource.name,resource.rewards[-1]],choose.bind(EXPLORE))
	if OS.is_debug_build() and (s.node=="SUMMARY" or s.node.begins_with("END-")):
		option("이번 회차 플레이 기록    ·    #%04d"%record.number,play_records.bind(show_scene,PlayRecord.filename(s)))
	option("우주선 상태 및 항해 일지",status)
	option("타이틀",title)

func status():
	var s=trip.state
	var r=s.run
	var systems=[]
	for i in trip.arc.cfg.gear.size():
		var k=trip.arc.cfg.gear[i]
		if s.flags.get(k,false): systems.append(trip.arc.cfg.gear_names[i])
		if r.locked.has(k): systems.append(trip.arc.cfg.gear_names[i]+" (해체)")
	screen("HOMEWARD    /    LOG","이번 항해",trip.arc.summary(s))
	label("장치    ·    "+("없음" if not systems else "   /   ".join(systems)),28,"ffcf93")
	label("주요 성향    ·    "+("  /  ".join(trip.arc.events.leaders(r)) if r.recent else "형성 중"),27,"a7dedb")
	if r.plan: label("약속    ·    "+{"exp":"회수선 접선","machine":"기계 신체 전환","rock":"성역 정착"}[r.plan],26,"c2c8e3")
	if trip.preview:
		label(str(r.traits)+"\n"+str(r.marks.keys()),21,"c2c8e3")
	option("항해 일지",history.bind(0))
	option("돌아가기",show_scene)
