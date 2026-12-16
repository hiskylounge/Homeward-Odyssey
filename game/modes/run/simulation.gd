extends RefCounted
## Positions in world pixels. Positive y points up from the flat surface.
const Clock = preload("res://modes/common/action_clock.gd")
const Course = preload("res://modes/run/course.gd")
const COMMON = preload("res://data/common.tres")
var course: Course
var clock: Clock
var speed: float
var zoom_out: float
var is_fast: bool
var x := 0.0
var y := 0.0
var vy := 0.0
var jumps := 0
var counts := [0,0]
var peak := 0.0
var tick := 0
var events: Array[Dictionary] = []
var history: Array[Dictionary] = []
var trail := PackedVector2Array()
var launch_us := 0
var launch_y := 0.0
var landed_us := -1

func _init(data:Course, fast:bool):
	course = data
	var rules := COMMON.duplicate()
	rules.target_seconds = data.target_seconds
	clock = Clock.new(data.stage_id + ("_FAST" if fast else "_NORMAL"),rules)
	speed = data.base_speed * (data.fast_ratio if fast else 1.0)
	is_fast = fast
	zoom_out = data.base_view

func sample() -> Dictionary:
	return {"tick":tick,"us":clock.elapsed,"x":x,"height":y,"vy":vy,"jumps":jumps}

func mark(kind:String):
	var entry := sample()
	entry.event = kind
	events.append(entry)

func press() -> bool:
	if clock.paused or not clock.result.is_empty():
		return false
	if clock.elapsed < 0 or jumps == 2:
		mark("countdown_ignored" if clock.elapsed < 0 else "spent")
		return false
	if jumps == 0:
		trail.clear()
		trail.append(Vector2(x,y))
	counts[jumps] += 1
	jumps += 1
	launch_us = clock.elapsed
	launch_y = y
	vy = course.launch_speed()
	mark("jump" if jumps == 1 else "double")
	return true

# Evaluate each jump from its launch state, including the terminal-speed segment.
func height_after(seconds:float) -> float:
	var v := course.launch_speed()
	var t := minf(seconds,course.apex_seconds * (1.0 + course.fall_ratio))
	return launch_y + v*t - 0.5*course.gravity()*t*t - v*course.fall_ratio*(seconds-t)

func step():
	if clock.paused or not clock.result.is_empty():
		return
	var hz := Engine.physics_ticks_per_second
	var dt := roundi((tick+1)*1e6/hz) - roundi(tick*1e6/hz)
	tick += 1
	var end_us := mini(clock.elapsed + dt,clock.target)
	if end_us >= 0:
		x = speed * end_us / 1e6
		if jumps > 0:
			var seconds := (end_us-launch_us)/1e6
			y = height_after(seconds)
			vy = maxf(-course.launch_speed()*course.fall_ratio,course.launch_speed()-course.gravity()*seconds)
			peak = maxf(peak,y)
			if y <= 0.0000001:
				y = 0
				vy = 0
				jumps = 0
				landed_us = end_us
			trail.append(Vector2(x,y))
	clock.advance(dt)
	if landed_us >= 0 and clock.elapsed == landed_us:
		mark("land")
	history.append(sample())
	if history.size() > hz*5:
		history.pop_front()
