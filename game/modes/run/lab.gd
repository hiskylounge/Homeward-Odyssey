extends Node2D
const Weather=preload("res://modes/run/weather_settings.gd")
const Sim = preload("res://modes/run/simulation.gd")
const Runner = preload("res://modes/run/astronaut.gd")
const COURSE = preload("res://data/run_01.tres")
const TEAL := Color("65ffe3")
const MILK := Color("fff9ec")
const INK := Color("0c162d")
const MapView = preload("res://modes/run/map.gd")
const SkyView=preload("res://modes/run/meteor_view.gd")
const Archive=preload("res://modes/run/run_archive.gd")
var saved:Dictionary={}
var blurred:ImageTexture
var studio := false
var stage := 0
var limit_index := 0
var limits := [2.5,3.0,3.5]
var names := ["01   평지","02   경사와 관성","03   단차와 절벽","04   단독과 경사","05   군집과 선택","06   별똥별과 조준","07   점프 경로","08   종합 주행"]
var descriptions := ["기본 점프와 이단 점프를 연습합니다.   /   60초","입력 없이 달리며 자동 도약을 확인하세요.   /   60초","단차와 절벽을 넘으세요. 긴 절벽은 이단 점프가 필요해요.   /   75초","주황색 암석을 기본 점프로 넘으세요.   /   60초","중간 착지 또는 이단 점프로 암석 지대를 넘으세요.   /   70초","금빛 별똥별과 분홍색 타겟형을 피하세요.   /   60초","암석과 별똥별을 보고 점프 시점을 고르세요.   /   60초","경사와 절벽에서 세 유형을 함께 시험합니다.   /   75초"]
var map_open := false
var map_section := -1
var was_paused := false
var replay:Sim
var inputs:Array=[]
var live:Sim
var cursor := 0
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
var exit_pose:Dictionary={}

# Animate a separate pose against the locked camera. Keep an airborne
# finish ballistic until the runner reaches the ground beyond the goal.
func advance_exit(delta:float) -> bool:
	if exit_pose.is_empty():
		refresh()
		exit_pose={
			"course":sim.course,"is_fast":sim.is_fast,"track":sim.track,
			"clock":{"elapsed":sim.clock.elapsed},"zoom_out":sim.zoom_out,
			"camera":{"base":sim.camera.base},"pushed":sim.pushed,"facing":1,
			"speed":sim.speed,"vx":sim.speed,"vy":sim.vy,"x":sim.x,"y":sim.y,
			"angle":sim.angle,"extra":0.0,"air":sim.air,"auto":false,
			"jumps":sim.jumps,"landed_us":sim.landed_us,"sliding":false,"finish_x":sim.finish_x
		}
		fx.clear()
	var p:=exit_pose
	p.clock.elapsed+=roundi(delta*1e6)
	p.x+=p.speed*delta
	p.pushed=sim.pushed-(p.x-sim.x)/sim.zoom_out
	var strip=sim.track.parts[sim.track.index(p.x)]
	var floor_y:float=strip.height(p.x)
	if sim.get("support")!=null and not sim.air:
		floor_y=sim.y
		p.track=null
	if p.air:
		var gravity:=sim.course.gravity()
		p.y+=p.vy*delta-0.5*gravity*delta*delta
		p.vy-=gravity*delta
		if p.vy<=0 and p.y<=floor_y:
			p.air=false
			p.landed_us=p.clock.elapsed
	if not p.air:
		p.y=floor_y
		p.angle=strip.angle(p.x) if p.track else 0.0
	runner.pose(p,false)
	runner.show()
	queue_redraw()
	return runner.position.x-100.0/sim.zoom_out>1920.0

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

func start(high:bool,seed_id:=0,weather:Dictionary={}):
	saved={}
	blurred=null
	fast = high
	fx.clear()
	seen_events = 0
	map_open=false
	var field := Sim.route("RUN_0%d" % (stage+1),fast) if stage else null
	if stage>=5:
		Weather.apply(field,weather if weather else Weather.new(stage,fast).values)
	sim = Sim.new(COURSE,fast,field,limits[limit_index],seed_id if seed_id!=0 else randi_range(1,2147483646))
	sim.archive=Archive.new(sim)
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
	sky.set_shader_parameter("travel",sim.view_x())
	runner.pose(sim,inspect)
	runner.visible = not sim.clock.paused and (sim.clock.result.is_empty() or frozen())
	queue_redraw()

