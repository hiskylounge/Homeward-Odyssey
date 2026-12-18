extends "res://modes/flappy/display.gd"

const Controls = preload("res://core/controls.gd")
const Motion = preload("res://modes/flight/motion.gd")
const Defaults = preload("res://data/flight.tres")
var CONFIG = "user://flight.json"
var LAST = "user://flight_last.json"
var STATS = "user://flight_stats.json"
const FLEETS="user://shooting_fleets.json"
var fleet_saved={}
var settings = preload("res://core/settings.gd").new()
const Planner=preload("res://modes/flight/planner.gd")
var live_stage={}
var playback_data={}
var demo={}
var routes=[]
var chosen=0
var fraction=0.0
var loop_from=-1
var loop_to=-1
var tick := 0
var presses := []
var last := {}
var stats := {}
var replay := false
var cursor := 0
var frozen := 0.0
var bins := [0,0,0]
var pending := 0
var live_config := {}
var live_speed := false
var auto := false

func read_json(path:String)->Dictionary:
	if FileAccess.file_exists(path):
		var value = JSON.parse_string(FileAccess.get_file_as_string(path))
		if value is Dictionary: return value
	return {}

func save_json(path:String,value:Dictionary)->bool:
	var file = FileAccess.open(path,FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(value))
	file.close()
	return true

func _ready():
	Engine.max_fps = 60
	settings.read_settings()
	settings.apply(get_window(),false)
	var args = OS.get_cmdline_user_args()
	if "--flight-test" in args or "--flappy" in args: shooting=false
	if shooting:
		CONFIG="user://shooting.json"
		LAST="user://shooting_last.json"
		STATS="user://shooting_stats.json"
	fleet_saved=read_json(FLEETS)
	stage = load_stage(7 if shooting else 9)
	tuning = Defaults.duplicate(true)
	if shooting: tuning.enable_shooting()
	tuning.restore(load_settings())
	stats = read_json(STATS)
	last = read_json(LAST)
	setup_art()
	fast = "--fast" in args
	for i in range(1,13):
		if "--stage%d"%i in args: stage=load_stage(i)
	reset()
	if not get_tree().has_meta("flight_boot"):
		get_tree().set_meta("flight_boot",true)
		for arg in args:
			if arg in ["--run","--run-normal","--run-fast","--probe","--meteors","--rain","--rain-fast","--obstacles","--rocks","--rocks-fast","--hills","--hills-fast","--terrain","--home"]:
				get_tree().change_scene_to_file.call_deferred("res://main.tscn")
				return
	if "--flight-test" in args or "--shoot-test" in args:
		tuning.restore()
		start()
		auto = true
		if shooting:
			m.combat.enabled="--dodge" not in args
			presses=Planner.plan(stage,tuning.values,fast,int(m.combat.enabled))
			return
		presses=Planner.plan(stage,tuning.values,fast,0 if "--upper" in args else (2 if "--alternate" in args else 1))

func load_stage(n):
	var data=read_json(stage_path(n))
	if shooting and data.has("base"):
		var original=read_json(stage_path(int(data.base)))
		original.merge(data,true)
		data=original
	if data.get("enemy")=="machine" and fleet_saved.has(data.id) and "--shoot-test" not in OS.get_cmdline_user_args():
		var counts=fleet_saved[data.id]
		if counts is Array and counts.size()==4 and counts.all(func(v):return (v is float or v is int) and v>=0 and v<=30) and counts[3]>=1 and counts[3]<=6:
			data.fleet=counts.map(func(x):return int(x))
	return data

func fleet_input(key,ok,back,direction):
	if back or key==KEY_C:
		menu()
		return
	fleet_row=posmod(fleet_row+int(key==KEY_DOWN)-int(key==KEY_UP),4)
	if direction:
		var min_value=1 if fleet_row==3 else 0
		var max_value=6 if fleet_row==3 else 30
		fleet_edit[fleet_row]=clampi(fleet_edit[fleet_row]+direction,min_value,max_value)
		fleet_original=false
	if key==KEY_D:
		fleet_edit=Fleet.defaults(stage)
		fleet_original=true
	if key in [KEY_1,KEY_2,KEY_3,KEY_4]:
		fleet_edit=[[6,0,0,1],[0,8,0,1],[0,0,8,1],[3,4,3,2]][key-KEY_1].duplicate()
		fleet_original=false
	if not ok: return
	if not fleet_original and not fits_fleet():
		notify("등장 수를 줄이거나 동시 상한을 높여 주세요")
		return
	var updated=fleet_saved.duplicate(true)
	if fleet_original: updated.erase(stage.id)
	else: updated[stage.id]=fleet_edit.duplicate()
	if not save_json(FLEETS,updated):
		notify("저장 실패")
		return
	fleet_saved=updated
	stage=load_stage(int(stage.id.right(2)))
	demo={}
	routes.clear()
	menu()
	notify("함선 설정 저장 완료")

