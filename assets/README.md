# Assets

- `recetas/`: un JSON por personaje, animal u objeto. Es la fuente: lo que se guarda y se modifica.
- `modelos/`: los `.glb` que usa Godot. Se generan desde las recetas con `npm run assets`, así que no se editan a mano.

Los personajes traen las animaciones `quieto`, `caminar` y `hablar`; los animales, `quieto`, `caminar` y `olfatear`. Los objetos solo tienen animación si se mecen, flotan o giran. El parpadeo de una luz no viaja en el modelo: en Godot lo hace `nucleo/lampara.gd`.
