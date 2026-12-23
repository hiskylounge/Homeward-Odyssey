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
	for trial in 25:
		var mode=mini(6,trial+1)
		var m=Route.create(mode,2026+maxi(0,trial-5))
		check(m.track.layout.strips==clean.track.layout.strips and m.track.length==m.finish_x,"layout")
		var actions=MOVES.duplicate(true)
		if mode>1:
			for at in Route.ROCKS: actions.append([at-335])
			actions.sort_custom(func(a,b):return a[0]<b[0])
		var start=-1000
		var move=[]
		var wait=0
		var pins=Route.PINS.duplicate() if mode>1 else []
		if mode>=5:
			pins=m.skyfall.drops.map(func(row): return row[0])
		var closest=INF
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
			closest=minf(closest,m.x-m.front)
		print("margin ",closest," mode ",mode," ",m.x," ",m.y," ",m.now," ",m.fail," next ",actions.slice(0,1)," jumps ",m.counts)
		check(m.clock.result.get("success",false) and abs(m.now-60)<5,"completion")
		if mode>1: check(m.skyfall.pin_cursor==Route.PINS.size(),"meteor count")
	var previous=[]
	for count in 33:
		var a=Route.create(5,8146,count)
		var b=Route.create(6,8146,count,550,660)
		check(a.skyfall.drops==b.skyfall.drops and a.skyfall.drops.size()==count,"same pattern")
		for row in previous: check(a.skyfall.drops.has(row),"preserve drops")
		previous=a.skyfall.drops
		a.clock.elapsed=4000000
		for at in range(0,34200,50):
			a.x=at
			a.now=4+at/600.0
			a.skyfall.advance(a)
		check(a.skyfall.pin_cursor==count,"spawn count")
	var idle=Route.create(3)
	for i in 400: idle.step()
	check(idle.fail=="COLLAPSE","collapse catches stationary runner")
	print("Errors ",errors)
	quit(errors)
