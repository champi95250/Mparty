@tool
extends Node
class_name BoardManager

## ----- CONFIG -----
## Si tes Case sont sous un sous-noeud dédié (ex: "Cases"), renseigne-le ici.
@export var cases_root: Node

## Si tu utilises un groupe "case" sur tes Case, active ce scan pour aller plus vite (facultatif)
@export var prefer_group_scan := false

## ----- BOUTONS ÉDITEUR (toggles) -----
@export var editor_validate_now := false : set = _editor_btn_validate
@export var editor_rebuild_all_paths := false : set = _editor_btn_rebuild_paths
@export var editor_refresh_graph := false : set = _editor_btn_refresh_graph

## ----- SIGNAUX -----
signal graph_changed(graph: Dictionary)                      # émis après build_graph()
# signal case_clicked(c: Case)                                 # si tu branches un picker plus tard
signal highlight_cases(cases: Array[Case], on: bool)         # à relier à un système de highlight

## ----- ETAT -----
var _graph: Dictionary = {}          # Case -> Array[Case]
var _cached_cases: Array = []        # cache des Case
var _starts: Array = []              # Case de type START

# ===== Cycle de vie =====
func _ready():
	if Engine.is_editor_hint():
		_scan_cases()
		_build_graph()
		# petit check automatique en éditeur
		_validate_board()

# ===== SCAN =====
func get_all_cases() -> Array:
	return _cached_cases.duplicate()

func _scan_cases():
	_cached_cases.clear()
	var root := (cases_root if cases_root != null else self)
	if prefer_group_scan:
		for n in get_tree().get_nodes_in_group("case"):
			if n is Case:
				_cached_cases.append(n)
	else:
		_collect_cases_recursive(root, _cached_cases)
	# starts
	_starts = []
	for c in _cached_cases:
		if c.type == Case.CaseType.START:
			_starts.append(c)

func _collect_cases_recursive(n: Node, out: Array) -> void:
	for ch in n.get_children():
		if ch is Case:
			out.append(ch)
		_collect_cases_recursive(ch, out)

# ===== GRAPHE =====
func build_graph() -> Dictionary:
	_scan_cases()
	_build_graph()
	return _graph

func _build_graph():
	_graph.clear()
	for c in _cached_cases:
		_graph[c] = c.get_next_cases()
	emit_signal("graph_changed", _graph)

func get_graph() -> Dictionary:
	return _graph

func neighbors(of: Case) -> Array:
	return (_graph.get(of, []) as Array)

# ===== REQUETES / OUTILS =====
func find_case_by_name(name: String) -> Case:
	for c in _cached_cases:
		if c.name == name:
			return c
	return null

func get_starts() -> Array:
	return _starts.duplicate()

## Cases atteignables en 'max_steps' pas (BFS)
func reachable_from(start: Case, max_steps: int = 99) -> Array[Case]:
	if start == null:
		return []
	var out: Array[Case] = []
	var q: Array[Case] = [start]
	var dist := {start: 0}
	while q.size() > 0:
		var cur: Case = q.pop_front()
		out.append(cur)
		var d: int = dist[cur]
		if d >= max_steps:
			continue
		for nxt in neighbors(cur):
			if !dist.has(nxt):
				dist[nxt] = d + 1
				q.append(nxt)
	return out

func shortest_path(a: Case, b: Case, max_steps := 256) -> Array[Case]:
	if a == null or b == null:
		return []
	if a == b:
		return [a]
	var q: Array[Case] = [a]
	var prev := {a: null}
	while q.size() > 0 and prev.size() <= max_steps:
		var cur: Case = q.pop_front()
		for nxt in neighbors(cur):
			if !prev.has(nxt):
				prev[nxt] = cur
				if nxt == b:
					return _reconstruct_path(prev, b)
				q.append(nxt)
	return []

func _reconstruct_path(prev: Dictionary, end: Case) -> Array[Case]:
	var path: Array[Case] = []
	var cur: Case = end
	while cur != null:
		path.push_front(cur)
		cur = prev[cur]
	return path


## Détection de “cul-de-sac” (utile pour level design)
func dead_ends() -> Array:
	var out: Array = []
	for c in _cached_cases:
		if neighbors(c).is_empty():
			out.append(c)
	return out
	
func reachable_exact(start: Case, steps: int) -> Array[Case]:
	if start == null or steps <= 0:
		return []
	var q: Array[Case] = [start]
	var dist := {start: 0}
	while q.size() > 0:
		var cur: Case = q.pop_front()
		var d: int = dist[cur]
		for nxt in neighbors(cur):
			if !dist.has(nxt):
				dist[nxt] = d + 1
				q.append(nxt)
	var out: Array[Case] = []
	for c in dist.keys():
		if dist[c] == steps:
			out.append(c)
	return out

# --- Helpers internes ---
func _state_key(c: Case, used: int) -> String:
	return str(c.get_instance_id()) + "#" + str(used)

