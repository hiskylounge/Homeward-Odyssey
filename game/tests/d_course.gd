extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
const MOVES=[[5250],[5990],[7500],[8340],[9770],[15450],[17900,999,54],[19680],[25100],[26560],[28400,999,54],[30040],[33790,999,54]]
func _initialize():
	var errors=0
	for mode in [1,2]:
		for id in Route.SEEDS:
			for entry in range(-1,7):
				if mode==1 and id!=1001: continue
				var m=Route.create(mode,id,entry)
				var actions=MOVES.duplicate(true)
				while actions and actions[0][0]<m.x: actions.pop_front()
				var again=-1
				var seen=m.skyfall.pin_cursor if mode==2 else 0
				var wait=0
				for i in 5700:
					if m.clock.result: break
					if mode==2 and seen!=m.skyfall.pin_cursor:
						seen=m.skyfall.pin_cursor
						wait=73
					if actions and m.x>=actions[0][0] and not m.air:
						var a=actions.pop_front()
						m.press()
						if a.size()>1: again=i+a[2]
					if i==again: m.press()
					m.steer(0 if wait>0 and wait<=32 else 1)
					wait-=1
					m.step()
				if not m.clock.result.get("success",false):
					errors+=1
					if entry<0 or id==1001: print("FAIL ",mode," ",id," ",entry," ",m.x," ",m.fail," ",m.skyfall.victim.get("id","") if mode==2 else "")
				elif entry<0: print("OK ",mode," ",id," ",m.now," ",m.counts)
	print("Errors ",errors)
	quit(errors)
