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
  `godot --headless -s res://tools/build_character.gd` (reescribe human_character.tscn y las animaciones).

## Repos de referencia (estudiar, no instalar)
- Godot Third Person Controller: base de locomoción, FSM, coyote/buffer, cámara.
- Anand Egan / ParkourCharacterController: escalada, wall run, slide. Más parkour libre que Tomb Raider.
- ItsAshn / Godot Motion Matching: pose search, inertialization, foot/hand IK. Pide Godot 4.7 según su repo. Para más adelante.
- Ledge Grab & Mantle (itch.io, de pago): agarre, mantle, shimmy, esquinas, chequeo de espacio. Revisar licencia antes de comprar.

## Valores iniciales de prueba (ilustrativos, no de Tomb Raider)
caminar 2.5 m/s, correr 5.5, sprint 7, aceleración 12 m/s², desaceleración 16 m/s², giro 8 rad/s.
En uso (23 dic): caminar 1.3 m/s, correr 4.2 m/s, aceleración 9, frenado 14.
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

## Estilo de movimiento que pide wacho (23 dic 2026)
Referencia: Lara Croft en Tomb Raider 2013 a Shadow. Nada exagerado ni caricaturesco.
- Personaje: una persona de proporciones normales (no un robot ni un muñeco).
- Caminar (sin Shift): ver "Guía de la caminata" (23 dic); reemplaza "lento y relajado, brazos solo meciéndose".
- Correr (Shift): codos un poco doblados y brazos un poco más arriba, como una carrera real.
- Salto: ver "Guía del salto" (23 dic); reemplaza la idea de brazos girando en círculos.
- Aterrizaje: ver "Guía del aterrizaje" (23 dic); reemplaza la idea de rodillas dobladas y brazos abiertos.
- Caída en el aire: ver "Guía de la caída" (23 dic).
- Colgado y movimiento lateral colgado (shimmy): ver "Guía del shimmy" (23 dic).
- Para todo: retraso entre articulaciones, ver "Movimiento secundario e inercia" (23 dic).

## Guía del salto (la escribió wacho el 23 dic 2026; es la referencia para el salto)
Reemplaza la idea anterior de "brazos extendidos que giran en círculos". Las animaciones anteriores le
parecieron rígidas; va a describir cada acción por separado.

### Fase A. Preparación del salto (anticipation)
Duración orientativa: 0.10–0.20 s. Rápida; no debe parecer que se agacha exageradamente.
- Piernas y pies: ambas rodillas empiezan a flexionarse un poco, de forma progresiva, no instantánea. La pelvis
  baja un poco y se desplaza un poco hacia atrás. Los tobillos hacen una pequeña flexión dorsal (rodillas hacia
  delante) sin levantar mucho los talones. Los pies siguen apoyados. El peso va en ambos pies, quizá un poco más
  en la pierna de impulso.
- Pelvis y cadera: baja acompañando la flexión de rodillas, se inclina un poco hacia delante, no rígida ni
  alineada del todo con el torso.
- Torso y espalda: inclinado un poco hacia delante, espalda con curvatura natural, pecho ni hundido ni arqueado.
  Cabeza orientada al destino del salto.
- Brazos: ambos van un poco hacia atrás, codos flexionados, manos relajadas (sin puños exagerados), hombros
  acompañan hacia atrás.
- Intención: almacenar energía para el impulso.

### Fase B. Despegue (takeoff)
Duración orientativa: 0.10–0.18 s. Una de las partes más importantes: debe verse que genera fuerza contra el suelo.
- Pierna de impulso: se extiende en cadena, primero la cadera, luego la rodilla y al final el tobillo (empuja el
  suelo con la parte delantera del pie). No bloquear del todo la rodilla al final.
- Pierna secundaria: acompaña con una extensión más rápida o empieza a elevarse un poco antes de dejar el suelo;
  puede quedar algo retrasada; empieza a flexionarse cuando el cuerpo ya despega.
- Pelvis: sube impulsada por las piernas, se desplaza un poco hacia delante, con cierta estabilidad (que el cuerpo
  no parezca desarticulado).
- Torso: se endereza poco a poco, el pecho se eleva, mantiene una ligera inclinación hacia delante (más en saltos
  horizontales). No arquearse hacia atrás como salto de gimnasia.
- Brazos: van de atrás hacia delante y arriba, codos flexionados moderadamente, manos acompañan sin subir de forma
  exagerada. Ayudan al impulso y al equilibrio.
- Cabeza: mirada al destino, sin inclinarse bruscamente hacia arriba.

### Fase C. Vuelo (airborne)
Duración: depende de la trayectoria. Postura natural y dinámica.
- Piernas: ambas rodillas un poco flexionadas; la pierna de impulso puede quedar algo más extendida que la otra;
  muslos elevados moderadamente hacia delante; pies sin quedar rígidos; tobillos relajados con pequeñas variaciones.
  Evitar piernas perfectamente paralelas y simétricas.
