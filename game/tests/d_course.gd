extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
const MOVES=[[5250],[5990],[7500],[8340],[9770],[15450],[17900,999,54],[19680],[25100],[26560],[28400,999,54],[30040],[33790,999,54]]
const LOW=[[5380],[7470],[8360],[9780],[15450],[17900],[19680],[25100],[26560],[28400],[30040],[33790]]
const HIGH=[[5290],[6050],[7530],[8350],[9800],[15520],[17935,999,51],[19740],[25100],[26560],[28430,999,51],[30040],[33830,999,51]]
func _initialize():
	var errors=0
	for gravity in [1,2,3]:
		for entry in range(-1,7):
			for shift in [0,-25,25]:
				var m=Route.create(1,1001,entry,gravity)
				var actions=[LOW,MOVES,HIGH][gravity-1].duplicate(true)
				while actions and actions[0][0]<m.x: actions.pop_front()
				var again=-1
				var hold=30 if gravity==1 else 0
				for i in 5100:
					if m.clock.result: break
					if actions and m.x>=actions[0][0]+shift and not m.air:
						var a=actions.pop_front()
						m.press()
						if a.size()>1: again=i+a[2]
					if i==again: m.press()
					if hold>0 and m.x>=8000 and m.x<8100:
						hold-=1
						m.steer(0)
					else: m.steer(1)
					m.step()
				if not m.clock.result.get("success",false):
					errors+=1
					if entry<0 or shift==0: print("FAIL ",gravity," ",entry," ",shift," ",m.x," ",m.fail)
				elif entry<0 and shift==0: print("OK ",gravity," ",m.now," ",m.counts)
		var flat=Route.create(1,1001,2,gravity)
		flat.x=12400
		flat.part=flat.track.index(flat.x)
		flat.y=flat.track.parts[flat.part].height(flat.x)
		while flat.clock.elapsed<0: flat.step()
		flat.steer(1)
		flat.press()
		while flat.air: flat.step()
		print(flat.course.gravity()," ",flat.last_jump)
	print("Errors ",errors)
	quit(errors)
