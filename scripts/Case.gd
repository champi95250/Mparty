@tool
extends Node3D
class_name Case

enum CaseType { START, BLUE, RED, GREEN, SHOP, STAR, EVENT, WARP }

@export var type: CaseType = CaseType.BLUE : set = _set_type
@export var coin_delta: int = 0
@export var consume_step_on_land: bool = true
@export var mesh_path: NodePath
@export var next_cases: Array[NodePath] = [] : set = _set_next_cases
@export var build_paths_in_editor := true : set = _set_build_paths

#Emission Case 
@export var highlight_color := Color(1, 1, 0) # jaune
@export var highlight_strength := 1.2

var _mesh: MeshInstance3D

# >>> AJOUTS <<<
var _last_self_pos: Vector3 = Vector3.INF
var _last_dest_pos := {}
#var _watching: Array[Node3D] = []

const PATH_PREFIX := "_PathTo_"

func _work_root() -> Node:
	# Priorité : la scène ouverte (owner)
	if owner != null:
		return owner
	# En dehors de l'arbre pendant un reload -> rien à faire
	if !is_inside_tree():
		return null
	# En jeu / scène courante
	var tree := get_tree()
	if tree != null and tree.current_scene != null:
		return tree.current_scene
	return get_parent() # fallback doux


func _safe_get(path: NodePath) -> Node:
	if path == NodePath(""):
		return null
	# 1) depuis self (paths relatifs)
	var n := get_node_or_null(path)
	if n != null:
		return n
	# 2) depuis la racine de travail si dispo
	var root := _work_root()
	if root != null and root != self:
		n = root.get_node_or_null(path)
		if n != null:
			return n
	# 3) path absolu : éviter si tree nul
	if path.is_absolute() and is_inside_tree():
		return get_tree().root.get_node_or_null(path)
	return null




func _enter_tree():
	if Engine.is_editor_hint():
		set_notify_transform(true)

func _ready():
	if Engine.is_editor_hint():
		set_process(true)
		call_deferred("_editor_refresh")

func _exit_tree():
	if Engine.is_editor_hint():
		set_notify_transform(false)

func _process(_dt):
	if !Engine.is_editor_hint():
		return
	if _positions_changed():
		_update_paths()  # met à jour sans recréer

func _notification(what):
	if !Engine.is_editor_hint():
		return
	if what == NOTIFICATION_TRANSFORM_CHANGED:
		# déplacement de la case source
		_update_paths()

# -----------------------------
# Setters
# -----------------------------
func _set_type(v):
	type = v
	match type:
		CaseType.SHOP, CaseType.STAR, CaseType.EVENT:
			consume_step_on_land = false
		_:
			consume_step_on_land = true
	_apply_color()

func _set_next_cases(v: Array[NodePath]):
	next_cases = v
	if Engine.is_editor_hint():
		# éviter d’agir si pas dans l’arbre (reload)
		if is_inside_tree():
			call_deferred("_editor_refresh") # fera cache+couleur+paths
	else:
		_update_paths()


func _set_build_paths(v: bool):
	build_paths_in_editor = v
	if Engine.is_editor_hint() and is_inside_tree():
		call_deferred("_update_paths")


# -----------------------------
# Utilitaires
# -----------------------------
func get_next_cases() -> Array[Case]:
	var out: Array[Case] = []
	for p in next_cases:
		var n := _safe_get(p)
		if n is Case and n != self and not out.has(n):
			out.append(n)
	return out

func can_move_to(target) -> bool:
	var t: Case = null
	if target is NodePath:
		var n := _safe_get(target)
		if n is Case: t = n
	elif target is Case:
		t = target
	if t == null or t == self: return false
	for c in get_next_cases():
		if c == t: return true
	return false

# -----------------------------
# Watchers (destinations)
# -----------------------------
func _setup_dest_watchers():
	# déconnecte
	pass

func _on_dest_transform_changed():
	if Engine.is_editor_hint():
		_update_paths()

