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

## Menús y ajustes

El menú principal y el de pausa incluyen opciones de gráficos, sonido y controles. Se pueden usar con ratón, teclado o mando: navega con flechas, cruceta o stick izquierdo, confirma con Enter o A y vuelve con Esc o B. La navegación del menú mantiene estas entradas aunque se reasignen las acciones del juego.

- **Gráficos:** modo ventana, maximizado o pantalla completa; resolución en modo ventana; sincronización vertical y calidad. Bajo usa escala 3D de 0,75 sin MSAA; Medio, escala 1 sin MSAA; Alto, escala 1 con MSAA 2×. La resolución de ventana se limita al espacio disponible del monitor.
- **Sonido:** volúmenes independientes general, música y efectos. La música del menú utiliza el canal Música; los sonidos futuros deberán asignarse al canal Efectos para que su control los afecte.
- **Controles:** dos casillas por acción para teclado/ratón y dos para mando, incluidos los ejes de movimiento y cámara. Selecciona una casilla y pulsa la entrada deseada; si ya está asignada a otra acción del mismo grupo, se intercambian. Esc o esperar diez segundos cancela la captura. También se pueden restaurar los valores predeterminados.

Los cambios se guardan automáticamente en `user://ajustes.cfg` y `user://controles.cfg`, dentro de la carpeta de datos de usuario de Godot. Las asignaciones antiguas se cargan y se migran al guardar. Para ejecutar las pruebas automatizadas:

```sh
godot --headless --path . --script res://tests/menus_test.gd
```

La presentación y los cambios de pantalla necesitan también una comprobación visual en el equipo de destino.

El stick izquierdo permite moverse gradualmente según su inclinación. El salto admite una pulsación hasta 0,12 segundos antes de aterrizar; la ventana se puede ajustar mediante `jump_buffer_time` en el inspector del jugador.

Al comenzar a correr desde parado sobre el suelo, la aceleración aumenta progresivamente y alcanza la velocidad máxima en aproximadamente 0,7 segundos con el stick completo. La duración se puede ajustar con `tiempo_aceleracion_carrera`. Un polvo provisional hecho con `GPUParticles3D` sale desde los pies y aumenta su emisión con la velocidad; queda en el mundo y deja de emitirse al parar, saltar o realizar acciones incompatibles. En `player_3d.tscn`, el nodo `ParticulasCarrera` permite ajustar el material, la malla y la duración.

Al correr cerca de la velocidad máxima y encadenar saltos dentro de los 0,25 segundos siguientes a cada aterrizaje, se activa una secuencia de tres saltos de altura creciente. Manteniendo el botón, el tercero supera el salto agachado; si se frena, se interrumpe la acción o se espera demasiado, la secuencia se reinicia. Los umbrales y velocidades se pueden ajustar en el grupo **Triple Jump** del inspector. Por ahora los tres saltos usan la animación normal.

Pendientes para el jugador:

- Añadir frenado o fricción al invertir bruscamente la dirección.
- Probar y ajustar en juego la sensación de carrera con el equipo.
- Revisar con Alejandro el polvo provisional y sustituirlo por el efecto definitivo. Probar también el aspecto en pendientes, con mando y en distintos equipos.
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

Los sapitos y el Catcher comprueban el suelo en su dirección real de avance. El magosapo puede volar sobre precipicios; al quedar mareado busca una plataforma cercana para regresar y aterrizar. Si no encuentra suelo o el camino está bloqueado, permanece aturdido en el aire y luego se recupera. Estas comprobaciones deben probarse también en cada plataforma del nivel.

Al desaparecer un Sapito, Magosapo, Catcher, Bateador o Libélula se reproduce una vez `cloudpoof` a 1,5 veces su velocidad original y el efecto se elimina al terminar. También se usa cuando el nido retira sapitos por distancia; no se genera por descargar la escena. El tamaño, la ubicación y la velocidad del efecto requieren revisión visual en las arenas.

```sh
godot --headless --path . --script res://tests/cloud_poof_enemigos_test.gd
```

