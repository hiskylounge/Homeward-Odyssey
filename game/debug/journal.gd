extends RefCounted
var lines: Array[String] = []
const PATH := "user://test.log"

func record(message: String):
	var line := Time.get_time_string_from_system() + "    " + message
	lines.append(line)
	if lines.size() > 12:
		lines.pop_front()
	print(line)
	var f := FileAccess.open(PATH,FileAccess.READ_WRITE if FileAccess.file_exists(PATH) else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line(line)
	else:
		push_warning("Log unavailable")
