extends SceneTree

var ui
var errors=0
func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func block(x,y,w,depth,one_way=false):
	return {"x":x,"y":y,"width":w,"depth":depth,"one_way":one_way}

func start(rows,fast=false):
	var data=ui.template(0,1,fast)
	data.ledges=rows
	ui.open_data(data)
	ui.list_objects()
	var m=ui.grade_model()
	m.clock.elapsed=0
	m.steer(0)
	m.spawn_on_surface()
	return m

func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	for fast in [false,true]:
		var pad=block(1000,700,240,50,true)
		pad.effects={"0":{"v":0.5,"height":800}}
		for side in [-1,1]:
			var jump=start([pad],fast)
			jump.x=1239 if side==1 else 1001
			jump.y=700
			jump.spawn_on_surface()
			check(jump.press(),"low gravity launch")
			for frame in 72: jump.step()
			var summit=jump.y
			var screen=(summit-jump.camera.base)/jump.zoom_out
			check(absf(summit-1240)<0.1,"low gravity apex")
			jump.steer(side)
			for frame in 24: jump.step()
			check(jump.course.gravity()==1500 and jump.y<summit-110,"exit gravity field")
			check((jump.y-jump.camera.base)/jump.zoom_out<screen-65,"visible fall after exit")
		var m=start([block(400,200,500,200)],fast)
		m.steer(1)
		for i in 60: m.step()
		check(m.x==370 and m.y==0 and not m.fail,"left face")
		m.press()
		for i in 35: m.step()
		m.steer(0)
		for i in 40: m.step()
		check(m.support!=null and m.y==200 and m.available()==2,"solid landing")
		m.steer(1)
		for i in 100: m.step()
		check(not m.support and m.y==0 and not m.air,"walk off")
		m.steer(-1)
		for i in 120: m.step()
		check(m.x==930 and m.y==0 and not m.fail,"right face")
		m=start([block(0,260,500,40)],fast)
		m.press()
		for i in 10: m.step()
		check(m.vy<0 and m.peak<70 and m.available()==1,"ceiling")
		for i in 30: m.step()
		check(not m.air and m.y==0,"ceiling return")
		m=start([block(0,210,500,70,true),block(0,430,500,100,true)],fast)
		for h in [210,430]:
			m.press()
			for i in 75: m.step()
			check(m.support!=null and m.y==h and m.jumps==0,"jump through and land")
		m=start([block(200,150,250,150,true)],fast)
		m.steer(1)
		for i in 60: m.step()
		check(m.x>450 and m.y==0,"one way side")
		m=start([block(0,475,400,15,true)],fast)
		m.press()
		for i in 36: m.step()
		m.press()
		for i in 70: m.step()
		check(m.y==475 and m.support!=null,"double jump")
		m=start([block(0,200,500,90,true),block(500,200,500,90)],fast)
		m.press()
		for i in 70: m.step()
		m.steer(1)
		for i in 55: m.step()
		check(m.y==200 and m.support!=null and not m.air,"seam")
	start([block(150,1100,430,60),block(780,1360,450,100),block(340,1600,390,50,true),block(880,1840,410,70),block(400,2080,430,60,true)])
	ui.act("run_free")
	ui.selected=ui.d.ledges[1]
	ui.act("ledge_test")
	var player=ui.model
	check(ui.playing!=null and player.y==1360 and player.support!=null,"selected start")
	for i in 20: player.step()
	ui.playing.refresh()
	await process_frame
	if DisplayServer.get_name()!="headless" and OS.get_environment("FLIGHT_SHOTS")!="":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/ledge_play.png")
	player.steer(1)
	for i in 160:
		player.step()
		var screen_y=ui.playing.world(player.x,player.y).y
		check(screen_y>=150 and screen_y<=1050,"follow descent")
	check(not player.fail and player.y==0 and not player.air,"high fall")
	ui.back()
	ui.act("run_auto")
	ui.act("play")
	check(ui.model.ledge_field.blocks.size()==5 and ui.model.direction==1,"auto setup")
	ui.back()
	for fast in [false,true]:
		ui.open_data(ui.template(0,1,fast))
		ui.act("tool"+str(ui.tools.find("독립 지형")))
		ui.act("ledge_example")
		check(ui.d.ledges.size()==6 and ui.free_preview,"example")
		ui.act("ledge_example")
		check(ui.d.ledges.size()==6,"avoid overwriting")
		ui.act("part")
		var m=ui.model
		m.clock.elapsed=0
		for b in ui.d.ledges:
			var goal=b.x+b.width/2
			m.steer(signi(roundi(goal-m.x)))
			check(m.press(),"sample launch")
			for j in 72:
				if absf(m.x-goal)<m.speed/60: m.steer(0)
				m.step()
				var py=ui.playing.world(m.x,m.y).y
				check(py>=150 and py<=1050,"ascent in frame")
			check(m.support!=null and m.y==b.y,"sample landing "+str(b.y))
		check(m.camera.base>600,"camera climbed")
		ui.playing.refresh()
		await process_frame
		if not fast and DisplayServer.get_name()!="headless" and OS.get_environment("FLIGHT_SHOTS")!="":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/ledge_summit.png")
		ui.back()
		ui.act("undo")
		check(not ui.d.has("ledges"),"sample undo")
	print("LEDGE PLAY errors ",errors)
	quit(errors)
