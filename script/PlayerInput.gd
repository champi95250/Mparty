# Lit les entrées d’UN joueur (sticks, gâchettes, boutons, d-pad) selon l’id manette assigné.
# Fournit un fallback clavier pour P1 et émet des signaux pressed_*.
extends Node

@export var player_index: int = 0
@export var enable_keyboard_fallback_for_p1: bool = true
@export var deadzone_left: float  = 0.20   # 0.15–0.25 est un bon départ
@export var deadzone_right: float = 0.20
@export var trigger_deadzone: float = 0.05 # RT/LT ignorent < 5%


var move := Vector2.ZERO
var look := Vector2.ZERO
var lt := 0.0
var rt := 0.0

var btn_a := false
var btn_b := false
var btn_x := false
var btn_y := false
var btn_lb := false
var btn_rb := false
var btn_start := false
var btn_back := false
var dpad := Vector2.ZERO

signal pressed_a
signal pressed_b
signal pressed_start

const AX_LX := JOY_AXIS_LEFT_X
const AX_LY := JOY_AXIS_LEFT_Y
const AX_RX := JOY_AXIS_RIGHT_X
const AX_RY := JOY_AXIS_RIGHT_Y
const AX_LT := JOY_AXIS_TRIGGER_LEFT
const AX_RT := JOY_AXIS_TRIGGER_RIGHT

const B_A := JOY_BUTTON_A
const B_B := JOY_BUTTON_B
const B_X := JOY_BUTTON_X
const B_Y := JOY_BUTTON_Y
const B_LB := JOY_BUTTON_LEFT_SHOULDER
const B_RB := JOY_BUTTON_RIGHT_SHOULDER
const B_START := JOY_BUTTON_START
const B_BACK := JOY_BUTTON_BACK

var _device_id: int = -1
var _prev_a := false
var _prev_b := false
var _prev_start := false

func _ready() -> void:
	_device_id = GamepadManager.get_device_for_player(player_index)
	GamepadManager.player_assigned.connect(_on_assigned)
	GamepadManager.player_unassigned.connect(_on_unassigned)

func _on_assigned(p_i: int, device_id: int, _device_name: String) -> void:
	if p_i == player_index:
		_device_id = device_id

func _on_unassigned(p_i: int) -> void:
	if p_i == player_index:
		_device_id = -1

func _process(_dt: float) -> void:
	move = Vector2.ZERO
	look = Vector2.ZERO
	lt = 0.0
	rt = 0.0
	dpad = Vector2.ZERO

	if _device_id >= 0:
		# Sticks
		move.x = Input.get_joy_axis(_device_id, AX_LX)
		move.y = -Input.get_joy_axis(_device_id, AX_LY)
		look.x = Input.get_joy_axis(_device_id, AX_RX)
		look.y = -Input.get_joy_axis(_device_id, AX_RY)
		
		# Deadzone circulaire (évite le glissement)
		move = _apply_deadzone_vec2(move, deadzone_left)
		look = _apply_deadzone_vec2(look, deadzone_right)

		# Gâchettes (0..1)
		lt = clamp((Input.get_joy_axis(_device_id, AX_LT) + 1.0) * 0.5, 0.0, 1.0)
		rt = clamp((Input.get_joy_axis(_device_id, AX_RT) + 1.0) * 0.5, 0.0, 1.0)
		# Deadzone des triggers
		lt = _apply_deadzone_axis_01(lt, trigger_deadzone)
		rt = _apply_deadzone_axis_01(rt, trigger_deadzone)

		# DPAD via boutons (robuste Godot 4.x)
		var left  := Input.is_joy_button_pressed(_device_id, JOY_BUTTON_DPAD_LEFT)
		var right := Input.is_joy_button_pressed(_device_id, JOY_BUTTON_DPAD_RIGHT)
		var up    := Input.is_joy_button_pressed(_device_id, JOY_BUTTON_DPAD_UP)
		var down  := Input.is_joy_button_pressed(_device_id, JOY_BUTTON_DPAD_DOWN)
		dpad.x = int(right) - int(left)
		dpad.y = int(up) - int(down)

		# Boutons
		btn_a = Input.is_joy_button_pressed(_device_id, B_A)
		btn_b = Input.is_joy_button_pressed(_device_id, B_B)
		btn_x = Input.is_joy_button_pressed(_device_id, B_X)
		btn_y = Input.is_joy_button_pressed(_device_id, B_Y)
		btn_lb = Input.is_joy_button_pressed(_device_id, B_LB)
		btn_rb = Input.is_joy_button_pressed(_device_id, B_RB)
		btn_start = Input.is_joy_button_pressed(_device_id, B_START)
		btn_back  = Input.is_joy_button_pressed(_device_id, B_BACK)

	elif enable_keyboard_fallback_for_p1 and player_index == 0:
		# Fallback clavier J1
		move.x = Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left")
		move.y = -(Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up"))
		dpad.x = int(Input.is_key_pressed(KEY_RIGHT)) - int(Input.is_key_pressed(KEY_LEFT))
		dpad.y = int(Input.is_key_pressed(KEY_UP)) - int(Input.is_key_pressed(KEY_DOWN))
		btn_a = Input.is_key_pressed(KEY_J)
		btn_b = Input.is_key_pressed(KEY_K)
		btn_x = Input.is_key_pressed(KEY_L)
		btn_start = Input.is_key_pressed(KEY_ENTER)

	if btn_a and not _prev_a: emit_signal("pressed_a")
	if btn_b and not _prev_b: emit_signal("pressed_b")
	if btn_start and not _prev_start: emit_signal("pressed_start")

	_prev_a = btn_a
	_prev_b = btn_b
	_prev_start = btn_start
	
func _apply_deadzone_vec2(v: Vector2, dz: float) -> Vector2:
	# Deadzone circulaire + re-mapping du reste  (0..1)
	var mag := v.length()
	if mag <= dz:
		return Vector2.ZERO
	var new_mag := (mag - dz) / (1.0 - dz)
	return v.normalized() * clamp(new_mag, 0.0, 1.0)

func _apply_deadzone_axis_01(x: float, dz: float) -> float:
	# Pour une valeur 0..1 (après remap des gâchettes)
	if x <= dz:
		return 0.0
	return clamp((x - dz) / (1.0 - dz), 0.0, 1.0)
