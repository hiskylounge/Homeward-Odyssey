extends RefCounted
const Danger=preload("res://modes/run/danger.gd")
const NAMES={"ground":"위험 지면","box":"위험 영역","chase":"후방 붕괴","drop":"낙하 1회","cycle":"상하 반복"}
var active=false
var rows=[]
var idx=-1
var kind="ground"
var start=null
var cursor=null
var mini_drag=false
var fields=[]
var hint=""
var history=[]

func open(ui):
	active=true
	ui.overview=false
	ui.drag=false
	ui.selected=null
	rows=ui.d.get("dangers",[]).duplicate(true)
	history=[]
	idx=-1
	start=null
	hint=""
	for i in rows.size():
		if rows[i].b>ui.section*ui.span and rows[i].a<(ui.section+1)*ui.span:
			idx=i
			kind=rows[i].kind
			break
	ui.queue_redraw()

func bounds(ui,z,rect,all):
	var a=ui.world(z.a,z.get("top",0),rect,all)
	var b=ui.world(minf(z.b,ui.total),z.get("bottom",0),rect,all)
	if not z.has("top"):
		a.y=rect.position.y+(6 if rect==ui.mini_rect() else 34)
		b.y=a.y+(12 if rect==ui.mini_rect() else 26)
	return Rect2(a,b-a).abs().intersection(rect)

func overlay(ui,rect,all,mini):
	var data=rows if active else ui.d.get("dangers",[])
	for i in data.size():
		var z=data[i]
		if z.a>=ui.total or (not active and not z.enabled): continue
		var chosen=active and i==idx
		var ink=Color("ff9145") if z.kind in Danger.Trap.KINDS else Danger.GOLD if z.kind=="chase" else Danger.RED
		if not z.enabled: ink=ui.S
		var r=bounds(ui,z,rect,all)
		if z.kind=="ground":
			for path in Danger.segments(ui.model.track,z,0 if all else ui.span*ui.section,ui.total if all else ui.span*(ui.section+1)):
				if chosen and not mini: ui.lines(path,ui.W,rect,13)
				ui.lines(path,ink,rect,5 if mini else 8)
			if not active or mini: continue
			r.position.y+=32
		if z.kind in Danger.Trap.KINDS and not mini:
			var x=ui.world((z.a+z.b)*.5-z.lead,0,rect,all).x
			if chosen and x>=rect.position.x and x<rect.end.x:
				ui.draw_dashed_line(Vector2(x,rect.position.y),Vector2(x,rect.end.y),ui.A,2,9)
				ui.txt(minf(rect.end.x-85,x+5),rect.end.y-14,"발동",19,ui.A)
			if r.has_area():
				var mid=r.get_center().x
				ui.draw_dashed_line(Vector2(mid,r.position.y),Vector2(mid,r.end.y),ink,2,8)
				if r.size.x>20 and r.size.y>28:
					for side in ([-1,1] if z.kind=="cycle" else [1]):
						var tip=Vector2(mid,r.get_center().y+side*12)
						ui.draw_polyline([tip+Vector2(-8,-side*9),tip,tip+Vector2(8,-side*9)],ui.W,3)
		if not r.has_area(): continue
		ui.draw_rect(r,Color(ink,.35))
		ui.draw_rect(r,ui.W if chosen else ink,false,3 if chosen else 2)
		if not mini and r.size.x>96 and r.size.y>=23:
			ui.txt(r.position.x+5,r.position.y+20,NAMES[z.kind],18,ui.W)

