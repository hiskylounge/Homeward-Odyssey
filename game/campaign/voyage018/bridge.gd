extends "res://campaign/voyage018/scenes.gd"
const Story=preload("res://campaign/voyage018/voyage.gd")
const Belt=preload("res://campaign/voyage018/ring.gd")
const FX=preload("res://campaign/voyage018/sounds.gd")
var fx
var scene_time=0.

func _init():
	edition="v0.18"
	save_root="user://voyage018"
	model_type=Story
	schema=18

func _exit_tree():
	if fx:
		fx.stop()
		fx.stream=null
	for sp in speakers:
		sp.stop()
		sp.stream=null

func _ready():
	super()
	fx=FX.new()
	add_child(fx)

func begin():
	# Offer the previous playtest's route on the first departure. Both choices remain live.
	if not m and fixed_seed<0:
		fixed_seed=randi()
		var chart=Story.new(fixed_seed).s.chart
		while 2 not in chart[2] or 31 not in chart[3]:
			fixed_seed+=1
			chart=Story.new(fixed_seed).s.chart
		super()
		fixed_seed=-1
	else: super()

func warp_seconds():
	match m.s.transit:
		"echo": return 4.6
		"ring": return 2.45
		"resume": return 1.68
	return V.WARP_SECONDS

func stamp(input):
	super(input)
	var item=store.times.back()
	if m.s.transit: item.transit=m.s.transit
	if m.is_ring: item.transit="ring"
	if m.phase=="result": item.response=m.s.answer
	if m.phase=="action":
		item.presses=presses
		if m.is_ring: item.passed=course.passed

func enter(old=""):
	super(old)
	if m.phase in ["signal","route"]: scene_time=0.
	if m.phase in ["decision","result"]: busy=.66
	if m.phase=="result": pick=0
	if fx: fx.begin(m,quiet)

func set_course():
	presses=0
	if m.is_ring:
		course=Belt.new(m.s.slow)
		course.start()
		warmup=1.65
		cue=false
	else:
		super()
		if m.event==5: course.phase="sea"
	if m.s.guide=="S07": course.radius+=24

func _input(ev):
	var pressed=layer=="play" and course and warmup<=0 and ev.is_pressed() and not ev.is_echo()
	if pressed and ((ev is InputEventKey and ev.keycode in [KEY_SPACE,KEY_UP]) or (ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_LEFT) or ev is InputEventScreenTouch):
		presses+=1
	super(ev)
	if fx: sound_state()

func sound_state():
	fx.stream_paused=layer!="play"
	fx.volume_db=-80. if quiet else fx.level
	for sp in speakers: sp.volume_db=-80. if quiet or layer!="play" else 0.

func _process(dt):
	if layer=="play":
		scene_time+=dt
		if m.phase in ["signal","decision","approach","result"]: landscape_time=scene_time
	super(dt)
	if fx: sound_state()

func window_frame():
	super()
	if not window.visible or not m or layer!="play" or m.phase!="warp": return
	var travel=transition/warp_seconds()
	if m.s.transit in ["echo","ring"]:
		travel=.48 if m.s.transit=="echo" else -1.
	elif m.s.transit=="resume": travel=.48+travel*.52
	elif m.s.leg in [2,5]: travel*=.48
	window.material.set_shader_parameter("travel",travel)

func play(key):
	if layer=="play" and m and (m.phase in ["decision","result"] or (m.phase=="warp" and m.interlude)): return
	super(key)
