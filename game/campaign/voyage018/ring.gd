extends "res://campaign/route8/course.gd"
## Use the same thrust and gravity as orbital flight. The same apertures drive art and collisions.
const WINDOWS=[[2.3,495.],[4.35,633.],[6.4,451.]]
var passed=0

func _init(easy=false):
	super("solo","FLAPPY")
	duration=7.12
	radius=190. if easy else 143.
	target=WINDOWS[0][1]
	vy=-86

func fly_step(dt):
	super(dt)
	if result: return
	for j in WINDOWS.size():
		var gate=WINDOWS[j]
		var dx=(gate[0]-time)*SPEED
		if absf(dx)<69. and absf(y-gate[1])>radius:
			result="wreck"
			obstacle=j
			return
		if dx < -69. and j==passed:
			passed+=1
			if passed<WINDOWS.size(): target=WINDOWS[passed][1]
	if passed==WINDOWS.size(): result="safe"