- Pelvis: acompaña el movimiento vertical, relativamente estable, pequeñas rotaciones naturales según el salto.
- Torso: ligera inclinación hacia delante, no rígido, pequeñas correcciones de equilibrio, pecho abierto.
- Brazos: un poco separados del torso, codos con flexión natural, pueden quedar a distintas alturas, manos
  relajadas. No completamente extendidos hacia los lados.
- Cabeza: estable respecto al torso, mirada al lugar de aterrizaje.
- Importante: la postura depende del tipo de salto. Un salto largo y horizontal no debe verse igual que uno corto
  y vertical.

### Fase D. Preparación para aterrizar
Empieza cuando el personaje se acerca al suelo.
- Piernas: rodillas se flexionan más, muslos un poco hacia delante, pies orientados a la superficie, una pierna
  puede adelantarse un poco, tobillos listos para absorber el impacto.
- Pelvis: baja un poco y se desplaza hacia atrás para mantener el centro de gravedad sobre el apoyo.
- Torso: ligeramente hacia delante, pecho relativamente abierto.
- Brazos: un poco hacia delante y a los lados, codos flexionados para estabilizar, manos relajadas.
- La transición del vuelo al aterrizaje debe ser progresiva, sin cambios bruscos de postura.

### Cómo está hecho el salto (23 dic)
- Lógica: nuevo estado JumpPrep (fase A) entre el suelo y Jump. Dura 0.14 s parado y 0.08 s corriendo
  (según la rapidez), sigue moviéndose como en el suelo y luego despega. El salto desde el aire (coyote) no
  tiene preparación. Esto agrega ese pequeño retraso al presionar Espacio.
- Animaciones (tools/build_character.gd): JumpPrep (pose), Takeoff (0.16 s), FlightVertical y FlightLong
  (ciclos de 1.6 s con pequeñas correcciones de equilibrio), PreLand (pose). Pierna de impulso = izquierda.
- Despegue: en la pierna de impulso la cadera se extiende en t 0–0.55, la rodilla en 0.2–0.8 y el tobillo en
  0.5–1 (cadena); la rodilla termina en -0.12 rad (no bloqueada). La secundaria se estira hasta t 0.3 y luego
  sube el muslo. Torso de -0.12 a -0.09 rad (sin arquearse). Brazos de atrás (-0.45 rad) a adelante (0.85).
