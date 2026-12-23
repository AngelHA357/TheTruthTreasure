extends CharacterBody3D
# Personaje del jugador. Este script solo conecta las piezas y guarda los datos compartidos:
#   MovementController  -> velocidad, aceleracion, gravedad y salto
#   StateMachine        -> que puede hacer ahora (Idle, Move, JumpPrep, Jump, Fall, Grab, Hang, Climb)
#   EnvironmentDetector -> sensores de suelo, pared y bordes
#   VisualRoot          -> lo que se ve (modelo y animacion); nunca decide la posicion
#   CameraPivot         -> camara en tercera persona
# Controles: WASD moverse, Shift correr, Espacio saltar o trepar, S o Ctrl soltarse,
# A/D moverse de lado colgado, mouse para la camara, Esc soltar el mouse.

const BUFFER := 0.15        # recuerda el Espacio si lo presionas justo antes de tocar el suelo
const HANG_OUT := 0.27      # distancia del cuerpo a la pared colgado

@onready var movement: Node = $MovementController
@onready var states: Node = $StateMachine
@onready var detector: Node3D = $EnvironmentDetector
@onready var visual: Node3D = $VisualRoot/Character
@onready var camera_rig: Node3D = $CameraPivot

var facing := 0.0           # hacia donde mira el personaje (radianes, 0 = -Z)
var state_t := 0.0          # tiempo en el estado actual
var jump_buffer := 0.0
var jump_was := false
var drop_timer := 0.0       # tras soltarse, no se vuelve a agarrar enseguida
var anim_mode := "ground"   # lo que debe mostrar la animacion: ground, air, hang, climb
var hang_down := 2.1        # de las manos a los pies colgado; lo da el modelo (largo de brazos)

# --- Borde agarrado (lo comparten Grab, Hang, Climb y la animacion) ---
var edge := Vector3.ZERO    # punto del borde frente al personaje (arriba de la pared)
var wall_n := Vector3.BACK  # normal de la pared, apunta hacia el personaje
var can_climb := false
var grab_k := 1.0           # avance del agarre (0 a 1)
var swing := 0.0            # balanceo de las piernas colgado
var swing_v := 0.0
var shimmy_phase := 0.0
var shimmy_dir := 0.0
# Colgado: puntos de agarre de cada mano en el borde (mundo) y como va el desplazamiento lateral
var grip_l := Vector3.ZERO
var grip_r := Vector3.ZERO
var hand_lift_l := 0.0      # 0 agarrada, 1 en el aire yendo al siguiente punto
var hand_lift_r := 0.0
var shimmy_lean := 0.0      # transferencia de peso hacia donde va (-1 a 1)
var hang_drop := 0.0        # cuanto mas bajo (+) o alto (-) cuelga segun la separacion de las manos (m)
var hang_vel := 0.0         # rapidez lateral del cuerpo colgado (m/s, + = derecha)
var climb_t := 0.0          # avance de la subida (0 a 1)
var prep_k := 0.0           # avance de la preparacion del salto (0 a 1)
var fall_unsupported := false  # la caida empezo al perder el apoyo (no al bajar de un salto)

func _ready():
	if "hang_down" in visual:
		hang_down = visual.hang_down
	movement.setup(self)
	detector.setup(self)
	visual.setup(self)
	camera_rig.setup(self)
	states.setup(self)

func _unhandled_input(e):
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_SPACE:
		# Un toque muy rapido de Espacio tambien cuenta, aunque dure menos de un cuadro
		jump_buffer = BUFFER

func _physics_process(d: float):
	var jp := key(KEY_SPACE)
	if jp and not jump_was:
		jump_buffer = BUFFER
	else:
		jump_buffer -= d
	jump_was = jp
	drop_timer -= d
	state_t += d
	detector.face(facing)
	states.physics_update(d)
	visual.update_visual(d)
	camera_rig.follow(d)

# --- Entrada ---
func key(k: Key) -> bool:
	return Input.is_physical_key_pressed(k)

func input_dir() -> Vector3:
	var v := Vector3(float(key(KEY_D)) - float(key(KEY_A)), 0, float(key(KEY_S)) - float(key(KEY_W)))
	if v.length() > 1.0:
		v = v.normalized()
	return v.rotated(Vector3.UP, camera_rig.yaw)

func sprinting() -> bool:
	return key(KEY_SHIFT)

func drop_pressed() -> bool:
	return key(KEY_S) or key(KEY_CTRL)

func side_input() -> float:
	return float(key(KEY_D)) - float(key(KEY_A))

# --- Ayudas compartidas ---
func forward(a: float = facing) -> Vector3:
	return Vector3(-sin(a), 0, -cos(a))

func hang_pos() -> Vector3:
	return edge + wall_n * HANG_OUT - Vector3.UP * (hang_down + hang_drop)

# Pone las manos a cada lado del punto del borde frente al cuerpo
func reset_grips():
	var right := (-wall_n).cross(Vector3.UP)
	grip_l = edge - right * visual.hand_spread
	grip_r = edge + right * visual.hand_spread
	hand_lift_l = 0.0
	hand_lift_r = 0.0
	shimmy_lean = 0.0
	hang_vel = 0.0
	hang_drop = 0.0

func wall_facing() -> float:
	return atan2(wall_n.x, wall_n.z)

func swing_step(d: float):
	swing_v += (-45.0 * swing - 3.5 * swing_v) * d
	swing += swing_v * d

func state_name() -> String:
	return states.state_name()
