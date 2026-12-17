extends SceneTree
const Planner=preload("res://modes/flight/planner.gd")
const Defaults=preload("res://data/flight.tres")
func _init():
	var failures=0
	var field=preload("res://modes/flight/field.gd").new({"duration":60},false,480,Vector2(10,5))
	var box=Rect2(0,0,40,60)
	for id in ["a","b"]:
		field.add(id,"gate",0,box,PackedVector2Array([Vector2.ZERO,Vector2(40,0),Vector2(40,60),Vector2(0,60)]))
	var miss=field.sweep(Vector2(-20,66),Vector2(60,66))
	var pass_through=field.sweep(Vector2(-20,30),Vector2(60,30))
	var rear=field.sweep(Vector2(46,70),Vector2(46,60))
	if not miss.is_empty() or pass_through.get("ids",[]).size()!=2 or absf(pass_through.get("u",0)-0.125)>0.0001 or absf(rear.get("u",0)-0.6)>0.0001:
		printerr("Sweep failed ",miss,pass_through,rear)
		failures+=1
	for n in range(2,6):
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/flappy0%d.json"%n))
		for fast in [false,true]:
			var ok=0
			var paths=[]
			for variant in range(3):
				var begin=Time.get_ticks_msec()
				var inputs=Planner.plan(stage,Defaults.values,fast,variant)
				var m=Planner.replay(stage,Defaults.values,fast,inputs)
				print(n," ",fast," #",variant," ",m.outcome," ",snappedf(m.t,0.01)," ",m.hit_ids," gap=",int(m.min_gap)," ",Time.get_ticks_msec()-begin,"ms ",m.field.issues)
				if m.outcome=="success" and m.field.issues.is_empty() and not inputs in paths:
					paths.append(inputs)
					ok+=1
			if ok<2: failures+=1
	print("ROUTE FAILURES ",failures)
	quit(failures)