- Árbol: Locomotion tiene Blend2 "Prep" (peso = avance de la preparación). Air = BlendSpace1D Style
  (0 vertical, 1 largo; = rapidez al despegar / RUN) → Blend2 Takeoff (TimeSeek con el tiempo desde que
  saltó, se apaga entre 0.16 y 0.35 s) → Blend2 PreLand (peso según el tiempo que falta para tocar el suelo,
  medido con GroundSensor: empieza a 0.4 s del impacto; desde el 23 dic va por distancia, ver "Cómo está
  hecha la caída"). Loco→Air con fundido de 0.06 s.
- Signos: hips_x y spine_x negativos = inclinar hacia adelante (antes estaban al revés en correr y
  aterrizar; se corrigió). head_x compensa para seguir mirando al frente.

## Guía del aterrizaje (la escribió wacho el 23 dic 2026; es la referencia para caer después de un salto)
El aterrizaje debe comunicar el impacto, la absorción del peso corporal y la recuperación del equilibrio.
Se divide en tres fases. Sigue a la fase D del salto (preparación para aterrizar).

### Fase A. Primer contacto
- Pies y tobillos: el contacto se hace con la parte delantera o media del pie, según la altura y la velocidad.
  El talón baja de forma progresiva. El pie se adapta a la superficie. Evitar que ambos pies golpeen el suelo
  de forma perfectamente simultánea.
- Rodillas: empiezan a flexionarse justo después del contacto. Flexión progresiva que absorbe el impacto.
  No deben quedar bloqueadas. Alineadas con los pies.
- Cadera: baja acompañando la flexión de las piernas, se desplaza un poco hacia atrás y absorbe parte del
  impacto con su propia flexión.

### Fase B. Absorción (la que le da peso al aterrizaje)
- Piernas: rodillas en su flexión máxima. La cadera se flexiona y acerca el torso a las piernas. Los tobillos
  también absorben. Una pierna puede cargar un poco más de peso. Pies firmes en el suelo.
- Pelvis: baja claramente, se desplaza hacia atrás y puede inclinarse un poco hacia la pierna que carga el peso.
- Torso: inclinado hacia delante. La espalda se flexiona un poco pero mantiene una postura anatómica natural.
  El pecho baja sin colapsar sobre las piernas.
- Brazos: van hacia delante para compensar el torso. Codos flexionados. Las manos pueden separarse del cuerpo.
  Un brazo un poco más adelante que el otro, para evitar simetría artificial.
- Cabeza: sigue al torso hacia abajo. Mirada al frente y un poco hacia abajo. La cabeza no debe caer del todo.

### Fase C. Recuperación
- Piernas: las rodillas empiezan a extenderse. La pelvis recupera altura poco a poco. Los pies redistribuyen el
  peso. La pierna adelantada puede empezar el siguiente paso.
- Torso: vuelve a enderezarse, el pecho sube y la espalda recupera su postura natural.
- Brazos: vuelven poco a poco a la posición de locomoción, sin brusquedad. Conservan algo de inercia del impacto.
- Cabeza: vuelve a quedar estable, orientada en la dirección del movimiento.

### Intensidad según el tipo de aterrizaje
| Tipo | Cómo se ve |
| --- | --- |
| Salto pequeño | Aterrizaje ligero, casi sin interrupción. |
| Salto normal | Flexión moderada de rodillas y cadera. |
| Caída considerable | Mayor flexión, torso más inclinado y recuperación más lenta. |
| Aterrizaje corriendo | Absorbe el impacto conservando el impulso y sigue con una zancada. |

No hacen falta cuatro animaciones independientes: se pueden compartir poses y transiciones, pero la intensidad
debe cambiar.

### Cómo está hecho el aterrizaje (23 dic)
- Animaciones (tools/build_character.gd, _land_pose): LandLight (salto normal) y LandHeavy (caída
  considerable), de 1 s normalizado, con las mismas claves y distinta amplitud. Claves: 0 contacto con la
  punta del pie derecho (viene adelantado de la fase D) y el izquierdo aún 5 cm arriba; 0.12 toca el
  izquierdo y baja el talón derecho; 0.32 absorción máxima (cadera 14 % a 39 % más baja, pelvis atrás,
  torso adelante, pelvis inclinada hacia la pierna derecha que carga más, brazos adelante con el izquierdo
  más adelante, mirada un poco abajo); 0.58 se levanta con los brazos aún adelante (inercia); 0.82 casi
  derecho con los brazos un poco atrás; 1 reposo. Pies apoyados con la misma IK de la marcha.
- Intensidad = (rapidez de caída − 2) / 10. Salto normal en suelo plano ≈ 0.48; subir a un bloque de
  0.8 m ≈ 0.2 (pequeño); caer 3 m ≈ 0.96.
  - Posición LandLight→LandHeavy = (intensidad − 0.2) / 0.75.
  - Duración = 0.35 + 0.75 × intensidad s (corriendo 0.3 + 0.35 × intensidad).
  - Peso = 0.35 a 1 (el salto pequeño casi no interrumpe), se apaga en el último 30 %.
- Corriendo (rapidez > 0.6, del todo a 2.5 m/s): Land (cuerpo entero) baja a 40 % y LandUpper (Blend2 con
  filtro solo de torso, cabeza y brazos) sube a 85 %; las piernas siguen la zancada.
- Lógica: si caía a más de 9 m/s frena un momento (0.25 a 0.6 s): a 30 % de la rapidez parado, a 75 %
  corriendo (conserva el impulso).
- Nivel de prueba: bloque bajo de 0.8 m en (9, 0, 3.2) para saltos pequeños.

## Guía de la caída (la escribió wacho el 23 dic 2026; es la referencia para el cuerpo cayendo en el aire)
Es la animación mientras el personaje cae, antes de aterrizar (al salirse de una orilla, al soltarse de un
borde o en la parte larga de la caída de un salto). Tres fases.

### Fase A. Inicio de la caída: pérdida del apoyo
Primeros instantes después de dejar la superficie. Tiene que haber una transición entre el último contacto
con la superficie y la caída libre.
- Piernas y pies: dejan de estar completamente extendidas; las rodillas empiezan a flexionarse de forma
  natural; una pierna puede quedar un poco más adelantada; los pies dejan de apuntar rígidos al suelo; los
  tobillos hacen pequeños movimientos de relajación; las piernas se separan un poco para el equilibrio.
- Pelvis: sigue un momento el movimiento que traía antes de perder el apoyo, luego se estabiliza respecto al
  torso; puede rotar un poco de lado; no debe quedar bloqueada.
- Torso y espalda: puede inclinarse un poco atrás o adelante según cómo empezó la caída; la columna hace una
  pequeña extensión o flexión para compensar; los hombros empiezan a ir hacia atrás; pecho relativamente abierto.
- Brazos: reaccionan de forma espontánea a la pérdida de apoyo; se separan un poco del torso; codos
  flexionados de forma moderada; manos parcialmente abiertas; un brazo puede reaccionar antes que el otro.
- Cabeza: pequeña corrección respecto al torso; la mirada busca el suelo; el cuello no rígido.
- Clave: el cuerpo no cambia de una pose a otra de forma instantánea; conserva inercia del movimiento anterior.

### Fase B. Caída libre: movimiento de las extremidades
Durante una caída larga el cuerpo tiene movimiento secundario constante: no todas las articulaciones se
mueven todo el tiempo, pero cada extremidad hace pequeñas correcciones para no parecer una figura rígida.
- Brazos y manos (lo más visible): se separan del torso poco a poco; hombros con ligera abducción; codos
  flexionados, de referencia entre 20 y 45 grados; antebrazos sin orientación fija; muñecas con pequeñas
  correcciones; manos parcialmente abiertas, dedos con ligera extensión y relajación.
- Movimiento adicional de los brazos: pequeños movimientos irregulares, como si intentara recuperar el
  equilibrio. Ejemplo: el brazo derecho sube un poco, el izquierdo queda algo atrás, luego ambos cambian
  sutilmente; los codos absorben esas variaciones con pequeñas flexiones. No debe ser un movimiento
  repetitivo idéntico al de una persona nadando.
- Piernas y pies (donde más natural se puede ver): separación moderada; rodillas parcialmente flexionadas;
  una pierna puede estar más extendida que la otra; los muslos hacen pequeñas rotaciones desde la cadera; las
  rodillas pueden acercarse o separarse un poco; los pies con pequeñas variaciones de orientación; tobillos
  relajados. Muy importante: no mantener ambas piernas paralelas toda la caída. Pequeñas asimetrías, por
  ejemplo la derecha más adelantada y flexionada y la izquierda más extendida y atrás, y esa diferencia
  cambia suavemente con el tiempo.
- Pelvis y cadera (centro de equilibrio): pequeñas rotaciones horizontales; puede inclinarse un poco de lado;
  pequeñas correcciones adelante y atrás; acompaña a las piernas; no siempre alineada con el torso. Evitar
  movimientos amplios: deben sentirse como pequeñas correcciones involuntarias.
- Torso y espalda: responde a las extremidades; ligera inclinación adelante o atrás según la orientación de
  la caída; pequeñas rotaciones laterales; hombros con ligera elevación asimétrica; pecho relativamente
  abierto; la columna hace pequeñas correcciones de flexión y extensión. El torso no debe moverse como una
  pieza rígida mientras brazos y piernas se agitan.
- Cabeza y cuello: la cabeza intenta mantenerse estable respecto al entorno; el cuello compensa un poco las
  rotaciones del torso; mirada hacia la zona de aterrizaje; puede haber una pequeña inclinación lateral; sin
  oscilaciones exageradas.

### Fase C. Preparación para el aterrizaje
Empieza según la distancia que falta hasta el suelo, no solo por el tiempo desde que empezó a caer. El cuerpo
deja de hacer correcciones al azar y se prepara para absorber el impacto.
- Brazos: un poco hacia delante; codos más flexionados; manos separadas del torso; hombros se estabilizan;
  posición que ayude a equilibrar el aterrizaje.
- Piernas: rodillas más flexionadas; muslos un poco adelante; piernas menos separadas; pies orientados a la
  superficie; tobillos listos para el contacto.
- Pelvis: un poco hacia atrás; empieza a bajar respecto al torso; lista para pasar el impacto a las piernas.
- Torso: un poco hacia delante; espalda lista para absorber; cabeza orientada al suelo.
- La transición es progresiva: no debe parecer que cambia de postura de golpe justo antes de tocar el suelo.

### Cómo está hecha la caída (23 dic)
- Estado nuevo del AnimationTree: Fall (aparte de Air, que es el salto). Se usa al perder el apoyo (orilla,
  soltarse de un borde, subida interrumpida) y cuando la bajada de un salto se hace larga (cae a más de
  2.5 m/s y el suelo está a más de 1.6 m). Fundidos de entrada: desde el suelo 0.25 s (conserva la inercia
  del paso), desde el salto 0.45 s, desde colgado 0.3 s.
- A. FallStart (0.45 s, TimeSeek con el tiempo desde que cayó): de estar de pie a la caída libre por partes:
  brazo derecho primero (0–55 %), izquierdo después (20–85 %), piernas (5–90 %), torso y cabeza (10–100 %),
  con hombros un poco atrás y la columna un poco extendida a mitad. Se apaga hacia la caída libre entre 0.3 y
  0.6 s. Si viene de un salto no se usa (ya estaba en el aire).
- B. FreeFall (ciclo de 8 s): oscilaciones controladas del torso que siguen brazos, pelvis y piernas con
  retraso (ver "Cómo está hecho el colgado y el shimmy"); así no se ve un patrón ni brazos que "nadan". Piernas abiertas 0.2 rad, rodillas a medio doblar; la asimetría
  (derecha adelante y doblada, izquierda atrás y más estirada) cambia despacio en el ciclo. Codos 0.35–0.8 rad
  (20–45°), brazos abiertos ~0.75 rad, muñecas y hombros (clavículas) con pequeñas correcciones. Pelvis gira e
  inclina poco; torso compensa; cabeza compensa el giro del torso y mira abajo.
- Parámetros nuevos de postura en el generador: thz/thy (abrir y girar muslos), spine_z, head_y/head_z,
  sl (subir hombros), wr (muñecas).
- C. Preparación: la misma postura PreLand del salto (coincide con el contacto del aterrizaje). En el salto y
  en la caída empieza por distancia al suelo (rayo largo de 15 m, ground_distance_far): empieza a
  0.4 + 0.26 × rapidez m y está completa a 0.1 + 0.07 × rapidez m, y sube como mucho 5 por segundo.
- Prueba: caída de 6.7 m desde el pilar alto: dura ~0.8 s (gravedad de bajada 21 m/s²), así que la caída
  libre se ve poco tiempo a velocidad real.

## Guía del shimmy (la escribió wacho el 23 dic 2026; es la referencia para estar colgado y moverse de lado)
Desplazarse de lado colgado no es mover los brazos por turnos con el resto del cuerpo quieto: es un movimiento
coordinado de manos, hombros, torso, pelvis y piernas. El personaje aguanta su peso con los brazos mientras
desplaza su centro de gravedad de lado para alcanzar un nuevo punto de agarre. Debe sentirse esfuerzo físico,
equilibrio y continuidad.

### Fase A. Reposo colgado
- Brazos: extendidos en parte, nunca bloqueados; codos con ligera flexión; hombros elevados porque el cuerpo
  cuelga de ellos; manos sujetan el borde con firmeza; muñecas alineadas con los antebrazos; dedos rodean
  la superficie.
- Torso: relativamente cerca de la pared, ligera inclinación hacia delante, pecho hacia la superficie,
  hombros no perfectamente alineados.
- Pelvis: un poco separada de la pared, relajada, no alineada del todo con los hombros, puede inclinarse un
  poco de lado.
- Piernas: cuelgan bajo la pelvis, rodillas un poco flexionadas, una pierna un poco más adelantada, pies no
  paralelos, tobillos relajados.
- Cabeza: orientada hacia el recorrido, pequeños movimientos de exploración, no inmóvil.
- Aun sin moverse hay movimiento secundario sutil: respiración, pequeños ajustes de hombros, piernas y pelvis.

### Fase B. Inicio del desplazamiento (ejemplo: hacia la derecha)
Empieza con una transferencia de peso, no con un brazo que se estira solo. Breve pero visible.
- Torso y pelvis: el torso se inclina un poco a la derecha y la pelvis lo acompaña; el hombro derecho se
  acerca a la dirección del movimiento; el izquierdo soporta por un momento más peso.
- Brazo derecho: descarga parte del peso, el codo se flexiona un poco, la mano se prepara para soltar.
- Brazo izquierdo: agarre firme, el hombro soporta más peso, el codo puede flexionarse un poco para dejar
  mover el torso.
- Piernas: se van un poco a la izquierda por el cambio de equilibrio; una rodilla más flexionada que la otra;
  los pies hacen pequeñas correcciones.

### Fase C. Alcance del nuevo agarre
- Brazo derecho: el hombro hace abducción y va hacia delante según el borde; el codo se extiende poco a poco;
  el antebrazo sigue a la mano; la muñeca se orienta al nuevo punto; los dedos se abren un poco antes del
  contacto y se cierran alrededor del borde al llegar.
- Brazo izquierdo: sigue en el punto anterior, codo con flexión moderada, hombro con más carga, pequeños
  ajustes para estabilizar el torso.
- Torso: se desplaza a la derecha, pequeña rotación que acompaña el alcance, el hombro derecho avanza un poco,
  el pecho cerca de la pared.
- Pelvis: empieza a ir a la derecha, un poco retrasada respecto a los hombros, pequeña rotación.
- Piernas: se balancean un poco al lado contrario, rodillas con algo de flexión, una pierna un poco más
  adelantada, pies con pequeñas variaciones.
- Clave: torso y pelvis no se mueven al mismo tiempo que la mano; un pequeño retraso transmite peso e inercia.

### Fase D. Transferencia de peso y recuperación del otro brazo
Cuando la mano derecha consigue el nuevo agarre: empieza a soportar peso y el brazo derecho se flexiona un
poco para estabilizar; el brazo izquierdo descarga, su codo se flexiona, la mano suelta el agarre anterior y
va hacia el siguiente punto.
- Torso: termina de ir a la derecha, recupera en parte su orientación, pequeña corrección de equilibrio.
- Pelvis: sigue al torso, se estabiliza bajo los hombros, corrige la rotación del alcance.
- Piernas: pequeño balanceo, se van un poco a la derecha después del torso, recuperan poco a poco una
  suspensión natural. Este retraso es fundamental: las piernas no se trasladan al mismo tiempo que las manos.

### Fase E. Repetición
La mano izquierda alcanza un nuevo agarre y se repite. Las dos manos no hacen movimientos idénticos: una se
mueve mientras la otra soporta el peso, los hombros alternan la carga, los codos cambian su flexión todo el
tiempo, la pelvis sigue con retraso, las piernas hacen un balanceo secundario y el torso rota un poco con cada
alcance. No debe parecer una escalera horizontal de gimnasio con las piernas colgando como objetos inertes.

## Movimiento secundario e inercia (wacho, 23 dic 2026; vale para todo, en especial colgado y caída)
Las extremidades reaccionan con cierto retraso respecto al movimiento principal. Por ejemplo, cuando Lara mueve
el torso a la derecha colgada: 1) primero los hombros, 2) después la caja torácica, 3) luego la pelvis y
4) al final las piernas reaccionan con un pequeño balanceo. Eso da sensación de peso. En una caída, cuando el
torso cambia de orientación, las extremidades no cambian de posición al instante. No usar movimientos
aleatorios: mejor pequeñas oscilaciones controladas, interpolaciones y retrasos entre articulaciones.

