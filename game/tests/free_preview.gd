extends SceneTree
const Manual=preload("res://modes/run/free_run.gd")
const Course=preload("res://data/run_01.tres")
var errors=0

func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		push_error(label)
		errors+=1

func advance(m,n,dir):
	m.steer(dir)
	for i in n: m.step()

func sample(strips):
	var track=Manual.Track.new({"id":"probe","seconds":1,"strips":strips})
	var m=Manual.new(Course,false,track)
	m.finish_x=track.length
	m.clock.elapsed=0
	return m

func key(code,down):
	var event=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func click(ui,action):
	for button in ui.buttons:
		if button[1]!=action: continue
		var event=InputEventMouseButton.new()
		event.position=button[0].get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=true
		ui._input(event)
		event.pressed=false
		ui._input(event)
		return
	check(false,action)

func snap(ui,label):
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	if OS.get_environment("FLIGHT_SHOTS"):
		root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/"+label+".png")

func run():
	var m=sample([[1200,0,0]])
	advance(m,100,-1)
	check(m.x==0 and not m.clock.result,"start boundary and no timeout")
	advance(m,30,1)
	advance(m,60,0)
	check(abs(m.x-300)<.01,"stop")
	m.press()
	advance(m,36,1)
	check(abs(m.y-Course.jump_height)<.01 and m.press() and not m.press(),"jump height and double")
	advance(m,15,-1)
	check(m.x<520 and m.facing==-1,"reverse in air")
	advance(m,120,0)
	check(not m.air and m.jumps==0,"vertical landing")
	advance(m,120,1)
	check(m.clock.result.get("success",false) and m.x==1200,"finish")
	m=sample([[400,0,0,0,100],[400,0,0,0,-100],[1500,0,0]])
	advance(m,120,1)
	check(m.x<400 and not m.fail,"step blocks without push")
	m.press()
	advance(m,80,1)
	advance(m,50,-1)
	check(m.x>800 and not m.air,"reverse step")
	m.press()
	advance(m,80,-1)
	check(m.x<400 and not m.air and not m.fail,"jump back")
	m=sample([[500,0,0,300,0],[1300,0,0]])
	advance(m,40,1)
	m.press()
	advance(m,76,1)
	check(m.part==1 and not m.air,"cross gap")
	m.press()
	advance(m,76,-1)
	check(m.part==0 and not m.air,"return over gap")
	advance(m,24,1)
	advance(m,120,0)
	check(m.fail=="CLIFF_FALL","gap death")
	var ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	var maps=[ui.template(0,1,false)]
	for path in OS.get_cmdline_user_args():
		maps.append(JSON.parse_string(FileAccess.get_file_as_string(path)))
	for data in maps:
		ui.open_data(data)
		var original=ui.d.duplicate(true)
		ui.act("run_auto")
		ui.act("play")
		var auto=ui.model
		for i in 210: ui.advance()
		check(auto.x>0 and auto.finish_x==ui.total and auto.direction==1,"AUTO start")
		ui.back()
		ui.act("run_free")
		ui.act("play")
		m=ui.model
		advance(m,210,0)
		check(m.x==0 and m.track.layout==auto.track.layout,"FREE same layout")
		advance(m,30,1)
		advance(m,10,-1)
		ui.playing.refresh()
		check(m.x>0 and m.x<400,"move "+data.id)
		if m.obstacles.items:
			var o=m.obstacles.items[0]
			m.x=o.right+100
			m.part=m.track.index(m.x)
			m.y=m.track.parts[m.part].height(m.x)
			advance(m,1,1)
			advance(m,60,-1)
			check(m.fail=="OBSTACLE","reverse obstacle "+data.id)
		ui.back()
		ui.section=3
		ui.act("part")
		check(ui.model.x>0 and ui.model.finish_x==ui.total,"section")
		ui.back()
		check(original==ui.d,"unchanged")
		print("Compared ",data.id," fast=",data.fast_speed)
	if DisplayServer.get_name()!="headless":
		await snap(ui,"free_editor")
		click(ui,"run_auto")
		check(not ui.free_preview,"AUTO button")
		click(ui,"run_free")
		check(ui.free_preview,"FREE button")
		click(ui,"play")
		for i in 180: ui._physics_process(0)
		key(KEY_D,true)
		for i in 31: ui._physics_process(0)
		key(KEY_D,false)
		check(ui.model.x>250,"D key")
		var before=ui.model.x
		key(KEY_LEFT,true)
		for i in 10: ui._physics_process(0)
		key(KEY_LEFT,false)
		check(ui.model.x<before,"left key")
		await snap(ui,"free_play")
		key(KEY_SPACE,true)
		ui._physics_process(0)
		key(KEY_SPACE,false)
		check(ui.model.jumps==1,"Space")
		key(KEY_ESCAPE,true)
		key(KEY_ESCAPE,false)
		check(not ui.playing,"Esc")
	ui.d.review=2
	ui.act("play")
	ui.model.x=ui.total-1
	ui.model.clock.elapsed=0
	ui.model.steer(1)
	ui.advance()
	ui.back()
	check(ui.d.review==2,"FREE cannot approve AUTO")
	print("FREE checks failed: ",errors)
	quit(int(errors>0))
