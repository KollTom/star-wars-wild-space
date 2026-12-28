class_name ServerConfig
extends RefCounted

# =========================================================================
# CENTRAL WILD SPACE SERVER ENDPOINT
# Change SERVER_HOST to your Linux VPS IP or domain before shipping releases.
# During local development, keep "127.0.0.1" (localhost).
# =========================================================================
const SERVER_HOST: String = "127.0.0.1"
const SERVER_PORT: int = 7777
const PROTOCOL_VERSION: int = 1


static func get_host() -> String:
	return parse_host_from_args(OS.get_cmdline_user_args())


static func get_port() -> int:
	return parse_port_from_args(OS.get_cmdline_user_args())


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
