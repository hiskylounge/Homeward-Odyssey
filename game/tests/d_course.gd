extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
# X of takeoff, optional horizontal release after N ticks, optional second jump.
const MOVES=[[3800],[4600],[7760],[8740,41],[9280,999,57],[16130],[16870],[17740,49],[18290],[20620,999,55],[22620],[28340,40],[28920,999,55],[29650]]
var errors=0
func check(ok,label):
	if not ok:
		errors+=1
		push_error(label)

func _initialize():
	for seed_id in Route.SEEDS:
		for mode in [1,2]:
			solve(mode,seed_id)
			for index in 7: solve(mode,seed_id,index)
	print("Errors ",errors)
	quit(errors)

func solve(mode,seed_id,entry=-1):
	var m=Route.create(mode,seed_id,entry)
	var actions=MOVES.duplicate(true)
	for at in Route.ROCKS: actions.append([at-335])
	actions.sort_custom(func(a,b):return a[0]<b[0])
	while actions and actions[0][0]<m.x: actions.pop_front()
	var start=-1000
	var move=[]
	var seen=0
	var t=-1
	var kind=-1
	for i in 5100:
		if m.clock.result: break
		if entry>=0 and m.x>Route.Cross.CENTERS[entry]+480: break
		if m.skyfall.pin_cursor>seen and m.skyfall.pin_cursor>entry:
			seen=m.skyfall.pin_cursor
			kind=m.skyfall.types[(seen-1)%7]
			t=0
		var direction=1
		match kind:
			1: if t>=20 and t<66: direction=0
			2: if t>=52 and t<91: direction=0
			3:
				if t>=16 and t<49: direction=-1
				elif t>=49 and t<64: direction=0
			4: if t==32: m.press()
			5: if t>=28 and t<73: direction=0
			6: if t>=(26 if m.skyfall.burst_size==3 else 9) and t<64: direction=0
		t+=1
		if actions and m.x>=actions[0][0] and not m.air:
			move=actions.pop_front()
			start=i
			m.press()
		if move.size()>2 and i-start==move[2]: m.press()
		m.steer(0 if (move.size()>1 and i-start>=move[1] and m.air) else direction)
		if mode==2 and m.skyfall.pin_cursor<7 and m.x>=Route.Cross.CENTERS[m.skyfall.pin_cursor]-810: m.steer(0)
		m.step()

	if m.fail or (entry<0 and not m.clock.result.get("success",false)) or (entry>=0 and m.x<=Route.Cross.CENTERS[entry]+480):
		print("FAIL kind ",kind," t ",t," M ",mode," ",seed_id," ",entry," ",m.x," ",m.fail," ",m.skyfall.victim.get("id",""))
		errors+=1
