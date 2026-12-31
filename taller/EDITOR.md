# Editor de objetos: hacer un mueble desde cero

Para modelar tú mismo un mueble o un objeto de casa y dejarlo en el juego. Vive dentro del generador del Taller.

## Abrirlo

1. Abre el Taller (`Abrir taller.command`) y ve a **Modelos**, o abre `http://localhost:4317/taller/generador.html`.
2. Pulsa **Editar a mano**. Sale un panel con todo lo que puedes tocar y, arriba a la derecha del modelo, tres herramientas: **Mover**, **Girar** y **Tamaño**.

Todo se mide en metros. Verás una rejilla de cuadros de 1 m y una silueta de persona de 1,7 m para comparar. Se pueden quitar en «Ayudas para medir».

## Un mueble, paso a paso (una mesa con cajón)

1. **Empezar** → «Desde una base» → *Una mesa* → **Usar**. Ya tienes un tablero y cuatro patas.
2. En la lista **Piezas**, pulsa *tablero* (o pincha el tablero en el modelo). Se pone amarillo y salen tres flechas de colores: rojo = de lado (x), verde = altura (y), azul = fondo (z).
3. **Mover**: arrastra una flecha, o arrastra la pieza por el suelo (con Mayús, sube y baja). Se ajusta a 5 cm; cámbialo en «Ayudas para medir».
4. **Girar** (tecla 2): arrastra uno de los tres aros. Salta de 15° en 15°.
5. **Tamaño** (tecla 3): arrastra un cuadradito, que está en el centro de cada cara. La cara de enfrente no se mueve.
6. Para medidas exactas, escribe los números en **Pieza elegida**: dónde está, cuánto mide, cómo está girada.
7. Añade el cajón: en *Piezas* elige «Caja» → **Añadir**. Dale nombre (*frente del cajón*), color, textura *Madera con veta* y un **Canto redondeado** de 0,01 m. Los cantos redondeados dan al mueble un aspecto menos de bloque y cuestan pocos triángulos.
8. Las patas son iguales: elige una, **Duplicar** (Ctrl D) y colócala; **Reflejar** hace la copia al otro lado del mueble.
9. **Partes que se mueven**: elige las piezas del cajón (con Mayús para varias) → **Agrupar lo elegido en una parte**. El punto rosa es el pivote: en una puerta es la bisagra. Elige *Desliza, como un cajón*, «Alrededor de» *De lado (x)* y «Hasta dónde» en metros. Arrástralo o escribe su sitio, y comprueba con **Ver cómo se abre**.
10. **Guardar en el juego**: escribe el nombre. Debajo ves los dos archivos que se crean. Si ya existía te lo dice y, si lo sustituyes, guarda antes una copia de la receta anterior en `assets/recetas/copias/`.
11. En Godot, ábrelo o ejecuta `node herramientas/juego.mjs importar` para que aparezca el modelo nuevo.

## Atajos

`[` y `]` eligen la pieza anterior o siguiente · flechas: mueven (o giran o cambian el tamaño según la herramienta) · `+` y `-`: suben y bajan · `1 2 3`: herramienta · `Mayús` con las flechas: pasos más grandes · `Ctrl D`: duplicar · `Suprimir`: borrar · `Ctrl Z` y `Ctrl Mayús Z`: deshacer y rehacer · `Esc`: soltar la pieza. Todo el panel se recorre con Tab.

## Consejos para que quede bien

- Medidas reales: silla (asiento a 45 cm), mesa (75 cm), cama (colchón a 50 cm), armario (1,8 a 2,1 m). Compara con la silueta.
- A diez metros solo se leen las masas grandes. Primero el volumen y luego un detalle.
- Las piezas que se tocan, que se solapen 1 o 2 cm. Si dos caras están justo en el mismo plano, parpadean.
- Redondea lo tapizado (4 a 12 cm) y los cantos de la madera (1 a 3 cm). *Cojín* y *Paño* son formas blandas: cojines, mantas, cortinas.
- Lo que va dentro de un tubo de cristal (una llama) se marca con *Da luz propia*, y el tubo con *Es de cristal*.

## Si algo no sale

- **«Guardar en el juego» no hace nada o dice que no hay Taller:** abre el generador desde el Taller (`Abrir taller.command`), no con doble clic en el archivo. Sin Taller puedes usar **Descargar para Godot** y copiar el modelo y la receta a `assets/`.
- **Quieres que Claude cambie algo de lo que has hecho:** escríbelo en «Cambiar algo». Ve la receta tal cual la dejaste.
- **Te has equivocado:** Deshacer.
