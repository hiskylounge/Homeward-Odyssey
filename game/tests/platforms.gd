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
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Platforms_"+label+".png")

func setup(fx,riding=true,solid=false):
	var d=ui.template(0,1,false)
	d.ledges=[{"x":600,"width":600,"y":400,"depth":50,"one_way":not solid,"effects":fx}]
	ui.open_data(d)
	ui.list_objects()
	var m=ui.grade_model()
	m.x=900 if riding else 100
	m.y=400 if riding else 0
	m.clock.elapsed=0
	m.steer(0)
	m.spawn_on_surface()
	return m

func advance(m,n):
	for i in n: m.step()
	check(not m.fail,"motion "+m.fail)

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var panel=ui.fx_panel
	var m=setup({})
	ui.selected=ui.d.ledges[0]
	ui.act("ledge_effects")
	for k in ["4","move","blink"]: panel.action(ui,"toggle"+k)
	check(not panel.draft.has("4"),"exclusive")
	await snap("defaults")
	panel.action(ui,"field1")
	ui.name_box.text="300"
	ui.apply_dialog()
	panel.action(ui,"ride")
	panel.action(ui,"loop")
	panel.action(ui,"field6")
	ui.name_box.text="1"
	ui.apply_dialog()
	await snap("settings")
	panel.action(ui,"save_fx")
	var file="user://platforms_"+str(OS.get_process_id())+".json"
	check(ui.Catalog.store(file,ui.d),"save")
	ui.open_data(ui.Catalog.fetch(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	var row=ui.d.ledges[0]
	check(row.effects.move.dy==300 and row.effects.move.ride and not row.effects.move.loop and row.effects.blink.delay==1,"reload")
	ui.free_preview=true
	ui.list_objects()
	ui.act("tool6")
	ui.preview.pick(ui,900,400)
	check(not ui.preview.paths[0].points.is_empty(),"preview")
	ui.act("arc_wait")
	ui.name_box.text="1"
	ui.apply_dialog()
	for direction in [ui.preview.paths,ui.preview.left_paths]:
		check(direction[0].points[0].distance_to(Vector2(1060,520))<.1,"wait on moving deck")
	await snap("wait")
	ui.act("arc_wait")
	ui.name_box.text="2.2"
	ui.apply_dialog()
	check(ui.preview.paths[0].failed and ui.preview.paths[0].points.is_empty(),"blink before launch")
	ui.preview.wait_seconds=0
	ui.act("tool0")
	ui.selected=row
	ui.act("ledge_test")
	check(ui.model.support!=null,"isolated")
	advance(ui.model,100)
	ui.playing.refresh()
	await snap("play")
	ui.back()
	var z=panel.platform_defaults("move")
	m=setup({"move":z})
	advance(m,60)
	check(absf(m.x-1100)<.01 and m.support!=null,"carry")
	var copy=ui.grade_model()
	copy.ledge_field.copy_state(m.ledge_field)
	check(copy.ledge_field.blocks[0].floor.left==m.support.left and copy.ledge_field.elapsed==m.ledge_field.elapsed,"clone")
	advance(m,75)
	check(absf(m.x-1300)<.01,"pause")
	advance(m,75)
	check(absf(m.x-1100)<.01,"reverse")
	m.press()
	advance(m,5)
	check(m.air and not m.support and absf(m.x-1100)<.01,"jump")
	z.ride=true
	z.loop=false
	z.dx=-300
	z.dy=400
	m=setup({"move":z},false,true)
	advance(m,60)
	check(m.ledge_field.blocks[0].floor.left==600,"wait for rider")
	m.x=900
	m.y=400
	m.spawn_on_surface()
	advance(m,60)
	check(absf(m.x-780)<.01 and absf(m.y-560)<.01,"diagonal")
	advance(m,180)
	check(absf(m.x-600)<.01 and absf(m.y-800)<.01,"one way stop")
	z.dx=0
	z.dy=-200
	m=setup({"move":z})
	advance(m,30)
	check(absf(m.y-300)<.01,"vertical")
	var blink=panel.platform_defaults("blink")
	m=setup({"blink":blink},true,true)
	var b=m.ledge_field.blocks[0]
	advance(m,100)
	check(b.warning>0 and not b.gone,"warning")
	advance(m,24)
	check(b.gone and m.air and not m.support and m.y<400,"fall")
	advance(m,60)
	check(not b.gone and m.ledge_field.floor_between(900,450,350)==b.floor,"reappear")
	blink.delay=1
	m=setup({"blink":blink,"move":panel.platform_defaults("move")},false)
	b=m.ledge_field.blocks[0]
	advance(m,30)
	check(b.gone and not m.ledge_field.floor_between(900,450,350),"delayed")
	advance(m,40)
	check(not b.gone and b.floor.left>800,"move while hidden")
	print("PLATFORMS errors ",errors)
	quit(errors)
