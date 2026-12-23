extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
const TITLE=["A   운석 없음","B   구간형","C   상시형"]
var settings_rect=Rect2(1190,107,622,84)
func settings_button():
	draw_rect(settings_rect,Color("275870") if settings_rect.has_point(get_local_mouse_position()) else Color("17394b"))
	draw_rect(settings_rect,TEAL,false,2)
	caption(1330,160,"F8     상시형 운석 설정",32,TEAL)

const DESC=["지형만   ·   낙하 없음","평원과 분지   ·   5회, 총 10개"]

func card(i:int):
	return Rect2(108+i*576,240,552,208)

func slot(i:int):
	return Rect2(108+244*i,613,232,91)

func menu_draw():
	ridge(0,950,330,120,.12,Color("494267"))
	ridge(1,1060,245,82,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("06112298"))
	caption(108,85,"ODYSSEY    /    RUN      +      TRAVERSE    60",30,TEAL)
	caption(108,177,"귀환 경로   /   60초 비교",56)
	settings_button()
	for i in 3:
		var r=card(i)
		var col=TINT[i]
		draw_rect(r,Color("203651") if r.has_point(get_local_mouse_position()) else Color("101e34"))
		draw_rect(r,col if board.mode==i+1 else Color("466079"),false,3)
		var a=r.position.x+34
		caption(a,303,"%d    %s"%[i+1,TITLE[i]],38,col)
		caption(a,359,DESC[i] if i<2 else board.panel.summary(),24)
		draw_line(Vector2(a,382),Vector2(a+480,382),Color("34465b"),2)
		caption(a,421,board.records[i] if board.records[i] else "처음부터 시작   →",21,col)
	caption(108,522,"구간 연습    /    "+TITLE[board.mode-1],30,TINT[board.mode-1])
	caption(684,522,"아래 구간을 누르면 해당 지점 직전부터 달립니다. 연습은 기록에서 제외됩니다.",24)
	for i in [2,5]:
		var a=108+1704*Route.STARTS[i]/Route.LENGTH
		var b=108+1704*Route.STARTS[i+1]/Route.LENGTH
		draw_rect(Rect2(a,540,b-a,71),Color("ffc27720"))
		caption(a+12,560,"B",20,AMBER)
	for s in sim.track.parts:
		var path=PackedVector2Array()
		for j in 17:
			var at=lerpf(s.left,s.right,j/16.0)
			path.append(Vector2(108+1704*at/Route.LENGTH,587-s.height(at)*.078))
		draw_polyline(path,Color("85a8c9"),3,true)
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
		center(795,"패턴 #%d     ·     35,500 px   ·   시간 제한 없음   ·   F8   상시형 설정"%board.pattern,28,AMBER)
	center(856,"Tab    같은 출발점에서 A → B → C 전환     /     R    같은 패턴 재시작",26,AMBER)
	center(927,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        Esc    종료",27)
	center(990,"1 · 2 · 3   전체 코스     /     F1 ~ F7   구간 연습     /     R   같은 패턴 재시작     /     N   새 패턴",25,TEAL)

func _draw():
	if not sim: return
	if board.menu:
		menu_draw()
		return
	terrain()
	if sim.skyfall:
		SkyView.paint(self,sim,false)
		if sim.skyfall.active or sim.skyfall.due:
			center(135,"%d차    /    운석 %d개    %s"%[sim.skyfall.pin_cursor,sim.skyfall.burst_size,("시차" if sim.skyfall.stagger else "동시") if board.mode==3 and sim.skyfall.burst_size>1 else ""],27,TINT[mini(2,sim.skyfall.burst_size-1)])
		var count=sim.skyfall.pin_cursor
		var status="%d / 5회"%count if board.mode==2 else "%d회"%count
		caption(1440,110,"패턴 %04d    ·    %s    ·    %d개"%[sim.pattern,status,sim.skyfall.total],22,TEAL)
		for b in sim.skyfall.active:
			var t=b.stop-b.at
			var hit=world(b.x+b.vx*t,b.y+b.vy*t-b.r)
			var ink=TINT[(int(b.id.right(1))-1)%3]
			draw_line(hit-Vector2(22,0),hit+Vector2(22,0),ink,5,true)
			draw_dashed_line(hit,world(b.x+b.vx*(sim.now-b.at),b.y+b.vy*(sim.now-b.at)),Color(ink,.68),2,12)
	particles()
	var tint=TINT[board.mode-1]
	caption(48,70,"%s    /    %02d   %s"%[TITLE[board.mode-1],sim.zone()+1,Route.NAMES[sim.zone()]],32,tint)
	if board.mode==3: caption(48,116,"F8    "+board.panel.summary(),22,AMBER)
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
		center(321,TITLE[board.mode-1]+"     ·     Tab  방식 전환",41,tint)
		center(495,str(ceili(-sim.clock.elapsed/1e6)),130)
		center(575,"A · D  또는  ← →   이동      Space   점프 · 이단 점프      Esc   코스 선택",28)
