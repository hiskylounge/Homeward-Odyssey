extends RefCounted
const Geo=preload("res://modes/run/meteor_geometry.gd")
var cfg:Dictionary
var rng:=RandomNumberGenerator.new()
var seed_value:int
var active:Array=[]
var pending:Array=[]
var bursts:Array=[]
var logbook:Array=[]
var next_cycle:=0.0
var serial:=0
var victim:={}
var peak_us:=0
var checks:=0
var proof:Array=[]
var testing:=false

func _init(settings:Dictionary,seed_id:int):
	cfg=settings
	seed_value=seed_id
	rng.seed=seed_id

const PIN_LEAD=1.35
var pin_cursor=0
var zone_key=""
var zone_end=INF
var zone={}

# Keep the forecast off the live movement model. A suspended solver owns
# only a snapshot, and the live clock decides when to resume it.
signal forecast_tick
var worker
var resume_on:Signal
var deadline:=0
var done:=false
var cancelled:=false
var start_view:float
var start_base:float
const SLICE_US=3500

func stop_worker():
	if worker:
		worker.cancelled=true
		forecast_tick.emit()
		worker=null

func solve(snapshot,slot):
	await attempt(snapshot,slot)
	done=true

func slice(m,slot,until):
	if worker:
		worker.deadline=until
		forecast_tick.emit()
	else:
		var snapshot=m.fork_motion()
		worker=snapshot.skyfall
		worker.start_view=m.view_x()
		worker.start_base=m.camera.base
		worker.active=active.duplicate(true)
		worker.zone_key=zone_key
		worker.zone_end=zone_end
		worker.rng=rng
		worker.resume_on=forecast_tick
		worker.deadline=until
		worker.solve(snapshot,slot)
	if not worker.done: return false
	for event in worker.logbook:
		if event.event=="spawn":
			var b=event.body
			# Launch from the edge now, never partway down an old trajectory.
			var age=m.now-b.at
			if age>0:
				b.at=m.now
				if b.aim>0: b.aim+=age
				b.x+=m.view_x()-worker.start_view
				b.y+=m.camera.base-worker.start_base
				Geo.environment(m,b)
				var reason=blocked(m,b)
				if age>0.5 or reason!="" or (b.kind=="target" and (m.camera.locked>=0 or m.available()==0)):
					logbook.append({"event":"cancel","time":m.now,"id":slot.id,"reason":"stale"})
					continue
			proof=event.route
			active.append(b)
			event.time=m.now
		logbook.append(event)
	worker=null
	return true

func select_zone(m):
	var key=str(floori(m.x/(5*m.speed)))
	var zones=cfg.get("zones",{})
	if not zones.has(key) or m.x>=m.speed*m.track.seconds: key=""
	if key==zone_key: return
	stop_worker()
	zone_key=key
	zone=zones.get(key,{})
	zone_end=(int(key)+1)*5*m.speed if key!="" else INF
	pending.clear()
	next_cycle=m.now

func drop_pins(m):
	var pins=cfg.get("pins",[])
	while pin_cursor<pins.size():
		var x:float=pins[pin_cursor]
		if x>=m.speed*m.track.seconds or x>m.x+m.speed*PIN_LEAD: break
		pin_cursor+=1
		if x<=m.x: continue
		var ground=m.track.parts[m.track.index(x)]
		var elevation=ground.height(x)
		var valid=x<=ground.right
		if m.get("ledge_field"):
			for block in m.ledge_field.blocks:
				if not block.gone and x>=block.floor.left and x<=block.floor.right:
					elevation=maxf(elevation,block.floor.start)
					if block.shield: valid=true
		if not valid: continue
		var r:float=cfg.radius.normal
		var v:float=cfg.speed.normal
		var b={"id":"P%03d"%pin_cursor,"kind":"normal","at":m.now,"x":x,
			"y":elevation+r+v*PIN_LEAD,"vx":0.0,"vy":-v,"r":r,
			"aim":0.0,"jump_tick":-1,"double_tick":-1,"fixed":true}
		Geo.environment(m,b)
		# Authored drops are deterministic. Use the solver for input hints only.
		proof=[]
		var reason="manual"
		if not (m.finish_x>0 and m.get("ledge_field")!=null): reason=await reject(m,b)
		active.append(b)
		logbook.append({"event":"spawn","time":m.now,"body":b,"trial":1,
			"route":proof if reason=="" else []})

