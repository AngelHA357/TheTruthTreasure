extends Node
# Controlador de movimiento central: velocidad, aceleracion, giros, gravedad y salto.
# Los estados le piden pasos (suelo o aire); el decide como cambia la velocidad.
# Movimiento con inercia, al estilo de las aventuras en tercera persona:
# el personaje acelera, frena y gira en arco en vez de cambiar de velocidad al instante.

# --- Locomocion ---
const WALK := 1.3           # caminar relajado (sin Shift)
const RUN := 4.2            # correr, con Shift
const ACCEL := 9.0          # m/s^2 al arrancar
const DECEL := 14.0         # m/s^2 al frenar
const TURN_SLOW := 11.0     # rad/s de giro parado o lento
const TURN_FAST := 5.0      # rad/s de giro a toda velocidad (giros en arco)
const AIR_ACCEL := 3.0      # control en el aire, poco como en los juegos de referencia
# --- Salto ---
const JUMP := 5.8
const GRAV_UP := 15.0
const GRAV_DOWN := 21.0     # cae mas rapido de lo que sube: se siente con peso
const MAX_FALL := 30.0
const COYOTE := 0.12        # aun puede saltar un instante despues de salirse de una orilla
const LAND_GRIP := 0.35     # tras aterrizar, este tiempo frena fuerte si no hay direccion
const LAND_DECEL := 45.0    # m/s^2 de ese frenado (los pies se plantan; no resbala)

signal landed(amount: float)   # 0 a 1: que tan fuerte fue el aterrizaje
signal jumped

var body: CharacterBody3D
var speed := 0.0            # rapidez en el suelo, en la direccion a la que mira
var air_speed := 0.0        # rapidez con la que despego (limita el control aereo)
var fall_speed := 0.0       # la mayor rapidez de caida desde el despegue
var coyote := 0.0
var heavy_land := 0.0       # tiempo que queda del aterrizaje fuerte (frena al personaje)
var heavy_slow := 0.3       # cuanto de la rapidez deseada queda mientras dura
var pivot_t := 0.0          # tiempo que queda del pivote al dar media vuelta corriendo
var land_t := 0.0           # tiempo que queda del agarre al aterrizar
var turn_rate := 0.0
var lean := 0.0             # inclinacion hacia la curva

func setup(b: CharacterBody3D):
	body = b

func tick(d: float):
	heavy_land -= d
	pivot_t -= d
	land_t -= d
	turn_rate = 0.0

func ground_step(d: float, dir: Vector3, sprint: bool):
	var want := 0.0
	if dir.length() > 0.1:
		want = (RUN if sprint else WALK) * dir.length()
		var target_yaw := atan2(-dir.x, -dir.z)
		var diff := wrapf(target_yaw - body.facing, -PI, PI)
		# Giro brusco a toda carrera: frena y pivota sobre un pie
		if absf(diff) > 2.4 and speed > 3.0 and pivot_t <= 0.0:
			pivot_t = 0.22
			speed *= 0.35
		var frac: float = clamp(speed / RUN, 0.0, 1.0)
		var rate: float = lerp(TURN_SLOW, TURN_FAST, frac)
		if pivot_t > 0.0:
			rate = 18.0
		var step: float = clamp(diff, -rate * d, rate * d)
		body.facing = wrapf(body.facing + step, -PI, PI)
		turn_rate = step / d
		# Mientras no apunta hacia donde quieres ir, acelera menos
		want *= lerp(0.25, 1.0, clamp(cos(diff), 0.0, 1.0))
	if heavy_land > 0.0:
		want *= heavy_slow
	var decel := DECEL
	if land_t > 0.0 and want < speed * 0.5:
		decel = LAND_DECEL
	speed = move_toward(speed, want, (ACCEL if want > speed else decel) * d)
	var f: Vector3 = body.forward()
	body.velocity = Vector3(f.x * speed, 0.0, f.z * speed)

# Despues de move_and_slide en el suelo
func after_ground_move(d: float):
	# Si choca con algo, la velocidad guardada baja a la real
	speed = min(speed, Vector2(body.velocity.x, body.velocity.z).length() + 0.05)
	_update_lean(d)

func air_step(d: float, dir: Vector3):
	var v := body.velocity
	v.y -= (GRAV_UP if v.y > 0.0 else GRAV_DOWN) * d
	v.y = max(v.y, -MAX_FALL)
	var h := Vector2(v.x, v.z)
	if dir.length() > 0.1:
		var cap: float = max(air_speed, 2.5)
		h = h.move_toward(Vector2(dir.x, dir.z) * cap, AIR_ACCEL * d)
	v.x = h.x
	v.z = h.y
	body.velocity = v
	if h.length() > 0.5:
		var ty := atan2(-h.x, -h.y)
		body.facing = wrapf(body.facing + clamp(wrapf(ty - body.facing, -PI, PI), -4.0 * d, 4.0 * d), -PI, PI)
	fall_speed = max(fall_speed, -v.y)

func after_air_move(d: float):
	_update_lean(d)

func start_jump():
	coyote = 0.0
	air_speed = speed
	fall_speed = 0.0
	body.velocity.y = JUMP
	jumped.emit()

func land():
	# Aterrizaje con peso: mas fuerte cuanto mas rapido caia
	speed = min(speed, Vector2(body.velocity.x, body.velocity.z).length())
	land_t = LAND_GRIP
	landed.emit(clamp((fall_speed - 2.0) / 10.0, 0.0, 1.0))
	# Caida considerable: frena un momento (mas cuanto mas alta). Corriendo conserva casi todo el impulso.
	if fall_speed > 9.0:
		heavy_land = 0.25 + 0.35 * clamp((fall_speed - 9.0) / 6.0, 0.0, 1.0)
		heavy_slow = 0.75 if speed > RUN * 0.6 else 0.3
	fall_speed = 0.0

func stop():
	body.velocity = Vector3.ZERO
	speed = 0.0
	air_speed = 0.0
	fall_speed = 0.0

func _update_lean(d: float):
	lean = lerp(lean, clamp(-turn_rate * clamp(speed / RUN, 0.0, 1.0) * 0.05, -0.25, 0.25), clamp(8.0 * d, 0.0, 1.0))
