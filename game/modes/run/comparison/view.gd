extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT,Color("ff9e70"),Color("8ecbff"),Color("ff9cc3")]
const TITLE=["지형 공략","환경 돌파","붕괴 탈출","근접 추격","랜덤 유성우","추격 + 유성우"]
const DESC=["곡선 · 단차 · 협곡 · 도크","지형 + 암석 9개 · 별똥별 8개","D-2와 동일한 배치 + 후방 붕괴","D-3보다 가까운 붕괴선 · 고정 낙하","D-2에서 방향 · 위치 · 시점 변경","D-4의 붕괴선 + D-5의 랜덤 낙하"]

func card(i:int):
	return Rect2(108+(i%3)*576,437+180*floori(i/3.0),552,162)

func control_box(r:Rect2,label:String,col:Color):
	draw_rect(r,Color("284966") if r.has_point(get_local_mouse_position()) else Color("112a41"))
	draw_rect(r,Color(col,.6),false,2)
	draw_string(board.font,r.position+Vector2(0,39),label,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,26,col)

func menu_draw():
	ridge(0,930,320,110,.12,Color("494267"))
	ridge(1,1020,230,80,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("0611228c"))
	caption(108,90,"기지 접근로    /    D-5 · D-6 비교 설정",39,TEAL)
	caption(1000,88,"34,200 px    ·    약 60초    ·    달리기 600 px/s",24)
	control_box(board.reset_rect(),"기본값 복원",MILK)
	for i in 3:
		var rect=board.cell(i)
		var x=108+i*576
		var col=TINT[4 if i==0 else 5]
		draw_rect(Rect2(x,138,552,151),Color("0c172bef"))
		caption(x+21,211,["운석 수","붕괴 최저","붕괴 최고"][i],27,col)
		caption(x+21,268,["D-5 · D-6 공통    /    0~32개","D-6 근접 시    /    1~900 px/s","D-6 멀어질 때    /    1~900 px/s"][i],22)
		control_box(Rect2(rect.position-Vector2(66,0),Vector2(58,58)),"−",MILK)
		control_box(rect,str(board.tuning[i]),col)
		control_box(Rect2(rect.position+Vector2(146,0),Vector2(58,58)),"+",MILK)
	var tip="숫자 클릭 후 Enter로 적용    ·    최저와 최고를 같게 두면 고정 속도"
	if board.tuning[1]>600: tip="붕괴 최저 속도가 달리기보다 빠릅니다. 완주가 어려울 수 있습니다."
	caption(108,324,tip,22,AMBER)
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
	for i in 6:
		var r=card(i)
		var col=TINT[i]
		var hover=r.has_point(get_local_mouse_position())
		draw_rect(r,Color("1d354c") if hover else Color("101e34"))
		draw_rect(r,col if hover or board.mode==i+1 else Color("364865"),false,3)
		var a=r.position.x+34
		var y=r.position.y
		caption(a,y+49,"D-%d    %s"%[i+1,TITLE[i]],33,col)
		var desc=DESC[i]
		if i==4: desc="운석 %d개    /    붕괴 없음"%board.tuning[0]
		if i==5: desc="운석 %d개    /    붕괴 %d~%d px/s"%board.tuning
		caption(a,y+91,desc,24)
		draw_line(Vector2(a,y+110),Vector2(a+480,y+110),Color("34465b"),2)
		var record=board.records[i] if board.records[i] else "첫 도전    →"
		if i>=4 and board.tags[i-4]: record=board.tags[i-4]+"    "+record
		caption(a,y+145,record,20 if i>=4 else 25,col)
	if board.result:
		center(849,"D-%d    %s    /    %s    ·    점프 %d회    이단 %d회"%[board.mode,board.result,Route.NAMES[sim.zone()],sim.counts[0],sim.counts[1]],32,TINT[board.mode-1])
	else:
		center(849,"좁은 바위에서는 방향키를 놓고 착지하세요. 긴 틈에서는 하강 중에 두 번째 점프를 쓰세요.",28,AMBER)
	center(945,"A · D  또는  ← →    이동        Space    점프 · 이단 점프        P    일시정지        R    재시작        Esc    종료",27)
	center(1006,"1~6   코스 시작     /     D-5 · D-6에서 R   같은 패턴 재시작     N   새 패턴     /     기록은 실행 중에만 유지",22,TEAL)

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
		if board.mode>=5:
			caption(1440,110,"패턴 %04d    ·    운석 %d / %d"%[sim.pattern,sim.skyfall.pin_cursor,sim.skyfall.drops.size()],22,TEAL)
			for b in sim.skyfall.active:
				var t=b.stop-b.at
				var hit=world(b.x+b.vx*t,b.y+b.vy*t-b.r)
				draw_line(hit-Vector2(22,0),hit+Vector2(22,0),AMBER,5,true)
				draw_dashed_line(hit,world(b.x+b.vx*(sim.now-b.at),b.y+b.vy*(sim.now-b.at)),Color(AMBER,.42),2,12)
	particles()
	if sim.chase: collapse()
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
