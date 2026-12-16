extends Node2D
const Sim = preload("res://modes/run/simulation.gd")
const Runner = preload("res://modes/run/astronaut.gd")
const COURSE = preload("res://data/run_01.tres")
const TEAL := Color("65ffe3")
const MILK := Color("fff9ec")
const INK := Color("0c162d")
var sim:Sim
var runner := Runner.new()
var sky := ShaderMaterial.new()
var inspect := false
var icons := true
var fx: Array[Dictionary] = []
var seen_events := 0
var message := ""
var message_left := 0.0
var done_age := 0.0
var selected := 0
var board
var fast := false

func _ready():
	board = get_parent()
	var background := ColorRect.new()
	background.size = Vector2(1920,1080)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.shader = preload("res://modes/run/dusk.gdshader")
	background.material = sky
	background.show_behind_parent = true
	add_child(background)
	add_child(runner)

func start(high:bool):
	fast = high
	fx.clear()
	seen_events = 0
	sim = Sim.new(COURSE,fast)
	done_age = 0
	selected = 0
	message_left = 0
	board.go("run")
	board.journal.record("%s  시작  /  %.0f px/s" % [sim.clock.stage_id,sim.speed])
	show()
	refresh()

func refresh():
	while seen_events < sim.events.size():
		var e := sim.events[seen_events]
		seen_events += 1
		if e.event in ["jump","double","land"]:
			fx.append(e)
	while not fx.is_empty() and sim.clock.elapsed-fx.front().us > 250000:
		fx.pop_front()
	sky.set_shader_parameter("travel",sim.x)
	runner.pose(sim,inspect)
	runner.visible = not sim.clock.paused and sim.clock.result.is_empty()
	queue_redraw()

func tick(delta:float):
	message_left -= delta
	if not sim.clock.result.is_empty():
		done_age += delta
	if not sim.clock.paused and sim.clock.result.is_empty():
		sim.step()
		if not sim.clock.result.is_empty():
			board.journal.record("%s  완료  /  일반 %d회  이단 %d회" % [sim.clock.stage_id,sim.counts[0],sim.counts[1]])
			selected = 0
	refresh()

func exit_lab():
	hide()
	board.go("run_setup",1)

func command(cmd:String):
	if sim.clock.paused or not sim.clock.result.is_empty():
		if cmd in ["up","down"]:
			selected = 1-selected
		elif sim.clock.paused:
			if cmd == "ok" and selected==1:
				board.journal.record(sim.clock.stage_id+"  테스트 중단")
				exit_lab()
			elif cmd in ["ok","back","pause"]:
				sim.clock.paused = false
				sim.mark("resume")
		elif done_age >= .2:
			if cmd == "ok" and selected==0:
				start(fast)
			elif cmd in ["back","ok"]:
				exit_lab()
	elif cmd == "action":
		sim.press()
	elif cmd == "pause":
		selected = 0
		sim.clock.paused = true
		sim.mark("pause")
	refresh()

func shortcut(key:int):
	match key:
		KEY_F3:
			inspect = not inspect
			refresh()
		KEY_F5:
			save_report()

func save_report():
	var folder := "user://RUN/"
	var path := folder+sim.clock.stage_id+"_"+Time.get_datetime_string_from_system().replace(":","-")+"_"+str(Time.get_ticks_msec())
	var error := DirAccess.make_dir_recursive_absolute(folder)
	if error == OK:
		var f := FileAccess.open(path+".json",FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"version":ProjectSettings.get_setting("application/config/version"),
				"stage_id":sim.clock.stage_id,"speed":sim.speed,"target_us":sim.clock.target,
				"hz":Engine.physics_ticks_per_second,"state":sim.sample(),"events":sim.events,
				"last_5s":sim.history,"result":sim.clock.result}, "  "))
			f.close()
		else:
			error = FileAccess.get_open_error()
	var note := "기록 저장 실패"
	if error == OK:
		note = "JSON 저장 완료"
		if DisplayServer.get_name() != "headless":
			var shot := get_viewport().get_texture().get_image()
			if shot and shot.save_png(path+".png") == OK:
				note = "JSON + PNG 저장 완료"
	message = note+"   ·   "+path.get_file()
	message_left = 2.5
	board.journal.record(message)

