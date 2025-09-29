extends Control
const PlayerBoardScene := preload("res://scene/ui/PlayerBoard.tscn")

var boards: Array[Control] = []
var board_base_size := Vector2(796, 377)
var safe_margin := 24
var max_corner_ratio := 0.48

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 4:
		var ui: Control = PlayerBoardScene.instantiate()
		ui.name = "PlayerBoard_%d" % (i + 1)
		ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.size_flags_horizontal = 0
		ui.size_flags_vertical = 0
		add_child(ui)
		boards.append(ui)
	_place_all()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_place_all()

func _place_all() -> void:
	if boards.size() < 4: return
	var vp := get_viewport_rect().size

	# place dispo par coin (en tenant compte des marges)
	var avail_w := vp.x * max_corner_ratio - safe_margin * 2.0
	var avail_h := vp.y * max_corner_ratio - safe_margin * 2.0

	# facteur d'affichage (<= 1.0), réduit si l'écran est petit
	var s_w: float = avail_w / board_base_size.x
	var s_h: float = avail_h / board_base_size.y
	var sf: float = min(1.0, min(s_w, s_h))
	var size_px: Vector2 = board_base_size * sf

	_place_in_corner(boards[0], size_px, sf, Vector2i(0, 0), vp) # TL
	_place_in_corner(boards[1], size_px, sf, Vector2i(1, 0), vp) # TR
	_place_in_corner(boards[2], size_px, sf, Vector2i(0, 1), vp) # BL
	_place_in_corner(boards[3], size_px, sf, Vector2i(1, 1), vp) # BR

func _place_in_corner(ui: Control, size_px: Vector2, sf: float, corner: Vector2i, vp: Vector2) -> void:
	# ancres neutres pour utiliser position/size
	ui.anchor_left = 0.0
	ui.anchor_top = 0.0
	ui.anchor_right = 0.0
	ui.anchor_bottom = 0.0

	# taille logique fixe + scale visuel
	ui.size = board_base_size
	ui.scale = Vector2(sf, sf)

	# placement avec la taille affichée
	var pos := Vector2.ZERO
	match corner:
		Vector2i(0, 0): pos = Vector2(safe_margin, safe_margin)                                             # TL
		Vector2i(1, 0): pos = Vector2(vp.x - safe_margin - size_px.x, safe_margin)                          # TR
		Vector2i(0, 1): pos = Vector2(safe_margin, vp.y - safe_margin - size_px.y)                          # BL
		_:              pos = Vector2(vp.x - safe_margin - size_px.x, vp.y - safe_margin - size_px.y)       # BR

	ui.position = pos
