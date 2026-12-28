extends RefCounted
const Run=preload("res://editor/grade_run.gd")
const LABELS=["정지 출발","연속 주행","슬라이딩","이단 점프"]
const COLORS=["eff6ff","58ead4","ffd369","c6a1ff"]
var origin=-1.0
var delay=.55
var wait_seconds=0.0
var paths=[]
var focus=-1
var hill=null
var problem=""

var left_paths=[]
var source=null
var origin_y=0.0
var local_x=0.0
var direction=0
var left_hill=null

func reset():
	wait_seconds=0.0
	origin=-1
	source=null
	hill=null
	left_hill=null
	direction=0
	focus=-1
	paths.clear()
	left_paths.clear()

func pick(ui,x,y):
	var tolerance=12*(ui.view_top-ui.view_bottom)/ui.main_rect().size.y
	var nearest=INF
	var chosen=null
	var base=ui.model.track.parts[ui.model.track.index(x)]
	if x<=base.right: nearest=absf(base.height(x)-y)
	for b in ui.d.get("ledges",[]):
		if x<b.x or x>b.x+b.width: continue
		var distance=absf(b.y-y)
		if y<=b.y and y>=b.y-b.depth: distance=0
		if distance<=tolerance and distance<=nearest:
			nearest=distance
			chosen=b
	select(ui,x,chosen)

func extent_points(a,b):
	var points=[]
	for side in [1,-1]:
		if direction and direction!=side: continue
		var rows=paths if side==1 else left_paths
		for i in rows.size():
			if focus>=0 and i!=focus: continue
			for p in rows[i].points:
				if p.x>=a and p.x<=b: points.append(p)
	return points

func refresh(ui):
	if source!=null and not ui.d.get("ledges",[]).any(func(b):return is_same(b,source)):
		reset()
		ui.jump_arc.clear()
		return
	if source!=null: origin=source.x+minf(source.width,local_x)
	select(ui,origin,source)

func select(ui,at,block=null):
	origin=at
	if not is_same(source,block): wait_seconds=0.0
	source=block
	if source!=null: local_x=at-source.x
	paths.clear()
	left_paths.clear()
	hill=null
	left_hill=null
	ui.jump_arc.clear()
	ui.queue_redraw()
	var base=ui.model.track.parts[ui.model.track.index(at)]
	if at<0 or at>=ui.total or (source==null and at>base.right):
		origin=-1
		ui.note="도약할 지면 또는 독립 지형을 클릭하세요."
		return
	origin_y=source.y if source!=null else base.height(at)
	if ui.d.get("ledges",[]):
		var field=preload("res://modes/run/ledge_field.gd").new(ui.d.ledges,ui.Course)
		field.configure_routes(ui.model.track)
		if (at<=base.right and origin_y<base.height(at) and not field.open_face(at,base.height(at),origin_y)) or field.spawn_height(at,origin_y)>origin_y:
			origin=-1
			ui.note="출발 공간이 부족합니다. 천장 또는 겹친 지형을 확인하세요."
			return
	problem=Run.validate(ui)
	if problem:
		ui.note=problem
		return
	var options=ui.d.get("grade",Run.DEFAULT)
	var hills=Run.scan(ui.model.track,ui.total,options)
	for side in [1,-1]:
		var rows=paths if side==1 else left_paths
		var start=approach(ui,side,hills,options)
		for i in 4:
			rows.append(simulate(ui,i,at if i==0 else start,side))
	ui.jump_arc=paths[0].points
	var effects=ui.fx_panel.label(source) if source!=null else ""
	ui.note="착지 예측  ·  높이 %d px  ·  %s  ·  운석 제외  ·  바람은 기준 시각  ·  발판 대기 %.2f초"%[roundi(origin_y),effects,wait_seconds]

func approach(ui,side,hills,options):
	var start=clampf(origin-side*ui.speed*maxf(1.0,options.hold*2),0,ui.total-0.01)
	if source!=null:
		if source.get("effects",{}).has("3") or source.get("effects",{}).has("move"): return origin
		return clampf(start,source.x,source.x+source.width)
	for h in hills:
		if h.dir!=side: continue
		if h.a<=origin and origin<h.b:
			if side==1: hill=h
			else: left_hill=h
		var distance=origin-h.b if side==1 else h.a-origin
		if distance<=ui.speed*options.hold*2:
			if side==1 and h.a<=origin: start=minf(start,h.a)
			if side==-1 and h.b>=origin: start=maxf(start,h.b)
	for s in ui.model.track.parts:
		if not s.gap and not s.rise: continue
		if side==1 and start<s.right+s.gap and s.right+s.gap<=origin: start=s.right+s.gap
		if side==-1 and origin<=s.right and s.right<start: start=maxf(origin,s.right-.001)
	return clampf(start,0,ui.total-.001)