func draw(ui):
	ui.txt(48,62,"RUN    /    위험 지형과 후방 붕괴",34,ui.A)
	for i in NAMES.size():
		var key=NAMES.keys()[i]
		ui.btn(48+i*154,102,144,NAMES[key],key,kind==key)
	ui.txt(832,137,{"drop":"가시 끝의 이동 범위를 드래그  ·  하단에서 소멸","cycle":"가시 끝의 이동 범위를 드래그  ·  하단에서 0.25초 정지","ground":"기본 지면을 따라 접촉 시 즉사","box":"벽·천장·발판에 직사각형으로 지정  ·  닿으면 즉사","chase":"시작선에서 추격 시작  ·  종료선 통과 시 해제"}[kind],23,ui.W)
	ui.txt(48,215,"구간  %02d / %02d    ·    X %d – %d px"%[ui.section+1,ceili(ui.total/ui.span),ui.section*ui.span,(ui.section+1)*ui.span],25,ui.W)
	for i in 5: ui.btn(866+i*109,175,101,["↑","↓","확대","축소","맞춤"][i],"view"+str(i))
	ui.paint(ui.main_rect(),false)
	ui.txt(48,711,"전체 지도    /    클릭으로 구간 이동    ·    지면과 붕괴는 여러 구간에 걸쳐 드래그 가능",22,ui.S)
	ui.paint(ui.mini_rect(),true)
	if start!=null:
		var rect=ui.mini_rect() if mini_drag else ui.main_rect()
		var r=Rect2(start,cursor-start).abs()
		if kind in ["ground","chase"]:
			r.position.y=rect.position.y
			r.size.y=rect.size.y
		ui.draw_rect(r,Color(ui.A,.19))
		ui.draw_rect(r,ui.A,false,2)
	ui.box(Rect2(1440,40,432,888),ui.B)
	ui.txt(1466,90,"배치 목록    /    %d개"%rows.size(),28,ui.A)
	ui.btn(1466,120,180,"이전","prev")
	ui.btn(1666,120,180,"다음","next")
	fields=[]
	if idx>=0:
		var z=rows[idx]
		ui.txt(1466,224,"%02d    %s"%[idx+1,NAMES[z.kind]],26,ui.W)
		ui.btn(1720,187,126,"사용" if z.enabled else "꺼짐","toggle",z.enabled)
		var limit=maxf(ui.total,z.b)
		fields=[["시작 X (px)",z,"a",1,0,limit],["종료 X (px)",z,"b",1,0,limit]]
		if z.kind=="chase":
			fields.append_array([["초기 거리 (px)",z,"distance",1,1,100000],["최저 (px/s)",z,"slow",1,1,10000],["최고 (px/s)",z,"fast",1,1,10000]])
		elif z.has("top"):
			fields.append_array([["상단 높이",z,"top",1,-1000000,1000000],["하단 높이",z,"bottom",1,-1000000,1000000]])
		var trap=z.kind in Danger.Trap.KINDS
		if trap:
			fields.append_array([["발동 거리 (px)",z,"lead",1,0,100000],["속도 (px/s)",z,"speed",1,1,10000],["상단 대기 (초)",z,"delay",.05,0,60]])
		var spacing=59 if trap else 63
		for i in fields.size():
			var f=fields[i]
			ui.txt(1466,304+spacing*i,f[0],22,ui.S)
			ui.btn(1655,268+spacing*i,191,str(snappedf(z[f[2]],.001)),"number"+str(i))
		if trap:
			ui.btn(1466,685,180,"낙하 1회","once",z.kind=="drop")
			ui.btn(1666,685,180,"상하 반복","repeat",z.kind=="cycle")
			ui.txt(1466,770,"중심 X 기준   ·   발동 X %.1f"%maxf(0,(z.a+z.b)*.5-z.lead),21,ui.S)
		else: ui.txt(1466,666,"%.2f – %.2f초   ·   평지 기준"%[z.a/ui.speed,z.b/ui.speed],22,ui.A)
		if not trap and z.b>ui.total: ui.txt(1466,707,"맵 끝을 넘는 부분은 비활성",21,ui.O)
		elif z.kind=="chase":
			ui.txt(1466,707,"가까우면 최저, 멀면 최고 속도",21,ui.S)
			if z.slow>ui.speed: ui.txt(1466,744,"최저 속도가 평지 주행보다 빠름",21,ui.O)
		ui.btn(1466,788,380,"선택 삭제","remove")
	else:
		ui.txt(1466,266,"지도에서 드래그해 추가하세요.",23,ui.W)
		ui.txt(1466,314,"기존 항목은 클릭해서 선택합니다.",21,ui.S)
		ui.txt(1466,360,"숫자 버튼으로 값을 직접 입력합니다.",21,ui.S)
	ui.btn(1466,856,380,"실행 취소   Ctrl+Z","undo")
	var error=Danger.issue(rows)
	ui.txt(48,978,error if error else hint if hint else "위 지도 드래그로 추가    ·    클릭 선택    ·    휠 구간 이동    ·    Shift + 휠 높이 이동    ·    숫자 클릭 직접 입력",22,ui.O if error or hint else ui.S)
	ui.txt(48,1030,"적용 후 메인 화면에서 저장하세요.  구간 시험은 해당 위치에서 초기 거리로 시작합니다.",21,ui.S)
	ui.btn(1450,978,155,"취소","cancel")
	ui.btn(1620,978,252,"맵에 적용","apply",true)

func remember():
	history.append([rows.duplicate(true),idx])
	if history.size()>40: history.pop_front()

