extends "res://modes/run/simulation.gd"
## Studio-only traversal. Inherit jump impulses, fall limits, hazards and camera.
var direction := 0

func steer(input:int):
	direction=clampi(input,-1,1)
	if direction: facing=direction
	vx=direction*speed

func fork_motion():
	var clone=super.fork_motion()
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
	var at:=clampf(x+dx*dt,0,finish_x)
	var radius:=course.capsule_size.x*.5
	# index() assigns open gaps to the strip on their left. Check both
	# lips on retreat, including a return to the takeoff side in midair.
	if dx>0 and part+1<track.parts.size():
		var next:=track.parts[part+1]
		if (s.rise>0 or s.gap>0) and y<next.start-0.00001 and x<next.left:
			at=minf(at,maxf(x,next.left-radius))
	elif dx<0:
		if x>s.right and y<s.end-0.00001:
			at=maxf(at,minf(x,s.right+radius))
		elif part>0:
			var prev:=track.parts[part-1]
			if (prev.rise<0 or prev.gap>0) and y<prev.end-0.00001:
				at=maxf(at,minf(x,prev.right+radius))
	vx=(at-x)/dt
	if wall_hit(dt,vx,air): return
	x=at
	now+=dt
	var old:=part
	part=track.index(x)
	s=track.parts[part]
	var hole:=x>s.right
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
		fail="CLIFF_FALL"
