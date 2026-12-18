extends RefCounted

const STEP := 1.0/240.0
const EPS := 1e-9
var t := 0.0
var y:float
var initial_y:float
var vy := 0.0
var vx:float
var x:float
var size:Vector2
var radius:Vector2
var target:float
var safety:float
var warning_distance:float
var opacity:float
var apex:float
var impulse:float
var gravity:float
var down:float
var limit:float
var outcome := ""
var contact := Vector2.ZERO
var launch := Vector2.ZERO
var origin_y:float
var last_press := -100.0
var boost_until := -100.0
var field
var combat
var hunt
var machine=false
var hit_ids=[]
var min_gap := INF

func _init(stage:Dictionary,c:Dictionary,fast:bool):
	x = stage.start[0]
	y = stage.start[1]
	initial_y = y
	target = stage.duration
	safety = stage.safety
	vx = 1920.0/c["fast" if fast else "normal"]
	size = Vector2(1996.0/1186.0,1)*10.8*c.height
	radius = size*Vector2(c.width_hit,c.height_hit)/200.0
	warning_distance = 10.8*c.warning
	opacity = c.opacity/100.0
	apex = c.apex
	impulse = 21.6*c.rise/apex
	gravity = impulse/apex
	var fall_impulse := 21.6*float(c.get("fall_rise",c.rise))/apex
	down = fall_impulse/apex*c.gravity
	limit = fall_impulse*c.terminal
	field = preload("res://modes/flight/field.gd").new(stage,fast,vx,radius)
	if stage.get("kind")=="shooting":
		combat = preload("res://modes/shooting/combat.gd").new(c,vx,x)
		field.destroyed = combat.destroyed
		var layout=stage["fast" if fast else "normal"]
		var mixed=stage.get("enemy")=="mixed"
		machine=mixed or stage.get("enemy")=="machine"
		if mixed or (machine and stage.has("fleet")):
			hunt=preload("res://modes/shooting/fleet.gd").new(stage,fast,vx)
			hunt.break_red=c.get("enemy_break",1)>0
		elif machine:
			hunt=preload("res://modes/shooting/machine.gd").new(layout,vx,stage.get("seed",1))
			hunt.break_red=c.get("enemy_break",1)>0
		elif layout.has("waves"):
			hunt=preload("res://modes/shooting/predators.gd").new(layout,vx,stage.get("seed",1))
		if stage.has("extra") and not mixed and not stage.has("fleet"):
			hunt.reinforcements=stage.extra
			hunt.cooldown=stage.extra.interval
	min_gap = minf(y,1080-y)-radius.y

func warning(d:float)->float:
	return opacity*clampf(1-d/warning_distance,0,1)

func press():
	if outcome != "": return
	launch = Vector2(x+size.x/2,y)
	if combat: combat.fire(t,launch,field)
	boost_until = t+0.1 if vy < -EPS else t
	origin_y = y
	last_press = t
	vy = -impulse

func flame()->float:
	if vy >= -EPS: return 0.0
	return (1.5 if t+EPS < boost_until else 1.0)*minf(1.0,-vy/gravity/0.08)

# Exact displacement from the most recent impulse, with a terminal-speed segment.
func sample(at:float)->PackedFloat64Array:
	var age := at-last_press
	var anchor := initial_y
	if last_press < 0:
		age = maxf(0,at-safety)
	else:
		anchor = origin_y
		if age < apex:
			return PackedFloat64Array([anchor+age*(0.5*gravity*age-impulse),gravity*age-impulse])
		anchor -= 0.5*impulse*apex
		age -= apex
	var fall := minf(age,limit/down)
	return PackedFloat64Array([anchor+0.5*down*fall*fall+limit*(age-fall),down*fall])

func advance(dt:float):
	if outcome != "": return
	var end := minf(target,t+dt)
	# Vector2 world positions are float32. Allow one rounding unit when a
	# projectile splits a sweep at the same instant as a ship contact.
	var contact_eps := maxf(EPS,end*1.2e-7) if combat else EPS
	while t < end-EPS:
		var stop := minf(end,t+STEP)
		var peak := last_press+apex
		if t+EPS < peak: stop = minf(stop,peak)
		if combat: stop = minf(stop,combat.next_at)
		if hunt: stop=hunt.scan(self,minf(stop,hunt.boundary()))
		var p := sample(stop)
		var collision={}
		var when=INF
		if not field.pieces.is_empty():
			collision=field.sweep(Vector2(t*vx,y),Vector2(stop*vx,p[0]))
			min_gap=minf(min_gap,field.margin)
			if not collision.is_empty(): when=t+(stop-t)*collision.u
		var top := p[0] <= radius.y
		if top or p[0] >= 1080-radius.y:
			# Each interval is monotone. Locate first contact even between frames.
			var lo := t
			var hi := stop
			for j in 28:
				var mid := (lo+hi)*0.5
				var sy := sample(mid)[0]
				if sy <= radius.y or sy >= 1080-radius.y: hi = mid
				else: lo = mid
			if hi < target-EPS and hi <= when+EPS:
				if combat and absf(hi-combat.next_at)<=EPS:
					combat.resolve(hi,field)
					if not collision.is_empty():
						collision.ids=collision.ids.filter(func(id):return not field.destroyed.has(id))
				t = hi
				y = radius.y if top else 1080-radius.y
				vy = sample(hi)[1]
				contact = Vector2(x,0 if top else 1080)
				outcome = "top" if top else "bottom"
				hit_ids=[outcome]
				if absf(hi-when)<=EPS: hit_ids.append_array(collision.ids)
				min_gap = 0
				return
		var attack_hit=false
		if hunt and stop<=when+contact_eps and stop<target-EPS:
			attack_hit=hunt.settle(self,stop)
		if combat and combat.next_at <= stop+EPS and combat.next_at <= when+contact_eps and stop < target-EPS:
			combat.resolve(stop,field)
		if combat and not collision.is_empty() and collision.ids.any(func(key):return field.destroyed.has(key)):
			collision=field.sweep(Vector2(t*vx,y),Vector2(stop*vx,p[0]))
			when=INF if collision.is_empty() else t+(stop-t)*collision.u
		if attack_hit:
			if collision.is_empty():
				when=stop
				collision={"kind":hunt.cause if machine else "predator","point":hunt.ship_point+Vector2(stop*vx-x,0),"ids":[]}
			if machine: collision.ids.append_array(hunt.fatal_ids)
			else: collision.ids.append(hunt.id)
		if when<target-contact_eps:
			t=when
			var actual=sample(t)
			y=actual[0]
			vy=actual[1]
			contact=collision.point+Vector2(x-t*vx,0)
			hit_ids=collision.ids
			outcome=collision.kind
			min_gap=0
			return
		t = stop
		y = p[0]
		vy = p[1]
		min_gap = minf(min_gap,minf(y,1080-y)-radius.y)
	if t >= target-EPS:
		t = target
		outcome = "success"
