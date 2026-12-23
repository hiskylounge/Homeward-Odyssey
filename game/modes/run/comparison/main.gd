extends Node2D
const Route=preload("res://modes/run/comparison/route.gd")
var font=SystemFont.new()
var view=preload("res://modes/run/comparison/view.gd").new()
var panel=preload("res://modes/run/comparison/panel.gd").new()
var env_panel=preload("res://modes/run/comparison/wind_panel.gd").new()
var surface=0
var crust=0
var duration=17
var geyser=0
var power=33
var glide=12
var menu=true
var mode=2
var tectonic=0
var rate=100
var cap=90
var gravity_map=1
var weather=1
var records=["","",""]
var pattern=1004
var pending=0
var result=""
var paused=false
var entry=-1
func _ready():
	font.font_names=["Malgun Gothic","Arial"]
	DisplayServer.window_set_title("ODYSSEY   /   RUN   ·   LAVA   /   용암 상승")
	var cfg=ConfigFile.new()
	if cfg.load("user://lava.cfg")==OK:
		surface=clampi(int(cfg.get_value("ice","surface",0)),0,2)
		glide=clampi(int(cfg.get_value("ice","glide",12)),2,30)
		geyser=clampi(int(cfg.get_value("jet","mode",0)),0,2)
		crust=clampi(int(cfg.get_value("rock","mode",0)),0,2)
		duration=clampi(int(cfg.get_value("rock","delay",17)),6,60)
		power=clampi(int(cfg.get_value("jet","power",33)),16,44)
		rate=clampi(int(cfg.get_value("lava","speed",100)),30,220)
		cap=clampi(int(cfg.get_value("lava","cap",90)),20,240)
	add_child(view)
	add_child(panel)
	add_child(env_panel)
	view.sim=Route.create(weather,pattern,-1,2,env_panel.values,crust,tectonic)
	view.sim.setup_lava(mode)
	set_surface()
	view.refresh()
	view.runner.hide()

func launch(number:int,from_wave:=-1):
	mode=number
	entry=from_wave
	pending=0
	menu=false
	paused=false
	result=""
	view.sim=Route.create(weather,pattern,entry,2,env_panel.values,crust,tectonic)
	view.sim.setup_lava(mode)
	set_surface()
	if weather==3: view.sim.skyfall.tuning=panel.values.duplicate()
	view.terrain_start=-INF
	view.seen_events=0
	view.fx.clear()
	view.refresh()

func set_surface():
	view.sim.configure_bands(gravity_map)
	view.sim.lava_speed=rate
	view.sim.lava_cap=cap
	view.sim.delay=duration*.05
	view.sim.vents=[[],Route.CANYON,Route.MIXED][geyser]
	view.sim.boost=power*.05
	view.sim.surface=surface
	view.sim.glide_seconds=glide*.1

func change_floor(delta,jet=false,rock=false,plate=0):
	if plate==1: rate=clampi(rate+delta*10,30,220)
	elif plate==2: cap=clampi(cap+delta*10,20,240)
	elif rock:
		if delta==0: crust=(crust+1)%3
		else: duration=clampi(duration+delta,6,60)
	elif jet:
		if delta==0: geyser=(geyser+1)%3
		else: power=clampi(power+delta,16,44)
	elif delta==0: surface=(surface+1)%3
	else: glide=clampi(glide+delta,2,30)
	var cfg=ConfigFile.new()
	cfg.set_value("lava","speed",rate)
	cfg.set_value("lava","cap",cap)
	cfg.set_value("rock","mode",crust)
	cfg.set_value("rock","delay",duration)
	cfg.set_value("jet","mode",geyser)
	cfg.set_value("jet","power",power)
	cfg.set_value("ice","surface",surface)
	cfg.set_value("ice","glide",glide)
	if cfg.save("user://lava.cfg")!=OK: push_warning("환경 설정 저장 실패")
	records.fill("")
	result=""
	if (delta==0 or plate) and not menu: launch(mode,entry)
	elif menu and rock and delta==0:
		view.sim=Route.create(weather,pattern,-1,2,env_panel.values,crust,tectonic)
		view.sim.setup_lava(mode)
		set_surface()
		view.queue_redraw()
	else:
		set_surface()
		view.queue_redraw()