func action(ui,cmd):
	hint=""
	if NAMES.has(cmd):
		kind=cmd
		idx=-1
	elif cmd.begins_with("view"): ui.act(cmd)
	elif cmd.begins_with("number"):
		ui.numeric=fields[int(cmd.right(1))]
		ui.invalid=false
		ui.prompt("numeric")
	elif cmd=="cancel": active=false
	elif cmd=="apply":
		if Danger.issue(rows): return
		active=false
		if rows!=ui.d.get("dangers",[]):
			ui.remember()
			if rows.is_empty(): ui.d.erase("dangers")
			else: ui.d.dangers=rows
			ui.view_section=-1
			ui.rebuild()
			ui.note="위험 지형과 후방 붕괴 적용  ·  %d개  /  저장 버튼으로 보관"%rows.size()
	elif cmd=="undo" and history:
		var state=history.pop_back()
		rows=state[0]
		idx=state[1]
		if idx>=0: kind=rows[idx].kind
	elif cmd in ["prev","next"] and rows:
		idx=posmod(idx+(1 if cmd=="next" else -1),rows.size()) if idx>=0 else (0 if cmd=="next" else rows.size()-1)
		kind=rows[idx].kind
		ui.section=mini(floori(rows[idx].a/ui.span),ceili(ui.total/ui.span)-1)
	elif idx>=0 and cmd=="remove":
		remember()
		rows.remove_at(idx)
		idx=-1
	elif idx>=0 and cmd in ["once","repeat"]:
		remember()
		kind="drop" if cmd=="once" else "cycle"
		rows[idx].kind=kind
	elif idx>=0 and cmd=="toggle":
		remember()
		rows[idx].enabled=not rows[idx].enabled
	ui.queue_redraw()

func finish(ui):
	var a=start
	start=null
	if a.distance_to(cursor)<5:
		if mini_drag:
			ui.section=clampi(floori((a.x-ui.mini_rect().position.x)*ui.total/ui.mini_rect().size.x/ui.span),0,ceili(ui.total/ui.span)-1)
			return
		idx=-1
		var p=ui.point(a)
		for i in range(rows.size()-1,-1,-1):
			var z=rows[i]
			var r=bounds(ui,z,ui.main_rect(),false)
			if z.kind=="ground":
				r.position.y+=32
				var s=ui.model.track.parts[ui.model.track.index(p.x)]
				if p.x>=z.a and p.x<=z.b and p.x<=s.right and absf(ui.world(p.x,s.height(p.x),ui.main_rect(),false).y-a.y)<12: idx=i
			if r.has_point(a): idx=i
			if idx>=0:
				kind=z.kind
				break
		return
	var u=ui.point(a)
	var v=ui.point(cursor)
	if mini_drag:
		if kind not in ["ground","chase"]:
			hint="위험 영역과 낙하 장애물은 위쪽 구간 지도에서 드래그하세요."
			return
		u.x=(a.x-ui.mini_rect().position.x)*ui.total/ui.mini_rect().size.x
		v.x=(cursor.x-ui.mini_rect().position.x)*ui.total/ui.mini_rect().size.x
	var z={"kind":kind,"enabled":true,"a":roundf(minf(u.x,v.x)),"b":roundf(maxf(u.x,v.x))}
	if z.a==z.b: return
	if kind not in ["ground","chase"]:
		z.top=roundf(maxf(u.y,v.y))
		z.bottom=roundf(minf(u.y,v.y))
		if z.top==z.bottom: return
		if kind in Danger.Trap.KINDS:
			z.merge({"lead":ui.speed,"delay":.25,"speed":800.0})
	elif kind=="chase":
		z.merge({"distance":780.0,"slow":520.0,"fast":635.0})
	remember()
	idx=rows.size()
	rows.append(z)

func handle(ui,e):
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_ESCAPE: action(ui,"cancel")
			KEY_DELETE: action(ui,"remove")
			KEY_Z: if e.ctrl_pressed: action(ui,"undo")
			KEY_LEFT: ui.section=maxi(0,ui.section-1)
			KEY_RIGHT: ui.section=mini(ceili(ui.total/ui.span)-1,ui.section+1)
		ui.queue_redraw()
	if not (e is InputEventMouseButton or e is InputEventMouseMotion): return
	if start!=null:
		var rect=ui.mini_rect() if mini_drag else ui.main_rect()
		cursor=e.position.clamp(rect.position,rect.end)
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed: finish(ui)
		ui.queue_redraw()
		return
	if not e is InputEventMouseButton or not e.pressed: return
	if e.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		var dir=1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
		if e.shift_pressed: ui.change_height(-dir*.2,1)
		elif e.ctrl_pressed: ui.change_height(0,1.25 if dir>0 else .8)
		else: ui.section=clampi(ui.section+dir,0,ceili(ui.total/ui.span)-1)
	elif e.button_index==MOUSE_BUTTON_LEFT:
		for b in ui.buttons:
			if b[0].has_point(e.position):
				action(ui,b[1])
				return
		mini_drag=ui.mini_rect().has_point(e.position)
		if mini_drag or ui.main_rect().has_point(e.position):
			start=e.position
			cursor=start
	ui.queue_redraw()
