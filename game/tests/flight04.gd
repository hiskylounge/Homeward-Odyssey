extends SceneTree
const Planner=preload("res://modes/flight/planner.gd")
const Defaults=preload("res://data/flight.tres")
const Motion=preload("res://modes/flight/motion.gd")
func _init():
	var failures=0
	for n in range(9,13):
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/flappy%02d.json"%n))
		for fast in [false,true]:
			var paths=[]
			var crash=Motion.new(stage,Defaults.values,fast)
			crash.advance(6)
			var world=crash.contact+Vector2(crash.t*crash.vx-crash.x,0)
			var on_surface=false
			for part in crash.field.pieces:
				if part.id in crash.hit_ids and Geometry2D.get_closest_point_to_segment(world,part.poly[0],part.poly[1]).distance_to(world)<0.02:
					on_surface=true
			if crash.outcome!="floor" or not on_surface: failures+=1
			var up=Motion.new(stage,Defaults.values,fast)
			for i in 12:
				up.press()
				up.advance(0.1)
			if up.outcome!="ceiling" or absf(up.contact.y-184)>0.01: failures+=1
			var steps=0
			for part in crash.field.pieces:
				if part.box.size.x!=0: continue
				steps+=1
				var pos=part.box.get_center()
				var sweep=Motion.new(stage,Defaults.values,fast).field
				sweep.pieces=[part]
				var h=sweep.sweep(pos-Vector2(130,0),pos)
				if h.is_empty() or absf(h.point.x-pos.x)>0.05: failures+=1
			if n in [10,12] and steps==0: failures+=1
			for v in 3:
				var inputs=Planner.plan(stage,Defaults.values,fast,v)
				var m=Planner.replay(stage,Defaults.values,fast,inputs)
				print(n," ",fast," #",v," ",m.outcome," ",snappedf(m.t,0.01)," gap=",int(m.min_gap)," steps=",steps," ",m.field.issues.slice(0,2))
				if m.outcome=="success" and m.field.issues.is_empty() and not inputs in paths: paths.append(inputs)
			if paths.size()<3: failures+=1
	print("CANYON FAILURES ",failures)
	quit(failures)
