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
	# Fresh launch, navigate to the second five-second section.
	var right=InputEventKey.new()
	right.keycode=KEY_RIGHT
	right.pressed=true
	ui._input(right)
	await snap("flat")
	check(ui.section==1 and not ui.descents,"initial flat map")
	click("grades")
	await snap("generate")
	check(ui.grades.sample,"sample on for an untouched map")
	click("apply")
	await snap("generated")
	check(ui.descents.size()==1 and ui.grades.count_enabled(ui.descents)==1,"one default hill")
	check(ui.descents[0].a>3000 and ui.descents[0].b<6000 and ui.run_length==36000,"section two")
	click("part")
	var trial=ui.model
	var slid=false
	for frame in 400:
		if trial.x>6000: break
		ui.advance()
		if trial.sliding:
			check(trial.x>ui.descents[0].a,"slide on generated hill")
			slid=true
	check(slid and trial.x>6000 and not trial.fail,"play through hill")
	ui.back()
	await snap("post")
	ui._input(right)
	await snap("next")
	click("grades")
	await snap("next_panel")
	click("sample")
	await snap("second")
	click("apply")
	check(ui.descents.size()==2 and ui.run_length==36000,"adjacent sections")
	await snap("adjacent")
	click("grades")
	await snap("all")
	click("all_flat")
	await snap("all_on")
	click("apply")
	check(ui.descents.size()==12 and ui.run_length==36000,"all twelve")
	await snap("filled")
	click("grades")
	await snap("remove")
	click("remove")
	await snap("removing")
	click("apply")
	check(ui.descents.size()==11 and ui.run_length==36000,"remove only current")
	ui.act("undo")
	ui.act("undo")
	ui.act("undo")
	ui.section=1
	await snap("restored")
	click("undo")
	check(not ui.descents and ui.section==1,"undo")
	await snap("undo")
	click("grades")
	await snap("off")
	check(not ui.grades.sample,"retain edited map")
	click("apply")
	check(not ui.descents,"settings only")
	ui.open_data(ui.template(0,1,true))
	ui.section=11
	ui.act("grades")
	await snap("fast")
	click("apply")
	check(ui.descents.size()==1 and ui.run_length==57600 and absf(ui.model.track.parts.back().end)<.001,"fast last section")
	ui.open_data(ui.template(0,1,false))
	ui.d.strips=[[200,0,0,0,0],[300,-22,-22,0,0],[200,0,0,0,0],[500,0,-24,0,0],[500,-24,0,0,0],[700,0,0,140,0],[ui.total-2540,0,0,0,0]]
	ui.rebuild()
	await snap("start")
	click("grades")
	await snap("panel")
	click("num5")
	await snap("dialog")
	ui.name_box.text="1100"
	click("apply")
	await snap("draft")
	click("apply")
	await snap("blocked")
	check(ui.grades.count_enabled(ui.descents)==0 and ui.d.grade.length==1100,"map disabled")
	check(ui.save(),"save")
	var group=ui.group
	ui.open_data(ui.Catalog.fetch(ui.Catalog.variant(group,false)),group)
	check(ui.d.grade.length==1100 and not ui.grade_model().hills[1].eligible,"reload applied settings")
	ui.launch(true)
	for frame in 360:
		if ui.model.x>=1200: break
		ui.advance()
	check(ui.model.x>=1200 and not ui.model.sliding and ui.model.vx>750,"disabled slide keeps acceleration")
	ui.back()
	await snap("reload")
	click("grades")
	await snap("change")
	click("num5")
	await snap("dialog")
	ui.name_box.text="850"
	click("apply")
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
	check(not ui.preview.hill.eligible and ui.grades.count_enabled(ui.descents)==0,"ban")
	click("grades")
	await snap("reset_rules")
	click("rules")
	await snap("reset_pending")
	check(ui.grades.draft.rules.is_empty() and ui.d.grade.rules.size()==1,"pending reset")
	click("apply")
	check(ui.preview.hill.eligible and ui.preview.hill.rule==0 and not ui.d.grade.rules,"reset refreshes preview")
	ui.act("undo")
	check(ui.d.grade.rules.size()==1,"restore banned rule")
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
	for fast in [true,false]:
		for duration in [60,75,90]:
			ui.open_data(ui.template(0,1,fast))
			ui.resize_run(duration)
			ui.act("grades")
			ui.grades.all_flat=true
			ui.grades.sample=true
			await process_frame
			await RenderingServer.frame_post_draw
			click("apply")
			ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
			ui.grades.inspect_sections(ui)
			check(ui.grades.generated.size()==duration/5 and ui.run_length==ui.total,"all lengths %s %s"%[fast,duration])
	ui.act("grades")
	await snap("clear_all")
	click("remove_all")
	await snap("clear_pending")
	click("apply")
	check(ui.d.strips.size()==1 and ui.run_length==ui.total and not ui.descents,"remove all after reload")
	ui.open_data(ui.template(0,1,false))
	ui.act("grades")
	await snap("custom")
	click("count")
	await snap("count")
	ui.name_box.text="3"
	click("apply")
	await snap("over")
	click("apply")
	check(ui.grades.active and not ui.descents,"overflow must not change map")
	for pair in [["num4","20"],["num5","400"],["num6","100"]]:
		click(pair[0])
		await snap("value")
		ui.name_box.text=pair[1]
		click("apply")
		await snap("values")
	click("apply")
	await snap("three")
	check(ui.descents.size()==3 and absf(ui.descents[0].drop-100)<.001 and ui.descents[0].b-ui.descents[0].a==400 and ui.run_length==36000,"three custom")
	ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
	ui.act("grades")
	await snap("redo")
	check(ui.grades.count==3,"count persisted")
	var original=ui.d.duplicate(true)
	ui.grades.draft.rules=[{"x":1500.0+100,"dir":1,"kind":2}]
	click("each")
	await snap("each")
	click("cell4")
	await snap("start_dialog")
	ui.name_box.text="900"
	click("apply")
	await snap("overlap")
	click("apply")
	check(ui.grades.active and ui.d.strips==original.strips,"overlap blocked")
	for pair in [["cell6","300"],["cell7","175"],["cell5","40"],["cell4","1250"]]:
		click(pair[0])
		await snap("individual_number")
		ui.name_box.text=pair[1]
		click("apply")
		await snap("individual")
	click("apply")
	await snap("each_done")
	check(ui.descents.size()==3 and absf(ui.descents[1].a-1550)<.001 and absf(ui.descents[1].b-1850)<.001 and absf(ui.descents[1].drop-175)<.001,"individual slope")
	check(ui.descents[1].rule==2 and ui.run_length==36000,"slide rule follows hill")
	check(ui.d.strips.slice(1,9)==original.strips.slice(1,9) and ui.d.strips.slice(-9)==original.strips.slice(-9),"neighbors unchanged")
	ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
	ui.act("grades")
	await snap("each_reload")
	click("each")
	await snap("each_restored")
	check(ui.grades.hills[1].angle==40 and ui.grades.hills[1].start==1250,"individual saved")
	click("join1")
	await snap("mixed")
	check(ui.grades.hills[1].start==1050 and ui.grades.hills[2].start==1970,"join one pair")
	click("join_all")
	await snap("joined")
	check(ui.grades.hills[2].start==1650,"all joined")
	click("cell2")
	await snap("width_dialog")
	ui.name_box.text="420"
	click("apply")
	await snap("chain")
	check(ui.grades.hills[1].start==1090 and ui.grades.hills[2].start==1690,"chain follows resize")
	click("apply")
	await snap("chain_map")
	check(ui.d.strips.size()==26 and ui.run_length==36000 and ui.descents[1].rule==2,"joined strips and slide")
	for i in [8,16]:
		var a=ui.model.track.parts[i]
		var b=ui.model.track.parts[i+1]
		check(a.right==b.left and absf(a.end-b.start)<.001 and absf(a.angle(a.right))<.00001 and b.grade==0 and a.change>0 and b.change>0,"continuous valley")
	ui.launch(true)
	ui.model.steer(1)
	for frame in 720:
		if ui.model.x>2600: break
		ui.advance()
	print("join ",ui.model.x," fail ",ui.model.fail," free ",ui.free_preview," dir ",ui.model.direction)
	check(ui.model.x>2600 and not ui.model.fail,"run across both joins")
	ui.back()
	ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
	ui.act("grades")
	await snap("chain_loaded")
	click("each")
	await snap("reload_joins")
	click("join1")
	await snap("split")
	check(ui.grades.hills[1].start==1150 and ui.grades.hills[2].start==1750,"detach preserves next join")
	click("apply")
	check(ui.d.strips.size()==27 and ui.d.strips[9][0]==60,"split adds exactly one flat")
	ui.open_data(original)
	ui.act("grades")
	await snap("spacing_before")
	click("spacing")
	click("sample")
	await snap("spacing_after")
	click("apply")
	check(ui.d.strips.size()==26 and ui.d.hill_plans["0"].gap==0,"uniform zero gap")
	ui.open_data(JSON.parse_string(JSON.stringify(ui.d)))
	ui.act("grades")
	check(ui.grades.generated.has(0) and ui.grades.spacing==0,"uniform zero reload")
	ui.open_data(original)
	ui.act("grades")
	await snap("redo_again")
	click("sample")
	click("less")
	click("inc4")
	await snap("replace")
	click("apply")
	check(ui.descents.size()==2 and absf(ui.descents[0].angle-21)<.001 and ui.run_length==36000,"replace")
	ui.open_data(ui.template(0,1,false))
	ui.d.strips=[[120,0,0,0,0]]+ui.grades.legacy_pattern(1.0)+[[33100,0,0,0,0]]
	ui.rebuild()
	ui.act("grades")
	check(ui.grades.generated==[0],"legacy detected")
	ui.grades.count=1
	ui.grades.sample=true
	await snap("legacy")
	click("apply")
	check(ui.descents.size()==1 and ui.run_length==36000,"legacy replaced")
	ui.d.strips[2][1]+=1
	ui.rebuild()
	ui.act("grades")
	check(ui.grades.generated.is_empty() and 0 not in ui.grades.available,"manual edits protected")
		# Climb in both directions, entering ice at full speed.
	for fast in [false,true]:
		for dir in [1,-1]:
			ui.open_data(ui.template(0,1,fast))
			ui.d.strips=[[2400,20*dir,20*dir,0,0],[ui.total-2400,0,0,0,0]]
			ui.d.planet={"gravity":1.0,"zones":[{"kind":2,"a":0,"b":5,"v":1.3}]}
			ui.rebuild()
			var frozen=ui.grade_model()
			frozen.x=1200
			frozen.momentum=frozen.speed*dir
			frozen.steer(dir)
			for frame in 120: frozen.drive_velocity(1.0/120)
			check(absf(frozen.momentum/frozen.speed-dir*.45)<.001,"ice uphill")
			frozen.steer(-dir)
			for frame in 240: frozen.drive_velocity(1.0/120)
			check(absf(frozen.momentum/frozen.speed+dir*1.35)<.001 and not frozen.sliding,"ice downhill")
	print("GRADE errors ",errors)
	quit(errors)
