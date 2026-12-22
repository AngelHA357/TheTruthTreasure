# Movimiento del personaje (TheTruthTreasure)

Objetivo: locomoción y escalada que se sientan como Tomb Raider (2013 a Shadow) y Uncharted 3+.
Fuente: recomendaciones que pasó wacho el 22 dic 2026, más lo que vamos aprendiendo.

## Estado actual (22 dic 2026)
- Godot del usuario: 4.3. Todo se prueba en 4.3 (headless y con xvfb + opengl3).
- Ya hay: inercia, giros en arco, pivote, coyote time, jump buffer, gravedad asimétrica, aterrizaje,
  bordes GRAB/HANG/CLIMB, IK de brazos casera, trepada por keyframes de 1.35 s.

## Estructura del código (paso 1, hecho)
player/player.tscn arma el personaje con nodos; player.gd solo conecta piezas y guarda datos compartidos
(facing, borde agarrado, balanceo, climb_t, buffer de salto).
- MovementController (movement_controller.gd): velocidad, aceleración, giros, gravedad, salto, aterrizaje.
  Emite `landed(amount)` y `jumped` para la animación.
- StateMachine (state_machine.gd) + states/: Idle, Move, Jump, Fall, Grab, Hang, Climb.
  Idle/Move heredan de ground_state.gd; Jump/Fall de air_state.gd. `transition_and_run()` deja que el
  estado nuevo actúe en el mismo cuadro (sin un cuadro quieto al aterrizar o caer de una orilla).
- EnvironmentDetector (environment_detector.gd): gira con el personaje. GroundSensor, WallSensor y
  LedgeSensor son RayCast3D; ClearanceSensor es ShapeCast3D (cápsula) para ver si cabe el cuerpo arriba.
  Pared y techo se revisan con consultas directas al espacio físico.
- VisualRoot/Character: solo muestra. Lee anim_mode (ground, air, hang, climb) y nunca mueve al cuerpo.
- CameraPivot: cámara (camera_rig.gd).
- La subida: states/climb.gd tiene el camino del cuerpo (lógica); la animación usa los mismos tiempos
  y sigue player.climb_t. Así el colisionador y el modelo no se desincronizan.
- Verificación del paso 1: un recorrido grabado (correr, saltar, agarrarse, moverse de lado, subir, caer)
  dio exactamente las mismas posiciones y las mismas imágenes que el script viejo.

## Decisiones
- Base: CharacterBody3D nativo + GDScript, sin plugins para el controlador.
- Arquitectura: máquina de estados (un nodo por estado) + detector de entorno (sensores) +
  controlador de movimiento central + controlador de animación + IK + cámara. La animación no decide
  la posición; si se usa root motion, controlado explícitamente.
- Crecer la estructura de a poco: no crear todos los nodos el primer día.

## Herramientas
- Usar ya: CharacterBody3D, SpringArm3D (cámara), AnimationTree (cuando haya modelo con esqueleto).
- IK: en 4.3 se usa SkeletonModifier3D con un solucionador propio (ver paso 4).
- Animación: Blender + Mixamo para prototipar (Mixamo pide cuenta de Adobe). Ideal: Universal Animation
  Library de Quaternius (CC0). Cascadeur y AccuRIG más adelante, si hace falta.
- Regenerar el personaje: `godot --headless --editor --quit` y luego
  `godot --headless -s res://tools/build_robot_character.gd` (reescribe robot_character.tscn y las animaciones).

## Repos de referencia (estudiar, no instalar)
- Godot Third Person Controller: base de locomoción, FSM, coyote/buffer, cámara.
- Anand Egan / ParkourCharacterController: escalada, wall run, slide. Más parkour libre que Tomb Raider.
- ItsAshn / Godot Motion Matching: pose search, inertialization, foot/hand IK. Pide Godot 4.7 según su repo. Para más adelante.
- Ledge Grab & Mantle (itch.io, de pago): agarre, mantle, shimmy, esquinas, chequeo de espacio. Revisar licencia antes de comprar.

## Valores iniciales de prueba (ilustrativos, no de Tomb Raider)
caminar 2.5 m/s, correr 5.5, sprint 7, aceleración 12 m/s², desaceleración 16 m/s², giro 8 rad/s.
Usar move_toward(); aceleración distinta por estado. Curva de control aéreo según tiempo desde el despegue.

## Detección de bordes (checklist)
1. Pared delante. 2. Superficie arriba a altura de manos. 3. Normal válida. 4. Espacio libre para el cuerpo.
5. Posición y orientación del agarre. 6. Dentro de rango. Combinar RayCast3D, ShapeCast3D y
PhysicsDirectSpaceState3D.

## Movimiento contextual
vault para obstáculos bajos, mantle para plataformas altas, aterrizaje fuerte según altura de caída,
conservar impulso al aterrizar corriendo.

## Cámara (paso 2, hecho)
- CameraPivot sigue al personaje con retraso (12/s horizontal, 7/s vertical) y gira con el mouse.
- SpringArm3D con una esfera de 0.2 m (no un rayo): el plano cercano no se mete en la pared.
- El brazo se acorta al instante y se alarga despacio (3 m/s) cuando la pared deja de estorbar.
- El pivote se aparta de las paredes (consulta get_rest_info con una esfera de 0.32 m): al colgarse,
  el pivote quedaba casi pegado al muro y el barrido del brazo empezaba dentro de la pared.
