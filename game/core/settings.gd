extends RefCounted
const SIZES := [Vector2i(960,540),Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080)]
var size_index := 1
var fullscreen := false
var show_fps := true
var path := "user://display.cfg"

func read_settings():
	var c := ConfigFile.new()
	if c.load(path) == OK:
		size_index = clampi(int(c.get_value("video","size",1)),0,SIZES.size()-1)
		fullscreen = bool(c.get_value("video","full",false))
		show_fps = bool(c.get_value("video","fps",true))

func apply(w: Window, save := true):
	if DisplayServer.get_name() != "headless":
		w.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if not fullscreen:
			var area := DisplayServer.screen_get_usable_rect(w.current_screen)
			w.size = SIZES[size_index]
			w.position = area.position + (area.size - w.size) / 2
	if save:
		var c := ConfigFile.new()
		c.set_value("video","size",size_index)
		c.set_value("video","full",fullscreen)
		c.set_value("video","fps",show_fps)
		return c.save(path)
	return OK
