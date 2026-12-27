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
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Effects_"+label+".png")

func setup(fx,upper={},fast=false):
	var d=ui.template(0,1,fast)
	d.ledges=[{"x":200,"width":2000,"y":400,"depth":50,"one_way":true,"effects":fx},
		{"x":200,"width":2000,"y":1200,"depth":60,"one_way":true,"effects":upper}]
	ui.open_data(d)
	ui.list_objects()
	var m=ui.grade_model()
	m.x=1200
	m.y=400
	m.clock.elapsed=0
	m.steer(0)
	m.spawn_on_surface()
	return m

func advance(m,n):
	for i in n: m.step()

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var panel=ui.fx_panel
	var m=setup({})
	ui.selected=ui.d.ledges[0]
	ui.act("ledge_effects")
	for k in [0,1,2,3,4,5,6,7]: panel.action(ui,"toggle"+str(k))
	check(not panel.draft.has("4") and not panel.draft.has("5"),"exclusive")
	panel.action(ui,"shield")
	await snap("settings")
	panel.action(ui,"field0")
	ui.name_box.text="0.64"
	ui.apply_dialog()
	panel.action(ui,"save_fx")
	check(ui.selected.effects["0"].v==.64 and ui.selected.effects.shield,"apply")
	ui.act("ledge_copy")
	ui.selected.effects["0"].v=.4
	check(ui.d.ledges[0].effects["0"].v==.64,"copy")
	ui.act("undo")
	ui.list_objects()
	check(ui.d.ledges.size()==2 and ui.d.ledges[0].effects["0"].v==.64,"undo")
	var file="user://effects_"+str(OS.get_process_id())+".json"
	check(ui.Catalog.store(file,ui.d),"save")
	ui.open_data(ui.Catalog.fetch(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	check(ui.d.ledges[0].effects["0"].v==.64,"reload")
	for fast in [false,true]:
		m=setup({"0":{"v":.5,"height":380}},{"1":{"v":230,"style":1,"w":3,"calm":1,"height":410}},fast)
		m.now=1
		m.clock.elapsed=1000000
		check(m.course.jump_height==540 and m.wind_velocity()==0,"lower gravity")
		m.y=1200
		m.spawn_on_surface()
		check(m.course.jump_height==270 and m.wind_velocity()<-200,"upper wind")
		m=setup({"2":{"v":1.0}},{},fast)
		m.steer(1)
		advance(m,20)
		m.steer(0)
		var at=m.x
		advance(m,10)
		check(m.x>at+20,"ice drift")
		m=setup({"3":{"v":1.4}},{},fast)
		advance(m,12)
		check(m.air and m.y>550 and m.available()==1,"geyser")
		m=setup({"4":{"v":.25}},{},fast)
		advance(m,20)
		check(m.ledge_field.blocks[0].gone and m.air and m.y<400,"crust")
		advance(m,60)
		check(m.y==0 and not m.air,"fall onto base")
		for k in ["5","6"]:
			m=setup({k:{"style":1,"v":180,"w":.5}},{},fast)
			advance(m,45)
			check(m.y==(580 if k=="5" else 220) and m.support!=null,"ride "+k)
		m=setup({"7":{"style":0,"v":500,"w":140}},{},fast)
		advance(m,36)
		check(m.fail=="LAVA","lava")
		m=setup({"6":{"v":180,"w":.8,"style":0}},{"shield":true},fast)
		ui.model=m
		ui.probe_meteor()
		advance(m,60)
		check(not m.fail and m.y==220,"shield on moving course")
		m=setup({},{"shield":true,"4":{"v":.05}},fast)
		ui.model=m
		m.ledge_field.blocks[1].touch=0
		ui.probe_meteor()
		advance(m,220)
		check(m.fail=="METEOR","collapse exposes lower layer")
		m=setup({},{"shield":true},fast)
		ui.model=m
		ui.probe_meteor()
		check(m.skyfall.active[0].surface=="LEDGE_1","shield")
		var clone=m.fork_motion()
		check(clone.support==clone.ledge_field.blocks[0].floor and clone.support!=m.support,"forecast isolation")
		advance(m,160)
		check(not m.fail and not m.skyfall.active,"protected")
		m=setup({},{"shield":false},fast)
		ui.model=m
		ui.probe_meteor()
		advance(m,240)
		check(m.fail=="METEOR","unprotected")
	ui.open_data(ui.template(0,1,false))
	ui.list_objects()
	ui.act("tool7")
	ui.act("ledge_demo")
	ui.list_objects()
	check(ui.d.ledges.size()==8,"demo")
	await snap("edit")
	ui.act("atlas")
	ui.atlas.set_zoom(ui.world(40,790,ui.atlas.AREA,true),11)
	await snap("atlas")
	ui.atlas.active=false
	ui.act("tool6")
	for b in ui.d.ledges:
		ui.preview.pick(ui,b.x+b.width/2,b.y)
		check(ui.preview.source==b and not ui.preview.paths[0].points.is_empty(),"jump "+str(b.y))
		if b==ui.d.ledges[6]: await snap("jump")
	ui.act("tool0")
	for i in 8:
		ui.selected=ui.d.ledges[i]
		ui.act("ledge_test")
		check(ui.playing!=null,"test start")
		advance(ui.model,8)
		ui.playing.refresh()
		if i==6:
			ui.probe_meteor()
			advance(ui.model,10)
			ui.playing.refresh()
			await snap("play")
		ui.back()
	print("EFFECTS errors ",errors)
	quit(errors)
