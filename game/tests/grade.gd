extends SceneTree
var ui
var errors=0
func _init(): run.call_deferred()
func check(ok,label):
	if not ok:
		errors+=1
		push_error(label)
func snap(label):
	ui.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("FLIGHT_SHOTS")+"/Grade_"+label+".png")
func click(cmd):
	for b in ui.buttons:
		if b[1]==cmd:
			var e=InputEventMouseButton.new()
			e.position=b[0].get_center()
			e.button_index=MOUSE_BUTTON_LEFT
			e.pressed=true
			ui._input(e)
			e.pressed=false
			ui._input(e)
			return
	check(false,"button "+cmd)
func run():
	ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	ui.set_physics_process(false)
	ui.open_data(ui.template(0,1,false))
	ui.d.strips=[[200,0,0,0,0],[300,-22,-22,0,0],[200,0,0,0,0],[500,0,-24,0,0],[500,-24,0,0,0],[700,0,0,140,0],[ui.total-2540,0,0,0,0]]
	ui.rebuild()
	await snap("start")
	click("grades")
	await snap("panel")
	click("num5")
	ui.name_box.text="850"
	ui.apply_dialog()
	await snap("edit")
	click("apply")
	check(ui.d.grade.length==850,"length")
	await snap("edit")
	click("tool6")
	ui.preview_jump(1200)
	await snap("hill")
	check(ui.preview.hill.eligible and ui.preview.hill.b-ui.preview.hill.a==1000,"joined")
	click("arc_rule")
	await snap("rule")
	click("arc_rule")
	check(not ui.preview.hill.eligible,"ban")
	var d=JSON.parse_string(JSON.stringify(ui.d))
	ui.open_data(d)
	ui.act("tool6")
	ui.preview_jump(1200)
	check(not ui.preview.hill.eligible,"reload")
	ui.act("arc_rule")
	ui.preview_jump(340)
	check(not ui.preview.hill.eligible,"short")
	ui.act("arc_rule")
	check(ui.preview.hill.eligible,"override short")
	ui.act("arc_rule")
	ui.act("arc_rule")
	ui.preview_jump(1780)
	print(ui.preview.paths.map(func(r):return r.status))
	await snap("arcs")
	ui.launch(true)
	var m=ui.model
	for j in 500:
		if m.x>=310: break
		ui.advance()
	check(not m.sliding and m.vx>750,"short hill speed")
	while m.x<1200 and not ui.ended(): ui.advance()
	check(m.sliding,"long slide")
	ui.playing.refresh()
	await snap("slide")
	while m.x<1780 and not ui.ended(): ui.advance()
	check(m.boost_left>0,"carry")
	m.press()
	for i in 150:
		if not m.air or ui.ended(): break
		ui.advance()
	var predicted=ui.preview.paths[2].points.back().x
	print(predicted," vs ",m.x)
	check(not m.fail and not m.air and not ui.preview.paths[2].failed,"land safely")
	check(absf(predicted-m.x)<20,"landing")
	ui.back()
	ui.d.strips[3][3]=80
	ui.rebuild()
	check(not ui.grade_model().hills[1].eligible,"gap breaks slope")
	ui.d.strips[3][3]=0
	ui.rebuild()
	ui.preview_jump(1780)
	ui.act("arc_delay")
	ui.name_box.text=".38"
	ui.apply_dialog()
	check(ui.preview.delay==.38,"delay")
	ui.act("run_free")
	ui.launch(true)
	ui.model.steer(1)
	for i in 290: ui.advance()
	check(ui.model.x>0,"free")
	ui.back()
	ui.open_data(ui.template(0,1,true))
	ui.act("tool6")
	ui.d.planet={"gravity":2.0,"zones":[]}
	ui.preview_jump(500)
	check(absf(ui.jump_arc.back().x-500-ui.speed*.6)<18,"high gravity")
	ui.d.planet={"gravity":1.0,"zones":[{"kind":2,"a":0.0,"b":5.0,"v":1.2}]}
	ui.rebuild()
	check(ui.preview.paths[0].points.back().x<ui.preview.paths[1].points.back().x,"ice approach")
	ui.d.planet.zones=[]
	ui.d.grade=ui.GradeRun.DEFAULT.duplicate(true)
	ui.d.grade.drop=300
	ui.d.strips=[[1200,-10,-10,0,0],[ui.total-1200,0,0,0,0]]
	ui.rebuild()
	check(not ui.grade_model().hills[0].eligible,"low drop")
	ui.d.grade.drop=100
	check(not ui.grade_model().hills[0].eligible,"low angle")
	ui.d.grade.angle=8
	check(ui.grade_model().hills[0].eligible,"custom angle")
	print("GRADE errors ",errors)
	quit(errors)
