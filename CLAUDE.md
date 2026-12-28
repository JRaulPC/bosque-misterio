# Para Claude

- Lee `CIMIENTOS.md` antes de proponer o escribir nada. No construyas pasos posteriores al que está en curso, y no cambies una decisión sin acordarla.
- Trabajamos en español: textos, nombres y documentos.
- **Referencias:** lo que haya en `referencias/entrada` está por clasificar. Mira cada imagen, muévela a su categoría con un nombre descriptivo, escribe al lado su ficha `.md` (modelo: `referencias/atmosfera/twin-peaks.md`) y ejecuta `node herramientas/banco.mjs`. El autor y lo que interesa los dice la persona: si faltan, pregunta, no los inventes.
- **Godot 4.8:** `nucleo/` es lo común y `mundo/` las escenas. `Pintor` dibuja cualquier escena con un estilo; los sombreadores de `nucleo/sombreadores` repiten los de `taller/pixel.js`, así que un cambio de aspecto se hace en los dos.
- **Probador:** `nucleo/probador.gd` cambia de estilo y de personaje al jugar desde el editor, leyendo `estilos/` y `assets/modelos`. Quien lleve `quieto` y `caminar` sirve de protagonista.
- **Mapas:** el terreno es un dato, `mundo/mapas/*.res` (`nucleo/mapa.gd`: altura, suelo, plantas y paso, en casillas de 1 m). `Terreno` lo dibuja; quien necesite el suelo pregunta a `Terreno.mapa`. No metas formas de un lugar en el código.
- **Generador de mapas:** `addons/mapas/generador.gd`; la lista `AJUSTES` define lo que se puede pedir y de ella sale el panel. Cuando la persona describa un lugar, escribe sus ajustes en un `.json` fuera de `mundo/`, con el nombre del mapa, y ejecuta `node herramientas/juego.mjs mapa <archivo>`. Lo que pida y no esté en la lista, dilo: no lo improvises.
- **Grupos de Godot:** `destacado` (personaje y pistas), `solido` (corta el paso), `pasarela` (se camina por encima), `agua`.
- **Color en Godot:** en Compatibility, `ALBEDO` y `EMISSION` van en sRGB y `FOG` en lineal. Usa `SALIDA` y `SALIDA_SRGB` de `color.gdshaderinc`.
- **Laboratorio:** `taller/laboratorio.html`, sin compilar. El dibujo pixelado y la lista de ajustes `GRUPOS` están en `taller/pixel.js`, que también usa el generador. Si añades o renombras uno, actualiza `estilos/README.md` y no rompas los JSON guardados.
- **Nitidez:** el personaje y todo lo que se pueda investigar se marcan con `Px.destacar(malla)`; el decorado, no.
- **Generador:** `taller/generador.html` es la página y `taller/asset.js` define la receta, el constructor, las animaciones y lo que se le pide a Claude. Las recetas guardadas tienen que seguir funcionando: añade opciones, no las renombres.
- **Plastilina:** `taller/plastilina.js` funde las piezas de cada personaje en una sola malla con huesos. Solo se aplica a `personaje`; animales y elementos siguen por piezas. Orden de carga: `plastilina.js`, `persona.js`, `asset.js`.
- **Personas:** `taller/persona.js` tiene el esqueleto, la ropa, la cara (`GESTOS`) y las animaciones (`ANIMACIONES` y `POSES`). En el juego, `Caminante.gesto(nombre)` hace un gesto y `gestos()` los lista.
- **Aerógrafo:** `nucleo/sombreadores/aerografo.gdshader` repite el de `taller/pixel.js`: un cambio va en los dos.
- **Mirar y comprobar sin jugar:** `node herramientas/juego.mjs ayuda`: fotos, hojas para comparar, revisión de escenas y modelos, fluidez, y crear mapas o importar sin buscar dónde está Godot. No escribas guiones sueltos para eso: si falta algo, se añade ahí. Nunca abras el ejecutable de Godot con ventana: quita el teclado a la persona. Si hace falta un guion propio, `node herramientas/juego.mjs suelto -- <opciones de Godot>`.
- **Assets:** la fuente es `assets/recetas/*.json`; los `.glb` se generan con `npm run assets -- <nombre>` y no se editan. Cuando la persona pida traer algo de la biblioteca del generador, léelo de la colección `assets` de esa página, guarda el campo `receta` y genera el modelo.
- Las referencias orientan. No se copian personajes, lugares ni imágenes de otras obras.
