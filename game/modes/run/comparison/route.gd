extends "res://modes/run/free_run.gd"
## Identical FREE course in all trials. Distance, not a timer, ends the run.
const DATA=preload("res://data/run_01.tres")
const LENGTH=35500.0
const STARTS=[0,4700,10600,14700,20600,24700,31200]
const NAMES=["착륙 능선","층계 암반","하강 평원","단층 협곡","완만한 구릉","갈라진 분지","귀환 비탈"]
const Cross=preload("res://modes/run/comparison/cross.gd")
const SEEDS=[1001,1002,1003,1004,1005,1006,1007,1008,1009,1010,1011,1012]
# Independent weather streams for C.
const RAIN=[1005,1006,1008,1009,1011,1012,1013,1014,1015,1017,1020,1022]
# Each row ends at an absolute X, followed by the gap and step to the next
# solid surface. The optional pair gives the tangent angles of a curved ramp.
const PROFILE=[
	[600,0,0],[1330,0,0,0,18],[2000,0,0,18,0],[2600,0,0,0,-24],[3270,0,0,-24,0],[3920,0,0,0,14],[4600,0,0,14,0],
	[5450,0,145],[6200,0,185],[6890,0,-240],[7660,305,65],[8480,225,110],[9270,0,-210],[9920,350,-70],
	[10600,0,0],[11300,0,0,0,-19],[12000,0,0,-19,0],[14700,0,0],
	[15150,0,0,0,22],[15600,470,-110,22,0],[16600,0,0,0,-22],[17150,0,0,-22,0],
	[17600,0,0,0,19],[18000,1010,-60,19,0],[19800,415,110],[20600,0,0],
	[21500,0,0,0,16],[22300,0,0,16,0],[23200,0,0,0,-12],[24000,0,0,-12,0],[24700,0,0],
	[25300,0,135],[26700,340,65],[27600,0,-135],[27930,0,0,0,16],[28500,940,-95,16,0],
	[30150,350,75],[31200,0,0],
	[32100,0,0,0,-26],[33100,0,0,-26,0],[33450,0,0,0,21],[33900,965,-55,21,0],[35500,0,0]
]
const GRAVITY=[0.6,1.0,1.2]
var last_jump=""
var measuring=false
var lift=Vector2.ZERO
var lift_time=0.0
var highest=0.0

func press() -> bool:
	if not air: frozen_jump=icy(x)
	var ok=super.press()
	if ok and (jumps==1 or not measuring):
		measuring=true
		lift=Vector2(x,y)
		lift_time=now
		highest=y
		last_jump=""
	return ok

const FLOORS=["일반 지면","구간 빙판","전체 빙판"]
const ICE=[[550,2850],[5000,6890],[7200,8480],[11100,14200],[15200,17150],[17400,19800],[22000,24000],[25900,27600],[28100,30150],[32000,33900]]
var surface:=0
var glide_seconds:=1.2
var momentum:=0.0
var frozen_jump:=false

func icy(at:float) -> bool:
	if surface==2: return true
	if surface==1:
		for strip in ICE:
			if at<strip[0]: return false
			if at<strip[1]: return true
	return false

func drive_velocity(dt:float) -> float:
	if not air: frozen_jump=icy(x)
	var goal:=speed*direction
	if not frozen_jump:
		momentum=goal
	else:
		# Counter-steering brakes more strongly than coasting.
		var rate:=speed/glide_seconds
		if direction: rate*=2.5 if momentum*goal<0 else 2.0
		if air: rate*=0.65
		momentum=move_toward(momentum,goal,rate*dt)
	return momentum

const VENT_MODES=["분출 없음","협곡 분출","혼합 분출"]
const CANYON=[17870,28340,33740]
const MIXED=[1250,3650,5220,11850,13700,17870,22500,24500,28340,31650,33740]
const WIDTH=110
var vents=[]
var vent_specs={}
var ice_ranges=ICE
var boost:=1.65
var used={}
var last_vent:=-1
var burst_time:=-10.0

func vent_check():
	if air or support or fail or not vents: return
	for start in vents:
		if x<start: break
		if x>=start+vent_specs.get(start,{}).get("width",WIDTH) or used.has(start): continue
		used[start]=true
		last_vent=start
		burst_time=now
		frozen_jump=icy(x)
		jumps=1
		begin_flight(course.launch_speed()*vent_specs.get(start,{}).get("boost",boost))
		mark("jump")
		measuring=true
		lift=Vector2(x,y)
		lift_time=now
		highest=y
		last_jump=""
		break

const CRUST=["일반 지면","짧은 균열","긴 균열"]
# Each patch ends inside a flat strip, leaving both original lips intact.
const PATCHES=[[80,560],[4760,5170],[5520,6100],[6300,6840],[6970,7590],[8780,9210],[12080,12780],[13250,13640],[13900,14600],[19080,19750],[24040,24450],[25500,26200],[29510,30100],[30600,31150],[34950,35400]]
var patches=[]
var delay:=.85

