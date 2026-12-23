extends "res://modes/run/lab.gd"
const Route=preload("res://modes/run/comparison/route.gd")
const HOT=Color("ff8066")
const AMBER=Color("ffc277")
const TINT=[TEAL,AMBER,HOT]
var fields=[Route.field(1),Route.field(2),Route.field(3)]
func card(i):
	return Rect2(108,223+i*207,1704,185)

func profile(i):
	var r=card(i)
	var col=TINT[i]
	var hover=r.has_point(get_local_mouse_position())
	draw_rect(r,Color("203654") if hover else Color("101e34ed"))
	draw_rect(r,col if hover or i+1==board.mode else Color("3c536c"),false,2)
	var y=r.position.y
	caption(146,y+56,"%d    %s    /    %s"%[i+1,["A","B","C"][i],Route.NAMES[i]],36,col)
	caption(146,y+103,Route.NOTES[i],25)
	caption(146,y+153,board.records[i] if board.records[i] else "처음부터 달리기   →",23,col)
	var x0=740
	var scale_x=1030.0/Route.LENGTH
	for section in 3:
		var left=x0+Route.ENTRY[i][section]*scale_x
		draw_dashed_line(Vector2(left,y+51),Vector2(left,y+160),Color("58728f"),1.5,6)
		caption(left,y+36,"F%d"%(section+1),21,Color("9ab3cc"))
	for part in fields[i].parts:
		var path=PackedVector2Array()
		for j in 31:
			var at=lerpf(part.left,part.right,j/30.0)
			path.append(Vector2(x0+at*scale_x,y+121-part.height(at)*.148))
		var shape=path.duplicate()
		shape.append(Vector2(path[-1].x,y+173))
		shape.append(Vector2(path[0].x,y+173))
		draw_colored_polygon(shape,Color(col,.14))
		draw_polyline(path,col,4,true)

func menu_draw():
	ridge(0,950,330,120,.12,Color("494267"))
	ridge(1,1060,245,82,.3,Color("252743"))
	draw_rect(Rect2(0,0,1920,1080),Color("06112298"))
	caption(108,77,"ODYSSEY    /    RUN      +      TERRAIN",30,TEAL)
	caption(108,164,"행성 표면   /   지형 비교",53)
	caption(1190,158,"각 8,400 px     ·     직접 이동     ·     시간 제한 없음",26)
	for i in 3: profile(i)
	center(884,board.result if board.result else "숫자 키 또는 클릭으로 코스 선택    ·    F1 ~ F3   현재 코스의 구간별 출발",27,TINT[board.mode-1])
	center(954,"A · D  또는  ← →   이동        Space   점프 · 2단 점프        P   일시정지        Esc   나가기",27)
	center(1010,"R   다시 시작       /       Tab   다음 코스       /       F1   처음       F2   중반       F3   후반",25,TEAL)

func _draw():
	if not sim: return
	if board.menu:
		menu_draw()
		return
	terrain()
	particles()
	var tint=TINT[board.mode-1]
	caption(48,70,"%s    /    %s"%[["A","B","C"][board.mode-1],Route.NAMES[board.mode-1]],32,tint)
	caption(48,114,"F1   처음     F2   중반     F3   후반     ·     R   재시작",22)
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

		center(484,"일시정지",55)
		center(568,"P   계속하기     /     R   재시작     /     Esc   코스 선택",29,TEAL)
	elif sim.clock.elapsed<0:
		center(321,Route.NAMES[board.mode-1]+"     ·     Tab  다음 코스",41,tint)
		center(495,str(ceili(-sim.clock.elapsed/1e6)),130)
		center(575,"A · D  또는  ← →   이동      Space   점프 · 이단 점프      Esc   코스 선택",28)