# -----------------------------
# Détection de changements
# -----------------------------
func _positions_changed() -> bool:
	var changed := false

	# source
	var cur_self := global_transform.origin
	if _last_self_pos == Vector3.INF or _last_self_pos.distance_to(cur_self) > 0.0001:
		_last_self_pos = cur_self
		changed = true

	# destinations
	var now := {}
	for dest in get_next_cases():
		now[str(dest.get_path())] = dest.global_transform.origin

	if now.size() != _last_dest_pos.size():
		_last_dest_pos = now
		changed = true
	else:
		for k in now.keys():
			if !_last_dest_pos.has(k) or _last_dest_pos[k].distance_to(now[k]) > 0.0001:
				_last_dest_pos = now
				changed = true
				break

	return changed

# -----------------------------
# PATHS (éditeur) — mise à jour en place
# -----------------------------
func _update_paths():
	# supprime seulement les chemins vers des destinations qui n’existent plus
	if !is_inside_tree():
		return
	for c in get_children():
		if c is Path3D and c.name.begins_with(PATH_PREFIX):
			var dest_name := c.name.substr(PATH_PREFIX.length())
			var still_here := false
			for d in get_next_cases():
				if d.name == dest_name:
					still_here = true
					break
			if !still_here:
				c.queue_free()

	if !Engine.is_editor_hint() or !build_paths_in_editor:
		return

	var a := global_transform.origin
	var scene_owner := _work_root()

	for dest in get_next_cases():
		var b := dest.global_transform.origin
		if a.distance_to(b) < 0.01:
			continue

		var path_name := "%s%s" % [PATH_PREFIX, dest.name]
		var path := get_node_or_null(path_name) as Path3D
		if path == null:
			path = Path3D.new()
			path.name = path_name
			path.top_level = true
			path.global_transform = Transform3D()
			add_child(path)
			if scene_owner != null:
				path.owner = scene_owner       # ← important pour l’éditeur

			var curve := Curve3D.new()
			curve.add_point(a)
			curve.add_point(b)
			path.curve = curve
		else:
			# met à jour les deux points
			if path.curve == null:
				path.curve = Curve3D.new()
				path.curve.add_point(a)
				path.curve.add_point(b)
			else:
				if path.curve.point_count < 2:
					path.curve.clear_points()
					path.curve.add_point(a)
					path.curve.add_point(b)
				else:
					path.curve.set_point_position(0, a)
					path.curve.set_point_position(1, b)

# -----------------------------
# Mesh & Couleur
# -----------------------------
func _cache_mesh():
	_mesh = null
	if mesh_path != NodePath(""):
		_mesh = _safe_get(mesh_path) as MeshInstance3D
	if _mesh == null:
		_mesh = get_node_or_null("mdl_case") as MeshInstance3D

func _get_unique_mat() -> StandardMaterial3D:
	if _mesh == null:
		return null
	var mat := _mesh.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
	else:
		mat = mat.duplicate(true) as StandardMaterial3D
	mat.resource_local_to_scene = true
	_mesh.material_override = mat
	return mat

func _apply_color():
	#if !Engine.is_editor_hint(): return
	if _mesh == null: _cache_mesh()
	if _mesh == null: return
	var mat := _get_unique_mat()
	if mat == null: return
	match type:
		CaseType.BLUE:  mat.albedo_color = Color(0.2,0.6,1.0)
		CaseType.RED:   mat.albedo_color = Color(1.0,0.2,0.2)
		CaseType.GREEN: mat.albedo_color = Color(0.2,1.0,0.4)
		CaseType.SHOP:  mat.albedo_color = Color(1.0,0.8,0.2)
		CaseType.STAR:  mat.albedo_color = Color(1.0,1.0,0.3)
		CaseType.EVENT: mat.albedo_color = Color(0.7,0.4,1.0)
		CaseType.WARP:  mat.albedo_color = Color(0.4,1.0,1.0)
		_:              mat.albedo_color = Color(0.8,0.8,0.8)

func _editor_refresh():
	_cache_mesh()
	_apply_color()
	_setup_dest_watchers()
	_update_paths()
	print("owner de ", name, " = ", owner)
	

func set_highlight(on: bool) -> void:
	var gi := get_node_or_null(mesh_path) as GeometryInstance3D
	if gi == null: return
	var mat := gi.material_override as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		gi.material_override = mat
	if on:
		mat.emission_enabled = true
		mat.emission = highlight_color
		mat.emission_energy = highlight_strength
	else:
		mat.emission_enabled = false
