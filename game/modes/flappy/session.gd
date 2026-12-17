extends "res://modes/flappy/display.gd"

const Controls = preload("res://core/controls.gd")
const Motion = preload("res://modes/flight/motion.gd")
const Defaults = preload("res://data/flight.tres")
const CONFIG = "user://flight.json"
const LAST = "user://flight_last.json"
const STATS = "user://flight_stats.json"
var settings = preload("res://core/settings.gd").new()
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
	stage = read_json("res://data/flappy01.json")
	tuning = Defaults.duplicate(true)
	tuning.restore(read_json(CONFIG))
	stats = read_json(STATS)
	last = read_json(LAST)
	setup_art()
	var args = OS.get_cmdline_user_args()
	fast = "--fast" in args
	reset()
	if not get_tree().has_meta("flight_boot"):
		get_tree().set_meta("flight_boot",true)
		for arg in args:
			if arg in ["--run","--run-normal","--run-fast","--probe","--meteors","--rain","--rain-fast","--obstacles","--rocks","--rocks-fast","--hills","--hills-fast","--terrain","--home"]:
				get_tree().change_scene_to_file.call_deferred("res://main.tscn")
				return
	if "--flight-test" in args:
		tuning.restore()
		start()
		auto = true

func reset():
	m = Motion.new(stage,tuning.values,fast)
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
	replay = false
	review = ""
	mode="menu"
	reset()

func start():
	menu()
	mode="play"
	presses=[]
	toast=""

func record()->Dictionary:
	return {"stage":stage,"fast":fast,"config":tuning.values.duplicate(),"inputs":presses.duplicate(),
	"elapsed":m.t,"progress":m.t/m.target,"outcome":m.outcome,"position":[m.x+m.vx*m.t,m.y],
	"contact":[m.contact.x,m.contact.y],"velocity":m.vy,"bins":bins.duplicate(),"min_gap":m.min_gap}

func finish():
	mode="freeze"
	if replay: return
	if auto:
		print("FLIGHT TEST ",m.outcome," ",m.t," ",m.vx)
		get_tree().quit(0 if m.outcome=="success" else 1)
		return
	last = record()
	var key = speed_name()+" · "+str(JSON.stringify(tuning.values).md5_text()).left(6)
	var row = stats.get(key,{"config":tuning.values.duplicate(),"runs":0,"success":0,"top":0,"bottom":0,"seconds":0.0,"progress":0.0,"inputs":0,"bins":[0,0,0],"failures":[0,0,0,0,0,0]})
	row.runs+=1
	row[m.outcome]+=1
	row.seconds+=m.t
	row.progress+=m.t/m.target
	row.inputs+=presses.size()
	for i in 3: row.bins[i]+=bins[i]
	if m.outcome!="success": row.failures[mini(5,int(6*m.t/m.target))]+=1
	stats[key]=row
	if not save_json(LAST,last) or not save_json(STATS,stats): notify("기록 저장 실패")

func step():
	if tick>=0:
		if replay:
			while cursor<presses.size() and int(presses[cursor])==tick:
				m.press()
				cursor+=1
		else:
			if auto and tick%61==0: pending=1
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

func playback(kind:String,frame:=-1):
	if last.is_empty():
		notify("완료된 비행 기록이 없어")
		return
	if not replay:
		live_config=tuning.values.duplicate()
		live_speed=fast
	replay=true
	fast=last.fast
	tuning.restore(last.config)
	presses=last.inputs
	reset()
	mode="play"
	review=kind
	tick=0
	var end_tick=ceili(last.elapsed*60.0-0.000001)
	var seek=0
	if kind=="5초 재생": seek=maxi(0,end_tick-300)
	if kind=="프레임" or kind=="지도":
		seek=clampi(frame if frame>=0 else end_tick,0,end_tick)
	while tick<seek and mode=="play": step()
	if kind=="프레임" or kind=="지도":
		mode="map" if kind=="지도" else "frame"

func _physics_process(dt):
	if mode=="play": step()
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
	var name="user://FLAPPY01_"+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_msec())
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
	if mode=="freeze": return
	var back=cmd=="back" or key==KEY_ESCAPE
	var ok=cmd=="ok" or key==KEY_SPACE
	var direction=int(key==KEY_RIGHT)-int(key==KEY_LEFT)
	if mode=="play":
		if cmd=="pause":
			mode="pause"
			pending=0
		elif cmd=="action" and tick>=0 and not replay: pending+=1
		return
	if mode=="pause":
		if ok or cmd=="pause": mode="play"
		elif back: menu()
		return
	if mode=="settings":
		var fields=tuning.FIELDS
		selection=posmod(selection+int(key==KEY_DOWN)-int(key==KEY_UP),fields.size())
		if direction: tuning.adjust(selection,direction)
		if key==KEY_D: tuning.restore()
		if key==KEY_L: tuning.restore(read_json(CONFIG))
		if ok:
			if save_json(CONFIG,tuning.values): menu()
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
	elif key==KEY_F4: playback("재현")
	elif key==KEY_F6: playback("프레임")
	elif key==KEY_F7: playback("5초 재생")
	elif key==KEY_F8: playback("지도")
	elif key==KEY_F9:
		menu()
		rows=stats
		stat_page=maxi(0,stats.size()-1)
		mode="stats"
	elif key==KEY_F10:
		playback("지도")
		if mode=="map": snapshot(true)
	elif mode in ["map","frame"]:
		if direction: playback("프레임",tick+direction)
		elif back: menu()
		elif ok and m.outcome=="": mode="play"; review="재현"
	elif mode=="result":
		if back: menu()
		elif ok: start()
	elif mode=="menu":
		if direction:
			fast=not fast
			reset()
		elif ok: start()
		elif back: get_tree().change_scene_to_file("res://main.tscn")