func stage_path(n):
	return ("res://data/shooting%02d.json" if shooting else "res://data/flappy%02d.json")%n

func load_settings():
	if shooting and not FileAccess.file_exists(CONFIG): return read_json("user://flight.json")
	return read_json(CONFIG)

func reset():
	m = Motion.new(stage,tuning.values,fast)
	if shooting and replay: m.combat.enabled=playback_data.get("attack",true)
	texture_repeat=CanvasItem.TEXTURE_REPEAT_ENABLED if m.field.canyon else CanvasItem.TEXTURE_REPEAT_DISABLED
	tick = -int(stage.countdown*60)
	count = int(stage.countdown)
	cursor = 0
	pending = 0
	bins = [0,0,0]
	frozen = 0
	dim=0
	blur.visible=false
	age=0
	trace.clear()

func menu():
	if replay:
		tuning.restore(live_config)
		fast = live_speed
		stage = live_stage
	loop_from=-1
	loop_to=-1
	play_rate=2
	fraction=0
	replay = false
	review = ""
	mode="menu"
	reset()

func start():
	menu()
	if m.hunt and "--shoot-test" not in OS.get_cmdline_user_args():
		stage=stage.duplicate(true)
		stage.seed=randi()
		reset()
	mode="play"
	presses=[]
	demo={}
	toast=""

func record()->Dictionary:
	var data={"stage":stage,"fast":fast,"config":tuning.values.duplicate(),"inputs":presses.duplicate(),
	"elapsed":m.t,"progress":m.t/m.target,"outcome":m.outcome,"position":[m.x+m.vx*m.t,m.y],
	"contact":[m.contact.x,m.contact.y],"velocity":m.vy,"bins":bins.duplicate(),"min_gap":m.min_gap,"hits":m.hit_ids,"closest_x":m.field.closest_x}
	if shooting:
		if stage.has("fleet"): data.spawned=m.hunt.counts.duplicate()
		if m.machine:
			data.machines={"kills":m.hunt.kills,"fired":m.hunt.emitted,"escaped":m.hunt.escaped,"paths":m.hunt.choices,"broken":m.hunt.broken}
		elif m.hunt:
			data.predators={"kills":m.hunt.kills,"blocked":m.hunt.blocked,"escaped":m.hunt.escaped,"choices":m.hunt.choices}
		if stage.has("extra") and not stage.has("fleet"): data.extra_count=m.hunt.extra_count
		data.attack=m.combat.enabled
		data.events=m.combat.events.duplicate(true)
		data.destroyed=m.combat.destroyed.duplicate()
	return data

func finish():
	mode="freeze"
	if replay: return
	if auto:
		print("SHOOT TEST " if shooting else "FLIGHT TEST ",m.outcome," ",m.t," ",m.vx," destroyed=",m.combat.destroyed.size() if shooting else 0," hunters=", [m.hunt.spawned,m.hunt.kills,m.hunt.blocked,m.hunt.escaped] if m.hunt else [])
		get_tree().quit(0 if m.outcome=="success" else 1)
		return
	last = record()
	var key = stage.id+(" "+str(stage.fleet) if stage.has("fleet") else "")+" · "+speed_name()+" · "+str(JSON.stringify(tuning.values).md5_text()).left(6)
	var row = stats.get(key,{"config":tuning.values.duplicate(),"runs":0,"success":0,"top":0,"bottom":0,"gate":0,"meteor":0,"ceiling":0,"floor":0,"hits":{},"seconds":0.0,"progress":0.0,"inputs":0,"bins":[0,0,0],"failures":[0,0,0,0,0,0]})
	for id in m.hit_ids: row.hits[id]=row.hits.get(id,0)+1
	row.runs+=1
	row[m.outcome]=row.get(m.outcome,0)+1
	if shooting:
		row.destroyed=row.get("destroyed",0)+m.combat.destroyed.size()
		if m.hunt:
			row.kills=row.get("kills",0)+m.hunt.kills
			if m.machine: row.enemy_fire=row.get("enemy_fire",0)+m.hunt.emitted
			row.blocked=row.get("blocked",0)+m.hunt.blocked
		row.shots=row.get("shots",0)+m.combat.fired
	row.seconds+=m.t
	row.progress+=m.t/m.target
	row.inputs+=presses.size()
	for i in 3: row.bins[i]+=bins[i]
	if m.outcome!="success": row.failures[mini(5,int(6*m.t/m.target))]+=1
	stats[key]=row
	if not save_json(LAST,last) or not save_json(STATS,stats): notify("기록 저장 실패")

