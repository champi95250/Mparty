# Applique un matériau de skin (chara_1.tres, chara_2.tres, …) selon player_index
# à TOUTES les surfaces de TOUS les meshes sous ce personnage.
extends Node3D

# Glisse ici tes .tres : chara_1.tres, chara_2.tres, chara_3.tres, chara_4.tres
@export var skins: Array[Material]

# 0 = P1, 1 = P2, 2 = P3, 3 = P4...
@export var player_index: int = 0

# (Optionnel) si tu veux cibler des meshes précis, liste leurs NodePath ici.
# Laisse vide pour appliquer à tous automatiquement.
@export var mesh_paths: Array[NodePath] = []

func _ready() -> void:
	_apply_skin()

func _apply_skin() -> void:
	if skins.is_empty():
		push_warning("Ajoute tes matériaux .tres dans 'skins' (chara_1.tres, etc.).")
		return
	var mat = skins[player_index % skins.size()]

	var targets: Array = []
	if mesh_paths.is_empty():
		targets = _collect_all_meshes(self)
	else:
		for p in mesh_paths:
			var n = get_node_or_null(p)
			if n != null:
				targets.append(n)

	for mi in targets:
		# 'mi' est MeshInstance3D ou SkinnedMesh3D → les deux ont 'mesh' + set_surface_override_material()
		var mesh = mi.mesh if "mesh" in mi else null
		if mesh == null:
			continue
		var surf_count = mesh.get_surface_count()
		for s in range(surf_count):
			mi.set_surface_override_material(s, mat)

func _collect_all_meshes(root: Node) -> Array:
	var out: Array = []
	var stack: Array = [root]
	while stack.size() > 0:
		var n = stack.pop_back()
		# Pas d'annotations de type → pas d'erreurs de parsing,
		# on se contente de tests "is" (runtime).
		if n is MeshInstance3D :
			out.append(n)
		for c in n.get_children():
			stack.append(c)
	return out