func frozen() -> bool:
	return not sim.clock.result.is_empty() and done_age<(sim.skyfall.cfg.freeze_seconds if sim.skyfall else .24)

func load_last():
	if not sim.archive or map_open or live or saved: return
	if sim.clock.elapsed>=0 and not sim.clock.result: return
	var record:Dictionary=sim.archive.last()
	if record.is_empty():
		message="이 스테이지의 저장된 기록이 없습니다"
		message_left=2
		return
	start(fast,int(record.seed),record.get("weather",{}))
	saved=record
	sim.camera.limit=saved.limit
	inputs=saved.ticks.duplicate()

func tick(delta:float):
	if replay:
		if sim.tick<replay.tick and sim.clock.result.is_empty():
			replay_step()
			refresh()
		if sim.tick>=replay.tick or sim.clock.result or sim.clock.paused:
			var same:=sim.sample()==replay.sample() and sim.fail==replay.fail and (not sim.obstacles or sim.obstacles.contact==replay.obstacles.contact)
			if sim.skyfall: same=same and sim.skyfall.logbook==replay.skyfall.logbook
			restore_result()
			message="재현 일치" if same else "재현 불일치"
			message_left=3
		return
	if live: return
	message_left -= delta
	if not sim.clock.result.is_empty():
		if frozen() and sim.clock.result.success and not blurred and not map_open and done_age>.08 and DisplayServer.get_name()!="headless":
			var shot:=get_viewport().get_texture().get_image()
			if shot:
				shot.resize(320,180,Image.INTERPOLATE_BILINEAR)
				blurred=ImageTexture.create_from_image(shot)
		done_age += delta
	if not sim.clock.paused and sim.clock.result.is_empty():
		if saved: replay_step()
		else: sim.step()
		if not sim.clock.result.is_empty():
			if saved:
				var same:bool=sim.tick==saved.end_tick and sim.clock.elapsed==saved.us and sim.fail==saved.reason and (not sim.obstacles or sim.obstacles.contact.get("ids",[])==saved.obstacles) and (not sim.skyfall or sim.skyfall.victim.get("id","")==saved.victim)
				message="저장 기록 재현 일치" if same else "저장 기록 불일치"
				message_left=4
				saved={}
			elif sim.archive and not sim.archive.record(sim):
				message="통계 저장 실패"
				message_left=3
			board.journal.record("%s  %s  /  일반 %d회  이단 %d회" % [sim.clock.stage_id,sim.fail if sim.fail else "완료",sim.counts[0],sim.counts[1]])
			selected = 0
	refresh()

func replay_step():
	while inputs and inputs[0]==sim.tick:
		sim.press()
		inputs.pop_front()
	sim.step()

func replay_result():
	replay=sim
	sim=Sim.new(COURSE,fast,replay.track,replay.camera.limit,replay.skyfall.seed_value if replay.skyfall else 1)
	inputs.clear()
	for e in replay.events:
		if e.event in ["jump","double"]: inputs.append(e.tick)
	while sim.tick<replay.tick-Engine.physics_ticks_per_second*5 and not sim.clock.result and not sim.clock.paused:
		replay_step()
	seen_events=0
	fx.clear()
	message_left=0
	refresh()

func restore_result():
	sim=replay
	replay=null
	seen_events=sim.events.size()
	fx.clear()
	refresh()

func exit_lab():
	hide()
	board.go("run_setup",1)

func command(cmd:String):
	if replay:
		if cmd in ["pause","back"]: restore_result()
		return
	if live:
		if cmd in ["pause","back"]: review()
		elif cmd in ["left","right","up","down"]:
			seek_frame(cursor+int({"left":-1,"right":1,"up":30,"down":-30}[cmd]))
		return
	if map_open:
		if cmd in ["back","pause"]:
			toggle_map()
		elif cmd in ["left","right","ok"]:
			map_section=wrapi(map_section+(-1 if cmd=="left" else 1),-1,MapView.sections(sim))
		return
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
		elif done_age >= .2 and not frozen():
			if cmd == "ok" and selected==0:
				start(fast)
			elif cmd in ["back","ok"]:
				exit_lab()
	elif cmd == "action" and not saved:
		sim.press()
	elif cmd == "pause":
		selected = 0
		sim.clock.paused = true
		sim.mark("pause")
	refresh()

