# res://scripts/turn_manager.gd
extends Node
class_name TurnManager

@export var board_manager_path: NodePath
@export var pawn_scene: PackedScene           # glisse ton Pawn.tscn ici
@export_range(1, 4) var max_players := 4

var _bm: BoardManager
var _pawns: Array[Pawn] = []
var _turn_index: int = 0
var _rng := RandomNumberGenerator.new()
var _active_pawn: Pawn = null
var _choice_list: Array[Case] = []
var _last_roll := 0
var _choice_index := 0
var _awaiting_choice := false


func _ready():
	_rng.randomize()
	_bm = get_node(board_manager_path) as BoardManager
	_bm.build_graph()
	_bm.graph_changed.connect(_on_graph_changed)
	_spawn_players()
	if _pawns.size() > 0:
		_start_turn_of(_pawns[_turn_index])

func _on_graph_changed(_g: Dictionary) -> void:
	# (optionnel) au rebuild du graphe on annule une sélection en cours
	if _awaiting_choice:
		_cancel_choice()

func _highlight_set(list: Array[Case], on: bool) -> void:
	for c in list:
		if c and c.has_method("set_highlight"):
			c.set_highlight(on)

func _start_choice(p: Pawn, reach: Array[Case]) -> void:
	_active_pawn = p
	_choice_list = reach.duplicate()
	# on enlève la case actuelle si présente
	_choice_list = _choice_list.filter(func(c): return c != p.current_case)
	if _choice_list.is_empty():
		_end_turn()
		return
	_choice_index = 0
	_awaiting_choice = true
	_highlight_set(_choice_list, true)
	_show_selected_only() # met en avant la sélection courante

func _cancel_choice() -> void:
	if _choice_list.size() > 0:
		_highlight_set(_choice_list, false)
	_choice_list.clear()
	_choice_index = 0
	_active_pawn = null
	_awaiting_choice = false

func _show_selected_only() -> void:
	# Option: met juste la sélection plus “forte”
	for i in _choice_list.size():
		var c := _choice_list[i]
		if c and c.has_method("set_highlight"):
			c.set_highlight(true) # on pourrait moduler l’intensité si tu veux


func _spawn_players():
	var starts: Array = _bm.get_starts()
	if starts.is_empty():
		push_error("TurnManager: aucune case START trouvée.")
		return

	var count := max_players
	for i in count:
		var p := pawn_scene.instantiate() as Pawn
		add_child(p)
		var names := Pawn.PlayerId.keys()
		p.player_id = Pawn.PlayerId[names[i % names.size()]]                        # couleurs auto
		p.board_manager_path = board_manager_path

		var start_case := starts[i % starts.size()] as Case
		# petit décalage visuel pour pas stacker
		var offset := Vector3((i - (count-1)*0.5) * 0.6, 0, 0)
		p.place_on_case(start_case)
		p.global_transform.origin += offset

		p.action_selected.connect(_on_pawn_action_selected)
		p.move_finished.connect(_on_pawn_move_finished)
		_pawns.append(p)

func _start_turn_of(p: Pawn) -> void:
	p.start_turn()

func _on_pawn_action_selected(action: String, p: Pawn) -> void:
	match action:
		"use_item":
			_use_item(p)
		"roll_dice":
			_roll_and_move(p)
		"view_map":
			_view_map(p)

func _use_item(p: Pawn) -> void:
	if p.inventory.is_empty():
		p.can_act = true
		p.start_turn()
		return
	# TODO: appliquer l’objet
	p.inventory.clear()
	_end_turn()

func _view_map(p: Pawn) -> void:
	# TODO: ouvrir une caméra libre / UI map.
	# On ne consomme pas l’action → retour menu.
	p.can_act = true
	p.start_turn()

func _roll_and_move(p: Pawn) -> void:
	_last_roll = _rng.randi_range(1, 10)
	print("[%s] roll = %d" % [str(p.player_id), _last_roll])

	var reach: Array[Case] = _bm.reachable_exact_allow_revisit(p.current_case, _last_roll)
	if reach.is_empty():
		_end_turn()
		return

	_start_choice(p, reach)


func _on_pawn_move_finished(p: Pawn, landed: Case) -> void:
	# TODO: appliquer effet de case (coins, events, etc.)
	_end_turn()

func _end_turn() -> void:
	_turn_index = (_turn_index + 1) % _pawns.size()
	_start_turn_of(_pawns[_turn_index])

func _unhandled_input(event):
	if !_awaiting_choice:
		return
	if event.is_action_pressed("ui_left") or (event is InputEventKey and event.pressed and event.keycode == Key.KEY_A):
		_choice_index = (_choice_index - 1 + _choice_list.size()) % _choice_list.size()
		_show_selected_only()
	elif event.is_action_pressed("ui_right") or (event is InputEventKey and event.pressed and event.keycode == Key.KEY_D):
		_choice_index = (_choice_index + 1) % _choice_list.size()
		_show_selected_only()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and (event.keycode == Key.KEY_ENTER or event.keycode == Key.KEY_SPACE)):
		_confirm_choice()
	elif event.is_action_pressed("ui_cancel"):
		_cancel_choice()
		_end_turn()  # on peut aussi relancer le choix si tu préfères

func _confirm_choice():
	if !_awaiting_choice or _active_pawn == null:
		return
	var target := _choice_list[_choice_index] as Case
	_highlight_set(_choice_list, false)
	_awaiting_choice = false

	var path: Array[Case] = _bm.path_exact_steps(_active_pawn.current_case, target, _last_roll)
	if path.is_empty():
		# Sécurité (ne devrait pas arriver si target ∈ reachable_exact_allow_revisit)
		path = _bm.shortest_path(_active_pawn.current_case, target)

	_active_pawn.move_along_cases(path)
