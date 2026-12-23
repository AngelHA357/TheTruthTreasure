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
