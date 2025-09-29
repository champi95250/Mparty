# Acteur contrôlable pour mini-jeux : crée/branche PlayerInput et applique le skin.
# Robuste: tolère l'absence de nœud "PlayerInput" et le nom de modèle (chara/Chara) réglable.
extends CharacterBody3D

@export var data: Resource          # PlayerData (optionnel). Si null, on prendra index=0.
@export var move_speed: float = 6.0

# Fais glisser ici ton nœud visuel (l'instance de CharaBase) depuis la scène
@export var chara_path: NodePath = ^"chara"   # par défaut "chara" (comme ta scène)

const PlayerInputScript := preload("res://script/PlayerInput.gd")

var input: Node = null
var chara: Node3D = null
var _idx: int = 0

func _ready() -> void:
	# --- Quel index joueur ? ---
	_idx = 0
	if data != null and "index" in data:
		_idx = int(data.index)

	# --- Récupérer ou créer PlayerInput ---
	input = get_node_or_null(^"PlayerInput")
	if input == null:
		input = PlayerInputScript.new()
		input.name = "PlayerInput"
		add_child(input)
	input.set("player_index", _idx)

	# --- Récupérer le modèle (CharaBase) ---
	chara = get_node_or_null(chara_path)
	if chara == null:
		# tolérance: essaie "Chara" si "chara" n'existe pas
		chara = get_node_or_null(^"Chara")
	if chara != null:
		chara.set("player_index", _idx)
		if chara.has_method("_apply_skin"):
			chara.call("_apply_skin")
	else:
		push_warning("MiniActor: 'chara' introuvable. Assigne 'chara_path' dans l'inspecteur.")

func _physics_process(dt: float) -> void:
	var mv: Vector2 = Vector2.ZERO
	if input != null:
		mv = input.get("move")
	var wish := Vector3(mv.x, 0.0, -mv.y) * move_speed

	velocity.x = wish.x
	velocity.z = wish.z
	move_and_slide()

	if chara != null and wish.length() > 0.05:
		chara.rotation.y = atan2(wish.x, wish.z)