func reserve(m):
	var period:float=zone.get("period",cfg.period)
	var caps=zone.get("caps",m.track.layout.caps)
	var ranks:Array=cfg.priority
	var remaining:=int(zone.get("total",cfg.get("total",0)))
	var order:=ranks.duplicate()
	# When the overall cap binds, rotate who gets first choice each cycle.
	# Equal due times still follow the configured collision priority.
	if remaining>0:
		for i in int(round(next_cycle/period))%order.size():
			order.push_back(order.pop_front())
	if remaining>0:
		remaining-=pending.size()
		for b in active:
			if not b.get("fixed",false): remaining-=1
	else: remaining=2147483647
	for kind in order:
		var slots:=int(caps[kind])
		for a in active:
			if a.kind==kind and not a.get('fixed',false): slots-=1
		for a in pending:
			if a.kind==kind: slots-=1
		for i in mini(slots,remaining):
			remaining-=1
			serial+=1
			var window=period
			if zone_key!="":
				window=minf(period,maxf(0,(zone_end-m.x)/m.speed-PIN_LEAD))
			var due:int=m.tick+rng.randi_range(0,maxi(0,roundi(window*Engine.physics_ticks_per_second)-1))
			var row:={"id":"B%03d"%serial,"kind":kind,"due":due,"rank":ranks.find(kind)}
			pending.append(row)
			logbook.append({"event":"reserve","time":m.now,"slot":row})
	pending.sort_custom(func(a,b):return a.due<b.due if a.due!=b.due else (a.rank<b.rank if a.rank!=b.rank else a.id<b.id))
	next_cycle+=period

func strike(m,dt:float,dx:float,flying:bool) -> float:
	var best:=INF
	for b in active:
		var t:=Geo.strike(m,b,dt,dx,flying)
		if t<best:
			best=t
			victim=b
	return best

func advance(m):
	for i in range(active.size()-1,-1,-1):
		var b:Dictionary=active[i]
		var age:float=m.now-b.at
		var x:float=(b.x+b.vx*age-m.view_x())/m.zoom_out+576
		var y:float=972-(b.y+b.vy*age-m.camera.base)/m.zoom_out
		var r:float=b.r/m.zoom_out
		var hit:bool=m.now>=b.stop and b.surface!=""
		if b.get("fixed",false) and m.now<b.stop: continue
		if not hit and x>=-r and x<=1920+r and y>=-r and y<=1080+r: continue
		active.remove_at(i)
		if testing: continue
		if hit: bursts.append(b)
		logbook.append({"event":"burst" if hit else "exit","time":b.stop if hit else m.now,"id":b.id,"surface":b.surface if hit else ""})
	if testing: return
	while bursts and m.now-bursts[0].stop>cfg.explosion_seconds: bursts.pop_front()
	if m.clock.elapsed<m.clock.safety: return
	if cfg.has("pins"): drop_pins(m)
	if cfg.has("zones"): select_zone(m)
	if zone_key=="" and not cfg.get("global_enabled",true): return
	if next_cycle==0: next_cycle=m.clock.safety/1e6
	if m.now+1e-7>=next_cycle: reserve(m)
	var sliced=m.finish_x>0 and m.get("ledge_field")!=null
	var until:=Time.get_ticks_usec()+SLICE_US
	while pending and pending[0].due<=m.tick:
		var slot:Dictionary=pending[0]
		var started:=Time.get_ticks_usec()
		if sliced:
			if started>=until: break
			if not slice(m,slot,until):
				peak_us=maxi(peak_us,Time.get_ticks_usec()-started)
				break
		else: attempt(m,slot)
		pending.pop_front()
		var cost:=Time.get_ticks_usec()-started
		peak_us=maxi(peak_us,cost)
		if cost>10000 and "--stress" in OS.get_cmdline_user_args(): print("SLOW ",m.clock.stage_id," ",seed_value," ",slot.kind," ",m.now," ",cost," ",logbook.back().event)
		checks+=1

