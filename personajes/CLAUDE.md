# personajes

- **Personajes:** una carpeta por cada uno en `personajes/` (`ficha.json`, `frases.json`, `receta.json` → `modelo.glb`, `hablar/<ánimo>.png` con las imágenes que salen al hablar, `referencias/`). Se cambian con `npm run -s personajes`, que explica sus órdenes, o desde el Taller; los dos usan `herramientas/comun/personajes.mjs`. En Godot, `Personaje.leer(id)` da nombre, rasgos y `frases(momento)`, listas para `Vineta.decir`. Una línea dice su ánimo delante, `[triste] …`, y la viñeta pone esa imagen; si falta, `neutro`, y sin ninguna, el modelo 3D (`habla.glb` si lo hay).
- **Quitar el fondo:** botón del Taller o `npm run -s personajes -- sin-fondo <id> [ánimo]`. Lo hace el propio Mac (`herramientas/comun/sinfondo.m`) y recorta a la figura.
