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
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Passages_"+label+".png")

func advance(m,n):
	for i in n: m.step()
	check(not m.fail,"motion "+m.fail)

func start(x,y):
	var m=ui.grade_model()
	m.clock.elapsed=0
	m.x=x
	m.y=y
	m.part=m.track.index(x)
	m.steer(1)
	m.spawn_on_surface()
	return m

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var d=ui.template(0,1,false)
	d.strips=[[650,0,0,500,0],[34850,0,0,0,0]]
	d.ledges=[{"x":670,"y":-240,"width":500,"depth":100,"one_way":false,"effects":{"4":{"v":.75},"shield":true}}]
	ui.open_data(d)
	ui.list_objects()
	var m=start(900,-240)
	advance(m,30)
	check(m.x<=1120.01,"original cliff wall")
	ui.selected=ui.d.ledges[0]
	ui.act("ledge_path")
	check(ui.d.ledges.size()==2,"create")
	ui.act("undo")
	check(ui.d.ledges.size()==1,"undo")
	ui.list_objects()
	ui.selected=ui.d.ledges[0]
	ui.act("ledge_path")
	ui.adjust(ui.ledges.properties(ui,ui.selected)[4],0,540)
	var file="user://passages_"+str(OS.get_process_id())+".json"
	check(ui.Catalog.store(file,ui.d),"save")
	ui.open_data(ui.Catalog.fetch(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	ui.list_objects()
	ui.free_preview=true
	ui.selected=ui.d.ledges[1]
	check(ui.selected.underpass and ui.selected.x==1150 and ui.selected.exit_width==540,"reload")
	await snap("edit")
	ui.act("ledge_test")
	check(ui.playing!=null and ui.model.support!=null,"lower test")
	advance(ui.model,10)
	ui.playing.refresh()
	await snap("play")
	ui.back()
	ui.act("tool6")
	ui.preview.pick(ui,2600,-240)
	check(ui.preview.paths[0].points.size()>0 and ui.preview.left_paths[0].points.size()>0,"jump preview")
	ui.act("tool0")
	m=start(900,-240)
	advance(m,80)
	check(m.support!=null and m.support.id==1 and m.x>1600 and m.y==-240,"pass beneath after crack")
	m.steer(0)
	m.press()
	advance(m,30)
	check(m.ceiling_hits>0 and m.y<0,"ceiling")
	m.steer(1)
	advance(m,145)
	check(m.y==-240 and m.x<=2920.01 and m.x>2910,"closed end")
	m.press()
	advance(m,80)
	check(m.y==0 and m.x>3100 and not m.air,"rejoin")
	m=start(1200,0)
	advance(m,200)
	check(m.y==0 and m.x>3000 and not m.air,"upper")
	m=start(1700,-240)
	m.steer(-1)
	advance(m,75)
	check(m.x<1100 and m.y==-240,"return")
	m=start(900,-240)
	m.steer(0)
	for i in 180: m.step()
	check(m.fail=="CLIFF_FALL","miss still fatal")
	# Drop from the upper lip, brake, then run out before the rescue pad breaks.
	ui.d.ledges[0].y=-340
	ui.d.ledges[1].y=-340
	ui.rebuild()
	m=start(600,0)
	advance(m,27)
	m.steer(0)
	advance(m,25)
	check(m.support!=null and m.y==-340,"catch actual fall")
	m.steer(1)
	advance(m,170)
	check(m.x>2450 and m.y==-340 and m.ledge_field.blocks[0].gone,"escape after fall")
	m.press()
	advance(m,12)
	m.press()
	advance(m,85)
	check(not m.air and m.y==0 and m.x>3000,"double jump rejoin")
	# A descending roof meets the lower deck before the authored jump window.
	ui.d.strips=[[650,0,0,500,0],[1000,0,0,0,0],[900,-25,-25,0,0],[32950,0,0,0,0]]
	ui.d.ledges[1].exit_width=40
	ui.rebuild()
	ui.list_objects()
	ui.selected=ui.d.ledges[1]
	ui.frame_run()
	ui.note="하단 길   ·   경사면 자동 개방   ·   오른쪽으로 이동"
	await snap("side_edit")
	ui.act("ledge_test")
	ui.model.steer(1)
	advance(ui.model,48)
	ui.playing.refresh()
	await snap("side_play")
	ui.back()
	m=start(900,-340)
	advance(m,260)
	check(m.x>3300 and not m.air and not m.support,"walk out from crack without a jump")
	m=start(1500,0)
	advance(m,200)
	check(m.x>3300 and not m.air,"upper slope still traversable")
	m=start(2740,-340)
	m.steer(-1)
	advance(m,81)
	check(m.x<2000 and m.y==-340,"return under narrowing roof")
	ui.act("tool6")
	ui.preview.pick(ui,2720,-340)
	check(ui.preview.paths[0].points.size()>0 and ui.preview.left_paths[0].points.size()>0,"preview over cutout")
	ui.act("tool0")
	ui.d.strips=[[650,0,0,500,0],[34850,0,0,0,0]]
	ui.rebuild()
	ui.list_objects()
	ui.selected=ui.d.ledges[1]
	ui.act("ledge_path")
	check(ui.d.ledges.size()==3 and ui.d.ledges[2].x==2950,"chain")
	m=start(1700,-340)
	advance(m,165)
	check(m.support!=null and m.support.id==2 and m.x>3200,"walk across connected passages")
	ui.selected=ui.d.ledges[1]
	ui.act("ledge_effects")
	ui.fx_panel.action(ui,"up_exit")
	ui.fx_panel.action(ui,"save_fx")
	m=start(2930,-340)
	check(m.ledge_field.jump_exit(ui.d.ledges[1],2930),"optional upward exit")
	ui.d.ledges[1].effects={"0":{"v":.5,"height":800},"1":{"style":1,"v":250,"w":3,"calm":1,"height":800}}
	ui.rebuild()
	ui.list_objects()
	m=start(1800,0)
	check(not m.ledge_field.zone(m,"0") and not m.ledge_field.zone(m,"1"),"roof isolates upper path")
	m=start(1800,-340)
	check(m.ledge_field.zone(m,"0")!=null and m.ledge_field.zone(m,"1")!=null,"lower field")
	m.steer(0)
	m.press()
	for tick in 70:
		m.step()
		var screen=(m.y-m.camera.base)/m.zoom_out
		check(screen>=-21 and screen<800,"camera frames lower jump")
	check(m.ceiling_hits>0,"low gravity still respects ceiling")
	ui.act("atlas")
	ui.atlas.set_zoom(ui.world(1600,-340,ui.atlas.AREA,true),7)
	ui.atlas.cursor=ui.world(1800,-360,ui.atlas.AREA,true)
	await snap("atlas")
	ui.atlas.active=false
	ui.d.ledges[1].effects={"blink":{"show":.5,"hide":4,"delay":0,"warning":.2}}
	ui.rebuild()
	m=start(1800,-340)
	m.steer(0)
	for tick in 180: m.step()
	check(m.fail=="CLIFF_FALL","blink floor cannot drag camera down forever")
	print("PASSAGES errors ",errors)
	quit(errors)