func toggle_map():
	if not sim.track: return
	map_open=not map_open
	if map_open:
		was_paused=sim.clock.paused
		sim.clock.paused=true
		map_section=-1
	else:
		sim.clock.paused=was_paused
	refresh()

# Browse recorded physics frames on a detached simulation.
func review():
	if live:
		sim=live
		live=null
		refresh()
	elif not map_open and not sim.history.is_empty():
		live=sim
		sim=Sim.new(COURSE,fast,live.track,live.camera.limit)
		message_left=0
		seek_frame(live.history.size()-1)

func seek_frame(index:int):
	cursor=clampi(index,0,live.history.size()-1)
	var f := live.history[cursor]
	for k in ["x","pushed","step_speed","vx","vy","air","auto","extra","jumps","counts","peak","auto_count","coyote_end","landed_us","launch_y","launch_us","initial_v"]:
		sim.set(k,f[k])
	sim.y=f.height
	sim.angle=deg_to_rad(f.angle)
	sim.part=f.terrain-1
	sim.camera.base=f.base
	sim.camera.locked=f.lock
	sim.zoom_out=f.zoom
	sim.clock.elapsed=f.us
	sim.now=f.us/1e6
	if sim.skyfall:
		sim.skyfall.active=f.bodies
		sim.skyfall.bursts=f.bursts
		sim.skyfall.seed_value=live.skyfall.seed_value
	if sim.obstacles: sim.obstacles.contact=live.obstacles.contact if cursor==live.history.size()-1 else {}
	sim.events.clear()
	for e in live.events:
		if e.us<=f.us: sim.events.append(e)
	sim.trail.clear()
	for i in range(cursor,-1,-1):
		var pt := live.history[i]
		if not pt.air: break
		sim.trail.append(Vector2(pt.x,pt.height))
	runner.pose(sim,inspect)
	runner.show()
	sky.set_shader_parameter("travel",sim.view_x())
	queue_redraw()

func shortcut(key:int):
	if replay:
		if key==KEY_F7: restore_result()
		return
	if key==KEY_F4:
		load_last()
		return
	if key==KEY_F7 and not live and not map_open and sim.clock.result:
		replay_result()
		return
	if key==KEY_F6:
		review()
		return
	if live:
		if key==KEY_F3:
			inspect=not inspect
			seek_frame(cursor)
		return
	match key:
		KEY_F8,KEY_F9:
			if not sim.track or (key==KEY_F9 and not sim.archive): return
			var heat:=key==KEY_F9
			if map_open and sim.archive and sim.archive.mode!=heat:
				sim.archive.mode=heat
				queue_redraw()
			else:
				if sim.archive: sim.archive.mode=heat
				toggle_map()
		KEY_F10:
			if sim.track:
				if not map_open:
					if sim.archive: sim.archive.mode=false
					toggle_map()
				var ok := await MapView.save(self,sim,map_section)
				message="지도 PNG 저장 완료   ·   RUN" if ok else "지도 저장 실패"
				if sim.obstacles:
					var folder:=sim.obstacles.export_layout(sim,map_section)
					message+=("   +   배치 JSON" if folder else "   /   JSON 실패")
				if sim.archive and sim.skyfall and not sim.archive.export_log(sim): message+=" / 별똥별 저장 실패"
				message_left=2.5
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
				"view_limit":sim.camera.limit,"stage_id":sim.clock.stage_id,"speed":sim.speed,"target_us":sim.clock.target,
				"weather":Weather.snapshot(sim.track) if sim.skyfall else {}, "meteor_log":sim.skyfall.logbook if sim.skyfall else [],"seed":sim.skyfall.seed_value if sim.skyfall else 0,
				"hz":Engine.physics_ticks_per_second,"state":sim.sample(),"events":sim.events,
				"layout":sim.track.layout if sim.obstacles else {},"types":sim.track.shapes if sim.obstacles else {},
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
	var offset := sim.view_x()*rate/sim.course.base_view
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
	if sim.track:
		surface()
		if sim.obstacles: sim.obstacles.paint(self,sim,inspect or live!=null)
		return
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

