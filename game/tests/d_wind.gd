extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
func _initialize():
	var errors=0
	for w in 4:
		var cfg=Route.DEFAULT_AIR.duplicate()
		cfg[6]=w
		var m=Route.create(1,1001,2,2,cfg)
		m.x=12400
		m.part=m.track.index(m.x)
		m.y=m.track.parts[m.part].height(m.x)
		while m.now<.6: m.step()
		if m.x!=12400: errors+=1
		m.steer(1)
		m.press()
		while m.air: m.step()
		print(w," ",m.last_jump)
		if absf(m.x-12400-[720,1044,396,1044][w])>2: errors+=1
		m.steer(0)
		while m.now<4: m.step()
		if m.wind_velocity()!=0: errors+=1
		while m.now<7: m.step()
		if m.wind_velocity()!=[0,270,-270,-270][w]: errors+=1
	print("wind errors ",errors)
	quit(errors)
