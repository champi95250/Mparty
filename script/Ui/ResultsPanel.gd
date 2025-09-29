# res://scene/ui/ResultsPanel.gd
extends Control
const PlayerBoardScene := preload("res://scene/ui/PlayerBoard.tscn")

@export var dense_ranking: bool = false

func _ready() -> void:
	_refresh()
	Players.scores_changed.connect(_refresh)

func _refresh() -> void:
	var snapshot: Array = Players.get_score_snapshot()      # [{id, stars, coins}]
	var ranks: Array = Ranking.compute(snapshot, dense_ranking)   # [{id, rank, tied}]

	# ordre par rang croissant
	ranks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["rank"]) < int(b["rank"])
	)

	_clear_list($List)

	for r in ranks:
		var p: Dictionary = Players.get_player_by_id(int(r["id"]))
		var ui := PlayerBoardScene.instantiate()
		ui.apply_data({
			"name":  p.get("name", "Player %d" % int(r["id"])),
			"avatar": p.get("avatar", null),
			"stars": p.get("stars", 0),
			"coins": p.get("coins", 0),
			"rank":  r["rank"],
			"tied":  r["tied"],
		})
		$List.add_child(ui)

func _clear_list(container: Node) -> void:
	for c in container.get_children():
		c.queue_free()
