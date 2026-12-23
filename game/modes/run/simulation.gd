extends RefCounted
## Positive Y is up. The same solver runs in the lab and automated route tests.
const Clock = preload("res://modes/common/action_clock.gd")
const Course = preload("res://modes/run/course.gd")
const Track = preload("res://modes/run/track.gd")
const Camera = preload("res://modes/run/framing.gd")
const COMMON = preload("res://data/common.tres")
const Obstacles=preload("res://modes/run/obstacles.gd")
const Meteors=preload("res://modes/run/meteors.gd")
var skyfall:Meteors
var archive
var forecast:=false
var obstacles:Obstacles
var course: Course
var clock: Clock
var track: Track
var camera := Camera.new()
var speed: float
var zoom_out: float
var is_fast: bool
var x := 0.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var extra := 0.0
var angle := 0.0
var jumps := 0
var counts := [0,0]
var peak := 0.0
var tick := 0
var events: Array[Dictionary] = []
var history: Array[Dictionary] = []
var trail := PackedVector2Array()
var launch_us := 0
var origin_y := 0.0
var launch_y := 0.0
var landed_us := -1
var air := false
var auto := false
var coyote_end := -1.0
var part := 0
var now := 0.0
# Screen-space loss persists across zoom changes and subsequent steps.
var finish_x := 0.0 # Positive only in a FREE preview.
var facing := 1
var pushed := 0.0
var step_speed := 0.0

func view_x() -> float:
	return x+pushed*zoom_out

func block_step(dx:float):
	step_speed=dx
	vx=0
	if not air: vy=0
	mark("step_block")

func move_interval(span:float):
	if step_speed<=0:
		if air: fly(span)
		else: ground(span)
		return
	var s:=track.parts[part]
	if air and y>=s.end+s.rise and vy>0:
		vx=step_speed
		step_speed=0
		mark("step_clear")
		return
	var before:=now
	var edge:=576.0+course.avatar_height*.45/zoom_out
	var remaining:=maxf(0,(edge-pushed)*zoom_out/step_speed)
	var dt:=minf(span,remaining)
	if air: fly(dt)
	elif not wall_hit(dt,0,false): now+=dt
	pushed+=(now-before)*step_speed/zoom_out
	vx=0
	if not fail and pushed>=edge-1e-8: fail="PUSH_OUT"

var wall_speed := 0.0
var fail := ""
var auto_count := 0
var flight_start := 0.0
var initial_v := 0.0

static func route(id:String,fast:bool) -> Track:
	var key:=id+("_FAST" if fast else "_NORMAL")
	var data:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/routes.json"))
	if data.has(key): return Track.new(data[key])
	var catalog:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json"))
	var stages:Dictionary=catalog.stages
	if not stages.has(key):
		var weather:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json"))
		stages=weather.stages
		stages[key].weather=weather.rules
		stages[key].weather.period/=float(stages[key].get("frequency_multiplier",1.0))
	var field:=Track.new(stages[key])
	field.shapes=catalog.types
	return field

func _init(data:Course, fast:bool, field:Track=null, cap:=0.0,seed_id:=1):
	course = data
	track = field
	if field and not field.layout.is_empty(): obstacles=Obstacles.new(field,data)
	if field and field.layout.has("weather"): skyfall=Meteors.new(field.layout.weather,seed_id)
	var rules := COMMON.duplicate()
	rules.target_seconds = field.seconds if field else data.target_seconds
	clock = Clock.new((field.label if field else data.stage_id) + ("_FAST" if fast else "_NORMAL"),rules)
	speed = data.base_speed * (data.fast_ratio if fast else 1.0)
	vx = speed
	is_fast = fast
	zoom_out = data.base_view
	camera.limit = cap if cap>0 else data.view_limit

func fork_motion():
	var q=get_script().new(course,is_fast,null,camera.limit)
	q.track=track
	q.clock.target=clock.target
	q.forecast=true
	q.skyfall=Meteors.new(skyfall.cfg,1)
	q.skyfall.testing=true
	q.obstacles=Obstacles.new(track,course,true)
	q.obstacles.items=obstacles.items
	q.obstacles.first=obstacles.first
	q.clock.elapsed=clock.elapsed
	for k in ["x","y","vx","vy","angle","extra","air","auto","coyote_end","part","now","tick","jumps","flight_start","launch_y","launch_us","initial_v","origin_y","wall_speed","step_speed","pushed","zoom_out","landed_us"]:
		q.set(k,get(k))
	for k in ["base","locked","floor_y","aim","zoom_target","base_velocity","zoom_velocity"]:
		q.camera.set(k,camera.get(k))
	return q