func world(at:float,height:float) -> Vector2:
	return Vector2(576+(at-sim.view_x())/sim.zoom_out,972-(height-sim.camera.base)/sim.zoom_out)

var terrain_start := -INF

func surface():
	var low := maxf(terrain_start,sim.view_x()-600*sim.zoom_out)
	var high := sim.view_x()+1380*sim.zoom_out
	for i in range(sim.track.index(low),sim.track.parts.size()):
		var s := sim.track.parts[i]
		if s.left>high: break
		var l := low if i==0 else maxf(low,s.left)
		var r := minf(high,s.right)
		if l>=r: continue
		ground_piece(s,l,r)
		if s.gap>0 or s.rise!=0:
			var lip := world(s.right,s.end)
			var far := world(s.right+s.gap,s.end+s.rise)
			var color := Color("ffab79")
			draw_line(lip,Vector2(lip.x,1150) if s.gap else far,color,4)
			draw_circle(lip,5,color)
			if s.gap>0: draw_line(far,Vector2(far.x,1150),color,4)
			if inspect:
				var info := ("GAP %d" % s.gap) if s.gap else ("STEP %+.0f" % s.rise)
				caption(lip.x-100,lip.y-38,info,21,color)
		if inspect and s.left>=low:
			var start := world(s.left,s.start)
			draw_circle(start,4,TEAL)
			caption(start.x+4,start.y+49,"T%02d" % (i+1),18,TEAL)
	if sim.extra>0.0:
		var power := sim.extra/sim.course.max_extra
		for j in 3:
			var a := runner.position+Vector2(-36,-42-19*j)/sim.zoom_out
			draw_line(a,a+Vector2(-power*(84+j*17),0),Color(TEAL,.65*power),3,true)

func ground_piece(s,l:float,r:float):
	var line := PackedVector2Array()
	var n := maxi(1,ceili((r-l)/15)) if s.change!=0 else 1
	for j in range(n+1):
		var at := lerpf(l,r,float(j)/n)
		line.append(world(at,s.height(at)))
	var poly := line.duplicate()
	var bottom := maxf(1150,maxf(line[0].y,line[-1].y)+120)
	poly.append(Vector2(line[-1].x,bottom))
	poly.append(Vector2(line[0].x,bottom))
	draw_colored_polygon(poly,Color("171a32"))
	var band := line.duplicate()
	for j in range(n,-1,-1):
		band.append(line[j]+Vector2.DOWN*(32/sim.zoom_out))
	draw_colored_polygon(band,Color("815469"))
	var step := 94.0
	for j in range(ceili(l/step),floori(r/step)):
		var a := world(j*step,s.height(j*step))
		var b := world((j+1)*step,s.height((j+1)*step))
		var base := a.lerp(b,.3+.16*sin(j*3.5))+Vector2(0,48+19*sin(j))
		draw_colored_polygon(PackedVector2Array([a,b,base]),Color("563e57"))
		draw_line(base+Vector2(12,24),base+Vector2(36,20),Color("39304c"),4)
	draw_polyline(line,Color("ffd5a5"),5,true)

func icons_at(a:Vector2):
	var left := sim.available()
	for i in maxi(left,1):
		var icon := a+Vector2(0 if left<2 else i*25-12,-151.2/sim.zoom_out-27)
		var diamond := PackedVector2Array([icon+Vector2(0,-10),icon+Vector2(10,0),icon+Vector2(0,10),icon+Vector2(-10,0),icon+Vector2(0,-10)])
		draw_polyline(diamond,INK,6,true)
		if left>0: draw_colored_polygon(diamond,TEAL)
		draw_polyline(diamond,MILK,2,true)

func particles():
	for e in fx:
		var double_jump:bool = e.event=="double"
		var life := .25 if double_jump else .15
		var f:float = (sim.clock.elapsed-e.us)/1e6/life
		if f>=1:
			continue
		var center_point := world(e.x,e.height)
		var ink := Color(TEAL if double_jump else Color("ffd6b0"),1-f)
		for i in 10:
			var x := (i/4.5-1)*(55 if double_jump else 40)
			var y := (-12-14*absf(sin(i*6.7))) if not double_jump else 24*sin(i*4.1)
			draw_circle(center_point+Vector2(x,y)*sqrt(f)/sim.zoom_out,4.5*(1-f),ink)

