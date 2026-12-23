extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
const TITLE=["지형 공략","환경 돌파","붕괴 탈출"]
const DESC=["곡선 · 단차 · 협곡 · 도크","지형 + 암석 9개 · 별똥별 8개","D-2와 동일한 배치 + 후방 붕괴"]

func card(i:int):
	return Rect2(108+i*576,475,552,265)

func menu_draw():
	ridge(0,930,320,110,.12,Color("494267"))
	ridge(1,1020,230,80,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("0611228c"))
	caption(108,105,"ODYSSEY     /     RUN                                      FIELD   D    ·    34,200 px    /    약 60초",30,TEAL)
	caption(108,207,"기지 접근로",68)
	caption(108,270,"같은 지형을 세 가지 조건으로 달려보세요.   숫자 키 또는 클릭으로 시작합니다.",30)
	for s in sim.track.parts:
		var path=PackedVector2Array()
		for j in 17:
			var at=lerpf(s.left,s.right,j/16.0)
			path.append(Vector2(108+1704*at/Route.LENGTH,423-s.height(at)*.15))
		draw_polyline(path,TEAL,4,true)
	if board.mode>1:
		for at in Route.ROCKS:
			var s=sim.track.parts[sim.track.index(at)]
			draw_circle(Vector2(108+1704*at/Route.LENGTH,415-s.height(at)*.15),6,AMBER)
	if board.result!="":
		var end=Vector2(108+1704*sim.x/Route.LENGTH,423-sim.y*.15)
		draw_line(end,end+Vector2.UP*35,MILK,3)
		draw_circle(end,7,MILK)
	for i in 3:
		var r=card(i)
		var col=TINT[i]
		var hover=r.has_point(get_local_mouse_position())
		draw_rect(r,Color("1d354c") if hover else Color("101e34"))
		draw_rect(r,col if hover or board.mode==i+1 else Color("364865"),false,3)
		var a=r.position.x+34
		caption(a,543,"D-%d    %s"%[i+1,TITLE[i]],39,col)
		caption(a,607,DESC[i],26)
		draw_line(Vector2(a,648),Vector2(a+480,648),Color("34465b"),2)
		caption(a,700,board.records[i] if board.records[i] else "첫 도전    →",25,col)
	if board.result:
		center(820,"D-%d    %s    /    %s    ·    점프 %d회    이단 %d회"%[board.mode,board.result,Route.NAMES[sim.zone()],sim.counts[0],sim.counts[1]],32,TINT[board.mode-1])
	else:
		center(820,"좁은 바위에서는 방향키를 놓고 착지하세요. 긴 틈에서는 하강 중에 두 번째 점프를 쓰세요.",28,AMBER)
	center(945,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        R    재시작        Esc    종료",27)
	center(1006,"숫자 1 · 2 · 3으로 플레이 중에도 코스를 바꿀 수 있습니다. 기록은 실행 중에만 유지됩니다.",22,TEAL)

func collapse():
	var edge=world(sim.front,0).x
	var margin=(sim.x-sim.front)/Route.RATE
	var col=Color("ffa18b") if margin<1.5 else AMBER
	draw_rect(Rect2(32,95,420,80),Color("061122af"))
	caption(50,136,"붕괴까지   %.1f초   ·   정지 기준"%margin,26,col)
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
	if board.mode==3: terrain_start=sim.front
	terrain()
	if sim.skyfall: SkyView.paint(self,sim,false)
	particles()
	if board.mode==3: collapse()
	var tint=TINT[board.mode-1]
	caption(48,70,"D-%d     /     %02d   %s"%[board.mode,sim.zone()+1,Route.NAMES[sim.zone()]],32,tint)
	draw_rect(Rect2(652,48,580,12),Color("45536a"))
	draw_rect(Rect2(652,48,580*sim.x/sim.finish_x,12),tint)
	caption(1250,67,"%d%%"%floori(sim.x/sim.finish_x*100),26)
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
