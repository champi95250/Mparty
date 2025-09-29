# res://scripts/players.gd
extends Node
# PAS de class_name ici (tu l'avais bien noté)

signal scores_changed

@export var players: Array[PlayerData] = []   # <- typed Resource list, éditable dans l’inspecteur

func _ready() -> void:
	# Si tu remplis players dans l’inspecteur avec des .tres, retire ce seed.
	if players.is_empty():
		_seed_defaults()
	for p in players:
		_hook_player(p)

func _hook_player(p: PlayerData) -> void:
	if p and not p.changed.is_connected(_on_player_changed):
		p.changed.connect(_on_player_changed)

func _on_player_changed() -> void:
	scores_changed.emit()

# --- API COMPATIBLE AVEC TON ANCIEN CODE ---

func get_score_snapshot() -> Array:
	var out: Array = []
	for p in players:
		if p:
			out.append({ "id": p.index, "stars": p.stars, "coins": p.coins })
	return out

func get_player_by_id(id: int) -> PlayerData:
	for p in players:
		if p and p.index == id:
			return p
	return null

func set_scores(id: int, stars: int, coins: int) -> void:
	var p := get_player_by_id(id)
	if p:
		p.stars = stars    # PlayerData déclenche emit_changed()
		p.coins = coins    # -> p.changed -> _on_player_changed -> scores_changed

# --- UTILES SI TU AJOUTES / RETIRES DES JOUEURS A CHAUD ---

func add_player(pd: PlayerData) -> void:
	if not pd: return
	players.append(pd)
	_hook_player(pd)
	_on_player_changed()

func remove_player_by_id(id: int) -> void:
	for i in players.size():
		var p := players[i]
		if p and p.index == id:
			# Pas obligatoire de déconnecter, le GC s’en charge, mais propre :
			if p.changed.is_connected(_on_player_changed):
				p.changed.disconnect(_on_player_changed)
			players.remove_at(i)
			_on_player_changed()
			return

# --- SEED facultatif : remplace tes anciens dicts initiaux ---
func _seed_defaults() -> void:
	var names := ["Mario","Peach","Luigi","Yoshi"]
	var stars := [2,2,1,0]
	var coins := [15,15,40,60]
	for i in names.size():
		var pd := PlayerData.new()
		pd.index = i
		pd.name = names[i]
		pd.stars = stars[i]
		pd.coins = coins[i]
		players.append(pd)

# --- Migration rapide si tu as encore un Array de Dictionary quelque part ---
func replace_legacy_dicts(dicts: Array) -> void:
	players.clear()
	for d in dicts:
		var pd := PlayerData.new()
		pd.index = d.get("id", 0)
		pd.name = d.get("name", "")
		pd.stars = int(d.get("stars", 0))
		pd.coins = int(d.get("coins", 0))
		players.append(pd)
	for p in players:
		_hook_player(p)
	_on_player_changed()
