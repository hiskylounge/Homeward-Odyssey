extends RefCounted
## world altitude at screen y=972. Camera X follows the player exactly.
var base := 0.0
var limit := 2.5
var locked := -1
var floor_y := 0.0
var aim := 0.0
var zoom_target := 1.4
var base_velocity := 0.0
var zoom_velocity := 0.0

func update(m,dt:float):
	var track = m.track
	var k:int = track.index(m.x)
	var s = track.parts[k]
	var inside:bool = m.x>s.right and s.gap>0
	if locked>=0:
		if not m.air or locked!=k or m.y>=floor_y+m.course.unlock_height:
			locked=-1
			m.mark("unlock")
		else:
			return
	if inside and m.y<minf(s.end,s.end+s.rise):
		floor_y=minf(s.end,s.end+s.rise)
		locked=k
		m.mark("lock")
		return
	var anchor:float = s.height(m.x)
	if inside:
		anchor = minf(s.end,s.end+s.rise)
	var low := anchor
	var high := anchor
	var near_low := anchor
	var reach:float = maxf(m.speed,m.vx)*m.course.ahead_seconds
	var far := 0.0
	for i in range(k,track.parts.size()):
		var part = track.parts[i]
		if part.left > m.x+reach:
			break
		var last:float = minf(part.right,m.x+reach)
		# Only steer vertically toward a descent close enough to matter.
		var weight := 1.0-smoothstep(.45,1.2,(part.left-m.x)/m.speed)
		near_low=minf(near_low,lerpf(anchor,minf(part.height(maxf(m.x,part.left)),part.height(last)),weight))
		low = minf(low,minf(part.height(maxf(m.x,part.left)),part.height(last)))
		high = maxf(high,maxf(part.height(maxf(m.x,part.left)),part.height(last)))
		if part.gap>0 and part.right<m.x+reach:
			far=maxf(far,part.right+part.gap-m.x+m.speed*.5)
	var ratio:float = maxf(m.vx/m.speed,1.0+m.extra)
	if m.get("sliding")!=null: ratio=1.0
	var z:float = m.course.base_view*(1.0+.35*clampf((ratio-1.1)/.4,0,1))
	var top:float = maxf(high+m.course.avatar_height,m.y+m.course.avatar_height)
	zoom_target = minf(limit,maxf(z,maxf((top-low)/918.0,far/1344.0)))
	var returning:bool = zoom_target<m.zoom_out
	var duration := clampf(absf(zoom_target-m.zoom_out)*.5,.2,.8)*(1.5 if returning else 1.0)
	var w := 6.0/duration
	zoom_velocity += (w*w*(zoom_target-m.zoom_out)-2*w*zoom_velocity)*dt
	m.zoom_out = clampf(m.zoom_out+zoom_velocity*dt,m.course.base_view,limit)
	var bottom:float = near_low+54*m.zoom_out
	var ceiling:float = top-864*m.zoom_out
	aim = maxf(ceiling,minf(anchor,bottom))
	# A moving hill needs continuous tracking. A dead band repeatedly stalls
	# then releases the camera. Integrate a critically damped spring exactly.
	w = 16.0
	var offset := base-aim
	var decay := exp(-w*dt)
	var impulse := (base_velocity+w*offset)*dt
	base = aim+(offset+impulse)*decay
	base_velocity = (base_velocity-w*impulse)*decay
	if not inside:
		base=maxf(base,m.y+m.course.avatar_height-864*m.zoom_out)
