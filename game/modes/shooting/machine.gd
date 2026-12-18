extends "res://modes/shooting/predators.gd"

# Reuse the round hull, swept player shots, seeded schedules and impact log.
const Combat=preload("res://modes/shooting/combat.gd")
const ENGAGE_X=1536.0
const EXIT_SPEED=576.0
const MOVE_SPEED=432.0
const RELOAD=0.75
const SHOT_H=14.58
const SHOT_W=43.74
const SHOT_V=960.0
var kind=0
var prefix=""
var wall_at=INF
var wall_id=""
var missiles=[]
var emitted=0
var break_red=true
var broken=0
var engaged=0.0
var course=[]
var volley=0
var flash=-INF
var shot_at=INF
var impacts_now=[]
var fatal_ids=[]
var cause=""
var launch_effect=Vector2.ZERO

# Whole authored paths, including movement between altitudes, are checked
# against the original geometry before the first visible frame.
func clear_leg(m,t,a,duration,b):
	if t>=m.target: return true
	var from=a+Vector2(t*m.vx-m.x,0)
	var finish=b+Vector2((t+duration)*m.vx-m.x,0)
	finish=from.lerp(finish,minf(1,(m.target-t)/duration))
	var rect=Rect2(from,Vector2.ZERO).expand(finish).grow(R)
	for part in m.field.pieces:
		if part.box.position.x>rect.end.x: break
		if not rect.intersects(part.box): continue
		if rock_entry(m.field,part,from,finish)<1: return false
	return true

func safe_route(m,t,path):
	if path.size()!=5: return false
	var duration=(1920+R-ENGAGE_X)/approach
	var p=Vector2(ENGAGE_X,path[0])
	if not clear_leg(m,t,Vector2(1920+R,p.y),duration,p): return false
	var clock=t+duration
	for i in 5:
		if path[i]<108 or path[i]>972: return false
		if i==4: break
		if not clear_leg(m,clock,p,WINDUP,p): return false
		clock+=WINDUP
		var q=Vector2(ENGAGE_X,path[i+1])
		var dy=absf(q.y-p.y)
		if dy>324 or (dy>0 and dy<108): return false
		var travel=dy/MOVE_SPEED
		if travel>0 and not clear_leg(m,clock,p,travel,q): return false
		if travel<RELOAD and not clear_leg(m,clock+travel,q,RELOAD-travel,q): return false
		clock+=RELOAD
		p=q
	return clear_leg(m,clock,p,(p.x+R)/EXIT_SPEED,Vector2(-R,p.y))

func spawn(m,t,wave=null):
	if wave==null:
		wave=waves[cursor]
		cursor+=1
		if wave.has("kind") or not reinforcements.is_empty():
			if phase!="":
				m.combat.events.append([t,"skip",wave.id,"capacity"])
				return
			kind=int(wave.get("kind",0))
	else:
		kind=wave.kind
	if kind!=0:
		spawn_unarmed(m,t,wave)
		return
	var options=[]
	if phase=="" and t>=m.safety-EPS and t-previous>=cooldown-EPS and m.target-t>=1:
		for path in wave.paths:
			if safe_route(m,t,path): options.append(path)
	if options.is_empty():
		m.combat.events.append([t,"skip",wave.id,"no valid route or slot"])
		return
	var rng=RandomNumberGenerator.new()
	rng.seed=int(seed_value)+cursor*137
	course=options[rng.randi_range(0,options.size()-1)]
	choices.append(course)
	id=wave.id
	spawned+=1
	previous=t
	phase="approach"
	origin=Vector2(1920+R,course[0])
	velocity=Vector2(-approach,0)
	since=t
	until=t+(origin.x-ENGAGE_X)/approach
	volley=0
	flash=-INF
	m.combat.events.append([t,"spawn",id,course])

func charging():
	return phase=="charge" or phase=="depart_charge"

func launch(m,t):
	var nozzle=pos(t)-Vector2(R,0)
	emitted+=1
	volley+=1
	var bullet={"id":prefix+"E%03d"%emitted,"x":nozzle.x,"y":nozzle.y,"start":t}
	missiles.append(bullet)
	m.combat.events.append([t,"enemy_fire",id,bullet.id,nozzle.x,nozzle.y])
	flash=t
	launch_effect=nozzle
	predict(m,bullet,t)

