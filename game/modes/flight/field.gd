extends RefCounted

# Coordinates start at the initial ship centre, in world pixels.
const MASK_FILE="res://data/flight_masks.json"
var pieces=[]
var canyon=false
var destroyed={}
var lanes=[]
var issues=[]
var radius:Vector2
var first=0
var margin=INF
var closest_x=0.0
var closest_id=""
var masks={}
var total=0.0
var forks=[]
var overlaps={}
var density=[]
var bands=[]
var occupancy=[]
var groups=[]
var gaps=[]

func _init(stage,fast,vx,r):
	radius=r
	total=stage.duration*vx
	if not stage.has("kind"): return
	if stage.kind=="canyon":
		canyon=true
		preload("res://modes/flight/canyon.gd").build(self,stage["fast" if fast else "normal"],vx,stage.safety)
		return
	masks=JSON.parse_string(FileAccess.get_file_as_string(MASK_FILE))
	if stage.kind in ["free","shooting"]:
		build_free(stage["fast" if fast else "normal"],vx,stage.safety)
		return
	var previous=0.0
	for spec in stage["fast" if fast else "normal"]:
		var id=lanes.size()+1
		var x=spec[0]
		var mid=spec[1]
		var gap=spec[2]
		var w=spec[3]
		var dx=spec[4]
		var left=x-(w+absf(dx))/2
		var right=x+(w+absf(dx))/2
		if left<previous or (id==1 and left<stage.safety*vx+r.x): issues.append("%02d 진입 간격"%id)
		if gap<270 or gap>540 or mid-gap/2<0 or mid+gap/2>1080: issues.append("%02d 통로 폭"%id)
		if stage.kind=="gate" and dx!=0: issues.append("%02d 상하 정렬"%id)
		lanes.append({"x":x,"mid":mid,"gap":gap,"left":left,"right":right,"space":left-previous,"id":id})
		previous=right
		for side in [0,1]:
			var sign_y=side*2-1
			var edge=mid+sign_y*gap/2
			var cx=x+sign_y*dx/2
			var name="%02d-%s"%[id,"B" if side else "T"]
			if stage.kind=="gate":
				var box=Rect2(cx-w/2,edge if side else 0,w,1080-edge if side else edge)
				add(name,"gate",side,box,PackedVector2Array([box.position,Vector2(box.end.x,box.position.y),box.end,Vector2(box.position.x,box.end.y)]))
			else:
				var k=0
				var previous_shape=PackedVector2Array()
				while true:
					var art="M0"+str(1+(int(spec[5+side])-1+k)%4)
					var rect=masks[art].rect
					var h=w*rect[3]/rect[2]
					var box=Rect2(cx-w/2,edge if side else edge-h,w,h)
					var poly=PackedVector2Array()
					for p in masks[art].points:
						poly.append(box.position+Vector2(p[0],p[1])*w/rect[2])
					if not previous_shape.is_empty() and Geometry2D.intersect_polygons(previous_shape,poly).is_empty():
						issues.append(name+" 연결 단절")
					previous_shape=poly
					add(name+"."+str(k+1),art,side,box,poly)
					# Overlap until the stack crosses the screen edge at its centre.
					if (side and box.end.y>1080+h*0.22) or (not side and box.position.y < -h*0.22):
						if not Geometry2D.is_point_in_polygon(Vector2(cx,1080 if side else 0),poly):
							# The last rock can be outside if its predecessor already covers the edge.
							var covered=false
							for piece in pieces:
								if piece.id.begins_with(name+".") and Geometry2D.is_point_in_polygon(Vector2(cx,1080 if side else 0),piece.poly):
									covered=true
									break
							if not covered: issues.append(name+" 외부 우회")
						break
					edge+=sign_y*h*0.55
					k+=1
	pieces.sort_custom(func(a,b):return a.box.position.x<b.box.position.x)

func add(id,art,side,box,poly):
	var scaled=PackedVector2Array()
	for p in poly: scaled.append((p-box.position)/radius)
	pieces.append({"id":id,"art":art,"side":side,"box":box,"poly":poly,"scaled":scaled})

# Earliest entry of a swept unit circle into a segment capsule.
static func entry(p:Vector2,d:Vector2,a:Vector2,b:Vector2)->float:
	var edge=b-a
	var rel=p-a
	var best=2.0
	var dd=d.length_squared()
	if dd==0: return best
	var dot=rel.dot(d)
	var disc=dot*dot-dd*(rel.length_squared()-1.0)
	if disc>=0 and dot<0:
		var u=(-dot-sqrt(disc))/dd
		if u>=0 and u<=1: best=u
	var norm=edge.orthogonal().normalized()
	var dist=rel.dot(norm)
	var rate=d.dot(norm)
	if absf(rate)>0.00000001:
		var u=(signf(dist)-dist)/rate
		if u>=0 and u<=1:
			var s=(rel+d*u).dot(edge)
			if s>=0 and s<=edge.length_squared(): best=minf(best,u)
	return best

