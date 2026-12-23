extends RefCounted
# Convex footprints use local world coordinates so distant sections retain precision.
var items:Array[Dictionary]=[]
var radius:float
var first:=0
var contact:={}
var groups:Dictionary={}

func _init(track,course,preview:=false):
	radius=course.capsule_size.x*.5
	if preview: return
	for g in track.layout.groups:
		groups[g.id]=g.kind
	for raw in track.layout.items:
		var x:=float(raw.x)
		var s=track.parts[track.index(x)]
		var a:float=s.angle(x)
		var vertices:=PackedVector2Array()
		var cloud:=PackedVector2Array()
		var bounds:=Rect2()
		for p in track.shapes[raw.type]:
			var q:=Vector2(p[0],p[1]).rotated(a)
			vertices.append(q)
			bounds=bounds.expand(q)
			# Minkowski sum with the reflected vertical capsule spine.
			cloud.append(q-Vector2(0,course.foot_gap+radius))
			cloud.append(q-Vector2(0,course.foot_gap+course.capsule_size.y-radius))
		var hull:=Geometry2D.convex_hull(cloud)
		items.append({"id":raw.id,"group":raw.group,"type":raw.type,"kind":groups[raw.group],
			"x":x,"y":s.height(x),"angle":a,"points":vertices,"hull":hull,
			"left":x+bounds.position.x,"right":x+bounds.end.x,
			"top":s.height(x)+bounds.end.y,"bottom":s.height(x)+bounds.position.y})
	items.sort_custom(func(a,b):return a.left<b.left)

func distance(m,o:Dictionary,dx:float,t:float,flying:bool) -> float:
	# Keep the moving coordinates in double precision up to the clock boundary.
	var x:float=m.x-o.x+dx*t
	var y:float=m.altitude(t,dx,flying)-o.y
	var h:PackedVector2Array=o.hull
	var best:=INF
	var positive:=false
	var negative:=false
	for i in h.size()-1:
		var ax:=x-h[i].x
		var ay:=y-h[i].y
		var ex:=h[i+1].x-h[i].x
		var ey:=h[i+1].y-h[i].y
		var length2:=ex*ex+ey*ey
		if length2==0: continue
		var cross:=ax*ey-ay*ex
		if cross>0: positive=true
		if cross<0: negative=true
		var f:=clampf((ax*ex+ay*ey)/length2,0,1)
		ax-=ex*f
		ay-=ey*f
		best=minf(best,ax*ax+ay*ay)
	return sqrt(best)-radius if positive and negative else -radius

# Search the actual motion curve in each <=1/240s interval. The endpoint
# bound rejects distant objects even if they overlap the horizontal sweep.
func entry(m,o:Dictionary,dx:float,dt:float,flying:bool) -> float:
	var d:=distance(m,o,dx,0,flying)
	if d<=0: return 0
	var reach:=Vector2(dx,maxf(absf(m.vy),absf(dx))+m.course.gravity()*dt).length()*dt
	if d>reach+.05: return INF
	var hi:=dt
	if distance(m,o,dx,hi,flying)>0:
		var a:=0.0
		var b:=dt
		for i in 24:
			var u:=lerpf(a,b,1.0/3)
			var v:=lerpf(a,b,2.0/3)
			if distance(m,o,dx,u,flying)<distance(m,o,dx,v,flying): b=v
			else: a=u
		hi=(a+b)*.5
		if distance(m,o,dx,hi,flying)>0: return INF
	var lo:=0.0
	for i in 26:
		var mid:=(lo+hi)*.5
		if distance(m,o,dx,mid,flying)<=0: hi=mid
		else: lo=mid
	return hi

