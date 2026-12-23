extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
func title(i):
	return "중력  %d   ×%.2f"%[i+1,board.env_panel.values[i]]
const WEATHER=["운석 없음","구간형","상시형"]
var settings_rect=Rect2(1110,107,334,84)
var air_rect=Rect2(1460,107,352,84)
func settings_button():
	draw_rect(air_rect,Color("13796f") if air_rect.has_point(get_local_mouse_position()) else Color("125557"))
	draw_rect(air_rect,TEAL,false,2)
	caption(1516,160,"F9    중력 · 바람",30,TEAL)
	draw_rect(settings_rect,Color("275870") if settings_rect.has_point(get_local_mouse_position()) else Color("17394b"))
	draw_rect(settings_rect,TEAL,false,2)
	caption(1150,160,"F8    상시형 운석",30,TEAL)


func card(i:int):
	return Rect2(108+i*576,240,552,208)

func slot(i:int):
	return Rect2(108+244*i,613,232,91)

const FROST=Color("96eaff")
func ice_button(i):
	return [Rect2(670,107,260,84),Rect2(942,107,72,84),Rect2(1026,107,72,84)][i]

func draw_ice():
	if not sim.surface: return
	for strip in (Route.ICE if sim.surface==1 else [[0,Route.LENGTH]]):
		for s in sim.track.parts:
			var a=maxf(s.left,strip[0])
			var b=minf(s.right,strip[1])
			if a>=b or world(a,0).x>1930 or world(b,0).x< -10: continue
			var edge=PackedVector2Array()
			for j in 25:
				var at=lerpf(a,b,j/24.0)
				edge.append(world(at,s.height(at)))
			var poly=edge.duplicate()
			for j in range(24,-1,-1): poly.append(edge[j]+Vector2(0,30))
			draw_colored_polygon(poly,Color("409cccce"))
			draw_polyline(edge,FROST,7,true)
			for j in range(ceili(a/65.0),ceili(b/65.0)):
				var pt=world(j*65,s.height(j*65))
				draw_line(pt+Vector2(-9,25),pt+Vector2(5,9),FROST,3,true)

func draw_crust():
	for p in sim.patches:
		var a=world(p.a,p.strip.start)
		var b=world(p.b,p.strip.start)
		if a.x>1920 or b.x<0: continue
		var mid=(a+b)*.5
		if p.gone:
			var t=sim.now-p.at
			if t<.65:
				for j in 12:
					var q=a.lerp(b,(j+.5)/12)+Vector2(0,1000*t*t+15*(j%3))
					draw_circle(q,12-j%5,Color(HOT,1-t/.65))
			continue
		var active=p.at>=0
		var ink=HOT.lerp(Color.WHITE,.35+.35*sin(sim.now*26)) if active else HOT
		draw_rect(Rect2(a,Vector2(b.x-a.x,44)),Color("782f49"))
		draw_line(a,b,ink,7)
		var n=ceili((b.x-a.x)/65)
		for j in n:
			var v=a.lerp(b,(j+.5)/n)
			draw_polyline(PackedVector2Array([v,v+Vector2(-10,14),v+Vector2(7,20),v+Vector2(-6,43)]),ink,3)
		if active:
			var left=maxf(0,p.at-sim.now)
			draw_line(a+Vector2(0,49),a.lerp(b,clampf(left/sim.delay,0,1))+Vector2(0,49),ink,6)
			draw_rect(Rect2(mid+Vector2(-58,-168),Vector2(116,48)),INK)
			caption(mid.x-45,mid.y-134,"%.2f초"%left,26,ink)

func draw_vents():
	for start in sim.vents:
		var s=sim.track.parts[sim.track.index(start)]
		var a=world(start,s.height(start))
		if a.x< -280 or a.x>2100: continue
		var b=world(start+Route.WIDTH,s.height(start+Route.WIDTH))
		var spent=sim.used.has(start)
		var age=sim.now-sim.burst_time
		var burst=start==sim.last_vent and age<.75
		var ink=Color("736477") if spent and not burst else AMBER
		draw_line(a,b,Color("452645"),18,true)
		draw_line(a,b,ink,9,true)
		if spent and not burst: continue
		for i in 19:
			var f=fposmod(i*.618,1)
			var t=fposmod(sim.now*(2.8 if burst else 1.1)+i*.32,1)
			var height=(460*sin(PI*age/.75) if burst else 85)*t
			var p=a.lerp(b,f)+Vector2((f-.5)*height*.48,-height)
			draw_line(p,p+Vector2(0,-(40 if burst else 11)),Color(ink,(1-t)*.85),5 if burst else 3,true)
		for i in 2:
			var c=a.lerp(b,.5)+Vector2(0,-47-i*21+5*sin(sim.now*5))
			draw_polyline(PackedVector2Array([c+Vector2(-18,12),c,c+Vector2(18,12)]),ink,5,true)

