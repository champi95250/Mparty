extends Node3D
class_name Pawn

enum PlayerId { P1, P2, P3, P4 }

@export var player_id: PlayerId = PlayerId.P1 : set = _set_player
@export var color: Color = Color.RED : set = _set_color
@export var move_speed := 4.0                          # m/s le long du chemin
@export var board_manager_path: NodePath               # drag & drop le BoardManager
@export var model_path: NodePath = ^"Model"            # MeshInstance3D pour colorier
@export var label_path: NodePath = ^"Name3D"           # Label3D facultatif (P1/P2…)
@export var steps_label_path: NodePath = ^"StepsLabel3D"   # <-- nouveau Label3D

# état
var current_case: Case = null
var _bm: BoardManager
var inventory: Array = []         # objets du joueur (strings/ressources)
var can_act := false              # verrou d’action au début du tour

# état pour l’affichage des pas restants
var _is_my_turn := false
var _steps_left := 0
var _steps_lbl: Label3D

signal action_selected(action: String, pawn: Pawn)     # "use_item" | "roll_dice" | "view_map"
signal move_finished(pawn: Pawn, case: Case)
signal no_steps_left

func _ready():
	_bm = (get_node_or_null(board_manager_path) as BoardManager)
	_steps_lbl = get_node_or_null(steps_label_path) as Label3D
	if _steps_lbl:
		_steps_lbl.visible = false
	_apply_visuals()
	_update_label()

func _process(_dt: float) -> void:
	# billboard simple pour garder le StepsLabel lisible
	if _steps_lbl and _steps_lbl.visible:
		var cam := get_viewport().get_camera_3d()
		if cam:
			_steps_lbl.look_at(cam.global_transform.origin, Vector3.UP)

func _set_player(v: PlayerId) -> void:
	player_id = v
	# Couleurs canon :
	match v:
		PlayerId.P1: color = Color(1, 0.2, 0.2)   # rouge
		PlayerId.P2: color = Color(0.2, 0.4, 1)   # bleu
		PlayerId.P3: color = Color(1, 0.9, 0.2)   # jaune
		PlayerId.P4: color = Color(0.2, 0.9, 0.2) # vert
	_apply_visuals()
	_update_label()

func _set_color(c: Color) -> void:
	color = c
	_apply_visuals()

func _apply_visuals() -> void:
	var m := get_node_or_null(model_path)
	if m and m is GeometryInstance3D:
		# Mat simple par override :
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		m.material_override = mat

func _update_label() -> void:
	var l := get_node_or_null(label_path) as Label3D
	if l:
		match player_id:
			PlayerId.P1: l.text = "P1"
			PlayerId.P2: l.text = "P2"
			PlayerId.P3: l.text = "P3"
			PlayerId.P4: l.text = "P4"
			_:          l.text = "P?"

# --- UI Steps (API appelée par le TurnManager / logique de dé) ---
func set_turn_active(active: bool) -> void:
	_is_my_turn = active
	if !_is_my_turn:
		_steps_left = 0
	_update_steps_ui()

func begin_move_with_roll(steps: int) -> void:
	_steps_left = max(0, steps)
	_update_steps_ui(true)

func consume_step(delta: int = 1) -> void:
	if delta <= 0:
		return
	_steps_left = max(0, _steps_left - delta)
	_update_steps_ui(true)
	if _steps_left == 0:
		emit_signal("no_steps_left")

func _update_steps_ui(pop: bool = false) -> void:
	if _steps_lbl == null:
		return
	var show := _is_my_turn and _steps_left > 0
	_steps_lbl.visible = show
	_steps_lbl.text = str(_steps_left)
	if show and pop:
		_pop_steps_label()

func _pop_steps_label() -> void:
	if _steps_lbl == null:
		return
	var tw := create_tween()
	tw.tween_property(_steps_lbl, "scale", Vector3.ONE * 1.15, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_steps_lbl, "scale", Vector3.ONE, 0.10).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

# --- Placement de départ ---
func place_on_case(c: Case, keep_height: bool = true) -> void:
	if c == null:
		push_error("Pawn.place_on_case: case null")
		return
	current_case = c
	var p := c.global_transform.origin
	if keep_height:
		p.y = global_transform.origin.y
	global_transform.origin = p

# --- Début de tour : ouvrir le mini-menu d’actions ---
func start_turn():
	can_act = true
	_show_action_menu()

# Menu ultra simple (3 actions). Tu peux remplacer par une UI plus jolie plus tard.
func _show_action_menu():
	if !can_act: return
	var options := []
	if inventory.size() > 0:
		options.append("use_item")
	options.append("roll_dice")
	options.append("view_map")
	print("[", _player_tag(), "] Actions: ", options)

func _player_tag() -> String:
	return "P%d" % int(player_id + 1)

func _unhandled_input(event):
	if !can_act: return
	if event.is_action_pressed("ui_accept"):
		if inventory.size() == 0:
			_on_pick_action("roll_dice")
	elif event.is_action_pressed("ui_select"):
		_on_pick_action("view_map")
	elif event.is_action_pressed("ui_cancel"):
		if inventory.size() > 0:
			_on_pick_action("use_item")

	if event is InputEventKey and event.pressed:
		match event.keycode:
			Key.KEY_1:
				if inventory.size() > 0:
					_on_pick_action("use_item")
				else:
					_on_pick_action("roll_dice")
			Key.KEY_2:
				_on_pick_action("roll_dice")
			Key.KEY_3:
				_on_pick_action("view_map")

func _on_pick_action(a: String):
	if !can_act: return
	can_act = false
	emit_signal("action_selected", a, self)

# --- Déplacement le long d’un chemin (liste de Case) ---
# Met à jour automatiquement le StepsLabel quand une case consomme un pas.
func move_along_cases(path: Array[Case]) -> void:
	if path.is_empty():
		emit_signal("move_finished", self, current_case)
		return

	# Si la première est la case actuelle, on la saute pour le mouvement
	var start_idx := 0
	if path[0] == current_case:
		start_idx = 1

	for i in range(start_idx, path.size()):
		var c: Case = path[i]
		var tgt := c.global_transform.origin
		await _tween_to(tgt)
		current_case = c
		# On vient "d'atterrir" sur c : consomme potentiellement un pas
		if c.consume_step_on_land:
			consume_step(1)
			if _steps_left == 0:
				# s'il faut stopper net quand plus de pas, on peut break ici
				# break
				pass

	emit_signal("move_finished", self, current_case)

func _tween_to(target: Vector3) -> void:
	var start := global_transform.origin
	var dist := start.distance_to(target)
	var dur := maxf(0.01, dist / move_speed)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "global_transform:origin", target, dur)
	await tw.finished
