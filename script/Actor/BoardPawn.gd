# Pion du plateau : représente un joueur, avance au dé, choix de branches.
# NE lit presque pas d'inputs (juste confirmer/choisir). Pas de physique.
extends Node3D

@export var data: PlayerData      # la fiche persistante du joueur
@export var chara_path: NodePath  # référence vers ton CharaBase.tscn instancié sous ce node

func _ready() -> void:
	# Applique le skin au modèle visuel
	var chara := get_node_or_null(chara_path)
	if chara:
		chara.set("player_index", data.index)
		if chara.has_method("_apply_skin"):
			chara.call("_apply_skin")

# Exemple très simple d'avance d'une case (tu remplaceras par ton système de chemins)
func move_to(target_pos: Vector3) -> void:
	var tw := create_tween()
	tw.tween_property(self, "position", target_pos, 0.3)
	await tw.finished