func menu_draw():
	ridge(0,950,330,120,.12,Color("494267"))
	ridge(1,1060,245,82,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("06112298"))
	caption(108,85,"ODYSSEY   /   RUN 60   ·   CRUST",30,TEAL)
	caption(108,177,"귀환 경로   /   균열 지대",45)
	settings_button()
	for i in 3:
		var r=ice_button(i)
		draw_rect(r,Color("23516a") if r.has_point(get_local_mouse_position()) else INK)
		draw_rect(r,FROST,false,2)
		caption(r.position.x+24,160,["C   "+Route.CRUST[board.crust],"−","+"][i],29,FROST)
	caption(670,85,"붕괴까지 %.2f초   − / +     G  %s ×%.2f  (, .)     I  %s %.1f초  [ ]"%[sim.delay,Route.VENT_MODES[board.geyser],sim.boost,Route.FLOORS[board.surface],sim.glide_seconds],24,FROST)
	for i in 3:
		var r=card(i)
		var col=TINT[i]
		draw_rect(r,Color("203651") if r.has_point(get_local_mouse_position()) else Color("101e34"))
		draw_rect(r,col if board.mode==i+1 else Color("466079"),false,3)
		var a=r.position.x+34
		caption(a,303,title(i),38,col)
		caption(a,359,"%.0f px   ·   %.1f초   ·   %.0f px 이동"%[270/board.env_panel.values[i],1.2/board.env_panel.values[i],720/board.env_panel.values[i]],24)
		draw_line(Vector2(a,382),Vector2(a+480,382),Color("34465b"),2)
		caption(a,421,board.records[i] if board.records[i] else "처음부터 시작   →",21,col)
	caption(108,522,"구간 연습    /    "+title(board.mode-1),30,TINT[board.mode-1])
	caption(684,522,"위 수치는 무풍 평지 최고 속도에서 한 번 점프했을 때의 높이, 체공 시간, 전진 거리입니다.",24)
	for i in ([2,5] if board.weather==2 else []):
		var a=108+1704*Route.STARTS[i]/Route.LENGTH
		var b=108+1704*Route.STARTS[i+1]/Route.LENGTH
		draw_rect(Rect2(a,540,b-a,71),Color("ffc27720"))
		caption(a+12,560,"☄",20,AMBER)
	for s in sim.track.parts:
		var path=PackedVector2Array()
		for j in 17:
			var at=lerpf(s.left,s.right,j/16.0)
			path.append(Vector2(108+1704*at/Route.LENGTH,587-s.height(at)*.078))
		draw_polyline(path,Color("85a8c9"),3,true)
		for j in 16:
			if sim.icy(lerpf(s.left,s.right,(j+.5)/16.0)): draw_line(path[j],path[j+1],FROST,6,true)
	for start in sim.vents:
		var h=sim.track.parts[sim.track.index(start)].height(start)
		var p=Vector2(108+1704*start/Route.LENGTH,587-h*.078)
		draw_circle(p,7,AMBER)
		caption(p.x-10,p.y-12,"↑",22,AMBER)
	for p in sim.patches:
		var point=Vector2(108+1704*p.a/Route.LENGTH,587-p.strip.start*.078)
		draw_line(point,point+Vector2(1704*(p.b-p.a)/Route.LENGTH,0),HOT,9)
	for i in 7:
		var col=TINT[board.mode-1]
		var r=slot(i)
		var x=Route.STARTS[i]
		var s=sim.track.parts[sim.track.index(x)]
		draw_circle(Vector2(108+1704*x/Route.LENGTH,587-s.height(x)*.078),8,col)
		draw_rect(r,Color("304661") if r.has_point(get_local_mouse_position()) else INK)
		draw_rect(r,col if i==board.entry else Color("3c5470"),false,2)
		caption(r.position.x+28,671,"F%d   %s"%[i+1,Route.NAMES[Route.STARTS.bsearch(x,false)-1]],24,col)
	if board.result:
		center(795,"%s    ·    %s    /    %s    ·    %.1f초    ·    운석 %d개    점프 %d회    이단 %d회"%["전체" if board.entry<0 else "F%d 연습"%(board.entry+1),board.result,Route.NAMES[sim.zone()],sim.now,sim.skyfall.total if sim.skyfall else 0,sim.counts[0],sim.counts[1]],31,TINT[board.mode-1])
	else:
		center(795,"붉은 지면은 밟으면 무너집니다. 점프로 피하거나 단단한 땅으로 이동하세요.    /    F3   연속 균열    /    패턴 #%d"%board.pattern,26,AMBER)
	var env=board.env_panel.values
	center(856,"W   바람 [ %s ]   ·   %d px/s   ·   강풍 %.1f초 / 무풍 %.1f초       M   운석 [ %s ]       Tab   중력 전환"%[Route.WINDS[env[6]],env[3],env[4],env[5],WEATHER[board.weather-1]],26,AMBER)
	center(927,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        Esc    종료",27)
	center(990,"1 · 2 · 3   전체 코스     /     F1 ~ F7   구간 연습     /     R   같은 패턴 재시작     /     N   새 패턴",25,TEAL)

func draw_wind():
	var env=sim.settings
	var v=sim.wind_velocity()
	var text="W   무풍"
	if env[6]:
		var t=sim.wind_age()
		var sign_now=sim.wind_sign()
		if t<env[4]:
			text="W   %s   %d px/s   ·   %.1f초 후 무풍"%["순풍 →" if sign_now>0 else "역풍 ←",absf(v),env[4]-t]
		else:
			if env[6]==3: sign_now*=-1
			text="W   무풍   ·   %.1f초 후 %s"%[env[4]+env[5]-t,"순풍 →" if sign_now>0 else "역풍 ←"]
		for i in 32:
			var p=Vector2(fposmod(739*i+sim.now*sign_now*env[3]*2,2090)-85,247+(i*137)%746)
			draw_line(p,p+Vector2(v*.25,0),Color(TEAL,absf(v)*.00065),2)
	caption(48,198,text+"     /     F9   설정",23,TEAL)

func _draw():
	if not sim: return
	if board.menu:
		menu_draw()
		return
	terrain()
	draw_ice()
	draw_crust()
	draw_vents()
	if sim.skyfall:
		SkyView.paint(self,sim,false)
		if sim.skyfall.active or sim.skyfall.due:
			center(135,"%d차    /    운석 %d개    %s"%[sim.skyfall.pin_cursor,sim.skyfall.burst_size,("시차" if sim.skyfall.stagger else "동시") if board.weather==3 and sim.skyfall.burst_size>1 else ""],27,TINT[mini(2,sim.skyfall.burst_size-1)])
		var count=sim.skyfall.pin_cursor
		var status="%d / 5회"%count if board.weather==2 else "%d회"%count
		caption(1440,110,"패턴 %04d    ·    %s    ·    %d개"%[sim.pattern,status,sim.skyfall.total],22,TEAL)
		for b in sim.skyfall.active:
			var t=b.stop-b.at
			var hit=world(b.x+b.vx*t,b.y+b.vy*t-b.r)
			var ink=TINT[(int(b.id.right(1))-1)%3]
			draw_line(hit-Vector2(22,0),hit+Vector2(22,0),ink,5,true)
			draw_dashed_line(hit,world(b.x+b.vx*(sim.now-b.at),b.y+b.vy*(sim.now-b.at)),Color(ink,.68),2,12)
	particles()
	draw_wind()
	caption(48,240,"C   %s   %.2f초  (− / +)    ·    G   %s    /    I   %s"%[Route.CRUST[board.crust],sim.delay,Route.VENT_MODES[board.geyser],Route.FLOORS[sim.surface]],22,AMBER)
	var tint=TINT[board.mode-1]
	caption(48,70,"%s    /    %02d   %s"%[title(board.mode-1),sim.zone()+1,Route.NAMES[sim.zone()]],32,tint)
	caption(48,113,"M    "+WEATHER[board.weather-1]+"      /      Tab    중력 전환",22,tint)
	if sim.last_jump: caption(48,155,sim.last_jump,23)
	var progress=sim.x/sim.finish_x
	draw_rect(Rect2(652,48,580,12),Color("45536a"))
	draw_rect(Rect2(652,48,580*progress,12),tint)
	caption(1250,67,"%d%%"%floori(progress*100),26)
	caption(1440,67,"%.1f초    /    남은 거리  %d px"%[sim.now,ceili(sim.finish_x-sim.x)],26)
	var goal=world(sim.finish_x,0).x
	if goal<1920:
		draw_dashed_line(Vector2(goal,180),Vector2(goal,1080),TEAL,5,14)
		caption(goal-28,160,"도착",26,TEAL)
	if sim.air: icons_at(runner.position)
	if board.paused:
		draw_rect(Rect2(0,0,1920,1080),Color("071328aa"))
		settings_button()
		center(484,"일시정지",55)
		center(568,"P   계속하기     /     R   재시작     /     Esc   코스 선택",29,TEAL)
	elif sim.clock.elapsed<0:
		center(321,title(board.mode-1)+"     ·     Tab  중력 전환",41,tint)
		center(495,str(ceili(-sim.clock.elapsed/1e6)),130)
		center(575,"A · D  또는  ← →   이동      Space   점프 · 이단 점프      Esc   코스 선택",28)
