extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
func _initialize():
	for id in Route.SEEDS:
		var row=[id]
		for style in 5:
			var m=Route.create(2,id,4)
			var n=-1
			for i in 400:
				if m.skyfall.pin_cursor==5: n+=1
				if style==1 and n==32: m.press()
				var d=1
				if style==2 and n>=20 and n<66: d=0
				if style==3 and n>=52 and n<91: d=0
				if style==4 and n>=16 and n<64: d=-1 if n<49 else 0
				m.steer(d)
				m.step()
				if m.fail or m.x>25200: break
			if style==0: row.append(m.skyfall.types[4])
			row.append(int(m.fail=="" and m.x>25200))
		print(row)
	quit()
