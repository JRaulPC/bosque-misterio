# Assets

- `recetas/`: un JSON por personaje, animal u objeto. Es la fuente: lo que se guarda y se modifica.
- Los personajes no están aquí: cada uno tiene su carpeta en `personajes/`.
- `modelos/`: los `.glb` que usa Godot. Se generan desde las recetas con `npm run assets`, así que no se editan a mano.

Los personajes traen `quieto`, `caminar`, `correr` y doce gestos (`hablar`, `saludar`, `miedo`...; la lista está en `ANIMACIONES`, en `taller/persona.js`); los animales, `quieto`, `caminar` y `olfatear`. Los objetos solo tienen animación si se mecen, flotan o giran. El parpadeo de una luz no viaja en el modelo: en Godot lo hace `nucleo/lampara.gd`.

## Muebles y objetos de casa

Un elemento puede llevar `"fijo": true` (medidas reales: 1 = 1 m, suelo en y 0, sin reescalar) y, por pieza, `redondeo`, `textura` (`madera`, `tela`, `cuero`, `metal` y las de las casas), `mugre`, `suave`, `cristal`, y las formas `cojin` y `pano`. Todo lo explica `npm run assets -- --formato`: es lo mismo que lee Claude.

- **Partes móviles:** `"partes": [{ "id": "puertaI", "piezas": [...], "pivote": [x,y,z], "mueve": "giro" | "desliza", "eje": "y", "hasta": -100 }]`. En el `.glb`, cada parte es un nodo con ese nombre, con el origen en su pivote, y `mueve`, `eje` y `hasta` van en sus extras. En Godot: `var e = nodo.get_meta("extras")`; gira con `nodo.rotate_object_local(Vector3(e.eje[0], e.eje[1], e.eje[2]), deg_to_rad(e.hasta * k))` o se desplaza con `nodo.position += eje * e.hasta * k`; `k` va de 0 (cerrada) a 1 (abierta).
- **Luces:** la `luz` de una receta llega a Godot como `OmniLight3D` (nodo `luz`) y el Pintor la usa. No parpadea: eso lo hace `nucleo/lampara.gd` (`Lampara`, con `parpadea`), que se pone en la escena.
- **Hacerlos a mano:** el editor del generador (`taller/EDITOR.md`) escribe `recetas/<nombre>.json` y su `.glb`. Si ya existía, guarda antes la receta anterior en `recetas/copias/`.
