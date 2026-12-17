extends SceneTree
const Motion = preload("res://modes/flight/motion.gd")
const Defaults = preload("res://data/flight.tres")
var stage = JSON.parse_string(FileAccess.get_file_as_string("res://data/flappy01.json"))
var failures := 0

func check(ok:bool,label:String):
	if not ok:
		printerr("FAIL ",label)
		failures += 1

func _init():
	for fast in [false,true]:
		var m = Motion.new(stage,Defaults.values,fast)
		check(m.vx == (640 if fast else 480),"speed")
		check(is_equal_approx(m.warning(108),0.175) and m.warning(216)==0 and is_equal_approx(m.warning(0),0.35),"warning")
		m.advance(3)
		check(m.y==540 and m.vy==0,"coast")
		m.advance(1.5)
		check(m.outcome=="bottom" and abs(m.y-1036.26)<0.001 and abs(m.vy-518.4)<0.001,"floor")
		m = Motion.new(stage,Defaults.values,fast)
		m.press()
		m.advance(0.46)
		check(abs(m.flame()-0.5)<0.001,"fade")
		m.advance(0.04)
		check(abs(m.y-410.4)<0.001 and m.flame()==0,"apex")
		check(is_equal_approx(m.down,1296.0) and is_equal_approx(m.limit,518.4),"unchanged descent")
		m.advance(0.45)
		check(abs(m.y-540)<0.001,"return")
		m.press()
		m.advance(0.1)
		m.press()
		check(m.flame()==1.5 and is_equal_approx(m.vy,-518.4),"repeat")
		m.advance(0.1)
		check(m.flame()==1,"timeout")
		for i in 20:
			m.press()
			m.advance(0.08)
		check(m.outcome=="top" and m.t<3,"ceiling during safety")
		m = Motion.new(stage,Defaults.values,fast)
		for frame in 3600:
			if frame%57==0: m.press()
			m.advance(1.0/60)
		check(m.outcome=="success" and m.t==60,"complete")
		print("flight ",fast," ",m.outcome," t=",m.t," min gap=",m.min_gap)
		m = Motion.new(stage,Defaults.values,fast)
		m.advance(5)
		var tie = Motion.new(stage,Defaults.values,fast)
		tie.target = m.t
		tie.advance(5)
		tie.press()
		check(tie.outcome=="success" and tie.last_press<0,"priority")
	print("FLIGHT FAILURES ",failures)
	quit(failures)
