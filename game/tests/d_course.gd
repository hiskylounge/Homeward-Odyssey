extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
const INPUTS=[[],[[730],[1440],[3280],[4130],[5960],[6650],[7290]],[[1230],[3610,54],[6070],[6900,55]]]
func _initialize():
	var errors=0
	for mode in [1,2,3]:
		for section in 3:
			for offset in [-30,0,30]:
				var m=Route.create(mode,section)
				assert(not m.skyfall and not m.obstacles)
				var cmds=INPUTS[mode-1].duplicate(true)
				while cmds and cmds[0][0]<m.x: cmds.pop_front()
				var again=-1
				for i in 1500:
					if m.clock.result:break
					if cmds and m.x>=cmds[0][0]+offset and not m.air:
						var cmd=cmds.pop_front()
						m.press()
						if cmd.size()>1: again=i+cmd[1]
					if i==again: m.press()
					m.steer(1)
					m.step()
				if m.fail or not m.clock.result.get("success",false):
					print("fail ",mode," ",section," ",offset," ",m.x," ",m.fail)
					errors+=1
				elif offset==0: print(mode," ",section," ",m.now," ",m.counts)
	print("errors ",errors)
	quit(errors)
