extends "res://modes/run/simulation.gd"
## Studio-only traversal. Inherit jump impulses, fall limits, hazards and camera.
var direction := 0
var ledge_field
var support
var ceiling_hits:=0

func altitude(t:float,dx:float,flying:bool) -> float:
	if support and not flying: return y
	return super.altitude(t,dx,flying)

func begin_flight(v:float):
	support=null
	super.begin_flight(v)

func stand_on(top):
	support=top
	y=top.start
	angle=0
	vy=0

func resolve_ledge(s,hole):
	var base=-INF if hole else s.height(x)
	if not air:
		if not support: return false
		if base>=y:
			if base==y and ledge_field.tunnel(x) and ledge_field.overlaps(x,support): return true
			support=null
			y=base
			angle=s.angle(x)
			vy=vx*tan(angle)
			return true
		var next=ledge_field.floor_between(x,y,y)
		if next: stand_on(next)
		else:
			coyote_end=now+course.coyote_seconds
			begin_flight(0)
			mark("fall")
		return true
	var target=height_after(now-flight_start)
	if target>y:
		var stop=minf(ledge_field.ceiling(x,y),ledge_field.roof(s,x,y))
		if target<stop: return false
		ceiling_hits+=1
		y=stop
		peak=maxf(peak,y-origin_y)
		# Restart only the ballistic arc. Keep the jump count and takeoff point.
		begin_flight(0)
		return true
	var top=ledge_field.floor_between(x,y,maxf(target,base))
	if not top: return false
	var horizontal=vx
	support=top
	land(top)
	vx=horizontal
	return true

func steer(input:int):
	direction=clampi(input,-1,1)
	if direction: facing=direction
	vx=direction*speed

func fork_motion():
	var clone=super.fork_motion()
	clone.ledge_field=ledge_field
	clone.support=support
	clone.finish_x=finish_x
	clone.steer(direction)
	return clone

# Bidirectional faces are handled below, before the shared hazard sweep.
func wall_time(_dt:float,_dx:float,_flying:bool) -> float:
	return INF

func wind_velocity() -> float:
	return 0.0

func drive_velocity(_dt:float) -> float:
	return speed*direction

func project_ground_velocity(dx:float,s) -> float:
	return dx*cos(s.angle(x))

func move_interval(dt:float):
	var s:=track.parts[part]
	var dx:=drive_velocity(dt)+wind_velocity()*(1.0 if air else (0.2 if direction else 0.0))
	if not air: dx=project_ground_velocity(dx,s)
	if ledge_field: dx+=ledge_field.transport
	var at:=clampf(x+dx*dt,0,finish_x)
	var radius:=course.capsule_size.x*.5
	# index() assigns open gaps to the strip on their left. Check both
	# lips on retreat, including a return to the takeoff side in midair.
	if dx>0 and part+1<track.parts.size():
		var next:=track.parts[part+1]
		if (s.rise>0 or s.gap>0) and y<next.start-0.00001 and x<next.left and not (ledge_field and ledge_field.open_face(next.left,next.start,y)):
			at=minf(at,maxf(x,next.left-radius))
	elif dx<0:
		if x>s.right and y<s.end-0.00001 and not (ledge_field and ledge_field.open_face(s.right,s.end,y)):
			at=maxf(at,minf(x,s.right+radius))
		elif part>0:
			var prev:=track.parts[part-1]
			if (prev.rise<0 or prev.gap>0) and y<prev.end-0.00001 and not (ledge_field and ledge_field.open_face(prev.right,prev.end,y)):
				at=maxf(at,minf(x,prev.right+radius))
	if ledge_field:
		at=ledge_field.horizontal(x,y,at)
		at=ledge_field.passage_limit(self,at)
		# Prevent a rising slope from pressing the player into a low ceiling.
		if not air and not support:
			var next_strip=track.parts[track.index(at)]
			if next_strip.height(at)>ledge_field.ceiling(at,y)+0.00001: at=x
	vx=(at-x)/dt
	if wall_hit(dt,vx,air): return
	var lower=ledge_field and (air or support) and (x>s.right or ledge_field.below(s,x,y) or (support and ledge_field.tunnel(x)))
	x=at
	now+=dt
	var old:=part
	part=track.index(x)
	s=track.parts[part]
	var hole:=x>s.right
	if lower and ledge_field.below(s,x,y): hole=true
	if ledge_field and not air and not support and not hole and ledge_field.tunnel(x) and s.height(x)<=y:
		var deck=ledge_field.floor_between(x,y,s.height(x))
		if deck and ledge_field.blocks[deck.id].row.get("underpass",false):
			stand_on(deck)
			return
	if ledge_field and resolve_ledge(s,hole): return
	if not air:
		var drop:=part!=old and track.parts[mini(old,part)].rise*dx<0
		if hole or drop:
			coyote_end=now+course.coyote_seconds
			begin_flight(0)
			mark("fall")
		else:
			y=s.height(x)
			angle=s.angle(x)
			vy=vx*tan(angle)
		return
	y=height_after(now-flight_start)
	vy=maxf(-course.launch_speed()*course.fall_ratio,initial_v-course.gravity()*(now-flight_start))
	peak=maxf(peak,y-origin_y)
	if not hole and y<=s.height(x)+1e-8:
		var horizontal:=vx
		land(s)
		vx=horizontal
	elif hole and y<camera.base-108*zoom_out-course.avatar_height and y<minf(s.end,s.end+s.rise):
		if ledge_field and ledge_field.floor_between(x,y,-INF): return
		fail="CLIFF_FALL"
