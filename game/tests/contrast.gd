extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
func _initialize():
	for id in Route.SEEDS:
		var a=Route.create(1,id,0)
		var b=Route.create(2,id,0)
		assert(a.skyfall.waves==b.skyfall.waves)
		for m in [a,b]:
			for i in 840:
				m.steer(1 if m.x<2260 and m.skyfall.pin_cursor==0 and m.now<0.4 else 0)
				m.step()
				if m.fail: break
		assert(a.skyfall.pin_cursor==0 and not a.fail)
		print(id," ",b.skyfall.pin_cursor," ",b.fail," ",b.x," ",b.now)
		assert(b.skyfall.pin_cursor>=1 and b.fail=="METEOR")
		var sky=b.skyfall
		for j in range(sky.pin_cursor,16):
			b.now=sky.next_at
			sky.drop_pins(b)
			assert(sky.pin_cursor==j+1)
			b.now+=0.5
			sky.drop_pins(b)
			assert(sky.due.is_empty())
	print("PASS 12 pairs, schedule through wave 16")
	quit()
