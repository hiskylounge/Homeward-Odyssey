extends "res://modes/run/framing.gd"

var apex_y := 0.0
var following_passage=false

# Keep room below the boots on tall stacks. Use the normal slope camera
# near the ground, including its cliff lock when there is no lower floor.
func update(m,dt:float):
	if not m.air or m.vy>=0: apex_y=m.y
	var s=m.track.parts[m.part]
	var inside=m.ledge_field.below(s,m.x,m.y)
	var hole=m.x>s.right or inside
	var ground=minf(s.end,s.end+s.rise) if hole else s.height(m.x)
	var below=hole and m.ledge_field.floor_between(m.x,m.y,-INF)!=null
	var near_ground=maxf(m.y,m.origin_y)<=ground+360*m.zoom_out
	# Keep the lower route framed while jumping, even across a missing deck.
	# Freeze the last safe altitude on a fall so the death line cannot recede.
	if inside and m.air and not below and m.vy<0 and m.y<m.ledge_field.tunnel(m.x).y:
		return
	if inside: following_passage=true
	if not inside and not m.support and not below and (not m.air or near_ground or m.y<=ground):
		var previous=base
		super.update(m,dt)
		if following_passage:
			var target=aim if locked<0 else base
			base=clampf(lerpf(previous,target,1-exp(-10*dt)),m.y+m.course.avatar_height-800*m.zoom_out,m.y+20*m.zoom_out)
			if absf(target-base)<1 or locked>=0: following_passage=false
		return
	locked=-1
	zoom_velocity=0
	zoom_target=m.course.base_view
	m.zoom_out=lerpf(m.zoom_out,zoom_target,1-exp(-6*dt))
	var focus=m.y
	if m.air:
		# Hold the jump framing through the apex. Leading with fall speed
		# immediately can move the camera down faster than the player.
		var top=maxf(apex_y,m.y)
		focus=minf(m.y,maxf(top-180*m.zoom_out,m.origin_y))
		var drop=(top-m.y)/m.zoom_out
		focus+=minf(0,m.vy)*0.16*smoothstep(180,480,drop)
	aim=focus-360*m.zoom_out
	if not hole and not following_passage: aim=maxf(ground,aim)
	if not inside and not m.air: following_passage=false
	var weight=1-exp(-10*dt)
	var next=lerpf(base,aim,weight)
	if m.air and m.vy<0:
		next=maxf(next,base+m.vy*dt)
	base=next
	base=clampf(base,m.y+m.course.avatar_height-800*m.zoom_out,m.y+20*m.zoom_out)
	base_velocity=0
