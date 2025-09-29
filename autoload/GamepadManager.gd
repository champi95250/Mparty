# Gère jusqu’à 4 manettes : attribution auto, (dé)connexion à chaud, signaux pour l’UI.
# Singleton (Autoload) : expose get_device_for_player() et force_assign().
extends Node

## --------- SIGNALS ---------
## Emis quand un device est attribué ou libéré
signal player_assigned(player_index: int, device_id: int, device_name: String)
signal player_unassigned(player_index: int)

## --------- CONFIG ---------
## Nombre max de joueurs qu’on veut gérer
const MAX_PLAYERS := 4

## --------- ETAT INTERNE ---------
## player_device[i] = device_id attribué au joueur i (0..3), ou null si aucun
var player_device: Array = [null, null, null,]

func _ready() -> void:
	# Complète le tableau à la bonne taille
	while player_device.size() < MAX_PLAYERS:
		player_device.append(null)

	# Au démarrage, on détecte les manettes déjà branchées
	_auto_assign_existing()
	# On écoute les (dé)connexions à chaud
	Input.joy_connection_changed.connect(_on_joy_connection_changed)

func _auto_assign_existing() -> void:
	for device_id in Input.get_connected_joypads():
		_try_assign_device(device_id)

func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	if connected:
		_try_assign_device(device_id)
	else:
		_remove_device_if_assigned(device_id)

func _try_assign_device(device_id: int) -> void:
	# Si déjà attribué, on ne fait rien
	for i in range(MAX_PLAYERS):
		if player_device[i] == device_id:
			return
	# Cherche le premier slot libre
	for i in range(MAX_PLAYERS):
		if player_device[i] == null:
			player_device[i] = device_id
			var player_name := Input.get_joy_name(device_id)
			emit_signal("player_assigned", i, device_id, player_name)
			print("Attribué: P", i+1, " ⇨ device ", device_id, " (", player_name, ")")
			return
	# Si on arrive ici : toutes les places sont prises → on ignore ce device

func _remove_device_if_assigned(device_id: int) -> void:
	for i in range(MAX_PLAYERS):
		if player_device[i] == device_id:
			player_device[i] = null
			emit_signal("player_unassigned", i)
			print("Libéré: P", i+1, " (device ", device_id, ")")
			return

## --------- API PUBLIQUE ---------
func get_device_for_player(player_index: int) -> int:
	# Retourne -1 si pas de device attribué (utile côté PlayerInput)
	var d = player_device[player_index] if player_index >= 0 and player_index < MAX_PLAYERS else null
	return d if d != null else -1

func force_assign(player_index: int, device_id: int) -> void:
	# Permet d’imposer une manette précise à un joueur (menu d’options plus tard)
	# Libère le device s’il était ailleurs, libère l’ancien device de ce joueur, puis assigne.
	_remove_device_if_assigned(device_id)
	if player_index >= 0 and player_index < MAX_PLAYERS:
		if player_device[player_index] != null:
			# libère l’ancien device
			var old = player_device[player_index]
			player_device[player_index] = null
			emit_signal("player_unassigned", player_index)
			print("Remplace device ", old, " pour P", player_index+1)
		player_device[player_index] = device_id
		emit_signal("player_assigned", player_index, device_id, Input.get_joy_name(device_id))
