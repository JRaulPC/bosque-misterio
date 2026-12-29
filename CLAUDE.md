# Para Claude

- Lee `CIMIENTOS.md` antes de proponer o escribir nada. No construyas pasos posteriores al que está en curso, y no cambies una decisión sin acordarla.
- Trabajamos en español: textos, nombres y documentos.
- Las referencias orientan. No se copian personajes, lugares ni imágenes de otras obras.
- **Godot 4.8:** `nucleo/` es lo común y `mundo/` las escenas. `Pintor` dibuja cualquier escena con un estilo; los sombreadores de `nucleo/sombreadores` repiten los de `taller/pixel.js`, así que un cambio de aspecto se hace en los dos.
- **Grupos de Godot:** `destacado` (personaje y pistas), `solido` (corta el paso), `pasarela` (se camina por encima), `agua`.
- **Nitidez:** el personaje y todo lo que se pueda investigar se marcan con `Px.destacar(malla)`; el decorado, no.
- **Mirar y comprobar sin jugar:** `node herramientas/juego.mjs ayuda`: fotos, hojas para comparar, revisión de escenas y modelos, fluidez, y crear mapas o importar sin buscar dónde está Godot. No escribas guiones sueltos para eso: si falta algo, se añade ahí. Nunca abras el ejecutable de Godot con ventana: quita el teclado a la persona. Si hace falta un guion propio, `node herramientas/juego.mjs suelto -- <opciones de Godot>`.

## Normas por carpeta

Cada carpeta tiene su `CLAUDE.md`, que se carga solo al leer un archivo de ella. Si vas a usar algo suyo desde otro sitio (una escena de `mundo/`, por ejemplo), léelo antes. Una norma nueva va en el de su carpeta; aquí, solo lo que vale para todo.

| Carpeta | Qué explica |
|---|---|
| `nucleo/` | Probador, mapas y terreno, interacción y teclas cogidas, cámara, cutscenes, recuadro, primera persona, color y aerógrafo |
| `taller/` | Servidor, Taller, laboratorio, generador, tramado, plastilina, personas (gestos y animaciones) y aerógrafo |
| `addons/` | Generador de mapas |
| `interfaz/` | Skins y pantallas |
| `personajes/` | Carpeta de cada personaje, frases, ánimos e imágenes al hablar |
| `assets/` | Recetas y modelos |
| `referencias/` | Cómo clasificar y documentar una referencia |
