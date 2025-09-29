# Stocke la liste des joueurs (données persistantes) et utilitaires de scène.
# Singleton Autoload (Project Settings → Autoload).
extends Node

# --------- DONNÉES PERSISTANTES ---------
var roster: Array[PlayerData] = []  # la "fiche" de chaque joueur

func setup_default_roster(num_players: int = 4) -> void:
	roster.clear()
	for i in range(num_players):
		var pd := PlayerData.new()
		pd.index = i
		pd.name = "P%d" % (i + 1)
		pd.skin = i   # 0..3
		pd.coins = 0
		pd.stars = 0
		# Optionnel: récupérer l'id manette assigné
		pd.device_id = GamepadManager.get_device_for_player(i)
		roster.append(pd)
