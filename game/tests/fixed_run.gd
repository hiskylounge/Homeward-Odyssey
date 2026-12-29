extends SceneTree
var ui
var errors=0
func _init(): run.call_deferred()

func check(ok,what):
	if not ok:
		printerr("FAIL ",what)
		errors+=1

func snap(label):
	ui.queue_redraw()
	await process_frame
	if DisplayServer.get_name()=="headless":
		await process_frame
		return
	await RenderingServer.frame_post_draw
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Fixed_"+label+".png")

func tap(pos,down=true):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=pos
	ui._input(e)

func pos(x,y):
	return ui.world(x,y,ui.main_rect(),false)

func place(x,y):
	var p=pos(x,y)
	tap(p)
	tap(p,false)

func click(action):
	for b in ui.buttons:
		if b[1]==action:
			tap(b[0].get_center())
			tap(b[0].get_center(),false)
			return
	check(false,action)

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or not ProjectSettings.globalize_path("user://").contains("-test-"): quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	for fast in [false,true]:
		for n in range(1,9):
			var legacy=ui.template(0,n,fast)
			var original=ui.Sim.Track.new(legacy)
			ui.open_data(legacy.duplicate(true))
			check(absf(ui.run_length-ui.total)<0.001,"legacy length")
			for i in 128:
				var x=minf(original.length,ui.total)*i/128
				var track=ui.model.track
				check(absf(original.parts[original.index(x)].height(x)-track.parts[track.index(x)].height(x))<0.001,"legacy shape")
		for seconds in [15,30,45,60,75,90]:
			await snap("")
			click("new")
			await snap("times" if seconds==75 and not fast else "")
			check(ui.dialog=="run_time","time dialog")
			click("time"+str(seconds))
			await snap("")
			var width=seconds*(960 if fast else 600)
			check(ui.d.duration==seconds and ui.d.seconds==seconds and ui.run_length==width,"width")
			check(ui.d.strips.size()==1 and ui.d.items.is_empty(),"flat")
			check(ui.model.clock.target==seconds*1000000,"timer")
			var sim=ui.make_model()
			for tick in (seconds+4)*60:
				if sim.clock.result: break
				sim.step()
			check(sim.clock.result.get("success",false),"flat finish")
			click("tool1")
			place(600,0)
			place(1400,240)
			place(2250,0)
			click("tool3")
			place(2630,0)
			await snap("")
			click("tool0")
			place(1400,240)
			await snap("")
			check(ui.current()[1]==2,"selected")
			click("plus0")
			await snap("")
			check(ui.model.track.parts[2].left==1450,"length")
			click("plus1")
			await snap("")
			check(ui.model.track.parts[1].gap==40 and ui.model.track.parts[2].left==1450,"gap")
			click("value2")
			await snap("")
			ui.name_box.text="-180"
			ui.apply_dialog()
			await snap("")
			check(absf(ui.model.track.parts[2].start-60)<0.01,"drop")
			click("plus3")
			await snap("")
			check(absf(ui.model.track.parts[3].left-2250)<0.001 and ui.d.items[0].x==2630,"fixed X")
			check(ui.run_length==width,"edit width")
			click("undo")
			await snap("")
			place(1450,60)
			await snap("terrain" if seconds==75 and not fast else "")
			click("delete")
			await snap("")
			check(ui.d.strips.size()==3 and ui.run_length==width and ui.model.track.parts[2].left==2250,"delete")
			ui.section=seconds/5-1
			await snap("")
			click("tool1")
			place(width-400,100)
			check(ui.run_length==width and ui.d.strips.back()[0]==400,"end edit")
			check(ui.save(),"save")
			ui.open_data(ui.read(ui.Catalog.variant(ui.group,fast)),ui.group)
			check(ui.run_length==width and ui.d.duration==seconds and ui.d.items[0].x==2630,"load")
			print("OK ",fast," ",seconds," ",width)
	print("FIXED ERRORS ",errors)
	quit(errors)