func turn(m,t):
	origin=pos(t)
	since=t
	if phase=="approach":
		engaged=t
		origin.x=ENGAGE_X
		velocity=Vector2.ZERO
		phase="charge"
		until=t+WINDUP
		m.combat.events.append([t,"engage",id])
	elif phase=="charge":
		launch(m,t)
		var step=course[volley]-origin.y
		velocity=Vector2(0,signf(step)*MOVE_SPEED)
		phase="move"
		until=t+absf(step)/MOVE_SPEED
		if absf(step)<324 and step!=0: return
		phase="wait"
		until=t+RELOAD
	elif phase=="move":
		origin.y=course[volley]
		velocity=Vector2.ZERO
		phase="wait"
		until=flash+RELOAD
	elif phase=="wait":
		origin.y=course[volley]
		velocity=Vector2.ZERO
		phase="charge"
		until=t+WINDUP
		if t>=engaged+5-EPS:
			velocity.x=-EXIT_SPEED
			phase="depart_charge"
			m.combat.events.append([t,"withdraw",id])
	elif phase=="depart_charge":
		launch(m,t)
		phase="depart_wait"
		until=t+RELOAD
	elif phase=="depart_wait":
		if origin.x-m.x>192+EPS:
			phase="depart_charge"
			until=t+WINDUP
		else:
			phase="depart_done"
			until=t+(origin.x+R)/EXIT_SPEED
	else:
		escaped+=1
		phase=""
		until=INF
		m.combat.events.append([t,"leave",id])

func tail(b,t):
	return Vector2(b.x-SHOT_V*(t-b.start),b.y)

func predict(m,b,t):
	var r=SHOT_H/2
	var left=tail(b,t).x-SHOT_W+r+t*m.vx-m.x
	var right=left+SHOT_W-SHOT_H
	var rate=m.vx-SHOT_V
	b.at=b.start+(b.x-SHOT_W)/SHOT_V
	b.target=""
	var priority=[]
	for part in m.field.pieces:
		if m.combat.destroyed.has(part.id): continue
		var box=part.box
		if absf(box.get_center().y-b.y)>box.size.y/2+r: continue
		if box.end.x<left-r+minf(0,rate*(b.at-t)): continue
		if box.position.x>right+r+maxf(0,rate*(b.at-t)): break
		var bounds=Combat.span(part,b.y,r)
		if bounds[0]>bounds[1]: continue
		var at=t
		if bounds[1]<left:
			if rate>=0: continue
			at+=(bounds[1]-left)/rate
		elif bounds[0]>right:
			if rate<=0: continue
			at+=(bounds[0]-right)/rate
		if at>b.at+EPS: continue
		var key=[int(part.red),absf(b.y-box.get_center().y),part.id]
		if absf(at-b.at)<=EPS and not priority.is_empty() and key>=priority: continue
		b.at=at
		b.target=part.id
		b.red=part.red
		priority=key

# Closest point between the missile centre segment and the ship ellipse.
func ship_entry(m,b,end):
	var a=tail(b,m.t)-Vector2(m.x,m.y)
	var delta=Vector2(-SHOT_V*(end-m.t),m.y-m.sample(end)[0])
	var r=SHOT_H/2
	if a.x < -m.radius.x or a.x+delta.x>m.radius.x+SHOT_W: return INF
	if absf(a.y)>r+m.radius.y+absf(delta.y): return INF
	var u=0.0
	for i in 16:
		var p=a+delta*u
		p.x=clampf(0,p.x-SHOT_W+r,p.x-r)
		var gap=p-nearest(p,m.radius)
		var distance=gap.length()
		if distance<=r+0.0001: return lerpf(m.t,end,u)
		var rate=-gap.normalized().dot(delta)
		if rate<=0: break
		u+=(distance-r)/rate
		if u>1: break
	return INF

