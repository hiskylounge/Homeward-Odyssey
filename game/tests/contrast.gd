extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
const Base=preload("res://tests/d_course.gd")
var actions=Base.MOVES.duplicate(true)
var budget=0
var plan=[]
func _initialize():
	for id in Route.SEEDS:
		actions=Base.MOVES.duplicate(true)
		if id in [1003,1005,1006,1010]: actions.push_front([420])
		if id==1006: actions.insert(1,[2250])
		var m=Route.create(3,id)
		while m.clock.elapsed<0: m.step()
		plan=[]
		budget=180
		var ok=search(m,0)
		if ok:
			for j in plan.size():
				for i in plan[j]: m.steer(0); m.step()
				while m.x<target(j) and not m.clock.result: control(m,j,0)
			ok=m.clock.result.get("success",false)
		assert(ok)
		print("run ",id," ",ok," ",m.now," ",m.x," ",budget)
	quit()

func target(j):
	return actions[j][0] if j<actions.size() else Route.LENGTH
func control(m,j,_unused):
	var prev=actions[j-1] if j else []
	if j and not m.air and m.x<prev[0]+450: m.press()
	var age=roundi((m.now-m.flight_start)*60)
	if prev.size()>2 and m.jumps==1 and age==prev[2]: m.press()
	m.steer(0 if prev.size()>1 and age>=prev[1] and m.air else 1)
	m.step()

func branch(m):
	var q=m.fork_motion()
	q.forecast=false
	q.clock.safety=0
	q.skyfall=Route.Cross.new(m.skyfall.cfg,m.skyfall.seed_value,2)
	for k in ["pin_cursor","started","burst_size","next_at","stagger","total","multi"]: q.skyfall.set(k,m.skyfall.get(k))
	q.skyfall.active=m.skyfall.active.duplicate(true)
	q.skyfall.due=m.skyfall.due.duplicate(true)
	q.skyfall.rng.state=m.skyfall.rng.state
	return q
func search(m,j):
	if j>actions.size(): return m.clock.result.get("success",false)
	for delay in ([20,0,25,57,92,130,174,215] if j==0 and m.skyfall.seed_value==1005 else [0,25,57,92,130,174,215]):
		if budget<=0:return false
		budget-=1
		var q=branch(m)
		for i in delay:
			q.steer(0)
			q.step()
			if q.fail: return false
		for i in 700:
			if q.clock.result or q.x>=target(j): break
			control(q,j,0)
		if q.fail or q.x<target(j): continue
		if search(q,j+1):
			plan.push_front(delay)
			return true
	return false