### Cómo está hecho el colgado y el shimmy (23 dic)
- Lógica (player/states/hang.gd): el shimmy va por ciclos de ~0.66 s (varía ±6 %) y avanza 0.25 m (±8 %)
  por ciclo, unos 0.38 m/s (antes se deslizaba a 1.2 m/s). Las variaciones son oscilaciones fijas por número
  de ciclo, no azar. Partes: B transferencia de peso (0.12 s, ninguna mano se mueve), C la mano de adelante va
  a un punto nuevo del borde (0.28 s, se despega 7 cm arriba y 5 cm afuera), D la de atrás la sigue (0.26 s).
  Cada mano tiene su punto de agarre (player.grip_l / grip_r, buscados en el borde con probe_hang). Al soltar
  la tecla termina el ciclo. Los hombros quedan entre las dos manos y el cuerpo sube un poco cuando las manos
  están más separadas (los brazos van más inclinados), así los brazos no se estiran de más.
- Retraso (human_character.gd, _update_hang): cadena de resortes amortiguados con la posición lateral:
  hombros → caja torácica (rápido) → pelvis (medio) → piernas (lento y poco amortiguado, se balancean). La
  diferencia entre cada parte y la anterior mezcla HangLeanR / HangLeanL solo en esa zona (Blend2 con filtro:
  Torso, Pelvis, Legs). La transferencia de peso (shimmy_lean) inclina el torso antes de que la mano se mueva.
  Con los pies apoyados en la pared, los pies también van con el retraso de las piernas.
