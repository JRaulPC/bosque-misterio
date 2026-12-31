# assets: recetas y modelos

- **Assets:** la fuente es `assets/recetas/*.json` (los personajes, en su carpeta); los `.glb` se generan con `npm run assets -- <nombre>` y no se editan. Cuando la persona pida traer algo de la biblioteca del generador, léelo de la colección `assets` de esa página, guarda el campo `receta` y genera el modelo.
- **Recetas existentes:** no se cambian por debajo. Toda opción nueva se añade; `npm run assets -- --revisar` y un hash de los `.glb` antes y después lo comprueban. Un mueble es un solo archivo: las puertas y cajones son `partes`, no recetas aparte.
