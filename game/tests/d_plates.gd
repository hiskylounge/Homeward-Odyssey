extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for kind in [1,2,3]:
		var m=Route.create(1,1004,-1,2,Route.PRESET,0,kind)
		var actions=MOVES.duplicate(true)
		var again=-1
		m.steer(1)
		for i in 5100:
			if m.clock.result: break
			if actions and m.x>=actions[0][0] and not m.air:
				var a=actions.pop_front()
				m.press()
				if a.size()>1: again=i+a[2]
			if i==again or (not m.air and m.vx==0 and m.now>.2): m.press()
			m.step()
		print(kind," finish ",m.x," ",m.fail," ",actions)
		if not m.clock.result.get("success",false): errors+=1
		var r=Route.create(1,1004,2,2,Route.PRESET,0,kind)
		r.steer(1)
		for j in 270: r.step()
		var p=r.plates[1]
		print(kind," ",r.x," ",r.y-p.base," ",p.s.start-p.base)
		if not p.done or absf(p.s.start-p.base-(200 if kind!=3 else -200))>.01: errors+=1
		if kind==1 and r.x>=p.s.left: errors+=1
		if kind!=1 and absf(r.y-p.s.start)>.01: errors+=1
		for weather in [2,3]:
			var z=Route.create(weather,1004,2,2,Route.PRESET,2,kind)
			z.steer(1)
			for j in 300: z.step()
			print(weather," ",z.fail," ",z.skyfall.total)
			if z.skyfall.total==0: errors+=1
	print("errors ",errors)
	quit(errors)
