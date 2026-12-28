extends RefCounted

const RED=Color("ff526a")
const GOLD=Color("ffac47")
const Trap=preload("res://modes/run/drop_trap.gd")
var traps=[]
var hazards=[]
var pursuits=[]
var index=0
var chasing=false
var front=0.0
var rate=0.0

static func issue(rows):
	var ranges=[]
	for z in rows:
		if z.a<0 or z.b<=z.a: return "시작 X보다 종료 X가 커야 합니다."
		if z.kind in Trap.KINDS:
			if z.b-z.a<24: return "낙하 장애물의 폭은 24 px 이상이어야 합니다."
			if z.speed<=0 or z.delay<0 or z.lead<0: return "발동 거리, 이동 속도, 대기 시간을 확인하세요."
		if z.has("top") and z.top<=z.bottom: return "상단 높이를 하단보다 높게 설정하세요."
		if z.kind!="chase" or not z.enabled: continue
		if z.distance<=0 or z.slow<=0 or z.fast<z.slow: return "거리와 속도는 양수, 최고 속도는 최저 속도 이상이어야 합니다."
		for other in ranges:
			if z.a<other.b and z.b>other.a: return "붕괴 구간이 겹칩니다.  X %d / %d"%[other.a,z.a]
		ranges.append(z)
	return ""

func _init(rows,limit):
	for z in rows:
		if z.a>=limit or not z.enabled: continue
		if z.kind=="chase":
			var interval=z.duplicate()
			interval.b=minf(limit,z.b)
			pursuits.append(interval)
		elif z.kind in Trap.KINDS: traps.append(Trap.new(z))
		else: hazards.append(z)
	pursuits.sort_custom(func(a,b): return a.a<b.a)

func copy_from(other):
	for i in traps.size():
		for key in ["elapsed","tip","gone","warning"]: traps[i][key]=other.traps[i][key]
	index=other.index
	chasing=other.chasing
	front=other.front
	rate=other.rate

func advance(m,previous,dt,grounded):
	if m.fail: return
	var radius=m.course.capsule_size.x*.5
	for trap in traps:
		trap.advance(m,previous,dt,radius)
		if m.fail: return
	for z in hazards:
		if z.kind=="ground":
			var crossed=grounded and maxf(m.x,previous)>=z.a and minf(m.x,previous)<z.b
			if not m.air and not m.support and (crossed or (m.x>=z.a and m.x<z.b)):
				m.fail="DANGER"
				return
		elif m.x+radius>=z.a and m.x-radius<=z.b and m.y<=z.top and m.y+m.course.avatar_height>=z.bottom:
			m.fail="DANGER"
			return
	# Each interval is armed once per run. A section test starts with a fresh lead.
	while index<pursuits.size():
		var z=pursuits[index]
		var origin=previous
		if not chasing:
			if previous>=z.b:
				index+=1
				continue
			if maxf(previous,m.x)<z.a: return
			origin=maxf(previous,z.a)
			front=origin-z.distance
			chasing=true
		rate=lerpf(z.slow,z.fast,smoothstep(460,680,origin-front))
		if m.x>=z.b:
			var until_end=dt*(z.b-origin)/maxf(.00001,m.x-previous)
			if front+rate*until_end>=z.b:
				m.fail="COLLAPSE"
				return
			chasing=false
			index+=1
			continue
		front+=rate*dt*((m.x-origin)/(m.x-previous) if origin>previous else 1.0)
		if m.x<=front: m.fail="COLLAPSE"
		return

static func segments(track,z,left,right):
	var result=[]
	for s in track.parts:
		var a=maxf(left,maxf(s.left,z.a))
		var b=minf(right,minf(s.right,z.b))
		if b<=a: continue
		var pts=PackedVector2Array()
		var count=24 if s.change else 1
		for j in count+1:
			var x=lerpf(a,b,float(j)/count)
			pts.append(Vector2(x,s.height(x)))
		result.append(pts)
	return result

func paint(view,m):
	var left=m.view_x()-800*m.zoom_out
	var right=m.view_x()+1600*m.zoom_out
	for z in hazards:
		if z.a>right or z.b<left: continue
		if z.kind=="ground":
			for line in segments(m.track,z,left,right):
				var path=PackedVector2Array()
				for p in line: path.append(view.world(p.x,p.y))
				view.draw_polyline(path,Color("510e22"),16)
				view.draw_polyline(path,RED,9)
				if path.size()==2: view.draw_dashed_line(path[0],path[-1],Color.WHITE,2,10)
		else:
			var a=view.world(z.a,z.top)
			var r=Rect2(a,view.world(z.b,z.bottom)-a).intersection(Rect2(-10,-10,1940,1100))
			if r.has_area():
				view.draw_rect(r,Color(RED,.36))
				view.draw_rect(r,RED,false,4)
				var x=r.position.x
				while x<r.end.x:
					var w=minf(14,minf(r.end.x-x,r.size.y))
					view.draw_line(Vector2(x,r.position.y+w),Vector2(x+w,r.position.y),RED,3)
					x+=25
	for trap in traps: trap.paint(view,m)
	if index>=pursuits.size(): return
	var zone=pursuits[index]
	var goal=zone.b if chasing else zone.a
	var at=view.world(goal,0).x
	if at>=0 and at<1920:
		view.draw_dashed_line(Vector2(at,0),Vector2(at,1080),GOLD,3,18)
		view.caption(clampf(at+14,12,1740),295,"붕괴 종료" if chasing else "붕괴 시작",26,GOLD)
	if not chasing: return
	var edge=view.world(front,0).x
	if edge>0:
		view.draw_rect(Rect2(0,0,edge,1080),Color("1a0b18e6"))
		for i in 54:
			var a=Vector2(edge,i*20)
			view.draw_line(a,a+Vector2(-12,10),GOLD,4)
			view.draw_line(a+Vector2(-12,10),a+Vector2(0,20),GOLD,4)
	view.caption(680,148,"후방 붕괴    %d px   ·   %d px/s   /   탈출까지 %d px"%[ceili(m.x-front),roundi(rate),ceili(goal-m.x)],25,GOLD)
