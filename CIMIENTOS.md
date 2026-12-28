# Cimientos

Qué estamos construyendo y qué está decidido. Se cambia aquí antes que en el código.

## La idea

Un mundo 3D pixelado e isométrico: un bosque con niebla y un punto onírico donde se resuelven misterios. Al investigar y al tocar el entorno se abren jugabilidades distintas: puzzles en 2D, puzzles en 3D, diálogos y menús.

El mundo es el anfitrión y cada mecánica se le enchufa. Así se pueden añadir ideas nuevas sin rehacer lo anterior.

## Decisiones

| Tema | Decisión | Estado |
|---|---|---|
| Motor | Godot | Acordado |
| Trabajo | Todo lo posible desde el navegador y GitHub; el repo se baja para abrirlo en Godot | Acordado |
| Tono | Bosque misterioso, niebla, onírico. Lugar, personajes e historia propios | Acordado |
| Imagen | Low poly en 3D dibujado a baja resolución y ampliado | Acordado |
| Estilo | Se busca en el laboratorio y se guarda en `estilos/` | Acordado |
| Personajes y elementos | Se generan desde imágenes o descripciones: Claude escribe una receta y un constructor hace el modelo | Acordado |
| Zoom | Quien juega acerca y aleja la cámara, entre un mínimo y un máximo | Acordado |
| Ángulo de cámara | Isométrico y fijo, con cada lugar compuesto como un cuadro | Propuesto |
| Destino | PC primero | Propuesto |
| Vía impresionista | Pinceladas a lo Monet sobre el low poly, con más o menos píxel | Acordado |
| Personaje y pistas | Más nítidos que el resto, para que se lean y guíen la mirada | Acordado |
| Estilo de partida | [Noche pintada](estilos/noche-pintada.json) | Acordado |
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

## Orden

1. **Referencias y estilo.** Hecho: Noche pintada. El banco sigue creciendo.
2. **Un claro del bosque en Godot** con ese estilo: cámara, píxel, niebla, luz y caminar. Montado; falta probarlo y afinarlo.
3. **Un misterio pequeño** con un diálogo y un puzzle 2D, para probar el enchufe.
4. **Ampliar el mundo.**
