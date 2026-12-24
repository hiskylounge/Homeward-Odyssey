extends RefCounted
const Run=preload("res://editor/grade_run.gd")
const LABELS=["정지 출발","연속 주행","슬라이딩","이단 점프"]
const COLORS=["eff6ff","58ead4","ffd369","c6a1ff"]
var origin=-1.0
var delay=.55
var paths=[]
var focus=-1
var hill=null
var problem=""

func select(ui,at):
	origin=at
	paths.clear()
	hill=null
	ui.jump_arc.clear()
	ui.queue_redraw()
	if at<0 or at>=ui.total or at>ui.model.track.parts[ui.model.track.index(at)].right:
		origin=-1
		ui.note="도약할 지면을 클릭하세요."
		return
	problem=Run.validate(ui)
	if problem:
		ui.note=problem
		return
	var options=ui.d.get("grade",Run.DEFAULT)
	var start=maxf(0,at-ui.speed*maxf(1.0,options.hold*2))
	for h in Run.scan(ui.model.track,ui.total,options):
		if h.dir!=1: continue
		if h.a<=at and at<h.b: hill=h
		if h.a<=at and at<=h.b+ui.speed*options.hold*2: start=minf(start,h.a)
	for s in ui.model.track.parts:
		if s.left>at: break
		if s.left>start and s.id>0:
			var prev=ui.model.track.parts[s.id-1]
			if prev.gap or prev.rise: start=s.left
	for i in 4:
		paths.append(simulate(ui,i,at if i==0 else start))
	ui.jump_arc=paths[0].points
	ui.note="착지 예측   ·   우측에서 경로 선택   /   운석 제외   ·   바람은 기본 속도 기준 시각   ·   동적 지형은 진입 전 상태"

func simulate(ui,i,start):
	var m=ui.grade_model()
	m.skyfall=null
	m.allow_slide=i!=1
	m.steer(1)
	m.x=start
	m.part=m.track.index(start)
	m.y=m.track.parts[m.part].height(start)
	m.camera.base=m.y
	m.now=start/ui.speed
	m.clock.elapsed=roundi(m.now*1e6)
	m.update_gravity()
	var row={"points":[],"status":"","failed":false}
	# Approach the marker using the shared terrain and movement simulation.
	for frame in 7200:
		if m.x>=origin-.001: break
		m.step()
		if m.fail or m.air or m.clock.result or (absf(m.vx)<.00001 and not m.frozen_jump and m.wind_velocity()==0):
			row.status="진입 중 이륙" if m.air and not m.fail else "진입 불가"
			return row
	if m.x<origin-.001:
		row.status="진입 시간 초과"
		return row
	if i==2 and not m.sliding and m.boost_left<=0:
		row.status="가속 없음"
		return row
	m.x=origin
	m.part=m.track.index(origin)
	var strip=m.track.parts[m.part]
	if origin>strip.right:
		row.status="지면 붕괴"
		return row
	m.y=strip.height(origin)
	m.angle=strip.angle(origin)
	m.update_gravity()
	m.press()
	row.points.append(Vector2(origin,m.y))
	var second=false
	var blocked=false
	for tick in 1800:
		if i==3 and tick==roundi(delay*60):
			second=m.press()
		m.step()
		row.points.append(Vector2(m.x,m.y))
		if absf(m.vx)<.001 and not m.fail and not m.frozen_jump and m.wind_velocity()==0 and m.x<m.finish_x: blocked=true
		if m.clock.result or not m.air: break
	if i==3 and not second:
		row.points.clear()
		row.status="이단 입력 늦음"
		return row
	var state="착지"
	if m.fail:
		row.failed=true
		state={"CLIFF_FALL":"추락","OBSTACLE":"충돌","LAVA":"용암"}.get(m.fail,"실패")
	elif m.clock.result: state="도착"
	elif m.air: state="미확정"
	elif blocked:
		state="측면 접촉"
		row.failed=true
	row.status="%s   %d px"%[state,roundi(m.x-origin)]
	return row

func draw(ui,rect,all):
	for i in paths.size():
		var row=paths[i]
		if row.points.is_empty() or (focus>=0 and i!=focus): continue
		var ink=Color("ff605e") if row.failed else Color(COLORS[i])
		ui.lines(row.points,ink,rect,2 if all else 4)
		var end=row.points.back()
		var p=ui.world(end.x,end.y,rect,all)
		if rect.has_point(p): ui.draw_circle(p,4 if all else 8,ink)
	if origin>=0:
		var s=ui.model.track.parts[ui.model.track.index(origin)]
		var p=ui.world(origin,s.height(origin),rect,all)
		if rect.has_point(p): ui.draw_circle(p,6 if all else 10,ui.W)

func sidebar(ui):
	ui.btn(1468,187,375,"도약 궤적   /   모두 보기","arc_all",focus<0)
	for i in 4:
		var y=252+i*56
		var status=paths[i].status if paths else "지면 선택"
		var ink=Color("ff605e") if paths and paths[i].failed else Color(COLORS[i])
		var r=Rect2(1468,y,375,48)
		ui.box(r,ui.B,ink if focus==i else ui.EDGE)
		ui.buttons.append([r,"arc_"+str(i)])
		ui.txt(1480,y+32,LABELS[i],21,ink)
		ui.txt(1630,y+32,status,20,ink)
	ui.txt(1470,516,"이단 입력 (초)",22,ui.S)
	ui.btn(1660,481,182,str(delay),"arc_delay")
	if hill:
		ui.txt(1470,570,"길이 %d   낙차 %d   최대 %.1f°"%[hill.b-hill.a,hill.drop,hill.angle],20,ui.W)
		ui.btn(1468,585,375,"슬라이딩   /   "+["자동","허용","금지"][hill.rule]+("   ·   가능" if hill.eligible else "   ·   제외"),"arc_rule")
	else:
		ui.txt(1470,573,"내리막 클릭 후 발동 조건 변경",21,ui.S)
		ui.txt(1470,617,"빨강   /   충돌 · 추락 · 용암",21,Color("ff837c"))

func action(ui,cmd):
	match cmd:
		"arc_delay":
			ui.numeric=["이단 입력 (초)",{"delay":delay},"delay",.01,.02,8]
			ui.invalid=false
			ui.prompt("numeric")
		"arc_rule":
			if not hill: return
			ui.remember()
			var g=ui.d.get("grade",Run.DEFAULT).duplicate(true)
			g.rules=g.rules.filter(func(r):return r.dir!=hill.dir or r.x<hill.a or r.x>=hill.b)
			if hill.rule!=2: g.rules.append({"x":origin,"dir":hill.dir,"kind":hill.rule+1})
			ui.d.grade=g
			select(ui,origin)
		"arc_all": focus=-1
		_: focus=int(cmd.right(1))
	ui.queue_redraw()

