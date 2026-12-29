# Cimientos

Qué estamos construyendo y qué está decidido. Se cambia aquí antes que en el código.

## La idea

Un mundo 3D isométrico, pintado con aerógrafo: un bosque con niebla y un punto onírico donde se resuelven misterios. Al investigar y al tocar el entorno se abren jugabilidades distintas: puzzles en 2D, puzzles en 3D, diálogos y menús.

El mundo es el anfitrión y cada mecánica se le enchufa. Así se pueden añadir ideas nuevas sin rehacer lo anterior.

## Decisiones

| Tema | Decisión | Estado |
|---|---|---|
| Motor | Godot | Acordado |
| Trabajo | Todo lo posible desde el navegador y GitHub; el repo se baja para abrirlo en Godot | Acordado |
| Tono | Bosque misterioso, niebla, onírico. Lugar, personajes e historia propios | Acordado |
| Imagen | 3D pintado con aerógrafo, a resolución completa. El píxel se abandona | Acordado |
| Aspecto de los personajes | De plastilina: una sola masa redondeada, sin polígonos a la vista ni piezas sueltas. Con detalle, cara expresiva y repertorio de gestos | Acordado |
| Estilo | Se busca en el laboratorio y se guarda en `estilos/` | Acordado |
| Personajes y elementos | Se generan desde imágenes o descripciones: Claude escribe una receta y un constructor hace el modelo | Acordado |
| Zoom | Quien juega acerca y aleja la cámara, entre un mínimo y un máximo | Acordado |
| Ángulo de cámara | Isométrico y fijo al jugar, con cada lugar compuesto como un cuadro | Propuesto |
| Cutscenes, primera persona y recuadros con escenas | Dentro del juego: la cámara se sale de la isométrica solo mientras dura la cutscene o en primera persona, y un recuadro puede enseñar otra escena o un punto del mundo (lo pidió Raúl) | Acordado |
| Tecla de primera persona | P, o pulsar el stick derecho del mando | Propuesto |
| Destino | PC primero | Propuesto |
| Interacciones que no pausan | Botón sobre la cosa al acercarse y, al usarlo, una viñeta abajo a la derecha: el personaje ampliado y el texto sobre un rectángulo amarillo, con opacidad degradada y grano sutiles. Lo primero es que se lea al 100 % | Acordado |
| Letra de la viñeta y tecla | Fraunces, y F o el botón A del mando | Propuesto |
| Interfaz | Intercambiable, con skins: datos, pantallas y aspecto por separado. Las skins se diseñan en el UI Lab, con texturas propias y, como extra, moviendo elementos | Acordado |
| Dónde está el UI Lab | Dentro de Godot, para ver exactamente lo que dibuja el juego | Propuesto |
| Herramientas de mapas | Dentro de Godot, como plugin: un generador que rellena el mapa y un editor para retocarlo | Acordado |
| Editor de objetos | En la web, ampliando el generador de assets | Acordado |
| Cómo se pide un mapa | Con ajustes en un panel de Godot, o describiéndoselo a Claude, que rellena esos mismos ajustes | Acordado |
| Mapa como dato | El suelo deja de ser una fórmula en el código: cada mapa guarda el suyo | Acordado |
| Qué guarda un mapa | Lo de [Mapas](#mapas) | Acordado |
| Casas | Construidas en Godot por tipo y semilla (`nucleo/casa.gd`), con texturas pixeladas y más nítidas que el resto del decorado. Lo demás sigue en aerógrafo | Acordado |
| Personaje y pistas | Más nítidos que el resto, para que se lean y guíen la mirada | Acordado |
| Estilo general | Pintado con aerógrafo: bordes difuminados, grano de tela y formas menos poligonales, en personajes y mundo. Sustituye a Noche pintada; los objetos se definen después | Acordado |
| Ajustes del aerógrafo | [Aerógrafo](estilos/aerografo.json), con estela en el personaje y las pistas | Propuesto |
| Modo de dibujo de Godot | Compatibility: funciona en más ordenadores y deja abierta la versión web | Propuesto |
| Protagonista | Marga, la guarda del generador, de forma provisional | Abierto |
| Reparto y primeros objetos | | Abierto |
| Primer misterio | | Abierto |

## Piezas

| Nivel | Pieza | Para qué |
|---|---|---|
| Base | Imagen | Píxel, cámara, niebla y luz |
| Base | Exploración | Caminar, mirar, interactuar y cambiar de zona |
| Base | Memoria del mundo | Qué sabes, qué has hecho, qué ha cambiado, y guardarlo |
| Base | Enchufe de mecánicas | Abrir una jugabilidad y devolver el resultado al mundo |
| Módulo | Diálogos | Conversaciones que dependen de lo que sabes |
| Módulo | Pistas | Reunir y relacionar indicios |
| Módulo | Puzzles 2D y 3D | Cada uno, una escena independiente |
| Módulo | Onírico | Alterar color, sonido, espacio o reglas |
| Todavía no | Combate, multijugador, mundo infinito | Nada lo pide |

Algo pasa a ser módulo común cuando lo necesitan dos sitios. Hasta entonces vive donde se usa.

## Mapas

Un mapa son dos archivos: la **escena**, con las piezas colocadas, y su **terreno**, una cuadrícula de 1 m que se pinta.

| Capa del terreno | Qué guarda cada casilla |
|---|---|
| Altura | Metros, en las esquinas de la casilla |
| Suelo | Hierba, prado, tierra, orilla o fondo. El camino es tierra. Hay agua donde es fondo y queda por debajo del nivel: así salen lagos, ríos y charcas, y puede haber hondonadas secas |
| Plantas | Qué se siembra: bosque, claro, orilla, agua o nada |
| Paso | Si se puede caminar o no |

Además, cada terreno lleva su tamaño, su nivel del agua y su semilla.

- Las casas, luces y pistas siguen en la escena, como nodos de Godot.
- Las plantas guardan su sitio en la escena: no se mueven hasta que se vuelve a sembrar.
- Un solo nivel de agua por mapa. Lagos a distinta altura, cascadas y cuevas: todavía no.
- El claro ya está en este formato: `mundo/mapas/claro.res`. Lo lee `nucleo/mapa.gd`.
- El generador (`addons/mapas/`) crea siempre archivos nuevos: la escena, su terreno y un `.json` con los ajustes. Las pistas no las pone: dependen de la historia.

## Orden

1. **Referencias y estilo.** Hecho: aerógrafo, en el taller y en Godot. El banco sigue creciendo.
2. **Un claro del bosque en Godot** con ese estilo: cámara, aerógrafo, niebla, luz y caminar. Montado; falta probarlo y afinarlo.
3. **Herramientas de mapas:** el mapa como dato, el generador y el editor, por ese orden.
4. **Un misterio pequeño** con un diálogo y un puzzle 2D, para probar el enchufe.
5. **Ampliar el mundo.**
