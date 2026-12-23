# TheTruthTreasure
A game

## Prototipo de aventura (Godot 4)

Personaje en tercera persona que corre, salta, se cuelga de bordes y trepa.

### Movimiento
- Camina con peso real: el talón toca primero, la pierna de apoyo queda casi extendida, el pie pasa cerca del suelo y no patina; la pelvis gira e inclina un poco, el torso gira al revés y los brazos se mecen al revés que las piernas. Con Shift corre con los codos doblados.
- Acelera y frena con inercia, gira en arco y pivota si das media vuelta corriendo.
- Salto en cuatro fases: se prepara un instante (rodillas y brazos atrás), despega extendiendo cadera, rodilla y tobillo, en el aire toma una postura distinta si el salto es largo o vertical, y se prepara para aterrizar al acercarse al suelo. Cae más rápido de lo que sube.
- Colgado: respira y se acomoda aunque esté quieto. De lado (A/D) primero pasa el peso, una mano va a un punto nuevo del borde y la otra la sigue; el torso, la pelvis y las piernas van detrás con retraso.
- Caída en tres fases: al perder el apoyo reacciona poco a poco (un brazo antes que el otro), en la caída libre hace pequeñas correcciones irregulares y asimétricas, y se prepara para aterrizar según la distancia al suelo.
- Aterrizaje en tres fases (contacto con la punta del pie, absorción y recuperación) con intensidad según la caída: un salto pequeño casi no interrumpe, una caída grande se dobla más y tarda más en levantarse, y corriendo sigue la zancada mientras el torso y los brazos absorben el golpe.
- Puedes saltar un instante después de salirte de una orilla, y el Espacio se recuerda si lo presionas justo antes de tocar el suelo.
- Bordes: se agarra en el aire, queda colgado con las manos sobre el borde y, al presionar Espacio, sube con una animación completa (apoya los pies, se jala, pasa el torso, sube la rodilla y se pone de pie).

- Las manos se apoyan en el borde y los pies en la pared con cinemática inversa (IK); en un escalón, cada pie pisa a su altura.
- La cámara no atraviesa paredes: se acerca al personaje si algo se interpone y vuelve despacio.

### Personaje
Una persona de proporciones normales ("Male Base Mesh" de orange-juice-games, licencia CC0 1.0, dominio público), animada con un AnimationTree.
Todas las animaciones (parado, caminar, correr, salto, caída, aterrizaje, colgarse, moverse de lado y subir) se generan con `tools/build_character.gd`. Detalles en `assets/characters/human/LICENSE.md` y `docs/movimiento.md`.
La ropa (camiseta, pantalón cargo con bolsillos, cinturón, botas, guantes, muñequeras, bolsa de cadera), el pelo y la cara (ojos, cejas, nariz, labios, orejas) se generan con código en `tools/appearance.gd`, sobre el mismo esqueleto, así que animaciones e IK no cambian. Para rehacer solo la apariencia: `godot --headless -s res://tools/build_appearance.gd`.

### Nivel de prueba: la montaña
Al presionar F5 se abre `levels/montana.tscn`: un ascenso de una sola ruta, desde unas ruinas al pie de la montaña hasta un observatorio en la cima, donde hay un cofre que se abre con **E**. El terreno de montaña rodea todo el camino, así que no se ve nada plano ni sin hacer. Cada zona es su propia escena (`levels/zona_N_*.tscn`).
1. **Entrada derrumbada:** un arco de piedra caído, escombros, un piso viejo con una grieta que cruza una columna caída, una losa de techo para pasar por debajo, un muro roto para trepar y una escalera destruida.
2. **Acantilados:** un camino tallado en la roca y sostenido por vigas viejas, una grieta para moverte colgado en ambos sentidos, una plataforma baja donde te sueltas y los restos de un andamio.
3. **Puente destruido:** un puente colgante de tablas con barandales de cuerda, la viga de arriba que sigue colgada de dos torres, un tramo caído y una roca segura en el fondo.
4. **Templo interior:** un salón con columnas, raíces que bajan del techo hundido, una losa caída que resbala, columnas rotas para saltar, un paso angosto hacia un altar y la salida por un hueco del techo.
5. **Cascada:** rocas mojadas, una caída larga a rocas irregulares, una poza poco profunda y una cueva detrás del agua donde trepas hasta la meseta.
6. **Observatorio:** columnas, una torre que recorres colgado por fuera, un salto largo y la sala redonda del telescopio con el cofre.

Todo (rocas, piedra tallada, madera, agua, plantas, terreno y cofre) se genera con código en `levels/level_kit.gd` y `levels/entorno.gd`; no hay archivos de arte externos. Todavía no existen nadar, cuerdas, balanceo, deslizarse ni agacharse: los lugares ya están (poza, cuerdas y tablas colgando, pendientes, huecos bajos) y el nivel se completa con lo que hay. El patio de pruebas anterior sigue en `main.tscn`.

### Estructura
- `player/player.tscn`: el personaje. `player.gd` conecta las piezas.
- `player/states/`: máquina de estados (Idle, Move, Jump, Fall, Grab, Hang, Climb).
- `player/environment_detector.gd`: sensores de suelo, pared y bordes.
- `player/movement_controller.gd`: velocidad, giros, gravedad y salto.
- `player/camera_rig.gd`: cámara con SpringArm3D que no atraviesa paredes.
- `player/human_character.tscn`: modelo, AnimationTree e IK.

### Cómo abrirlo
1. Instala Godot 4.3 o más nuevo.
2. En el administrador de proyectos, elige **Importar** y selecciona el archivo `project.godot` de esta carpeta.
3. Abre el proyecto y presiona **F5** para jugar.

### Controles
- **WASD:** caminar
- **Shift:** correr
- **Mouse:** mover la cámara
- **Espacio:** saltar / trepar
- **A / D:** moverse de lado mientras estás colgado
- **S:** soltarse del borde
- **Esc:** soltar el mouse
- **F1 a F6:** ir al inicio de cada zona del nivel
- **R:** volver al último inicio por el que pasaste
- **E:** abrir el cofre (cuando estás cerca)
- **1:** sacar la pistola (después de sacarla del cofre de la entrada) · **2:** guardarla
- **Clic derecho:** apuntar · **Clic izquierdo:** disparar

### Combate (carpeta `combat/`)
- Cofre con la pistola a la izquierda del camino de la entrada; dos tiradores dentro de la construcción derrumbada de la zona 1 (piso elevado y arriba de la escalera rota).
- Salud 100: cada tiro enemigo quita 8 y se recupera sola tras 4 s sin recibir daño. Al llegar a 0 vuelves al último inicio.
- Enemigos con 100 de salud: 3 tiros al cuerpo o 1 a la cabeza. Te ven a 22 m con línea de vista y fallan más cuanto más lejos estás y más rápido te mueves.
