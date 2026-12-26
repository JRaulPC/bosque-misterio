# El claro

## Abrirlo

1. Baja el repo (en GitHub: **Code > Download ZIP**) y descomprímelo.
2. Descarga [Godot 4.8](https://godotengine.org/download), la versión normal, sin .NET.
3. En Godot, **Importar**, elige `project.godot` y espera a que cargue los modelos.
4. Pulsa **F5** para jugar.

Se camina con las flechas, WASD o un mando. Con Mayúsculas se va deprisa.

## Colocar cosas

Abre `mundo/claro.tscn`. En el editor se ve sin pintar; la pintura aparece al jugar.

- **Casas y objetos:** arrastra un modelo de `assets/modelos` a la escena, dentro de `Pueblo`. Para que corte el paso, añádelo al grupo `solido` (pestaña **Nodo > Grupos**).
- **Pistas:** ponlas dentro de `Pistas` y en el grupo `destacado`, para que se vean nítidas.
- **Luces:** duplica una de `Luces`. Hay sitio para ocho con halo a la vez.
- **Plantas:** cada nodo de `Plantas` siembra una clase de planta. Cambia la cantidad o la semilla y pulsa **Volver a sembrar**. Hazlo también si mueves una casa.
- **Suelo y lago:** en `Terreno`, y después **Rehacer**.

## Cambiar de estilo

Copia el estilo en el laboratorio, guárdalo como un `.json` en `estilos/` y elígelo en **Pintor > Archivo Estilo**. Todavía no se aplican los contornos y aristas de los estilos de píxel.
