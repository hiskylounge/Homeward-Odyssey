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

func reserve(m):
	var ranks:Array=cfg.priority
	for kind in ranks:
		var slots:=int(m.track.layout.caps[kind])
		for a in active:
			if a.kind==kind: slots-=1
		for a in pending:
			if a.kind==kind: slots-=1
		for i in slots:
			serial+=1
			var due:int=m.tick+rng.randi_range(0,maxi(0,roundi(cfg.period*Engine.physics_ticks_per_second)-1))
			var row:={"id":"B%03d"%serial,"kind":kind,"due":due,"rank":ranks.find(kind)}
			pending.append(row)
			logbook.append({"event":"reserve","time":m.now,"slot":row})
	pending.sort_custom(func(a,b):return a.due<b.due if a.due!=b.due else (a.rank<b.rank if a.rank!=b.rank else a.id<b.id))
	next_cycle+=cfg.period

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
		var x:float=(b.x+b.vx*age-m.x)/m.zoom_out+576
		var y:float=972-(b.y+b.vy*age-m.camera.base)/m.zoom_out
		var r:float=b.r/m.zoom_out
		var hit:bool=m.now>=b.stop and b.surface!=""
		if not hit and x>=-r and x<=1920+r and y>=-r and y<=1080+r: continue
		active.remove_at(i)
		if testing: continue
		if hit: bursts.append(b)
		logbook.append({"event":"burst" if hit else "exit","time":b.stop if hit else m.now,"id":b.id,"surface":b.surface if hit else ""})
	if testing: return
	while bursts and m.now-bursts[0].stop>cfg.explosion_seconds: bursts.pop_front()
	if m.clock.elapsed<m.clock.safety: return
	if next_cycle==0: next_cycle=m.clock.safety/1e6
	if m.now+1e-7>=next_cycle: reserve(m)
	while pending and pending[0].due<=m.tick:
		var slot:Dictionary=pending.pop_front()
		var started:=Time.get_ticks_usec()
		attempt(m,slot)
		var cost:=Time.get_ticks_usec()-started
		peak_us=maxi(peak_us,cost)
		if cost>10000 and "--stress" in OS.get_cmdline_user_args(): print("SLOW ",m.clock.stage_id," ",seed_value," ",slot.kind," ",m.now," ",cost," ",logbook.back().event)
		checks+=1

func finish(m):
	if testing: return
	logbook.append({"event":"end","time":m.now,"reason":m.fail,"cancelled":pending.size(),"hit":victim if m.fail=="METEOR" else {}})
	pending.clear()

func attempt(m,slot:Dictionary):
	if slot.kind=="target" and (m.camera.locked>=0 or m.available()==0):
		logbook.append({"event":"cancel","time":m.now,"id":slot.id,"reason":"control"})
		return
	for trial in int(cfg.attempts):
		var b:=candidate(m,slot)
		var why:="aim"
		if b:
			Geo.environment(m,b)
			why=reject(m,b)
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
	var right:float=m.x+1344*m.zoom_out+r-1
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
		var q=m.fork_motion()
		var hz:=Engine.physics_ticks_per_second
		var second:bool=rng.randf()<cfg.path_double_chance
		var jump_at:=INF
		if kind=="path":
			var feature:=next_feature(m)
			if feature==INF: return {}
			jump_at=feature-m.speed*rng.randf_range(.34,.84)
			if jump_at<m.x or jump_at>m.x+m.speed*1.8: return {}
		var start:=roundi(hz*(1.23 if kind=="path" else 1.57))
		for j in range(1,hz*3):
			if kind=="path" and jump_tick<0 and q.x>=jump_at and q.available()>0:
				if q.press(): jump_tick=j-1
			if kind=="path" and second and jump_tick>=0 and j-1-jump_tick==roundi(cfg.double_delay*hz) and q.air and q.available()==1:
				if q.press(): double_tick=j-1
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

func reject(m,b:Dictionary) -> String:
	if b.y<m.camera.base-108*m.zoom_out or b.x<m.x-576*m.zoom_out: return "offscreen"
	if b.aim>0 and b.stop<b.aim: return "blocked"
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
	# Search for a witness with the real physics including all visible hazards.
	# No new input before reaction time. When controls are spent, wait until
	# landing plus the reaction time before allowing an input.
	# Sample controls at 20 Hz. Preview collisions are expanded to cover chord
	# error, and movement at terrain boundaries is still substepped.
	var stride:=maxi(1,Engine.physics_ticks_per_second/20)
	var root=m.fork_motion()
	root.skyfall.active=active.duplicate()
	root.skyfall.active.append(b)
	var wait:float=cfg.reaction if m.available()>0 else INF
	while root.now-m.now+1e-7<wait:
		root.predict(stride)
		if root.fail: return "reaction"
		if root.clock.result:
			proof=[]
			return ""
		if wait==INF and not root.air: wait=root.now-m.now+cfg.reaction
	for delay in [-1.0,1.12,1.32,1.0,1.52,1.72]:
		var q=root.fork_motion()
		q.skyfall.active=root.skyfall.active.duplicate()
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
			q.predict(stride)
			if q.fail: break
			if q.x>feature+120: feature=next_feature(q)
			if not q.skyfall.active and not q.air and feature-q.x>q.speed*1.8:
				proof=path
				return ""
		if q.fail and path.is_empty() and q.now-m.now<=wait: break
		if q.clock.result.get("success",false):
			proof=path
			return ""
	return "no_escape"