func home():
	menu=true
	view.runner.hide()
	view.queue_redraw()

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not menu and is_inside_tree():
		paused=true
		pending=0
		view.queue_redraw()

func change_air(restart):
	records.fill("")
	result=""
	if menu and not restart: view.queue_redraw()
	else: launch(mode,entry)

func _input(e):
	if env_panel.visible:
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,KEY_F9]:
			env_panel.hide()
			get_viewport().set_input_as_handled()
		return
	if panel.visible:
		if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE,KEY_F8]:
			panel.hide()
			get_viewport().set_input_as_handled()
		return
	if (e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F9) or (e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and (menu or paused) and view.air_rect.has_point(e.position)):
		env_panel.open()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_F8:
		panel.open()
		return
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and (menu or paused) and view.settings_rect.has_point(e.position):
		panel.open()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion and menu:
		view.queue_redraw()
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and menu:
		for i in 3:
			if view.ice_button(i).has_point(e.position):
				if i==0: change_floor(0,false,true)
				else: change_floor(-1 if i==1 else 1,false,false,1)
				return
		for i in 7:
			if view.slot(i).has_point(e.position):
				launch(mode,i)
				return
		for i in 3:
			if view.card(i).has_point(e.position):
				launch(i+1)
				return
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode>=KEY_F1 and e.keycode<=KEY_F7:
		launch(mode,e.keycode-KEY_F1)
		return
	match e.keycode:
		KEY_1,KEY_2,KEY_3: launch(e.keycode-KEY_0)
		KEY_TAB: launch(mode%3+1,entry)
		KEY_R,KEY_ENTER: launch(mode,entry)
		KEY_T:
			tectonic=(tectonic+1)%4
			records.fill("")
			launch(mode,entry)
		KEY_V:
			gravity_map=gravity_map%3+1
			set_surface()
			change_air(false)
		KEY_J: change_floor(-1,false,true)
		KEY_K: change_floor(1,false,true)
		KEY_U: change_floor(-1,false,false,2)
		KEY_O: change_floor(1,false,false,2)
		KEY_C: change_floor(0,false,true)
		KEY_COMMA: change_floor(-1,true)
		KEY_PERIOD: change_floor(1,true)
		KEY_G: change_floor(0,true)
		KEY_BRACKETLEFT: change_floor(-1)
		KEY_BRACKETRIGHT: change_floor(1)
		KEY_I: change_floor(0)
		KEY_MINUS,KEY_KP_SUBTRACT: change_floor(-1,false,false,1)
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD: change_floor(1,false,false,1)
		KEY_W:
			env_panel.values[6]=(env_panel.values[6]+1)%4
			env_panel.save_air()
			change_air(false)
		KEY_M:
			weather=weather%3+1
			records.fill("")
			result=""
			if menu: view.queue_redraw()
			else: launch(mode,entry)
		KEY_N:
			records.fill("")
			var old=pattern
			while pattern==old: pattern=Route.SEEDS.pick_random()
			launch(mode,entry)
		KEY_ESCAPE:
			if menu: get_tree().quit()
			else: home()
		KEY_P:
			if not menu:
				paused=not paused
				pending=0
				view.queue_redraw()
		KEY_SPACE:
			if not menu and not paused and view.sim.clock.elapsed>=0: pending+=1

func _physics_process(_dt):
	if menu or paused or panel.visible or env_panel.visible: return
	var m=view.sim
	var left=Input.is_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A)
	var right=Input.is_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D)
	m.steer(int(right)-int(left))
	while pending>0:
		m.press()
		pending-=1
	m.step()
	if m.clock.result:
		var why={"":"완주","OBSTACLE":"암석 충돌","CLIFF_FALL":"추락","METEOR":"별똥별 피격","LAVA":"용암 접촉"}
		result=why.get(m.fail,m.fail)
		if entry<0:
			records[mode-1]="%s    %.1f초    %d%%    ·    점프 %d / 2단 %d"%[result,m.now,floori(100*m.x/m.finish_x),m.counts[0],m.counts[1]]
		home()
	else: view.refresh()