func caption(x:float,y:float,s:String,size:=28,ink:=MILK):
	draw_string(board.font,Vector2(x+1,y+2),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(Color("07152f"),ink.a*.73))
	draw_string(board.font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)

func center(y:float,s:String,size:int,ink:=MILK):
	var width:float = board.font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	caption(960-width*.5,y,s,size,ink)

# Three repeating ridgelines, with coordinates independent of the simulation.
func ridge(layer:int,base:float,depth:float,stride:float,rate:float,tint:Color):
	var offset := sim.x*rate/sim.zoom_out
	var first := floori(offset/stride)
	var p := Vector2.ZERO
	for j in range(0,ceili(1920/stride)+2):
		var n := float(first+j+layer*103)
		var h := .46+.24*sin(n*.52)+.18*sin(n*1.49)+.12*cos(n*4.33)
		var q := Vector2(j*stride-fmod(offset,stride),base-h*depth)
		if j>0:
			var a := Vector2(p.x,1100)
			var b := Vector2(q.x,1100)
			draw_colored_polygon(PackedVector2Array([a,p,q,b]),tint)
			var mid := p.lerp(q,.42)+Vector2(-stride*.85,depth*.55)
			draw_colored_polygon(PackedVector2Array([p,q,mid]),Color(1,.69,.62,.085 if q.y<p.y else .018))
			draw_line(p,q,tint.lightened(.14),2,true)
		p=q

func terrain():
	ridge(0,867,310,88,.115,Color("625682"))
	ridge(1,926,232,76,.27,Color("393960"))
	ridge(2,1005,177,52,.55,Color("232747"))
	draw_rect(Rect2(0,972,1920,108),Color("181a33"))
	draw_rect(Rect2(0,972,1920,22/sim.zoom_out),Color("936774"))
	draw_line(Vector2(0,974),Vector2(1920,974),Color("ffcb9e"),5)
	var span := 120.0/sim.zoom_out
	for j in range(-1,ceili(1920/span)+2):
		var x := j*span-fmod(sim.x/sim.zoom_out,span)
		var h := 35+16*sin((j+floor(sim.x/120))*4.71)
		draw_colored_polygon(PackedVector2Array([Vector2(x,979),Vector2(x+span,979),Vector2(x+span*.67,975+h)]),Color("624657"))
		draw_line(Vector2(x+12,1040),Vector2(x+38,1037),Color("39304c"),5)
	var spacing := sim.speed*5/sim.zoom_out
	for i in range(1,ceili(sim.clock.target/5e6)+1):
		var mx := 576+spacing*i-sim.x/sim.zoom_out
		if mx > -90 and mx < 1960:
			draw_line(Vector2(mx,994),Vector2(mx,1060),TEAL,3)
			caption(mx+12,1037,"%02d s" % (i*5),24,TEAL)
	draw_set_transform(Vector2(576,975),0,Vector2(1,.17))
	draw_circle(Vector2.ZERO,43*clampf(1-sim.y/1000,.4,1)/sim.zoom_out,Color("080e2199"),true,-1,true)
	draw_set_transform(Vector2.ZERO)

func particles():
	for e in fx:
		var double_jump:bool = e.event=="double"
		var life := .25 if double_jump else .15
		var f:float = (sim.clock.elapsed-e.us)/1e6/life
		if f>=1:
			continue
		var center_point := Vector2(576,972)+Vector2(e.x-sim.x,-e.height)/sim.zoom_out
		var ink := Color(TEAL if double_jump else Color("ffd6b0"),1-f)
		for i in 10:
			var x := (i/4.5-1)*(55 if double_jump else 40)
			var y := (-12-14*absf(sin(i*6.7))) if not double_jump else 24*sin(i*4.1)
			draw_circle(center_point+Vector2(x,y)*sqrt(f)/sim.zoom_out,4.5*(1-f),ink)