func step():
	if tick>=0:
		if replay or auto:
			while cursor<presses.size() and int(presses[cursor])==tick:
				m.press()
				cursor+=1
		else:
			for i in pending:
				presses.append(tick)
				m.press()
		pending=0
		m.advance(1.0/60)
		trace.append(m.y)
		bins[clampi(int(m.y/360),0,2)]+=1
	tick+=1
	count=maxi(0,ceili(-tick/60.0))
	if m.outcome!="": finish()

func playback(kind:String,frame:=-1,source:Dictionary={}):
	if not source.is_empty(): playback_data=source
	elif not replay: playback_data=last
	if playback_data.is_empty():
		notify("완료된 비행 기록이 없어")
		return
	if not replay:
		live_stage=stage
		live_config=tuning.values.duplicate()
		live_speed=fast
	replay=true
	stage=playback_data.stage
	fast=playback_data.fast
	tuning.restore(playback_data.config)
	presses=playback_data.inputs
	reset()
	mode="play"
	review=kind
	tick=0
	var end_tick=ceili(playback_data.elapsed*60.0-0.000001)
	var seek=0
	if kind=="5초 재생": seek=maxi(0,end_tick-300)
	if kind=="프레임" or kind=="지도":
		seek=clampi(frame if frame>=0 else end_tick,0,end_tick)
	while tick<seek and mode=="play": step()
	if kind=="프레임" or kind=="지도":
		mode="map" if kind=="지도" else "frame"

func _physics_process(dt):
	if mode=="play":
		fraction+=rates[play_rate] if replay else 1.0
		while fraction>=1 and mode=="play":
			fraction-=1
			step()
			if replay and loop_from>=0 and tick>=loop_to:
				playback("프레임",loop_from)
				mode="play"
				review="구간 반복"
	elif mode=="freeze":
		frozen+=dt
		age=frozen
		var success=m.outcome=="success"
		dim=clampf((frozen-(0.3 if success else 0.5))/0.2,0,1)
		blur.visible=success and dim>0
		blur.material.set_shader_parameter("strength",dim)
		if dim>=0.99999: mode="result"
	queue_redraw()

func notify(msg:String):
	toast=msg
	until=Time.get_ticks_msec()+2600

func snapshot(map_only:bool):
	var name="user://"+stage.id+("_section%02d_"%(section+1) if map_only and zoom else "_")+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_msec())
	if not map_only:
		var data=record() if mode in ["play","pause","result","freeze","frame","map"] else last
		if data.is_empty(): data={"stage":stage,"config":tuning.values,"fast":fast}
		if not save_json(name+".json",data):
			notify("저장 실패")
			return
	await RenderingServer.frame_post_draw
	var err=get_viewport().get_texture().get_image().save_png(name+".png")
	notify("저장 완료   ·   F1  기록 폴더" if err==OK else "이미지 저장 실패")

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode=="play" and not auto:
		mode="pause"
		pending=0

