# Mr. Alpargatas

Videojuego de plataformas 3D desarrollado con Godot 4.6. Acompaña a Mr. Alpargatas en un nivel de saltos, combate y obstáculos, con checkpoints para retomar el recorrido tras caer.

## Tecnologías

- Godot Engine 4.6 y GDScript.
- Física 3D con Jolt.
- Escenas 3D, modelos, texturas, animaciones y audio importados por Godot.

## Características

- Movimiento de plataformas con salto, salto largo, salto en pared, deslizamiento por pared, agacharse y golpe contra el suelo.
- Combate cuerpo a cuerpo con patadas, combos y kickspin.
- Enemigos sapo y un mago que dispara proyectiles; las bolas de fuego se pueden devolver con un golpe.
- Vida, HUD, objetos de corazón, muerte y reaparición desde checkpoints.
- Plataformas móviles, trampas y plataformas activadas por botones.
- Menú principal y de pausa, opciones y reasignación persistente de controles.
- Entrada para teclado, ratón y mando; controles del mando adaptados a Xbox, PlayStation o Nintendo.

## Requisitos

- Godot Engine 4.6.
- No hay dependencias externas declaradas ni pasos de instalación adicionales.

## Obtener y abrir el proyecto

```sh
git clone https://github.com/Megalooper/mr-alpargatas-3.git
cd mr-alpargatas-3
```

En Godot, importa o abre el archivo `project.godot`. El editor importará los recursos del proyecto al abrirlo por primera vez.

## Ejecutar

Desde la carpeta del proyecto, ejecuta el juego con:

```sh
godot --path .
```

También puedes abrir el proyecto en Godot y ejecutarlo con **F5**.

## Controles predeterminados

| Acción | Teclado / ratón | Mando |
| --- | --- | --- |
| Moverse | WASD o flechas | Cruceta o stick izquierdo |
| Saltar | Espacio o clic izquierdo | A |
| Agacharse | Ctrl o botón central del ratón | Hombro derecho |
| Patear | J o clic derecho | X |
| Kickspin | K o E | Y |
| Pausa | Enter o P | Start |
| Centrar cámara | V o C | Stick derecho |
| Reiniciar escena actual | R | — |

La cámara también se controla con el movimiento del ratón o el stick derecho. Las opciones del juego permiten reasignar controles.

El stick izquierdo permite moverse gradualmente según su inclinación. El salto admite una pulsación hasta 0,12 segundos antes de aterrizar; la ventana se puede ajustar mediante `jump_buffer_time` en el inspector del jugador.

Al correr cerca de la velocidad máxima y encadenar saltos dentro de los 0,25 segundos siguientes a cada aterrizaje, se activa una secuencia de tres saltos de altura creciente. Manteniendo el botón, el tercero supera el salto agachado; si se frena, se interrumpe la acción o se espera demasiado, la secuencia se reinicia. Los umbrales y velocidades se pueden ajustar en el grupo **Triple Jump** del inspector. Por ahora los tres saltos usan la animación normal.

Pendientes para el jugador:

- Ajustar la aceleración para alcanzar la velocidad máxima de forma más gradual.
- Añadir frenado o fricción al invertir bruscamente la dirección.
- Incorporar partículas al caminar cuando esté listo el trabajo del equipo.
- Definir con Alejandro animaciones para los saltos encadenados y los cambios de movimiento.
- Estudiar vibración del mando para acciones como golpes y aterrizajes, con intensidad ajustable y opción de desactivarla.

## Zonas de cámara para plataformas

Para orientar la cámara hacia un salto concreto, instancia `zona_camara_plataformas.tscn` en el nivel y activa **Editable Children** en la instancia. Sitúa la zona sobre el área desde la que se realiza el salto, ajusta el tamaño de su `CollisionShape3D` y coloca su marcador `Destino` sobre la plataforma de llegada. La escena no afecta al nivel hasta que se coloque una instancia.

El control manual tiene prioridad y la cámara espera antes de volver a orientar la vista. Al salir de la zona recupera el comportamiento libre; si varias zonas se solapan, tiene prioridad la última en la que entró el jugador.

Para ejecutar las pruebas de cámara desde la carpeta del proyecto:

```sh
godot --headless --path . --script res://tests/camara_inteligente_test.gd
```

Las pruebas del jugador usan la escena real y se ejecutan con:

```sh
godot --headless --path . --script res://tests/player_3d_test.gd
```

Las pruebas de enemigos verifican terreno, combate, hitboxes y secuestro con las escenas del proyecto:

```sh
godot --headless --path . --script res://tests/enemigos_test.gd
```

Los sapitos y el Catcher comprueban el suelo en su dirección real de avance; el magosapo mantiene terreno accesible bajo su vuelo para poder caer al quedar mareado. Estas comprobaciones deben probarse también en cada plataforma del nivel. La animación de muerte del Catcher sigue pendiente.

Plan futuro: crear una sala de pruebas con un botón especial para seleccionar o activar cada enemigo. La arena del Bateador es independiente y no sustituye esa sala.

## Bateador

La escena reutilizable `bateador.tscn` todavía no está colocada en el nivel. Patrulla, persigue y prepara un batazo amplio; durante la carga no recibe daño. El golpe se puede esquivar agachándose o saltando lo suficiente, y el Bateador queda vulnerable durante la recuperación. El daño y los tiempos se ajustan en el inspector. Para jugar sin modificar el nivel, abre `tests/bateador_prueba.tscn` en Godot y pulsa **F6**.

El modelo incluye las animaciones de movimiento, aviso, ataque y daño; aún falta una animación de muerte, así que temporalmente se elimina al terminar una animación de golpe y tocar suelo. La libélula también cae y espera a tocar suelo antes de desaparecer. Si no encuentran suelo, se eliminan una vez terminada la animación y después de cinco segundos para evitar una caída indefinida.

Para más adelante quedan pendientes un efecto «poof» al desaparecer y la posible reutilización de indicadores de carga y recuperación en el tutorial.

```sh
godot --headless --path . --script res://tests/bateador_test.gd
```

## Exportación

`export_presets.cfg` contiene presets para Windows Desktop, Web y macOS. Para exportar, abre **Proyecto > Exportar** en Godot, instala las plantillas de exportación que solicite el editor y elige una ruta de salida válida para tu equipo. Los presets no proporcionan rutas portátiles comunes y el proyecto no incluye configuración de despliegue.

## Estructura del proyecto

- `project.godot`: configuración del proyecto, escena de inicio, acciones de entrada y autoloads.
- `level.tscn`, `mapa.tscn` y otros archivos `.tscn`: nivel y escenas reutilizables de personajes, enemigos, interfaz y plataformas.
- Archivos `.gd`: lógica de movimiento, combate, enemigos, cámara, menús, controles y checkpoints.
- Modelos, texturas, audio y fuentes: recursos del juego ubicados en la raíz del proyecto.

## Capturas

Añadir capturas aquí
