extends "res://tests/d_course.gd"
func _initialize():
	var errors=0
	for kind in [1,2,3]:
		var m=Route.create(1,1004,-1,2,Route.PRESET)
		m.setup_lava(kind)
		var actions=MOVES.duplicate(true)
		if kind>1:
			for at in ([2860,12000,13950,23700,32700] if kind==2 else [2720,11700,13600,23500,32600]): actions.append([at,999,30 if at>32000 else 49])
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
		var r=Route.create(1,1004,2)
		r.setup_lava(kind)
		r.steer(1)
		for i in 400: r.step()
		print("straight ",r.x," ",r.fail)
		if (kind>1)!=(r.fail=="LAVA"): errors+=1
		if kind==1: continue
		var q=Route.create(1,1004,2)
		q.setup_lava(kind)
		q.steer(1)
		while q.x<11300: q.step()
		q.steer(-1)
		while q.x>11100: q.step()
		q.steer(0)
		for j in 265: q.step()
		print(q.pools[1])
		if q.pools[1].phase!=("최고 수위" if kind==2 else "저수위"): errors+=1
	for w in [2,3]:
		for plate in [0,1,2,3]:
			var q=Route.create(w,1004,2,2,Route.PRESET,0,plate)
			q.setup_lava(2)
			q.steer(1)
			for i in 350:
				if i in [158,207]: q.press()
				q.step()
			if q.skyfall.total==0 or q.pools[1].start<0: errors+=1
	print("lava errors ",errors)
	quit(errors)