func _input(e):
	if not e.is_pressed() or e.is_echo(): return
	var key=e.keycode if e is InputEventKey else 0
	var cmd=Controls.command(e,mode=="play")
	if e is InputEventJoypadButton:
		match e.button_index:
			JOY_BUTTON_DPAD_LEFT: key=KEY_LEFT
			JOY_BUTTON_DPAD_RIGHT: key=KEY_RIGHT
			JOY_BUTTON_DPAD_UP: key=KEY_UP
			JOY_BUTTON_DPAD_DOWN: key=KEY_DOWN
	if key==KEY_F11:
		settings.fullscreen=not settings.fullscreen
		settings.apply(get_window())
		return
	if key==KEY_F1:
		if mode=="play": mode="pause"
		OS.shell_open(OS.get_user_data_dir())
		return
	if key==KEY_F3:
		debug_mode=(debug_mode+1)%4
		return
	if key==KEY_F5:
		snapshot(false)
		return
	if mode=="search":
		if key==KEY_ESCAPE: menu()
		return
	if mode=="freeze": return
	var back=cmd=="back" or key==KEY_ESCAPE
	var ok=cmd=="ok" or key==KEY_SPACE
	var direction=int(key==KEY_RIGHT)-int(key==KEY_LEFT)
	if replay and key in [KEY_COMMA,KEY_PERIOD]:
		play_rate=clampi(play_rate+(1 if key==KEY_PERIOD else -1),0,3)
		return
	if shooting and replay and key in [KEY_F6,KEY_F7]:
		loop_from=-1
		loop_to=-1
		playback("프레임" if key==KEY_F6 else "5초 재생")
		return
	if mode=="play":
		if cmd=="pause":
			mode="pause"
			pending=0
		elif cmd=="action" and tick>=0 and not replay: pending+=1
		return
	if mode=="pause":
		if replay and direction:
			playback("프레임",tick+direction)
			return
		if ok or cmd=="pause": mode="play"
		elif back: menu()
		return
	if mode=="fleet":
		fleet_input(key,ok,back,direction)
		return
	if mode=="settings":
		var fields=tuning.fields
		selection=posmod(selection+int(key==KEY_DOWN)-int(key==KEY_UP),fields.size())
		if direction: tuning.adjust(selection,direction)
		if key==KEY_D: tuning.restore()
		if key==KEY_L: tuning.restore(load_settings())
		if ok:
			if shooting:
				for n in [7,8,9,11,12]:
					var data=load_stage(n)
					if data.has("fleet") and not fits_fleet(data,data.fleet):
						notify("%02d 함선 설정과 맞지 않습니다. 이동 시간을 줄여 주세요."%n)
						return
			if save_json(CONFIG,tuning.values):
				demo={}
				menu()
			else: notify("설정 저장 실패")
		elif back or key==KEY_F2:
			tuning.restore(saved)
			menu()
		return
	if mode=="stats":
		stat_page=clampi(stat_page+direction,0,maxi(0,stats.size()-1))
		if back or key==KEY_F9: menu()
		return
	if key==KEY_F2:
		menu()
		saved=tuning.values.duplicate()
		mode="settings"
	elif key==KEY_F4:
		menu()
		playback("재현",-1,last)
	elif key==KEY_F6: playback("프레임")
	elif key==KEY_F7: playback("5초 재생")
	elif key==KEY_F8: open_map()
	elif key==KEY_F9:
		menu()
		rows=stats
		stat_page=maxi(0,stats.size()-1)
		mode="stats"
	elif key==KEY_F10:
		if mode!="map": open_map()
		if mode=="map": snapshot(true)
	elif mode=="map":
		if key==KEY_G: show_gaps=not show_gaps
		if key==KEY_TAB and playback_data.has("branch") and routes.size()>1:
			chosen=(chosen+1)%routes.size()
			demo=routes[chosen]
			playback("지도",-1,demo)
			map_note=demo.note
			map_presses=presses
			m.field.analyze(m.vx,fast)
			return
		if key in [KEY_UP,KEY_DOWN,KEY_Z]: zoom=not zoom
		if direction: section=clampi(section+direction,0,maxi(0,m.field.lanes.size()-1)); zoom=true
		if back: menu()
		elif ok or key==KEY_R:
			if playback_data.elapsed<=0:
				notify("목록에서 V를 눌러 자동 경로를 먼저 검증하세요")
				return
			var start_tick=0
			var end_tick=ceili(playback_data.elapsed*60-0.000001)
			if zoom and not m.field.lanes.is_empty():
				var lane=m.field.lanes[section]
				start_tick=maxi(0,int((lane.left/m.vx-1)*60))
				end_tick=mini(end_tick,int((lane.right/m.vx+1)*60))
			if start_tick>=end_tick:
				notify("기록이 해당 구간에 도달하지 않았습니다")
				return
			loop_from=start_tick if key==KEY_R else -1
			loop_to=end_tick
			playback("프레임",start_tick)
			review="구간 반복" if loop_from>=0 else "재현"
			mode="play"
	elif mode=="frame":
		if direction: playback("프레임",tick+direction)
		elif back: menu()
		elif ok and m.outcome=="": mode="play"; review="재현"
	elif mode=="result":
		if back: menu()
		elif ok:
			var selected=stage
			var selected_fast=fast
			menu()
			stage=selected
			fast=selected_fast
			start()
	elif mode=="menu":
		if m.machine and (key==KEY_C or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_X)):
			fleet_edit=stage.get("fleet",Fleet.defaults(stage)).duplicate()
			fleet_original=not stage.has("fleet")
			fleet_row=0
			mode="fleet"
		elif key==KEY_V:
			validate_route()
		elif key in [KEY_UP,KEY_DOWN]:
			var n=1+posmod(int(stage.id.right(2))-1+(1 if key==KEY_DOWN else -1),12)
			stage=load_stage(n)
			demo={}
			reset()
		elif direction:
			demo={}
			fast=not fast
			reset()
		elif ok: start()
		elif back: get_tree().change_scene_to_file("res://main.tscn")