func sweep(start:Vector2,finish:Vector2):
	var slack=minf(margin,1080.0)*maxf(radius.x/radius.y,1.0)
	while first<pieces.size() and pieces[first].box.end.x<start.x-radius.x-slack: first+=1
	var best=2.0
	var hit={}
	var d=(finish-start)/radius
	for index in range(first,pieces.size()):
		var part=pieces[index]
		if destroyed.has(part.id): continue
		var box:Rect2=part.box
		if box.position.x>finish.x+radius.x+slack: break
		var nearest=finish.clamp(box.position,box.end)
		var lower=((finish-nearest)/radius).length()
		if lower>1+d.length() and (lower-1)*minf(radius.x,radius.y)>margin: continue
		var p=(start-box.position)/radius
		var poly:PackedVector2Array=part.scaled
		var local_best=2.0
		var distance=INF
		var touch=Vector2.ZERO
		for j in poly.size():
			var a=poly[j-1]
			var b=poly[j]
			var point=Geometry2D.get_closest_point_to_segment(p,a,b)
			var length=p.distance_to(point)
			distance=minf(distance,length)
			if length>1.0+d.length()+0.00001: continue
			var u=0.0 if length<=1 else entry(p,d,a,b)
			if u<local_best:
				local_best=u
				touch=Geometry2D.get_closest_point_to_segment(p+d*u,a,b)*radius+box.position
		var gap=(distance-1)*minf(radius.x,radius.y)
		if gap<margin:
			margin=maxf(0,gap)
			closest_x=start.x
			closest_id=part.id
		if local_best>1: continue
		if local_best<best-0.00001:
			best=local_best
			hit={"u":best,"point":touch,"ids":[part.id],"kind":part.art if canyon else ("gate" if part.art=="gate" else ("crack" if part.get("red",false) else "meteor"))}
		elif absf(local_best-best)<=0.00001: hit.ids.append(part.id)
	return hit


func build_free(data,vx,safe):
	forks=data.forks
	for i in data.rocks.size():
		var spec=data.rocks[i]
		var art="M0"+str(int(spec[3]))
		var src=masks[art].rect
		var h=spec[2]
		var w=h*src[2]/src[3]
		var box=Rect2(spec[0]-w/2,spec[1]-h/2,w,h)
		var poly=PackedVector2Array()
		for p in masks[art].points:
			poly.append(box.position+Vector2(p[0],p[1])*h/src[3])
		var id=spec[4] if spec.size()>4 else "M%03d"%(i+1)
		if box.position.x<safe*vx+radius.x: issues.append(id+" 안전 구간")
		if h<108 or h>432: issues.append(id+" 크기")
		add(id,art,0,box,poly)
		if spec.size()>4:
			pieces.back().red=id.begins_with("R")
			if pieces.back().red and h>162: issues.append(id+" 균열 크기")
	pieces.sort_custom(func(a,b):return a.box.position.x<b.box.position.x)
	for i in ceili(total/1920.0):
		var x=i*1920.0
		lanes.append({"id":i+1,"left":x,"right":minf(x+1920,total),"x":minf(x+960,(total+x)/2)})
		density.append(0)
		occupancy.append(0.0)
		groups.append([0,0,0])
	for part in pieces:
		var index=floori(part.box.get_center().x/1920)
		if index<density.size():
			density[index]+=1
			groups[index][0 if part.box.size.y<216 else (1 if part.box.size.y<324 else 2)]+=1

# Map-only diagnostics. Clip a vertical scan against the actual rock outlines
# and combine overlapping intervals before classifying the remaining gaps.
func analyze(vx,fast):
	if density.is_empty() or not gaps.is_empty(): return
	for i in pieces.size():
		var a=pieces[i]
		for j in range(i+1,pieces.size()):
			var b=pieces[j]
			if b.box.position.x>a.box.end.x: break
			if a.box.intersects(b.box) and not Geometry2D.intersect_polygons(a.poly,b.poly).is_empty():
				overlaps[a.id]=true
				overlaps[b.id]=true
	var run=[]
	run.resize(41)
	run.fill(0)
	var threshold=vx*(6 if fast else 8)
	for x in range(0,ceili(total),24):
		var occupied=[]
		for part in pieces:
			if part.box.position.x>x: break
			if part.box.end.x<x: continue
			var ys=[]
			var poly=part.poly
			for j in poly.size():
				var a=poly[j-1]
				var b=poly[j]
				if (a.x<=x)==(b.x<=x): continue
				ys.append(clampf(lerpf(a.y,b.y,(x-a.x)/(b.x-a.x)),0,1080))
			ys.sort()
			for k in range(1,ys.size(),2): occupied.append(Vector2(ys[k-1],ys[k]))
		occupied.sort()
		occupied.append(Vector2(1080,1080))
		var edge=0.0
		var slots=[]
		for interval in occupied:
			if interval.x>edge: slots.append(Vector2(edge,interval.x))
			edge=maxf(edge,interval.y)
		gaps.append(slots)
		var filled=1080.0
		for slot in slots: filled-=slot.y-slot.x
		var segment=floori(x/1920.0)
		occupancy[segment]+=filled/1080.0*minf(24,total-x)/(lanes[segment].right-lanes[segment].left)
		for k in run.size():
			var free=false
			var low=21.6*k
			for slot in slots:
				if slot.x<=low and slot.y>=low+216:
					free=true
					break
			run[k]=run[k]+24 if free else 0
			if run[k]>threshold and run[k]<=threshold+24: bands.append(Vector2(x,low+108))
