extends SceneTree
const Planner=preload("res://modes/flight/planner.gd")
const Defaults=preload("res://data/flight.tres")
const Motion=preload("res://modes/flight/motion.gd")
func _init():
	var failures=0
	for n in [6,7,8]:
		var stage=JSON.parse_string(FileAccess.get_file_as_string("res://data/flappy0%d.json"%n))
		for fast in [false,true]:
			# A fixed-height path straight through the first fork must hit its meteor.
			var impact=Motion.new(stage,Defaults.values,fast)
			var fork0=impact.field.forks[0]
			impact.initial_y=fork0[1]
			impact.y=fork0[1]
			impact.safety=7
			impact.advance(6)
			if impact.outcome!="meteor" or impact.hit_ids.is_empty() or impact.t<=3:
				printerr("Missing meteor collision ",n,fast)
				failures+=1
			for variant in 3:
				var begin=Time.get_ticks_msec()
				var inputs=Planner.plan(stage,Defaults.values,fast,variant)
				var m=Motion.new(stage,Defaults.values,fast)
				# Recheck every route with a full-size ellipse, independent of the 90% hit setting.
				var outer=Defaults.values.duplicate()
				outer.width_hit=100
				outer.height_hit=100
				var full=Planner.replay(stage,outer,fast,inputs)
				if full.outcome!="success":
					printerr("Outer hull failed ",n,fast,variant)
					failures+=1
				var cursor=0
				var fork=0
				var wrong=0
				for tick in int(stage.duration*60):
					if cursor<inputs.size() and tick==inputs[cursor]:
						m.press()
						cursor+=1
					m.advance(1.0/60)
					if fork<m.field.forks.size() and m.t*m.vx>=m.field.forks[fork][0]:
						var top=variant==0 or (variant==2 and fork%2==0)
						if (m.y<m.field.forks[fork][1])!=top: wrong+=1
						fork+=1
					if m.outcome!="": break
				var ok=m.outcome=="success" and m.field.issues.is_empty() and not wrong and fork==m.field.forks.size()
				if not ok: failures+=1
				print(n," ",fast," #",variant," ",m.outcome," ",snappedf(m.t,0.01)," ",m.hit_ids," forks=",fork," wrong=",wrong," gap=",int(m.min_gap)," ",Time.get_ticks_msec()-begin,"ms ",m.field.issues)
				if variant==0:
					m.field.analyze(m.vx,fast)
					for value in m.field.occupancy:
						if value<0 or value>1: failures+=1
					print("density ",m.field.density," overlaps ",m.field.overlaps.size()," bands ",m.field.bands.size())
	print("FREE FAILURES ",failures)
	quit(failures)
