class_name ServerConfig
extends RefCounted

# =========================================================================
# CENTRAL WILD SPACE SERVER ENDPOINT
# Change SERVER_HOST to your Linux VPS IP or domain before shipping releases.
# During local development, keep "127.0.0.1" (localhost).
# =========================================================================
const SERVER_HOST: String = "127.0.0.1"
const SERVER_PORT: int = 7777
const PROTOCOL_VERSION: int = 4


static func get_host() -> String:
	var args := OS.get_cmdline_user_args()
	return parse_host_from_args(args) if args.has("--server-host") else split_address(get_address())[0]


static func get_port() -> int:
	var args := OS.get_cmdline_user_args()
	return parse_port_from_args(args) if args.has("--port") or args.has("--server") else split_address(get_address())[1]


# TEMPORARY: the address a player typed on the co-op screen. To remove it: delete this block, let get_host() and
# get_port() only parse the arguments again, and delete _address_edit in main_menu.gd.
const ADDRESS_FILE := "user://server_address.txt"


static func get_address() -> String:
	return FileAccess.get_file_as_string(ADDRESS_FILE) if FileAccess.file_exists(ADDRESS_FILE) else ""


static func set_address(text: String) -> void:
	var file := FileAccess.open(ADDRESS_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string(text.strip_edges())


## "host" or "host:port" as [host, port]; whatever is missing or wrong is the default
static func split_address(text: String) -> Array:
	var parts := text.strip_edges().split(":")
	if parts.size() != 2:
		return [text.strip_edges() if text.strip_edges() != "" else SERVER_HOST, SERVER_PORT]
	var port := parts[1].to_int()
	return [parts[0] if parts[0] != "" else SERVER_HOST, port if port > 0 and port <= 65535 else SERVER_PORT]
# END TEMPORARY


static func parse_host_from_args(args: PackedStringArray) -> String:
	var idx: int = args.find("--server-host")
	if idx != -1 and idx + 1 < args.size():
		return args[idx + 1]
	return SERVER_HOST


static func parse_port_from_args(args: PackedStringArray) -> int:
	var idx: int = args.find("--port")
	if idx != -1 and idx + 1 < args.size():
		var parsed: int = args[idx + 1].to_int()
		if parsed > 0 and parsed <= 65535:
			return parsed
	return SERVER_PORT
