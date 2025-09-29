# Petit HUD 2D pour voir en temps réel les entrées de P1..P4 (débogage).
# Crée 4 PlayerInput et affiche device + valeurs (move/look/RT/LT/A/B/…).
extends Control

@onready var label_p1: Label = $Panel/VBoxContainer/P1
@onready var label_p2: Label = $Panel/VBoxContainer/P2
@onready var label_p3: Label = $Panel/VBoxContainer/P3
@onready var label_p4: Label = $Panel/VBoxContainer/P4
@onready var labels: Array[Label] = [label_p1, label_p2, label_p3, label_p4]

# ⚠️ chemin mis à jour selon ton rangement (dossier "script")
const PlayerInputScript := preload("res://script/PlayerInput.gd")

var readers: Array[Node] = []

func _ready() -> void:
	# instancie 4 lecteurs d’entrée (0..3)
	for i in range(4):
		var r: Node = PlayerInputScript.new()
		r.set("player_index", i)
		add_child(r)
		readers.append(r)

	# Signaux (renommer le paramètre pour éviter "name" de Node)
	GamepadManager.player_assigned.connect(func(player_index: int, device_id: int, device_name: String):
		labels[player_index].text = "P%d: %s (id %d)" % [player_index + 1, device_name, device_id]
	)
	GamepadManager.player_unassigned.connect(func(player_index: int):
		labels[player_index].text = "P%d: [AUCUNE MANETTE]" % [player_index + 1]
	)

	# État initial
	for i in range(4):
		var dev := GamepadManager.get_device_for_player(i)
		if dev >= 0:
			labels[i].text = "P%d: %s (id %d)" % [i + 1, Input.get_joy_name(dev), dev]
		else:
			labels[i].text = "P%d: [AUCUNE MANETTE]" % [i + 1]

func _process(_dt: float) -> void:
	for i in range(4):
		var r: Node = readers[i]

		var head: String = labels[i].text.split("\n")[0]

		var move: Vector2 = Vector2(r.get("move"))
		var look: Vector2 = Vector2(r.get("look"))
		var lt: float = float(r.get("lt"))
		var rt: float = float(r.get("rt"))
		var btn_a: bool = bool(r.get("btn_a"))
		var btn_b: bool = bool(r.get("btn_b"))
		var btn_x: bool = bool(r.get("btn_x"))
		var btn_y: bool = bool(r.get("btn_y"))
		var btn_start: bool = bool(r.get("btn_start"))
		var dpad: Vector2 = Vector2(r.get("dpad"))

		labels[i].text = "%s\nmove=%s  look=%s  LT=%.2f RT=%.2f  A=%s B=%s X=%s Y=%s  Start=%s  dpad=%s" % [
			head, move.round(), look.round(), lt, rt,
			btn_a, btn_b, btn_x, btn_y, btn_start, dpad
		]
