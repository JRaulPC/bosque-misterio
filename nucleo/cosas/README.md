# Cosas con las que se interactúa

Un mueble o un objeto se vuelve interactivo colgándole **un nodo** de esta carpeta. Todos extienden `Investigable`, así que además de lo suyo tienen el botón, las líneas de la viñeta, las condiciones y los efectos. Todo se hace desde el editor de Godot, sin programar.

La escena necesita los nodos `Interactor` y `Vineta` (los mapas nuevos ya los traen). Ejemplo completo: `mundo/prueba-objetos.tscn`; ábrela y pulsa **F6**.

## Lo común a todos

1. Abre la escena y selecciona el mueble o el objeto (el nodo que lleva el modelo).
2. **Añadir nodo hijo** (Ctrl+A) y elige el tipo: `Abrible`, `Cogible`, `Encendible`, `Legible`, `Asiento` o, para solo mirar, `Investigable`. Si no salen en la lista, **Proyecto > Recargar proyecto actual**.
3. Colócalo cerca de la cosa: el botón sale **sobre este nodo**, a **Altura** metros, y **Alcance** son los metros desde los que se ofrece.
4. Pon el mueble o el objeto en el grupo `destacado` (**Nodo > Grupos**), para que se lea nítido. No lo pongas en `solido` si se coge o se abre: ese grupo le da un cuerpo de la caja entera.

Se ofrece la cosa que el personaje tiene delante, cerca, a su altura y sin una pared en medio. En primera persona, la que se mira. Si dos cosas están muy juntas, gana la que se mira, y el botón no salta de una a otra por un pasito.

**Dos acciones.** La principal se hace con **F** (botón A del mando); la segunda, con **R** (botón X), o con un clic en su botón, que sale al lado, más pálido. Escribe **Accion2** (en **Segunda accion**) y sus **Lineas2**: por ejemplo «Abrir» y «Mirar». Con una sola, el botón es el de siempre.

**Condiciones y efectos** (en **Condiciones y efectos**), con el lenguaje de `Memoria`: `lleva:llave-oxidada`, `sabe/cabina-cortada`, `!visto`, `coger:moneda 3`, `puerta-abierta = true`.

| Propiedad | Qué hace |
|---|---|
| **Si** | La acción solo se ofrece si se cumplen todas. |
| **Requiere** | Se ofrece, pero si no se cumplen todas, no pasa nada y se dicen **Lineas Si No** («Está cerrado con llave.»). |
| **Efectos** | Se aplican al hacer la acción. |

La segunda acción tiene las suyas (**Si2**, **Requiere2**, **Lineas Si No2**, **Efectos2**). La señal `usado` salta al hacer la **principal**, y solo si se cumple **Requiere**.

**Memoria.** Cada cosa recuerda su estado en `cosa/<escena>/<id>/<que>` (`abierto`, `cogido`, `encendido`, `leido`). **Id** vacío es la ruta del nodo en la escena: vale mientras no lo muevas de sitio; si lo vas a mover o renombrar, ponle un **Id** fijo. Dos cosas de la misma escena con el mismo **Id** dan un aviso. Al entrar en la escena, cada una se pone como estaba, sin animación, y también al cargar una partida.

## Que un mueble se abra (Abrible)

Para armarios, cajones, arcones, tapas y puertas.

**Si el mueble trae sus puertas** (los hechos con el editor de objetos, como `armario.glb`): cuélgale un `Abrible` y ya está. Abre todas sus partes a la vez, cada una con su recorrido. Para que cada cajón vaya por su cuenta, cuelga un `Abrible` por cajón y escribe en **Partes** el nombre del suyo.

**Si las puertas son nodos aparte**, se indican a mano. Son las **hojas**:

1. Pon las hojas como hijas del mueble, **cerradas**, cada una con su origen en la bisagra (el borde donde gira) o en el punto del que sale, si es un cajón.
2. Cuelga un `Abrible` del mueble. En **Hojas**, arrastra la primera a **Hoja** y, si hay otra, a **Hoja 2**.
3. Elige el **Modo**: **Gira** (puertas) o **Desliza** (cajones).
   - Gira: **Angulo** en grados sobre el **Eje** de la hoja (el vertical, por defecto). Prueba con 90 y cambia el signo si abre hacia dentro. La segunda hoja gira al revés: dos puertas de armario con el mismo ángulo se abren hacia fuera las dos.
   - Desliza: **Desplazamiento** en metros, en los ejes de la hoja (por defecto, 40 cm hacia +z). La segunda va al revés.