func finish(m):
	stop_worker()
	if testing: return
	logbook.append({"event":"end","time":m.now,"reason":m.fail,"cancelled":pending.size(),"hit":victim if m.fail=="METEOR" else {}})
	pending.clear()

func attempt(m,slot:Dictionary):
	if slot.kind=="target" and (m.camera.locked>=0 or m.available()==0):
		logbook.append({"event":"cancel","time":m.now,"id":slot.id,"reason":"control"})
		return
	for trial in int(cfg.attempts):
		if cancelled: return
		var b:Dictionary=await candidate(m,slot)
		var why:="aim"
		if b:
			Geo.environment(m,b)
			why=await reject(m,b)
			if why=="":
				active.append(b)
				logbook.append({"event":"spawn","time":m.now,"body":b,"trial":trial+1,"route":proof})
				return
		logbook.append({"event":"reject","time":m.now,"id":slot.id,"trial":trial+1,"reason":why,"candidate":b})
	logbook.append({"event":"cancel","time":m.now,"id":slot.id,"reason":"attempts"})

func candidate(m,slot:Dictionary) -> Dictionary:
	var kind:String=slot.kind
	var r:float=cfg.radius[kind]
	var speed:float=cfg.speed[kind]
	# First visible point. At any earlier time the body lies outside the viewport.
	var top:float=m.camera.base+972*m.zoom_out+r-1
	var right:float=m.view_x()+1344*m.zoom_out+r-1
	var x:=right
	var y:=top
	var angle_range:Array=cfg.path_angle if kind=="path" else cfg.angle
	var angle:=deg_to_rad(rng.randf_range(angle_range[0],angle_range[1]))
	var vx:=-speed*sin(angle)
	var vy:=-speed*cos(angle)
	var aim:=0.0
	var jump_tick:=-1
	var double_tick:=-1
	if kind=="normal":
		if rng.randf()<cfg.vertical_chance:
			vx=0
			vy=-speed
		var dest:float=m.x+1344*m.zoom_out*rng.randf_range(cfg.normal_range[0],cfg.normal_range[1])
		var t:=minf((top-m.camera.base)/-vy,(right-dest)/-vx if vx<0 else INF)
		x=dest-vx*t
		y=m.camera.base-vy*t
	else:
		var hz:=Engine.physics_ticks_per_second
		var second:bool=rng.randf()<cfg.path_double_chance
		var jump_at:=INF
		if kind=="path":
			var feature:=next_feature(m)
			if feature==INF: return {}
			jump_at=feature-m.speed*rng.randf_range(.34,.84)
			if jump_at<m.x or jump_at>m.x+m.speed*1.8: return {}
		var q=m.fork_motion()
		var start:=roundi(hz*(1.23 if kind=="path" else 1.57))
		for j in range(1,hz*3):
			if kind=="path" and jump_tick<0 and q.x>=jump_at and q.available()>0:
				if q.press(): jump_tick=j-1
			if kind=="path" and second and jump_tick>=0 and j-1-jump_tick==roundi(cfg.double_delay*hz) and q.air and q.available()==1:
				if q.press(): double_tick=j-1
			if deadline and Time.get_ticks_usec()>=deadline:
				await resume_on
				if cancelled: return {}
			q.predict()
			if q.fail or q.clock.result or q.clock.paused: return {}
			if j<start or (kind=="path" and second and double_tick<0) or (kind=="path" and (jump_tick<0 or not q.air or j-jump_tick<hz*.12)): continue
			var t:float=q.now-m.now
			var px:float=q.x
			var py:float=q.y+m.course.foot_gap+m.course.capsule_size.y*.5
			var dx:=right-px
			var dy:=top-py
			if dx<0 or dy<0: break
			# Intersect the constant-speed travel circle with the top/right edges.
			var reach:=speed*t
			if dx*dx+dy*dy<reach*reach: continue
			if dy<=reach and atan2(sqrt(maxf(0,reach*reach-dy*dy)),dy)>=angle-.055:
				vx=-sqrt(maxf(0,speed*speed-dy*dy/(t*t)))
				vy=-dy/t
			elif dx<=reach:
				vx=-dx/t
				vy=-sqrt(maxf(0,speed*speed-vx*vx))
			else: continue
			var deg:=rad_to_deg(atan2(-vx,-vy))
			if deg<angle_range[0] or deg>angle_range[1]: continue
			x=px-vx*t
			y=py-vy*t
			aim=q.now
			break
		if aim==0: return {}
	return {"id":slot.id,"kind":kind,"at":m.now,"x":x,"y":y,"vx":vx,"vy":vy,"r":r,"aim":aim,"jump_tick":jump_tick,"double_tick":double_tick}

