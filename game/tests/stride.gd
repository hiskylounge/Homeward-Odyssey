extends SceneTree
var failures := 0
func _initialize(): call_deferred("run")

func check(value:bool, note:String):
	if not value:
		push_error(note)
		failures+=1

func run():
	var view=load("res://main.tscn").instantiate()
	root.add_child(view)
	view.set_physics_process(false)
	view.settings.show_fps=false
	root.size=Vector2i(1920,1080)
	var lab=view.run_lab
	lab.stage=1
	var r=lab.runner
	for fast in [false,true]:
		lab.start(fast)
		var m=lab.sim
		check(r.stride==-1,"countdown")
		for i in 180: m.step()
		for i in (32 if fast else 40): m.step()
		var ticks:=8 if fast else 10
		for j in 5:
			lab.refresh()
			check(r.stride==j%4,"stride "+str(j))
			if not fast and j<4:
				await RenderingServer.frame_post_draw
				var shot=root.get_texture().get_image()
				check(shot.save_png("user://stride%d.png"%j)==OK,"screen")
			for i in ticks: m.step()
		lab.refresh()
		var before=r.stride
		var original_feet=r.gait.feet.duplicate()
		lab.shortcut(KEY_F6)
		for j in ticks: lab.command("left")
		check(r.stride==0,"review")
		lab.shortcut(KEY_F6)
		check(r.stride==before and original_feet==r.gait.feet,"restore")
		m.press()
		lab.refresh()
		check(r.stride==-1,"airborne")
		for i in 90: m.step()
		lab.refresh()
		check(r.stride>=0,"landed")
		if not fast:
			lab.inspect=true
			for i in 600:
				m.step()
				if m.angle<-.76: break
			lab.refresh()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://incline.png")
			lab.inspect=false
			for i in 800:
				m.step()
				if m.angle>.65 and not m.air: break
			lab.refresh()
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://uphill.png")
	print("STRIDE FAILED ",failures)
	quit(1 if failures else 0)