func sample() -> Dictionary:
	return {"tick":tick,"us":clock.elapsed if clock.elapsed<0 else roundi(now*1e6),
		"x":x,"pushed":pushed,"step_speed":step_speed,"height":y,"vx":vx,"vy":vy,"jumps":jumps,"air":air,"auto":auto,"extra":extra,
		"angle":rad_to_deg(angle),"terrain":part+1,"base":camera.base,"zoom":zoom_out,
		"counts":counts.duplicate(),"auto_count":auto_count,"peak":peak,"landed_us":landed_us,
		"launch_y":launch_y,"launch_us":launch_us,"initial_v":initial_v,"lock":camera.locked,"coyote_end":coyote_end}

func mark(kind:String):
	if forecast: return
	var entry := sample()
	entry.event = kind
	if kind=="METEOR": entry.body=skyfall.victim
	if kind=="OBSTACLE": entry.contact=obstacles.contact
	events.append(entry)

func available() -> int:
	if auto or jumps>=2: return 0
	if not air or (jumps==0 and now<=coyote_end+1e-10): return 2
	return 1

func begin_flight(v:float):
	if not air:
		trail.clear()
		origin_y=y
	trail.append(Vector2(x,y))
	air = true
	launch_us = roundi(now*1e6)
	flight_start = now
	launch_y = y
	initial_v = v
	vy = v

func press() -> bool:
	if clock.paused or not clock.result.is_empty(): return false
	var left := available()
	if clock.elapsed < 0 or left==0:
		mark("countdown_ignored" if clock.elapsed < 0 else "spent")
		return false
	if finish_x==0 and left==2 and wall_speed==0 and step_speed==0:
		var adjust := -course.slope_adjust*clampf(rad_to_deg(angle)/course.slope_limit,-1,1)
		vx = speed*clampf(1.0+extra+adjust,.90,1.50)
	jumps = 3-left
	counts[jumps-1] += 1
	var bonus := course.jump_bonus*extra/course.max_extra
	begin_flight(course.launch_speed()*sqrt(1.0+bonus))
	mark("jump" if jumps==1 else "double")
	return true

func ballistic(v:float,t:float) -> float:
	var terminal := course.launch_speed()*course.fall_ratio
	var u := minf(t,(v+terminal)/course.gravity())
	return v*u - .5*course.gravity()*u*u - terminal*(t-u)

func height_after(seconds:float) -> float:
	return launch_y+ballistic(initial_v,seconds)

func can_launch() -> bool:
	if angle<=0 or extra<course.takeoff_fraction*course.max_extra: return false
	var v := vx*tan(angle)
	var lip := track.parts[part]
	if lip.change>=0 and x<lip.right-1e-8: return false
	# Compare the unpowered tangent trajectory against the actual upcoming ground.
	var n := ceili(course.flight_min*240)
	for j in range(1,n+1):
		var t := j*course.flight_min/n
		var at := x+vx*t
		var s := track.parts[track.index(at)]
		if at<=s.right and y+ballistic(v,t)<=s.height(at)+1e-8:
			return false
	return true

func ground(dt:float):
	if not track:
		now+=dt
		x=speed*now
		return
	var s := track.parts[part]
	angle = s.angle(x)
	if angle<0:
		extra = maxf(extra,minf(course.max_extra,1.0/cos(angle)-1.0))
	vx = speed*(1.0+extra)*cos(angle)
	if can_launch():
		auto = true
		auto_count+=1
		begin_flight(vx*tan(angle))
		mark("auto")
		return
	if x>=s.right-1e-8 and part+1<track.parts.size():
		if s.gap>0 or s.rise<0:
			coyote_end=now+course.coyote_seconds
			begin_flight(0.0)
			mark("fall")
		elif s.rise>0:
			block_step(vx)
		else:
			part+=1
		return
	var decay := 0.0
	if angle>=0:
		decay=course.max_extra/course.decay_seconds*(1.0+rad_to_deg(angle)/course.slope_limit)
	var mid := s.angle(x+vx*dt*.5)
	var horizontal := speed*(1+maxf(0,extra-decay*dt*.5))*cos(mid)
	var used := minf(dt,(s.right-x)/horizontal)
	if wall_hit(used,horizontal,false): return
	extra=maxf(0,extra-decay*used)
	x=minf(s.right,x+horizontal*used)
	now+=used
	y=s.height(x)
	angle=s.angle(x)
	vx=speed*(1+extra)*cos(angle)
	vy=vx*tan(angle)

