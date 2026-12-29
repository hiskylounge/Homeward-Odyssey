extends SceneTree
# Exercise the real menu, save file, map registry, and every action mode.
const Main=preload("res://campaign/main.gd")
const Planner=preload("res://modes/flight/planner.gd")
var modes={}
var errors=0

func check(ok,reason):
	if not ok:
		printerr("FAIL ",reason)
		errors+=1

func _init():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	run.call_deferred()

func play(p):
	var inputs=[]
	modes[p.map_id]=modes.get(p.map_id,0)+1
	if p.map_id.ends_with("_TRIAL"): check(p.d.duration==15,"duration "+p.map_id)
	if p.d.mode==0:
		p.model.steer(1)
		if not p.free_preview:
			p.run_path()
			inputs=p.check_path
	else:
		inputs=Planner.plan(p.runtime,p.cfg.values,false,1 if p.d.mode==2 else 0)
	var marks=[1450,2220,10340,15530] if p.map_id=="RUN_050_N" else [9030,21090,23050,25500,27000,27440,31140]
	var follow=-1
	var weather=0
	var dodge=[]
	var index=0
	while not p.ended() and p.tick<9000:
		if p.free_preview:
			var m=p.model
			# Finish a suspended prediction between simulated ticks. This keeps the
			# meteor planner independent of CPU load without changing any map data.
			if m.skyfall and m.skyfall.worker and not m.skyfall.worker.done:
				m.skyfall.worker.deadline=0
				m.skyfall.forecast_tick.emit()
			while m.skyfall and weather<m.skyfall.logbook.size():
				var event=m.skyfall.logbook[weather]
				weather+=1
				if event.event=="spawn":
					dodge.clear()
					for offset in event.route: dodge.append(p.tick+offset)
			if p.tick==follow or p.tick in dodge:
				m.press()

			if marks and m.x>=marks[0] and not m.air:
				var mark=marks.pop_front()

				m.press()
				follow=p.tick+(35 if mark in [1450,2220,15530,31140] else 66 if mark in [25500,27440] else 56)
		if index<inputs.size() and p.tick==inputs[index]:
			p.model.press()
			index+=1
		p.advance()
	var won=p.model.clock.result.get("success",false) if p.d.mode==0 else p.model.outcome=="success"
	if not won and p.free_preview: print(p.model.fail," x ",p.model.x)
	check(won,"%s / %d"%[p.map_id,p.tick])
	p.back()

func run():
	var ui=Main.new()
	ui.process_mode=Node.PROCESS_MODE_DISABLED
	root.add_child(ui)
	seed(313)
	ui.first.pressed.emit()
	ui.trip.book["P03-RUN"].hold_seconds=0.02
	for n in 480:
		await process_frame
		await process_frame
		if errors: break
		var s=ui.trip.state
		var id=s.node
		check(ui.stack.position.y+ui.stack.get_child(-1).get_rect().end.y<=1080,"vertical overflow "+id)
		check(ui.stack.position.x+ui.stack.size.x<=1920,"horizontal overflow "+id)
		check(ui.first!=null,"no enabled buttons "+id)
		check(ui.trip.restore(),"resume "+id)
		check(s.node==ui.trip.state.node and s.log.size()==ui.trip.state.log.size(),"progress "+id)
		if errors: break
		if id=="SUMMARY":
			print("summary ",s.run.ending," travel ",s.run.jumps," events ",s.run.counts," route ",s.run.path)
			check(s.run.ending!="bad","failure "+s.run.loss)
			check(s.run.completed==s.run.jumps and s.run.completed==(21 if s.run.path=="A" else 22),"completed trips")
			check(s.run.counts[0]==8 and s.run.counts[1]==5 and s.run.counts[2]==s.run.completed-13,"one event per arrival")
			break
		# A page turn, outcome or reply preview is not an action.
		var stage=ui.stage
		if stage and stage.reading and stage.pending<0 and (stage.receipt or stage.cursor+1<stage.pages.size() or stage.options.size()>1 or stage.survey_here):
			ui.first.pressed.emit()
			continue
		var index=0
		var opts=ui.trip.options()
		if id=="P03-OPEN": index=1
		if id=="A2-03": index=1
		if id.begins_with("E0"): index=1
		if ui.trip.arc.cfg.legs.has(id):
			var cost=99
			for i in s.run.offers.size():
				if s.run.offers[i].cost<cost:
					index=i
					cost=s.run.offers[i].cost
		if ui.trip.can_explore() and s.fuel<=3: index=Main.EXPLORE
		elif opts[index].get("blocked",false): index=1
		if "--short" in OS.get_cmdline_user_args() and id in ["P02","P03-FOUND","P03-RUN"]:
			ui.trip.resolve(id,0)
			ui.show_scene()
			continue
		if stage and not stage.reading and index>=0:
			stage.answers[index].pressed.emit()
			if id=="A2-03":
				check(ui.stage.pending==index and not ui.active,"preview before committing")
				continue
		elif index==0 or (stage and stage.pending>=0): ui.first.pressed.emit()
		else: ui.choose(index)
		if id=="P03-FOUND": await create_timer(0.04).timeout
		if ui.active: play(ui.active)
		elif index==-1 or opts[index].mode!="": check(false,"launch "+id)
	check(ui.trip.state.node=="SUMMARY","stopped at "+ui.trip.state.node)
	for key in ["RUN_TRIAL","FLAPPY_TRIAL","SHOOTING_TRIAL"]:
		check(modes.has(key),key)
	print("maps ",modes)
	print("PLAYTHROUGH errors ",errors)
	quit(int(errors>0))
