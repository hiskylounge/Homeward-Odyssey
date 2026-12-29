extends "res://editor/workspace.gd"
const Registry=preload("res://core/map_registry.gd")
signal finished(result)
var font=SystemFont.new()
var settings={"show_fps":false}
var map_id=""
var pending=0
var free_preview=false
var playing
var tick=0
var freeze=0
var full=false
var exiting=false

func play_id(id,registry=Registry.new()):
	if playing: return "이미 플레이 중입니다."
	var record=registry.lookup(id)
	if not record: return "등록된 맵을 찾을 수 없거나 데이터가 잘못되었습니다.  "+id
	cfg.enable_shooting()
	cfg.restore()
	shapes=read("res://data/obstacles.json").types
	open_data(record.data)
	font.font_names=["Malgun Gothic","Arial"]
	map_id=id
	free_preview=d.mode==0 and d.get("run_control","AUTO")=="FREE"
	if d.mode==0:
		var problem=PlanetRun.validate(self)
		if not problem: problem=GradeRun.Danger.issue(d.get("dangers",[]))
		if problem: return problem
		model=grade_model()
		model.steer(0 if free_preview else 1)
		model.spawn_on_surface()
	full=true
	tick=0
	pending=0
	freeze=0
	start_view()
	return ""

func start_view():
	exiting=false
	if d.mode==0:
		playing=preload("res://modes/run/comparison/view.gd").new()
		playing.runner.free()
		playing.runner=preload("res://editor/slide.gd").new()
		playing.auto_distance=not free_preview
		playing.studio=true
		playing.sim=model
		playing.stage=d.index-1
		playing.fast=d.fast_speed
		add_child(playing)
		playing.refresh()
	else:
		playing=preload("res://modes/flappy/display.gd").new()
		playing.m=model
		playing.stage=runtime
		playing.shooting=d.mode==2
		playing.fast=d.fast_speed
		playing.tuning=cfg
		playing.mode="play"
		playing.count=3
		add_child(playing)
		playing.setup_art()
		freeze=180 if full or not section else 90
	queue_redraw()

func ended():
	return model.clock.paused or not model.clock.result.is_empty() if d.mode==0 else model.outcome!=""

func advance():
	if d.mode==0: model.step()
	else: model.advance(1.0/60)
	tick+=1


func back():
	var outcome=model.clock.result if d.mode==0 else {"success":model.outcome=="success"}
	var result={"map_id":map_id,"success":outcome.get("success",false),"aborted":not ended(),
		"reason":model.fail if d.mode==0 else model.outcome,"seconds":model.now if d.mode==0 else model.t}
	playing.queue_free()
	playing=null
	finished.emit(result)

func _input(e):
	if exiting or not playing or not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back()
	elif e.keycode==KEY_SPACE and freeze==0: pending+=1

func _physics_process(delta):
	if not playing: return
	# The simulation and completion time stay frozen during the visual exit.
	if exiting:
		if playing.advance_exit(delta):
			exiting=false
			back()
		return
	if freeze>0:
		freeze-=1
		if d.mode!=0:
			playing.count=ceili(freeze/60.0)
			playing.queue_redraw()
		return
	if d.mode==0 and free_preview:
		var right=Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
		var left=Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
		model.steer(int(right)-int(left))
	while pending>0:
		model.press()
		pending-=1
	advance()
	if ended():
		var success=model.clock.result.get("success",false) if d.mode==0 else model.outcome=="success"
		if not success:
			back()
			return
		exiting=true
		pending=0
		playing.advance_exit(0.0)
		return
	if d.mode==0: playing.refresh()
	else: playing.queue_redraw()
