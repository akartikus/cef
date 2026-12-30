extends Node
## Sounds and music. main.gd adds one node; the screens call the static functions.

const Settings := preload("res://scenes/components/settings.gd")

static var _node: Node

var _players: Dictionary = {}
var _music := AudioStreamPlayer.new()


func _ready() -> void:
	_node = self
	_music.stream = load("res://sounds/music.wav")
	_music.volume_db = -10.0
	_music.finished.connect(_music.play)
	add_child(_music)
	update_music()


func _exit_tree() -> void:
	_music.stop()
	_music.stream = null
	_node = null


static func play(name: String) -> void:
	if _node == null or not Settings.read("sound"):
		return
	if not _node._players.has(name):
		var player := AudioStreamPlayer.new()
		player.stream = load("res://sounds/%s.wav" % name)
		_node.add_child(player)
		_node._players[name] = player
	_node._players[name].play()


## Starts or stops the music, after the setting changed.
static func update_music() -> void:
	if _node == null:
		return
	if not Settings.read("music"):
		_node._music.stop()
	elif not _node._music.playing:
		_node._music.play()
