extends RefCounted
## Flight coordinates in world pixels. The pilot chooses direction, altitude and thrust.
const DIST=[0,3480,3740,4570,3310,5130,4640]
const ALT=[0,-185,170,-205,110,205,0]
const STEP=1.0/120.0
const V=preload("res://campaign/voyage6/voyage.gd")
var m
var p=Vector2.ZERO
var velocity=Vector2.ZERO
var face=0.0
var distance=0.0
var elapsed=0.0
var time=0.0
var contacts=0
var flashing=0.0
var rocks=[]
var trail=[]
var motor=false
var leg:
	get: return m.s.leg
var end:
	get: return Vector2(DIST[leg],ALT[leg])

func _init(model):
	m=model
	match leg:
		3: rocks=[[2080,-185,75],[2360,115,91],[2730,-80,90],[3210,124,70],[3560,-230,96]]
		5: rocks=[[710,120,89],[1130,-100,85],[1550,195,102],[1790,-210,75],[3200,30,111],[3830,255,94]]
		6: rocks=[[915,43,97],[1370,-151,70],[1670,170,95],[2490,-205,68],[2830,152,112],[3240,-68,85],[3610,138,90]]
	if m.phase=="flight":
		if leg==3 and m.s.chair: p=Vector2(1430,0)
		if leg==5 and m.s.harbor: p=Vector2(2640,0)
		if leg==6 and m.s.safe: p=Vector2(3390,287)
	elif m.phase=="lab": p=end+Vector2(220,20)
	elif m.phase=="pull": p=end+Vector2(-25,65)
	elif m.phase=="trace": p=end+Vector2(-320,-230)
	else: p=end+Vector2(-331,-20)

func offset():
	# Pan up as the tow line tightens so the exit clears the top instruments.
	var lead=180*smoothstep(0.0,0.46,time)*smoothstep(120.0,480.0,p.y-actual_goal().y) if m.phase=="pull" else 0.0
	return Vector2(485-p.x,505-p.y*0.64+minf(lead,242-p.y*.36))

func actual_goal():
	match m.phase:
		"scan": return end+Vector2(180,-333)
		"divert": return end+Vector2(491,380)
		"hook": return end+Vector2(-25,65+sin(time*1.7)*36)
		"pull": return end+Vector2(495,-432)
		"trace": return end+Vector2(84,263)
		"lab": return end+Vector2(1900,-190)
		"orbit","quiet": return end+Vector2(710,0)
	if leg==3 and not m.s.chair: return Vector2(1380,0)
	if leg==5 and not m.s.harbor: return Vector2(2560,0)
	if leg==6: return end+Vector2(-145,-275 if p.y<0 else 275)
	return end

func label():
	match m.phase:
		"scan": return "진동이 강한 곳까지 이동"
		"divert": return "약탈선을 유인해 유적에서 멀어지기"
		"hook": return "주황 고리에 접근해 케이블 연결"
		"pull": return "견인줄을 당겨 폭풍 밖으로 이동"
		"trace": return "전력선을 따라 드론이 있는 곳까지"
		"lab": return "원형체 연구소로 이동"
		"orbit","quiet": return "오른쪽으로 계속 비행하면 통과"
	if leg==3 and not m.s.chair: return "옛 도시 부두"
	if leg==5 and not m.s.harbor: return "아크-벨 항구"
	return V.PLACES[leg]

func debris(r):
	return Vector2(r[0],r[1]+sin(time*1.36+r[0])*33)

func turbulence():
	if leg not in [3,5,6] or m.phase!="flight": return 0.0
	var x=p.x/float(DIST[leg])
	var peak=1.0-smoothstep(0.0,0.15,absf(x-0.51))
	return peak*(0.13 if m.s.gear==2 else 1.0)

func step(dt,axis,boost=false):
	elapsed+=minf(0.1,dt)
	while elapsed>=STEP:
		elapsed-=STEP
		var result=tick(axis.limit_length(),boost)
		if result>=0: return result
	return -1

func tick(axis,boost):
	time+=STEP
	flashing=maxf(0,flashing-STEP)
	motor=axis.length()>0.05
	var speed=520.0 if boost else 365.0
	if m.phase=="pull": speed*=0.69
	if m.phase in V.ORBIT: speed=306.0
	if flashing>0.42: speed*=0.37
	var sail=axis*speed
	if motor:
		face=lerp_angle(face,axis.angle(),STEP*10)
		sail.y+=sin(time*5.1)*121*turbulence()
		if m.phase=="pull": sail.y+=66
	velocity=velocity.move_toward(sail,STEP*(1290 if motor else 1790))
	var old=p
	p+=STEP*velocity
	p.y=clampf(p.y,-524,524)
	if m.phase=="flight":
		p.x=clampf(p.x,-220,end.x+(-125 if leg==6 else 126))
	elif m.phase=="lab": p.x=clampf(p.x,end.x-740,end.x+2100)
	else: p.x=clampf(p.x,end.x-660,end.x+770)
	distance+=old.distance_to(p)
	if not trail or trail.back().distance_to(p)>14:
		trail.append(p)
		if trail.size()>23: trail.pop_front()
	if m.phase in V.ORBIT:
		if p.x>=end.x+676 and time>0.6: return V.BYPASS
		return -1
	if m.phase!="flight":
		var d=p.distance_to(actual_goal())
		if m.phase=="lab": return V.SILENCE if d<226 else -1
		if d<118: return V.REACH
		return -1
	for r in rocks:
		if flashing<=0 and p.distance_to(debris(r))<r[2]+24:
			flashing=1.25
			contacts+=1
			velocity*=0.16
			velocity.y+=-260 if p.y<debris(r).y else 260
	var dest=actual_goal()
	if leg==3 and not m.s.chair and p.x>=dest.x-135: return V.CHAIR
	if leg==5 and not m.s.harbor and p.x>=dest.x-90: return V.HARBOR
	if leg==6:
		if m.has_path() and not m.s.safe and p.x>3250 and p.x<3700 and p.y>=274: return V.SAFE
		if p.distance_to(dest)<194: return V.OUTER if p.y<0 else V.ARRIVE
	elif p.distance_to(end)<385: return V.ARRIVE
	return -1
