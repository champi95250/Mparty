extends Control

@export var player_name := ""
@export var avatar: Texture2D
@export var stars := 0:
	set(v):
		stars = max(0, v)
		$Stars/StarLabel.text = str(stars)

@export var coins := 0:
	set(v):
		coins = max(0, v)
		$Coins/CoinLabel.text = str(coins)

var rank := 1:
	set(v):
		rank = max(1, v)
		if has_node("RankLabel"):
			$RankLabel.text = _ordinal_fr(rank)

var is_tied := false

func _ready() -> void:
	if avatar:
		$Avatar.texture = avatar
	if has_node("RankLabel"):
		$RankLabel.text = _ordinal_fr(rank)

func apply_data(d: Dictionary) -> void:
	player_name = d.get("name", player_name)
	var av: Texture2D = d.get("avatar", null)
	if av:
		avatar = av
		$Avatar.texture = avatar
	stars = int(d.get("stars", stars))
	coins = int(d.get("coins", coins))
	rank  = int(d.get("rank", rank))
	is_tied = bool(d.get("tied", is_tied))

func _ordinal_fr(n: int) -> String:
	return "1er" if n == 1 else str(n) + "e"