func next_feature(m) -> float:
	var next:=INF
	for o in m.obstacles.items:
		if o.right+m.course.capsule_size.x*.5>m.x:
			next=o.x
			break
	for i in m.track.hazards:
		var s=m.track.parts[i]
		if s.right>m.x and (s.rise>0 or s.gap>0): next=minf(next,s.right)
	return next

func blocked(m,b:Dictionary) -> String:
	if zone_key!="" and not b.get("fixed",false):
		var landing:float=b.x+b.vx*(b.stop-b.at)
		if landing<zone_end-5*m.speed or landing>=zone_end: return "outside_zone"
	if b.y<m.camera.base-108*m.zoom_out or b.x<m.view_x()-576*m.zoom_out: return "offscreen"
	if b.aim>0 and b.stop<b.aim: return "blocked"
	var guarded:bool=m.is_fast and m.track.label in ["RUN_07","RUN_08"]
	if guarded and b.kind=="target":
		var until:float=(next_feature(m)-m.x)/m.speed-(b.aim-m.now)
		if until>=0 and until<cfg.fast_target_buffer: return "landing_space"
	for old in active:
		var dx:float=old.x+old.vx*(m.now-old.at)-b.x
		var dy:float=old.y+old.vy*(m.now-old.at)-b.y
		var vx:float=old.vx-b.vx
		var vy:float=old.vy-b.vy
		var span:float=minf(old.stop,b.stop)-m.now
		var r:float=old.r+b.r
		var enter:=Geo.circle(dx,dy,vx,vy,r)
		var leave:=span-Geo.circle(dx+span*vx,dy+span*vy,-vx,-vy,r)
		if leave-enter>=cfg.overlap_seconds: return "overlap"
	return ""