func prepare_crust(kind:int,tectonic:=false):
	if not kind: return
	for pair in PATCHES:
		if tectonic and PLATES.any(func(span): return span[0]<pair[1] and span[1]>pair[0]): continue
		var stop=pair[1]
		var a=maxi(pair[0],stop-330) if kind==1 else pair[0]
		var i=track.index(stop)
		var s=track.parts[i]
		assert(s.change==0 and s.grade==0 and a>s.left and stop<s.right,str(pair))
		var tail=Track.Strip.new()
		tail.left=stop
		tail.right=s.right
		tail.start=s.start
		tail.end=s.end
		tail.gap=s.gap
		tail.rise=s.rise
		s.right=stop
		s.gap=0
		s.rise=0
		track.parts.insert(i+1,tail)
		patches.append({"a":a,"b":stop,"strip":s,"at":-1.0,"gone":false})
	track.hazards.clear()
	for i in track.parts.size():
		var s=track.parts[i]
		s.id=i
		if s.gap or s.rise: track.hazards.append(i)
	part=track.index(x)

func check_crust():
	for p in patches:
		if p.gone: continue
		if p.at<0:
			if not air and not support and x>=p.a and x<p.b: p.at=now+p.get("delay",delay)
		elif now>=p.at:
			p.gone=true
			p.strip.right=p.a
			p.strip.gap=p.b-p.a
			track.hazards.append(p.strip.id)

# The second gravity slot is the baseline. Bands use world X in both directions.
const BANDS=[[750,2200,0],[2950,4160,2],[11100,12400,0],[12400,13800,2],[14900,16450,0],[21050,22250,2],[22250,23900,0],[25500,26200,2],[26400,27700,0],[31500,32500,0],[32500,33300,2]]
const LABELS=["용암 없음","지속 상승","주기적 상승"]
# Start, end and low point in world space. Basin clocks are independent of camera and direction.
const POOLS=[[1950,4220,3270],[11200,12900,12000],[13100,14900,14000],[22750,24500,24000],[31750,33680,33100]]
var lava_kind:=1
var lava_speed:=100
var lava_cap:=90
var pools=[]

func setup_lava(kind:int):
	lava_kind=kind
	pools.clear()
	if kind==1: return
	for span in POOLS:
		var floor_y=track.parts[track.index(span[2])].height(span[2])
		pools.append({"a":span[0],"b":span[1],"floor":floor_y,"start":-1.0,"level":floor_y-(200 if kind==2 else 100),"phase":"대기"})

func sample_lava(p):
	var age=now-p.start
	var rate=p.get("rate",lava_speed)
	var cap=p.get("cap",lava_cap)
	var h=-200.0+age*rate
	p.phase="상승"
	if p.get("kind",lava_kind)==3:
		var rise=(cap+100.0)/rate
		var t=fposmod(age,2*rise+1.6)
		if t<rise: h=-100+t*rate
		elif t<rise+.6:
			h=cap
			p.phase="최고 수위"
		elif t<2*rise+.6:
			h=cap-(t-rise-.6)*rate
			p.phase="하강"
		else:
			h=-100
			p.phase="저수위"
	elif h>=cap:
		h=cap
		p.phase="최고 수위"
	p.level=p.floor+h

func update_lava():
	for p in pools:
		var inside=x>=p.a and x<p.b
		if p.start<0:
			if not inside: continue
			p.start=now
		sample_lava(p)
		if inside and y<=p.level:
			fail="LAVA"
			return

const PLATES=[[6360,6800],[12080,12880],[13550,14350],[24050,24650],[25450,26250]]
const Geo=preload("res://modes/run/meteor_geometry.gd")
var plates=[]
var motion:=0
var amplitude:=200
var seconds:=.70

func split_flat(at:float):
	var i=track.index(at)
	var s=track.parts[i]
	assert(s.change==0 and s.grade==0 and s.left<at and at<s.right)
	var tail=Track.Strip.new()
	tail.left=at
	tail.right=s.right
	tail.start=s.start
	tail.end=s.end
	tail.rise=s.rise
	tail.gap=s.gap
	s.rise=0
	s.gap=0
	s.right=at
	track.parts.insert(i+1,tail)
	return tail

func prepare_plates(which:int):
	motion=which
	for span in PLATES:
		var strip=split_flat(span[0])
		split_flat(span[1])
		plates.append({"s":strip,"base":strip.start,"at":-1.0,"done":false})
	track.hazards.clear()
	for i in track.parts.size():
		var s=track.parts[i]
		s.id=i
		if s.gap or s.rise: track.hazards.append(i)
	part=track.index(x)