- Hombro: el brazo sale 0.35 m a la derecha, y se acerca al centro si hay una pared a ese lado.
- Prueba automática: girando la cámara 360° junto a tres paredes, la cámara nunca quedó dentro de
  una pared ni con una pared entre ella y el personaje (antes: 223 cuadros malos de 519).

## Personaje con esqueleto (paso 3, hecho)
- Modelo: RobotExpressive de Quaternius (Tomás Laulhé), CC0 1.0, tomado del repo de three.js
  (examples/models/gltf/RobotExpressive). Mixamo pide cuenta de Adobe; OpenGameArt y la tienda de Godot
  no estaban al alcance desde la nube. La Universal Animation Library de Quaternius (CC0, más de 100
  animaciones) sería mejor cuando se pueda bajar: probar a cambiarla más adelante.
- El robot trae Idle, Walking y Running. JumpRise, Apex, Fall, Land, Hang, HangSwingFwd/Back,
  ShimmyLeft/Right y ClimbUp se generan con tools/build_robot_character.gd a partir de las posturas del
  personaje anterior (procedural_character.gd), convertidas a huesos del robot.
- Cómo se convierte una postura: cada hueso mapeado gira en el espacio del personaje igual que la
  articulación equivalente; brazos y piernas se alinean primero para que "ángulo 0" apunte hacia abajo.
  Las piezas que en el modelo cuelgan de otro hueso (el torso de Body, los pies de Bone) se pegan al
  hueso correcto (Torso_2, LowerLeg) para que no se separen.
- El robot es un modelo de piezas rígidas con cabeza enorme: con los brazos rectos arriba las manos
  quedan dentro de la cabeza, así que colgado abre los brazos (HANG_SPREAD = 0.5 rad) y las manos van
  separadas 0.67 m del centro.
- player/robot_character.tscn: Model (glb), AnimationPlayer (bibliotecas robot y moves) y AnimationTree:
  máquina de estados Locomotion (BlendSpace1D por rapidez + TimeScale + Blend2 de aterrizaje),
  Air (BlendSpace1D por velocidad vertical), Hang (BlendSpace2D: lado x balanceo), Climb (TimeSeek).
- Climb no avanza con el reloj: robot_character.gd manda seek = climb_t * 1.35 cada cuadro, así la
  animación sigue a la lógica y el colisionador nunca se desincroniza. No se usa root motion.
- La profundidad al colgarse sale del modelo: player.hang_down = robot.hang_down (1.6 m, según el largo
  de los brazos). El camino de la subida se escala con ese valor.
- Velocidades naturales medidas: caminar 1.17 m/s, correr 1.5 m/s (piernas cortas). El ritmo de la
  animación sube con la rapidez hasta 2.6x; más rápido los pies patinan un poco.
- procedural_character.gd sigue en el proyecto como alternativa (y fuente de las posturas).

## IK (paso 4, hecho)
- Godot 4.3 no tiene IKModifier3D/TwoBoneIK3D (llegan en versiones nuevas). Sí tiene SkeletonModifier3D
  (desde 4.3): un nodo hijo del Skeleton3D que corre después del AnimationTree. SkeletonIK3D existe pero
  está marcado como obsoleto, así que se usa un solucionador propio de dos huesos (player/ik/two_bone.gd).
- ArmsIK (player/ik/arms_ik.gd): lleva cada muñeca a 6 cm bajo el borde, a ±0.6 m del centro, con los
  codos hacia afuera y atrás. Peso: el avance del agarre al colgarse; en la subida se suelta entre
  t = 0.60 y 0.74, como antes. Moverse de lado: mano sobre mano (una se adelanta y se levanta).
- LegsIK (player/ik/legs_ik.gd): en el suelo cada pie busca el suelo debajo (hasta 35 cm arriba o abajo)
  y la cadera baja si un pie tiene que llegar más abajo; en suelo plano no cambia nada. Colgado y al
  empezar a subir, los pies se apoyan en la pared si hay pared (se sueltan al balancearse).
  Los pies del robot no son hijos de la pierna: después de la IK se pegan al tobillo con el ángulo
  que traía la animación.
- Pruebas: colgado, las muñecas quedan a 0 a 6 cm del objetivo (moverse de lado mueve el objetivo);
  en un escalón de 20 cm un pie queda en el suelo y el otro arriba, con la cadera 20 cm más abajo.
- Para leer poses en pruebas: los modificadores corren al final del cuadro, así que la pose que se lee
  en _physics_process es la de antes de la IK. ArmsIK/LegsIK guardan dónde quedó cada mano o pie.

## Plan (orden)
1. Partir player.gd en FSM + sensores + controlador de movimiento, sin cambiar cómo se siente (hecho).
2. Cámara con SpringArm3D (hecho).
3. Modelo con esqueleto + animaciones + AnimationTree (hecho, con el robot CC0).
4. IK de manos y pies en bordes y terreno (hecho).
5. Mecánicas contextuales (vault, mantle, shimmy en esquinas, salto entre bordes).
6. Motion matching, cuando la versión de Godot lo permita.