func diagnostics():
	var origin := Vector2(576,972)
	if sim.trail.size()>1:
		var pts := PackedVector2Array()
		for point in sim.trail:
			pts.append(origin+Vector2(point.x-sim.x,-point.y)/sim.zoom_out)
		draw_polyline(pts,TEAL,3,true)
	if sim.jumps:
		var prev := runner.position
		for i in range(1,61):
			var h := sim.height_after((sim.clock.elapsed-sim.launch_us)/1e6+i*.04)
			var next := origin+Vector2(i*.04*sim.speed,-maxf(0,h))/sim.zoom_out
			draw_dashed_line(prev,next,Color("ffd58c"),3,9)
			prev = next
			if h<=0:
				break
	draw_rect(Rect2(42,42,474,267),Color("0b172cdd"))
	caption(65,86,sim.clock.stage_id+"    /    %.3f s" % (sim.clock.elapsed/1e6),25,TEAL)
	caption(65,132,"거리  %.1f px    속도  %.0f" % [sim.x,sim.speed],25)
	caption(65,177,"높이  %.1f px    수직  %+.1f" % [sim.y,sim.vy],25)
	caption(65,222,"점프  %d    이단  %d    최고  %.1f" % [sim.counts[0],sim.counts[1],sim.peak],25)
	var last := "—" if sim.events.is_empty() else str(sim.events.back().event)
	var names := {"jump":"점프","double":"이단 점프","land":"착지","spent":"횟수 소진","countdown_ignored":"시작 전 무시","pause":"정지","resume":"계속"}
	caption(65,269,"최근 입력·상태   "+str(names.get(last,last)),24,TEAL)

func panel(done:bool):
	draw_rect(Rect2(0,0,1920,1080),Color("060d21ae"))
	draw_rect(Rect2(510,211,900,658),Color("101c34f2"))
	center(295,sim.clock.stage_id+"     /     TEST  01",28,TEAL)
	center(409,"탐험 완료" if done else "일시정지",60)
	center(488,"%.2f초     ·     %d%%     ·     %.0f px/s" % [maxf(0,sim.clock.elapsed/1e6),floori(sim.clock.progress()*100),sim.speed],32)
	center(552,"점프 %d회     이단 %d회     최고 높이 %.1f px" % [sim.counts[0],sim.counts[1],sim.peak],29,TEAL)
	for i in 2:
		var t := ("새 테스트" if done else "계속하기") if i==0 else "RUN 설정으로"
		draw_rect(Rect2(647,613+i*90,626,76),TEAL if selected==i else Color("253755"))
		draw_string(board.font,Vector2(647,662+i*90),t,HORIZONTAL_ALIGNMENT_CENTER,626,30,INK if selected==i else MILK)
	center(838,"↑ ↓   선택      Enter / A   확인      F5   기록 저장",22)

func _draw():
	if sim==null:
		return
	terrain()
	particles()
	var t := sim.clock.elapsed/1e6
	var a := runner.position
	if t>=0:
		draw_rect(Rect2(747,42,360,12),Color("819aba69"))
		draw_rect(Rect2(747,42,360*sim.clock.progress(),12),TEAL)
		caption(1124,59,"%d%%" % floori(sim.clock.progress()*100),28)
		if icons and sim.jumps>0:
			var icon := a+Vector2(0,-151.2/sim.zoom_out-27)
			var diamond := PackedVector2Array([icon+Vector2(0,-10),icon+Vector2(10,0),icon+Vector2(0,10),icon+Vector2(-10,0),icon+Vector2(0,-10)])
			draw_polyline(diamond,INK,6,true)
			if sim.jumps==1:
				draw_colored_polygon(diamond,TEAL)
			draw_polyline(diamond,MILK,2,true)
		if t<.4:
			center(450,"GO!",110,Color(TEAL,clampf((.4-t)/.15,0,1)))
	else:
		center(258,"%s     /     %d s" % [sim.clock.stage_id,COURSE.target_seconds],36,TEAL)
		var age := t-floorf(t)
		center(456,str(ceili(-t)),160+roundi(32*maxf(0,1-age/.15)),Color(MILK,clampf((1-age)/.15,0,1)))
		center(548,"Space / A   점프와 이단 점프     ·     Esc / +   일시정지",29)
		center(601,"F3   궤적과 판정 표시     ·     F5   기록 저장",25)
	if inspect:
		diagnostics()
	if board.settings.show_fps:
		caption(1750,62,"%d FPS" % Engine.get_frames_per_second(),24)
	if sim.clock.paused or not sim.clock.result.is_empty():
		panel(not sim.clock.result.is_empty())
	if message_left>0:
		center(140,message,25,TEAL)