func spawn_unarmed(m,t,wave):
	var options=[]
	var duration=(1920+2*R)/approach
	for y in wave.heights:
		if clear_leg(m,t,Vector2(1920+R,y),duration,Vector2(-R,y)): options.append(y)
	if options.is_empty():
		m.combat.events.append([t,"skip",wave.id,"blocked"])
		return
	var rng=RandomNumberGenerator.new()
	rng.seed=int(seed_value)+137+extra_count*991
	var y=options[rng.randi_range(0,options.size()-1)]
	id=wave.id
	spawned+=1
	previous=t
	choices.append(y)
	origin=Vector2(1920+R,y)
	velocity=Vector2(-approach,0)
	since=t
	until=t+duration
	if kind==2:
		# Settlement precedes the end-of-step player position update.
		locked=Vector2(m.x,m.sample(t)[0])
		velocity.y=(locked.y-origin.y)*approach/(origin.x-locked.x)
		m.combat.events.append([t,"lock",id,locked.x,locked.y])
		if velocity.y<0: until=minf(until,t+(-R-y)/velocity.y)
		if velocity.y>0: until=minf(until,t+(1080+R-y)/velocity.y)
	phase="depart_plain"
	m.combat.events.append([t,"spawn",id,y])

func scan_target_walls(m,end):
	var a=pos(m.t)+Vector2(m.t*m.vx-m.x,0)
	var b=pos(end)+Vector2(end*m.vx-m.x,0)
	var bounds=Rect2(a,Vector2.ZERO).expand(b).grow(R)
	for part in m.field.pieces:
		if part.box.position.x>bounds.end.x: break
		if not bounds.intersects(part.box) or m.combat.destroyed.has(part.id): continue
		var u=rock_entry(m.field,part,a,b)
		if u<=1 and lerpf(m.t,end,u)<wall_at:
			wall_at=lerpf(m.t,end,u)
			wall_id=part.id

func scan(m,end):
	wall_at=INF
	if kind==2 and phase!="": scan_target_walls(m,end)
	var stop=minf(wall_at,super.scan(m,end))
	impacts_now.clear()
	shot_at=INF
	for b in missiles:
		if m.combat.destroyed.has(b.target): predict(m,b,m.t)
		var at=ship_entry(m,b,stop)
		var ship=at<b.at-EPS or (at<=b.at+EPS and b.target=="")
		if not ship: at=b.at
		if at>stop+1e-9 or at>shot_at+EPS: continue
		if at<shot_at-EPS: impacts_now.clear()
		shot_at=minf(shot_at,at)
		impacts_now.append([b,ship])
	return minf(stop,shot_at)

func settle(m,t):
	var c=m.combat
	fatal_ids.clear()
	# A volley already charged fires even when the gun is hit at release.
	if next_hit<=t+EPS and not shot_hits.is_empty() and charging() and absf(until-t)<=EPS:
		launch(m,t)
	if wall_at<=t+EPS and shot_hits.is_empty():
		blocked+=1
		impacts.append([t,pos(t)])
		c.events.append([t,"block",id,wall_id])
		phase=""
		until=INF
		ship_touch=false
	if super.settle(m,t):
		cause="machine"
		fatal_ids.append(id)
	if shot_at<=t+EPS:
		for event in impacts_now:
			var b=event[0]
			if event[1]:
				if fatal_ids.is_empty():
					cause="enemy_shot"
					var center=Vector2(m.x,m.sample(t)[0])
					var point=tail(b,t)-center
					point.x=clampf(0,point.x-SHOT_W+SHOT_H/2,point.x-SHOT_H/2)
					ship_point=center+nearest(point,m.radius)
				fatal_ids.append(b.id)
				c.events.append([t,"player_hit",b.id])
				continue
			missiles.erase(b)
			c.events.append([t,"enemy_end",b.id,b.target])
			if b.target!="" and b.red and break_red and c.enabled and not c.destroyed.has(b.target):
				c.destroyed[b.target]=t
				broken+=1
				c.effects.append([t,tail(b,t)-Vector2(SHOT_W,0)])
				c.resolve(t,m.field)
	return not fatal_ids.is_empty()
