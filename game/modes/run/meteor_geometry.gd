extends RefCounted
# Earliest time along a ray against a finite segment with rounded ends.
static func circle(x:float,y:float,vx:float,vy:float,r:float) -> float:
	var c:=x*x+y*y-r*r
	if c<=0: return 0.0
	var a:=vx*vx+vy*vy
	var b:=x*vx+y*vy
	var d:=b*b-a*c
	if b>=0 or d<0 or a==0: return INF
	return c/(-b+sqrt(d))

static func edge(x:float,y:float,vx:float,vy:float,r:float,dx:float,dy:float) -> float:
	var length:=sqrt(dx*dx+dy*dy)
	if length==0: return circle(x,y,vx,vy,r)
	var u:=(x*dx+y*dy)/length
	var v:=(y*dx-x*dy)/length
	var along:=(vx*dx+vy*dy)/length
	var normal:=(vy*dx-vx*dy)/length
	if absf(v)<=r and u>=0 and u<=length: return 0.0
	if normal*v<0 and absf(v)>r:
		var t:=(signf(v)*r-v)/normal
		if u+along*t>=0 and u+along*t<=length: return t
	return minf(circle(x,y,vx,vy,r),circle(x-dx,y-dy,vx,vy,r))

static func environment(m,b:Dictionary):
	var until:float=m.clock.target/1e6-b.at
	var name:=""
	var left:float=minf(b.x,b.x+b.vx*until)-b.r
	var right:float=maxf(b.x,b.x+b.vx*until)+b.r
	for s in m.track.parts:
		if s.right<left: continue
		if s.left>right: break
		# Tiny round-off in an otherwise flat strip must not create hundreds of chords.
		var width:float=s.right-s.left
		var curved:bool=absf(s.change)*width*width*0.125>1e-8
		var count:=maxi(1,ceili(width/8)) if curved else 1
		# Once a falling ray is below the entire quadratic it can still hit
		# a cliff face, but cannot hit any of the top edges.
		if curved and b.vy<0:
			var low:float=minf(s.start,s.end)
			if s.change>0: low=minf(low,s.height(s.left-s.grade/s.change))
			var last:=minf(until,(low-b.r-b.y)/b.vy)
			if last<0 or maxf(b.x,b.x+b.vx*last)+b.r<s.left or minf(b.x,b.x+b.vx*last)-b.r>s.right:
				count=0
		var x:float=s.left
		var y:float=s.start
		for j in range(1,count+1):
			var end:float=lerpf(s.left,s.right,float(j)/count)
			var h:float=s.height(end)
			var t:=edge(b.x-x,b.y-y,b.vx,b.vy,b.r,end-x,h-y)
			if t<until:
				until=t
				name="T%02d"%(s.id+1)
			x=end
			y=h
		for wall in [[s.left,s.start],[s.right,s.end]]:
			var t:=edge(b.x-wall[0],b.y-wall[1],b.vx,b.vy,b.r,0,-100000)
			if t<until:
				until=t
				name="T%02d"%(s.id+1)
	if m.obstacles:
		for o in m.obstacles.items:
			if o.left>right: break
			if o.right<left: continue
			for j in o.points.size():
				var a:Vector2=o.points[j-1]
				var d:Vector2=o.points[j]-a
				var t:=edge(b.x-o.x-a.x,b.y-o.y-a.y,b.vx,b.vy,b.r,d.x,d.y)
				if t<until:
					until=t
					name=o.id
	b.stop=b.at+until
	b.surface=name
	if m.get("ledge_field"):
		# Only ledges change during flight. Keep the static hit on the ray so
		# prediction forks can share it even when a shield moves or vanishes.
		b.static_stop=b.stop
		b.static_surface=name
		refresh_ledges(m,b,b.at)

static func refresh_ledges(m,ray:Dictionary,now:float):
	var b:=ray.duplicate()
	b.x+=b.vx*(now-b.at)
	b.y+=b.vy*(now-b.at)
	b.at=now
	var until:float=b.static_stop-now
	var name:String=b.static_surface
	var left:=minf(b.x,b.x+b.vx*until)-float(b.r)
	var right:=maxf(b.x,b.x+b.vx*until)+float(b.r)
	for block in m.ledge_field.blocks:
		var s=block.floor
		if block.gone or not block.shield or s.right<left or s.left>right: continue
		var t=edge(b.x-s.left,b.y-s.start,b.vx,b.vy,b.r,s.right-s.left,0)
		for side in [s.left,s.right]:
			t=minf(t,edge(b.x-side,b.y-s.start,b.vx,b.vy,b.r,0,block.bottom-s.start))
		if t<until:
			until=t
			name="LEDGE_%d"%s.id
	ray.stop=now+until
	ray.surface=name

static func strike(m,b:Dictionary,dt:float,dx:float,flying:bool) -> float:
	var age:float=m.now-b.at
	var span:=minf(dt,b.stop-m.now)
	if span<=0: return INF
	var x:float=b.x-m.x+b.vx*age
	var radius:float=m.course.capsule_size.x*.5
	var r:float=b.r+radius+(1.5 if m.forecast else 0.0)
	var vx:float=b.vx-dx
	if maxf(x,x+vx*span)< -r or minf(x,x+vx*span)>r: return INF
	var y:float=b.y+b.vy*age-m.y-m.course.foot_gap-radius
	var dy:float=(m.altitude(span,dx,flying)-m.y)/span
	var hit:=edge(x,y,vx,b.vy-dy,r,0,m.course.capsule_size.y-radius*2)
	return hit if hit<=span and m.now+hit<b.stop else INF
