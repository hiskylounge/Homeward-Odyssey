extends "res://editor/planet_run.gd"
const DEFAULT={"up10":.9,"up20":.75,"down10":1.1,"down20":1.35,"angle":14.0,"length":800.0,"drop":200.0,"hold":.8,"rules":[]}
var spec={}
var hills=[]
var sliding=false
var carry=0.0
var boost_left=0.0
var flight_speed=0.0
var allow_slide=true
var active_hill=null
const Danger=preload("res://modes/run/danger.gd")
var danger

# Split quadratic strips at their extrema, then join only contiguous grades.
static func scan(field,limit,options):
	var found=[]
	var last=null
	for s in field.parts:
		if s.left>=limit: break
		var cuts=[s.left,minf(limit,s.right)]
		if s.change:
			var root=s.left-s.grade/s.change
			if root>s.left and root<cuts[1]: cuts.insert(1,root)
		for i in cuts.size()-1:
			var a=cuts[i]
			var b=cuts[i+1]
			var h=s.height(a)-s.height(b)
			if absf(h)<.000001:
				last=null
				continue
			var dir=signf(h)
			if not last or last.dir!=dir:
				last={"a":a,"b":b,"drop":0.0,"dir":dir,"angle":0.0,"rule":0}
				found.append(last)
			last.b=b
			last.drop+=absf(h)
			last.angle=maxf(last.angle,rad_to_deg(maxf(absf(s.angle(a)),absf(s.angle(b)))))
		if s.gap or s.rise: last=null
	for hill in found:
		for rule in options.rules:
			if rule.x>=hill.a and rule.x<hill.b and rule.dir==hill.dir: hill.rule=int(rule.kind)
		hill.eligible=hill.rule==1 or (hill.rule==0 and hill.b-hill.a+.0001>=options.length and hill.drop+.0001>=options.drop and hill.angle+.0001>=options.angle)
	return found

func setup(data,limit):
	finish_x=limit
	if track and track.layout.get("dangers",[]): danger=Danger.new(track.layout.dangers,limit)
	if track and track.layout.get("ledges",[]):
		ledge_field=preload("res://modes/run/ledge_field.gd").new(track.layout.ledges,course)
		var vertical=preload("res://editor/ledge_camera.gd").new()
		vertical.limit=camera.limit
		camera=vertical
	configure(data.get("planet",{"gravity":1.0,"zones":[]}))
	if ledge_field:
		ledge_field.bind(self)
		update_gravity()
	spec=data.get("grade",DEFAULT)
	hills=scan(track,limit,spec)

func slot_at(at:float) -> int:
	if ledge_field and ledge_field.zones:
		var local=ledge_field.zone(self,"0")
		if local and local.slot>=0: return local.slot
	return super.slot_at(at)

func clear_boost():
	sliding=false
	carry=0
	boost_left=0
	active_hill=null

func steer(input:int):
	if input!=direction:
		clear_boost()
		flight_speed=speed
	direction=clampi(input,-1,1)
	if direction: facing=direction

func factor(deg:float):
	var t=clampf(absf(deg)*.1,0,2)
	var mid=spec.up10 if deg>0 else spec.down10
	return lerpf(1,mid,t) if t<=1 else lerpf(mid,spec.up20 if deg>0 else spec.down20,t-1)

func begin_flight(v:float):
	if not air:
		var grade=0.0 if support else rad_to_deg(track.parts[part].angle(x))*direction
		flight_speed=absf(momentum) if momentum*direction>0 else speed*factor(grade)
		clear_boost()
	super.begin_flight(v)

func project_ground_velocity(dx:float,_s) -> float:
	return dx

func downhill():
	if active_hill and x>=active_hill.a and x<=active_hill.b: return active_hill
	clear_boost()
	for h in hills:
		if h.a>x: break
		if h.dir==direction and x<=h.b:
			active_hill=h
			break
	return active_hill

# Keep the ice response time, but steer toward a grade-dependent speed.
# Traction drops progressively uphill, including when travelling left.
const ICE_CLIMB_LOSS=0.4
func ice_velocity(dt:float) -> float:
	if air or not direction: return super.drive_velocity(dt)
	var grade=rad_to_deg(track.parts[part].angle(x))*direction
	var traction=1.0-ICE_CLIMB_LOSS*clampf(grade/20.0,0,1)
	var target=speed*direction*factor(grade)*traction
	var rate=speed/glide_seconds*(2.5 if momentum*direction<0 else 2.0)
	momentum=move_toward(momentum,target,rate*dt)
	return momentum

func icy(at:float) -> bool:
	if not support: return super.icy(at)
	var fx=ledge_field.blocks[support.id].fx
	if not fx.has("2"): return false
	glide_seconds=fx["2"].v
	return true

func spawn_on_surface():
	if not ledge_field: return
	var height=ledge_field.spawn_height(x,y)
	var top=ledge_field.floor_between(x,height,height)
	if top:
		stand_on(top)
		var s=track.parts[part]
		camera.base=y-360*zoom_out
		if x<=s.right and not ledge_field.below(s,x,y): camera.base=maxf(camera.base,s.height(x))
	update_gravity()

func drive_velocity(dt:float) -> float:
	if support:
		clear_boost()
		frozen_jump=icy(x)
		if frozen_jump: return super.drive_velocity(dt)
		momentum=direction*speed
		return momentum
	if not air: frozen_jump=icy(x)
	if frozen_jump:
		clear_boost()
		return ice_velocity(dt)
	if not direction:
		momentum=0
		return 0
	if air:
		momentum=direction*flight_speed
		return momentum
	var s=track.parts[part]
	var deg=rad_to_deg(s.angle(x))*direction
	var goal=speed*factor(deg)
	if deg>.00001:
		clear_boost()
	elif deg<-.00001:
		var h=downhill()
		var steep=minf(deg,rad_to_deg(s.angle(x+direction*goal*dt))*direction)
		if allow_slide and h and h.eligible and (h.rule==1 or steep<=-spec.angle+.00001):
			sliding=true
		if sliding and spec.hold>0:
			carry=maxf(carry,goal)
			goal=carry
			boost_left=spec.hold
	elif not s.change:
		sliding=false
		active_hill=null
		if boost_left>0:
			goal=lerpf(speed,maxf(speed,carry),boost_left/spec.hold)
			boost_left=maxf(0,boost_left-dt)
		if boost_left<=0: clear_boost()
	momentum=direction*goal
	return momentum

func move_interval(dt:float):
	if ledge_field:
		ledge_field.advance(self,dt)
		update_gravity()
	var previous=x
	var grounded=not air and not support
	super.move_interval(dt)
	if ledge_field and not fail: ledge_field.after_move(self)
	if danger: danger.advance(self,previous,dt,grounded)
	if absf(vx)<.001: clear_boost()

func fork_motion():
	var q=super.fork_motion()
	if ledge_field:
		q.ledge_field=preload("res://modes/run/ledge_field.gd").new(track.layout.ledges,q.course)
		q.ledge_field.copy_state(ledge_field)
		if support: q.support=q.ledge_field.blocks[support.id].floor
	if danger:
		q.danger=Danger.new(track.layout.dangers,finish_x)
		q.danger.copy_from(danger)
	q.spec=spec
	q.hills=hills
	q.active_hill=active_hill
	q.sliding=sliding
	q.carry=carry
	q.boost_left=boost_left
	q.flight_speed=flight_speed
	return q
