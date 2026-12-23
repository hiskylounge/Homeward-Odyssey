extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for kind in [1,2,3]:
		var m=Route.create(1,1004,-1,2,Route.PRESET)
		m.configure_bands(kind)
		var actions=MOVES.duplicate(true)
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
		var r=Route.create(1,1004,2,2,Route.PRESET)
		r.configure_bands(kind)
		r.steer(1)
		while r.x<12100: r.step()
		r.press()
		var old=r.vy
		while r.air:
			r.step()
			if absf(old-r.vy)>48 and r.air: errors+=1
			old=r.vy
		print(kind," ",r.last_jump)
		r.steer(-1)
		while r.x>12350: r.step()
		if r.gravity_slot!=(1 if kind==1 else 0): errors+=1
	var q=Route.create(1,1004,2,2,Route.PRESET)
	q.configure_bands(3)
	q.steer(1)
	while q.x<12100: q.step()
	q.press()
	while q.x<12410: q.step()
	if not is_equal_approx(q.course.gravity(),2700) or q.jumps!=1 or not q.press() or q.press(): errors+=1
	print("zone errors ",errors)
	quit(errors)