func reject(m,b:Dictionary) -> String:
	var reason:=blocked(m,b)
	if reason!="": return reason
	var guarded:bool=m.is_fast and m.track.label in ["RUN_07","RUN_08"]
	# Search for a witness with the real physics including all visible hazards.
	# No new input before reaction time. When controls are spent, wait until
	# landing plus the reaction time before allowing an input.
	# Sample controls at 20 Hz. Preview collisions are expanded to cover chord
	# error, and movement at terrain boundaries is still substepped.
	var stride:=maxi(1,Engine.physics_ticks_per_second/20)
	var root=m.fork_motion()
	var moving=m.get("ledge_field")!=null and not m.ledge_field.dynamic.is_empty()
	root.skyfall.active=active.duplicate(moving)
	root.skyfall.active.append(b.duplicate() if moving else b)
	var wait:float=cfg.reaction if m.available()>0 else INF
	while root.now-m.now+1e-7<wait:
		if deadline and Time.get_ticks_usec()>=deadline:
			await resume_on
			if cancelled: return "cancel"
		root.predict(stride)
		if root.fail or (guarded and (root.step_speed>0 or root.wall_speed>0)): return "reaction"
		if root.clock.result:
			proof=[]
			return ""
		if wait==INF and not root.air: wait=root.now-m.now+cfg.reaction
	for delay in [-1.0,1.12,1.32,1.0,1.52,1.72]:
		if cancelled: return "cancel"
		var q=root.fork_motion()
		q.skyfall.active=root.skyfall.active.duplicate(moving)
		var path:=[]
		var fired:=false
		var feature:=next_feature(q)
		var limit:float=maxf(b.stop,m.now+2)
		for other in active: limit=maxf(limit,other.stop)
		limit=minf(m.now+5,limit+2.5)
		while q.now<limit and not q.clock.result and not q.clock.paused:
			if not q.air and wait==INF: wait=q.now-m.now+cfg.reaction
			var elapsed:float=q.now-m.now
			if elapsed+1e-7>=wait:
				var chosen:bool=not fired and delay>=0 and elapsed+1e-7>=delay
				var must:bool=not q.air and feature>q.x and feature-q.x<=q.speed*.54
				if (chosen or must) and q.press():
					path.append(q.tick-m.tick)
					if chosen: fired=true
			if deadline and Time.get_ticks_usec()>=deadline:
				await resume_on
				if cancelled: return "cancel"
			q.predict(stride)
			if q.fail or (guarded and (q.step_speed>0 or q.wall_speed>0)): break
			if q.x>feature+120: feature=next_feature(q)
			if not q.skyfall.active and not q.air and feature-q.x>q.speed*1.8:
				if guarded and not await timing_room(root,m.tick,path,limit,stride):
					if b.kind=="path": break
					return "timing"
				proof=path
				return ""
		if q.fail and path.is_empty() and q.now-m.now<=wait: break
		if q.clock.result.get("success",false) and (not guarded or await timing_room(root,m.tick,path,limit,stride)):
			proof=path
			return ""
	return "no_escape"


# Keep follow-up inputs fixed. Sample a timing window for the first jump.
func timing_room(root,start:int,path:Array,limit:float,stride:int) -> bool:
	if not path: return true
	var at:int=start+path[0]
	var seconds:float=cfg.fast_window
	for body in root.skyfall.active:
		if body.kind!="normal": seconds=cfg.fast_aimed_window
	var width:=roundi(seconds*Engine.physics_ticks_per_second)
	var middle:=roundi(width*.5/stride)*stride
	var previous:=-1
	for shift:int in [middle,width,0]:
		if cancelled: return false
		var first:=maxi(root.tick,at-shift)
		if first==previous: continue
		previous=first
		if await test_window(root,start,path,limit,stride,at,first,width): return true
		if at==root.tick: break
	return false

func test_window(root,start:int,path:Array,limit:float,stride:int,at:int,first:int,width:int) -> bool:
	var moving=root.get("ledge_field")!=null and not root.ledge_field.dynamic.is_empty()
	for offset:int in [0,width,roundi(width*.5/stride)*stride]:
		if first+offset==at: continue
		var q=root.fork_motion()
		q.skyfall.active=root.skyfall.active.duplicate(moving)
		var index:=0
		while q.now<limit and not q.clock.result:
			if index<path.size():
				var due:int=first+offset if index==0 else start+path[index]
				if q.tick>=due:
					if q.tick!=due or not q.press(): return false
					index+=1
			if deadline and Time.get_ticks_usec()>=deadline:
				await resume_on
				if cancelled: return false
			q.predict(stride)
			if q.fail or q.step_speed>0 or q.wall_speed>0: return false
			if index==path.size() and not q.air and not q.skyfall.active: break
	return true
