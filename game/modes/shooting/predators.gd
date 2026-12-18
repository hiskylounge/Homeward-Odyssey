extends RefCounted

# The preview schedules one hunter at a time. All positions except rock
# polygons are in screen coordinates. A segment is anchored at each turn.
const EPS=0.000001
const R=0.117*1080/2
const WINDUP=0.5
const SPEED=1536.0
var waves
var approach
var cursor=0
var reinforcements={}
var extra_at=INF
var extra_count=0
var cooldown
var previous=-INF
var phase=""
var id=""
var origin=Vector2.ZERO
var velocity=Vector2.ZERO
var locked=Vector2.ZERO
var since=0.0
var until=INF
var kills=0
var blocked=0
var escaped=0
var spawned=0
var seed_value=1
var choices=[]
var impacts=[]
var next_hit=INF
var rock_hits=[]
var shot_hits=[]
var ship_touch=false
var ship_point=Vector2.ZERO

func _init(data,vx,seed_id):
	waves=data.waves
	approach=vx+96
	cooldown=data.interval
	seed_value=seed_id

func pos(t):
	return origin+velocity*(t-since)

func boundary():
	return minf(minf(until,extra_at),waves[cursor].at if cursor<waves.size() else INF)

# Circle vs a polygon edge, in the stationary field frame.
func rock_entry(field,part,a,b):
	var u=2.0
	var delta=(b-a)/R
	for i in part.poly.size():
		var p=(part.poly[i-1]-a)/R
		var q=(part.poly[i]-a)/R
		if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,p,q).length_squared()<=1: return 0.0
		u=minf(u,field.entry(Vector2.ZERO,delta,p,q))
	return u

func valid(m,t,y):
	if y<108 or y>972: return false
	var left=1920+R
	var dt=(left-m.x-576)/approach
	var a=Vector2(left-m.x+m.vx*t,y)
	var b=Vector2(576+m.vx*(t+dt),y)
	var c=b+Vector2(m.vx*WINDUP,0)
	for part in m.field.pieces:
		if part.box.position.x>maxf(a.x,c.x)+R: break
		if part.box.end.x<b.x-R or absf(part.box.get_center().y-y)>part.box.size.y/2+R: continue
		if rock_entry(m.field,part,a,b)<=1 or rock_entry(m.field,part,b,c)<=1: return false
	return true

func spawn(m,t,wave=null):
	var extra=wave!=null
	if not extra:
		wave=waves[cursor]
		cursor+=1
	var options=[]
	if phase=="" and t>=m.safety-EPS and t-previous>=cooldown-EPS and m.target-t>=1:
		for y in wave.heights:
			if valid(m,t,y): options.append(y)
	if options.is_empty():
		m.combat.events.append([t,"skip",wave.id])
		return
	var rng=RandomNumberGenerator.new()
	rng.seed=int(seed_value)+cursor*137+(991*(1+extra_count) if extra else 0)
	var y=options[rng.randi_range(0,options.size()-1)]
	choices.append(y)
	id=wave.id
	spawned+=1
	previous=t
	origin=Vector2(1920+R,y)
	velocity=Vector2(-approach,0)
	since=t
	phase="approach"
	until=t+(origin.x-m.x-576)/approach
	m.combat.events.append([t,"spawn",id,y])


func turn(m,t):
	origin=pos(t)
	since=t
	if phase=="approach":
		phase="charge"
		velocity=Vector2.ZERO
		locked=Vector2(m.x,m.sample(t)[0])
		until=t+WINDUP
		m.combat.events.append([t,"lock",id,locked.x,locked.y])
	elif phase=="charge":
		phase="dash"
		velocity=(locked-origin).normalized()*SPEED
		var dt=(-R-origin.x)/velocity.x
		if velocity.y<0: dt=minf(dt,(-R-origin.y)/velocity.y)
		if velocity.y>0: dt=minf(dt,(1080+R-origin.y)/velocity.y)
		until=t+dt
		m.combat.events.append([t,"dash",id,velocity.x,velocity.y])
	else:
		m.combat.events.append([t,"leave",id])
		escaped+=1
		phase=""
		until=INF

func consider(at):
	if at>next_hit+EPS: return false
	if at<next_hit-EPS:
		rock_hits.clear()
		shot_hits.clear()
		ship_touch=false
	next_hit=minf(at,next_hit)
	return true

# Closest point of an axis-aligned ellipse using a monotone Lagrange multiplier.
func nearest(rel,radii):
	if (rel/radii).length_squared()<=1: return rel
	var lo=0.0
	var hi=rel.length()*maxf(radii.x,radii.y)
	var sq=radii*radii
	for j in 20:
		var mid=(lo+hi)*0.5
		if (rel*radii/(sq+Vector2.ONE*mid)).length_squared()>1: lo=mid
		else: hi=mid
	return rel*sq/(sq+Vector2.ONE*hi)