func move_plates(dt:float):
	var changed=false
	for p in plates:
		if p.done: continue
		var s=p.s
		var aboard=not air and not support and part==s.id
		if p.at<0:
			if p.get("motion",motion)==1:
				if x<s.left-700 or x>s.right+700: continue
			elif not aboard: continue
			p.at=now
		var t=(now+dt-p.at)/p.get("seconds",seconds)
		var d=p.get("amp",amplitude)*smoothstep(0,1,t)*(-1 if p.get("motion",motion)==3 else 1)
		s.start=p.base+d
		s.end=s.start
		track.parts[s.id-1].rise=d
		s.rise=-d
		if aboard: y=s.start
		changed=true
		p.done=t>=1
	if changed and skyfall:
		for b in skyfall.active:
			if b.stop<=now: continue
			var ray=b.duplicate()
			ray.x+=b.vx*(now-b.at)
			ray.y+=b.vy*(now-b.at)
			ray.at=now
			Geo.environment(self,ray)
			b.stop=ray.stop
			b.surface=ray.surface

const PRESET=[.4,1.0,1.8,270,3.0,3.0,0]
var layout_id:=0
var gravity_slot:=-1
var bands=[]

func configure_bands(layout:int):
	layout_id=layout
	bands.clear()
	for band in BANDS:
		if layout==3 or (layout==2 and band[2]==0): bands.append(band)
	update_gravity()

func slot_at(at:float) -> int:
	for band in bands:
		if at<band[0]: break
		if at<band[1]: return band[2]
	return 1

func update_gravity():
	var slot=slot_at(x)
	if slot==gravity_slot: return
	gravity_slot=slot
	# Anchor the next arc at the crossing, without spending a jump or resetting the trail.
	if air:
		launch_y=y
		initial_v=vy
		flight_start=now
		launch_us=roundi(now*1e6)
	course.jump_height=DATA.jump_height/settings[slot]
	course.apex_seconds=DATA.apex_seconds/settings[slot]

func move_interval(dt:float):
	check_crust()
	if motion: move_plates(dt)
	super.move_interval(dt)
	if not fail and lava_kind>1: update_lava()
	if layout_id: update_gravity()
	if absf(vx)<.0001 and absf(momentum)>absf(wind_velocity()): momentum=0
	if measuring:
		highest=maxf(highest,y)
		if not air:
			last_jump="높이 %.0f px    ·    %.2f초    ·    거리 %.0f px"%[highest-lift.y,now-lift_time,absf(x-lift.x)]
			measuring=false
	vent_check()

var trial:=1
var pattern:=0

const DEFAULT_AIR=[GRAVITY[0],GRAVITY[1],GRAVITY[2],270,3.0,3.0,0]
const WINDS=["무풍","순풍","역풍","교대풍"]
var settings=DEFAULT_AIR

func wind_age() -> float:
	return fposmod(now,settings[4]+settings[5])

func wind_sign() -> int:
	match int(settings[6]):
		1: return 1
		2: return -1
		3: return 1 if floori(now/(settings[4]+settings[5]))%2==0 else -1
	return 0

func wind_velocity() -> float:
	if not settings[6]: return 0.0
	var t=wind_age()
	return wind_sign()*settings[3]*smoothstep(0,.4,t)*smoothstep(0,.4,settings[4]-t)

static func create(mode:int,pattern_id:=1001,entry:=-1,gravity_id:=2,config=DEFAULT_AIR,kind:=0,which:=0):
	var data={"id":"D","seconds":60,"strips":[],"items":[],"groups":[{"id":"D","kind":"single"}]}
	var left=0
	for row in PROFILE:
		data.strips.append([row[0]-left,row[3] if row.size()>3 else 0,row[4] if row.size()>3 else 0,row[1],row[2]])
		left=row[0]+row[1]
	data.weather=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json")).rules
	data.weather.global_enabled=false
	data.weather.pins=Cross.TRIGGERS
	var field=Track.new(data)
	field.shapes=JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")).types
	var physics=DATA.duplicate()
	# Derive both values from the same ratio to preserve takeoff velocity.
	physics.jump_height/=config[gravity_id-1]
	physics.apex_seconds/=config[gravity_id-1]
	var m=load("res://modes/run/comparison/route.gd").new(physics,false,field)
	m.settings=config.duplicate()
	m.trial=mode
	m.pattern=pattern_id
	m.skyfall=null
	if mode>1: m.skyfall=Cross.new(data.weather,RAIN[SEEDS.find(pattern_id)] if mode==3 else pattern_id,mode-1)
	m.finish_x=LENGTH
	m.clock.safety=0
	m.clock.elapsed=-1000000
	if entry>=0:
		m.x=STARTS[entry]
		m.part=field.index(m.x)
		m.y=field.parts[m.part].height(m.x)
		m.camera.base=m.y
		if mode==2: m.skyfall.pin_cursor=Cross.TRIGGERS.bsearch(m.x)
		m.clock.safety=0
		m.clock.elapsed=-800000
	m.prepare_crust(kind,which!=0)
	if which: m.prepare_plates(which)
	m.steer(0)
	return m

func zone() -> int:
	return STARTS.bsearch(x,false)-1
