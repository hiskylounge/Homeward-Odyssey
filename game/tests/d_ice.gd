extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for kind in 3:
		for brake in [0,-1]:
			var m=Route.create(1,1001,2,2)
			m.surface=kind
			m.steer(1)
			while m.x<12400: m.step()
			var start=m.x
			m.steer(brake)
			while m.vx>0 or m.x==start:
				m.step()
				if m.vx<=0: break
			print(kind," brake ",brake," distance ",m.x-start)
			if absf(m.x-start-(0 if kind==0 else (360 if brake==0 else 144)))>12: errors+=1
		var run=Route.create(1)
		run.surface=kind
		var actions=MOVES.duplicate(true)
		var again=-1
		for i in 5100:
			if run.clock.result: break
			if actions and run.x>=actions[0][0] and not run.air:
				var a=actions.pop_front()
				run.press()
				if a.size()>1: again=i+a[2]
			if i==again: run.press()
			run.steer(1)
			run.step()
		print(kind," finish ",run.x," ",run.fail)
		if not run.clock.result.get("success",false): errors+=1
	print("Ice errors ",errors)
	quit(errors)