- Animaciones (tools/build_character.gd, _hang_pose): ciclos de 6 s con respiración, hombros elevados y no
  parejos, pelvis relajada e inclinada, piernas no paralelas y cabeza que explora; Hang, HangSwingFwd/Back,
  HangLeanR/L comparten ese movimiento (Blend2 con sync). En LeanR la pelvis se inclina y se corre al otro lado
  (cuelga de los hombros como un péndulo) para que los hombros no se muevan.
- Dedos (player/ik/arms_ik.gd): se cierran alrededor del borde al agarrar y se abren un poco cuando la mano
  va al punto nuevo.
- Caída libre (23 dic, después de "Movimiento secundario e inercia"): el torso conduce con oscilaciones
  controladas y lo siguen los brazos (0.10 s después), la pelvis (0.12 s) y las piernas (0.25 s).

## Guía de la caminata (la escribió wacho el 23 dic 2026; es la referencia para caminar)
Problema que vio: en la caminata anterior las rodillas se veían demasiado adelantadas. No corregirlo solo bajando
la elevación de las piernas: revisar el ángulo de flexión de la cadera, la flexión de rodilla en el balanceo, la
trayectoria del pie, la posición de la pelvis y la duración del apoyo. Muchas veces el problema es que la pierna
completa se desplaza demasiado hacia delante.

