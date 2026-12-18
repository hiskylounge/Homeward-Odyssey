extends RefCounted

const Unit=preload("res://modes/shooting/machine.gd")
const NAMES=["미사일형","수평형","타겟형"]
const COLORS=[Color("ffad62"),Color("59d9ff"),Color("ec88ff")]
const EPS=0.000001
var waves=[]
var units=[]
var cursor=0
var seed_value
var break_red=true
var spawned=0
var counts=[0,0,0]
var choices=[]
var kills=0
var escaped=0
var blocked=0
var emitted=0
var broken=0
var fatal_ids=[]
var cause=""
var ship_point=Vector2.ZERO
var peak=0
var support
var extra_count=0

class Hunter extends "res://modes/shooting/predators.gd":
	var kind=3
	var emitted=0
	var broken=0
	var missiles=[]
	var cause="predator"
	var fatal_ids=[]
	func settle(m,t):
		if not super.settle(m,t): return false
		fatal_ids=[id]
		return true

static func defaults(stage):
	return [stage.normal.waves.size(),0,0,1]

# Reserve slots for each ship's full lifetime, even if the player never
# fires. Spread spare time over the route, without front-loading the spawns.
static func schedule(stage,fast,config,vx):
	var routes=stage["fast" if fast else "normal"].waves
	var total=int(config[0]+config[1]+config[2])
	var slots=[]
	slots.resize(int(config[3]))
	slots.fill(float(stage.safety))
	var used=[0,0,0]
	var queue=[]
	var last=0.0
	for index in total:
		var kind=-1
		var score=INF
		for j in 3:
			if used[j]>=config[j]: continue
			var weight=(used[j]+0.5)/config[j]
			if weight<score:
				kind=j
				score=weight
		slots.sort()
		var t=maxf(slots[0],last+0.42)
		var approach=vx+96
		var life=(1920+2*Unit.R)/approach
		if kind==0:
			life=(1920+Unit.R-Unit.ENGAGE_X)/approach+5+(Unit.ENGAGE_X+Unit.R)/Unit.EXIT_SPEED
		slots[0]=t+life+0.02
		last=t
		var wave=routes[used[kind]%routes.size()].duplicate(true)
		used[kind]+=1
		wave.id=["S","H","T"][kind]+"%03d"%used[kind]
		wave.kind=kind
		wave.at=t
		if kind==0:
			# Additional routes in the central clear band, used when rescheduling
			# puts a template across an obstacle.
			wave.paths.append_array([[490,370,520,392,552],[414,565,433,580,455]])
			wave.heights=wave.paths.map(func(path):return path[0])
		else:
			wave.heights=[187,282,364,455,540,625,729,813,896]
		queue.append(wave)
	var extra=stage.duration-last-2.5
	if extra<0: return []
	for i in queue.size():
		queue[i].at+=extra*(i+0.4)/(queue.size()+0.5)
	return queue

func _init(stage,fast,vx):
	seed_value=int(stage.get("seed",1))
	if stage.get("enemy")=="mixed":
		var layout=stage["fast" if fast else "normal"]
		waves=layout.waves
		counts.append(0)
		if stage.has("extra"):
			support=Hunter.new(layout,vx,seed_value)
			support.reinforcements=stage.extra
	else: waves=schedule(stage,fast,stage.fleet,vx)

func boundary():
	var t=waves[cursor].at if cursor<waves.size() else INF
	if support: t=minf(t,support.extra_at)
	for u in units: t=minf(t,u.boundary())
	return t

func spawn(m,t):
	var w=waves[cursor]
	cursor+=1
	spawn_wave(m,t,w)

func spawn_wave(m,t,w):
	var data={"waves":[w],"interval":0}
	var seed_id=seed_value+cursor*997
	var u
	if w.kind==3: u=Hunter.new(data,m.vx,seed_id)
	else:
		u=Unit.new(data,m.vx,seed_id)
		u.break_red=break_red
		u.kind=int(w.kind)
		u.prefix=w.id+"-"
	u.spawn(m,t)
	if u.spawned:
		if support: support.previous=t
		units.append(u)
		spawned+=1
		counts[w.kind]+=1
		choices.append([w.id,u.choices[0]])
		var live=0
		for unit in units:
			if unit.phase!="": live+=1
		peak=maxi(peak,live)

func scan(m,end):
	var stop=end
	for u in units: stop=minf(stop,u.scan(m,end))
	return stop

func settle(m,t):
	fatal_ids.clear()
	var inactive=[]
	# Only the earliest contact consumes a player missile. Resolve ties by
	# distance from the shot axis and then by stable ship ID.
	var owners={}
	for u in units:
		if u.next_hit>t+EPS: continue
		for shot in u.shot_hits:
			var key=[absf(u.pos(t).y-shot.y),u.id]
			if not owners.has(shot.n) or key<owners[shot.n]: owners[shot.n]=key
	for u in units:
		if u.next_hit<=t+EPS and not u.shot_hits.is_empty():
			u.shot_hits=u.shot_hits.filter(func(s):return owners[s.n][1]==u.id)
		var before=[u.kills,u.escaped,u.emitted,u.broken,u.blocked]
		if u.settle(m,t):
			if fatal_ids.is_empty():
				ship_point=u.ship_point
				cause=u.cause
			fatal_ids.append_array(u.fatal_ids)
		kills+=u.kills-before[0]
		escaped+=u.escaped-before[1]
		emitted+=u.emitted-before[2]
		broken+=u.broken-before[3]
		blocked+=u.blocked-before[4]
		if support and u.kills+u.blocked>before[0]+before[4]:
			support.cursor=cursor
			support.id=u.id
			support.reserve_extra(m,t)
		if u.phase=="" and u.missiles.is_empty() and (u.impacts.is_empty() or t-u.impacts.back()[0]>0.21):
			inactive.append(u)
	for u in inactive: units.erase(u)
	if cursor<waves.size() and waves[cursor].at<=t+1e-9: spawn(m,t)
	if support and support.extra_at<=t+1e-9:
		support.extra_at=INF
		var rule=support.reinforcements
		if t-support.previous>=rule.interval-EPS and m.target-t>=1 and not units.any(func(u):return u.phase!=""):
			var name="X%03d"%(extra_count+1)
			var before=spawned
			spawn_wave(m,t,{"id":name,"kind":rule.kind,"heights":rule.heights})
			if spawned>before:
				extra_count+=1
				m.combat.events.append([t,"extra",name])
	return not fatal_ids.is_empty()