func altitude(t:float,dx:float,flying:bool) -> float:
	return height_after(now+t-flight_start) if flying else track.parts[part].height(x+dx*t)

func clearance_squared(edge:float,top:float,t:float,dx:float,flying:bool) -> float:
	var h := altitude(t,dx,flying)
	var dist := edge-x-dx*t
	if dist<=1e-8 and h<top-1e-8: return -1.0
	var r := course.capsule_size.x*.5
	var v := maxf(0,h+course.foot_gap+r-top)
	return dist*dist+v*v-r*r

# Vertical faces use the rounded bottom of the capsule and the foot crossing.
func wall_hit(dt:float,dx:float,flying:bool) -> bool:
	var side:=wall_time(dt,dx,flying) if dx>0 else INF
	var meteor:=skyfall.strike(self,minf(dt,side),dx,flying) if skyfall and skyfall.active else INF
	if obstacles and obstacles.sweep(self,minf(meteor,minf(dt,side)),dx,flying):
		if forecast: return true
		if is_finite(meteor) and absf(obstacles.contact.hit_us-obstacles.contact.start_us-meteor*1e6)<=1:
			obstacles.contact["meteor"]=skyfall.victim.id
		if is_finite(side) and absf(obstacles.contact.hit_us-obstacles.contact.start_us-side*1e6)<=1:
			obstacles.contact["terrain"]="cliff_contact" if track.parts[part].gap>0 else "step_block"
		return true
	if is_finite(meteor):
		y=altitude(meteor,dx,flying)
		x+=dx*meteor
		now+=meteor
		fail="METEOR"
		return true
	if not is_finite(side): return false
	var s:=track.parts[part]
	var edge:=s.right+s.gap
	var top:=s.end+s.rise
	var hi:=side
	y=altitude(hi,dx,flying)
	x+=dx*hi
	now+=hi
	if s.gap<=0:
		block_step(dx)
	else:
		# Preserve the vertical trajectory and any unused jump. The wall
		# constrains only horizontal travel until the feet clear its lip.
		if not air: begin_flight(0)
		wall_speed=dx
		vx=0
		x=minf(x,edge-course.capsule_size.x*.5)
		if camera.locked<0:
			camera.locked=part
			camera.floor_y=minf(s.end,top)
			mark("lock")
		mark("cliff_contact")
	return true

func wall_time(dt:float,dx:float,flying:bool) -> float:
	if not track: return INF
	var s := track.parts[part]
	if s.gap==0 and s.rise<=0: return INF
	var edge := s.right+s.gap
	if edge-x>course.capsule_size.x*.5+dt*dx: return INF
	var hi := minf(dt,maxf(0,(edge-x)/dx))
	var top := s.end+s.rise
	if clearance_squared(edge,top,hi,dx,flying)>0:
		# The rising capsule can brush a corner between two clear endpoints.
		if not flying or vy<=0 or y+course.foot_gap>top: return INF
		var a := 0.0
		var b := hi
		for j in 24:
			var u := lerpf(a,b,1.0/3)
			var v := lerpf(a,b,2.0/3)
			if clearance_squared(edge,top,u,dx,true)<clearance_squared(edge,top,v,dx,true): b=v
			else: a=u
		hi=(a+b)*.5
		if clearance_squared(edge,top,hi,dx,true)>0: return INF
	var lo := 0.0
	for i in 26:
		var mid := (lo+hi)*.5
		if clearance_squared(edge,top,mid,dx,flying)<=0: hi=mid
		else: lo=mid
	return hi