### A. Piernas
Ciclo alternado: mientras una pierna avanza, la otra da estabilidad y empuja el cuerpo hacia delante.
- Fase 1. Contacto inicial (heel strike): la pierna va hacia delante desde la cadera; rodilla un poco flexionada,
  sin bloquearse; la parte delantera de la pierna no se eleva exageradamente; pequeña dorsiflexión del tobillo;
  el talón toca primero y la punta queda unos centímetros arriba. El muslo avanza de forma moderada: la rodilla
  no debe ser lo primero que avanza de forma exagerada.
- Fase 2. Transferencia del peso (loading response): el pie apoya poco a poco toda su superficie; la rodilla se
  flexiona un poco para absorber el peso (pequeña amortiguación natural, no rígida); la cadera empieza a pasar
  sobre la pierna de apoyo; el tobillo deja avanzar la tibia sobre el pie; la otra pierna sigue avanzando.
- Fase 3. Apoyo medio (midstance), fundamental: el peso está sobre una pierna, relativamente extendida pero sin
  bloquear la rodilla; el tobillo deja que el cuerpo avance sobre el pie; la pelvis pasa por encima de la pierna
  de apoyo; la otra pierna empieza a despegarse. El cuerpo avanza; no solo alterna las piernas en el mismo lugar.
- Fase 4. Impulso (toe-off): el talón se eleva, el tobillo hace flexión plantar, el peso pasa a la parte delantera
  del pie, la rodilla empieza a flexionarse, la pierna se separa del suelo y la cadera inicia la siguiente
  zancada. Salida suave: que no parezca que salta un poco en cada paso.
- Fase 5. Balanceo (swing), la que más hay que cuidar para las rodillas: la pierna avanza por flexión de cadera;
  la rodilla se flexiona moderadamente para que el pie pase cerca del suelo; el pie queda relativamente próximo
  al suelo; al avanzar la rodilla se extiende poco a poco; el tobillo recupera la dorsiflexión para el siguiente
  contacto. La rodilla no debe elevarse demasiado: el movimiento viene sobre todo de la pierna desde la cadera.

### B. Pelvis y cadera
No queda fija: pequeña rotación horizontal en cada paso (cuando una pierna avanza, la pelvis rota hacia ese
mismo lado); pequeña inclinación lateral según la pierna que soporta el peso; sube y baja un poco durante el
ciclo; avanza acompañando el movimiento. Sutil: sin caderas que se balancean exageradamente.

