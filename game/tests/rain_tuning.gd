extends SceneTree
const Route=preload("res://modes/run/comparison/route.gd")
func _initialize():
	for style in 3:
		for speed in [40,75,100,150]:
			var m=Route.create(3,1001)
			var sky=m.skyfall
			sky.tuning=[.5,.5,6,6,speed,1.0,style]
			m.x=2250
			m.clock.target=120000000
			var groups={}
			for frame in 1200:
				m.now=frame/60.0
				sky.drop_pins(m)
			for b in sky.active:
				var k=int(b.id.split("-")[0])
				if not groups.has(k): groups[k]=[]
				groups[k].append(b)
			var last=-1
			for k in range(1,25):
				var a=groups[k]
				assert(a.size()==6)
				var step=roundi(a[1].at-a[0].at)
				assert(style==0 and step!=last or style==1 and step==0 or style==2 and step==1)
				last=step
				for j in 6:
					assert(abs(a[j].at-a[0].at-step*j)<.017)
					assert(abs(a[j].stop-a[0].stop-step*j)<.017)
					assert(a[j].stop>a[j].at+1.23*100/speed)
				if k>1: assert(abs(a[0].at-groups[k-1][0].at-.5)<.017)
	print("PASS 288 groups / 1728 impacts, overlaps and timing")
	quit()
