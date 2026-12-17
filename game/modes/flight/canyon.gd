extends RefCounted

# Each knot holds world x, ceiling y, floor y, and incoming interpolation.
# Equal X coordinates deliberately create a collidable vertical face.
static func build(field,knots,vx,safety):
	var total=field.total
	for i in ceili(total/1920.0):
		var left=i*1920.0
		var right=minf(total,left+1920)
		field.lanes.append({"id":i+1,"left":left,"right":right,"x":(left+right)/2,"gap":1080.0,"slope":0.0,"step":0.0})
	var last=knots[0]
	var points=[Vector3(last[0],last[1],last[2])]
	for i in range(1,knots.size()):
		var k=knots[i]
		var dx=k[0]-last[0]
		if dx<0:
			field.issues.append("역방향 지형")
			return
		var count=maxi(1,ceili(dx/120.0))
		for j in range(1,count+1):
			var u=float(j)/count
			var t=smoothstep(0,1,u) if k[3] else u
			points.append(Vector3(last[0]+dx*u,lerpf(last[1],k[1],t),lerpf(last[2],k[2],t)))
		last=k
		if k[0]>total+1500: break
	if points[-1].x<total+1500:
		points.append(Vector3(total+1500,points[-1].y,points[-1].z))
	if knots[1][0]<safety*vx+field.radius.x: field.issues.append("시작 평지 부족")
	for i in range(1,points.size()):
		var a=points[i-1]
		var b=points[i]
		var dx=b.x-a.x
		var width=minf(a.z-a.y,b.z-b.y)
		if dx==0: width=minf(a.z,b.z)-maxf(a.y,b.y)
		if width<324 or width>756 or b.y<=0 or b.z>=1080:
			field.issues.append("폭 확인 %d"%i)
		var height=maxf(absf(a.y-b.y),absf(a.z-b.z))
		for index in range(maxi(0,floori(a.x/1920)),mini(field.lanes.size(),floori(b.x/1920)+1)):
			var lane=field.lanes[index]
			lane.gap=minf(lane.gap,width)
			if dx==0: lane.step=maxf(lane.step,height)
			else: lane.slope=maxf(lane.slope,rad_to_deg(atan(height/dx)))
		for side in 2:
			var p=Vector2(a.x,a[side+1])
			var q=Vector2(b.x,b[side+1])
			if p==q: continue
			var wall=1080 if side else 0
			var id=("B" if side else "T")+"%03d"%i
			var shape=PackedVector2Array([p,q,Vector2(q.x,wall),Vector2(p.x,wall)])
			var box=Rect2(p,Vector2.ZERO).expand(q)
			field.add(id,"floor" if side else "ceiling",side,box,shape)
			# Only exposed edges participate. Interior seams are not obstacles.
			field.pieces[-1].scaled=PackedVector2Array([(p-box.position)/field.radius,(q-box.position)/field.radius])