func simulate(ui,i,start,side):
	var m=ui.grade_model()
	m.skyfall=null
	m.allow_slide=i!=1
	m.steer(side)
	m.x=start
	m.part=m.track.index(start)
	m.y=m.track.parts[m.part].height(start)
	m.camera.base=m.y
	m.now=start/ui.speed
	m.clock.elapsed=roundi(m.now*1e6)
	m.update_gravity()
	var row={"points":[],"status":"","failed":false,"landing":null,"ceiling":false}
	if source!=null:
		m.ledge_field.start_visible(source)
		var floor_strip=m.ledge_field.floor_between(start,origin_y,origin_y)
		if not floor_strip:
			row.status="출발 불가"
			return row
		m.stand_on(floor_strip)
		m.camera.base=m.y
	# Match a held direction on the approach. Launch at the exact marker.
	for frame in 7200:
		if (origin-m.x)*side<=.001: break
		m.step()
		if m.fail or m.air or m.clock.result or (absf(m.vx)<.00001 and not m.frozen_jump and m.wind_velocity()==0):
			row.status="진입 중 이륙" if m.air and not m.fail else "진입 불가"
			return row
	if (origin-m.x)*side>.001:
		row.status="진입 시간 초과"
		return row
	if i==2 and not m.sliding and m.boost_left<=0:
		row.status="가속 없음"
		return row
	m.x=origin
	m.part=m.track.index(origin)
	var strip=m.track.parts[m.part]
	if source==null:
		if origin>strip.right:
			row.status="지면 붕괴"
			return row
		m.y=strip.height(origin)
		m.angle=strip.angle(origin)
	else:
		if not m.support:
			row.status="지형 이탈"
			return row
		m.stand_on(m.support)
	m.update_gravity()
	if m.support: m.ledge_field.trigger(m)
	if source!=null and wait_seconds>0:
		m.steer(0)
		for frame in roundi(wait_seconds*Engine.physics_ticks_per_second):
			if m.air or m.fail or m.clock.result: break
			m.step()
		if m.fail or m.clock.result or not m.support:
			row.status="대기 중 이탈" if not m.fail else "대기 중 실패"
			row.failed=true
			return row
		m.steer(side)
	var launch_x=m.x
	if not m.air: m.press()
	row.points.append(Vector2(launch_x,m.y))
	var second=false
	var blocked=false
	for tick in 1800:
		if i==3 and tick==roundi(delay*60):
			second=m.press()
		m.step()
		row.points.append(Vector2(m.x,m.y))
		if absf(m.vx)<.001 and not m.fail and not m.frozen_jump and m.wind_velocity()==0 and m.x<m.finish_x: blocked=true
		if m.clock.result or m.fail or not m.air: break
	row.ceiling=m.ceiling_hits>0
	if i==3 and not second and not m.fail:
		row.points.clear()
		row.status="이단 입력 늦음"
		return row
	var state="착지"
	if m.fail:
		row.failed=true
		state={"CLIFF_FALL":"추락","OBSTACLE":"충돌","LAVA":"용암","DROP_TRAP":"낙하물","DANGER":"위험","COLLAPSE":"추격"}.get(m.fail,"실패")
	elif m.clock.result: state="도착"
	elif m.air: state="미확정"
	else:
		row.landing=m.support
		if m.support: state="발판"
		if blocked: state="측면"
		if row.ceiling: state="천장"
	row.status="%s %d"%[state,roundi(absf(m.x-launch_x))]
	return row

