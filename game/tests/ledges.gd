extends SceneTree

var ui
var errors=0
func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func click(pos,down):
	var e=InputEventMouseButton.new()
	e.position=pos
	e.pressed=down
	e.button_index=MOUSE_BUTTON_LEFT
	ui._input(e)

func drag(a,b):
	click(a,true)
	var e=InputEventMouseMotion.new()
	e.position=b
	ui._input(e)
	click(b,false)

func screen(x,y):
	return ui.world(x,y,ui.main_rect(),false)

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	for fast in [false,true]:
		ui.open_data(ui.template(0,1,fast))
		ui.act("new")
		ui.act("time75")
		ui.list_objects()
		check(not ui.d.has("ledges"),"legacy")
		ui.act("tool"+str(ui.tools.find("독립 지형")))
		drag(screen(1000,400),screen(400,250))
		var b=ui.selected
		check(b.x==400 and b.width==600 and b.depth==150 and b.y==400 and not b.one_way,"create")
		drag(screen(600,320),screen(700,350))
		check(b.x==500 and b.y==430,"offset move")
		drag(screen(1100,355),screen(1300,355))
		drag(screen(900,280),screen(900,250))
		drag(screen(500,340),screen(400,340))
		check(b.x==400 and b.width==900 and b.depth==180,"grips")
		ui.act("ledge_copy")
		ui.act("ledge_top")
		check(ui.d.ledges.size()==2 and not b.one_way and ui.selected.one_way,"independent")
		ui.props()
		ui.act("value1")
		ui.name_box.text="740"
		ui.apply_dialog()
		check(ui.selected.y==740,"numeric")
		await process_frame
		if DisplayServer.get_name()!="headless" and OS.get_environment("FLIGHT_SHOTS")!="":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/ledges.png")
		var file="user://ledges_test_"+str(OS.get_process_id())+".json"
		check(ui.Catalog.store(file,ui.d),"write")
		ui.open_data(ui.Catalog.fetch(file))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		ui.list_objects()
		check(ui.d.ledges.size()==2 and ui.d.ledges[1].one_way and ui.d.ledges[1].y==740,"roundtrip")
		drag(screen(800,700),screen(800,700))
		ui.act("delete")
		check(ui.d.ledges.size()==1,"delete")
		ui.act("undo")
		check(ui.d.ledges.size()==2,"undo")
		var end=ui.run_width(60,fast)
		ui.d.ledges[0].x=end-80
		ui.d.ledges[1].x=end+300
		ui.resize_run(60)
		check(ui.d.ledges.size()==1 and ui.d.ledges[0].width==80,"crop")
		ui.resize_run(75)
		check(ui.d.ledges.size()==2 and ui.d.ledges[0].width==900,"restore")
	print("LEDGES errors ",errors)
	quit(errors)
