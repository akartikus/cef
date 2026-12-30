extends RefCounted
## Choices of the player, kept on the phone.

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"sound": true,
	"music": true,
	"vibration": true,
	"less_motion": false,
	"players": 3,
	"level": "medium",
	"name": "",
	"avatar": "night",
}

static var _file: ConfigFile


static func _config() -> ConfigFile:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(PATH)
	return _file


static func read(key: String) -> Variant:
	return _config().get_value("settings", key, DEFAULTS[key])


static func write(key: String, value: Variant) -> void:
	_config().set_value("settings", key, value)
	_config().save(PATH)
