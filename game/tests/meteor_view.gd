extends SceneTree
var failures:=0
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	if not ok:
		failures+=1
		push_error(label)
func snap(label:String):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("user://"+label+".png")==OK,label)
func run():
	var view=load("res://main.tscn").instantiate()
	root.add_child(view)
	view.set_physics_process(false)
	view.settings.show_fps=false
	var lab=view.run_lab
	lab.stage=5
	view.go("run_setup",1)
	await snap("sky_menu")
	for stage in [5,6,7]:
		lab.stage=stage
		lab.start(false,123)
		var m=lab.sim
		var name:String=m.clock.stage_id
		var seen:={}
		for i in 4800:
			if stage==6 and m.tick==560: lab.command("action")
			lab.tick(1./60)
			for b in m.skyfall.active:
				if not seen.has(b.kind) and m.now-b.at>.85:
					seen[b.kind]=true
					await snap(name+b.kind)
					lab.shortcut(KEY_F3)
					await snap(name+b.kind+"debug")
					lab.shortcut(KEY_F3)
			if m.clock.result: break
		check(m.clock.result!=null and m.fail!="","loss")
		await snap(name+"_freeze")
		for j in 50: lab.tick(1./60)
		await snap(name+"_result")
		var n=m.archive.data.runs
		lab.shortcut(KEY_F5)
		check("PNG" in lab.message,"log")
		lab.shortcut(KEY_F6)
		lab.command("left")
		await snap(name+"_frame")
		lab.shortcut(KEY_F6)
		lab.shortcut(KEY_F7)
		for j in 305: lab.tick(1./60)
		check(lab.message=="재현 일치","recent "+name)
		lab.shortcut(KEY_F4)
		for j in 5000:
			lab.tick(1./60)
			if lab.sim.clock.result: break
		check(lab.message=="저장 기록 재현 일치" and n==lab.sim.archive.data.runs,"disk "+name)
		lab.message_left=0
		for k in [KEY_F8,KEY_F9]:
			lab.shortcut(k)
			await snap(name+str(k))
			await lab.shortcut(KEY_F10)
			check("완료" in lab.message and not "실패" in lab.message,"map")
			lab.message_left=0
		lab.command("back")
	for stage in [5,6,7]:
		for fast in [false,true]:
			lab.stage=stage
			lab.start(fast,123)
			var trial=lab.sim
			var plan:=[]
			var index:=0
			var burst:=false
			for j in 4800:
				if plan and plan[0]==trial.tick:
					plan.pop_front()
					trial.press()
				elif not plan and not trial.skyfall.active and not trial.air:
					var x=trial.skyfall.next_feature(trial)
					if x>trial.x and x-trial.x<trial.speed*.54: trial.press()
				lab.tick(1./60)
				while index<trial.skyfall.logbook.size():
					var row=trial.skyfall.logbook[index]
					index+=1
					if row.event=="spawn":
						plan.clear()
						for offset in row.route: plan.append(trial.tick+offset)
				if not burst and trial.skyfall.bursts and trial.now-trial.skyfall.bursts[0].stop>.06:
					await snap(trial.clock.stage_id+"_burst")
					burst=true
				if j%300==0: await RenderingServer.frame_post_draw
				if trial.clock.result: break
			check(trial.clock.result.get("success",false),"complete "+trial.clock.stage_id)
			lab.shortcut(KEY_F8)
			await lab.shortcut(KEY_F10)
			check("완료" in lab.message and not "실패" in lab.message,"full export")
			lab.command("back")
			if stage==7 and fast:
				lab.shortcut(KEY_F7)
				for j in 305: lab.tick(1./60)
				check(lab.message=="재현 일치","full replay")
				lab.shortcut(KEY_F4)
				for j in 4800:
					lab.tick(1./60)
					if lab.sim.clock.result: break
				check(lab.message=="저장 기록 재현 일치","full saved replay")
	lab.stage=5
	lab.start(true,321)
	lab.sim.track.layout.caps={"target":0,"normal":0,"path":0}
	for j in 3800:
		lab.tick(1./60)
		if j>=3778: await RenderingServer.frame_post_draw
	await snap("sky_success")
	for j in 50: lab.tick(1./60)
	await snap("sky_blur")
	check(lab.blurred!=null,"success")
	print("SKY VIEW FAILED ",failures)
	quit(1 if failures else 0)
