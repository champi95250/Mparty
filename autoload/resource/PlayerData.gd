# res://scripts/PlayerData.gd
class_name PlayerData
extends Resource

@export var index: int = 0
@export var name: String = ""
@export var skin: int = 0
@export var device_id: int = -1
@export var avatar: Texture2D

var _coins: int = 0
var _stars: int = 0

@export var coins: int:
	get: return _coins
	set(value):
		value = max(0, value)
		if _coins == value: return
		_coins = value
		emit_changed()

@export var stars: int:
	get: return _stars
	set(value):
		value = max(0, value)
		if _stars == value: return
		_stars = value
		emit_changed()
