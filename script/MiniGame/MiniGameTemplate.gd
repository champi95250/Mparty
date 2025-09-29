# Scène de mini-jeu : instancie un MiniActor par joueur avec sa PlayerData.
# Chaque mini-jeu peut avoir son propre "controller" (tir, saut, etc.).
extends Node3D

const MiniActorScene := preload("res://scene/Chara/MiniActor.tscn")

func _ready() -> void:
	for pd in GameState.roster:
		var actor := MiniActorScene.instantiate()
		actor.data = pd               # injecte la même PlayerData persistante
		add_child(actor)
		# place-le sur un spawn (à adapter)
		actor.position = Vector3(pd.index * 2.5, 0, 0)
