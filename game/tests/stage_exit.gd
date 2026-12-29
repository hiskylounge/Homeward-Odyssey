extends SceneTree
const Player=preload("res://core/map_player.gd")
const Catalog=preload("res://editor/catalog.gd")
var errors=0

func _init(): run.call_deferred()

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func run():
	if not ProjectSettings.globalize_path("user://").contains("campaign-test-"):
		quit(2)
		return
	var ui=load("res://editor/studio.tscn").instantiate()
	root.add_child(ui)
	var reg=Player.Registry.new()
	reg.root="user://exit_test"
	for mode in 3:
		for fast in [false,true]:
			var data=ui.template(mode,1 if mode==0 else 7,fast)
			data.uid="test-exit"
			data.review=4
			var id=reg.key(mode,1,fast)
			Catalog.store(reg.file(id),{"version":1,"map_id":id,"name":"Exit","data":data})
			for studio in [true,false]:
				var p=ui if studio else Player.new()
				var results=[]
				if studio:
					ui.open_data(data.duplicate(true))
					ui.act("play")
				else:
					root.add_child(p)
					p.finished.connect(func(result): results.append(result))
					var issue=p.play_id(id,reg)
					check(issue=="","registry "+issue)
					if issue!="": quit(1); return
				p.set_physics_process(false)
				var m=p.model
				var view=p.playing
				p.freeze=0
				if mode==0:
					m.x=p.total-1
					m.clock.elapsed=0
					if fast: m.press()
				else: m.target=1.0/60
				p._physics_process(1.0/60)
				check(p.exiting and p.playing and not results,"wait for exit "+id)
				if not p.exiting: continue
				var elapsed=m.now if mode==0 else m.t
				var camera=m.view_x() if mode==0 else m.vx*m.t
				for key in [KEY_SPACE,KEY_ESCAPE]:
					var event=InputEventKey.new()
					event.keycode=key
					event.pressed=true
					p._input(event)
				check(p.pending==0 and p.playing,"input locked")
				var last=view.runner.position.x if mode==0 else m.x
				for frame in 480:
					p._physics_process(1.0/60)
					var x=view.runner.position.x if mode==0 else m.x+view.exit_offset
					check(x>last,"rightward")
					last=x
					if not p.playing: break
					check(results.is_empty(),"no early finish")
					if frame==5: await process_frame
				check(not p.playing and last>1920 and not p.exiting,"offscreen "+id)
				check((m.view_x() if mode==0 else m.vx*m.t)==camera,"camera locked")
				check((m.now if mode==0 else m.t)==elapsed,"clock frozen")
				if studio: check(ui.note.contains("완주"),"studio return")
				else:
					check(results.size()==1 and results[0].success and not results[0].aborted and results[0].seconds==elapsed,"campaign result")
					p.queue_free()
				await process_frame
	ui.open_data(ui.template(1,7,false))
	ui.act("play")
	ui.freeze=0
	ui.model.outcome="top"
	ui._physics_process(1.0/60)
	check(not ui.playing and not ui.exiting,"failure returns immediately")
	print("EXIT ERRORS ",errors)
	quit(errors)
