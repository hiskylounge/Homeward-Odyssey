extends SceneTree

var ui
var errors=0
func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func snap(label):
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if OS.get_environment("FLIGHT_SHOTS")!="":
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Atlas_"+label+".png")

func mouse(pos,button,down=true):
	var e=InputEventMouseButton.new()
	e.position=pos
	e.button_index=button
	e.pressed=down
	ui._input(e)

func tap(p):
	mouse(p,MOUSE_BUTTON_LEFT)
	mouse(p,MOUSE_BUTTON_LEFT,false)

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var p=ui.preview
	for fast in [false,true]:
		var d=ui.template(0,1,fast)
		ui.open_data(d)
		ui.list_objects()
		ui.act("tool6")
		ui.preview_jump(2500)
		check(p.left_paths.size()==4 and p.paths.size()==4,"pairs")
		for i in [0,1,3]:
			check(absf(p.paths[i].points.back().x+p.left_paths[i].points.back().x-5000)<.01,"symmetric")
		var from_x=ui.span*3+1450
		d.ledges=[{"x":from_x-210,"y":760,"width":420,"depth":60,"one_way":false}]
		for side in [-1,1]:
			d.ledges.append({"x":from_x+side*ui.speed-225,"y":930,"width":450,"depth":60,"one_way":side>0})
		ui.section=3
		ui.list_objects()
		tap(ui.world(from_x,742,ui.main_rect(),false))
		check(p.source!=null and p.origin_y==760,"ledge click")
		for side in [-1,1]:
			var predicted=(p.paths if side==1 else p.left_paths)[0]
			check(predicted.landing!=null and predicted.points.back().y==930,"landing")
			var m=ui.grade_model()
			m.x=from_x
			m.y=760
			m.part=m.track.index(from_x)
			m.clock.elapsed=0
			m.spawn_on_surface()
			m.steer(side)
			m.press()
			for i in 120:
				m.step()
				if not m.air: break
			check(predicted.points.back().distance_to(Vector2(m.x,m.y))<1,"actual landing")
		ui.act("arc_dir0")
		check(p.direction==-1,"left")
		ui.act("arc_dir1")
		ui.act("view4")
		if not fast: await snap("jump")
		ui.act("atlas")
		if not fast: await snap("full")
		var r=ui.atlas.AREA
		var pt=ui.world(from_x,760,r,true)
		for i in 7: mouse(pt,MOUSE_BUTTON_WHEEL_UP)
		check(ui.world(from_x,760,r,true).distance_to(pt)<1,"zoom anchor")
		if not fast: await snap("zoom")
		mouse(pt,MOUSE_BUTTON_LEFT)
		var motion=InputEventMouseMotion.new()
		motion.position=pt+Vector2(100,0)
		ui._input(motion)
		mouse(motion.position,MOUSE_BUTTON_LEFT,false)
		check(ui.atlas.active and ui.world(from_x,760,r,true).distance_to(motion.position)<1,"map drag")
		tap(motion.position)
		check(ui.section==3 and not ui.atlas.active and absf((ui.view_top+ui.view_bottom)/2-760)<1,"return")
		d.ledges.append({"x":from_x-180,"y":1030,"width":360,"depth":50,"one_way":false})
		p.refresh(ui)
		check(p.paths[0].ceiling and p.left_paths[0].ceiling,"ceiling")
		d.ledges.pop_back()
		d.ledges.append({"x":from_x-340,"y":1400,"width":40,"depth":750,"one_way":false})
		p.refresh(ui)
		check(p.left_paths[0].status.begins_with("측면") and p.paths[0].landing!=null,"wall contact")
		ui.open_data(ui.template(0,1,fast))
		check(p.left_paths.is_empty() and p.source==null,"reset")
		ui.d.strips=[[2000,17,17,0,0],[ui.total-2000,0,0,0,0]]
		ui.rebuild()
		ui.act("tool6")
		ui.preview_jump(400)
		ui.act("arc_dir0")
		check(p.left_hill and not p.left_paths[2].points.is_empty(),"left slide")
		ui.act("arc_rule")
		check(ui.d.grade.rules[0].dir==-1,"left rule")
	print("ATLAS errors ",errors)
	quit(errors)
