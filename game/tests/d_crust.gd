extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for kind in 3:
		var m=Route.create(1,1001,-1,2,Route.DEFAULT_AIR,kind)
		var actions=MOVES.duplicate(true)
		if kind==2:
			for at in [12300,14100,25700,35080]: actions.append([at])
			actions.sort()
		var again=-1
		m.steer(1)
		for i in 5100:
			if m.clock.result: break
			if actions and m.x>=actions[0][0] and not m.air:
				var a=actions.pop_front()
				m.press()
				if a.size()>1: again=i+a[2]
			if i==again: m.press()
			m.step()
		print(kind," finish ",m.x," ",m.fail," ",actions)
		if not m.clock.result.get("success",false): errors+=1
	for test in 4:
		var m=Route.create(1,1001,2,2,Route.DEFAULT_AIR,2)
		m.steer(1)
		while m.x<12050: m.step()
		if test==1: m.press()
		while m.x<12150: m.step()
		if test==0: m.steer(0)
		if test==2: m.steer(-1)
		for j in 160:
			if j==24 and test==1: m.press()
			m.step()
		print(test," ",m.x," ",m.fail," ",m.patches[6].gone)
		if (test==0 or test==3)!=(m.fail=="CLIFF_FALL") or (test!=1)!=m.patches[6].gone: errors+=1
	for weather in [2,3]:
		var m=Route.create(weather,1004,2,2,Route.DEFAULT_AIR,2)
		m.steer(1)
		for j in 520:
			if j==220 or j==397: m.press()
			m.step()
		print("meteor ",weather," ",m.skyfall.total," ",m.fail)
		if m.skyfall.total==0: errors+=1
	print("crust errors ",errors)
	quit(errors)