# EXACTEMENT N PAS (revisites autorisées, coût = 1 si on atterrit sur une case qui consomme, sinon 0)
func reachable_exact_allow_revisit(start: Case, steps: int) -> Array[Case]:
	if start == null or steps <= 0:
		return []
	var q: Array = [ {"c": start, "u": 0} ]  # u = pas consommés
	var seen := { _state_key(start, 0): true }
	var at_steps := {}  # Set de cases atteintes avec "steps" pas

	while q.size() > 0:
		var st = q.pop_front()
		var cur: Case = st["c"]
		var used: int = st["u"]

		if used == steps:
			at_steps[cur] = true
			continue

		for nb in neighbors(cur):
			if !(nb is Case) or nb == null:
				continue
			var cost := 1 if nb.consume_step_on_land else 0
			var nu := used + cost
			if nu > steps:
				continue
			var key := _state_key(nb, nu)
			if !seen.has(key):
				seen[key] = true
				q.append({ "c": nb, "u": nu })

	var out: Array[Case] = []
	for c in at_steps.keys():
		out.append(c as Case)
	return out

# Chemin d'EXACTEMENT N PAS entre a et b (mêmes règles de coût)
func path_exact_steps(a: Case, b: Case, steps: int) -> Array[Case]:
	if a == null or b == null or steps < 0:
		return []
	var q: Array = [ {"c": a, "u": 0} ]
	var start_key := _state_key(a, 0)
	var seen := { start_key: true }
	var parent := {}              # parent[state_key] = prev_state_key
	var node_for := { start_key: a } # state_key -> Case
	var found_key := ""

	while q.size() > 0:
		var st = q.pop_front()
		var cur: Case = st["c"]
		var used: int = st["u"]

		if used == steps and cur == b:
			found_key = _state_key(cur, used)
			break

		for nb in neighbors(cur):
			if !(nb is Case) or nb == null:
				continue
			var cost := 1 if nb.consume_step_on_land else 0
			var nu := used + cost
			if nu > steps:
				continue
			var nk := _state_key(nb, nu)
			if !seen.has(nk):
				seen[nk] = true
				parent[nk] = _state_key(cur, used)
				node_for[nk] = nb
				q.append({ "c": nb, "u": nu })

	if found_key == "":
		return []  # pas de chemin exact trouvé

	# reconstruction
	var path: Array[Case] = []
	var k := found_key
	while parent.has(k):
		path.push_front(node_for[k] as Case)
		k = parent[k]
	# ajouter la case de départ (clé racine)
	path.push_front(a)
	return path

	
func _dfs_exact(cur: Case, target: Case, steps: int, depth: int, path: Array[Case]) -> bool:
	if depth == steps:
		return cur == target
	for nb in neighbors(cur):
		path.append(nb)
		if _dfs_exact(nb, target, steps, depth + 1, path):
			return true
		path.pop_back()
	return false


## Force la reconstruction des Path3D de toutes les Case (éditeur)
func rebuild_all_paths_in_editor():
	if !Engine.is_editor_hint():
		return
	for c in _cached_cases:
		var cc: Case = c  # on donne le type au compilateur
		if cc.has_method("_editor_refresh"):
			cc._editor_refresh()
		else:
			var old: bool = cc.build_paths_in_editor  # 👈 type explicite
			cc.build_paths_in_editor = false
			cc.build_paths_in_editor = old

## Optionnel : déclencher un highlight externe (UI / shader / billboard)
func show_choices(from: Case, on := true):
	var list := (neighbors(from) if from != null else [])
	emit_signal("highlight_cases", list, on)

# ===== VALIDATION =====
func validate_board() -> void:
	_validate_board()

func _validate_board():
	if _cached_cases.is_empty():
		push_warning("BoardManager: aucune Case trouvée sous '%s'." % name)
		return

	# 1) liens invalides
	for c in _cached_cases:
		for p in c.next_cases:
			var n: Node = c.get_node_or_null(p)  # 👈 type explicite
			if n == null or !(n is Case):
				push_error("Case '%s' référence un next_cases invalide: %s" % [c.name, str(p)])

	# 2) boucles triviales
	for c in _cached_cases:
		if c.can_move_to(c):
			push_error("Boucle: %s -> %s" % [c.name, c.name])

	# 3) inatteignables depuis START
	if _starts.size() > 0:
		var reach := {}
		for s in _starts:
			for r in reachable_from(s, 999):
				reach[r] = true
		for c in _cached_cases:
			if !reach.has(c):
				push_warning("Inatteignable depuis un START: %s" % c.name)
	else:
		push_warning("Aucune Case de type START détectée (facultatif).")

# ===== BOUTONS (éditeur) =====
func _editor_btn_validate(v: bool) -> void:
	editor_validate_now = false
	if Engine.is_editor_hint():
		_scan_cases()
		_build_graph()
		_validate_board()

func _editor_btn_rebuild_paths(v: bool) -> void:
	editor_rebuild_all_paths = false
	if Engine.is_editor_hint():
		_scan_cases()
		rebuild_all_paths_in_editor()

func _editor_btn_refresh_graph(v: bool) -> void:
	editor_refresh_graph = false
	if Engine.is_editor_hint():
		_scan_cases()
		_build_graph()