func diagnostics():
	var origin := world(sim.x,0)
	if sim.trail.size()>1:
		var pts := PackedVector2Array()
		for point in sim.trail:
			pts.append(origin+Vector2(point.x-sim.x,-point.y)/sim.zoom_out)
		draw_polyline(pts,TEAL,3,true)
	if sim.air:
		var prev := runner.position
		for i in range(1,61):
			var h := sim.height_after((sim.clock.elapsed-sim.launch_us)/1e6+i*.04)
			var at := sim.x+i*.04*sim.vx
			var ground := 0.0
			if sim.track:
				var s := sim.track.parts[sim.track.index(at)]
				ground=s.height(at) if at<=s.right else -INF
			var next := world(at,maxf(ground,h))
			draw_dashed_line(prev,next,Color("ffd58c"),3,9)
			prev = next
			if h<=ground:
				break
	draw_rect(Rect2(42,42,487,398),Color("0b172cdd"))
	caption(65,86,sim.clock.stage_id+"    /    %.3f s" % (sim.clock.elapsed/1e6),25,TEAL)
	caption(65,132,"거리  %.1f px    속도  %.0f    밀림  %.0f px" % [sim.x,sim.vx,sim.pushed],25)
	caption(65,177,"높이  %.1f px    수직  %+.1f" % [sim.y,sim.vy],25)
	caption(65,222,"점프  %d    이단  %d    최고  %.1f" % [sim.counts[0],sim.counts[1],sim.peak],25)
	var last := "—" if sim.events.is_empty() else str(sim.events.back().event)
	var labels := {"OBSTACLE":"장애물 충돌","cliff_contact":"절벽 측면 접촉","cliff_clear":"절벽 이탈","auto":"자동 도약","fall":"자연 낙하","lock":"절벽 고정","unlock":"고정 해제","jump":"점프","double":"이단 점프","land":"착지","spent":"횟수 소진","countdown_ignored":"시작 전 무시","pause":"정지","resume":"계속"}
	caption(65,269,"최근 입력·상태   "+str(labels.get(last,last)),24,TEAL)
	caption(65,312,"관성 +%.1f%%    경사 %+.1f°" % [sim.extra*100,rad_to_deg(sim.angle)],24)
	caption(65,356,"시야 %.2f ×   /   %s   T%02d" % [sim.zoom_out,"고정" if sim.camera.locked>=0 else "추적",sim.part+1],24)
	caption(65,402,"자동 도약 %d회   ·   %s" % [sim.auto_count,"코요테" if sim.air and sim.available()==2 else ("공중" if sim.air else "지상")],24,TEAL)

func panel(done:bool):
	draw_rect(Rect2(0,0,1920,1080),Color("060d21ae"))
	draw_rect(Rect2(510,211,900,658),Color("101c34f2"))
	center(295,sim.clock.stage_id+"     /     TEST  04",28,TEAL)
	var reasons := {"PUSH_OUT":"단차에 밀려 화면 이탈","CLIFF_FALL":"낭떠러지 추락"}
	if sim.fail=="METEOR":
		reasons.METEOR=SkyView.TYPES[sim.skyfall.victim.kind]+" 피격   "+sim.skyfall.victim.id
	if sim.fail=="OBSTACLE":
		reasons.OBSTACLE="장애물 충돌   "+" · ".join(sim.obstacles.contact.ids)
	if done: center(342,"F7   마지막 5초 입력 재현",22,TEAL)
	center(409,reasons.get(sim.fail,"탐험 완료") if done else "일시정지",60)
	center(488,"%.2f초     ·     %.2f%%     ·     %.0f px/s" % [maxf(0,sim.clock.elapsed/1e6),floori(sim.clock.progress()*10000)/100.0,sim.speed],32)
	center(552,"점프 %d회     이단 %d회     최고 상승 %.1f px" % [sim.counts[0],sim.counts[1],sim.peak],29,TEAL)
	for i in 2:
		var t := ("새 테스트" if done else "계속하기") if i==0 else "RUN 설정으로"
		draw_rect(Rect2(647,613+i*90,626,76),TEAL if selected==i else Color("253755"))
		draw_string(board.font,Vector2(647,662+i*90),t,HORIZONTAL_ALIGNMENT_CENTER,626,30,INK if selected==i else MILK)
	center(838,"↑ ↓   선택      Enter / A   확인      F5   기록 저장      F6   최근 5초",22)

