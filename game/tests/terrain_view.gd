extends SceneTree
var failures := 0
func _initialize(): call_deferred("run")

func check(ok:bool):
	if not ok:
		push_error("View check failed")
		failures+=1

func snap(label:String):
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("user://"+label+".png")==OK)

func run():
	var view=load("res://main.tscn").instantiate()
	root.add_child(view)
	view.set_physics_process(false)
	view.settings.show_fps=false
	var lab=view.run_lab
	lab.stage=1
	view.go("run_setup",1)
	await snap("setup")
	for stage in [1,2]:
		lab.stage=stage
		lab.start(false)
		lab.inspect=true
		for j in 1500:
			lab.sim.step()
			if lab.sim.auto or not lab.sim.clock.result.is_empty(): break
		lab.refresh()
		await snap("hills" if stage==1 else "side")
		var previous=lab.sim
		var t=previous.clock.elapsed
		lab.shortcut(KEY_F6)
		lab.command("down")
		lab.tick(.016)
		check(lab.sim.clock.elapsed<t and previous.clock.elapsed==t)
		await snap("frame%d"%stage)
		lab.shortcut(KEY_F6)
		check(lab.sim==previous)
		lab.shortcut(KEY_F8)
		check(lab.sim.clock.paused)
		await snap("atlas%d"%stage)
		check(await lab.MapView.save(lab,lab.sim,-1))
		lab.command("right")
		check(lab.map_section==0)
		check(await lab.MapView.save(lab,lab.sim,0))
		lab.command("back")
		check(not lab.sim.clock.paused)
	for stage in [1,2]:
		lab.stage=stage
		lab.start(true)
		check(await lab.MapView.save(lab,lab.sim,-1))
		var m=lab.sim
		for i in 4700:
			if stage==2 and m.clock.elapsed>0:
				var s=m.track.parts[m.part]
				if not m.air and (s.gap>0 or s.rise>0) and s.right-m.x<=m.speed*.32:
					m.press()
				elif m.jumps==1 and s.gap>600 and m.now-m.flight_start>.6:
					m.press()
			m.step()
			if i%75==0:
				lab.refresh()
				await RenderingServer.frame_post_draw
			if m.clock.result: break
		check(m.clock.result.get("success",false))
	print("VIEW FAILED ",failures)
	quit(1 if failures else 0)