func sweep(m,dt:float,dx:float,flying:bool) -> bool:
	var low:float=m.x+minf(0,dt*dx)
	var high:float=m.x+maxf(0,dt*dx)
	if dx<0: first=0
	while first<items.size() and items[first].right+radius<low: first+=1
	var earliest:=INF
	var hits:={}
	var ids:=[]
	for i in range(first,items.size()):
		var o:=items[i]
		if o.left-radius>high: break
		if o.right+radius<low: continue
		if m.forecast:
			# Conservative bounds for proposal checks only. The live path
			# always resolves the true polygon and the exact contact time.
			if minf(m.y,m.altitude(dt,dx,flying))+m.course.foot_gap>o.top+1: continue
			if not flying or dt>.02:
				m.fail="OBSTACLE"
				return true
		var hit:=entry(m,o,dx,dt,flying)
		if not is_finite(hit): continue
		earliest=minf(hit,earliest)
		hits[o.id]=[hit,o]
	if hits.is_empty(): return false
	var end_y:float=m.altitude(earliest,dx,flying)
	var points:=[]
	for id in hits:
		if hits[id][0]>earliest+.000001: continue
		ids.append(id)
		var o:Dictionary=hits[id][1]
		var foot:=Vector2(m.x+dx*earliest-o.x,end_y-o.y)
		var lower:=foot+Vector2(0,radius+m.course.foot_gap)
		var upper:=foot+Vector2(0,m.course.capsule_size.y-radius+m.course.foot_gap)
		var best:=INF
		var point:=Vector2.ZERO
		for j in o.points.size():
			var pair:=Geometry2D.get_closest_points_between_segments(lower,upper,o.points[j-1],o.points[j])
			var sep:=pair[0].distance_squared_to(pair[1])
			if sep<best:
				best=sep
				point=pair[1]
		points.append({"id":id,"x":o.x+point.x,"y":o.y+point.y})
	ids.sort()
	contact={"ids":ids,"points":points,"start_x":m.x,"start_y":m.y,"start_us":m.now*1e6,
		"hit_us":(m.now+earliest)*1e6,"end_x":m.x+dx*earliest,"end_y":end_y}
	m.x+=dx*earliest
	m.y=end_y
	m.now+=earliest
	m.fail="OBSTACLE"
	return true


func export_layout(m,section:int) -> String:
	var dir:String="user://RUN/"+m.clock.stage_id+"_layout/"
	if DirAccess.make_dir_recursive_absolute(dir)!=OK: return ""
	var span:float=m.speed*5
	var rows:=[]
	for o in items:
		if section>=0 and (o.x<section*span or o.x>=(section+1)*span): continue
		var polygon:=[]
		for p in o.points: polygon.append([p.x,p.y])
		var row:Dictionary={"stage":m.clock.stage_id,"id":o.id,"group":o.group,"kind":o.kind,
			"type":o.type,"x":o.x,"height":o.y,"degrees":rad_to_deg(o.angle),"rotated_offsets":polygon}
		var f:=FileAccess.open(dir+o.id+".json",FileAccess.WRITE)
		if not f: return ""
		f.store_string(JSON.stringify(row,"  "))
		f.close()
		rows.append(row)
	var file:=FileAccess.open(dir+("all" if section<0 else "sec_%02d"%(section+1))+".json",FileAccess.WRITE)
	if not file: return ""
	file.store_string(JSON.stringify({"objects":rows,"strips":m.track.layout.strips,"types":m.track.shapes,"speed":m.speed},"  "))
	file.close()
	return dir

func paint(c,m,inspect:bool):
	var last:=""
	for o in items:
		if o.right<m.x-650*m.zoom_out: continue
		if o.left>m.x+1420*m.zoom_out: break
		var pts:=PackedVector2Array()
		for p in o.points: pts.append(c.world(o.x+p.x,o.y+p.y))
		var hit:bool=o.id in contact.get("ids",[])
		var accent:=Color("ff4c62") if hit else Color("ffb15e")
		c.draw_colored_polygon(pts,Color("b02a50") if hit else Color("723344"))
		var center:Vector2=c.world(o.x,o.y)+Vector2.UP*13/m.zoom_out
		for i in pts.size()-1:
			c.draw_colored_polygon(PackedVector2Array([pts[i],pts[i+1],center]),[Color("dd6243"),Color("ff9562"),Color("ab4050"),Color("682e48")][mini(i,3)])
		pts.append(pts[0])
		c.draw_polyline(pts,Color("331d37"),5,true)
		c.draw_polyline(pts,Color("64ffe0") if inspect and not hit else accent,2,true)
		if inspect:
			var pos:Vector2=c.world(o.x,o.top)
			c.caption(pos.x-19,pos.y-12,o.id,17,accent)
			if last!=o.group:
				c.caption(pos.x-20,pos.y-41,o.group+"  "+str({"single":"단독","choice":"선택","pair":"개별","chain":"연속"}[o.kind]),19,Color.WHITE)
		last=o.group
	if inspect and not contact.is_empty():
		var start:Vector2=c.world(contact.start_x,contact.start_y)
		var end:Vector2=c.world(contact.end_x,contact.end_y)
		c.draw_line(start,end,Color.YELLOW,4)
		c.draw_circle(end,5,Color.YELLOW)
		for p in contact.points:
			var at:Vector2=c.world(p.x,p.y)
			c.draw_arc(at,14,0,TAU,32,Color.YELLOW,3,true)
			c.draw_line(at+Vector2(12,-9),at+Vector2(120,-154),Color.YELLOW,2)
			c.caption(at.x+125,at.y-153,"HIT   "+p.id,23,Color.YELLOW)