### C. Torso y espalda
Mucho más discreto que las piernas: relativamente erguido, ligera inclinación hacia delante, pequeña rotación
contraria a la pelvis, pecho abierto, hombros que acompañan un poco la rotación, la espalda absorbe pequeñas
variaciones. Ni pieza rígida ni rotación excesiva: la parte de arriba estabiliza el movimiento de las piernas.

### D. Brazos y hombros
Alternados con las piernas (pierna derecha adelante, brazo izquierdo adelante, y al revés); se balancean desde
los hombros; codos un poco flexionados; manos relajadas; los hombros van un poco al revés que la pelvis. Sin
movimiento demasiado amplio, pero tampoco pegados al cuerpo: libres y acompañando el desplazamiento.

### E. Cabeza y cuello
Relativamente estable; el cuello acompaña un poco las rotaciones del torso; mirada al frente; pequeñas
variaciones verticales por el desplazamiento, sin oscilar exageradamente arriba y abajo.

### F. Cómo debe sentirse
Que tenga peso real. Evitar: rodillas que se elevan demasiado, pasos demasiado largos, piernas que se extienden
del todo al avanzar, pies que atraviesan el suelo, caderas rígidas, torso inmóvil, brazos simétricos, movimiento
vertical exagerado y pies que se deslizan durante el apoyo.

### Cómo está hecha la caminata (23 dic)
- Por qué las rodillas se veían adelantadas: la cadera iba 2 a 10 cm más baja todo el ciclo (rodillas siempre
  dobladas), el paso era de 0.72 m y el pie en el aire avanzaba desde el principio del balanceo.
- Ahora (tools/build_character.gd, _walk_pose): paso de 0.68 m y apoyo del 62 % del ciclo. La cadera baja solo
  lo necesario para que la pierna de apoyo llegue al suelo sin bloquear la rodilla (mínimo 0.09 rad de flexión):
  sube en el apoyo medio y baja al apoyar los dos pies (unos 4–5 cm), más 1.2 cm de amortiguación al tocar con
  el talón. Balanceo: primero se dobla la rodilla con el pie atrás, después avanza el pie y la rodilla se
  extiende; al final el pie frena y retrocede a la rapidez del suelo (curva de Hermite) para que el talón toque
  sin deslizarse. El pie pasa a ~4.5 cm del suelo. Impulso: talón sube hasta 0.5 rad (antes 0.65).
- Pelvis: gira 0.06 rad hacia la pierna que avanza y se inclina 0.03 rad (baja el lado de la pierna en el aire);
  las piernas no giran con la pelvis (compensación en thy/thz), si no el pie apoyado se corre de lado.
- Torso: erguido con 0.04 rad adelante, gira al revés que la pelvis 0.09 rad un 3 % del ciclo después; la
  espalda absorbe el sube y baja. Cabeza: compensa casi todo el giro y la inclinación.
- Brazos: al revés que las piernas, 5 % del ciclo después, desde el hombro, ±0.20 rad el izquierdo y ±0.24 el
  derecho, codos 0.20–0.40 rad, un poco separados del cuerpo.
- Rapidez sin patinar: walk_speed = rapidez medida en la animación (1.055 m/s con ciclo de 1 s).
  Prueba de pies (harness FOOTTEST): el punto apoyado se mueve 0.08 m/s de mediana y 0.10 m/s el 90 % (antes
  0.15–0.22 y 0.32); lo que queda viene de medir en el hueso y no en el punto exacto de contacto.

## Personaje humano (paso 3, rehecho el 23 dic 2026)
- Modelo: "Male Base Mesh" de orange-juice-games, CC0 1.0, en el repo de GitHub BoQsc/Godot-Male-Base-Mesh
  (también en la biblioteca de assets de Godot, probado en 4.3). Malla low poly con rig de Blender (metarig:
  spine..spine.005, upper_arm/forearm/hand, thigh/shin/foot/toe), en pose A, sin animaciones ni textura.
- Altura 1.75 m. Ropa por colores: tools/build_character.gd pinta cada vértice según el hueso que más lo
  mueve (camiseta sin mangas, pantalón, botas, piel, pelo). Malla resultante: assets/characters/human/human_colored_mesh.res.
- Todas las animaciones se generan en tools/build_character.gd y quedan en player/animations/human_moves.tres:
  Idle, Walk, Run, JumpRise, Apex, Fall, Land, Hang, HangSwingFwd/Back, ShimmyLeft/Right, ClimbUp.
- Caminar y correr con pies apoyados de verdad: para cada pie se define su camino (talón, pie plano,
  rueda sobre la punta, vuelo) y una IK de dos huesos en el plano de la marcha da cadera y rodilla.
  El punto del pie que toca el suelo retrocede a velocidad constante, así que no patina si la animación
  avanza a la velocidad correcta: human_character.gd ajusta el ritmo (Pace) = rapidez / rapidez natural.
  Rapidez natural con ciclo de 1 s: caminar 1.055 m/s (medida en la animación), correr 2.36 m/s. Con 1.3 y
  4.2 m/s eso da ciclos de 0.81 s y 0.56 s.
