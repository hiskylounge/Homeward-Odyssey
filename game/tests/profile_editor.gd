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
	await RenderingServer.frame_post_draw
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Stage142_"+label+".png")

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

func run():
	if OS.get_environment("FLIGHT_SHOTS")=="" or DisplayServer.get_name()=="headless": quit(2); return
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.open_data(ui.template(0,1,false))
	ui.act("tool1")
	await snap("")
	place(600,0)
	place(1800,750)
	place(2650,400)
	check(ui.d.strips.size()==4,"three new anchors")
	var start=pos(1800,750)
	tap(start)
	var move=InputEventMouseMotion.new()
	move.position=pos(1900,800)
	ui._input(move)
	tap(move.position,false)
	check(absf(ui.model.track.parts[2].start-800)<0.1,"drag")
	check(absf(ui.model.track.parts[3].start-400)<0.1,"keep far end")
	ui.act("view3")
	ui.act("view0")
	place(2950,690)
	ui.section=1
	await snap("")
	ui.act("view3")
	ui.act("view0")
	place(5550,2800)
	check(absf(ui.model.track.parts[ui.d.strips.size()-1].start-2800)<0.1,"high slope")
	ui.act("view4")
	await snap("run")
	check(ui.save(),"write")
	ui.open_data(ui.read(ui.Catalog.variant(ui.group,false)),ui.group)
	check(absf(ui.model.track.parts[ui.d.strips.size()-1].start-2800)<0.1,"reopen")
	for n in [4,6]:
		ui.open_data(ui.template(1,n,false))
		await snap("")
		var item=ui.layout[0] if n==4 else ui.layout.rocks[0]
		place(item[0],item[1])
		await snap("")
		check(ui.selected!=null,"picked")
		var button=Vector2(1720,345)
		tap(button)
		tap(button,false)
		check(ui.dialog=="numeric","numeric")
		ui.name_box.text="9999"
		ui.apply_dialog()
		check(ui.dialog=="numeric" and ui.invalid,"invalid blocked")
		ui.name_box.text="401" if n==4 else "225"
		ui.name_box.text_changed.emit(ui.name_box.text)
		if n==4: await snap("gate")
		ui.name_box.text_submitted.emit(ui.name_box.text)
		check(item[2]==(401 if n==4 else 225),"typed")
		check(ui.save(),"numeric save")
		ui.open_data(ui.read(ui.Catalog.variant(ui.group,false)),ui.group)
		check((ui.layout[0] if n==4 else ui.layout.rocks[0])[2]==item[2],"persist")
	print("PROFILE ERRORS ",errors)
	quit(errors)