Al iniciar `grab`, el Catcher inmoviliza y orienta al jugador hacia él durante 0,2 segundos. Un golpe que alcance su `HurtBox` interrumpe el agarre, le causa daño y lo aturde; pulsar el ataque sin acertar no basta. Si no se interrumpe y el jugador sigue en alcance, lo captura. Mientras huye busca bordes y cambia de dirección sin abandonar el suelo; lanza al llegar a uno o tras un tiempo limitado. El jugador puede forcejear con salto, patada o kickspin: nueve pulsaciones lo liberan y, si no llega a esa cifra, cada pulsación reduce progresivamente la fuerza horizontal del lanzamiento de 22 a 6. La pisada normal rebota sin dañarlo; el golpe contra el suelo hace un punto y reproduce `stomp`. La ventana, la duración de huida, las pulsaciones y las fuerzas se pueden ajustar en el inspector.

Para probarlo en una arena independiente, abre `tests/catcher_prueba.tscn` y pulsa **F6**. Las pruebas específicas con el jugador real se ejecutan con:

```sh
godot --headless --path . --script res://tests/catcher_test.gd
```

## Sala general de pruebas de enemigos

Abre `tests/enemy_playtest.tscn` en Godot y pulsa **F6**. El selector permite elegir Sapito, Magosapo, Catcher, Bateador o Libélula con ratón, teclado o mando. Cada opción abre su propia escena de arena, con un jugador y un enemigo; las cinco comparten un piso de prueba con bordes.

Dentro de una arena pulsa **F1** o **Select/Back** del mando para pausar y abrir el menú. Desde allí puedes continuar, reiniciar la arena o volver al selector. Navega con flechas o cruceta y confirma con Enter, clic o el botón de salto del mando. El checkpoint del nivel se conserva al salir de cada arena.

Para comprobar el selector, las cinco arenas y sus controles:

```sh
godot --headless --path . --script res://tests/enemy_playtest_test.gd
```

Pendiente para más adelante: crear spawners para otros enemigos, tomando como referencia el nido de sapitos existente. Sus condiciones y animaciones de aparición se definirán para cada enemigo.

## Magosapo

El magosapo mantiene distancia, orbita al jugador y cambia de sentido. Alterna un proyectil con una ráfaga de tres: la ráfaga tiene una carga más larga. Las patadas pueden reflejar los proyectiles y aturdir al mago; mientras está mareado puede recibir daño. La carga, el intervalo de la ráfaga, el tiempo de mareo y las velocidades se ajustan en el inspector. Falta validar en juego la dificultad y la legibilidad visual.

La bola utiliza el paquete [Magic Projectiles VFX de Binbun](https://binbun3d.itch.io/magic-projectiles-vfx), publicado por su autor bajo CC0. Sus rutas se adaptaron a `BinbunVFX` dentro de este proyecto.

```sh
godot --headless --path . --script res://tests/sapo_mago_test.gd
```

## Bateador

El Bateador patrulla, persigue y prepara un batazo amplio; durante la carga no recibe daño de golpes normales. El golpe se puede esquivar agachándose o saltando lo suficiente, y queda vulnerable durante la recuperación. Una caída normal sobre su cabeza hace rebotar al jugador sin dañarlo e interrumpe la carga; el golpe contra el suelo hace un punto de daño, incluso durante la carga. Los tiempos se ajustan en el inspector. Para probarlo en la arena independiente, abre `tests/bateador_prueba.tscn` en Godot y pulsa **F6**.

Un golpe mortal normal reproduce `dead1`; un golpe contra el suelo mortal reproduce `stomp`. El Bateador, el Catcher y la libélula esperan a tocar suelo y terminar la animación antes de desaparecer. Si no encuentran suelo, se eliminan una vez terminada la animación y después de cinco segundos para evitar una caída indefinida.

Para más adelante queda pendiente la posible reutilización de indicadores de carga y recuperación en el tutorial.

Modelos nuevos pendientes de trabajar en conjunto: `libelulablue.blend` y `libelulared.blend` (futuras variaciones de las libélulas, comportamiento aún por definir), `joshuarmerchant.blend` y `MrVoxel.blend`. Su uso y sus mecánicas todavía no están definidos; no sustituyen automáticamente los modelos actuales.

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
