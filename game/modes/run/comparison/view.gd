extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
const TITLE=["고정 궤적","변화 궤적","변화 + 추격"]
const DESC=["같은 궤적 반복   ·   3개 × 7회","방향 · 속도 · 시차 변화   ·   3개 × 7회","변화 궤적과 동일   ·   후방 붕괴"]

func card(i:int):
	return Rect2(108+i*576,240,552,208)

func slot(i:int):
	return Rect2(108+244*i,613,232,91)

func menu_draw():
	ridge(0,950,330,120,.12,Color("494267"))
	ridge(1,1060,245,82,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("06112298"))
	caption(108,85,"ODYSSEY    /    RUN      +      ORBIT",30,TEAL)
	caption(108,177,"기지 접근로   /   궤적 읽기",56)
	caption(1210,170,"변화  #%d      ·      34,200 px      ·      약 60초"%board.pattern,27)
	for i in 3:
		var r=card(i)
		var col=TINT[i]
		draw_rect(r,Color("203651") if r.has_point(get_local_mouse_position()) else Color("101e34"))
		draw_rect(r,col if board.mode==i+1 else Color("466079"),false,3)
		var a=r.position.x+34
		caption(a,303,"%d    %s"%[i+1,TITLE[i]],38,col)
		caption(a,359,DESC[i],26)
		draw_line(Vector2(a,382),Vector2(a+480,382),Color("34465b"),2)
		caption(a,421,board.records[i] if board.records[i] else "처음부터 시작   →",24,col)
	caption(108,522,"구간 연습    /    "+TITLE[board.mode-1],30,TINT[board.mode-1])
	caption(684,522,"아래 구간을 누르면 해당 지점 직전부터 달립니다. 연습은 기록에서 제외됩니다.",24)
	for s in sim.track.parts:
		var path=PackedVector2Array()
		for j in 17:
			var at=lerpf(s.left,s.right,j/16.0)
			path.append(Vector2(108+1704*at/Route.LENGTH,594-s.height(at)*.09))
		draw_polyline(path,Color("85a8c9"),3,true)
	for i in 7:
		var col=TINT[board.mode-1]
		var r=slot(i)
		var x=Route.Cross.CENTERS[i]
		var s=sim.track.parts[sim.track.index(x)]
		draw_circle(Vector2(108+1704*x/Route.LENGTH,594-s.height(x)*.09),8,col)
		draw_rect(r,Color("304661") if r.has_point(get_local_mouse_position()) else INK)
		draw_rect(r,col if i==board.entry else Color("3c5470"),false,2)
		caption(r.position.x+28,671,"F%d   %s"%[i+1,Route.NAMES[Route.STARTS.bsearch(x,false)-1]],24,col)
	if board.result:
		center(795,"%s    ·    %s    /    %s    ·    %.1f초    ·    점프 %d회    이단 %d회"%["전체" if board.entry<0 else "F%d 연습"%(board.entry+1),board.result,Route.NAMES[sim.zone()],sim.now,sim.counts[0],sim.counts[1]],31,TINT[board.mode-1])
	else:
		center(795,"점선은 운석이 지나갈 길입니다.   먼저 떨어질 운석과 다음 착지 지점을 함께 보세요.",28,AMBER)
	center(856,"Tab    같은 자리에서 궤적 5종 차례로 비교     /     R    방금 궤적 다시 도전",26,AMBER)
	center(927,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        Esc    종료",27)
	center(990,"1 ~ 3   전체 코스     /     F1 ~ F7   구간 연습     /     R   같은 패턴 재시작     /     N   새 변화 패턴",25,TEAL)

func collapse():
	var edge=world(sim.front,0).x
	var margin=(sim.x-sim.front)/sim.pursuit_speed
	var col=Color("ffa18b") if margin<1.5 else AMBER
	draw_rect(Rect2(32,95,420,80),Color("061122af"))
	caption(50,136,"붕괴까지   %.1f초   ·   %.0f px/s"%[margin,sim.pursuit_speed],26,col)
	draw_rect(Rect2(50,155,320,8),Color("322943"))
	draw_rect(Rect2(50,155,clampf(margin/3.14,0,1)*320,8),col)
	if edge<0: return
	var s=sim.track.parts[sim.track.index(sim.front)]
	var top=world(sim.front,s.height(sim.front))
	draw_rect(Rect2(0,185,edge,895),Color("6311294a"))
	draw_dashed_line(Vector2(edge,185),Vector2(edge,1080),HOT,4,17)
	for i in 26:
		var t=fposmod(sim.now*1.8+i*.37,1.0)
		var pos=top+Vector2(-t*(85+sin(i)*60),t*t*370-40*sin(t*PI))
		var a=Vector2.from_angle(8*t+i)*(6+i%11)
		draw_colored_polygon(PackedVector2Array([pos+a,pos-a*.7,pos+a.orthogonal()]),HOT if i%4==0 else Color("885372"))

func _draw():
	if not sim: return
	if board.menu:
		menu_draw()
		return
	if sim.chase: terrain_start=sim.front
	terrain()
	if sim.skyfall:
		SkyView.paint(self,sim,false)
		if sim.skyfall.active or sim.skyfall.due:
			center(135,"구간 %d    /    운석 %d개"%[sim.skyfall.pin_cursor,sim.skyfall.burst_size],27,TINT[sim.skyfall.burst_size-1])
		if board.mode>=1:
			caption(1440,110,("고정" if board.mode==1 else "패턴 %04d"%sim.pattern)+"    ·    구간 %d / 7"%sim.skyfall.pin_cursor,22,TEAL)
			for b in sim.skyfall.active:
				var t=b.stop-b.at
				var hit=world(b.x+b.vx*t,b.y+b.vy*t-b.r)
				var ink=TINT[int(b.id.right(1))-1]
				draw_line(hit-Vector2(22,0),hit+Vector2(22,0),ink,5,true)
				draw_dashed_line(hit,world(b.x+b.vx*(sim.now-b.at),b.y+b.vy*(sim.now-b.at)),Color(ink,.68),2,12)
	particles()
	if sim.chase: collapse()
	var tint=TINT[board.mode-1]
	if board.quick: center(945,"빠른 비교     /     Tab   다음 궤적       R   재도전",28,AMBER)
	caption(48,70,"%s    /    %02d   %s"%[TITLE[board.mode-1],sim.zone()+1,Route.NAMES[sim.zone()]],32,tint)
	var progress=inverse_lerp(23280.0 if board.quick else 0.0,sim.finish_x,sim.x)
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
		center(484,"일시정지",55)
		center(568,"P   계속하기     /     R   재시작     /     Esc   코스 선택",29,TEAL)
	elif sim.clock.elapsed<0:
		center(321,TITLE[board.mode-1],41,tint)
		center(495,str(ceili(-sim.clock.elapsed/1e6)),130)
		center(575,"A · D  또는  ← →   이동      Space   점프 · 이단 점프      Esc   코스 선택",28)
