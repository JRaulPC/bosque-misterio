# Assets

- `recetas/`: un JSON por personaje, animal u objeto. Es la fuente: lo que se guarda y se modifica.
- Los personajes no están aquí: cada uno tiene su carpeta en `personajes/`.
- `modelos/`: los `.glb` que usa Godot. Se generan desde las recetas con `npm run assets`, así que no se editan a mano.

Los personajes traen `quieto`, `caminar`, `correr` y doce gestos (`hablar`, `saludar`, `miedo`...; la lista está en `ANIMACIONES`, en `taller/persona.js`); los animales, `quieto`, `caminar` y `olfatear`. Los objetos solo tienen animación si se mecen, flotan o giran. El parpadeo de una luz no viaja en el modelo: en Godot lo hace `nucleo/lampara.gd`.
