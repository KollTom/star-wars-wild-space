extends Control
# The small window of the Windows server program: where others can join, who is connected. Closing it stops the server.

var _players: Label


func _ready() -> void:
	get_window().title = "Star Wars: Wild Space Server"
	Engine.max_fps = 60
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("1b2433")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	add_child(box)
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 22)
	box.add_theme_constant_override("separation", 9)
	var port := ServerConfig.parse_port_from_args(OS.get_cmdline_user_args())
	var err := HolonetNet.start_dedicated_server(port)
	if err != OK:
		_line(box, "The server could not start", 24, Color("ff9a7a"))
		_line(box, "Port %d is already in use. Is another server window still open?" % port)
		return
	_line(box, "Server is running", 24, Color("8fe3a0"))
	_line(box, "Type this as the server address in the game:", 15, Color("9fb0c8"))
	_line(box, "On this PC:  127.0.0.1%s" % _suffix(port))
	for a in _home_addresses():
		_line(box, "In your home network:  %s%s   (%s)" % [a[0], _suffix(port), a[1]])
	_line(box, "From elsewhere: your public address. Port %d (UDP) must be open, see the guide." % port)
	_players = _line(box, "", 17, Color("ffd88a"))
	var copy := Button.new()
	copy.text = "Copy the home network address"
	copy.disabled = _home_addresses().is_empty()
	copy.pressed.connect(func() -> void: DisplayServer.clipboard_set(str(_home_addresses()[0][0]) + _suffix(port)))
	box.add_child(copy)
	_line(box, "Keep this window open while you play. Closing it stops the server.", 15, Color("9fb0c8"))


func _process(_delta: float) -> void:
	if _players == null:
		return
	var names: PackedStringArray = []
	for s: Dictionary in HolonetNet._peer_sessions.values():
		names.append(str(s["display_name"]))
	_players.text = "Players signed in: %d  %s" % [names.size(), ", ".join(names)]


func _line(box: Control, text: String, size_px: int = 17, color := Color("e8eef8")) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", color)
	box.add_child(l)
	return l


func _suffix(port: int) -> String:
	return "" if port == ServerConfig.SERVER_PORT else ":%d" % port


## [address, network name] of the real networks of this PC, without the ones of virtual machines
func _home_addresses() -> Array:
	var out: Array = []
	for net in IP.get_local_interfaces():
		var label := str(net["friendly"])
		if ["vethernet", "wsl", "virtual", "vmware", "docker"].any(func(w: String) -> bool: return label.to_lower().contains(w)):
			continue
		for a: String in net["addresses"]:
			if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and a.get_slice(".", 1).to_int() in range(16, 32)):
				out.append([a, label])
	return out
