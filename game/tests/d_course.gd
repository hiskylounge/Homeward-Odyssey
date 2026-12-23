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
		for mode in [1,2,3]:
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
	var wait=0
	var pins=Route.Cross.CENTERS.slice(maxi(entry,0))
	var peak=0
	for i in 4800:
		if m.clock.result: break
		if entry>=0 and m.x>Route.Cross.CENTERS[entry]+480: break
		if pins and m.x>=pins[0]-(540 if mode>1 and pins[0] in [12310,27800] else 320):
			wait=(55 if pins[0]==27800 else 44) if mode>1 and pins[0] in [12310,27800] else 23
			pins.pop_front()
		if actions and m.x>=actions[0][0] and not m.air:
			move=actions.pop_front()
			start=i
			m.press()
		if move.size()>2 and i-start==move[2]: m.press()
		m.steer(0 if wait>0 or (move.size()>1 and i-start>=move[1] and m.air) else 1)
		wait-=1
		m.step()
		peak=maxi(peak,m.skyfall.active.size())
	if m.fail or (entry<0 and not m.clock.result.get("success",false)) or (entry>=0 and m.x<=Route.Cross.CENTERS[entry]+480):
		print("FAIL ",mode," ",seed_id," ",entry," ",m.x," ",m.fail," ",m.skyfall.victim.get("id",""))
		errors+=1
	elif entry<0: print("OK ",mode," ",seed_id," ",entry," ",m.now," ",peak)
