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
	lab.stage=3
	view.go("run_setup",1)
	await snap("menu03")
	for stage in [3,4]:
		for fast in [false,true]:
			lab.stage=stage
			lab.start(fast)
			lab.inspect=false
			var m=lab.sim
			var name:String=m.clock.stage_id
			lab.shortcut(KEY_F8)
			await lab.shortcut(KEY_F10)
			check("완료" in lab.message and "실패" not in lab.message,"map and json")
			lab.message_left=0
			if not fast:
				await snap(name+"_atlas")
				lab.map_section=3
				lab.queue_redraw()
				await snap(name+"_section")
				await lab.shortcut(KEY_F10)
				check("완료" in lab.message,"section")
				lab.message_left=0
			lab.shortcut(KEY_F8)
			for i in 1500:
				if m.tick==502 or (stage==4 and m.tick in [621,814,865]): lab.command("action")
				lab.tick(1./60)
				if not fast and m.tick==532: await snap(name+"_jump")
				if not fast and stage==4 and m.tick==1030:
					lab.inspect=true
					await snap("chain")
				if m.clock.result: break
			check(m.fail=="OBSTACLE","failure")
			if not fast:
				await snap(name+"_result")
				lab.shortcut(KEY_F5)
				check("PNG" in lab.message,"report")
				lab.shortcut(KEY_F6)
				await snap(name+"_contact")
				lab.command("left")
				check(lab.sim.obstacles.contact.is_empty(),"previous tick")
				lab.shortcut(KEY_F6)
			lab.shortcut(KEY_F7)
			for i in 305: lab.tick(1./60)
			check(lab.message=="재현 일치" and lab.sim==m,"replay "+name)
	print("OBSTACLE VIEW FAILED ",failures)
	quit(1 if failures else 0)
