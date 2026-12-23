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
	var clean=Route.create(1)
	for mode in [1,2,3]:
		var m=Route.create(mode)
		check(m.track.layout.strips==clean.track.layout.strips and m.track.length==m.finish_x,"layout")
		var actions=MOVES.duplicate(true)
		if mode>1:
			for at in Route.ROCKS: actions.append([at-335])
			actions.sort_custom(func(a,b):return a[0]<b[0])
		var start=-1000
		var move=[]
		var wait=0
		var pins=Route.PINS.duplicate() if mode>1 else []
		for i in 4800:
			if m.clock.result: break
			if pins and m.x>=pins[0]-310:
				wait=23
				pins.pop_front()
			if actions and m.x>=actions[0][0] and not m.air:
				move=actions.pop_front()
				start=i
				m.press()
			if move.size()>2 and i-start==move[2]: m.press()
			m.steer(0 if wait>0 or (move.size()>1 and i-start>=move[1] and m.air) else 1)
			wait-=1
			m.step()
		print(mode," ",m.x," ",m.y," ",m.now," ",m.fail," next ",actions.slice(0,1)," jumps ",m.counts)
		check(m.clock.result.get("success",false) and abs(m.now-60)<5,"completion")
		if mode>1: check(m.skyfall.pin_cursor==Route.PINS.size(),"meteor count")
	var idle=Route.create(3)
	for i in 400: idle.step()
	check(idle.fail=="COLLAPSE","collapse catches stationary runner")
	print("Errors ",errors)
	quit(errors)
