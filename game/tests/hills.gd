extends SceneTree
const Sim=preload("res://modes/run/simulation.gd")
const COURSE=preload("res://data/run_01.tres")
func _initialize():
	var failed:=false
	for fast in [false,true]:
		var m=Sim.new(COURSE,fast,Sim.route("RUN_02",fast))
		var gait=preload("res://modes/run/gait.gd").new()
		var cadence=COURSE.fast_cycles_per_second if fast else COURSE.normal_cycles_per_second
		var depth:=-INF
		var tested:=0
		var jerk:=0.0
		var prev:=0.0
		var count:=0
		var low:=0
		for i in 3780:
			var start:float=m.camera.base
			m.step()
			if not m.air and m.clock.elapsed>=0:
				gait.solve(m,m.now*TAU*cadence,0,cadence)
				tested+=1
				for j in 2:
					for toe in range(-10,18):
						var pt:Vector2=gait.feet[j]+Vector2(toe,0).rotated(gait.tilts[j])
						var floor_part=m.track.parts[m.track.index(m.x+pt.x)]
						var h:float=floor_part.height(m.x+pt.x)
						if absf(h-m.y)<=absf(pt.x)*1.1+1: depth=maxf(depth,pt.y+h-m.y)
			var diff:float=m.camera.base-start
			if m.angle>0.1 and not m.air and m.clock.result.is_empty():
				if absf(diff-prev)>2: print(m.x," ",m.y," angle ",m.angle," aim ",m.camera.aim," base ",m.camera.base," d ",diff)
				jerk=maxf(jerk,absf(diff-prev))
				if diff<0.5: low+=1
				count+=1
			prev=diff
		print("FAST ",fast," uphill frames ",count," stalled ",low," max delta change ",jerk)
		print("GROUND ",tested," max sole penetration ",depth)
		if depth>0 or jerk>2 or not m.clock.result.get("success",false): failed=true
	quit(1 if failed else 0)
