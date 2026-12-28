# El claro

## Abrirlo

1. Baja el repo (en GitHub: **Code > Download ZIP**) y descomprímelo.
2. Descarga [Godot 4.8](https://godotengine.org/download), la versión normal, sin .NET.
3. En Godot, **Importar**, elige `project.godot` y espera a que cargue los modelos.
4. Pulsa **F5** para jugar.

Se camina con las flechas, WASD o un mando. Con Mayúsculas se va deprisa.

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
- **Texto al mirar algo:** añade dentro de la cosa un nodo `Investigable` y escribe sus **Lineas**, una por pantalla. **Alcance** es a cuántos metros sale el botón y **Altura**, dónde. Ejemplo: `Pistas/Cabina` en `mundo/pueblo.tscn`. La escena necesita los nodos `Interactor` y `Vineta`: los mapas nuevos ya los traen.
- **Luces:** duplica una de `Luces`. Hay sitio para ocho con halo a la vez.
- **Plantas:** cada nodo de `Plantas` siembra una clase de planta. Cambia la cantidad o la semilla y pulsa **Volver a sembrar**: busca sitios nuevos según la capa de plantas del mapa. Hazlo también si mueves una casa. Si no lo pulsas, cada planta se queda donde está.
- **Suelo, camino y agua:** están en el mapa, `mundo/mapas/claro.res`. Todavía no se pueden pintar: falta el editor de mapas. En `Terreno`, **Rehacer** vuelve a dibujar el mapa y apoya las plantas en él.

## Probar estilos y personajes

Con el juego en marcha, desde el editor:

| Tecla | Qué hace |
|---|---|
| **Q / E** | Estilo anterior o siguiente, de los que haya en `estilos/` |
| **Z / C** | Personaje anterior o siguiente, de los que haya en `assets/modelos` y sepan caminar |
| **V** | Pega un estilo copiado del laboratorio y lo guarda en `estilos/` |
| **H** | Esconde o muestra el panel |

También se puede pulsar en las flechas del panel.

- **Estilo nuevo:** en el laboratorio, **Copiar estilo**; en el juego, **V**. Se guarda como `pegado-1.json`: cámbiale el nombre al archivo si te lo quedas.
- **Personaje nuevo:** en el generador, **Descargar para Godot**. Copia el `.glb` en `assets/modelos` y el `.json` en `assets/recetas`, vuelve a la ventana de Godot para que lo cargue y dale a ▶.

El probador no cambia nada para siempre. Para que el juego empiece con otro estilo, elígelo en **Pintor > Archivo Estilo**. En el juego exportado el probador desaparece solo.
