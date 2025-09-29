# res://scripts/ranking.gd
class_name Ranking

static func compute(players: Array, dense: bool = false) -> Array:
	var sorted: Array = players.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["stars"] != b["stars"]:
			return int(a["stars"]) > int(b["stars"])
		return int(a["coins"]) > int(b["coins"])
	)

	var out: Array = []
	var last_score: Vector2i = Vector2i()  # pas null
	var has_last := false
	var current_rank := 0
	var next_rank := 1
	var same_count := 0

	for p in sorted:
		var score := Vector2i(int(p["stars"]), int(p["coins"]))
		if !has_last or score != last_score:
			current_rank = next_rank
			last_score = score
			same_count = 1
			has_last = true
		else:
			same_count += 1

		out.append({
			"id": int(p["id"]),
			"rank": current_rank,
			"tied": same_count > 1
		})

		next_rank = current_rank + (1 if dense else same_count)
	return out