- Caminar: ver "Cómo está hecha la caminata". Correr: inclinado 0.1 rad, codos a ~1.35 rad, brazos ±0.55 rad.
- Velocidades del juego cambiaron: caminar 1.3 m/s (antes trote 4.6), correr con Shift 4.2 m/s
  (antes sprint 7.4). Con piernas de 0.81 m no se puede correr más rápido sin que los pies patinen o el
  ritmo se vea acelerado.
- Aire: ver "Cómo está hecho el salto" (la vuelta de brazos del principio se quitó).
- Aterrizaje: ver "Cómo está hecho el aterrizaje".
- Colgado: brazos abiertos 0.32 rad, manos a ±0.33 m; hang_down = 1.93 m (casi el 2.1 del principio). Ver "Cómo está hecho el colgado y el shimmy".
- El robot (RobotExpressive, CC0) se quitó del proyecto; queda en la historia de git.

## IK (paso 4, hecho)
- Godot 4.3 no tiene IKModifier3D/TwoBoneIK3D (llegan en versiones nuevas). Sí tiene SkeletonModifier3D
  (desde 4.3): un nodo hijo del Skeleton3D que corre después del AnimationTree. SkeletonIK3D existe pero
  está marcado como obsoleto, así que se usa un solucionador propio de dos huesos (player/ik/two_bone.gd).
- ArmsIK (player/ik/arms_ik.gd): lleva cada muñeca a 6 cm bajo el borde, a ±0.33 m del centro, con los
  codos hacia afuera y atrás. Peso: el avance del agarre al colgarse; en la subida se suelta entre
  t = 0.60 y 0.74, como antes. Moverse de lado: mano sobre mano (una se adelanta y se levanta).
- LegsIK (player/ik/legs_ik.gd): en el suelo cada pie busca el suelo debajo (hasta 35 cm arriba o abajo)
  y la cadera baja si un pie tiene que llegar más abajo; en suelo plano no cambia nada. Colgado y al
  empezar a subir, los pies se apoyan en la pared si hay pared (se sueltan al balancearse).
  El pie conserva la orientación que traía de la animación (no se tuerce al doblar la rodilla).
- Pruebas: colgado, las muñecas quedan a 0 a 6 cm del objetivo (moverse de lado mueve el objetivo);
  en un escalón de 20 cm un pie queda en el suelo y el otro arriba, con la cadera 20 cm más abajo.
- Para leer poses en pruebas: los modificadores corren al final del cuadro, así que la pose que se lee
  en _physics_process es la de antes de la IK. ArmsIK/LegsIK guardan dónde quedó cada mano o pie.

## Nivel de prueba: la montaña (23 dic 2026)
Pedido de wacho: seis zonas conectadas (entrada derrumbada, acantilados, puente destruido, templo interior, cascada, observatorio), compacto y con verticalidad, que parezca parte del mundo y no un circuito. Escena `levels/montana.tscn` (es la escena principal); cada zona en `levels/zona_N_*.tscn`, todas con el mismo origen. Teclas 1-6 y R en `montana.gd`.
Versión 2 (23 dic, plan aprobado por wacho): objetos reales hechos con código (roca deformada, piedra tallada con juntas, tablas, columnas, arcos, raíces, agua con movimiento, pasto), terreno de montaña que cierra el área (`entorno.gd`: bajo dentro de las áreas de juego, sube fuera) y cofre al final (`cofre.gd`, tecla E). Lo que se pisa o se agarra sigue siendo una caja exacta; lo demás es adorno sin colisión. Los sitios de modelos libres (Kenney, Quaternius, Poly Haven) no se pueden descargar desde el servidor donde trabajo.
Medidas que usa el nivel (salen del detector y del controlador; si cambian, revisar el nivel):
- Subir de un salto: hasta ~0.9 m (la cima del salto es 1.12 m).
- Borde para agarrarse: 2.0 a 3.2 m sobre donde saltas; debajo del borde, 1.93 m libres frente a la pared (si no, "demasiado bajo"). 2.4-2.8 m es lo cómodo.
- Subir encima: ~0.9 m de fondo y ~1.9 m libres. Un techo a ~1.2 m sobre el borde deja colgarse pero no subir: así se obliga el shimmy (grieta de la zona 2, alero de la torre en la 6).
- Hueco con salto corriendo: hasta ~2.4 m; caminando ~0.8 m. Pendiente de más de 45°: resbala.
- No hay vault/mantle: muros de 1.2 a 1.9 m no se pueden pasar; el nivel no los usa en el camino.
- Faltan (la geometría ya está): nadar, cuerdas, balanceo, deslizarse por pendientes, agacharse.

## Plan (orden)
1. Partir player.gd en FSM + sensores + controlador de movimiento, sin cambiar cómo se siente (hecho).
2. Cámara con SpringArm3D (hecho).
3. Modelo con esqueleto + animaciones + AnimationTree (hecho; ahora persona CC0 con animaciones propias).
4. IK de manos y pies en bordes y terreno (hecho).
5. Mecánicas contextuales (vault, mantle, shimmy en esquinas, salto entre bordes).
6. Motion matching, cuando la versión de Godot lo permita.
