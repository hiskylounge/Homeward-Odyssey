extends SceneTree
const Sim = preload("res://modes/run/simulation.gd")
const COURSE = preload("res://data/run_01.tres")
var checks := 0
var failures := 0

func check(ok:bool,note:String):
	checks+=1
	if not ok:
		failures+=1
		push_error(note)

func edge_tests():
	for hz in [60,120]:
		Engine.physics_ticks_per_second=hz
		for gap in [180,1100]:
			var field=Sim.Track.new({"id":"EDGE","seconds":60,"strips":[[600,0,0,gap,0],[50000,0,0]]})
			var m=Sim.new(COURSE,false,field)
			for i in hz*6:
				m.step()
				if m.fail: break
			check(m.fail=="CLIFF_FALL","gap failure")
			check(972-(m.y+COURSE.avatar_height-m.camera.base)/m.zoom_out>=1080-1e-4,"fully offscreen")
			if gap==180:
				var hits=m.events.filter(func(e): return e.event=="cliff_contact")
				check(hits.size()==1 and hits[0].us<m.clock.elapsed and m.x<780,"slide before loss")
				var rescue=Sim.new(COURSE,false,field)
				for i in roundi(hz*4.3): rescue.step()
				check(rescue.wall_speed>0 and rescue.press(),"remaining jump after contact")
				for i in hz*2: rescue.step()
				check(rescue.x>780 and not rescue.air and rescue.fail=="","clear wall")
			check(m.camera.locked==0,"lock")
			var frozen=m.sample()
			m.step()
			check(frozen==m.sample(),"result freeze")
			for delay in [0,1]:
				m=Sim.new(COURSE,false,field)
				for i in roundi(hz*4.1)+delay: m.step()
				check(m.air and m.available()==2-delay,"coyote threshold")
				check(m.press() and m.jumps==1+delay,"coyote input")
				for i in hz/4: m.step()
				check(m.camera.locked==-1,"unlock")
		var side=Sim.new(COURSE,false,Sim.route("RUN_03",false))
		for i in hz*60:
			side.step()
			if side.pushed>50: break
		check(side.pushed>50 and not side.fail and side.available()==2,"step blocks")
		var held=side.x
		for i in hz*3: side.step()
		check(side.fail=="PUSH_OUT" and side.x==held and side.pushed>576,"left edge")
		var rescue_step=Sim.new(COURSE,false,Sim.route("RUN_03",false))
		for i in hz*60:
			rescue_step.step()
			if rescue_step.pushed>50: break
		check(rescue_step.press(),"jump from step")
		for i in hz: rescue_step.step()
		check(rescue_step.x>held and rescue_step.pushed>50 and not rescue_step.fail,"step recovery")
	Engine.physics_ticks_per_second=60

func _initialize():
	edge_tests()
	for fast in [false,true]:
		for id in ["RUN_02","RUN_03"]:
			var field := Sim.route(id,fast)
			var m := Sim.new(COURSE,fast,field)
			var checked_auto := false
			var high := 0.0
			var max_extra := 0.0
			var min_y := 9999.0
			var max_y := -5000.0
			for tick in 4700:
				if id=="RUN_03" and m.clock.elapsed>0:
					var s = field.parts[m.part]
					if not m.air and (s.gap>0 or s.rise>0) and s.right-m.x<=m.speed*.32:
						m.press()
					elif m.jumps==1 and s.gap>600 and m.now-m.flight_start>.6:
						m.press()
				m.step()
				if m.auto and not checked_auto:
					check(not m.press(),"auto input")
					checked_auto=true
				var sy := 972-(m.y-m.camera.base)/m.zoom_out
				max_y=maxf(max_y,sy)
				min_y=minf(min_y,sy)
				high=maxf(high,m.zoom_out)
				max_extra=maxf(max_extra,m.extra)
				if not m.clock.result.is_empty() or m.clock.paused: break
			print(m.clock.stage_id," x ",m.x," time ",m.now," reason ",m.fail," auto ",m.auto_count," jumps ",m.counts," zoom ",high," extra ",max_extra," feet ",min_y,"..",max_y)
			check(m.clock.result.get("success",false),m.clock.stage_id)
			if id=="RUN_02": check(m.auto_count>0 and max_extra>.39,"momentum")
			else: check(m.counts[1]>0,"crossed double gap")
	print("ROUTES ",checks," FAILED ",failures)
	quit(1 if failures else 0)
