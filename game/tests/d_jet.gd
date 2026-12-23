extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for vents in [[],Route.CANYON,Route.MIXED]:
		var m=Route.create(1)
		m.vents=vents
		var actions=MOVES.duplicate(true)
		var again=-1
		m.steer(1)
		for i in 5200:
			if m.clock.result: break
			while actions and m.x>=actions[0][0]:
				var a=actions.pop_front()
				if a.size()>1 and vents: continue
				if m.air or (vents==Route.MIXED and a[0]==5250): continue
				m.press()
				if a.size()>1: again=i+a[2]
			if i==again: m.press()
			m.step()
		print(m.x," ",m.fail," ",m.used)
		if not m.clock.result.get("success",false) or m.used.size()!=vents.size(): errors+=1
	for skip in [true,false]:
		var m=Route.create(1,1001,2)
		m.vents=Route.MIXED
		m.steer(1)
		while m.x<11600: m.step()
		if skip: m.press()
		while m.x<12000: m.step()
		if skip!=m.used.is_empty(): errors+=1
		if not skip and (not m.press() or m.press()): errors+=1
	print("jet errors ",errors)
	quit(errors)
