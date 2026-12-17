extends RefCounted

# Rocks are stationary in world space. Cache the next swept contact for each
# shot, then invalidate predictions only when their target disappears.
const EPS = 1e-8
var active = []
var events = []
var destroyed = {}
var effects = []
var next_at = INF
var fired = 0
var enabled = true
var height:float
var length_px:float
var speed:float
var vx:float
var ship_x:float

func _init(config, scroll, x):
	height = 10.8 * config.get("shot_height",0.9)
	length_px = height * config.get("shot_ratio",4.0)
	speed = 1920.0 * config.get("shot_speed",1.0)
	vx = scroll
	ship_x = x

# Horizontal slice through the polygon expanded by the round missile tip.
# The two offset edges and the end circles include grazing vertex contacts.
static func span(part, y:float, r:float):
	var left = INF
	var right = -INF
	var poly:PackedVector2Array = part.poly
	for i in poly.size():
		var a = poly[i-1]
		var b = poly[i]
		var dy = y - a.y
		if absf(dy) <= r:
			var width = sqrt(maxf(0,r*r-dy*dy))
			left = minf(left,a.x-width)
			right = maxf(right,a.x+width)
		if a.y == b.y: continue
		var normal = (b-a).orthogonal().normalized()*r
		for side in [-1,1]:
			var u = (dy-side*normal.y)/(b.y-a.y)
			if u < 0 or u > 1: continue
			var x = a.x+normal.x*side+(b.x-a.x)*u
			left = minf(left,x)
			right = maxf(right,x)
	return [left,right]

func predict(shot, field, now):
	var r = height*0.5
	var tip = shot.x + (now-shot.start)*speed + length_px-r
	var world = tip + now*vx-ship_x
	var end = shot.start + (1920-shot.x-length_px)/speed
	shot.at = end
	shot.id = ""
	var priority = []
	for part in field.pieces:
		var box:Rect2 = part.box
		if box.position.x > world+r+(shot.at-now)*(speed+vx)+0.001: break
		if box.end.x < world-length_px+r or destroyed.has(part.id): continue
		if shot.y < box.position.y-r or shot.y > box.end.y+r: continue
		var bounds = span(part,shot.y,r)
		if bounds[1] < world-length_px+2*r: continue
		var at = now+maxf(0,bounds[0]-world)/(speed+vx)
		if at > shot.at+EPS: continue
		var key = [int(part.red),absf(shot.y-box.get_center().y),part.id]
		if absf(at-shot.at)<=EPS and not priority.is_empty() and key>=priority: continue
		priority = key
		shot.at = at
		shot.id = part.id
		shot.red = part.red
		var center = Vector2(world+(at-now)*(speed+vx),shot.y)
		var dist = INF
		for j in part.poly.size():
			var point = Geometry2D.get_closest_point_to_segment(center,part.poly[j-1],part.poly[j])
			var d = center.distance_squared_to(point)
			if d < dist:
				dist = d
				shot.point = point
	next_at = minf(next_at,shot.at)

func fire(t, launch, field):
	fired += 1
	var shot = {"n":fired,"start":t,"x":launch.x,"y":launch.y}
	events.append([t,"fire",fired,launch.x,launch.y])
	if not enabled: return
	active.append(shot)
	predict(shot,field,t)
	if next_at <= t+EPS: resolve(t,field)

func resolve(t,field):
	next_at = INF
	var survivors = []
	for shot in active:
		if shot.at > t+EPS:
			survivors.append(shot)
			continue
		if shot.id == "":
			events.append([t,"exit",shot.n])
			continue
		var point = shot.point + Vector2(ship_x-vx*t,0)
		events.append([t,"hit",shot.n,shot.id,point.x,point.y])
		if shot.red and not destroyed.has(shot.id):
			destroyed[shot.id] = t
			effects.append([t,point])
	active = survivors
	for shot in active:
		if destroyed.has(shot.id): predict(shot,field,t)
		else: next_at = minf(next_at,shot.at)
