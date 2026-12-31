# El claro

## Abrirlo

1. Baja el repo (en GitHub: **Code > Download ZIP**) y descomprímelo.
2. Descarga [Godot 4.8](https://godotengine.org/download), la versión normal, sin .NET.
3. En Godot, **Importar**, elige `project.godot` y espera a que cargue los modelos.
4. Pulsa **F5** para jugar.

Se camina con las flechas, WASD o un mando. Con Mayúsculas se va deprisa. La cámara gira con Q y E, arrastrando con el botón derecho o con dos dedos de lado, y se acerca con la rueda. Esc abre el menú (guardar y cargar) e I, la bolsa.

La cámara se acerca y se aleja con la rueda, dos dedos o un pellizco en el panel táctil, **+** y **−**, o los botones superiores del mando. Los límites están en **Pintor > Zoom**: metros de alto que se ven, de 4 a 28. El estilo decide con cuánto se empieza.

## Crear un mapa

En el panel **Mapa**, a la derecha del editor (si no lo ves: **Proyecto > Configuración del proyecto > Plugins** y activa **Mapas**):

1. Mueve los ajustes o pulsa **Otra semilla** y mira la vista previa. Blanco es donde empiezas, amarillo las casas con luz, y por lo oscuro no se camina.
2. Ponle nombre y pulsa **Crear mapa**. Se abre la escena nueva; nunca pisa otra.
3. Pulsa **F6** para probarla. **F5** abre siempre el claro.

Con los mismos ajustes sale siempre el mismo mapa. También puedes describirle el lugar a Claude.

Para borrar un mapa, borra su `.tscn` en `mundo/`, y su `.res` y su `.json` en `mundo/mapas/`.

## Colocar cosas

Abre `mundo/claro.tscn`. En el editor se ve sin pintar; la pintura aparece al jugar.

- **Casas:** añade un nodo `Casa` dentro de `Pueblo` y elige **Tipo** (piedra, entramado, troncos, encalada, torre, paja, granero u hórreo), **Semilla** y **Habitada**. Trae su propio cuerpo: no lo metas en `solido`. La puerta mira a +z y el suelo bajo ella conviene que sea llano.
- **Objetos:** arrastra un modelo de `assets/modelos` a la escena, dentro de `Pueblo`. Para que corte el paso, añádelo al grupo `solido` (pestaña **Nodo > Grupos**).
- **Pistas:** ponlas dentro de `Pistas` y en el grupo `destacado`, para que se vean nítidas.
- **Texto al mirar algo:** añade dentro de la cosa un nodo `Investigable` y escribe sus **Lineas**, una por pantalla. **Alcance** es a cuántos metros sale el botón y **Altura**, dónde. Ejemplo: `Pistas/Cabina` en `mundo/pueblo.tscn`. La escena necesita los nodos `Interactor` y `Vineta`: los mapas nuevos ya los traen. Para abrir, coger, encender o leer una cosa, mira `nucleo/cosas/README.md`.
- **Luces:** duplica una de `Luces`. Hay sitio para ocho con halo a la vez.
- **Plantas:** cada nodo de `Plantas` siembra una clase de planta. Cambia la cantidad o la semilla y pulsa **Volver a sembrar**: busca sitios nuevos según la capa de plantas del mapa. Hazlo también si mueves una casa. Si no lo pulsas, cada planta se queda donde está.
- **Suelo, camino y agua:** están en el mapa, `mundo/mapas/claro.res`. Todavía no se pueden pintar: falta el editor de mapas. En `Terreno`, **Rehacer** vuelve a dibujar el mapa y apoya las plantas en él.

## Entrar en una casa

El interior es una escena aparte, algo más grande que por fuera (1,5 veces, para que quepan muebles y personaje) pero con la misma forma, puertas, ventanas y materiales: la casa y su interior leen el mismo plano.

1. **Crea el interior.** En una terminal, en la carpeta del juego: `node herramientas/juego.mjs interior mi-casa --tipo torre --semilla 3`. Usa el mismo **tipo** y **semilla** que la casa del mapa (piedra, entramado, troncos, encalada, torre, paja, granero u hórreo). Crea `mundo/interiores/mi-casa.tscn` y nunca pisa otra. Con `--vacia`, sin nadie dentro (sin fuego ni luz).
2. **Ábrela en Godot** (doble clic en `mundo/interiores/mi-casa.tscn`). En el editor se ven todos los pisos, sin techo y con los muros enteros. El suelo de la planta baja está en `y = 0` y el de cada piso en un sitio fijo (el nodo `Interior` los da con `pisos_y`; el centro de cada estancia, con `suelo_de(i)`).
3. **Pon los muebles.** Arrastra modelos dentro del nodo `Muebles`, sobre el suelo. Los de otro piso se esconden solos al cambiar de piso. Cortan el paso solos (mira «Amueblar una casa», más abajo). Para que se pueda mirar algo, un nodo `Investigable` dentro, como en el claro.
4. **Enlaza la casa.** Abre el mapa, elige el nodo `Casa` y en el Inspector, **Interior**, busca `mi-casa.tscn`. Con eso, junto a su puerta sale el botón «Entrar» (F, clic o A del mando). Dentro, junto a la puerta, sale «Salir», que vuelve a esa misma puerta aunque varias casas compartan interior. Sin interior, la casa no se puede abrir.
5. **Puerta con llave (opcional).** En la misma `Casa`, **Llave**: una condición de la memoria, como `lleva:llave-vieja` o `sabe/puerta-abierta`. Mientras no se cumpla, el botón dice «Probar la puerta» y avisa con **Texto cerrada**.
6. **Pruébalo** con **F6** en el mapa. Para ver la entrada y la salida sin jugar: `node herramientas/juego.mjs interiores`. Tienes casas y sus interiores enlazados en `mundo/prueba-casas.tscn`.

Dentro, la cámara es la de siempre: los muros que quedan entre ella y la habitación se cortan a media pierna y el techo no se dibuja; en primera persona (P) se ve todo. Las escaleras llevan al otro piso con un fundido corto: se acerca uno al pie y se pulsa «Subir» (arriba, «Bajar»).

## Amueblar una casa

Todos los interiores de `mundo/interiores/` están amueblados, salvo `plantilla` y `granero` (el lleno es `granero-lleno`); los textos de cuadros, relojes y cuadernos son provisionales. Al mover muebles, deja al menos 0,9 m entre ellos por donde se pase: `node herramientas/juego.mjs interiores` dice qué rincón se queda sin salida. Ejemplo completo: `mundo/interiores/casa-tobias.tscn` (entramado, semilla 1). Se comprueba con `node herramientas/juego.mjs casa`.

- **Colocar.** Los modelos de `assets/modelos` miran a +z y tienen el origen en el centro de la base; pon `y` = el suelo de su piso (`pisos_y`: 0 y 3,3 en el entramado) y el giro en `Transform`. La cámara está al sureste: los muros norte y oeste son el fondo (ahí van los muebles altos); el este y el sur se ven cortados (ahí, solo muebles bajos). Las medidas de cada estancia, la escalera y el hogar salen de `PlanoCasa`; no tapes la puerta, el pie de la escalera ni donde se aparece al subir o bajar.
- **Cuerpo.** Cada hijo de `Muebles` recibe solo un cuerpo ajustado a su base, en su piso. No lo reciben los del grupo `pasable` (alfombras, esteras, lo que se pisa), lo que mide menos de 0,4 m por lado o menos de 0,2 de alto, ni lo que tiene la base a más de 0,3 del suelo (un cuadro, una lámpara sobre la mesa). Un modelo puesto como hijo de otro no cuenta para su cuerpo.
- **Objetos pequeños.** Sobre una mesa: un modelo suelto dentro de `Muebles`, con la `y` de la tapa. Dentro de un cajón o una puerta: hijo de la parte móvil (clic derecho en el mueble, **Hijos editables**) y se mueve con ella.
- **Abrir y coger lo de dentro.** Un `Abrible` por mueble, con `partes` para los cajones (un nodo por cajón, separados en planta unos 0,5 m, que el Interactor solo distingue por la distancia). Lo que va dentro lleva `si = cosa/<escena>/<id>/abierto`, así no se ofrece cerrado; ponle `id` fijo al mueble. Para que gane lo de dentro, que el `Abrible` esté más alto (`y`) o la cosa de dentro tenga poco `alcance`. Una cerradura es `llave` en el `Abrible`.
- **Luces.** Los modelos con lámpara traen su luz: un `Encendible` por lámpara la enciende y la apaga. Pintor solo pinta 8 halos a la vez (y Compatibility, 8 luces por objeto): cuenta las de cada piso.

## Probar estilos y personajes

Con el juego en marcha, desde el editor:

| Tecla | Qué hace |
|---|---|
| **B / N** | Estilo anterior o siguiente, de los que haya en `estilos/` |
| **Z / C** | Personaje anterior o siguiente, de los que haya en `assets/modelos` y sepan caminar |
| **V** | Pega un estilo copiado del laboratorio y lo guarda en `estilos/` |
| **H** | Esconde o muestra el panel |

También se puede pulsar en las flechas del panel.

- **Estilo nuevo:** en el laboratorio, **Copiar estilo**; en el juego, **V**. Se guarda como `pegado-1.json`: cámbiale el nombre al archivo si te lo quedas.
- **Personaje nuevo:** en el generador, **Descargar para Godot**. Copia el `.glb` en `assets/modelos` y el `.json` en `assets/recetas`, vuelve a la ventana de Godot para que lo cargue y dale a ▶.

El probador no cambia nada para siempre. Para que el juego empiece con otro estilo, elígelo en **Pintor > Archivo Estilo**. En el juego exportado el probador desaparece solo.