func scan(m,end):
	next_hit=INF
	rock_hits.clear()
	shot_hits.clear()
	ship_touch=false
	if phase=="": return end
	var t=m.t
	var a=pos(t)
	var b=pos(end)
	var c=m.combat
	for shot in c.active:
		var r=c.height/2
		var tail=Vector2(shot.x+(t-shot.start)*c.speed,shot.y)
		var p=Vector2(r,0)
		var q=Vector2(c.length_px-r,0)
		var d=b-a-Vector2((end-t)*c.speed,0)
		var u=0.0
		if Geometry2D.get_closest_point_to_segment(a-tail,p,q).distance_to(a-tail)>R+r:
			var scale=R+r
			u=minf(m.field.entry((a-tail)/scale,d/scale,p/scale,q/scale),m.field.entry((a-tail)/scale,d/scale,q/scale,p/scale))
		if u>1:
			# At a phase boundary a float32 root can land just past 1.
			var end_rel=a-tail+d
			if Geometry2D.get_closest_point_to_segment(end_rel,p,q).distance_to(end_rel)>R+r+0.0003: continue
			u=1.0
		var at=lerpf(t,end,u)
		if absf(shot.at-at)<EPS and shot.id!="" and not shot.red: continue
		if consider(at): shot_hits.append(shot)
	if phase=="dash":
		var start=a+Vector2(t*m.vx-m.x,0)
		var finish=b+Vector2(end*m.vx-m.x,0)
		var region=Rect2(start,Vector2.ZERO).expand(finish).grow(R)
		for part in m.field.pieces:
			if part.box.position.x>region.end.x: break
			if (part.red and not c.enabled) or c.destroyed.has(part.id) or not region.intersects(part.box,true): continue
			var u=rock_entry(m.field,part,start,finish)
			if u<=1 and consider(lerpf(t,end,u)): rock_hits.append(part)
	if phase=="dash" or phase.begins_with("depart"):
		var rel=a-Vector2(m.x,m.y)
		var delta=b-Vector2(m.x,m.sample(end)[0])-rel
		if absf(rel.x)<R+m.radius.x+absf(delta.x) and absf(rel.y)<R+m.radius.y+absf(delta.y):
			var u=0.0
			for j in 14:
				var point=rel+delta*u
				var gap=point-nearest(point,m.radius)
				var dist=gap.length()
				if dist<=R+0.0001:
					if consider(lerpf(t,end,u)):
						ship_touch=true
						ship_point=a.lerp(b,u)-gap
					break
				var rate=-gap.normalized().dot(delta)
				if rate<=0: break
				u+=(dist-R)/rate
				if u>1: break
	return minf(end,next_hit)

func reserve_extra(m,t):
	var upcoming=cursor<waves.size()
	var limit=waves[cursor].at if upcoming else m.target
	var wait=(limit-t)*reinforcements.ratio
	if wait<reinforcements.threshold: wait=0.0
	var candidate=maxf(t+wait,previous+reinforcements.interval)
	if candidate>=m.target-EPS or (upcoming and limit-candidate<reinforcements.interval-EPS):
		m.combat.events.append([t,"cancel",id,"interval"])
		return
	extra_at=candidate
	m.combat.events.append([t,"reserve",id,candidate])

func try_extra(m,t):
	extra_at=INF
	var name="X%03d"%(extra_count+1)
	if phase!="" or t-previous<reinforcements.interval-EPS or m.target-t<1:
		m.combat.events.append([t,"cancel",name,"capacity or time"])
		return
	var before=spawned
	spawn(m,t,{"id":name,"heights":reinforcements.heights,"kind":reinforcements.kind})
	if spawned>before:
		extra_count+=1
		m.combat.events.append([t,"extra",name])
	else: m.combat.events.append([t,"cancel",name,"route"])

func settle(m,t):
	var c=m.combat
	var fatal=false
	var deaths=kills+blocked
	if next_hit<=t+EPS:
		var point=pos(t)
		var impact=point
		for shot in shot_hits:
			var x=shot.x+(t-shot.start)*c.speed
			var near=Vector2(clampf(point.x,x+c.height/2,x+c.length_px-c.height/2),shot.y)
			impact=point+point.direction_to(near)*R
			c.active.erase(shot)
			c.events.append([t,"hit",shot.n,id,impact.x,impact.y])
		var wall=false
		for part in rock_hits:
			var shift=Vector2(m.x-t*m.vx,0)
			var touch=part.poly[0]+shift
			for j in part.poly.size():
				var q=Geometry2D.get_closest_point_to_segment(point-shift,part.poly[j-1],part.poly[j])+shift
				if q.distance_squared_to(point)<touch.distance_squared_to(point): touch=q
			if part.red:
				if c.enabled:
					c.destroyed[part.id]=t
					c.effects.append([t,touch])
					c.events.append([t,"break",id,part.id])
			else:
				wall=true
				if shot_hits.is_empty(): impact=touch
				c.events.append([t,"block",id,part.id])
		if wall or not shot_hits.is_empty():
			if not shot_hits.is_empty(): kills+=1
			else: blocked+=1
			impacts.append([t,impact])
			c.events.append([t,"death",id,point.x,point.y])
			phase=""
			until=INF
		elif ship_touch: fatal=true
		if not shot_hits.is_empty() or not rock_hits.is_empty(): c.resolve(t,m.field)
	if until<=t+0.000000001: turn(m,t)
	if cursor<waves.size() and waves[cursor].at<=t+0.000000001: spawn(m,t)
	if not reinforcements.is_empty():
		if kills+blocked>deaths: reserve_extra(m,t)
		if extra_at<=t+1e-9: try_extra(m,t)
	return fatal