func draw(ui,rect,all):
	for side in [1,-1]:
		if direction and side!=direction: continue
		var rows=paths if side==1 else left_paths
		for i in rows.size():
			var row=rows[i]
			if row.points.is_empty() or (focus>=0 and i!=focus): continue
			var ink=Color("ff605e") if row.failed else Color(COLORS[i])
			ui.lines(row.points,ink,rect,2 if all else 4)
			var end=row.points.back()
			var p=ui.world(end.x,end.y,rect,all)
			if wait_seconds>0:
				var launch=ui.world(row.points[0].x,row.points[0].y,rect,all)
				if rect.has_point(launch): ui.draw_circle(launch,7,ui.A,false,2)
			if row.landing and (not all or ui.atlas.active):
				var s=row.landing
				ui.lines([Vector2(s.left,s.start),Vector2(s.right,s.start)],ink,rect,6)
			if rect.has_point(p):
				ui.draw_circle(p,4 if all and not ui.atlas.active else 8,ink)
				if not all: ui.draw_circle(p,12,ink,false,2)
	if origin>=0:
		var p=ui.world(origin,origin_y,rect,all)
		if rect.has_point(p): ui.draw_circle(p,6 if all else 10,ui.W)

func sidebar(ui):
	for i in 3:
		ui.btn(1468+128*i,184,119,["← 왼쪽","양쪽","오른쪽 →"][i],"arc_dir"+str(i),direction==i-1)
	ui.btn(1468,244,375,"전체 궤적    /    거리 px","arc_all",focus<0)
	for i in 4:
		var y=302+i*46
		var r=Rect2(1468,y,375,42)
		ui.box(r,ui.B,Color(COLORS[i]) if focus==i else ui.EDGE)
		ui.buttons.append([r,"arc_"+str(i)])
		ui.txt(1475,y+28,LABELS[i],19,Color(COLORS[i]))
		if not paths:
			ui.txt(1610,y+28,"출발 위치 선택",19,ui.S)
			continue
		for side in [-1,1]:
			if direction and direction!=side: continue
			var row=(paths if side==1 else left_paths)[i]
			var px=1570 if side==-1 or direction else 1706
			var ink=Color("ff605e") if row.failed else ui.O if row.ceiling else ui.W
			ui.txt(px,y+28,("← " if side==-1 else "→ ")+row.status,17 if not direction else 20,ink,136 if not direction else 260)
	ui.txt(1470,522,"이단 입력 (초)",22,ui.S)
	ui.btn(1660,487,182,str(delay),"arc_delay")
	var slope=left_hill if direction==-1 else hill
	if source!=null:
		ui.txt(1470,580,"발판 대기 (초)",22,ui.S)
		ui.btn(1660,545,182,str(wait_seconds),"arc_wait")
		ui.txt(1470,625,"첫 표시부터 대기   ·   민트 원은 도약점",18,ui.S)
	elif slope:
		ui.txt(1470,570,"길이 %d   낙차 %d   최대 %.1f°"%[slope.b-slope.a,slope.drop,slope.angle],20,ui.W)
		ui.btn(1468,585,375,"슬라이딩   /   "+["자동","허용","금지"][slope.rule]+("   ·   가능" if slope.eligible else "   ·   제외"),"arc_rule")
	else:
		ui.txt(1470,573,"원형  착지점   /   굵은 선  도달 발판",20,ui.S)
		ui.txt(1470,616,"천장·측면  접촉   /   빨강  실패",20,ui.S)

func action(ui,cmd):
	var slope=left_hill if direction==-1 else hill
	if cmd.begins_with("arc_dir"):
		direction=int(cmd.right(1))-1
		ui.queue_redraw()
		return
	match cmd:
		"arc_wait":
			ui.numeric=["발판 대기 (초)",{"wait":wait_seconds},"wait",.01,0,30]
			ui.invalid=false
			ui.prompt("numeric")
		"arc_delay":
			ui.numeric=["이단 입력 (초)",{"delay":delay},"delay",.01,.02,8]
			ui.invalid=false
			ui.prompt("numeric")
		"arc_rule":
			if not slope: return
			ui.remember()
			var g=ui.d.get("grade",Run.DEFAULT).duplicate(true)
			g.rules=g.rules.filter(func(r):return r.dir!=slope.dir or r.x<slope.a or r.x>=slope.b)
			if slope.rule!=2: g.rules.append({"x":origin,"dir":slope.dir,"kind":slope.rule+1})
			ui.d.grade=g
			ui.rebuild()
		"arc_all": focus=-1
		_: focus=int(cmd.right(1))
	ui.queue_redraw()