func fly(dt:float):
	var s := track.parts[part] if track else null
	if wall_speed>0:
		if y>=s.end+s.rise and vy>0:
			vx=wall_speed
			wall_speed=0
			mark("cliff_clear")
		else:
			vx=0
	if s and vx>0 and x>=s.right+s.gap-1e-8 and part+1<track.parts.size():
		part+=1
		s=track.parts[part]
		if absf(y-s.start)<1e-7 and vy<=vx*s.grade:
			land(s)
			return
	var used := dt
	if s and vx>0:
		var edge := s.right if x<s.right-1e-8 else s.right+s.gap
		used=minf(used,(edge-x)/vx)
	var h := height_after(now+used-flight_start)
	var at := x+used*vx
	var landing := not s or step_speed>0 or (vx>0 and at<=s.right+1e-8 and x<s.right-1e-8)
	if landing and h<=(s.height(at) if s else 0.0)+1e-8:
		var lo := 0.0
		var hi := used
		for i in 25:
			var mid := (lo+hi)*.5
			var floor_h := s.height(x+vx*mid) if s else 0.0
			if height_after(now+mid-flight_start)>floor_h: lo=mid
			else: hi=mid
		if wall_hit(hi,vx,true): return
		now+=hi
		x+=vx*hi
		land(s)
		return
	var bottom := camera.base-108*zoom_out-course.avatar_height
	var falling := (wall_speed>0 or camera.locked>=0) and h<bottom
	if falling:
		var lo := 0.0
		for i in 25:
			var mid := (lo+used)*.5
			if height_after(now+mid-flight_start)<bottom: used=mid
			else: lo=mid
	if wall_hit(used,vx,true): return
	now=snappedf(now+used,1e-12)
	x+=vx*used
	y=height_after(now-flight_start)
	vy=maxf(-course.launch_speed()*course.fall_ratio,initial_v-course.gravity()*(now-flight_start))
	if not track:
		x=speed*now
	peak=maxf(peak,y-origin_y if track else y)
	if falling: fail="CLIFF_FALL"

func land(s:Track.Strip):
	air=false
	auto=false
	jumps=0
	coyote_end=-1
	angle=s.angle(x) if s else 0.0
	y=s.height(x) if s else 0.0
	vy=0
	vx=speed*(1+extra)*cos(angle)
	landed_us=roundi(now*1e6)
	trail.append(Vector2(x,y))
	mark("land")

# Forecast uses the same ground/flight and swept collision routines. Uniform
# flats can advance in one interval. Keep substeps for curves and transitions.
func predict(ticks:=1):
	var stop:=minf(clock.target/1e6,now+float(ticks)/Engine.physics_ticks_per_second)
	tick+=ticks
	for i in 32:
		if now>=stop-1e-11 or fail: break
		var s:=track.parts[part]
		var span:=stop-now
		if step_speed>0: span=minf(span,1.0/240)
		elif s.change!=0 or s.right-x<vx*span: span=minf(span,1.0/120)
		move_interval(span)
	if fail or now<stop-1e-10:
		if not fail: fail="PREDICTION"
		return
	now=stop
	clock.elapsed=roundi(now*1e6)
	if clock.elapsed>=clock.target: clock.result={"success":true}
	if skyfall.active:
		for i in range(skyfall.active.size()-1,-1,-1):
			if skyfall.active[i].stop<=now: skyfall.active.remove_at(i)

func step():
	if clock.paused or not clock.result.is_empty(): return
	var hz := Engine.physics_ticks_per_second
	var dt := roundi((tick+1)*1e6/hz)-roundi(tick*1e6/hz)
	tick+=1
	# Keep a finite forecast horizon for meteor trajectories while waiting.
	if finish_x>0: clock.target=clock.elapsed+120*Clock.SECOND
	var stop := mini(clock.elapsed+dt,clock.target)/1e6
	var iterations := 0
	while now<stop-1e-11 and fail.is_empty():
		var span := minf(stop-now,1.0/240)
		move_interval(span)
		iterations+=1
		if iterations>32:
			push_error("Degenerate terrain at %.6f" % x)
			clock.paused=true
			return
	if fail.is_empty() and stop>=0:
		now=stop
		if not track:
			x=speed*now
			if air:
				var age := (roundi(now*1e6)-launch_us)/1e6
				y=height_after(age)
				vy=maxf(-course.launch_speed()*course.fall_ratio,initial_v-course.gravity()*age)
	if air: trail.append(Vector2(x,y))
	var hit := -1
	if not fail.is_empty():
		hit=maxi(clock.elapsed,floori(now*1e6+1e-6))
		if hit>=clock.target: fail=""
		if fail: mark(fail)
	if finish_x>0 and x>=finish_x and not fail: clock.target=clock.elapsed+dt
	clock.advance(dt,hit,fail)
	if track and clock.elapsed>=0 and clock.result.is_empty():
		camera.update(self,dt/1e6)
	if skyfall:
		if clock.result: skyfall.finish(self)
		elif clock.elapsed>=0: skyfall.advance(self)
	if forecast: return
	var frame:=sample()
	if skyfall:
		frame.bodies=skyfall.active.duplicate()
		frame.bursts=skyfall.bursts.duplicate()
	history.append(frame)
	if history.size()>hz*5: history.pop_front()
