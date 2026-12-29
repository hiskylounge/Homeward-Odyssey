extends SceneTree
const Run=preload("res://editor/grade_run.gd")
const Course=preload("res://data/run_01.tres")
const Geo=preload("res://modes/run/meteor_geometry.gd")
var errors=0

func check(ok,label):
	if not ok:
		errors+=1
		printerr("FAIL ",label)

func fixture():
	var rules=JSON.parse_string(FileAccess.get_file_as_string("res://data/meteors.json")).rules
	var data={"id":"RUN_02","seconds":60,"items":[],"groups":[],"weather":rules,
		"caps":{"normal":1,"path":8,"target":0},"strips":[[3100,0,0,900,0],[34000,0,0,0,0]],
		"ledges":[{"x":3200,"y":200,"width":500,"depth":80,"one_way":false,
			"effects":{"move":{"dx":900,"dy":0,"speed":350,"pause":0.5,"ride":false,"loop":true}}}]}
	var m=Run.new(Course.duplicate(),false,Run.Track.new(data),2.5,1)
	m.setup({},36000)
	m.x=2100.0
	m.now=4.0
	m.clock.elapsed=4000000
	m.steer(1)
	m.spawn_on_surface()
	return m

func _initialize():
	var m=fixture()
	var sky=m.skyfall
	var block=m.ledge_field.blocks[0]
	var ray={"x":4010.0,"y":1000.0,"vx":0.0,"vy":-780.0,"at":m.now,"r":33.0}
	Geo.environment(m,ray)
	var ground=ray.stop
	check(ray.surface=="T02","initial impact")
	block.floor.left=3900
	block.floor.right=4400
	Geo.refresh_ledges(m,ray,m.now+0.1)
	check(ray.surface=="LEDGE_0" and ray.stop<ground,"moving shield")
	block.gone=true
	Geo.refresh_ledges(m,ray,m.now+0.2)
	check(ray.surface=="T02" and is_equal_approx(ray.stop,ground),"exposed ground")
	var slot={"kind":"path","id":"probe"}
	check(not sky.slice(m,slot,1),"suspend")
	check(not sky.active and not sky.logbook,"no partial result")
	sky.cfg.zones={"0":{"period":4}}
	sky.select_zone(m)
	check(not sky.worker and not sky.forecast_tick.has_connections(),"clear on zone change")
	m=fixture()
	sky=m.skyfall
	var normal={"kind":"normal","id":"normal"}
	check(not sky.slice(m,normal,1),"suspend reaction")
	m.now+=0.05
	m.x+=30
	check(sky.slice(m,normal,Time.get_ticks_usec()+10000000),"resume")
	check(sky.active.size()==1 and sky.active[0].at==m.now,"start on current frame")
	sky.active.clear()
	check(not sky.slice(m,slot,1),"suspend again")
	sky.finish(m)
	check(not sky.worker and not sky.forecast_tick.has_connections(),"clear on finish")
	print("FORECAST ERRORS ",errors)
	quit(errors)
