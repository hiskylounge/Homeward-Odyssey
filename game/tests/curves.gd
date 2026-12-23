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
	if label!="": root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Curve_"+label+".png")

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
	for fast in [false,true]:
		ui.open_data(ui.template(0,1,fast))
		ui.d.strips=[[ui.total,0,0,0,0]]
		ui.d.items.clear()
		ui.rebuild()
		ui.act("tool1")
		await snap("")
		place(600,0)
		place(1800,420)
		place(2650,0)
		ui.act("tool5")
		tap(pos(1200,210))
		var motion=InputEventMouseMotion.new()
		motion.position=pos(1200,65)
		ui._input(motion)
		tap(motion.position,false)
		var s=ui.model.track.parts[1]
		check(abs(s.height(1200)-65)<1 and abs(s.end-420)<1,"bend")
		ui.act("tool0")
		await snap("")
		place(1800,420)
		await snap("")
		ui.act("round")
		await snap("")
		var parts=ui.model.track.parts
		check(ui.d.strips.size()==6,"round")
		for i in [1,2,3]:
			check(abs(parts[i].angle(parts[i].right)-atan(parts[i+1].grade))<0.0001,"tangent")
		check(abs(parts[4].end)<1,"endpoint")
		ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
		ui.act("tool6")
		await snap("")
		place(1450,200)
		await snap("fast" if fast else "run")
		print(ui.note,ui.jump_arc.size())
		check(ui.jump_arc.size()>10 and ui.note.contains("착지"),"jump")
	print("CURVES ERRORS ",errors)
	quit(errors)