4. **Tiempo** es lo que tarda. **Accion** («Abrir») y **Accion Cerrar** («Cerrar») son lo que dice el botón.
5. Con llave: escribe en **Llave** el nombre de la cosa en la bolsa (lo que lleva el `Cogible`, por ejemplo `llave-oxidada`). Sin ella dice «Está cerrado con llave.» (o **Lineas Si No**). Una vez abierto, se cierra y se abre sin llave. **Gastar Llave** la quita al abrir.
6. Una puerta que corta el paso: marca **Bloquea**. Mientras está cerrada tiene un cuerpo del tamaño de las hojas; al abrirla se quita. Si se cierra con el personaje en el hueco, el cuerpo espera a que salga. Las puertas de `Casa` no se abren todavía.

## Que se coja (Cogible)

1. Cuelga un `Cogible` de la cosa.
2. **Nombre** es el que sale en pantalla al cogerla («Llave oxidada»); **Cosa** es como se llama en la bolsa (vacío: sale del nombre, `llave-oxidada`); **Cuantas** son las unidades.
3. Al cogerla pasa a la bolsa, se esconde (con sus formas de choque) y sale un aviso pequeño abajo a la izquierda. No vuelve al recargar la escena ni al cargar una partida en la que ya se cogió.
4. Si lo que desaparece no es el padre, arrastra el nodo a **Objetivo**.

Todavía no hay inventario en pantalla: solo el aviso. Para saber qué se lleva, `Memoria.lleva("llave-oxidada")` o la condición `lleva:llave-oxidada`.

## Que se encienda (Encendible)

1. Cuelga un `Encendible` del farol, la lámpara o el mueble.
2. Sin tocar nada, enciende y apaga **todas las luces** (`OmniLight3D`...) y **todas las piezas de brillo** (las del material llamado `brillo`, que emiten su color) que cuelguen del padre. Si quieres solo algunas, arrástralas a **Luces** y **Piezas**.
3. **Encendido Al Inicio** dice cómo empieza. **Accion** («Encender») y **Accion Apagar** son el botón.

Límites en Compatibility: el halo de las luces solo se pinta para **ocho** luces visibles a la vez en toda la escena (las apagadas no cuentan) y cada objeto recibe como mucho las que Godot permite en ese modo. En una habitación llena de lámparas, no las enciendas todas juntas.

## Que se lea (Legible)

Una carta, un libro o un cuadro que se ve **grande**, con la letra Fraunces y la tinta sobre papel a más de 7:1, que crece con la ventana.

1. Cuelga un `Legible`.
2. En **Paginas**, una por elemento. Una página que empieza por `imagen:` es una imagen del proyecto: `imagen:res://cartas/foto.png | Pie opcional`. **Titulo** va arriba, en cursiva.
3. Mientras se lee, el personaje se queda quieto, pero el mundo sigue. F o A pasan de página (y cierran tras la última), ← → o la cruceta van y vuelven, Esc, B o la ✕ cierran, y un clic en la página pasa. Si el personaje ya estaba bloqueado por otra cosa, lo sigue estando al cerrar; y si la cosa desaparece con la carta abierta, se suelta igualmente.

## Que se pueda sentar (Asiento)

Para sillas, bancos, butacas y tocones.

1. Cuelga un `Asiento` del mueble, a su altura de suelo.
2. **Altura Asiento** son los metros del suelo a la superficie (silla y banco, 0,45; butaca, 0,42). Sirve de 0,35 a 0,50: las piernas se ajustan, y si no llegan al suelo cuelgan.
3. **Punto** es donde queda la cadera, en el espacio del nodo (el centro del asiento; solo cuentan x y z). **Giro** son los grados hacia donde mira quien se sienta, respecto al nodo (0 es hacia su +Z).
4. «Sentarse» (F o A): el personaje va hasta delante del asiento (0,25 m por delante de **Punto**), se gira y se sienta; queda quieto. Se ofrece «Levantarse»: F, A o pulsar una dirección, en un sitio libre (delante o, si hay algo, a un lado). Si otro tenía el personaje bloqueado, lo sigue teniendo al levantarse. Se suelta siempre: también si el asiento desaparece o cambia la escena.
5. Un asiento ocupado no se ofrece. Para que un `Npc` empiece sentado, arrastra el asiento a su propiedad **Asiento**; sigue sentado al hablarle y no se gira.
6. Sentado se puede hablar y gesticular (`sentado-hablar`...): la conversación no lo levanta ni gira su cuerpo. En un piso alto (dentro de una casa) se queda en ese piso.

## Todavía no

- Inventario en pantalla.
- Puertas de `Casa`.

## Comprobarlo

`node herramientas/juego.mjs objetos` lo comprueba todo con pulsaciones simuladas (teclado, ratón y mando); con `--fotos` saca las fotos del botón, el armario, la carta y el aviso a 1280x720 y 1920x1080.