var auto_distance=false
func _draw():
	if sim==null:
		return
	terrain()
	if sim.skyfall: SkyView.paint(self,sim,inspect)
	if not live: particles()
	var t := sim.clock.elapsed/1e6
	var a := runner.position
	var manual:=sim.finish_x>0
	if studio:
		caption(48,62,("FREE   /   직접 이동" if manual and not auto_distance else "AUTO   /   자동 전진"),26,TEAL)
	if manual:
		caption(1350,62,"%.0f / %.0f px    %.1f초"%[sim.x,sim.finish_x,maxf(0,t)],24)
	if t>=0:
		var progress:=sim.x/sim.finish_x if manual else sim.clock.progress()
		draw_rect(Rect2(747,42,360,12),Color("819aba69"))
		draw_rect(Rect2(747,42,360*progress,12),TEAL)
		caption(1124,59,"%d%%" % floori(progress*100),28)
		if icons and sim.air and not exit_pose: icons_at(a)
		if t<.4:
			center(450,"GO!",110,Color(TEAL,clampf((.4-t)/.15,0,1)))
	else:
		center(258,("AUTO" if auto_distance else "FREE")+"    /    맵 끝까지 이동" if manual else "%s     /     %d s" % [sim.clock.stage_id,sim.clock.target/1e6],36,TEAL)
		var age := t-floorf(t)
		center(456,str(ceili(-t)),160+roundi(32*maxf(0,1-age/.15)),Color(MILK,clampf((1-age)/.15,0,1)))
		if studio:
			center(548,"A · D 또는 ← →   이동     /     키를 놓으면 정지" if manual and not auto_distance else "자동 전진    /    "+("끝까지 이동" if manual else "지정 시간 생존"),29)
			center(601,"Space   점프·이단 점프     /     Esc   편집 복귀",25)
		else:
			center(548,"Space / A   점프와 이단 점프     ·     Esc / +   일시정지",29)
			center(601,"F3   궤적과 판정 표시     ·     F5   기록 저장",25)
	if inspect:
		diagnostics()
	if live and sim.skyfall and cursor==live.history.size()-1 and live.fail=="METEOR":
		center(210,"피격   "+live.skyfall.victim.id+"   "+SkyView.TYPES[live.skyfall.victim.kind],28,TEAL)
	if sim.obstacles and not sim.obstacles.contact.is_empty() and live:
		center(210,"충돌  "+" · ".join(sim.obstacles.contact.ids)+"     %.3f ms" % (sim.obstacles.contact.hit_us/1000),28,TEAL)
	if board.settings.show_fps:
		caption(1750,62,"%d FPS" % Engine.get_frames_per_second(),24)
	if exit_pose: return
	if frozen(): SkyView.freeze(self,sim,done_age)
	elif sim.clock.paused or not sim.clock.result.is_empty():
		if blurred: draw_texture_rect(blurred,Rect2(0,0,1920,1080),false)
		panel(not sim.clock.result.is_empty())
	if not studio and sim.track and t<0: center(657,"F8   지형 지도     ·     F10   지도 저장",24,TEAL)
	if sim.archive and sim.track and t<0: center(722,"F4   저장 기록 재생     ·     F9   누적 실패 분포",24,TEAL)
	if saved: center(95,"저장 기록 재생 중",22,TEAL)
	if replay: center(132,"입력 재현 중      F7 / Esc   복귀",25,TEAL)
	if live:
		draw_rect(Rect2(503,95,914,69),INK)
		center(140,"기록  %.3f초     ← →  한 프레임     ↓ ↑  30프레임     F6  복귀" % t,25,TEAL)
	if map_open: MapView.paint(self,sim,map_section,board.font)
	if message_left>0:
		center(140,message,25,TEAL)