func open_map():
	zoom=false
	section=0
	if replay: playback("지도")
	elif not demo.is_empty(): playback("지도",-1,demo)
	elif not last.is_empty() and last.stage.id==stage.id and last.fast==fast and last.stage.get("fleet",[])==stage.get("fleet",[]): playback("지도",-1,last)
	else: playback("지도",-1,{"stage":stage,"config":tuning.values.duplicate(),"inputs":[],"elapsed":0,"fast":fast})
	m.field.analyze(m.vx,fast)
	map_presses=presses
	map_note=playback_data.get("note","직접 비행" if playback_data.elapsed>0 else "배치 미리보기")
	if m.outcome!="" and m.outcome!="success" and not m.field.lanes.is_empty():
		for lane in m.field.lanes:
			if m.t*m.vx<=lane.right+m.radius.x:
				section=lane.id-1
				break

func validate_route():
	mode="search"
	demo={}
	routes=[]
	chosen=0
	var free=stage.get("kind")=="free"
	search_total=2 if shooting else (3 if free or m.field.canyon else 7)
	var success=0
	var best=-1.0
	var seen=[]
	for variant in search_total:
		search_index=variant+1
		await get_tree().process_frame
		if mode!="search": return
		var path=Planner.plan(stage,tuning.values,fast,variant)
		if path.is_empty() or (not shooting and path in seen): continue
		seen.append(path)
		var test=Planner.replay(stage,tuning.values,fast,path,not shooting or variant!=0)
		if not test.field.issues.is_empty():
			mode="menu"
			notify("배치 확인 필요   "+str(test.field.issues[0]))
			return
		if test.outcome=="success":
			success+=1
			if shooting:
				routes.append({"stage":stage,"config":tuning.values.duplicate(),"inputs":path,"elapsed":test.t,"fast":fast,"branch":variant,"attack":variant==1,"kills":test.combat.destroyed.size(),"hunt":("   격추 %d · 적 발사 %d"%[test.hunt.kills,test.hunt.emitted]) if test.machine else ("   격추 %d · 차단 %d"%[test.hunt.kills,test.hunt.blocked]) if test.hunt else ""})
			elif free:
				routes.append({"stage":stage,"config":tuning.values.duplicate(),"inputs":path,"elapsed":test.t,"fast":fast,"branch":variant,"gap":test.min_gap})
			if test.min_gap>best:
				best=test.min_gap
				demo={"stage":stage,"config":tuning.values.duplicate(),"inputs":path,"elapsed":test.t,"fast":fast}
	mode="menu"
	if success==0:
		notify("경로 미발견   ·   추가 검증 필요")
		return
	if shooting:
		for route in routes:
			var description="사격 · %d개 파괴"%route.kills if route.attack else "회피 전용 · 공격 비활성"
			route.note="검증 %d / 2    ·    %s    ·    "%[success,description+route.hunt]+("Tab 경로 전환" if success==2 else "다른 경로 미발견")
		demo=routes.back()
		chosen=routes.size()-1
		open_map()
		return
	if free:
		for route in routes:
			route.note="검증 %d / 3    ·    %s    ·    최소 여유 약 %.1f px    ·    Tab 경로 전환"%[success,["상단 우회","하단 우회","교차 우회"][route.branch],route.gap]
		demo=routes[0]
		open_map()
		return
	demo.note="자동 검증   %d / %d 완주    ·    최소 여유 ≥ %.1f px"%[success,seen.size(),best]
	if success==1 or best<15: demo.note+="   주의"
	open_map()
